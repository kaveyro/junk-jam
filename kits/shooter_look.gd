class_name SLook
# Turns a shooter map into one mesh: walls out of books, cartons and cereal boxes, steps out of books, big junk as cover. Calm colours, so that the figures stand out.
const TH := {
	"attic": {"floor": ["#94806a", 4], "rug": "#7d5a63", "wall": ["books", "carton", "books", "planks"], "pal": ["#8b9ca3", "#b08a68", "#98a37e", "#c0a878", "#96808f", "#7d9298", "#b8977a"], "wood": "#b39a78", "trim": "#e0b25c", "sky": ["#c98a52", "#f0cd98"], "sun": "#ffe2b0", "out": 4},
	"kitchen": {"floor": ["#d6cfb8", 5], "rug": "#7f9a94", "wall": ["cereal", "tiles", "cereal", "tins", "tiles"], "pal": ["#9fb8aa", "#c9ab74", "#92a7b8", "#bf9d82", "#aeb48d", "#a19eb2"], "wood": "#b98f62", "trim": "#5f8f8a", "sky": ["#9fc3cf", "#f3ead2"], "sun": "#fff3dc", "out": 5},
	"cellar": {"floor": ["#8b8a86", 12], "rug": "#6d6a58", "wall": ["brick", "brick", "carton", "tins"], "pal": ["#a9826b", "#9a9082", "#88959c", "#ad986e", "#828d78"], "wood": "#8a6a48", "trim": "#c9a24e", "sky": ["#5f6f86", "#c4b594"], "sun": "#ffe6c0", "out": 12},
	"shed": {"floor": ["#87715a", 4], "rug": "#5f7355", "wall": ["planks", "planks", "brick", "tins", "carton"], "pal": ["#879e7e", "#a89374", "#8d9aa5", "#b59c69", "#9c8069"], "wood": "#9a7a52", "trim": "#7fa65a", "sky": ["#87b0c4", "#e6e2bc"], "sun": "#fff0cf", "out": 12},
	"yard": {"floor": ["#bfa984", 12], "rug": "#7f9a5c", "wall": ["hedge", "planks", "carton", "planks", "hedge", "books"], "pal": ["#8fa9a0", "#b9875f", "#a3ad78", "#c7a765", "#a88a86", "#8a9fb0"], "wood": "#b08a5e", "trim": "#d9a94c", "sky": ["#6fb0d2", "#f6e7c6"], "sun": "#fff0d0", "out": 12}}

static func h(a: int, b: int, c := 0) -> int: return absi(hash(Vector3i(a, b, c)))
static func f(a: int, b: int, c := 0) -> float: return float(h(a, b, c) % 1000) / 1000.0

