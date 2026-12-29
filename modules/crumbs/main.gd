extends Arena
# Tower defence. Everybody has an own purse: points for damage done, coins for the last hit and for every new wave. If the cake is gone, the game ends early.
const T := 2.0; const GW := 14; const GH := 8                 # tiles
const WAY := [Vector2i(-1, 1), Vector2i(4, 1), Vector2i(4, 5), Vector2i(1, 5), Vector2i(1, 7), Vector2i(7, 7), Vector2i(7, 2), Vector2i(10, 2), Vector2i(10, 5), Vector2i(12, 5)]
const KIND := [{"n": ["Pea shooter", "Erbsenrohr"], "c": 40, "r": 3.7, "d": 8.0, "w": .5}, {"n": ["Honey pump", "Honigpumpe"], "c": 50, "r": 3.3, "d": 4.0, "w": .8}, {"n": ["Popcorn cannon", "Popcornkanone"], "c": 80, "r": 4.8, "d": 20.0, "w": 1.8}]
const COL := [Color("#4fa84c"), Color("#e8a52a"), Color("#d9553a")]
const SPEED := [2.3, 3.7, 1.35]; const HP := [30.0, 19.0, 300.0]; const LOOT := [6, 5, 45]
const CAKE := 20
const HOLE := [0.0, 24.0, 50.0]                              # more and more holes open along the way, so everybody gets something to do
var holes := []
var tw := {}                 # host: tile -> [kind, level, owner, wait]
var an: Array = []           # host: ants [n, way travelled, hp, max, slow, kind, pos, start]
var pts := {}
var purse := {}
var sel := {}
var cake := CAKE
var n := 0
var wave := 0
var wt := 5.0
var queue_ := []
var qt := 0.0
var path := []
var plen := 0.0
var tnode := {}              # everyone: tile*8+level -> tower
var ants := {}               # everyone: n -> [pos, yaw, kind]
var mm := []
var slices := []
var gone := 0
var tag := {}
var ghost := {}
var ring_ := {}
static func at(c: Vector2i) -> Vector3: return Vector3((c.x - GW / 2.0 + .5) * T, 0, (c.y - GH / 2.0 + .5) * T)
func tile(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / T + GW / 2.0), floori(p.z / T + GH / 2.0))
func lay() -> void:
	area = Rect2(-GW * T / 2, -GH * T / 2, GW * T, GH * T); path = WAY.map(at); plen = 0
	for k in path.size() - 1: plen += path[k].distance_to(path[k + 1])
	plen -= 1.3                                             # they stop at the edge of the plate
func along(d: float) -> Vector3:
	for k in path.size() - 1:
		var l: float = path[k].distance_to(path[k + 1]); if d <= l: return path[k].lerp(path[k + 1], d / l)
		d -= l
	return path[-1]
static func road(c: Vector2i) -> bool:
	for k in WAY.size() - 1: var a: Vector2i = WAY[k]; var b: Vector2i = WAY[k + 1]; if c.x >= mini(a.x, b.x) and c.x <= maxi(a.x, b.x) and c.y >= mini(a.y, b.y) and c.y <= maxi(a.y, b.y): return true
	return false
static func plot(c: Vector2i) -> bool: return c.x >= 0 and c.y >= 0 and c.x < GW and c.y < GH and not road(c) and Vector2(c - WAY[-1]).length() > 1.5
func open_(c: Vector2i) -> bool: return plot(c) and not tw.has(c)
static func reach(k: int, lv: int) -> float: return KIND[k].r + lv * .45
static func cost(k: int, lv: int) -> int: return KIND[k].c * (lv + 1)

func setup() -> void:
	lay(); circle_spawn(3)
	for i in ids: pts[i] = 0.0; purse[i] = 95; sel[i] = ids.find(i) % 3
	K = {"t": [], "h": 1}; put()
func towers() -> void: K.t = tw.keys().map(func(c: Vector2i) -> Array: return [c.y * GW + c.x, tw[c][0], tw[c][1], tw[c][2]]); touch()
func put() -> void:                                        # an ant is two numbers: n + kind + slow, way + health
	var a := PackedInt32Array(); var w := {}
	for x in an: a.append(x[0] | x[5] << 16 | int(x[4] > 0) << 18); a.append(int(x[1] * 100) | int(clampf(x[2] / x[3], 0, 1) * 63) << 16)
	for i in ids: w[i] = int(pts[i])
	S = {"a": a, "c": cake, "m": purse, "s": sel, "w": w}; pack()
