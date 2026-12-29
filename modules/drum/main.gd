extends Slap
# The screen is the front of a washing machine. The drum is one turning body with ribs; everything inside tumbles for real.
const R := 9.0
const PROG := [[0.0, .55, ["Soak", "Einweichen"]], [14.0, -.75, ["Wash", "Waschen"]], [28.0, .95, ["Rinse", "Spülen"]], [40.0, 1.75, ["SPIN!", "SCHLEUDERN!"]], [47.0, -.8, ["Rinse", "Spülen"]], [59.0, -1.9, ["SPIN!!", "SCHLEUDERN!!"]], [66.0, 1.15, ["Tumble", "Lockern"]]]
const JUNK := ["duck", "anvil", "bowling", "tire", "fish", "washer", "toaster", "suitcase", "cow"]
const HEAVY := ["anvil", "bowling", "washer", "cow", "toaster"]
var pl := {}
var pts := {}
var drum := 0
var step_ := 0
var bub: Array = []                           # [id, place, gold, time]
var bub_t := .5
var bid := 0
var junk_t := 3.0
var junk_n := 0
# picture
var turn: Node3D
var bubs := {}
var prog: Label3D
var knob_n: Node3D

func rad() -> float: return .56 * clampf(kn("size"), .7, 1.4)
func setup() -> void:
	start(-20); ph.nap = false; var sh := []
	for k in 32: var a := TAU * k / 32; sh.append(Phys.box(1.2, 1.9, Vector2.from_angle(a) * (R + .95), a + PI / 2, .02))
	for k in 3: var a := TAU * k / 3; sh.append(Phys.poly(PackedVector2Array([Vector2(R + .2, -1.0), Vector2(R + .2, 1.0), Vector2(R - 1.05, .22), Vector2(R - 1.05, -.22)].map(func(q: Vector2) -> Vector2: return q.rotated(a)))))
	drum = ph.body(Vector2.ZERO, sh, {"type": 1, "fr": 1.0, "tag": "drum"})
	for n in ids.size(): var x := (n - (ids.size() - 1) / 2.0) * 1.35; pl[ids[n]] = {"b": ph.body(Vector2(x, -5), [Phys.ball(rad())], {"dens": 1.0 / (PI * rad() * rad()), "fix": true, "fr": .1, "re": .1, "ld": 0.0, "tag": ids[n]}), "stun": 0.0, "cd": 0.0, "f": 0.0, "air": 0.0, "safe": 0.0, "goal": Vector2.ZERO}; pts[ids[n]] = 0
	for k in 3: throw_in()
	K = {"p": 0}; pack()
func throw_in() -> void: var k: String = JUNK[junk_n % JUNK.size()]; junk_n += 1; put(ph.body(Vector2(rng.randf_range(-3, 3), rng.randf_range(2, 5)), Prop.shapes(k, .9), Prop.opt(k, {"om": rng.randf_range(-4, 4), "dens": .9 if k in HEAVY else .35, "tag": k})), k)

