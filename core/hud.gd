class_name Hud extends CanvasLayer
# Everything flat: lobby, menus, intro cards, score line, questions, results.
var g: Game
var root: Control
var screen: Control                 # content of the current phase
var dialog: Control                 # menu on top
var over: Control                   # questions
var pops: VBoxContainer
var fade: ColorRect
var stage: Stage
var clock: Label
var chips := {}
var seatbar: HBoxContainer
var dots := {}
var tab := "mix"
var paint: Paint
var _dlg := ""
var _last := -1
var _form_key := ""
var _wait_l: Label

static func font(w: int) -> FontVariation: return UI.font(w)

func _ready() -> void:
	g = Game.me; layer = 10
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root)
	screen = _full(); over = _full(); dialog = _full()
	pops = UI.col(6); pops.set_anchors_preset(Control.PRESET_CENTER); pops.grow_horizontal = Control.GROW_DIRECTION_BOTH; pops.grow_vertical = Control.GROW_DIRECTION_BOTH; pops.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(pops)
	fade = ColorRect.new(); fade.color = Color(UI.DARK, 0); fade.set_anchors_preset(Control.PRESET_FULL_RECT); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(fade)

func _full() -> Control: var c := Control.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(c); return c
func _clear(c: Control) -> void: for x in c.get_children(): c.remove_child(x); x.queue_free()
func typing() -> bool: var f := get_viewport().gui_get_focus_owner(); return f is LineEdit or f is TextEdit
func menu_open() -> bool: return _dlg != "" and g.flow.phase != "lobby"
func mouse_over_ui() -> bool: return get_viewport().gui_get_hovered_control() != null
func pop(t: Variant, c := UI.CREAM) -> void:
	if DisplayServer.get_name() == "headless": return
	var l := UI.outline(UI.text(L.p(t), 84, c, 1000, true), 26); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; 
	for o in pops.get_children(): if o.text == l.text and o.modulate.a > .9: l.free(); return
	pops.add_child(l)
	while pops.get_child_count() > 1: var o := pops.get_child(0); pops.remove_child(o); o.queue_free()
	await get_tree().process_frame
	if not is_instance_valid(l): return
	UI.bounce(l, .3); var tw := l.create_tween(); tw.tween_interval(1.1); tw.tween_property(l, "modulate:a", 0.0, .25); tw.tween_callback(l.queue_free)

func place(c: Control, preset: int, off := Vector2.ZERO, to: Control = null) -> Control:
	(to if to else screen).add_child(c); c.set_anchors_preset(preset)
	c.grow_horizontal = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BEGIN, Control.GROW_DIRECTION_BOTH][1 if preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_RIGHT] else 2 if preset in [Control.PRESET_CENTER, Control.PRESET_CENTER_TOP, Control.PRESET_CENTER_BOTTOM] else 0]
	c.grow_vertical = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BEGIN, Control.GROW_DIRECTION_BOTH][1 if preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM] else 2 if preset in [Control.PRESET_CENTER, Control.PRESET_CENTER_LEFT, Control.PRESET_CENTER_RIGHT] else 0]
	c.offset_left = off.x; c.offset_right = off.x; c.offset_top = off.y; c.offset_bottom = off.y
	return c

# ---------------------------------------------------------------- phases
func phase_changed() -> void:
	var ph: String = g.flow.phase
	_clear(screen); chips.clear(); dots.clear(); clock = null; seatbar = null; _last = -1; _wait_l = null
	if ph != "lobby" or _dlg == "": close()
	if ph in ["result", "intro"]: _clear(pops)
	forms_changed()
	if ph in ["lobby", "final"]:
		if stage: stage.queue_free()
		stage = Stage.new(); g.add_child(stage)
	elif stage: stage.queue_free(); stage = null
	if g.mod: for c in g.mod.find_children("*", "CanvasLayer", true, false): c.visible = ph in ["play", "board"]      # the game's own cards wait until it runs
	match ph:
		"lobby":
			_lobby(); _room_card()
			if g.has_meta("editor"): g.remove_meta("editor"); _editor()          # back from testing a map
		"intro": _intro()
		"play": _play()
		"board": _play(true)
		"result": _result()
		"final": _final()
	fade.color.a = 1.0 if ph in ["intro", "board", "lobby", "final"] else 0.0
	fade.create_tween().tween_property(fade, "color:a", 0.0, .35)

func seats_changed() -> void:
	if g.flow.phase == "lobby":
		if stage: stage.refresh()
		if seatbar: _fill_seats()
		if _dlg == "setup": _setup(tab)

