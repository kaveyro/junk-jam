class_name Builder extends HBoxContainer
# Dressing up. The big dialog for one seat (mouse, keyboard or gamepad), and Mini: a small panel over the own figure in the lobby, so that everyone with a gamepad or phone can dress at the same time.
const ORDER := ["body", "c1", "c2", "pattern", "eyes", "mouth", "hat", "back", "hands", "feet", "cheer"]
const CELL := 118
var hud: Hud
var id := 0
var look := {}
var cat := "body"
var fig: Fig
var view: SubViewport
var cats := {}
var opts: Array = []
var pane: VBoxContainer
var caption: Label
var hint: Label
var turn := .35
var grab := false
var party := 0.0
static var _pics := {}                   # "category|colours" -> texture with all choices

static func open(h: Hud, id_: int) -> void:
	var s := Game.me.seat(id_); var v := h._open("builder", L.t("Dress up: ", "Anpassen: ") + s.name, 1640)
	var b := Builder.new(); b.hud = h; b.id = id_; b.look = Look.clean(s.get("look", {})); v.add_child(b)

func colour() -> Color: return Game.me.color(id)

func _ready() -> void:
	add_theme_constant_override("separation", 26)
	var left := UI.col(12); left.custom_minimum_size.x = 500; add_child(left)
	var frame := UI.panel(colour().lerp(Color("#3a2a22"), .55), 22, 6, 0); left.add_child(frame)
	var box := SubViewportContainer.new(); box.custom_minimum_size = Vector2(488, 560); box.stretch = true; box.mouse_default_cursor_shape = Control.CURSOR_DRAG; frame.add_child(box); box.gui_input.connect(_drag)
	view = room(box, Vector2i(488, 560)); var cam := Camera3D.new(); view.add_child(cam); cam.fov = 30; cam.look_at_from_position(Vector3(0, 1.75, 5.6), Vector3(0, 1.12, 0)); cam.current = true
	Make.add(view, Make.tube(1.05, 1.15, .22, 40), Make.mat(colour().darkened(.25), .5), Vector3(0, -.11, 0)); Make.add(view, Make.ring(1.0, 1.1), Make.mat(UI.CREAM, .5), Vector3(0, -.01, 0))
	caption = UI.text("", 34, UI.DARK, 1000, true); left.add_child(caption); hint = UI.text("", 20, UI.BROWN, 700, true); left.add_child(hint)
	var rnd := UI.button(L.t("Random nonsense", "Zufalls-Quatsch"), _random, UI.ORANGE, 34); left.add_child(rnd)
	left.add_child(UI.button(L.t("That's me!", "Das bin ich!"), hud.close, UI.TEAL, 28))
	var mid := UI.col(7); mid.custom_minimum_size.x = 210; add_child(mid)
	for k: String in ORDER:
		var b := UI.button(L.p(Look.TITLE[k]), func() -> void: _show(k), Color("#e2cfa6"), 23); mid.add_child(b); cats[k] = b
	cats[ORDER[-1]].focus_neighbor_bottom = cats[ORDER[-1]].get_path_to(cats[ORDER[0]]); cats[ORDER[0]].focus_neighbor_top = cats[ORDER[0]].get_path_to(cats[ORDER[-1]])
	pane = UI.col(12); pane.custom_minimum_size = Vector2(6 * (CELL + 8) + 10, 0); add_child(pane)
	fig = Fig.make(id, look, colour()); view.add_child(fig); _names(); _show(cat); UI.focus(rnd)

static func room(to: Node, size: Vector2i) -> SubViewport:       # a little photo studio
	var v := SubViewport.new(); v.own_world_3d = true; v.transparent_bg = true; v.msaa_3d = Viewport.MSAA_4X; v.size = size; to.add_child(v)
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0, 0, 0, 0); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("#f3e6e0"); e.ambient_light_energy = .62; var w := WorldEnvironment.new(); w.environment = e; v.add_child(w)
	var l := DirectionalLight3D.new(); l.light_energy = .3; l.rotation_degrees = Vector3(-48, -32, 0); l.light_color = Color("#fff1d6"); l.shadow_enabled = size.x < 600; v.add_child(l)
	return v

