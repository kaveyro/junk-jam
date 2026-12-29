class_name SBake
# Collects many simple shapes in one mesh with one material: colour per corner, the alpha says what it is made of (see KIND in the shader).
var V := PackedVector3Array()
var N := PackedVector3Array()
var C := PackedColorArray()
var I := PackedInt32Array()
var at := Transform3D.IDENTITY       # everything is placed relative to this
static var _g := {}
static var _mat: ShaderMaterial

func put(mv: PackedVector3Array, mn: PackedVector3Array, mi: PackedInt32Array, t: Transform3D, c: Color, kind := 0) -> void:
	t = at * t; var o := V.size(); V.append_array(t * mv); var nb := Transform3D(t.basis.inverse().transposed(), Vector3.ZERO); N.append_array(nb * mn)
	c.a = (kind + .5) / 16.0; var cs := PackedColorArray(); cs.resize(mv.size()); cs.fill(c); C.append_array(cs)
	var ii := mi.duplicate()
	for k in ii.size(): ii[k] += o
	I.append_array(ii)

func box(size: Vector3, pos: Vector3, c: Color, kind := 0, r := .06, rot := Vector3.ZERO) -> void:
	r = minf(r, minf(size.x, minf(size.y, size.z)) * .45); var g := _box(size, r); put(g[0], g[1], g[2], Transform3D(Basis.from_euler(rot), pos), c, kind)
func cyl(r1: float, r2: float, tall: float, pos: Vector3, c: Color, kind := 0, seg := 16, b := Basis.IDENTITY) -> void:      # r1 on top
	var g := _cyl(r1, r2, tall, seg); put(g[0], g[1], g[2], Transform3D(b, pos), c, kind)
func ball(r: float, pos: Vector3, c: Color, kind := 0, sc := Vector3.ONE, rot := Vector3.ZERO, seg := 12) -> void:
	var g := _ball(seg); put(g[0], g[1], g[2], Transform3D(Basis.from_euler(rot).scaled_local(sc * r), pos), c, kind)
func ring(r: float, thick: float, pos: Vector3, c: Color, kind := 0, b := Basis.IDENTITY) -> void:
	var g := _ring(thick / r); put(g[0], g[1], g[2], Transform3D(b.scaled_local(Vector3.ONE * r), pos), c, kind)
func plane(a: Vector3, u: Vector3, v: Vector3, c: Color, kind := 0) -> void:
	var n := v.cross(u).normalized(); put(PackedVector3Array([a, a + u, a + u + v, a + v]), PackedVector3Array([n, n, n, n]), PackedInt32Array([0, 1, 2, 0, 2, 3]), Transform3D.IDENTITY, c, kind)

func done() -> ArrayMesh:
	var m := ArrayMesh.new()
	if V.is_empty(): return m
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_INDEX] = I
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

static func _tri(gi: PackedInt32Array, v: PackedVector3Array, a: int, b: int, c: int, out: Vector3) -> void:      # turns the triangle outwards by itself
	if (v[b] - v[a]).cross(v[c] - v[a]).dot(out) > 0: var t := b; b = c; c = t
	gi.append(a); gi.append(b); gi.append(c)

