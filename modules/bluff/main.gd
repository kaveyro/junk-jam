extends Talk
const STEP := 1.15               # seconds between two uncovered answers
var qs := []
var cur := -1
var lies := {}
var opt := []            # [text pair, [authors]]; authors empty = the truth, -1 = the house
var pick := {}
func setup() -> void: qs = deck("bluff", 3 if ids.size() > 4 else 4); K = {}; start_talk()
func q_next() -> void:
	cur += 1; lies.clear(); pick.clear(); K.merge({"q": qs[cur].q, "c": cur + 1, "of": qs.size(), "o": [], "res": []}, true); quip("lie")
	for i in ids: ask_lie(i)
	begin("lie", 45)
func ask_lie(i: int, again := false) -> void: var q: Array = qs[cur].q; ask(i, {"t": "text", "q": [("Too close to the truth! Another one.\n" if again else "Invent a believable answer.\n") + q[0], ("Zu nah an der Wahrheit! Noch eine.\n" if again else "Erfinde eine glaubhafte Antwort.\n") + q[1]], "max": 32, "botspeed": .7})
func on_answer(id: int, v: Variant) -> void:
	if step_ == "lie" and v is String:
		if same(v, qs[cur].a) or close(v, qs[cur].a): ask_lie(id, true)
		else: lies[id] = v
	elif step_ == "vote": pick[id] = int(v)
func next(s: String) -> void:
	match s:
		"hello", "show":
			if cur + 1 < qs.size(): q_next()
			else: over = true
		"lie":
			opt = [[qs[cur].a, []]]
			for i in lies:
				var hit := false
				for o in opt: if o[1] and same(lies[i], o[0]): o[1].append(i); hit = true
				if not hit: opt.append([[lies[i], lies[i]], [i]])
			var f := shuffled(qs[cur].f)
			while opt.size() < 4 and f: var x: Array = f.pop_back(); if not opt.any(func(o: Array) -> bool: return same(x[0], o[0]) or same(x[1], o[0])): opt.append([x, [-1]])
			opt = shuffled(opt); K["o"] = opt.map(func(o: Array) -> Array: return o[0]); K["res"] = []; quip("truth")
			for i in ids: var own := opt.map(func(o: Array) -> bool: return i in o[1]).find(true); ask(i, {"t": "choice", "q": qs[cur].q, "o": opt.map(func(o: Array) -> Array: return [o[0][0] + (" (yours)" if i in o[1] else ""), o[0][1] + (" (deine)" if i in o[1] else "")]), "mine": own})
			begin("vote", 32)
		"vote":
			var best := 0; var most := 0; var good := []
			for i in pick:
				var o: Array = opt[pick[i]]
				if o[1].is_empty(): score(i, 100); good.append(i)
				else: for a in o[1]: if a != i and a > 0: score(a, 50)
			K["res"] = opt.map(func(o: Array) -> Array: return [o[1], pick.keys().filter(func(i: int) -> bool: return opt[pick[i]] == o)])
			for r in K.res: if r[0] and r[0][0] > 0 and r[1].size() > most: most = r[1].size(); best = r[0][0]
			var n: int = K.res.filter(func(r: Array) -> bool: return r[1] and r[0]).size(); cheer(good + ([best] if best and not best in good else []), ids.filter(func(i: int) -> bool: return not i in good and i != best))
			if most > 1 or best and rng.randf() < .5: quip_late("fooled", best)
			else: quip_late("none" if good.is_empty() else "some")
			var t := 1.0 + n * STEP; begin("show", t + 5.5, false, t + .5)
func bot_answer(id: int, f: Dictionary) -> Variant:
	if f.t == "text": var x: Array = qs[cur].f[(id + cur) % qs[cur].f.size()]; return L.p(x)
	var c := range(f.o.size()).filter(func(k: int) -> bool: return k != f.mine); var t := opt.map(func(o: Array) -> bool: return o[1].is_empty()).find(true); return t if rng.randf() < .3 else c[rng.randi() % c.size()]
func page() -> void:
	var v := sheet(1520); small_(v, L.t("Fact %d of %d", "Tatsache %d von %d") % [K.c, K.of]); title(v, L.p(K.q))
	if K.ph == "lie": title(v, L.t("Everyone is inventing an answer that sounds true.", "Alle erfinden gerade eine Antwort, die echt klingt."), 32, UI.ORANGE); return
	var many: bool = K.o.size() > 6; var g := grid(v, 3 if many else 2); var k := 0; var end: float = K.rv - .5
	if K.ph == "vote": small_(v, L.t("Which one is true?", "Was stimmt wirklich?"), 32, UI.ORANGE)
	for j in K.o.size():
		var r: Array = K.res[j] if K.res else []; var x := card(g, L.p(K.o[j]), PAPER, 27 if many else 31, 470 if many else 700)
		if not r:
			if not K.res: pop_in(x.get_parent(), .3 + j * .1)
			continue
		var truth: bool = r[0].is_empty(); var t := end if truth or not r[1] else 1.0 + k * STEP
		if not truth and r[1]: k += 1
		var by := UI.wrap(UI.text(L.t("THE TRUTH", "DIE WAHRHEIT") if truth else L.t("made up by the house", "vom Haus erfunden") if -1 in r[0] else L.t("Lie by ", "Lüge von ") + ", ".join(r[0].map(func(i: int) -> String: return Game.me.nm(i))), 24 if truth else 21, UI.BROWN, 900, true), 420); by.modulate.a = 0; x.add_child(by)
		if r[1]: who(x, r[1], 19, maxf(.2, t - .75))
		late(t, func() -> void: by.modulate.a = 1; paint_card(x, GOOD if truth else BAD if r[1] else MUTE); if truth or r[1]: UI.bounce(x.get_parent(), 1.12, .3); Sfx.play("right" if truth else "buzz", 1.0, 0 if truth else -8))
