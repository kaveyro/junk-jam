extends Module
# Every player drives a vacuum cleaner whose cord grows with each dust bunny. Hit a foreign cord: puff. For six seconds you haunt the others as a dust ghost.
const Junk := preload("res://kits/junk.gd")
enum {GHOST = 1, BOOST = 2, SAFE = 4, SPUN = 8}
const X := 15.5; const Z := 8.6; const GAP := .7; const START := 4.0; const LONG := 28.0
const LEGS := [Vector2(-7.5, -3.6), Vector2(7.5, -3.6), Vector2(-7.5, 3.6), Vector2(7.5, 3.6)]        # of the table above
var pl := {}
var pts := {}
var dust: Array = []          # [n, Vector2, kind 0 grey, 1 gold]
var occ := {}                 # cell -> bits of the seats whose cord lies there
var n := 0
var late := false
var wrecks := 0
var figs := {}; var cars := {}; var ghosts := {}; var bun := {}; var mm: MultiMesh; var plugs := {}

func setup() -> void:
	for k in ids.size(): var a := TAU * k / ids.size() + .5; pl[ids[k]] = {"k": k, "p": Vector2(cos(a) * 11.5, sin(a) * 6.4), "f": 0.0, "t": [], "l": START, "g": 0.0, "safe": 2.0, "cd": 0.0, "spun": 0.0, "by": 0, "boost": false}; pl[ids[k]].f = (Vector2.ZERO - pl[ids[k]].p).angle() + .6; pts[ids[k]] = 0
	for k in 10 + ids.size() * 2: grow()
	put()
func grow(p := Vector2.INF, kind := -1) -> void:
	if dust.size() > 60: return
	for k in 20:
		if p != Vector2.INF: break
		var q := Vector2(rng.randf_range(-X + 1, X - 1), rng.randf_range(-Z + 1, Z - 1)); if LEGS.any(func(l: Vector2) -> bool: return l.distance_to(q) < 1.6) or occ.has(cell(q)): continue
		p = q
	if p == Vector2.INF: return
	n += 1; dust.append([n, p.clamp(Vector2(-X + .6, -Z + .6), Vector2(X - .6, Z - .6)), kind if kind >= 0 else int(rng.randf() < .1)])
static func cell(p: Vector2) -> int: return floori(p.x + 20) + floori(p.y + 12) * 64

func put() -> void:
	var d := {}
	for i in ids:
		var o: Dictionary = pl[i]; var b := PackedByteArray(); for q: Vector2 in o.t: b.append(clampi(roundi((q.x + 16) * 8), 0, 255)); b.append(clampi(roundi((q.y + 9) * 14), 0, 255))
		d[i] = [o.p, snappedf(o.f, .01), int(o.g > 0) * GHOST | int(o.boost) * BOOST | int(o.safe > 0) * SAFE | int(o.spun > 0) * SPUN, b]
	var a := PackedInt32Array(); for x in dust: a.append(roundi((x[1].x + 16) * 16) | roundi((x[1].y + 9) * 16) << 10 | x[2] << 20 | (x[0] & 1023) << 21)
	S = {"p": d, "d": a, "s": pts}

func tick(dt: float) -> void:
	if not late and left() < 18: late = true; fx("say", [["Spring cleaning: double dust!", "Frühjahrsputz: doppelter Staub!"], UI.GOLD]); snd("bell"); for k in 14: grow()
	occ.clear()
	for i in ids: for q: Vector2 in pl[i].t: var c := cell(q); occ[c] = occ.get(c, 0) | 1 << pl[i].k
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); o.cd = maxf(0, o.cd - dt); o.safe = maxf(0, o.safe - dt)
		if o.g > 0: haunt(i, o, p, dt)
		else: drive(i, o, p, dt)
	var a := ids.filter(func(i: int) -> bool: return pl[i].g <= 0)
	for x in a.size(): for y in range(x + 1, a.size()):
		var u: Dictionary = pl[a[x]]; var v: Dictionary = pl[a[y]]; var d: Vector2 = v.p - u.p
		if d.length() < 1.5 and d.length() > .01: d = d.normalized(); u.p -= d * .12; v.p += d * .12; if u.spun <= 0 and v.spun <= 0: u.f = (-d).angle(); v.f = d.angle(); u.spun = .3; v.spun = .3; snd("boing"); fx("shake", [.2]); fx("act", [a[x], "hurt"]); fx("act", [a[y], "hurt"])
	put()

