class_name Prop
# Absurd junk with a body: physical shapes and a baked picture (one draw call each). x right, y up, z towards the camera, centre near 0.
#   ph.body(p, Prop.shapes("cow"), Prop.opt("cow", {"tag": "cow"}))      Prop.node("cow")
const Junk = preload("res://kits/junk.gd")
const ALL := ["fridge", "piano", "cow", "duck", "toaster", "tv", "washer", "sofa", "anvil", "toilet", "tub", "tire", "banana", "cake", "gnome", "crate", "book", "cheese", "fish", "teapot", "cactus", "dumbbell", "bowling", "melon", "suitcase", "plank", "pigeon", "vase", "gold", "cup", "plates", "egg"]
const NAMES := {"fridge": ["Fridge", "Kühlschrank"], "piano": ["Piano", "Klavier"], "cow": ["Cow", "Kuh"], "duck": ["Rubber duck", "Badeente"], "toaster": ["Toaster", "Toaster"], "tv": ["Telly", "Glotze"], "washer": ["Washing machine", "Waschmaschine"], "sofa": ["Sofa", "Sofa"], "anvil": ["Anvil", "Amboss"], "toilet": ["Toilet", "Klo"], "tub": ["Bathtub", "Badewanne"], "tire": ["Tyre", "Reifen"], "banana": ["Banana", "Banane"], "cake": ["Cake", "Torte"], "gnome": ["Gnome", "Gartenzwerg"], "crate": ["Crate", "Kiste"], "book": ["Book", "Buch"], "cheese": ["Cheese", "Käse"], "fish": ["Fish", "Fisch"], "teapot": ["Teapot", "Teekanne"], "cactus": ["Cactus", "Kaktus"], "dumbbell": ["Dumbbell", "Hantel"], "bowling": ["Bowling ball", "Bowlingkugel"], "melon": ["Melon", "Melone"], "suitcase": ["Suitcase", "Koffer"], "plank": ["Plank", "Brett"], "pigeon": ["Pigeon", "Taube"]}
const HARD := {"anvil": [5.0, .8, .02], "duck": [.25, .7, .55], "tire": [.6, .95, .6], "bowling": [4.0, .5, .1], "banana": [.8, .3, .1], "fish": [.8, .3, .25], "book": [.8, .75, 0.0], "piano": [1.6, .6, .05], "cow": [1.2, .75, .25], "cake": [.6, .95, 0.0], "fridge": [1.3, .6, .05], "cheese": [.8, .9, .02], "melon": [1.0, .7, .2], "gnome": [1.2, .7, .1], "dumbbell": [3.0, .8, .05], "plank": [.6, .8, .05], "vase": [.6, .6, .05], "gold": [.7, .6, .05], "cup": [.6, .7, .05], "plates": [.9, .7, 0.0], "egg": [.8, .6, .2]}      # density, friction, bounce
static var _mesh := {}
static var _mat: StandardMaterial3D

