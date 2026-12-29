class_name Paint extends Control
# Drawing sheet, 800 x 600 units. A drawing is a list of strokes: [colour, width, x, y, x, y, …]
const PAL := [Color("#2b1d18"), Color("#ee4b3a"), Color("#ff8a2a"), Color("#f7c325"), Color("#3fae55"), Color("#2f7fe0"), Color("#9a5be0"), Color("#a0673f"), Color("#fffaf0")]
var strokes: Array = []
var pen := 0
var thick := 9
var can_draw := false
var changed: Callable
var _line: Array = []

static func clean(v: Variant) -> Array:     # drawings come from other devices
	var a := []; var n := 0
	if v is Array:
		for s in v:
			if not s is Array or s.size() < 4 or s.size() % 2: continue
			var o := []
			for x in s: o.append(clampi(int(x), -60, 860) if x is float or x is int else 0)
			o[0] = clampi(o[0], 0, 8); o[1] = clampi(o[1], 3, 40); n += o.size(); a.append(o)
			if n > 9000: break
	return a

func _draw() -> void:
	var k := minf(size.x / 800, size.y / 600); var o := (size - Vector2(800, 600) * k) / 2
	var st := StyleBoxFlat.new(); st.bg_color = PAL[8]; st.set_corner_radius_all(int(18 * k)); draw_style_box(st, Rect2(o, Vector2(800, 600) * k))
	for s in strokes:
		var p := PackedVector2Array(); var w: float = s[1] * k
		for i in range(2, s.size() - 1, 2): p.append(o + Vector2(clampf(s[i], 0, 800), clampf(s[i + 1], 0, 600)) * k)
		if p.size() > 1: draw_polyline(p, PAL[s[0]], w, true)
		for q in p: draw_circle(q, w / 2, PAL[s[0]], true, -1, true)

func show_strokes(s: Array) -> void: strokes = s; queue_redraw()
func undo() -> void: strokes.pop_back(); _up()
func clear() -> void: strokes.clear(); _up()
func _up() -> void: queue_redraw(); if changed: changed.call()

func _gui_input(e: InputEvent) -> void:
	if not can_draw: return
	var k := minf(size.x / 800, size.y / 600); var o := (size - Vector2(800, 600) * k) / 2
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: var p: Vector2 = (e.position - o) / k; _line = [pen, 36 if pen == 8 else thick, int(p.x), int(p.y)]; strokes.append(_line)
		else: _line = []
		_up(); accept_event()
	elif e is InputEventMouseMotion and _line:
		var p: Vector2 = (e.position - o) / k; var n := _line.size()
		if p.distance_to(Vector2(_line[n - 2], _line[n - 1])) > 4: _line.append(int(p.x)); _line.append(int(p.y)); _up()

# ---------------------------------------------------------------- small pictures for flags: one byte per number, as text
static func pack(v: Variant) -> String:
	var a := clean(v); var n := 0
	for k in 7:                             # too long: leave out every other point
		n = 0
		for s in a: n += s.size() + 1
		if n <= 1900: break
		for i in a.size():
			var s: Array = a[i]; var o := s.slice(0, 4); var j := 6
			while j < s.size() - 2: o.append(s[j]); o.append(s[j + 1]); j += 4
			if s.size() > 4: o.append(s[-2]); o.append(s[-1])
			a[i] = o
	var b := PackedByteArray()
	for s in a:
		if b.size() + mini(s.size(), 480) > 1950: break
		var c := mini((s.size() - 2) / 2, 240); b.append(s[0]); b.append(s[1]); b.append(c)
		for i in c * 2: b.append(clampi(s[2 + i] / 4, 0, 200))
	return Marshalls.raw_to_base64(b) if b else ""

static func unpack(t: String) -> Array:
	var a := []
	if t.length() % 4 or not ("a" + t.replace("+", "a").replace("/", "a").replace("=", "a")).is_valid_ascii_identifier(): return a
	var b := Marshalls.base64_to_raw(t); var i := 0
	while i + 4 < b.size():
		var c: int = b[i + 2]; if c == 0 or i + 3 + c * 2 > b.size(): break
		var s := [mini(b[i], 8), clampi(b[i + 1], 3, 40)]
		for j in c * 2: s.append(b[i + 3 + j] * 4)
		a.append(s); i += 3 + c * 2
	return a

const READY := [[[0, 30, 300, 190, 300, 230], [0, 30, 500, 190, 500, 230], [1, 30, 230, 340, 300, 430, 400, 460, 500, 430, 570, 340]], [[1, 40, 400, 480, 240, 310, 230, 210, 310, 170, 400, 250, 490, 170, 570, 210, 560, 310, 400, 480], [1, 40, 300, 240, 400, 380, 500, 240]],
	[[2, 34, 400, 100, 470, 270, 640, 280, 510, 390, 555, 550, 400, 460, 245, 550, 290, 390, 160, 280, 330, 270, 400, 100]], [[5, 40, 480, 80, 320, 310, 490, 310, 320, 530]], [[4, 36, 280, 220, 310, 140, 400, 110, 500, 150, 520, 240, 410, 330, 400, 400], [4, 40, 400, 500, 402, 502]]]
static var _tex := {}
static func texture(art: String, spare: int) -> ImageTexture:      # drawn on the processor, so it also works while no window is there
	var key := art if art else "#%d" % (spare % READY.size())
	if _tex.has(key): return _tex[key]
	if _tex.size() > 40: _tex.clear()
	var im := Image.create(256, 192, false, Image.FORMAT_RGB8); im.fill(PAL[8]); var l: Array = unpack(art) if art else READY[spare % READY.size()]; var ink := 9000.0      # nobody can stall the others with endless scribble
	for s in l:
		var r := maxf(2.3, s[1] * .16); var q := Vector2(s[2], s[3]) * .32
		for i in range(2, s.size() - 1, 2):
			var p := Vector2(s[i], s[i + 1]) * .32; ink -= q.distance_to(p)
			if ink < 0: break
			var n := maxi(1, ceili(q.distance_to(p) / (r * .7)))
			for k in n:
				var c := q.lerp(p, (k + 1.0) / n)
				for y in range(floori(-r), ceili(r) + 1): var w := sqrt(maxf(0, r * r - y * y)); if w > 0: im.fill_rect(Rect2i(roundi(c.x - w), roundi(c.y) + y, maxi(1, roundi(w * 2)), 1), PAL[s[0]])
			q = p
	for e: Rect2i in [Rect2i(0, 0, 256, 5), Rect2i(0, 187, 256, 5), Rect2i(251, 0, 5, 192), Rect2i(0, 0, 5, 192)]: im.fill_rect(e, PAL[0])
	im.generate_mipmaps(); _tex[key] = ImageTexture.create_from_image(im); return _tex[key]
