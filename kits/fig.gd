class_name Fig extends Node3D
# The living junk. Hands and feet float, so one set of movements fits all bodies. Every part is one mesh with one shader; meshes and materials are shared.
# Look (core/look.gd) says what is worn, kits/parts.gd where things sit. A plain number as look = body without extras in one colour, cheap, for crowds.
var id := 0
var vel := Vector3.ZERO          # set by the kit, drives the walk
var air := false
var mood := ""                   # "" | cheer | sad | carry | stun | sit | aim | dance | wave | scared | sleep
var body: Node3D
var hands: Array = []            # pivots, the meshes hang below
var feet: Array = []
var eyes: Array = []
var tag: Label3D
var lamp: OmniLight3D
var look := {}
var lively := false              # lobby: scratches, looks around, hops, falls over
var gaze: Variant = null         # Vector3 in the world to look at
var simple := false
var top := 1.8
var _ph := randf() * TAU
var _act := ""
var _wasm := ""
var _at := 9.0
var _sq := 0.0
var _sv := 0.0
var _tilt := Vector2.ZERO        # wobble of the body, a spring
var _tv := Vector2.ZERO
var _pv := Vector3.ZERO
var _blink := randf_range(.5, 4)
var _b: Dictionary
var _face: Node3D
var _mouth: MeshInstance3D
var _hat: Node3D
var _back: Node3D
var _spin: Node3D
var _flap: Array = []
var _pup: Array = []             # [node, offset, speed, stiffness]
var _ps := 1.0
var _er: Array = []              # size of each eye
var _gz := Vector2.ZERO
var _gt := 0.0
var _wear := ""
var _home: Array = []            # parts that can come off: {k, n, p, t}
var _bits: Array = []
var _bt := 0.0                   # time since falling apart
var _bfix := 0.0
var _cool := 0.0
var _hard := 0.0
var _next := 3.0
var _hr := 0.0                   # resting angle of the hands
const FILES := ["bodies", "hats", "backs", "limbs", "faces", "attic"]
const SLOTS := ["main", "second", "dark", "light", "metal", "wood", "white", "black", "glass", "glow", "orange", "green", "pink", "cream", "gold", "red"]
const FIX := ["#c3c8d2", "#c98d4e", "#fbf6ea", "#241a18", "#1d2a40", "#ffd75a", "#ff8a1f", "#4fae4a", "#ff8fb4", "#f1dcae", "#f2b134", "#dc3a2a"]
const ROUGH := [.45, .5, .5, .45, .28, .6, .45, .3, .08, .5, .4, .5, .5, .6, .28, .4]
static var _raw := {}
static var _mesh := {}
static var _mats := {}
static var _sh: Shader

# ---------------------------------------------------------------- meshes and materials
static func warm() -> void:
	if _raw: return
	for f: String in FILES:
		var p: PackedScene = load("res://assets/figs/%s.glb" % f); if p == null: continue
		var n := p.instantiate()
		for m in n.find_children("*", "MeshInstance3D", true, false): _raw[f + "/" + m.name] = m.mesh
		n.free()

static func mesh(k: String) -> ArrayMesh:          # all colours of a part in one surface: the slot goes into UV.x, the baked shadow stays in COLOR
	if not _mesh.has(k): _mesh[k] = _melt([[k, Transform3D.IDENTITY, 1.0 if k.begins_with("faces/m_") else 0.0]])
	return _mesh[k]

static func _melt(parts: Array, bend := 0.0) -> ArrayMesh:
	warm(); var m := ArrayMesh.new(); var V := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var U := PackedVector2Array(); var I := PackedInt32Array()
	for p: Array in parts:
		var src: Mesh = _raw.get(p[0]); if src == null: push_warning("Fig: no mesh " + p[0]); continue
		var x: Transform3D = p[1]; var nb := x.basis.inverse().transposed()
		for s in src.get_surface_count():
			var a := src.surface_get_arrays(s); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var o := V.size(); var mt := src.surface_get_material(s)
			var slot := maxi(0, SLOTS.find(mt.resource_name if mt else "main"))
			if x != Transform3D.IDENTITY or bend > 0:
				for i in v.size():
					if bend > 0 and p[2] > 0: v[i].z -= v[i].x * v[i].x * bend
					v[i] = x * v[i]; n[i] = (nb * n[i]).normalized()
			V.append_array(v); N.append_array(n)
			if a[Mesh.ARRAY_COLOR] is PackedColorArray and a[Mesh.ARRAY_COLOR].size() == v.size(): C.append_array(a[Mesh.ARRAY_COLOR])
			else: var c := PackedColorArray(); c.resize(v.size()); c.fill(Color.WHITE); C.append_array(c)
			var u := PackedVector2Array(); u.resize(v.size()); u.fill(Vector2(slot, p[2] if bend == 0 else 0.0)); U.append_array(u)
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for i in ix.size(): ix[i] += o
			I.append_array(ix)
	if V.is_empty(): return m
	var r := []; r.resize(Mesh.ARRAY_MAX); r[Mesh.ARRAY_VERTEX] = V; r[Mesh.ARRAY_NORMAL] = N; r[Mesh.ARRAY_COLOR] = C; r[Mesh.ARRAY_TEX_UV] = U; r[Mesh.ARRAY_INDEX] = I
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r); return m

