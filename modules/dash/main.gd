extends Course
# A whole show: a big field (empty places are filled up), three rounds, fewer and fewer get through, whoever is left fights for the crown.
# K.kind: race | walls | roll | hex | crown      K.r round      K.in who takes part      K.q how many get through      K.go when the barrier opens
const FIELD := 12
const TITLES := {"race": ["Rough Route", "Rumpelstrecke"], "walls": ["Wall Traffic", "Wandverkehr"], "roll": ["Rolling Pins", "Nudelholz"], "hex": ["Crumbly Combs", "Bröselwaben"], "crown": ["Crown Climb", "Kronengipfel"]}
const HOWTO := {"race": ["Reach the finish!", "Ab ins Ziel!"], "walls": ["Find the gaps, don't get pushed off!", "Such die Lücken und lass dich nicht runterschieben!"], "roll": ["Stay on the rolls!", "Bleib auf den Rollen!"],
	"hex": ["Every comb crumbles. Be the last one up!", "Jede Wabe bröselt. Bleib als Letzter oben!"], "crown": ["Jump and grab the crown!", "Spring und schnapp dir die Krone!"]}
const HX := 1.2                 # size of a comb
var gone := {}                  # seat -> [round, how far], the later the better
var state := "in"               # in, run, out
var t0 := 0.0                   # when this state began
var shown := -1
var hexes: Array = []           # middle of each comb of one layer
var broke := {}                 # comb -> when it falls
var cloud := {}                 # those who are out throw balls from above: seat -> {p, cd}
var drops: Array = []           # [when it lands, x, z]
var ui: CanvasLayer
var card: Control
var count: Label
var marks := {}
var falling := {}
var crown_: Node3D
var gate_: Node3D
var fixed := Transform3D()      # the camera of the rounds that stay in one place

func setup() -> void:
	phased = true; for k in maxi(0, FIELD - ids.size()): extra.append(-1 - k)
	K = {"r": -1, "in": all()}; next()
func next() -> void:             # host: the next round
	var r: int = K.r + 1; var who: Array = K["in"]; var kind: String = ["race", "walls" if rng.randf() < .5 else "roll", "crown" if rng.randf() < .6 else "hex"][r]
	if r == 1 and rng.randf() < .3: kind = "race"
	for x in OS.get_cmdline_user_args(): if x.begins_with("show="): kind = x.substr(5).split(",")[r]       # tests
	done = []; tilt.clear(); best.clear(); pl = pl.duplicate(); extra = who.filter(func(i: int) -> bool: return i < 0); broke.clear(); drops.clear(); pc = []; goal = -1e6
	K = {"p": [], "g": -1e6, "y": 0.0, "t": rng.randi() % THEMES.size()}
	if kind in ["race", "crown"]:
		var kinds: Array = KINDS.keys(); kinds.shuffle(); var up := ["balls", "stack", "piano"]
		if kn("fric") < .5: for k: String in ["balls", "bridge", "logs", "plates"]: kinds.erase(k); up.erase(k)
		if kn("grav") < .6: kinds.erase("wind")
		if kind == "crown": kinds = kinds.filter(func(k: String) -> bool: return not k in up and k != "soap").slice(0, 3); for k: String in up: kinds.insert(rng.randi() % (kinds.size() + 1), k)
		for x in OS.get_cmdline_user_args(): if x.begins_with("kinds="): kinds = Array(x.substr(6).split(","))
		track(kinds.slice(0, [8, 6, 6][r]))
	for k in ids: if not k in who: pl[k].on = false
	for k in pl.keys(): if k < 0 and not k in who: pl.erase(k)
	var start := who.duplicate(); start.shuffle(); var n := start.size()
	for k in n:
		var p := Vector3((k % 8 - (mini(n, 8) - 1) / 2.0) * 1.35, 0, k / 8 * 1.5)
		if kind == "walls": p = Vector3(-4.5 + k % 4 * 3, 0, -1 + k / 4 * 2)
		elif kind == "roll": p = Vector3((k + .5) / n * 11 - 5.5, 0, 0); p.y = floor_roll(p.z)
		elif kind == "hex": p = Vector3(cos(TAU * k / n) * 4.5, .3, sin(TAU * k / n) * 4.5)
		add_pl(start[k], p, PI); best[start[k]] = 0.0
	K.merge({"r": r, "kind": kind, "in": who, "q": [maxi(5, ceili(n * .67)), maxi(3, ceili(n * .5)), 1][r], "n": n, "go": time + 4.2, "seed": rng.randi() % 9999}); t0 = time; state = "in"
	if kind == "walls": K["w"] = plan_walls()
	if kind == "hex": hexes = combs()
	limit = time + 4.2 + {"race": 80.0, "walls": 48.0, "roll": 50.0, "hex": 75.0, "crown": 85.0}[kind]
	S = {"d": done, "w": tilt.map(func(v: Array) -> float: return v[0]), "r": r, "x": "in", "b": [], "c": {}}; pack()
	if r > 0: touch()
