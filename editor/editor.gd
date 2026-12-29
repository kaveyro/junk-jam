extends Control
# Map editor for the shooters: paint a grid from above, see it in 3D, test it with bots, share it as a short text.
# A map is plain data (SMap), checked on the way in and out.
const COL := {".": "#5b463b", ",": "#7d5a63", "1": "#8f7a5a", "2": "#a88f66", "3": "#c0a473", "4": "#d8ba82", "c": "#b07b45", "C": "#8a5a2e", "=": "#7fa65a", "o": "#e0805a", "O": "#c04a3a", "#": "#f1e2bf", "n": "#3fb0a6", "w": "#6ab7e8", "^": "#ffd23a", " ": "#241a18"}
class Grid extends Control:
	var ed: Control
	var over := Vector2i(-1, -1)
	func cs() -> float: return minf(size.x / ed.map.w, size.y / ed.map.h)
	func org() -> Vector2: return ((size - Vector2(ed.map.w, ed.map.h) * cs()) / 2).floor()
	func cell(p: Vector2) -> Vector2i: var q := ((p - org()) / cs()).floor(); return Vector2i(q) if q.x >= 0 and q.y >= 0 and q.x < ed.map.w and q.y < ed.map.h else Vector2i(-1, -1)
	func _draw() -> void: ed.paint_grid(self)
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouse: var c := cell(e.position); if c != over: over = c; queue_redraw()
		if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]: grab_focus(); ed.press(over, e.button_index == MOUSE_BUTTON_RIGHT, e.pressed); accept_event()
		elif e is InputEventMouseMotion: ed.drag(over)
static var draft := {}               # survives a test game
static var draft_file := ""
var map := {}
var file := ""
var tool_ := "#"
var brush := 1                       # 1..3, 0 = rectangle
var sym := 0                         # 0 none, 1 turned, 2 mirrored
var rot := 0
var past: Array = []
var future: Array = []
var grid: Grid
var sm: SMap
var probs: Array = []
var _down := 0                       # 1 paint, 2 erase
var _from := Vector2i.ZERO
var _last := Vector2i(-1, -1)
var _changed := false
var _wait := 0.0
var _view: SubViewport
var _scene: Node3D
var _cam: Camera3D
var _ang := Vector2(.6, .95)
var _turn := false
var _zoom := 1.0
var _list: VBoxContainer
var _pal: VBoxContainer
var _tip: Label
var _name: LineEdit
var _bar: HBoxContainer
var _side: VBoxContainer
var _box: Control                    # open dialog

func _ready() -> void:
	get_viewport().disable_3d = true; set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_STOP; Game.me.opt.erase("map")
	map = SMap.clean(draft); file = draft_file
	if map.is_empty(): map = SMap.load_file(SMap.DIR + "_draft.json")
	if map.is_empty(): map = SMap.empty()
	var bg := ColorRect.new(); bg.color = Color("#3a2820"); bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT); bg.mouse_filter = MOUSE_FILTER_IGNORE; add_child(bg)
	for i in 4: var l := ColorRect.new(); l.color = [Color("#8c3f22"), UI.ORANGE, UI.GOLD, UI.TEAL][i]; l.position = Vector2(0, 92 + i * 5); l.size = Vector2(4000, 5); l.mouse_filter = MOUSE_FILTER_IGNORE; add_child(l)
	var m := MarginContainer.new(); m.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(m)
	for k in ["left", "right", "top", "bottom"]: m.add_theme_constant_override("margin_" + k, 18)
	var all := UI.col(34); m.add_child(all); _bar = UI.row(8); _bar.custom_minimum_size.y = 62; all.add_child(_bar)
	var r := UI.row(16); r.size_flags_vertical = SIZE_EXPAND_FILL; all.add_child(r)
	var lp := UI.panel(UI.CREAM, 18, 12, 6); lp.custom_minimum_size.x = 392; r.add_child(lp); _pal = UI.col(5); lp.add_child(_pal)
	var mid := UI.col(6); UI.grow(mid); r.add_child(mid); grid = Grid.new(); grid.ed = self; grid.size_flags_vertical = SIZE_EXPAND_FILL; grid.focus_mode = FOCUS_ALL; mid.add_child(grid); grid.mouse_exited.connect(func() -> void: grid.over = Vector2i(-1, -1); grid.queue_redraw())
	_tip = UI.text("", 19, UI.CREAM, 700, true); mid.add_child(_tip)
	_side = UI.col(10); _side.custom_minimum_size.x = 470; r.add_child(_side)
	var vc := SubViewportContainer.new(); vc.stretch = true; vc.custom_minimum_size = Vector2(470, 380); _side.add_child(vc); _view = SubViewport.new(); _view.own_world_3d = true; _view.msaa_3d = Viewport.MSAA_2X; vc.add_child(_view); vc.gui_input.connect(_orbit); _cam = Camera3D.new(); _cam.fov = 40; _view.add_child(_cam)
	_side.add_child(UI.text(L.t("Drag to turn, wheel to zoom", "Ziehen dreht, Mausrad zoomt"), 16, Color(UI.CREAM, .7), 700, true))
	var pp := UI.panel(UI.CREAM, 18, 14, 6); pp.size_flags_vertical = SIZE_EXPAND_FILL; _side.add_child(pp); var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; pp.add_child(sc); _list = UI.col(6); UI.grow(_list); sc.add_child(_list)
	_top(); _palette(); _check()

