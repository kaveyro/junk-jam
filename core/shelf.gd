class_name Shelf extends VBoxContainer
# The shelf with all cartridges: pick one (single game) or decide which ones may come up (mixtape, board game).
const GENRES := ["", "arena", "fight", "shooter", "sport", "race", "quick", "brain", "draw", "bluff"]
static var genre := ""
static var fit := false
static var scroll_to := 0
var mode := "mix"
var hud: Hud
var g: Game
var grid: GridContainer
var scroll: ScrollContainer
var count: Label
var go: Button
var chips := {}
var cards := {}

static func make(h: Hud, m: String) -> Shelf: var s := Shelf.new(); s.hud = h; s.g = h.g; s.mode = m; s.add_theme_constant_override("separation", 14); s._make(); return s

func seats() -> Array:
	var a := g.seats.duplicate()
	while a.size() < 2: a.append({"id": -a.size(), "kind": "bot", "peer": 1, "name": "", "col": 0})      # bots fill up
	return a

func _make() -> void:
	var r := UI.row(8); add_child(r)
	for k: String in GENRES:
		var b := UI.button(L.t("All", "Alle") if k.is_empty() else Hud.genre(k), func() -> void: genre = k; scroll_to = 0; _fill(), Color("#e2d2ae"), 20)
		slim(b, 9); chips[k] = b; r.add_child(b)
	r.add_child(UI.grow(UI.gap(1)))
	var f := UI.button("", func() -> void: fit = not fit; _fill(), Color("#e2d2ae"), 20); slim(f, 9); chips["fit"] = f; r.add_child(f)
	scroll = ScrollContainer.new(); scroll.custom_minimum_size = Vector2(1640, 610); scroll.follow_focus = true; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; scroll.scroll_deadzone = 8; add_child(scroll)
	var m := MarginContainer.new(); for s in ["left", "right", "top", "bottom"]: m.add_theme_constant_override("margin_" + s, 8)
	scroll.add_child(m); grid = GridContainer.new(); grid.columns = 5; grid.add_theme_constant_override("h_separation", 18); grid.add_theme_constant_override("v_separation", 18); m.add_child(grid)
	_fill()

static func slim(b: Button, p: int) -> void:
	for st in ["normal", "hover", "pressed", "disabled"]: var s := b.get_theme_stylebox(st) as StyleBoxFlat; s.set_content_margin_all(p); s.content_margin_left = p * 1.8; s.content_margin_right = p * 1.8
static func tint(b: Button, c: Color) -> void:
	for x in [["normal", c], ["hover", c.lightened(.15)], ["pressed", c.darkened(.1)]]: var s := b.get_theme_stylebox(x[0]) as StyleBoxFlat; s.bg_color = x[1]; s.border_color = c.darkened(.35)

func _fill() -> void:
	for k in chips: if k != "fit": tint(chips[k], UI.ORANGE if k == genre else Color("#e2d2ae"))
	chips.fit.text = L.t("Only what fits now", "Nur was gerade passt"); tint(chips.fit, UI.TEAL if fit else Color("#e2d2ae"))
	for c in grid.get_children(): grid.remove_child(c); c.queue_free()
	cards.clear(); var who := seats(); var ids: Array = Filter.cat.keys().filter(func(id: String) -> bool: return (genre.is_empty() or Filter.cat[id].genre == genre) and (not fit or Filter.check(Filter.cat[id], who).is_empty()))
	ids.sort_custom(func(a: String, b: String) -> bool: return L.p(Filter.cat[a].name).naturalnocasecmp_to(L.p(Filter.cat[b].name)) < 0)
	for id: String in ids: grid.add_child(_card(id, Filter.check(Filter.cat[id], who)))
	_count(); scroll.set_deferred("scroll_vertical", scroll_to)

func _card(id: String, why: Array) -> Button:
	var m: Dictionary = Filter.cat[id]; var c := Color(m.color); var b := UI.button("", func() -> void: _pick(id), Color("#fffaf0"), 20); b.custom_minimum_size = Vector2(304, 232); b.clip_contents = true; b.disabled = mode == "single" and not why.is_empty()
	b.tooltip_text = L.p(m.tag); slim(b, 0); var v := UI.col(0); v.set_anchors_preset(Control.PRESET_FULL_RECT); v.offset_left = 7; v.offset_right = -7; v.offset_top = 7; v.offset_bottom = -12; b.add_child(v)
	var pic := Panel.new(); pic.custom_minimum_size.y = 150; pic.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW; pic.add_theme_stylebox_override("panel", UI.sty(c, 10, 0)); v.add_child(pic)
	var path := "res://assets/thumbs/%s.jpg" % id
	if ResourceLoader.exists(path): var t := TextureRect.new(); t.texture = load(path); t.set_anchors_preset(Control.PRESET_FULL_RECT); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; pic.add_child(t)
	var tg := UI.panel(c, 7, 4, 0); tg.position = Vector2(8, 8); (tg.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 0; (tg.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left = 9; (tg.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_right = 9; tg.add_child(UI.text(Hud.genre(m.genre), 15, UI.DARK if c.get_luminance() > .2 else UI.CREAM, 900)); pic.add_child(tg)
	var n := UI.text(L.p(m.name), 23, UI.DARK, 950); n.clip_text = true; n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; v.add_child(UI.gap(4)); v.add_child(n)
	var sub := UI.text(L.p(why) if why else {"short": L.t("short", "kurz"), "mid": L.t("medium", "mittel"), "large": L.t("long, double coins", "lang, doppelte Münzen")}[m.length] + "  ·  %d–%d" % m.seats, 16, Color("#a33a22") if why else UI.BROWN, 750); sub.clip_text = true; sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; v.add_child(sub)
	var x := UI.text("✕", 120, Color("#a33a22"), 1000, true); x.set_anchors_preset(Control.PRESET_FULL_RECT); x.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; UI.outline(x, 22, UI.CREAM); pic.add_child(x); UI.ignore(v); cards[id] = [b, pic, x, why]; _look(id); return b

func _look(id: String) -> void:
	var off: bool = mode != "single" and g.opt.off.has(id); var c: Array = cards[id]
	c[2].visible = off; c[0].modulate = Color(1, 1, 1, .5) if off or not c[3].is_empty() else Color.WHITE

func _pick(id: String) -> void:
	scroll_to = scroll.scroll_vertical
	if mode == "single":
		while g.seats.size() < maxi(2, Filter.cat[id].seats[0]): g.add_bot()
		var k: Array = Filter.cat[id].get("cross", []); g.start_single(id, k.pick_random() if g.opt.cross and k and randf() < .4 else "none"); return
	if g.opt.off.has(id): g.opt.off.erase(id)
	else: g.opt.off.append(id)
	Cfg.d.off = g.opt.off; Cfg.save(); _look(id); _count()

func all(on: bool) -> void:                # everything that is shown right now
	for id in cards:
		if on: g.opt.off.erase(id)
		elif not g.opt.off.has(id): g.opt.off.append(id)
		_look(id)
	Cfg.d.off = g.opt.off; Cfg.save(); _count()

func _count() -> void:
	var n := Filter.fits(seats(), g.opt if mode != "single" else {}).size()
	if count: count.text = L.t("%d players, %d games fit", "%d Spieler, %d Spiele passen") % [seats().size(), n]
	if go: go.disabled = n == 0