static func _box(s: Vector3, r: float) -> Array:         # faces, bevelled edges and corners: 24 corners, soft shading over the bevel
	var h := s / 2; var v := PackedVector3Array(); var n := PackedVector3Array(); var i := PackedInt32Array(); var ix := {}
	for ax in 3: for sg: int in [-1, 1]: for a: int in [-1, 1]: for b: int in [-1, 1]:
		var p := Vector3.ZERO; p[ax] = h[ax] * sg; p[(ax + 1) % 3] = (h[(ax + 1) % 3] - r) * a; p[(ax + 2) % 3] = (h[(ax + 2) % 3] - r) * b
		var q := Vector3.ZERO; q[ax] = sg; var k := Vector3i.ZERO; k[ax] = sg; k[(ax + 1) % 3] = a; k[(ax + 2) % 3] = b
		ix[[ax, k]] = v.size(); v.append(p); n.append((q + (Vector3(k) - q) * .12).normalized())
	for ax in 3: for sg: int in [-1, 1]:
		var f := []
		for ab: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]: var k := Vector3i.ZERO; k[ax] = sg; k[(ax + 1) % 3] = ab.x; k[(ax + 2) % 3] = ab.y; f.append(ix[[ax, k]])
		var out := Vector3.ZERO; out[ax] = sg; _tri(i, v, f[0], f[1], f[2], out); _tri(i, v, f[0], f[2], f[3], out)
		var u := (ax + 1) % 3; var w := (ax + 2) % 3        # edge between face ax and face u, running along w
		for sb: int in [-1, 1]:
			var k0 := Vector3i.ZERO; k0[ax] = sg; k0[u] = sb; k0[w] = -1; var k1 := k0; k1[w] = 1; var o2 := Vector3.ZERO; o2[ax] = sg; o2[u] = sb
			var e: Array = [ix[[ax, k0]], ix[[ax, k1]], ix[[u, k1]], ix[[u, k0]]]; _tri(i, v, e[0], e[1], e[2], o2); _tri(i, v, e[0], e[2], e[3], o2)
	for a: int in [-1, 1]: for b: int in [-1, 1]: for c: int in [-1, 1]: var k := Vector3i(a, b, c); _tri(i, v, ix[[0, k]], ix[[1, k]], ix[[2, k]], Vector3(k))
	return [v, n, i]

static func _cyl(r1: float, r2: float, tall: float, seg: int) -> Array:
	var k := [r1, r2, tall, seg]
	if _g.has(k): return _g[k]
	var v := PackedVector3Array(); var n := PackedVector3Array(); var i := PackedInt32Array(); var h := tall / 2; var sl := (r2 - r1) / tall; var e := minf(.03, minf(r1, r2) * .2) if minf(r1, r2) > .01 else 0.0
	for ring in [[-h, r2 - e, -1.0], [-h + e, r2, 0.0], [h - e, r1, 0.0], [h, r1 - e, 1.0]]:
		for j in seg: var a := TAU * j / seg; v.append(Vector3(cos(a) * ring[1], ring[0], sin(a) * ring[1])); n.append(Vector3(cos(a), sl + ring[2] * 1.5, sin(a)).normalized())
	for q in 3: for j in seg:
		var a := q * seg + j; var b := q * seg + (j + 1) % seg; var out := Vector3(v[a].x + v[b].x, (q - 1) * .1, v[a].z + v[b].z); _tri(i, v, a, b, b + seg, out); _tri(i, v, a, b + seg, a + seg, out)
	for sg: float in [-1.0, 1.0]:
		var o := v.size(); v.append(Vector3(0, h * sg, 0)); n.append(Vector3(0, sg, 0)); var r := (r1 if sg > 0 else r2) - e
		for j in seg: var a := TAU * j / seg; v.append(Vector3(cos(a) * r, h * sg, sin(a) * r)); n.append(Vector3(0, sg, 0))
		for j in seg: _tri(i, v, o, o + 1 + j, o + 1 + (j + 1) % seg, Vector3(0, sg, 0))
	_g[k] = [v, n, i]; return _g[k]

static func _from(m: Mesh, k: Variant) -> Array: var a: Array = m.surface_get_arrays(0); _g[k] = [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_INDEX]]; return _g[k]
static func _ball(seg: int) -> Array:
	var k := "b%d" % seg
	if _g.has(k): return _g[k]
	var m := SphereMesh.new(); m.radius = 1; m.height = 2; m.radial_segments = seg; m.rings = seg / 2; return _from(m, k)
static func _ring(t: float) -> Array:
	var k := "r%.2f" % t
	if _g.has(k): return _g[k]
	var m := TorusMesh.new(); m.inner_radius = 1 - t; m.outer_radius = 1 + t; m.rings = 20; m.ring_segments = 6; return _from(m, k)

