extends Slap
# From above. A stack is one leaning spring (tip offset l, speed w): soft when it is high. Every computer bends the same picture from l and n.
const HX := 9.0
const HY := 5.7
const TABLE := 2.3
const TH := .19
var pl := {}
var pts := {}
var fly: Array = []                           # [id, from, to, part of the way, duration, syrup]
var goo: Array = []                           # [place, time] slippery leftovers
var fid := 0
var next := .3
var rain := false
# picture
var mm: MultiMesh
var pan: Node3D
var pan_t := 0.0
var shades: Array = []
var floors: Array = []

static func up3(p: Vector2, h := 0.0) -> Vector3: return Vector3(p.x, h, -p.y)
func rad() -> float: return .5 * clampf(kn("size"), .8, 1.35)
func plate(n: int) -> Vector2: var a := TAU * (n + .5) / ids.size() - PI / 2 + (PI / 4 if ids.size() == 2 else 0.0); return Vector2(cos(a) * 8.0, sin(a) * 4.8)
func setup() -> void:
	start(0); ph.grav = Vector2.ZERO; ph.nap = false; limit = 70; ph.body(Vector2.ZERO, [Phys.ball(TABLE)], {"type": 0})
	for q: Array in [[HX + 1, 0, 2, 20], [-HX - 1, 0, 2, 20], [0, HY + 1, 30, 2], [0, -HY - 1, 30, 2]]: ph.body(Vector2(q[0], q[1]), [Phys.box(q[2], q[3])], {"type": 0})
	for n in ids.size(): pts[ids[n]] = 0; pl[ids[n]] = {"b": ph.body(plate(n) * .72, [Phys.ball(rad())], {"dens": 1.0 / (rad() * rad() * PI), "fix": true, "re": .3, "ld": 0.0}), "n": 0, "l": Vector2.ZERO, "w": Vector2.ZERO, "glue": 0.0, "stun": 0.0, "cd": 0.0, "f": plate(n).angle() - PI / 2, "row": 0, "bk": 0.0, "greed": rng.randi_range(3, 7), "v": Vector2.ZERO}
	pack()
func launch(from: Vector2, to: Vector2, dur: float, syrup := false) -> void: fid += 1; fly.append([fid, from, to.clamp(Vector2(-HX + .6, -HY + .6), Vector2(HX - .6, HY - .6)), 0.0, dur, int(syrup)])
func spot() -> Vector2:
	for k in 9:
		var p := Vector2(rng.randf_range(-HX + 1, HX - 1), rng.randf_range(-HY + .9, HY - .9))
		if p.length() > TABLE + 1.0: return p
	return Vector2(5, 0)