const CODE := "shader_type spatial;
uniform vec3 main : source_color; uniform vec3 second : source_color; uniform vec3 paint : source_color; uniform int pattern = 0; uniform float rough = .4; uniform float bend = 1.0;
varying vec3 alb; varying vec3 mat; varying float glow; varying float ispat; varying vec3 lp; varying float ln;
const vec3 FIX[12] = vec3[12](%s);
const float RO[16] = float[16](%s);
void vertex() { int s = int(UV.x + .5); lp = VERTEX; ln = NORMAL.y; ispat = s == 0 && pattern > 0 ? 1.0 : 0.0;
 alb = s == 0 ? main : s == 1 ? second : s == 2 ? main * .4 : s == 3 ? mix(main, vec3(1.0), .42) : FIX[s - 4];
 mat = vec3(s == 0 || s == 2 || s == 3 ? rough : RO[s], s == 4 ? .3 : s == 14 ? .12 : 0.0, COLOR.r); glow = s == 9 ? 1.3 : 0.0; VERTEX.z -= UV.y * bend * VERTEX.x * VERTEX.x; }
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.7, 78.2))) * 43758.5); }
float h3(vec3 p) { return fract(sin(dot(p, vec3(12.7, 78.2, 37.7))) * 43758.5); }
float no(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
 return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
float pat() { float a = atan(lp.x, lp.z) / 6.28318; bool up = ln > .8; vec2 q = up ? lp.xz * 4.4 + 40.5 : vec2(a * 12.0 + 24.0, lp.y * 4.4 + 8.0); float d = 1.0; float w = .03;
 if (pattern == 1) { d = abs(fract(lp.y * 3.0) - .5) - .19; w = .04; }
 else if (pattern == 2) d = up ? abs(fract(q.x) - .5) - .12 : abs(fract(q.x) - .5) - .12;
 else if (pattern == 3) { q *= .8333; if (!up) q.x = a * 10.0 + 20.0; q.x += .5 * mod(floor(q.y), 2.0); d = length(fract(q) - .5) - .27; }
 else if (pattern == 4) d = abs(fract(q.y * .75 + abs(fract(q.x) - .5) * .9) - .5) - .17;
 else if (pattern == 5) { vec2 c = fract(q * .5) - .5; d = -min(abs(c.x), abs(c.y)) * sign(c.x * c.y); w = .02; }
 else if (pattern == 6 || pattern == 7) { if (!up) q = vec2(a * 8.0 + 16.0, lp.y * 3.0 + 6.0); else q *= .7; q.x += .5 * mod(floor(q.y), 2.0); vec2 c = fract(q) - .5;
  if (pattern == 6) { float t = atan(c.x, c.y); float k = abs(fract(t / 1.25664 + .5) - .5) * 2.0; d = length(c) - mix(.38, .17, k); } else { c.y -= .02; c *= 2.6; c.y -= sqrt(abs(c.x)) * .55; d = (length(c * vec2(1.0, 1.1)) - .8) * .3; } }
 else if (pattern == 8) { d = .3 - no(lp * vec3(4.2, 3.0, 4.2) + 7.0) * .5 - no(lp * 11.0) * .12; w = .012; d += smoothstep(1.1, .3, lp.y) * .06; }
 else if (pattern == 9) { d = .4 - no(lp * vec3(2.9, 2.5, 2.9) + 3.3) * .76; w = .012; }
 else if (pattern == 10) { d = abs(fract(a * 4.0 + lp.y * 1.5) - .5) - .2; w = .04; }
 else if (pattern == 11) { vec2 c = abs(fract(q * .5) - .5); float b = (c.x < .14 ? .42 : 0.0) + (c.y < .14 ? .42 : 0.0); float f = min(abs(c.x - .3), abs(c.y - .3)) < .02 ? .5 : 0.0; return max(b, f); }
 else if (pattern == 12) { d = lp.y - .62 - .05 * sin(a * 37.7) - .035 * sin(a * 18.85 + 1.0); w = .012; }
 float e = max(fwidth(d), .0005); e = e > .3 ? .01 : e; return 1.0 - smoothstep(-e, e, d); }
void fragment() { vec3 c = alb; if (ispat > .5) c = mix(c, paint, pat() * .92); float ao = mat.z; c *= mix(vec3(.42, .34, .38), vec3(1.0), ao); ALBEDO = c; ROUGHNESS = mat.x; METALLIC = mat.y; SPECULAR = .5; RIM = .3 * ao; RIM_TINT = .6; EMISSION = alb * glow;
 CLEARCOAT = mat.x < .5 ? .5 * ao : 0.0; CLEARCOAT_ROUGHNESS = .25; }"
static func shader() -> Shader:
	if _sh == null:
		_sh = Shader.new(); var f := []
		for h: String in FIX: var c := Color(h); f.append("vec3(%.4f, %.4f, %.4f)" % [c.r, c.g, c.b])
		_sh.code = CODE % [", ".join(f), ", ".join(ROUGH.map(func(x: float) -> String: return "%.2f" % x))]
	return _sh
static func material(main: Color, second: Color, paint: Color, pat := 0, rough := .4, bend := 1.0) -> ShaderMaterial:
	var k := "%s%s%s|%d|%.2f|%.2f" % [main.to_html(false), second.to_html(false), paint.to_html(false), pat, rough, bend]
	if _mats.size() > 400: _mats.clear()
	if not _mats.has(k):
		var m := ShaderMaterial.new(); m.shader = shader(); _mats[k] = m
		m.set_shader_parameter("main", main); m.set_shader_parameter("second", second); m.set_shader_parameter("paint", paint); m.set_shader_parameter("pattern", pat); m.set_shader_parameter("rough", rough); m.set_shader_parameter("bend", bend)
	return _mats[k]

# ---------------------------------------------------------------- building
static func make(id_: int, look_: Variant, c: Color, name_ := "", team := false) -> Fig:       # look: a dictionary (Look), or a number = plain body for crowds
	var f := Fig.new(); f.id = id_; f.simple = not look_ is Dictionary
	if f.simple: f._plain(int(look_), c)
	else: f.dress(look_, c, team)
	if name_: f.tag = Make.label(f, name_, Vector3(0, clampf(f.top + .3, 2.2, 2.75), 0), 34, c.lightened(.35)); f.tag.pixel_size = .012
	return f

static func of(id_: int, team := -1, tagged := true) -> Fig:     # figure of a seat, in team colours if there are teams
	var s := Game.me.seat(id_); var c: Color = Game.COLORS[s.col] if team < 0 else Game.TEAMS[team]
	var f := make(id_, Look.clean(s.get("look", {})), c, s.name if tagged else "", team >= 0)
	if team >= 0: Make.add(f, Make.ring(.56, .72), Make.mat(Game.COLORS[s.col], .4, .5), Vector3(0, .05, 0), Vector3(1, .5, 1))
	return f

func _pivots(w: float) -> void:
	_hr = 0.0
	for s: float in [-1.0, 1.0]:
		var h := Node3D.new(); h.position = Vector3(s * w, .82, .08); add_child(h); hands.append(h)
		var f := Node3D.new(); f.position = Vector3(s * .22, .1, 0); add_child(f); feet.append(f)

func _plain(n: int, c: Color) -> void:
	var k: String = Look.BODY[posmod(n, Look.BODY.size())][0]; _b = Parts.B[k]; var key := "crowd/" + k; body = Node3D.new(); add_child(body); _pivots(_b.w); top = _b.t
	if not _mesh.has(key):
		var l := [["bodies/" + k, Transform3D.IDENTITY, 0.0]]
		for s: float in [-1.0, 1.0]: var e := _eye_at(s, 1.0); l.append(["faces/e_eye", e, 0.0]); l.append(["faces/e_p_round", e, 0.0])
		if _b.has("m"): l.append(["faces/m_smile", _mouth_at(), 1.0])
		_mesh[key] = _melt(l, _b.m[5] if _b.has("m") else .001)
	var m := material(c, c.darkened(.3), c, 0, .6); Make.add(body, _mesh[key], m)
	for i in 2: Make.add(hands[i], mesh("limbs/h_ball"), m); Make.add(feet[i], mesh("limbs/f_ball"), m)

func _eye_at(s: float, size: float) -> Transform3D:
	var e: Array = _b.e; return Transform3D(Basis.from_euler(Vector3(-e[5], s * e[6], 0)) * Basis.from_scale(Vector3(e[4], e[4], e[4] * .6) * size), Vector3(e[0] + s * e[3], e[1], e[2]))
func _mouth_at() -> Transform3D: var m: Array = _b.m; return Transform3D(Basis.from_euler(Vector3(-m[3], 0, 0)).scaled(Vector3.ONE * m[4]), Vector3(m[0], m[1], m[2]))

func dress(l: Dictionary, c: Color, team := false) -> void:          # (re)builds everything that is worn
	look = Look.clean(l); _bits.clear(); _home.clear(); _pup.clear(); _er.clear(); eyes.clear(); hands.clear(); feet.clear(); _flap.clear(); _mouth = null; _hat = null; _back = null; _spin = null; _wear = ""
	for n in get_children(): if n != tag and n != lamp: remove_child(n); n.queue_free()
	var k: String = Look.id("body", look.body); _b = Parts.B[k]; top = _b.t
	var c1: Color = Look.COLORS[look.c1]; var c2: Color = Look.COLORS[look.c2]; var near := func(a: Color, b: Color) -> bool: return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < .55
	if near.call(c1, c): c1 = c.lightened(.6) if c.get_luminance() < .5 else c.darkened(.55)       # never the same as the seat
	if near.call(c2, c): c2 = c.darkened(.5) if c.get_luminance() > .35 else c.lightened(.55)
	var m := material(c, c1, c.lerp(c2, .5 if team else .8), look.pattern, _b.g, _b.m[5] if _b.has("m") else 1.0); var x := material(c.darkened(.22), c1, c2) if team else material(c1, c2, c2)
	body = Node3D.new(); add_child(body); Make.add(body, mesh("bodies/" + k), m); _pivots(_b.w)
	# face
	_face = Node3D.new(); body.add_child(_face); var ek: String = Look.id("eyes", look.eyes)
	var set_: Array = {"one": [[0.0, 1.55]], "three": [[-1.25, .8], [1.25, .8], [0.0, .8]], "odd": [[-1.0, 1.2], [1.0, .78]]}.get(ek, [[-1.0, 1.0], [1.0, 1.0]])
	var ball: String = {"sleepy": "sleepy", "grumpy": "grumpy", "lash": "lash", "glasses": "glasses", "monocle": "monocle", "tired": "tired"}.get(ek, "eye")
	var pk: String = {"star": "p_star", "heart": "p_heart", "cat": "p_slit", "goat": "p_goat", "spiral": "p_spiral", "tiny": "p_tiny"}.get(ek, "p_round")
	for q: Array in set_:
		var s: float = q[0]; var e := Node3D.new(); e.transform = _eye_at(s, q[1]); _face.add_child(e); eyes.append(e); _er.append(e.scale)
		if ek == "three" and s == 0: e.position += Vector3(0, _b.e[4] * 1.35, -.04)
		if ek == "one": e.position = Vector3(_b.e[0], _b.e[1], _b.e[2])
		var w := Make.add(e, mesh("faces/e_" + (ball if ball != "monocle" or s > 0 else "eye")), m); if s < 0: w.scale.x = -1
		var p := Make.add(e, mesh("faces/e_" + pk), m); _pup.append([p, Vector2.ZERO, Vector2.ZERO, randf_range(45, 85)])
	if _b.has("m") and Look.id("mouth", look.mouth): _mouth = Make.add(body, mesh("faces/m_" + Look.id("mouth", look.mouth)), m); _mouth.transform = _mouth_at()
	# things worn
	var hk: String = Look.id("hat", look.hat); var h: Array = _b.h
	if hk:
		_hat = Node3D.new(); _hat.position = Vector3(h[0], h[1], h[2]); _hat.rotation = Vector3(-.06, 0, h[3]); _hat.scale = Vector3.ONE * h[4]; body.add_child(_hat); Make.add(_hat, mesh("hats/" + hk), x); top = maxf(top, h[1] + .45 * h[4])
		if hk == "prop": _spin = Make.add(_hat, mesh("hats/rotor"), x, Vector3(0, .43, 0))
	var bk: String = Look.id("back", look.back)
	if bk:
		_back = Node3D.new(); _back.position = Vector3(0, _b.b[0], _b.b[1] + .03); body.add_child(_back)
		if bk == "flag": _flag(c)
		else: for s: float in ([-1.0, 1.0] if bk in ["wings", "bat"] else [1.0]):
			var n := Make.add(_back, mesh("backs/" + bk), x, Vector3.ZERO, Vector3(s, 1, 1)); if bk in ["wings", "bat"]: _flap.append(n)
		if bk == "key": _spin = _back
	var ak: String = Look.id("hands", look.hands); _hr = {"ball": 0.0, "fork": .5, "box": 1.3, "claw": .7}.get(ak, 1.0)
	for i in 2:
		var s := 1.0 if i else -1.0; Make.add(hands[i], mesh("limbs/h_" + ("spoon" if ak == "fork" and i else ak)), m).scale.x = s
		Make.add(feet[i], mesh("limbs/f_" + Look.id("feet", look.feet)), m, Vector3.ZERO, Vector3(s, 1, 1))
	for q: Array in [["face", _face], ["mouth", _mouth], ["hat", _hat], ["back", _back], ["h0", hands[0].get_child(0)], ["h1", hands[1].get_child(0)], ["f0", feet[0].get_child(0)], ["f1", feet[1].get_child(0)], ["e0", eyes[0]], ["e1", eyes[1] if eyes.size() > 1 else null]]:
		if q[1]: _home.append({"k": q[0], "n": q[1], "p": q[1].get_parent(), "t": q[1].transform})
	if tag: tag.position.y = clampf(top + .3, 2.2, 2.75)

static var _cloth: Shader
func _flag(c: Color) -> void:              # a pole on the back with the picture its owner has painted
	if not _cloth: _cloth = Shader.new(); _cloth.code = "shader_type spatial; render_mode cull_disabled, specular_disabled; uniform sampler2D tex : source_color, filter_linear_mipmap; void vertex() { float k = UV.x; VERTEX.z += sin(TIME * 5.0 + k * 4.5) * .09 * k; VERTEX.y += sin(TIME * 3.1 + k * 3.0) * .03 * k; } void fragment() { vec2 u = UV; if (!FRONT_FACING) u.x = 1.0 - u.x; ALBEDO = texture(tex, u).rgb; ROUGHNESS = .9; }"
	var h := maxf(1.2, top + .32 - _back.position.y); var n := Node3D.new(); n.rotation.z = -.2; _back.add_child(n)
	Make.add(n, Make.tube(.035, .035, h + .35), Make.mat(c.darkened(.25), .6), Vector3(0, h / 2 - .17, 0)); Make.add(n, Make.ball(.07), Make.mat(UI.GOLD, .4), Vector3(0, h + .02, 0))
	var q := QuadMesh.new(); q.size = Vector2(1.0, .75); q.subdivide_width = 8; var m := ShaderMaterial.new(); m.shader = _cloth; m.set_shader_parameter("tex", Paint.texture(look.get("art", ""), look.body)); Make.add(n, q, m, Vector3(.52, h - .4, 0))

# ---------------------------------------------------------------- events
static var _hush := 0
func voice(n: String, vol := -7.0, chance := 1.0) -> void:      # a little toy voice, never a whole choir at once
	if simple or Time.get_ticks_msec() < _hush or randf() > chance or not is_inside_tree(): return
	_hush = Time.get_ticks_msec() + 170; Sfx.say(n, id, vol)

func act(n: String) -> void:             # punch | throw | hurt | jump | land | break | wave | scratch | sneeze | trip | hop | yawn | shrug
	if n != _act or _at > .4:
		match n:
			"hurt": voice("ouch")
			"break", "trip": voice("ouch", -5)
			"jump": voice("hup", -12, .4)
			"sneeze", "shrug", "wave", "scratch": voice("blab", -12, .7)
	_act = n; _at = 0
	match n:
		"hurt": _sv = -6; _tv += Vector2(randf_range(-7, 7), randf_range(-7, 7)); _hard = .14
		"land": _sv = -5
		"jump", "hop": _sv = 5
		"punch": _sv = 2
		"break": shatter()

func set_dark(on: bool) -> void:
	if on and not lamp: lamp = OmniLight3D.new(); lamp.position = Vector3(0, 2.2, .4); lamp.omni_range = 7.5; lamp.light_energy = 2.4; lamp.light_color = Color("#ffe2a8"); add_child(lamp)

func shatter() -> void:                  # falls to pieces, puts itself together wrongly, notices, fixes it
	if simple or _bits or not is_inside_tree() or DisplayServer.get_name() == "headless": return
	_bt = 0; _bfix = randf_range(3.0, 4.4); _cool = 7.0; _act = "break"; _at = 0; _sv = -7
	var goal := _nonsense()
	for h: Dictionary in _home:
		if h.k in ["e0", "e1"] and not goal.has(h.k): continue
		if h.k == "face" and goal.has("e0"): continue
		_loose(h.n); var o: Vector3 = h.n.position; var d := Vector3(o.x, 0, o.z).normalized() * randf_range(1, 2.6) + Vector3(randf_range(-1, 1), randf_range(3, 5.5), randf_range(-.5, 1.5))
		_bits.append({"h": h, "v": d, "w": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)), "to": goal.get(h.k, [h.p, h.t]), "from": Transform3D.IDENTITY, "st": 0})