func race() -> bool: return K.kind in ["race", "crown"]

# ---------------------------------------------------------------- floors
func plan_walls() -> Array:      # [when it starts, speed, height of the four fields: 0 gap, 1 to jump over, 2 wall]
	var a := []; var t := 0.5; var n := 0
	while t < 50:
		var h := [2, 2, 2, 2]; var open_ := rng.randi() % 4; h[open_] = 0 if rng.randf() < .7 else 1
		for k in 4: if k != open_ and rng.randf() < lerpf(.55, .12, minf(1, n / 9.0)): h[k] = 1 if rng.randf() < .6 else 0
		a.append([t, lerpf(7.0, 10.5, minf(1, n / 10.0)), h]); t += lerpf(3.1, 1.55, minf(1, n / 11.0)); n += 1
	return a
func wall_z(w: Array, t: float) -> float: return -38 + (t - K.go - w[0]) * w[1]
static func floor_roll(z: float) -> float: return sqrt(maxf(0, 81 - z * z)) - 9
func turn(s: int, t: float) -> float: var u := maxf(0, t - K.get("go", 0.0)); u = minf(u, 42) ; return (.26 * u + .0062 * u * u) * [1.0, -1.15, .9][s] * (1 if int(K.seed) % 2 else -1)      # how far roll s has turned
func pit(x: float, z: float, t: float) -> bool:             # a hole in the roll?
	var s := clampi(floori((x + 6) / 4), 0, 2); var a := asin(clampf(z / 9, -1, 1)) - turn(s, t)
	for k in 4: if absf(x + 4 - s * 4 - (.95 if k % 2 else -.95)) < .95 and absf(angle_difference(a, k * PI / 2 + s * .6 + .8)) < .13: return true
	return false
static func combs() -> Array:
	var a := []
	for r in range(-5, 6): for c in range(-6, 7): var p := Vector2((c + .5 * absi(r % 2)) * HX * 1.732, r * HX * 1.5); if p.length() < 8.6: a.append(p)
	return a
func comb(p: Vector3, l: int) -> int:
	var b := -1; var bd := INF
	for k in hexes.size(): var d := Vector2(p.x, p.z).distance_squared_to(hexes[k]); if d < bd: bd = d; b = k
	return b + l * hexes.size() if bd < HX * HX * 1.05 else -1
func floor_at(p: Vector3) -> float:
	match K.get("kind", "race"):
		"walls": return 0.0 if absf(p.x) < 6.3 and p.z < 5.2 and p.z > -9 else -INF
		"roll": return -INF if absf(p.x) > 6.1 or absf(p.z) > 7.4 or pit(p.x, p.z, time) else floor_roll(p.z)
		"hex":
			for l in 3: if p.y > -l * 5.0 - .6: var c := comb(p, l); if c >= 0 and broke.get(c, INF) > time: return -l * 5.0
			return -INF
		"crown": if p.z < goal: return K.y if p.z > goal - 9.5 and absf(p.x) < W + .2 else -INF
	return super(p)
func crown_at(t: float) -> Vector3: return Vector3(0, K.y + 2.45 + 1.0 * sin(t * 1.7), goal - 6.0)
func finish(i: int, o: Dictionary) -> void:
	if K.kind != "crown": super(i, o); return
	done.append(i); fx("fin", [i, 1]); snd("right")
func home(o: Dictionary) -> bool: return o.p.z < goal if K.kind == "race" else K.kind == "crown" and (o.p + Vector3.UP * 1.1).distance_to(crown_at(time)) < 1.35
func back(z: float) -> float: return maxf(super(z), goal + 1)

