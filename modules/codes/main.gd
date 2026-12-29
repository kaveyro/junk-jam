extends Talk
# K.open: -1 closed, 0/1 word of a team, 2 nobody's, 3 bomb. The key itself only travels inside the form of the two bosses.
const SHADE := [Color("#d9cdb4"), Color("#4a3f52")]
var key := []
var theme := []          # card -> theme, only for the bots
var boss := [0, 0]
var turn := 0
var turns := 0
var cur := {}
var ok := {}
var pass_ := {}
var win := -1
var found := [0, 0]
var need_ := [6, 5]
var secret := []         # everybody: the key, once this screen has seen it
var cards := []
func setup() -> void:
	var th := shuffled(data("codes")); var w := []
	for t in 6: for x in shuffled(th[t].w).slice(0, 3 if t < 4 else 2): w.append([x, th[t].t])
	w = shuffled(w); key = shuffled([0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 2, 2, 2, 2, 3]); theme = w.map(func(x: Array) -> Array: return x[1]); turn = rng.randi() % 2
	if turn == 1: key = key.map(func(k: int) -> int: return 1 - k if k < 2 else k); need_ = [5, 6]
	for t in 2:                          # people are bosses rather than bots
		var m := shuffled(ids.filter(func(i: int) -> bool: return team[i] == t)); var hu := m.filter(func(i: int) -> bool: return not Game.is_bot(Game.me.seat(i))); boss[t] = hu[0] if hu.size() > 1 else m[0] if hu.is_empty() else m.filter(func(i: int) -> bool: return i != hu[0])[0]
	start_talk(4.2); K.merge({"w": w.map(func(x: Array) -> Array: return x[0]), "open": range(16).map(func(_i: int) -> int: return -1), "boss": boss, "t": turn, "clue": "", "num": 0, "left": need_, "win": -1}, true)
func words_(c: int) -> Array: var a := range(16).filter(func(k: int) -> bool: return key[k] == c and K.open[k] < 0); return [", ".join(a.map(func(k: int) -> String: return K.w[k][0])), ", ".join(a.map(func(k: int) -> String: return K.w[k][1]))]
func clue_() -> void:
	turns += 1; K.t = turn; K.clue = ""; K.num = 0; var m := words_(turn); var b := words_(3); var nm := Game.me.nm(boss[turn])
	say(["%s is thinking. Do not disturb." % nm, "%s denkt nach. Nicht stören." % nm])
	ask(boss[turn], {"t": "text", "q": ["Your words: %s\nBomb: %s\nOne clue and a number, for example: sea 2" % [m[0], b[0]], "Eure Wörter: %s\nBombe: %s\nEin Hinweis und eine Zahl, zum Beispiel: Meer 2" % [m[1], b[1]]], "max": 26, "key": key, "botspeed": .7}); begin("clue", 60)
func on_answer(id: int, v: Variant) -> void:
	if step_ != "clue" or id != boss[turn] or not v is String: return
	var s: String = v.strip_edges(); var n := 1; var d := s.right(1)
	if d.is_valid_int(): n = clampi(int(d), 1, 6); s = s.left(-1).strip_edges()
	var x := norm(s)
	if x == "" or range(16).any(func(k: int) -> bool: return K.open[k] < 0 and (norm(K.w[k][0]) == x or norm(K.w[k][1]) == x)): K.clue = ["(invalid)", "(ungültig)"]; n = 0
	else: K.clue = [s, s]
	K.num = n
func crew() -> Array: return ids.filter(func(i: int) -> bool: return team[i] == turn and i != boss[turn])
func guess_() -> void:
	ok.clear(); pass_.clear()
	for i in crew(): if not cur.has(i) or K.open[cur[i]] >= 0: cur[i] = range(16).filter(func(k: int) -> bool: return K.open[k] < 0)[0]
	begin("guess", 40, false)
func lit() -> Array: return (ok.keys() + pass_.keys()) if step_ == "guess" else []
func tick(dt: float) -> void:
	if step_ == "guess":
		var c := crew()
		for i in c:
			var d := flick(i); var p := pad(i)
			if d >= 0 and not ok.has(i): var v: Vector2i = [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN][d]; cur[i] = posmod(cur[i] % 4 + v.x, 4) + posmod(cur[i] / 4 + v.y, 4) * 4
			if p.hit[1]:
				if pass_.has(i): pass_.erase(i)
				else: pass_[i] = 1; ok.erase(i)
			if p.hit[0]:
				if ok.has(i): ok.erase(i)
				elif K.open[cur[i]] < 0: ok[i] = 1; pass_.erase(i)
		S["c"] = c.map(func(i: int) -> Array: return [i, cur[i], 1 if ok.has(i) else 2 if pass_.has(i) else 0])
		if left() > .05 and (ok.size() == c.size() and c.all(func(i: int) -> bool: return cur[i] == cur[c[0]]) or pass_.size() * 2 > c.size()): limit = time
	else: S["c"] = []
	super(dt)
