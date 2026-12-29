extends Node3D
# The picture of a board: fields, landscape, vending machine, train and so on. Everyone builds it from the JSON file and K.
const Junk := preload("res://kits/junk.gd")
const TILE := {"c": Color("#2f86c9"), "t": Color("#d9402e"), "g": Color("#f07fb0"), "i": Color("#3fa555"), "d": Color("#ef8a2a"), "e": Color("#8f55d6"), "x": Color("#35bccb"), "o": Color("#4a3128"), "r": Color("#e8d6b0"), "h": Color("#3a3a40")}
const GOLD := Color("#f2b134"); const DARK := Color("#2b1d18"); const WHITE := Color("#efe6d2"); const WOOD := Color("#c98d53"); const METAL := Color("#a9b0b6")
var b: Node3D                     # the board (rules)
var machines: Array = []
var loose := {}
var peels := {}
var guards := {}
var crown: Node3D
var train: Node3D
var mower: Node3D
var plates := {}
var water: MeshInstance3D
var paw: Node3D
var jn: RefCounted
var _c := [0.0, 0.0, 0.0, 52.0]
var _t := 0.0
var _tw := -1.0                   # train: progress of the ride, <0 = waits
var _mw := []
static var _icon := {}

func col(k: String, other: String) -> Color: return Color(b.map.d.look.get(k, other))

func build() -> void:
	var L_: Dictionary = b.map.d.look; var an: Array = L_.angle
	Make.world(self, col("top", "#888888"), col("low", "#ffffff"), false, col("sun", "#ffffff"), Vector3(an[0], an[1], an[2]), 0)
	b.camera(Vector3(0, 40, 36), Vector3.ZERO, 38)
	ground(L_); jn = Junk.new()
	for i in b.map.nodes.size(): field(i)
	for i in b.map.nodes.size(): for n in b.map.nodes[i].n: link(b.map.pos(i), b.map.pos(n), col("link", "#ffffff"))
	for p: Array in b.map.d.props: prop(p[0], Vector3(p[1], p[3], p[2]), deg_to_rad(p[4]), p[5], int(p[6]) if p.size() > 6 else 0)
	mech(); jn.bake(self)
	crown = icon("crown", self); crown.visible = false

func ground(l: Dictionary) -> void:
	var g := Junk.new(); var a := col("a", "#b9794a"); var c := col("b", "#a5673b")
	match l.ground:
		"planks":
			for i in 19: for k in 2: g.box(Vector3(4.9, .3, 44), a.lerp(c, fmod(i * .37 + k * .5, 1.0)), Vector3(i * 5 - 45, -.15, k * 44.2 - 34 + (i % 3) * 5), Vector3.ZERO, .05)
			var r: Array = l.rug
			for i in 5: g.tube(16.5 - i * 1.4, 16.5 - i * 1.4, .06 + i * .012, Color(r[i % 3]), Vector3(0, .02, .3), Vector3.ZERO, 64)
		"tiles":
			g.box(Vector3(90, 2, 34), WHITE.darkened(.05), Vector3(0, -1.02, 0), Vector3.ZERO, .4)
			for x in 20: for z in 8: g.box(Vector3(4.1, .1, 4.1), a if (x + z) % 2 else c, Vector3(x * 4.2 - 40, -.02, z * 4.2 - 13.6), Vector3.ZERO, .04)
			g.box(Vector3(90, 8, 1), c.darkened(.45), Vector3(0, -5, 16.4), Vector3.ZERO, .2)
		"soil":
			for i in 12: g.box(Vector3(90, .4, 4.6), a.lerp(c, fmod(i * .41, 1.0)), Vector3(0, -.32, i * 4.8 - 28), Vector3.ZERO, .08)
			var r := RandomNumberGenerator.new(); r.seed = 4
			for i in 26: var w := r.randf() * TAU; g.tube(4.6, 5.2, .22, Color(l.moss).lerp(Color(l.moss2), r.randf()), Vector3(cos(w) * r.randf_range(2, 15), -.1 - i * .004, sin(w) * r.randf_range(0, 8.5)), Vector3.ZERO, 24)
		"bath":
			g.box(Vector3(90, 2, 60), WHITE, Vector3(0, -1.04, 0), Vector3.ZERO, .2)
			for x in 18: for z in 9: g.box(Vector3(4.7, .1, 4.7), a if (x * 3 + z * 5) % 7 else c, Vector3(x * 4.9 - 42, -.03, z * 4.9 - 19), Vector3.ZERO, .05)
	var wall := col("wall", "#e3a45c")
	g.box(Vector3(110, 46, 1), wall, Vector3(0, 20, -21), Vector3.ZERO, .1); g.box(Vector3(110, 2.4, .8), WHITE.lerp(wall, .3), Vector3(0, 1.2, -20.2), Vector3.ZERO, .2)
	for i in 3: g.box(Vector3(110, .8, .3), [UI.ORANGE, UI.GOLD, UI.TEAL][i], Vector3(0, 9.6 - i * 1.1, -20.4), Vector3.ZERO, .1)
	g.bake(self, .7)

func field(i: int) -> void:
	var p: Vector3 = b.map.pos(i); var t: String = b.map.type(i); var c: Color = TILE[t]; var j := jn; var st: String = b.map.d.look.tile
	if p.y > .35: under(p, i)
	j.base = Transform3D(Basis.IDENTITY, p)
	if t == "h": return                    # the hot plate is the field
	match st:
		"button": j.tube(1.38, 1.42, .2, c.darkened(.25), Vector3(0, .02, 0), Vector3.ZERO, 32); j.tube(1.2, 1.38, .1, c, Vector3(0, .16, 0), Vector3.ZERO, 32); j.part(Make.ring(1.14, 1.4), c.lightened(.22), Vector3(0, .17, 0), Vector3(1, .7, 1))
		"coaster": j.tube(1.45, 1.45, .14, Color("#d8b27c"), Vector3(0, .04, 0), Vector3.ZERO, 32); j.tube(1.26, 1.26, .1, WHITE, Vector3(0, .12, 0), Vector3.ZERO, 32); j.tube(1.14, 1.14, .1, c, Vector3(0, .15, 0), Vector3.ZERO, 32)
		"lid": j.tube(1.4, 1.46, .26, METAL, Vector3(0, .06, 0), Vector3.ZERO, 20); j.tube(1.22, 1.22, .06, c, Vector3(0, .18, 0), Vector3.ZERO, 32); for k in 14: j.box(Vector3(.12, .24, .1), METAL.darkened(.25), Vector3(cos(k * TAU / 14) * 1.44, .06, sin(k * TAU / 14) * 1.44), Vector3(0, -k * TAU / 14, 0), .03)
		"soap": j.tube(1.4, 1.44, .3, c, Vector3(0, .06, 0), Vector3.ZERO, 32); j.part(Make.ring(1.05, 1.3), c.lightened(.35), Vector3(0, .2, 0), Vector3(1, .4, 1))
	sign_(t, Vector3(0, .2, 0))
	if t == "e": var l := Make.label(self, "?", p + Vector3(0, .26, .02), 190, WHITE, false); l.rotation.x = -PI / 2; l.outline_size = 30
	if t == "t" and i: pass

