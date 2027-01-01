extends Arena
# Items: 1 bread, 2 tomato, 3 patty; +10 = ready for the plate (12 sliced, 13 fried), 23 = coal. Everything exists twice, mirrored.
const HX := 13.0; const HZ := 6.6
const COOK := 4.5; const BURN := 10.5
const WANT := {1: 1, 2: 12, 3: 13}
var hold := {}                # seat -> item
var cut := [[[0, 0.0], [0, 0.0]], [[0, 0.0], [0, 0.0]]]
var pan := [[[0, 0.0], [0, 0.0]], [[0, 0.0], [0, 0.0]]]
var tray := [[], []]          # three each: [number, needs, has, time left, time total]
var score := [0.0, 0.0]
var dealt := [0, 0]
var menu := []                # both teams cook the same list
var fat: Array = []           # [n, pos, life]
var worth_ := [1.0, 1.0]
var num := 0
# picture
var hand := {}
var hand_i := {}
var cut_n := []
var pan_n := []
var tray_n := {}
var fat_n := {}
var focus := {}
var board_l := []

static func stations(t: int) -> Array:       # [what, index, place]
	var s := -1.0 if t == 0 else 1.0
	return [["crate", 1, Vector3(s * 3.9, 0, -6)], ["crate", 2, Vector3(s * 6.9, 0, -6)], ["crate", 3, Vector3(s * 9.9, 0, -6)], ["pan", 0, Vector3(s * 12.3, 0, -2.6)], ["pan", 1, Vector3(s * 12.3, 0, .6)],
		["cut", 0, Vector3(s * 9.3, 0, 6)], ["cut", 1, Vector3(s * 6.3, 0, 6)], ["bin", 0, Vector3(s * 3.0, 0, 6)], ["tray", 0, Vector3(s * .75, 0, -3.7)], ["tray", 1, Vector3(s * .75, 0, 0)], ["tray", 2, Vector3(s * .75, 0, 3.7)]]
static func at_station(t: int, p: Vector3, f: float) -> Array:
	var q := p + Vector3(sin(f), 0, cos(f)) * .7; var best := []; var bd := 2.05
	for s in stations(t): var d: float = Vector2(s[2].x - q.x, s[2].z - q.z).length(); if d < bd: bd = d; best = s
	return best
func setup() -> void:
	area = Rect2(-HX, -HZ, HX * 2, HZ * 2); glide = true; solid(); var k := [0, 0]; var c := [0, 0]
	for i in ids: c[team[i]] += 1
	for t in 2: worth_[t] = pow(maxf(1.0, float(c[1 - t]) / maxf(1, c[t])), .75)          # fewer cooks, better tips
	for i in ids: var t: int = team[i]; add_pl(i, Vector3((-1 if t == 0 else 1) * (4.5 + (k[t] % 2) * 3), 0, -1.2 + floorf(k[t] / 2.0) * 2.4)); k[t] += 1; hold[i] = 0
	for j in 60:
		var m: Array = [[1, 3], [1, 2], [2, 3], [1, 2, 3], [1, 3, 3], [1, 2, 2]][rng.randi() % (3 if j < 3 else 4 if j < 7 else 6)].duplicate(); menu.append(m)
	for t in 2: for j in 3: tray[t].append(deal(t))
	put()
func solid() -> void: walls = [Rect2(-1.5, -HZ, 3, HZ * 2), Rect2(-HX, -HZ, HX * 2, 1.5), Rect2(-HX, HZ - 1.5, HX * 2, 1.5), Rect2(-HX, -HZ, 1.6, HZ * 2), Rect2(HX - 1.6, -HZ, 1.6, HZ * 2)]
func deal(t: int) -> Array: var m: Array = menu[dealt[t] % menu.size()]; dealt[t] += 1; num += 1; var l := lerpf(44, 30, clampf(time / limit, 0, 1)) + m.size() * 3; return [num, m.duplicate(), [], l, l]
func put() -> void:
	S = {"h": hold, "c": cut, "o": pan, "s": [int(score[0]), int(score[1])], "g": fat.map(func(g: Array) -> Array: return [g[0], g[1], minf(1, g[2])])}; var r := []
	for t in 2: for y: Array in tray[t]: r.append([y[0], y[1], y[2], y[3] / y[4]])
	S["r"] = r; pack()
