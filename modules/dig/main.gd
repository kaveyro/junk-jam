extends Arena
const C := 1.25; const GW := 18; const GH := 10             # holes sit on a grid
const BAND := [1.7, 3.2, 5.0, 7.5]                            # burning, hot, warm, cold, ice cold
const HEAT := [Color("#ff3a24"), Color("#ff9a2a"), Color("#ffe04a"), Color("#6fc4f0"), Color("#3a68d8")]
const WORD := [["Burning!", "Brennend heiß!"], ["Hot!", "Heiß!"], ["Warm", "Warm"], ["Cold", "Kalt"], ["Ice cold", "Eiskalt"]]
const VAL := [2, 3, 5]                                        # teapot, crown, golden duck
var pts := {}
var effort := {}
var carry := {}              # seat -> kind
var chest: Array = []        # hidden {p, k}
var hole := {}               # cell -> {t (seconds left), h (heat)}
var lie: Array = []          # on the ground [n, k, pos, not before]
var crab: Array = []         # {p, d}
var num := 0
# picture
var disc: MultiMeshInstance3D
var glow: MultiMeshInstance3D
var ln := {}
var tool_ := {}
var load_ := {}
var crn := []
var bucket := {}
var fill_ := {}

static func cell(p: Vector3) -> int: return clampi(floori(p.x / C + GW / 2.0), 0, GW - 1) + GW * clampi(floori(p.z / C + GH / 2.0), 0, GH - 1)
static func at(c: int) -> Vector3: return Vector3((c % GW - GW / 2.0 + .5) * C, 0, (c / GW - GH / 2.0 + .5) * C)
func home(i: int) -> Vector3: var a := TAU * ids.find(i) / ids.size() + (PI if ids.size() == 2 else .39); var v := Vector2(cos(a) * 14, sin(a) * 9.5); return Vector3(clampf(v.x, -11.9, 11.9), 0, clampf(v.y, -6.4, 6.4))
func setup() -> void:
	area = Rect2(-13, -7.5, 26, 15)
	for i in ids: add_pl(i, home(i) * .8); pts[i] = 0; effort[i] = 0
	for k in 2 + ids.size() / 2: hide_()
	put()
func hide_() -> void:
	var p := Vector3.ZERO
	for q in 40:
		p = at(rng.randi() % (GW * GH)); if not hole.has(cell(p)) and chest.all(func(c: Dictionary) -> bool: return c.p.distance_to(p) > 4) and ids.all(func(i: int) -> bool: return home(i).distance_to(p) > 2.6): break
	chest.append({"p": p, "k": 2 if rng.randf() < .12 + time * .003 else rng.randi() % 2}); heat_all()
func heat(p: Vector3) -> int:
	var d := INF; for c in chest: d = minf(d, c.p.distance_to(p))
	for k in 4: if d <= BAND[k]: return k
	return 4
func heat_all() -> void: for c in hole: hole[c].h = heat(at(c))
func put() -> void:
	var b := PackedByteArray(); for c in hole: b.append(c); b.append(hole[c].h); b.append(int(clampf(hole[c].t * 25, 0, 255)))
	S = {"h": b, "s": pts, "y": carry, "l": lie.map(func(x: Array) -> Array: return [x[0], x[1], x[2]]), "k": crab.map(func(c: Dictionary) -> Vector2: return Vector2(c.p.x, c.p.z))}; pack()
func lose(i: int, v: Vector3) -> void:
	if not carry.has(i): return
	num += 1; var q: Vector3 = pl[i].p + v * .12; lie.append([num, carry[i], Vector3(clampf(q.x, -12, 12), 0, clampf(q.z, -6.6, 6.6)), time + .35]); carry.erase(i); snd("pop", .8); fx("at", [pl[i].p, ["Whoops!", "Hoppla!"], Color("#ff9a7a")])