func _nonsense() -> Dictionary:          # part -> [new parent, transform there]
	var g := {}; var T := Transform3D.IDENTITY; var h: Array = _b.h; var e: Array = _b.e; var head := Transform3D(Basis(), Vector3(h[0], h[1] + .14, h[2])); var half := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO); var mid := Vector3(e[0], e[1], 0)
	var all := [{"hat": [feet[1], T.scaled(Vector3.ONE * .8).translated(Vector3(0, .1, 0))], "h1": [body, head]}, {"face": [body, half]}, {"h0": [feet[0], T], "f0": [hands[0], T], "h1": [feet[1], T], "f1": [hands[1], T]},
		{"face": [body, Transform3D(Basis(Vector3.BACK, PI), mid * 2)]}, {"hat": [body, Transform3D(Basis(Vector3.RIGHT, PI / 2).scaled(Vector3.ONE * .8), Vector3(e[0], e[1] - .3, e[2] - .05))], "f1": [body, head]},
		{"back": [body, Transform3D(Basis(Vector3.UP, PI), Vector3(0, _b.b[0] - .25, -_b.b[1]))], "hat": [body, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, .8, _b.b[1]))]}, {"e0": [hands[0], Transform3D(eyes[0].basis, Vector3(0, .16, .1))], "e1": [body, Transform3D(Basis(Vector3.RIGHT, -.7) * eyes[0].basis, head.origin)]}, {"mouth": [body, Transform3D(Basis().scaled(Vector3.ONE * 1.2), Vector3(e[0], e[1] + .3, e[2] - .06))]}]
	all.shuffle(); var n := 0
	for r: Dictionary in all:
		if n >= 2: break
		if r.keys().any(func(k: String) -> bool: return g.has(k) or g.has("face") and k[0] == "e" or g.has("e0") and k == "face"): continue
		if not r.keys().any(func(k: String) -> bool: return _home.any(func(q: Dictionary) -> bool: return q.k == k)) or r.has("e0") and eyes.size() < 2: continue
		g.merge(r); n += 1
	return g