func _lobby() -> void:
	var left := UI.col(14); left.custom_minimum_size.x = 430; place(left, Control.PRESET_TOP_LEFT, Vector2(70, 60))
	var logo := UI.col(-62)
	logo.add_child(UI.outline(UI.text("JUNK", 138, UI.CREAM, 1000), 30)); logo.add_child(UI.outline(UI.text("JAM!", 138, UI.GOLD, 1000), 26)); left.add_child(logo); left.add_child(UI.gap(6))
	if g.is_host():
		var first := UI.button(L.t("Board game", "Brettspiel"), func() -> void: _setup("board"), UI.ORANGE, 34); left.add_child(first)
		left.add_child(UI.button("Mixtape", func() -> void: _setup("mix"), UI.GOLD, 34))
		left.add_child(UI.button(L.t("Single game", "Einzelspiel"), func() -> void: _setup("single"), UI.GOLD, 30))
		if _dlg == "": UI.focus(first)
	else: left.add_child(UI.outline(UI.text(L.t("The host starts the game.", "Der Host startet das Spiel."), 30, UI.CREAM), 10))
	left.add_child(UI.button(L.t("Phones as controllers", "Handys als Controller"), _phones, UI.TEAL))
	left.add_child(UI.button(L.t("Play online", "Online spielen"), _online, UI.TEAL))
	if g.is_host(): left.add_child(UI.button(L.t("Map editor", "Karteneditor"), _editor, UI.BROWN))
	var r := UI.row(10); r.add_child(UI.grow(UI.button(L.t("Settings", "Einstellungen"), _settings, UI.BROWN, 22))); r.add_child(UI.button("DE" if not L.de else "EN", _lang, UI.BROWN, 22)); left.add_child(r)
	if not OS.has_feature("web"): r.add_child(UI.button(L.t("Quit", "Ende"), func() -> void: g.get_tree().quit(), UI.BROWN, 22))
	seatbar = UI.row(12); place(seatbar, Control.PRESET_BOTTOM_RIGHT, Vector2(-40, -34)); _fill_seats()

func _fill_seats() -> void:
	_clear(seatbar)
	for s in g.seats:
		var c: Color = Game.COLORS[s.col]; var p := UI.panel(c, 16, 12, 6); p.custom_minimum_size.x = 168; var v := UI.col(2); p.add_child(v)
		var fg := UI.DARK if c.get_luminance() > .2 else UI.CREAM
		v.add_child(UI.text(s.name, 25, fg, 900, true)); v.add_child(UI.text({"kbm": L.t("Keyboard + mouse", "Tastatur + Maus"), "kb2": L.t("Arrow keys", "Pfeiltasten"), "pad": "Controller", "phone": L.t("Phone", "Handy"), "bot": "Bot"}[s.kind] + ("\n+ Controller" if g.both(s) else "") + ("" if s.peer == g.net.id() or s.kind == "bot" else "  ·  online"), 17, Color(fg, .75), 700, true))
		if s.peer == g.net.id() or g.is_host():
			var r := UI.row(6); r.alignment = BoxContainer.ALIGNMENT_CENTER
			for x in [["●", g.cycle_color], ["✕", g.drop_seat]]:
				var b := UI.button(x[0], (x[1] as Callable).bind(s.id), UI.CREAM, 18); b.focus_mode = Control.FOCUS_NONE
				for st in ["normal", "hover", "pressed"]: (b.get_theme_stylebox(st) as StyleBoxFlat).set_content_margin_all(5); (b.get_theme_stylebox(st) as StyleBoxFlat).content_margin_left = 14; (b.get_theme_stylebox(st) as StyleBoxFlat).content_margin_right = 14
				r.add_child(b)
			v.add_child(UI.gap(3)); v.add_child(_dress_button(s.id)); v.add_child(r)
			if g.both(s): var o := UI.button(L.t("Unlink controller", "Controller lösen"), g.set_mate.bind(-1), Color("#e2cfa6"), 15); o.focus_mode = Control.FOCUS_NONE; v.add_child(o)
		seatbar.add_child(p)
	if g.seats.size() < Game.MAX:
		var p := UI.panel(Color(UI.DARK, .72), 16, 12, 0); var v := UI.col(4); p.add_child(v)
		v.add_child(UI.text(L.t("Join: ", "Mitmachen: ") + L.t("gamepad A / ✕, Space or full stop", "Controller A / ✕, Leertaste, Punkt"), 20, UI.CREAM, 800, true))
		if g.is_host(): var b := UI.button(L.t("+ Bot", "+ Bot"), g.add_bot, UI.GOLD, 20); v.add_child(b)
		if OS.has_feature("web") and not g.mate_on() and not g.seats.any(func(s: Dictionary) -> bool: return s.kind == "pad"):      # see web/page/ps5.js
			var b := UI.button(L.t("PS5 controller not reacting?", "PS5-Controller reagiert nicht?"), func() -> void: JavaScriptBridge.eval("window.PS5&&window.PS5()", true), Color("#e2cfa6"), 16); b.focus_mode = Control.FOCUS_NONE; v.add_child(b)
		seatbar.add_child(p)

func _dress_button(id: int) -> Button:
	var b := UI.button(L.t("Dress up", "Anpassen"), func() -> void: Builder.open(self, id), UI.GOLD, 19); b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed"]: (b.get_theme_stylebox(st) as StyleBoxFlat).set_content_margin_all(5)
	return b

func _lang() -> void:
	L.de = not L.de; Cfg.save()
	if OS.has_feature("web"): JavaScriptBridge.eval("try{localStorage.jjlang='%s'}catch(e){}" % ("de" if L.de else "en"), true)
	phase_changed(); if _dlg == "settings": _settings()

# ---------------------------------------------------------------- dialogs
func _open(n: String, title: String, w := 900.0) -> VBoxContainer:
	_clear(dialog); _dlg = n; dialog.mouse_filter = Control.MOUSE_FILTER_STOP; screen.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var bg := ColorRect.new(); bg.color = Color(UI.DARK, .6); bg.set_anchors_preset(Control.PRESET_FULL_RECT); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; dialog.add_child(bg)
	var p := UI.panel(UI.CREAM, 26, 34, 10); p.custom_minimum_size.x = w; place(p, Control.PRESET_CENTER, Vector2.ZERO, dialog)
	var v := UI.col(16); p.add_child(v)
	var h := UI.row(); h.add_child(UI.grow(UI.text(title, 46, UI.DARK, 1000)))
	var x := UI.button("✕", close, UI.ORANGE, 24); h.add_child(x); v.add_child(h)
	UI.focus(x)
	return v