func missing(y: Array) -> Array:             # raw kinds that still have to go on this tray
	var m: Array = y[1].duplicate(); for g in y[2]: m.erase(g)
	return m
func tick(dt: float) -> void:
	for t in 2:
		for k in 2:
			var o: Array = pan[t][k]
			if o[0] == 0: continue
			var was: float = o[1]; o[1] += dt * kn("speed"); var pos: Vector3 = stations(t)[3 + k][2]
			if was < COOK and o[1] >= COOK: o[0] = 13; snd("ding", 1.2); fx("at", [pos, ["Done!", "Fertig!"], Color("#a8e07a")])
			if was < BURN and o[1] >= BURN: o[0] = 23; snd("buzz", .8); fx("at", [pos, ["Burnt!", "Verkohlt!"], Color("#ff7a4a")]); fx("burst", [pos + Vector3.UP * 1.5, Color("#3a2f2a"), 24]); fx("shake", [.3])
		for k in 3:
			var y: Array = tray[t][k]; y[3] -= dt
			if y[3] <= 0: fx("at", [stations(t)[8 + k][2], ["Too slow!", "Zu langsam!"], Color("#ff7a4a")]); snd("wrong"); tray[t][k] = deal(t)
	for g in fat.duplicate(): g[2] -= dt; if g[2] <= 0: fat.erase(g)
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); var was: Vector3 = o.v; walk(i, p, dt, 7.0)
		var slick := fat.any(func(g: Array) -> bool: return Vector2(o.p.x - g[1].x, o.p.z - g[1].z).length() < 1.5)
		if slick:
			o.v = was.lerp(o.v, .09)
			if not mem(i, "slick", false): snd("whoosh", 1.5)
		remember(i, "slick", slick)
		if p.hit[1]: dash(i, 13, 1.3)
		o.carry = hold[i] > 0
		var s := at_station(team[i], o.p, o.f)
		if s.is_empty():
			if p.hit[0] and hold[i] == 0: fx("act", [i, "punch"])
			continue
		if p.hit[0]: use(i, team[i], s)
		elif p.down(0) and s[0] == "cut" and hold[i] == 0:
			var c: Array = cut[team[i]][s[1]]
			if c[0] == 2:
				var b := int(c[1] * 5); c[1] += dt / 1.5 * kn("speed")
				if int(c[1] * 5) != b: snd("tick", .8); fx("act", [i, "punch"]); fx("burst", [s[2] + Vector3.UP * 1.3, Color("#d9402f"), 3])
				if c[1] >= 1: c[0] = 12; snd("ding"); fx("burst", [s[2] + Vector3.UP * 1.3, Color("#e8604a"), 12])
	bump(.7)
	if left() < 30 and left() + dt >= 30: fx("say", [["Rush hour! Double tips!", "Stoßzeit! Doppeltes Trinkgeld!"], UI.GOLD]); snd("whistle")
	put()
