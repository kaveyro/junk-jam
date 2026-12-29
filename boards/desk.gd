extends CanvasLayer
# Flat part of the board: whose turn is it (everybody's), cards, private questions, what the machine sells, captions.
const ARROW := ["◀", "▲", "▶", "▼"]
const KEYC := [Color("#2f7fe0"), Color("#f7c325"), Color("#ee4b3a"), Color("#3fae55")]
var b: Node3D
var root: Control
var info: Control                  # round, machine
var mid: Control                   # big things in the middle
var ask: Control                   # cards and questions
var cap: PanelContainer
var bar: ProgressBar
var secs: Label
var now: Control                   # whose turn it is
var ticks := {}
var _ph := ""
var _key := ""
var _max := 1.0

func _ready() -> void:
	layer = 9; root = _full(self); info = _full(root); mid = _full(root); now = _full(root); ask = _full(root); cap = null
func _full(to: Node) -> Control: var c := Control.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; to.add_child(c); return c
func _clear(c: Control) -> void: for x in c.get_children(): c.remove_child(x); x.queue_free()
func put(c: Control, preset: int, off: Vector2, to: Control) -> Control: return Game.me.hud.place(c, preset, off, to)
static func ink(c: Color) -> Color: return UI.DARK if c.srgb_to_linear().get_luminance() > .1 else UI.CREAM
static func name_of(c: Dictionary) -> String: return L.p(load("res://boards/board.gd").game_name(c))
static func tint(c: Dictionary) -> Color: return Color(Filter.cat[c.g].color) if Filter.cat.has(c.g) else UI.GOLD

func caption(t: Array, c := UI.CREAM) -> void:
	if DisplayServer.get_name() == "headless": return
	if cap: cap.queue_free()
	cap = UI.panel(Color(UI.DARK, .88), 22, 20, 0); cap.add_child(UI.wrap(UI.text(L.p(t), 42, c, 900, true), 1080)); put(cap, Control.PRESET_CENTER_TOP, Vector2(0, 94), root); UI.ignore(cap); var x := cap
	await get_tree().process_frame
	if is_instance_valid(x): UI.bounce(x, .7, .25); var tw := x.create_tween(); tw.tween_interval(2.6); tw.tween_property(x, "modulate:a", 0.0, .3); tw.tween_callback(x.queue_free)

func changed() -> void:
	if not root or DisplayServer.get_name() == "headless": return
	var K: Dictionary = b.K; _clear(info)
	if K.ph != _ph:
		_ph = K.ph; _middle(); _key = "-"; if _ph == "plan" and is_instance_valid(cap): cap.queue_free(); cap = null
	elif _ph == "awards": _middle()
	var l := UI.panel(Color(UI.DARK, .85), 16, 14, 0); var v := UI.col(0); l.add_child(v); v.add_child(UI.text(L.t("Round %d of %d", "Runde %d von %d") % [mini(K.round, K.rounds), K.rounds], 30, UI.CREAM, 1000)); v.add_child(UI.text(L.p(b.map.d.name), 21, UI.GOLD, 800))
	if K.twist and b.last_rounds() and _ph != "awards": v.add_child(UI.text(L.p(b.TWISTS[K.twist].n), 24, UI.ORANGE, 900)); v.add_child(UI.text(L.p(b.TWISTS[K.twist].d), 18, UI.CREAM, 700))
	put(l, Control.PRESET_TOP_LEFT, Vector2(24, 92), info)
	if _ph in ["plan", "ask", "twist"] and K.offer:
		var m := UI.panel(Color(UI.DARK, .85), 16, 14, 0); var w := UI.col(7); m.add_child(w); w.add_child(UI.text(L.t("The machine sells", "Im Automaten") + "   %d ●" % b.price(), 22, UI.GOLD, 900))
		for c in K.offer: var t := tint(c); var p := UI.panel(t, 10, 9, 0); p.custom_minimum_size.x = 285; p.add_child(UI.text(name_of(c), 23, ink(t), 900)); w.add_child(p)
		put(m, Control.PRESET_TOP_RIGHT, Vector2(-24, 92), info)
	UI.ignore(info); _turn()

