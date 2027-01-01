class_name Talk extends Module
# Kit for writing, drawing, guessing, voting: a small TV stage. The old game console is the host, every player stands behind a desk with a lamp.
# Runs in steps; every step has a clock and ends early once all have answered. First step is always "hello", then next("hello") starts the game.
const DIRS := [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]                 # order of all four-way answers
const FOUR := [Color("#4f9bf0"), Color("#f7c325"), Color("#f0604f"), Color("#4fbe66")]
const PAPER := Color("#fffaf0")
const GOOD := Color("#7fd08a")
const BAD := Color("#e6b7a0")
const MUTE := Color("#d3c4a6")
static var _files := {}
var step_ := ""
var pts := {}
var figs := {}
var desks := {}
var ui: CanvasLayer
var box: Control
var host: Host
var bubble: Label
var _n := 0
var _early := true
var _mood := {}
var _tell := []
var _arm := {}
var _push := {}
# picture
var shown := {}                  # points as they are shown right now
var _clk := 0.0                  # seconds since the last page
var _open := false               # the surprise of this step is out
var _lit := []
var _said := ["", ""]
var _w := 1480.0

# --- run (host) ---
func start_talk(hello := 3.2) -> void:
	phased = true; if Game.testing and OS.get_cmdline_user_args().has("de"): L.de = true
	for i in ids: pts[i] = 0
	K = {"ph": "", "pts": {}, "sn": 0}; S = {"w": [], "ok": []}; quip("hello"); begin("hello", hello, false)
func begin(s: String, secs: float, early := true, rv := 0.0) -> void:       # next step; rv = seconds until points, moods and the late comment appear
	step_ = s; limit = time + secs; _early = early; K["ph"] = s; K["pts"] = pts.duplicate(); K["n"] = _n; K["rv"] = rv; K["mood"] = _mood; _mood = {}; K["tell"] = _tell; _tell = []
	K["as"] = ids.filter(func(i: int) -> bool: return asked(i) and not Game.me.forms[i].get("keep", false)); _n += 1; touch()
func next(_s: String) -> void: pass                              # the step is over
func tick(_dt: float) -> void:
	S.w = ids.filter(func(i: int) -> bool: return asked(i) and not Game.me.forms[i].get("keep", false)); S.ok = lit()
	if _early and S.w.is_empty() and not ids.any(asked) and left() > .7: limit = time + .7
	if time >= limit: Game.me.take_drafts(); Game.me.unask(); next(step_)
func lit() -> Array: return K.as.filter(func(i: int) -> bool: return not i in S.w)      # whose lamp is on
func score(i: int, n: int) -> void: pts[i] += n
func cheer(good: Array, bad := []) -> void:                       # faces of the next step, once the surprise is out
	for i in bad: _mood[i] = "sad"
	for i in good: _mood[i] = "cheer"
func say(t: Array) -> void: K["say"] = t; K["sn"] = K.get("sn", 0) + 1      # the host talks now …
func tell(t: Array) -> void: _tell = t                                        # … or right after the surprise
static func line(key: String, who_ := 0, r: RandomNumberGenerator = null) -> Array:
	var a: Array = dict("host").get(key, [["…", "…"]]); var t: Array = a[(r.randi() if r else randi()) % a.size()]
	return t.map(func(x: String) -> String: return x.replace("%s", Game.me.nm(who_)))
func quip(key: String, who_ := 0) -> void: say(line(key, who_, rng))
func quip_late(key: String, who_ := 0) -> void: tell(line(key, who_, rng))
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func leader() -> int:
	var b: int = ids[0]
	for i in ids: if pts[i] > pts[b]: b = i
	return b
func chip(id: int) -> String: return str(shown.get(id, 0))

func flick(id: int) -> int:                # 0 left, 1 up, 2 right, 3 down: once per push of the stick
	var m := pad(id).move
	if m.length() < .4: _arm[id] = true
	elif m.length() > .6 and _arm.get(id, false): _arm[id] = false; return (0 if m.x < 0 else 2) if absf(m.x) > absf(m.y) else 1 if m.y < 0 else 3
	return -1