# ---------------------------------------------------------------- the show
func tick(dt: float) -> void:
	match state:
		"in":
			for i in all(): if pl[i].on: pl[i].v = Vector3.ZERO
			if time > K.go: state = "run"; t0 = time; snd("go"); fx("go")
			S["x"] = state; pack()
		"run":
			if race(): super(dt); over = false
			else: survive(dt)
			hecklers(dt)
			var left_ := alive().size() - (done.size() if race() else 0); var q: int = K.q
			if (done.size() >= q or left_ + done.size() <= q and K.kind == "race" or left_ == 0) if race() else alive().size() <= q: close()
			elif time > limit: close()
		"out":
			pack()
			if time > t0 + 3.4:
				if over_now(): over = true
				else: next()
func over_now() -> bool: return K.r >= 2 or not ids.any(func(i: int) -> bool: return i in K["in"])
func far(i: int) -> float: return -best[i] if race() else -float(i < 0) + minf(0, pl[i].p.y) * .01
func close() -> void:            # the round is over: who got through?
	var a: Array = alive(); var ok: Array = done.duplicate()
	if race(): a = a.filter(func(i: int) -> bool: return not i in done)
	a.sort_custom(func(x: int, y: int) -> bool: return far(x) > far(y))
	while ok.size() < K.q and a: ok.append(a.pop_front())
	a.reverse(); for i in a: out(i)
	if "log" in OS.get_cmdline_user_args(): print("  round %d %s %.0f s: %d of %d through, players %d of %d" % [K.r, K.kind, time - K.go, ok.size(), K.n, ok.filter(func(i: int) -> bool: return i > 0).size(), K["in"].filter(func(i: int) -> bool: return i > 0).size()])
	var lost: Array = ids.filter(func(i: int) -> bool: return i in K["in"] and not i in ok); lost.sort_custom(func(x: int, y: int) -> bool: return gone[x][1] > gone[y][1])
	if K.r < 2 and lost and not ok.any(func(i: int) -> bool: return i > 0): var w: int = lost[0]; ok[-1] = w; gone.erase(w); cloud.erase(w); fx("say", [["Wild card for %s!" % nam(w), "Joker für %s!" % nam(w)], col(w)])      # the crowd never plays alone
	K["in"] = ok; done = ok if race() else done; state = "out"; t0 = time; S["x"] = "out"; S["d"] = ok; pack(); limit = time + 3.4
	if K.r == 2 and ok: gone[ok[0]] = [9, 0]
	snd("win"); fx("through", [ok, K.r])
func out(i: int) -> void:
	gone[i] = [K.r, gone.size()]; pl[i].on = false; pl[i].v = Vector3.ZERO
	if i > 0: cloud[i] = {"p": Vector2(0, pl[i].p.z), "cd": 1.0}
func survive(dt: float) -> void:
	for i in extra: if pl[i].on: bot(i, pad(i), dt); pad(i).latch()
	for i in alive():
		var o: Dictionary = pl[i]; step(i, o, dt)
		match K.kind:
			"walls":
				for w: Array in K.w:
					var z := wall_z(w, time); if z < -14 or z > 7: continue
					var h: int = w[2][clampi(floori((o.p.x + 6) / 3), 0, 3)]
					if h and o.p.y < [0, 1.15, 9][h] and o.p.z > z - .2 - w[1] * dt and o.p.z < z + rad() + .3:
						if o.p.y > .75 and h == 1: o.p.y = 1.2; o.v.y = maxf(0, o.v.y)
						else: o.p.z = z + rad() + .3; o.v.z = maxf(o.v.z, w[1]); o.v.x *= .9; if not o.get("dive", false) and o.stun <= 0 and time > o.get("wh", 0.0): o["wh"] = time + 1; fx("act", [i, "hurt"]); snd("hit")
			"roll": if not o.air: var s := clampi(floori((o.p.x + 6) / 4), 0, 2); o.p.z += (turn(s, time) - turn(s, time - dt)) * 9 * sqrt(maxf(.1, 1 - o.p.z * o.p.z / 81))
			"hex": if not o.air: var c := comb(o.p, clampi(roundi(-o.p.y / 5), 0, 2)); if c >= 0 and not broke.has(c): broke[c] = time + .7; S.b.append(c); snd("tick", .8 + rng.randf() * .4)
		if o.p.y < (-16.0 if K.kind == "hex" else -6.0) and alive().size() > K.q: fx("burst", [o.p + Vector3.UP * 3, col(i), 14]); snd("splash"); fx("bye", [i]); out(i)
	bump(); pack()