func _loose(n: Node3D) -> void: var t := global_transform.affine_inverse() * n.global_transform; n.get_parent().remove_child(n); add_child(n); n.transform = t
func _pieces(dt: float) -> void:
	var old := _bt; _bt += dt
	for b: Dictionary in _bits:
		var n: Node3D = b.h.n
		if b.st == 0:                        # flying
			b.v.y -= 17 * dt; n.position += b.v * dt; n.rotation += b.w * dt
			if n.position.y < .12 and b.v.y < 0: n.position.y = .12; b.v *= Vector3(.6, -.45, .6); b.w *= .6
			if _bt > .62: b.st = 1; b.from = n.transform
		elif b.st in [1, 3]:                 # snapping on
			var k := clampf((_bt - (.62 if b.st == 1 else _bfix)) / .24, 0, 1); var a: Array = b.to if b.st == 1 else [b.h.p, b.h.t]
			var t: Transform3D = global_transform.affine_inverse() * a[0].global_transform * a[1]; var f: Transform3D = b.from; n.transform = Transform3D(Basis(f.basis.x.lerp(t.basis.x, k), f.basis.y.lerp(t.basis.y, k), f.basis.z.lerp(t.basis.z, k)), f.origin.lerp(t.origin, k) + Vector3.UP * sin(k * PI) * .4)
			if k >= 1: remove_child(n); a[0].add_child(n); n.transform = a[1]; b.st += 1
		elif b.st == 2 and _bt > _bfix: _loose(n); b.from = n.transform; b.st = 3
	if old < .86 and _bt >= .86: _sv = 4; Sfx.play("pop", .8, -8)
	if old < _bfix - .7 and _bt >= _bfix - .7: act("notice")
	if old < _bfix + .25 and _bt >= _bfix + .25: _sv = 6; Sfx.play("pop", 1.3, -8)
	if _bits.all(func(b: Dictionary) -> bool: return b.st == 4): _bits.clear()