func _turn() -> void:                    # big and at the bottom: who, how many steps are left, who is next
	_clear(now); var K: Dictionary = b.K; var g := Game.me; var i: int = K.get("turn", 0)
	if _ph == "ask" and K.asked: i = K.asked[0] if not i in K.asked else i
	if i == 0 or not _ph in ["move", "ask", "show"] or g.seat(i).is_empty() or g.mine.values().any(func(f: Dictionary) -> bool: return f.get("own", false)): return
	var c := g.color(i); var p := UI.panel(c, 22, 20, 8); var r := UI.row(22); p.add_child(r)
	if _ph == "move" and K.left > 0: var n := UI.panel(UI.CREAM, 16, 6, 0); n.custom_minimum_size.x = 96; n.add_child(UI.text(str(K.left), 74, UI.DARK, 1000, true)); r.add_child(n)
	var v := UI.col(-2); v.alignment = BoxContainer.ALIGNMENT_CENTER; r.add_child(v); var own: bool = g.seat(i).peer == g.net.id() and g.seat(i).kind != "bot"
	v.add_child(UI.text((g.nm(i) + L.t(" is thinking …", " überlegt …")) if _ph == "ask" else L.t("Your turn, %s!", "Du bist dran, %s!") % g.nm(i) if own else g.nm(i) + L.t("'s turn", " ist dran"), 46, ink(c), 1000))
	v.add_child(UI.text(L.t("Next: ", "Danach: ") + g.nm(K.next) if K.next else L.t("Then: the next game", "Danach: das nächste Spiel"), 23, Color(ink(c), .8), 800))
	put(p, Control.PRESET_CENTER_BOTTOM, Vector2(0, -26), now); UI.ignore(now)