static func mesh(m: SMap, outside := true) -> ArrayMesh:
	var b := SBake.new(); var t: Dictionary = TH[m.d.theme]; var pal: Array = t.pal; var done := PackedByteArray(); done.resize(m.w * m.h)
	var o := 70.0 if outside else 0.0; b.plane(Vector3(m.ox - o, 0, m.oz - o), Vector3(m.w + o * 2, 0, 0), Vector3(0, 0, m.h + o * 2), Color(t.floor[0]), t.floor[1])
	for y in m.h: for x in m.w:
		var c: String = m.d.rows[y][x]; var i := y * m.w + x
		if done[i] or c in [".", " "]: continue
		var lim: int = {"#": 6, "c": 2, "C": 2, "o": 1, "O": 1, "^": 1}.get(c, 4); var lim2: int = {"#": 2, "=": 1, "n": 1, "w": 1}.get(c, mini(lim, 3))
		var w := 1; while w < lim and x + w < m.w and m.d.rows[y][x + w] == c and not done[i + w]: w += 1
		var d := 1
		if w == 1 and lim2 < lim: lim2 = lim
		while d < lim2 and y + d < m.h and range(w).all(func(k: int) -> bool: return m.d.rows[y + d][x + k] == c and not done[i + d * m.w + k]): d += 1
		for yy in d: for xx in w: done[i + yy * m.w + xx] = 1
		var s := Vector3(w, 0, d); var p := Vector3(m.ox + x + w / 2.0, 0, m.oz + y + d / 2.0); var r := h(x, y, 7)
		match c:
			"#": _wall(b, t, s, p, r)
			"n", "w":
				b.box(Vector3(s.x, SMap.WALL - 2.3, s.z), p + Vector3.UP * (SMap.WALL + 2.3) / 2, Color(t.wood), 1, .05); b.box(Vector3(s.x + .02, .16, s.z + .02) + Vector3(.0, 0, .0), p + Vector3.UP * 2.38, Color(t.trim), 0, .04)
				if c == "w": b.box(Vector3(s.x, .9, s.z), p + Vector3.UP * .45, Color(t.wood), 1, .05); b.box(Vector3(s.x + .04, .12, s.z + .04), p + Vector3.UP * .94, Color(t.trim), 0, .04)
			"=": b.box(Vector3(s.x, .92, s.z) - Vector3(.0, 0, .0), p + Vector3.UP * .46, Color(t.wood).lightened(.08), 1, .06); b.box(Vector3(s.x + .04, .1, s.z + .04), p + Vector3.UP * .95, Color(t.trim), 0, .03)
			",": b.box(Vector3(s.x, .04, s.z), p + Vector3.UP * .0, Color(t.rug).lightened(.06 * ((x + y) % 2)), 8, .02)
			"1", "2", "3", "4": for k in int(c): _book(b, s - Vector3(1, 0, 1) * .05 * f(r, k), p + Vector3(0, k * .5 + .25, 0), Color(pal[(r + k * 3) % pal.size()]), h(r, k) % 2 == 0)
			"c": b.box(Vector3(s.x - .04, 1.0, s.z - .04), p + Vector3.UP * .5, Color("#b0946e").darkened(f(r, 1) * .12), 2, .04)
			"C": var a := .95 + .15 * f(r, 2); b.box(Vector3(s.x - .02, a, s.z - .02), p + Vector3.UP * a / 2, Color("#a5805a"), 2, .04); b.box(Vector3(s.x - .12, 2.0 - a, s.z - .08), p + Vector3.UP * (a + (2.0 - a) / 2), Color("#b8946a"), 2, .04, Vector3(0, (f(r, 3) - .5) * .06, 0))
			"o", "O": _round(b, c, p, Color(pal[r % pal.size()]))
			"^": b.cyl(.42, .46, .1, p + Vector3.UP * .05, Color("#5d5a66"), 7, 18); b.ring(.3, .035, p + Vector3.UP * .16, Color("#d9dde4"), 7); b.ring(.3, .035, p + Vector3.UP * .24, Color("#d9dde4"), 7); b.cyl(.42, .42, .08, p + Vector3.UP * .33, Color("#ffcf3a"), 10, 18)
	for q in m.d.obj: if SMap.PROPS.has(q[0]): _prop(b, m, q)
	if m.path.size() > 1:                 # chalk track
		var s := 0.0
		while s < m.path_len: var a := m.on_path(s); var e := m.on_path(s + .5); var q := (e - a).normalized(); for k: float in [-.55, .55]: b.box(Vector3(.09, .02, .46), a.lerp(e, .5) + Vector3(-q.z, 0, q.x) * k + Vector3.UP * .012, Color("#e9dcc0"), 0, .005, Vector3(0, atan2(q.x, q.z), 0)); s += .8
	for i in m.sites.size(): b.ring(SMap.RING, .07, m.sites[i] + Vector3.UP * .02, Color("#ffb52e"), 10); b.ring(SMap.RING - .2, .03, m.sites[i] + Vector3.UP * .02, Color("#ffb52e"), 10)
	if outside: _around(b, m, t)
	return b.done()

static func _book(b: SBake, s: Vector3, p: Vector3, c: Color, along: bool) -> void:       # lies flat, half a metre thick
	b.box(Vector3(s.x, .07, s.z), p + Vector3.UP * .215, c, 0, .02); b.box(Vector3(s.x, .07, s.z), p - Vector3.UP * .215, c, 0, .02)
	b.box(Vector3(s.x - .1, .38, s.z - .1), p, Color("#d9ccae"), 3, .01)
	if along: b.box(Vector3(s.x, .46, .07), p + Vector3(0, 0, s.z / 2 - .035), c, 0, .02)
	else: b.box(Vector3(.07, .46, s.z), p + Vector3(s.x / 2 - .035, 0, 0), c, 0, .02)

