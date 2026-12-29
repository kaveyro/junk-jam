extends Talk
# K.run = [[kind, colour, hat, start, seconds, lane, from the right]]: the same parade on every computer.
const N := 7
const PICK := 6.0
const Y := 2.35
const KINDS := [["socks", "Socken"], ["mushrooms", "Pilze"], ["eggs", "Eier"], ["ducks", "Enten"], ["cups", "Tassen"]]
const COLS := [["red", "rote"], ["blue", "blaue"], ["yellow", "gelbe"]]
const CC := [Color("#e2483d"), Color("#3f86e0"), Color("#f7c325")]
var r := -1
var pick := {}
var when := {}
var run := []            # nodes
var stamp := -1
func setup() -> void: start_talk()
func round_() -> void:
	r += 1; pick.clear(); when.clear(); var n: int = [9, 12, 15, 18, 20, 24, 28][r]; var a := []; var t := 2.4; var span: float = [7.0, 7.5, 8.0, 8.5, 8.5, 9.0, 9.5][r]
	var kinds := shuffled(range(KINDS.size())).slice(0, 2 + mini(3, r))
	for k in n: a.append([kinds[rng.randi() % kinds.size()], rng.randi() % 3, rng.randf() < .3, t + span * (k + rng.randf()) / n, rng.randf_range(2.6, 4.2) - r * .13, k % 3, r > 1 and rng.randf() < .45])
	var q := []; var e: Array = a[rng.randi() % n]
	match r:
		0: q = [e[0], -1, -1]
		1: q = [-1, e[1], -1]
		2: q = [e[0], -1, -1]
		3: q = [-1, -1, 1]
		4: q = [e[0], e[1], -1]
		5: q = [-1, e[1], -1]
		_: q = [-1, -1, -1]
	var num := a.filter(func(x: Array) -> bool: return hits(x, q)).size(); var o := [num]; var spread := 1 if num < 8 else 2
	while o.size() < 4:
		var x: int = num + rng.randi_range(-3, 3) * spread
		if x >= 0 and not x in o: o.append(x)
	o.sort(); K.merge({"run": a, "q": q, "num": num, "o": o, "late": r in [2, 4, 5], "c": r + 1, "p": {}}, true)
	say(["I will ask AFTER the parade. Hihi.", "Ich frage erst NACH der Parade. Hihi."] if K.late else [["Eyes open. All of them.", "Augen auf. Alle."], ["No running on the shelf! Oh well.", "Nicht rennen auf dem Regal! Na gut."], ["Fingers may be used for counting.", "Mit den Fingern zählen ist erlaubt."]][r % 3]); begin("run", t + span + 3.6, false)
func hits(x: Array, q: Array) -> bool: return (q[0] < 0 or x[0] == q[0]) and (q[1] < 0 or x[1] == q[1]) and (q[2] < 0 or x[2])
func ask_() -> String:
	var k: String = L.p(KINDS[K.q[0]]) if K.q[0] >= 0 else L.t("things", "Sachen")
	if K.q[1] >= 0: k = L.p(COLS[K.q[1]]) + " " + k
	return L.t("How many %s%s ran past?", "Wie viele %s%s sind vorbeigerannt?") % [k, L.t(" with a hat", " mit Hut") if K.q[2] >= 0 else ""] if K.ph != "run" else L.t("Count the %s%s!", "Zähl die %s%s!") % [k if L.t("e", "d") == "e" or K.q[1] < 0 else k.replace("rote", "roten").replace("blaue", "blauen").replace("gelbe", "gelben"), L.t(" with a hat", " mit Hut") if K.q[2] >= 0 else ""]
func lit() -> Array: return pick.keys() if step_ == "pick" else []
func tick(dt: float) -> void:
	if step_ == "pick":
		for i in ids:
			var d := flick(i)
			if d >= 0: pick[i] = d; when[i] = left() / PICK
		if pick.size() == ids.size() and left() > .8: limit = time + .8
	super(dt)
func next(s: String) -> void:
	match s:
		"run": quip("guess"); begin("pick", PICK, false)
		"pick":
			var good := []; var k := 2 if r == N - 1 else 1
			for i in ids:
				var x: int = K.o[pick[i]] if pick.has(i) else -99
				if x == K.num: good.append(i); score(i, (60 + int(when[i] * 40)) * k)
				elif absi(x - K.num) == 1: score(i, 20 * k)
			K.p = pick.duplicate(); cheer(good, ids.filter(func(i: int) -> bool: return not i in good))
			if good.size() == 1: tell(line("one", good[0], rng))
			else: quip_late("none" if good.is_empty() else "all" if good.size() == ids.size() else "some")
			begin("show", 5.2, false, 2.0)
		_:
			if r + 1 < N: round_()
			else: over = true
func bot(id: int, p: Pad, dt: float) -> void:
	if step_ != "pick": p.move = Vector2.ZERO; return
	if not bot_push(id, p, dt) or pick.has(id) or PICK - left() < .7 + (id * 5 + r) % 7 * .4: return
	bot_push(id, p, 0, K.o.find(K.num) if rng.randf() < .55 else rng.randi() % 4)