func drive(i: int, o: Dictionary, p: Pad, dt: float) -> void:
	o.boost = p.down(0) and o.l > START + .5; o.spun = maxf(0, o.spun - dt)
	if o.boost: o.l -= dt * 1.5
	if p.hit[0] and o.boost: snd("boost", 1.5)
	if p.move.length() > .3 and o.spun <= 0: o.f = rotate_toward(o.f, p.move.angle(), 4.6 * dt * kn("fric") if kn("fric") < 1 else 4.6 * dt)
	o.p += Vector2.from_angle(o.f) * (9.6 if o.boost else 6.1) * kn("speed") * dt
	if absf(o.p.x) > X - .7 or absf(o.p.y) > Z - .7: o.p = o.p.clamp(Vector2(-X + .7, -Z + .7), Vector2(X - .7, Z - .7))
	for l: Vector2 in LEGS: var d: Vector2 = o.p - l; if d.length() < 1.45: o.p = l + d.normalized() * 1.45
	if o.t.is_empty() or o.p.distance_to(o.t[0]) > GAP: o.t.push_front(o.p)
	while o.t.size() * GAP > o.l: o.t.pop_back()
	for x in dust.duplicate():
		if x[1].distance_to(o.p) > 1.15: continue
		dust.erase(x); var g: int = (3 if x[2] else 1) * (2 if late else 1); pts[i] += g; o.l = minf(LONG, o.l + (2.2 if x[2] else 1.0)); fx("eat", [i, Vector3(x[1].x, .4, x[1].y), g]); if dust.size() < 10 + ids.size() * 2 + (8 if late else 0): grow()
	if o.safe > 0: return
	var near := 0; var c := cell(o.p); for y: int in [-64, 0, 64]: for x: int in [-1, 0, 1]: near |= occ.get(c + x + y, 0)
	if near & ~(1 << o.k) == 0: return
	for e in ids:
		if e == i or not near & 1 << pl[e].k or pl[e].safe > 0: continue
		var t: Array = pl[e].t
		for k in range(1, t.size() - 1): if Geometry2D.get_closest_point_to_segment(o.p, t[k], t[k + 1]).distance_to(o.p) < .72: crash(i, e); return

func crash(i: int, e: int) -> void:
	var o: Dictionary = pl[i]; wrecks += 1; pts[e] += 5; fx("crash", [i, e, Vector3(o.p.x, .5, o.p.y)])
	if o.by and o.by != e and o.get("byt", 0.0) > time - 2: pts[o.by] += 2; fx("at", [Vector3(o.p.x, 2.2, o.p.y), ["Boo! +2", "Buh! +2"], Game.me.color(o.by).lightened(.3)])
	for k in range(1, o.t.size(), 3): grow(o.t[k] + Vector2(rng.randf_range(-.4, .4), rng.randf_range(-.4, .4)), 0)
	o.t.clear(); o.l = START; o.g = 6.0; o.cd = .8; o.by = 0; o.boost = false
func haunt(i: int, o: Dictionary, p: Pad, dt: float) -> void:
	o.g -= dt; o.p = (o.p + p.move * 9 * dt).clamp(Vector2(-X, -Z), Vector2(X, Z)); if p.move.length() > .3: o.f = rotate_toward(o.f, p.move.angle(), 9 * dt)
	if p.hit[0] and o.cd <= 0:
		o.cd = 2.4; fx("boo", [Vector3(o.p.x, .4, o.p.y), i]); fx("act", [i, "wave"])
		for e in ids: var v: Dictionary = pl[e]; var d: Vector2 = v.p - o.p; if e != i and v.g <= 0 and v.safe <= 0 and d.length() < 3.4: v.f += (1.4 if Vector2.from_angle(v.f).cross(d) > 0 else -1.4); v.spun = .45; v.by = i; v.byt = time; fx("act", [e, "hurt"])
	if o.g <= 0: o.g = 0.0; o.safe = 2.0; o.t.clear(); snd("yay1"); fx("wave", [Vector3(o.p.x, 0, o.p.y), 2.5, Game.me.color(i)])