func sign_(t: String, o: Vector3) -> void:      # what a field does, as a flat little thing
	var j := jn; var y := o.y
	match t:
		"c": j.tube(.62, .62, .1, GOLD, Vector3(0, y + .05, 0), Vector3.ZERO, 24); j.part(Make.ring(.44, .62), GOLD.lightened(.3), Vector3(0, y + .1, 0), Vector3(1, .4, 1)); j.box(Vector3(.12, .06, .5), GOLD.darkened(.25), Vector3(0, y + .1, 0), Vector3.ZERO, .02)
		"t": j.box(Vector3(1.0, .1, 1.5), WOOD, Vector3(0, y + .05, 0)); j.ball(.2, Color("#f2c640"), Vector3(0, y + .2, .35), Vector3(1.2, .8, 1)); j.box(Vector3(.9, .1, .14), DARK, Vector3(0, y + .2, -.5)); for s in [-1, 1]: j.box(Vector3(.12, .1, .7), DARK, Vector3(s * .4, y + .16, -.25))
		"g": j.box(Vector3(.95, .7, .95), Color("#f7c325"), Vector3(0, y + .35, 0)); j.box(Vector3(.2, .74, .99), Color("#d9402e"), Vector3(0, y + .35, 0)); j.box(Vector3(.99, .74, .2), Color("#d9402e"), Vector3(0, y + .35, 0)); for s in [-1, 1]: j.ball(.2, Color("#d9402e"), Vector3(s * .2, y + .8, 0), Vector3(1.2, .7, .7))
		"i": j.box(Vector3(1.3, .5, .6), WOOD, Vector3(0, y + .25, .1)); for s in 5: j.box(Vector3(.3, .1, .9), [Color("#d9402e"), WHITE][s % 2], Vector3(s * .3 - .6, y + 1.0, .1), Vector3(.25, 0, 0), .03)
		"d": for s in [-1, 1]: j.box(Vector3(.16, .08, 1.7), WHITE, Vector3(0, y + .08 + s * .03, 0), Vector3(0, s * .75, 0), .03); j.box(Vector3(.55, .12, .14), DARK, Vector3(s * -.4, y + .1 + s * .03, .45), Vector3(0, s * .75, 0), .03)
		"x": for s in [-1, 1]: j.box(Vector3(1.0, .08, .22), WHITE, Vector3(-s * .1, y + .05, s * .32), Vector3.ZERO, .03); j.part(Make.tube(0, .34, .5, 3), WHITE, Vector3(s * .62, y + .05, s * .32), Vector3(1, 1, .25), Vector3(0, 0, -s * PI / 2))
		"o": j.tube(.95, .95, .06, Color("#120b08"), Vector3(0, y, 0), Vector3.ZERO, 28); j.part(Make.ring(.9, 1.1), Color("#8a6248"), Vector3(0, y + .02, 0), Vector3(1, .6, 1))
		"r": for s in [-.7, 0, .7]: j.box(Vector3(.5, .08, 1.7), WOOD.darkened(absf(s) * .2), Vector3(s, y + .04, 0), Vector3.ZERO, .03)

func under(p: Vector3, i: int) -> void:         # what carries a field that lies higher
	var j := jn; var y := 0.0; var k := i; var C_: Array = Junk.COL; j.base = Transform3D(Basis.IDENTITY, Vector3(p.x, 0, p.z))
	match b.map.d.look.get("under", "books"):
		"books":
			while y < p.y - .05: var h := minf(.46, p.y - y); var a := sin(k * 2.7) * .35; j.box(Vector3(3.1, h, 2.6), C_[k % 7].darkened(.12), Vector3(0, y + h / 2, 0), Vector3(0, a, 0), .06); j.box(Vector3(2.9, h * .7, 2.64), WHITE, Vector3(.12, y + h / 2, 0), Vector3(0, a, 0), .03); y += h; k += 1
		"sugar": while y < p.y - .05: var h := minf(.8, p.y - y); j.box(Vector3(2.5, h, 2.3), Color("#f3efe6").darkened(k % 3 * .05), Vector3(0, y + h / 2, 0), Vector3(0, sin(k * 1.9) * .4, 0), .1); y += h; k += 1
		"logs": j.tube(1.5, 1.6, p.y, Color("#7d5636"), Vector3(0, p.y / 2, 0)); j.tube(1.42, 1.42, .03, Color("#d2a46d"), Vector3(0, p.y + .01, 0))
		"sponge": j.box(Vector3(3, p.y * .7, 2.5), Color("#f0c93f"), Vector3(0, p.y * .35, 0)); j.box(Vector3(3, p.y * .3, 2.5), Color("#4f9a4d"), Vector3(0, p.y * .85, 0))

func link(p: Vector3, q: Vector3, c: Color) -> void:
	var d := q - p; var yaw := atan2(d.x, d.z)
	jn.base = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	var m := (p + q) / 2; var up := .1 if absf(d.y) < .2 else maxf(p.y, q.y) - m.y + .15
	jn.base.origin = m + Vector3(0, up, 0)
	for s in [-1, 1]: jn.box(Vector3(.6, .14, .2), c, Vector3(s * .17, 0, 0), Vector3(0, s * .85, 0), .05)       # an arrow head