func close() -> void:
	if not is_inside_tree(): return
	_clear(dialog); dialog.mouse_filter = Control.MOUSE_FILTER_IGNORE; _dlg = ""; screen.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if g.flow.phase == "lobby" and screen.get_child_count():
		for b in screen.get_child(0).get_children(): if b is Button: b.grab_focus(); break

var asked := -1
func who(dev: int) -> void:              # a gamepad beside the keyboard: the same person or somebody else?
	asked = dev
	var v := _open("who", L.t("Whose controller is this?", "Wem gehört der Controller?"), 860)
	var me_ := UI.button(L.t("It's me", "Das bin ich"), func() -> void: close(); Sfx.play("join"); g.set_mate(dev), UI.ORANGE, 36); v.add_child(me_)
	v.add_child(UI.wrap(UI.text(L.t("One character for both. Switch between controller and mouse + keyboard whenever you like.", "Eine Figur für beides. Du wechselst jederzeit zwischen Controller und Maus mit Tastatur."), 24, UI.BROWN, 700), 780))
	v.add_child(UI.gap(6)); v.add_child(UI.button(L.t("Another player", "Noch jemand"), func() -> void: close(); Sfx.play("join"); g.add_seat("pad", "pad:%d" % dev, L.t("Player", "Spieler") + " %d" % (g.seats.size() + 1)), UI.TEAL, 30))
	v.add_child(UI.wrap(UI.text(L.t("Two players share this screen. Shooters and games with typing are left out then.", "Ihr spielt zu zweit an diesem Bildschirm. Shooter und Spiele zum Tippen fallen dann weg."), 24, UI.BROWN, 700), 780)); UI.focus(me_)

var _rows := {}                         # intro: the line with the buttons of each device
func device_changed() -> void:           # the device in the hand is bright, the other one pale
	for k: String in _rows: if is_instance_valid(_rows[k]): _rows[k].modulate.a = 1.0 if _rows.size() < 2 or g.using == k or not k in ["kbm", "pad"] or not g.my_seats().any(g.both) else .45

func _setup(mode: String) -> void:
	tab = mode
	var v := _open("setup", {"board": L.t("Board game", "Brettspiel"), "mix": "Mixtape", "single": L.t("Single game", "Einzelspiel")}[mode], 1720)
	v.add_child(UI.text({"board": L.t("Walk the board, win games, buy cartridges. Most cartridges win.", "Über das Brett laufen, Spiele gewinnen, Kassetten kaufen. Wer die meisten hat, gewinnt."), "mix": L.t("One game after another. Most coins win. Click a game to leave it out.", "Ein Spiel nach dem anderen. Wer die meisten Münzen hat, gewinnt. Klick ein Spiel an, um es wegzulassen."), "single": L.t("Pick a game and go.", "Spiel aussuchen und los.")}[mode], 23, UI.BROWN, 700))
	var sh := Shelf.make(self, mode); v.add_child(sh); var r := UI.row(12); v.add_child(r)
	if mode != "single":
		var rounds: Array = {"board": [6, 10, 15], "mix": [5, 8, 12, 20]}[mode]
		if not g.opt.rounds in rounds: g.opt.rounds = rounds[1]
		r.add_child(UI.text(L.t("Rounds", "Runden"), 24)); var all := []
		for k: int in rounds:
			var b := UI.button(str(k), func() -> void: g.opt.rounds = k; for o in all: Shelf.tint(o, UI.ORANGE if o.text == str(k) else Color("#d8c6a0")), UI.ORANGE if g.opt.rounds == k else Color("#d8c6a0"), 23); Shelf.slim(b, 11); all.append(b); r.add_child(b)
		r.add_child(UI.gap(1, 10))
	var cr := UI.button("", func() -> void: pass, UI.TEAL, 23); Shelf.slim(cr, 11); r.add_child(cr)
	var show_cr := func() -> void: cr.text = L.t("Crossings: ", "Kreuzungen: ") + (L.t("on", "an") if g.opt.cross else L.t("off", "aus")); Shelf.tint(cr, Color("#45a7a0") if g.opt.cross else Color("#d8c6a0"))
	cr.tooltip_text = L.t("Now and then a game is crossed with moon gravity, black ice, a power cut …", "Ab und zu wird ein Spiel gekreuzt: mit Mondschwerkraft, Glatteis, Stromausfall …"); cr.pressed.connect(func() -> void: g.opt.cross = not g.opt.cross; show_cr.call()); show_cr.call()
	if mode != "single": for x in [[L.t("All on", "Alle an"), true], [L.t("All off", "Alle aus"), false]]: var b := UI.button(x[0], sh.all.bind(x[1]), Color("#d8c6a0"), 20); Shelf.slim(b, 11); r.add_child(b)
	if mode == "board":                  # which board
		var bs: Array = [""] + load("res://boards/map.gd").all(); var bi := maxi(0, bs.find(g.opt.get("board", ""))); var bn: String = L.t("random", "zufällig") if bi == 0 else L.p(load("res://boards/map.gd").read(bs[bi]).d.name)
		r.add_child(UI.button(L.t("Board: ", "Brett: ") + bn, func() -> void: g.opt["board"] = bs[(bi + 1) % bs.size()]; _setup(mode), UI.TEAL, 20))
	sh.count = UI.text("", 22, UI.BROWN, 750, true); r.add_child(UI.grow(sh.count))
	if mode != "single": sh.go = UI.button(L.t("Start", "Los geht's"), func() -> void: g.start(mode), UI.ORANGE, 34); r.add_child(sh.go); UI.focus(sh.go)
	elif sh.grid.get_child_count(): UI.focus(sh.grid.get_child(0))
	sh._count()