func _exit_tree() -> void: get_viewport().disable_3d = false
func _top() -> void:
	for x in _bar.get_children(): _bar.remove_child(x); x.queue_free()
	var b := func(t: String, cb: Callable, c := UI.GOLD) -> Button: var q := UI.button(t, cb, c, 20); q.focus_mode = FOCUS_NONE; _bar.add_child(q); return q
	b.call(L.t("◀ Lobby", "◀ Lobby"), _leave, UI.BROWN); _name = UI.edit(map.name, L.t("Name of the map", "Name der Karte"), 24); _name.custom_minimum_size.x = 270; _name.text_changed.connect(func(t: String) -> void: map.name = t.strip_edges()); _name.text_submitted.connect(func(_t: String) -> void: grid.grab_focus()); _bar.add_child(_name)
	b.call(L.t("Save", "Speichern"), _save, UI.ORANGE); b.call(L.t("My maps", "Meine Karten"), _maps); b.call(L.t("New", "Neu"), _new); b.call(L.t("Share", "Teilen"), _share)
	b.call(L.t("Undo", "Zurück"), undo).disabled = past.is_empty(); b.call(L.t("Redo", "Vor"), redo).disabled = future.is_empty()
	b.call([L.t("Symmetry: off", "Symmetrie: aus"), L.t("Symmetry: turned", "Symmetrie: gedreht"), L.t("Symmetry: mirrored", "Symmetrie: gespiegelt")][sym], func() -> void: sym = (sym + 1) % 3; _top(); grid.queue_redraw(), UI.TEAL if sym else Color("#d8c6a0"))
	_bar.add_child(UI.grow(UI.gap(1, 1))); b.call(L.t("▶ Test with bots", "▶ Mit Bots testen"), _test, UI.ORANGE)