func _middle() -> void:
	_clear(mid); var K: Dictionary = b.K; var g := Game.me
	match _ph:
		"intro":
			var v := UI.col(0); var o: Array = b.order()
			if K.round == 1:
				v.add_child(UI.outline(UI.text(L.p(b.map.d.name), 120, UI.GOLD, 1000, true), 30)); v.add_child(UI.outline(UI.text(L.p(b.map.d.tag), 36, UI.CREAM, 900, true), 14))
				v.add_child(UI.gap(8)); v.add_child(UI.outline(UI.text(L.t("Reach the machine with 20 coins and buy cartridges. Most cartridges win.", "Kommt mit 20 Münzen zum Automaten und kauft Kassetten. Die meisten gewinnen."), 36, UI.CREAM, 900, true), 14))
			else:
				v.add_child(UI.outline(UI.text(L.t("Round %d", "Runde %d") % K.round, 104, UI.CREAM, 1000, true), 28)); var n: int = K.carts[o[0]].size()
				var tie: bool = b.score(o[0]) == b.score(o[1])
				var t := L.t("Dead heat at the top", "Gleichstand an der Spitze") if tie else L.t("%s leads with %s", "%s führt mit %s") % [g.nm(o[0]), (L.t("1 cartridge", "1 Kassette") if n == 1 else L.t("%d cartridges", "%d Kassetten") % n) if n else L.t("%d coins", "%d Münzen") % K.coins[o[0]]]
				v.add_child(UI.outline(UI.text(t, 50, UI.CREAM if tie else g.color(o[0]).lightened(.25), 1000, true), 18))
			put(v, Control.PRESET_CENTER, Vector2(0, -40), mid)
		"how":
			var p := UI.panel(UI.CREAM, 30, 34, 12); p.custom_minimum_size.x = 1240; var v := UI.col(12); p.add_child(v); v.add_child(UI.text(L.t("How the board works", "So geht das Brettspiel"), 54, UI.DARK, 1000, true)); var k := 1
			for t: Array in [["Everybody picks a card. It says how far you walk and where you land.", "Alle wählen eine Karte. Darauf steht, wie weit ihr lauft und wo ihr landet."], ["Then you walk, one after the other. The field you stop on does something.", "Dann lauft ihr, einer nach dem anderen. Das Feld, auf dem ihr stehen bleibt, tut etwas."], ["Walk past a vending machine with %d coins and you can buy a cartridge." % b.price(), "Wer mit %d Münzen an einem Automaten vorbeikommt, kann eine Kassette kaufen." % b.price()], ["After every round there is a game. It brings new coins.", "Nach jeder Runde kommt ein Spiel. Das bringt neue Münzen."], ["Most cartridges at the end wins!", "Wer am Ende die meisten Kassetten hat, gewinnt!"]]:
				var r := UI.row(16); v.add_child(r); var n := UI.panel(UI.ORANGE, 12, 4, 0); n.custom_minimum_size = Vector2(50, 0); n.size_flags_vertical = Control.SIZE_SHRINK_CENTER; n.add_child(UI.text(str(k), 28, UI.CREAM, 1000, true)); r.add_child(n); r.add_child(UI.wrap(UI.text(L.p(t), 28, UI.DARK, 800), 1090)); k += 1
			var h := HFlowContainer.new(); h.alignment = FlowContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("h_separation", 10); h.add_theme_constant_override("v_separation", 8); v.add_child(h); var types := {}
			for x: Dictionary in b.map.nodes: types[x.t] = 1
			for t: String in b.FIELD: if types.has(t): var c: Color = b.Scene.TILE[t]; var q := UI.panel(c, 10, 9, 0); q.add_child(UI.text(L.p(b.FIELD[t]), 22, ink(c), 900)); h.add_child(q)
			put(p, Control.PRESET_CENTER, Vector2(0, -50), mid)
		"twist":
			var v := UI.col(4); v.add_child(UI.outline(UI.text(L.t("The last three rounds!", "Die letzten drei Runden!"), 54, UI.CREAM, 1000, true), 18)); v.add_child(UI.outline(UI.text(L.p(b.TWISTS[K.twist].n), 120, UI.ORANGE, 1000, true), 30)); v.add_child(UI.outline(UI.text(L.p(b.TWISTS[K.twist].d), 50, UI.GOLD, 900, true), 18)); put(v, Control.PRESET_CENTER, Vector2(0, -60), mid)
		"throw":
			var v := UI.col(12); v.add_child(UI.outline(UI.text(L.t("Into the console!", "Ab in die Konsole!"), 60, UI.CREAM, 1000, true), 20)); var r := UI.row(22); r.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(r)
			for k in K["in"].size():
				var x: Array = K["in"][k]; var c := {"g": x[1]}; var t := tint(c) if k == 0 else UI.DARK; var p := UI.panel(t, 22, 26, 9); var w := UI.col(4); p.add_child(w); w.add_child(UI.text(g.nm(x[0]), 28, ink(t), 900, true)); w.add_child(UI.text(name_of(c) if k == 0 else L.p(Game.CROSS[x[2]].name), 62, ink(t) if k == 0 else UI.GOLD, 1000, true))
				if k: r.add_child(UI.outline(UI.text("×", 90, UI.CREAM, 1000), 20))
				r.add_child(p)
			put(v, Control.PRESET_CENTER, Vector2(0, -60), mid)
		"awards":
			var v := UI.col(4)
			if not K.award: v.add_child(UI.outline(UI.text(L.t("One more thing …", "Da war noch was …"), 90, UI.CREAM, 1000, true), 26)); v.add_child(UI.outline(UI.text(L.t("Special prizes: one cartridge each", "Sonderpreise: je eine Kassette"), 44, UI.GOLD, 900, true), 16))
			else:
				var a: Array = b.AWARDS[K.award.k]; v.add_child(UI.outline(UI.text(L.p(a[0]), 96, UI.GOLD, 1000, true), 28)); v.add_child(UI.outline(UI.text(L.p(a[1]), 42, UI.CREAM, 900, true), 16))
				if K.award.id: v.add_child(UI.outline(UI.text("%s  (%d)" % [g.nm(K.award.id), K.award.n], 80, g.color(K.award.id).lightened(.2), 1000, true), 26))
			put(v, Control.PRESET_CENTER_TOP, Vector2(0, 130), mid)
	UI.ignore(mid)
	if mid.get_child_count(): var c: Control = mid.get_child(0); await get_tree().process_frame; if is_instance_valid(c): UI.bounce(c, .7, .3)

