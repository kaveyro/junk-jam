extends Node3D
# Picture of the platform fighter: three arenas, swinging arms, camera on the pack. Reads only K and S of the module.
const D := preload("res://modules/rumble/moves.gd")
const Junk := preload("res://kits/junk.gd")
const M := preload("res://modules/rumble/main.gd")
const ARC := "shader_type spatial; render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never; uniform vec4 c : source_color; uniform float k = 0.0; void fragment() { float a = smoothstep(k - .1, 1.0, UV.x) * smoothstep(0.0, .35, UV.y) * smoothstep(1.02, .9, UV.y); ALBEDO = mix(c.rgb, vec3(1.0), smoothstep(.45, .95, UV.y) * .75); ALPHA = a * c.a * (1.0 - k); }"
const WALL := "shader_type spatial; render_mode unshaded, shadows_disabled; uniform int kind; uniform vec3 a : source_color; uniform vec3 b : source_color; uniform vec3 c : source_color; varying vec2 w;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.7, 78.2))) * 43758.5); }
void vertex() { w = VERTEX.xy; }
void fragment() { vec3 k = a; vec2 p = w;
 if (kind == 0) { float s = step(.5, fract(p.x / 3.2)); k = mix(a, b, s * .55); vec2 q = vec2(fract(p.x / 3.2 + .25) - .5, fract(p.y / 3.6 + step(.5, fract(p.x / 6.4 + .125)) * .5) - .5); q *= vec2(3.2, 3.6); float d = length(q); float pet = .34 + .13 * cos(atan(q.y, q.x) * 6.0); k = mix(k, c, .6 * smoothstep(.04, -.04, d - pet)); k = mix(k, a * .8, smoothstep(.04, -.04, d - .14)); }
 else if (kind == 1) { vec2 t = p / 2.2; vec2 i = floor(t); vec2 f = abs(fract(t) - .5); k = mix(a, b, .5 * h(i)); if (mod(i.x + i.y, 7.0) < .5) k = mix(k, c, .55); k *= 1.0 - .28 * smoothstep(.45, .48, max(f.x, f.y)); k += .05 * smoothstep(.3, .0, length(fract(t) - vec2(.25, .75))); }
 else { vec2 t = p / vec2(5.4, 5.4); vec2 q = (fract(t) - .5); q.x += (step(1.0, mod(t.y, 2.0)) - .5) * 0.0; float d = max(abs(q.x) + pow(abs(q.y), 3.0) * 2.0, abs(q.y) + pow(abs(q.x), 3.0) * 2.0) * 2.0; k = mix(b, a, smoothstep(.9, .94, d)); k = mix(k, c, smoothstep(.66, .62, d)); k = mix(k, a, smoothstep(.38, .34, d)); }
 ALBEDO = k * mix(.62, 1.0, smoothstep(-13.0, 9.0, p.y)) * (1.0 - .35 * smoothstep(12.0, 34.0, abs(p.x))); }"
var m: Module
var figs: Dictionary
var pct := {}; var held := {}; var wk := {}; var seen := {}; var lt := {}; var trail := {}; var cloud := {}; var turn := {}
var plats: Array = []; var things := {}; var toast: Node3D; var coil: StandardMaterial3D; var bars: Array = []; var arrows: Array = []; var disc: Node3D; var drums: Array = []
var dots_ := {}; var badges := {}; var second: Dictionary = {}
var ctr := Vector2(0, 4); var half := 8.0
var dark := false

func start() -> void:
	figs = m.figs; dark = m.knob.has("dark"); var W: float = m.K.w
	Make.world(self, [Color("#7d9a86"), Color("#2f6f8a"), Color("#4a2a55"), Color("#8a5a86"), Color("#8a5a35")][m.K.m], [Color("#f1ddb0"), Color("#cfe6ea"), Color("#e8a070"), Color("#ffd9c0"), Color("#f0d9a8")][m.K.m], dark, Color("#fff1d6"), Vector3(-42, -28, 0), -26.0); m.camera(Vector3(0, 6, 30), Vector3(0, 4, 0), 34)
	var wall := QuadMesh.new(); wall.size = Vector2(110, 60); var wm := ShaderMaterial.new(); wm.shader = Brawl.shader("rumble_wall", WALL); wm.set_shader_parameter("kind", [0, 1, 2, 0, 2][m.K.m]); var dim := .16 if dark else 1.0; var pal: Array = [["#8fae98", "#a5c0a4", "#dcd9ae"], ["#3f86a3", "#66a9bf", "#f0c46a"], ["#3d2848", "#573352", "#8f4a42"], ["#c08aa8", "#d8a8b8", "#f6e0b0"], ["#6b4a34", "#86603f", "#c08a4a"]][m.K.m]
	for q in 3: var c := Color(pal[q]); wm.set_shader_parameter("abc"[q], Color(c.r * dim, c.g * dim, c.b * dim))
	Make.add(self, wall, wm, Vector3(0, 6, -9))
	match int(m.K.m):
		0: kitchen(W)
		1: laundry(W)
		2: record(W)
		3: toybox(W)
		4: bench(W)
	for i in m.ids: dress(i)
	board()

func slab(k: int, c: Color, edge: Color, h := .45) -> Node3D:           # a soft shelf that may move
	var q: Vector3 = m.plat(k, 0.0); var x := Node3D.new(); add_child(x); x.position = Vector3(q.x, q.y, 0); plats.append([k, x]); Make.box(x, Vector3(q.z * 2, h, 3.0), c, Vector3(0, -h / 2 - .06, 0), .12); Make.box(x, Vector3(q.z * 2 + .16, .14, 3.2), edge, Vector3(0, -.07, 0), .06); return x