static func things(m: SMap) -> PackedVector3Array:       # triangles of everything that is not a plain block, for bullets
	var b := SBake.new()
	for y in m.h: for x in m.w: if m.d.rows[y][x] in ["o", "O"]: _round(b, m.d.rows[y][x], Vector3(m.ox + x + .5, 0, m.oz + y + .5), Color.WHITE)
	for q in m.d.obj: if SMap.PROPS.has(q[0]): _prop(b, m, q)
	var f := PackedVector3Array(); f.resize(b.I.size())
	for i in b.I.size(): f[i] = b.V[b.I[i]]
	return f
static func _round(b: SBake, c: String, p: Vector3, col: Color) -> void:
	if c == "O": _tin(b, p, .5, 2.5, col); return
	b.cyl(.5, .5, .14, p + Vector3.UP * .07, Color("#c9a26c"), 1, 18); b.cyl(.5, .5, .14, p + Vector3.UP * .93, Color("#c9a26c"), 1, 18); b.cyl(.41, .41, .74, p + Vector3.UP * .5, col.lightened(.1), 3, 18)
static func _tin(b: SBake, p: Vector3, r: float, tall: float, c: Color) -> void:
	b.cyl(r, r, .12, p + Vector3.UP * .06, Color("#a9adb5"), 7, 20); b.cyl(r * .97, r * .97, tall - .2, p + Vector3.UP * tall / 2, c, 11, 20); b.cyl(r, r, .12, p + Vector3.UP * (tall - .06), Color("#a9adb5"), 7, 20); b.cyl(r * .85, r * .85, .02, p + Vector3.UP * (tall + .005), Color("#c3c7cf"), 7, 20)

