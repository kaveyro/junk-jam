extends Talk
# Everybody has hidden dice. Bids are about ALL dice on the table. Whoever loses a challenge loses a die.
var dice := {}           # seat -> eyes, only the host and the owner know them
var n := {}              # seat -> number of dice left
var turn := 0
var bid := []            # [how many, eyes, seat]
var opts := []
var r := 0
var most := 9
var out_ := {}           # seat -> round in which the last die was lost
var own := []
var doubt := false      # the lie was called
var row: HBoxContainer
func setup() -> void:
	most = 6 if ids.size() < 4 else 8
	for i in ids: n[i] = 3
	turn = ids[rng.randi() % ids.size()]; start_talk(4.2)
	for i in ids: pts[i] = 300
	K.pts = pts.duplicate()
func table() -> Array: return ids.filter(func(i: int) -> bool: return n[i] > 0)
func sum_() -> int: return n.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
func after(i: int) -> int:
	var k := ids.find(i)
	for q in ids.size():
		k = (k + 1) % ids.size()
		if n[ids[k]] > 0: return ids[k]
	return i
func show_own(i: int) -> void:
	if n[i] > 0: ask(i, {"t": "info", "q": ["Your dice: %s" % "  ".join(dice[i].map(func(x: int) -> String: return str(x))), "Deine Würfel: %s" % "  ".join(dice[i].map(func(x: int) -> String: return str(x)))], "keep": true, "dice": dice[i]})
func roll() -> void:
	r += 1; bid = []
	for i in ids:
		dice[i] = range(n[i]).map(func(_k: int) -> int: return rng.randi_range(1, 6)); dice[i].sort()
	K.merge({"left": n.duplicate(), "c": r, "sum": sum_(), "bid": [], "t": turn, "all": {}}, true); say([["Shake, peek, lie!", "Schütteln, spicken, schummeln!"], ["Nobody saw anything. Good.", "Keiner hat was gesehen. Gut."], ["The dice are warm.", "Die Würfel sind heiß."]][r % 3]); begin("roll", 2.6, false)
	for i in ids: show_own(i)
func turn_() -> void:
	K.t = turn; K.bid = bid.duplicate(); opts = []; var mine_: Array = dice[turn]; var tot := sum_(); var c: int = bid[0] if bid else 0; var f: int = bid[1] if bid else 6
	for e in range(f + 1, 7): if opts.size() < 2: opts.append([c, e])            # same number, higher eyes
	var fav := []
	for x: int in mine_: if not x in fav: fav.append(x)
	fav.sort_custom(func(x: int, y: int) -> bool: return mine_.count(x) > mine_.count(y))
	for e: int in fav + shuffled(range(1, 7)): if opts.size() < 5 and c + 1 <= tot and not [c + 1, e] in opts: opts.append([c + 1, e])
	if c + 2 <= tot and fav: opts.append([c + 2, fav[0]])
	opts.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0] or x[0] == y[0] and x[1] < y[1])
	var o := opts.map(func(x: Array) -> Array: return ["%d × %d" % x, "%d × %d" % x])
	if bid: o.append(["LIAR!", "LÜGE!"])
	var d := "  ".join(mine_.map(func(x: int) -> String: return str(x))); var last := " %d × %d" % [c, f]
	ask(turn, {"t": "choice", "q": ["Your dice: %s\n" % d + ("Bid so far:%s. Raise or call the lie?" % last if bid else "How many of which number lie on the whole table?"), "Deine Würfel: %s\n" % d + ("Gebot:%s. Erhöhen oder anzweifeln?" % last if bid else "Wie viele von welcher Zahl liegen auf dem ganzen Tisch?")], "o": o, "dice": mine_, "botspeed": .55, "quiet": true}); begin("bid", 25, false)
