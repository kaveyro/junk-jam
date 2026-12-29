class_name Make
# Toy shapes and materials from code. Everything looks like glossy plastic, wood or felt.
static var _m := {}
static var _s := {}

static func mat(c: Color, rough := .38, glow := 0.0, metal := 0.0) -> StandardMaterial3D:
	var k := "%s|%s|%s|%s" % [c.to_html(), rough, glow, metal]
	if _m.has(k): return _m[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = rough; m.metallic = metal
	m.rim_enabled = glow == 0; m.rim = .35; m.rim_tint = .6
	if rough < .5 and glow == 0: m.clearcoat_enabled = true; m.clearcoat = .5; m.clearcoat_roughness = .25
	if glow > 0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
	if c.a < 1: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.rim_enabled = false; m.clearcoat_enabled = false
	_m[k] = m
	return m

static func round_box(size: Vector3, r := .08) -> ArrayMesh:
	var key := "%s|%s" % [size, r]
	if _s.has(key): return _s[key]
	var h := size / 2; r = minf(r, minf(h.x, minf(h.y, h.z)))
	var inner := h - Vector3.ONE * r
	var V := PackedVector3Array(); var N := PackedVector3Array(); var I := PackedInt32Array()
	for ax in 3: for sg: float in [-1.0, 1.0]:
		var u := (ax + 1) % 3; var v := (ax + 2) % 3; var base := V.size()
		var gu := [-h[u], -h[u] + r * .3, -h[u] + r * .65, -inner[u], inner[u], h[u] - r * .65, h[u] - r * .3, h[u]]
		var gv := [-h[v], -h[v] + r * .3, -h[v] + r * .65, -inner[v], inner[v], h[v] - r * .65, h[v] - r * .3, h[v]]
		for a in 8: for b in 8:
			var p := Vector3.ZERO; p[ax] = h[ax] * sg; p[u] = gu[a]; p[v] = gv[b]
			var q := p.clamp(-inner, inner); var n := (p - q).normalized()
			V.append(q + n * r); N.append(n)
		for a in 7: for b in 7:
			var i := base + a * 8 + b
			var t := [i, i + 8, i + 9, i, i + 9, i + 1] if sg < 0 else [i, i + 9, i + 8, i, i + 1, i + 9]
			I.append_array(PackedInt32Array(t))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_s[key] = m
	return m

static func ball(r: float) -> SphereMesh:
	var k := "b%s" % r
	if not _s.has(k): var m := SphereMesh.new(); m.radius = r; m.height = r * 2; m.radial_segments = 28; m.rings = 14; _s[k] = m
	return _s[k]
static func tube(r1: float, r2: float, h: float, seg := 28) -> CylinderMesh:
	var k := "t%s|%s|%s|%s" % [r1, r2, h, seg]
	if not _s.has(k): var m := CylinderMesh.new(); m.top_radius = r1; m.bottom_radius = r2; m.height = h; m.radial_segments = seg; m.rings = 1; _s[k] = m
	return _s[k]
static func pill(r: float, h: float) -> CapsuleMesh:
	var k := "p%s|%s" % [r, h]
	if not _s.has(k): var m := CapsuleMesh.new(); m.radius = r; m.height = h; m.radial_segments = 28; m.rings = 8; _s[k] = m
	return _s[k]
static func ring(r1: float, r2: float) -> TorusMesh:
	var k := "r%s|%s" % [r1, r2]
	if not _s.has(k): var m := TorusMesh.new(); m.inner_radius = r1; m.outer_radius = r2; m.rings = 40; m.ring_segments = 12; _s[k] = m
	return _s[k]

static func add(to: Node, mesh: Mesh, m: Material, pos := Vector3.ZERO, sc := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = m; n.position = pos; n.scale = sc; n.rotation = rot
	to.add_child(n)
	return n

static func box(to: Node, size: Vector3, c: Color, pos := Vector3.ZERO, r := .08, rough := .45) -> MeshInstance3D: return add(to, round_box(size, r), mat(c, rough), pos)

static func label(to: Node, text: String, pos: Vector3, size := 64, c := Color.WHITE, bill := true) -> Label3D:
	var l := Label3D.new(); l.text = text; l.font_size = size; l.outline_size = size / 4; l.modulate = c; l.outline_modulate = Color("#2b1d18")
	l.font = Hud.font(900); l.position = pos; l.pixel_size = .01
	if bill: l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.render_priority = 5; l.outline_render_priority = 4
	to.add_child(l)
	return l

# Sky, sun and mood of a cartridge. dark = the crossing "Power Cut". Far below lies the attic floor with a rug in the colours of the game.
const FLOOR := "shader_type spatial; render_mode unshaded, shadows_disabled; uniform vec3 a : source_color; uniform vec3 b : source_color; varying vec2 w;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.7, 78.2))) * 43758.5); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() { float r = length(w * vec2(1.0, 1.25)); vec2 c = vec2(floor(w.x / 5.0), 0.0); c.y = floor((w.y + h(c) * 40.0) / 40.0); float f = fract(w.x / 5.0); float e = smoothstep(0.0, .035, f) * smoothstep(1.0, .965, f);
 vec3 k = mix(b * .52, a * .62, .35 + .3 * h(c)) * (.8 + .2 * e) * (.97 + .03 * sin(w.y * 1.7 + sin(w.x * 3.0) * 2.0 + h(c) * 9.0)); float t = r / 6.0; float s = mod(floor(t), 2.0); float q = smoothstep(0.0, .08, fract(t)) ;
 vec3 g = mix(mix(a, b, .3), mix(a, b, .72), s) * (.74 + .05 * q); k = mix(g, k, smoothstep(36.0, 36.4, r)); k *= 1.0 - .22 * smoothstep(35.0, 39.0, r) * smoothstep(43.0, 39.0, r); ALBEDO = mix(k, b * .7, smoothstep(45.0, 130.0, r)); }"
static func world(to: Node, top: Color, low: Color, dark := false, sun := Color("#fff1d6"), angle := Vector3(-58, -35, 0), depth := -15.0) -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR if dark else Environment.BG_SKY
	e.background_color = Color("#0b0a12")
	var sm := ProceduralSkyMaterial.new(); sm.sky_top_color = top; sm.sky_horizon_color = low; sm.ground_bottom_color = low.darkened(.3); sm.ground_horizon_color = low; sm.sun_angle_max = 0; sm.sky_curve = .3
	e.sky = Sky.new(); e.sky.sky_material = sm
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#3a4a80") if dark else low.lerp(Color("#cfd6ff"), .55); e.ambient_light_energy = .3 if dark else .45
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.glow_enabled = Cfg.d.quality > 0; e.glow_intensity = .35; e.glow_bloom = .0; e.glow_hdr_threshold = 1.0
	var w := WorldEnvironment.new(); w.environment = e; to.add_child(w)
	var l := DirectionalLight3D.new(); l.light_color = sun; l.light_energy = .05 if dark else .26; l.rotation_degrees = angle; l.shadow_enabled = not dark
	l.directional_shadow_max_distance = 75; l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; l.shadow_blur = 1.6; l.shadow_bias = .06; l.shadow_normal_bias = 2.6; l.shadow_opacity = .8; to.add_child(l)
	if depth < 0:
		var p := PlaneMesh.new(); p.size = Vector2(320, 320); var m := ShaderMaterial.new(); m.shader = _floor(); m.set_shader_parameter("a", top if not dark else Color("#1a1830")); m.set_shader_parameter("b", low if not dark else Color("#15131f")); add(to, p, m, Vector3(0, depth, 0))
	return e
static func _floor() -> Shader:
	if not _s.has("floor"): var s := Shader.new(); s.code = FLOOR; _s["floor"] = s
	return _s["floor"]