func hurt(x: Array, dmg: float, i: int) -> void:
	if x[2] <= 0: return
	pts[i] += minf(dmg, x[2]) * .1; x[2] -= dmg
	if x[2] <= 0:
		purse[i] += LOOT[x[5]]; an.erase(x); fx("burst", [x[6] + Vector3.UP * .4, Color("#5c3420"), 6]); snd("pop", 1.2)
		if x[5] == 2: fx("at", [x[6], "+%d" % LOOT[2], UI.GOLD]); fx("boom", [x[6] + Vector3.UP * .5, 2.2])
func tick(dt: float) -> void:
	wt -= dt; qt -= dt
	if wt <= 0 and queue_.is_empty() and left() > 9: next_wave()
	if queue_ and qt <= 0:
		var k: int = queue_.pop_front(); qt = maxf(.26, .85 - wave * .035 - ids.size() * .035) * (1.6 if k == 2 else 1.0)
		n += 1; var h: float = HP[k] * (1 + wave * .22 + wave * wave * .042) * (.5 + .1 * mini(ids.size(), 6)); var d: float = HOLE[n % int(K.h)]; an.append([n % 65536, d, h, h, 0.0, k, along(d), d])
	for x in an.duplicate():
		x[4] = maxf(0, x[4] - dt); x[1] += SPEED[x[5]] * (.45 if x[4] > 0 else 1.0) * kn("speed") * dt; x[6] = along(x[1])
		if x[1] >= plen:
			an.erase(x); cake = maxi(0, cake - (5 if x[5] == 2 else 1)); fx("shake", [.35]); snd("crack"); fx("at", [path[-1] + Vector3.UP, ["Yum!", "Mampf!"], Color("#ff9fb8")])
			if cake <= 0 and not over: over = true; fx("boom", [path[-1] + Vector3.UP, 4.0]); fx("say", [["The cake is gone!", "Der Kuchen ist weg!"], UI.ORANGE])
			elif cake == 6: fx("say", [["Save the cake!", "Rettet den Kuchen!"], UI.ORANGE])
	for c: Vector2i in tw:
		var t: Array = tw[c]; t[3] -= dt
		if t[3] > 0: continue
		var k: Dictionary = KIND[t[0]]; var p := at(c); var r := reach(t[0], t[1]); var b: Array = []
		for x in an: if (b.is_empty() or x[1] > b[1]) and x[1] > x[7] + 1.5 and x[6].distance_to(p) < r and not (t[0] == 1 and x[4] > .5): b = x
		if b.is_empty(): continue
		var q: Vector3 = b[6]; t[3] = k.w; var dmg: float = k.d * (1 + t[1] * .8); fx("shot", [c.y * GW + c.x, q, t[0]])
		if t[0] == 2: for x in an.duplicate(): if x[6].distance_to(q) < 1.7: hurt(x, dmg, t[2])
		if t[0] == 1: for x in an: if x[6].distance_to(q) < 1.0: x[4] = 1.6 + t[1] * .5
		if t[0] != 2: hurt(b, dmg, t[2])
	for i in ids: act(i, dt)
	bump(.6); put()
func next_wave() -> void:
	wave += 1; wt = 13; var m := roundi((5 + wave * 1.5) * (.55 + ids.size() * .16))
	for k in m: queue_.append(1 if wave > 2 and k % 3 == 0 else 0)
	var boss := wave % 4 == 0
	if boss: queue_.insert(queue_.size() / 2, 2)
	var hl := 1 if wave < 3 else 2 if wave < 6 else 3
	if hl > K.h: K.h = hl; touch(); fx("boom", [along(HOLE[hl - 1]) + Vector3.UP * .4, 2.0])
	fx("say", [["Beetle ahead!", "Käfer im Anmarsch!"] if boss else ["Another hole!", "Noch ein Loch!"] if wave in [3, 6] else ["Wave %d" % wave, "Welle %d" % wave], UI.ORANGE]); snd("gong" if boss else "whistle", .9)
	if wave > 1: for i in ids: purse[i] += 14 + wave * 2