func hecklers(dt: float) -> void:        # out, but not gone: steer a ring and drop balls on the others
	S["c"] = {}
	for i: int in cloud:
		if not i in ids: continue
		var c: Dictionary = cloud[i]; var p := pad(i); c.cd = maxf(0, c.cd - dt); var run := alive().filter(func(k: int) -> bool: return not k in done); if run.is_empty(): return
		var mid: float = run.map(func(k: int) -> float: return pl[k].p.z).min() if race() else 0.0
		c.p += p.move * 13 * dt; c.p = Vector2(clampf(c.p.x, -6, 6), clampf(c.p.y, mid - 8, mid + 14)); S.c[i] = [c.p, c.cd]
		if p.hit[0] and c.cd <= 0: c.cd = 3.2; drops.append([time + .75, c.p.x, c.p.y]); fx("drop", [c.p, i]); snd("whoosh", .8)
	for d: Array in drops.duplicate():
		if time < d[0]: continue
		drops.erase(d); var at_ := Vector3(d[1], ground(d[2]) if race() else floor_roll(d[2]) if K.kind == "roll" else 0.0, d[2]); snd("hit", .8)
		for k in alive(): var v: Vector3 = pl[k].p - at_; if Vector2(v.x, v.z).length() < 1.5 and absf(v.y) < 2.2 and not k in done: kick(k, Vector3(v.x, 0, v.z).normalized() * 8 + Vector3.UP * 6)
func rank() -> Array:
	var a := ids.duplicate(); a.sort_custom(func(x: int, y: int) -> bool: var p: Array = gone.get(x, [0, -1]); var q: Array = gone.get(y, [0, -1]); return p[1] > q[1] if p[0] == q[0] else p[0] > q[0])
	return a.map(func(i: int) -> Array: return [i])
func chip(id: int) -> String:
	if not S.has("x") or not S.p.has(id) or not id in K["in"] or not S.p[id][2] & ALIVE: return L.t("out", "raus")
	return "OK" if id in S.d else super(id) if race() else ""

# ---------------------------------------------------------------- bots
func bot(id: int, p: Pad, dt: float) -> void:
	if state != "run" and id > 0 and not cloud.has(id): p.move = Vector2.ZERO; return
	if cloud.has(id) and not pl[id].on:
		var a := alive(); if a.is_empty(): return
		var z: Vector3 = pl[a[id % a.size()]].p; p.move = (Vector2(z.x, z.z - 3) - cloud[id].p).limit_length(1); if cloud[id].cd <= 0 and rng.randf() < .03: p.tap(0)
		return
	if not pl.has(id) or not pl[id].on or id in done: p.move = Vector2.ZERO; return
	var o: Dictionary = pl[id]; var dumb := .3 if id < 0 else .1
	match K.kind:
		"walls":
			var goal_ := Vector2(mem(id, "x", 0.0), .5)
			for w: Array in K.w:
				var z := wall_z(w, time); if z > o.p.z + .5: continue
				if z < -34: break
				if mem(id, "w") != w[0]:
					remember(id, "w", w[0]); var bd := INF; var bx := 0.0
					for k in 4: var x := -4.5 + k * 3; if w[2][k] == 2: continue
					for k in 4:
						var x := -4.5 + k * 3; var c: float = absf(x - o.p.x) + [0.0, 1.5, 99.0][w[2][k]] + rng.randf() * 2; if rng.randf() < dumb * .3: c = rng.randf() * 4
						if c < bd: bd = c; bx = x + rng.randf_range(-.7, .7)
					remember(id, "x", bx)
				goal_.x = mem(id, "x", 0.0); var h: int = w[2][clampi(floori((o.p.x + 6) / 3), 0, 3)]
				if h == 1 and z > o.p.z - w[1] * .3 - .6 and not o.air: p.tap(0)
				break
			p.move = ((goal_ - Vector2(o.p.x, o.p.z)) * 1.2).limit_length(1)
		"roll":
			var s := clampi(floori((o.p.x + 6) / 4), 0, 2); var v := (turn(s, time + .1) - turn(s, time)) * 90; var x := float(mem(id, "x", o.p.x)); if rng.randf() < .01: x = -4.0 + s * 4 + rng.randf_range(-1.6, 1.6)
			var wait := rng.randf() < dumb * .12
			for u in 5: var t := u * .09; if pit(o.p.x, o.p.z - (v - o.v.z) * 0 + o.v.z * t * .5 - v * 0, time + t) and not o.air and not wait:
				if u < 4: p.tap(0)
				x = -4.0 + s * 4 - signf(o.p.x + 4 - s * 4) * .95; break
			remember(id, "x", x); p.move = Vector2((x - o.p.x) * 1.2, (-v / RUN - o.p.z * .3) * (1.0 if id > 0 else .93)).limit_length(1)
		"hex":
			var l := clampi(roundi(-o.p.y / 5), 0, 2); var n := hexes.size(); var bs := -INF; var to := Vector2.ZERO; var me_ := Vector2(o.p.x, o.p.z)
			if mem(id, "ht", 0.0) < time:
				for k in n:
					if broke.has(k + l * n): continue
					var d := me_.distance_to(hexes[k]); if d > 5 or d < HX * .8: continue
					var s := -absf(d - 2.1) * 1.6 + rng.randf() * (2.5 if id < 0 else 1.0); for j in n: if not broke.has(j + l * n) and hexes[j].distance_to(hexes[k]) < HX * 2: s += .45
					if s > bs: bs = s; to = hexes[k]
				remember(id, "h", to); remember(id, "ht", time + (.3 if id > 0 else .36))
			to = mem(id, "h", Vector2.ZERO); p.move = ((to - me_) * 1.5).limit_length(1)
			if not o.air and me_.distance_to(to) > 2.6: p.tap(0)
		_:
			if K.kind == "crown" and o.p.z < goal - .5:
				var c := crown_at(time + .35); var v := Vector2(c.x - o.p.x, c.z - o.p.z); p.move = v.limit_length(1)
				if v.length() < 1.9 and c.y < K.y + 2.9 and not o.air and rng.randf() < (.05 if id < 0 else .15): p.tap(0)
			else: super(id, p, dt)

