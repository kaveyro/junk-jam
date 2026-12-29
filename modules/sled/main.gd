extends Arena
# Downhill race. s = metres down the hill (z = -s), u = metres beside the middle of the track. The track is a channel with banks.
const SEC := 44.0; const S0 := 40.0; const MANY := 18; const HALF := 5.6; const GOAL := S0 + SEC * MANY
const FLIP := .62                    # seconds
var plan := []; var obs := []; var bend := 0.0
var sp := {}; var turn := {}; var done := []; var last_ := {}; var best := {}; var end_ := 999.0
var tv := 0.0; var cs := 0.0; var cy := 0.0; var mv := []; var tray := {}; var ox := {}; var spray := {}; var cubes := {}; var eaten := {}

# ---- the hill, the same on every computer
func cx(s: float) -> float: var k := smoothstep(10, 60, s) * (1 - smoothstep(GOAL - 40, GOAL, s)); return k * (8.0 * sin(s * .021 + bend) + 3.2 * sin(s * .046 + bend * 2))
func hill(s: float) -> float: return -.2 * s - 1.6 * sin(s * .055) * smoothstep(0, 40, s) * (1 - smoothstep(GOAL - 30, GOAL, s))
func bank(u: float) -> float: var a := maxf(0, absf(u) - HALF); return a * a * .2 if a < 4 else 3.2 + (a - 4) * .5
func layout(p: Array) -> void:                    # obs[section] = [[kind, s, u, half width, length, height], ...]
	plan = p; obs.clear()
	for k in p.size():
		var a := []; var s: float = S0 + k * SEC; var g := RandomNumberGenerator.new(); g.seed = p[k][1]; var m := 1.0 if p[k][1] % 2 else -1.0
		match p[k][0]:
			"trees":
				for j in 5: a.append(["tree", s + 5 + j * 7.4, (j % 2 * 2 - 1) * m * g.randf_range(.4, 4.2), .8, 0.0, 0.0])
			"ramp": a.append(["ramp", s + 8, -2.4 * m, 2.6, 9.0, 2.7]); a.append(["tree", s + 12, 3.6 * m, .8, 0.0, 0.0]); a.append(["glaze", s + 34, -2.4 * m, 1.6, 7.0, 0.0])
			"fork":
				a.append(["loaf", s + 7, 1.6 * m, .8, 27.0, 1.5]); for j in 3: a.append(["glaze", s + 10 + j * 8, 3.9 * m, 1.1, 5.0, 0.0]); a.append(["cube", s + 14 + j * 8, 3.9 * m, .7, 0.0, 0.0])
				for j in 3: a.append(["tree", s + 11 + j * 9, -3.4 * m + (j % 2) * 2.3 * m, .8, 0.0, 0.0])
			"crack": a.append(["ramp", s + 8, 0.0, 9.0, 7.0, 1.9]); a.append(["crack", s + 15, 0.0, 9.6, 7.5, 0.0]); a.append(["cube", s + 34, 2.0 * m, .7, 0.0, 0.0]); a.append(["cube", s + 34, .2 * m, .7, 0.0, 0.0])
			"donut": for j in 4: a.append(["donut", s + 7 + j * 9.5, 0.0, 1.0, float(j + p[k][1] % 7), 0.0])
			"moguls": for j in 3: a.append(["ramp", s + 5 + j * 12, 0.0, 9.0, 5.0, 1.0]); a.append(["tree", s + 14 + j * 12, (j - 1) * 3.4 * m, .8, 0.0, 0.0])
			"glaze": for j in 5: a.append(["glaze", s + 4 + j * 8, sin(j * 1.5 + p[k][1]) * 3.8, 1.3, 5.0, 0.0]); a.append(["cube", s + 6 + j * 8, sin(j * 1.5 + p[k][1] + 1.7) * 3.8, .7, 0.0, 0.0])
		obs.append(a)