func tick(dt: float) -> void:
	next -= dt
	if not rain and left() < 14: rain = true; fx("say", [["Pancake rain!", "Pfannkuchenregen!"], UI.ORANGE]); snd("bell")
	if next <= 0 and left() > 1.5: next = lerpf(1.15, .6, time / limit) * 4.0 / (ids.size() + 1.3) * (.5 if rain else 1.0); launch(Vector2.ZERO, spot(), rng.randf_range(1.7, 2.3), rng.randf() < .08); fx("flip", []); snd("whoosh", rng.randf_range(1.2, 1.5))
	for g in goo.duplicate():
		g[1] -= dt
		if g[1] <= 0: goo.erase(g)
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); var b: int = o.b; var q := ph.pos[b]
		for k: String in ["glue", "stun", "cd"]: o[k] = maxf(0, o[k] - dt)
		var able: bool = o.stun <= 0; var slip := kn("fric") < 1 or goo.any(func(g: Array) -> bool: return g[0].distance_to(q) < .8); var want := Vector2(p.move.x, -p.move.y) * maxf(5.2, 7.4 - o.n * .13) * kn("speed") if able else Vector2.ZERO
		ph.vel[b] = ph.vel[b].move_toward(want, (13.0 if slip else 48.0 if able else 14.0) * dt)
		if able and p.move.length() > .2: o.f = rotate_toward(o.f, atan2(p.move.x, p.move.y), 14 * dt)
		if able and p.hit[0] and o.cd <= 0:
			o.cd = .9; var d := Vector2(sin(o.f), -cos(o.f)); ph.vel[b] += d * 5; fx("act", [i, "punch"]); var hit := false
			for e in ids:
				var r := ph.pos[pl[e].b] - q
				if e == i or r.length() > 2.0 * maxf(1, kn("size")) or r.normalized().dot(d) < .2 or pl[e].stun > 0: continue
				hit = true; pl[e].stun = .4; ph.vel[pl[e].b] += r.normalized() * 9; pl[e].w += r.normalized() * (5.5 if pl[e].glue <= 0 else 1.0); fx("act", [e, "hurt"]); fx("burst", [up3(ph.pos[pl[e].b], 1.2), Color.WHITE, 6])
			snd("boing" if hit else "whoosh", rng.randf_range(.9, 1.2))
	ph.step(dt)
	for n in ids.size():
		var i: int = ids[n]; var o: Dictionary = pl[i]; var b: int = o.b; var v := ph.vel[b]; var c: float = .04 + .021 * o.n; var k: float = 62.0 / (1 + o.n * .5) * (3.0 if o.glue > 0 else 1.0)
		o.w -= (v - o.v) * c * (.5 if o.glue > 0 else 1.0); o.v = v; o.w += (-o.l * k - o.w * 1.7) * dt; o.l += o.w * dt
		if o.n == 0: o.l = Vector2.ZERO; o.w = Vector2.ZERO
		elif o.l.length() > .55 + .035 * o.n + .25 / o.n: topple(i)
		if o.n > 0 and ph.pos[b].distance_to(plate(n)) < 1.35:       # one after another onto the plate, each worth more than the last
			o.bk -= dt
			if o.bk <= 0: o.bk = .075; o.n -= 1; o.row += 1; var worth := mini(o.row, 6); pts[i] += worth; snd("pop", .8 + o.row * .07); if o.n == 0: fx("at", [up3(plate(n), 2), "+%d" % gain(o.row), Game.me.color(i)]); fx("burst", [up3(plate(n), .6), Game.me.color(i), 6 + o.row]); snd("yay" if o.row > 5 else "coin"); o.row = 0; o.greed = rng.randi_range(3, 9)
		else: o.row = 0
	for f in fly.duplicate():
		f[3] += dt * sqrt(kn("speed")) / f[4]
		if f[3] < .93: continue
		var best := 0; var bd := 1.05 * maxf(1, kn("size"))
		for i in ids: var d := ph.pos[pl[i].b].distance_to(f[2]); if d < bd and pl[i].stun <= 0: bd = d; best = i
		if best:
			var o: Dictionary = pl[best]; o.n += 1; o.w += (f[2] - ph.pos[o.b]) * .7; fly.erase(f); snd("splat", 1.3 + minf(o.n, 10) * .05); fx("burst", [up3(ph.pos[o.b], 2 + o.n * TH), Color("#f3cf87"), 4])
			if f[5]: o.glue = 9.0; snd("magic"); fx("at", [up3(ph.pos[o.b], 3), ["Sticky syrup!", "Klebriger Sirup!"], Color("#f2a31f")])
		elif f[3] >= 1: fly.erase(f); flop(f[2])
	pack()
static func gain(k: int) -> int: return k * (k + 1) / 2 if k < 6 else 21 + (k - 6) * 6
func flop(p: Vector2) -> void: goo.append([p, 6.0]); fx("flop", [up3(p)]); snd("splat", .8)
func topple(i: int) -> void:
	var o: Dictionary = pl[i]; var d: Vector2 = o.l.normalized(); var q := ph.pos[o.b]; var n: int = o.n; o.n = 0; o.l = Vector2.ZERO; o.w = Vector2.ZERO; fx("act", [i, "trip"]); snd("slide_down"); if n > 4: snd("ooh")
	for k in n: if k % 2 == 0 and k < 12: launch(q + d * .5, q + d.rotated(rng.randf_range(-.5, .5)) * (1.4 + k * .3), .75 + k * .05)
	fx("at", [up3(q, 2.4), ["Whoops! -%d" % n, "Hoppla! -%d" % n], Game.me.color(i)])

func pack() -> void: S = {"d": pack_b(ids.map(func(i: int) -> int: return pl[i].b)), "v": ids.map(func(i: int) -> Array: var o: Dictionary = pl[i]; return [ph.vel[o.b].snapped(Vector2.ONE * .1), snappedf(o.f, .01), o.n, o.l.snapped(Vector2.ONE * .01), int(o.stun > 0) | int(o.glue > 0) << 1, pts[i]]), "f": fly.map(func(f: Array) -> Array: return [f[0], f[1].snapped(Vector2.ONE * .1), f[2].snapped(Vector2.ONE * .1), snappedf(f[3], .01), f[5]])}
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i] * 50 + pl[i].n)
func chip(id: int) -> String: return "%d" % S.v[ids.find(id)][5] if S.has("v") else ""