func bot_push(id: int, p: Pad, dt: float, d := -1) -> bool:        # bots flick too; true = the hand is free again
	var q: Array = _push.get(id, [-1, 0.0]); q[1] -= dt; _push[id] = q
	p.move = DIRS[q[0]] if q[1] > .09 and q[0] >= 0 else Vector2.ZERO
	if q[1] <= 0 and d >= 0: q[0] = d; q[1] = .2; return true
	return q[1] <= 0

# --- data ---
static func file(n: String) -> Variant:
	if not _files.has(n): _files[n] = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % n))
	return _files[n]
static func data(n: String) -> Array: var x: Variant = file(n); return x if x is Array else []
static func dict(n: String) -> Dictionary: var x: Variant = file(n); return x if x is Dictionary else {}
func shuffled(a: Array) -> Array:
	a = a.duplicate()
	for i in range(a.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var x: Variant = a[i]; a[i] = a[j]; a[j] = x
	return a
func deck(n: String, count: int) -> Array:       # that many fresh ones, and remember them
	var all := data(n); var used: Dictionary = _files.get_or_add("used", {}).get_or_add(n, {}); var groups := {}
	for k in all.size(): groups.get_or_add(used.get(k, 0), []).append(k)
	var keys := groups.keys(); keys.sort(); var o := []
	for k in keys: o.append_array(shuffled(groups[k]))
	o = o.slice(0, count)
	for k in o: used[k] = used.get(k, 0) + 1
	return o.map(func(k: int) -> Variant: return all[k])
static func norm(s: String) -> String:
	s = s.to_lower().strip_edges()
	for x in [["ä", "a"], ["ö", "o"], ["ü", "u"], ["ae", "a"], ["oe", "o"], ["ue", "u"], ["ß", "ss"], ["é", "e"]]: s = s.replace(x[0], x[1])
	var o := ""
	for c in s: if c >= "a" and c <= "z" or c >= "0" and c <= "9": o += c
	for a in ["the", "an", "a", "der", "die", "das", "den", "dem", "einen", "einem", "einer", "eine", "ein"]: if s.begins_with(a + " ") and o.length() > a.length() + 2: o = o.substr(a.length()); break
	return o
static func same(a: String, pair: Array) -> bool: var x := norm(a); return x != "" and pair.any(func(p: Variant) -> bool: return p != null and norm(str(p)) == x)
static func close(a: String, pair: Array) -> bool:       # one letter off
	var x := norm(a)
	return x.length() > 3 and pair.any(func(p: Variant) -> bool: return far(x, norm(str(p))) == 1)
static func far(a: String, b: String) -> int:
	if absi(a.length() - b.length()) > 1: return 9
	var row := range(b.length() + 1)
	for i in a.length():
		var last := row.duplicate(); row[0] = i + 1
		for j in b.length(): row[j + 1] = mini(mini(row[j], last[j + 1]) + 1, last[j] + int(a[i] != b[j]))
	return row[-1]

# --- stage ---
func build() -> void: stage(Color(info.color)); make_ui()
func stage(c: Color) -> void:
	Make.world(self, c.darkened(.35), c.lightened(.35)); camera(Vector3(0, 4.95, 14), Vector3(0, 3.55, 0), 33.4)
	Make.box(self, Vector3(40, 1, 12), Color("#8a4e2b"), Vector3(0, -.5, -1), .1, .7)
	for i in 9: Make.box(self, Vector3(.05, .02, 7.5), Color("#6d3b20"), Vector3(i * 2.4 - 9.6, .01, 0), .01, .8)
	Make.box(self, Vector3(26, 20, .4), c.darkened(.5), Vector3(0, 8, -4.6), .05, .9)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Make.tube(.42, .5, 14, 14); mm.instance_count = 34         # curtain
	for i in 34: mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(1, 1, .8)), Vector3((i - 16.5) * .74, 8.6, -4 - (i % 2) * .22)))
	var cu := MultiMeshInstance3D.new(); cu.multimesh = mm; cu.material_override = Make.mat(c.darkened(.16), .85); add_child(cu)
	for i in 3: Make.box(self, Vector3(26, .42, .2), [UI.ORANGE, UI.GOLD, UI.TEAL][i], Vector3(0, 1.25 - i * .46, -3.3), .05)
	for k in 2:                            # light bulbs that take turns
		var b := MultiMesh.new(); b.transform_format = MultiMesh.TRANSFORM_3D; b.mesh = Make.ball(.11); b.instance_count = 13
		for i in 13: b.set_instance_transform(i, Transform3D(Basis(), Vector3((i * 2 + k - 12.5) * .62, .18, 3.35)))
		var n := MultiMeshInstance3D.new(); n.multimesh = b; n.material_override = StandardMaterial3D.new(); n.material_override.emission_enabled = true; n.name = "bulbs%d" % k; add_child(n)
	Make.box(self, Vector3(26, .16, .3), UI.GOLD, Vector3(0, .06, 3.4), .05)
	host = Host.new(); host.position = Vector3(-6.05, 0, .9); host.rotation.y = .3; add_child(host)
	var step := minf(2.0, 11.3 / ids.size()); var mid := 1.2
	for k in ids.size():
		var i: int = ids[k]; var col: Color = Game.me.color(i) if team.is_empty() else Game.TEAMS[team[i]]; var x := mid + (k - (ids.size() - 1) / 2.0) * step
		var d := Node3D.new(); d.position = Vector3(x, 0, 1.5); add_child(d); var dw := step - .14
		Make.box(d, Vector3(dw, .92, .7), col, Vector3(0, .46, 0), .1); Make.box(d, Vector3(dw + .06, .12, .84), col.darkened(.35), Vector3(0, .95, 0), .05); Make.box(d, Vector3(dw - .16, .62, .06), Color("#fff3d6"), Vector3(0, .47, .35), .03)
		var nm := Game.me.nm(i); var na := Make.label(d, nm, Vector3(0, .63, .4), 60, UI.BROWN, false); na.outline_size = 0; na.pixel_size = minf(.0036, (dw - .24) / (nm.length() * 36.0))
		var po := Make.label(d, "0", Vector3(0, .37, .4), 90, UI.DARK, false); po.outline_size = 0; po.pixel_size = .0034; po.font = UI.font(1000)
		var la := Make.add(d, Make.ball(.13), Make.mat(Color("#7a6a5c")), Vector3(dw / 2 - .2, 1.04, .12)); Make.add(d, Make.tube(.16, .16, .06), Make.mat(UI.DARK), Vector3(dw / 2 - .2, 1.02, .12))
		var f := Fig.of(i, team.get(i, -1), false); f.position = Vector3(x, .5, .7); f.scale = Vector3.ONE * minf(1.0, step / 1.62); add_child(f); figs[i] = f
		desks[i] = {"node": d, "pts": po, "lamp": la, "at": Vector3(x, 1.7, .9)}; shown[i] = 0
