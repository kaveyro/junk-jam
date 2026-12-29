extends Module
# Side view, x to the right, y up. K.p: platforms [x, y, half width, kind, phase]. Kinds: 0 board, 1 slides to and fro, 2 biscuit that breaks, 3 jelly that bounces.
const Junk = preload("res://kits/junk.gd")
const W := 9.5; const ROW := 2.7; const JUMP := 15.2; const G := 34.0; const RUN := 7.6
var pl := {}; var figs := {}
var gone := {}                  # platform -> time it broke
var step := {}                  # platform -> time somebody stepped on it
var milk := -7.0
var done := []; var life := {}
var cube := []; var cn := 0     # falling sugar: [n, x, y, wait]
var top := 0.0; var tv := 0.0; var first := -1.0
var pn := []; var fn := {}; var surf: Node3D; var foam: MultiMesh; var cy := 4.0; var cz := 24.0
func setup() -> void:
	var a := [[0.0, 0.0, 9.0, 0, 0.0]]; var x := rng.randf_range(-4, 4); var rows := 28
	for i in range(1, rows + 1):
		var y := i * ROW; var h := i / float(rows); x = clampf(x + rng.randf_range(2.2, 4.8) * (1 if rng.randf() < .5 else -1), -7, 7); var got := [x]
		var kind: int = 0 if i < 3 else [0, 0, 1, 2, 2, 3][rng.randi() % 6] if i % 5 else 0; a.append([x, y + rng.randf_range(-.2, .2), rng.randf_range(1.5, 2.1) - h * .35 + (.5 if kind == 3 else 0.0), kind, rng.randf() * TAU])
		for k in 2 + int(ids.size() > 4 and i < 14):
			var q := rng.randf_range(-7.6, 7.6); if got.any(func(v: float) -> bool: return absf(v - q) < 4.3): continue
			got.append(q); a.append([q, y + rng.randf_range(-.4, .4), rng.randf_range(1.2, 1.8) - h * .3, [0, 1, 2, 3, 0][rng.randi() % 5], rng.randf() * TAU])
	top = (rows + 1) * ROW + .3; a.append([0.0, top, 8.0, 0, 0.0]); K = {"p": a, "t": top}
	for k in ids.size(): life[ids[k]] = 3; put(ids[k], Vector2((k - (ids.size() - 1) / 2.0) * 1.7, 0))
	snap()