# ---------------------------------------------------------------- movement
func _process(dt: float) -> void:
	if mood != _wasm:
		_wasm = mood
		if mood == "cheer" or mood == "dance": voice("yay", -7, .8)
		elif mood == "scared": voice("fall", -14, .3)
	if not is_visible_in_tree(): return
	dt = minf(dt, .05); _at += dt; _cool -= dt
	var flat := Vector3(vel.x, 0, vel.z); var sp := flat.length(); var turn := -global_rotation.y; var gs := maxf(.01, global_basis.get_scale().x)
	var loc := flat.rotated(Vector3.UP, turn) / gs; var acc := ((vel - _pv).rotated(Vector3.UP, turn) / dt).limit_length(90); _pv = vel
	_ph += dt * (4.0 + sp * 1.75) * (1.0 if sp > .3 else .45)
	if _hard > 0: _hard -= dt; if _hard <= 0 and _cool <= 0 and vel.length() > 10.5: shatter()
	var k := clampf(sp / 6.0, 0, 1); var t := Time.get_ticks_msec() / 1000.0
	_sv += (-_sq * 260 - _sv * 13) * dt; _sq = clampf(_sq + _sv * dt, -.45, .5)
	var want := Vector2(clampf(loc.z * .04, -.38, .38), clampf(-loc.x * .04, -.38, .38)); _tv += ((want - _tilt) * 150 - _tv * 8.5) * dt; _tilt = (_tilt + _tv * dt).limit_length(.8)
	var by := absf(sin(_ph)) * .15 * k + sin(_ph) * .022 * (1 - k); var rot := Vector3(_tilt.x, sin(_ph) * .14 * k, _tilt.y + sin(_ph) * .12 * k)
	var dir := loc.normalized() if sp > .3 else Vector3.ZERO; var w: float = _b.w; var up := 0.0      # up: hands point upwards
	var H: Array = [Vector3.ZERO, Vector3.ZERO]; var F: Array = [Vector3.ZERO, Vector3.ZERO]
	for i in 2:
		var s := 1.0 if i else -1.0; var ph := _ph + i * PI
		H[i] = Vector3(s * w, .8 + by + sin(t * 2.1 + i) * .02, .1) + dir * sin(ph + PI) * .36 * k + Vector3(0, absf(sin(ph)) * .14 * k, 0)
		F[i] = Vector3(s * .22, .1, 0) + dir * cos(ph) * .36 * k + Vector3(0, maxf(0, -sin(ph)) * .28 * k, 0)
		if air: F[i] = Vector3(s * .26, .2 + (.14 if i else 0.0) + sin(t * 17 + i * PI) * .05, -.12); H[i] += Vector3(s * .12, .5 + sin(t * 21 + i * 2) * .1, 0); up = .8
	match mood:
		"cheer", "dance": var c := _cheer(t, H, F, w); by = c[0]; rot += c[1]; up = c[2]
		"sad": rot.x = .3; for i in 2: H[i] = Vector3((i * 2 - 1) * w * .75, .42, .22)
		"carry": up = 1.0; for i in 2: H[i] = Vector3((i * 2 - 1) * .42, 1.95, .1)
		"stun": rot += Vector3(cos(t * 9) * .12, 0, sin(t * 9) * .2); for i in 2: H[i] = Vector3((i * 2 - 1) * (w + .08), 1.0 + sin(t * 13 + i * 2) * .22, .1)
		"aim": for i in 2: H[i] = Vector3(.3 - i * .1, .95, .55 + i * .22)
		"sit": for i in 2: F[i] = Vector3((i * 2 - 1) * .25, .3, .45); H[i] = Vector3((i * 2 - 1) * .35, .8, .45)
		"wave": up = 1.0; H[1] = Vector3(w + .05 + sin(t * 11) * .16, 1.62, .1)
		"scared": up = 1.0; rot.z += sin(t * 45) * .035; for i in 2: H[i] = Vector3((i * 2 - 1) * .3, .72 + sin(t * 40 + i) * .02, .5)
		"sleep": rot += Vector3(.22 + sin(t * 1.4) * .06, 0, .12); by -= .04
	var a := _at
	match _act:
		"punch": if a < .28: H[1] = H[1].lerp(Vector3(.12, 1.0, 1.25), sin(a / .28 * PI)); rot.y -= sin(a / .28 * PI) * .5
		"throw": if a < .3: rot.x += sin(a / .3 * PI) * .3; for i in 2: H[i] = H[i].lerp(Vector3((i * 2 - 1) * .3, 1.2, 1.0), sin(a / .3 * PI))
		"wave": if a < 1.6: up = 1.0; H[1] = Vector3(w + .05 + sin(a * 13) * .18, 1.6, .15); rot.z -= .1
		"scratch": if a < 1.5: H[0] = Vector3(-.3 + sin(a * 24) * .05, _b.h[1] + .05 + cos(a * 24) * .04, .1); rot.z += .16
		"shrug": if a < 1.0: up = .7; by += sin(a * PI) * .06; for i in 2: H[i] = Vector3((i * 2 - 1) * (w + .14), .8 + sin(a * PI) * .35, .25)
		"hop": if a < .5: by += sin(a / .5 * PI) * .55; for i in 2: F[i].y += sin(a / .5 * PI) * .5
		"yawn": if a < 1.8: rot.x -= sin(a / 1.8 * PI) * .3; up = 1.0; for i in 2: H[i] = H[i].lerp(Vector3((i * 2 - 1) * .5, 1.75, -.1), sin(a / 1.8 * PI))
		"sneeze":
			if a < .7: rot.x -= a * .5
			elif a < 1.2: rot.x += .75 * (1.2 - a) / .5; if a - dt < .7: _sv = 5; Sfx.play("pop", .6, -14)
		"trip":
			if a < 2.1:                      # flat on the face, thinks about it, gets up
				var q := minf(a / .22, 1.0) if a < 1.5 else maxf(0, 1 - (a - 1.5) / .3); rot.x += q * 1.45; by += q * .22; for i in 2: H[i] = H[i].lerp(Vector3((i * 2 - 1) * .75, .12, .9), q); F[i] = F[i].lerp(Vector3((i * 2 - 1) * .24, .35 + (sin(a * 9 + i * PI) * .16 if a > .4 else 0.0), -.3), q)
				if a - dt < .22 and a >= .22: _sv = -5
		"notice": if a < .7: rot.z += sin(a * 60) * .07; by += .05; up = 1.0; for i in 2: H[i] = Vector3((i * 2 - 1) * .38, 1.5, .3)
		"break":
			var q := clampf(a / .62, 0, 1); rot.x += sin(q * PI) * 1.2; rot.z += q * TAU * (1 if id % 2 else -1); by += absf(sin(q * TAU)) * .35 * (1 - q)
	var z := 1 - _sq * .5; body.position = Vector3(0, by, 0) if rot.x < 1.0 else Vector3(0, by, -.2); body.rotation = rot; body.scale = Vector3(z, 1 + _sq, z)
	var r1 := 1 - exp(-26 * dt); var r2 := 1 - exp(-30 * dt); var hx := _hr * (1 - up) + (1.2 if _act == "punch" and _at < .28 else 0.0)
	for i in 2:
		hands[i].position = hands[i].position.lerp(H[i], r1); feet[i].position = feet[i].position.lerp(F[i], r2)
		if not simple: hands[i].rotation = Vector3(lerpf(hands[i].rotation.x, hx - dir.z * sin(_ph + i * PI + PI) * .6 * k, r1), 0, (1 - i * 2) * .25 * up); feet[i].rotation.x = lerpf(feet[i].rotation.x, (cos(_ph + i * PI) * -.45 * k if not air else .5) + (.3 if mood == "sit" else 0.0) * -1, r2)
	if simple: return
	if _bits: _pieces(dt)
	if lively: _fidget(dt, sp)
	_faces(dt, acc, sp)
	if _spin: _spin.rotation += (Vector3.UP if _spin != _back else Vector3.BACK) * dt * (2.0 + sp * 2.5 + (14 if air else 0))
	for i in _flap.size(): _flap[i].rotation.y = (sin(t * (22 if air else 3 + sp)) * (.5 if air else .22) + .15) * (1 if i else -1)
	if _back and not _flap and _spin != _back and not _bits: _back.rotation.x = lerpf(_back.rotation.x, clampf(loc.z * .07, -.2, .55) if Look.id("back", look.back) in ["cape", "tag", "balloon"] else 0.0, 1 - exp(-7 * dt))

