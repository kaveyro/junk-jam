extends Slap
# Everyone drives the same bumpy blanket in an own lane, so cars never touch each other. Eggs are loose cargo.
const X0 := -148.0
const STEP := 1.5
const N := 198
const GOAL := 138.0
const NEST := [-95.0, -50.0, -5.0, 40.0, 80.0, 112.0]
const EGG := .82
var pl := {}
var hs := PackedFloat32Array()
var eggs := {}                                # slot -> seat
var fin: Array = []
var stop := INF
# picture
var cars := {}
var wheels := {}
var focus := Vector2.ZERO

func hx(x: float) -> float: var q := clampf((x - X0) / STEP, 0, N - 1.001); var k := int(q); return lerpf(hs[k], hs[k + 1], q - k)
func lane(n: int) -> float: return (n - (ids.size() - 1) / 2.0) * minf(1.5, 9.0 / ids.size())
func setup() -> void:
	start(-20); ph.tall = false; ph.nap = false; hs.resize(N); var f := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]; var ramp := []
	for k in 6: ramp.append(-118.0 + k * 42 + rng.randf_range(-7, 7))
	for k in N:
		var x := X0 + k * STEP; var far := clampf((x + 132) / 250, 0, 1); var a := lerpf(.5, 1.75, far) * smoothstep(-134, -118, x) * (1 - smoothstep(GOAL - 12, GOAL - 3, x)); var h: float = a * (sin(x * .2 + f[0]) + .5 * sin(x * .43 + f[1])) + a * .12 * sin(x * 1.9 + f[2]) * float(sin(x * .05) > .2)
		for r: float in ramp: if x > r and x < r + 6: h += (x - r) * lerpf(.2, .29, far)
		hs[k] = h
	for k in range(1, N): hs[k] = clampf(hs[k], hs[k - 1] - 2.2, hs[k - 1] + .78)          # nothing nobody can climb
	ph.ground(X0, STEP, hs, {"fr": 1.0, "layer": 1, "tag": "road"}); half = true; ph.sub = 5
	for n in ids.size(): car(ids[n], n, X0 + 7 + rng.randf() * .3, 4 if ids.size() < 7 else 3)
	for k in 60: ph.step(1.0 / 60)
	K = {"h": hs}; pack()

func car(i: int, n: int, x: float, load_: int) -> void:
	var y := hx(x) + 1.05; var l := 2 << n; var opt := {"layer": l, "mask": 1 | l, "fr": .5, "bin": n}
	var c := ph.body(Vector2(x, y), [Phys.box(2.7, .34), Phys.box(.75, .85, Vector2(.98, .5)), Phys.box(.16, 1.0, Vector2(-1.3, .6), .16)], opt.merged({"dens": 2.0, "ad": .6, "fr": .7})); var o := {"c": c, "w": [], "m": [], "n": n, "cd": 0.0, "bad": 0.0, "fin": 0, "x": x, "nest": 0, "skill": rng.randf_range(.72, 1.0), "sl": [], "air": 0.0}
	for s: float in [-.88, .92]: var w := ph.body(Vector2(x + s, y - .38), [Phys.ball(.46)], opt.merged({"dens": 1.3, "fr": 1.6, "re": .15, "grp": 50 + n}, true)); ph.pin(c, w, Vector2(x + s, y - .38), 9.0); o.w.append(w); o.m.append(ph.twist(c, w, Phys.MOTOR, 0, 0.0))
	ph.grp[c] = 50 + n; pl[i] = o
	for k in load_: egg(i, Vector2(-.75 + k % 2 * .82 + (.41 if k > 1 and k < 3 else 0.0) , .62 + k / 2 * .85))
func egg(i: int, off: Vector2) -> void: var o: Dictionary = pl[i]; var l: int = 2 << o.n; var c: int = o.c; var s := put(ph.body(ph.at(c, off), [Phys.ball(.44 * EGG)], Prop.opt("egg", {"layer": l, "mask": 1 | l, "bin": o.n, "vel": ph.vel[c], "fr": 1.0, "re": 0.0, "dens": .4, "ang": ph.ang[c], "ad": 2.0})), "egg"); eggs[s] = i; o.sl.append(s)