func put(i: int, p: Vector2) -> void: pl[i] = {"p": p, "v": Vector2.ZERO, "f": 1.0, "g": true, "stun": 0.0, "safe": 0.0, "cd": 0.0, "on": true, "pull": 0.0, "to": p, "best": 0.0, "coy": 0.0, "in": -1}
func rad() -> float: return .5 * kn("size")
func px(q: Array, t: float) -> float: return q[0] + (sin(t * 1.1 + q[4]) * 2.0 if q[3] == 1 else 0.0)
func solid(k: int) -> bool: return not gone.has(k)
func tick(dt: float) -> void:
	var P: Array = K.p; var lead := 0.0; var act := ids.filter(func(i: int) -> bool: return pl[i].on and not i in done)
	for i in act: lead = maxf(lead, pl[i].p.y)
	if time > 2.0: milk += dt * (lerpf(.8, 2.2, clampf(time / 50, 0, 1)) + clampf((lead - milk - 17) * .35, 0, 1.3)) * kn("speed")
	milk = minf(milk, top - 1.0)
	for k in step.keys(): if time - step[k] > .55: gone[k] = time; step.erase(k); fx("crumb", [k]); snd("crack")
	for k in gone.keys(): if time - gone[k] > 4.0: gone.erase(k)
	for i in act:
		var o: Dictionary = pl[i]; var p := pad(i)
		for s: String in ["stun", "safe", "cd", "coy"]: o[s] = maxf(0, o[s] - dt)
		if o.pull > 0:                                             # hands on the edge, pull yourself up
			o.pull -= dt; o.p = (o.p as Vector2).move_toward(o.to, dt * 9); o.v = Vector2.ZERO
			if o.pull <= 0 or o.p == o.to: o.pull = 0.0; o.p = o.to; o.v = Vector2(0, 1)
			continue
		var free_: bool = o.stun <= 0; o.v.x = move_toward(o.v.x, p.move.x * RUN * kn("speed") if free_ else 0.0, dt * ((70.0 if o.g else 34.0) * (kn("fric") if o.g else 1.0) if free_ else 6.0)); o.v.y = maxf(o.v.y - dt * G * kn("grav"), -22)
		if free_ and p.move.x: o.f = signf(p.move.x)
		if p.hit[0]: o["want"] = time + .12
		if free_ and o.get("want", 0.0) > time and o.coy > 0: o.v.y = JUMP * (1.0 if kn("grav") == 1 else .72); o.g = false; o.coy = 0.0; o["want"] = 0.0; fx("act", [i, "jump"]); snd("jump")
		if free_ and p.hit[1] and o.cd <= 0: hit(i)
		var old: Vector2 = o.p; o.p += o.v * dt; o.g = false; o["in"] = -1
		for k in P.size():
			var q: Array = P[k]; if absf(q[1] - o.p.y) > 2.2 or not solid(k): continue
			var x := px(q, time); var d: float = o.p.x - x
			if absf(d) < q[2] + rad() * .45 and old.y >= q[1] - .02 and o.p.y <= q[1] and o.v.y <= 0 and not (p.move.y > .7 and k > 0 and k < P.size() - 1 and free_):
				o.p.y = q[1]
				if q[3] == 3: o.v.y = 20.0 * (1.0 if kn("grav") == 1 else .72); fx("jelly", [k]); fx("act", [i, "jump"]); snd("pop", .7); o.stun = 0.0; break
				if o.v.y < -9: fx("act", [i, "land"])
				o.v.y = 0; o.g = true; o.coy = .1; o["in"] = k; o.best = maxf(o.best, q[1])
				if q[3] == 1: o.p.x += px(q, time) - px(q, time - dt)
				if q[3] == 2 and not step.has(k): step[k] = time; fx("shiver", [k])
				if k == P.size() - 1: reach(i); break
			elif free_ and o.v.y < 5 and q[3] != 3 and q[1] - o.p.y > .15 and q[1] - o.p.y < 1.35 and absf(d) > q[2] - .1 and absf(d) < q[2] + .85 and p.move.x * d < 0 and p.move.y < .5: o.pull = .22; o.to = Vector2(x + signf(d) * (q[2] - .35), q[1]); fx("act", [i, "jump"]); snd("step"); break
		if absf(o.p.x) > W: o.p.x = signf(o.p.x) * W; o.v.x = 0
		if o.p.y < milk - .2 and not i in done:
			life[i] -= 1; snd("splash"); fx("burst", [Vector3(o.p.x, milk + .3, 0), Color("#f4ecda"), 26]); fx("shake", [.25])
			if life[i] <= 0: o.on = false; o["out"] = time; fx("say", [[Game.me.nm(i) + " is cocoa!", Game.me.nm(i) + " ist Kakao!"], Game.me.color(i)])
			else: milk -= 1.0; o.p.y = milk + 1; o.v = Vector2(-o.p.x * .5, 27 * (1.0 if kn("grav") == 1 else .66)); o.stun = .5; o.safe = 1.5; fx("at", [Vector3(o.p.x, milk + 1, 0), "♥ −1", Game.me.color(i)])
	for x in act.size(): for y in range(x + 1, act.size()):
		var u: Dictionary = pl[act[x]]; var w: Dictionary = pl[act[y]]; var d: Vector2 = w.p - u.p
		if absf(d.y) < 1.1 and absf(d.x) < rad() * 1.5 and u.g == w.g: var s := signf(d.x) if d.x else 1.0; u.p.x -= s * dt * 2.5; w.p.x += s * dt * 2.5
	sugar(dt, lead); snap(); act = ids.filter(func(i: int) -> bool: return pl[i].on and not i in done)
	if first < 0 and done: first = time; limit = minf(limit, time + 15)
	if act.is_empty() or act.size() == 1 and ids.size() - done.size() - 1 >= 1 and done.is_empty() and ids.size() > 2: over = true
	if act.size() <= 1 and done.size() > 0 and ids.size() > 1: over = over or act.is_empty() or done.size() >= ids.size() - 1