static func p(a: Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in range(0, a.size(), 2): o.append(Vector2(a[i], a[i + 1]))
	return o

static func shapes(k: String, s := 1.0) -> Array:
	var a := _shapes(k)
	if s == 1.0: return a
	return a.map(func(x: Array) -> Array: return [Transform2D(0, Vector2(s, s), 0, Vector2.ZERO) * (x[0] as PackedVector2Array), x[1] * s, x[2] * s * s, x[3] * s ** 4, x[4] * s])

static func _shapes(k: String) -> Array:
	match k:
		"fridge": return [Phys.box(1.2, 2.2)]
		"piano": return [Phys.box(2.2, 1.0, Vector2(0, -.3)), Phys.box(2.0, .75, Vector2(0, .5))]
		"cow": return [Phys.box(1.9, .95, Vector2(0, .1), 0, .12), Phys.box(.25, .65, Vector2(-.7, -.6)), Phys.box(.25, .65, Vector2(.62, -.6)), Phys.box(.72, .62, Vector2(1.15, .55), 0, .1)]
		"duck": return [Phys.ball(.55, Vector2(0, -.15)), Phys.ball(.38, Vector2(.22, .55))]
		"toaster": return [Phys.box(1.2, .8, Vector2.ZERO, 0, .1)]
		"tv": return [Phys.box(1.5, 1.15, Vector2.ZERO, 0, .08)]
		"washer": return [Phys.box(1.35, 1.45)]
		"sofa": return [Phys.box(2.6, .7, Vector2(0, -.25), 0, .08), Phys.box(.42, .8, Vector2(-1.1, .3), 0, .12), Phys.box(.42, .8, Vector2(1.1, .3), 0, .12)]
		"anvil": return [Phys.poly(p([-.55, -.5, .55, -.5, .35, -.2, -.35, -.2])), Phys.box(.6, .4, Vector2(0, -.05)), Phys.poly(p([-.6, .1, .6, .1, 1.0, .42, 1.0, .5, -.75, .5, -.75, .2]))]
		"toilet": return [Phys.poly(p([-.3, -.75, .45, -.75, .62, 0, -.5, 0])), Phys.box(1.15, .14, Vector2(.1, .06)), Phys.box(.42, .8, Vector2(-.36, .5))]
		"tub": return [Phys.box(2.1, .3, Vector2(0, -.45), 0, .08), Phys.box(.26, 1.0, Vector2(-1.1, 0), .16), Phys.box(.26, 1.0, Vector2(1.1, 0), -.16)]
		"tire": return [Phys.ball(.72)]
		"banana": return [Phys.pill(Vector2(-.75, .22), Vector2(-.3, -.12), .17), Phys.pill(Vector2(-.3, -.12), Vector2(.3, -.12), .2), Phys.pill(Vector2(.3, -.12), Vector2(.75, .22), .17)]
		"cake": return [Phys.box(1.7, .6, Vector2(0, -.35), 0, .05), Phys.box(1.1, .55, Vector2(0, .22), 0, .05)]
		"gnome": return [Phys.box(.72, .85, Vector2(0, -.4), 0, .1), Phys.poly(p([-.36, .02, .36, .02, .06, .85, -.06, .85]))]
		"crate": return [Phys.box(1.25, 1.25)]
		"book": return [Phys.box(1.7, .42)]
		"cheese": return [Phys.poly(p([-.85, -.42, .85, -.42, .85, .42]))]
		"fish": return [Phys.poly(p([-.6, 0, -.25, -.34, .35, -.34, .8, 0, .35, .34, -.25, .34])), Phys.poly(p([-.95, -.36, -.5, 0, -.95, .36]))]
		"teapot": return [Phys.poly(p([-.4, -.5, .4, -.5, .62, -.1, .4, .35, -.4, .35, -.62, -.1])), Phys.box(.4, .2, Vector2(0, .45)), Phys.pill(Vector2(.6, -.1), Vector2(.92, .25), .1)]
		"cactus": return [Phys.poly(p([-.35, -.85, .35, -.85, .5, -.2, -.5, -.2])), Phys.pill(Vector2(0, -.2), Vector2(0, .6), .3)]
		"dumbbell": return [Phys.box(1.3, .2), Phys.box(.4, .95, Vector2(-.68, 0), 0, .08), Phys.box(.4, .95, Vector2(.68, 0), 0, .08)]
		"bowling": return [Phys.ball(.5)]
		"melon": return [Phys.poly(p([-.9, 0, -.62, -.42, 0, -.58, .62, -.42, .9, 0, .62, .42, 0, .58, -.62, .42]), .02)]
		"suitcase": return [Phys.box(1.6, 1.05, Vector2(0, -.08), 0, .08), Phys.box(.5, .16, Vector2(0, .52))]
		"vase", "gold": return [Phys.poly(p([-.3, -.75, .3, -.75, .5, -.2, .4, .2, -.4, .2, -.5, -.2])), Phys.box(.55, .5, Vector2(0, .45))]
		"cup": return [Phys.box(.8, .75)]
		"plates": return [Phys.box(1.3, .6)]
		"egg": return [Phys.poly(p([-.3, -.42, .3, -.42, .45, -.1, .38, .25, .14, .52, -.14, .52, -.38, .25, -.45, -.1]), .02)]
		"pigeon": return [Phys.pill(Vector2(-.35, -.05), Vector2(.3, .05), .34), Phys.ball(.24, Vector2(.42, .5))]
		"plank": return [Phys.box(3.4, .3)]
	return [Phys.box(1, 1)]

static func opt(k: String, more := {}) -> Dictionary:
	var h: Array = HARD.get(k, [1.0, .65, .05]); var o := {"dens": h[0], "fr": h[1], "re": h[2]}
	if k in ["duck", "tire", "bowling", "melon"]: o["ad"] = .9
	o.merge(more, true)
	return o

static func node(k: String) -> MeshInstance3D: var n := MeshInstance3D.new(); n.mesh = mesh(k); n.material_override = _mat; return n
static func bake(j: Junk) -> Mesh:                  # the builder of kits/junk.gd -> mesh that shares one material
	var t := Node3D.new(); var n := j.bake(t, .42)
	if not _mat: _mat = n.material_override
	var m := n.mesh; t.free(); return m
static func mesh(k: String) -> Mesh:
	if not _mesh.has(k): var j := Junk.new(); draw(j, k); _mesh[k] = bake(j)
	return _mesh[k]

static func eyes(j: Junk, at: Vector3, gap := .16, r := .11) -> void:
	for x: float in [-gap, gap]: j.ball(r, Color.WHITE, at + Vector3(x, 0, 0), Vector3(1, 1.2, .5)); j.ball(r * .52, Color("#1b1210"), at + Vector3(x * .92, 0, r * .42), Vector3(1, 1.2, .5))

static func draw(j: Junk, k: String) -> void:
	var W := Color("#f3ecdc"); var K := Color("#2f2622"); var M := Color("#a9b3ba"); var R := Color("#d9432f"); var B := Color("#3a78c2"); var G := Color("#4ea04e"); var Y := Color("#f2bd2c"); var O := Color("#ef7f2a"); var N := Color("#a9683a"); var T := Color("#1f9a90"); var P := Color("#f08aa8")
	var side := Vector3(0, 0, PI / 2); var front := Vector3(PI / 2, 0, 0)
	match k:
		"fridge": j.box(Vector3(1.2, 2.2, 1.2), Color("#7fd0c4"), Vector3.ZERO, Vector3.ZERO, .14); j.box(Vector3(1.1, .62, .1), Color("#a3e2d6"), Vector3(0, .72, .6), Vector3.ZERO, .05); j.box(Vector3(1.1, 1.36, .1), Color("#a3e2d6"), Vector3(0, -.32, .6), Vector3.ZERO, .05); j.box(Vector3(.1, .4, .14), M, Vector3(-.42, .68, .7), Vector3.ZERO, .04); j.box(Vector3(.1, .7, .14), M, Vector3(-.42, -.1, .7), Vector3.ZERO, .04); j.box(Vector3(.24, .24, .06), Y, Vector3(.2, -.2, .67), Vector3(0, 0, .2), .02); j.ball(.08, R, Vector3(.3, .1, .67)); eyes(j, Vector3(.12, .75, .68), .15, .12)
		"piano":
			j.box(Vector3(2.0, 1.75, .8), Color("#6b3524"), Vector3(0, 0, -.1), Vector3.ZERO, .08); j.box(Vector3(2.2, .2, 1.3), Color("#7d4230"), Vector3(0, -.05, .15), Vector3.ZERO, .06); j.box(Vector3(2.2, .8, .9), Color("#5a2b1d"), Vector3(0, -.42, -.1), Vector3.ZERO, .06); j.box(Vector3(1.9, .1, .4), W, Vector3(0, .1, .55), Vector3.ZERO, .03)
			for i in 8: j.box(Vector3(.09, .1, .24), K, Vector3(-.8 + i * .23, .17, .47), Vector3.ZERO, .02)
			j.box(Vector3(.8, .5, .06), W, Vector3(0, .5, .34), Vector3(-.15, 0, 0), .02); j.box(Vector3(2.1, .1, .95), Color("#7d4230"), Vector3(0, .85, -.08), Vector3.ZERO, .04)
			for x: float in [-.98, .98]: j.box(Vector3(.18, .75, .2), Color("#7d4230"), Vector3(x, -.45, .62), Vector3.ZERO, .05)
		"cow":
			j.box(Vector3(1.9, .95, 1.0), W, Vector3(0, .1, 0), Vector3.ZERO, .3); for x: float in [-.7, .62]: for z: float in [-.3, .3]: j.box(Vector3(.26, .7, .26), W, Vector3(x, -.55, z), Vector3.ZERO, .08); j.box(Vector3(.3, .16, .3), K, Vector3(x, -.85, z), Vector3.ZERO, .05)
			j.box(Vector3(.72, .64, .62), W, Vector3(1.12, .55, 0), Vector3.ZERO, .2); j.box(Vector3(.34, .4, .66), P, Vector3(1.42, .43, 0), Vector3.ZERO, .14); for z: float in [-.12, .12]: j.ball(.05, K, Vector3(1.6, .47, z))
			for q: Vector3 in [Vector3(-.4, .3, .47), Vector3(.35, .05, .48), Vector3(-.65, -.05, .45)]: j.ball(.27, K, q, Vector3(1.2, .9, .25))
			for z: float in [-.3, .3]: j.ball(.13, Color("#e5d8b4"), Vector3(1.0, .92, z * .8), Vector3(.7, 1.3, .7)); j.ball(.15, K, Vector3(.88, .72, z * 1.35), Vector3(.7, .6, 1.4))
			eyes(j, Vector3(1.12, .66, .31), .14, .11); j.ball(.22, P, Vector3(-.35, -.42, 0), Vector3(1.2, .7, 1)); j.tube(.04, .04, .6, W, Vector3(-1.0, .15, 0), Vector3(0, 0, -.25)); j.ball(.1, K, Vector3(-1.08, -.15, 0))
		"duck": j.ball(.55, Y, Vector3(0, -.15, 0), Vector3(1.08, 1, 1)); j.ball(.38, Y, Vector3(.22, .55, 0)); j.ball(.2, O, Vector3(.6, .48, 0), Vector3(1.2, .45, 1)); j.ball(.24, Color("#f7d154"), Vector3(-.12, -.05, .46), Vector3(1.3, .8, .5)); j.ball(.2, Y, Vector3(-.58, .08, 0), Vector3(1, 1, .8)); j.ball(.09, Color.WHITE, Vector3(.34, .65, .31), Vector3(1, 1.2, .6)); j.ball(.05, K, Vector3(.38, .65, .36))
		"toaster": j.box(Vector3(1.2, .8, .8), R, Vector3.ZERO, Vector3.ZERO, .2); j.box(Vector3(1.0, .06, .5), M, Vector3(0, .39, 0), Vector3.ZERO, .02); for z: float in [-.12, .12]: j.box(Vector3(.75, .4, .12), Color("#c98a45"), Vector3(0, .5, z), Vector3.ZERO, .05)
		"tv":
			j.box(Vector3(1.5, 1.15, .95), O, Vector3.ZERO, Vector3.ZERO, .16); j.box(Vector3(1.0, .85, .08), K, Vector3(-.18, 0, .46), Vector3.ZERO, .04); j.box(Vector3(.9, .75, .1), Color("#9be0e8"), Vector3(-.18, 0, .47), Vector3.ZERO, .05); eyes(j, Vector3(-.18, .06, .54), .17, .13)
			for y: float in [.25, 0]: j.tube(.09, .09, .1, W, Vector3(.55, y, .48), front, 12)
			for x: float in [-.3, .3]: j.tube(.025, .025, .55, M, Vector3(x * .7, .8, 0), Vector3(0, 0, -x * 1.6), 6)
		"washer": j.box(Vector3(1.35, 1.45, 1.2), W, Vector3.ZERO, Vector3.ZERO, .1); j.part(Make.ring(.3, .48), M, Vector3(0, -.12, .6), Vector3.ONE, front); j.ball(.34, Color("#5fa8d8"), Vector3(0, -.12, .52), Vector3(1, 1, .5)); j.box(Vector3(1.2, .26, .06), Color("#cfd8de"), Vector3(0, .5, .6), Vector3.ZERO, .02); j.tube(.09, .09, .1, R, Vector3(.42, .5, .63), front, 12); j.box(Vector3(.4, .13, .06), T, Vector3(-.3, .5, .63), Vector3.ZERO, .02); j.box(Vector3(.25, .12, .1), B, Vector3(.12, -.25, .68), Vector3(0, 0, .5), .05)
		"sofa": j.box(Vector3(2.6, .5, 1.3), T, Vector3(0, -.28, 0), Vector3.ZERO, .14); j.box(Vector3(2.4, 1.1, .35), T.darkened(.12), Vector3(0, .2, -.5), Vector3.ZERO, .16); for x: float in [-1.1, 1.1]: j.box(Vector3(.42, .95, 1.3), T.lightened(.12), Vector3(x, .22, 0), Vector3.ZERO, .18); j.box(Vector3(.16, .14, .16), N, Vector3(x, -.56, .45), Vector3.ZERO, .03); j.box(Vector3(.88, .22, 1.0), T.lightened(.2), Vector3(x * .41, .02, .1), Vector3.ZERO, .1); if x > 0: j.box(Vector3(.45, .45, .16), Y, Vector3(.55, .32, -.2), Vector3(-.2, 0, .3), .07)
		"anvil": var a := Color("#5b6570"); j.box(Vector3(1.1, .3, .7), a, Vector3(0, -.36, 0), Vector3.ZERO, .07); j.box(Vector3(.6, .5, .45), a.darkened(.12), Vector3(0, -.05, 0), Vector3.ZERO, .07); j.box(Vector3(1.4, .38, .6), a.lightened(.1), Vector3(-.05, .31, 0), Vector3.ZERO, .06); j.tube(.05, .28, .6, a.lightened(.1), Vector3(.82, .35, 0), Vector3(0, 0, -PI / 2), 12); j.box(Vector3(.5, .12, .04), W, Vector3(-.05, .3, .31), Vector3.ZERO, .01)
		"toilet": j.tube(.5, .32, .75, W, Vector3(.1, -.37, 0)); j.tube(.6, .52, .16, W, Vector3(.1, .05, 0)); j.part(Make.ring(.32, .58), P, Vector3(.1, .14, 0), Vector3(1, .8, 1)); j.tube(.36, .36, .04, Color("#7ec8e0"), Vector3(.1, .1, 0)); j.box(Vector3(.42, .85, 1.0), W, Vector3(-.36, .48, 0), Vector3.ZERO, .1); j.box(Vector3(.48, .12, 1.08), P, Vector3(-.36, .92, 0), Vector3.ZERO, .05); j.ball(.09, Y, Vector3(-.12, .75, .3))
		"tub":
			j.box(Vector3(2.1, .34, 1.2), W, Vector3(0, -.43, 0), Vector3.ZERO, .14); for x: float in [-1.1, 1.1]: j.box(Vector3(.26, 1.0, 1.2), W, Vector3(x, 0, 0), Vector3(0, 0, .16 * -signf(x)), .1)
			j.box(Vector3(2.2, .95, .14), W.darkened(.06), Vector3(0, 0, -.56), Vector3.ZERO, .06); j.box(Vector3(2.15, .75, .14), W, Vector3(0, -.12, .56), Vector3.ZERO, .06); j.box(Vector3(2.0, .1, 1.0), Color("#8fd6ea"), Vector3(0, .1, 0), Vector3.ZERO, .04); for i in 6: j.ball(.16, Color.WHITE, Vector3(-.7 + i * .28, .18, .2 - i % 3 * .2))
			for x: float in [-.8, .8]: j.ball(.14, Y, Vector3(x, -.58, .4))
		"tire": j.part(Make.ring(.36, .72), K, Vector3.ZERO, Vector3(1, 1.5, 1), front); j.tube(.38, .38, .3, M, Vector3.ZERO, front, 16); j.tube(.12, .12, .36, R, Vector3.ZERO, front, 10); for i in 5: j.box(Vector3(.09, .3, .33), K.lightened(.2), Vector3(cos(i * 1.2566), sin(i * 1.2566), 0) * .24, Vector3(0, 0, i * 1.2566 + PI / 2), .02)
		"banana":
			for i in 7: var a := -1.0 + i / 3.0; j.ball(.2, Y, Vector3(a * .72, a * a * .34 - .14, 0), Vector3(1.0, .95, .95))
			for i in 6: var a := -.83 + i / 3.0; j.tube(.18, .18, .26, Y, Vector3(a * .72, a * a * .34 - .13, 0), Vector3(0, 0, PI / 2 + a * .8), 12)
			j.tube(.06, .08, .22, N, Vector3(.82, .32, 0), Vector3(0, 0, -.8), 8); j.ball(.08, K, Vector3(-.86, .28, 0))
		"cake": j.tube(.85, .85, .6, P, Vector3(0, -.35, 0), Vector3.ZERO, 24); j.tube(.87, .87, .14, W, Vector3(0, -.12, 0), Vector3.ZERO, 24); j.tube(.55, .55, .5, W, Vector3(0, .2, 0), Vector3.ZERO, 20); j.tube(.57, .57, .12, R, Vector3(0, .42, 0), Vector3.ZERO, 20); for i in 5: j.ball(.09, R, Vector3(cos(i * 1.2566) * .7, 0, sin(i * 1.2566) * .7)); j.tube(.04, .04, .2, B, Vector3(cos(i * 1.2566) * .32, .55, sin(i * 1.2566) * .32), Vector3.ZERO, 6)
		"gnome": j.tube(.3, .4, .85, B, Vector3(0, -.4, 0), Vector3.ZERO, 16); j.tube(.42, .42, .1, K, Vector3(0, -.45, 0), Vector3.ZERO, 16); j.ball(.32, Color("#f0b890"), Vector3(0, .02, .02)); j.ball(.32, Color.WHITE, Vector3(0, -.18, .14), Vector3(.95, 1.1, .7)); j.tube(.02, .4, .85, R, Vector3(0, .47, 0), Vector3.ZERO, 16); j.ball(.1, Color("#e8906a"), Vector3(0, .02, .34)); eyes(j, Vector3(0, .12, .28), .11, .07); for x: float in [-.18, .18]: j.ball(.17, K, Vector3(x, -.76, .1), Vector3(1, .6, 1.5))
		"crate":
			j.box(Vector3(1.15, 1.15, 1.05), N, Vector3.ZERO, Vector3.ZERO, .03); for q: float in [-.54, .54]: j.box(Vector3(1.25, .17, 1.18), N.lightened(.22), Vector3(0, q, 0), Vector3.ZERO, .04); j.box(Vector3(.17, 1.25, 1.18), N.lightened(.18), Vector3(q, 0, 0), Vector3.ZERO, .04)
			j.box(Vector3(.17, 1.35, 1.12), N.lightened(.22), Vector3.ZERO, Vector3(0, 0, .75), .04)
		"book": j.box(Vector3(1.7, .42, 1.15), [B, R, G][0], Vector3.ZERO, Vector3.ZERO, .06); j.box(Vector3(1.55, .28, 1.2), W, Vector3(.1, 0, 0), Vector3.ZERO, .02); j.box(Vector3(.16, .43, .8), Y, Vector3(-.78, 0, 0), Vector3.ZERO, .02)
		"cheese":
			for z in 5: j.box(Vector3(1.9, .1, .16), Y, Vector3(0, 0, -.4 + z * .2), Vector3(0, 0, .458), .04)
			for i in 8: var x := -.6 + i * .19; j.box(Vector3(.2, maxf(.1, (x + .92) * .49), .98), Color("#f7cf57"), Vector3(x, -.42 + (x + .92) * .245, 0), Vector3.ZERO, .03)
			for q: Vector3 in [Vector3(.3, -.15, .49), Vector3(.62, .12, .49), Vector3(-.1, -.27, .49), Vector3(.6, -.25, .49)]: j.ball(.11, Color("#d99c1e"), q, Vector3(1, 1, .3))
		"fish": j.ball(.5, Color("#4fa3d9"), Vector3(.1, 0, 0), Vector3(1.4, .74, .7)); j.ball(.4, Color("#cfeaf2"), Vector3(.12, -.12, 0), Vector3(1.35, .66, .8)); j.box(Vector3(.36, .72, .1), O, Vector3(-.75, 0, 0), Vector3(0, 0, 0), .05); j.box(Vector3(.4, .3, .08), O, Vector3(0, .38, 0), Vector3(0, 0, .3), .04); j.ball(.12, Color.WHITE, Vector3(.48, .1, .28)); j.ball(.065, K, Vector3(.51, .1, .38)); j.part(Make.ring(.05, .13), P, Vector3(.8, -.03, 0), Vector3.ONE, side)
		"teapot": j.ball(.58, T, Vector3(0, -.08, 0), Vector3(1.05, .8, 1)); j.tube(.4, .42, .1, T.darkened(.2), Vector3(0, -.47, 0)); j.tube(.36, .4, .12, W, Vector3(0, .38, 0)); j.ball(.1, R, Vector3(0, .5, 0)); j.tube(.08, .13, .55, T, Vector3(.74, .08, 0), Vector3(0, 0, -.7), 12); j.part(Make.ring(.2, .32), T.lightened(.2), Vector3(-.66, -.02, 0), Vector3(1, 1, 1), front); for i in 6: j.ball(.08, W, Vector3(cos(i * 1.047) * .58, -.08, sin(i * 1.047) * .56))
		"cactus": j.tube(.5, .35, .65, Color("#c8623a"), Vector3(0, -.52, 0), Vector3.ZERO, 18); j.tube(.56, .54, .16, Color("#da7748"), Vector3(0, -.26, 0), Vector3.ZERO, 18); j.part(Make.pill(.3, 1.15), G, Vector3(0, .32, 0)); j.part(Make.pill(.13, .5), G, Vector3(.38, .4, 0)); j.part(Make.pill(.13, .45), G, Vector3(-.38, .22, 0)); j.ball(.14, P, Vector3(.05, .92, 0)); eyes(j, Vector3(0, .5, .29), .11, .09)
		"dumbbell": j.tube(.1, .1, 1.3, M, Vector3.ZERO, side, 10); for x: float in [-.68, .68]: j.tube(.48, .48, .26, K, Vector3(x * .92, 0, 0), side, 18); j.tube(.36, .36, .16, R, Vector3(x * 1.2, 0, 0), side, 18)
		"bowling": j.ball(.5, Color("#7a3fa8")); for q: Vector3 in [Vector3(-.1, .18, .44), Vector3(.1, .18, .44), Vector3(0, -.02, .48)]: j.ball(.07, K, q, Vector3(1, 1, .5))
		"melon": j.ball(.6, Color("#3f9a4a"), Vector3.ZERO, Vector3(1.5, .97, .97)); for i in 6: j.part(Make.ring(.585, .605), Color("#2a6b36"), Vector3.ZERO, Vector3(.99, 6, .99) if false else Vector3(.98, 1, 1.52), Vector3(i * PI / 6, PI / 2, 0))
		"suitcase": j.box(Vector3(1.6, 1.05, .6), N.darkened(.1), Vector3(0, -.08, 0), Vector3.ZERO, .14); for x: float in [-.5, .5]: j.box(Vector3(.14, 1.09, .64), Y, Vector3(x, -.08, 0), Vector3.ZERO, .04); j.box(Vector3(.5, .1, .14), K, Vector3(0, .57, 0), Vector3.ZERO, .04); j.box(Vector3(.4, .26, .04), R, Vector3(.1, 0, .31), Vector3(0, 0, .3), .01); j.ball(.13, T, Vector3(-.15, -.35, .3), Vector3(1, 1, .3))
		"plank": j.box(Vector3(3.4, .3, .9), Color("#d8a05e"), Vector3.ZERO, Vector3.ZERO, .05); j.box(Vector3(3.3, .04, .1), Color("#b87f43"), Vector3(0, .14, .15), Vector3.ZERO, .01); for x: float in [-1.45, 1.45]: j.ball(.06, M, Vector3(x, .15, .2)); j.ball(.06, M, Vector3(x, .15, -.2))
		"vase", "gold": var a := Y if k == "gold" else B; var b := Color("#fff0a8") if k == "gold" else W; j.tube(.5, .3, .6, a, Vector3(0, -.46, 0)); j.tube(.27, .5, .5, b, Vector3(0, .08, 0)); j.tube(.24, .27, .3, a, Vector3(0, .45, 0)); j.tube(.4, .25, .16, b, Vector3(0, .66, 0)); j.part(Make.ring(.44, .54), b if k == "gold" else R, Vector3(0, -.16, 0)); for i in 8: j.ball(.09, a, Vector3(cos(i * .785) * .37, .1, sin(i * .785) * .37))
		"cup": j.tube(.42, .3, .75, P, Vector3.ZERO); j.tube(.36, .36, .04, N, Vector3(0, .37, 0)); j.part(Make.ring(.14, .25), P, Vector3(.45, 0, 0), Vector3.ONE, front); j.part(Make.ring(.4, .46), W, Vector3(0, .34, 0)); for i in 6: j.ball(.09, W, Vector3(cos(i * 1.047) * .37, 0, sin(i * 1.047) * .37))
		"plates": for i in 5: j.tube(.65 - i % 2 * .05, .42, .11, W if i % 2 == 0 else T.lightened(.25), Vector3(sin(i * 4.0) * .04, -.24 + i * .12, 0), Vector3.ZERO, 22)
		"egg": j.ball(.47, Color("#f4e2c4"), Vector3(0, 0, 0), Vector3(.95, 1.1, .95)); eyes(j, Vector3(0, .1, .42), .13, .1); j.ball(.05, R, Vector3(0, -.1, .45), Vector3(1.6, 1, .6))
		"pigeon": var a := Color("#8d99ad"); j.ball(.42, a, Vector3(0, 0, 0), Vector3(1.55, .92, 1)); j.ball(.26, a.darkened(.25), Vector3(.42, .52, 0)); j.tube(.2, .3, .4, Color("#4fa58c"), Vector3(.38, .28, 0), Vector3(0, 0, -.2), 12); j.box(Vector3(.55, .12, .5), a.darkened(.3), Vector3(-.72, .02, 0), Vector3(0, 0, -.15), .05); j.ball(.3, a.lightened(.2), Vector3(-.1, .05, .3), Vector3(1.4, .75, .5)); j.tube(.01, .08, .24, Y, Vector3(.74, .5, 0), Vector3(0, 0, -PI / 2), 8); j.ball(.09, Color.WHITE, Vector3(.5, .6, .19)); j.ball(.05, K, Vector3(.53, .6, .26)); for z: float in [-.12, .12]: j.box(Vector3(.25, .08, .14), O, Vector3(.08, -.37, z), Vector3.ZERO, .03)
		_: j.box(Vector3.ONE, Color.MAGENTA)
