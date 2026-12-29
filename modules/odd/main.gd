extends Talk
const RN := 3
var ws := []
var r := -1
var odd := 0
var w := {}
var hints := {}
var votes := {}
var six := []
var took := -1
func setup() -> void: ws = deck("odd", RN); start_talk()
func round_() -> void:
	r += 1; w = ws[r]; odd = ids[rng.randi() % ids.size()]; hints = {}; votes.clear(); took = -1
	for i in ids: hints[i] = []
	K.merge({"h": {}, "c": r + 1, "cat": w.c, "v": {}, "odd": 0, "word": "", "caught": false, "took": -1, "six": []}, true); quip("odd"); hint(1)
func hint(k: int) -> void:
	for i in ids: ask(i, {"t": "text", "q": ["You are the odd one! You only know the category: %s.\nBluff with one word." % w.c[0], "Du bist ahnungslos! Du kennst nur die Kategorie: %s.\nBluffe mit einem Wort." % w.c[1]] if i == odd else ["The word is: %s\nGive a hint in one word. Not too clear!" % w.w[0].to_upper(), "Das Wort ist: %s\nGib einen Hinweis in einem Wort. Nicht zu klar!" % w.w[1].to_upper()], "max": 18, "botspeed": .8})
	begin("hint%d" % k, 40)
func on_answer(id: int, v: Variant) -> void:
	if step_.begins_with("hint") and v is String: hints[id].append(v)
	elif step_ == "vote": votes[id] = others(id)[int(v)]
	elif step_ == "guess": took = int(v)
func others(id: int) -> Array: return ids.filter(func(i: int) -> bool: return i != id)
func next(s: String) -> void:
	match s:
		"hello", "show":
			if r + 1 < RN: round_()
			else: over = true
		"hint1": fill(1); K.h = hints.duplicate(true); hint(2)
		"hint2":
			fill(2); K.h = hints.duplicate(true); quip("vote")
			for i in ids: ask(i, {"t": "choice", "q": ["Who does not know the word?", "Wer kennt das Wort nicht?"], "o": others(i).map(func(x: int) -> Array: return [Game.me.nm(x), Game.me.nm(x)]), "botspeed": 1.3})
			begin("vote", 40)
		"vote":
			var c := {}; var good := []
			for i in votes:
				c[votes[i]] = c.get(votes[i], 0) + 1
				if votes[i] == odd: score(i, 60); good.append(i)
			var top: int = c.values().max() if c else 0; var caught: bool = top > 0 and c.get(odd, 0) == top and c.values().count(top) == 1; K.v = votes.duplicate(); K.odd = odd; K.caught = caught
			if not caught: score(odd, 120)
			cheer(good if caught else [odd], [odd] if caught else others(odd)); quip_late("caught" if caught else "escaped", odd); var t := 1.6 + ids.size() * .15; begin("who", t + 2.6, false, t)
		"who":
			if K.caught:
				six = shuffled(data("odd").filter(func(x: Dictionary) -> bool: return x.c == w.c and x.w != w.w)).slice(0, 3).map(func(x: Dictionary) -> Array: return x.w); six.append(w.w); six = shuffled(six); K["six"] = six
				ask(odd, {"t": "choice", "q": ["Caught! Last chance: what is the word?", "Erwischt! Letzte Chance: Wie heißt das Wort?"], "o": six, "quiet": true}); begin("guess", 15)
			else: done()
		"guess":
			if took >= 0 and six[took] == w.w: score(odd, 70); cheer([odd])
			else: cheer([], [odd])
			done()
func done() -> void: K.word = w.w; K["took"] = took; begin("show", 5, false, .6)
func fill(k: int) -> void: for i in ids: if hints[i].size() < k: hints[i].append("…")
func bot_answer(id: int, f: Dictionary) -> Variant:
	if f.t == "text": return L.p(w.h[(id + hints[id].size() * 3) % 4]) if id != odd else L.p(data("odd")[(id * 7 + r + hints[id].size()) % 30].h[id % 4])
	if step_ == "vote" and rng.randf() < .4 and id != odd: return others(id).find(odd)
	return super(id, f)
func page() -> void:
	var v := sheet(1500); small_(v, L.t("Round %d of %d", "Runde %d von %d") % [K.c, RN])
	if K.ph == "show": title(v, L.t("The word was: %s", "Das Wort war: %s") % L.p(K.word))
	elif K.ph == "guess": title(v, L.t("%s, last chance: which word was it?", "%s, letzte Chance: Welches Wort war es?") % Game.me.nm(K.odd)); four(v, K.six, 600); return
	else: title(v, L.t("Category: %s", "Kategorie: %s") % L.p(K.cat))
	var sub := small_(v, {"hint1": L.t("Everyone knows the word, except one. Write one hint.", "Alle kennen das Wort, nur einer nicht. Schreibt einen Hinweis."), "hint2": L.t("Read the hints, then write a second one.", "Lest die Hinweise, dann kommt ein zweiter."), "vote": L.t("Whose hints sound made up?", "Wessen Hinweise klingen geraten?"), "who": L.t("The odd one is …", "Der Ahnungslose ist …"), "show": L.t("%s had no idea", "%s hatte keine Ahnung") % Game.me.nm(K.odd) + (L.t(", but guessed it in the end!", ", hat es am Ende aber erraten!") if K.caught and K.took >= 0 and K.six[K.took] == K.word else L.t(" and got caught.", " und wurde erwischt.") if K.caught else L.t(" and nobody noticed.", ", und keiner hat es gemerkt."))}[K.ph], 32, UI.ORANGE)
	if K.ph == "hint1": return
	var g := grid(v, 4 if ids.size() in [4, 7, 8] else 3); var wide := 345 if g.columns == 4 else 460; if K.ph == "who": drum(K.rv)
	for i in ids:
		var c: Color = Game.me.color(i); var known: bool = K.ph == "show"; var x := card(g, Game.me.nm(i), c if not known or K.odd == i else c.lerp(UI.CREAM, .6), 25, wide)
		for h in K.h.get(i, []): var l := UI.text(("“%s”" if not L.de else "„%s“") % h, 32, ink(c) if not known or K.odd == i else UI.DARK, 900, true); x.add_child(l)
		if K.ph == "hint2" or K.ph == "vote" and K.h[i].size() > 1: pop_in(x.get_child(x.get_child_count() - 1), .3 + ids.find(i) * .25)
		var by: Array = K.v.keys().filter(func(p: int) -> bool: return K.v[p] == i)
		if by and K.ph == "who": who(x, by, 17, .4)
		elif by: who(x, by, 17)
		if K.ph == "who": late(K.rv, func() -> void:
			if K.odd == i: UI.bounce(x.get_parent(), 1.35, .45); Sfx.play("gong", 1.3, -4); sub.text = L.t("The odd one is %s!", "Der Ahnungslose ist %s!") % Game.me.nm(i)
			else: x.get_parent().modulate = Color(1, 1, 1, .4))