func act(i: int, dt: float) -> void:
	var p := pad(i); var o: Dictionary = pl[i]; walk(i, p, dt, 7.2); var c := tile(o.p)
	if p.hit[1]: sel[i] = (sel[i] + 1) % 3; snd("tick"); if not Game.is_bot(Game.me.seat(i)): fx("at", [o.p + Vector3.UP * .8, KIND[sel[i]].n, COL[sel[i]].lightened(.35)])
	if p.hit[0]:
		if tw.has(c):
			var t: Array = tw[c]
			if t[2] == i and t[1] < 3 and purse[i] >= cost(t[0], t[1] + 1): purse[i] -= cost(t[0], t[1] + 1); t[1] += 1; snd("right"); fx("burst", [at(c) + Vector3.UP, UI.GOLD, 14]); fx("wave", [at(c), reach(t[0], t[1]), UI.GOLD]); towers()
			else: snd("wrong")
		elif open_(c) and purse[i] >= KIND[sel[i]].c: purse[i] -= KIND[sel[i]].c; tw[c] = [sel[i], 0, i, .3]; snd("join"); fx("burst", [at(c) + Vector3.UP * .4, Game.me.color(i), 12]); fx("wave", [at(c), reach(sel[i], 0), Game.me.color(i)]); towers()
		else: snd("wrong")
	if p.hit[2] and o.cd <= 0:
		o.cd = .55; fx("act", [i, "punch"]); fx("wave", [o.p, 1.9, UI.CREAM]); var got := false
		for x in an.duplicate(): if x[1] > x[7] + 1.5 and x[6].distance_to(o.p) < 1.9: got = true; hurt(x, 7 + wave * .8, i)
		snd("hit" if got else "whoosh")
func rank() -> Array: return rank_by(func(i: int) -> int: return int(pts[i]))
func chip(id: int) -> String: return "%d  ●%d" % [S.w[id], S.m[id]] if S.has("w") else ""

# --- bots: each guards an own piece of the road, builds there and swats what comes by ---
func post(id: int) -> float: return plen * (.14 + .78 * (ids.find(id) + .5) / ids.size())
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]
	if mem(id, "to") == null:
		var kd: int = rng.randi() % 3 if time > 12 else [0, 0, 1, 2][rng.randi() % 4]; var mine_ := tw.keys().filter(func(c: Vector2i) -> bool: return tw[c][2] == id and tw[c][1] < 3); var to := Vector2i(-1, -1)
		if mine_ and rng.randf() < .3 + mine_.size() * .1: to = mine_[rng.randi() % mine_.size()]
		else:
			var best := -1e9
			for k in 24:
				var c := Vector2i(rng.randi() % GW, rng.randi() % GH)
				if not open_(c): continue
				var s := -at(c).distance_to(along(post(id))) * .35 + rng.randf() * 3
				for d in range(2, int(plen), 2): if along(d).distance_to(at(c)) < reach(kd, 0): s += 1
				if s > best: best = s; to = c
		remember(id, "to", to if to.x >= 0 else null); remember(id, "k", kd); remember(id, "w", time + rng.randf_range(.3, 2.5)); return
	var c: Vector2i = mem(id, "to")
	if tw.has(c) and (tw[c][2] != id or tw[c][1] >= 3): remember(id, "to", null); return
	var kd: int = mem(id, "k")
	if purse[id] >= (cost(tw[c][0], tw[c][1] + 1) if tw.has(c) else KIND[kd].c) and time > mem(id, "w", 0.0):
		if go(id, p, at(c), .5) >= .5: return
		if not tw.has(c) and sel[id] != kd: remember(id, "w", time + .25); p.tap(1); return
		p.tap(0); remember(id, "to", null); return
	var b: Array = []; var bs := 1e9; var home := along(post(id))
	for x in an: if x[1] > 2: var s: float = x[6].distance_to(home) + x[6].distance_to(o.p) * .4 - (6.0 if plen - x[1] < 9 else 0.0); if s < bs: bs = s; b = x
	if b and bs < 9:
		go(id, p, along(b[1] + .8), .8); if b[6].distance_to(o.p) < 1.7 and o.cd <= 0 and rng.randf() < .12: p.tap(2)
	else: go(id, p, home + Vector3(sin(time * .7 + id), 0, cos(time * .6 + id * 2)) * 1.6, 1.0)