func next(s: String) -> void:
	match s:
		"clue":
			if K.num == 0:
				if L.p(K.clue) == "": K.clue = ["(nothing)", "(nichts)"]
				say(["That was no clue. Next team!", "Das war kein Hinweis. Nächstes Team!"]); turn = 1 - turn; begin("fail", 3, false)
			else: say(["Aha. And what does that mean?", "Aha. Und was soll das heißen?"]); K["done"] = 0; guess_()
		"guess":
			if ok.is_empty() or pass_.size() * 2 > crew().size(): turn = 1 - turn; clue_(); return
			var votes := ok.keys().map(func(i: int) -> int: return cur[i]); var b: int = votes[0]
			for v: int in votes: if votes.count(v) > votes.count(b): b = v
			var k: int = key[b]; K.open[b] = k; K["last"] = b
			if k < 2: found[k] += 1; K.left = [need_[0] - found[0], need_[1] - found[1]]
			if k < 2: for i in ids: if team[i] == k: score(i, 20)
			if k == turn: K.done += 1; cheer(ids.filter(func(i: int) -> bool: return team[i] == turn)); tell([["Yes! Mind readers!", "Ja! Gedankenleser!"], ["Correct. Suspiciously correct.", "Richtig. Verdächtig richtig."], ["One less to find.", "Eins weniger zu finden."]][rng.randi() % 3])
			else: cheer([], ids.filter(func(i: int) -> bool: return team[i] == turn)); tell(["BOOM. That was the bomb.", "BUMM. Das war die Bombe."] if k == 3 else ["Wrong team, but thank you!", "Falsches Team, aber danke!"] if k < 2 else ["Nobody wants that word.", "Das Wort will keiner."])
			if k == 3: win = 1 - turn
			for t in 2: if found[t] >= need_[t]: win = t
			K["hit"] = k == turn; begin("open", 3.4, false, 1.2)
		"open":
			if win < 0 and turns >= 12 and (not K.hit or K.done > K.num): win = 0 if K.left[0] < K.left[1] else 1
			if win >= 0:
				K.win = win; K.open = key
				for i in ids: if team[i] == win: score(i, 100)
				cheer(ids.filter(func(i: int) -> bool: return team[i] == win), ids.filter(func(i: int) -> bool: return team[i] != win)); say(["Case closed!", "Fall gelöst!"]); begin("end", 5.5, false)
			elif K.hit and K.done <= K.num: guess_()
			else: turn = 1 - turn; clue_()
		"end": over = true
		_: clue_()
func rank() -> Array: return rank_teams(1.0 if win == 0 else 0.0, 1.0 if win == 1 else 0.0)
func bot_answer(_id: int, _f: Dictionary) -> Variant:
	var b := 0; var bs := -99.0
	for k in 16:
		if key[k] != turn or K.open[k] >= 0: continue
		var n := 0.0
		for q in 16: if theme[q] == theme[k] and K.open[q] < 0: n += 1.0 if key[q] == turn else -3.0 if key[q] == 3 else -.8
		if n > bs: bs = n; b = k
	return "%s %d" % [L.p(theme[b]), range(16).filter(func(q: int) -> bool: return theme[q] == theme[b] and key[q] == turn and K.open[q] < 0).size()]
