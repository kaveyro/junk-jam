class_name SMap
# A shooter map: a grid of tiles plus a few objects. Plain data, checked before use, never a Godot resource.
# Collision is done here by hand (cells with a floor and maybe a ceiling, round things as cylinders), so bots can play thousands of steps a second.
const V := 1
const STEP := .52                # what a figure walks up without jumping
const WALL := 4.0
const VOID := 99.0
const RING := 2.05               # how wide a bomb site is
const SMALL := 10
const BIG := 64
const THEMES := ["attic", "kitchen", "cellar", "shed", "yard"]
const TILES := {                 # height, underside (door, window), name, round
	".": [0.0, VOID, ["Floor", "Boden"], false], ",": [0.0, VOID, ["Rug", "Teppich"], false],
	"1": [.5, VOID, ["Step ½", "Stufe ½"], false], "2": [1.0, VOID, ["Step 1", "Stufe 1"], false], "3": [1.5, VOID, ["Step 1½", "Stufe 1½"], false], "4": [2.0, VOID, ["Step 2", "Stufe 2"], false],
	"c": [1.0, VOID, ["Box, low", "Karton, flach"], false], "C": [2.0, VOID, ["Box, tall", "Karton, hoch"], false], "=": [1.0, VOID, ["Low wall", "Mäuerchen"], false],
	"o": [1.0, VOID, ["Spool", "Garnrolle"], true], "O": [2.5, VOID, ["Tin can", "Dose"], true],
	"#": [WALL, VOID, ["Wall", "Wand"], false], "n": [0.0, 2.3, ["Doorway", "Durchgang"], false], "w": [1.0, 2.3, ["Window", "Fenster"], false],
	"^": [0.0, VOID, ["Spring", "Sprungfeder"], false], " ": [WALL, VOID, ["Nothing", "Nichts"], false]}
const PROPS := {                 # width, depth, height, round, name
	"mug": [2, 2, 1.9, true, ["Mug", "Becher"]], "teapot": [3, 3, 2.3, true, ["Teapot", "Teekanne"]], "jar": [2, 2, 2.6, true, ["Jam jar", "Marmeladenglas"]], "can": [2, 2, 2.3, true, ["Paint can", "Farbeimer"]],
	"lamp": [2, 2, 3.6, true, ["Lamp", "Lampe"]], "duck": [2, 2, 1.8, true, ["Duck", "Ente"]], "clock": [2, 2, 2.3, true, ["Alarm clock", "Wecker"]],
	"radio": [3, 2, 1.9, false, ["Radio", "Radio"]], "toaster": [3, 2, 2.0, false, ["Toaster", "Toaster"]], "car": [4, 2, 1.0, false, ["Toy car", "Spielzeugauto"]], "boot": [3, 2, 2.0, false, ["Boot", "Stiefel"]],
	"dice": [1, 1, 1.0, false, ["Dice", "Würfel"]], "battery": [2, 1, 1.0, false, ["Battery", "Batterie"]], "tools": [4, 2, 1.5, false, ["Toolbox", "Werkzeugkiste"]], "gift": [2, 2, 1.5, false, ["Present", "Geschenk"]], "bricks": [3, 1, 1.0, false, ["Toy bricks", "Bausteine"]]}
const MARKS := {"a": ["Start red", "Start Rot"], "b": ["Start blue", "Start Blau"], "f": ["Start for all", "Start für alle"], "x": ["Bomb site", "Ladungsplatz"], "h": ["Plaster (heals)", "Pflaster (heilt)"]}
const MODES := {"circuit": ["Counter-Steak", "Counter-Steak"], "ladder": ["Gunk Game", "Gähn Game"], "escort": ["Ovenwatch", "Oberwatschn"], "paintball": ["Splatoof", "Platschoon"]}