# ---------------------------------------------------------------- landscape
func prop(k: String, p: Vector3, yaw: float, s: float, c := 0) -> void:
	var j := jn; var C_: Array = Junk.COL; var m: Color = C_[c % 7]
	if k in ["mug", "can", "jar", "lemon", "egg", "spoon", "plate", "pot", "apple", "berry", "spool", "sock", "soap", "button", "peg", "brick", "die", "ball", "crayon", "domino", "tree", "ring", "nut", "screw", "battery", "bulb", "tape", "pencil", "cassette", "books"]: j.thing(k, p, yaw, s, c); return
	j.base = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * s), p)
	match k:
		"suitcase":
			j.box(Vector3(11, 3.4, 6), Color("#8c4a2b"), Vector3(0, 1.7, 0), Vector3.ZERO, .4); j.box(Vector3(11.1, .25, 6.1), Color("#5c2f1c"), Vector3(0, 2.1, 0), Vector3.ZERO, .1); for x in [-3.5, 3.5]: j.box(Vector3(.7, 3.5, 6.2), Color("#d9a566"), Vector3(x, 1.72, 0), Vector3.ZERO, .1); j.box(Vector3(.5, .6, .2), GOLD, Vector3(x * .5, 2.0, 3.05))
			j.part(Make.ring(.55, .85), Color("#5c2f1c"), Vector3(0, 1.9, 3.1), Vector3(1.4, 1, 1), Vector3(PI / 2, 0, 0)); j.box(Vector3(1.6, .05, 1.1), Color("#e8ac34"), Vector3(-1.5, 3.42, .5), Vector3(0, .3, 0)); j.box(Vector3(1.3, .05, 1.3), Color("#1f8a83"), Vector3(1.6, 3.42, -1), Vector3(0, -.4, 0))
		"lamp": j.tube(1.4, 1.7, .5, GOLD, Vector3(0, .25, 0)); j.tube(.2, .2, 7, GOLD, Vector3(0, 3.7, 0)); j.tube(1.5, 3.0, 3, Color("#f2d08a"), Vector3(0, 8, 0), Vector3.ZERO, 28); j.tube(3.05, 3.05, .25, Color("#c0532e"), Vector3(0, 6.6, 0), Vector3.ZERO, 28)
		"radio":
			j.box(Vector3(6, 4, 2.4), m, Vector3(0, 2, 0), Vector3.ZERO, .5); j.box(Vector3(3.2, 2.8, .2), WHITE, Vector3(-1.1, 2, 1.2)); for i in 6: j.box(Vector3(2.8, .12, .1), DARK, Vector3(-1.1, 1.1 + i * .36, 1.32), Vector3.ZERO, .03)
			for y in [1.2, 2.8]: j.tube(.55, .6, .4, GOLD, Vector3(1.9, y, 1.3), Vector3(PI / 2, 0, 0))
			j.tube(.05, .05, 4, METAL, Vector3(2.4, 5.6, 0), Vector3(0, 0, -.4))
		"clock": j.tube(2.4, 2.4, 1.4, m, Vector3(0, 2.8, 0), Vector3(PI / 2, 0, 0), 32); j.tube(2.05, 2.05, .1, WHITE, Vector3(0, 2.8, .75), Vector3(PI / 2, 0, 0), 32); j.box(Vector3(.2, 1.3, .1), DARK, Vector3(0, 3.3, .85)); j.box(Vector3(1.1, .2, .1), DARK, Vector3(.45, 2.8, .85)); for x in [-1.2, 1.2]: j.ball(.8, GOLD, Vector3(x, 5.2, 0), Vector3(1, .8, 1)); j.tube(.2, .1, 1, m, Vector3(x, .4, 0), Vector3(0, 0, x * .3))
		"crate": j.box(Vector3(5, 3.6, 4), Color("#c1945f"), Vector3(0, 1.8, 0), Vector3.ZERO, .12); j.box(Vector3(1, 3.64, 4.04), Color("#dcc79c"), Vector3(0, 1.8, 0), Vector3.ZERO, .02)
		"vinyl":
			j.tube(3, 3, .12, DARK, Vector3(0, .08, 0), Vector3.ZERO, 40); for r in [2.5, 2.0, 1.5]: j.part(Make.ring(r, r + .08), Color("#4a3a34"), Vector3(0, .15, 0), Vector3(1, .3, 1))
			j.tube(1, 1, .16, m, Vector3(0, .09, 0)); j.tube(.15, .15, .2, WHITE, Vector3(0, .1, 0))
		"teapot": j.ball(2.3, m, Vector3(0, 2, 0), Vector3(1.1, .9, 1.1)); j.ball(.4, GOLD, Vector3(0, 4.3, 0)); j.tube(1.1, 1.3, .3, m.lightened(.25), Vector3(0, 3.95, 0)); j.tube(.25, .6, 2.6, m, Vector3(2.9, 2.5, 0), Vector3(0, 0, -.8)); j.part(Make.ring(.9, 1.3), m, Vector3(-2.7, 2.2, 0), Vector3.ONE, Vector3(PI / 2, 0, 0))
		"milk": j.box(Vector3(2.6, 4.6, 2.6), WHITE, Vector3(0, 2.3, 0), Vector3.ZERO, .1); j.box(Vector3(2.64, 1.8, 2.64), C_[3], Vector3(0, 1.6, 0), Vector3.ZERO, .1); j.part(Make.tube(.05, 1.8, 1.4, 4), WHITE, Vector3(0, 5.3, 0), Vector3.ONE, Vector3(0, PI / 4, 0)); j.box(Vector3(2.6, .7, .2), C_[3], Vector3(0, 6.1, 0))
		"toaster":
			j.box(Vector3(5.4, 3.2, 3), METAL.lightened(.15), Vector3(0, 1.8, 0), Vector3.ZERO, .8); for z in [-.6, .6]: j.box(Vector3(4, .1, .5), DARK, Vector3(0, 3.4, z)); j.box(Vector3(3.2, 1.6, .4), Color("#c98a4b"), Vector3(0, 3.7, z), Vector3.ZERO, .15); j.box(Vector3(2.7, 1.3, .42), Color("#e9bf83"), Vector3(0, 3.7, z), Vector3.ZERO, .1)
			j.box(Vector3(.5, .4, .7), DARK, Vector3(2.9, 2.4, 0)); j.box(Vector3(5, .5, 2.6), DARK, Vector3(0, .25, 0))
		"pan": j.tube(3.4, 2.9, .7, DARK, Vector3(0, .35, 0), Vector3.ZERO, 32); j.tube(3.1, 3.1, .05, Color("#54484a"), Vector3(0, .7, 0), Vector3.ZERO, 32); j.box(Vector3(.8, .4, 5), DARK, Vector3(0, .6, 5.4)); j.ball(1.6, WHITE, Vector3(.4, .75, .2), Vector3(1.2, .12, 1)); j.ball(.6, GOLD, Vector3(.5, .95, .2), Vector3(1, .6, 1))
		"board": j.box(Vector3(8, .5, 5), Color("#d7a263"), Vector3(0, .25, 0), Vector3.ZERO, .3); for i in 3: j.tube(1, 1, .25, Color("#e0533a"), Vector3(i * 1.7 - 2.4, .65, .4 - i * .3), Vector3(.15, 0, .1)); j.tube(.8, .8, .27, Color("#f08a6a"), Vector3(i * 1.7 - 2.4, .66, .4 - i * .3), Vector3(.15, 0, .1))
		"cheese": j.part(Make.tube(2.4, 2.4, 1.7, 3), Color("#f2c640"), Vector3(0, .85, 0)); for i in 4: j.ball(.35, Color("#cf9c22"), Vector3(sin(i * 2.2) * .8, 1.7, cos(i * 2.2) * .7), Vector3(1, .2, 1))
		"sink":
			j.box(Vector3(9.4, .5, 6.4), METAL.lightened(.1), Vector3(0, .15, 0), Vector3.ZERO, .2); j.box(Vector3(8, .1, 5), Color("#58b7d6"), Vector3(0, .42, 0), Vector3.ZERO, .04); j.tube(.4, .5, 3.6, METAL, Vector3(0, 2, -3.4)); j.tube(.35, .35, 3, METAL, Vector3(0, 3.7, -2), Vector3(PI / 2, 0, 0)); j.tube(.4, .4, .7, METAL, Vector3(0, 3.4, -.6)); for x in [-1.4, 1.4]: j.ball(.5, [C_[0], C_[3]][int(x > 0)], Vector3(x, .9, -3.3))
			for i in 5: j.ball(.5 + i % 2 * .3, Color("#e8f6fb"), Vector3(sin(i * 2.0) * 2.8, .5, cos(i * 2.6) * 1.6), Vector3(1, .7, 1))
		"watering": j.tube(2.1, 2.4, 3.6, m, Vector3(0, 1.8, 0), Vector3.ZERO, 28); j.tube(.35, .6, 4.4, m, Vector3(3.2, 2.6, 0), Vector3(0, 0, -.85)); j.tube(1.1, .5, .6, m.lightened(.2), Vector3(5.0, 4.2, 0), Vector3(0, 0, -.85)); j.part(Make.ring(1.3, 1.7), m.darkened(.2), Vector3(-1.2, 3.8, 0), Vector3.ONE, Vector3(PI / 2, 0, 0))
		"gnome": j.tube(.9, 1.5, 2.6, C_[3], Vector3(0, 1.5, 0)); j.box(Vector3(2.7, .35, 2.7), DARK, Vector3(0, 1.3, 0), Vector3.ZERO, .15); j.ball(.95, Color("#e9b792"), Vector3(0, 3.3, 0)); j.ball(1.05, WHITE, Vector3(0, 2.7, .45), Vector3(1, 1.2, .7)); j.ball(.28, Color("#d98a72"), Vector3(0, 3.3, .95)); j.tube(.02, 1.1, 2.8, C_[0], Vector3(0, 5.1, -.1), Vector3(-.12, 0, 0)); for x in [-.4, .4]: j.ball(.12, DARK, Vector3(x, 3.55, .85)); j.ball(.6, DARK, Vector3(x * 1.7, .25, .5), Vector3(1, .7, 1.5))
		"mushroom": j.tube(.4, .6, 1.7, WHITE, Vector3(0, .85, 0)); j.ball(1.4, C_[0], Vector3(0, 1.7, 0), Vector3(1, .7, 1)); for i in 6: j.ball(.22, WHITE, Vector3(sin(i * 1.05) * .95, 2.35 - i % 2 * .15, cos(i * 1.05) * .95), Vector3(1, .6, 1))
		"trowel": j.tube(.4, .35, 3, C_[0], Vector3(0, .45, 2.6), Vector3(PI / 2, 0, 0)); j.tube(.15, .15, 1.4, METAL, Vector3(0, .45, .5), Vector3(PI / 2, 0, 0)); j.ball(1.2, METAL, Vector3(0, .3, -1.6), Vector3(.9, .18, 1.7))
		"lantern":
			j.tube(1.6, 1.8, .6, DARK, Vector3(0, .3, 0)); j.tube(1.3, 1.3, 2.8, Color("#ffd98a"), Vector3(0, 2, 0)); for i in 6: j.box(Vector3(.14, 2.8, .14), DARK, Vector3(cos(i * TAU / 6) * 1.35, 2, sin(i * TAU / 6) * 1.35)); 
			j.tube(.4, 1.8, 1.0, DARK, Vector3(0, 3.9, 0)); j.part(Make.ring(.7, .9), DARK, Vector3(0, 5, 0), Vector3.ONE, Vector3(PI / 2, 0, 0))
		"grass": for i in 7: j.part(Make.tube(.02, .22, 1.8 + i % 3 * .5, 5), Color("#5da856").darkened(i % 4 * .09), Vector3(sin(i * 2.4) * .6, .9, cos(i * 2.4) * .5), Vector3.ONE, Vector3(sin(i * 3.1) * .35, 0, cos(i * 2.3) * .35))
		"snail": j.ball(.5, Color("#d8b98a"), Vector3(0, .3, .5), Vector3(.9, .6, 2.6)); j.ball(1.0, m, Vector3(0, 1.1, 0), Vector3(.7, 1, 1)); j.part(Make.ring(.35, .6), m.lightened(.3), Vector3(.5, 1.1, 0), Vector3.ONE, Vector3(0, 0, PI / 2)); for x in [-.2, .2]: j.tube(.05, .05, .8, Color("#d8b98a"), Vector3(x, .9, 1.6), Vector3(.2, 0, 0)); j.ball(.13, DARK, Vector3(x, 1.3, 1.7))
		"seeds": j.box(Vector3(2.6, 3.6, .5), WHITE, Vector3(0, 1.8, 0), Vector3(-.12, 0, 0), .1); j.box(Vector3(2.62, 1, .52), m, Vector3(0, 3.1, -.16), Vector3(-.12, 0, 0), .1); j.ball(.7, C_[(c + 2) % 7], Vector3(0, 1.5, .3), Vector3(1, 1.2, .3)); j.ball(.4, C_[5], Vector3(0, 2.3, .25), Vector3(1, .8, .3))
		"fence": for i in 7: j.box(Vector3(1.5, 6 + i % 2 * .7, .4), Color("#8a6a48").lightened(i % 3 * .06), Vector3(i * 1.7 - 5, 3, 0), Vector3.ZERO, .12)
		"duck": j.ball(2.2, Color("#f7c325"), Vector3(0, 1.7, 0), Vector3(1, .8, 1.25)); j.ball(1.5, Color("#f7c325"), Vector3(0, 4.0, 1.1)); j.ball(.6, Color("#ef7a2a"), Vector3(0, 3.8, 2.6), Vector3(1.3, .5, 1)); j.ball(.9, Color("#f7c325"), Vector3(0, 2.4, -2.5), Vector3(.8, .8, 1.2)); for x in [-.65, .65]: j.ball(.27, DARK, Vector3(x, 4.5, 2.3)); j.ball(1.1, Color("#e8b01c"), Vector3(x * 3.1, 1.9, -.3), Vector3(.4, .7, 1.3))
		"bottle": j.tube(1.4, 1.5, 4.4, m, Vector3(0, 2.2, 0), Vector3.ZERO, 24); j.tube(1.52, 1.52, 1.8, WHITE, Vector3(0, 2.2, 0), Vector3.ZERO, 24); j.tube(.6, 1.3, .8, m, Vector3(0, 4.8, 0)); j.tube(.7, .7, .8, WHITE, Vector3(0, 5.5, 0)); j.ball(.5, C_[(c + 3) % 7], Vector3(0, 2.2, 1.35), Vector3(1, 1, .4))
		"brush": j.box(Vector3(.6, .35, 7), m, Vector3(0, .5, 0), Vector3.ZERO, .15); for i in 5: j.box(Vector3(.6, .9, .35), WHITE if i % 2 else C_[3], Vector3(0, 1.0, -3.2 + i * .42), Vector3.ZERO, .05)
		"paste": j.box(Vector3(2, .9, 4.6), WHITE, Vector3(0, .55, 0), Vector3.ZERO, .4); j.box(Vector3(2.05, .92, 1.2), m, Vector3(0, .55, .4), Vector3.ZERO, .3); j.tube(.6, .6, 1, m, Vector3(0, .6, 2.7), Vector3(PI / 2, 0, 0)); j.box(Vector3(2.3, .25, .5), WHITE, Vector3(0, .5, -2.4), Vector3.ZERO, .1)
		"towel": for i in 3: j.box(Vector3(6 - i * .2, 1.1, 4.4 - i * .2), [m, WHITE, C_[(c + 2) % 7]][i], Vector3(0, .55 + i * 1.12, 0), Vector3(0, i * .06, 0), .45)
		"boat": j.part(Make.tube(1.6, .7, 1.3, 4), WHITE, Vector3(0, .65, 0), Vector3(1, 1, 2), Vector3(0, PI / 4, 0)); j.box(Vector3(.12, 3.4, .12), WOOD, Vector3(0, 2.6, 0)); j.box(Vector3(.06, 2.0, 1.8), m, Vector3(0, 3.0, .95), Vector3.ZERO, .03)
		"tub": j.box(Vector3(17.6, .5, 8.8), WHITE, Vector3(0, .0, 0), Vector3.ZERO, .24); j.box(Vector3(16.4, .5, 7.6), Color("#cfe6ea"), Vector3(0, .04, 0), Vector3.ZERO, .24)
		"window":
			j.box(Vector3(14, 11, .6), WHITE, Vector3(0, 5.5, 0), Vector3.ZERO, .2); j.box(Vector3(12.6, 9.6, .3), Color(b.map.d.look.get("sky", "#bfe3f0")), Vector3(0, 5.5, .22), Vector3.ZERO, .05); j.box(Vector3(.6, 9.8, .4), WHITE, Vector3(0, 5.5, .3)); j.box(Vector3(12.8, .6, .4), WHITE, Vector3(0, 5.8, .3)); j.box(Vector3(15, .6, 1.8), WHITE, Vector3(0, -.2, .8), Vector3.ZERO, .15)