func _palette() -> void:
	for x in _pal.get_children(): _pal.remove_child(x); x.queue_free()
	var head := func(t: String) -> void: _pal.add_child(UI.text(t, 18, UI.BROWN, 900))
	var group := func(a: Array) -> void:
		var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 4); g.add_theme_constant_override("v_separation", 4); _pal.add_child(g)
		for e in a:
			var c: Color = e[2]; var on: bool = tool_ == e[0]; var q := Button.new(); q.text = e[1]; q.focus_mode = FOCUS_NONE; q.clip_text = true; q.custom_minimum_size = Vector2(118, 35); q.add_theme_font_override("font", UI.font(800)); q.add_theme_font_size_override("font_size", 15); q.tooltip_text = e[1]
			var fg := UI.DARK if c.get_luminance() > .46 else UI.CREAM
			for n in ["font_color", "font_hover_color", "font_pressed_color"]: q.add_theme_color_override(n, fg)
			for n in ["normal", "hover", "pressed"]: var s := UI.sty(c.lightened(.12) if n == "hover" else c, 9, 4); if on: s.set_border_width_all(4); s.border_color = UI.ORANGE
			q.add_theme_stylebox_override("normal", _sty(c, on)); q.add_theme_stylebox_override("hover", _sty(c.lightened(.14), on)); q.add_theme_stylebox_override("pressed", _sty(c.darkened(.1), on))
			q.pressed.connect(func() -> void: tool_ = e[0]; Sfx.play("tick"); _palette(); grid.queue_redraw()); g.add_child(q)
	head.call(L.t("Tiles", "Felder")); group.call(SMap.TILES.keys().map(func(k: String) -> Array: return [k, L.p(SMap.TILES[k][2]), Color(COL[k])]))
	head.call(L.t("Things", "Dinge")); group.call(SMap.PROPS.keys().map(func(k: String) -> Array: return [k, L.p(SMap.PROPS[k][4]), Color("#c9a2c4")]))
	head.call(L.t("Rules", "Regeln")); group.call(SMap.MARKS.keys().map(func(k: String) -> Array: return [k, L.p(SMap.MARKS[k]), _mark(k)]) + [["track", L.t("Cart track", "Karrenstrecke"), Color("#f0e6cf")]])
	head.call(L.t("Brush", "Pinsel")); var r := UI.row(5); _pal.add_child(r)
	for i in [1, 2, 3, 0]: var q := UI.button(str(i) if i else "[  ]", func() -> void: brush = i; _palette(), UI.ORANGE if brush == i else Color("#d8c6a0"), 17); q.focus_mode = FOCUS_NONE; _slim(q); r.add_child(q)
	var tr := UI.button("⟳  R", func() -> void: _rotate(), UI.TEAL, 17); tr.focus_mode = FOCUS_NONE; _slim(tr); r.add_child(tr)
	var th := UI.button({"attic": L.t("Attic", "Dachboden"), "kitchen": L.t("Kitchen", "Küche"), "cellar": L.t("Cellar", "Keller"), "shed": L.t("Shed", "Schuppen"), "yard": L.t("Yard", "Hof")}[map.theme], func() -> void: _keep(); map.theme = SMap.THEMES[(SMap.THEMES.find(map.theme) + 1) % SMap.THEMES.size()]; _after(); _palette(), UI.GOLD, 17); th.focus_mode = FOCUS_NONE; _slim(th); r.add_child(th)
	_tip.text = L.t("Left: paint   Right: erase   R: turn   Ctrl+Z / Ctrl+Y: undo, redo", "Links: malen   Rechts: löschen   R: drehen   Strg+Z / Strg+Y: zurück, vor") if tool_ != "track" else L.t("Click corners of the track from red to blue. Right click removes the last one.", "Ecken der Strecke von Rot nach Blau anklicken. Rechtsklick entfernt die letzte.")
func _slim(b: Button) -> void: for n in ["normal", "hover", "pressed"]: var s := b.get_theme_stylebox(n) as StyleBoxFlat; s.content_margin_left = 11; s.content_margin_right = 11; s.content_margin_bottom = 6; s.content_margin_top = 6
func _sty(c: Color, on: bool) -> StyleBoxFlat:
	var s := UI.sty(c, 9, 4)
	if on: s.set_border_width_all(4); s.border_color = UI.ORANGE
	return s
static func _mark(k: String) -> Color: return {"a": Game.TEAMS[0], "b": Game.TEAMS[1], "f": Color("#b9b2c9"), "x": Color("#ffb52e"), "h": Color("#8fe07a")}[k]

