extends RefCounted
# Junk around a playfield. All things of a scene are baked into one mesh with vertex colours, so the whole set costs one draw call.
#   const Junk = preload("res://kits/junk.gd")
#   var j := Junk.new(); j.thing("mug", Vector3(4, 0, 2), .3); j.bake(self)          or simply   decor(Junk.KITCHEN, …) of the arena kit
const KITCHEN := ["mug", "can", "jar", "lemon", "egg", "spoon", "plate", "pot"]
const PICNIC := ["apple", "berry", "jar", "mug", "plate", "spoon", "lemon"]
const LAUNDRY := ["spool", "sock", "soap", "button", "peg", "spool"]
const TOYS := ["brick", "die", "ball", "crayon", "domino", "tree", "ring"]
const TOOLS := ["nut", "screw", "battery", "bulb", "tape", "pencil", "can"]
const DESK := ["books", "tape", "pencil", "mug", "cassette", "spool", "bulb"]
const YARD := ["pot", "tree", "ball", "apple", "books", "can"]
const FLAT := ["spoon", "plate", "crayon", "pencil", "domino", "button", "peg", "battery", "cassette", "screw", "sock"]    # may lie in front, hides nothing
const COL := [Color("#d9503a"), Color("#1f8a83"), Color("#e8ac34"), Color("#4a7fc0"), Color("#8c5bb0"), Color("#5da856"), Color("#e07a9a")]
const WOOD := Color("#c98d53"); const DARK := Color("#3a2a24"); const WHITE := Color("#efe6d2"); const METAL := Color("#a9b0b6")
var V := PackedVector3Array()
var N := PackedVector3Array()
var C := PackedColorArray()
var I := PackedInt32Array()
var base := Transform3D()

