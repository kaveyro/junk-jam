extends Talk
# Four words with the same first letter. The table checks the letter, the players check the rest.
const N := 2
const C := 4
const LET := "ABDEFGHKLMNPRST"
var cats := []
var letters := []
var r := -1
var c := 0
var w := {}              # seat -> up to four words
var no := {}             # seat -> whose word is doubted (0 = all fine)
func setup() -> void: cats = deck("stop", N * C); letters = shuffled(Array(LET.split(""))).slice(0, N); start_talk()
func round_() -> void:
	r += 1; w.clear()
	for i in ids: w[i] = []
	K.merge({"l": letters[r], "k": cats.slice(r * C, r * C + C), "r": r + 1, "t": [], "stop": 0}, true); say(["The letter is … %s!" % letters[r], "Der Buchstabe ist … %s!" % letters[r]]); begin("letter", 3.0, false)
func ask_(i: int) -> void:
	var n: int = w[i].size(); var q: Array = K.k[n]
	ask(i, {"t": "text", "q": ["%s with %s   (%d/%d)" % [q[0], K.l, n + 1, C], "%s mit %s   (%d/%d)" % [q[1], K.l, n + 1, C]], "max": 24, "botspeed": .8, "quiet": true})
func on_answer(id: int, v: Variant) -> void:
	if step_ == "write" and v is String:
		w[id].append(v.strip_edges())
		if w[id].size() < C: ask_(id)
		elif left() > 12 and not K.stop: K.stop = id; limit = time + 12; K.sn += 1; K.say = ["STOP! %s is done. 12 seconds left!" % Game.me.nm(id), "STOPP! %s ist fertig. Noch 12 Sekunden!" % Game.me.nm(id)]; touch()
	elif step_ == "check": no[id] = K.op[v] if v is int and v < K.op.size() else 0
func tick(dt: float) -> void:
	S["pr"] = {}
	for i in ids: S.pr[i] = w[i].size() if step_ == "write" else 0
	super(dt)
func good(t: String) -> bool: var n := norm(t); return n.length() > 1 and n[0] == K.l.to_lower()
func check() -> void:
	no.clear(); var t := {}
	for i in ids: t[i] = w[i][c] if c < w[i].size() else ""
	K.t = t; K.q = K.k[c]; K["c"] = c + 1; K["p"] = {}; var op := []
	for i in ids: if good(t[i]) and not op.any(func(j: int) -> bool: return norm(t[j]) == norm(t[i])): op.append(i)
	K["op"] = op
	if op.size() > 0: for i in ids: ask(i, {"t": "choice", "q": ["%s with %s: which one does not count?" % [K.q[0], K.l], "%s mit %s: Was gilt nicht?" % [K.q[1], K.l]], "o": op.map(func(j: int) -> Array: return [t[j], t[j]]) + [["All fine!", "Alles gut!"]], "botspeed": .6, "quiet": true})
	quip("vote"); begin("check", 14 if op.size() else 1)
func next(s: String) -> void:
	match s:
		"letter":
			for i in ids: ask_(i)
			begin("write", 60)
		"write": c = 0; check()
		"check":
			var need := ids.size() / 2 + 1 if ids.size() > 2 else 2; var p := {}; var bad := []
			for j in K.op: if no.values().count(j) >= need: bad.append(norm(K.t[j]))
			for i in ids:
				var x := norm(K.t[i]); var twins := ids.filter(func(j: int) -> bool: return norm(K.t[j]) == x).size(); p[i] = 0 if not good(K.t[i]) or x in bad else 50 if twins == 1 else 25; score(i, p[i])
			K.p = p; K["bad"] = bad.size(); var top := ids.filter(func(i: int) -> bool: return p[i] == 50); cheer(top, ids.filter(func(i: int) -> bool: return p[i] == 0))
			if bad: tell(["That does not count. The people have spoken.", "Das gilt nicht. Das Volk hat gesprochen."])
			else: quip_late("lead", leader())
			begin("show", 4.6, false, .6)
		"show":
			c += 1
			if c < C: check()
			elif r + 1 < N: round_()
			else: over = true
		_: round_()
func bot_answer(id: int, f: Dictionary) -> Variant:
	if f.t == "choice": return f.o.size() - 1 if rng.randf() < .75 else rng.randi() % int(f.o.size())
	var a := data("words").filter(func(x: Array) -> bool: return norm(L.p(x)).begins_with(K.l.to_lower()) and L.p(x).length() < 20); return L.p(a[rng.randi() % a.size()]) if a and rng.randf() < .9 else K.l + "obo"
func page() -> void:
	if K.ph == "letter" or K.ph == "write":
		var v := sheet(1300); small_(v, L.t("Round %d of %d", "Runde %d von %d") % [K.r, N]); var h := UI.row(50); h.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(h); var b := card(h, K.l, UI.ORANGE, 230, 330)
		if K.ph == "letter": pop_in(b.get_parent(), .5, "gong", 1.2)
		if K.ph == "letter": return
		var g := UI.col(12); h.add_child(g)
		for k in C:
			var x := card(g, L.p(K.k[k]), PAPER, 34, 720)
			if not K.stop: pop_in(x.get_parent(), .1 + k * .12, "pop", 1 + k * .1)
		return
	var v := sheet(1400); title(v, L.t("%s with %s", "%s mit %s") % [L.p(K.q), K.l], 48); small_(v, L.t("Doubtful? Vote it out. A word nobody else has brings 50, otherwise 25.", "Fragwürdig? Stimmt es raus. Ein Wort, das sonst keiner hat, bringt 50, sonst 25.") if K.ph == "check" else " ", 26, UI.ORANGE); var g := grid(v, 2 if ids.size() > 3 else 1); g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for k in ids.size():
		var i: int = ids[k]; var t: String = K.t.get(i, ""); var x := card(g, t if t else "…", UI.CREAM if t else MUTE, 34, 640); var l := small_(x, Game.me.nm(i), 22); l.custom_minimum_size.x = 560; x.add_theme_constant_override("separation", 0); x.get_parent().add_theme_stylebox_override("panel", UI.sty(PAPER if good(t) else MUTE, 16, 10, 7, Game.me.color(i)))
		if K.ph == "check": pop_in(x.get_parent(), .1 + k * .12, "pop", 1 + k * .06)
		else: late(K.rv, func() -> void: l.text = Game.me.nm(i) + ("  +%d" % K.p[i] if K.p[i] else L.t("  counts nothing", "  zählt nicht")); paint_card(x, GOOD if K.p[i] == 50 else UI.GOLD if K.p[i] else BAD); if k == 0: Sfx.play("ding"))