# ---------------------------------------------------------------- picture
func on_key(_n: String) -> void:
	if shown < 0 or shown == K.r: return
	for c in get_children(): remove_child(c); c.queue_free()
	cam = null; figs.clear(); ob.clear(); roll_.clear(); marks.clear(); falling.clear(); ui = null; crown_ = null; gate_ = null; build()
func build() -> void:
	shown = K.r; camz = 6.0; camy = 0.0; var th: Array = THEMES[K.t]
	if race(): super()
	else:
		Make.world(self, th[0], th[1], false); camera(Vector3(0, 11, 14.5), Vector3(0, -.6, -1), 48); pc = []
		match K.kind:
			"walls":
				deck(5, -9, 0, 0, pattern("check", th[3], (th[3] as Color).darkened(.13), .25)); Make.box(self, Vector3(12.6, .7, 30), (th[2][0] as Color).darkened(.3), Vector3(0, -1.2, -24), .2); Make.box(self, Vector3(W * 2, .05, .3), RED, Vector3(0, .02, 4.7), .02)
				for w in K.w.size():
					var n := Node3D.new(); add_child(n); ob.append(["wall", n, K.w[w], w]); var c: Color = th[2][w % 4]; var m := pattern(["stripes", "dots", "tape", "check"][w % 4], c, c.lightened(.25), .4, true)
					for k in 4: var h: int = K.w[w][2][k]; if h: var t: float = [0, 1.05, 3.4][h]; Make.add(n, Make.round_box(Vector3(2.96, t, .5), .12), m, Vector3(-4.5 + k * 3, t / 2, 0)); Make.box(n, Vector3(3.0, .18, .6), CREAM, Vector3(-4.5 + k * 3, t, 0), .07)
			"roll":
				for s in 3:
					var n := Node3D.new(); add_child(n); n.position = Vector3(-4 + s * 4, -9, 0); ob.append(["roll", n, [], s]); var c: Color = th[2][s]; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var seg := 96
					for a in seg: for b in 4:          # the skin with its holes, and walls inside them
						var am := (a + .5) * TAU / seg; var x0 := -1.95 + b * .975; var hole := false
						for k in 4: if (b >= 2) == (k % 2 == 1) and absf(angle_difference(am, k * PI / 2 + s * .6 + .8)) < .13: hole = true
						var r := 6.4 if hole else 9.0; var q := [Vector2(x0, a), Vector2(x0 + .975, a), Vector2(x0 + .975, a + 1), Vector2(x0, a + 1)].map(func(v: Vector2) -> Vector3: var g: float = v.y * TAU / seg; return Vector3(v.x, cos(g) * r, sin(g) * r))
						st.set_color(Color("#3a2a24") if hole else c.lightened(.12) if (a / 6) % 2 else c); st.set_normal(Vector3(0, cos(am), sin(am))); for v: int in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[v])
					var mt := StandardMaterial3D.new(); mt.vertex_color_use_as_albedo = true; mt.vertex_color_is_srgb = true; mt.roughness = .5; mt.cull_mode = BaseMaterial3D.CULL_DISABLED; Make.add(n, st.commit(), mt)
					for e: float in [-1.97, 1.97]: Make.add(n, Make.ring(8.72, 9.06), Make.mat(CREAM, .4), Vector3(e, 0, 0), Vector3(1, .35, 1), Vector3(0, 0, PI / 2))
				Make.add(self, Make.tube(1.2, 1.2, 15, 20), Make.mat(UI.GOLD, .3), Vector3(0, -9, 0), Vector3.ONE, Vector3(0, 0, PI / 2))
			"hex":
				hexes = combs(); var me_ := Make.tube(HX * .97, HX * .9, .5, 6)
				for l in 3:
					var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = me_; mm.instance_count = hexes.size(); var mt := StandardMaterial3D.new(); mt.vertex_color_use_as_albedo = true; mt.vertex_color_is_srgb = true; mt.roughness = .45
					for k in hexes.size(): mm.set_instance_transform(k, Transform3D(Basis(), Vector3(hexes[k].x, -l * 5.0 - .25, hexes[k].y))); mm.set_instance_color(k, (th[2][l] as Color).lightened(.08 + .06 * (k % 3)))
					var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mt; add_child(mi); ob.append(["hex", mi, [], l])
				camera(Vector3(0, 15, 14), Vector3(0, -1.5, .3), 46)
		fixed = _home; var g := RandomNumberGenerator.new(); g.seed = K.seed; var j := Junk.new(); var kinds: Array = [Junk.TOYS, Junk.LAUNDRY, Junk.KITCHEN][K.t]
		for k in 16: var s := -1.0 if k % 2 else 1.0; var p := Vector3(s * g.randf_range(11.5, 15), g.randf_range(-5, -1.5), 5 - k / 2 * 4.6); j.base = Transform3D(Basis(Vector3.UP, g.randf_range(-.4, .4)), p + Vector3.DOWN * 7); j.box(Vector3(4.2, 14, 4.2), (th[2][k % 4] as Color).darkened(.12), Vector3.ZERO, Vector3.ZERO, .2); j.box(Vector3(4.5, .5, 4.5), th[2][k % 4], Vector3(0, 6.9, 0), Vector3.ZERO, .15); j.thing(kinds[g.randi() % kinds.size()], p + Vector3.UP * .1, g.randf() * TAU, 1.3, g.randi() % 7)
		j.bake(self, .7); make_figs()
	if race():
		gate_ = Node3D.new(); add_child(gate_); gate_.position.z = -1.6; Make.add(gate_, Make.round_box(Vector3(12.2, .5, .25), .1), pattern("tape", RED, CREAM, .5, true, .4), Vector3(0, .75, 0))
		for x: float in [-6.3, 6.3]: Make.add(self, Make.tube(.22, .28, 2.4), Make.mat(UI.GOLD, .3), Vector3(x, 1.0, -1.6))
	if K.kind == "crown": crown_ = crown(); add_child(crown_)
	dress()