static func _wall(b: SBake, t: Dictionary, s: Vector3, p: Vector3, r: int) -> void:
	var long := s.x >= s.z; var l := s.x if long else s.z; var d := s.z if long else s.x; var n := maxi(1, roundi(l / 3.0)); var pal: Array = t.pal
	for k in n:
		var q := l / n; var at := -l / 2 + q * (k + .5); var pos := p + (Vector3(at, 0, 0) if long else Vector3(0, 0, at)); var kind: String = t.wall[h(r, k, 1) % t.wall.size()]; var size := func(a: float, hh: float, e := 0.0) -> Vector3: return Vector3(a, hh, d - e) if long else Vector3(d - e, hh, a); var col := Color(pal[h(r, k, 2) % pal.size()])
		var j := 0
		match kind:
			"books":
				var x := -q / 2
				while x < q / 2 - .01:
					var wd := minf(.3 + .32 * f(r, k, j + 10), q / 2 - x); if q / 2 - x - wd < .25: wd = q / 2 - x
					var hh := 3.7 + 1.0 * f(r, k, j + 30); var c := Color(pal[h(r, k, j + 50) % pal.size()]); var pp := pos + (Vector3(x + wd / 2, 0, 0) if long else Vector3(0, 0, x + wd / 2))
					b.box(size.call(wd, hh), pp + Vector3.UP * hh / 2, c, 0, .05); b.box(size.call(wd * 1.01, .1, -.02), pp + Vector3.UP * hh * .8, c.lerp(Color("#e8c777"), .55), 0, .02); b.box(size.call(wd * 1.01, .06, -.02), pp + Vector3.UP * hh * .2, c.lerp(Color("#e8c777"), .55), 0, .02); x += wd; j += 1
			"carton":
				var hh := 1.9 + .5 * f(r, k, 3); b.box(size.call(q, hh), pos + Vector3.UP * hh / 2, Color("#a5805a").darkened(.1 * f(r, k, 4)), 2, .05); b.box(size.call(q - .06, 4.1 - hh, .04), pos + Vector3.UP * (hh + (4.1 - hh) / 2), Color("#b8946a").darkened(.12 * f(r, k, 5)), 2, .05)
			"hedge":
				var c := Color("#86a85c").darkened(.12 * f(r, k, 6)); b.box(size.call(q + .1, 3.9, .02), pos + Vector3.UP * 1.95, c, 13, .1); b.box(size.call(q + .02, .5, -.02), pos + Vector3.UP * .25, Color(t.wood).darkened(.3), 1, .04)
				for x in 3: b.ball(.52, pos + (Vector3((x - 1) * q / 3, 0, 0) if long else Vector3(0, 0, (x - 1) * q / 3)) + Vector3.UP * (3.75 + .25 * f(r, k, x + 7)), c.lightened(.06 * x), 13, Vector3(1.1, .7, .9) if long else Vector3(.9, .7, 1.1), Vector3.ZERO, 10)
			"planks", "brick":
				b.box(size.call(q, 4.0), pos + Vector3.UP * 2, Color(t.wood).darkened(.1 * f(r, k, 6)) if kind == "planks" else Color("#ad8f7a"), 1 if kind == "planks" else 9, .03); b.box(size.call(q + .04, .16, -.08), pos + Vector3.UP * 4.02, Color(t.trim).darkened(.25), 0, .04); b.box(size.call(q + .02, .3, -.06), pos + Vector3.UP * .15, Color(t.wood).darkened(.35), 1, .04)
			"tiles":
				b.box(size.call(q, 4.0), pos + Vector3.UP * 2, Color("#c3cdc2"), 5, .03); b.box(size.call(q + .04, .16, -.08), pos + Vector3.UP * 4.02, Color(t.trim), 0, .05)
			"cereal":
				var x := 0
				while x < maxi(1, roundi(q / 1.5)):
					var c := maxi(1, roundi(q / 1.5)); var wd := q / c; var hh := 3.9 + .8 * f(r, k, x + 70); var cc := Color(pal[h(r, k, x + 80) % pal.size()]); var pp := pos + (Vector3(-q / 2 + wd * (x + .5), 0, 0) if long else Vector3(0, 0, -q / 2 + wd * (x + .5)))
					b.box(size.call(wd - .02, hh), pp + Vector3.UP * hh / 2, cc, 0, .04); b.box(size.call(wd * .72, 1.1, -.03), pp + Vector3.UP * (hh * .62), cc.lightened(.45), 0, .02); b.box(size.call(wd * .5, .35, -.05), pp + Vector3.UP * (hh * .3), cc.darkened(.3), 0, .02); x += 1
			"tins":
				var c := maxi(1, roundi(q)); b.box(size.call(q, 3.9, .14), pos + Vector3.UP * 1.95, Color(t.wood).darkened(.15), 1, .02)
				for e: float in [-1.0, 1.0]: b.box(size.call(.16, 4.05, -.01), pos + (Vector3((q / 2 - .08) * e, 0, 0) if long else Vector3(0, 0, (q / 2 - .08) * e)) + Vector3.UP * 2.02, Color(t.wood).darkened(.1), 1, .02)      # posts: the corner is where bullets stop
				for x in c: for z in maxi(1, roundi(d)): var u := -q / 2 + (x + .5) * q / c; var vv := -d / 2 + z + .5; var pp := pos + (Vector3(u, 0, vv) if long else Vector3(vv, 0, u)); var rr := minf(q / c, 1.0) * .5; var hh := 1.7 + .5 * f(r, x, 5); _tin(b, pp, rr, hh, Color(pal[h(r, k, x + 9) % pal.size()])); _tin(b, pp + Vector3.UP * hh, rr * .98, 4.1 - hh, Color(pal[h(r, k, x + 19) % pal.size()]))