# ---------------------------------------------------------------- drawing the grid
func paint_grid(g: Grid) -> void:
	var s := g.cs(); var o := g.org(); g.draw_rect(Rect2(o - Vector2(4, 4), Vector2(map.w, map.h) * s + Vector2(8, 8)), UI.DARK)
	for y in map.h: for x in map.w:
		var c: String = map.rows[y][x]; var r := Rect2(o + Vector2(x, y) * s, Vector2(s, s)); var k := Color(COL[c]); g.draw_rect(r, k)
		if c == "." and (x + y) % 2: g.draw_rect(r, Color(1, 1, 1, .03))
		if c in ["1", "2", "3", "4"] and s > 13: g.draw_string(UI.font(900), r.position + Vector2(0, s * .75), c, HORIZONTAL_ALIGNMENT_CENTER, s, int(s * .62), Color(UI.DARK, .55))
		elif c in ["o", "O"]: g.draw_rect(r, Color(COL["."])); g.draw_circle(r.get_center(), s * .46, k)
		elif c == "C": g.draw_line(r.position, r.end, Color(0, 0, 0, .3), 2); g.draw_line(r.position + Vector2(s, 0), r.position + Vector2(0, s), Color(0, 0, 0, .3), 2)
		elif c == "^": g.draw_arc(r.get_center(), s * .3, 0, TAU, 16, UI.DARK, 2)
		elif c in ["n", "w"]: g.draw_rect(r.grow(-s * .28), Color(COL["."]) if c == "n" else Color(1, 1, 1, .6))
	for i in range(1, maxi(map.w, map.h)):
		if i < map.w: g.draw_line(o + Vector2(i * s, 0), o + Vector2(i, map.h) * s - Vector2(0, 0), Color(0, 0, 0, .13))
		if i < map.h: g.draw_line(o + Vector2(0, i * s), o + Vector2(map.w * s, i * s), Color(0, 0, 0, .13))
	for e in map.obj: _draw_obj(g, e, o, s, 1.0)
	if map.path.size():
		var pts := PackedVector2Array(map.path.map(func(p: Array) -> Vector2: return o + (Vector2(p[0], p[1]) + Vector2(.5, .5)) * s))
		if pts.size() > 1: g.draw_polyline(pts, UI.DARK, s * .34); g.draw_polyline(pts, Color("#f0e6cf"), s * .16)
		for i in pts.size(): g.draw_circle(pts[i], s * .3, Game.TEAMS[0] if i == 0 else Game.TEAMS[1] if i == pts.size() - 1 else Color("#f0e6cf"))
	for p in probs: if p[2] >= 0: var c := Vector2(p[2] % int(map.w), p[2] / int(map.w)); g.draw_rect(Rect2(o + c * s, Vector2(s, s)).grow(3), Color("#ff3a2a"), false, 3)
	if sym: var mid: float = o.x + map.w * s / 2; g.draw_dashed_line(Vector2(mid, o.y), Vector2(mid, o.y + map.h * s), UI.TEAL.lightened(.3), 2, 9)
	if g.over.x < 0: return
	if _down and brush == 0 and SMap.TILES.has(tool_): var r := _rect(_from, g.over); g.draw_rect(Rect2(o + Vector2(r.position) * s, Vector2(r.size) * s), Color(UI.ORANGE, .5)); return
	if SMap.PROPS.has(tool_): _draw_obj(g, [tool_, g.over.x, g.over.y, _r4()], o, s, .55)
	for c in _cells(g.over): for q in _twins(c): g.draw_rect(Rect2(o + Vector2(q) * s, Vector2(s, s)), UI.CREAM if q == c else UI.TEAL.lightened(.4), false, 2)

func _r4() -> int: return rot / 2 % 4 if SMap.PROPS.has(tool_) else rot
func _draw_obj(g: Grid, e: Array, o: Vector2, s: float, al: float) -> void:
	var p := o + Vector2(e[1], e[2]) * s
	if SMap.PROPS.has(e[0]):
		var z := Vector2(SMap.size_of(e)) * s; var c := Color("#c9a2c4", al)
		if SMap.PROPS[e[0]][3]: g.draw_circle(p + z / 2, z.x / 2 - 1, UI.DARK); g.draw_circle(p + z / 2, z.x / 2 - 3, c)
		else: g.draw_rect(Rect2(p, z).grow(-1), UI.DARK); g.draw_rect(Rect2(p, z).grow(-3), c)
		g.draw_string(UI.font(900), p + Vector2(0, z.y / 2 + 5), L.p(SMap.PROPS[e[0]][4]), HORIZONTAL_ALIGNMENT_CENTER, z.x, int(clampf(s * .5, 9, 14)), UI.DARK)
	else:
		var c := _mark(e[0]); var m := p + Vector2(s, s) / 2; g.draw_circle(m, s * .46, UI.DARK); g.draw_circle(m, s * .38, c)
		if e[0] in ["a", "b", "f"]: var a: float = e[3] * TAU / 8; var d := Vector2(sin(a), cos(a)); g.draw_line(m, m + d * s * .8, UI.DARK, 5); g.draw_line(m, m + d * s * .75, c.lightened(.4), 2.5)
		else: g.draw_string(UI.font(1000), p + Vector2(0, s * .74), "+" if e[0] == "h" else "B" if e[0] == "x" and map.obj.filter(func(q: Array) -> bool: return q[0] == "x").find(e) == 1 else "A", HORIZONTAL_ALIGNMENT_CENTER, s, int(s * .7), UI.DARK)