# ---------------------------------------------------------------- small things that move
static func icon(k: String, to: Node) -> Node3D:
	var n := Node3D.new(); to.add_child(n)
	if not _icon.has(k): var j := Junk.new(); _draw(j, k); var m: MeshInstance3D = j.bake(n, .4); _icon[k] = [m.mesh, m.material_override]; return n
	Make.add(n, _icon[k][0], _icon[k][1]); return n
static func _draw(j: RefCounted, k: String) -> void:      # about one unit big, centre at the origin
	match k:
		"coin": j.tube(.42, .42, .14, GOLD, Vector3.ZERO, Vector3(PI / 2, 0, 0), 22); j.part(Make.ring(.3, .42), GOLD.lightened(.3), Vector3.ZERO, Vector3(1, 1.6, 1), Vector3(PI / 2, 0, 0))
		"crown": j.tube(.42, .36, .26, GOLD); for i in 6: j.tube(.0, .14, .34, GOLD, Vector3(cos(i * TAU / 6) * .36, .28, sin(i * TAU / 6) * .36)); j.ball(.08, [Color("#d9402e"), Color("#2f86c9")][i % 2], Vector3(cos(i * TAU / 6) * .42, .0, sin(i * TAU / 6) * .42))
		"spring": for i in 5: j.part(Make.ring(.26, .36), METAL, Vector3(0, i * .16 - .35, 0), Vector3.ONE, Vector3(.2, 0, 0)); j.box(Vector3(.8, .22, .5), Color("#d9402e"), Vector3(0, .5, 0))
		"glue": j.tube(.36, .4, .9, WHITE, Vector3(0, -.1, 0)); j.tube(.41, .41, .4, Color("#2f86c9"), Vector3(0, -.1, 0)); j.tube(.05, .26, .45, Color("#ef8a2a"), Vector3(0, .55, 0))
		"hand": j.ball(.42, WHITE, Vector3(0, -.05, 0), Vector3(1, 1, .6)); for i in 4: j.tube(.1, .11, .6, WHITE, Vector3(i * .22 - .33, .5, 0), Vector3(0, 0, .2 - i * .13)); j.tube(.1, .12, .5, WHITE, Vector3(.5, .05, 0), Vector3(0, 0, -.9)); j.tube(.4, .4, .3, DARK, Vector3(0, -.55, 0))
		"reverse": j.part(Make.ring(.36, .56), Color("#35bccb"), Vector3.ZERO, Vector3(1, 1.2, 1), Vector3(PI / 2, 0, 0)); j.part(Make.tube(0, .42, .6, 3), WHITE, Vector3(-.5, .1, .1), Vector3(1, 1, .5), Vector3(0, 0, PI))
		"swap": j.box(Vector3(1.1, .8, .8), Color("#c1945f")); j.box(Vector3(.24, .82, .82), Color("#dcc79c")); j.box(Vector3(.6, .1, .6), Color("#a87646"), Vector3(-.65, .5, 0), Vector3(0, 0, .7)); j.box(Vector3(.6, .1, .6), Color("#a87646"), Vector3(.65, .5, 0), Vector3(0, 0, -.7))
		"banana": for i in 3: j.tube(.06, .2, .7, Color("#f7d02e"), Vector3(cos(i * 2.1) * .3, 0, sin(i * 2.1) * .3), Vector3(sin(i * 2.1) * 1.0, 0, -cos(i * 2.1) * 1.0)); j.tube(.08, .14, .4, Color("#8a6a24"), Vector3(0, .32, 0))
		"magnet": j.part(Make.ring(.3, .62), Color("#d9402e"), Vector3(0, .1, 0), Vector3(1, 1, 1), Vector3(PI / 2, 0, 0)); for s in [-.46, .46]: j.box(Vector3(.32, .5, .34), Color("#d9402e"), Vector3(s, -.2, 0), Vector3.ZERO, .04); j.box(Vector3(.33, .22, .35), WHITE, Vector3(s, -.5, 0), Vector3.ZERO, .04)
		"stink": j.ball(.5, Color("#6f8a3a"), Vector3(0, -.1, 0)); j.tube(.14, .16, .3, DARK, Vector3(0, .45, 0)); for i in 3: j.ball(.18, Color("#b7d45a"), Vector3(i * .28 - .28, .8 + i % 2 * .15, 0))
		"guard":
			j.ball(.5, Color("#a87646"), Vector3(0, -.1, 0)); j.ball(.4, Color("#a87646"), Vector3(0, .55, 0)); for s in [-1, 1]: j.ball(.16, Color("#a87646"), Vector3(s * .3, .88, 0)); j.box(Vector3(.26, .16, .08), DARK, Vector3(s * .16, .62, .36)); j.ball(.17, Color("#a87646"), Vector3(s * .5, .1, .15)); j.ball(.18, DARK, Vector3(s * .22, -.55, .12))
			j.box(Vector3(.3, .45, .1), WHITE, Vector3(0, -.05, .46)); j.box(Vector3(.1, .4, .12), DARK, Vector3(0, -.05, .5))
		"remote": j.box(Vector3(.6, 1.3, .26), DARK); for i in 6: j.ball(.09, [Color("#d9402e"), Color("#3fa555"), GOLD][i % 3], Vector3(i % 2 * .26 - .13, .4 - i / 2 * .28, .14))
		"cart": j.box(Vector3(1.5, 1.2, .4), Color("#4c4a52"), Vector3.ZERO, Vector3.ZERO, .1); j.box(Vector3(1.2, .7, .06), WHITE, Vector3(0, .12, .19), Vector3.ZERO, .05); for i in 3: j.box(Vector3(1.2, .12, .08), [UI.ORANGE, UI.GOLD, UI.TEAL][i], Vector3(0, .0 - i * .12, .2), Vector3.ZERO, .02)
		"0": j.ball(.55, Color("#9a948c"), Vector3.ZERO, Vector3(1.1, .85, .9)); j.ball(.3, Color("#87817a"), Vector3(.3, .25, .2))
		"1": for s in [-1, 1]: j.box(Vector3(.16, 1.1, .08), METAL, Vector3(0, .35, 0), Vector3(0, 0, s * .32), .03); j.part(Make.ring(.14, .25), Color("#d9402e"), Vector3(s * .26, -.35, 0), Vector3.ONE, Vector3(PI / 2, 0, 0))
		"2": j.box(Vector3(.9, 1.15, .05), WHITE, Vector3.ZERO, Vector3(0, 0, .1), .02); for i in 4: j.box(Vector3(.6, .05, .08), Color("#7f9ab5"), Vector3(0, .3 - i * .2, 0), Vector3(0, 0, .1), .02)