func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; var q := ph.pos[o.b]; var home := plate(ids.find(id)); var to := home; var best := INF; var go: bool = o.n >= o.greed or o.n > 0 and left() < 4 + q.distance_to(home) / 6
	if not go:
		for f in fly:
			var d: float = q.distance_to(f[2]); var t: float = (.96 - f[3]) * f[4]; if d / 6.5 > t + .2: continue
			var c: float = d + t * 1.5 - f[5] * 3; for e in ids: if e != id and ph.pos[pl[e].b].distance_to(f[2]) < d - .5: c += 4.0
			if c < best: best = c; to = f[2]
		if best == INF: to = q.normalized() * 4.2 if o.n == 0 else home
	if absf(q.angle_to(to)) > .5 and Geometry2D.get_closest_point_to_segment(Vector2.ZERO, q, to).length() < TABLE + .5: to = q.rotated(signf(q.angle_to(to)) * .6).normalized() * (TABLE + 1.4)      # round the table
	var r := to - q; p.move = Vector2(r.x, -r.y).limit_length(1) if r.length() > .15 else Vector2.ZERO
	if o.n > 4 and o.l.length() > .4: p.move *= .5
	for e in ids: if e != id and pl[e].n > 2 and ph.pos[pl[e].b].distance_to(q) < 1.9 and rng.randf() < .025: var d := ph.pos[pl[e].b] - q; p.move = Vector2(d.x, -d.y).normalized(); if Vector2(sin(o.f), -cos(o.f)).dot(d.normalized()) > .5: p.tap(0)

# ---------------------------------------------------------------- picture
func build() -> void:
	Make.world(self, Color("#e8b04a"), Color("#f6e3bd"), dark(), Color("#fff1d6"), Vector3(-58, -32, 0), -30); camera(Vector3(0, 18.6, 12.4), Vector3(0, 0, .15), 38); Prop.mesh("egg"); var flat_ := Vector3.ZERO
	var j := Junk.new(); j.box(Vector3(60, 1, 40), Color("#7f9f8c"), Vector3(0, -.62, 0), Vector3.ZERO, .02)
	for x in 12: for y in 8: j.box(Vector3(1.62, .3, 1.55), Color("#f0e4cc") if (x + y) % 2 else Color("#6fb0a6"), Vector3((x - 5.5) * 1.66, -.15, (y - 3.5) * 1.58), Vector3.ZERO, .05)
	for s: float in [-1.0, 1.0]: j.box(Vector3(.5, .7, 13.6), Color("#8a5535"), Vector3(s * 10.3, .1, 0), Vector3.ZERO, .12); j.box(Vector3(21.1, .7, .5), Color("#8a5535"), Vector3(0, .1, s * 6.65), Vector3.ZERO, .12)
	var g := RandomNumberGenerator.new(); g.seed = 2
	for k in 22: var a := TAU * k / 22; j.thing(["mug", "egg", "jar", "lemon", "pot", "spoon", "plate", "apple"][k % 8], Vector3(cos(a) * (12.6 + k % 3 * .9), -.1, sin(a) * 8.9 - .2), a * 3, .9, k)
	j.tube(TABLE, TABLE, .28, Color("#c98a50"), Vector3(0, 1.1, 0), flat_, 40); j.tube(TABLE - .22, TABLE - .22, .3, Color("#d9a066"), Vector3(0, 1.12, 0), flat_, 40); j.tube(.35, .7, 1.1, Color("#8a5535"), Vector3(0, .5, 0)); j.box(Vector3(2.3, .4, 2.0), Color("#e8e2d4"), Vector3(0, 1.4, 0), Vector3.ZERO, .14); j.tube(.75, .75, .1, UI.DARK, Vector3(0, 1.64, 0)); for k in 3: j.tube(.13, .13, .14, Color("#d9432f"), Vector3(-.6 + k * .6, 1.4, 1.03), Vector3(PI / 2, 0, 0), 12)
	j.thing("egg", Vector3(1.6, 1.25, .5), .4, .5); j.thing("jar", Vector3(-1.65, 1.25, -.3), .4, .55, 2)
	for n in ids.size(): var p := up3(plate(n)); var c := Game.me.color(ids[n]); j.tube(1.28, 1.1, .16, c, p + Vector3(0, .1, 0), flat_, 30); j.tube(1.0, 1.0, .1, Color("#fbf6ea"), p + Vector3(0, .16, 0), flat_, 30)
	j.bake(self, .6)
	pan = Node3D.new(); pan.position = Vector3(0, 1.75, 0); add_child(pan); var k_ := Junk.new(); k_.tube(1.0, .85, .26, Color("#3a3f45"), Vector3.ZERO, flat_, 28); k_.tube(.84, .84, .05, Color("#5b636b"), Vector3(0, .13, 0), flat_, 28); k_.box(Vector3(1.7, .16, .3), Color("#d9432f"), Vector3(1.7, .05, 0), Vector3.ZERO, .07); k_.bake(pan)
	var cake := Junk.new(); cake.tube(.62, .62, .13, Color("#c98436"), Vector3.ZERO, flat_, 20); cake.tube(.56, .56, .165, Color("#f0c878"), Vector3.ZERO, flat_, 20); mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = Prop.bake(cake); mm.instance_count = 420; mm.visible_instance_count = 0; var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = Prop._mat; mi.custom_aabb = AABB(Vector3(-15, -2, -10), Vector3(30, 20, 20)); add_child(mi)
	for i in ids: var f := Fig.of(i); f.scale = Vector3.ONE * 1.25 * clampf(kn("size"), .8, 1.35); f.set_dark(dark()); add_child(f); figs[i] = f
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	if n == "flip": pan_t = 1.0
	if n == "flop": floors.append([a[0], 6.0]); FX.burst(self, a[0] + Vector3.UP * .2, Color("#f0c878"), 6)
