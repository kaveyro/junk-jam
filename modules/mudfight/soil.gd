extends RefCounted
# The ground of the artillery game: a field of distances (negative = solid) that only knows its seed and a list of round bites and dollops.
# Every computer rebuilds the same ground from K and S.o. One entry of the list is one int: x, y and r in sixteenths and a sign.
const C := .25                # size of a cell
const LOW := -9.0
const HIGH := 11.0
const D := 3.4                # depth of the set
const CH := 16                # columns per piece of mesh
var W := 20.0                 # half width
var sd := 1
var kind := 0
var nx := 0
var ny := 0
var f := PackedFloat32Array()
var dep := PackedFloat32Array()        # how far below the untouched surface, decides which layer is seen
var cream := PackedByteArray()
var isl: Array = []           # [x, y top, half width, thickness]
var done := 0
var dirty := {}
var _a := PackedFloat32Array()

func start(w: float, seed_: int, k: int, isles := true) -> void:
	W = w; sd = seed_; kind = k; nx = int(W * 2 / C) + 1; ny = int((HIGH - LOW) / C) + 1; f.resize(nx * ny); dep.resize(nx * ny); cream.resize(nx * ny); cream.fill(0); done = 0
	var g := RandomNumberGenerator.new(); g.seed = sd; _a.clear(); isl.clear()
	for i in 6: _a.append(g.randf() * TAU)
	if isles:
		var n := 2 if W < 18 else 3
		for i in n: isl.append([(i - (n - 1) / 2.0) * W * (1.15 if n == 2 else .62) + g.randf_range(-1.2, 1.2), 5.2 + g.randf_range(-.6, .9) + (1.2 if n == 3 and i == 1 else 0.0), g.randf_range(2.3, 3.0), 1.25])
	for x in nx:
		var px := -W + x * C; var h := top0(px)
		for y in ny:
			var py := LOW + y * C; var d := (py - h) * .8; var q := h - py
			for s: Array in isl:
				var a := Vector2(absf(px - s[0]) - s[2] + .5, absf(py - s[1] + s[3] / 2) - s[3] / 2 + .5); var e := Vector2(maxf(a.x, 0), maxf(a.y, 0)).length() + minf(maxf(a.x, a.y), 0) - .5
				if e < d: d = e; q = s[1] - py
			f[y * nx + x] = clampf(d, -3, 3); dep[y * nx + x] = q
	for c in chunks(): dirty[c] = true

func top0(x: float) -> float:          # hills; the ends run down into the cocoa
	var u := x / W; var h := 0.0
	match kind:
		0: h = 1.2 + 1.5 * sin(x * .33 + _a[0]) + .7 * sin(x * .71 + _a[1]) + .25 * sin(x * 1.7 + _a[2])
		1: h = .9 + 1.7 * smoothstep(-.35, .35, sin(x * .42 + _a[0])) * 1.6 + .25 * sin(x * .8 + _a[1])
		2: h = 1.0 + [0.0, 1.5, 3.0, .8, 2.2, 1.0, 2.6, .3][posmod(floori(x / 4.6 + _a[0]), 8)] * 1.0
	return h - 11.0 * smoothstep(.86, 1.0, absf(u))

func chunks() -> int: return ceili((nx - 1) / float(CH))
func at(x: float, y: float) -> float:   # distance, negative inside
	var u := (x + W) / C; var v := (y - LOW) / C
	if u < 0 or u >= nx - 1 or v >= ny - 1: return 3.0
	if v < 0: return -3.0
	var i := int(u); var j := int(v); u -= i; v -= j; var k := j * nx + i
	return lerpf(lerpf(f[k], f[k + 1], u), lerpf(f[k + nx], f[k + nx + 1], u), v)
func solid(p: Vector2) -> bool: return at(p.x, p.y) < 0
func normal(p: Vector2) -> Vector2:
	var n := Vector2(at(p.x + .3, p.y) - at(p.x - .3, p.y), at(p.x, p.y + .3) - at(p.x, p.y - .3)); return n.normalized() if n.length() > .01 else Vector2.UP * -1
func top(x: float, from := HIGH) -> float:          # first ground below a height, LOW - 9 if there is none
	var y := from
	while y > LOW:
		if at(x, y) < 0: break
		y -= .12
	if y <= LOW: return LOW - 9
	for i in 4: y += .03; if at(x, y) >= 0: break
	return y