func machine() -> Node3D:                   # the walking vending machine
	var n := Node3D.new(); add_child(n); var j := Junk.new(); var r := Color("#d9402e")
	j.box(Vector3(2.3, 3.2, 1.5), r, Vector3(0, 2.0, 0), Vector3.ZERO, .3); j.box(Vector3(1.5, 1.6, .1), Color("#2a4650"), Vector3(-.2, 1.9, .73)); j.box(Vector3(1.9, .4, .1), DARK, Vector3(0, .8, .74)); j.box(Vector3(2.5, .3, 1.7), GOLD, Vector3(0, 3.6, 0)); j.box(Vector3(.22, .7, .1), WHITE, Vector3(.85, 2.1, .74))
	for i in 3: j.box(Vector3(.42, .5, .16), [UI.ORANGE, UI.TEAL, UI.GOLD][i], Vector3(-.72 + i * .52, 2.2, .8)); j.box(Vector3(.42, .5, .16), [UI.GOLD, UI.ORANGE, UI.TEAL][i], Vector3(-.72 + i * .52, 1.55, .8))
	for s in [-.45, .45]: j.ball(.34, Color.WHITE, Vector3(s, 3.1, .7), Vector3(1, 1.15, .6)); j.ball(.17, DARK, Vector3(s * .9, 3.08, .88), Vector3(1, 1.1, .6)); j.ball(.4, DARK, Vector3(s * 1.2, .2, .15), Vector3(1, .6, 1.5))
	j.bake(n); var a := Node3D.new(); a.name = "a"; n.add_child(a); Make.add(a, Make.tube(.75, 0, .9, 4), Make.mat(GOLD, .4, .6), Vector3(0, 5.2, 0)); Make.add(a, Make.round_box(Vector3(.42, .7, .42), .05), Make.mat(GOLD, .4, .6), Vector3(0, 5.9, 0))
	n.scale = Vector3.ONE * .85; return n