# --- picture ---
func build() -> void:
	lay(); Make.world(self, Color("#b98a52"), Color("#efd9b0"), knob.has("dark")); camera(Vector3(0, 20.5, 14.6), Vector3(0, 0, .75), 43); board(Vector3(GW * T, 1, GH * T), Color("#a9bf6c"), Color("#7a4527")); decor(Junk.PICNIC, Color("#c26a55"), area, -1.3, 4)
	var j := Junk.new(); var g := RandomNumberGenerator.new(); g.seed = 3
	for y in GH: for x in GW:
		var c := Vector2i(x, y); var p := at(c)
		if road(c):
			j.box(Vector3(T, .05, T), Color("#dcbf88"), p, Vector3.ZERO, .01); for k in 3: j.box(Vector3.ONE * .13, Color("#b98a55"), p + Vector3(g.randf_range(-.9, .9), .05, g.randf_range(-.9, .9)), Vector3(1, k, 0), .03)
		elif (x + y) % 2: j.box(Vector3(T, .03, T), Color("#9db35f"), p, Vector3.ZERO, .01)
	for k in 3: var h := Junk.new(); h.tube(1.0, 1.35, .3, Color("#7a5334"), along(HOLE[k] + .01) + Vector3(.7 if k == 0 else 0.0, .1, 0)); h.tube(.78, .78, .06, Color("#2b1a12"), along(HOLE[k] + .01) + Vector3(.7 if k == 0 else 0.0, .24, 0)); holes.append(h.bake(self))
	j.tube(2.1, 1.7, .22, Color("#efe9de"), path[-1] + Vector3.UP * .12, Vector3.ZERO, 30); j.bake(self)
	for k in 10:
		var s := Node3D.new(); s.position = path[-1] + Vector3.UP * .24; s.rotation.y = -k * TAU / 10; add_child(s); slices.append(s); var q := Junk.new(); q.part(wedge(1.5, .42), Color("#d79a55")); q.part(wedge(1.52, .12), Color("#f3e2cf"), Vector3(0, .42, 0)); q.part(wedge(1.5, .34), Color("#d79a55"), Vector3(0, .54, 0)); q.part(wedge(1.56, .14), Color("#ee9db2"), Vector3(0, .88, 0)); q.ball(.2, Color("#d63a30"), Vector3(1.1, 1.14, .33)); q.bake(s)
	for k in 3: var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; var a := ant(k); m.mesh = a.mesh; m.instance_count = 160; m.visible_instance_count = 0; var u := MultiMeshInstance3D.new(); u.multimesh = m; u.material_override = a.material_override; u.custom_aabb = AABB(Vector3(-20, -1, -12), Vector3(40, 5, 24)); add_child(u); a.queue_free(); mm.append(m)
	make_figs()
	for i in ids:
		var c := Game.me.color(i); tag[i] = Make.label(figs[i], "", Vector3(0, 3.0, 0), 50, UI.CREAM); ghost[i] = Node3D.new(); add_child(ghost[i]); Make.add(ghost[i], Make.round_box(Vector3(T * .94, .05, T * .94), .02), Make.mat(Color(c, .45)))
		for k in 3: var h := head(k, ghost[i]); h.name = "k%d" % k; h.scale = Vector3.ONE * .6
		ring_[i] = Make.add(self, Make.ring(.97, 1.0), Make.mat(Color(c.lightened(.2), .8), .5, .3)); ring_[i].visible = false
static func wedge(r: float, h: float) -> ArrayMesh:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); s.set_smooth_group(-1); var a := TAU / 10 - .03; var P := [Vector3.ZERO]; for k in 4: P.append(Vector3(cos(a * k / 3), 0, sin(a * k / 3)) * r)
	var u := Vector3.UP * h
	for k in range(1, 4): for v: Vector3 in [P[0] + u, P[k] + u, P[k + 1] + u, P[k], P[k + 1] + u, P[k] + u, P[k], P[k + 1], P[k + 1] + u]: s.add_vertex(v)
	for v: Vector3 in [P[0], P[1] + u, P[0] + u, P[0], P[1], P[1] + u, P[0], P[0] + u, P[4] + u, P[0], P[4] + u, P[4]]: s.add_vertex(v)
	s.generate_normals(); s.index(); return s.commit()