func reach(i: int) -> void: done.append(i); snd("right"); snd("win" if done.size() == 1 else "ding"); fx("say", ["%d. %s" % [done.size(), Game.me.nm(i)], Game.me.color(i)]); fx("burst", [Vector3(pl[i].p.x, top + 1, 0), Game.me.color(i), 30]); pl[i].p = Vector2((done.size() - 4.5) * 1.6, top); pl[i].v = Vector2.ZERO
func hit(i: int) -> void:
	var o: Dictionary = pl[i]; o.cd = .55; fx("act", [i, "punch"]); var got := false
	for e in ids:
		if e == i or not pl[e].on or pl[e].safe > 0 or e in done: continue
		var q: Vector2 = pl[e].p - o.p
		if absf(q.y) < 1.3 and q.x * o.f > -.3 and absf(q.x) < 1.9 * kn("size"): pl[e].v = Vector2(o.f * 12, 5.5); pl[e].stun = .32; pl[e].safe = .7; pl[e].pull = 0.0; got = true; fx("act", [e, "hurt"]); fx("burst", [Vector3(pl[e].p.x, pl[e].p.y + 1, .5), UI.GOLD, 8])
	snd("hit" if got else "whoosh")
func sugar(dt: float, lead: float) -> void:
	if time > 12 and rng.randf() < dt * lerpf(.18, .6, clampf(time / 60, 0, 1)) and lead < top - 9: cn += 1; cube.append([cn, rng.randf_range(-7, 7), lead + 8.5, 1.1]); snd("beep", .8)
	for c in cube.duplicate():
		if c[3] > 0: c[3] -= dt; continue
		c[2] -= dt * 13 * kn("speed")
		for i in ids: var o: Dictionary = pl[i]; if o.on and o.safe <= 0 and not i in done and absf(o.p.x - c[1]) < .75 + rad() and absf(o.p.y + .8 - c[2]) < 1.3: o.v = Vector2(signf(o.p.x - c[1]) * 6, -3); o.stun = .4; o.safe = 1.0; o.pull = 0.0; fx("act", [i, "hurt"]); snd("hit", .7); fx("burst", [Vector3(c[1], c[2], .5), Color.WHITE, 14]); c[2] = -99
		if c[2] < milk: cube.erase(c)
func snap() -> void:
	var d := {}
	for i in pl: var o: Dictionary = pl[i]; d[i] = [o.p, o.v, o.f, int(o.on) | int(o.g) << 1 | int(o.stun > 0) << 2 | int(o.safe > 0) << 3 | int(o.pull > 0) << 4]
	S = {"p": d, "m": milk, "x": gone.keys(), "l": life, "d": done, "c": cube.map(func(c: Array) -> Array: return [c[0], c[1], c[2], c[3] > 0])}
func rank() -> Array: return rank_by(func(i: int) -> float: return 10000.0 - done.find(i) if i in done else 5000.0 + pl[i].best if pl[i].on else pl[i].get("out", 0.0) + pl[i].best * .01)
func chip(id: int) -> String: return "" if not S.has("l") else "%d." % (S.d.find(id) + 1) if id in S.d else "✕" if S.l[id] <= 0 else "♥".repeat(S.l[id])

func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; p.move = Vector2.ZERO
	if id in done or not o.on: return
	var P: Array = K.p; var g := G * kn("grav"); var v := JUMP * (1.0 if kn("grav") == 1 else .72)
	if time > o.get("think", 0.0) or o["in"] >= 0 and o.get("goal", 0) == o["in"]:
		o["think"] = time + rng.randf_range(.5, .9); var best_ := -1; var bs := INF
		for k in P.size():
			var q: Array = P[k]; var dy: float = q[1] - o.p.y; if dy < .4 or dy > v * v / 2 / g + .9 or not solid(k) or step.has(k): continue
			var dx := maxf(0, absf(px(q, time + .4) - o.p.x) - q[2]); if dx > 5.0: continue
			var s := dx * 1.0 - dy * .9 + rng.randf() * 2.2 - (2.0 if q[3] == 3 else 0.0) + (absf(q[0]) * .06)
			if s < bs: bs = s; best_ = k
		o["goal"] = best_
	var t: int = o.get("goal", -1)
	if t < 0:
		p.move.x = signf(sin(time * .8 + id)); if o.g and rng.randf() < .03: p.tap(0)
	else:
		var q: Array = P[t]; var x := px(q, time + .25); var d: float = x - o.p.x; var need: float = maxf(0, absf(d) - q[2]); var dy: float = q[1] - o.p.y
		p.move.x = clampf(d * 1.3, -1, 1) if absf(d) > .3 else 0.0
		if o.coy > 0 and need < 3.6 and rng.randf() < .1 and dy > .3: p.tap(0)
		if not o.g and o.v.y < 0 and dy > 1.6: o["think"] = 0.0
	for e in ids: if e != id and pl[e].on and not e in done and (pl[e].p - o.p).length() < 1.5 and rng.randf() < .012: p.move.x = signf(pl[e].p.x - o.p.x); p.tap(1)