func make_ui() -> void:
	ui = CanvasLayer.new(); ui.layer = 5; add_child(ui)
	var p := UI.panel(PAPER, 20, 16, 7); p.name = "bubble"; ui.add_child(p); p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); p.grow_vertical = Control.GROW_DIRECTION_BEGIN; p.offset_left = -942; p.offset_right = -636; p.offset_bottom = -396; p.offset_top = -396
	bubble = UI.wrap(UI.text("", 25, UI.DARK, 800), 270); p.add_child(bubble); p.visible = false; p.draw.connect(func() -> void: var s := p.size; p.draw_colored_polygon(PackedVector2Array([Vector2(96, s.y - 8), Vector2(150, s.y - 8), Vector2(118, s.y + 26)]), PAPER)); UI.ignore(p)

func speak(t: Variant) -> void:
	if not bubble: return
	bubble.text = L.p(t); bubble.visible_ratio = 0; var p: Control = bubble.get_parent(); p.visible = bubble.text != ""; p.size.y = 0; host.talk = clampf(bubble.text.length() * .036, .5, 3.2)
	if p.visible: p.pivot_offset = Vector2(120, p.size.y); p.scale = Vector2(.7, .7); p.create_tween().tween_property(p, "scale", Vector2.ONE, .25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func view(dt: float) -> void:
	_clk += dt
	if not _open and _clk >= K.get("rv", 0.0): open_up()
	if bubble and bubble.visible_ratio < 1:
		var was := bubble.visible_characters; bubble.visible_ratio = minf(1, bubble.visible_ratio + dt * 28.0 / maxf(6, bubble.text.length()))
		if bubble.visible_characters / 3 != was / 3: Sfx.play("beep", 1.5 + randf() * .9, -20)
	var play: bool = Game.me.flow.phase == "play"; var ok: Array = S.get("ok", []); var t := Time.get_ticks_msec() / 1000.0
	for i in desks:
		var d: Dictionary = desks[i]; var on: bool = i in ok
		if on != (i in _lit):
			d.lamp.material_override = Make.mat(Color("#ffd23e"), .3, 1.6) if on else Make.mat(Color("#7a6a5c"))
			if on: _lit.append(i); Sfx.play("pop", 1.0 + ids.find(i) * .07); figs[i].act("jump")
			else: _lit.erase(i)
		var pr: int = S.get("pr", {}).get(i, 0)          # little steps on the way to an answer
		if pr or d.has("dots"):
			if not d.has("dots"): d["dots"] = range(6).map(func(k: int) -> MeshInstance3D: return Make.add(d.node, Make.ball(.075), Make.mat(Color("#ffd23e"), .3, 1.2), Vector3((k - 2.5) * .17 - .06, 1.06, .3)))
			for k in 6: d.dots[k].visible = k < pr
			if pr > get_meta("pr%d" % i, 0): figs[i].act("jump"); Sfx.play("tick", 1.0 + pr * .15)
			set_meta("pr%d" % i, pr)
		var want: int = K.pts.get(i, 0) if _open else shown[i]
		if shown[i] != want: shown[i] = int(move_toward(shown[i], want, maxf(1, absf(want - shown[i]) * 9 * dt))); d.pts.text = str(shown[i])
		if play: figs[i].mood = K.get("mood", {}).get(i, "") if _open else ""
	for k in 2:
		var b := get_node_or_null("bulbs%d" % k) as MultiMeshInstance3D
		if b: var m: StandardMaterial3D = b.material_override; var e := .5 + .5 * sin(t * (9.0 if host and host.talk > 0 else 3.0) + k * PI); m.albedo_color = Color("#ffcf5a").darkened(.45 * (1 - e)); m.emission = Color("#ffb52e"); m.emission_energy_multiplier = e * 1.3
func open_up() -> void:                    # the surprise is out
	_open = true
	if K.get("tell"): speak(K.tell)
	for i in desks:
		var plus: int = K.pts.get(i, 0) - shown[i]
		if plus > 0: float_up(desks[i].at, "+%d" % plus)
	on_open()
func on_open() -> void: pass
func float_up(at: Vector3, t: String, c := Color("#ffe27a"), size := 46) -> void:       # flat, so that the board cannot hide it
	if DisplayServer.get_name() == "headless": return
	var l := UI.outline(UI.text(t, size, c, 1000, true), 16); ui.add_child(l); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.position = cam.unproject_position(at) - Vector2(100, 20); l.size.x = 200
	var tw := l.create_tween(); tw.tween_property(l, "position:y", l.position.y - 74, .9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); tw.tween_property(l, "modulate:a", 0.0, .35); tw.tween_callback(l.queue_free)

# --- page: everything flat, new with every step ---
func on_key(_x: String) -> void:
	if not ui: return
	if box: box.queue_free()
	box = Control.new(); box.set_anchors_preset(Control.PRESET_FULL_RECT); ui.add_child(box); ui.move_child(box, 0); _clk = 0; _open = false
	if K.get("sn", 0) != get_meta("sn", -1): set_meta("sn", K.get("sn", 0)); speak(K.get("say", ""))
	if K.ph == "hello": hello()
	elif K.ph != "": page()
	UI.ignore(box)
func page() -> void: pass
func hello() -> void: var v := sheet(1100); title(v, L.p(info.name), 92, UI.ORANGE); title(v, L.p(info.tag), 36, UI.BROWN)
func late(t: float, f: Callable) -> void: var tw := box.create_tween(); tw.tween_interval(maxf(.01, t)); tw.tween_callback(f)       # dies with the page
func pop_in(c: Control, t: float, s := "pop", pitch := 1.0) -> void:       # appears after t seconds
	c.modulate.a = 0; late(t, func() -> void: if is_instance_valid(c): c.modulate.a = 1; UI.bounce(c, .55, .3); if s: Sfx.play(s, pitch))
func drum(secs: float) -> void:            # drum roll until the surprise
	var t := 0.0
	while t < secs - .12: late(t, func() -> void: Sfx.play("step", 1.5, -9)); t += lerpf(.17, .075, t / secs)
func sheet(w := 1480.0, y := 90.0, bottom := 366.0) -> VBoxContainer:       # the board in the middle (bottom 215 = down to the desks); whatever does not fit is scaled down
	_w = w; var c := Control.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); c.anchor_left = .5; c.anchor_right = .5; c.offset_left = -610; c.offset_right = 946; c.offset_top = y; c.offset_bottom = -bottom; box.add_child(c)
	var p := UI.panel(UI.CREAM, 26, 28, 10); p.custom_minimum_size.x = w; c.add_child(p); var v := UI.col(14); p.add_child(v)
	var fit := func() -> void:
		var m := p.get_combined_minimum_size(); var k := minf(1, c.size.y / maxf(1, m.y)); p.size = m; p.scale = Vector2.ONE * k; p.position = (c.size - m * k) / 2
	p.minimum_size_changed.connect(fit); c.resized.connect(fit); fit.call_deferred()
	return v