func use(i: int, t: int, s: Array) -> void:
	var h: int = hold[i]
	match s[0]:
		"crate":
			if h == 0: hold[i] = s[1]; snd("pop", 1.1); fx("act", [i, "punch"])
			elif h == s[1]: hold[i] = 0; snd("pop", .8)
			else: snd("wrong", 1.3)
		"bin": if h: hold[i] = 0; snd("empty"); fx("burst", [s[2] + Vector3.UP * 1.2, Color("#6b5a50"), 10])
		"cut":
			var c: Array = cut[t][s[1]]
			if h == 2 and c[0] == 0: c[0] = 2; c[1] = 0.0; hold[i] = 0; snd("pop", .9)
			elif h == 0 and c[0] == 12: hold[i] = 12; c[0] = 0; snd("pop", 1.2)
			elif h: snd("wrong", 1.3)
		"pan":
			var o: Array = pan[t][s[1]]
			if h == 3 and o[0] == 0: o[0] = 3; o[1] = 0.0; hold[i] = 0; snd("splash", 1.4); fx("burst", [s[2] + Vector3.UP * 1.4, Color("#f2d27a"), 10])
			elif h == 0 and o[0] > 10: hold[i] = o[0]; o[0] = 0; snd("pop", 1.2)
			else: snd("wrong", 1.3)
		"tray":
			var y: Array = tray[t][s[1]]; var k := h % 10
			if h == 0: return
			if h != WANT[k] or not k in missing(y): snd("wrong"); fx("at", [pl[i].p, "?", UI.CREAM]); return
			y[2].append(k); hold[i] = 0; snd("right", 1.0 + y[2].size() * .15); fx("burst", [s[2] + Vector3.UP * 1.4, UI.GOLD, 8])
			if missing(y).is_empty(): serve(t, s[1], s[2])
func serve(t: int, k: int, pos: Vector3) -> void:
	var y: Array = tray[t][k]; var v := roundf((y[1].size() * 4 + 5 * y[3] / y[4]) * worth_[t] * (2.0 if left() < 30 else 1.0)); score[t] += v
	fx("at", [pos, "+%d" % v, UI.GOLD]); fx("burst", [pos + Vector3.UP * 1.6, UI.GOLD, 26]); snd("coin"); snd("ding", 1.4); tray[t][k] = deal(t)
	var s := 1.0 if t == 0 else -1.0; var q := Vector3(s * rng.randf_range(3.2, 9.8), 0, rng.randf_range(-3, 3)); num += 1; fat.append([num, q, 12.0 + time * .06]); fx("splat", [pos, q])
	if fat.size() > 8: fat.pop_front()
func rank() -> Array: return rank_teams(score[0], score[1])
func chip(id: int) -> String: return str(S.s[team[id]]) if S.has("s") else ""

func plan(id: int) -> Array:                 # what a sensible cook would do next
	var t: int = team[id]; var st := stations(t); var h: int = hold[id]
	if h == 23: return st[7]
	if h == 2 or h == 3:
		var w: Array = cut[t] if h == 2 else pan[t]; var at0 := 5 if h == 2 else 3
		for k in 2: if w[k][0] == 0: return st[at0 + k]
		return []
	if h:
		var b := -1
		for k in 3: if h % 10 in missing(tray[t][k]) and (b < 0 or tray[t][k][3] - missing(tray[t][k]).size() * -4 < tray[t][b][3] - missing(tray[t][b]).size() * -4): b = k
		return st[8 + b] if b >= 0 else st[7]
	var busy := []                             # stations the others are already heading for
	for e in ids: if e != id and team[e] == t: busy.append(mem(e, "job", []))
	for k in 2:
		if pan[t][k][0] > 10 and not st[3 + k] in busy: return st[3 + k]
		if cut[t][k][0] and not st[5 + k] in busy: return st[5 + k]
	var need := {1: 0, 2: 0, 3: 0}
	for y in tray[t]: for m in missing(y): need[m] += 1
	for e in ids: if team[e] == t and hold[e]: need[hold[e] % 10] -= 1
	for e in busy: if e and e[0] == "crate": need[e[1]] -= 1
	for k in 2: if cut[t][k][0]: need[2] -= 1; 
	for k in 2: if pan[t][k][0]: need[3] -= 1
	var urgent: Array = tray[t].duplicate(); urgent.sort_custom(func(a: Array, b: Array) -> bool: return a[3] + missing(a).size() * 6 < b[3] + missing(b).size() * 6)
	for y in urgent: for m in [3, 2, 1]: if m in missing(y) and need[m] > 0 and (m == 1 or (cut if m == 2 else pan)[t].any(func(c: Array) -> bool: return c[0] == 0)): return st[m - 1]
	return []
