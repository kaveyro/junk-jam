extends Talk
var duel := []           # [prompt, a, b, text a, text b]
var todo := {}
var cur := -1
var votes := {}
var jokes := []
func setup() -> void:
	var p := deck("prompts", ids.size()); jokes = shuffled(data("jokes")); var o := shuffled(ids)
	for k in o.size(): duel.append([p[k], o[k], o[(k + 1) % o.size()], null, null])
	for i in ids: todo[i] = duel.filter(func(d: Array) -> bool: return i in [d[1], d[2]])
	start_talk()
func give(i: int) -> void: if todo[i]: ask(i, {"t": "text", "q": todo[i][0][0], "max": 50, "botspeed": .8})
func on_answer(id: int, v: Variant) -> void:
	if step_ == "write" and v is String: var d: Array = todo[id].pop_front(); d[3 if d[1] == id else 4] = v; give(id)
	elif step_ == "vote": votes[id] = int(v)
func next(s: String) -> void:
	match s:
		"hello": 
			for i in ids: give(i)
			quip("write"); begin("write", 90)
		"write", "show":
			cur += 1; votes.clear()
			if cur >= duel.size(): over = true; return
			var d: Array = duel[cur]; for k in [3, 4]: if d[k] == null: d[k] = ["(fell asleep)", "(eingeschlafen)"]
			K["q"] = d[0]; K["o"] = [d[3], d[4]]; K["c"] = cur + 1; K["of"] = duel.size(); K["r"] = []
			for i in ids: if not i in [d[1], d[2]]: ask(i, {"t": "choice", "q": d[0], "o": [d[3], d[4]], "botspeed": .7})
			if cur % 2 == 0: quip("vote")
			begin("vote", 18)
		"vote":
			var d: Array = duel[cur]; var w := [votes.keys().filter(func(i: int) -> bool: return votes[i] == 0), votes.keys().filter(func(i: int) -> bool: return votes[i] == 1)]; var n: int = maxi(1, w[0].size() + w[1].size())
			for k in 2: score(d[1 + k], int(100.0 * w[k].size() / n) + (25 if w[k].size() == n and w[k] else 0))
			K["r"] = [[d[1], w[0]], [d[2], w[1]]]
			if w[0].size() != w[1].size(): var b := 0 if w[0].size() > w[1].size() else 1; cheer([d[1 + b]], [d[2 - b]])
			else: cheer([d[1], d[2]])
			quip_late("laugh"); var t := .7 + maxi(w[0].size(), w[1].size()) * .3 + .4; begin("show", t + 4.0, false, t)
func bot_answer(id: int, f: Dictionary) -> Variant: return L.p(jokes[(id * 3 + f.uid) % jokes.size()]) if f.t == "text" else rng.randi() % 2
func page() -> void:
	var v := sheet(1480)
	if K.ph == "write": title(v, L.t("Be funny. No pressure.", "Sei lustig. Kein Druck."), 64); title(v, L.t("Two prompts for everyone. Write your answers on your own device.", "Zwei Vorlagen für jeden. Schreib deine Antworten auf deinem eigenen Gerät."), 34, UI.BROWN); return
	small_(v, L.t("Duel %d of %d", "Duell %d von %d") % [K.c, K.of]); title(v, L.p(K.q)); v.add_child(UI.gap(6)); var g := grid(v, 2)
	for k in 2:
		var r: Array = K.r[k] if K.r else []; var x := card(g, L.p(K.o[k]), PAPER, 42, 690); (x.get_node("text") as Label).custom_minimum_size.y = 130; (x.get_node("text") as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if not r: pop_in(x.get_parent(), .3 + k * .8, "whoosh"); continue
		var best: bool = K.r[k][1].size() >= K.r[1 - k][1].size(); var by := UI.text(L.t("by %s", "von %s") % Game.me.nm(r[0]) + "   " + ("%d" % r[1].size() if r[1] else ""), 28, UI.BROWN, 900, true); by.modulate.a = 0; x.add_child(by)
		if r[1]: who(x, r[1], 22, .7)
		late(K.rv, func() -> void: by.modulate.a = 1; paint_card(x, UI.GOLD if best else MUTE); if best: UI.bounce(x.get_parent(), 1.15, .35); Sfx.play("ding"))