func kitchen(W: float) -> void:
	var j := Junk.new(); var w := 9.6 * W; j.box(Vector3(w * 2, 1.1, 3.8), Color("#9a5a33"), Vector3(0, -.68, 0), Vector3.ZERO, .16); j.box(Vector3(w * 2 + .3, .18, 4.0), Color("#e2a04a"), Vector3(0, -.09, 0), Vector3.ZERO, .08)
	for k in 9: j.box(Vector3(w * 2 / 9 - .25, .5, .1), Color("#b56d3e"), Vector3((k - 4) * w * 2 / 9, -.72, 1.9), Vector3.ZERO, .05)
	for s: float in [-1.0, 1.0]: j.box(Vector3(.7, 5.5, .7), Color("#5c3420"), Vector3(s * w * .72, -3.8, -1.2), Vector3.ZERO, .15); j.box(Vector3(.6, 5.2, .6), Color("#6f4128"), Vector3(s * w * .72, -2.6, -3.4), Vector3(.75, 0, 0), .12)
	j.box(Vector3(w * 2 - .3, 2.5, 3.4), Color("#8a5030"), Vector3(0, -2.2, 0), Vector3.ZERO, .15); for k in 6: j.box(Vector3(w * 2 / 6 - .35, 1.7, .12), Color("#a8653c"), Vector3((k - 2.5) * w * 2 / 6.1, -2.3, 1.72), Vector3.ZERO, .06); j.part(Make.ball(.18), Color("#f2c14a"), Vector3((k - 2.5) * w * 2 / 6.1, -1.9, 1.85))
	j.box(Vector3(52, .8, 3), Color("#6f4128"), Vector3(0, -9.6, -6.5), Vector3.ZERO, .1)                       # the shelf below and the one behind
	for k in 14: var kind: String = ["jar", "mug", "can", "pot", "books", "jar", "lemon"][k % 7]; j.thing(kind, Vector3(-20 + k * 3.1, -9.2, -6.4), k * .7, 1.15, k)
	j.box(Vector3(17, .5, 2.6), Color("#7a4a2e"), Vector3(-15, 7.4, -7.4), Vector3.ZERO, .1); j.box(Vector3(17, .5, 2.6), Color("#7a4a2e"), Vector3(16, 10.2, -7.4), Vector3.ZERO, .1)
	for k in 5: j.thing(["can", "mug", "jar", "bulb", "pot"][k], Vector3(-21.5 + k * 3.3, 7.65, -7.3), k, .95, k + 1); j.thing(["books", "jar", "plate", "mug", "can"][k], Vector3(10 + k * 3.2, 10.45, -7.3), k * 2, .95, k + 3)
	j.bake(self); var i := 1
	for c: Color in [Color("#d9503a"), Color("#d9503a"), Color("#1f8a83")]: var x := slab(i, c, Color("#f3dfae")); i += 1; for s: float in [-1.0, 1.0]: Make.add(x, Make.pill(.06, 9), Make.mat(Color("#5c3420")), Vector3(s * 1.7, 4.4, -1.2))
	var t := Node3D.new(); add_child(t); t.position.y = -.02; Make.box(t, Vector3(3.5, 1.9, 4.3), Color("#cfd6d8"), Vector3(0, -.95, 0), .4, .2); Make.box(t, Vector3(.35, .5, .3), UI.DARK, Vector3(1.0, -.9, 2.2), .08); coil = StandardMaterial3D.new(); coil.albedo_color = Color("#2b1d18"); coil.emission_enabled = true; coil.emission = Color("#ff5a1a"); coil.emission_energy_multiplier = 0
	for z: float in [-.8, .8]: Make.add(t, Make.round_box(Vector3(2.7, .06, .7), .02), coil, Vector3(0, .02, z))
	toast = Node3D.new(); add_child(toast); toast.visible = false; for z: float in [-.8, .8]: Make.box(toast, Vector3(1.9, 1.9, .4), Color("#c98a45"), Vector3(0, 0, z), .3, .8); Make.box(toast, Vector3(1.55, 1.55, .44), Color("#f0cf94"), Vector3(0, 0, z), .25, .9)

func toybox(W: float) -> void:
	var j := Junk.new(); var w := 7.6 * W
	j.box(Vector3(w * 2, 4.5, 4.2), Color("#e0705a"), Vector3(0, -2.35, 0), Vector3.ZERO, .25); j.box(Vector3(w * 2 + .3, .24, 4.4), Color("#f3dfae"), Vector3(0, -.12, 0), Vector3.ZERO, .1); j.box(Vector3(w * 2 + .2, .5, 4.3), Color("#b84a3e"), Vector3(0, -4.4, 0), Vector3.ZERO, .15)
	for k in 7: j.part(Make.ring(.55, .8), [Color("#f7c325"), Color("#35c8d8"), Color("#8dcf6a")][k % 3], Vector3((k - 3) * w * 2 / 7.4, -2.3, 2.12), Vector3.ONE, Vector3(PI / 2, 0, 0))
	j.box(Vector3(60, 1, 5), Color("#a8708f"), Vector3(0, -9.8, -6), Vector3.ZERO, .2); for k in 13: j.thing(Arena.Junk.TOYS[k % Arena.Junk.TOYS.size()], Vector3(-20 + k * 3.3, -9.2, -5.6), k * .8, 1.5, k)
	j.bake(self)
	for k in 2: var x := slab(1 + k, [Color("#35a8b8"), Color("#8a6cc0")][k], Color("#f3dfae"), .5); for q in 3: Make.box(x, Vector3(1.15, 1.1, 1.3), [Color("#f7c325"), Color("#ee6a5a"), Color("#6fb85a")][(q + k) % 3], Vector3((q - 1) * 1.15, -1.15, 0), .12)
	var t := slab(3, Color("#f2a13a"), Color("#fff0d0"), .5); for s: float in [-1.0, 1.0]: Make.add(t, Make.pill(.05, 10), Make.mat(Color("#fff0d0")), Vector3(s * 1.7, 5.0, -1.0)); Make.add(t, Make.ball(.35), Make.mat(Color("#d9503a")), Vector3(s * 1.7, -.3, 1.5))
func bench(W: float) -> void:
	var j := Junk.new()
	for k in 2:
		var q: Array = D.MAPS[4][k]; var x: float = q[0] * W; var w: float = q[2] * W; var y: float = q[1]; var d: float = q[3]; var c := [Color("#a8683c"), Color("#4f8a8a")][k] as Color
		j.box(Vector3(w * 2, d - .1, 4.2), c, Vector3(x, y - d / 2 - .05, 0), Vector3.ZERO, .2); j.box(Vector3(w * 2 + .25, .24, 4.4), c.lightened(.35), Vector3(x, y - .12, 0), Vector3.ZERO, .1)
		for r in int(d / 1.5): j.box(Vector3(w * 2 - .7, 1.15, .12), c.darkened(.2), Vector3(x, y - 1.0 - r * 1.45, 2.1), Vector3.ZERO, .06); j.part(Make.ball(.16), Color("#f2c14a"), Vector3(x, y - 1.0 - r * 1.45, 2.25))
	j.box(Vector3(60, 1, 5), Color("#5c3c28"), Vector3(0, -9.8, -6), Vector3.ZERO, .2); for k in 13: j.thing(["can", "spool", "books", "bulb", "tape", "jar"][k % 6], Vector3(-20 + k * 3.3, -9.2, -5.6), k * .8, 1.3, k)
	for k in 9: j.box(Vector3(.35, 2.4 + k % 3 * .6, .2), Color("#c9ced6"), Vector3(-19 + k * 4.8, 9.5, -7.6), Vector3(0, 0, sin(k * 2.0) * .12), .08); j.box(Vector3(.6, 1.0, .35), [Color("#d9503a"), Color("#2f7fe0"), Color("#f2b134")][k % 3], Vector3(-19 + k * 4.8, 8.0 - k % 3 * .3, -7.6), Vector3(0, 0, sin(k * 2.0) * .12), .12)
	j.box(Vector3(56, .5, 1.2), Color("#7a4a2e"), Vector3(0, 11.2, -7.8), Vector3.ZERO, .1); j.bake(self)
	var r_ := slab(2, Color("#c9a24a"), Color("#fff0d0"), .35); for s in 9: Make.box(r_, Vector3(.05, .3, .05), UI.DARK, Vector3((s - 4) * .5, -.1, 1.6), .01)
	var b := slab(3, Color("#d9503a"), Color("#f3dfae"), .6); Make.add(b, Make.pill(.08, 9), Make.mat(Color("#8d95a5"), .3, 0, .4), Vector3(0, 4.5, -.9))