# ---------------------------------------------------------------- picture: a kitchen wall with shelves, below the milk
func build() -> void:
	top = K.t; Make.world(self, Color("#d98a52"), Color("#f3dcae"), knob.has("dark"), Color("#fff1d6"), Vector3(-38, -28, 0), 0); camera(Vector3(0, 6, 25), Vector3(0, 5.4, 0), 40)
	Make.add(self, Make.round_box(Vector3(60, top + 40, .5), .05), Course.pattern("check", Color("#4f8f8a"), Color("#488580"), .25, false, .3), Vector3(0, top / 2, -3.4))
	for y in range(0, int(top) + 12, 9): Make.box(self, Vector3(60, .25, .2), Color("#e2c48c"), Vector3(0, y - .4, -3.1), .05)
	var jk := Junk.new(); var r := RandomNumberGenerator.new(); r.seed = int(top) + K.p.size()
	for k in int(top / 4.6):                                      # shelves at both sides
		for s: float in [-1.0, 1.0]:
			var y := k * 4.6 + (1.6 if s > 0 else 0.0); var x := s * 14.2; jk.base = Transform3D(); jk.box(Vector3(7, .35, 3), Color("#8a5a35"), Vector3(x, y, -1.6)); jk.box(Vector3(.3, 1.2, 2.2), Color("#6b432b"), Vector3(x - s * 2.6, y - .7, -2.0))
			for n in 2: jk.thing(Junk.KITCHEN[r.randi() % 8], Vector3(x - 1.4 + n * 2.7, y + .15, -1.7), r.randf() * TAU, r.randf_range(.6, .8), r.randi() % 7)
		if k % 5 == 4: jk.bake(self); jk = Junk.new()
	jk.bake(self)
	for k in K.p.size(): pn.append(board_(K.p[k], k))
	var ban := Make.box(self, Vector3(9, 1.7, .4), Color("#cf4433"), Vector3(0, top + 5.6, -1.5), .2); Make.label(ban, L.t("TOP SHELF", "GANZ OBEN"), Vector3(0, 0, .25), 110, UI.CREAM, false); for x: float in [-7.4, 7.4]: Make.add(self, Make.tube(.2, .25, 6), Course.pattern("tape", Color("#cf4433"), Color("#eadfc6"), .5, true), Vector3(x, top + 3, -1))
	surf = Node3D.new(); add_child(surf); Make.box(surf, Vector3(60, 30, 7), Color("#efe5d0"), Vector3(0, -15.3, 0), .3, .25)
	foam = MultiMesh.new(); foam.transform_format = MultiMesh.TRANSFORM_3D; foam.mesh = Make.ball(1.0); foam.instance_count = 70; var mi := MultiMeshInstance3D.new(); mi.multimesh = foam; mi.material_override = Make.mat(Color("#f3ead8"), .3); surf.add_child(mi)
	for i in ids: var f := Fig.of(i); f.scale = Vector3.ONE * 1.3 * kn("size"); f.set_dark(knob.has("dark")); add_child(f); figs[i] = f; f.position = Vector3(S.p[i][0].x, S.p[i][0].y, 0)
func board_(q: Array, k: int) -> Node3D:
	var n := Node3D.new(); n.position = Vector3(q[0], q[1], 0); add_child(n); var w: float = q[2] * 2
	if k == 0 or k == K.p.size() - 1: Make.add(n, Make.round_box(Vector3(w + 1, .6, 3.6), .15), Course.pattern("planks", Color("#7a4a2a"), Color("#b0763f"), .3, true), Vector3(0, -.3, 0)); return n
	match int(q[3]):
		0: Make.add(n, Make.round_box(Vector3(w, .4, 2.4), .12), Make.mat(Color("#b0763f"), .5), Vector3(0, -.2, 0)); Make.box(n, Vector3(w + .1, .14, 2.5), [UI.GOLD, Color("#cf4433"), Color("#5c9e57")][k % 3], Vector3(0, -.05, 0), .06)
		1: 
			Make.add(n, Make.round_box(Vector3(w, .5, 2.4), .24), Course.pattern("tape", Color("#2f6fa8"), Color("#e9e2d2"), .5, true, .4), Vector3(0, -.25, 0)); Make.box(self, Vector3(w + 4.2, .14, .14), Color("#a9b0b6"), Vector3(q[0], q[1] - .3, -2.2), .05, .2)
		2: Make.add(n, Make.tube(1, 1, .42, 24), Make.mat(Color("#c98f4e"), .8), Vector3(0, -.21, 0), Vector3(q[2], 1, 1.25)); for j in 6: Make.add(n, Make.ball(.16), Make.mat(Color("#5a3420")), Vector3(cos(j * 2.4) * q[2] * .7, 0, sin(j * 2.4) * .8), Vector3(1, .5, 1))
		3: Make.add(n, Make.round_box(Vector3(w, .95, 2.4), .4), Make.mat(Color(.85, .2, .35, .82), .05), Vector3(0, -.42, 0)); Make.add(n, Make.tube(q[2] * 1.05, q[2] * .8, .16, 24), Make.mat(Color("#e9e2d2")), Vector3(0, -.95, 0), Vector3(1, 1, 1.3 / q[2]))
	return n
