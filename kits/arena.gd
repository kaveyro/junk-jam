class_name Arena extends Module
# Kit for everything seen from above: figures that walk, jump, shove. Own simple physics, so every computer and every test agrees.
enum {ALIVE = 1, AIR = 2, STUN = 4, CARRY = 8, DASH = 16, SAFE = 32}
var pl := {}                     # host: seat -> {p, v, f, on, stun, safe, cd, ...}
var figs := {}                   # everyone: seat -> Fig
var walls: Array = []            # Rect2 on the floor
var area := Rect2(-12, -8, 24, 16)
var fence := true                # figures cannot leave the area
var smooth := 18.0

const DRAWN := 1.24                      # drawn a little larger than they collide: easier to find on a shared screen
func rad() -> float: return .5 * kn("size")
func add_pl(id: int, p: Vector3, f := 0.0) -> Dictionary:
	pl[id] = {"p": p, "v": Vector3.ZERO, "f": f, "on": true, "stun": 0.0, "safe": 0.0, "cd": 0.0, "air": false, "carry": false, "dash": 0.0}
	return pl[id]
var glide := false
func circle_spawn(r := 5.0, y := 0.0) -> void:
	for i in ids.size(): var a := TAU * i / ids.size() + .4; add_pl(ids[i], Vector3(cos(a) * r, y, sin(a) * r), atan2(-cos(a), -sin(a)))
func alive() -> Array: return ids.filter(func(i: int) -> bool: return pl[i].on)

func floor_at(_p: Vector3) -> float: return 0.0         # -INF is a hole

func walk(id: int, p: Pad, dt: float, speed := 7.0, accel := 60.0, jump := 0.0) -> void:
	var o: Dictionary = pl[id]; o.stun = maxf(0, o.stun - dt); o.safe = maxf(0, o.safe - dt); o.cd = maxf(0, o.cd - dt); o.dash = maxf(0, o.dash - dt)
	var want := Vector3(p.move.x, 0, p.move.y) * speed * kn("speed") if o.stun <= 0 else Vector3.ZERO
	if glide and o.has("wn"):                      # pressed against furniture: run along it at full speed instead of rubbing
		for w: Vector3 in o.wn: if want.dot(w) < 0: var t: Vector3 = want - w * want.dot(w); want = t.normalized() * want.length() if t.length() > want.length() * .3 else t
	var fr := kn("fric") * (.25 if o.air else 1.0) * (.35 if o.stun > 0 or o.dash > 0 else 1.0)
	var h := Vector3(o.v.x, 0, o.v.z).move_toward(want, accel * fr * dt)
	o.v = Vector3(h.x, o.v.y - 30 * kn("grav") * dt, h.z)
	if o.stun <= 0:
		if p.aim.length() > .3: o.f = atan2(p.aim.x, p.aim.y)
		elif p.move.length() > .2: o.f = rotate_toward(o.f, atan2(p.move.x, p.move.y), 16 * dt)
		if jump > 0 and p.hit[0] and not o.air: o.v.y = jump; o.air = true; fx("act", [id, "jump"]); snd("jump")
	o.p += o.v * dt
	var fl := floor_at(o.p)
	if o.p.y <= fl and o.p.y > fl - .6:
		if o.air and o.v.y < -4: fx("act", [id, "land"])
		o.p.y = fl; o.v.y = 0; o.air = false
	else: o.air = true
	if fence: o.p.x = clampf(o.p.x, area.position.x + rad(), area.end.x - rad()); o.p.z = clampf(o.p.z, area.position.y + rad(), area.end.y - rad())
	if glide: o["wn"] = []
	for w: Rect2 in walls:
		var was: Vector3 = o.p; o.p = push_out(o.p, w, rad())
		if glide and o.p.distance_to(was) > .0001: var wn: Vector3 = (o.p - was).normalized(); o.wn.append(wn); o.v -= wn * minf(0, o.v.dot(wn))

static func push_out(p: Vector3, w: Rect2, r: float) -> Vector3:
	var q := Vector2(clampf(p.x, w.position.x, w.end.x), clampf(p.z, w.position.y, w.end.y)); var d := Vector2(p.x, p.z) - q; var l := d.length()
	if l >= r: return p
	if l > .001: d = d / l * (r - l); return p + Vector3(d.x, 0, d.y)
	var a := [p.x - w.position.x, w.end.x - p.x, p.z - w.position.y, w.end.y - p.z]; var m: float = a.min()      # deep inside: shortest way out
	match a.find(m):
		0: p.x = w.position.x - r
		1: p.x = w.end.x + r
		2: p.z = w.position.y - r
		3: p.z = w.end.y + r
	return p