func on_answer(id: int, v: Variant) -> void:
	if step_ != "bid" or id != turn or not v is int: return
	if v >= 0 and v < opts.size(): bid = [opts[v][0], opts[v][1], id]; done_()
	elif v == opts.size() and bid: doubt = true; limit = time
func done_() -> void:
	var was := turn; turn = after(turn); fx("bid", [was]); K.bid = bid.duplicate(); turn_(); show_own(was)
func challenge() -> void:
	doubt = false; var have := 0; var a := {}
	for i in ids: a[i] = dice[i].duplicate(); have += dice[i].count(bid[1])
	var truth: bool = have >= bid[0]; var loser: int = turn if truth else bid[2]; var right: int = bid[2] if truth else turn
	n[loser] -= 1; score(loser, -100); score(right, 40)
	if n[loser] == 0: out_[loser] = r
	K.all = a; K["have"] = have; K["truth"] = truth; K["who"] = turn; K["lost"] = loser; K.bid = bid.duplicate(); cheer([right], [loser]); turn = loser if n[loser] > 0 else after(loser)
	say(["%s calls it a lie!" % Game.me.nm(K.who), "%s ruft: Lüge!" % Game.me.nm(K.who)]); tell(["It was TRUE! %s loses a die." % Game.me.nm(loser), "Es STIMMTE! %s verliert einen Würfel." % Game.me.nm(loser)] if truth else ["LIED! %s loses a die." % Game.me.nm(loser), "GELOGEN! %s verliert einen Würfel." % Game.me.nm(loser)])
	begin("show", 1.4 + have * .3 + 4.4, false, 1.4 + have * .3)
func next(s: String) -> void:
	match s:
		"roll": turn_(); for_all()
		"bid":                                   # asleep: smallest raise, or the lie if nothing is left
			if opts and not doubt: bid = [opts[0][0], opts[0][1], turn]; done_(); for_all()
			else: challenge()
		"show":
			if table().size() < 2 or r >= most: over = true
			else: roll()
		_: roll()
func for_all() -> void:
	for i in ids: if i != turn: show_own(i)
func lit() -> Array: return [turn] if step_ == "bid" else []
func rank() -> Array: return rank_by(func(i: int) -> int: return n.get(i, 0) * 100000 + out_.get(i, 0) * 5000 + pts[i])
func bot_answer(id: int, f: Dictionary) -> Variant:
	if f.t != "choice": return 0
	var d: Array = dice[id]; var guess := func(e: int) -> float: return d.count(e) + (sum_() - d.size()) / 6.0
	if bid and (bid[0] > guess.call(bid[1]) + rng.randf_range(.5, 1.5) or opts.is_empty()): return opts.size()
	var b := 0; var bs := -99.0
	for k in opts.size():
		var v: float = guess.call(opts[k][1]) - opts[k][0] + rng.randf() * .7
		if v > bs: bs = v; b = k
	return opts.size() if bid and bs < -1.3 else b
func on_fx(x: String, a: Array) -> void:
	if x == "bid": figs[a[0]].act("jump"); Sfx.play("step", 1.3)
	else: super(x, a)
func view(dt: float) -> void:
	super(dt); var m := Game.me.own_screen(); var d: Array = Game.me.mine.get(m, {}).get("dice", []) if m else []
	if d == own and (d.is_empty() or is_instance_valid(row)): return
	own = d
	if is_instance_valid(row): row.queue_free()
	if d and desks.has(m) and K.ph != "show": row = dice_row(at_(desks[m].at + Vector3(0, .9, 0), 200), d, 0, 46)
func dice_row(v: Control, d: Array, hot: int, size := 40.0) -> HBoxContainer:
	var h := UI.row(6); h.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(h)
	for e: int in d: var x := Die.new(); x.eyes = e; x.custom_minimum_size = Vector2(size, size); x.hot = hot > 0 and e == hot; h.add_child(x)
	return h
func shake(h: Control) -> void:
	Sfx.play("tick", .8 + randf() * .8, -6)
	for x in h.get_children(): x.eyes = randi_range(1, 6); x.queue_redraw()