# --- one shader for map, guns and props
const KIND := {"plain": 0, "wood": 1, "carton": 2, "pages": 3, "planks": 4, "tiles": 5, "stripes": 6, "metal": 7, "cloth": 8, "brick": 9, "glow": 10, "label": 11, "concrete": 12}
const CODE := "shader_type spatial;
uniform sampler2D hmap : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D paint : filter_linear, repeat_disable, hint_default_black;
uniform vec2 dim = vec2(1.0); uniform float is_map = 0.0; uniform float painted = 0.0; uniform vec3 ca : source_color = vec3(1.0,.2,.1); uniform vec3 cb : source_color = vec3(.1,.3,1.0);
varying vec3 p; varying vec3 n;
float h1(vec2 q) { return fract(sin(dot(q, vec2(12.71, 78.23))) * 43758.55); }
float ns(vec2 q) { vec2 i = floor(q); vec2 f = fract(q); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1,0)), f.x), mix(h1(i + vec2(0,1)), h1(i + vec2(1,1)), f.x), f.y); }
float hm(vec2 q) { return texture(hmap, q / dim + .5).r * 8.0; }
void vertex() { p = VERTEX; n = NORMAL; }
void fragment() {
 vec3 c = pow(COLOR.rgb, vec3(2.2)); int k = int(COLOR.a * 16.0); vec3 a = abs(n); vec2 u = a.y > .6 ? p.xz : (a.x > a.z ? p.zy : p.xy); float ro = .5; float me = 0.0; vec3 em = vec3(0.0);
 if (k == 1) { vec2 q = a.y > .6 ? u.yx : vec2(u.y, u.x); float g = ns(vec2(q.x * 26.0, q.y * 1.6)) * .5 + ns(vec2(q.x * 7.0 + 3.0, q.y * .7)) * .5; c *= .78 + .38 * g; ro = .62; }
 else if (k == 2) { float t = ns(u * vec2(60.0, 5.0)) * .07 + ns(u * 1.7) * .1; c *= .9 + t; float s = abs(fract(u.x * .5) - .5); if (s < .055) c = mix(c, vec3(.78, .62, .38), .45); ro = .85; }
 else if (k == 3) { c *= .84 + .2 * h1(vec2(floor(p.y * 46.0), 1.0)); ro = .9; }
 else if (k == 4) { float r = floor(u.y * 1.25); float x = u.x + h1(vec2(r, 3.0)) * 9.0; float b = floor(x / 3.6); float g = ns(vec2(u.x * 1.3, u.y * 24.0 + r * 7.0)); c *= .8 + .2 * h1(vec2(r, b)) + .16 * g; float e = min(fract(u.y * 1.25), 1.0 - fract(u.y * 1.25)) / 1.25; float f = min(fract(x / 3.6), 1.0 - fract(x / 3.6)) * 3.6; c *= mix(.45, 1.0, smoothstep(.0, .03, min(e, f))); ro = .55; }
 else if (k == 5) { vec2 q = u * .8; vec2 i = floor(q); vec2 f = min(fract(q), 1.0 - fract(q)); float d = mod(i.x + i.y, 2.0); c = mix(c, c * vec3(.62, .68, .72), d) * (.93 + .1 * h1(i)); float e = smoothstep(.012, .035, min(f.x, f.y)); c = mix(c * .55, c, e); ro = mix(.8, .22, e); }
 else if (k == 6) { float s = smoothstep(.42, .46, abs(fract(u.x * 1.1) - .5) * 2.0); c = mix(c, c * .82, s); ro = .8; }
 else if (k == 7) { c *= .9 + .14 * ns(u * vec2(3.0, 50.0)); ro = .32; me = .35; }
 else if (k == 8) { c *= .82 + .2 * h1(floor(u * 34.0)); ro = .95; }
 else if (k == 9) { float r = floor(u.y * 2.6); vec2 q = vec2(u.x * 1.15 + mod(r, 2.0) * .5, u.y * 2.6); vec2 f = min(fract(q), 1.0 - fract(q)); c *= .8 + .3 * h1(floor(q)); c = mix(vec3(.42, .39, .35), c, smoothstep(.03, .08, min(f.x, f.y * .8))) * (.88 + .16 * ns(u * 11.0)); ro = .85; }
 else if (k == 10) { em = c * 1.2; }
 else if (k == 11) { float s = step(.5, fract(p.y * 2.0 + .1)); c = mix(c, vec3(.86, .8, .66), s * .75); ro = .6; }
 else if (k == 12) { c *= .82 + .16 * ns(u * 2.3) + .1 * ns(u * 13.0); vec2 q = u / 4.0; vec2 f = min(fract(q), 1.0 - fract(q)); c *= mix(.6, 1.0, smoothstep(.0, .008, min(f.x, f.y))); ro = .8; }
else if (k == 13) { float a = ns(u * 7.0); float b = ns(u * 17.0 + 5.0); float l = smoothstep(.32, .62, a * .6 + b * .4); c *= .62 + .5 * l + .16 * ns(u * 1.3); c = mix(c, c * vec3(1.18, 1.12, .7), smoothstep(.62, .85, b)); ro = .9; }
 float ao = 1.0;
 if (is_map > .5) {
  if (n.y > .6) { float s = 0.0; for (int i = 0; i < 4; i++) { vec2 o = i == 0 ? vec2(.55, .0) : i == 1 ? vec2(-.55, .0) : i == 2 ? vec2(.0, .55) : vec2(.0, -.55); s += clamp((hm(p.xz + o) - p.y) * .7, 0.0, 1.0); } ao = 1.0 - s * .17; }
  else if (a.y < .5) { float g = p.y - hm(p.xz + n.xz * .6); ao = 1.0 - .42 * exp(-max(g, 0.0) * 2.2); }
  if (painted > .5 && n.y > -.3) {
   vec2 w = p.xz + n.xz * .16; vec2 t = texture(paint, w / dim + .5).rg; float g = n.y > .6 ? 0.0 : (p.y - hm(p.xz + n.xz * .55)); float dr = n.y > .6 ? 0.0 : g * 1.1 / (.35 + ns(vec2(u.x * 5.0, 1.0)) * .9);
   float m = max(t.r, t.g) + (ns(p.xz * 6.0) - .5) * .22 - dr; float e = smoothstep(.42, .5, m); if (g < -.4) e = 0.0;
   vec3 pc = (t.r > t.g ? ca : cb) * (.82 + .25 * ns(p.xz * 3.0)); c = mix(c, pc, e); ro = mix(ro, .16, e); me *= 1.0 - e; float rim = smoothstep(.42, .5, m) - smoothstep(.5, .62, m); c = mix(c, c * .72, rim); } }
 ALBEDO = c * ao; ROUGHNESS = ro; METALLIC = me; EMISSION = em; SPECULAR = .4; }"
static func shader_mat() -> ShaderMaterial:          # guns and props without a map around them
	if not _mat: var s := Shader.new(); s.code = CODE; _mat = ShaderMaterial.new(); _mat.shader = s
	return _mat
static func map_mat(m: SMap) -> ShaderMaterial:
	var x := ShaderMaterial.new(); x.shader = shader_mat().shader
	var b := PackedByteArray(); b.resize(m.w * m.h)
	for i in m.w * m.h: b[i] = int(minf(m.height(i), 7.9) / 8.0 * 255)
	x.set_shader_parameter("hmap", ImageTexture.create_from_image(Image.create_from_data(m.w, m.h, false, Image.FORMAT_R8, b))); x.set_shader_parameter("dim", Vector2(m.w, m.h)); x.set_shader_parameter("is_map", 1.0)
	return x