func tick(dt: float) -> void:
	dt *= sqrt(kn("speed"))
	if step_ + 1 < PROG.size() and time >= PROG[step_ + 1][0]: step_ += 1; K.p = step_; touch(); snd("buzz", 1.3 if absf(PROG[step_][1]) > 1.5 else 1.0); if absf(PROG[step_][1]) > 1.5: fx("say", [PROG[step_][2], UI.ORANGE])
	ph.om[drum] = move_toward(ph.om[drum], PROG[step_][1], .9 * dt); ph.vel[drum] = Vector2.ZERO
	junk_t -= dt
	if junk_t <= 0 and junk_n < 7 + ids.size() / 3: junk_t = 9.0; throw_in(); snd("slide_down", 1.1)
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); var b: int = o.b
		for k: String in ["stun", "cd", "safe"]: o[k] = maxf(0, o[k] - dt)
		var g := ph.gnd[b]; o.air = 0.0 if g >= 0 else o.air + dt; var up_ := ph.gn[b] if g >= 0 else Vector2.UP * -1
		var mx := p.move.x if o.stun <= 0 else 0.0
		if absf(mx) > .2: o.f = signf(mx)
		if g >= 0:
			var tn := Vector2(up_.y, -up_.x); var base := ph.speed_at(g, ph.pos[b] - up_ * rad()); var v := ph.vel[b].dot(tn); var want := base.dot(tn) + mx * 7.2 * kn("speed"); var nv := move_toward(v, want, (70.0 if o.stun <= 0 else 25.0) * (.25 if kn("fric") < 1 else 1.0) * dt); ph.vel[b] += tn * (nv - v)
			if ph.pos[b].length() < R - 2: ph.vel[b].x += mx * 4 * dt
		else: ph.vel[b].x = move_toward(ph.vel[b].x, mx * 7.0, 26 * dt * absf(mx))
		if o.stun <= 0 and p.hit[0] and (g >= 0 or o.air < .12) and ph.vel[b].y < 11: o.air = 1.0; ph.vel[b].y = maxf(ph.vel[b].y, 0) * .4 + 13.2; ph.vel[b] += Vector2(up_.x, 0) * 4 if g >= 0 else Vector2.ZERO; fx("act", [i, "jump"]); snd("jump")
		if o.stun <= 0 and p.hit[1] and o.cd <= 0:
			o.cd = .7; fx("act", [i, "punch"]); var hit := false; var d := Vector2(o.f, 0); ph.vel[b] += d * 3
			for e in ids: if e != i and pl[e].safe <= 0 and (ph.pos[pl[e].b] - ph.pos[b]).length() < 2.0 * maxf(1, kn("size")): ph.vel[pl[e].b] = (ph.pos[pl[e].b] - ph.pos[b]).normalized() * 9 + Vector2(0, 5); pl[e].stun = .45; pl[e].safe = .8; hit = true; fx("act", [e, "hurt"]); fx("burst", [v3(ph.pos[pl[e].b], .7), Color.WHITE, 6])
			snd("boing" if hit else "whoosh")
	ph.step(dt); thuds(dt, 5.0)
	for h: Array in ph.hits:
		var i := 0; var w: Variant = null
		for k in 2: if ph.tag[h[k]] is int: i = ph.tag[h[k]]; w = ph.tag[h[1 - k]]
		if i and w is String and w in HEAVY and h[3] > 8.5 and pl[i].safe <= 0:
			var o: Dictionary = pl[i]; o.stun = 1.1; o.safe = 2.2; var lost := mini(pts[i], 1); pts[i] -= lost; snd("clang", .8); fx("act", [i, "hurt"]); fx("shake", [.35]); fx("at", [v3(ph.pos[o.b]), ["Splat! -1", "Platt! -1"] if lost else ["Splat!", "Platt!"], Game.me.color(i)]); fx("burst", [v3(ph.pos[o.b], .8), UI.GOLD, 10])
	for b: int in pl.values().map(func(o: Dictionary) -> int: return o.b) + slots: if b >= 0 and ph.pos[b].length() > R + .5: ph.move_to(b, ph.pos[b].normalized() * 5); ph.vel[b] = Vector2.ZERO
	bub_t -= dt
	if bub_t <= 0 and bub.size() < 3 + ids.size() / 2: bub_t = rng.randf_range(.5, 1.1); bid += 1; var a := rng.randf() * TAU; bub.append([bid, Vector2.from_angle(a) * sqrt(rng.randf()) * 7.0 + Vector2(0, -.6), int(rng.randf() < .13), 9.0])
	for c: Array in bub.duplicate():
		c[3] -= dt; c[1] += Vector2(sin(time * 1.4 + c[0]) * .7, cos(time * 1.1 + c[0] * 2) * .4) * dt
		if c[3] < 0: bub.erase(c); continue
		for i in ids:
			if pl[i].stun <= 0 and ph.pos[pl[i].b].distance_to(c[1]) < rad() + .75: var n := 3 if c[2] else 1; pts[i] += n; bub.erase(c); snd("bubble" if n == 1 else "right", rng.randf_range(1.1, 1.3)); fx("at", [v3(c[1], .8), "+%d" % n, Game.me.color(i)]); fx("burst", [v3(c[1], .6), UI.GOLD if c[2] else Color("#cdeefa"), 8]); break
	pack()

func pack() -> void:
	S = {"d": pack_b(ids.map(func(i: int) -> int: return pl[i].b)), "a": snappedf(fposmod(ph.ang[drum], TAU), .001), "v": ids.map(func(i: int) -> Array: var o: Dictionary = pl[i]; return [ph.vel[o.b].snapped(Vector2.ONE * .1), int(o.f > 0) | int(o.stun > 0) << 1 | int(o.air > .1) << 2, pts[i]]), "c": bub.map(func(c: Array) -> Array: return [c[0], c[1].snapped(Vector2.ONE * .01), c[2]])}; send_slots()
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return "%d" % S.v[ids.find(id)][2] if S.has("v") else ""