func laundry(W: float) -> void:
	var j := Junk.new(); var hw := 4.4 * W
	for s: float in [-1.0, 1.0]:
		var c := Color("#f2ece0") if s < 0 else Color("#efb84e"); var x := s * 6.4 * W; j.box(Vector3(hw * 2, 5.4, 4.2), c, Vector3(x, -2.75, 0), Vector3.ZERO, .35); j.box(Vector3(hw * 2 + .2, .22, 4.3), c.darkened(.18), Vector3(x, -.1, 0), Vector3.ZERO, .1); j.box(Vector3(hw * 1.8, .75, .1), c.darkened(.32), Vector3(x, -.75, 2.1), Vector3.ZERO, .04); j.box(Vector3(hw * 2 - .5, 5, 3.6), Color("#2b2f3a"), Vector3(x, -7.6, 0), Vector3.ZERO, .2)
		j.part(Make.ring(1.45, 1.85), Color("#a9b0b6"), Vector3(x, -3.1, 2.15), Vector3.ONE, Vector3(PI / 2, 0, 0)); for k in 3: j.part(Make.tube(.22, .22, .3), Color("#d9503a") if k == 0 else Color("#3a2a24"), Vector3(x - hw * .7 + k * .7, -.75, 2.15), Vector3.ONE, Vector3(PI / 2, 0, 0))
		var g := Node3D.new(); g.position = Vector3(x, -3.1, 2.1); add_child(g); drums.append(g); Make.add(g, Make.tube(1.45, 1.45, .1, 32), Make.mat(Color("#274a63"), .1), Vector3.ZERO, Vector3.ONE, Vector3(PI / 2, 0, 0)); for k in 5: Make.add(g, Make.ball(.42), Make.mat([Color("#ee6a5a"), Color("#f7e6b0"), Color("#7fd0c0"), Color("#f2a13a"), Color("#b58ae0")][k], .8), Vector3(cos(k * 1.26) * .8, sin(k * 1.26) * .8, .08), Vector3(1.2, .8, .3), Vector3(0, 0, k))
	for k in 15: j.box(Vector3(1.5, 2.2 + k % 3 * .5, .12), [Color("#e0705a"), Color("#f3e3b8"), Color("#e8ac34"), Color("#7cc0a4"), Color("#9a7ac0")][k % 5], Vector3(-22 + k * 3.2, 9.6 - k % 3 * .25, -7.6), Vector3(0, 0, sin(k * 3.0) * .05), .05)      # washing on the wall line
	j.part(Make.pill(.06, 60), Color("#efe6d2"), Vector3(0, 10.9, -7.6), Vector3.ONE, Vector3(0, 0, PI / 2)); j.box(Vector3(60, 1, 4), Color("#255468"), Vector3(0, -10.5, -6), Vector3.ZERO, .1)
	for k in 12: j.thing(["soap", "spool", "peg", "sock", "button", "can"][k % 6], Vector3(-19 + k * 3.5, -10, -5.5), k, 1.3, k)
	j.bake(self)
	var b := slab(1, Color("#c58f4e"), Color("#e9c98a"), 1.0); Make.box(b, Vector3(2.9, .5, 2.4), Color("#a8703a"), Vector3(0, -1.2, 0), .2); for s: float in [-1.0, 1.0]: Make.add(b, Make.pill(.05, 7), Make.mat(Color("#efe6d2")), Vector3(s * 1.4, 3.4, -1.0), Vector3.ONE, Vector3(0, 0, s * .35))
	for k in 2:
		var q: Vector3 = m.plat(2 + k, 0); var x := Node3D.new(); add_child(x); x.position = Vector3(q.x, q.y, 0); plats.append([2 + k, x]); for z: float in [-.9, 0.0, .9]: Make.add(x, Make.pill(.09, q.z * 2 + .2), Make.mat(Color("#fff4dc")), Vector3(0, -.07, z), Vector3.ONE, Vector3(0, 0, PI / 2))
		for s: float in [-1.0, 1.0]: Make.box(x, Vector3(.25, .35, 2.6), Color("#d9503a"), Vector3(s * q.z, -.05, 0), .1); Make.add(x, Make.pill(.05, 9), Make.mat(Color("#3a2a24")), Vector3(s * q.z, 4.4, -1.0))
		for c in 3: Make.box(x, Vector3(1.0, 1.15, .1), [Color("#4a7fc0"), Color("#e07a9a"), Color("#5da856")][(c + k) % 3], Vector3((c - 1) * 1.35, -.7, .95), .04, .9)