func _cheer(t: float, H: Array, F: Array, w: float) -> Array:      # victory dances: height, turn, hands up?
	var y := 0.0; var r := Vector3.ZERO; var up := 1.0; var b := t * 7.0
	match Look.id("cheer", look.get("cheer", 0)):
		"spin": r.y = fmod(t * 9, TAU); y = .08 + absf(sin(b)) * .12; for i in 2: H[i] = Vector3((i * 2 - 1) * (w + .15), 1.15 + .2 * sin(b), 0)
		"disco": var o := int(b / PI) % 2; r.z = sin(b) * .2; r.y = sin(b) * .3; H[1 if o else 0] = Vector3((o * 2 - 1) * (w + .1), 1.85, .1); H[0 if o else 1] = Vector3((1 - o * 2) * .4, .6, .35); F[o].y += .14
		"flex": y = absf(sin(b * .5)) * .05; r.y = sin(b * .25) * .5; for i in 2: H[i] = Vector3((i * 2 - 1) * (w - .02 + .06 * sin(b)), 1.35 + .05 * sin(b), .12)
		"robot": var q := floorf(b / 1.6); r.y = sin(q * 2.4) * .6; r.z = cos(q * 1.7) * .15; up = .3; for i in 2: H[i] = Vector3((i * 2 - 1) * w, .8 + (.55 if int(q + i) % 2 else 0.0), .35)
		"bang": r.x = .25 + sin(b * 1.7) * .5; up = .9; for i in 2: H[i] = Vector3((i * 2 - 1) * w, 1.5 + sin(b * 1.7) * .25, .25)
		"hands":
			var q := clampf(sin(b * .28) * 3, 0, 1); r.x = q * PI; y = q * 1.95 + absf(sin(b)) * .04; up = 1 - q
			for i in 2: H[i] = H[i].lerp(Vector3((i * 2 - 1) * .5, .14, 0), q); F[i] = F[i].lerp(Vector3((i * 2 - 1) * .24, 1.95 + sin(b * 1.5 + i * PI) * .15, 0), q)
		"floss": var s := sin(b * 1.3); r.z = -s * .22; up = 0; for i in 2: H[i] = Vector3(s * .75 + (i - .5) * .3, .62, .35 * signf(cos(b * .65)))
		"guitar": r.z = .12; r.x = sin(b * 1.5) * .22 - .1; up = .3; H[0] = Vector3(-.12, .62 + sin(b * 3) * .16, .55); H[1] = Vector3(w + .12, 1.15, .4); F[1].y += absf(sin(b * .75)) * .2
		"bow": var q := clampf(sin(b * .35) * 2, 0, 1); r.x = q * 1.0; up = 1 - q; H[0] = Vector3(-w, .8, .1).lerp(Vector3(.1, .75, .5), q); H[1] = Vector3(w, 1.7, 0).lerp(Vector3(w + .15, .9, -.3), q)
		_: y = absf(sin(b * .8)) * .5; for i in 2: H[i] = Vector3((i * 2 - 1) * .55, 1.75 + sin(b + i) * .12, 0) + Vector3.UP * y * .4; F[i].y += y
	return [y, r, up]

