extends Talk
const STEP := 1.1
var ph := {}
var pic := {}
var order := []
var cur := -1
var lies := {}
var opt := []
var pick := {}
var pool := []
func setup() -> void: pool = deck("phrases", 40); order = shuffled(ids).slice(0, 5); start_talk()
func on_answer(id: int, v: Variant) -> void:
	match step_:
		"draw": pic[id] = Paint.clean(v)
		"lie": lies[id] = str(v)
		"vote": pick[id] = int(v)
func next(s: String) -> void:
	match s:
		"hello":
			for i in ids: ph[i] = pool.pop_back(); ask(i, {"t": "draw", "q": ["Draw: %s" % ph[i][0], "Male: %s" % ph[i][1]], "botspeed": .8})
			quip("draw"); begin("draw", 80)
		"draw", "show":
			cur += 1; lies.clear(); pick.clear()
			if cur >= order.size(): over = true; return
			var a: int = order[cur]; K["pic"] = pic.get(a, []); K["by"] = a; K["c"] = cur + 1; K["of"] = order.size(); K["o"] = []; K["res"] = []; quip("lie")
			for i in ids: if i != a: ask(i, {"t": "text", "q": ["Invent a title that sounds real.", "Erfinde einen Titel, der echt klingt."], "max": 44, "pic": K.pic, "botspeed": .7})
			begin("lie", 40)
		"lie":
			var a: int = order[cur]; opt = [[ph[a], []]]; quip("truth")
			for i in lies:
				if same(lies[i], ph[a]): score(i, 100); continue
				var hit := false
				for o in opt: if o[1] and same(lies[i], o[0]): o[1].append(i); hit = true
				if not hit: opt.append([[lies[i], lies[i]], [i]])
			while opt.size() < 4: opt.append([pool.pop_back() if pool else ["A mistake", "Ein Versehen"], [-1]])
			opt = shuffled(opt); K.o = opt.map(func(o: Array) -> Array: return o[0])
			for i in ids: if i != a: ask(i, {"t": "choice", "q": ["Which title is real?", "Welcher Titel ist echt?"], "o": opt.map(func(o: Array) -> Array: return [o[0][0] + (" (yours)" if i in o[1] else ""), o[0][1] + (" (deiner)" if i in o[1] else "")]), "botspeed": .8, "mine": opt.map(func(o: Array) -> bool: return i in o[1]).find(true)})
			begin("vote", 25)
		"vote":
			var good := []; var best := 0; var most := 0; var a: int = order[cur]
			for i in pick:
				var o: Array = opt[pick[i]]
				if o[1].is_empty(): score(i, 100); score(a, 50); good.append(i)
				else: for x in o[1]: if x > 0 and x != i: score(x, 50)
			K.res = opt.map(func(o: Array) -> Array: return [o[1], pick.keys().filter(func(i: int) -> bool: return opt[pick[i]] == o)])
			for r in K.res: if r[0] and r[0][0] > 0 and r[1].size() > most: most = r[1].size(); best = r[0][0]
			if good: good.append(a)
			cheer(good, ids.filter(func(i: int) -> bool: return not i in good and i != best))
			if best: quip_late("fooled", best)
			else: quip_late("some" if good else "none")
			var n: int = K.res.filter(func(r: Array) -> bool: return r[1] and r[0]).size(); var t := 1.0 + n * STEP; begin("show", t + 4.8, false, t + .4)
func bot_answer(id: int, f: Dictionary) -> Variant:
	match f.t:
		"draw":
			var t: String = ph[id][0].to_lower()
			for w: String in Doodle.LIB: if w in t: return Doodle.strokes(w, rng)
			return Doodle.strokes("", rng)
		"text": return L.p(data("phrases")[rng.randi() % 60])
	var k: int = rng.randi() % f.o.size(); return (k + 1) % f.o.size() if k == f.get("mine", -1) else k
func page() -> void:
	if K.ph == "draw": var w := sheet(1300); title(w, L.t("Everybody draws", "Alle malen"), 64); title(w, L.t("Your sheet and your secret title are on your own device.", "Dein Blatt und dein geheimer Titel sind auf deinem eigenen Gerät."), 34, UI.BROWN); return
	var v := sheet(1540, 88, 215); small_(v, L.t("A work by %s", "Ein Werk von %s") % Game.me.nm(K.by) + "   ·   %d / %d" % [K.c, K.of], 30); var r := UI.row(22); r.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(r)
	if K.ph == "lie": pop_in(picture(r, K.pic, 560), .15, "whoosh"); title(v, L.t("Invent a title that sounds real.", "Erfindet einen Titel, der echt klingt."), 34, UI.ORANGE); return
	picture(r, K.pic, 520); var g := UI.col(9); g.alignment = BoxContainer.ALIGNMENT_CENTER; r.add_child(g); var k := 0; var end: float = K.rv - .4
	if K.ph == "vote": g.add_child(UI.text(L.t("Which title is real?", "Welcher Titel ist echt?"), 34, UI.ORANGE, 900, true))
	for j in K.o.size():
		var q: Array = K.res[j] if K.res else []; var x := card(g, L.p(K.o[j]), PAPER, 26, 760)
		if not q: pop_in(x.get_parent(), .3 + j * .12); continue
		var truth: bool = q[0].is_empty(); var t := end if truth or not q[1] else 1.0 + k * STEP
		if not truth and q[1]: k += 1
		var by := UI.text(L.t("THE REAL TITLE", "DER ECHTE TITEL") if truth else L.t("made up by the house", "vom Haus erfunden") if -1 in q[0] else L.t("by ", "von ") + ", ".join(q[0].map(func(i: int) -> String: return Game.me.nm(i))), 19, UI.BROWN, 900, true); by.modulate.a = 0; x.add_theme_constant_override("separation", 2); var ln := UI.row(12); ln.alignment = BoxContainer.ALIGNMENT_CENTER; x.add_child(ln); ln.add_child(by)
		if q[1]: who(ln, q[1], 17, maxf(.2, t - .7)).custom_minimum_size.x = mini(q[1].size(), 4) * 100
		late(t, func() -> void: by.modulate.a = 1; paint_card(x, GOOD if truth else BAD if q[1] else MUTE); if truth or q[1]: UI.bounce(x.get_parent(), 1.1, .3); Sfx.play("right" if truth else "buzz", 1.0, 0 if truth else -8))