static func genre(k: String) -> String: return L.p({"shooter": ["Shooter", "Shooter"], "sport": ["Sports", "Sport"], "race": ["Racing", "Rennen"], "arena": ["Arena", "Arena"], "fight": ["Fighting", "Kampf"], "brain": ["Quiz", "Quiz"], "draw": ["Drawing", "Malen"], "bluff": ["Bluffing", "Bluffen"], "quick": ["Reflexes", "Reaktion"]}.get(k, [k, k]))

func qr(url: String, size: float) -> TextureRect:
	var t := TextureRect.new(); t.texture = QR.texture(url); t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; t.custom_minimum_size = Vector2(size, size); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return t

func _phones() -> void:
	var v := _open("phones", L.t("Phones as controllers", "Handys als Controller"), 860); var n := g.net
	if not n.on: n.host()
	if not n.ready_: v.add_child(UI.text(L.t("Opening a room…", "Raum wird geöffnet …"), 28, UI.BROWN)); return
	v.add_child(UI.wrap(UI.text(L.t("Scan with the camera, no app needed. The phone becomes a gamepad, also from outside your Wi-Fi.", "Mit der Kamera scannen, keine App nötig. Das Handy wird zum Controller, auch von außerhalb deines WLANs."), 24, UI.BROWN, 700), 780))
	v.add_child(qr(g.phones.url(), 380))
	v.add_child(UI.text(Net.short_home() + "/p", 30, UI.DARK, 800, true)); v.add_child(UI.text(n.code, 90, UI.ORANGE, 1000, true))

func connection_changed() -> void:
	if _dlg == "online": _online()
	elif _dlg == "phones": _phones()
	if g.flow.phase == "lobby": _room_card()

var _card: Control
func _room_card() -> void:                # the room is always open: code and QR on the lobby screen
	if is_instance_valid(_card): _card.queue_free()
	_card = null; var n := g.net
	if not n.on or not n.ready_ or n.code.is_empty(): return
	_card = UI.panel(UI.CREAM, 20, 18, 8); place(_card, Control.PRESET_TOP_RIGHT, Vector2(-44, 44)); var r := UI.row(18); _card.add_child(r)
	r.add_child(qr(g.phones.url(), 150)); var v := UI.col(-4); v.alignment = BoxContainer.ALIGNMENT_CENTER; r.add_child(v)
	v.add_child(UI.text(L.t("Join this room", "Hier mitspielen"), 21, UI.BROWN, 800)); v.add_child(UI.text(n.code, 74, UI.ORANGE, 1000)); v.add_child(UI.text(Net.short_home(), 18, UI.BROWN, 800)); v.add_child(UI.text(L.t("QR = phone as gamepad", "QR = Handy als Controller"), 17, Color(UI.BROWN, .8), 700))
	UI.ignore(_card)

func _online() -> void:
	var v := _open("online", L.t("Play online", "Online spielen"), 900); var n := g.net
	if n.client:
		v.add_child(UI.text(L.t("You are in room %s.", "Du bist im Raum %s.") % n.code, 28)); v.add_child(UI.button(L.t("Leave", "Verlassen"), func() -> void: n.leave(); g._net_lost(["You left the room.", "Du hast den Raum verlassen."]), UI.BROWN)); return
	if not n.on: n.host()
	v.add_child(UI.wrap(UI.text(L.t("Everyone opens the page and types the code. Or send them the link.", "Alle öffnen die Seite und geben den Code ein. Oder schick ihnen den Link."), 24, UI.BROWN, 700), 820))
	if n.ready_:
		var r := UI.row(24); r.add_child(UI.text(n.code, 110, UI.ORANGE, 1000)); var c := UI.col(6); c.alignment = BoxContainer.ALIGNMENT_CENTER; r.add_child(UI.grow(c)); c.add_child(UI.text(Net.short_home(), 26, UI.DARK, 800))
		c.add_child(UI.button(L.t("Copy link", "Link kopieren"), func() -> void: DisplayServer.clipboard_set(Net.home() + "/#" + n.code); pop(["Copied!", "Kopiert!"]), UI.GOLD, 24)); v.add_child(r)
		v.add_child(UI.wrap(UI.text(L.t("Keep this window visible while you host: browsers put hidden tabs to sleep.", "Lass dieses Fenster sichtbar, solange du Host bist: Browser legen verdeckte Tabs schlafen."), 20, UI.BROWN, 700), 820))
	else: v.add_child(UI.text(L.t("Opening a room… (needs internet)", "Raum wird geöffnet … (braucht Internet)"), 26, UI.BROWN))
	v.add_child(UI.text(L.t("Join a friend", "Bei Freunden mitspielen"), 32, UI.DARK, 900)); var r2 := UI.row(); var e := UI.edit("", L.t("Room code", "Raumcode"), 60); r2.add_child(UI.grow(e)); v.add_child(r2)
	var go := func(t: String) -> void:
		var c := Net.ok_code(t)
		if c.is_empty() or c == n.code: pop(["That is not a valid code.", "Der Code stimmt nicht."]); return
		join_room(c)
	e.text_submitted.connect(go); r2.add_child(UI.button(L.t("Join", "Beitreten"), func() -> void: go.call(e.text), UI.ORANGE)); UI.focus(e)