func _faces(dt: float, acc: Vector3, sp: float) -> void:       # eyes with loose pupils, mouth by mood
	_blink -= dt
	if _blink < -.12: _blink = randf_range(1.5, 4.5)
	var shut := _blink < 0 or mood == "sleep"; var big := .55 if _act in ["hurt", "notice", "trip"] and _at < .7 or mood == "scared" else 1.25 if mood == "cheer" else 1.0; _ps = lerpf(_ps, big, 1 - exp(-14 * dt))
	var wide := 1.18 if _act in ["hurt", "notice"] and _at < .7 else 1.0
	_gt -= dt
	if _gt < 0: _gt = randf_range(.6, 2.8); _gz = Vector2(randf_range(-.4, .4), randf_range(-.25, .22)) if randf() < .7 else Vector2.ZERO
	var g := _gz if sp < 1 else Vector2(0, .05)
	if gaze is Vector3: var l: Vector3 = to_local(gaze) - Vector3(0, _b.e[1], 0); g = Vector2(clampf(atan2(l.x, maxf(.2, l.z)), -.55, .55), clampf(atan2(l.y, Vector2(l.x, l.z).length()), -.45, .45))
	if mood == "sad": g.y = -.4
	var push := Vector2(-acc.x - _tv.y * 3, -acc.y * .5 - _sv * 5 + acc.z * .3 - 5) * .16
	for i in _pup.size():
		var p: Array = _pup[i]; var v: Vector2 = p[2] + ((g - p[1]) * p[3] - p[2] * 5.0 + push * 5) * dt
		if _act == "break" and _at < .7: v += Vector2(cos(_at * 30 + i), sin(_at * 30 + i)) * 60 * dt
		var o: Vector2 = p[1] + v * dt; var m := .62
		if o.length() > m: var n := o.normalized(); o = n * m; if v.dot(n) > 0: v -= n * v.dot(n) * 1.55
		p[1] = o; p[2] = v; p[0].rotation = Vector3(-o.y, o.x, 0); p[0].scale = Vector3(_ps, _ps, 1)
		var s: Vector3 = _er[i]; eyes[i].scale = s * Vector3(wide, .1 if shut and mood != "stun" else wide, 1)
	var want := "stun" if mood == "stun" else "oh" if _act in ["hurt", "notice", "yawn", "sneeze"] and _at < 1.2 else "grin" if mood in ["cheer", "dance"] else "frown" if mood in ["sad", "scared"] else ""
	if want != _wear:
		if (want == "stun") != (_wear == "stun"):
			for i in _pup.size():
				var q: MeshInstance3D = _pup[i][0]
				if want == "stun": q.set_meta("m", q.mesh); q.mesh = mesh("faces/e_p_cross")
				else: q.mesh = q.get_meta("m")
		_wear = want
		if _mouth: var mk: String = Look.id("mouth", look.mouth); _mouth.mesh = mesh("faces/m_" + (mk if want == "" or mk == "stache" else "wobbly" if want == "stun" else want))

func _fidget(dt: float, sp: float) -> void:
	_next -= dt
	if sp > .3 or mood or _bits: _next = maxf(_next, 1.5); return
	if _next < 0: _next = randf_range(2.5, 8.0); act(["scratch", "wave", "hop", "yawn", "sneeze", "shrug", "scratch", "hop", "trip"].pick_random() if randf() < .97 else "break")