func sec(s: float) -> Array: var k := floori((s - S0) / SEC); return obs[k] if k >= 0 and k < obs.size() else []
func height(s: float, u: float) -> float:         # without cracks
	var h := hill(s) + bank(u)
	for o in sec(s): if o[0] == "ramp" and s >= o[1] and s < o[1] + o[4] and absf(u - o[2]) < o[3]: var t: float = (s - o[1]) / o[4]; h += o[5] * t * t * (3 - 2 * t) if o[4] > 5 else o[5] * sin(t * PI)
	return h
func ground(s: float, u: float) -> float:
	for o in sec(s): if o[0] == "crack" and s > o[1] and s < o[1] + o[4]: return -INF
	return height(s, u)
static func donut_u(o: Array, t: float) -> float: return sin(t * 1.15 + o[4] * 1.7) * 5.0

func setup() -> void:
	fence = false; bend = rng.randf() * TAU; var a := ["trees", "ramp", "fork", "crack", "donut", "moguls", "glaze"]; var p := []; var pool := []
	while p.size() < MANY:
		if pool.is_empty(): pool = a.duplicate(); pool.shuffle()
		if p and p[-1][0] == pool[-1]: pool.push_front(pool.pop_back())
		p.append([pool.pop_back(), rng.randi() % 1000])
	K = {"p": p, "b": bend}; touch(); layout(p)
	for k in ids.size(): var i: int = ids[k]; var u := (k % 4 - 1.5) * 2.6; var s := 7.0 - (k / 4) * 3.4; add_pl(i, Vector3(cx(s) + u, height(s, u), -s), PI); sp[i] = 0.0; turn[i] = 0.0; best[i] = s; last_[i] = 0; pl[i]["bo"] = 0.0
	snap()
func at(i: int) -> Vector2: var s: float = -pl[i].p.z; return Vector2(s, pl[i].p.x - cx(s))
func tick(dt: float) -> void:
	var run := ids.filter(func(i: int) -> bool: return not i in done); var a := run.map(func(i: int) -> float: return -pl[i].p.z); a.sort()
	var lead: float = a[-1] if a else 0.0; var mid: float = a[a.size() / 2] if a else 0.0
	for i in run:
		ride(i, dt, lead)
		var s: float = -pl[i].p.z; best[i] = maxf(best[i], s)
		if s > GOAL: finish(i)
		elif s < mid - 42: put(i, mid - 20); fx("at", [pl[i].p, ["Taxi!", "Taxi!"], UI.GOLD]); snd("boost")
	run = run.filter(func(i: int) -> bool: return not i in done)
	for x in run: for y in run: if x < y: crash(x, y)
	if done and end_ > 900: end_ = time + 14
	if run.is_empty() or time > end_: over = true
	snap()