func _drag(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: grab = e.pressed
	elif e is InputEventMouseMotion and grab: turn += e.relative.x * .012

func _input(e: InputEvent) -> void:       # shoulder buttons: next category
	if e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_show(ORDER[posmod(ORDER.find(cat) + (1 if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), ORDER.size())]); if opts: UI.focus(opts[look[cat]])
		get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	var o := get_viewport().gui_get_focus_owner()      # the menu behind must not catch the focus
	if o == null or not hud.dialog.is_ancestor_of(o): (cats[cat] as Button).grab_focus()
	if not grab: turn += dt * .35
	fig.rotation.y = sin(turn) * .75 if not grab else turn
	if _wet > 0:
		_wet -= dt
		if _wet <= 0 and sheet:
			if sheet._line: _wet = .2
			else: look["art"] = Paint.pack(sheet.strokes); if not look.art: look.erase("art")
			if _wet <= 0: _apply()
	party -= dt; fig.mood = "cheer" if party > 0 else ""; fig.lively = party <= 0
	if party > 0: fig.rotation.y = 0

func _names() -> void: caption.text = Look.title("body", look.body); hint.text = "  ·  ".join(["hat", "back"].filter(func(k: String) -> bool: return look[k] > 0).map(func(k: String) -> String: return Look.title(k, look[k])))
func _apply() -> void:
	fig.dress(look, colour()); fig.act("hop"); _names(); _mark(); var s := Game.me.seat(id)
	if s.kind == "kbm" and s.peer == Game.me.net.id(): Cfg.d.look = look.duplicate(); Cfg.save()
	Game.me.set_look(id, look.duplicate())
func _random() -> void: look = Look.again(look); Sfx.play("whoosh", 1.2, -6); _apply(); if cat in ["hat", "back", "pattern"]: _show(cat)
func _pick(i: int) -> void:
	look[cat] = i; _apply()
	if cat == "cheer": party = 3.2
	if cat == "back":
		turn = PI / 2
		if (i == Look.FLAG) != (sheet != null): _show("back")
var sheet: Paint                           # for the own flag
var _wet := 0.0
func _flag() -> void:
	var r := UI.row(14); pane.add_child(r); sheet = Paint.new(); sheet.custom_minimum_size = Vector2(464, 348); sheet.can_draw = true; sheet.thick = 20; sheet.strokes = Paint.unpack(look.get("art", "")); sheet.changed = func() -> void: _wet = .6
	r.add_child(sheet); var v := UI.col(8); r.add_child(v); v.add_child(UI.text(L.t("Paint your flag!", "Mal deine Fahne!"), 26, UI.DARK, 900)); var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); v.add_child(g)
	for i in 9: var b := UI.button("", func() -> void: sheet.pen = i, Paint.PAL[i], 20); b.focus_mode = FOCUS_NONE; b.custom_minimum_size = Vector2(72, 54); g.add_child(b)
	for q: Array in [[L.t("Undo", "Zurück"), func() -> void: sheet.undo()], [L.t("Clear", "Leeren"), func() -> void: sheet.clear()]]: v.add_child(UI.button(q[0], q[1], Color("#e2cfa6"), 23))

func _mark() -> void:
	for i in opts.size(): _frame(opts[i], i == look[cat])
static func _frame(b: Button, on: bool) -> void:
	for st in ["normal", "hover", "pressed"]: var s: StyleBoxFlat = b.get_theme_stylebox(st); s.set_border_width_all(6 if on else 0); s.border_width_bottom = 7; s.border_color = UI.ORANGE if on else s.bg_color.darkened(.3)

func _show(k: String) -> void:
	cat = k; opts.clear(); for c in pane.get_children(): pane.remove_child(c); c.queue_free()
	for x: String in cats: (cats[x].get_theme_stylebox("normal") as StyleBoxFlat).bg_color = UI.GOLD if x == k else Color("#e2cfa6")
	var grid := GridContainer.new(); grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8); pane.add_child(grid)
	var sw := k in ["c1", "c2"]; var words := k == "cheer"; grid.columns = 2 if words else 4 if sw else 6
	for i: int in Look.KEYS[k]:
		var c: Color = Look.COLORS[i] if sw else UI.GOLD if words else Color("#fffaf0"); var b := UI.button(Look.title(k, i) if words else "", func() -> void: _pick(i), c, 26); opts.append(b); grid.add_child(b)
		b.custom_minimum_size = Vector2(375, 74) if words else Vector2(CELL * 1.5 + 6, 120) if sw else Vector2(CELL, CELL)
		if not sw and not words:
			if Look.id(k, i) == "": b.text = Look.title(k, i); b.add_theme_font_size_override("font_size", 21)
			b.tooltip_text = Look.title(k, i); b.expand_icon = true; b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER; b.add_theme_constant_override("icon_max_width", CELL)
			for st in ["normal", "hover", "pressed", "disabled"]: (b.get_theme_stylebox(st) as StyleBoxFlat).set_content_margin_all(5)
			b.focus_entered.connect(func() -> void: hint.text = Look.title(k, i)); b.mouse_entered.connect(func() -> void: hint.text = Look.title(k, i))
	_mark(); if not sw and not words: _icons(k)
	sheet = null; if k == "back" and look.back == Look.FLAG: _flag()