func mech() -> void:
	var m: Dictionary = b.map.d.mech
	match m.k:
		"train":
			var r: PackedVector3Array = b.map.rail()
			for i in range(3, r.size() - 3, 3):
				var d := r[i + 1] - r[i]; jn.base = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), r[i]); jn.box(Vector3(1.9, .12, .34), Color("#6b4630"), Vector3(0, .06, 0), Vector3.ZERO, .03)
				var l := r[mini(i + 3, r.size() - 1)].distance_to(r[i]) + .06; for s in [-.6, .6]: jn.box(Vector3(.12, .14, l), METAL, Vector3(s, .18, l / 2), Vector3.ZERO, .03)
			train = Node3D.new(); add_child(train); var j := Junk.new()
			j.box(Vector3(1.3, .4, 2.4), DARK, Vector3(0, .5, 0)); j.tube(.55, .55, 1.6, Color("#d9402e"), Vector3(0, 1.1, .4), Vector3(PI / 2, 0, 0)); j.box(Vector3(1.3, 1.5, .9), Color("#1f8a83"), Vector3(0, 1.4, -.8)); j.box(Vector3(1.6, .16, 1.2), GOLD, Vector3(0, 2.2, -.8)); j.tube(.3, .2, .7, DARK, Vector3(0, 1.9, .9)); j.ball(.2, GOLD, Vector3(0, 1.1, 1.25))
			for k in 2: j.box(Vector3(1.5, .7, 1.9), [GOLD, Color("#2f86c9")][k], Vector3(0, .7, -2.6 - k * 2.2), Vector3.ZERO, .15); j.box(Vector3(1.2, .1, 1.6), DARK, Vector3(0, 1.02, -2.6 - k * 2.2))
			for k in 8: j.tube(.3, .3, .14, METAL.darkened(.3), Vector3(.7 if k % 2 else -.7, .32, .8 - k / 2 * 1.7), Vector3(0, 0, PI / 2))
			j.bake(train)
		"hob":
			var c: Array = m.box; jn.base = Transform3D(Basis.IDENTITY, Vector3(c[0], 0, c[1])); jn.box(Vector3(c[2], .3, c[3]), Color("#2a2a30"), Vector3(0, -.03, 0), Vector3.ZERO, .14)
			for p in m.plates: var mt := StandardMaterial3D.new(); mt.albedo_color = Color("#4a4a52"); mt.emission_enabled = true; mt.emission = Color("#ff3a12"); mt.emission_energy_multiplier = 0; plates[int(p)] = mt; Make.add(self, Make.tube(1.5, 1.5, .16, 40), mt, b.map.pos(int(p)) + Vector3(0, .14, 0)); jn.base = Transform3D(Basis.IDENTITY, b.map.pos(int(p))); jn.part(Make.ring(1.5, 1.68), METAL, Vector3(0, .16, 0), Vector3(1, .6, 1)); for r in [.5, .95]: jn.part(Make.ring(r, r + .07), Color("#77777f"), Vector3(0, .22, 0), Vector3(1, .4, 1))
		"mower":
			mower = Node3D.new(); add_child(mower); var j := Junk.new(); j.box(Vector3(2, .8, 2.6), Color("#ef8a2a"), Vector3(0, .8, 0), Vector3.ZERO, .35); j.box(Vector3(2.3, .3, 2.8), DARK, Vector3(0, .45, 0)); for s in [-1, 1]: j.tube(.55, .55, .3, DARK, Vector3(s * 1.05, .5, -.7), Vector3(0, 0, PI / 2)); j.ball(.3, Color.WHITE, Vector3(s * .5, 1.25, 1.0)); j.ball(.15, DARK, Vector3(s * .46, 1.27, 1.24)); j.box(Vector3(.6, .12, .16), DARK, Vector3(s * .5, 1.6, 1.05), Vector3(0, 0, s * .4))
			for i in 5: j.tube(0, .16, .4, WHITE, Vector3(i * .4 - .8, .4, 1.45), Vector3(PI / 2, 0, 0))
			j.bake(mower); var l := Make.label(mower, "", Vector3(0, 3.2, 0), 120, Color("#ffd98a")); l.name = "l"
		"tide":
			water = Make.add(self, Make.round_box(Vector3(m.box[2], .9, m.box[3]), .3), Make.mat(Color(.35, .72, .86, .72), .1), Vector3(m.box[0], -.7, m.box[1]))