func put(i: int, s: float) -> void: var o: Dictionary = pl[i]; o.p = Vector3(cx(s), height(s, 0) + 2, -s); o.v = Vector3(0, 0, -9); sp[i] = 9.0; o.air = true; o.safe = 1.3; o.stun = 0.0; turn[i] = 0.0
func ride(i: int, dt: float, lead: float) -> void:
	var o: Dictionary = pl[i]; var p := pad(i); var c := at(i); var g := ground(c.x, c.y); var ok: bool = o.stun <= 0
	o.cd = maxf(0, o.cd - dt); o.stun = maxf(0, o.stun - dt); o.safe = maxf(0, o.safe - dt); o.bo = maxf(0, o.bo - dt * 6)
	var far := lead - c.x; var full: float = (16.0 + (2.6 * maxf(0, -p.move.y) - 7.0 * maxf(0, p.move.y) if ok else -9.0) + clampf(far * .11, 0, 4.0)) * kn("speed") + o.bo; var side := p.move.x if ok else 0.0
	if not o.air:
		sp[i] = move_toward(sp[i], full, (8.0 if sp[i] < full else 11.0) * dt); var assist := (cx(c.x + 1) - cx(c.x)) * float(sp[i]) * .75
		o.v.x = move_toward(o.v.x, side * (9.0 - 2.0 * maxf(0, -p.move.y)) + assist - signf(c.y) * maxf(0, absf(c.y) - HALF) * 5.0, 42 * dt * (.45 + .55 * kn("fric")))
		if p.hit[0] and ok: o.v.y = maxf(o.v.y, 0) + 8.0; o.air = true; fx("act", [i, "jump"]); snd("jump")
	else:
		o.v.x = move_toward(o.v.x, side * 8.0, 16 * dt); o.v.y -= 25 * kn("grav") * dt
		if p.hit[0] and ok and turn[i] == 0: turn[i] = .001; snd("whoosh", 1.2)
		if turn[i] > 0: turn[i] += dt / FLIP; if turn[i] >= 1: turn[i] = 0.0; last_[i] += 1; snd("ding", 1.0 + .2 * last_[i])
	if p.hit[1] and ok and o.cd <= 0: ram(i)
	var s1: float = c.x + sp[i] * dt; var u1: float = o.p.x + o.v.x * dt - cx(s1); u1 = clampf(u1, -9.4, 9.4); var g1 := ground(s1, u1); o.p.x = cx(s1) + u1; o.p.z = -s1; o.v.z = -sp[i]
	if o.air:
		o.p.y += o.v.y * dt
		if o.p.y <= g1 and o.p.y > g1 - 2.5:
			o.p.y = g1; o.air = false
			if turn[i] > 0: spill(i, .9); fx("at", [o.p, ["Ouch!", "Autsch!"], Game.me.color(i)])
			elif last_[i] > 0: o.bo = minf(11, 4.5 + 3 * last_[i]); fx("at", [o.p, [["Flip!", "Salto!"], ["Double flip!", "Doppelsalto!"], ["Triple flip!", "Dreifachsalto!"]][mini(last_[i], 3) - 1], UI.GOLD]); snd("boost"); fx("puff", [i, 14])
			elif o.v.y < -9: fx("puff", [i, 8]); snd("step")
			turn[i] = 0.0; last_[i] = 0; o.v.y = 0
		elif g1 > -INF and o.p.y < g1 - 2.5 or o.p.y < hill(s1) - 9: gone(i, s1)
	elif g1 == -INF: o.air = true; o.v.y = maxf(o.v.y, 0)
	else:
		var up: float = (g1 - o.p.y) / dt
		if up < o.v.y - 25 * kn("grav") * dt - 1.2 and o.v.y > 1.5:
			o.air = true; o.p.y += o.v.y * dt; if o.v.y > 4: snd("whoosh", .8)          # off the edge of a ramp
		else: o.p.y = g1; o.v.y = clampf(up, -12, 11)
	things(i, o, s1, u1)
func gone(i: int, s: float) -> void:
	var to := s
	for o in sec(s): if o[0] == "crack": to = o[1] + o[4] + 2.5
	fx("puff", [i, 16]); snd("fall"); put(i, to); pl[i].v.z = -5.0; sp[i] = 5.0
func spill(i: int, t: float) -> void: var o: Dictionary = pl[i]; o.stun = t; o.safe = t + .5; sp[i] *= .35; o.bo = 0.0; turn[i] = 0.0; last_[i] = 0; fx("act", [i, "hurt"]); fx("puff", [i, 14]); snd("hit")
func things(i: int, o: Dictionary, s: float, u: float) -> void:
	var r := .55 * kn("size")
	for q in sec(s):
		var y: float = o.p.y - height(s, u)
		match q[0]:
			"tree", "donut":
				var d := Vector2(u - (q[2] if q[0] == "tree" else donut_u(q, time)), s - q[1])
				if d.length() < q[3] + r and y < 2.4 and o.safe <= 0: o.v.x = signf(d.x if d.x else 1.0) * 7; spill(i, .75); fx("shakeit", [obs.find(sec(s)), sec(s).find(q)]); fx("shake", [.2])
			"cube":
				var id := "%d" % int(q[1] * 10 + q[2]); if not eaten.has(id) and Vector2(u - q[2], s - q[1]).length() < q[3] + r + .2 and y < 1.5: eaten[id] = 1; sp[i] *= .8; fx("cube", [id]); snd("crack")
			"glaze": if absf(u - q[2]) < q[3] + .3 and s > q[1] and s < q[1] + q[4] and y < .3: if o.bo < 5: snd("boost", 1.3); fx("puff", [i, 5])
			"loaf":
				var du: float = u - q[2]; if absf(du) < q[3] + r and s > q[1] - .5 and s < q[1] + q[4] and y < q[5]:
					if s < q[1] + .4 and o.safe <= 0 and absf(du) < q[3]: spill(i, .7)
					o.p.x += (signf(du if du else 1.0) * (q[3] + r) - du); if o.v.x * du < 0: o.v.x *= -.4
		if q[0] == "glaze" and absf(u - q[2]) < q[3] + .3 and s > q[1] and s < q[1] + q[4] and y < .3: o.bo = maxf(o.bo, 6.5); sp[i] = maxf(sp[i], 17)