func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.get("s", {}).get(id, 0))

# ---------------------------------------------------------------- bots
func bot(i: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[i]
	if o.g > 0:
		var b := 0; var bd := INF; for e in ids: var d: float = pl[e].p.distance_to(o.p); if e != i and pl[e].g <= 0 and d < bd: bd = d; b = e
		p.move = (pl[b].p - o.p).normalized() if b and bd > 1.5 else Vector2.ZERO; if bd < 2.8 and rng.randf() < .05: p.tap(0)
		return
	if int(time * 60 + o.k * 2) % 6: return
	var best := -INF; var dir := 0.0; var to := Vector2.ZERO; var bs := INF
	for x in dust: var s: float = x[1].distance_to(o.p) * (.6 if x[2] else 1.0) + absf(angle_difference(o.f, (x[1] - o.p).angle())) * 2.0; if s < bs: bs = s; to = x[1]
	var want: float = (to - o.p).angle(); var mine: int = ~(1 << o.k)
	for k in 11:
		var a: float = o.f + (k - 5) * .42; var s := -absf(angle_difference(a, want)) * 1.6 - absf(k - 5) * .05; var q: Vector2 = o.p
		for j in 6:
			q += Vector2.from_angle(lerp_angle(o.f, a, minf(1, (j + 1) * .4))) * .95; var hit: bool = occ.get(cell(q), 0) & mine or absf(q.x) > X - .8 or absf(q.y) > Z - .8 or LEGS.any(func(l: Vector2) -> bool: return l.distance_to(q) < 1.5)
			if hit: s -= 12.0 / (j + 1); break
		if s > best: best = s; dir = a
	p.move = Vector2.from_angle(dir + rng.randfn(0, .12)); p.press(0, o.l > 9 and best > -.8 and sin(time * .7 + i * 3) > .55)

# ---------------------------------------------------------------- picture
const RUG := "shader_type spatial; varying vec2 w; void vertex() { w = VERTEX.xz; } void fragment() { vec2 p = w / 3.1; vec2 i = floor(p); vec2 f = fract(p) - .5; float r = length(f); vec3 a = vec3(.93, .80, .56); vec3 k = mod(i.x + i.y, 2.0) < .5 ? vec3(.86, .47, .22) : vec3(.70, .28, .20);
 vec3 c = mix(k, a, smoothstep(.41, .42, r)); c = mix(vec3(.96, .70, .30), c, smoothstep(.25, .26, r)); c = mix(vec3(.45, .22, .18), c, smoothstep(.11, .12, r)); vec2 e = vec2(15.5, 8.6) - abs(w); float m = min(e.x, e.y); if (m < .55) c = vec3(.45, .22, .18); if (m < .25) c = vec3(.93, .80, .56);
 c = mix(c, vec3(.80, .46, .27), .42); c *= .93 + .07 * sin(w.x * 40.0) * sin(w.y * 40.0); ALBEDO = pow(c, vec3(1.7)); ROUGHNESS = .95; }"