func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; var q := ph.pos[o.b]; var best := Vector2(0, -8); var bd := INF
	for c: Array in bub: var d: float = absf(c[1].x - q.x) + maxf(0, c[1].y - q.y) * 1.3 + sin(id * 7.0 + c[0]) * 2 - c[2] * 4; if d < bd: bd = d; best = c[1]
	var dx := best.x - q.x; p.move = Vector2(clampf(dx * 1.2, -1, 1) if absf(dx) > .25 else 0.0, 0); var g := ph.gnd[o.b] >= 0
	if g and best.y > q.y + .8 and absf(dx) < 3.0 and rng.randf() < .12: p.tap(0)
	for s in slots: if s >= 0 and ph.tag[s] in HEAVY and ph.pos[s].distance_to(q) < 2.8 and ph.vel[s].length() > 5 and rng.randf() < .12: p.tap(0); p.move.x = signf(q.x - ph.pos[s].x)
	for e in ids: if e != id and ph.pos[pl[e].b].distance_to(q) < 1.8 and rng.randf() < .015: p.tap(1)

# ---------------------------------------------------------------- picture
func picture(kind: String, _s: int) -> Node3D: var n := Prop.node(kind); n.scale = Vector3.ONE * .9; return n
func build() -> void:
	Make.world(self, Color("#5a9fc4"), Color("#e6eef0"), dark(), Color("#fff1d6"), Vector3(-38, -24, 0), 0); camera(Vector3(0, .8, 33), Vector3(0, .7, 0), 38)
	var j := Junk.new(); var flat_ := Vector3(PI / 2, 0, 0); var W := Color("#8fc4ae")
	j.part(wedge(R + 1.1, 34, 0, TAU, 2.0, 64), W, Vector3(0, 0, 3.2), Vector3.ONE, flat_); j.part(wedge(R + .05, R + 1.35, 0, TAU, 1.4, 64), Color("#a9b8c2"), Vector3(0, 0, 3.7), Vector3.ONE, flat_); j.part(wedge(R + .3, R + 1.0, 0, TAU, .3, 64), Color("#cfdbe2"), Vector3(0, 0, 3.9), Vector3.ONE, flat_)
	j.box(Vector3(1.6, 4.2, 1.0), Color("#7d8c98"), Vector3(-R - 1.6, 0, 3.7), Vector3.ZERO, .3); j.box(Vector3(.8, 2.6, .9), Color("#d8e2e8"), Vector3(R + 1.7, 0, 4.0), Vector3.ZERO, .3)
	j.box(Vector3(7.6, 3.4, .5), Color("#2a9d90"), Vector3(14.9, 7.2, 3.5), Vector3.ZERO, .3); j.box(Vector3(6.6, 1.7, .5), Color("#16302e"), Vector3(14.9, 7.6, 3.65), Vector3.ZERO, .12)
	j.box(Vector3(6.8, 3.0, .6), Color("#dcd3bf"), Vector3(-14.9, 7.2, 3.4), Vector3.ZERO, .3); j.box(Vector3(3.2, .5, .5), Color("#b5a98f"), Vector3(-14.9, 6.6, 3.8), Vector3.ZERO, .2)
	for k in 3: j.tube(.55, .6, .5, [Color("#e8564a"), Color("#f2b134"), Color("#4a8fd0")][k], Vector3(12.9 + k * 2, 2.6, 3.5), flat_, 20); j.box(Vector3(2.0, .26, .3), Color("#d2c8b2"), Vector3(-14.9, 2.6 - k * .7, 3.25), Vector3.ZERO, .1)
	for k in 9: j.ball(.5 + k % 3 * .22, Color("#ffffff"), Vector3(-17.4 + k * .62, -8.2 + sin(k * 2.0) * .4, 3.7), Vector3(1, 1, .6)); j.ball(.45 + k % 2 * .3, Color("#ffffff"), Vector3(12.6 + k * .6, -8.6 + cos(k * 1.7) * .35, 3.7), Vector3(1, 1, .6))
	j.thing("soap", Vector3(-14.5, -7.6, 4.2), .2, 1.1); j.thing("sock", Vector3(15.5, -6.4, 4.6), 1.2, 1.0, 1); j.bake(self, .55)
	prog = Make.label(self, "", Vector3(14.9, 7.6, 3.95), 90, Color("#8ff0c8"), false); prog.outline_size = 0
	knob_n = Node3D.new(); knob_n.position = Vector3(14.9, -1.4, 3.4); add_child(knob_n); var kk := Junk.new(); kk.tube(1.5, 1.7, .8, Color("#dcd3bf"), Vector3.ZERO, flat_, 28); kk.box(Vector3(.3, 2.4, .5), Color("#ef6a2f"), Vector3(0, 0, .5), Vector3.ZERO, .12); kk.bake(knob_n)
	turn = Node3D.new(); add_child(turn); var t := Junk.new(); t.part(wedge(.05, R + .6, 0, TAU, .4, 64), Color("#8fa4b2"), Vector3(0, 0, -2.6), Vector3.ONE, flat_)
	for q in 4: for k in 6 + q * 6: var a := TAU * k / (6 + q * 6) + q * .2; t.tube(.24, .24, .06, Color("#5d7280"), Vector3(cos(a) * (1.9 + q * 1.9), sin(a) * (1.9 + q * 1.9), -2.57), flat_, 10)
	t.tube(1.0, 1.2, .4, Color("#b9c8d2"), Vector3(0, 0, -2.4), flat_, 24)
	for k in 32: var a := TAU * k / 32; t.box(Vector3(1.85, .3, 5.6), Color("#a8bac6") if k % 2 else Color("#9cb0bd"), Vector3(cos(a), sin(a), 0) * (R + .15), Vector3(0, 0, a + PI / 2), .03)
	for k in 3: var a := TAU * k / 3; t.box(Vector3(1.3, 1.0, 5.4), Color("#e8564a"), Vector3(cos(a), sin(a), 0) * (R - .45), Vector3(0, 0, a), .3)
	t.bake(turn, .4)
	for i in ids: var f := Fig.of(i); f.scale = Vector3.ONE * 1.2 * clampf(kn("size"), .7, 1.4); f.set_dark(dark()); add_child(f); figs[i] = f
	on_key("")