func finish_line(th: Array) -> void:
	if K.kind != "crown": super(th); return
	var y: float = K.y; deck(goal + .1, goal - 9.6, y, y, pattern("check", UI.GOLD.lightened(.3), UI.GOLD, .5), UI.GOLD)
	Make.add(self, Make.tube(1.5, 1.8, .16, 32), Make.mat(RED, .5), Vector3(0, y + .03, goal - 6)); Make.add(self, Make.ring(1.45, 1.62), Make.mat(UI.GOLD, .25, 0, .5), Vector3(0, y + .1, goal - 6))
	for x: float in [-5.6, 5.6]: for d: float in [1.0, 9.0]: Make.add(self, Make.tube(.25, .32, 4.5), pattern("tape", UI.GOLD, CREAM, .5, true), Vector3(x, y + 2.2, goal - d)); Make.add(self, Make.ball(.5), Make.mat(RED, .25), Vector3(x, y + 4.7, goal - d))
func crown() -> Node3D:
	var n := Node3D.new(); var go := Make.mat(Color("#ffc933"), .18, .25, .5); Make.add(n, Make.tube(.72, .62, .42, 28), go); Make.add(n, Make.ring(.58, .74), go, Vector3(0, -.2, 0))
	for k in 6: var a := k * TAU / 6; Make.add(n, Make.tube(0, .26, .62, 5), go, Vector3(cos(a) * .6, .42, sin(a) * .6)); Make.add(n, Make.ball(.13), Make.mat([RED, UI.TEAL][k % 2], .15, .3), Vector3(cos(a) * .6, .8, sin(a) * .6))
	return n