static func _around(b: SBake, m: SMap, t: Dictionary) -> void:       # what stands behind the walls: huge things of the room
	var pal: Array = t.pal
	for i in 18:
		var a := TAU * i / 18.0 + f(i, 3) * .2; var r := 13.0 + f(i, 1) * 14.0; var p := Vector3(cos(a) * (m.w / 2.0 + r), 0, sin(a) * (m.h / 2.0 + r)); var c := Color(pal[i % pal.size()]).darkened(.12); var rot := Vector3(0, f(i, 5) * 3, 0)
		match i % 5:
			0: b.box(Vector3(9, 13 + f(i, 6) * 8, 7), p + Vector3.UP * 7, Color("#9a7752"), 2, .2, rot)
			1: _tin(b, p, 3.4, 12 + f(i, 7) * 6, c)
			2: b.box(Vector3(12, 20, 5), p + Vector3.UP * 10, Color(t.wood).darkened(.25), 1, .2, rot); b.box(Vector3(10.6, 5, 5.3), p + Vector3.UP * 14, Color(t.wood).darkened(.1), 1, .2, rot); b.box(Vector3(10.6, 5, 5.3), p + Vector3.UP * 7, Color(t.wood).darkened(.1), 1, .2, rot)
			3: b.cyl(.5, .5, 17, p + Vector3.UP * 8, Color(t.trim).darkened(.3), 7, 12); b.cyl(2.4, 5.5, 6, p + Vector3.UP * 18, Color("#f0d9a2"), 8, 20); b.cyl(3.5, 4, .8, p + Vector3.UP * .4, Color(t.trim).darkened(.3), 7, 20)
			4: for k in 5: _book2(b, Vector3(9 - f(i, k) * 2, 2.2, 6.5), p + Vector3.UP * (1.1 + k * 2.2), Color(pal[(i + k) % pal.size()]), rot.y + f(i, k, 2) * .5)

static func _book2(b: SBake, s: Vector3, p: Vector3, c: Color, r: float) -> void: b.box(s, p, c, 0, .15, Vector3(0, r, 0)); b.box(s - Vector3(-.1, .5, .3), p, Color("#d2c4a4"), 3, .05, Vector3(0, r, 0))