func on_key(_n: String) -> void: if prog and K.has("p"): prog.text = L.p(PROG[K.p][2])
func view(dt: float) -> void:
	show_slots(dt); turn.rotation.z = lerp_angle(turn.rotation.z, S.a, 1 - exp(-32 * dt)); knob_n.rotation.z = lerpf(knob_n.rotation.z, -K.p * .85, 1 - exp(-6 * dt))
	for n in ids.size():
		var i: int = ids[n]; var f: Fig = figs[i]; var v: Array = S.v[n]; var p := p_of(S.d, n); var q := Vector3(p.x, p.y - rad(), .3); f.position = q if f.position.distance_to(q) > 4 else f.position.lerp(q, 1 - exp(-30 * dt)); var tilt := clampf(p.x * .06, -.7, .7) if p.y < 0 and not v[1] & 4 else 0.0
		f.basis = Basis(Vector3.BACK, lerp_angle(f.get_meta("t", 0.0), tilt, .2)) * Basis(Vector3.UP, lerpf(f.get_meta("y", 0.0), .95 if v[1] & 1 else -.95, .2)); f.set_meta("t", lerp_angle(f.get_meta("t", 0.0), tilt, .2)); f.set_meta("y", lerpf(f.get_meta("y", 0.0), .95 if v[1] & 1 else -.95, .2)); f.scale = Vector3.ONE * 1.2 * clampf(kn("size"), .7, 1.4); f.vel = Vector3(v[0].x, 0, 0); f.air = v[1] & 4
		if Game.me.flow.phase == "play": f.mood = "stun" if v[1] & 2 else ""
	sync(bubs, S.c, bubble)
	for c: Array in S.c: var m: Node3D = bubs[c[0]]; m.position = m.position.lerp(v3(c[1], .3), 1 - exp(-14 * dt)); m.scale = m.scale.lerp(Vector3.ONE * (1 + sin(time * 5 + c[0]) * .05), 1 - exp(-10 * dt))
func bubble(c: Array) -> Node3D:
	var m := Node3D.new(); add_child(m); m.position = v3(c[1], .3); m.scale = Vector3.ONE * .1
	Make.add(m, Make.ball(.72), Make.mat(Color(1, .82, .2, .62) if c[2] else Color(.8, .94, 1, .5), .08)); Make.add(m, Make.ball(.15), Make.mat(Color.WHITE, .3, .5), Vector3(-.28, .32, .5))
	if c[2]: Make.add(m, Make.tube(.36, .36, .1), Make.mat(UI.GOLD, .3), Vector3.ZERO, Vector3.ONE, Vector3(PI / 2, 0, 0))
	return m