func dress() -> void:            # the words on the screen
	ui = CanvasLayer.new(); ui.layer = 4; add_child(ui); var full := Control.new(); full.set_anchors_preset(Control.PRESET_FULL_RECT); full.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(full)
	card = UI.panel(Color("#ff5fa2"), 34, 30, 10); var v := UI.col(4); card.add_child(v); full.add_child(card); card.set_anchors_and_offsets_preset(Control.PRESET_CENTER); card.grow_horizontal = Control.GROW_DIRECTION_BOTH; card.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.add_child(UI.text(L.t("ROUND %d", "RUNDE %d") % (K.r + 1) if K.r < 2 else L.t("FINAL", "FINALE"), 34, UI.GOLD.lightened(.35), 1000, true)); v.add_child(UI.outline(UI.text(L.p(TITLES[K.kind]), 76, UI.CREAM, 1000, true), 16)); v.add_child(UI.text(L.p(HOWTO[K.kind]), 32, UI.CREAM, 800, true))
	v.add_child(UI.text((L.t("%d of %d get through", "%d von %d kommen weiter") % [K.q, K.n]) if K.r < 2 else L.t("Only one takes the crown", "Nur einer holt die Krone"), 28, UI.DARK, 900, true)); UI.ignore(card); if K.r > 0: UI.bounce(card, .5, .5)
	else: var c := card; c.visible = false; get_tree().create_timer(.9).timeout.connect(func() -> void: if is_instance_valid(c): c.visible = true; UI.bounce(c, .5, .5))
	count = UI.outline(UI.text("", 40, UI.CREAM, 1000, true), 12); full.add_child(count); count.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); count.grow_horizontal = Control.GROW_DIRECTION_BOTH; count.position.y -= 86
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	match n:
		"go": if card: var c := card; c.pivot_offset = c.size / 2; var t := c.create_tween().set_parallel(); t.tween_property(c, "scale", Vector2(.1, .1), .25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK); t.tween_property(c, "modulate:a", 0.0, .25)
		"bye": if a[0] == Game.me.own_screen(): verdict(false)
		"drop":
			var b := Make.add(self, Make.ball(.8), pattern("stripes", col(a[1]), CREAM, .5, true, .35), Vector3(a[0].x, height(a[0]) + 13, a[0].y)); var t := b.create_tween(); t.tween_property(b, "position:y", height(a[0]) + .7, .75).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			t.tween_property(b, "position", b.position * Vector3(1, 0, 1) + Vector3(4, height(a[0]) + 2, 3), .25); t.tween_property(b, "scale", Vector3.ZERO, .15); t.tween_callback(b.queue_free)
		"through":
			var own := Game.me.own_screen()
			if a[1] == 2:
				if a[0]: var w: int = a[0][0]; Game.me.hud.pop([nam(w) + " wins the crown!", nam(w) + " holt die Krone!"], col(w)); for k in 8: FX.burst(self, (figs[w].position if figs.has(w) else Vector3.ZERO) + Vector3(randf_range(-3, 3), 2 + k * .3, randf_range(-2, 2)), [UI.GOLD, RED, CREAM, UI.TEAL][k % 4], 16, 9)
			elif ids.has(own) and own in K["in"] and not (own in a[0]) and S.p.has(own) and S.p[own][2] & ALIVE: verdict(false)
			elif own in a[0]: verdict(true)
			elif not ids.has(own): Game.me.hud.pop(["%d get through!" % a[0].size(), "%d kommen weiter!" % a[0].size()], UI.GOLD)