func bot(id: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[id]; var w: float = mem(id, "w", 0.0) - dt; remember(id, "w", w)
	if w <= 0: remember(id, "job", plan(id)); remember(id, "w", rng.randf_range(.25, .6)); if hold[id] > 9 or hold[id] == 0: p.press(0, false)
	var j: Array = mem(id, "job", [])
	if j.is_empty(): p.press(0, false); go(id, p, Vector3((-1 if team[id] == 0 else 1) * (6.5 + sin(time * .5 + id) * 2), 0, cos(time * .4 + id * 2) * 2), 1); return
	var at := at_station(team[id], o.p, o.f); var here: bool = at and at[0] == j[0] and at[1] == j[1]
	var d := go(id, p, j[2], .3); if d < 2.2 and here: p.move *= .3
	if d > 2.0: var e := near(id); if e and pl[e].p.distance_to(o.p) < 1.3: p.move = p.move.rotated(.7 if id > e else .5)
	if d > 5 and rng.randf() < .008: p.tap(1)
	if not here: return
	if j[0] == "cut" and hold[id] == 0 and cut[team[id]][j[1]][0] == 2: p.press(0); remember(id, "w", .1)
	elif p.down(0): p.press(0, false)
	elif rng.randf() < .16: p.tap(0); remember(id, "w", rng.randf_range(.05, .25))

# --- picture ---
func build() -> void:
	area = Rect2(-HX, -HZ, HX * 2, HZ * 2); solid(); Make.world(self, Color("#4f9a86"), Color("#efdcb8"), knob.has("dark")); camera(Vector3(0, 22, 14.2), Vector3(0, 0, .35), 41)
	var j := Junk.new()
	for t in 2:                                 # floor tiles and counters, everything in one mesh
		var s := -1.0 if t == 0 else 1.0; var a: Color = [Color("#d9a48c"), Color("#94b3cc")][t]; var c: Color = Game.TEAMS[t].lerp(Color("#8a7a6a"), .35)
		for x in 5: for z in 5: j.box(Vector3(1.98, .3, 1.98), a if (x + z) % 2 else Color("#e6d9c0"), Vector3(s * (2.4 + x * 2), -.15, -4 + z * 2.0), Vector3.ZERO, .04)
		for w in [[Vector3(11.6, 1, 1.5), Vector3(s * 7.2, .5, -5.85)], [Vector3(11.6, 1, 1.5), Vector3(s * 7.2, .5, 5.85)], [Vector3(1.6, 1, 10.2), Vector3(s * 12.2, .5, 0)]]: j.box(w[0], c, w[1], Vector3.ZERO, .15); j.box(Vector3(w[0].x + .12, .16, w[0].z + .12), Color("#cfa878"), w[1] + Vector3.UP * .54, Vector3.ZERO, .07)
		for st in stations(t):
			var q: Vector3 = st[2] + Vector3.UP * 1.08
			match st[0]:
				"crate":
					j.box(Vector3(2.0, .5, 1.3), Color("#b5804a"), q + Vector3.UP * .2, Vector3.ZERO, .08); j.box(Vector3(1.8, .1, 1.1), Color("#5c3f2a"), q + Vector3.UP * .42, Vector3.ZERO, .04)
					for k in 5: var v := q + Vector3((k - 2) * .38, .55, (k % 2) * .4 - .2); j.ball(.3, [Color("#d99a4a"), Color("#d9402f"), Color("#b5564a")][st[1] - 1], v, Vector3(1.1, .75 if st[1] != 2 else 1.0, 1)); if st[1] == 2: j.ball(.1, Color("#4f9a4d"), v + Vector3.UP * .27)
				"pan": j.box(Vector3(1.4, .1, 2.6), Color("#33302f"), q + Vector3.UP * .05, Vector3.ZERO, .04); j.tube(.85, .7, .22, Color("#4d4a4c"), q + Vector3.UP * .2, Vector3.ZERO, 28); j.tube(.72, .72, .02, Color("#24201f"), q + Vector3.UP * .32, Vector3.ZERO, 28); j.box(Vector3(.9, .12, .2), Color("#8a4e2b"), q + Vector3(s * -1.1, .24, 0), Vector3.ZERO, .05)
				"cut": j.box(Vector3(1.9, .12, 1.2), Color("#c98d53"), q + Vector3.UP * .06, Vector3.ZERO, .05); j.box(Vector3(.08, .03, .7), Color("#cfd6da"), q + Vector3(.75, .14, .0), Vector3(0, .3, 0), .01); j.box(Vector3(.12, .08, .4), Color("#3a2a24"), q + Vector3(.92, .16, .5), Vector3(0, .3, 0), .03)
				"bin": j.tube(.8, .6, .7, Color("#6f8088"), q + Vector3.UP * .2); j.tube(.66, .66, .02, Color("#1f1a18"), q + Vector3.UP * .56)
				"tray": j.box(Vector3(1.3, .14, 3.3), Color("#f4efe2"), q + Vector3.UP * .08, Vector3.ZERO, .07)
	j.box(Vector3(3, 1, 13.4), Color("#8c5a38"), Vector3(0, .5, 0), Vector3.ZERO, .15); j.box(Vector3(3.1, .16, 13.4), Color("#a9784e"), Vector3(0, 1.04, 0), Vector3.ZERO, .07); j.box(Vector3(.14, .5, 13), Color("#c0563a"), Vector3(0, 1.2, 0), Vector3.ZERO, .05); j.box(Vector3(27.6, 1.0, 14.6), Color("#7a4a30"), Vector3(0, -.85, 0), Vector3.ZERO, .4)
	for k in 6: j.thing(["mug", "jar", "can", "lemon", "egg", "mug"][k], Vector3([-16.3, 16.3, -16.6, 16.6, -16.2, 16.5][k], -1.5, [-4.5, -4.8, -.8, -.6, 3.4, 3.4][k]), k * 1.3, 1.25, k)
	j.thing("plate", Vector3(-7.4, -1.4, -9.8), 0, 1.2, 0); j.thing("spoon", Vector3(-2.8, -1.4, -9.8), 1.5, 1.2); j.thing("plate", Vector3(3.6, -1.4, -9.8), 0, 1.2, 3); j.thing("pot", Vector3(8.6, -1.4, -9.8), 0, 1.1, 5); j.thing("jar", Vector3(12, -1.4, -9.6), .3, 1.1, 2); j.thing("can", Vector3(-12, -1.4, -9.6), .3, 1.1, 0)
	j.bake(self)
	for t in 2:
		cut_n.append([]); pan_n.append([]); var st := stations(t)
		for k in 2:
			var n := Node3D.new(); n.position = st[5 + k][2] + Vector3.UP * 1.22; add_child(n); cut_n[t].append([n, 0, bar(n, Color("#a8e07a"))])
			var m := Node3D.new(); m.position = st[3 + k][2] + Vector3.UP * 1.42; add_child(m); pan_n[t].append([m, 0, bar(m, UI.GOLD)])
		board_l.append(Make.label(self, "0", Vector3((-1 if t == 0 else 1) * 6.9, 1.0, -8.0), 150, Game.TEAMS[t].lightened(.35)))
	make_figs()
	for i in ids: hand[i] = Node3D.new(); hand[i].position = Vector3(0, 2.05, .1); figs[i].add_child(hand[i]); hand_i[i] = 0; focus[i] = Make.add(self, Make.ring(.86, 1.0), Make.mat(Game.me.color(i), .4, .5), Vector3.ZERO, Vector3(1, .5, 1))
func bar(to: Node3D, c: Color) -> Node3D: var b := Node3D.new(); b.position = Vector3(0, .9, 0); b.rotation.x = -.95; to.add_child(b); Make.box(b, Vector3(1.6, .3, .06), UI.DARK, Vector3.ZERO, .03); var f := Make.add(b, Make.round_box(Vector3(1.5, .2, .1), .03), Make.mat(c, .5, .5), Vector3(0, 0, .02)); f.name = "f"; return b
func fill(b: Node3D, v: float, on: bool, c := Color.TRANSPARENT) -> void:
	b.visible = on; if not on: return
	var f: MeshInstance3D = b.get_node("f"); v = clampf(v, .02, 1); f.scale.x = v; f.position.x = -(1 - v) * .75; if c.a > 0: f.material_override = Make.mat(c, .5, .5)
static func item(to: Node3D, k: int, pos := Vector3.ZERO, sc := 1.0) -> Node3D:
	var n := Node3D.new(); n.position = pos; n.scale = Vector3.ONE * sc; to.add_child(n)
	match k:
		1: Make.add(n, Make.ball(.5), Make.mat(Color("#d99a4a"), .6), Vector3(0, .22, 0), Vector3(1, .62, 1)); for a in 5: Make.add(n, Make.ball(.05), Make.mat(Color("#f4e6c4")), Vector3(cos(a * 1.26) * .25, .48, sin(a * 1.26) * .25))
		2: Make.add(n, Make.ball(.45), Make.mat(Color("#d9402f"), .25), Vector3(0, .42, 0), Vector3(1, .88, 1)); Make.add(n, Make.tube(.02, .2, .1, 5), Make.mat(Color("#4f9a4d")), Vector3(0, .84, 0))
		12: for a in 3: var q := Vector3(cos(a * 2.1) * .27, .08 + a * .06, sin(a * 2.1) * .27); Make.add(n, Make.tube(.32, .32, .12), Make.mat(Color("#d9402f"), .25), q); Make.add(n, Make.tube(.23, .23, .125), Make.mat(Color("#f08a70"), .25), q)
		_:
			var c: Color = {3: Color("#e08a8a"), 13: Color("#7a4224"), 23: Color("#1d1816")}[k]; Make.add(n, Make.tube(.46, .46, .22), Make.mat(c, .7), Vector3(0, .14, 0)); Make.add(n, Make.ring(.32, .5), Make.mat(c, .7), Vector3(0, .14, 0), Vector3(1, .8, 1))
			if k == 13: for a in 3: Make.box(n, Vector3(.7, .03, .06), c.darkened(.45), Vector3(0, .26, (a - 1) * .22), .01)
	return n
func swap(n: Node3D, old: int, k: int, sc: float, keep: Node3D = null) -> void:
	if old == k: return
	for c in n.get_children(): if c != keep: c.queue_free()
	if k: var x := item(n, k); x.scale = Vector3.ONE * .4; x.create_tween().tween_property(x, "scale", Vector3.ONE * sc, .22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
func order(r: Array, k: int) -> Node3D:       # one slot per ingredient: dark = still missing, green = done
	var n := Node3D.new(); n.position = stations(k / 3)[8 + k % 3][2] + Vector3.UP * 1.24; add_child(n); var y: Array = r[1]
	for a in y.size():
		var z := slot_z(a, y.size()); Make.add(n, Make.tube(.47, .47, .05), Make.mat(Color("#8d8272"), .7), Vector3(0, .01, z)).name = "d%d" % a; item(n, WANT[y[a]], Vector3(0, .4, z), .7).name = "w%d" % a
	var b := bar(n, Color("#a8e07a")); b.name = "bar"; b.position = Vector3(0, .1, 1.62); b.scale = Vector3(.8, .8, 1); n.scale = Vector3.ONE * .3; n.create_tween().tween_property(n, "scale", Vector3.ONE, .35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); return n
static func slot_z(a: int, n: int) -> float: return (a - (n - 1) / 2.0) * .98 - .1
func view(dt: float) -> void:
	show_figs(dt)
	if not S.has("r"): return
	for i in ids:
		var h: int = S.h[i]; swap(hand[i], hand_i[i], h, 1.15); hand_i[i] = h
		var st := at_station(team[i], S.p[i][0], S.p[i][1]); focus[i].visible = not st.is_empty(); if st: focus[i].position = focus[i].position.lerp(st[2] + Vector3.UP * (1.2 if st[0] != "pan" else 1.45), 1 - exp(-25 * dt))
	for t in 2:
		board_l[t].text = str(S.s[t])
		for k in 2:
			var c: Array = S.c[t][k]; var a: Array = cut_n[t][k]; swap(a[0], a[1], c[0], 1.0, a[2]); a[1] = c[0]; fill(a[2], c[1], c[0] == 2 and c[1] > 0)
			var o: Array = S.o[t][k]; var b: Array = pan_n[t][k]; swap(b[0], b[1], o[0], 1.0, b[2]); b[1] = o[0]; var u: float = o[1] / COOK if o[0] == 3 else 1.0 - (o[1] - COOK) / (BURN - COOK); fill(b[2], u, o[0] in [3, 13], UI.GOLD if o[0] == 3 else Color("#7ac05a") if u > .45 else Color("#ee4b3a"))
			if o[0] and Engine.get_process_frames() % (5 if o[0] == 23 else 22) == k: FX.burst(self, b[0].position + Vector3.UP * .3, Color("#ff7a2a") if o[0] == 23 and randf() < .6 else Color("#8d8782"), 3, 4)
	var rows: Array = S.r; var keyed := []
	for k in rows.size(): keyed.append([rows[k][0], rows[k], k])
	sync(tray_n, keyed, func(w: Array) -> Node3D: return order(w[1], w[2]))
	for w in keyed:
		var n: Node3D = tray_n[w[0]]; var r: Array = w[1]; var got: Array = r[2].duplicate(); fill(n.get_node("bar"), r[3], true, Color("#7ac05a") if r[3] > .4 else UI.GOLD if r[3] > .2 else Color("#ee4b3a"))
		for a in r[1].size():
			var x: Node3D = n.get_node("w%d" % a); var d: MeshInstance3D = n.get_node("d%d" % a); var done: bool = r[1][a] in got; if done: got.erase(r[1][a])
			x.position.y = lerpf(x.position.y, .05 if done else .45 + sin(time * 3 + a + w[2]) * .07, 1 - exp(-12 * dt)); x.scale = x.scale.lerp(Vector3.ONE * (.95 if done else .68), 1 - exp(-12 * dt)); d.material_override = Make.mat(Color("#6fcf5a"), .4, .6) if done else Make.mat(Color("#8d8272"), .7)
	sync(fat_n, S.g, func(g: Array) -> Node3D: var q := Make.add(self, Make.tube(1.5, 1.5, .03, 40), Make.mat(Color(.93, .74, .2, .75), .08), g[1] + Vector3.UP * .03, Vector3(.1, 1, .1)); Make.add(q, Make.tube(.5, .5, .031, 24), Make.mat(Color(1, .93, .6, .7), .08), Vector3(.5, .005, -.4)); return q)
	for g in S.g: var q: Node3D = fat_n[g[0]]; q.scale = q.scale.lerp(Vector3(g[2] * 1.05, 1, g[2] * .95), 1 - exp(-7 * dt))
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	if n == "splat":
		var b := Make.add(self, Make.ball(.35), Make.mat(Color("#e8b32f"), .1), a[0] + Vector3.UP * 1.5); var t := b.create_tween(); t.tween_method(func(u: float) -> void: b.position = (a[0] as Vector3).lerp(a[1], u) + Vector3.UP * (1.5 * (1 - u) + sin(u * PI) * 4), 0.0, 1.0, .55)
		t.tween_callback(func() -> void: FX.burst(self, a[1] + Vector3.UP * .2, Color("#e8b32f"), 14); Sfx.play("splash", 1.3); b.queue_free())