func join_room(c: String) -> void: g.seats.clear(); g.mine.clear(); g.net.join(c); close(); seats_changed(); pop(["Connecting…", "Verbinde …"])

func _settings() -> void:
	var v := _open("settings", L.t("Settings", "Einstellungen"), 860)
	var line := func(t: String, c: Control) -> void: var r := UI.row(); r.add_child(UI.grow(UI.text(t, 27))); c.custom_minimum_size.x = 380; r.add_child(c); v.add_child(r)
	var e := UI.edit(Cfg.d.name, L.t("Your name", "Dein Name"), 12); e.text_changed.connect(func(t: String) -> void: Cfg.d.name = t.strip_edges(); Cfg.save()); line.call("Name", e)
	e.focus_exited.connect(func() -> void: for s in g.my_seats(): if s.kind == "kbm" and Cfg.d.name and s.name != Cfg.d.name: g.rename(s.id, Cfg.d.name))
	line.call(L.t("Language", "Sprache"), UI.button("Deutsch" if L.de else "English", _lang, UI.TEAL))
	for x in [["vol", L.t("Volume", "Lautstärke"), 0.0, 1.0], ["music", L.t("Music", "Musik"), 0.0, 1.0], ["sens", L.t("Mouse speed in shooters", "Mausempfindlichkeit im Shooter"), .2, 3.0]]:
		var s := HSlider.new(); s.min_value = x[2]; s.max_value = x[3]; s.step = .05; s.value = Cfg.d[x[0]]; s.custom_minimum_size.y = 40; s.value_changed.connect(func(k: float) -> void: Cfg.d[x[0]] = k; Sfx.volume(); Cfg.save()); line.call(x[1], s)
	line.call(L.t("Fullscreen", "Vollbild"), UI.button(L.t("on", "an") if Cfg.d.full else L.t("off", "aus"), func() -> void: Cfg.d.full = not Cfg.d.full; get_window().mode = Window.MODE_FULLSCREEN if Cfg.d.full else Window.MODE_WINDOWED; Cfg.save(); _settings(), UI.TEAL))
	line.call(L.t("Graphics", "Grafik"), UI.button([L.t("low", "niedrig"), L.t("medium", "mittel"), L.t("high", "hoch")][Cfg.d.quality], func() -> void: Cfg.d.quality = (Cfg.d.quality + 1) % 3; Cfg.save(); Cfg.gfx(); _settings(), UI.TEAL))

func _editor() -> void: _clear(screen); close(); var e: Control = load("res://editor/editor.gd").new(); screen.add_child(e)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") or e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START:
		if _dlg: close()
		elif g.flow.phase != "lobby": _pause()
		elif g.is_host() and e is InputEventJoypadButton: _setup(tab if tab else "board")
		get_viewport().set_input_as_handled()
	elif _dlg and e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_B: close(); get_viewport().set_input_as_handled()
	elif _dlg and e is InputEventJoypadButton and e.button_index == JOY_BUTTON_A:      # only in windows: elsewhere A jumps and answers
		var a := InputEventAction.new(); a.action = "ui_accept"; a.pressed = e.pressed; Input.parse_input_event(a); get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and e.keycode == KEY_F11: Cfg.d.full = not Cfg.d.full; get_window().mode = Window.MODE_FULLSCREEN if Cfg.d.full else Window.MODE_WINDOWED; Cfg.save()

func _pause() -> void:
	if not Game.testing: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var v := _open("pause", "Pause", 560)
	v.add_child(UI.text(L.t("The game keeps running.", "Das Spiel läuft weiter."), 22, UI.BROWN, 700))
	v.add_child(UI.button(L.t("Continue", "Weiter"), close, UI.ORANGE, 32))
	if g.is_host() and g.flow.phase in ["intro", "play"]: v.add_child(UI.button(L.t("Skip this game", "Spiel überspringen"), func() -> void: close(); g.skip()))
	if g.is_host(): v.add_child(UI.button(L.t("Back to the lobby", "Zurück zur Lobby"), func() -> void: close(); g.to_lobby()))
	else: v.add_child(UI.button(L.t("Leave", "Verlassen"), func() -> void: g.net.leave(); g._net_lost(["You left the room.", "Du hast den Raum verlassen."])))
	v.add_child(UI.button(L.t("Settings", "Einstellungen"), _settings, UI.TEAL))
	if not OS.has_feature("web"): v.add_child(UI.button(L.t("Quit game", "Spiel beenden"), func() -> void: g.get_tree().quit(), UI.BROWN))