# ---------------------------------------------------------------- painting
func _rect(a: Vector2i, b: Vector2i) -> Rect2i: var p := Vector2i(mini(a.x, b.x), mini(a.y, b.y)); return Rect2i(p, Vector2i(maxi(a.x, b.x), maxi(a.y, b.y)) - p + Vector2i.ONE)
func _cells(c: Vector2i) -> Array:
	if not SMap.TILES.has(tool_) or brush <= 1: return [c]
	var a := []
	for y in brush: for x in brush: var q := c + Vector2i(x - brush / 2, y - brush / 2); if q.x >= 0 and q.y >= 0 and q.x < map.w and q.y < map.h: a.append(q)
	return a
func _twin(c: Vector2i, z := Vector2i.ONE) -> Vector2i: return Vector2i(map.w - c.x - z.x, map.h - c.y - z.y if sym == 1 else c.y)
func _twins(c: Vector2i) -> Array: return [c] if sym == 0 or _twin(c) == c else [c, _twin(c)]
func _tile(c: Vector2i, t: String) -> void:
	for q: Vector2i in _twins(c):
		var r: String = map.rows[q.y]; if r[q.x] == t: continue
		map.rows[q.y] = r.left(q.x) + t + r.substr(q.x + 1); _changed = true

func press(c: Vector2i, right: bool, on: bool) -> void:
	if on:
		if c.x < 0: return
		_keep(); _changed = false; _down = 2 if right else 1; _from = c; _last = Vector2i(-1, -1)
		if tool_ == "track":
			if right: map.path.pop_back()
			elif map.path.size() < 64: _way(c)
			_changed = true; _down = 0; _finish(); return
		drag(c)
	elif _down:
		if brush == 0 and SMap.TILES.has(tool_) and grid.over.x >= 0:
			var r := _rect(_from, grid.over)
			for y in r.size.y: for x in r.size.x: _tile(r.position + Vector2i(x, y), tool_ if _down == 1 else ".")
		_down = 0; _finish()
func _finish() -> void:
	if _changed: future.clear(); _after()
	else: past.pop_back()
	grid.queue_redraw()
func drag(c: Vector2i) -> void:
	if not _down or c.x < 0 or c == _last: return
	if SMap.TILES.has(tool_):
		if brush == 0: grid.queue_redraw(); return
		if _down == 2 and _erase(c): _last = c; return
		var a := _last if _last.x >= 0 else c; var n := maxi(absi(c.x - a.x), absi(c.y - a.y))
		for i in n + 1: for q in _cells(Vector2i((Vector2(a).lerp(Vector2(c), float(i) / maxi(1, n))).round())): _tile(q, tool_ if _down == 1 else ".")
	elif _down == 2: _erase(c)
	elif _last.x < 0: _place(c)
	_last = c; grid.queue_redraw()

func _way(c: Vector2i) -> void:        # straight pieces only; with symmetry the second half follows by itself
	if map.path.size():
		var p: Array = map.path[-1]
		if absi(c.x - p[0]) >= absi(c.y - p[1]): c.y = p[1]
		else: c.x = p[0]
		if c.x == p[0] and c.y == p[1]: return
	map.path.append([c.x, c.y])

func _hit_at(c: Vector2i) -> Array:
	for i in range(map.obj.size() - 1, -1, -1): var e: Array = map.obj[i]; if Rect2i(Vector2i(e[1], e[2]), SMap.size_of(e) if SMap.PROPS.has(e[0]) else Vector2i.ONE).has_point(c): return e
	return []
func _erase(c: Vector2i) -> bool:
	var hit := false
	for q in _twins(c): var e := _hit_at(q); if e: map.obj.erase(e); _changed = true; hit = true
	return hit