func page() -> void:
	own = []; var v := sheet(1300, 84, 480 if K.ph == "show" else 400); small_(v, L.t("Round %d  ·  %d dice on the table", "Runde %d  ·  %d Würfel auf dem Tisch") % [K.c, K.sum], 28)
	if K.ph == "roll":
		title(v, L.t("Everyone rolls in secret", "Alle würfeln heimlich"), 60); var h := dice_row(v, [6, 2, 5, 3], 0, 90); h.add_theme_constant_override("separation", 26)
		for k in 9: late(k * .16, func() -> void: shake(h))
		small_(v, L.t("Say how many dice of one number lie on the WHOLE table. Bluffing is allowed!", "Sagt, wie viele Würfel mit einer Zahl auf dem GANZEN Tisch liegen. Bluffen ist erlaubt!"), 30, UI.ORANGE); return
	if K.bid:
		var h := UI.row(26); h.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(h); h.add_child(UI.text(L.t("%s says:", "%s sagt:") % Game.me.nm(K.bid[2]), 42, UI.BROWN, 900)); h.add_child(UI.text("%d ×" % K.bid[0], 110, UI.DARK, 1000)); var x := Die.new(); x.eyes = K.bid[1]; x.custom_minimum_size = Vector2(120, 120); h.add_child(x)
		if K.ph == "bid": UI.bounce(x, .6, .35)
	if K.ph == "bid":
		title(v, L.t("%s: raise it, or call the lie?", "%s: erhöhen oder anzweifeln?") % Game.me.nm(K.t) if K.bid else L.t("%s makes the first bid", "%s macht das erste Gebot") % Game.me.nm(K.t), 44, UI.ORANGE)
		for i in ids: if K.left[i] > 0: var b := at_(desks[i].at + Vector3(0, .7, 0), 150); dice_row(b, range(K.left[i]).map(func(_k: int) -> int: return 0), 0, 26)
		return
	var l := title(v, L.t("Found: ", "Gefunden: ") + "0", 54); var j := [0]; var k := 0
	for i in ids:
		var b := at_(desks[i].at + Vector3(0, 1.0, 0), 150); var h := dice_row(b, K.all[i], 0, 40 if ids.size() > 5 else 52)
		for q in K.all[i].size():
			if K.all[i][q] != K.bid[1]: continue
			var x: Die = h.get_child(q); k += 1; late(1.0 + k * .3, func() -> void: j[0] += 1; x.hot = true; x.queue_redraw(); UI.bounce(x, 1.5, .25); l.text = L.t("Found: ", "Gefunden: ") + str(j[0]); Sfx.play("ding", .8 + j[0] * .08))
	late(K.rv, func() -> void: l.text += "   –   " + (L.t("It was true!", "Es stimmte!") if K.truth else L.t("It was a lie!", "Es war gelogen!")); l.add_theme_color_override("font_color", Color("#2f8a45") if K.truth else Color("#c43a2c")); Sfx.play("right" if K.truth else "wrong"); float_up(desks[K.lost].at, "−100", Color("#ff8a7a")))

class Die extends Control:           # eyes 0 = hidden
	const PIP := [[], [4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8]]
	var eyes := 1
	var hot := false
	func _draw() -> void:
		var s := size.x; var c := UI.GOLD if hot else UI.TEAL if eyes == 0 else Color("#fffaf0"); draw_style_box(UI.sty(UI.DARK, int(s * .22), 0), Rect2(0, 0, s, s)); draw_style_box(UI.sty(c, int(s * .18), 0), Rect2(s * .05, s * .05, s * .9, s * .84))
		for k in PIP[eyes]: draw_circle(Vector2(s * (.25 + .25 * (k % 3)), s * (.23 + .24 * (k / 3))), s * .085, UI.DARK, true, -1, true)