static func _prop(b: SBake, m: SMap, q: Array) -> void:
	var s := SMap.size_of(q); var full: Array = SMap.PROPS[q[0]]; var w := float(full[0]); var d := float(full[1]); var tall := float(full[2]); var r := w / 2 - .08; var cu := Vector3.UP; var cr := Color("#e6dabd"); var dk := Color("#46404c"); var mt := Color("#a9adb5"); var c := Color(TH[m.d.theme].pal[h(q[1], q[2]) % TH[m.d.theme].pal.size()])
	b.at = Transform3D(Basis(cu, -(int(q[3]) % 4) * PI / 2), Vector3(m.ox + q[1] + s.x / 2.0, 0, m.oz + q[2] + s.y / 2.0)); var side := Basis(Vector3.RIGHT, PI / 2); var lay := Basis(Vector3.BACK, PI / 2)
	match q[0]:
		"mug": b.cyl(r, r * .92, tall, cu * tall / 2, c.lightened(.25), 0, 24); b.cyl(r * .86, r * .86, .03, cu * (tall + .005), Color("#5a3b28"), 0, 24); b.ring(.42, .1, Vector3(r + .1, tall * .5, 0), c.lightened(.25), 0, side); b.cyl(r * 1.005, r * .99, .22, cu * tall * .7, c.darkened(.25), 0, 24)
		"teapot": b.ball(r, cu * tall * .48, c.lightened(.15), 0, Vector3(1, tall * .45 / r, 1), Vector3.ZERO, 20); b.cyl(r * .55, r * .7, .15, cu * .08, c.darkened(.2), 0, 20); b.cyl(r * .5, r * .55, .12, cu * tall * .92, c.darkened(.2), 0, 20); b.ball(.16, cu * tall, Color("#d6b25a"), 0); b.cyl(.12, .3, 1.2, Vector3(r + .15, tall * .62, 0), c.lightened(.15), 0, 12, Basis(Vector3.BACK, -.8)); b.ring(.5, .09, Vector3(-r - .2, tall * .55, 0), c.darkened(.2), 0, side)
		"jar": b.cyl(r * .97, r, tall * .82, cu * tall * .41, Color("#8a4450"), 0, 22); b.cyl(r * .99, r * .99, .8, cu * tall * .4, cr, 11, 22); b.cyl(r * .9, r * .9, .35, cu * tall * .92, Color("#c8a24a"), 7, 22)
		"can": b.cyl(r, r, tall, cu * tall / 2, mt, 7, 24); b.cyl(r * 1.01, r * 1.01, tall * .55, cu * tall * .48, c, 11, 24); b.cyl(r * .85, r * .85, .02, cu * (tall + .01), c.lightened(.2), 0, 24); b.ring(r, .06, cu * tall, mt, 7); b.box(Vector3(.25, .9, .02), Vector3(0, tall - .4, r + .01), c.lightened(.2), 0, .01)
		"lamp": b.cyl(r * .7, r, .3, cu * .15, dk, 7, 22); b.cyl(.13, .13, 2.2, cu * 1.3, Color("#c8a24a"), 7, 12); b.cyl(r * .55, r * 1.05, 1.3, cu * 2.95, Color("#efd9a4"), 8, 22); b.ball(.35, cu * 2.5, Color("#fff0c0"), 10)
		"duck": b.ball(r * .98, Vector3(-.1, .75, 0), Color("#d8b440"), 0, Vector3(1.05, .82, .95), Vector3.ZERO, 18); b.ball(.5, Vector3(.3, 1.5, 0), Color("#d8b440"), 0, Vector3.ONE, Vector3.ZERO, 16); b.ball(.22, Vector3(.78, 1.42, 0), Color("#d07a34"), 0, Vector3(1.2, .45, 1)); for z: float in [-.2, .2]: b.ball(.08, Vector3(.68, 1.62, z), Color("#231a18"), 0)
		"clock": b.cyl(r, r, .8, cu * (r + .25), c, 0, 26, side); b.cyl(r * .86, r * .86, .82, cu * (r + .25), cr, 0, 26, side); for z: float in [-.42, .42]: b.box(Vector3(.09, .55, .03), Vector3(0, r + .5, z), dk, 0, .01); b.box(Vector3(.4, .08, .03), Vector3(.18, r + .25, z), dk, 0, .01)
		"radio": b.box(Vector3(w - .1, tall, d - .1), cu * tall / 2, Color(TH.attic.wood), 1, .12); for z: float in [-1.0, 1.0]: b.cyl(.62, .62, .06, Vector3(-.75, tall * .5, z * (d / 2 - .04)), Color("#d8c79c"), 8, 22, side); b.box(Vector3(1.2, .45, .06), Vector3(.65, tall * .66, z * (d / 2 - .04)), cr, 0, .02); b.cyl(.17, .17, .12, Vector3(.35, .55, z * (d / 2 - .02)), dk, 0, 14, side); b.cyl(.17, .17, .12, Vector3(.95, .55, z * (d / 2 - .02)), dk, 0, 14, side)
		"toaster": b.box(Vector3(w - .1, tall - .2, d - .1), cu * (tall / 2 + .1), Color("#b4bac2"), 7, .3); b.box(Vector3(w, .3, d), cu * .15, dk, 0, .08); for z: float in [-.35, .35]: b.box(Vector3(1.9, .02, .28), Vector3(0, tall + .005, z), dk, 0, .01); b.box(Vector3(1.7, .5, .2), Vector3(0, tall - .15, -.35), Color("#b8854e"), 0, .08); b.box(Vector3(.16, .16, .5), Vector3(w / 2, tall * .6, 0), dk, 0, .05)
		"car":
			b.box(Vector3(w - .1, .5, d - .25), cu * .48, c.lightened(.08), 0, .14); b.box(Vector3(1.9, .42, d - .5), Vector3(-.15, .8, 0), Color("#5f7580"), 0, .14)
			for x: float in [-1.15, 1.15]: for z: float in [-.82, .82]: b.cyl(.36, .36, .26, Vector3(x, .36, z), dk, 0, 16, side); b.cyl(.18, .18, .28, Vector3(x, .36, z), mt, 7, 12, side)
		"boot": b.box(Vector3(w - .1, .28, d - .15), cu * .14, dk, 0, .1); b.box(Vector3(w - .2, .85, d - .25), cu * .7, Color("#7d5636"), 8, .3); b.box(Vector3(1.4, tall, d - .25), Vector3(-w / 2 + .8, tall / 2, 0), Color("#7d5636"), 8, .25); b.box(Vector3(1.5, .2, d - .15), Vector3(-w / 2 + .8, tall - .1, 0), Color("#a98456"), 8, .08); for k in 4: b.box(Vector3(.12, .07, .9), Vector3(-w / 2 + 1.55 + k * .16, 1.65 - k * .16, 0), cr, 0, .03)
		"dice": b.box(Vector3.ONE * .98, cu * .5, cr, 0, .14); for e: Array in [[Vector3(0, 1.0, 0), 1], [Vector3(.5, .5, 0), 2], [Vector3(-.5, .5, 0), 2], [Vector3(0, .5, .5), 3], [Vector3(0, .5, -.5), 3]]: for k in int(e[1]): var u: float = (k - (e[1] - 1) / 2.0) * .28; var off := Vector3(0, u, u) if absf(e[0].x) > .4 else Vector3(u, u, 0); b.ball(.09, e[0] + off, dk, 0, Vector3.ONE, Vector3.ZERO, 8)
		"battery": b.cyl(.48, .48, w - .3, Vector3(-.1, .49, 0), dk, 0, 20, lay); b.cyl(.485, .485, .6, Vector3(.55, .49, 0), Color("#b98a3a"), 7, 20, lay); b.cyl(.18, .18, .18, Vector3(.92, .49, 0), mt, 7, 12, lay)
		"tools": b.box(Vector3(w - .1, tall - .2, d - .2), cu * (tall / 2 - .1), Color("#8f4a3c"), 7, .1); b.box(Vector3(w, .14, d - .1), cu * (tall * .62), mt, 7, .04); b.box(Vector3(2.0, .14, .2), cu * tall, dk, 0, .06); for x: float in [-1.2, 1.2]: b.box(Vector3(.3, .35, .1), Vector3(x, tall * .62, d / 2 - .05), mt, 7, .03); b.box(Vector3(.3, .35, .1), Vector3(x, tall * .62, -d / 2 + .05), mt, 7, .03)
		"gift": b.box(Vector3(w - .1, tall - .1, d - .1), cu * (tall / 2 - .05), c.lightened(.1), 0, .06); b.box(Vector3(.3, tall, d - .06), cu * tall / 2, Color("#d8b457"), 0, .02); b.box(Vector3(w - .06, tall, .3), cu * tall / 2, Color("#d8b457"), 0, .02); for x: float in [-.25, .25]: b.ring(.22, .07, Vector3(x, tall + .12, 0), Color("#d8b457"), 0, side)
		"bricks": for k in 3: b.box(Vector3(.96, .96 if k != 1 else .9, .96), Vector3(k - 1, .48, 0), [Color("#a8604e"), Color("#b59a4c"), Color("#5f86a0")][k], 0, .05); for e in 4: b.cyl(.13, .13, .1, Vector3(k - 1 + (.22 if e % 2 else -.22), 1.0, .22 if e > 1 else -.22), [Color("#a8604e"), Color("#b59a4c"), Color("#5f86a0")][k], 0, 10)
	b.at = Transform3D.IDENTITY