func _place(c: Vector2i) -> void:
	var e := [tool_, c.x, c.y, _r4()]; var z := Vector2i.ONE; var prop := SMap.PROPS.has(tool_)
	if prop: z = SMap.size_of(e); c = Vector2i(clampi(c.x, 1, maxi(1, map.w - 1 - z.x)), clampi(c.y, 1, maxi(1, map.h - 1 - z.y))); e[1] = c.x; e[2] = c.y
	if map.obj.size() > 236: return
	var l := [e]
	if sym:
		var t := _twin(c, z); var r: int = (e[3] + (2 if prop else 4)) % (4 if prop else 8) if sym == 1 else posmod(-e[3], 4 if prop else 8); if t != c: l.append([{"a": "b", "b": "a"}.get(tool_, tool_), t.x, t.y, r])
	for x: Array in l:
		for o in map.obj.duplicate(): if Rect2i(Vector2i(o[1], o[2]), SMap.size_of(o) if SMap.PROPS.has(o[0]) else Vector2i.ONE).intersects(Rect2i(Vector2i(x[1], x[2]), z)): map.obj.erase(o)
		map.obj.append(x)
	_changed = true
func _rotate() -> void:
	rot = (rot + (2 if SMap.PROPS.has(tool_) else 1)) % 8; var e := _hit_at(grid.over) if grid.over.x >= 0 else []
	if e and e[0] in ["a", "b", "f"]: _keep(); e[3] = (e[3] + 1) % 8; rot = e[3]; future.clear(); _after()
	grid.queue_redraw()

func _keep() -> void: past.append(map.duplicate(true)); if past.size() > 100: past.pop_front()
func undo() -> void: if past: future.append(map.duplicate(true)); map = past.pop_back(); _after()
func redo() -> void: if future: past.append(map.duplicate(true)); map = future.pop_back(); _after()
func _after() -> void: draft = map; draft_file = file; _wait = .3; _top(); grid.queue_redraw()

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed: return
	if e.keycode == KEY_ESCAPE:
		if _box: _close()
		else: _leave()
	elif e.ctrl_pressed and e.keycode == KEY_Z and not e.shift_pressed: undo()
	elif e.ctrl_pressed and (e.keycode == KEY_Y or e.keycode == KEY_Z): redo()
	elif e.ctrl_pressed and e.keycode == KEY_S: _save()
	elif e.keycode == KEY_R: _rotate()
	else: return
	get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- 3D and problems
func _process(dt: float) -> void:
	if _wait > 0: _wait -= dt; if _wait <= 0: _check()
	if _view and sm: var r := maxf(map.w, map.h) * 1.25 * _zoom; var d := Vector3(sin(_ang.x) * cos(_ang.y), sin(_ang.y), cos(_ang.x) * cos(_ang.y)); _cam.look_at_from_position(d * r, Vector3(0, .5, 0))
func _orbit(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT: _turn = e.pressed
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom = maxf(.3, _zoom * .88)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom = minf(1.4, _zoom / .88)
	elif e is InputEventMouseMotion and _turn: _ang = Vector2(_ang.x - e.relative.x * .008, clampf(_ang.y + e.relative.y * .008, .12, 1.5))

func _check() -> void:
	sm = SMap.make(map); probs = sm.problems()
	if _scene: _scene.queue_free()
	_scene = Node3D.new(); _view.add_child(_scene); SLook.scene(_scene, sm, false, false)
	for k: String in ["a", "b", "f"]: for e in sm.spawns[k]: Make.add(_scene, Make.pill(.35, 1.6), Make.mat(_mark(k), .4, .4), e[0] + Vector3.UP * .8)
	for p in sm.heals: Make.box(_scene, Vector3(.9, .2, .5), _mark("h"), p + Vector3.UP * .5)
	for x in _list.get_children(): x.queue_free()
	var ok := sm.modes(); var all := probs.any(func(p: Array) -> bool: return p[3] == "")
	for m: String in SMap.MODES:
		var r := UI.row(8); r.add_child(UI.grow(UI.text(("✓  " if m in ok else "✕  ") + L.p(SMap.MODES[m]), 21, Color("#2f7a3a") if m in ok else Color("#a33a22"), 900))); _list.add_child(r)
		if not all: for p in probs: if p[3] == m: _list.add_child(UI.wrap(UI.text(L.p(p), 16, UI.BROWN, 700), 400))
	if all:
		_list.add_child(UI.text(L.t("To fix first", "Zuerst beheben"), 20, UI.DARK, 900)); var seen := {}
		for p in probs: if p[3] == "" and not seen.has(p[0]): seen[p[0]] = 1; _list.add_child(UI.wrap(UI.text("•  " + L.p(p), 17, Color("#a33a22"), 800), 400))
	grid.queue_redraw(); draft = map; draft_file = file
	if not Game.testing: DirAccess.make_dir_recursive_absolute(SMap.DIR); _write(SMap.DIR + "_draft.json", JSON.stringify(map))

func _write(f: String, t: String) -> bool:
	var a := FileAccess.open(f, FileAccess.WRITE)
	if a: a.store_string(t); a.close()
	return a != null

# ---------------------------------------------------------------- dialogs
func _open(t: String, w := 860.0) -> VBoxContainer:
	_close(); _box = Control.new(); _box.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(_box); var bg := ColorRect.new(); bg.color = Color(UI.DARK, .6); bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT); _box.add_child(bg)
	var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(PRESET_FULL_RECT); c.mouse_filter = MOUSE_FILTER_IGNORE; _box.add_child(c); var p := UI.panel(UI.CREAM, 24, 28, 10); p.custom_minimum_size.x = w; c.add_child(p); var v := UI.col(12); p.add_child(v)
	var h := UI.row(); h.add_child(UI.grow(UI.text(t, 38, UI.DARK, 1000))); h.add_child(UI.button("✕", _close, UI.ORANGE, 22)); v.add_child(h); return v