# ---------------------------------------------------------------- intro, score line, result
func _intro() -> void:
	var m := g.mod.info; var c := Color(m.color)
	var p := UI.panel(UI.CREAM, 28, 0, 12); p.custom_minimum_size = Vector2(1080, 0); place(p, Control.PRESET_CENTER); var v := UI.col(0); p.add_child(v)
	var top := PanelContainer.new(); var st := UI.sty(c, 28, 30); st.corner_radius_bottom_left = 0; st.corner_radius_bottom_right = 0; top.add_theme_stylebox_override("panel", st); v.add_child(top)
	var fg := UI.DARK if c.get_luminance() > .22 else UI.CREAM; var tv := UI.col(-4); top.add_child(tv)
	tv.add_child(UI.text(genre(m.genre).to_upper() + ("    %d / %d" % [g.flow.round, g.opt.rounds] if g.flow.get("mode", "") != "single" and g.is_host() else ""), 24, Color(fg, .7), 900)); tv.add_child(UI.text(L.p(m.name), 84, fg, 1000))
	var mg := MarginContainer.new(); for k in ["left", "right", "top", "bottom"]: mg.add_theme_constant_override("margin_" + k, 34)
	v.add_child(mg); var b := UI.col(18); mg.add_child(b)
	b.add_child(UI.wrap(UI.text(L.p(m.tag), 34, UI.DARK, 800), 1000))
	if g.flow.get("cross", ""):
		var x: Dictionary = Game.CROSS[g.flow.cross]; var cp := UI.panel(UI.DARK, 14, 14, 0); cp.add_child(UI.text(L.t("CROSSED WITH  ", "GEKREUZT MIT  ") + L.p(x.name) + "  ·  " + L.p(x.tag), 28, UI.GOLD, 900, true)); b.add_child(cp)
	var kinds := []; _rows.clear(); var two := g.my_seats().any(g.both)
	for s in g.my_seats(): for k: String in g.kinds(s): if not k in kinds and not (k == "pad" and m.need == "mouse"): kinds.append(k)
	if two and m.need != "": var tp := UI.panel(UI.ORANGE, 14, 12, 0); tp.add_child(UI.text(L.t("Take mouse and keyboard now!", "Jetzt Maus und Tastatur nehmen!") if m.need == "mouse" else L.t("Keep mouse and keyboard within reach!", "Maus und Tastatur bereithalten!"), 30, UI.DARK, 1000, true)); b.add_child(tp)
	for k: String in kinds:
		var r: Container = UI.row(26); if m.btn.size() > 4: r = HFlowContainer.new(); r.add_theme_constant_override("h_separation", 26); r.custom_minimum_size.x = 1000
		r.add_child(UI.text({"kbm": L.t("Keyboard", "Tastatur"), "kb2": L.t("Arrows", "Pfeile"), "pad": "Controller", "phone": L.t("Phone", "Handy")}[k], 22, UI.ORANGE, 900))
		if m.need == "secret": r.add_child(UI.text(L.t("Answer on your phone or your own screen", "Antworten auf dem Handy oder am eigenen Bildschirm"), 22, UI.BROWN, 800))
		else: for i in m.btn.size(): r.add_child(UI.text(("" if m.need == "mouse" and i in [1, 2] else Devices.label(k, i, m.get("keys", "") == "brawl") + ": ") + L.p(m.btn[i]), 22, UI.BROWN, 800))
		b.add_child(r); _rows[k] = r
	device_changed()
	if not g.mod.team.is_empty(): b.add_child(_teams())
	b.add_child(_ready_row(L.t("Press Space to get ready", "Leertaste drücken, wenn ihr bereit seid") if m.need == "mouse" else L.t("Press A to get ready", "A drücken, wenn ihr bereit seid"), m.need == "mouse"))
	UI.ignore(p); _bounce_later(p)

func _bounce_later(c: Control) -> void: await get_tree().process_frame; if is_instance_valid(c): UI.bounce(c, .85, .3)

func _teams() -> Control:
	var r := UI.row(16)
	for t in 2:
		var names := g.mod.ids.filter(func(i: int) -> bool: return g.mod.team[i] == t).map(func(i: int) -> String: return g.nm(i)); var p := UI.panel(Game.TEAMS[t], 12, 12, 0); p.add_child(UI.text(", ".join(names), 25, UI.CREAM, 900, true)); r.add_child(UI.grow(p))
	return r

func _ready_row(hint: String, keys := false) -> Control:
	var r := UI.row(10); r.add_child(UI.grow(UI.text(hint + ("" if keys else "   (" + L.t("Space, gamepad A / ✕, phone A", "Leertaste, Controller A / ✕, Handy A") + ")"), 21, UI.BROWN, 800)))
	for s in g.seats: if not Game.is_bot(s): var d := Panel.new(); d.custom_minimum_size = Vector2(34, 34); d.add_theme_stylebox_override("panel", UI.sty(Color(Game.COLORS[s.col], .25), 17, 0)); dots[s.id] = d; r.add_child(d)
	return r

func ready_changed(a: Dictionary) -> void:
	for id in dots: if a.has(id): dots[id].add_theme_stylebox_override("panel", UI.sty(g.color(id), 17, 0)); UI.bounce(dots[id], .3)

func _play(is_board := false) -> void:
	var r := UI.row(8); place(r, Control.PRESET_CENTER_TOP, Vector2(0, 16))
	var half := (g.mod.ids.size() + 1) / 2; var i := 0; var order := g.mod.ids.duplicate()
	if not g.mod.team.is_empty(): order.sort_custom(func(a: int, b: int) -> bool: return g.mod.team[a] < g.mod.team[b]); half = order.filter(func(x: int) -> bool: return g.mod.team[x] == 0).size()
	for id: int in order:
		if i == half: r.add_child(_clock(is_board))
		i += 1
		var c := g.color(id); var fg := UI.DARK if c.get_luminance() > .2 else UI.CREAM; var p := PanelContainer.new(); var s := UI.sty(c, 12, 8); s.content_margin_left = 14; s.content_margin_right = 14
		if not g.mod.team.is_empty(): s.border_width_bottom = 7; s.border_color = Game.TEAMS[g.mod.team[id]].darkened(.15)
		p.add_theme_stylebox_override("panel", s); var h := UI.row(10); p.add_child(h); h.add_child(UI.text(g.nm(id), 21, fg, 900)); var l := UI.text("", 23, fg, 1000); h.add_child(l); chips[id] = [l, p]; r.add_child(p)
	if half >= order.size(): r.add_child(_clock(is_board))
	UI.ignore(r)