func bump(mass := 1.0) -> void:            # figures push each other apart, a little sideways so that nobody stands head to head forever
	var a := alive()
	for i in a.size(): for j in range(i + 1, a.size()):
		var x: Dictionary = pl[a[i]]; var y: Dictionary = pl[a[j]]; var d: Vector3 = y.p - x.p; d.y = 0; var l := d.length()
		if l < rad() * 2 and l > .001 and absf(x.p.y - y.p.y) < 1.4: d = (d / l).rotated(Vector3.UP, .3); var k := (rad() * 2 - l) / 2 * mass; x.p -= d * k; y.p += d * k

func dash(id: int, power := 15.0, cd := 1.1) -> bool:
	var o: Dictionary = pl[id]
	if o.cd > 0 or o.stun > 0: return false
	o.cd = cd; o.dash = .18; o.v += Vector3(sin(o.f), 0, cos(o.f)) * power * sqrt(kn("speed")); snd("whoosh")
	return true

func shove(id: int, reach := 1.9, power := 15.0, cd := .7, stun := .35) -> Array:       # who was hit
	var o: Dictionary = pl[id]; var got := []
	if o.cd > 0 or o.stun > 0: return got
	o.cd = cd; var d := Vector3(sin(o.f), 0, cos(o.f)); o.v += d * 3; fx("act", [id, "punch"])
	for i in alive():
		if i == id or pl[i].safe > 0: continue
		var q: Vector3 = pl[i].p - o.p
		if absf(q.y) > 1.6: continue
		q.y = 0
		if q.length() < reach * kn("size") and q.normalized().dot(d) > .35: push(i, d * power + Vector3.UP * 5, stun); got.append(i)
	snd("hit" if got else "whoosh")
	return got

func push(i: int, v: Vector3, stun := .3) -> void: pl[i].v = v; pl[i].stun = stun; pl[i].air = true; fx("act", [i, "hurt"]); fx("burst", [pl[i].p + Vector3.UP, Color.WHITE, 6])

func pack() -> void:
	var d := {}
	for i in pl: var o: Dictionary = pl[i]; d[i] = [o.p, o.f, int(o.on) * ALIVE | int(o.air) * AIR | int(o.stun > 0) * STUN | int(o.carry) * CARRY | int(o.dash > 0) * DASH | int(o.safe > 0) * SAFE, Vector3(o.v.x, 0, o.v.z)]
	S["p"] = d

# --- picture ---
func make_figs() -> void:
	for i in ids: var f := Fig.of(i, team.get(i, -1)); f.scale = Vector3.ONE * kn("size") * DRAWN; f.set_dark(knob.has("dark")); add_child(f); figs[i] = f; if S.has("p") and S.p.has(i): f.position = S.p[i][0]; f.rotation.y = S.p[i][1]

func show_figs(dt: float) -> void:
	if not S.has("p"): return
	var k := 1 - exp(-smooth * dt)
	for i in S.p:
		if not figs.has(i): continue
		var a: Array = S.p[i]; var f: Fig = figs[i]; var fl: int = a[2]
		if f.position.distance_to(a[0]) > 4: f.position = a[0]
		f.position = f.position.lerp(a[0] + a[3] * .03, k); f.rotation.y = lerp_angle(f.rotation.y, a[1], k); f.vel = a[3]; f.air = fl & AIR
		f.visible = fl & ALIVE and (not fl & SAFE or fmod(Time.get_ticks_msec() / 1000.0, .2) < .13)
		if Game.me.flow.phase == "play": f.mood = "stun" if fl & STUN else "carry" if fl & CARRY else ""

func on_fx(n: String, a: Array) -> void:
	if n == "act" and figs.has(a[0]): figs[a[0]].act(a[1])
	elif n == "wave": FX.ring(self, a[0], a[1], a[2] if a.size() > 2 else Color.WHITE)          # fx("wave", [pos, radius, colour])

