extends Talk
var secs := 60.0
var words := []
var order := []
var turn := -1
var opts := []
var word := ["", ""]
var got := {}
var feed := []
var clue := 0
var sheet_: Paint
var list: VBoxContainer
var hint: Label
var mem_ := {}
func setup() -> void: words = deck("words", ids.size() * 3); order = shuffled(ids); secs = 60.0 if ids.size() < 6 else 45.0; start_talk()
func new_turn() -> void:
	turn += 1; got.clear(); feed.clear(); clue = 0; opts = words.slice(turn * 3, turn * 3 + 3)
	if Game.is_bot(Game.me.seat(order[turn])): opts[0] = pick_known()
	word = opts[0]; K.merge({"who": order[turn], "s": [], "word": "", "len": ["", ""], "f": [], "got": [], "t": turn + 1}, true); quip("draw"); ask(order[turn], {"t": "choice", "q": ["What will you draw?", "Was malst du?"], "o": opts, "botspeed": .3}); begin("pick", 12)
func pick_known() -> Array:
	var k := Doodle.LIB.keys(); var w: String = k[rng.randi() % k.size()]
	for x in data("words"): if x[0] == w: return x
	return opts[1]
func mask(t: String) -> String:            # letters appear bit by bit
	var o := ""; var n := t.length()
	for k in n: o += "   " if t[k] == " " else t[k] + " " if clue > 0 and k == 0 or clue > 1 and k == n / 2 else "_ "
	return o.strip_edges()
func next(s: String) -> void:
	match s:
		"hello", "show":
			if turn + 1 < order.size(): new_turn()
			else: over = true
		"pick":
			var d: int = K.who; K.len = [mask(word[0]), mask(word[1])]; quip("guess"); ask(d, {"t": "draw", "q": ["Draw: %s" % word[0], "Male: %s" % word[1]], "keep": true, "botspeed": .4})
			for i in ids: if i != d: ask(i, {"t": "text", "q": ["What is %s drawing?" % Game.me.nm(d), "Was malt %s da?" % Game.me.nm(d)], "max": 30, "keep": true, "botspeed": 2.0})
			begin("draw", secs, false)
		"draw":
			K.word = word; score(K.who, 25 * got.size()); cheer(got.keys() + ([K.who] if got else []), ids.filter(func(i: int) -> bool: return not got.has(i) and (i != K.who or got.is_empty()))); quip_late("none" if got.is_empty() else "one" if got.size() == 1 else "lead", got.keys()[0] if got.size() == 1 else leader()); begin("show", 5, false, .4)
func tick(dt: float) -> void:
	super(dt)
	if step_ != "draw": return
	if got.size() >= ids.size() - 1 and left() > 1: limit = time + 1
	var c := 2 if left() < secs * .22 else 1 if left() < secs * .5 else 0
	if c > clue: clue = c; K.len = [mask(word[0]), mask(word[1])]; touch()
func lit() -> Array: return got.keys() if step_ == "draw" else super()
func on_answer(id: int, v: Variant) -> void:
	if step_ == "pick": word = opts[int(v)]; return
	if step_ != "draw": return
	if id == K.who:
		if v is Array: K.s = Paint.clean(v); touch()
		return
	if got.has(id) or not v is String: return
	if same(v, word): got[id] = true; score(id, 40 + int(60 * left() / secs)); feed.append([id, ["got it!", "hat's erraten!"], 1]); K.got = got.keys(); snd("right"); Game.me.unask(id)
	elif close(v, word): feed.append([id, ["is very close!", "ist ganz nah dran!"], 2]); snd("ding", 1.4)
	else: feed.append([id, v, 0]); snd("tick")
	feed = feed.slice(-8); K.f = feed.duplicate(); touch()
func bot_answer(id: int, f: Dictionary) -> Variant:
	if f.t == "choice": return 0
	if f.t == "draw":
		var a: Array = mem_.get(word[0], [])
		if a.is_empty(): a = Doodle.strokes(word[0], rng); mem_[word[0]] = a
		return a.slice(0, clampi(int((secs - left()) / 2.2), 1, a.size()))
	var known := Doodle.LIB.has(word[0]) or not Game.is_bot(Game.me.seat(K.who))
	return word[1 if L.de else 0] if rng.randf() < (1 - left() / secs) * (.28 if known else .05) else L.p(data("words")[(id * 7 + int(time)) % 60])
func on_key(x: String) -> void:             # while drawing only the picture and the list change
	if K.ph == "draw" and sheet_ and is_instance_valid(sheet_) and get_meta("ph", "") == "draw%d" % K.t: sheet_.show_strokes(K.s); hint.text = L.p(K.len); fill_feed(); return
	set_meta("ph", "%s%d" % [K.ph, K.get("t", 0)]); super(x)
func fill_feed() -> void:
	for c in list.get_children(): list.remove_child(c); c.queue_free()
	for e in K.f:
		var c := Game.me.color(e[0]); var p := UI.panel([PAPER, GOOD, UI.GOLD][e[2]], 12, 8, 0); (p.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 0; (p.get_theme_stylebox("panel") as StyleBoxFlat).border_width_left = 12; (p.get_theme_stylebox("panel") as StyleBoxFlat).border_color = c; (p.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left = 24
		p.add_child(UI.wrap(UI.text("%s  %s" % [Game.me.nm(e[0]) + ("" if e[2] else ":"), L.p(e[1])], 25, UI.DARK, 800), 470)); list.add_child(p)
	UI.ignore(list)
func page() -> void:
	var own := Game.me.own_screen(); var small_screen: bool = own != 0 and own != K.who
	if K.ph == "pick": var v := sheet(1100); title(v, L.t("%s picks a word", "%s sucht ein Wort aus") % Game.me.nm(K.who), 56); small_(v, L.t("Drawing %d of %d", "Bild %d von %d") % [K.t, ids.size()]); return
	var v := sheet(1530, 88, 366.0 if small_screen else 215.0); var r := UI.row(26); r.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(r); sheet_ = picture(r, K.s, 500 if small_screen else 690)
	var side := UI.col(12); side.custom_minimum_size.x = 510; r.add_child(side)
	side.add_child(UI.wrap(UI.text(L.t("%s is drawing", "%s malt") % Game.me.nm(K.who), 28, UI.BROWN, 800, true), 500)); hint = UI.wrap(UI.text(L.p(K.len) if K.ph == "draw" else L.p(K.word), 50, UI.ORANGE if K.ph == "show" else UI.DARK, 1000, true), 500); side.add_child(hint); list = UI.col(8); side.add_child(list); fill_feed()
	if own == K.who and K.ph == "draw": box.visible = false        # the artist looks at the own sheet
	if K.ph == "show": UI.bounce(hint, .4); Sfx.play("ding")