func _clock(hide: bool) -> Control: var p := UI.panel(UI.DARK, 12, 8, 0); p.custom_minimum_size.x = 96; clock = UI.text("", 32, UI.CREAM, 1000, true); p.add_child(clock); p.visible = not hide; return p

func _result() -> void:
	var f := g.flow; var p := UI.panel(UI.CREAM, 28, 34, 12); p.custom_minimum_size.x = 860; place(p, Control.PRESET_CENTER); var v := UI.col(12); p.add_child(v)
	v.add_child(UI.text(L.p(Filter.cat[f.mod].name), 46, UI.DARK, 1000, true)); var place_ := 1; var i := 0
	for grp in f.rank:
		for id in grp:
			var c := g.color(id); var fg := UI.DARK if c.get_luminance() > .2 else UI.CREAM; var b := UI.panel(c, 14, 10, 5); var r := UI.row(18); b.add_child(r)
			r.add_child(UI.text(str(place_) + ".", 32, fg, 1000)); r.add_child(UI.grow(UI.text(g.nm(id), 32, fg, 900))); r.add_child(UI.text("+%d" % f.gain.get(id, 0), 34, fg, 1000)); var t := UI.text(str(g.coins.get(id, 0)) + " ●", 28, Color(fg, .75), 900); t.custom_minimum_size.x = 120; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; r.add_child(t)
			v.add_child(b); b.modulate.a = 0; var tw := b.create_tween(); tw.tween_interval(.15 + i * .12); tw.tween_property(b, "modulate:a", 1.0, .15); i += 1
		place_ += grp.size()
	if g.mod: for grp_i in f.rank.size(): for id in f.rank[grp_i]: _mood(id, grp_i == 0)
	v.add_child(_ready_row(L.t("A: continue", "A: weiter"))); UI.ignore(p); _bounce_later(p); Sfx.play("win")

func _mood(id: int, won: bool) -> void: if g.mod.get("figs") is Dictionary and g.mod.figs.get(id) is Fig: g.mod.figs[id].mood = "cheer" if won else "sad"

func _final() -> void:
	var o := Stage.order(); var c: Dictionary = g.flow.get("carts", {}); Sfx.play("win")
	place(UI.outline(UI.text(L.t("%s wins!", "%s gewinnt!") % g.nm(o[0]), 100, g.color(o[0]).lightened(.2), 1000, true), 28), Control.PRESET_CENTER_TOP, Vector2(0, 40))
	var r := UI.row(12); place(r, Control.PRESET_CENTER_BOTTOM, Vector2(0, -110)); var i := 1
	for id in o:
		var p := UI.panel(g.color(id), 14, 12, 5); var v := UI.col(0); p.add_child(v); var fg := UI.DARK if g.color(id).get_luminance() > .2 else UI.CREAM
		v.add_child(UI.text("%d. %s" % [i, g.nm(id)], 26, fg, 900, true)); v.add_child(UI.text(("%d ▣   " % c[id].size() if c.has(id) else "") + "%d ●" % g.coins.get(id, 0), 24, fg, 900, true)); r.add_child(p); i += 1
	var rr := _ready_row(L.t("A: back to the lobby", "A: zurück zur Lobby")); var bx := UI.panel(UI.CREAM, 14, 12, 0); bx.add_child(rr); place(bx, Control.PRESET_CENTER_BOTTOM, Vector2(0, -24)); UI.ignore(screen)

# ---------------------------------------------------------------- questions on this screen
func forms_changed() -> void:
	if not is_inside_tree(): return
	var a := g.mine.keys().filter(func(id: int) -> bool: return g.seat(id).kind != "phone" and not g.mine[id].get("own", false)); var key := str(a.map(func(id: int) -> int: return g.mine[id].uid))
	if key == _form_key: return
	_form_key = key; _clear(over); paint = null
	if OS.has_feature("web"): JavaScriptBridge.eval("window.ASK='%s'" % (" ".join(a.map(func(id: int) -> String: return "%s %d" % [g.mine[id].t, g.mine[id].uid]))), true)      # for tests/draw.mjs
	if a.is_empty(): return
	if g.own_screen() == a[0]: _form(a[0], g.mine[a[0]]); return
	var p := UI.panel(UI.CREAM, 20, 20, 8); place(p, Control.PRESET_CENTER_BOTTOM, Vector2(0, -26), over); var v := UI.col(10); p.add_child(v); var seen := []
	for id: int in a:                    # several people on one screen: only what may be seen by all
		var f: Dictionary = g.mine[id]; var same := a.filter(func(x: int) -> bool: return g.mine[x].get("o") == f.get("o")); var k := str(f.get("o"))
		if f.t != "choice" or k in seen or f.get("quiet", false): continue
		seen.append(k); v.add_child(UI.text((g.nm(id) + ": " if same.size() < a.size() else "") + L.p(f.q), 26, UI.DARK, 900, true)); var r := UI.row(12); r.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(r)
		for i in f.o.size(): var b := UI.panel([Color("#2f7fe0"), Color("#f7c325"), Color("#ee4b3a"), Color("#3fae55")][i % 4], 12, 12, 0); b.add_child(UI.text(["◀", "▲", "▶", "▼"][i] + "  " + L.p(f.o[i]) if f.o.size() <= 4 else L.p(f.o[i]), 26, UI.DARK if i % 4 == 1 else UI.CREAM, 900)); r.add_child(b)
	if seen.is_empty(): p.queue_free()
	UI.ignore(p)