func head(k: int, to: Node3D) -> Node3D:
	var j := Junk.new()
	match k:
		0: j.ball(.5, COL[0], Vector3(0, .5, 0)); j.tube(.2, .24, .9, COL[0].darkened(.2), Vector3(0, .58, .55), Vector3(PI / 2, 0, 0)); j.tube(.15, .15, .04, Color("#22301e"), Vector3(0, .58, 1.01), Vector3(PI / 2, 0, 0)); j.ball(.28, COL[0].lightened(.2), Vector3(-.2, .95, -.15), Vector3(1.5, .4, .8))
		1: j.tube(.45, .55, .95, COL[1], Vector3(0, .48, 0)); j.tube(.52, .47, .18, Color("#efe2c4"), Vector3(0, 1.0, 0)); j.box(Vector3(.62, .4, .1), Color("#efe2c4"), Vector3(0, .5, .5), Vector3.ZERO, .04); j.tube(.1, .1, .8, Color("#8a5a35"), Vector3(0, 1.1, .35), Vector3(1.2, 0, 0)); j.ball(.2, Color("#8a5a35"), Vector3(0, 1.25, .75))
		2:
			j.box(Vector3(1.0, .8, 1.0), COL[2], Vector3(0, .45, 0)); for a in 4: j.box(Vector3(.13, .82, .02), Color("#efe6d2"), Vector3(-.36 + a * .24, .45, .51), Vector3.ZERO, .01)
			for w in 7: j.ball(.22, Color("#f2e2b4"), Vector3(cos(w) * .28, .92 + w % 2 * .12, sin(w) * .28))
	return j.bake(to)
func tower(t: Array) -> Node3D:
	var o := Node3D.new(); o.position = at(Vector2i(t[1] % GW, t[1] / GW)); add_child(o); var j := Junk.new(); j.tube(.82, .92, .3, Game.me.color(t[4]), Vector3(0, .15, 0)); for a: int in t[3]: j.ball(.16, UI.GOLD, Vector3(-.4 + a * .4, .3, .88))
	j.bake(o); var h := head(t[2], o); h.name = "h"; h.position.y = .3; h.set_meta("s", 1 + t[3] * .16); h.set_meta("a", PI); h.scale = Vector3.ONE * .3; return o
func ant(k: int) -> MeshInstance3D:
	var c: Color = [Color("#5f3322"), Color("#a83c26"), Color("#43305c")][k]; var j := Junk.new(); j.base = Transform3D(Basis.from_scale(Vector3.ONE * [1.3, 1.1, 2.5][k]), Vector3.ZERO)
	j.ball(.34, c, Vector3(0, .34, -.42), Vector3(1, .85, 1.25)); j.ball(.22, c, Vector3(0, .32, .02)); j.ball(.27, c, Vector3(0, .38, .36))
	for e: float in [-1.0, 1.0]:
		j.ball(.1, Color.WHITE, Vector3(e * .12, .5, .55)); j.ball(.055, Color("#111111"), Vector3(e * .12, .51, .64)); j.box(Vector3(.05, .4, .05), c, Vector3(e * .15, .74, .42), Vector3(.5, 0, -e * .5), .02)
		for z in 3: j.box(Vector3(.45, .06, .06), c, Vector3(e * .32, .2, (z - 1) * .28), Vector3(0, (z - 1) * -e * .4, -e * .5), .02)
	if k == 2: j.box(Vector3(.04, .1, .9), UI.GOLD, Vector3(0, .62, -.42), Vector3.ZERO, .02); j.tube(.02, .1, .4, UI.GOLD, Vector3(0, .62, .6), Vector3(.8, 0, 0))
	return j.bake(self)