func top_(t: String, size := 46, c := UI.DARK, w := 1200.0) -> Label: return title(sheet(w, 84, 862), t, size, c)      # small board above, the stage below stays free
func at_(p: Vector3, w := 260.0) -> VBoxContainer:           # a little column of things over a place of the stage
	var v := UI.col(4); box.add_child(v); v.custom_minimum_size.x = w; v.alignment = BoxContainer.ALIGNMENT_END; v.grow_vertical = Control.GROW_DIRECTION_BEGIN; v.position = cam.unproject_position(p) - Vector2(w / 2, 0); return v
func shelf(y := 2.35, w := 11.4, c := Color("#b5753f")) -> void:      # ledge behind the players for games that need a stage
	Make.box(self, Vector3(w, .3, 2.6), c, Vector3(1.2, y - .15, -1.7), .08); Make.box(self, Vector3(w + .1, .12, .1), UI.GOLD, Vector3(1.2, y - .12, -.38), .03); Make.box(self, Vector3(w - .4, y, 2.2), c.darkened(.45), Vector3(1.2, y / 2 - .2, -1.8), .05)
func title(v: Control, t: String, size := 0, c := UI.DARK) -> Label: var l := UI.wrap(UI.text(t, size if size else 54 if t.length() < 60 else 42 if t.length() < 110 else 35, c, 900, true), _w - 80); v.add_child(l); return l
func small_(v: Control, t: String, size := 27, c := UI.BROWN) -> Label: var l := UI.wrap(UI.text(t, size, c, 700, true), _w - 80); v.add_child(l); return l
static func ink(c: Color) -> Color: return UI.DARK if c.get_luminance() > .2 else UI.CREAM
func who(v: Control, a: Array, size := 24, t := -1.0) -> HFlowContainer:           # row of names, one after the other from t
	var r := HFlowContainer.new(); r.alignment = FlowContainer.ALIGNMENT_CENTER; r.add_theme_constant_override("h_separation", 7); r.add_theme_constant_override("v_separation", 6)
	for i in a:
		var c := Game.me.color(i); var p := UI.panel(c, 10, 5, 0); (p.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 0; p.add_child(UI.text(" %s " % Game.me.nm(i), size, ink(c), 900)); r.add_child(p)
		if t >= 0: pop_in(p, t, "pop", 1 + a.find(i) * .1); t += .13
	v.add_child(r); return r
func card(to: Control, t: String, c: Color, size := 30, w := 0.0, dir := -1) -> VBoxContainer:
	var p := UI.panel(c, 16, 14, 6); (p.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 5; p.custom_minimum_size.x = w; var v := UI.col(6); v.alignment = BoxContainer.ALIGNMENT_CENTER; p.add_child(v); to.add_child(p)
	var l := UI.wrap(UI.text(t, size if t.length() < 34 else int(size * .85), ink(c), 900, true), maxf(120, w - 40 - (52 if dir >= 0 else 0))); l.name = "text"
	if dir < 0: v.add_child(l)
	else: var r := UI.row(10); r.alignment = BoxContainer.ALIGNMENT_CENTER; r.add_child(Arrow.of(dir, size + 6, ink(c))); r.add_child(l); v.add_child(r)
	return v
func paint_card(v: VBoxContainer, c: Color) -> void: var s := UI.sty(c, 16, 14, 6, c.darkened(.28)); v.get_parent().add_theme_stylebox_override("panel", s)
func grid(v: Control, n := 3) -> GridContainer: var g := GridContainer.new(); g.columns = n; g.add_theme_constant_override("h_separation", 14); g.add_theme_constant_override("v_separation", 14); g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(g); return g
func four(v: Control, o: Array, w := 560.0, size := 36) -> Array:       # up to four answers, lying where the stick has to go
	var a := [null, null, null, null]; var rows := [UI.row(16), UI.row(200 if o.size() == 4 else 60), UI.row(16)]
	for r: HBoxContainer in rows: r.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(r)
	for i in [1, 0, 2, 3]: if i < o.size(): a[i] = card(rows[[1, 0, 1, 2][i]], L.p(o[i]), FOUR[i], size, w, i)
	return a.slice(0, o.size())
func picture(v: Control, strokes: Array, h := 560.0) -> Paint:
	var p := Paint.new(); p.custom_minimum_size = Vector2(h * 4 / 3, h); p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(p); p.show_strokes(strokes)
	if strokes.is_empty() and K.ph != "draw": var l := UI.wrap(UI.text(L.t("Nothing was drawn here. Make something up!", "Hier wurde nichts gemalt. Denk dir etwas aus!"), int(h / 13), Color(UI.BROWN, .6), 800, true), h); l.set_anchors_preset(Control.PRESET_FULL_RECT); l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; p.add_child(l)
	return p

class Arrow extends Control:               # the font has no arrows
	var d := 0
	var c := Color.WHITE
	static func of(dir: int, s: float, col: Color) -> Arrow: var a := Arrow.new(); a.d = dir; a.c = col; a.custom_minimum_size = Vector2(s, s); a.size_flags_vertical = Control.SIZE_SHRINK_CENTER; return a
	func _draw() -> void:
		var m := size / 2; var u: Vector2 = [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN][d] * minf(size.x, size.y) * .42; var s := u.orthogonal()
		draw_colored_polygon(PackedVector2Array([m + u, m - u * .75 + s, m - u * .75 - s]), c); draw_polyline(PackedVector2Array([m + u, m - u * .75 + s, m - u * .75 - s, m + u]), c, 4, true)

class Host extends Node3D:                 # the old game console: joysticks for eyes, the slot is the mouth
	var talk := 0.0
	var look := Vector2.ZERO
	var _t := 0.0
	var _next := 1.0
	var body: Node3D
	var mouth: MeshInstance3D
	var tongue: MeshInstance3D
	var eyes := []
	var lids := []
	var hands := []
	func _ready() -> void:
		body = Node3D.new(); add_child(body); var cream := Color("#efe0bf"); var brown := Color("#5c3b2a")
		Make.box(body, Vector3(2.3, 1.5, 1.5), cream, Vector3(0, .95, 0), .3); Make.box(body, Vector3(2.36, .34, 1.56), brown, Vector3(0, .36, 0), .14, .6)
		for i in 4: Make.box(body, Vector3(.13, 1.52, 1.53), [Color("#8c3f22"), UI.ORANGE, UI.GOLD, UI.TEAL][i], Vector3(-.98 + i * .15, .95, 0), .1)
		Make.box(body, Vector3(1.24, .56, .1), brown, Vector3(.28, .9, .74), .2); mouth = Make.box(body, Vector3(1.08, .42, .1), Color("#1c100c"), Vector3(.28, .9, .78), .16); tongue = Make.add(body, Make.ball(.2), Make.mat(Color("#f0604f")), Vector3(.34, .8, .8), Vector3(1.4, .5, .4))
		Make.add(body, Make.ball(.07), Make.mat(Color("#ff4a2a"), .3, 2.2), Vector3(.98, 1.42, .74))
		var cart := Make.box(body, Vector3(1.1, .5, .34), Color("#4c4a52"), Vector3(.3, 1.86, -.3), .1); cart.rotation.z = -.07; Make.box(cart, Vector3(.86, .26, .04), UI.GOLD, Vector3(0, .04, .17), .02)
		for s: float in [-1.0, 1.0]:
			Make.add(body, Make.tube(.2, .24, .1), Make.mat(Color("#2b1d18")), Vector3(.28 + s * .42, 1.7, .36)); var e := Node3D.new(); e.position = Vector3(.28 + s * .42, 1.72, .36); body.add_child(e); eyes.append(e)
			Make.add(e, Make.tube(.05, .06, .4), Make.mat(Color("#2b1d18")), Vector3(0, .2, 0)); Make.add(e, Make.ball(.27), Make.mat(Color.WHITE, .2), Vector3(0, .5, 0)); Make.add(e, Make.ball(.13), Make.mat(Color("#1b1210"), .15), Vector3(-s * .03, .5, .18))
			var lid := Make.add(e, Make.ball(.285), Make.mat(cream), Vector3(0, .5, -.02)); lids.append(lid)
			hands.append(Make.add(self, Make.ball(.2), Make.mat(Color.WHITE), Vector3(s * 1.5, .9, .5)))
		for s: float in [-1.0, 1.0]: Make.add(body, Make.tube(.0, .17, .34, 4), Make.mat(Color("#d8392b")), Vector3(.28 + s * .17, .5, .84), Vector3(1, 1, .5), Vector3(0, 0, s * PI / 2))
		Make.add(body, Make.ball(.09), Make.mat(Color("#8c1f16")), Vector3(.28, .5, .88))
	func _process(dt: float) -> void:
		_t += dt; talk = maxf(0, talk - dt); _next -= dt; var on := talk > 0
		if _next < 0: _next = randf_range(.7, 2.4); look = Vector2(randf_range(-.1, .5), randf_range(-.12, .12))
		var o := (.45 + .55 * absf(sin(_t * 17) * sin(_t * 7.3))) if on else .16
		mouth.scale.y = lerpf(mouth.scale.y, o, 1 - exp(-30 * dt)); tongue.scale.y = .5 * mouth.scale.y; tongue.position.y = .9 - .14 * mouth.scale.y
		body.rotation.z = sin(_t * 1.7) * .02 + (sin(_t * 11) * .03 if on else 0.0); body.position.y = absf(sin(_t * 8.5)) * .08 if on else 0.0
		for i in 2:
			var e: Node3D = eyes[i]; e.rotation = e.rotation.lerp(Vector3(look.y, 0, -look.x * .6 + sin(_t * 9 + i * 2) * (.16 if on else .03)), 1 - exp(-9 * dt)); e.rotation.y = look.x * 1.2
			var shut := fmod(_t + 1.0, 3.7) < .12; lids[i].position.z = -.02 + (.05 if shut else -.03); lids[i].rotation.x = 0; lids[i].scale = Vector3.ONE * (1.03 if shut else .9)
			var s := -1.0 if i == 0 else 1.0; hands[i].position = hands[i].position.lerp(Vector3(s * 1.5, .75 + (absf(sin(_t * 6 + i * 1.4)) * .7 if on else sin(_t * 2 + i) * .05), .55 + (.3 if on else 0.0)), 1 - exp(-12 * dt))