func verdict(ok: bool) -> void:
	var l := UI.outline(UI.text(L.t("QUALIFIED!", "WEITER!") if ok else L.t("ELIMINATED!", "RAUS!"), 120, UI.GOLD if ok else Color("#ff6b5a"), 1000, true), 26); ui.add_child(l); l.set_anchors_and_offsets_preset(Control.PRESET_CENTER); l.grow_horizontal = Control.GROW_DIRECTION_BOTH; l.position.y -= 160; UI.bounce(l, .3, .5); var t := l.create_tween(); t.tween_interval(2.0); t.tween_property(l, "modulate:a", 0.0, .4); t.tween_callback(l.queue_free)
func height(p: Vector2) -> float: return ground(p.y) if race() else floor_roll(p.y) if K.kind == "roll" else 0.0
func view(dt: float) -> void:
	if S.get("r", -1) != K.r or not S.has("p"): return
	super(dt); var on := 0
	for i in S.p: if S.p[i][2] & ALIVE: on += 1
	for i in figs: if S.x == "out" and i in S.d: figs[i].mood = "cheer"
	if count: count.visible = S.x == "run"; count.text = (L.t("%d / %d through", "%d / %d im Ziel") % [S.d.size(), K.q] if K.kind == "race" else L.t("Take the crown!", "Hol die Krone!") if K.kind == "crown" else L.t("%d left, %d get through", "Noch %d, %d kommen weiter") % [on, K.q] if K.q > 1 else L.t("%d left", "Noch %d") % on)
	if gate_: gate_.rotation.x = 0.0; gate_.position.y = lerpf(gate_.position.y, 0.0 if S.x == "in" else -1.6, 1 - exp(-12 * dt))
	if crown_: crown_.position = crown_at(tv); crown_.rotation.y = tv * 1.6; if S.x == "out" and S.d and figs.has(S.d[0]): crown_.position = figs[S.d[0]].position + Vector3.UP * 2.7
	sync(marks, S.get("c", {}).keys().map(func(i: int) -> Array: return [i]), func(w: Array) -> Node: var n := Node3D.new(); add_child(n); Make.add(n, Make.ring(1.2, 1.5), Make.mat(col(w[0]), .5, .6), Vector3.ZERO, Vector3(1, .3, 1)); Make.label(n, nam(w[0]), Vector3(0, 1.0, 0), 40, col(w[0]).lightened(.3)); return n)
	for i in marks: var c: Array = S.c[i]; marks[i].position = marks[i].position.lerp(Vector3(c[0].x, height(c[0]) + .15, c[0].y), 1 - exp(-18 * dt)); marks[i].scale = Vector3.ONE * (1.0 if c[1] <= 0 else .55)
	if race():
		if S.x == "in": var u := clampf((time - K.go + 4.2) / 3.4, 0, 1); var z := lerpf(maxf(goal + 6, -95), 6.0, smoothstep(0, 1, u)); camz = z; camy = ground(z - 3); _home.origin = Vector3(0, camy + 9, z + 11)      # a look at what is coming
		return
	_home = fixed; cam.fov = 47
	for o in ob:
		match o[0]:
			"wall": var z := wall_z(o[2], tv); o[1].position = Vector3(0, 0 if z < 5.4 else -(z - 5.4) * 1.6, z); o[1].visible = z > -39 and z < 12 and tv > K.go - .5
			"roll": o[1].rotation.x = turn(o[3], tv)
	if K.kind == "hex": crumble_(dt)
func crumble_(dt: float) -> void:
	for c: int in S.b: if not falling.has(c): falling[c] = 0.0
	for c: int in falling:
		if falling[c] > 1.6: continue
		falling[c] += dt; var t: float = falling[c]; var l := c / hexes.size(); var k := c % hexes.size(); var mm: MultiMesh = ob[l][1].multimesh; var p := Vector3(hexes[k].x, -l * 5.0 - .25, hexes[k].y)
		if t < .7: p += Vector3(sin(t * 50), -t * .2, cos(t * 43)) * .05; mm.set_instance_color(k, mm.get_instance_color(k).lerp(CREAM, dt * 3))
		else: p.y -= (t - .7) * (t - .7) * 22
		mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * (1.0 if t < 1.5 else .001)), p))