func _form(id: int, f: Dictionary) -> void:
	var p := UI.panel(UI.CREAM, 20, 22, 8); var v := UI.col(12); p.add_child(v)
	place(p, Control.PRESET_CENTER_BOTTOM, Vector2(0, -26), over)
	v.add_child(UI.wrap(UI.text(L.p(f.q), 30, UI.DARK, 900, true), 900))
	match f.t:
		"choice":
			var few: bool = f.o.size() <= 4; var r: Container = UI.row(12) if few else GridContainer.new()
			if r is GridContainer: r.columns = 3 if f.o.size() > 6 else 2; r.add_theme_constant_override("h_separation", 12); r.add_theme_constant_override("v_separation", 10)
			else: (r as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
			v.add_child(r)
			for i in f.o.size(): var b := UI.button(((["1", "2", "3", "4"] if g.numbered() else ["◀", "▲", "▶", "▼"])[i] + "  " if few else "") + L.p(f.o[i]), func() -> void: g.answer(id, i), [Color("#2f7fe0"), Color("#f7c325"), Color("#ee4b3a"), Color("#3fae55")][i % 4], 26); b.focus_mode = Control.FOCUS_NONE if few else Control.FOCUS_ALL; b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; b.custom_minimum_size.x = clampf(b.text.length() * 15 + 60, 150, (1640.0 if few else 1400.0) / (f.o.size() if few else r.columns)); r.add_child(UI.grow(b))      # long answers wrap instead of leaving the screen
		"text":
			var r := UI.row(); v.add_child(r); var e := UI.edit("", L.t("Type here", "Hier schreiben"), f.get("max", 40)); e.custom_minimum_size.x = 720; e.keep_editing_on_text_submit = true; e.text_changed.connect(func(t: String) -> void: if not f.get("keep", false): g.draft(id, t)); r.add_child(UI.grow(e))
			var go := func() -> void: if e.text.strip_edges(): var t := e.text; e.clear(); g.answer(id, t); if is_instance_valid(e) and e.is_inside_tree(): e.grab_focus.call_deferred(); e.edit.call_deferred()
			e.text_submitted.connect(func(_t: String) -> void: go.call()); r.add_child(UI.button(L.t("Send", "Abschicken"), go, UI.ORANGE)); e.grab_focus.call_deferred()
		"draw":
			paint = Paint.new(); paint.can_draw = true; paint.custom_minimum_size = Vector2(900, 620); v.add_child(paint); var r := UI.row(8); v.add_child(r)
			for i in 9: var b := UI.button("  ", func() -> void: paint.pen = i, Paint.PAL[i], 20); b.focus_mode = Control.FOCUS_NONE; r.add_child(b)
			r.add_child(UI.grow(UI.gap(1, 8))); r.add_child(UI.button(L.t("Undo", "Zurück"), func() -> void: paint.undo(), UI.GOLD, 20)); r.add_child(UI.button(L.t("Clear", "Leeren"), func() -> void: paint.clear(), UI.GOLD, 20))
			paint.changed = func() -> void: _live = maxf(_live, .15 if f.get("keep", false) else .5)
			if not f.get("keep", false): r.add_child(UI.button(L.t("Done", "Fertig"), func() -> void: if paint and paint.strokes: g.answer(id, paint.strokes), UI.ORANGE, 22))

var _live := 0.0
var _lag := 0.0; var _lagn := 0; var _calm := 0.0
func _watch_speed(dt: float) -> void:      # a computer that cannot keep up gets simpler graphics by itself
	if g.testing or Cfg.d.quality == 0 or g.flow.phase != "play" or dt > .4: _lag = 0; _lagn = 0; _calm = 0; return      # a long gap was a hidden tab or loading
	_calm += dt
	if _calm < 3: return
	_lag += dt; _lagn += 1
	if _lag > 5:
		if _lagn / _lag < 33: Cfg.d.quality -= 1; Cfg.save(); Cfg.gfx(); pop(["Graphics turned down to keep it smooth.", "Grafik vereinfacht, damit es flüssig läuft."]); _calm = 0
		_lag = 0; _lagn = 0

func _process(dt: float) -> void:
	_watch_speed(dt)
	if _live > 0:
		_live -= dt
		if _live <= 0 and paint and g.own_screen() and g.mine.has(g.own_screen()):
			var o: int = g.own_screen(); var d := paint.strokes.duplicate(true)
			if g.mine[o].get("keep", false): g.answer(o, d)
			else: g.draft(o, d)
	if g.mod and clock:
		var s := ceili(g.mod.left()); clock.text = "%d:%02d" % [s / 60, s % 60]
		if s != _last and s <= 5 and s > 0 and g.flow.phase == "play" and _last > 0: Sfx.play("beep"); clock.add_theme_color_override("font_color", UI.ORANGE)
		_last = s
	for id in chips:
		var t: String = g.mod.chip(id) if g.mod else ""
		if chips[id][0].text != t: chips[id][0].text = t
		chips[id][1].modulate.a = .45 if t == "✕" else 1.0