func lead() -> float: return ids.map(func(i: int) -> float: return ph.pos[pl[i].c].x).max()
func tick(dt: float) -> void:
	var top_ := lead()
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); var c: int = o.c; var g := false; o.cd = maxf(0, o.cd - dt); var x := ph.pos[c].x; var gas := p.move.x if o.fin == 0 else 0.0
		for w: int in o.w: if ph.gnd[w] >= 0 and ph.tag[ph.gnd[w]] is String: g = true
		var back := clampf((top_ - x) / 26, 0, 1); var v := (12.5 + 4.5 * back) * kn("speed"); ph.fr[o.w[0]] = 1.6; o.air = 0.0 if g else o.air + dt
		for k in 2: ph.tw_x[o.m[k]] = -gas * v / .46; ph.tw_max[o.m[k]] = (13.0 if k == 0 else 9.0) * (1 + back * .5) * sqrt(kn("speed")) if absf(gas) > .1 else 14.0 if o.fin else 1.2
		if o.fin: for k in 2: ph.tw_x[o.m[k]] = 0.0
		if not g: ph.om[c] -= gas * 9.5 * dt; ph.om[c] *= 1 - 1.4 * dt
		else: ph.om[c] *= 1 - 2.0 * dt
		if p.hit[0] and o.cd <= 0 and g and o.fin == 0: o.cd = 1.3; snd("honk", rng.randf_range(.9, 1.3)); fx("act", [i, "jump"]); for b: int in [c] + o.w: ph.vel[b].y += 6.8
		if absf(wrapf(ph.ang[c], -PI, PI)) > 1.7 and (g or ph.vel[c].length() < 2.5) or ph.pos[c].y < -13 or ph.pos[c].distance_to(ph.pos[o.w[0]]) > 3: o.bad += dt
		else: o.bad = 0.0
		if o.bad > .9: put_back(i, x)
		elif x < top_ - 27 and o.fin == 0: put_back(i, top_ - 14); lose(i, 1); fx("at", [Vector3(top_ - 14, hx(top_ - 14) + 3, lane(o.n)), ["Towed! -1", "Abgeschleppt! -1"], Game.me.color(i)])
		if o.nest < NEST.size() and x > NEST[o.nest]:
			o.nest += 1
			if o.sl.size() < 5: egg(i, Vector2(-.4, 3.0)); snd("pop"); fx("at", [Vector3(x, hx(x) + 3, lane(o.n)), ["+1 egg", "+1 Ei"], Game.me.color(i)])
		if x > GOAL and o.fin == 0: fin.append(i); o.fin = fin.size(); o["keep"] = o.sl.size(); snd("win" if fin.size() == 1 else "right"); fx("burst", [Vector3(x, hx(x) + 2, lane(o.n)), Game.me.color(i), 20]); fx("at", [Vector3(x, hx(x) + 3, lane(o.n)), "%d." % o.fin, Game.me.color(i)]); if fin.size() == 1: stop = time + 13
	for s: int in eggs:                                      # straw in the tray: eggs like to stay, big bumps still throw them out
		var b: int = slots[s]; var c: int = pl[eggs[s]].c; var q := ph.to_local(c, ph.pos[b])
		if q.x > -1.3 and q.x < .7 and q.y > 0 and q.y < 1.9: ph.vel[b] += (ph.speed_at(c, ph.pos[b]) - ph.vel[b]) * minf(1, 7 * dt)
	var new := phys(dt); thuds(dt, 6.0)
	for s: int in eggs.keys():
		var b: int = slots[s]; var i: int = eggs[s]
		if pl[i].fin: continue
		var gr := ph.gnd[b]
		if gr >= 0 and ph.tag[gr] is String or ph.pos[b].distance_to(ph.pos[pl[i].c]) > 7: crack(s)
	if new: pack()
	if fin.size() == ids.size() or time > stop: over = true
