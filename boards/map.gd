# A board as data: fields along curves, who leads where, how far it is. No picture, no rules.
# <id>.json:  main = closed curve through pts [x, z, (y)] with n fields, f = one letter per field; ways = side paths between two fields (n fields in between, numbered on after the main ones);
#   holes [[from, to], …] (letter o); mech = what only this board has: train (a, b, rail) | hob (plates, box) | mower (at) | tide (box, to); props [[kind, x, z, y, degrees, size, colour], …], see scene.gd
#   letters: c coins, t trap, g present, i junk stall, d duel, e event, x swap, o hole, r platform, h hot plate.  Vending machines only stop on c.
var id := ""
var d := {}                       # the JSON file
var nodes: Array = []             # {p: Vector3, t: String, n: [next], b: [back], w: way (0 = main)}
var ways: Array = []              # names
var holes := {}                   # field -> field
var _dist := {}

static func all() -> Array:
	var a := []
	for f in DirAccess.get_files_at("res://boards"): if f.ends_with(".json"): a.append(f.get_basename())
	a.sort(); return a

static func read(id_: String) -> RefCounted:
	var m: RefCounted = load("res://boards/map.gd").new(); m.id = id_; m._make(JSON.parse_string(FileAccess.get_file_as_string("res://boards/%s.json" % id_))); return m

static func v(a: Array) -> Vector3: return Vector3(a[0], a[2] if a.size() > 2 else 0.0, a[1])

static func curve(pts: Array, closed: bool) -> PackedVector3Array:       # smooth line through all points, finely divided
	var o := PackedVector3Array(); var n := pts.size()
	for i in (n if closed else n - 1):
		var g := func(k: int) -> Vector3: return pts[posmod(k, n)] if closed else pts[clampi(k, 0, n - 1)]
		for s in 24: o.append((g.call(i) as Vector3).cubic_interpolate(g.call(i + 1), g.call(i - 1), g.call(i + 2), s / 24.0))
	o.append(pts[0] if closed else pts[n - 1]); return o

static func along(c: PackedVector3Array, n: int, closed: bool) -> Array:  # n points at equal distances (open: without the two ends)
	var l := PackedFloat32Array([0.0])
	for i in range(1, c.size()): l.append(l[i - 1] + c[i].distance_to(c[i - 1]))
	var total := l[l.size() - 1]; var o := []; var k := 0
	for i in n:
		var want := total * (float(i) / n if closed else float(i + 1) / (n + 1))
		while k < l.size() - 2 and l[k + 1] < want: k += 1
		o.append(c[k].lerp(c[k + 1], (want - l[k]) / maxf(.0001, l[k + 1] - l[k])))
	return o

func _make(j: Dictionary) -> void:
	d = j; var m: Dictionary = d.main; var n := int(m.n); var p := along(curve(m.pts.map(v), true), n, true)
	for i in n: nodes.append({"p": p[i], "t": m.f[i], "n": [(i + 1) % n], "b": [posmod(i - 1, n)], "w": 0})
	ways = [m.name]
	for w: Dictionary in d.get("ways", []):
		ways.append(w.name); var a := int(w.from); var b := int(w.to); var pts: Array = [nodes[a].p] + w.pts.map(v) + [nodes[b].p]; var q := along(curve(pts, false), int(w.n), false); var last := a
		for i in q.size(): nodes.append({"p": q[i], "t": w.f[i], "n": [], "b": [last], "w": ways.size() - 1}); nodes[last].n.append(nodes.size() - 1); last = nodes.size() - 1
		nodes[last].n.append(b); nodes[b].b.append(last)
	for h in d.get("holes", []): holes[int(h[0])] = int(h[1])

func dist(a: int, b: int) -> int:         # fields to walk from a to b
	if not _dist.has(b):
		var t := {b: 0}; var q := [b]
		while q: var x: int = q.pop_front(); for y in nodes[x].b: if not t.has(y): t[y] = t[x] + 1; q.append(y)
		_dist[b] = t
	return _dist[b].get(a, 99)

func near(a: int, b: int) -> int: return mini(dist(a, b), dist(b, a))
func type(i: int) -> String: return nodes[i].t
func pos(i: int) -> Vector3: return nodes[i].p

var _rail := PackedVector3Array()
func rail() -> PackedVector3Array:        # from station a to station b
	if _rail.is_empty(): var m: Dictionary = d.mech; _rail = curve([nodes[int(m.a)].p] + m.rail.map(v) + [nodes[int(m.b)].p], false)
	return _rail
func rail_at(f: float) -> Vector3:
	var r := rail(); f = smoothstep(0, 1, clampf(f, 0, 1)) * (r.size() - 1); var i := mini(int(f), r.size() - 2); return r[i].lerp(r[i + 1], f - i)