func part(m: Mesh, c: Color, pos := Vector3.ZERO, sc := Vector3.ONE, rot := Vector3.ZERO) -> void:
	var a := m.surface_get_arrays(0); var x := base * Transform3D(Basis.from_euler(rot) * Basis.from_scale(sc), pos); var n0 := V.size()
	V.append_array(x * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)); N.append_array(Transform3D(x.basis.inverse().transposed(), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	var k := PackedColorArray(); k.resize(V.size() - n0); k.fill(c); C.append_array(k)
	var q: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var i0 := I.size(); I.resize(i0 + q.size())
	for i in q.size(): I[i0 + i] = q[i] + n0
func box(size: Vector3, c: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, r := .1) -> void: part(Make.round_box(size, r), c, pos, Vector3.ONE, rot)
func tube(r1: float, r2: float, h: float, c: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, seg := 18) -> void: part(Make.tube(r1, r2, h, seg), c, pos, Vector3.ONE, rot)
func ball(r: float, c: Color, pos := Vector3.ZERO, sc := Vector3.ONE) -> void: part(SMALL if r < .3 else BIG, c, pos, sc * r)
static var SMALL := _ball(8, 4)
static var BIG := _ball(20, 10)
static func _ball(a: int, b: int) -> SphereMesh: var m := SphereMesh.new(); m.radius = 1; m.height = 2; m.radial_segments = a; m.rings = b; return m

func bake(to: Node, rough := .5) -> MeshInstance3D:
	if V.is_empty(): return null
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_COLOR] = C; arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var k := StandardMaterial3D.new(); k.vertex_color_use_as_albedo = true; k.vertex_color_is_srgb = true; k.roughness = rough; k.rim_enabled = true; k.rim = .3
	return Make.add(to, m, k)

func thing(kind: String, pos: Vector3, yaw := 0.0, s := 1.0, k := 0) -> void:       # about as big as a figure or bigger; k picks the colour
	base = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * s), pos); var c: Color = COL[k % COL.size()]; var c2: Color = COL[(k + 2) % COL.size()]; var side := Vector3(0, 0, PI / 2)
	match kind:
		"mug": tube(1.15, 1.0, 2.2, c, Vector3(0, 1.1, 0)); tube(1.0, 1.0, .04, DARK, Vector3(0, 2.2, 0)); part(Make.ring(.42, .68), c, Vector3(1.25, 1.1, 0), Vector3.ONE, Vector3(PI / 2, 0, 0)); tube(1.17, 1.13, .3, WHITE, Vector3(0, 1.5, 0))
		"can": tube(1, 1, 2.5, METAL, Vector3(0, 1.25, 0)); tube(1.03, 1.03, 1.7, c, Vector3(0, 1.25, 0)); tube(1.05, 1.05, .5, WHITE, Vector3(0, 1.3, 0)); tube(.85, .85, .06, METAL.darkened(.2), Vector3(0, 2.5, 0))
		"jar": tube(.95, .95, 1.7, c.lightened(.1), Vector3(0, .85, 0)); tube(.8, .95, .25, c.lightened(.25), Vector3(0, 1.8, 0)); tube(.92, .92, .4, WHITE, Vector3(0, 2.1, 0)); box(Vector3(1.1, .7, .1), WHITE, Vector3(0, .9, .92), Vector3.ZERO, .04)
		"lemon": ball(.8, Color("#e9c93a"), Vector3(0, .75, 0), Vector3(1.35, 1, 1)); ball(.25, Color("#d9b52e"), Vector3(1.1, .78, 0))
		"egg": ball(.85, Color("#ead9be"), Vector3(0, 1.1, 0), Vector3(1, 1.25, 1)); tube(.75, .5, .7, c, Vector3(0, .35, 0))
		"spoon": box(Vector3(.4, .16, 3.6), METAL, Vector3(0, .12, .8)); ball(.85, METAL, Vector3(0, .14, -1.7), Vector3(1, .22, 1.35)); ball(.68, METAL.darkened(.25), Vector3(0, .24, -1.7), Vector3(1, .14, 1.35))
		"plate": tube(2.3, 1.6, .28, WHITE, Vector3(0, .14, 0), Vector3.ZERO, 28); part(Make.ring(1.75, 1.95), c, Vector3(0, .24, 0), Vector3(1, .3, 1)); ball(.5, c2, Vector3(.4, .5, .2)); ball(.4, Color("#a5673b"), Vector3(-.5, .42, -.3), Vector3(1.4, .8, 1))
		"pot":
			tube(1.25, .9, 1.5, Color("#b8623c"), Vector3(0, .75, 0)); tube(1.4, 1.4, .4, Color("#c57047"), Vector3(0, 1.6, 0)); tube(1.2, 1.2, .05, DARK, Vector3(0, 1.8, 0))
			for i in 6: ball(.5, Color("#4f9a4d").lightened(i % 3 * .1), Vector3(cos(i * 1.05) * .6, 2.2 + i % 2 * .5, sin(i * 1.05) * .6), Vector3(1, 1.2, 1))
		"apple": ball(1.0, c if k % 7 in [0, 2, 5] else COL[0], Vector3(0, .95, 0), Vector3(1.1, 1, 1.1)); tube(.07, .07, .5, DARK, Vector3(0, 2.05, 0), Vector3(0, 0, .2)); ball(.29, COL[5], Vector3(.3, 2.1, 0), Vector3(1.4, .4, .8))
		"berry":
			tube(.95, .25, 1.4, COL[0], Vector3(0, .8, 0)); ball(.94, COL[0], Vector3(0, 1.45, 0), Vector3(1, .55, 1)); for i in 5: ball(.28, COL[5], Vector3(cos(i * 1.26) * .5, 1.95, sin(i * 1.26) * .5), Vector3(1.4, .5, 1))
			for i in 9: ball(.08, Color("#f2d27a"), Vector3(cos(i * 2.4) * (.55 + i * .03), .6 + i * .1, sin(i * 2.4) * (.55 + i * .03)))
		"spool": tube(1.1, 1.1, .3, WOOD, Vector3(0, .15, 0)); tube(1.1, 1.1, .3, WOOD, Vector3(0, 2.0, 0)); tube(.85, .85, 1.6, c, Vector3(0, 1.05, 0)); tube(.88, .88, .2, c.darkened(.15), Vector3(0, .8, 0)); tube(.88, .88, .2, c.darkened(.15), Vector3(0, 1.4, 0)); tube(.3, .3, .05, DARK, Vector3(0, 2.15, 0))
		"sock":
			for i in 4: box(Vector3(1.1, .5, .5), c if i % 2 else WHITE, Vector3(0, .3, i * .5 - 1.2), Vector3.ZERO, .22)
			box(Vector3(1.1, .55, 1.2), c, Vector3(.1, .3, 1.1), Vector3(0, .3, 0), .27); box(Vector3(1.6, .55, 1.0), c, Vector3(.7, .3, 1.5), Vector3.ZERO, .27)
		"soap": box(Vector3(2.4, .9, 1.5), Color("#e9a9b8"), Vector3(0, .45, 0), Vector3.ZERO, .4); box(Vector3(1.4, .1, .7), Color("#f2c4ce"), Vector3(0, .9, 0), Vector3.ZERO, .05); for i in 5: ball(.2 + i % 3 * .12, Color("#e4f0f4"), Vector3(-1.1 + i * .5, 1.0 + i % 2 * .15, .5 - i % 3 * .5))
		"button": tube(1.1, 1.15, .3, c, Vector3(0, .15, 0), Vector3.ZERO, 24); part(Make.ring(.85, 1.1), c.lightened(.15), Vector3(0, .3, 0), Vector3(1, .7, 1)); for i in 4: tube(.14, .14, .05, DARK, Vector3([-.28, .28][i % 2], .31, [-.28, .28][i / 2]))
		"peg":
			for z: float in [-.22, .22]: box(Vector3(2.8, .28, .3), WOOD.lightened(.1), Vector3(0, .2, z), Vector3(0, z * .25, 0), .08)
			box(Vector3(.5, .4, .85), METAL, Vector3(-.2, .22, 0), Vector3.ZERO, .1)
		"brick":
			box(Vector3(2.9, 1.1, 1.9), c, Vector3(0, .55, 0), Vector3.ZERO, .08); for i in 6: tube(.32, .32, .25, c.lightened(.08), Vector3(i % 3 * .95 - .95, 1.2, i / 3 * .95 - .47), Vector3.ZERO, 14)
			if k % 3 == 0: box(Vector3(1.9, 1.1, 1.9), c2, Vector3(.45, 1.68, 0), Vector3.ZERO, .08); for i in 4: tube(.32, .32, .25, c2.lightened(.08), Vector3(i % 2 * .95 - .02, 2.33, i / 2 * .95 - .47), Vector3.ZERO, 14)
		"die":
			box(Vector3(1.8, 1.8, 1.8), WHITE, Vector3(0, .9, 0), Vector3.ZERO, .3)
			for i in 5: ball(.18, DARK, Vector3([-.45, .45, 0, -.45, .45][i], 1.76, [-.45, -.45, 0, .45, .45][i]), Vector3(1, .4, 1))
			for i in 3: ball(.18, DARK, Vector3(-.45 + i * .45, .45 + i * .45, .86), Vector3(1, 1, .4))
		"ball": ball(1.1, c, Vector3(0, 1.1, 0)); part(Make.ring(1.02, 1.16), WHITE, Vector3(0, 1.1, 0), Vector3(1, 1.6, 1), Vector3(.5, 0, .3)); part(Make.ring(1.0, 1.14), c2, Vector3(0, 1.1, 0), Vector3(1, 1.2, 1), Vector3(1.3, 0, -.6))
		"crayon": tube(.36, .36, 2.8, c, Vector3(0, .36, 0), side); tube(.375, .375, 1.7, c.lightened(.25), Vector3(0, .36, 0), side); tube(.36, .08, .6, c, Vector3(1.7, .36, 0), side)
		"domino":
			box(Vector3(3.0, .45, 1.5), DARK, Vector3(0, .23, 0), Vector3.ZERO, .12); box(Vector3(.06, .04, 1.2), WHITE, Vector3(0, .46, 0), Vector3.ZERO, .02); for i in 2 + k % 3: ball(.15, WHITE, Vector3(-.4 - i % 2 * .65, .46, -.35 + i / 2 * .7), Vector3(1, .3, 1))
			for i in 1 + k % 4: ball(.15, WHITE, Vector3(.4 + i % 2 * .65, .46, -.35 + i / 2 * .7), Vector3(1, .3, 1))
		"tree": tube(.22, .28, .8, WOOD.darkened(.2), Vector3(0, .4, 0)); for i in 3: tube(.05, 1.15 - i * .25, 1.2, Color("#3f8a58").lightened(i * .07), Vector3(0, 1.2 + i * .75, 0))
		"ring":
			tube(1.2, 1.3, .3, WOOD, Vector3(0, .15, 0)); tube(.14, .14, 2.6, WOOD, Vector3(0, 1.3, 0)); for i in 4: part(Make.ring(.35, 1.05 - i * .15), COL[(k + i) % 7], Vector3(0, .55 + i * .5, 0), Vector3(1, 1.3, 1))
			ball(.28, COL[0], Vector3(0, 2.7, 0))
		"nut": tube(1.1, 1.1, .8, METAL, Vector3(0, .4, 0), Vector3.ZERO, 6); tube(.6, .6, .04, DARK, Vector3(0, .8, 0)); part(Make.ring(.55, .7), METAL.lightened(.2), Vector3(0, .78, 0), Vector3(1, .5, 1))
		"screw": tube(.75, .75, .4, METAL, Vector3(-1.4, .75, 0), side, 6); tube(.36, .36, 2.6, METAL.darkened(.1), Vector3(0, .45, 0), Vector3(0, 0, PI / 2 + .15)); for i in 5: tube(.43, .43, .1, METAL.lightened(.1), Vector3(-.4 + i * .4, .51 - i * .06, 0), Vector3(0, 0, PI / 2 + .15))
		"battery": tube(.6, .6, 2.0, DARK, Vector3(-.3, .6, 0), side); tube(.6, .6, .8, Color("#d9983a"), Vector3(1.1, .6, 0), side); tube(.22, .22, .2, METAL, Vector3(1.6, .6, 0), side)
		"bulb": ball(.95, Color("#f0dc9a"), Vector3(0, 1.75, 0), Vector3(1, 1.1, 1)); tube(.7, .45, .5, Color("#f0dc9a"), Vector3(0, .95, 0)); tube(.46, .46, .7, METAL, Vector3(0, .4, 0)); for i in 3: tube(.5, .5, .08, METAL.darkened(.25), Vector3(0, .2 + i * .2, 0))
		"tape": part(Make.ring(.8, 1.5), c, Vector3(0, .5, 0), Vector3(1, 1.5, 1)); tube(1.44, 1.44, .75, c.lightened(.1), Vector3(0, .5, 0), Vector3.ZERO, 26); tube(.85, .85, .78, WOOD.lightened(.2), Vector3(0, .5, 0)); tube(.72, .72, .8, DARK, Vector3(0, .5, 0))
		"pencil": tube(.32, .32, 4.0, c, Vector3(0, .32, 0), side, 6); tube(.32, .08, .7, WOOD.lightened(.25), Vector3(2.35, .32, 0), side, 6); tube(.1, .02, .25, DARK, Vector3(2.65, .32, 0), side, 6); tube(.34, .34, .3, METAL, Vector3(-2.1, .32, 0), side); tube(.32, .32, .4, Color("#e58a9a"), Vector3(-2.4, .32, 0), side)
		"cassette": box(Vector3(3.2, .5, 2.1), DARK.lightened(.1), Vector3(0, .25, 0), Vector3.ZERO, .12); box(Vector3(2.7, .06, 1.3), c, Vector3(0, .5, -.15), Vector3.ZERO, .03); box(Vector3(2.7, .07, .3), WHITE, Vector3(0, .5, -.5), Vector3.ZERO, .03); for x: float in [-.6, .6]: tube(.3, .3, .08, WHITE, Vector3(x, .52, .1))
		"books":
			for i in 2 + k % 3: var w := 3.3 - i * .25; base = Transform3D(Basis(Vector3.UP, yaw + sin(k * 3.0 + i * 2.0) * .22) * Basis.from_scale(Vector3.ONE * s), pos + Vector3.UP * i * .62 * s); box(Vector3(w, .62, w * .72), COL[(k + i * 2) % 7], Vector3(0, .31, 0), Vector3.ZERO, .08); box(Vector3(w - .1, .44, w * .72 - .1), WHITE, Vector3(.08, .31, .07), Vector3.ZERO, .03)
		_: push_error("no such junk: " + kind)
	base = Transform3D()