static func scene(to: Node3D, m: SMap, dark := false, outside := true) -> MeshInstance3D:
	var t: Dictionary = TH[m.d.theme]; var e := Make.world(to, Color(t.sky[0]), Color(t.sky[1]), dark, Color(t.sun), Vector3(-56, -32, 0), 0)
	if not dark: e.ambient_light_energy = .8; e.ambient_light_color = Color(t.sky[1]).lerp(Color("#dfe4ff"), .5)
	else: e.ambient_light_energy = .5
	var n := MeshInstance3D.new(); n.mesh = mesh(m, outside); n.material_override = SBake.map_mat(m); to.add_child(n)
	for i in m.sites.size(): var l := Make.label(to, "ABCDEFGH"[i % 8], m.sites[i] + Vector3.UP * .03, 240, Color("#ffb52e"), false); l.rotation = Vector3(-PI / 2, 0, 0); l.outline_size = 0; l.no_depth_test = false
	for q in m.d.get("signs", []):           # letters on the walls: the way to the sites
		var a: float = q[3] * TAU / 8; var dir := Vector3(sin(a), 0, cos(a)); var l := Make.label(to, q[0], Vector3(m.ox + q[1] + .5, 2.35, m.oz + q[2] + .5) + dir * .42, 300, Color("#fff1d6"), false); l.rotation = Vector3(0, atan2(-dir.x, -dir.z), 0); l.no_depth_test = false; l.modulate = Color("#fff1d6"); l.outline_size = 22
	return n