func ram(i: int) -> void:
	var o: Dictionary = pl[i]; o.cd = .8; fx("act", [i, "punch"]); var e := 0; var bd := 3.0
	for j in ids: if j != i and not j in done and pl[j].safe <= 0: var d: float = (pl[j].p - o.p).length(); if d < bd: bd = d; e = j
	if e == 0: snd("whoosh"); return
	var m := signf(pl[e].p.x - o.p.x); m = m if m else 1.0; pl[e].v.x = m * 13; pl[e].v.y = 5; pl[e].air = true; pl[e].stun = .35; pl[e].safe = .6; sp[e] *= .82; o.v.x -= m * 3; fx("act", [e, "hurt"]); fx("burst", [(o.p + pl[e].p) / 2 + Vector3.UP, UI.GOLD, 10]); snd("kick")
func crash(x: int, y: int) -> void:
	var u: Dictionary = pl[x]; var w: Dictionary = pl[y]; var d: Vector3 = w.p - u.p; var m := 1.15 * kn("size")
	if absf(d.y) > 1.2 or Vector2(d.x, d.z).length() >= m: return
	var k := (m - Vector2(d.x, d.z).length()) / 2; var h := signf(d.x) if absf(d.x) > .05 else 1.0; u.p.x -= h * k; w.p.x += h * k; var t: float = (u.v.x - w.v.x) * h
	if t > 0: u.v.x -= h * t; w.v.x += h * t; if t > 4: snd("tick", .7)
	if absf(d.z) > .5: var f := x if d.z < 0 else y; var b := y if f == x else x; if sp[b] > sp[f]: var q: float = sp[b]; sp[b] = lerpf(q, sp[f], .5); sp[f] = lerpf(sp[f], q, .6)
func finish(i: int) -> void:
	done.append(i); var n := done.size() - 1; var o: Dictionary = pl[i]; snd("win" if n == 0 else "right"); fx("say", ["%d. %s" % [n + 1, Game.me.nm(i)], Game.me.color(i)]); fx("fin", [i])
	o.p = Vector3([0.0, -2.6, 2.6, -5.0, 5.0, -3.9, 3.9, 0.0][n], hill(GOAL) + [1.8, 1.2, .8, 0.0, 0.0, 0.0, 0.0, 0.0][n], -GOAL - 9.0 + (2.2 if n > 4 else 0.0)); o.v = Vector3.ZERO; o.f = 0.0; o.air = false; o.stun = 0.0; o.safe = 0.0; turn[i] = 0.0
func snap() -> void:
	for i in ids: if not i in done: pl[i].f = PI - clampf(pl[i].v.x * .07, -.8, .8)
	S = {"d": done, "t": turn, "h": ids.map(func(i: int) -> float: return snappedf(pl[i].v.y, .1)), "b": ids.map(func(i: int) -> int: return int(pl[i].bo > 1))}; pack()
func rank() -> Array: var a := ids.filter(func(i: int) -> bool: return not i in done); a.sort_custom(func(x: int, y: int) -> bool: return best[x] > best[y]); return (done + a).map(func(i: int) -> Array: return [i])
func chip(id: int) -> String: return "" if not S.has("d") else "%d." % (S.d.find(id) + 1) if id in S.d else "%d%%" % clampi(roundi(-S.p[id][0].z / GOAL * 100), 0, 99)