var _aim: Array = []
func aim(l: Array) -> void:                # arrows over the fields where the choices lead, for somebody alone at this screen: [field, field, field], -1 = none
	for n in _aim: n.queue_free()
	_aim.clear(); var D: GDScript = b.Desk
	for k in l.size():
		if l[k] < 0: continue
		var n := Node3D.new(); add_child(n); n.position = b.map.pos(l[k]); _aim.append(n)
		Make.add(n, Make.ring(1.45, 1.8), Make.mat(D.KEYC[k], .4, .8), Vector3(0, .25, 0)); Make.label(n, D.ARROW[k], Vector3(0, 2.1, 0), 300, D.KEYC[k].lightened(.15), true).outline_size = 60

func changed() -> void:                     # K is new
	var K: Dictionary = b.K; if not K.has("shops"): return
	while machines.size() < K.shops.size(): var n := machine(); n.position = stand(K.shops[machines.size()]); machines.append(n)
	while machines.size() > K.shops.size(): machines.pop_back().queue_free()
	b.sync(loose, K.loose.keys().map(func(k: int) -> Array: return [k, K.loose[k]]), func(w: Array) -> Node3D:
		var n := Node3D.new(); add_child(n); n.position = b.map.pos(w[0]) + Vector3(0, 9, 0)
		for i in clampi(ceili(w[1] / 2.0), 1, 4): var c := icon("coin", n); c.position = Vector3(cos(i * 1.7) * .5, .6 + i * .12, .75 + sin(i * 1.7) * .3)
		return n)
	b.sync(peels, K.nana.keys().map(func(k: int) -> Array: return [k]), func(w: Array) -> Node3D: var n := icon("banana", self); n.position = b.map.pos(w[0]) + Vector3(.5, .5, .7); n.scale = Vector3.ONE * 1.3; return n)
	b.sync(guards, K.guard.map(func(k: int) -> Array: return [k]), func(_w: Array) -> Node3D: return icon("guard", self))
	if train and _tw < 0: _place_train(float(K.spec.at))
	for p in plates: plates[p].emission_energy_multiplier = .45 if p in K.spec.hot and K.ph != "intro" else 0.0; plates[p].albedo_color = Color("#d8281a") if p in K.spec.hot and K.ph != "intro" else Color("#4a4a52")
	if mower and _mw.is_empty(): mower.position = b.map.pos(K.spec.at); _face_mower(b.map.pos(b.map.nodes[K.spec.at].b[0]))

func stand(n: int) -> Vector3: var p: Vector3 = b.map.pos(n); return Vector3(p.x, p.y, p.z - 1.9)
func _face_mower(p: Vector3) -> void: var d := p - mower.position; if Vector2(d.x, d.z).length() > .05: mower.rotation.y = atan2(d.x, d.z)
func _place_train(f: float) -> void:
	var p: Vector3 = b.map.rail_at(clampf(f, 0, 1)); var q: Vector3 = b.map.rail_at(clampf(f + .02, 0, 1)); var o: Vector3 = b.map.rail_at(clampf(f - .02, 0, 1)); var d := q - o; train.position = p; if d.length() > .001: train.rotation.y = atan2(d.x, d.z)