func on_fx(n: String, a: Array) -> void:
	match n:
		"act": if figs.has(a[0]): figs[a[0]].act(a[1])
		"jelly": pn[a[0]].scale.y = .4
		"shiver": var b: Node3D = pn[a[0]]; var t := b.create_tween(); for k in 8: t.tween_property(b, "rotation:z", .06 if k % 2 else -.06, .06)
		"crumb": FX.burst(self, pn[a[0]].position, Color("#c98f4e"), 16)
func view(dt: float) -> void:
	tv = time if absf(tv + dt - time) > .2 or Game.me.flow.phase != "play" else lerpf(tv + dt, time, .15); var k := 1 - exp(-24 * dt); var hi := -INF; var lo := INF
	for i in S.p:
		var a: Array = S.p[i]; var f: Fig = figs[i]; var fl: int = a[3]; var q := Vector3(a[0].x, a[0].y, .2); f.visible = fl & 1 and (not fl & 8 or fmod(tv, .2) < .13)
		f.position = f.position.lerp(q + Vector3(a[1].x, a[1].y, 0) * .02, k) if f.position.distance_to(q) < 5 else q; f.rotation.y = lerp_angle(f.rotation.y, 0.0 if i in S.d else PI if fl & 16 else a[2] * 1.1, k * .7); f.vel = Vector3(a[1].x, 0, 0); f.air = not fl & 2 and not i in S.d; f.mood = "cheer" if i in S.d else "carry" if fl & 16 else "stun" if fl & 4 else ""
		if fl & 1 and not i in S.d: hi = maxf(hi, a[0].y); lo = minf(lo, a[0].y)
	for j in pn.size():
		var n: Node3D = pn[j]; n.visible = not j in S.x and absf(n.position.y - cy) < 22; if K.p[j][3] == 1: n.position.x = px(K.p[j], tv)
		n.scale.y = lerpf(n.scale.y, 1, 1 - exp(-9 * dt))
	if hi == -INF: hi = top; lo = top
	surf.position.y = lerpf(surf.position.y, S.m, 1 - exp(-10 * dt)); var low := maxf(surf.position.y - 1.2, hi - 17.5); var up := hi + 5.5; cy = lerpf(cy, (low + up) / 2, 1 - exp(-4 * dt)); cz = lerpf(cz, clampf((up - low) / .72, 19, 32), 1 - exp(-2 * dt)); _home.origin = Vector3(0, cy + 1.2, cz)
	for j in foam.instance_count: var u := fposmod(j * .618, 1.0); var s := .35 + .9 * fposmod(j * .377, 1.0); var ph := tv * (1.2 + u) + j; foam.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3(s, s * (.6 + .4 * sin(ph)), s)), Vector3((fposmod(j * .7548, 1.0) - .5) * 36, -.35 + sin(ph) * .3, (j % 4) * 1.2 - 1.6)))
	sync(fn, S.c, func(c: Array) -> Node3D: var b := Make.box(self, Vector3(1.3, 1.3, 1.3), Color("#f0ece2"), Vector3(c[1], c[2], .2), .12); Make.label(b, "!", Vector3(0, -1.6, 0), 130, Color("#ff5a3a")); return b)
	for c in S.c: var b: Node3D = fn[c[0]]; b.get_child(0).visible = c[3] and fmod(tv, .3) < .2; b.position = b.position.lerp(Vector3(c[1], c[2], .2), k); b.rotation.z += dt * (0.0 if c[3] else 4.0)