func build() -> void:
	var dark := knob.has("dark"); Make.world(self, Color("#6f8f86"), Color("#ecd2a6"), dark); camera(Vector3(0, 23.6, 13.4), Vector3(0, 0, .25), 40)
	var g := PlaneMesh.new(); g.size = Vector2(X * 2, Z * 2); var gm := ShaderMaterial.new(); gm.shader = Brawl.shader("snake_rug", RUG); Make.add(self, g, gm); var j := Junk.new(); var wood := Color("#7f5233")
	j.box(Vector3(46, 1, 30), Color("#96673f"), Vector3(0, -.62, 0), Vector3.ZERO, .1); for k in 15: j.box(Vector3(.06, .04, 30), Color("#6b4429"), Vector3(-21 + k * 3, -.11, 0), Vector3.ZERO, .01)
	for l: Vector2 in LEGS: j.tube(.62, .5, 5.2, wood, Vector3(l.x, 2.6, l.y)); j.tube(.8, .8, .5, wood.lightened(.12), Vector3(l.x, .25, l.y)); j.part(Make.ring(.5, .75), wood.lightened(.2), Vector3(l.x, 1.2, l.y))
	for s: float in [-1.0, 1.0]:
		for k in 4: j.thing(["sock", "books", "ball", "mug", "cassette", "pot", "can", "spool"][k * 2 + int(s > 0)], Vector3(s * (18.4 + k % 2), -.1, -7.5 + k * 4.6), k * 2.0 + s, 1.2, k + 2)
	for k in 7: j.thing(["books", "tape", "ball", "pot", "mug", "bulb", "sock"][k], Vector3(-15 + k * 5, -.1, -11.3), k * 1.7, 1.15, k)
	j.bake(self)
	mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = Make.pill(.17, 1.0); mm.instance_count = 8 * 44; mm.visible_instance_count = 0
	var mn := MultiMeshInstance3D.new(); mn.multimesh = mm; var k2 := StandardMaterial3D.new(); k2.vertex_color_use_as_albedo = true; k2.vertex_color_is_srgb = true; k2.roughness = .3; mn.material_override = k2; mn.custom_aabb = AABB(Vector3(-20, -1, -12), Vector3(40, 4, 24)); add_child(mn)
	for i in ids:
		var c := Game.me.color(i); var car := Node3D.new(); add_child(car); cars[i] = car; var q := Junk.new()          # canister with wheels, hose and nozzle
		q.ball(.85, c, Vector3(0, .62, 0), Vector3(1, .72, 1.25)); q.tube(.88, .92, .22, Color("#3a2a24"), Vector3(0, .42, 0), Vector3.ZERO, 22); q.box(Vector3(1.9, .26, .62), Color("#3a2a24"), Vector3(0, .16, 1.75), Vector3.ZERO, .1); q.box(Vector3(1.8, .1, .5), c.lightened(.35), Vector3(0, .32, 1.75), Vector3.ZERO, .05); q.tube(.15, .15, 1.0, Color("#c3c8d2"), Vector3(0, .5, 1.25), Vector3(1.15, 0, 0))
		for s: float in [-1.0, 1.0]: q.tube(.42, .42, .22, Color("#2b1d18"), Vector3(s * .82, .42, -.45), Vector3(0, 0, PI / 2)); q.tube(.2, .2, .26, Color("#f2b134"), Vector3(s * .82, .42, -.45), Vector3(0, 0, PI / 2))
		q.bake(self, .3).reparent(car, false); var f := Fig.of(i); f.set_dark(dark); f.scale = Vector3.ONE * 1.12; add_child(f); figs[i] = f
		var gh := Make.add(self, Make.ball(.95), Make.mat(Color(.93, .92, .96, .55), .9), Vector3.ZERO); gh.visible = false; ghosts[i] = gh
		var pg := Node3D.new(); add_child(pg); plugs[i] = pg; Make.box(pg, Vector3(.42, .34, .5), Color("#f8ebcf"), Vector3.ZERO, .1); for s: float in [-.1, .1]: Make.add(pg, Make.pill(.05, .45), Make.mat(Color("#c3c8d2"), .2), Vector3(s, 0, -.38), Vector3.ONE, Vector3(PI / 2, 0, 0))
func bunny(kind: int) -> Node3D:
	var o := Node3D.new(); add_child(o); var j := Junk.new(); var c := Color("#f2c14a") if kind else Color("#b9b2ba"); for k in 5: j.ball(.31, c.lightened(k % 3 * .08), Vector3(cos(k * 1.26) * .2, .32, sin(k * 1.26) * .2))
	j.ball(.35, c.lightened(.12), Vector3(0, .45, 0)); for s: float in [-.13, .13]: j.ball(.29, c.lightened(.2), Vector3(s, .92, -.05), Vector3(.35, 1, .3)); j.ball(.09, Color("#fdf6e4"), Vector3(s, .56, .31)); j.ball(.05, Color("#241a18"), Vector3(s, .56, .38))
	j.bake(self, .95).reparent(o, false); return o