func effect(n: String, a: Array) -> void:
	var F: Dictionary = b.figs; var top := func(i: int) -> Vector3: return F[i].position + Vector3(0, 2.6, 0)
	match n:
		"coins":
			if not F.has(a[0]): return
			FX.word(self, F[a[0]].position + Vector3(0, .7 + b.ids.find(a[0]) % 3 * .8, 0), ("+%d" if a[1] >= 0 else "%d") % a[1], GOLD if a[1] >= 0 else Color("#ff7a5c"))
			for k in mini(absi(a[1]), 7): var c := icon("coin", self); var s: Vector3 = F[a[0]].position + Vector3(0, 1.4, 0); var e := s + Vector3(randf_range(-2, 2), randf_range(1.5, 3), randf_range(-.5, 1.5)); var up: bool = a[1] > 0; c.position = e if up else s; var t := c.create_tween().set_parallel(); t.tween_property(c, "position", s if up else e, .45 + k * .04).set_ease(Tween.EASE_IN if up else Tween.EASE_OUT).set_trans(Tween.TRANS_BACK); t.tween_property(c, "rotation:y", 9.0, .6); t.chain().tween_callback(c.queue_free)
		"item":
			if not F.has(a[0]): return
			var c := icon(a[1], self); c.position = top.call(a[0]); c.scale = Vector3.ONE * .1; var t := c.create_tween(); t.tween_property(c, "scale", Vector3.ONE * 1.5, .3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); t.tween_interval(.25)
			if a[2] and F.has(a[2]): t.tween_property(c, "position", top.call(a[2]) - Vector3(0, .8, 0), .35).set_trans(Tween.TRANS_BACK)
			else: t.tween_interval(.4)
			t.tween_property(c, "scale", Vector3.ONE * .01, .2); t.tween_callback(c.queue_free)
		"cart":
			if not F.has(a[0]): return
			var c := icon("cart", self); c.position = top.call(a[0]) + Vector3(0, 5, 0); c.scale = Vector3.ONE * 1.7; var t := c.create_tween(); t.tween_property(c, "position", top.call(a[0]) + Vector3(0, .6, 0), .5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT); t.parallel().tween_property(c, "rotation:y", TAU, 1.0); t.tween_interval(.6); t.tween_property(c, "scale", Vector3.ONE * .01, .25); t.tween_callback(c.queue_free)
		"duel":
			for k in 2: if F.has(a[k]): var c := icon(str(a[2 + k]), self); c.position = top.call(a[k]) + Vector3(0, .4, 0); c.scale = Vector3.ONE * .1; var t := c.create_tween(); t.tween_property(c, "scale", Vector3.ONE * 1.9, .35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); t.tween_interval(1.6); t.tween_property(c, "scale", Vector3.ONE * .01, .2); t.tween_callback(c.queue_free)
		"paw":
			var p: Vector3 = b.map.pos(a[0]); var c := Node3D.new(); add_child(c); var j := Junk.new(); var fur := Color("#e39a4c"); j.tube(1.9, 2.3, 16, fur, Vector3(0, 3, -9), Vector3(PI / 2 - .35, 0, 0)); for i in 4: j.tube(2.0, 2.1, .8, fur.darkened(.25), Vector3(0, 1.6 + i * 1.0, -5 - i * 2.8), Vector3(PI / 2 - .35, 0, 0))
			j.ball(2.6, fur.lightened(.15), Vector3(0, 1.4, 0), Vector3(1.1, .75, 1.1)); for i in 4: j.ball(.9, fur.lightened(.25), Vector3(i * 1.25 - 1.9, .9, 2.1), Vector3(1, .9, 1.2))
			j.bake(c, .9); c.position = p + Vector3(-13, 7, -7); c.rotation.y = -.5; var t := c.create_tween(); t.tween_property(c, "position", p + Vector3(-4, .4, 0), .4).set_trans(Tween.TRANS_BACK); t.tween_property(c, "position", p + Vector3(5, .4, 0), .28); t.parallel().tween_property(c, "rotation:y", .5, .28); t.tween_callback(func() -> void: FX.burst(self, p + Vector3.UP, GOLD, 26, 10); b.do_fx("shake", [.7]); Sfx.play("hit")); t.tween_interval(.25); t.tween_property(c, "position", p + Vector3(8, 12, -14), .6); t.tween_callback(c.queue_free)
		"stink": for k in 3: FX.burst(self, b.map.pos(a[0]) + Vector3(k - 1, .5, 0), Color("#9bbf3f"), 14, 5)
		"snap": for x in a[0]: FX.burst(self, b.map.pos(x) + Vector3.UP * .5, METAL, 10)
		"train": _tw = 0.0
		"mow": _mw = [a[0], 0.0]
		"event": if a[0] == "shake": for m in machines: m.position.y += 1.5

# ---------------------------------------------------------------- every frame
func view(dt: float) -> void:
	for n in _aim: n.get_child(1).position.y = 2.1 + absf(sin(_t * 3.0)) * .5
	_t += dt; var K: Dictionary = b.K
	var w: Array = b.S.c; var k := 1 - exp(-(4.5 if b.K.ph == "move" else 5.0) * dt); for i in 4: _c[i] = lerpf(_c[i], w[i], k)
	var c := Vector3(_c[0], _c[1], _c[2] - .2); var dir := Vector3(0, .78, .66).lerp(Vector3(0, .6, .8), clampf((26 - _c[3]) / 16, 0, 1)).normalized(); var cam: Camera3D = b.cam; var asp := get_viewport().get_visible_rect().size.aspect()
	b._home = Transform3D(Basis.IDENTITY, c + dir * _c[3] * maxf(1.0, 1.7 / asp)).looking_at(c + Vector3(0, .8, 0)); cam.transform = b._home
	for i in machines.size():
		var m: Node3D = machines[i]; if i >= K.shops.size(): continue
		var g := stand(K.shops[i]); var d := Vector2(g.x - m.position.x, g.z - m.position.z).length()
		if d > .1: var s := minf(d, 17 * dt) / d; m.position.x = lerpf(m.position.x, g.x, s); m.position.z = lerpf(m.position.z, g.z, s); m.position.y = lerpf(m.position.y, g.y + absf(sin(_t * 11)) * 1.2, 1 - exp(-20 * dt)); m.rotation.z = sin(_t * 11) * .16
		else: m.position.y = lerpf(m.position.y, g.y, 1 - exp(-14 * dt)); m.rotation.z = sin(_t * 2.1 + i) * .04
		m.get_node("a").position.y = sin(_t * 4) * .3; m.get_node("a").rotation.y = _t * 1.5
	for n in loose: loose[n].position.y = lerpf(loose[n].position.y, b.map.pos(n).y, 1 - exp(-7 * dt)); for x in loose[n].get_children(): x.rotation.y = _t * 2.4
	for i in guards: if b.figs.has(i): var f: Node3D = b.figs[i]; guards[i].position = guards[i].position.lerp(f.position + Vector3(1.0, .75 + absf(sin(_t * 5)) * .1, .5), 1 - exp(-9 * dt))
	var lead: int = b.order()[0]; crown.visible = b.figs.has(lead) and (K.round > 1 or K.carts[lead].size() > 0)
	if crown.visible: crown.position = b.figs[lead].position + Vector3(0, 3.15 + sin(_t * 3) * .08, 0); crown.rotation.y = _t
	if train and _tw >= 0: _tw += dt / 1.8; var to: float = K.spec.at; _place_train(_tw if to > .5 else 1.0 - _tw); if _tw >= 1: _tw = -1; _place_train(to)
	if mower:
		var l: Label3D = mower.get_node("l"); l.text = str(K.spec.go) if K.ph in ["plan", "intro", "items", "move"] else ""
		if _mw:
			_mw[1] += dt * 4.2; var p: Array = _mw[0]; var i := int(_mw[1])
			if i >= p.size() - 1: _mw = []; mower.position = b.map.pos(p[-1])
			else: var q: Vector3 = (b.map.pos(p[i]) as Vector3).lerp(b.map.pos(p[i + 1]), _mw[1] - i); _face_mower(b.map.pos(p[i + 1])); mower.position = q
	if water: water.position.y = lerpf(water.position.y, (.75 if K.spec.get("up", false) and K.ph != "intro" else -.15) + sin(_t * 1.5) * .05, 1 - exp(-2.5 * dt))
