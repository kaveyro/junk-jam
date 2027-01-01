extends Talk
var books := []              # per player: [[seat, "text" or strokes], …]
var steps := 0
var n := 0
var bk := 0
var pg := 0
var votes := {}
var ph: Array = []
func setup() -> void: ph = deck("phrases", 30); steps = 3 if ids.size() == 3 else 4 if ids.size() == 4 else 5; books = ids.map(func(_i: int) -> Array: return []); start_talk()
func book_of(k: int) -> int: return posmod(k - n, ids.size())        # which book lies in front of player k
func write() -> void:
	K["no"] = n + 1; K["of"] = steps; var draws := n % 2 == 1; quip("write" if n == 0 else "draw" if draws else "guess")
	for k in ids.size():
		var b: Array = books[book_of(k)]; var i: int = ids[k]
		if n == 0: ask(i, {"t": "text", "q": ["Write something worth drawing. For example:\n%s" % ph[k][0], "Schreib etwas, das man malen kann. Zum Beispiel:\n%s" % ph[k][1]], "max": 60, "botspeed": .6})
		elif draws: ask(i, {"t": "draw", "q": ["Draw: %s" % (b[-1][1][0] if b[-1][1] is Array else b[-1][1]), "Male: %s" % (b[-1][1][1] if b[-1][1] is Array else b[-1][1])], "botspeed": .6})
		else: ask(i, {"t": "text", "q": ["What do you see?", "Was siehst du?"], "max": 60, "pic": b[-1][1], "botspeed": .6})
	K["see"] = ids.map(func(i: int) -> Array: return books[book_of(ids.find(i))][-1][1] if n > 0 and not draws else []); begin("write", 45 if n == 0 else 75 if draws else 40)
func on_answer(id: int, v: Variant) -> void:
	if step_ == "vote": votes[id] = int(v); return
	var b: Array = books[book_of(ids.find(id))]
	if b.size() == n and step_ == "write": b.append([id, Paint.clean(v) if v is Array else v])
func next(s: String) -> void:
	match s:
		"hello": write()
		"write":
			for k in ids.size(): var b: Array = books[book_of(k)]; if b.size() == n: b.append([ids[k], [] if n % 2 else ph[k]])
			n += 1
			if n < steps: write()
			else: K["see"] = []; bk = 0; pg = 0; show_page()
		"page":
			pg += 1
			if pg < books[bk].size(): show_page()
			else:
				votes.clear(); quip("vote")
				for i in ids: ask(i, {"t": "choice", "q": ["Best page of this book?", "Beste Seite in diesem Buch?"], "o": range(books[bk].size()).map(func(p: int) -> Array: return ["%d: %s" % [p + 1, Game.me.nm(books[bk][p][0])], "%d: %s" % [p + 1, Game.me.nm(books[bk][p][0])]])})
				begin("vote", 15)
		"vote":
			var c := {}
			for i in votes: var w: int = books[bk][votes[i]][0]; c[votes[i]] = c.get(votes[i], 0) + 1; if w != i: score(w, 50)
			K["c"] = c; var top: int = c.values().max() if c else 0; cheer(c.keys().filter(func(p: int) -> bool: return c[p] == top).map(func(p: int) -> int: return books[bk][p][0])); quip_late("laugh"); begin("best", 3.2, false, .5)
		"best":
			bk += 1; pg = 0; K["c"] = {}
			if bk < books.size(): show_page()
			else: over = true
func show_page() -> void: K["b"] = books[bk].slice(0, pg + 1); K["bk"] = bk + 1; K["c"] = {}; begin("page", 4.4 if pg % 2 else 3.4, false)
func bot_answer(id: int, f: Dictionary) -> Variant:
	if f.t == "draw":
		var x: Variant = books[book_of(ids.find(id))][-1][1]; var t := (str(x[0]) if x is Array and x else str(x)).to_lower()
		for w: String in Doodle.LIB: if w in t: return Doodle.strokes(w, rng)
		return Doodle.strokes(Doodle.LIB.keys()[rng.randi() % Doodle.LIB.size()] if rng.randf() < .7 else "", rng)
	if f.t == "text": return L.p(ph[rng.randi() % ph.size()])
	return super(id, f)
func page() -> void:
	if K.ph == "write":
		var own := Game.me.own_screen(); var k := ids.find(own); var v := sheet(1300); title(v, L.t("Page %d of %d", "Seite %d von %d") % [K.no, K.of], 40, UI.ORANGE)
		if k >= 0 and K.no % 2 == 1 and K.no > 1: picture(v, K.see[k], 440); return
		title(v, L.t("Write something worth drawing.", "Schreibt etwas, das man malen kann.") if K.no == 1 else L.t("Now draw what is written there.", "Jetzt malen, was da steht.") if K.no % 2 == 0 else L.t("And what is that supposed to be?", "Und was soll das sein?"), 58); small_(v, L.t("Keep your sheet to yourself. Every book moves on to the next player.", "Lass niemanden auf dein Blatt schauen. Jedes Buch wandert weiter zum Nächsten."), 30); return
	var v := sheet(1540, 88, 215); var last: int = K.b.size() - 1; small_(v, L.t("Book %d of %d", "Buch %d von %d") % [K.bk, ids.size()] + "  ·  " + L.t("started by %s", "angefangen von %s") % Game.me.nm(K.b[0][0]), 28)
	if K.ph == "page":                       # one page at a time, large
		var c := Game.me.color(K.b[last][0]); var x := card(v, ("%d.  " % (last + 1)) + Game.me.nm(K.b[last][0]) + (L.t(" drew", " malte") if last % 2 else L.t(" wrote", " schrieb")), c, 30, 1460)
		if last > 0: var p: Variant = K.b[last - 1][1]; if last % 2: x.add_child(UI.wrap(UI.text("“%s”" % L.p(p), 28, ink(c), 700, true), 1200))
		if last % 2: picture(x, K.b[last][1], 520)
		else:
			var r := UI.row(24); r.alignment = BoxContainer.ALIGNMENT_CENTER; x.add_child(r)
			if last > 0: picture(r, K.b[last - 1][1], 330)
			var l := UI.wrap(UI.text(L.p(K.b[last][1]), 58, ink(c), 1000, true), 850); l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; r.add_child(l); r.custom_minimum_size.y = 340
		pop_in(x.get_parent(), .1, "whoosh"); return
	var g := grid(v, 3); var top: int = K.c.values().max() if K.c else 0
	for k in K.b.size():
		var c := Game.me.color(K.b[k][0]); var hit: int = K.c.get(k, 0); var x := card(g, "%d.  %s%s" % [k + 1, Game.me.nm(K.b[k][0]), "   ×%d" % hit if hit else ""], c, 25, 480)
		if k % 2: picture(x, K.b[k][1], 225)
		else: var l := UI.wrap(UI.text(L.p(K.b[k][1]), 32, ink(c), 900, true), 430); l.custom_minimum_size.y = 225; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; x.add_child(l)
		if K.ph == "best" and hit == top and top > 0: late(.5, func() -> void: UI.bounce(x.get_parent(), 1.2, .4); Sfx.play("ding"))
		elif K.ph == "best": x.get_parent().modulate = Color(1, 1, 1, .55)