var d := {}
var w := 0
var h := 0
var ox := 0.0
var oz := 0.0
var top := PackedFloat32Array()      # floor height of every cell
var und := PackedFloat32Array()      # underside of what hangs above it
var cyi := PackedInt32Array()        # 0 or number of the cylinder that stands in this cell
var bare := PackedFloat32Array()     # the same without round tiles and objects: bullets and eyes meet those as they are drawn (solid)
var bund := PackedFloat32Array()
var solid: TriangleMesh
var cyl: Array[Vector4] = []         # x, z, radius, height
var spring := PackedByteArray()
var spawns := {"a": [], "b": [], "f": []}      # [position, direction]
var sites: Array[Vector3] = []
var heals: Array[Vector3] = []
var path := PackedVector3Array()
var path_len := 0.0
var zones: Array = []                # [english, german, Rect2i] names of places, small ones first
var nav: AStar2D
var rn := Vector3.UP                 # normal of the last ray hit
var rc := -1                         # and its cell, -1 = nothing

# ------------------------------------------------------------ data
static func empty(wd := 32, hd := 24, theme := "attic") -> Dictionary:
	var r := []
	for y in hd: r.append("#".repeat(wd) if y in [0, hd - 1] else "#" + ".".repeat(wd - 2) + "#")
	return {"v": V, "name": "", "by": "", "theme": theme, "w": wd, "h": hd, "rows": r, "obj": [], "path": []}

static func _int(x: Variant, lo: int, hi: int) -> int: return int(x) if (x is int or x is float) and is_finite(x) and x >= lo and x <= hi else lo - 1
static func _text(x: Variant, n: int) -> String:
	if not x is String: return ""
	var s := ""
	for c: String in x.left(n * 2): if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127: s += c
	return s.strip_edges().left(n)

static func clean(x: Variant) -> Dictionary:         # whatever arrives becomes a well-formed map, or {}
	if not x is Dictionary or not (x.get("v") is int or x.get("v") is float) or int(x.v) != V: return {}
	var wd := _int(x.get("w"), SMALL, BIG); var hd := _int(x.get("h"), SMALL, BIG); var r: Variant = x.get("rows")
	if wd < SMALL or hd < SMALL or not r is Array or r.size() != hd: return {}
	var rows := []
	for s in r:
		if not s is String or s.length() != wd: return {}
		for c in s: if not TILES.has(c): return {}
		rows.append(s)
	var o: Variant = x.get("obj", []); var obj := []
	if not o is Array or o.size() > 240: return {}
	for e in o:
		if not e is Array or e.size() != 4 or not e[0] is String or not (PROPS.has(e[0]) or MARKS.has(e[0])): return {}
		var a := _int(e[1], 0, wd - 1); var b := _int(e[2], 0, hd - 1); var t := _int(e[3], 0, 7)
		if a < 0 or b < 0 or t < 0 or a != int(e[1]) or b != int(e[2]): return {}
		obj.append([e[0], a, b, t])
	var p: Variant = x.get("path", []); var pa := []
	if not p is Array or p.size() > 64: return {}
	for e in p:
		if not e is Array or e.size() != 2: return {}
		var a := _int(e[0], 0, wd - 1); var b := _int(e[1], 0, hd - 1)
		if a < 0 or b < 0: return {}
		pa.append([a, b])
	var out := {"v": V, "name": _text(x.get("name"), 24), "by": _text(x.get("by"), 16), "theme": x.theme if x.get("theme") is String and x.theme in THEMES else "attic", "w": wd, "h": hd, "rows": rows, "obj": obj, "path": pa}
	for k: String in ["zones", "signs"]:                  # only drawn maps have them: names of places, letters on the walls
		if not x.get(k) is Array or x[k].is_empty(): continue
		var l := []; var n := 2 if k == "zones" else 1
		if x[k].size() > 40: return {}
		for e in x[k]:
			if not e is Array or e.size() != n + 4 - (1 if n == 1 else 0) or not e.slice(0, n).all(func(t: Variant) -> bool: return t is String): return {}
			var q: Array = e.slice(n).map(func(v: Variant) -> int: return _int(v, 0, BIG))
			if q.min() < 0 or q[0] >= wd or q[1] >= hd or n == 1 and q[2] > 7: return {}
			l.append(e.slice(0, n).map(func(t: String) -> String: return _text(t, 18 if n == 2 else 4)) + q)
		out[k] = l
	if x.get("for") is Array: out["for"] = x["for"].filter(func(m: Variant) -> bool: return m is String and MODES.has(m)).slice(0, 4)
	return out