func tick(dt: float) -> void:
	for c in hole.keys(): hole[c].t -= dt; if hole[c].t <= 0: hole.erase(c)
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); var dg: float = mem(i, "dig", 0.0); o.carry = carry.has(i)
		if dg > 0:                                              # digging takes a moment
			dg -= dt * kn("speed"); remember(i, "dig", dg); var v := Pad.new(); walk(i, v, dt)
			if o.stun > 0: remember(i, "dig", 0.0)
			elif dg <= 0: open_(i, mem(i, "at", 0))
			continue
		var c := cell(o.p); walk(i, p, dt, (6.9 if not o.carry else 5.7) * (.72 if hole.has(c) else 1.0))
		if o.stun > 0: continue
		if p.hit[1]: for e in shove(i, 2.0, 13, .7, .4): lose(e, Vector3(sin(o.f), 0, cos(o.f)) * 13)
		if p.hit[2] and mem(i, "d", 0.0) <= time: var cd: float = o.cd; o.cd = 0; dash(i, 14, cd); remember(i, "d", time + 1.6)
		if p.hit[0] and not o.carry and not o.air:
			c = cell(o.p + Vector3(sin(o.f), 0, cos(o.f)) * .5)
			if hole.has(c): snd("tick", .6)
			else: remember(i, "dig", .42); remember(i, "at", c); snd("step", .8); fx("act", [i, "punch"]); fx("spade", [i])
		for x in lie.duplicate():
			if carry.has(i) or x[3] > time or x[2].distance_to(o.p) > 1.2: continue
			lie.erase(x); carry[i] = x[1]; o.safe = 1.0; snd("coin", .8)
		if carry.has(i) and o.p.distance_to(home(i)) < 1.7:
			var v: int = VAL[carry[i]] * (2 if left() < 20 else 1); pts[i] += v; carry.erase(i); snd("right"); snd("coin", 1.2); fx("at", [home(i), "+%d" % v, UI.GOLD]); fx("burst", [home(i) + Vector3.UP * 1.4, UI.GOLD, 24]); fx("bank", [i])
	bump()
	if time > 18 and crab.size() < 1 + int(time / 35) + ids.size() / 5: crab.append({"p": Vector3((-13.0 if rng.randf() < .5 else 13.0), 0, rng.randf_range(-6, 6)), "d": 0.0}); snd("tick", .5)
	for c in crab:
		c.d += rng.randf_range(-3, 3) * dt; var v := Vector3(cos(c.d), 0, sin(c.d) * .5); c.p += v * 3.2 * dt * kn("speed"); if absf(c.p.x) > 12.4 or absf(c.p.z) > 6.8: c.d = atan2(-c.p.z, -c.p.x)
		for i in ids: if pl[i].safe <= 0 and pl[i].p.y < .5 and pl[i].p.distance_to(c.p) < 1.0: var d: Vector3 = (pl[i].p - c.p).normalized(); lose(i, d * 9); push(i, d * 9 + Vector3.UP * 9, .5); pl[i].safe = 1.3; snd("buzz", 2.0); fx("at", [pl[i].p, ["Ouch!", "Autsch!"], Color("#ff7a5a")])
	if left() < 20 and left() + dt >= 20: fx("say", [["Tide is coming! Double!", "Die Flut kommt! Alles doppelt!"], Color("#8fd8f0")]); snd("whistle")
	put()
