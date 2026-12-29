extends Node3D
# Picture of the artillery game. Reads only K and S of the module (and the fx).
const Soil := preload("res://modules/mudfight/soil.gd")
const Junk := preload("res://kits/junk.gd")
const M := preload("res://modules/mudfight/main.gd")
const GROUND := "shader_type spatial; render_mode cull_disabled; uniform int kind; uniform float dark = 1.0; varying vec3 w; varying vec3 vn;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.7, 78.2))) * 43758.5); }
float no(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { w = VERTEX; vn = (MODELVIEW_NORMAL_MATRIX * NORMAL); }
void fragment() { float d = UV.x; vec2 p = w.xy; float front = step(.5, abs(normalize((INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz).z)); vec3 c; float gl = .75; float x = p.x + w.z * .6;
 float por = no(vec2(x, p.y + w.z) * 5.0) * .6 + no(vec2(x, p.y - w.z) * 13.0) * .4;
 if (kind == 0) { float drip = .42 + .38 * no(vec2(x * 1.35, 3.0)) + .3 * smoothstep(.55, .9, no(vec2(x * 2.6, 9.0))); float q = mod(d - .7, 3.3);
  if (d < drip) { c = mix(vec3(.96, .55, .66), vec3(1.0, .72, .78), no(vec2(x, p.y) * 1.3)); gl = .3; if (h(floor(vec2(x, p.y + w.z * .5) * 5.0)) > .93 && front < .5) c = mix(vec3(.2, .65, .75), vec3(1.0, .85, .3), h(floor(vec2(x, p.y) * 5.0) + 7.0)); }
  else if (q < 1.45) c = mix(vec3(.93, .72, .42), vec3(.80, .54, .26), smoothstep(.45, .75, por)); else if (q < 1.72) { c = vec3(.78, .10, .20); gl = .25; }
  else if (q < 2.95) c = mix(vec3(.47, .26, .16), vec3(.33, .17, .10), smoothstep(.45, .75, por)); else { c = vec3(1.0, .93, .80); gl = .4; } }
 else if (kind == 1) { float q = mod(d, 3.6); float b = floor(d / 3.6); vec3 t = mod(b, 2.0) < .5 ? vec3(.36, .60, .78) : vec3(.90, .52, .38);
  if (q < 2.7) { float s = smoothstep(.42, .46, abs(fract(x / 1.1) - .5)); c = mix(vec3(.96, .92, .84), t, s); vec2 g = vec2(fract(x / 2.2) - .5, (q - 1.35) / 2.7); float r = length(g * vec2(2.2, 2.7)); if (front > .5) { c *= .86 + .14 * smoothstep(0.0, .8, r); if (r < .17) c = t * .8; }
   float e = min(q, 2.7 - q); if (e < .22) c = t * .85; }
  else { vec2 g = vec2(fract(x / 1.0) - .5, (q - 2.7) / .9 - .5); float z = abs(g.y * .8 - (abs(fract(x) - .5) * 2.0 - .5) * .8); c = mix(vec3(.72, .75, .8), vec3(.27, .2, .2), smoothstep(.09, .14, z)); } }
 else { float q = mod(d, 2.4); float b = floor(d / 2.4); vec3 k = mix(vec3(.80, .60, .38), vec3(.68, .47, .28), h(vec2(b, floor(x / 6.0)))); c = k * (.95 + .08 * no(vec2(x * .8, p.y * 9.0)));
  if (q < .5) { float z = abs((q - .25) - .17 * sin(x * 9.0)); c = front > .5 ? mix(k * .55, k * 1.12, smoothstep(.05, .1, z)) : k; if (q < .07 || q > .43) c = k * 1.05; }
  else if (front > .5 && mod(b, 3.0) == 0.0 && abs(q - 1.5) < .28) c = mix(c, vec3(.88, .76, .5), .75); else if (front > .5 && mod(b, 3.0) == 1.0) { vec2 g = vec2(mod(x, 7.0) - 3.5, q - 1.45); if (abs(g.x) < .13 && g.y < .3 && g.y > -.55 || abs(g.x) < .45 - (.3 - (-g.y)) * .0 && abs(g.y + .45) < .0) c = vec3(.45, .2, .14); if (g.y < -.05 && g.y > -.55 && abs(g.x) < (g.y + .55) * .9) c = vec3(.45, .2, .14); } }
 if (UV.y > .5) { c = mix(vec3(1.0, .97, .90), vec3(.93, .86, .78), por); gl = .35; }
 float e = UV2.x; if (front > .5) c = mix(c * 1.12 + .03, c, smoothstep(-.2, -.06, e)); else c *= .93; c *= mix(1.0, .72, smoothstep(2.0, 9.0, d) * front);
 ALBEDO = pow(c, vec3(1.6)) * dark; ROUGHNESS = gl; SPECULAR = .4; NORMAL = normalize(vn); RIM = .15; }"
const COCOA := "shader_type spatial; render_mode cull_disabled; varying vec3 w; varying float k; void vertex() { k = UV.y; if (k < .5) VERTEX.y += sin(VERTEX.x * .8 + TIME * 1.7) * .13 + sin(VERTEX.x * 2.1 - TIME * 2.3 + VERTEX.z) * .06; w = VERTEX; }
void fragment() { vec3 c = mix(vec3(.40, .19, .09), vec3(.20, .085, .045), clamp(-w.y / 6.0, 0.0, 1.0)); if (abs(NORMAL.y) < .5 || k > 0.0) c = mix(vec3(.62, .36, .2), c, smoothstep(.0, .3, -w.y + .06 * sin(w.x * 3.0 + TIME))); else c += .05 * sin(w.x * 1.7 + w.z * 2.0 + TIME); ALBEDO = c; ROUGHNESS = .22; SPECULAR = .5; }"
const WALL := "shader_type spatial; render_mode unshaded, shadows_disabled; uniform int kind; uniform vec3 a : source_color; uniform vec3 b : source_color; uniform vec3 c : source_color; uniform float dark = 1.0; varying vec2 w;
void vertex() { w = VERTEX.xy; }
void fragment() { vec3 k = a; vec2 p = w;
 if (kind == 0) { vec2 q = p / 4.2; q.x += .5 * mod(floor(q.y), 2.0); vec2 f = fract(q) - .5; float r = length(f); k = mix(b, a, smoothstep(.40, .41, r)); k = mix(c, k, smoothstep(.27, .28, r)); k = mix(a, k, smoothstep(.13, .14, r)); }
 else if (kind == 1) { float s = fract(p.x / 5.0); k = s < .5 ? a : b; if (abs(s - .5) < .02 || s < .02 || s > .98) k = c; vec2 f = vec2(fract(p.x / 2.5) - .5, fract(p.y / 2.5 + .5 * step(.5, fract(p.x / 5.0))) - .5); float t = atan(f.x, f.y); if (length(f) < .12 + .05 * cos(t * 5.0)) k = mix(k, c, .7); }
 else { vec2 f = p / vec2(9.0, 1.6); f.x += .5 * mod(floor(f.y), 2.0) + floor(f.y) * .37; vec2 g = fract(f); k = mix(a, b, .5 + .5 * sin(floor(f.y) * 7.0 + floor(f.x) * 4.0)); if (g.y < .04 || g.x < .007) k = c; k *= .97 + .03 * sin(p.x * 3.0 + sin(p.y * 7.0) * 2.0); }
 ALBEDO = k * mix(.6, 1.0, smoothstep(-14.0, 10.0, p.y)) * (1.0 - .4 * smoothstep(16.0, 44.0, abs(p.x))) * dark; }"
var m: Module
var soil := Soil.new()
var parts: Array = []
var gm: ShaderMaterial
var sea: Node3D
var marsh: Array = []
var gun := {}; var tip := {}; var tip_k := {}; var bar := {}; var word := {}; var word_t := {}; var ball := {}; var seen := {}; var brolly := {}; var kite := {}; var wedge := {}
var dots: MultiMesh
var dryer: Node3D; var dfan: Node3D; var streaks: Array = []; var gift: Node3D; var chute: Node3D
var big: Label3D
var W := 20.0
var dark := false
var last_ph := ""

func start() -> void:
	W = m.K.W; dark = m.knob.has("dark"); var k: int = m.K.m
	Make.world(self, [Color("#e79aa8"), Color("#7fa7c9"), Color("#b98a58")][k], [Color("#f8e2c4"), Color("#f3e6cf"), Color("#ecd3a4")][k], dark, Color("#fff1d6"), Vector3(-46, -24, 0), -32.0)
	var hw := W + 1.7; var dist := hw / (tan(deg_to_rad(15)) * 1.7778); var cy := hw / 1.7778 - 7.3
	m.camera(Vector3(0, cy + dist * .13, dist + 1.7), Vector3(0, cy, 0), 30)
	soil.start(W, m.K.sd, k); gm = ShaderMaterial.new(); gm.shader = Brawl.shader("mudfight_ground", GROUND); gm.set_shader_parameter("kind", k); gm.set_shader_parameter("dark", 1.6 if dark else 1.0)
	for c in soil.chunks(): parts.append(Make.add(self, null, gm))
	soil.follow(m.S.o); rebuild(99); set_(k); dish(); hairdryer()
	for i in m.ids: dress(i)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = Make.ball(.13); mm.instance_count = 8 * 9; mm.visible_instance_count = 0; dots = mm
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; var dm := StandardMaterial3D.new(); dm.vertex_color_use_as_albedo = true; dm.vertex_color_is_srgb = true; dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; n.material_override = dm; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.custom_aabb = AABB(Vector3(-40, -20, -5), Vector3(80, 60, 10)); add_child(n)
	big = Make.label(self, "", Vector3(0, cy + hw / 1.7778 * .5, 2), 240, UI.CREAM); big.pixel_size = .014

func rebuild(limit := 2) -> void:
	for c: int in soil.dirty.keys():
		if limit <= 0: return
		parts[c].mesh = soil.mesh(c); soil.dirty.erase(c); limit -= 1

# ---------------------------------------------------------------- set pieces
func set_(k: int) -> void:
	var wall := QuadMesh.new(); wall.size = Vector2(150, 80); var wm := ShaderMaterial.new(); wm.shader = Brawl.shader("mudfight_wall", WALL); wm.set_shader_parameter("kind", k); wm.set_shader_parameter("dark", .3 if dark else 1.0)
	var pal: Array = [["#f3dcae", "#efc894", "#ecb98a"], ["#a9c3cf", "#bcd1d6", "#d9e2d8"], ["#b58a5c", "#a87b4e", "#8a6340"]][k]
	for q in 3: wm.set_shader_parameter("abc"[q], Color(pal[q]))
	Make.add(self, wall, wm, Vector3(0, 6, -13)); var j := Junk.new(); var r := RandomNumberGenerator.new(); r.seed = m.K.sd
	j.box(Vector3(90, 1.0, 9), Color("#8a5a38"), Vector3(0, -10.6, -7), Vector3.ZERO, .1); j.box(Vector3(90, 1.4, .5), Color("#6e4329"), Vector3(0, -10.9, -2.4), Vector3.ZERO, .1)
	var kinds: Array = [["mug", "plate", "berry", "pot", "lemon", "jar"], ["books", "sock", "bulb", "spool", "ball", "button"], ["tape", "can", "books", "ball", "bulb", "brick"]][k]
	j.box(Vector3(W * .95, .5, 3), Color("#7a4a2e"), Vector3(-W * .72, 8.2, -11.3), Vector3.ZERO, .1); j.box(Vector3(W * .95, .5, 3), Color("#7a4a2e"), Vector3(W * .78, 10.0, -11.3), Vector3.ZERO, .1)
	for q in 5: j.thing(kinds[q % 6], Vector3(-W * 1.1 + q * W * .19, 8.45, -11), r.randf() * 6, 1.0, q); j.thing(kinds[(q + 3) % 6], Vector3(W * .4 + q * W * .19, 10.25, -11), r.randf() * 6, 1.0, q + 2)
	if k == 0:                              # birthday: bunting and candles on the islands
		for q in 26: var x := -W * 1.5 + q * W * 3 / 25.0; var y := 13.4 - 2.6 * absf(sin(x / W * PI * .75 + .4)); j.box(Vector3(1.5, 1.5, .08), Junk.COL[q % 7], Vector3(x, y, -10), Vector3(0, 0, PI / 4), .03)
	elif k == 1:                            # bedroom: moon lamp, pillows
		j.ball(2.5, Color("#f7dd8a"), Vector3(0, 11, -12), Vector3(1, 1, .3)); for e: float in [-.8, .8]: j.part(Make.ring(.3, .45), Color("#7a5a3a"), Vector3(e, 11.4, -11.3), Vector3(1, 1, .8), Vector3(PI / 2, 0, 0))
		j.ball(.45, Color("#ef9a8a"), Vector3(-1.3, 10.5, -11.45), Vector3(1, .7, .3)); j.ball(.45, Color("#ef9a8a"), Vector3(1.3, 10.5, -11.45), Vector3(1, .7, .3)); j.box(Vector3(.9, .16, .1), Color("#7a5a3a"), Vector3(0, 10.2, -11.2), Vector3.ZERO, .07)
		for q in 9: j.ball(.22, Color("#f7e3a0"), Vector3(-W + q * W * .25, 11 + sin(q * 4.0) * 1.8, -12), Vector3(1, 1, .3))
	else: for q in 7: var s := r.randf_range(3, 5.2); j.box(Vector3(s, s * .8, 3), Color("#c4935c").darkened(r.randf() * .2), Vector3(-W * 1.3 + q * W * .43, -10 + s * .4, -8.5), Vector3(0, r.randf_range(-.2, .2), 0), .06); j.box(Vector3(s * .2, s * .81, 3.02), Color("#dcc08a"), Vector3(-W * 1.3 + q * W * .43, -10 + s * .4, -8.45), Vector3.ZERO, .02)
	for s: Array in soil.isl:                # strings that hold the islands
		for e: float in [-.8, .8]: j.part(Make.tube(.05, .05, 22, 6), Color("#e9dcc0"), Vector3(s[0] + s[2] * e, s[1] + 10.6, -1.2)); j.ball(.17, Color("#d9503a"), Vector3(s[0] + s[2] * e, s[1] - .1, -1.2))
	j.bake(self)

func dish() -> void:                       # a glass baking dish full of cocoa, cut open at the front
	sea = Node3D.new(); add_child(sea); var w := W + 4.6; var z0 := -4.6; var z1 := 3.4; var V := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var c := 90
	for x in c:
		var a := -w + x * w * 2 / c; var b := a + w * 2 / c
		for q: Array in [[a, 0.0, z0], [b, 0.0, z0], [b, 0.0, z1], [a, 0.0, z0], [b, 0.0, z1], [a, 0.0, z1]]: V.append(Vector3(q[0], q[1], q[2])); N.append(Vector3.UP); U.append(Vector2(0, 0))
		for q: Array in [[a, 0.0, z1], [b, 0.0, z1], [b, -24.0, z1], [a, 0.0, z1], [b, -24.0, z1], [a, -24.0, z1]]: V.append(Vector3(q[0], q[1], q[2])); N.append(Vector3.BACK); U.append(Vector2(0, .2 if q[1] == 0 else 1.0))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_TEX_UV] = U; var ms := ArrayMesh.new(); ms.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sm := ShaderMaterial.new(); sm.shader = Brawl.shader("mudfight_cocoa", COCOA); var sn := Make.add(sea, ms, sm); sn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for q in 7: marsh.append(Make.box(sea, Vector3(.9, .75, .9), [Color("#fbeee6"), Color("#f7c3cc")][q % 2], Vector3(-W + q * W * .33 + .8, 0, [2.4, -3.2][q % 2]), .28, .8))
	for s: float in [-1.0, 1.0]: Make.box(self, Vector3(.7, 22, 9), Color("#e9e2d2"), Vector3(s * (w + .3), -11.6, -.4), .3, .2); Make.box(self, Vector3(1.5, .7, 9.6), Color("#2f6fb0"), Vector3(s * (w + .3), -.6, -.4), .3, .2)

func hairdryer() -> void:
	dryer = Node3D.new(); add_child(dryer); var j := Junk.new(); var c := Color("#ef8a3a"); j.ball(1.25, c, Vector3.ZERO); j.tube(.8, 1.05, 2.2, c, Vector3(1.6, 0, 0), Vector3(0, 0, -PI / 2)); j.tube(.95, .8, .5, Color("#3a2a24"), Vector3(2.8, 0, 0), Vector3(0, 0, -PI / 2)); j.box(Vector3(.8, 2.6, .8), c.darkened(.12), Vector3(-.1, -2.0, 0), Vector3(0, 0, -.15), .3); j.box(Vector3(.3, .6, .2), Color("#f8ebcf"), Vector3(.3, -1.6, .4), Vector3.ZERO, .08)
	j.part(Make.ring(.62, .85), Color("#f8ebcf"), Vector3(0, 0, 1.05), Vector3.ONE, Vector3(PI / 2, 0, 0)); j.part(Make.pill(.09, 14), Color("#3a2a24"), Vector3(-.5, -10, -.3)); var b := j.bake(self); b.reparent(dryer, false)
	dfan = Node3D.new(); dfan.position = Vector3(0, 0, 1.15); dryer.add_child(dfan); for q in 4: Make.box(dfan, Vector3(1.1, .22, .06), Color("#6e4329"), Vector3.ZERO, .03).rotation.z = q * PI / 4
	for q in 16: var s := Make.box(self, Vector3(1.6, .06, .06), Color("#ffffff"), Vector3(0, -50, -2.5), .03); s.material_override = Make.mat(Color(1, 1, 1, .45), .9); s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; s.set_meta("p", Vector2(randf() * 2 - 1, randf())); streaks.append(s)
	key()
func key() -> void: if dryer: var s := signf(m.K.w) if m.K.w else 1.0; dryer.set_meta("s", s)

static func ammo(k: int, to: Node, s := 1.0) -> Node3D:                  # all weapons as things you can recognize, radius about .5
	var o := Node3D.new(); to.add_child(o); var j := Junk.new(); var cr := Color("#fff3e0")
	match k:
		M.PIE: j.tube(.55, .42, .3, Color("#c98d53"), Vector3.ZERO); j.ball(.46, cr, Vector3(0, .15, 0), Vector3(1, .7, 1)); j.ball(.15, Color("#d9203a"), Vector3(0, .5, 0))
		M.CORN:
			j.tube(.42, .3, .75, Color("#d9503a"), Vector3(0, -.1, 0)); for q in 4: j.box(Vector3(.12, .72, .05), cr, Vector3(sin(q * PI / 2) * .36, -.1, cos(q * PI / 2) * .36), Vector3(0, q * PI / 2, 0), .02)
			for q in 6: j.ball(.18, Color("#ffe9a8"), Vector3(cos(q * 1.05) * .24, .32, sin(q * 1.05) * .24))
		M.MEAT:
			j.ball(.5, Color("#8a4a2a")); for q in 9: j.ball(.13, Color("#a5623a"), Vector3(sin(q * 2.4) * cos(q * .7 - 1.2), sin(q * .7 - 1.2), cos(q * 2.4) * cos(q * .7 - 1.2)) * .44)
		M.CORK:
			j.tube(.16, .16, .9, Color("#c98d53"), Vector3(-.42, 0, 0)); for q in 9: j.ball(.13, Color("#c3c8d2"), Vector3(-.25 + q * .11, sin(q * 1.2) * .15, cos(q * 1.2) * .15))
			j.tube(.05, .05, .5, Color("#c3c8d2"), Vector3(.1, 0, 0), Vector3(0, 0, PI / 2))
		M.JELLY: j.tube(.3, .52, .55, Color("#57c05a"), Vector3(0, -.05, 0)); j.ball(.3, Color("#7ddb78"), Vector3(0, .24, 0), Vector3(1, .5, 1)); j.ball(.11, Color("#d9203a"), Vector3(0, .45, 0)); for q in 8: j.ball(.13, Color("#4aae50"), Vector3(cos(q * .785) * .47, -.26, sin(q * .785) * .47))
		M.PUFF: j.tube(.25, .25, .8, Color("#5fb0d8"), Vector3(0, -.1, 0)); j.tube(.05, .2, .3, cr, Vector3(0, .45, 0)); j.ball(.15, cr, Vector3(0, .66, 0)); j.tube(.27, .27, .2, cr, Vector3(0, -.05, 0))
		M.ANVIL: j.box(Vector3(1.05, .32, .5), Color("#59606b"), Vector3(0, .25, 0), Vector3.ZERO, .08); j.box(Vector3(.4, .35, .36), Color("#4a505a"), Vector3(0, -.05, 0), Vector3.ZERO, .05); j.box(Vector3(.8, .22, .5), Color("#59606b"), Vector3(0, -.32, 0), Vector3.ZERO, .06); j.tube(.02, .16, .4, Color("#59606b"), Vector3(.66, .28, 0), Vector3(0, 0, -PI / 2))
		M.WEDDING:
			for q in 3: j.tube(.6 - q * .17, .6 - q * .17, .34, cr, Vector3(0, -.35 + q * .34, 0)); j.tube(.62 - q * .17, .62 - q * .17, .08, Color("#f29ab0"), Vector3(0, -.48 + q * .34, 0))
			j.ball(.12, Color("#d9203a"), Vector3(-.08, .72, 0)); j.ball(.12, Color("#3a2a24"), Vector3(.1, .72, 0))
		M.PEA: j.ball(.45, Color("#7bc043"))
		_: j.ball(.3, Color("#ffe9a8")); j.ball(.22, Color("#fff3d0"), Vector3(.2, .12, .05)); j.ball(.22, Color("#ffdf8a"), Vector3(-.12, .2, .1))
	if DisplayServer.get_name() != "headless": var b := j.bake(o); b.scale = Vector3.ONE * s
	return o

func dress(i: int) -> void:
	var c := Game.me.color(i); var g := Node3D.new(); add_child(g); gun[i] = g; var j := Junk.new()               # a kitchen roll on the shoulder
	j.tube(.27, .27, 1.5, c, Vector3(.75, 0, 0), Vector3(0, 0, -PI / 2)); j.tube(.34, .34, .2, c.darkened(.3), Vector3(1.45, 0, 0), Vector3(0, 0, -PI / 2)); j.tube(.32, .32, .2, c.lightened(.4), Vector3(.1, 0, 0), Vector3(0, 0, -PI / 2)); j.tube(.24, .24, .05, UI.DARK, Vector3(1.56, 0, 0), Vector3(0, 0, -PI / 2)); j.bake(self).reparent(g, false)
	tip[i] = Node3D.new(); add_child(tip[i]); tip_k[i] = -1
	var b := Node3D.new(); add_child(b); bar[i] = b; Make.box(b, Vector3(1.9, .34, .06), UI.DARK, Vector3.ZERO, .1).cast_shadow = 0; var q := Make.box(b, Vector3(1.74, .2, .1), c.lightened(.15), Vector3(0, 0, .03), .06); q.cast_shadow = 0; b.set_meta("q", q); var u := Make.box(b, Vector3(1.74, .12, .1), Color("#f8ebcf"), Vector3(0, -.24, .03), .04); u.cast_shadow = 0; b.set_meta("u", u)
	word[i] = Make.label(self, "", Vector3.ZERO, 60, UI.CREAM); word_t[i] = 0.0
	var a := Node3D.new(); add_child(a); brolly[i] = a; Make.add(a, Make.tube(.05, .05, 1.8), Make.mat(Color("#6e4329")), Vector3(0, .2, 0)); Make.add(a, Make.ball(1.2), Make.mat(c.lightened(.1)), Vector3(0, .85, 0), Vector3(1, .45, 1)); a.visible = false
	var f := Node3D.new(); add_child(f); kite[i] = f; Make.add(f, Make.ball(.9), Make.mat(c.lightened(.2), .2), Vector3(0, 2.9, 0), Vector3(1, 1.15, 1)); Make.add(f, Make.tube(.03, .03, 1.4), Make.mat(UI.CREAM), Vector3(0, 1.6, 0)); f.visible = false
	var wd := Make.add(self, Make.tube(0, .3, .5, 3), Make.mat(c.lightened(.2), .4, .6), Vector3.ZERO, Vector3(1, 1, .4), Vector3(PI, 0, 0)); wd.visible = false; wedge[i] = wd       # shows where the pea will fall

# ---------------------------------------------------------------- every frame
func show_(dt: float) -> void:
	var S: Dictionary = m.S; if not S.has("p"): return
	soil.follow(S.o); rebuild(2); var k := 1 - exp(-16 * dt); var aim: bool = S.h == "aim"; var now := Time.get_ticks_msec() / 1000.0; var sz: float = m.size()
	sea.position.y = S.m
	for q in marsh.size(): marsh[q].position.y = sin(now * 1.5 + q * 2.0) * .16 + .1; marsh[q].rotation = Vector3(sin(now + q) * .2, now * .2 + q, cos(now * .8 + q) * .25)
	var nd := 0; var fresh: bool = S.h != last_ph; last_ph = S.h
	for i: int in S.p:
		var a: Array = S.p[i]; var f: Fig = m.figs[i]; var fl: int = a[4]; var p := Vector3(a[0].x, a[0].y, 0); var ghost := bool(fl & M.GHOST);
		if ghost: p.z = 1.0
		if f.position.distance_to(p) > 4: f.position = p
		var old := f.position; f.position = f.position.lerp(p, k); f.vel = Vector3((f.position.x - old.x) / maxf(dt, .001), 0, 0).limit_length(8); f.air = bool(fl & M.AIR) or ghost
		var sg := unpack_aim(a[1]); var face := sg.x; var ang := sg.y
		f.rotation.y = lerp_angle(f.rotation.y, face * .95, k); f.rotation.z = lerp_angle(f.rotation.z, now * 9 if fl & M.STUN and fl & M.AIR else 0.0, k)
		if Game.me.flow.phase == "play": f.mood = "stun" if fl & M.STUN else "scared" if fl & M.FLOAT else "" if ghost else "aim" if aim else ""
		var arm := Vector3(f.position.x, f.position.y + .8 * sz, .22 * sz); var g: Node3D = gun[i]; g.visible = not ghost and not fl & M.STUN and not fl & M.FLOAT; g.position = arm; g.scale = Vector3(.8, .72, .72) * sz; g.rotation = Vector3(0, 0, ang if face > 0 else PI - ang)
		var d := Vector2(cos(ang) * face, sin(ang)); var w: int = m.K.h[i][a[5]] if not ghost else M.PEA; var t: Node3D = tip[i]
		if tip_k[i] != w:
			for x in t.get_children(): x.queue_free()
			ammo(w, t); tip_k[i] = w; if not ghost: word[i].text = L.p(M.ARMS[w].n); word_t[i] = 1.5
		if fresh and aim and not ghost: word_t[i] = maxf(word_t[i], 1.2)
		t.visible = aim and (g.visible or ghost); t.position = arm + Vector3(d.x, d.y, .1) * 1.38 * sz if not ghost else f.position + Vector3(0, -.45, .2); t.scale = Vector3.ONE * (.95 if ghost else 1.1 + .12 * sin(now * 5 + i)); t.rotation = Vector3(0, 0, ang if face > 0 else PI - ang) if w == M.CORK else Vector3(0, now * 1.5, 0)
		var b: Node3D = bar[i]; b.visible = not ghost and Game.me.flow.phase == "play"; b.position = f.position + Vector3(0, 2.05 * sz + .55, .6); var h: float = a[3] / 100.0; var bq: Node3D = b.get_meta("q"); bq.scale.x = move_toward(bq.scale.x, maxf(.02, h), dt * 1.5); bq.position.x = (bq.scale.x - 1) * .87; var bu: Node3D = b.get_meta("u"); bu.visible = aim; bu.scale.x = maxf(.02, a[6] / 10.0 / M.STEPS); bu.position.x = (bu.scale.x - 1) * .87
		if f.tag: f.tag.position.y = (2.05 * sz + 1.05) / sz
		word_t[i] -= dt; word[i].visible = aim and word_t[i] > 0 and not ghost; word[i].position = f.position + Vector3(0, 3.6 * sz + .55 * (m.ids.find(i) % 3), 1); word[i].scale = Vector3.ONE * clampf(word_t[i] * 5, 0, 1)
		brolly[i].visible = bool(fl & M.FLOAT); brolly[i].position = f.position + Vector3(.35, 2.1 * sz, .3); kite[i].visible = ghost; kite[i].position = f.position; wedge[i].visible = ghost and aim
		if ghost and aim: wedge[i].position = Vector3(f.position.x, maxf(S.m, soil.top(f.position.x, 9.6)) + 1.0 + .2 * sin(now * 6), 1.4)
		if aim and g.visible:                      # first half second of the curve; its length is the power
			var q: Vector2 = Vector2(a[0].x, a[0].y + .8 * sz) + d * 1.25 * sz; var v: Vector2 = d * M.speed_(w, a[2] / 100.0); var gr := Vector2(m.K.w * .55, -M.SHOT_G * M.ARMS[w].g * lerpf(1, m.kn("grav"), .7)); var c := Game.me.color(i).lightened(.35)
			for x in 9:
				for y in 4: v += gr * .017; q += v * .017
				dots.set_instance_transform(nd, Transform3D(Basis().scaled(Vector3.ONE * (1.5 - x * .11) * (1.25 if fl & M.CHARGE else 1.0)), Vector3(q.x, q.y, 1.8))); dots.set_instance_color(nd, c if x % 2 or not fl & M.CHARGE else Color.WHITE); nd += 1
	dots.visible_instance_count = nd
	balls(S.s, dt); wind_(dt, now); big.visible = aim and S.t < 3.0 and S.t > 0; var s3 := ceili(S.t)
	if big.visible: if big.text != str(s3): big.text = str(s3); big.scale = Vector3.ONE * 1.6
	big.scale = big.scale.lerp(Vector3.ONE, k * .6)
	if S.g and not gift: gift = Node3D.new(); add_child(gift); Make.box(gift, Vector3(1.3, 1.1, 1.3), Color("#e84a6a"), Vector3(0, .55, 0), .12); Make.box(gift, Vector3(1.36, 1.14, .3), UI.GOLD, Vector3(0, .56, 0), .05); Make.box(gift, Vector3(.3, 1.14, 1.36), UI.GOLD, Vector3(0, .56, 0), .05); Make.add(gift, Make.ring(.1, .3), Make.mat(UI.GOLD), Vector3(-.25, 1.3, 0), Vector3.ONE, Vector3(PI / 2, 0, .4)); Make.add(gift, Make.ring(.1, .3), Make.mat(UI.GOLD), Vector3(.25, 1.3, 0), Vector3.ONE, Vector3(PI / 2, 0, -.4)); chute = Make.add(gift, Make.ball(1.3), Make.mat(Color("#f8ebcf")), Vector3(0, 3.1, 0), Vector3(1, .55, 1)); gift.position = Vector3(S.g[0], S.g[1], .2)
	elif not S.g and gift: gift.queue_free(); gift = null
	if gift: var y0 := gift.position.y; gift.position = gift.position.lerp(Vector3(S.g[0], S.g[1], .2), k); var fall := y0 - gift.position.y > .01; chute.scale = chute.scale.lerp(Vector3(1, .55, 1) if fall else Vector3.ONE * .01, k); gift.rotation.z = sin(now * 3) * .12 if fall else 0.0

static func unpack_aim(a: int) -> Vector2: return Vector2(-1.0 if a & 1024 else 1.0, (a & 1023) / 100.0 - 2.0)

func balls(q: PackedInt32Array, dt: float) -> void:
	var on := {}
	for x in range(0, q.size() - 1, 2):
		var n := q[x] & 0xfffff; var kind := q[x] >> 20; var p := Vector3((q[x + 1] & 0xffff) / 512.0 - 48, (q[x + 1] >> 16 & 0xffff) / 1024.0 - 16, .3); on[n] = true
		if not ball.has(n): ball[n] = ammo(kind, self, M.ARMS[kind].s * 2.6); ball[n].position = p; ball[n].set_meta("o", p); ball[n].set_meta("k", kind)
		var b: Node3D = ball[n]; var v: Vector3 = p - b.position; b.position = b.position.lerp(p, 1 - exp(-30 * dt))
		if kind == M.CORK: b.rotation = Vector3(0, 0, atan2(v.y, v.x)); (b.get_child(0) as Node3D).rotation.x += dt * 25 if b.get_child_count() else 0.0
		elif kind != M.ANVIL: b.rotation.z -= dt * 7 * signf(v.x)
		var o: Vector3 = b.get_meta("o")
		if o.distance_to(p) > .85: b.set_meta("o", p); trail(p, kind)
	for n in ball.keys(): if not on.has(n): ball[n].queue_free(); ball.erase(n)
func trail(p: Vector3, k: int) -> void:
	if DisplayServer.get_name() == "headless": return
	var t := Make.add(self, Make.ball(.2), Make.mat([Color("#fff3e0"), Color("#ffe9a8"), Color("#8a4a2a"), Color("#dfe4ea"), Color("#7ddb78"), Color("#ffffff"), Color("#7a8290"), Color("#f29ab0"), Color("#7bc043"), Color("#ffe9a8")][k], .8), p - Vector3(0, 0, .3)); t.cast_shadow = 0
	var w := t.create_tween(); w.tween_property(t, "scale", Vector3.ONE * .05, .45); w.tween_callback(t.queue_free)

func wind_(dt: float, now: float) -> void:
	var w: float = m.K.w; var s: float = dryer.get_meta("s"); var off := absf(w) < .5
	dryer.position = dryer.position.lerp(Vector3(-s * (W - 1.6 if not off else W + 9.0), 7.4 + (W - 14) * .45 + sin(now * 1.3) * .25, -3.5), 1 - exp(-3 * dt)) if signf(dryer.position.x) == -s else Vector3(-s * (W + 9), 8, -3.5); dryer.scale = Vector3(s, 1, 1) * 1.15; dryer.rotation.z = sin(now * 40) * .012 * absf(w); dfan.rotation.z += dt * w * 4
	for q in streaks.size():
		var x: Node3D = streaks[q]; x.visible = not off and q < absf(w) * 2 + 2; var u: Vector2 = x.get_meta("p"); u.x += dt * w * .16; if absf(u.x) > 1.1: u = Vector2(-signf(w) * 1.1, randf())
		x.set_meta("p", u); x.position = Vector3(u.x * W, lerpf(1.5, 13, u.y) + sin(u.x * 5 + q) * .4, -3); x.scale.x = .5 + absf(w) * .25

# ---------------------------------------------------------------- effects
func effect(n: String, a: Array) -> void:
	match n:
		"act": if m.figs.has(a[0]): m.figs[a[0]].act(a[1])
		"ouch": var f: Fig = m.figs[a[0]]; FX.word(self, f.position + Vector3(0, 1.3, 1.5), "−%d" % a[1], Color("#ff8a6a")); FX.burst(self, f.position + Vector3(0, 1, .5), Color.WHITE, 6)
		"puff": FX.burst(self, Vector3(a[0].x, a[0].y, .8), Color("#fff3e0"), 6, 4)
		"crumb": if randf() < .6: FX.burst(self, Vector3(a[0].x, a[0].y, 1.9), crumb(), 3, 4)
		"plop": if a.size() > 1: FX.burst(self, Vector3(a[0].x, a[0].y, 1), a[1], 14, 9); FX.burst(self, Vector3(a[0].x, a[0].y, 1), Color("#5c3018"), 16, 9); Sfx.play("splash")
		"bang", "cream":
			var p := Vector3(a[0].x, a[0].y, .6); var r: float = a[1]
			if n == "cream": FX.burst(self, p, Color("#fff6e8"), 26, 8); FX.ring(self, p, r * 1.4, Color("#fff6e8")); Sfx.play("splat", .9)
			else:
				var c := crumb(); FX.burst(self, p, c, int(8 + r * 7), 6 + r * 2.2); FX.burst(self, p, c.lightened(.35), int(4 + r * 4), 8 + r * 2); flash(p, r); Sfx.play("splat" if r < 1.4 else "boom", 1.35 - r * .16); m._shake = maxf(m._shake, .12 + r * .13)
func crumb() -> Color: return [Color("#d99a52"), Color("#e9e2d2"), Color("#c08a52")][m.K.m]
func flash(p: Vector3, r: float) -> void:                            # whipped cream splat instead of fire
	if DisplayServer.get_name() == "headless": return
	for i in 2:
		var mt := StandardMaterial3D.new(); mt.albedo_color = [Color("#fff6e0"), Color("#ff9ab0")][i]; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var b := Make.add(self, Make.ball(1.0), mt, p, Vector3.ONE * .2); b.cast_shadow = 0; var t := b.create_tween().set_parallel(); t.tween_property(b, "scale", Vector3.ONE * r * (1.15 - i * .3), .16).set_ease(Tween.EASE_OUT); t.tween_property(mt, "albedo_color:a", 0.0, .24).set_delay(.06); t.chain().tween_callback(b.queue_free)