func view(dt: float) -> void:
	show_figs(dt); sync(tnode, K.t.map(func(t: Array) -> Array: return [t[0] * 8 + t[2]] + t), tower); var k := 1 - exp(-14 * dt)
	for t in tnode.values(): var h: Node3D = t.get_node("h"); h.rotation.y = lerp_angle(h.rotation.y, h.get_meta("a"), k); h.scale = h.scale.lerp(Vector3.ONE * h.get_meta("s"), k * .7)
	var seen := {}; var cnt := [0, 0, 0]; var A: PackedInt32Array = S.a
	for i in A.size() / 2:
		var id := A[i * 2] & 0xffff; var kd := A[i * 2] >> 16 & 3; var way := (A[i * 2 + 1] & 0xffff) / 100.0; var q := along(way); var f := along(way + .3) - q; seen[id] = 1
		if not ants.has(id): ants[id] = [q, atan2(f.x, f.z)]
		var a: Array = ants[id]; a[0] = a[0].lerp(q, k); if f.length() > .01: a[1] = lerp_angle(a[1], atan2(f.x, f.z), k * .8)
		var hp := (A[i * 2 + 1] >> 16) / 63.0; var b := Basis(Vector3.UP, a[1]) * Basis(Vector3.BACK, sin(time * 18 + id) * .1) * Basis.from_scale(Vector3.ONE * (.75 + .25 * hp)); if cnt[kd] < 160: mm[kd].set_instance_transform(cnt[kd], Transform3D(b, a[0] + Vector3.UP * absf(sin(time * 14 + id)) * .08)); cnt[kd] += 1
	for id in ants.keys(): if not seen.has(id): ants.erase(id)
	for i in 3: mm[i].visible_instance_count = cnt[i]; holes[i].visible = i < K.h
	var miss: int = 10 - ceili(S.c / 2.0)
	while gone < miss: slices[gone].visible = false; FX.burst(self, path[-1] + Vector3.UP, Color("#f3c9d2"), 20, 8); gone += 1
	for i in ids: hint(i)
func hint(i: int) -> void:                                 # what would the button do here?
	var c := tile(S.p[i][0]); var g: Node3D = ghost[i]; var r: Node3D = ring_[i]; var own: Array = []; var taken := false; var sl: int = S.s[i]
	for t in K.t: if t[0] == c.y * GW + c.x and c.x >= 0 and c.x < GW: taken = true; if t[3] == i: own = t
	var can := plot(c) and not taken; g.visible = can; g.position = at(c) + Vector3.UP * .05; for q in 3: g.get_node("k%d" % q).visible = q == sl
	r.visible = can or own.size() > 0; tag[i].visible = r.visible; if not r.visible: return
	var kd: int = own[1] if own else sl; var lv: int = own[2] if own else 0; var up := cost(kd, lv + 1) if own else int(KIND[kd].c); var rr := reach(kd, lv)
	r.position = at(c) + Vector3.UP * .1; r.scale = Vector3(rr, .6, rr); tag[i].text = "★★★" if own and lv >= 3 else ("▲ %d" if own else "● %d") % up; tag[i].modulate = UI.GOLD if own and lv >= 3 else Color("#c9f0a0") if S.m[i] >= up else Color("#ff9a8a")
func on_fx(f: String, a: Array) -> void:
	super(f, a)
	if f != "shot": return
	for key in tnode:
		if key / 8 != a[0]: continue
		var o: Node3D = tnode[key]; var h: Node3D = o.get_node("h"); var d: Vector3 = a[1] - o.position; h.set_meta("a", atan2(d.x, d.z)); h.scale *= .82
		if DisplayServer.get_name() == "headless": return
		var b := Make.add(self, Make.ball([.17, .24, .3][a[2]]), Make.mat([Color("#8fe07a"), COL[1], Color("#f2e2b4")][a[2]], .4, .5), o.position + Vector3.UP * 1.1); var t := b.create_tween(); t.tween_property(b, "position", a[1] + Vector3.UP * .4, .14 if a[2] < 2 else .3); t.tween_callback(b.queue_free)
		if a[2] == 2: t.tween_callback(func() -> void: FX.burst(self, a[1] + Vector3.UP * .3, Color("#f2e2b4"), 12); FX.ring(self, a[1], 1.7, Color("#f2e2b4")))