func open_(i: int, c: int) -> void:
	if hole.has(c): return
	effort[i] += 1; var p := at(c); fx("burst", [p + Vector3.UP * .2, Color("#e0bd78"), 10]); snd("hit", 1.5)
	for x in chest:
		if x.p.distance_to(p) < .8:
			chest.erase(x); hole[c] = {"t": 5.0, "h": 0}; carry[i] = x.k; pl[i].safe = 1.0; hide_(); snd("ding", 1.2); snd("right"); fx("shake", [.3]); fx("burst", [p + Vector3.UP * .6, UI.GOLD, 26])
			fx("at", [p, [["Teapot!", "Teekanne!"], ["Crown!", "Krone!"], ["Golden duck!", "Goldene Ente!"]][x.k], UI.GOLD]); return
	var h := heat(p); hole[c] = {"t": 14.0, "h": h}; fx("at", [p, WORD[h], HEAT[h].lightened(.25)]); snd("beep", [2.0, 1.6, 1.2, .8, .6][h])
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i] * 100 + effort[i])
func chip(id: int) -> String: return "%d" % S.s[id] if S.has("s") else ""
func bot(id: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[id]; p.move = Vector2.ZERO
	for c in crab: var d: Vector3 = o.p - c.p; if d.length() < 1.9 and id % 3: p.move = Vector2(d.x, d.z).normalized(); return
	if carry.has(id):
		go(id, p, home(id), .2); if rng.randf() < .01: p.tap(2)
		return
	for x in lie: if x[2].distance_to(o.p) < (6.0 if ids.size() < 5 else 3.5): go(id, p, x[2], .1); return
	for e in ids:
		if e != id and carry.has(e) and pl[e].p.distance_to(o.p) < 5.5 and (id + e) % (4 if ids.size() < 5 else 2):
			if go(id, p, pl[e].p + pl[e].v * .2, .2) < 1.8 and rng.randf() < .12: p.tap(1)
			return
	var w: float = mem(id, "w", 0.0) - dt; remember(id, "w", w)
	if w <= 0 or hole.has(mem(id, "go", 0)):                      # which spot fits what the holes say?
		var best := 0; var bs := -INF
		for k in 30:
			var c := rng.randi() % (GW * GH); if hole.has(c): continue
			var q := at(c); var s: float = -q.distance_to(o.p) * .28 + rng.randf() * 2.2
			for h: int in hole:
				var d := at(h).distance_to(q); var l: int = hole[h].h; var low: float = 0.0 if l == 0 else BAND[l - 1]
				if d < low: s -= 3
				elif l < 3 and d <= BAND[l]: s += [5.0, 3.0, 1.2][l]
			for e in ids: if e != id and pl[e].p.distance_to(q) < 1.6: s -= 1
			if s > bs: bs = s; best = c
		remember(id, "go", best); remember(id, "w", rng.randf_range(2.0, 3.5))
	if go(id, p, at(mem(id, "go", 0)), .35) < .6:
		if rng.randf() < .14: p.tap(0)
	elif near(id) and pl[near(id)].p.distance_to(o.p) < 1.6 and rng.randf() < .006: p.tap(1)

# --- picture ---
func build() -> void:
	area = Rect2(-13, -7.5, 26, 15); Make.world(self, Color("#5aa8a0"), Color("#f2e2b0"), knob.has("dark")); camera(Vector3(0, 21.5, 15), Vector3(0, 0, .5), 41)
	var j := Junk.new(); var g := RandomNumberGenerator.new(); g.seed = 9; j.box(Vector3(27, .5, 16), Color("#dcb673"), Vector3(0, -.25, 0), Vector3.ZERO, .05)
	for k in 70: j.ball(g.randf_range(.5, 1.5), Color("#dcb673").lightened(g.randf_range(-.02, .07)), Vector3(g.randf_range(-12.6, 12.6), -.03, g.randf_range(-7.2, 7.2)), Vector3(1.3, .06, .9))          # small dunes
	for s: float in [-1, 1]:
		j.box(Vector3(30, 1.5, 1.3), Color("#c9583f") if s < 0 else Color("#3f8fb0"), Vector3(0, -.2, s * 8.5), Vector3.ZERO, .2); j.box(Vector3(1.3, 1.5, 17), Color("#e0a83a") if s < 0 else Color("#5aa05a"), Vector3(s * 14.1, -.2, 0), Vector3.ZERO, .2)
		for z: float in [-1, 1]: j.tube(1.1, 1.1, .3, Color("#f0e2c0"), Vector3(s * 14.1, .65, z * 8.5), Vector3.ZERO, 28)
	var ca := Vector3(-16.8, -.9, -7.5)                            # sand castle, spade, pinwheel, ball, starfish
	for k in 4: var q := ca + Vector3((k % 2) * 2.6 - 1.6, 0, (k / 2) * 2.6 - 1.0); j.tube(.85, 1.05, 2.6, Color("#d4a860"), q + Vector3.UP * 1.2); j.tube(1.05, 1.05, .4, Color("#deb873"), q + Vector3.UP * 2.5); for a in 5: j.box(Vector3(.35, .4, .35), Color("#deb873"), q + Vector3(cos(a * 1.26) * .8, 2.85, sin(a * 1.26) * .8), Vector3(0, -a * 1.26, 0), .06)
	j.box(Vector3(2.8, 1.6, 2.8), Color("#d4a860"), ca + Vector3(-.3, .8, .3)); j.tube(.05, .05, 1.8, Color("#8a4e2b"), ca + Vector3(1.0, 3.4, 1.6)); j.box(Vector3(1.1, .6, .06), Color("#e0453a"), ca + Vector3(1.6, 4.0, 1.6), Vector3.ZERO, .02)
	j.ball(1.9, Color("#efe6d2"), Vector3(17.2, .3, -6.4)); for k in 3: j.part(Make.ring(1.5, 1.95), Junk.COL[k * 2], Vector3(17.2, .3, -6.4), Vector3(1, 1, 1), Vector3(0, k * 1.05, PI / 2))
	j.box(Vector3(.4, .3, 4.2), Color("#e8c04a"), Vector3(17.2, -.6, 1.4), Vector3(0, .3, 0), .12); j.box(Vector3(1.8, .3, 2.2), Color("#d9483a"), Vector3(18.0, -.6, 4.2), Vector3(0, .3, 0), .14); j.box(Vector3(1.4, .3, .4), Color("#e8c04a"), Vector3(16.5, -.6, -.7), Vector3(0, .3, 0), .12)
	for k in 5: j.box(Vector3(.6, .35, 1.7), Color("#e8784a"), Vector3(-17, -.7, 3) + Vector3(sin(k * 1.257), 0, cos(k * 1.257)) * .8, Vector3(0, k * 1.257, 0), .17)
	for k in 5: j.thing(["tree", "pot", "tree", "pot", "tree"][k], Vector3([-9, -3, 3, 8.6, 13][k], -1, -12), k, 1.5, k)
	j.bake(self, .85)
	disc = many(Make.tube(.62, .5, .06, 20), Make.mat(Color("#8f6a3a"), .95)); var gm := StandardMaterial3D.new(); gm.vertex_color_use_as_albedo = true; gm.vertex_color_is_srgb = true; gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glow = many(Make.ball(.3), gm, true); make_figs()
	for i in ids:
		var c := Game.me.color(i); var b := Node3D.new(); b.position = home(i); add_child(b); bucket[i] = b; Make.add(b, Make.tube(1.0, .72, 1.3, 32), Make.mat(c), Vector3(0, .65, 0)); Make.add(b, Make.ring(.88, 1.12), Make.mat(c.lightened(.25)), Vector3(0, 1.3, 0)); Make.add(b, Make.ring(1.0, 1.1), Make.mat(Color("#f4efe2")), Vector3(0, 1.35, 0), Vector3(1, .7, 1), Vector3(1.0, 0, 0)); Make.add(b, Make.ring(1.45, 1.65), Make.mat(c, .5, .3), Vector3(0, .03, 0), Vector3(1, .2, 1))
		fill_[i] = Make.add(b, Make.ball(.85), Make.mat(UI.GOLD, .25, .35), Vector3(0, .6, 0), Vector3(1, .5, 1))
		var s := Node3D.new(); s.position = Vector3(.66, .8, .25); figs[i].add_child(s); tool_[i] = s; Make.add(s, Make.pill(.06, 1.1), Make.mat(Color("#d9a566")), Vector3(0, .1, 0)); Make.box(s, Vector3(.42, .55, .09), c.lightened(.2), Vector3(0, -.55, 0), .04)
		load_[i] = [Node3D.new(), -1]; load_[i][0].position = Vector3(0, 2.0, .1); figs[i].add_child(load_[i][0])
	for k in 6: var n := Node3D.new(); add_child(n); crn.append(n); var red := Make.mat(Color("#e0502f")); Make.add(n, Make.ball(.5), red, Vector3(0, .4, 0), Vector3(1.3, .65, 1)); for s: float in [-1, 1]: Make.add(n, Make.ball(.13), Make.mat(Color.WHITE, .2), Vector3(s * .2, .85, .3)); Make.add(n, Make.ball(.07), Make.mat(Color("#1b1210")), Vector3(s * .2, .87, .4)); Make.add(n, Make.ball(.24), red, Vector3(s * .85, .5, .45), Vector3(1.2, .8, 1)); for q in 3: Make.add(n, Make.pill(.06, .6), red, Vector3(s * .65, .2, q * .25 - .3), Vector3.ONE, Vector3(0, 0, s * .9))
func many(m: Mesh, mt: Material, col := false) -> MultiMeshInstance3D: var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = col; mm.mesh = m; mm.instance_count = GW * GH; mm.visible_instance_count = 0; var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = mt; add_child(n); return n
func prize(to: Node3D, k: int) -> void:
	match k:
		0: Make.add(to, Make.ball(.5), Make.mat(Color("#4aa8a0"), .15), Vector3(0, .45, 0), Vector3(1, .85, 1)); Make.add(to, Make.ball(.12), Make.mat(UI.GOLD), Vector3(0, .95, 0)); Make.add(to, Make.tube(.07, .14, .6), Make.mat(Color("#4aa8a0"), .15), Vector3(.62, .55, 0), Vector3.ONE, Vector3(0, 0, -.8)); Make.add(to, Make.ring(.18, .28), Make.mat(Color("#4aa8a0"), .15), Vector3(-.55, .45, 0), Vector3.ONE, Vector3(PI / 2, 0, 0))
		1: Make.add(to, Make.tube(.55, .45, .4), Make.mat(UI.GOLD, .2, .3), Vector3(0, .25, 0)); for a in 6: Make.add(to, Make.tube(0, .15, .4, 8), Make.mat(UI.GOLD, .2, .3), Vector3(cos(a * 1.05) * .48, .6, sin(a * 1.05) * .48)); Make.add(to, Make.ball(.09), Make.mat(Color("#e0304a"), .1, .6), Vector3(cos(a * 1.05) * .5, .28, sin(a * 1.05) * .5))
		2: var g := Make.mat(Color("#ffcf3a"), .1, .55); Make.add(to, Make.ball(.55), g, Vector3(0, .45, 0), Vector3(1, .8, 1.25)); Make.add(to, Make.ball(.36), g, Vector3(0, 1.0, .35)); Make.add(to, Make.ball(.16), Make.mat(Color("#ff8a1f")), Vector3(0, .95, .72), Vector3(1.4, .5, 1.1)); for s: float in [-.16, .16]: Make.add(to, Make.ball(.06), Make.mat(Color("#1b1210")), Vector3(s, 1.12, .64))
func view(dt: float) -> void:
	show_figs(dt); if not S.has("h"): return
	var b: PackedByteArray = S.h; var n := b.size() / 3; disc.multimesh.visible_instance_count = n; glow.multimesh.visible_instance_count = n; var k := 1 - exp(-18 * dt)
	for q in n:
		var p := at(b[q * 3]); var h: int = b[q * 3 + 1]; var s := minf(1, b[q * 3 + 2] / 60.0); disc.multimesh.set_instance_transform(q, Transform3D(Basis.from_scale(Vector3(s, 1, s)), p + Vector3.UP * .03))
		var r: float = s * (1.0 + (.18 * sin(time * [14, 9, 5, 2, 1][h]) if h < 3 else 0.0)) * [1.35, 1.15, 1.0, .8, .72][h]; glow.multimesh.set_instance_transform(q, Transform3D(Basis.from_scale(Vector3(r, r * .55, r)), p + Vector3.UP * .1)); glow.multimesh.set_instance_color(q, HEAT[h])
	sync(ln, S.l, func(l: Array) -> Node3D: var x := Node3D.new(); x.position = l[2]; add_child(x); prize(x, l[1]); return x)
	for l in S.l: ln[l[0]].rotation.y += dt * 2; ln[l[0]].position.y = .1 + absf(sin(time * 4)) * .3
	for q in crn.size(): crn[q].visible = q < S.k.size(); if crn[q].visible: var to := Vector3(S.k[q].x, 0, S.k[q].y); crn[q].position = crn[q].position.lerp(to, k); crn[q].position.y = absf(sin(time * 14 + q)) * .12; crn[q].rotation.y = sin(time * 3 + q) * .3
	for i in ids:
		var y: int = S.y.get(i, -1); var l: Array = load_[i]; tool_[i].visible = y < 0; tool_[i].rotation.x = lerpf(tool_[i].rotation.x, .3, 1 - exp(-7 * dt))
		if l[1] != y: l[1] = y; for c in l[0].get_children(): c.queue_free()
		if y >= 0 and l[0].get_child_count() == 0: prize(l[0], y)
		var u := minf(1, S.s[i] / 25.0); fill_[i].position.y = lerpf(.55, 1.25, u); fill_[i].visible = S.s[i] > 0; bucket[i].scale = bucket[i].scale.lerp(Vector3.ONE * (1.12 + sin(time * 8) * .06 if y >= 0 else 1.0), k)
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	if n == "spade": tool_[a[0]].rotation.x = -1.6
	elif n == "bank": bucket[a[0]].scale = Vector3(1.4, .7, 1.4)