# ---------------------------------------------------------------- cards and questions of the people at this screen
func _asks() -> void:
	_clear(ask); ticks.clear(); bar = null; secs = null; b.scene.aim([]); _turn(); var g := Game.me; var K: Dictionary = b.K
	if not _ph in ["plan", "ask", "how"]: return
	var mine: Array = g.mine.keys().filter(func(i: int) -> bool: return g.mine[i].get("own", false) and g.seat(i).kind != "phone"); var solo := g.own_screen(); var v := UI.col(12); v.alignment = BoxContainer.ALIGNMENT_END
	var small := HFlowContainer.new(); small.alignment = FlowContainer.ALIGNMENT_CENTER; small.custom_minimum_size.x = 1500; small.add_theme_constant_override("h_separation", 12); small.add_theme_constant_override("v_separation", 10); v.add_child(small)
	var cards: Array = mine.filter(func(i: int) -> bool: return g.mine[i].kind == "card")
	for i in mine: if not i in cards: small.add_child(_question(i, g.mine[i], i == solo))
	if _ph == "plan" and not (solo in mine and not solo in cards):
		var r := UI.row(18); r.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(r)
		for k in 3: r.add_child(_card(k, K.cards[k], K.pot[k], solo if solo in cards else 0, cards))
		var bag: Array = cards.filter(func(i: int) -> bool: return g.mine[i].o.size() > 3)
		if bag: r.add_child(_bag(bag, solo if solo in bag else 0))
	if _ph == "ask" and not mine: return
	if solo in mine and g.mine[solo].has("to"): b.scene.aim(g.mine[solo].to)
	var s := UI.row(8); s.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(s)
	for i in b.ids if _ph != "ask" else K.asked: var p := UI.panel(g.color(i), 10, 7, 0); var h := UI.row(6); p.add_child(h); h.add_child(UI.text(g.nm(i), 19, ink(g.color(i)), 900)); var t := UI.text("", 19, ink(g.color(i)), 1000); h.add_child(t); s.add_child(p); ticks[i] = [p, t]
	bar = ProgressBar.new(); bar.show_percentage = false; bar.custom_minimum_size = Vector2(620, 12); bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; bar.add_theme_stylebox_override("background", UI.sty(Color(UI.DARK, .6), 6, 0)); bar.add_theme_stylebox_override("fill", UI.sty(UI.GOLD, 6, 0)); bar.max_value = 1; bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER; var br := UI.row(12); br.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(br); br.add_child(bar); secs = UI.outline(UI.text("", 30, UI.CREAM, 1000), 10); secs.custom_minimum_size.x = 60; br.add_child(secs)
	var kinds := {}; for i: int in mine: for k: String in g.kinds(g.seat(i)): kinds[k] = 1
	if kinds: v.add_child(UI.outline(UI.text("◀ ▲ ▶ ▼   " + "   ·   ".join(["kbm", "kb2", "pad"].filter(func(k: String) -> bool: return kinds.has(k)).map(func(k: String) -> String: return {"kbm": L.t("Keyboard: A W D S", "Tastatur: A W D S") + (L.t(" or click", " oder Klick") if solo else ""), "kb2": L.t("Arrow keys", "Pfeiltasten"), "pad": L.t("Controller: stick or D-pad", "Controller: Stick oder Steuerkreuz")}[k])), 21, UI.CREAM, 800, true), 8))
	put(v, Control.PRESET_CENTER_BOTTOM, Vector2(0, -14), ask); if not solo: UI.ignore(v)

func _click(p: Control, who: int, k: int) -> void:       # with the mouse, on an own screen
	for c in p.get_children(): UI.ignore(c)
	p.mouse_filter = Control.MOUSE_FILTER_STOP; p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.gui_input.connect(func(e: InputEvent) -> void: if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: Sfx.play("pop"); Game.me.answer(who, k))