func bot(id: int, p: Pad, _dt: float) -> void:
	p.move = Vector2.ZERO; if id in done: return
	var o: Dictionary = pl[id]; var c := at(id); var v := maxf(8, sp[id])
	if time > mem(id, "next", 0.0):
		remember(id, "next", time + .12); var bu := 0.0; var bc := INF
		for k in 13:
			var u := (k - 6) * .85; var cost := absf(u - c.y) * .22 + absf(u) * .05 + absf(u - mem(id, "u", 0.0)) * .1
			for q in sec(c.x) + (sec(c.x + 20) if floori((c.x - S0) / SEC) != floori((c.x + 20 - S0) / SEC) else []):
				var ds: float = q[1] - c.x; if ds < -q[4] - 1 or ds > 24: continue
				var qu: float = donut_u(q, time + maxf(0, ds) / v) if q[0] == "donut" else q[2]; var w: float = absf(u - qu)
				match q[0]:
					"tree", "donut": if ds > -1 and w < 2.0: cost += (2.1 - w) * 8 * (1.3 - ds / 26)
					"cube": if ds > 0 and w < 1.2: cost += .7
					"loaf": if w < 1.7: cost += 9
					"glaze": if w < q[3]: cost -= 1.5
					"ramp": if q[3] < 5 and w < q[3] - .6 and ds > 0: cost -= 1.8 + (id % 3) * .5
			if cost < bc: bc = cost; bu = u
		remember(id, "u", bu + rng.randfn(0, .4))
	var du: float = mem(id, "u", 0.0) - c.y; p.move = Vector2(clampf(du * .8 - (o.v.x - (cx(c.x + 1) - cx(c.x)) * v * .75) * .06, -1, 1), -1.0 if absf(du) < 1.2 else 0.0)
	if o.air and turn[id] == 0 and last_[id] < 2:
		var g := height(c.x + v * .7, c.y); var t := .7; var y: float = o.p.y + o.v.y * t - 12.5 * kn("grav") * t * t
		if y > g + (.1 if rng.randf() < .93 else -1.6) and rng.randf() < .25: p.tap(0)
	elif not o.air and rng.randf() < .0015: p.tap(0)
	if o.cd <= 0 and rng.randf() < .06: for j in ids: if j != id and not j in done and pl[j].p.distance_to(o.p) < 2.4: p.tap(1); break