func _close() -> void: if _box: _box.queue_free(); _box = null
func say(t: Array) -> void: Game.me.hud.pop(t)
func _leave() -> void: Game.me.hud.phase_changed()

func _new() -> void:
	var v := _open(L.t("New map", "Neue Karte"), 700); var wh := [32, 24]
	for i in 2:
		var r := UI.row(); var l := UI.text("", 26); var s := HSlider.new(); s.min_value = 16; s.max_value = SMap.BIG; s.step = 2; s.value = wh[i]; s.custom_minimum_size = Vector2(380, 40)
		var f := func(k: float) -> void: wh[i] = int(k); l.text = ("%s: %d m" % [L.t("Width", "Breite") if i == 0 else L.t("Depth", "Tiefe"), k])
		f.call(wh[i]); s.value_changed.connect(f); r.add_child(UI.grow(l)); r.add_child(s); v.add_child(r)
	v.add_child(UI.button(L.t("Create", "Anlegen"), func() -> void: _keep(); map = SMap.empty(wh[0], wh[1], map.theme); file = ""; future.clear(); _close(); _after(); _palette(), UI.ORANGE, 28))

func _save() -> bool:
	map.name = _name.text.strip_edges() if is_instance_valid(_name) else map.name
	if map.name.is_empty(): say(["Give your map a name first.", "Gib deiner Karte zuerst einen Namen."]); _name.grab_focus(); return false
	var own := SMap.list(SMap.DIR); var f := SMap.file_name(map.name) + ".json"; var n := 2
	while own.has(f) and f != file and own[f].name != map.name: f = SMap.file_name(map.name) + "_%d.json" % n; n += 1
	map["by"] = SMap._text(Game.me.my_name(), 16); DirAccess.make_dir_recursive_absolute(SMap.DIR)
	if not _write(SMap.DIR + f, JSON.stringify(SMap.clean(map))): say(["Could not save.", "Speichern ging nicht."]); return false
	file = f; draft_file = f; var on := Shooter.mine_on()
	if not f in on and sm.modes(): on.append(f); _write(SMap.DIR + "_on.json", JSON.stringify(on))
	say(["Saved.", "Gespeichert."]); return true

