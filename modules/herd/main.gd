extends Talk
# Four pens. Points for the largest flock, the black sheep for the one who is alone. Whoever still has it at the end pays.
const N := 8
const SECS := 13.0
const RV := 2.2
var qs := []
var cur := -1
var ans := {}
var sheep: Node3D
var spot := Vector3.ZERO
func setup() -> void: qs = deck("herd", N); start_talk(); K["sheep"] = 0
func ask_next() -> void:
	cur += 1; ans.clear(); K.merge({"q": qs[cur].q, "o": qs[cur].o, "c": cur + 1, "a": {}, "best": []}, true); quip("last" if cur == N - 1 else "vote")
	for i in ids: ask(i, {"t": "choice", "q": [K.q[0] + "\nWhat will most of the others say?", K.q[1] + "\nWas sagen die meisten?"], "o": K.o, "quiet": true})
	begin("ask", SECS)
func on_answer(id: int, v: Variant) -> void: ans[id] = int(v)
func next(s: String) -> void:
	if s == "ask":
		var n := [0, 0, 0, 0]
		for i in ans: n[ans[i]] += 1
		var top: int = n.max(); var best := range(4).filter(func(k: int) -> bool: return n[k] == top and top > 1); K.best = best; K.a = ans.duplicate()
		var good := ans.keys().filter(func(i: int) -> bool: return ans[i] in best); var alone := ans.keys().filter(func(i: int) -> bool: return n[ans[i]] == 1)
		for i in good: score(i, 60 if best.size() == 1 else 40)
		if alone.size() == 1: K.sheep = alone[0]; tell([["Baa! %s is all alone.", "Mäh! %s steht ganz allein da."], ["The black sheep moves to %s.", "Das schwarze Schaf zieht zu %s."]][rng.randi() % 2].map(func(x: String) -> String: return x % Game.me.nm(alone[0])))
		elif best.is_empty(): tell(["No flock at all? You are cats, not sheep.", "Gar keine Herde? Ihr seid Katzen, keine Schafe."])
		elif good.size() == ids.size(): tell(["One heart, one brain. Shared by all of you.", "Ein Herz, ein Gehirn. Für euch alle zusammen."])
		else: quip_late("lead", leader())
		cheer(good, ans.keys().filter(func(i: int) -> bool: return not i in good)); begin("show", RV + 3.6, false, RV)
	elif s == "sheep" or cur + 1 >= N and (s == "show" and K.sheep == 0): over = true
	elif cur + 1 >= N: score(K.sheep, -50); cheer([], [K.sheep]); say(["The black sheep eats 50 points. Mmh.", "Das schwarze Schaf frisst 50 Punkte. Mampf."]); begin("sheep", 3.5, false, .8)
	else: ask_next()
func bot_answer(id: int, _f: Dictionary) -> Variant: return cur * 3 % 4 if rng.randf() < .5 else (id + cur) % 4 if rng.randf() < .5 else rng.randi() % 4
func build() -> void:
	super(); sheep = Node3D.new(); add_child(sheep); sheep.scale = Vector3.ONE * .8; sheep.visible = false; var wool := Make.mat(Color("#2f2a33"), .9); var skin := Make.mat(Color("#6b5a55"))
	for p: Vector3 in [Vector3(0, .42, 0), Vector3(-.18, .5, .06), Vector3(.18, .5, .02), Vector3(0, .6, -.06), Vector3(-.2, .36, -.1), Vector3(.22, .36, -.08)]: Make.add(sheep, Make.ball(.25), wool, p)
	Make.add(sheep, Make.ball(.17), skin, Vector3(0, .56, .3), Vector3(.85, 1, 1)); Make.add(sheep, Make.ball(.14), wool, Vector3(0, .72, .24))
	for x: float in [-1.0, 1.0]:
		Make.add(sheep, Make.ball(.05), Make.mat(Color.WHITE), Vector3(x * .08, .62, .42)); Make.add(sheep, Make.ball(.026), Make.mat(Color.BLACK), Vector3(x * .08, .62, .465)); Make.add(sheep, Make.ball(.07), skin, Vector3(x * .2, .6, .24), Vector3(1.4, .6, .6))
		for z: float in [-.12, .14]: Make.add(sheep, Make.tube(.04, .04, .26), skin, Vector3(x * .13, .12, z))
func view(dt: float) -> void:
	super(dt)
	if not K.get("sheep", 0): return
	var goal: Vector3 = desks[K.sheep].node.position + Vector3(-.12, 1.0, -.05)
	if _open: spot = goal
	if not _open and not sheep.visible: return
	if not sheep.visible: sheep.visible = true; sheep.position = goal + Vector3.UP * 5
	var far_ := sheep.position.distance_to(spot); sheep.position = sheep.position.lerp(spot, 1 - exp(-5 * dt)); sheep.position.y = maxf(sheep.position.y, spot.y) if far_ < .1 else lerpf(sheep.position.y, spot.y + minf(1.2, far_ * .5), .3)
	sheep.rotation.z = sin(_clk * 3) * .06; sheep.rotation.y = sin(_clk * .9) * .4
func page() -> void:
	if K.ph == "sheep": var w := sheet(1200); title(w, L.t("%s keeps the black sheep", "%s behält das schwarze Schaf") % Game.me.nm(K.sheep), 60); title(w, "−50", 100, UI.ORANGE); return
	var v := sheet(1500); small_(v, L.t("Question %d of %d", "Frage %d von %d") % [K.c, N]); title(v, L.p(K.q), 56); small_(v, L.t("What will most of the others say?", "Was werden die meisten sagen?"), 31, UI.ORANGE); var c := four(v, K.o, 610)
	if K.ph == "ask": for i in 4: pop_in(c[i].get_parent(), .25 + i * .12, "pop", 1 + i * .12)
	if K.ph != "show": return
	var order := range(4); order.sort_custom(func(x: int, y: int) -> bool: return K.a.values().count(x) < K.a.values().count(y)); var t := .2
	for i: int in order:                    # the small groups first, the flock last
		var w := ids.filter(func(p: int) -> bool: return K.a.get(p, -1) == i)
		if w: who(c[i], w, 22, t); t += .3
		if i in K.best: late(RV, func() -> void: paint_card(c[i], UI.GOLD); UI.bounce(c[i].get_parent(), 1.2, .4); Sfx.play("right"))
		else: late(RV, func() -> void: paint_card(c[i], MUTE))