func view(dt: float) -> void:
	if not S.has("p"): return
	var now := Time.get_ticks_msec() / 1000.0; var k := 1 - exp(-20 * dt); var z := 0
	for i in S.p:
		var a: Array = S.p[i]; var fl: int = a[2]; var gh := bool(fl & GHOST); var p := Vector3(a[0].x, 0, a[0].y); var car: Node3D = cars[i]; var f: Fig = figs[i]; var yaw: float = PI / 2 - a[1]; var vis := not fl & SAFE or fmod(now, .2) < .13
		car.position = car.position.lerp(p, k) if car.position.distance_to(p) < 4 else p; car.rotation.y = lerp_angle(car.rotation.y, yaw, k); car.visible = not gh and vis; car.scale = Vector3.ONE * (1 + .025 * sin(now * 34)) * 1.12
		f.position = car.position + Vector3(0, 1.0 + .05 * sin(now * 30) if not gh else 1.1 + .25 * sin(now * 4), 0); f.rotation.y = car.rotation.y; f.visible = vis; f.scale = Vector3.ONE * (1.12 if not gh else .95)
		if Game.me.flow.phase == "play": f.mood = "scared" if gh else "stun" if fl & SPUN else "cheer" if fl & BOOST else "sit"
		ghosts[i].visible = gh; ghosts[i].position = f.position + Vector3(0, .35, 0); ghosts[i].scale = Vector3(1 + .08 * sin(now * 5), 1.15, 1 + .08 * cos(now * 5)) * 1.1
		var b: PackedByteArray = a[3]; var c := Game.me.color(i); var last := car.position - Vector3(sin(car.rotation.y), 0, cos(car.rotation.y)) * .75 + Vector3.UP * .2; var dir := Vector3.BACK
		for q in range(2 if b.size() > 4 else 0, b.size() - 1, 2):
			var e := Vector3(b[q] / 8.0 - 16, .19, b[q + 1] / 14.0 - 9); var d := e - last; var l := d.length()
			if l < .05 or z >= mm.instance_count: continue
			dir = d / l; var side := dir.cross(Vector3.UP).normalized(); mm.set_instance_transform(z, Transform3D(Basis(side, dir * (l + .3), dir.cross(side) * -1), last + d / 2)); mm.set_instance_color(z, c if q / 2 % 4 < 3 else c.lightened(.45)); z += 1; last = e
		plugs[i].visible = b.size() > 4 and not gh; plugs[i].position = last; plugs[i].rotation.y = atan2(-dir.x, -dir.z)
	mm.visible_instance_count = z; var on := {}
	for x: int in S.d:
		var id := x >> 21; on[id] = 1; if not bun.has(id): bun[id] = bunny(x >> 20 & 1); bun[id].position = Vector3((x & 1023) / 16.0 - 16, 0, (x >> 10 & 1023) / 16.0 - 9); bun[id].scale = Vector3.ONE * .1
		var u: Node3D = bun[id]; u.scale = u.scale.lerp(Vector3.ONE * (1.25 + .06 * sin(now * 6 + id)), k * .4); u.position.y = maxf(0, sin(now * 5 + id * 2)) * .22; u.rotation.y = sin(now * .7 + id) * .8
	for id in bun.keys(): if not on.has(id): bun[id].queue_free(); bun.erase(id)
func on_fx(e: String, a: Array) -> void:
	match e:
		"act": figs[a[0]].act(a[1])
		"wave": FX.ring(self, a[0], a[1], a[2])
		"eat": FX.burst(self, a[1], Color("#d8d2da"), 7, 5); Sfx.play("pop", randf_range(1.0, 1.4)); if a[2] > 2: FX.word(self, a[1], "+%d" % a[2], UI.GOLD); Sfx.play("coin")
		"crash":
			FX.burst(self, a[2], Game.me.color(a[0]), 24, 9); FX.burst(self, a[2], Color("#ffe07a"), 14, 11); FX.word(self, a[2], "%s +5" % Game.me.nm(a[1]), Game.me.color(a[1]).lightened(.3)); Sfx.play("zap"); Sfx.play("clang", .8); _shake = maxf(_shake, .55); figs[a[0]].act("break")
		"boo":
			FX.ring(self, a[0], 3.4, Color("#f1edf5"), .4); FX.burst(self, a[0], Color("#e5e0ea"), 22, 8); Sfx.play("whoosh", .7); Sfx.play("ooh", 1.2)
			if randf() < .4: FX.word(self, a[0], ["Achoo!", "Hatschi!"], UI.CREAM)