func _maps() -> void:
	var v := _open(L.t("Maps", "Karten"), 1100); v.add_child(UI.wrap(UI.text(L.t("Maps that are switched on turn up in the shooters when you are the host. Guests get them by themselves.", "Eingeschaltete Karten kommen in den Shootern dran, wenn du Host bist. Gäste bekommen sie von selbst."), 20, UI.BROWN, 700), 1000))
	var sc := ScrollContainer.new(); sc.custom_minimum_size.y = 560; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; v.add_child(sc); var l := UI.col(8); UI.grow(l); sc.add_child(l); var on := Shooter.mine_on(); var own := SMap.list(SMap.DIR)
	if own.is_empty(): l.add_child(UI.text(L.t("You have not saved a map yet.", "Du hast noch keine Karte gespeichert."), 22, UI.BROWN, 700))
	for f: String in own:
		var m: Dictionary = own[f]; var ok := SMap.make(m).modes(); var r := UI.row(8); l.add_child(r)
		r.add_child(UI.grow(UI.text((m.name if m.name else f) + "   " + ", ".join(ok.map(func(k: String) -> String: return L.p(SMap.MODES[k]))), 22, UI.DARK if ok else Color("#a33a22"), 800)))
		r.add_child(UI.button(L.t("Open", "Öffnen"), _load.bind(m, f), UI.GOLD, 18))
		var t := UI.button(L.t("on", "an") if f in on else L.t("off", "aus"), _flip.bind(f), UI.TEAL if f in on else Color("#d8c6a0"), 18); t.disabled = ok.is_empty(); r.add_child(t)
		var d := UI.button("✕", func() -> void: pass, UI.BROWN, 18); r.add_child(d)
		d.pressed.connect(func() -> void:
			if d.text == "✕": d.text = L.t("Really delete?", "Wirklich löschen?")
			else: DirAccess.remove_absolute(SMap.DIR + f); _maps())
	l.add_child(UI.text(L.t("Built-in maps (opens a copy)", "Mitgelieferte Karten (öffnet eine Kopie)"), 24, UI.DARK, 900)); var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); l.add_child(g); var b := SMap.list("res://maps")
	for f: String in b: g.add_child(UI.button(b[f].name, _load.bind(b[f], ""), Color("#d8c6a0"), 19))
func _flip(f: String) -> void:
	var on := Shooter.mine_on()
	if f in on: on.erase(f)
	else: on.append(f)
	_write(SMap.DIR + "_on.json", JSON.stringify(on)); _maps()
func _load(m: Dictionary, f: String) -> void:
	_keep(); map = SMap.clean(m); map.erase("for"); file = f; future.clear()
	if f == "": map.name = (map.name + " 2").left(24)
	_close(); _after(); _palette()

func _share() -> void:
	var v := _open(L.t("Share", "Teilen"), 1000); var code := SMap.to_code(SMap.clean(map))
	v.add_child(UI.wrap(UI.text(L.t("Your map as text. Send it to friends, they paste it here.", "Deine Karte als Text. Schick ihn Freunden, sie fügen ihn hier ein."), 22, UI.BROWN, 700), 920))
	var r := UI.row(); var e := UI.edit(code, "", 60000); e.editable = false; e.add_theme_stylebox_override("read_only", e.get_theme_stylebox("normal")); e.add_theme_color_override("font_uneditable_color", UI.DARK); r.add_child(UI.grow(e)); r.add_child(UI.button(L.t("Copy", "Kopieren"), func() -> void: DisplayServer.clipboard_set(code); say(["Copied.", "Kopiert."]), UI.ORANGE, 22)); v.add_child(r)
	v.add_child(UI.text(L.t("Paste a map", "Karte einfügen"), 26, UI.DARK, 900)); var r2 := UI.row(); var i := UI.edit("", "JJM1-…", 60000); r2.add_child(UI.grow(i)); v.add_child(r2)
	var take := func(t: String) -> void:
		var m := SMap.from_code(t)
		if m.is_empty(): say(["That is not a valid map.", "Das ist keine gültige Karte."])
		else: _load(m, "x"); file = ""
	r2.add_child(UI.button(L.t("From clipboard", "Aus der Zwischenablage"), func() -> void: i.text = DisplayServer.clipboard_get().left(60000); take.call(i.text), UI.GOLD, 20)); r2.add_child(UI.button(L.t("Open", "Öffnen"), func() -> void: take.call(i.text), UI.ORANGE, 22))

func _test() -> void:
	_check(); var ok := sm.modes()
	if ok.is_empty(): say(["The list on the right says what is missing.", "Rechts steht, was noch fehlt."]); return
	var v := _open(L.t("Test with bots", "Mit Bots testen"), 640); v.add_child(UI.text(L.t("Afterwards you are back here.", "Danach bist du wieder hier."), 21, UI.BROWN, 700))
	for m: String in ok: if Filter.cat.has(m): v.add_child(UI.button(L.p(SMap.MODES[m]), play.bind(m), UI.GOLD, 28))
func play(m: String) -> void:
	var g := Game.me
	while g.seats.size() < 6: g.add_bot()
	var why := Filter.check(Filter.cat[m], g.seats)
	if why: say(why); return
	draft = map; draft_file = file; g.opt["map"] = SMap.clean(map); g.set_meta("editor", true); g.start_single(m, "none")