# ---------------------------------------------------------------- picture: a mountain of cake
func build() -> void:
	bend = K.b; layout(K.p); Make.world(self, Color("#7a4d86"), Color("#e8b9b4"), knob.has("dark"), Color("#fff1d6"), Vector3(-50, -38, 0), hill(GOAL) - 40); camera(Vector3(0, 9.6, 12), Vector3(0, -1.6, -7), 52)
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = .75
	var us := [-46.0, -30.0, -18.0, -12.5, -9.6, -8.6, -7.4, -6.4, -HALF, -2.8, 0.0, 2.8, HALF, 6.4, 7.4, 8.6, 9.6, 12.5, 18.0, 30.0, 46.0]
	var s := -40.0
	while s < GOAL + 60: strip(s, minf(s + 45, GOAL + 60), us, m); s += 45
	var jk := Junk.new(); var g := RandomNumberGenerator.new(); g.seed = K.p[0][1]; var part := 0
	for k in range(0, int(GOAL + 50), 11):
		for e: float in [-1.0, 1.0]: var u := e * g.randf_range(14, 26); jk.thing(["lemon", "berry", "egg", "apple", "nut", "ball", "berry", "plate"][g.randi() % 8], Vector3(cx(k) + u, land(k, u) - .4, -k), g.randf() * TAU, g.randf_range(1.6, 3.0), k); candle(jk, Vector3(cx(k + 5) + e * 10.6, land(k + 5, 10.6) - .3, -k - 5.0), g.randi() % 4)
		for j in 7: var u := g.randf_range(10.5, 34) * (1 if j % 2 else -1); var z := k + g.randf() * 11; jk.base = Transform3D(Basis.from_euler(Vector3(PI / 2, g.randf() * TAU, 0)), Vector3(cx(z) + u, land(z, u) + .1, -z)); jk.tube(.13, .13, .9, [Color("#d8483a"), Color("#e3b43c"), Color("#4d9e93"), Color("#8c5bb0"), Color("#f0e6d2")][j % 5])
		part += 1; if part % 6 == 0: jk.bake(self); jk = Junk.new()
	jk.bake(self)
	for a in obs:
		var still := Node3D.new(); add_child(still); for q in a: thing(q, self if q[0] in ["cube", "donut"] else still)
		Course.merge(still)
	var y := hill(GOAL); for e: float in [-1.0, 1.0]: Make.add(self, Make.tube(.35, .35, 7), Course.pattern("stripes", Color("#d8483a"), Color("#f0e6d2"), 1.0), Vector3(e * 7.4, y + 3.5, -GOAL))
	Make.add(self, Make.round_box(Vector3(15.6, 1.5, .4), .1), Course.pattern("check", Color("#2b2320"), Color("#f0e6d2"), .75, false), Vector3(0, y + 6.6, -GOAL)); for k in 3: var h: float = [1.8, 1.2, .8][k]; Make.box(self, Vector3(2.5, h, 2.2), [UI.GOLD, Color("#b9c2c9"), Color("#c07a45")][k], Vector3([0.0, -2.6, 2.6][k], y + h / 2, -GOAL - 9), .1)
	make_figs()
	for i in ids: tray[i] = Node3D.new(); figs[i].add_child(tray[i]); board_(tray[i], ids.find(i), Game.me.color(i)); ox[i] = 0.0; var c := CPUParticles3D.new(); c.amount = 14; c.lifetime = .5; Course.puffs(c, .13); c.material_override = Make.mat(Color("#fbf6ee"), 1.0); c.direction = Vector3(0, .8, 1); c.spread = 35; c.initial_velocity_min = 2; c.initial_velocity_max = 5; c.scale_amount_min = .4; add_child(c); spray[i] = c
	for i in ids: Course.merge(tray[i])
	cs = 5.0; cy = hill(5.0)
func land(s: float, u: float) -> float: var a := absf(u); return hill(s) + (bank(u) if a <= 9.6 else 3.2 + sin(s * .05 + u * .2) * 1.3 * smoothstep(9.6, 16, a) - maxf(0, a - 12) * .16)
func strip(a: float, b: float, us: Array, m: Material) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rows := []; var s := a
	while s < b - .01: rows.append(s); s += 1.5
	for q in sec(a + .1) + sec(b - .1) + sec((a + b) / 2): if q[0] in ["ramp", "crack"]: for e: float in [q[1] + .01, q[1] + q[4] - .01, q[1] + q[4] + .01]: if e > a and e < b and not e in rows: rows.append(e)
	rows.append(b); rows.sort(); var n := us.size()
	for r in rows:
		var hole := ground(r, 0) == -INF
		for u: float in us:
			var h := land(r, u); if absf(u) <= 9.6: h = height(r, u) - (14.0 if hole and absf(u) < 9.6 else 0.0)
			var c := Color("#f6f0e6") if absf(u) <= HALF else Color("#efc3cc") if absf(u) < 8 else Color("#dd86a0") if absf(u) < 13 else Color("#8a5138")
			if absf(u) < 9 and absf(fposmod(r, 22.0) - 11) < .8: c = c.darkened(.07)
			st.set_color(Color("#6b3b2a") if hole and absf(u) < 9.6 else c); st.add_vertex(Vector3(cx(r) + u, h, -r))
	for r in rows.size() - 1: for k in n - 1: var q: int = r * n + k; for e: int in [q, q + n, q + 1, q + 1, q + n, q + n + 1]: st.add_index(e)
	st.generate_normals(); Make.add(self, st.commit(), m)