func crack(s: int) -> void: var i: int = eggs[s]; var q := ph.pos[slots[s]]; eggs.erase(s); pl[i].sl.erase(s); toss(s); snd("splat", 1.2); fx("splat", [Vector3(q.x, hx(q.x), lane(pl[i].n))])
func lose(i: int, n: int) -> void: for k in n: if pl[i].sl: crack(pl[i].sl[-1])
func put_back(i: int, x: float) -> void:      # on its wheels again, with the cargo that is left
	var o: Dictionary = pl[i]; o.bad = 0.0; var y := hx(x) + 1.3; var sl := atan2(hx(x + 1) - hx(x - 1), 2.0); var c: int = o.c; var v := Vector2(4, 1); ph.move_to(c, Vector2(x, y), sl); ph.vel[c] = v; ph.om[c] = 0
	for k in 2: ph.move_to(o.w[k], ph.at(c, Vector2([-.88, .92][k], -.38)), 0); ph.vel[o.w[k]] = v; ph.om[o.w[k]] = 0
	for k in o.sl.size(): var b: int = slots[o.sl[k]]; ph.move_to(b, ph.at(c, Vector2(-.75 + k % 2 * .82, .7 + k / 2 * .85)), sl); ph.vel[b] = v; ph.om[b] = 0
	fx("burst", [Vector3(x, y, lane(o.n)), Color.WHITE, 8]); snd("pop", .8)

func pts(i: int) -> float: var o: Dictionary = pl[i]; return float(o.sl.size() * 3 + (ids.size() - o.fin if o.fin else 0)) if o.fin else o.sl.size() * 3 * clampf((ph.pos[o.c].x - X0) / (GOAL - X0), 0, 1) * .8
func pack() -> void:
	var l := []; for i in ids: l.append_array([pl[i].c] + pl[i].w)
	S = {"d": pack_b(l), "v": ids.map(func(i: int) -> Array: return [ph.vel[pl[i].c].snapped(Vector2.ONE * .1), pl[i].sl.size(), pl[i].fin, int(pl[i].air > .25)]), "o": PackedByteArray(slot_owner()), "l": snappedf(lead(), .1)}; send_slots()
func slot_owner() -> Array: return range(slots.size()).map(func(s: int) -> int: return ids.find(eggs[s]) if eggs.has(s) else 0)
func rank() -> Array: return rank_by(func(i: int) -> float: return snappedf(pts(i) + (.001 * ph.pos[pl[i].c].x if not pl[i].fin else .5 - pl[i].fin * .05), .001))
func chip(id: int) -> String: var v: Array = S.v[ids.find(id)] if S.has("v") else [0, 0, 0]; return "●".repeat(v[1]) + (" %d." % v[2] if v[2] else "")

func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; var c: int = o.c; var x := ph.pos[c].x; var v := ph.vel[c].x; var a := wrapf(ph.ang[c], -PI, PI); var sl := atan2(hx(x + 3) - hx(x + 1), 2.0)
	if o.air > .12: p.move = Vector2(clampf((a - sl) * 2.5 + ph.om[c] * .5, -1, 1), 0); return
	var want: float = (9.0 if sl > -.25 else 6.6) * o.skill + clampf((lead() - x) * .12, 0, 3) + (2.0 if sl > .3 else 0.0); var drop := hx(x + 4) < hx(x + 2) - 1.3
	if drop: want *= .75
	p.move = Vector2(clampf((want - v) * .8, -.8, 1), 0)
	if a - atan2(hx(x + 1) - hx(x - 1), 2.0) > .5: p.move.x = -.3
	if rng.randf() < .002 or v < .6 and time > 3 and rng.randf() < .04: p.tap(0)