static func size_of(o: Array) -> Vector2i: var q: Array = PROPS[o[0]]; return Vector2i(q[1], q[0]) if int(o[3]) % 4 in [1, 3] else Vector2i(q[0], q[1])

# --- sharing as text: "JJM1-" + base64 of packed JSON. Size limits on both ends, nothing is ever loaded as a resource.
static func to_code(m: Dictionary) -> String:
	var b := JSON.stringify(m).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)
	return "JJM1-" + Marshalls.raw_to_base64(b).replace("+", "-").replace("/", "_").replace("=", "")
static func from_code(s: String) -> Dictionary:
	if s.length() > 60000: return {}
	for c in [" ", "\n", "\r", "\t"]: s = s.replace(c, "")
	if not s.begins_with("JJM1-"): return {}
	s = s.substr(5)
	if s.length() < 20 or s.length() > 24000: return {}
	for c in s: if not (c >= "a" and c <= "z" or c >= "A" and c <= "Z" or c >= "0" and c <= "9" or c == "-" or c == "_"): return {}
	if s.length() % 4 == 1: return {}
	s = s.replace("-", "+").replace("_", "/"); s += "=".repeat((4 - s.length() % 4) % 4)
	var raw := Marshalls.base64_to_raw(s)
	if raw.is_empty(): return {}
	return from_json(raw.decompress_dynamic(65536, FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8())
static func from_json(t: String) -> Dictionary:
	if t.length() > 65536 or t.is_empty(): return {}
	var j := JSON.new()
	return clean(j.data) if j.parse(t) == OK else {}

# --- files: own maps in user://maps, built-in ones in res://maps
const DIR := "user://maps/"
static func file_name(n: String) -> String:
	var s := ""
	for c in n.to_lower(): s += c if c >= "a" and c <= "z" or c >= "0" and c <= "9" else {"ä": "ae", "ö": "oe", "ü": "ue", "ß": "ss"}.get(c, "_")
	return s.left(32) if s.replace("_", "") else "map"
static func load_file(f: String) -> Dictionary:
	if not FileAccess.file_exists(f): return {}
	var fa := FileAccess.open(f, FileAccess.READ)
	return from_json(fa.get_buffer(mini(fa.get_length(), 65536)).get_string_from_utf8()) if fa else {}
static func list(dir: String) -> Dictionary:           # file -> map
	var out := {}
	if not DirAccess.dir_exists_absolute(dir): return out
	for f in DirAccess.get_files_at(dir):
		if out.size() >= 200: break
		if f.ends_with(".json") and not f.begins_with("_"): var m := load_file(dir.path_join(f)); if m: out[f] = m
	return out

# ------------------------------------------------------------ from data to numbers
static func make(m: Dictionary) -> SMap: var s := SMap.new(); s._load(m); return s

func _load(m: Dictionary) -> void:
	d = m; w = m.w; h = m.h; ox = -w / 2.0; oz = -h / 2.0
	top.resize(w * h); und.resize(w * h); cyi.resize(w * h); spring.resize(w * h)
	for y in h: for x in w:
		var c: String = m.rows[y][x]; var t: Array = TILES[c]; var i := y * w + x
		top[i] = t[0]; und[i] = t[1]; spring[i] = int(c == "^")
		if t[3]: bare.append(0.0)
		else: bare.append(t[0])
		bund.append(t[1])
		if t[3]: cyl.append(Vector4(ox + x + .5, oz + y + .5, .5, t[0])); cyi[i] = cyl.size(); top[i] = 0
	for o in m.obj:
		var at := Vector3(ox + o[1] + .5, 0, oz + o[2] + .5); var f: float = o[3] * TAU / 8
		if PROPS.has(o[0]):
			var q: Array = PROPS[o[0]]; var s := size_of(o)
			if q[3]: cyl.append(Vector4(ox + o[1] + s.x / 2.0, oz + o[2] + s.y / 2.0, s.x / 2.0 - .08, q[2]))
			for y in range(o[2], mini(h, o[2] + s.y)): for x in range(o[1], mini(w, o[1] + s.x)):
				var i: int = y * w + x
				if q[3] and top[i] < .1: cyi[i] = cyl.size()
				elif not q[3]: top[i] = maxf(top[i], q[2]); und[i] = VOID; cyi[i] = 0
		elif o[0] == "x": at.y = _stand(o[1], o[2]); sites.append(at)
		elif o[0] == "h": at.y = _stand(o[1], o[2]); heals.append(at)
		else: at.y = _stand(o[1], o[2]); spawns[o[0]].append([at, f])
	for z in m.get("zones", []): zones.append([z[0], z[1], Rect2i(z[2], z[3], z[4], z[5])])
	zones.sort_custom(func(p: Array, q: Array) -> bool: return p[2].get_area() < q[2].get_area())
	for p in m.path: path.append(Vector3(ox + p[0] + .5, _stand(p[0], p[1]), oz + p[1] + .5))
	for i in range(1, path.size()): path_len += path[i].distance_to(path[i - 1])
	var f := SLook.things(self); if f: solid = TriangleMesh.new(); solid.create_from_faces(f)

func _stand(x: int, y: int) -> float: return top[y * w + x]
func cell(p: Vector3) -> int:
	var x := floori(p.x - ox); var y := floori(p.z - oz)
	return y * w + x if x >= 0 and y >= 0 and x < w and y < h else -1
func place(p: Vector3) -> Array:                        # [english, german] or []
	for z in zones: if z[2].has_point(Vector2i(floori(p.x - ox), floori(p.z - oz))): return z.slice(0, 2)
	return []
func mid(i: int) -> Vector3: return Vector3(ox + i % w + .5, top[i], oz + i / w + .5)
func on_path(s: float) -> Vector3:                      # point after s metres along the path
	for i in range(1, path.size()):
		var l := path[i].distance_to(path[i - 1])
		if s <= l or i == path.size() - 1: return path[i - 1].lerp(path[i], clampf(s / maxf(l, .001), 0, 1))
		s -= l
	return path[0] if path else Vector3.ZERO

# ------------------------------------------------------------ standing and bumping
func floor_at(p: Vector3, r := .22) -> float:           # highest thing under the feet that is not above them
	var lim := p.y + STEP; var f := -.0
	var x0 := maxi(0, floori(p.x - r - ox)); var x1 := mini(w - 1, floori(p.x + r - ox)); var y0 := maxi(0, floori(p.z - r - oz)); var y1 := mini(h - 1, floori(p.z + r - oz))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var i := y * w + x; var t := top[i]
			if t > f and t <= lim: f = t
			if cyi[i]:
				var c := cyl[cyi[i] - 1]
				if c.w > f and c.w <= lim and Vector2(p.x - c.x, p.z - c.y).length() < c.z + r: f = c.w
	return f

func roof_at(p: Vector3, r := .25) -> float:
	var f := VOID
	for y in range(maxi(0, floori(p.z - r - oz)), mini(h - 1, floori(p.z + r - oz)) + 1):
		for x in range(maxi(0, floori(p.x - r - ox)), mini(w - 1, floori(p.x + r - ox)) + 1):
			var u := und[y * w + x]
			if u < f and u >= p.y + .9 and p.y < WALL - .3: f = u
	return f

func push(p: Vector3, r: float, tall: float, up := STEP) -> Vector3:      # out of walls, sideways only
	var lo := p.y + up; var hi := p.y + tall
	for k in 2:
		var any := false
		var x0 := floori(p.x - r - ox); var x1 := floori(p.x + r - ox); var y0 := floori(p.z - r - oz); var y1 := floori(p.z + r - oz)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var solid := x < 0 or y < 0 or x >= w or y >= h; var i := y * w + x
				if not solid:
					solid = top[i] > lo or (und[i] < hi and p.y < WALL - .1)
					if not solid and cyi[i]:
						var c := cyl[cyi[i] - 1]
						if c.w > lo:
							var dx := p.x - c.x; var dz := p.z - c.y; var l := sqrt(dx * dx + dz * dz)
							if l < c.z + r and l > .001: var s := (c.z + r) / l; p.x = c.x + dx * s; p.z = c.y + dz * s; any = true
						continue
				if not solid: continue
				var qx := clampf(p.x, ox + x, ox + x + 1); var qz := clampf(p.z, oz + y, oz + y + 1); var ax := p.x - qx; var az := p.z - qz; var q := ax * ax + az * az
				if q >= r * r: continue
				any = true
				if q > .000001: q = sqrt(q); var s := (r - q) / q; p.x += ax * s; p.z += az * s
				else:                                # centre is inside: shortest way out
					var a := p.x - ox - x; var b := p.z - oz - y; var m := minf(minf(a, 1 - a), minf(b, 1 - b))
					if m == a: p.x -= a + r
					elif m == 1 - a: p.x += 1 - a + r
					elif m == b: p.z -= b + r
					else: p.z += 1 - b + r
		if not any: break
	return p

func inside(p: Vector3, tall := 1.0) -> bool:            # is this point in something solid?
	var i := cell(p)
	if i < 0 or top[i] > p.y + STEP or (und[i] < p.y + tall and p.y < WALL - .1): return true
	if cyi[i]: var c := cyl[cyi[i] - 1]; return c.w > p.y + STEP and Vector2(p.x - c.x, p.z - c.y).length() < c.z - .05
	return false

# ------------------------------------------------------------ rays
func ray(o: Vector3, dir: Vector3, maxd: float) -> float:     # distance to the first solid thing, maxd if there is none; rn and rc tell more
	var t := _grid(o, dir, maxd, bare, bund, false)
	if solid:
		var q := solid.intersect_ray(o, dir)
		if q:
			var l: float = (q.position - o).dot(dir)
			if l >= 0 and l < t: t = l; rn = q.normal if q.normal.dot(dir) < 0 else -q.normal; rc = maxi(0, cell(q.position))
	return t
func clear(a: Vector3, b: Vector3) -> bool: var q := b - a; var l := q.length(); return l < .05 or _grid(a, q / l, l, top, und, true) >= l - .01      # can somebody walk here? Objects count as plain blocks

func _grid(o: Vector3, dir: Vector3, maxd: float, high: PackedFloat32Array, low: PackedFloat32Array, rough: bool) -> float:
	rc = -1; rn = -dir
	var x := floori(o.x - ox); var y := floori(o.z - oz)
	var sx := 1 if dir.x > 0 else -1; var sy := 1 if dir.z > 0 else -1
	var ix := absf(1.0 / dir.x) if absf(dir.x) > 1e-6 else 1e9; var iz := absf(1.0 / dir.z) if absf(dir.z) > 1e-6 else 1e9
	var tx := ((ox + x + 1 - o.x) if sx > 0 else (o.x - ox - x)) * ix; var tz := ((oz + y + 1 - o.z) if sy > 0 else (o.z - oz - y)) * iz
	var t := 0.0; var side := 0; var fl := 1e9
	if dir.y < -1e-6: fl = o.y / -dir.y                        # the ground
	while t < maxd:
		var t1 := minf(minf(tx, tz), maxd)
		if x < 0 or y < 0 or x >= w or y >= h:
			if o.y + dir.y * t < WALL and side: rc = 0; _side(side, sx, sy); return t
			if side: return maxd
		else:
			var i := y * w + x; var a := high[i]; var y0 := o.y + dir.y * t; var y1 := o.y + dir.y * t1
			if a > 0:
				if y0 < a: rc = i; _side(side, sx, sy); return t
				if y1 < a: rc = i; rn = Vector3.UP; return (a - o.y) / dir.y
			if fl <= t1: rc = i; rn = Vector3.UP; return fl
			var u := low[i]
			if u < VOID:
				if y0 > u and y0 < WALL: rc = i; _side(side, sx, sy); return t
				if y0 <= u and y1 > u: rc = i; rn = Vector3.DOWN; return (u - o.y) / dir.y
				if y0 >= WALL and y1 < WALL: rc = i; rn = Vector3.UP; return (WALL - o.y) / dir.y
			if rough and cyi[i]: var k := _cyl(cyl[cyi[i] - 1], o, dir, t1 + .001); if k >= 0 and k < maxd: rc = i; return k
		if t1 >= maxd: break
		t = t1
		if tx < tz: x += sx; tx += ix; side = 1
		else: y += sy; tz += iz; side = 2
	return maxd

func _side(s: int, sx: int, sy: int) -> void:
	if s == 1: rn = Vector3(-sx, 0, 0)
	elif s == 2: rn = Vector3(0, 0, -sy)

func _cyl(c: Vector4, o: Vector3, dir: Vector3, maxt: float) -> float:
	var px := o.x - c.x; var pz := o.z - c.y; var a := dir.x * dir.x + dir.z * dir.z; var best := -1.0
	if a > 1e-9:
		var b := px * dir.x + pz * dir.z; var q := b * b - a * (px * px + pz * pz - c.z * c.z)
		if q < 0: return -1.0
		var t := (-b - sqrt(q)) / a
		if t >= 0 and t <= maxt and o.y + dir.y * t < c.w: rn = Vector3(px + dir.x * t, 0, pz + dir.z * t).normalized(); return t
	if dir.y < -1e-6:
		var t := (c.w - o.y) / dir.y
		if t >= 0 and t <= maxt and Vector2(px + dir.x * t, pz + dir.z * t).length() < c.z: rn = Vector3.UP; best = t
	return best

func sees(a: Vector3, b: Vector3) -> bool: var q := b - a; var l := q.length(); return l < .05 or ray(a, q / l, l) >= l - .01

# ------------------------------------------------------------ ways
func height(i: int) -> float: return maxf(top[i], cyl[cyi[i] - 1].w) if cyi[i] else top[i]
func open(i: int) -> bool: return height(i) < 3.0

func build_nav() -> void:
	nav = AStar2D.new(); nav.reserve_space(w * h)
	for i in w * h: if open(i): nav.add_point(i, Vector2(i % w, i / w), 1.0 + .5 * _tight(i))
	for i in w * h:
		if not open(i): continue
		var x := i % w; var y := i / w; var a := height(i)
		for q: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var nx := x + q.x; var ny := y + q.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h: continue
			var j := ny * w + nx
			if not open(j) or height(j) > a + 1.02: continue
			if q.x and q.y:                      # no cutting corners
				var k := y * w + nx; var l := ny * w + x
				if absf(height(k) - a) > .1 or absf(height(l) - a) > .1 or absf(height(j) - a) > .1 or und[k] < VOID or und[l] < VOID: continue
			if minf(und[j], und[i]) < maxf(height(i), height(j)) + 1.6: continue
			nav.connect_points(i, j, false)

func _tight(i: int) -> float:              # keep a little away from walls
	var n := 0.0
	for q: int in [1, -1, w, -w]: var j := i + q; if j >= 0 and j < w * h and height(j) > top[i] + STEP: n += 1
	return n

func way(a: Vector3, b: Vector3) -> PackedInt64Array:
	if not nav: build_nav()
	var i := cell(a); var j := cell(b)
	if i < 0 or j < 0: return PackedInt64Array()
	if not nav.has_point(i): i = nav.get_closest_point(Vector2(i % w, i / w))
	if not nav.has_point(j): j = nav.get_closest_point(Vector2(j % w, j / w))
	return nav.get_id_path(i, j, true)

func reach(from: int) -> PackedByteArray:          # all cells that can be walked to
	if not nav: build_nav()
	var seen := PackedByteArray(); seen.resize(w * h); var q := [from]
	if from < 0 or not nav.has_point(from): return seen
	seen[from] = 1
	while q: for j in nav.get_point_connections(q.pop_back()): if not seen[j]: seen[j] = 1; q.append(j)
	return seen

# ------------------------------------------------------------ what is wrong with it?
# [[english, german, cell or -1, mode or ""], …]   mode "" = the map cannot be used at all
func problems() -> Array:
	var out := []; var say := func(en: String, de: String, c := -1, mode := "") -> void: out.append([en, de, c, mode])
	var s: Array = spawns.a + spawns.b + spawns.f
	for y in h: for x in w: if (x == 0 or y == 0 or x == w - 1 or y == h - 1) and top[y * w + x] < WALL: say.call("The outer edge must be wall.", "Der äußere Rand muss Wand sein.", y * w + x); y = h; break
	if s.is_empty(): say.call("No starting places.", "Keine Startplätze."); return out
	var home: Vector3 = s[0][0]; var seen := reach(cell(home))
	for k: String in ["a", "b", "f"]:
		for e in spawns[k]:
			var c := cell(e[0])
			if not open(c) or cyi[c] or und[c] < 1.8: say.call("A start is inside something.", "Ein Start steckt in etwas drin.", c)
			elif not seen[c]: say.call("A start cannot be reached.", "Ein Start ist nicht erreichbar.", c)
			elif spring[c]: say.call("A start is on a spring.", "Ein Start liegt auf einer Sprungfeder.", c)
	for e in sites: if not seen[cell(e)]: say.call("A bomb site cannot be reached.", "Ein Ladungsplatz ist nicht erreichbar.", cell(e), "circuit")
	for e in heals: if not seen[cell(e)]: say.call("A plaster cannot be reached.", "Ein Pflaster ist nicht erreichbar.", cell(e))
	var n := 0
	for i in w * h: if open(i) and seen[i]: n += 1
	if n < 60: say.call("There is hardly any room to walk.", "Es gibt kaum Platz zum Laufen.")
	for m: String in ["circuit", "escort", "paintball"]:
		if spawns.a.size() < 4: say.call("Needs 4 red starts, has %d." % spawns.a.size(), "Braucht 4 rote Starts, hat %d." % spawns.a.size(), -1, m)
		if spawns.b.size() < 4: say.call("Needs 4 blue starts, has %d." % spawns.b.size(), "Braucht 4 blaue Starts, hat %d." % spawns.b.size(), -1, m)
	if s.size() < 8: say.call("Needs 8 starts in total, has %d." % s.size(), "Braucht zusammen 8 Starts, hat %d." % s.size(), -1, "ladder")
	if sites.is_empty() or sites.size() > 2: say.call("Needs 1 or 2 bomb sites.", "Braucht 1 oder 2 Ladungsplätze.", -1, "circuit")
	for a in spawns.a:
		var hit := false
		for b in spawns.b:
			if a[0].distance_to(b[0]) < 10: say.call("Red and blue start too close together.", "Rot und Blau starten zu nah beieinander.", cell(a[0]), "circuit"); hit = true; break
			if sees(a[0] + Vector3.UP * 1.4, b[0] + Vector3.UP * 1.4): say.call("Red and blue see each other at the start.", "Rot und Blau sehen sich schon am Start.", cell(a[0]), "circuit"); hit = true; break
		if hit: break
	if path.size() < 2 or path_len < 16: say.call("The cart needs a track of at least 16 m from red to blue.", "Der Karren braucht eine Strecke von mindestens 16 m von Rot nach Blau.", -1, "escort")
	else:
		for i in ceili(path_len * 2):
			var p := on_path(i * .5); var bad := false
			for q in [Vector3.ZERO, Vector3(.8, 0, 0), Vector3(-.8, 0, 0), Vector3(0, 0, .8), Vector3(0, 0, -.8)]:
				var c := cell(p + q)
				if c < 0 or cyi[c] or height(c) > p.y + .3 or height(c) < p.y - .3 or und[c] < VOID: bad = true
			if bad: say.call("The track needs flat ground, 1 field free on each side.", "Die Strecke braucht ebenen Boden und links und rechts 1 freies Feld.", cell(p), "escort"); break
	return out

func modes() -> Array:                    # games that can be played here
	var p := problems()
	if p.any(func(x: Array) -> bool: return x[3] == ""): return []
	return MODES.keys().filter(func(m: String) -> bool: return not p.any(func(x: Array) -> bool: return x[3] == m))