func _icons(k: String) -> void:           # photographs all choices of a category at once
	var key := "%s|%s|%d|%d|%s" % [k, colour().to_html(), look.c1 if k != "body" else 0, look.c2 if k in ["pattern", "hat", "back", "feet"] else 0, look.get("art", "") if k == "back" else ""]
	if not _pics.has(key):
		if DisplayServer.get_name() == "headless": return
		if _pics.size() > 30: _pics.clear()
		var n: int = Look.KEYS[k]; var rows := ceili(n / 6.0); var v := room(self, Vector2i(6 * 128, rows * 128)); var cam := Camera3D.new(); v.add_child(cam); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = rows * 1.95; cam.position = Vector3(0, 0, 20); cam.current = true
		for i in n: var h := _thumb(k, i); h.position = Vector3((i % 6 - 2.5) * 1.95, ((rows - 1) / 2.0 - i / 6) * 1.95, 0); v.add_child(h)
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
		if not is_instance_valid(v): return
		_pics[key] = ImageTexture.create_from_image(v.get_texture().get_image()); v.queue_free()
	if cat != k or not is_inside_tree(): return
	for i in opts.size():
		if Look.id(k, i) == "": continue
		var a := AtlasTexture.new(); a.atlas = _pics[key]; a.region = Rect2(i % 6 * 128, i / 6 * 128, 128, 128); opts[i].icon = a

func _thumb(k: String, i: int) -> Node3D:
	var h := Node3D.new(); var n := Look.id(k, i) if Look.LISTS.has(k) else ""; var c := colour(); var c1: Color = Look.COLORS[look.c1]; var c2: Color = Look.COLORS[look.c2]; var m := Fig.material(c, c1, c.lerp(c2, .8), i if k == "pattern" else 0, .45, .4); var x := Fig.material(c1, c2, c2)
	var put := func(mesh: String, mt: Material, pos: Vector3, s: float, rot := Vector3.ZERO, mir := 1.0) -> void: Make.add(h, Fig.mesh(mesh), mt, pos, Vector3(s * mir, s, s), rot)
	match k:
		"body": var f := Fig.make(1, {"body": i, "c1": look.c1, "c2": look.c2}, c); f.scale = Vector3.ONE * .98; f.position = Vector3(0, -.95 - maxf(0, f.top - 1.75) * .4, 0); f.rotation.y = .3; h.add_child(f); f.process_mode = Node.PROCESS_MODE_DISABLED; for q in f.hands + f.feet: q.visible = false
		"pattern": put.call("bodies/doll", m, Vector3(0, -1.0, 0), 1.1, Vector3(0, PI * .85, 0))
		"mouth": if n: put.call("faces/m_" + n, m, Vector3.ZERO, 4.2)
		"hat": if n: put.call("hats/" + n, x, Vector3(0, -.45, 0), 1.45, Vector3(.25, -.35, 0))
		"back" when n == "flag": var q := QuadMesh.new(); q.size = Vector2(1.3, .98); var t := StandardMaterial3D.new(); t.albedo_texture = Paint.texture(look.get("art", ""), look.body); Make.add(h, q, t, Vector3(.1, .2, 0)); Make.add(h, Make.tube(.05, .05, 1.8), Make.mat(c, .6), Vector3(-.58, -.15, 0))
		"back" when n != "": put.call("backs/" + n, x, Vector3(0, -.65 if n == "balloon" else 0, 0), 1.0 if n == "balloon" else 1.35, Vector3(.15, PI * .87, 0)); if n in ["wings", "bat"]: put.call("backs/" + n, x, Vector3.ZERO, 1.35, Vector3(.15, PI * .87, 0), -1.0)
		"hands": put.call("limbs/h_" + n, m, Vector3(.48, 0, 0), 2.2, Vector3(0, -.3, 0)); put.call("limbs/h_" + ("spoon" if n == "fork" else n), m, Vector3(-.48, 0, 0), 2.2, Vector3(0, .3, 0), -1.0)
		"feet": put.call("limbs/f_" + n, m, Vector3(.45, -.25, 0), 2.1, Vector3(.35, .5, 0)); put.call("limbs/f_" + n, m, Vector3(-.45, -.25, 0), 2.1, Vector3(.35, .5, 0), -1.0)
		"eyes": var f := Fig.make(1, {"body": 26, "eyes": i, "mouth": 11, "c1": look.c1}, c); f.scale = Vector3.ONE * 2.0; f.position = Vector3(0, -2.3, 0); h.add_child(f); f.process_mode = Node.PROCESS_MODE_DISABLED; f.body.get_child(0).visible = false; for q in f.hands + f.feet: q.visible = false
	return h