static func code(p: Vector2, r: float, add := false) -> int: return clampi(roundi((p.x + 32) * 16), 0, 1023) | clampi(roundi((p.y + 16) * 16), 0, 1023) << 10 | clampi(roundi(r * 16), 1, 127) << 20 | int(add) << 27
func dig(c: int) -> void:
	var p := Vector2((c & 1023) / 16.0 - 32, (c >> 10 & 1023) / 16.0 - 16); var r := (c >> 20 & 127) / 16.0; var add := c >> 27 & 1; done += 1; var m := r + .8
	var x0 := maxi(0, int((p.x - m + W) / C)); var x1 := mini(nx - 1, int((p.x + m + W) / C) + 1); var y0 := maxi(0, int((p.y - m - LOW) / C)); var y1 := mini(ny - 1, int((p.y + m - LOW) / C) + 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var q := Vector2(-W + x * C, LOW + y * C) - p; var k := y * nx + x; var d := q.length() + .09 * sin(q.angle() * 5 + p.x * 3) - r
			if add:
				if d < f[k]: f[k] = d; cream[k] = 1
			elif -d > f[k]: f[k] = -d
	for x in range(maxi(0, x0 - 1) / CH, mini(nx - 2, x1) / CH + 1): dirty[x] = true
func follow(o: PackedInt32Array) -> void: while done < o.size(): dig(o[done])

# One piece of the picture: front, and a wall around every edge. Vertex colour: R depth of the layer, G cream; UV2.x distance to the edge.
func mesh(c: int) -> ArrayMesh:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var U2 := PackedVector2Array(); var z := D / 2
	var x0 := c * CH; var x1 := mini(nx - 1, x0 + CH)
	for x in range(x0, x1):
		var run := -1
		for y in ny - 1:
			var k := y * nx + x; var a := f[k]; var b := f[k + 1]; var e := f[k + nx + 1]; var g := f[k + nx]; var full := a < -.55 and b < -.55 and e < -.55 and g < -.55 and not (cream[k] or cream[k + 1] or cream[k + nx] or cream[k + nx + 1])
			if full:
				if run < 0: run = y
				if y < ny - 2: continue
			if run >= 0:
				var y1 := y + 1 if full else y; _quad(V, N, U, U2, x, run, y1); run = -1
				if full: continue
			var s := int(a < 0) | int(b < 0) << 1 | int(e < 0) << 2 | int(g < 0) << 3
			if s == 0: continue
			var P := [Vector2(x, y), Vector2(x + 1, y), Vector2(x + 1, y + 1), Vector2(x, y + 1)]; var F := [a, b, e, g]; var I := [k, k + 1, k + nx + 1, k + nx]; var poly := []; var cut := []
			for i in 4:
				var j := (i + 1) % 4
				if F[i] < 0: poly.append([P[i], dep[I[i]], F[i], cream[I[i]]])
				if (F[i] < 0) != (F[j] < 0): var t: float = F[i] / (F[i] - F[j]); var q := [(P[i] as Vector2).lerp(P[j], t), lerpf(dep[I[i]], dep[I[j]], t), 0.0, cream[I[i]] | cream[I[j]]]; poly.append(q); cut.append([q, F[i] < 0])
			for i in range(1, poly.size() - 1):
				for q: Array in [poly[0], poly[i + 1], poly[i]]: _v(V, N, U, U2, q, z, Vector3.BACK)
			for i in cut.size():                          # solid -> air, then air -> solid makes one edge
				if not cut[i][1]: continue
				var A: Array = cut[i][0]; var B: Array = cut[(i + 1) % cut.size()][0]; var t: Vector2 = B[0] - A[0]
				if t.length() < .001: continue
				var na := _n(A[0]); var nb := _n(B[0])
				for q: Array in [[A, z, na], [B, z, nb], [B, -z, nb], [A, z, na], [B, -z, nb], [A, -z, na]]: _v(V, N, U, U2, q[0], q[1], q[2])
	if V.is_empty(): return null
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_TEX_UV2] = U2
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m
func _n(q: Vector2) -> Vector3: var n := normal(Vector2(-W + q.x * C, LOW + q.y * C)); return Vector3(n.x, n.y, 0)
func _v(V: PackedVector3Array, N: PackedVector3Array, U: PackedVector2Array, U2: PackedVector2Array, q: Array, z: float, n: Vector3) -> void:
	V.append(Vector3(-W + q[0].x * C, LOW + q[0].y * C, z)); N.append(n); U.append(Vector2(q[1], float(q[3]))); U2.append(Vector2(q[2], z))
func _quad(V: PackedVector3Array, N: PackedVector3Array, U: PackedVector2Array, U2: PackedVector2Array, x: int, y0: int, y1: int) -> void:
	var q := []
	for p: Vector2i in [Vector2i(x, y0), Vector2i(x + 1, y0), Vector2i(x + 1, y1), Vector2i(x, y1)]: q.append([Vector2(p), dep[p.y * nx + p.x], -1.0, 0])
	for i: int in [0, 2, 1, 0, 3, 2]: _v(V, N, U, U2, q[i], D / 2, Vector3.BACK)