func build() -> void: super(); shelf(Y, 12.6, Color("#5fa36a"))
func critter(x: Array) -> Node3D:
	var n := Node3D.new(); add_child(n); var m := Make.mat(CC[x[1]], .45); var w := Make.mat(Color("#fff6e2"), .4); var top := .95; var b := Node3D.new(); n.add_child(b); b.name = "b"
	match int(x[0]):
		0: Make.add(b, Make.pill(.2, .85), m, Vector3(-.05, .62, 0)); Make.add(b, Make.pill(.19, .6), m, Vector3(.13, .28, 0), Vector3.ONE, Vector3(0, 0, PI / 2)); Make.add(b, Make.tube(.23, .23, .16), w, Vector3(-.05, 1.0, 0)); top = 1.05
		1: Make.add(b, Make.tube(.17, .22, .5), w, Vector3(0, .35, 0)); Make.add(b, Make.ball(.45), m, Vector3(0, .62, 0), Vector3(1, .72, 1)); Make.add(b, Make.ball(.1), w, Vector3(-.2, .8, .27)); Make.add(b, Make.ball(.08), w, Vector3(.2, .84, .2))
		2: Make.add(b, Make.ball(.36), m, Vector3(0, .52, 0), Vector3(1, 1.25, 1)); Make.add(b, Make.tube(.35, .35, .1), w, Vector3(0, .5, 0))
		3: Make.add(b, Make.ball(.34), m, Vector3(-.05, .42, 0), Vector3(1.25, .9, 1)); Make.add(b, Make.ball(.25), m, Vector3(.24, .85, 0)); Make.add(b, Make.ball(.12), Make.mat(Color("#ff8a2a")), Vector3(.5, .82, 0), Vector3(1.2, .5, 1)); top = 1.05
		4: Make.add(b, Make.tube(.36, .28, .7), m, Vector3(0, .5, 0)); Make.add(b, Make.ring(.1, .18), m, Vector3(-.42, .52, 0), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(b, Make.tube(.31, .31, .04), Make.mat(Color("#5a3420")), Vector3(0, .85, 0)); top = .85
	for z: float in [-.1, .13]: Make.add(b, Make.ball(.085), Make.mat(Color.WHITE), Vector3(.12 + z, .62 if x[0] != 3 else .92, .33 if x[0] != 3 else .2)); Make.add(b, Make.ball(.045), Make.mat(Color.BLACK), Vector3(.14 + z, .62 if x[0] != 3 else .92, .4 if x[0] != 3 else .27))
	if x[2]: var h := Vector3(.24 if x[0] == 3 else 0, top, 0); Make.add(b, Make.tube(.34, .34, .05), Make.mat(Color("#2a2230")), h); Make.add(b, Make.tube(.2, .23, .34), Make.mat(Color("#2a2230")), h + Vector3(0, .18, 0)); Make.add(b, Make.tube(.236, .236, .07), Make.mat(Color("#f0604f")), h + Vector3(0, .06, 0))
	for k in 2: var f := Make.add(n, Make.ball(.1), Make.mat(Color("#5a3420")), Vector3((k - .5) * .28, .07, 0), Vector3(1.3, .7, 1)); f.name = "f%d" % k
	n.scale = Vector3.ONE * 1.3; return n
func view(dt: float) -> void:
	super(dt)
	if not K.has("run"): return
	if stamp != K.c:
		stamp = K.c
		for n in run: n.queue_free()
		run = K.run.map(critter)
	for k in run.size():
		var x: Array = K.run[k]; var n: Node3D = run[k]; var e: float = (_clk - x[3]) / x[4] if K.ph == "run" else -1.0; var f := _clk * 14 + k
		if K.ph == "show":                    # those that count come back, one after the other
			n.visible = hits(x, K.q)
			if not n.visible: continue
			var j := 0
			for q in k: if hits(K.run[q], K.q): j += 1
			var a := clampf((_clk - .2 - 1.7 * j / maxf(1, K.num)) / .3, 0, 1); n.visible = a > 0; var gap := minf(1.2, 10.5 / maxf(1, K.num)); n.position = Vector3(1.2 + (j - (K.num - 1) / 2.0) * gap, Y + (1 - a) * 2.5 + (absf(sin(f * .6)) * .2 if _open else 0.0), -1.5 + (j % 2) * .7); n.rotation = Vector3.ZERO
			if a > 0 and a < 1 and not n.has_meta("in"): n.set_meta("in", 1); Sfx.play("pop", .8 + j * .05, -4)
			continue
		n.visible = e > 0 and e < 1
		if not n.visible: continue
		var dir := -1.0 if x[6] else 1.0; n.position = Vector3(1.2 + (e - .5) * 13.2 * dir, Y, -2.4 + x[5] * .75); n.rotation.y = 0.0 if dir > 0 else PI * .82
		var b: Node3D = n.get_node("b"); b.position.y = absf(sin(f)) * .16; b.rotation.z = sin(f) * .1
		for q in 2: n.get_node("f%d" % q).position = Vector3((q - .5) * .28 + sin(f + q * PI) * .16, .07 + maxf(0, cos(f + q * PI)) * .1, 0)
func page() -> void:
	var h := L.t("Round %d of %d  ·  ", "Runde %d von %d  ·  ") % [K.c, N]
	if K.ph == "run": var l := top_(h + (L.t("The question comes later!", "Die Frage kommt später!") if K.late else ask_()), 42, UI.ORANGE if K.late else UI.DARK); UI.bounce(l, .7, .4); return
	if K.ph == "pick": var z := sheet(1300, 90, 420); title(z, ask_(), 50); four(z, K.o.map(func(x: int) -> Array: return [str(x), str(x)]), 420, 56); return
	var v := sheet(1300, 84, 700); title(v, h + ask_(), 38); var g := grid(v, 4); g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for i in 4:
		var c := card(g, str(K.o[i]), FOUR[i], 48, 290); var w := ids.filter(func(p: int) -> bool: return K.p.get(p, -1) == i)
		if w: who(c, w, 20, .1)
		late(K.rv, func() -> void: paint_card(c, UI.GOLD if K.o[i] == K.num else MUTE); if K.o[i] == K.num: UI.bounce(c.get_parent(), 1.2, .4); Sfx.play("right"))