# ---------------------------------------------------------------- dressing with a gamepad or phone, right in the lobby
class Mini extends PanelContainer:
	var id := 0
	var row := 0
	var look := {}
	var stage: Stage
	var _t1: Label
	var _t2: Label
	var _wait := 0.0
	var _cnt: Array
	func _ready() -> void:
		var c := Game.me.color(id); var s := UI.sty(UI.DARK, 18, 14); s.set_border_width_all(5); s.border_color = c; add_theme_stylebox_override("panel", s); mouse_filter = MOUSE_FILTER_IGNORE; custom_minimum_size.x = 330
		var v := UI.col(0); add_child(v); _t1 = UI.text("", 20, c.lightened(.4), 800, true); _t2 = UI.text("", 27, UI.CREAM, 900, true); v.add_child(_t1); v.add_child(_t2)
		v.add_child(UI.text(L.t("A nonsense   ·   C done", "A Quatsch   ·   C fertig") if Game.me.seat(id).kind == "phone" else L.t("A nonsense   ·   Y done", "A Quatsch   ·   Y fertig"), 17, Color(UI.CREAM, .7), 700, true))
		look = Look.clean(Game.me.seat(id).get("look", {})); _cnt = Game.me.pad(id).cnt.duplicate(); UI.ignore(self); _text()
	func _text() -> void: var k: String = Builder.ORDER[row]; _t1.text = L.p(Look.TITLE[k]) + "  %d/%d" % [row + 1, Builder.ORDER.size()]; _t2.text = "<  %s  >" % ("●●●" if k in ["c1", "c2"] else Look.title(k, look[k]) + (L.t("  (B: paint)", "  (B: malen)") if k == "back" and look.back == Look.FLAG and Game.me.seat(id).kind == "phone" else "")); _t2.add_theme_color_override("font_color", (Look.COLORS[look[k]] as Color).lightened(.12) if k in ["c1", "c2"] else UI.CREAM)
	func _input(e: InputEvent) -> void:       # this gamepad must not move the menu meanwhile
		if (e is InputEventJoypadButton or e is InputEventJoypadMotion) and Game.me.paddev(Game.me.seat(id)) == e.device: get_viewport().set_input_as_handled()
	func _process(dt: float) -> void:
		var p := Game.me.pad(id); _wait -= dt
		if stage and stage.figs.has(id): var q := stage.cam.unproject_position(stage.figs[id].position + Vector3.UP * 2.7); position = (q - Vector2(size.x / 2, size.y + 118 * (Game.me.seat_ids().find(id) % 2))).clamp(Vector2(20, 20), get_viewport_rect().size - size - Vector2(20, 20))
		if p.move.length() < .4: _wait = minf(_wait, .0)
		elif _wait <= 0:
			_wait = .24; Sfx.play("tick")
			if absf(p.move.y) > absf(p.move.x): row = posmod(row + int(signf(p.move.y)), Builder.ORDER.size())
			else:
				var k: String = Builder.ORDER[row]; look[k] = posmod(look[k] + int(signf(p.move.x)), Look.KEYS[k]); Game.me.set_look(id, look.duplicate())
				if k == "cheer" and stage and stage.figs.has(id): stage.party[id] = 2.0
			_text()
		var worn: Dictionary = Game.me.seat(id).get("look", {})
		if worn.has("art"): look["art"] = worn.art
		if p.cnt[1] != _cnt[1]:
			_cnt[1] = p.cnt[1]
			if look.back == Look.FLAG and Game.me.seat(id).kind == "phone": Game.me.ask(id, {"t": "draw", "q": ["Paint your flag!", "Mal deine Fahne!"], "flag": true})
		if p.cnt[0] != _cnt[0]: _cnt[0] = p.cnt[0]; look = Look.again(look); Game.me.set_look(id, look.duplicate()); _text(); Sfx.play("pop")
		if not Game.me.seat_ids().has(id): queue_free()