func mouse_aim(id: int) -> Vector2:
	var me_: Node3D = figs.get(id, get("anchor").get(id) if get("anchor") else null)
	if not cam or not me_: return Vector2.ZERO
	var m := get_viewport().get_mouse_position(); var o := cam.project_ray_origin(m); var d := cam.project_ray_normal(m)
	if d.y > -.01: return Vector2.ZERO
	var q: Vector3 = o - d * ((o.y - .6) / d.y) - me_.position; var v := Vector2(q.x, q.z)
	return v.normalized() if v.length() > .4 else Vector2.ZERO

func board(size: Vector3, c: Color, edge: Color, y := 0.0) -> void:    # a plate like a toy box lid
	Make.box(self, Vector3(size.x + 1.2, size.y + .3, size.z + 1.2), edge, Vector3(0, y - size.y / 2 - .25, 0), .35); Make.box(self, size, c, Vector3(0, y - size.y / 2, 0), .12, .7)

func checker(w: int, h: int, s: float, a: Color, b: Color) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = Make.round_box(Vector3(s * .98, .3, s * .98), .05); mm.instance_count = w * h
	for y in h: for x in w: mm.set_instance_transform(y * w + x, Transform3D(Basis(), Vector3((x - (w - 1) / 2.0) * s, -.15, (y - (h - 1) / 2.0) * s))); mm.set_instance_color(y * w + x, a if (x + y) % 2 else b)
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = .6; n.material_override = m; add_child(n)

# A table with junk around the playfield r: tall things behind and at the sides, flat ones in front. One draw call.   decor(Junk.KITCHEN, Color("#8a5a35"))
const Junk = preload("res://kits/junk.gd")
func decor(kinds: Array, wood := Color("#9a6840"), r := area, y := -1.3, sd := 1, s := 1.0, table := true) -> void:
	var g := RandomNumberGenerator.new(); g.seed = sd; var j := Junk.new(); var c := r.get_center(); var k := 0
	if table: Make.box(self, Vector3(r.size.x + 17, 1.4, r.size.y + 14), wood, Vector3(c.x, y - .7, c.y), .5, .8); Make.box(self, Vector3(r.size.x + 17.6, .5, r.size.y + 14.6), wood.darkened(.3), Vector3(c.x, y - 1.3, c.y), .2, .8)
	var spots := []; var nx := int((r.size.x + 9) / 4.6); var nz := int(r.size.y / 4.4)
	for i in nx + 1: var x := r.position.x - 4.5 + (r.size.x + 9.0) * i / nx; spots.append([x, r.position.y - 3.6, 0]); if i % 2: spots.append([x, r.end.y + 3.2, 1])
	for i in nz: for q: float in [r.position.x - 4.3, r.end.x + 4.3]: spots.append([q, r.position.y + (i + .6) * r.size.y / nz, 0])
	var flat := kinds.filter(func(n: String) -> bool: return n in Junk.FLAT); if flat.is_empty(): flat = ["pencil", "button"]
	for q in spots:
		var a: Array = flat if q[2] else kinds; k += 1
		if g.randf() > .12: j.thing(a[(k + g.randi() % 2) % a.size()], Vector3(q[0] + g.randf_range(-.7, .7), y, q[1] + g.randf_range(-.5, .5)), g.randf() * TAU, s * g.randf_range(.85, 1.15), g.randi() % 7)
	j.bake(self)

func tally(x := 7.0, z := 0.0, size := 700, y := .04) -> Array:       # score of two teams painted on the ground, returns the two labels
	return [0, 1].map(func(t: int) -> Label3D: var l := Make.label(self, "0", Vector3(-x if t == 0 else x, y, z), size, Color(Color.WHITE, .32), false); l.rotation.x = -PI / 2; l.outline_size = 0; return l)

# --- bots ---
func near(id: int, from := []) -> int:           # nearest other living figure
	var b := 0; var bd := INF
	for i in (from if from else alive()): if i != id and pl[i].on: var d: float = pl[i].p.distance_to(pl[id].p); if d < bd: bd = d; b = i
	return b
func go(id: int, p: Pad, to: Vector3, stop := .5) -> float: var d: Vector3 = to - pl[id].p; d.y = 0; p.move = Vector2(d.x, d.z).normalized() if d.length() > stop else Vector2.ZERO; return d.length()
func mem(id: int, k: String, def: Variant = null) -> Variant: return pl[id].get("m_" + k, def)
func remember(id: int, k: String, v: Variant) -> void: pl[id]["m_" + k] = v
