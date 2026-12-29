class_name Brawl
# Picture helpers for the two fighting games (mages, rumble). Never touches rules.
const BAR := "shader_type spatial; render_mode unshaded, depth_test_disabled, shadows_disabled, cull_disabled, fog_disabled;
uniform float hp = 1.0; uniform float lag = 1.0; uniform vec3 cd = vec3(1.0); uniform vec3 c0 : source_color; uniform vec3 c1 : source_color; uniform vec3 c2 : source_color; uniform vec3 own = vec3(1.0);
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
float cap(vec2 p, float a, float b, float r) { p.x -= clamp(p.x, a, b); return length(p) - r; }
void pip(inout vec4 o, vec2 p, float x, vec3 c, float k, float have) { vec2 q = p - vec2(x, .47); float d = length(q); float e = .012; if (have < .5) { return; }
 float on = step(fract(atan(q.x, -q.y) / 6.28318 + 1.0), k); vec3 f = k >= 1.0 ? c : mix(c * .22, c * .62, on); o = mix(o, vec4(k >= 1.0 ? vec3(1.0) : vec3(.12, .08, .07), 1.0), smoothstep(.15 + e, .15 - e, d)); o.rgb = mix(o.rgb, f, smoothstep(.115 + e, .115 - e, d)); }
void fragment() { vec2 p = UV * vec2(1.7, .64); vec4 o = vec4(0.0); float e = .012; float d = cap(p - vec2(0.0, .16), .16, 1.54, .13); o = mix(o, vec4(.12, .08, .07, 1.0), smoothstep(e, -e, d));
 float g = cap(p - vec2(0.0, .16), .16, 1.54, .085); float x = (p.x - .075) / 1.55; vec3 c = hp > .5 ? mix(vec3(1.0, .78, .12), vec3(.35, .85, .3), hp * 2.0 - 1.0) : mix(vec3(.95, .16, .1), vec3(1.0, .78, .12), hp * 2.0);
 vec3 f = x < hp ? c * (1.0 + .25 * step(p.y, .13)) : (x < lag ? vec3(1.0) : vec3(.27, .2, .17)); o.rgb = mix(o.rgb, f, smoothstep(e, -e, g));
 pip(o, p, .45, c0, cd.x, own.x); pip(o, p, .85, c1, cd.y, own.y); pip(o, p, 1.25, c2, cd.z, own.z); ALBEDO = o.rgb; ALPHA = o.a * step(0.0, hp); }"
static var _c := {}

static func shader(k: String, code: String) -> Shader:
	if not _c.has(k): var s := Shader.new(); s.code = code; _c[k] = s
	return _c[k]

static func bar(to: Node3D, y: float) -> ShaderMaterial:      # health with three cool-downs below, always facing the camera
	var q := QuadMesh.new(); q.size = Vector2(2.1, .79); var m := ShaderMaterial.new(); m.shader = shader("bar", BAR); m.render_priority = 6
	var n := Make.add(to, q, m, Vector3(0, y, 0)); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

static func soft(c: Color, glow := 1.0) -> StandardMaterial3D:          # own see-through material that a tween may fade
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 1: m.albedo_color = Color(c.r * glow, c.g * glow, c.b * glow, c.a)
	return m

static func wave(to: Node3D, pos: Vector3, r: float, c: Color, t := .35, rot := Vector3.ZERO) -> void:       # ring that runs outwards
	if DisplayServer.get_name() == "headless": return
	var m := soft(c); var n := Make.add(to, Make.ring(.84, 1.0), m, pos, Vector3(r * .15, .4, r * .15), rot); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var w := n.create_tween().set_parallel(); w.tween_property(n, "scale", Vector3(r, .4, r), t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); w.tween_property(m, "albedo_color:a", 0.0, t).set_ease(Tween.EASE_IN); w.chain().tween_callback(n.queue_free)

static func puff(to: Node3D, pos: Vector3, c: Color, r := .7, n := 7) -> void:        # cloud
	if DisplayServer.get_name() == "headless": return
	for i in n:
		var m := soft(c); m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL; var a := TAU * i / n; var b := Make.add(to, Make.ball(.5), m, pos, Vector3.ONE * r * .5); b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var w := b.create_tween().set_parallel(); w.tween_property(b, "position", pos + Vector3(cos(a), .5 + .4 * sin(a * 3), sin(a)) * r * 1.5, .45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		w.tween_property(b, "scale", Vector3.ONE * r * 1.2, .45); w.tween_property(m, "albedo_color:a", 0.0, .3).set_delay(.15); w.chain().tween_callback(b.queue_free)

static func smoke(to: Node3D, c: Color, n := 12, life := .45, size := .3, fall := 0.0) -> CPUParticles3D:       # stays behind a moving thing
	var p := CPUParticles3D.new(); p.mesh = Make.ball(size); var m := soft(Color.WHITE); m.vertex_color_use_as_albedo = true; p.material_override = m; p.color = c; p.amount = n; p.lifetime = life; p.local_coords = false; p.direction = Vector3.UP; p.spread = 60; p.gravity = Vector3(0, -fall, 0)
	p.initial_velocity_min = .2; p.initial_velocity_max = .9; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cu := Curve.new(); cu.add_point(Vector2(0, 1)); cu.add_point(Vector2(1, 0)); p.scale_amount_curve = cu; var gr := Gradient.new(); gr.set_color(0, Color(1.25, 1.35, 1.4, 1)); gr.set_color(1, Color(.7, .45, .45, 0)); p.color_ramp = gr; to.add_child(p)
	return p

static func zap(to: Node3D, pts: Array, c: Color) -> void:                   # lightning through some points
	if DisplayServer.get_name() == "headless": return
	for k in pts.size() - 1:
		var a: Vector3 = pts[k]; var b: Vector3 = pts[k + 1]; var last := a; var n := maxi(3, int(a.distance_to(b) / .7))
		for j in range(1, n + 1):
			var q := a.lerp(b, float(j) / n) + (Vector3(randf_range(-1, 1), randf_range(-.6, .6), randf_range(-1, 1)) * .35 if j < n else Vector3.ZERO)
			var m := soft(c, 1.6); var s := Make.add(to, Make.tube(.07, .07, 1.0, 6), m, (last + q) / 2); s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var d := q - last; if d.length() > .01: s.quaternion = Quaternion(Vector3.UP, d.normalized())
			s.scale = Vector3(1, d.length() + .05, 1); last = q
			var w := s.create_tween(); w.tween_interval(.1); w.tween_property(m, "albedo_color:a", 0.0, .16); w.tween_callback(s.queue_free)