func _card(k: int, n: int, pot: int, who: int, all: Array) -> Control:
	var p := UI.panel(UI.CREAM, 18, 14, 9); p.custom_minimum_size = Vector2(250, 0); var v := UI.col(-6); p.add_child(v); var h := UI.row(12); h.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(h); h.add_child(UI.text(ARROW[k], 38, KEYC[k].darkened(.1), 900)); h.add_child(UI.text(str(n), 72, UI.DARK, 1000)); h.add_child(UI.text(L.t("step", "Schritt") if n == 1 else L.t("steps", "Schritte"), 21, UI.BROWN, 800))
	v.add_child(UI.gap(4)); var w := UI.col(4); v.add_child(w)
	for i: int in all:                      # where would I land?
		var l: Array = Game.me.mine[i].land[k]; var to: int = Game.me.mine[i].to[k]; var shop: bool = l[0] == "Machine!"; var c: Color = UI.GOLD if shop else UI.BROWN if to < 0 else b.Scene.TILE[b.map.type(to)]
		if not who: c = Game.me.color(i)
		var t := UI.panel(c, 9, 5, 0); t.add_child(UI.text(("" if who else Game.me.nm(i).left(8) + ": ") + L.p(l), 24 if who else 17, ink(c), 900, true)); w.add_child(t)
	v.add_child(UI.gap(10))
	if pot: var q := UI.panel(UI.GOLD, 9, 4, 0); q.add_child(UI.text(L.t("+%d ● shared", "+%d ● geteilt") % pot, 20, UI.DARK, 900, true)); v.add_child(q)
	if who: _click(p, who, k)
	return p
func _bag(who: Array, solo: int) -> Control:
	var p := UI.panel(Color("#8c4a2b"), 18, 14, 9); p.custom_minimum_size = Vector2(176, 0); var v := UI.col(4); p.add_child(v); v.add_child(UI.text(ARROW[3], 28, UI.GOLD, 900, true)); v.add_child(UI.text(L.t("Bag", "Tasche"), 38, UI.CREAM, 1000, true)); v.add_child(UI.gap(4))
	for i in who.slice(0, 8): if solo == i or who.size() < 5: for x in b.K.items[i]: v.add_child(UI.text(L.p(b.ITEMS[x].n), 18, UI.CREAM if solo == i else Game.me.color(i).lightened(.3), 800, true))
	if solo: _click(p, solo, 3)
	return p
func _question(i: int, f: Dictionary, solo: bool) -> Control:
	var c := Game.me.color(i); var p := UI.panel(UI.CREAM, 16, 14, 7); (p.get_theme_stylebox("panel") as StyleBoxFlat).border_color = c; (p.get_theme_stylebox("panel") as StyleBoxFlat).border_width_top = 7; var v := UI.col(7); p.add_child(v); var n := UI.row(8); v.add_child(n); var tag := UI.panel(c, 8, 5, 0); tag.add_child(UI.text(" %s " % Game.me.nm(i), 20, ink(c), 900)); n.add_child(tag); n.add_child(UI.text(L.p(f.q), 28 if solo else 23, UI.DARK, 900))
	for k in f.o.size(): var o := UI.panel(KEYC[k], 10, 11 if solo else 7, 0); o.add_child(UI.text(ARROW[k] + "  " + L.p(f.o[k]), 27 if solo else 21, UI.DARK if k == 1 else UI.CREAM, 900)); v.add_child(o); if solo: _click(o, i, k)
	return p

func view(_dt: float) -> void:
	if DisplayServer.get_name() == "headless": return
	var g := Game.me; var key := _ph + str(g.mine.keys().map(func(i: int) -> int: return g.mine[i].uid))
	if key != _key: _key = key; _asks()
	if bar: var t: float = b.S.t; if t > _max or t <= 0: _max = maxf(t, .1)
	if secs: secs.text = str(ceili(b.S.t)) if b.S.t > 0 else ""; secs.add_theme_color_override("font_color", UI.ORANGE if b.S.t < 8 else UI.CREAM)
	if bar: bar.value = b.S.t / _max; for i in ticks: var on: bool = i in b.S.d; ticks[i][1].text = "✓" if on else "…"; ticks[i][0].modulate.a = 1.0 if on else .6