func record(W: float) -> void:
	var j := Junk.new(); var w := 8.8 * W; j.box(Vector3(w * 2, 1.5, 4.4), Color("#8a4e2b"), Vector3(0, -1.0, 0), Vector3.ZERO, .2); j.box(Vector3(w * 2 - .6, .5, .1), Color("#d9d2c0"), Vector3(0, -1.05, 2.2), Vector3.ZERO, .05); for k in 6: j.part(Make.tube(.24, .24, .4), [UI.ORANGE, UI.GOLD, UI.TEAL][k % 3], Vector3(-w + 1.6 + k * .75, -1.05, 2.3), Vector3.ONE, Vector3(PI / 2, 0, 0))
	for s: float in [-1.0, 1.0]: j.tube(.6, .8, 1.0, Color("#2b1d18"), Vector3(s * w * .8, -2.2, 0));
	j.box(Vector3(w * 2 - .3, 2.1, 3.6), Color("#6f3b2a"), Vector3(0, -2.6, 0), Vector3.ZERO, .2); for k in 2: j.part(Make.ring(.55, .8), Color("#f2b134"), Vector3((k * 2 - 1) * w * .55, -2.6, 1.85), Vector3.ONE, Vector3(PI / 2, 0, 0))
	j.box(Vector3(56, 7, 3.4), Color("#5a2f3c"), Vector3(0, -8.5, -5), Vector3.ZERO, .3); j.box(Vector3(w * 2 + 3, 1, 5), Color("#6f3b2a"), Vector3(0, -3.2, -.6), Vector3.ZERO, .15); for k in 12: j.thing(["cassette", "books", "tape", "mug", "bulb", "cassette"][k % 6], Vector3(-19 + k * 3.4, -5, -4.2), k * .4, 1.2, k)
	j.bake(self); disc = Node3D.new(); disc.position.y = -.13; add_child(disc); Make.add(disc, Make.tube(w - .25, w - .25, .26, 64), Make.mat(Color("#1d1a22"), .25), Vector3.ZERO, Vector3(1, 1, 2.1 / w)); Make.add(disc, Make.tube(w * .33, w * .33, .3, 40), Make.mat(UI.ORANGE), Vector3.ZERO, Vector3(1, 1, 2.1 / w))
	for r: float in [.5, .65, .8, .92]: Make.add(disc, Make.ring(w * r - .05, w * r + .03), Make.mat(Color("#4a4652"), .3), Vector3(0, .12, 0), Vector3(1, .3, 2.1 / w))
	for k in 9: var a := MeshInstance3D.new(); a.mesh = PrismMesh.new(); a.mesh.size = Vector3(.55, .7, .12); a.material_override = Make.mat(UI.ORANGE, .4, .5); add_child(a); arrows.append(a)
	for k in 2:
		var x := slab(1 + k, Color("#a8683c"), Color("#e8c48a"), .5); Make.box(x, Vector3(3.5, 3.6, 2.6), Color("#5c3420"), Vector3(0, -2.4, 0), .2); for y: float in [-1.6, -3.1]: Make.add(x, Make.tube(.75 if y < -2 else .5, .55 if y < -2 else .35, .25), Make.mat(Color("#2b1d18")), Vector3(0, y, 1.3), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(x, Make.ring(.6 if y < -2 else .4, .85 if y < -2 else .6), Make.mat(UI.GOLD, .3, .3), Vector3(0, y, 1.4), Vector3.ONE, Vector3(PI / 2, 0, 0))
	var arm := slab(3, Color("#a9b0b6"), Color("#e8eef0"), .3); Make.add(arm, Make.ball(.6), Make.mat(Color("#d9503a")), Vector3(3.1, -.15, -.6)); Make.add(arm, Make.pill(.16, 8), Make.mat(Color("#a9b0b6"), .2, 0, .5), Vector3(5.4, -2.0, -2.4), Vector3.ONE, Vector3(.35, 0, .95))
	for k in 17: bars.append(Make.box(self, Vector3(1.5, 1, .4), [UI.TEAL, UI.GOLD, UI.ORANGE, Color("#ee4b7a")][k % 4].darkened(.75 if dark else .1), Vector3(-17.6 + k * 2.2, -3.5, -7.4), .1))

# ---------------------------------------------------------------- figures and junk
func dress(i: int) -> void:
	var f := Fig.of(i); f.scale = Vector3.ONE * 1.22 * m.kn("size"); f.set_dark(dark); f.process_priority = -1; m.add_child(f); figs[i] = f; var a: Array = m.S.p[i]; f.position = Vector3(a[0].x, a[0].y, 0); f.rotation.y = a[2][8] * 1.15; turn[i] = 0.0
	if f.tag: f.tag.position.y = f.top + 1.02; f.tag.pixel_size = .0095
	var l := Node3D.new(); f.add_child(l); l.position.y = f.top + .5; var many := m.ids.size() > 5; if f.tag: f.tag.visible = not many
	var dot := Make.add(l, Make.ball(.24), Brawl.soft(heat(0), 1.1), Vector3.ZERO, Vector3(1, 1, .3)); Make.add(l, Make.ring(.25, .36), Brawl.soft(Game.me.color(i).darkened(.1), 1.0), Vector3.ZERO, Vector3.ONE, Vector3(PI / 2, 0, 0)); for c: Node in l.get_children(): c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dots_[i] = dot
	pct[i] = l; seen[i] = -1; lt[i] = 0.0; wk[i] = 0
	var c := Game.me.color(i); var s := Brawl.smoke(self, Color(c.lightened(.25), .8), 16, .5, .42); s.emitting = false; trail[i] = s
	var h := Node3D.new(); f.add_child(h); held[i] = h; var g := Node3D.new(); f.add_child(g); cloud[i] = g; g.visible = false; for k in 5: Make.add(g, Make.ball(.6), Make.mat(Color("#cfc6bd"), .95), Vector3((k - 2) * .5, -.15 + (.15 if k % 2 else 0.0), .1), Vector3(1, .75, .9))

func board() -> void:             # below: everybody's lives, damage as a colour, weapon
	var cl := CanvasLayer.new(); cl.layer = 3; add_child(cl); var r := UI.row(18); cl.add_child(r); r.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); r.grow_horizontal = Control.GROW_DIRECTION_BOTH; r.grow_vertical = Control.GROW_DIRECTION_BEGIN; r.offset_bottom = -18
	for i: int in m.ids:
		var c := Game.me.color(i); var b := UI.row(8); r.add_child(b); var p := Panel.new(); p.custom_minimum_size = Vector2(62, 62); b.add_child(p); var st := UI.sty(heat(0), 31, 0, 7, c); p.add_theme_stylebox_override("panel", st)
		var n := UI.outline(UI.text("", 30, UI.CREAM, 1000, true), 10); n.set_anchors_preset(Control.PRESET_FULL_RECT); n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; p.add_child(n); var v := UI.col(-4); v.alignment = BoxContainer.ALIGNMENT_CENTER; b.add_child(v)
		if m.ids.size() <= 6: v.add_child(UI.outline(UI.text(Game.me.nm(i), 19, c.lightened(.35), 900), 8))
		var w := UI.outline(UI.text("", 16 if m.ids.size() <= 6 else 13, UI.CREAM, 800), 7); v.add_child(w); badges[i] = [p, st, n, w]; p.pivot_offset = Vector2(31, 31)
	UI.ignore(r)