var _n := 0
func cake_at(t: Transform3D, c := Color.WHITE) -> void: if _n < 420: mm.set_instance_transform(_n, t); mm.set_instance_color(_n, c); _n += 1
func view(dt: float) -> void:
	_n = 0; pan_t = maxf(0, pan_t - dt * 4); pan.rotation.z = -sin(pan_t * PI) * .3; pan.position.y = 1.75 + sin(pan_t * PI) * .35; pan.rotation.y = lerp_angle(pan.rotation.y, time * .35, .1)
	for n in ids.size():
		var i: int = ids[n]; var f: Fig = figs[i]; var v: Array = S.v[n]; var q := up3(p_of(S.d, n)); f.position = q if f.position.distance_to(q) > 5 else f.position.lerp(q, 1 - exp(-26 * dt)); f.vel = up3(v[0]); f.rotation.y = lerp_angle(f.rotation.y, v[1], 1 - exp(-16 * dt)); var num: int = v[2]
		if Game.me.flow.phase == "play": f.mood = "stun" if v[4] & 1 else "scared" if v[3].length() > .4 else "carry" if num else ""
		var l: Vector2 = f.get_meta("l", Vector2.ZERO).lerp(v[3], 1 - exp(-24 * dt)); f.set_meta("l", l); var base := f.position + Vector3.UP * (1.62 * f.scale.y); var rot := Basis() if l.length() < .01 else Basis(Vector3.UP.cross(up3(l)).normalized(), minf(.55, l.length() * .7)); var h := maxf(1, num); var col := Color(1.15, .8, .35) if v[4] & 2 else Color.WHITE
		for k in mini(num, 30): var s := (k + 1) / h; var w := sin(time * 7 - k * .5) * .012 * k * minf(1, f.vel.length()); cake_at(Transform3D(Basis().slerp(rot, s) * Basis(Vector3.UP, k * 1.7), base + up3(l) * pow(s, 1.6) + Vector3(w, k * TH, 0)), col.darkened(.05 * (k % 3)))
		if f.tag: f.tag.position.y = maxf(f.top, 1.75) + .3 + num * TH / f.scale.y
		var pp := up3(plate(n)); var pile := mini(ceili(v[5] / 3.0), 24)
		for k in pile: cake_at(Transform3D(Basis(Vector3.UP, k * 2.1), pp + Vector3(sin(k * 2.3) * .06, .28 + k * .15, cos(k * 1.7) * .06)), Color.WHITE.darkened(.05 * (k % 3)))
	for f: Array in S.f:
		var s: float = f[3]; var hgt := 2.2 + (4.5 if f[1].length() < .5 else 1.6) * 4 * s * (1 - s) - s * .3; var p := up3(f[1].lerp(f[2], s), hgt); cake_at(Transform3D(Basis(Vector3(1, 0, .4).normalized(), s * TAU * 1.5).scaled(Vector3.ONE * 1.15), p), Color(1.3, .75, .2) if f[4] else Color.WHITE)
	for k in maxi(S.f.size(), shades.size()):                    # where it comes down: a ring that closes
		if k >= shades.size(): shades.append(Make.add(self, Make.ring(.86, 1.0), Make.mat(Color("#ef6a2f"), .8), Vector3.ZERO))
		var r: Node3D = shades[k]; r.visible = k < S.f.size()
		if r.visible: r.position = up3(S.f[k][2], .06); var z: float = 1.9 - S.f[k][3]; r.scale = Vector3(z, .3, z)
	for g in floors.duplicate():
		g[1] -= dt
		if g[1] <= 0: floors.erase(g)
		else: cake_at(Transform3D(Basis().scaled(Vector3(1.35, .3, 1.2) * minf(1, g[1])), g[0] + Vector3.UP * .04), Color(.9, .85, .8))
	mm.visible_instance_count = _n
