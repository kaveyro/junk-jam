class_name UI
# Building blocks of the interface: warm plastic, thick edges, 70s stripes.
const DARK := Color("#2b1d18")
const CREAM := Color("#f8ebcf")
const ORANGE := Color("#ef6a2f")
const GOLD := Color("#f2b134")
const TEAL := Color("#1f8a83")
const BROWN := Color("#4a3128")
static var _f := {}

static func font(w: int) -> FontVariation:
	if not _f.has(w): var v := FontVariation.new(); v.base_font = load("res://assets/nunito.woff2"); v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}; _f[w] = v
	return _f[w]

static func sty(c: Color, r := 16, pad := 16, edge := 0, ec := DARK) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); s.set_content_margin_all(pad); s.corner_detail = 10
	if edge: s.border_width_bottom = edge; s.border_color = ec
	return s

static func panel(c := CREAM, r := 20, pad := 24, edge := 8) -> PanelContainer:
	var p := PanelContainer.new(); var s := sty(c, r, pad, edge, c.darkened(.28)); s.shadow_color = Color(0, 0, 0, .28); s.shadow_size = 16; s.shadow_offset = Vector2(0, 8)
	p.add_theme_stylebox_override("panel", s); return p

static func text(t: String, size := 26, c := DARK, w := 800, center := false) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_override("font", font(w)); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c)
	if center: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func outline(l: Label, n := 10, c := DARK) -> Label: l.add_theme_constant_override("outline_size", n); l.add_theme_color_override("font_outline_color", c); return l

static func wrap(l: Label, w: float) -> Label: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = w; return l

static func button(t: String, cb: Callable, c := GOLD, size := 26) -> Button:
	var b := Button.new(); b.text = t; b.add_theme_font_override("font", font(900)); b.add_theme_font_size_override("font_size", size)
	var fg := DARK if c.get_luminance() > .25 else CREAM
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(n, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, .45))
	for x in [["normal", c, 7], ["hover", c.lightened(.18), 7], ["pressed", c.darkened(.08), 2], ["disabled", c.lerp(Color("#8a7768"), .6), 7]]:
		var s := sty(x[1], 14, 13, x[2], (x[1] as Color).darkened(.35)); s.content_margin_left = 22; s.content_margin_right = 22
		if x[0] == "pressed": s.expand_margin_top = -5; s.content_margin_top = 18
		b.add_theme_stylebox_override(x[0], s)
	var fo := sty(Color(0, 0, 0, 0), 18, 0); fo.set_border_width_all(4); fo.border_color = CREAM if c != CREAM else ORANGE; fo.set_expand_margin_all(5); b.add_theme_stylebox_override("focus", fo)
	b.pressed.connect(func() -> void: Sfx.play("pop"); cb.call())
	b.focus_entered.connect(func() -> void: Sfx.play("tick", 1.0, -10))
	return b

static func row(gap := 12) -> HBoxContainer: var h := HBoxContainer.new(); h.add_theme_constant_override("separation", gap); return h
static func col(gap := 12) -> VBoxContainer: var h := VBoxContainer.new(); h.add_theme_constant_override("separation", gap); return h
static func grow(c: Control) -> Control: c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; return c
static func gap(h := 10.0, w := 0.0) -> Control: var c := Control.new(); c.custom_minimum_size = Vector2(w, h); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c

static func edit(t: String, hint: String, max_ := 24) -> LineEdit:
	var e := LineEdit.new(); e.text = t; e.placeholder_text = hint; e.max_length = max_; e.add_theme_font_override("font", font(800)); e.add_theme_font_size_override("font_size", 26)
	e.add_theme_color_override("font_color", DARK); e.add_theme_color_override("font_placeholder_color", Color(DARK, .45)); e.add_theme_color_override("caret_color", DARK)
	var s := sty(Color("#fffaf0"), 12, 12); s.set_border_width_all(3); s.border_color = Color("#b9a176"); e.add_theme_stylebox_override("normal", s)
	var f := s.duplicate() as StyleBoxFlat; f.border_color = ORANGE; e.add_theme_stylebox_override("focus", f)
	return e

static func ignore(n: Node) -> void:        # pure display must not catch the mouse
	if n is Control: n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children(): ignore(c)

static func bounce(c: Control, from := .6, t := .35) -> void:
	c.pivot_offset = c.size / 2; c.scale = Vector2.ONE * from
	c.create_tween().tween_property(c, "scale", Vector2.ONE, t).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
static func focus(c: Control) -> void: (func() -> void: if is_instance_valid(c) and c.is_inside_tree(): c.grab_focus()).call_deferred()