# ---------------------------------------------------------------- picture
func slot_z(i: int) -> float: return lane(S.o[i]) if S.has("o") and i < S.o.size() else 0.0
func picture(kind: String, _s: int) -> Node3D: var n := Prop.node(kind); n.scale = Vector3.ONE * EGG; return n
func build() -> void:
	hs = PackedFloat32Array(K.h); Make.world(self, Color("#4a9fc0"), Color("#f4e0b0"), dark(), Color("#fff1d6"), Vector3(-48, -30, 0), 0); camera(Vector3(X0 + 12, 8, 24), Vector3(X0 + 12, 2, 0), 40)
	var V := PackedVector3Array(); var Nn := PackedVector3Array(); var C := PackedColorArray(); var I := PackedInt32Array(); var W := 7.5; var pal := [Color("#e8705a"), Color("#f2c14e"), Color("#5fb3a5"), Color("#e9e0c8"), Color("#7a9fd4"), Color("#d98cae")]
	for k in N - 1:                                              # patchwork blanket: five strips wide, front hangs down
		var x := X0 + k * STEP; var n := Vector3(hs[k] - hs[k + 1], STEP, 0).normalized()
		for q in 5:
			var z0 := -W + q * W * 2 / 5; var z1 := z0 + W * 2 / 5; var b := V.size(); var c: Color = pal[(k / 3 * 2 + q * 3 + (k / 3) % 4) % 6]; if k % 3 == 2: c = c.lightened(.05)
			V.append_array([Vector3(x, hs[k], z0), Vector3(x + STEP, hs[k + 1], z0), Vector3(x + STEP, hs[k + 1], z1), Vector3(x, hs[k], z1)]); for e in 4: Nn.append(n); C.append(c)
			I.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
		for q in 2:
			var b := V.size(); var y0 := -q * 1.1; var y1 := -1.1 if q == 0 else -26.0; var c: Color = pal[(k / 3 * 2) % 6].darkened(.12) if q == 0 else Color("#8a5535").lightened(.04 * (k / 4 % 2)); V.append_array([Vector3(x, hs[k] + y0, W), Vector3(x + STEP, hs[k + 1] + y0, W), Vector3(x + STEP, hs[k + 1] + y1, W), Vector3(x, hs[k] + y1, W)]); for e in 4: Nn.append(Vector3.BACK); C.append(c)
			I.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = Nn; arr[Mesh.ARRAY_COLOR] = C; arr[Mesh.ARRAY_INDEX] = I; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	Prop.mesh("egg"); Make.add(self, am, Prop._mat)
	for part in 6:                                               # giant things behind the blanket, in chunks so that the camera draws only some
		var j := Junk.new(); var r := RandomNumberGenerator.new(); r.seed = part + 3; var x := X0 - 10 + part * 52
		while x < X0 - 10 + (part + 1) * 52: var s := r.randf_range(1.5, 2.6); j.thing(["books", "mug", "pot", "spool", "ball", "jar", "bulb", "tree", "die", "tape", "lemon", "ring"][r.randi() % 12], Vector3(x, hx(x) - 1.6, -W - 4 - r.randf() * 2), r.randf_range(-.8, .8), s, r.randi() % 7); x += 4.6 + s * 1.7
		x = X0 - 10 + part * 52; j.box(Vector3(52, 70, .4), Color("#9ccbd0"), Vector3(x + 26, 10, -22), Vector3.ZERO, .02); for q in 7: j.box(Vector3(3.2, 70, .1), Color("#8dbfc6"), Vector3(x + 4 + q * 7.43, 10, -21.7), Vector3.ZERO, .02)
		j.bake(self, .8)
	for g: float in [GOAL, X0 + 10]:                              # arch at the start and the finish
		var y := hx(g); var j := Junk.new(); for z: float in [-W + .3, W - .3]: j.tube(.25, .3, 6.5, Color("#f4ead2"), Vector3(g, y + 3.2, z)); j.ball(.45, Color("#ef6a2f"), Vector3(g, y + 6.7, z))
		for q in 20: j.box(Vector3(.18, .7, .74), UI.DARK if q % 2 else Color.WHITE, Vector3(g, y + 6.2, -W + .75 + q * .72), Vector3.ZERO, .02); j.box(Vector3(.18, .7, .74), Color.WHITE if q % 2 else UI.DARK, Vector3(g, y + 5.5, -W + .75 + q * .72), Vector3.ZERO, .02)
		j.bake(self)
	for g: float in NEST:
		var j := Junk.new(); var y := hx(g); j.tube(.2, .2, 9, Color("#8a5535"), Vector3(g, y + 4.4, -W + .4)); j.box(Vector3(.4, .3, 9), Color("#8a5535"), Vector3(g, y + 8.6, -W + 4.5), Vector3.ZERO, .08)
		for q in 14: j.box(Vector3(2.2, .2, .3), Color("#c9973f").lightened(q % 3 * .1), Vector3(g, y + 8.8, -W + 6.2), Vector3(0, q * .45, .12 * (q % 3 - 1)), .06)
		for q in 4: j.ball(.42, Color("#f4e2c4"), Vector3(g - .45 + q % 2 * .9, y + 9.2, -W + 5.8 + q / 2 * .8), Vector3(1, 1.2, 1))
		j.bake(self)
	for n in ids.size():
		var i: int = ids[n]; var c := Game.me.color(i); var h := Node3D.new(); add_child(h); cars[i] = h; var j := Junk.new(); j.box(Vector3(2.7, .34, 1.15), c, Vector3.ZERO, Vector3.ZERO, .12); j.box(Vector3(.75, .6, 1.1), c.lightened(.12), Vector3(.98, .38, 0), Vector3.ZERO, .14); j.box(Vector3(.16, 1.0, 1.1), c, Vector3(-1.3, .6, 0), Vector3(0, 0, .16), .06); j.box(Vector3(1.7, .3, .1), c.darkened(.15), Vector3(-.4, .25, -.52), Vector3.ZERO, .04); j.box(Vector3(1.7, .16, .1), c.darkened(.15), Vector3(-.4, .18, .52), Vector3.ZERO, .04)
		for z: float in [-.36, .36]: j.ball(.13, Color("#fff0a8"), Vector3(1.37, .32, z)); j.box(Vector3(.12, .16, 1.0), Color("#d8dde0"), Vector3(1.38, .02, 0), Vector3.ZERO, .05)
		j.box(Vector3(.6, .3, .06), Color("#f2bd2c"), Vector3(-.35, .04, .6), Vector3.ZERO, .02); j.bake(h); var f := Fig.of(i); f.scale = Vector3.ONE * .78; f.position = Vector3(.95, .58, 0); f.rotation.y = 1.0; f.set_dark(dark()); h.add_child(f); figs[i] = f; var ws := []
		for q in 2: var w := Junk.new(); w.tube(.46, .46, .3, UI.DARK, Vector3(0, 0, .52), Vector3(PI / 2, 0, 0), 18); w.tube(.46, .46, .3, UI.DARK, Vector3(0, 0, -.52), Vector3(PI / 2, 0, 0), 18); w.tube(.24, .24, .06, c.lightened(.3), Vector3(0, 0, .69), Vector3(PI / 2, 0, 0), 12); w.box(Vector3(.5, .08, .04), Color("#f4ead2"), Vector3(0, 0, .72), Vector3.ZERO, .01); ws.append(w.bake(self))
		wheels[i] = ws
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	if n == "splat": FX.burst(self, a[0] + Vector3.UP * .3, Color("#f2b134"), 8); FX.burst(self, a[0] + Vector3.UP * .3, Color("#f7efe0"), 8); var m := Make.add(self, Make.ball(.5), Make.mat(Color("#fbf6ea"), .3), a[0], Vector3(1.4, .12, .8)); Make.add(m, Make.ball(.25), Make.mat(Color("#f2a31f"), .3), Vector3(0, .1, 0), Vector3(.8, 4, 1)); get_tree().create_timer(5).timeout.connect(func() -> void: if is_instance_valid(m): m.queue_free())
func view(dt: float) -> void:
	show_slots(dt); var lo := INF; var hi := -INF; var hy := 0.0
	for n in ids.size():
		var i: int = ids[n]; var z := lane(n); glide(cars[i], p_of(S.d, n * 3), a_of(S.d, n * 3), dt, z, 40)
		for q in 2: glide(wheels[i][q], p_of(S.d, n * 3 + 1 + q), a_of(S.d, n * 3 + 1 + q), dt, z, 40)
		var x: float = cars[i].position.x; lo = minf(lo, x); hi = maxf(hi, x); var v: Array = S.v[n]; var f: Fig = figs[i]; if Game.me.flow.phase == "play": f.mood = "cheer" if v[2] else "scared" if v[3] else "sit"
	lo = maxf(lo, hi - 26); var w := clampf(hi - lo + 12, 18, 38); var cx := (lo + hi) / 2 + 1.5; hy = (hx(lo) + hx(hi) + hx(cx)) / 3; var k := 1 - exp(-4 * dt); focus = focus.lerp(Vector2(w, hy), k) if focus else Vector2(w, hy)
	var d := focus.x / 1.294; var ox := _home.origin.x; var nx := lerpf(ox, cx, 1 - exp(-7 * dt)) if absf(ox - cx) < 20 else cx; _home = Transform3D(Basis(), Vector3(nx, focus.y + 3.2 + d * .3, d + 3)).looking_at(Vector3(nx, focus.y + 1.6, 0))