func candle(jk: Junk, p: Vector3, k: int) -> void: jk.base = Transform3D(Basis(), p); jk.tube(.22, .22, 2.2, [Color("#4d9e93"), Color("#e3b43c"), Color("#5d86b8"), Color("#f0e6d2")][k], Vector3(0, 1.1, 0)); jk.ball(.2, Color("#ffb03a"), Vector3(0, 2.45, 0))
func thing(q: Array, to: Node3D) -> void:
	var s: float = q[1]; var u: float = q[2]; var n := Node3D.new(); to.add_child(n); n.position = Vector3(cx(s) + u, height(s, u), -s); var tilt := atan((hill(s + 1) - hill(s - 1)) / 2)
	match q[0]:
		"tree": for k in 3: Make.add(n, Make.tube(.05, 1.15 - k * .27, 1.2, 16), Make.mat(Color("#5f9a5a").lightened(k * .08), .7), Vector3(0, .9 + k * .75, 0)); Make.add(n, Make.ring(.9 - k * .27, 1.1 - k * .27), Make.mat(Color("#f6f0e6"), .8), Vector3(0, .42 + k * .75, 0), Vector3(1, .6, 1))
		"donut": Make.add(n, Make.ring(.42, 1.15), Make.mat(Color("#c98d53"), .7), Vector3(0, 1.1, 0), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(n, Make.ring(.46, 1.19), Make.mat([Color("#e0609a"), Color("#6b3b2a")][int(q[4]) % 2], .25), Vector3(0, 1.1, .1), Vector3.ONE, Vector3(PI / 2, 0, 0)); mv.append([n, q]); Course.merge(n)
		"cube": for k in 3: Make.add(n, Make.round_box(Vector3.ONE * .75, .08), Make.mat(Color("#fdfaf2"), .9), Vector3((k - .5) * .8 if k < 2 else 0.0, .37 if k < 2 else 1.1, 0), Vector3.ONE, Vector3(0, k * .4, 0)); n.set_meta("id", "%d" % int(q[1] * 10 + q[2])); cubes[n.get_meta("id")] = n; Course.merge(n)
		"loaf": n.position = Vector3.ZERO; for k in int(q[4] / 3.0): var z := s + 1.5 + k * 3.0; Make.add(n, Make.pill(q[3], 3.3), Make.mat(Color("#c98d53").darkened(.06 * (k % 2)), .7), Vector3(cx(z) + u, hill(z) + .6, -z), Vector3(1, 1, 1.25), Vector3(PI / 2 + atan(hill(z + 1) - hill(z)), 0, 0)); Make.add(n, Make.ball(.3), Make.mat(Color("#d8483a")), Vector3(cx(z) + u, hill(z) + 1.75, -z))
		"glaze":
			n.position = Vector3.ZERO; for k in 3: var z: float = s + 1 + k * (q[4] - 1.6) / 2; for e: float in [-1.0, 1.0]: Make.add(n, Make.round_box(Vector3(q[3] * 1.25, .08, .7), .03), Make.mat(Color("#2f9fb5"), .15, .5), Vector3(cx(z) + u + e * q[3] * .45, hill(z) + .06, -z), Vector3.ONE, Vector3(tilt, -e * .6, 0))
		"ramp": if q[4] > 5: n.position = Vector3.ZERO; for k in 3: var z: float = s + q[4] * (.35 + k * .25); for e: float in [-1.0, 1.0]: Make.add(n, Make.round_box(Vector3(1.5, .1, .4), .03), Make.mat(Color("#cf6f3c"), .4), Vector3(cx(z) + u + e * .55, height(z, u) + .07, -z), Vector3.ONE, Vector3(atan(height(z + .3, u) - height(z - .3, u)) * 1.4, -e * .6, 0))
func board_(n: Node3D, k: int, c: Color) -> void:
	match k % 4:
		0: Make.add(n, Make.round_box(Vector3(1.3, .12, 1.7), .05), Make.mat(Color("#6e767c"), .3, 0, .5), Vector3(0, .05, 0)); Make.add(n, Make.round_box(Vector3(1.4, .2, .14), .05), Make.mat(c), Vector3(0, .15, .85)); Make.add(n, Make.round_box(Vector3(1.4, .2, .14), .05), Make.mat(c), Vector3(0, .15, -.85))
		1: Make.add(n, Make.tube(.95, .7, .16), Make.mat(Color("#f0e6d2"), .2), Vector3(0, .08, 0)); Make.add(n, Make.ring(.85, 1.0), Make.mat(c), Vector3(0, .16, 0), Vector3(1, .5, 1))
		2: Make.add(n, Make.round_box(Vector3(1.2, .16, 1.8), .06), Course.pattern("planks", Color("#a66f3f"), Color("#b98250"), .8), Vector3(0, .07, 0)); Make.add(n, Make.pill(.13, 1.0), Make.mat(c), Vector3(0, .1, -1.1), Vector3.ONE, Vector3(PI / 2, 0, 0))
		3: Make.add(n, Make.ball(.95), Make.mat(Color("#a9b0b6"), .2, 0, .5), Vector3(0, .08, .1), Vector3(.85, .14, 1.1)); Make.add(n, Make.pill(.11, 1.4), Make.mat(c), Vector3(0, .1, -1.3), Vector3.ONE, Vector3(PI / 2, 0, 0))
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	match n:
		"puff": if figs.has(a[0]): FX.burst(self, figs[a[0]].position + Vector3.UP * .3, Color("#fbf6ee"), a[1], 5)
		"cube": var c: Node3D = cubes.get(a[0]) as Node3D; if c: FX.burst(self, c.position + Vector3.UP * .6, Color("#fdfaf2"), 18, 8); c.visible = false
		"fin": for k in 3: FX.burst(self, Vector3(-4 + k * 4, hill(GOAL) + 3, -GOAL - 7), [Game.me.color(a[0]), UI.GOLD][k % 2], 20, 9)
func view(dt: float) -> void:
	tv = time if absf(tv + dt - time) > .2 or Game.me.flow.phase != "play" else lerpf(tv + dt, time, .15)
	show_figs(dt); var own := Game.me.own_screen(); var a := []
	for k in ids.size():
		var i: int = ids[k]; var f: Fig = figs[i]; var q: Array = S.p[i]; var fin: bool = i in S.d; tray[i].visible = not fin; spray[i].emitting = not fin and not q[2] & AIR and -q[3].z > 6
		if fin: f.mood = "cheer"; f.rotation.x = 0; continue
		a.append(-q[0].z); f.vel = Vector3.ZERO; if f.mood == "": f.mood = "sit"
		var t: float = S.t[i]; var pitch := atan2(-S.h[k], maxf(6, -q[3].z)) * (.5 if q[2] & AIR else 1.0); ox[i] = lerp_angle(ox[i], pitch, 1 - exp(-12 * dt)) if t == 0 else pitch * .3 - t * TAU
		f.rotation.x = ox[i]; f.rotation.z = lerpf(f.rotation.z, clampf(q[3].x * .035, -.4, .4), .2); spray[i].position = f.position + Vector3(0, .15, .8)
	var to := GOAL + 3; var spread := 0.0
	if ids.has(own) and not own in S.d: to = -S.p[own][0].z
	elif a: a.sort(); to = a[-1] * .55 + a[a.size() / 2] * .25 + a[0] * .2 - 2; spread = clampf((a[-1] - a[0]) * .22, 0, 7)
	cs = lerpf(cs, to, 1 - exp(-5 * dt)) if absf(cs - to) < 60 else to; cy = lerpf(cy, hill(cs), 1 - exp(-6 * dt)); _home.origin = _home.origin.lerp(Vector3(cx(cs + 4) * .85, cy + 9.6 + spread * .8, -cs + 12 + spread), 1 - exp(-9 * dt)) if _home.origin.distance_to(Vector3(0, cy, -cs)) < 70 else Vector3(cx(cs) * .85, cy + 9.6, -cs + 12)
	for m in mv: var q: Array = m[1]; var u := donut_u(q, tv); m[0].position = Vector3(cx(q[1]) + u, height(q[1], u), -q[1]); m[0].rotation.z = -u / 1.1