func bot(id: int, p: Pad, dt: float) -> void:
	if step_ != "guess" or not id in crew(): p.move = Vector2.ZERO; return
	var hand := bot_push(id, p, dt)
	if not hand or 40 - left() < 2.0 or ok.has(id) and rng.randf() < .98 or rng.randf() < .8: return
	var mates := crew().filter(func(i: int) -> bool: return not Game.is_bot(Game.me.seat(i))); var g := -1; var fit := range(16).filter(func(k: int) -> bool: return K.open[k] < 0 and L.p(theme[k]) == L.p(K.clue))
	if mates: g = cur[mates[0]]                 # bots follow the humans
	elif K.done >= K.num or fit.is_empty() and K.done > 0: p.tap(1); return
	elif fit: g = fit[0]
	else: g = range(16).filter(func(k: int) -> bool: return K.open[k] < 0)[(turns * 5 + K.done) % K.open.count(-1)]
	if cur[id] == g:
		if not ok.has(id): p.tap(0)
		return
	if ok.has(id): p.tap(0); return
	var dx: int = g % 4 - cur[id] % 4; var dy: int = g / 4 - cur[id] / 4; bot_push(id, p, 0, (2 if dx > 0 else 0) if dx else 3 if dy > 0 else 1)
func view(dt: float) -> void:
	super(dt); var me_ := Game.me.own_screen()
	if me_ and Game.me.mine.get(me_, {}).has("key") and secret != Game.me.mine[me_].key: secret = Game.me.mine[me_].key; on_key("")
	var c: Array = S.get("c", []); var sig := str(c)
	if sig == get_meta("sig", "") or K.ph != "guess": return
	set_meta("sig", sig)
	for k in cards.size():
		if not is_instance_valid(cards[k]): return
		var r: HBoxContainer = cards[k].get_node("who")
		for n in r.get_children(): n.queue_free()
		for x in c: if x[1] == k and x[2] < 2: var q := UI.panel(Game.me.color(x[0]), 8, 5, 0); r.add_child(q); q.add_child(UI.text(Game.me.nm(x[0]) + (L.t(": yes!", ": ja!") if x[2] == 1 else ""), 20, UI.DARK, 900))
func page() -> void:
	set_meta("sig", ""); var v := sheet(1530, 84, 366); var tc: Color = Game.TEAMS[K.t]; var h := UI.row(20); v.add_child(h); h.alignment = BoxContainer.ALIGNMENT_CENTER; cards = []
	var bn := Game.me.nm(K.boss[K.t]); var t: String = L.t("Team %s wins!", "Team %s gewinnt!") % " + ".join(ids.filter(func(i: int) -> bool: return team[i] == K.win).map(func(i: int) -> String: return Game.me.nm(i))) if K.ph == "end" else L.t("%s is looking for a clue …", "%s sucht einen Hinweis …") % bn if K.ph == "clue" else "%s:  „%s“  %s" % [bn, L.p(K.clue), "× %d" % K.num if K.num else ""]
	for k in 2:
		if k == 1: card(h, t, Game.TEAMS[K.win] if K.ph == "end" else tc, 40 if t.length() < 40 else 30, 1080)
		card(h, L.t("%d left", "noch %d") % K.left[k], Game.TEAMS[k], 28, 150)
	var g := grid(v, 4)
	for k in 16:
		var o: int = K.open[k]; var fresh: bool = K.ph == "open" and K.last == k; var c := card(g, L.p(K.w[k]), PAPER, 34, 350); var r := UI.row(6); r.name = "who"; r.custom_minimum_size.y = 32; r.alignment = BoxContainer.ALIGNMENT_CENTER; c.add_child(r); c.add_theme_constant_override("separation", 0); cards.append(c); var pan: PanelContainer = c.get_parent()
		if secret and o < 0: pan.add_theme_stylebox_override("panel", UI.sty(PAPER.lerp([Game.TEAMS[0], Game.TEAMS[1], SHADE[0], SHADE[1]][secret[k]], .6), 16, 12, 8, [Game.TEAMS[0], Game.TEAMS[1], SHADE[0], SHADE[1]][secret[k]]))
		if o < 0: continue
		var paint := func() -> void: paint_card(c, [Game.TEAMS[0], Game.TEAMS[1], SHADE[0], SHADE[1]][o]); (c.get_node("text") as Label).add_theme_color_override("font_color", UI.CREAM if o == 3 else UI.DARK)
		if not fresh: paint.call(); pan.modulate.a = .62 if K.ph != "end" else 1.0; continue
		late(.1, func() -> void: drum(1.0)); late(1.2, func() -> void: paint.call(); UI.bounce(pan, 1.3, .5); Sfx.play("boom" if o == 3 else "right" if K.hit else "wrong"))
	if K.ph == "guess": small_(v, L.t("Stick = choose  ·  A = agree  ·  B = stop.  Everyone in the team has to point at the same word.", "Stick = wählen  ·  A = zustimmen  ·  B = aufhören.  Alle im Team müssen auf dasselbe Wort zeigen."), 24)