static func junk(k: int) -> Node3D:                          # held at the origin, points along +z
	var x := Node3D.new(); var wood := Make.mat(Color("#d9a05c"), .6)
	match k:
		D.PIN: Make.add(x, Make.pill(.24, 1.25), wood, Vector3(0, 0, .85), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(x, Make.pill(.1, 2.0), Make.mat(Color("#d9503a")), Vector3(0, 0, .85), Vector3.ONE, Vector3(PI / 2, 0, 0))
		D.BROLLY:
			Make.add(x, Make.pill(.06, 2.2), Make.mat(Color("#a9b0b6"), .3, 0, .5), Vector3(0, 0, .8), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(x, Make.ring(.1, .22), wood, Vector3(0, -.12, -.3), Vector3.ONE, Vector3(0, 0, PI / 2)); var c := Node3D.new(); c.name = "cap"; c.position.z = 1.75; x.add_child(c)
			for q in 3: Make.add(c, Make.tube([.02, .24, .38][q], [.24, .38, .46][q], .42, 10), Make.mat([Color("#ee4b7a"), Color("#fff0d0"), Color("#ee4b7a")][q]), Vector3(0, 0, -.2 - q * .42), Vector3.ONE, Vector3(PI / 2, 0, 0))
		D.PLUNGER: Make.add(x, Make.pill(.08, 1.4), wood, Vector3(0, 0, .5), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(x, Make.tube(.2, .46, .5), Make.mat(Color("#e8432f")), Vector3(0, 0, 1.35), Vector3.ONE, Vector3(-PI / 2, 0, 0))
		D.PAN: Make.add(x, Make.pill(.09, .9), Make.mat(Color("#8a4e2b")), Vector3(0, 0, .3), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(x, Make.tube(.62, .52, .18), Make.mat(Color("#3f4552"), .35), Vector3(0, 0, 1.2), Vector3.ONE, Vector3(0, 0, PI / 2)); Make.add(x, Make.ring(.54, .66), Make.mat(Color("#8d95a5"), .3), Vector3(-.07, 0, 1.2), Vector3.ONE, Vector3(0, 0, PI / 2))
		D.CHICKEN:
			var y := Make.mat(Color("#ffd84a"), .35); var r := Make.mat(Color("#e8432f")); Make.add(x, Make.ball(.34), y, Vector3(0, 0, .75), Vector3(.85, .9, 1.35)); Make.add(x, Make.pill(.13, .8), y, Vector3(0, .1, 1.25), Vector3.ONE, Vector3(PI / 2 - .25, 0, 0)); Make.add(x, Make.ball(.2), y, Vector3(0, .22, 1.65)); Make.add(x, Make.ball(.1), r, Vector3(0, .43, 1.62), Vector3(.6, 1, 1.4)); Make.add(x, Make.tube(.0, .1, .25, 10), Make.mat(Color("#ff8a2a")), Vector3(0, .2, 1.9), Vector3.ONE, Vector3(PI / 2, 0, 0))
			for s: float in [-1.0, 1.0]: Make.add(x, Make.pill(.05, .5), Make.mat(Color("#ff8a2a")), Vector3(s * .12, -.05, .2), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(x, Make.ball(.05), Make.mat(UI.DARK), Vector3(s * .16, .28, 1.72))
		D.FORKS:
			for s: float in [-.16, .16]: Make.add(x, Make.pill(.06, .9), Make.mat(Color("#c9ced6"), .2, 0, .5), Vector3(s, 0, .35), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(x, Make.round_box(Vector3(.3, .07, .16), .03), Make.mat(Color("#c9ced6"), .2, 0, .5), Vector3(s, 0, .85)); for q in 3: Make.add(x, Make.pill(.03, .45), Make.mat(Color("#c9ced6"), .2, 0, .5), Vector3(s + (q - 1) * .11, 0, 1.08), Vector3.ONE, Vector3(PI / 2, 0, 0))
		D.DRYER: Make.add(x, Make.tube(.2, .27, 1.0), Make.mat(Color("#ff5fa2"), .25), Vector3(0, .1, .75), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(x, Make.ball(.34), Make.mat(Color("#ff5fa2"), .25), Vector3(0, .1, .3)); Make.add(x, Make.tube(.24, .2, .2), Make.mat(Color("#2b2430")), Vector3(0, .1, 1.3), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(x, Make.pill(.13, .75), Make.mat(Color("#ffb0d0")), Vector3(0, -.3, .25), Vector3.ONE, Vector3(.2, 0, 0))
		D.GUST: for q in 3: Make.add(x, Make.ring(.2 + q * .12, .28 + q * .12), Brawl.soft(Color(.85, .97, 1, .8 - q * .2), 1.3), Vector3(0, 0, -q * .35), Vector3.ONE, Vector3(PI / 2, 0, 0))
		D.DROP:          # crossed tools on a shield
			Make.add(x, Make.tube(.62, .62, .14, 28), Make.mat(UI.GOLD, .25, .3), Vector3(0, .15, 0), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(x, Make.tube(.5, .5, .18, 28), Make.mat(Color("#d9503a"), .4), Vector3(0, .15, 0), Vector3.ONE, Vector3(PI / 2, 0, 0))
			for s: float in [-1.0, 1.0]: Make.add(x, Make.pill(.08, 1.5), Make.mat(Color("#fff0d0"), .3, .2), Vector3(0, .15, .14), Vector3.ONE, Vector3(0, 0, s * .8)); Make.add(x, Make.pill(.08, 1.5), Make.mat(Color("#fff0d0"), .3, .2), Vector3(0, .15, -.14), Vector3.ONE, Vector3(0, 0, s * .8))
		D.BOMB:          # an egg timer about to go off
			Make.add(x, Make.ball(.42), Make.mat(Color("#e8432f"), .25), Vector3(0, .1, 0)); Make.add(x, Make.ring(.4, .46), Make.mat(Color("#fff4dc")), Vector3(0, .1, 0)); Make.add(x, Make.pill(.06, .4), Make.mat(Color("#3a2a24")), Vector3(0, .6, 0)); Make.add(x, Make.ball(.13), Make.mat(Color("#ffd84a"), .3, 2.0), Vector3(0, .8, 0))
		D.MINE:          # a mousetrap
			Make.add(x, Make.round_box(Vector3(1.1, .14, .7), .04), Make.mat(Color("#d9a05c"), .7), Vector3(0, .07, 0)); Make.add(x, Make.round_box(Vector3(.1, .08, .66), .03), Make.mat(Color("#8d95a5"), .2, 0, .5), Vector3(-.4, .2, 0)); Make.add(x, Make.round_box(Vector3(.34, .22, .3), .05), Make.mat(Color("#ffd84a"), .4), Vector3(.28, .22, 0)); Make.add(x, Make.ball(.09), Make.mat(Color("#ff3a2a"), .3, 2.5), Vector3(0, .22, 0))
		D.BURR:          # a pincushion
			Make.add(x, Make.ball(.4), Make.mat(Color("#8a6cc0"), .7), Vector3(0, .1, 0)); for q in 14: var d := Vector3(sin(q * 2.4) * sqrt(1 - pow(q / 7.0 - .93, 2)), q / 7.0 - .93, cos(q * 2.4) * sqrt(1 - pow(q / 7.0 - .93, 2))); Make.add(x, Make.ball(.08), Make.mat([Color("#ffd84a"), Color("#ee4b7a"), Color("#8dffa0")][q % 3], .3), Vector3(0, .1, 0) + d * .58); Make.add(x, Make.ball(.045), Make.mat(Color("#c9ced6")), Vector3(0, .1, 0) + d * .47)
		10: Make.add(x, Make.ball(.26), Make.mat(Color("#fff4dc"), .5), Vector3.ZERO, Vector3(.85, .85, 1.15))
		11: Make.add(x, Make.pill(.34, 1.9), wood, Vector3(0, .3, 0), Vector3.ONE, Vector3(PI / 2, PI / 2, 0)); Make.add(x, Make.pill(.13, 2.7), Make.mat(Color("#d9503a")), Vector3(0, .3, 0), Vector3.ONE, Vector3(PI / 2, PI / 2, 0))
		12: Make.add(x, Make.round_box(Vector3(.55, .16, 1.15), .08), Make.mat(Color("#7a5cc0"), .8)); Make.add(x, Make.ball(.32), Make.mat(Color("#b59af0"), .9), Vector3(0, .1, .25), Vector3(1, .8, 1.1)); Make.add(x, Make.ball(.13), Make.mat(Color("#fff4dc"), .9), Vector3(0, .33, .4))
	return x

static func swoosh(a0: float, a1: float, r: float) -> ArrayMesh:           # crescent in the plane of the swing
	var key := "sw%.1f|%.1f|%.1f" % [a0, a1, r]
	if Brawl._c.has(key): return Brawl._c[key]
	var V := PackedVector3Array(); var U := PackedVector2Array(); var N := PackedVector3Array(); var I := PackedInt32Array()
	for k in 17: var u := k / 16.0; var a := lerpf(a0, a1, u); for q in 2: var rr := lerpf(r * .45, r, q); V.append(Vector3(.1, .95 + sin(a) * rr, cos(a) * rr)); U.append(Vector2(u, q)); N.append(Vector3.RIGHT)
	for k in 16: I.append_array(PackedInt32Array([k * 2, k * 2 + 1, k * 2 + 3, k * 2, k * 2 + 3, k * 2 + 2]))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_INDEX] = I; var x := ArrayMesh.new(); x.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); Brawl._c[key] = x; return x

static func heat(d: float) -> Color:             # percent as a colour: white, yellow, orange, red, dark red
	var c := [Color("#fff8e8"), Color("#ffe14a"), Color("#ff9a2a"), Color("#ff4a2e"), Color("#c2183a")]; var x := clampf(d / 38.0, 0, 3.99); return c[int(x)].lerp(c[int(x) + 1], fmod(x, 1.0))

# ---------------------------------------------------------------- every frame
func show_all(dt: float) -> void:
	var S := m.S; if not S.has("p"): return
	for q in plats: var a: Vector3 = m.plat(q[0], m.time); q[1].position = Vector3(a.x, a.y, 0)
	var k := 1 - exp(-26 * dt); var lo := Vector2(99, 99); var hi := Vector2(-99, -99); var wide: float = m.wide()
	for i in m.ids:
		var a: Array = S.p[i]; var x: PackedInt32Array = a[2]; var fl := x[0]; var f: Fig = figs[i]; var ghost := fl & M.GHOST; var on := fl & M.ON; f.visible = on or ghost; pct[i].visible = on; cloud[i].visible = ghost; trail[i].emitting = on and fl & M.TUMBLE and fl & M.STUN; trail[i].position = f.position + Vector3.UP
		if not f.visible: seen[i] = -1; continue
		var p: Vector2 = a[0]; if ghost: p.y = minf(p.y, ctr.y + half - 2.6)
		if on: lo = lo.min(p); hi = hi.max(p)
		var to := Vector3(p.x, p.y, 0) + Vector3(a[1].x, a[1].y, 0) * (.0 if fl & M.FREEZE else .016); f.position = to if f.position.distance_to(to) > 4 or not on and not ghost else f.position.lerp(to, k)
		if fl & M.FREEZE and fl & M.STUN: f.position += Vector3(randf_range(-1, 1), randf_range(-.5, .5), 0) * .13
		var sz: float = 1.22 * m.kn("size") * (.72 if ghost else 1.0); f.scale = Vector3.ONE * sz; f.vel = Vector3(a[1].x, 0, 0) if fl & M.GROUND_ and x[4] < 0 else Vector3(a[1].x * .3, 0, 0); f.air = not fl & M.GROUND_ and not ghost
		if Game.me.flow.phase in ["play", "intro"]: f.mood = "sit" if ghost else "stun" if fl & M.STUN else ""
		if x[1] != int(pct[i].get_meta("d", -1)): dots_[i].material_override.albedo_color = heat(x[1]); pct[i].set_meta("d", x[1]); pct[i].scale = Vector3.ONE * 1.7
		pct[i].scale = pct[i].scale.lerp(Vector3.ONE, 1 - exp(-9 * dt)); pose(i, f, x, a[1], dt)
		if fl & M.INV and on and not fl & M.DODGE: f.visible = fmod(m.time, .16) < .11
	things_show(dt); props(dt)
	for i: int in badges:
		var x: PackedInt32Array = S.p[i][2]; var b: Array = badges[i]; var c := heat(x[1]); var txt := str(x[2]) if x[2] > 0 else "✕"; b[0].modulate.a = 1.0 if x[2] > 0 else .4
		if b[1].bg_color != c: if x[1] > b[0].get_meta("d", 0): b[0].scale = Vector2.ONE * 1.25
		b[0].set_meta("d", x[1]); b[1].bg_color = c; b[0].scale = b[0].scale.lerp(Vector2.ONE, 1 - exp(-8 * dt)); if b[2].text != txt: b[2].text = txt
		var w := L.p(D.W[x[3]].n) if x[3] else ""; if x[9]: w += ("  + " if w else "") + L.p({D.BOMB: ["Timer bomb", "Bombe"], D.MINE: ["Mousetrap", "Mausefalle"], D.BURR: ["Pincushion", "Nadelkissen"]}[x[9]])
		if b[3].text != w: b[3].text = w
	# camera: a frame around everybody alive with room to breathe, never past the edge of the arena
	if lo.x > 90: lo = Vector2(-4, 0); hi = Vector2(4, 4)
	lo = lo.min(Vector2(-6.2, -.6)); hi = hi.max(Vector2(6.2, 3.5))                 # the floor always stays in the picture
	lo = lo.max(Vector2(-wide + 1.5, -6)) - Vector2(2.7, 2.1); hi = hi.min(Vector2(wide - 1.5, 11.5)) + Vector2(2.7, 4.5); var asp := get_viewport().get_visible_rect().size.aspect(); var want := clampf(maxf((hi.y - lo.y) / 2, (hi.x - lo.x) / 2 / asp), 5.6, 12.0); var c := (lo + hi) / 2; c.x = clampf(c.x, -9, 9); c.y = clampf(c.y + want * .06, 1.2, 8)
	half = lerpf(half, want, 1 - exp(-(5.0 if want > half else 2.0) * dt)); ctr = ctr.lerp(c, 1 - exp(-4.0 * dt)); var o := Vector3(ctr.x, ctr.y, 0); m._home = Transform3D(Basis(), o + Vector3(0, half * .16, half / tan(deg_to_rad(17)))).looking_at(o)

func pose(i: int, f: Fig, x: PackedInt32Array, v: Vector2, dt: float) -> void:      # swings, spins and tumbles on top of what the figure does by itself
	var h: Node3D = held[i]; var fl := x[0]
	if wk[i] != x[3]: wk[i] = x[3]; for c in h.get_children(): c.queue_free()
	if x[3] and h.get_child_count() == 0 or x[3] and h.get_child(0).is_queued_for_deletion(): h.add_child(junk(x[3]))
	var yaw := x[8] * 1.15; var pitch := 0.0; var roll := 0.0; var mv := x[4]
	if mv >= 0:
		if seen[i] != x[5]: seen[i] = x[5]; lt[i] = x[6] / 1000.0; arc_done[i] = false
		lt[i] = lerpf(lt[i] + (0.0 if fl & (M.FREEZE | M.HOLD) else dt), x[6] / 1000.0, .25)
		var q: Dictionary = D.mv(x[3], mv); var tm: float = m.tm_of(i, x[3]); var t: float = lt[i] / tm; var w0: float = q.t[0]; var w1: float = w0 + q.t[1]; var a0: float = q.a[0]; var a1: float = q.a[1]; var far: float = D.W[x[3]].w[0]; var an := a0; var r := .62; var lean := 0.0; var act := clampf((t - w0) / q.t[1], 0, 1)
		if t < w0:
			var u1 := clampf(t / w0, 0, 1); an = lerpf(.6, a0, u1); r = lerpf(.5, .38 if q.a[2] else .7, u1); lean = -.3 * u1; if fl & M.HOLD: var c := x[7] / 100.0; an += .25 * c; lean -= .2 * c; f.position.x += sin(m.time * 90) * .05 * (c + .2); f.body.scale *= 1 + .1 * c * sin(m.time * 40)
		elif t < w1: var u2 := 1 - pow(1 - act, 2.5); an = lerpf(a0, a1, u2); r = lerpf(.4, 1.15, u2) if q.a[2] else .85; lean = .32
		else: var u3 := clampf((t - w1) / maxf(.01, q.t[2]), 0, 1); an = lerpf(a1, .5, u3 * u3); r = lerpf(1.0 if q.a[2] else .8, .55, u3); lean = .32 * (1 - u3)
		if x[10] < second.get(i, 0): arc_done[i] = false; lt[i] = x[6] / 1000.0
		second[i] = x[10]
		if t >= w0 and not arc_done.get(i, true):
			arc_done[i] = true
			if not q.a[2] or far > 1.1: var n := MeshInstance3D.new(); n.mesh = swoosh(a0, a1, clampf((q.b[0] + q.b[2]) * lerpf(1, far, .8), 1.5, 3.2)) if not q.a[2] else swoosh(-.18, .18, 1.6 * far); var sm := ShaderMaterial.new(); sm.shader = Brawl.shader("arc", ARC); var co := Game.me.color(i).lightened(.35); sm.set_shader_parameter("c", Color(co, .95 if mv >= D.REC else .8)); n.material_override = sm; f.add_child(n); var tw := n.create_tween(); tw.tween_method(func(z: float) -> void: sm.set_shader_parameter("k", z), 0.0, 1.0, .26 if mv >= D.REC else .18); tw.tween_callback(n.queue_free)
		if (mv in [D.NA, D.REC] or q.has("spin")) and t >= w0: yaw += x[8] * TAU * act * (2 if mv == D.REC else 1)
		if mv == D.GP: pitch = lerpf(-.4, 1.35, clampf(t / w0, 0, 1)) if t < w1 else 1.35 * (1 - clampf((t - w1) / q.t[2], 0, 1)); f.position.y += absf(pitch) * .35
		if mv == D.DA and t > w0 and t < w1: f.feet[1].position = Vector3(.1, -.25, .2)
		f.body.rotation.x += lean; f.hands[1].position = Vector3(.3, .95 + sin(an) * r, cos(an) * r); f.hands[1].rotation.x = -an; if x[3] in [D.PIN, D.PAN] or mv == D.DS: f.hands[0].position = f.hands[1].position + Vector3(-.3, -.05, -.1)
		h.position = f.hands[1].position; h.rotation = Vector3(-an, 0, 0)
	else:
		seen[i] = -1; if fl & M.DASHES: pitch = .45
		if not fl & M.GROUND_ and fl & M.FASTER: f.body.scale *= Vector3(.9, 1.12, .9)
		var glide: bool = x[3] == D.BROLLY and not fl & M.GROUND_ and v.y < 0 and v.y > -5; if x[3]: f.hands[1].position = f.hands[1].position.lerp(Vector3(.4, 1.6, .15) if glide else Vector3(.5, .9, .4), .7)
		h.position = f.hands[1].position; h.rotation = h.rotation.lerp(Vector3(-PI / 2 if glide else -1.0, 0, 0), 1 - exp(-20 * dt)); if x[3] == D.BROLLY and h.get_child_count() and h.get_child(0).has_node("cap"): var cp: Node3D = h.get_child(0).get_node("cap"); cp.scale = cp.scale.lerp(Vector3(3.1, 3.1, .8) if glide else Vector3.ONE, 1 - exp(-16 * dt))
	if fl & M.DODGE: roll = -x[8] * TAU * fmod(m.time * 3.2, 1.0) if absf(v.x) > 3 else 0.0; yaw = lerpf(yaw, 0, .5); f.scale *= Vector3(1.08, .86, 1.08)
	if fl & M.CLING: yaw = x[8] * 1.5; f.hands[0].position = Vector3(-.3, 1.5, .5); f.hands[1].position = Vector3(.3, 1.35, .5)
	turn[i] = turn[i] + dt * 17 * -signf(v.x if v.x else 1.0) if fl & M.TUMBLE and fl & M.STUN and not fl & M.FREEZE else lerp_angle(turn[i], 0, 1 - exp(-16 * dt))
	f.rotation = Vector3(lerp_angle(f.rotation.x, pitch, .5), lerp_angle(f.rotation.y, yaw, 1 - exp(-24 * dt)) if mv != D.NA and mv != D.REC else yaw, roll + turn[i])
	if f.rotation.z != 0: f.position += Vector3(sin(f.rotation.z), 1 - cos(f.rotation.z), 0) * .85 * f.scale.y * .9
	var flat := Basis(f.global_basis.get_rotation_quaternion()).inverse(); pct[i].basis = flat * Basis.from_scale(pct[i].scale); pct[i].position = flat * Vector3(0, f.top + .5, 0) + (Vector3.UP * .85 - flat * Vector3.UP * .85); if f.tag: f.tag.position = pct[i].position + flat * Vector3(0, .52, 0)          # texts stay upright above the head
var arc_done := {}

func things_show(dt: float) -> void:
	m.sync(things, m.S.i, func(s: Array) -> Node3D:
		var x := Node3D.new(); add_child(x); x.position = Vector3(s[2].x, s[2].y, 0); var b := junk(s[1]); x.add_child(b); var c := Node3D.new(); x.add_child(c)
		if s[1] < 10 or s[1] >= D.DROP: Make.add(c, Make.ball(1.0), Make.mat([Color("#ee4b7a"), Color("#35c8d8"), Color("#ffd84a"), Color("#8dffa0")][s[0] % 4], .8), Vector3(0, 2.2, 0), Vector3(1, .6, 1)); for q: float in [-.8, .8]: Make.add(c, Make.tube(.025, .025, 1.7, 5), Make.mat(Color("#fff4dc")), Vector3(q * .55, 1.3, 0), Vector3.ONE, Vector3(0, 0, -q * .55))
		var g := Make.add(x, Make.ring(.55, .7), Brawl.soft(Color(1, .92, .5, .85), 1.2), Vector3(0, .1, 0), Vector3(1.3, .4, 1.3)); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.visible = false; return x)
	var k := 1 - exp(-24 * dt)
	for s in m.S.i:
		var x: Node3D = things[s[0]]; var b: Node3D = x.get_child(0); var st: int = s[4] & 3; x.position = x.position.lerp(Vector3(s[2].x + s[3].x * .015, s[2].y, 0), k); x.get_child(1).visible = st == 0 and s[3].y < -1 and s[2].y > 1; x.get_child(2).visible = st == 1
		if s[1] == 11: b.rotation.x += dt * 14 * signf(s[3].x)
		elif st == 3: b.rotation = Vector3.ZERO; b.position = Vector3.ZERO
		elif s[1] == D.GUST: b.rotation = Vector3(0, PI / 2 * signf(s[3].x), 0); b.scale = Vector3.ONE * (1.0 + .3 * sin(m.time * 40))
		elif st == 2: b.rotation.x -= dt * 20 * signf(s[3].x if s[3].x else 1.0); b.rotation.y = PI / 2
		else: b.rotation = Vector3(-.5, m.time * 2.2 + s[0], 0); b.position = Vector3(0, .55 + sin(m.time * 4 + s[0]) * .1, 0)
		x.visible = not s[4] & 4 or fmod(m.time, .3) < .2

func props(dt: float) -> void:
	var g: float = m.S.g
	if coil: coil.emission_energy_multiplier = lerpf(coil.emission_energy_multiplier, 2.6 * (.6 + .4 * sin(m.time * 25)) if g < 1.4 else .15, 1 - exp(-10 * dt))
	if toast and toast.visible: toast.set_meta("v", toast.get_meta("v") - 42 * dt); toast.position.y += toast.get_meta("v") * dt; toast.rotation.z += dt * 5; if toast.position.y < -2: toast.visible = false
	for x in drums: x.rotation.z += dt * 3.2
	if disc: disc.rotation.y += 0; spin += g * dt; var w: float = 8.8 * m.K.w; for k in arrows.size(): var a: Node3D = arrows[k]; a.position = Vector3(fposmod(k * w * 2 / arrows.size() + spin, w * 2) - w, -.42, 2.25); a.rotation.z = lerpf(a.rotation.z, -PI / 2 * signf(g if g else 1.0), 1 - exp(-8 * dt)); a.scale = Vector3.ONE * clampf(absf(g) / 3.6, .15, 1)
	for k in bars.size(): var y: float = 1.5 + 5.5 * absf(sin(m.time * (1.7 + k % 4 * .45) + k * 1.3)) * (.5 + .5 * absf(sin(m.time * 3.6))); var b: Node3D = bars[k]; b.scale.y = lerpf(b.scale.y, y, 1 - exp(-10 * dt)); b.position.y = -5 + b.scale.y / 2
var spin := 0.0

func effect(f: String, a: Array) -> void:
	match f:
		"act": if figs.has(a[0]): figs[a[0]].act(a[1])
		"hit":
			var g: Fig = figs.get(a[0]); if not g: return
			var p := g.position + Vector3(0, .9, .6); var kb: float = a[2]; var c := UI.CREAM if kb < 13 else UI.GOLD if kb < 24 else Color("#ff5a2e"); g.act("hurt"); FX.burst(m, p, c, int(clampf(kb * .5, 4, 16)), 5 + kb * .25); Brawl.wave(self, p, clampf(kb * .085, .8, 3.2) * (.65 if m.ids.size() > 5 else 1.0), Color(c, .8), .17, Vector3(PI / 2, 0, 0)); m._shake = maxf(m._shake, clampf(kb * .022, .08, .8)); spikes(p, Vector3(a[3].x, a[3].y, 0), kb, c)
		"out":
			var c := Game.me.color(a[0]); var asp := get_viewport().get_visible_rect().size.aspect(); var p := Vector3(clampf(a[2].x, ctr.x - half * asp + .4, ctr.x + half * asp - .4), clampf(a[2].y, ctr.y - half + .4, ctr.y + half - 1.2), 0); beam(p, Vector3(-a[3].x, -a[3].y, 0), c); FX.boom(m, p, 3.0); FX.burst(m, p, c, 26, 14)
			var q := p - Vector3(a[3].x * 4.5, a[3].y * 3.2, -1); FX.word(m, q, "K.O.!" if a[1] else ["Oops!", "Hoppla!"], c.lightened(.2)); if a[1] and figs.has(a[1]): FX.word(m, figs[a[1]].position + Vector3.UP * 1.6, "+1", UI.GOLD)
		"puff": Brawl.puff(self, Vector3(a[0].x, a[0].y, 0), Color(1, 1, 1, .6), .4, 5)
		"dust", "quake": Brawl.puff(self, Vector3(a[0].x, a[0].y + .1, .4), Color(.93, .86, .74, .8), .55 if f == "dust" else 1.1, 7); if f == "quake": Brawl.wave(self, Vector3(a[0].x, a[0].y + .15, 0), 3.0, Color(1, .92, .7, .9), .3)
		"dodge": var g: Fig = figs.get(a[0]); if g: Brawl.puff(self, g.position + Vector3.UP * .7, Color(Game.me.color(a[0]).lightened(.4), .55), .45, 5)
		"dash": var g: Fig = figs.get(a[0]); if g: Brawl.puff(self, g.position + Vector3(-a[1] * .4, .15, .3), Color(.95, .9, .8, .7), .5, 5)
		"spark": Brawl.wave(self, Vector3(a[0].x, a[0].y, .6), 1.4, Color(1, 1, .8, .9), .2, Vector3(PI / 2, 0, 0))
		"snap": FX.burst(m, Vector3(a[0].x, a[0].y, .4), [Color("#d9a05c"), Color("#d9a05c"), Color("#ee4b7a"), Color("#e8432f"), Color("#3f4552"), Color("#ffd84a")][a[1]] if a[1] < 6 else Color("#fff4dc"), 10, 7)
		"pick": var g: Fig = figs.get(a[0]); if g: Brawl.wave(self, g.position + Vector3.UP, 1.5, Color(1, .92, .5, .9), .25, Vector3(PI / 2, 0, 0))
		"toast": if toast: toast.visible = true; toast.position = Vector3(0, .6, 0); toast.rotation.z = 0; toast.set_meta("v", 25.0); FX.burst(m, Vector3(0, .5, 0), Color("#c98a45"), 14, 10)

func spikes(p: Vector3, d: Vector3, kb: float, c: Color) -> void:            # comic star, longest in the direction of the flight
	if DisplayServer.get_name() == "headless": return
	for k in 6:
		var a := d.angle_to(Vector3.RIGHT) * signf(d.y if d.y else 1.0) + k * TAU / 6; var s := clampf(kb * .055, .5, 2.4) * (1.7 if k == 0 else 1.0 if k % 2 == 0 else .7); var mt := Brawl.soft(Color(c.lightened(.35), 1)); var n := Make.add(self, Make.tube(0, .16, 1.0, 5), mt, p, Vector3(.4, .1, .4), Vector3(0, 0, a - PI / 2)); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var w := n.create_tween().set_parallel(); w.tween_property(n, "scale", Vector3(1, s, 1), .09).set_ease(Tween.EASE_OUT); w.tween_property(n, "position", p + Vector3(cos(a), sin(a), 0) * s * .9, .16).set_ease(Tween.EASE_OUT); w.tween_property(mt, "albedo_color:a", 0.0, .12).set_delay(.09); w.chain().tween_callback(n.queue_free)

func beam(p: Vector3, d: Vector3, c: Color) -> void:                          # light shoots in from where somebody left the picture
	if DisplayServer.get_name() == "headless": return
	var b := atan2(d.y, d.x)
	for k in 7:
		var a := b + (k - 3) * .13; var mt := Brawl.soft(Color(c.lightened(.5 if k % 2 else .15), .8), 1.15); var l := 9.0 - absf(k - 3) * 1.5; var n := Make.add(self, Make.tube(.02, .75, 1.0, 8), mt, p, Vector3(1, .1, 1), Vector3(0, 0, a - PI / 2)); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var w := n.create_tween().set_parallel(); w.tween_property(n, "scale", Vector3(1, l, 1), .16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO); w.tween_property(n, "position", p + Vector3(cos(a), sin(a), 0) * l / 2, .16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO); w.tween_property(n, "scale:x", .05, .45).set_delay(.2); w.tween_property(mt, "albedo_color:a", 0.0, .4).set_delay(.25); w.chain().tween_callback(n.queue_free)
