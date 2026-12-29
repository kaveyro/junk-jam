extends Node3D
# The stove, the spells and the shop as everybody sees them. Reads only K and S of the module.
const S_ := preload("res://modules/mages/spells.gd")
const T := S_.T
const PLATE := "shader_type spatial; uniform float safe = 8.0; uniform float next = 7.0; uniform float warn = 0.0; uniform float rim = 11.0; varying vec2 w;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.7, 78.2))) * 43758.5); }
float no(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { w = VERTEX.xz; }
void fragment() { float r = length(w); float n = no(mat2(vec2(.8, .6), vec2(-.6, .8)) * w * .9 + vec2(TIME * .5, -TIME * .35)) * .65 + no(w * 2.1 - vec2(TIME * .8, 0.0)) * .35; float a = atan(w.y, w.x);
 float g = abs(fract(r / .62) - .5) * 2.0; float groove = smoothstep(.0, .3, g); float hot = smoothstep(safe - .05, safe + .05, r + (n - .5) * .16);
 vec3 iron = mix(vec3(.10, .095, .12), vec3(.225, .215, .26), groove) * (.92 + .1 * no(vec2(r * 14.0, a * 3.0))) + vec3(.05) * pow(max(0.0, cos(a * 2.0 + 1.0)), 12.0) * groove;
 float coil = smoothstep(.05, .75, g); vec3 lava = mix(vec3(.42, .03, .02), mix(vec3(.93, .2, .03), vec3(1.0, .56, .1), n), coil); lava = mix(lava, vec3(1.0, .72, .22), smoothstep(.55, .85, n) * coil * .55) * .86;
 float line = smoothstep(.16, .0, abs(r - safe)) * step(.2, safe); float soon = step(next, r) * step(r, safe) * warn * (.45 + .55 * sin(TIME * 17.0)) * (.35 + .65 * coil);
 iron = mix(iron, vec3(.95, .25, .05), max(soon, 0.0)); ALBEDO = mix(iron, vec3(0.0), hot); EMISSION = lava * hot * (.9 + .25 * n) + vec3(1.0, .75, .3) * line * .8 + vec3(.8, .16, .03) * max(soon, 0.0); ROUGHNESS = .45; METALLIC = .1; SPECULAR = .4 * (1.0 - hot); }"
const SWIRL := "shader_type spatial; render_mode unshaded, shadows_disabled, cull_disabled; uniform float k = 1.0; void fragment() { vec2 p = UV * 2.0 - 1.0; float r = length(p); float a = atan(p.y, p.x); float s = sin(a * 3.0 + 9.0 * log(r + .06) + TIME * 11.0); ALBEDO = mix(vec3(.16, .08, .42), vec3(.62, .55, 1.0), smoothstep(.1, .7, s)) * smoothstep(.0, .3, r); ALPHA = smoothstep(1.0, .72, r) * (.35 + .55 * smoothstep(-.2, .6, s) + .6 * smoothstep(.35, .1, r)) * k; }"
const Junk := preload("res://kits/junk.gd")
var j: RefCounted
var m: Arena
var plate: ShaderMaterial
var bars := {}; var lag := {}; var arrows := {}; var lids := {}; var flames := {}; var skates := {}; var hats := {}
var shot := {}; var well := {}; var iron := {}; var pils: Array = []; var pil_key := ""
var ui: CanvasLayer; var shop: Control; var rows := {}; var texts := {}; var dones := {}; var clock: Label
var zoom := 14.0
var mid := Vector3.ZERO

func start() -> void:
	var dark: bool = m.knob.has("dark"); var R: float = m.K.R; var rim: float = R + 3.4
	Make.world(self, Color("#8a4a3a"), Color("#f0c98a"), dark, Color("#fff1d6"), Vector3(-58, -35, 0), -9.0); m.camera(Vector3(0, 24, 14), Vector3.ZERO, 40)
	stove(rim, dark)
	for i in m.ids: dress(i, dark)
	keep()

func stove(rim: float, dark: bool) -> void:
	j = Junk.new(); var cream := Color("#ead9b4"); var chrome := Make.mat(Color("#cfd4d6"), .2, 0, .55)
	B(Vector3(74, 2, 44), cream, Vector3(0, -1.32, 0), .5, .35); plate = ShaderMaterial.new(); plate.shader = Brawl.shader("plate", PLATE); plate.set_shader_parameter("rim", rim)
	Make.add(self, Make.tube(rim, rim, .5, 72), plate, Vector3(0, -.25, 0)); P(Make.ring(rim - .12, rim + .75), chrome, Vector3(0, .0, 0), Vector3(1, .85, 1))
	for x: float in [-1.0, 1.0]:                                     # the neighbours on the stove
		for z: float in [-15.5, 11.5]:
			var c := Vector3(x * (rim + 9.5), -.3, z); P(Make.tube(5.6, 5.6, .4, 48), Make.mat(Color("#2a2730"), .5), c); P(Make.ring(5.5, 6.1), chrome, c + Vector3.UP * .15, Vector3(1, .6, 1))
			for q: float in [2.0, 3.6]: P(Make.ring(q, q + .25), Make.mat(Color("#45404c"), .6), c + Vector3.UP * .2, Vector3(1, .3, 1))
	var pot := Vector3(-rim - 9.5, 0, -15.5); var red := Make.mat(Color("#d8452f")); P(Make.tube(4.6, 4.3, 5, 40), red, pot + Vector3.UP * 2.4); P(Make.ring(4.4, 4.9), Make.mat(cream), pot + Vector3.UP * 4.9); P(Make.tube(4.4, 4.4, .1, 40), Make.mat(Color("#e8842c"), .3), pot + Vector3.UP * 4.5)
	for k in 6: P(Make.ball(.7), Make.mat([Color("#f2a13a"), Color("#7fae3f"), Color("#f6e3b0")][k % 3]), pot + Vector3(cos(k * 2.1) * 2.6, 4.45, sin(k * 2.1) * 2.6), Vector3(1, .5, 1))
	var ket := Vector3(rim + 9.5, 0, -15.0); P(Make.ball(4.2), Make.mat(UI.TEAL), ket + Vector3.UP * 2.6, Vector3(1, .8, 1)); P(Make.ball(.8), Make.mat(UI.DARK), ket + Vector3.UP * 6.3); P(Make.tube(.45, .9, 4.0), Make.mat(UI.TEAL), ket + Vector3(-4.2, 4.0, 0), Vector3.ONE, Vector3(0, 0, .8)); P(Make.ring(2.6, 3.2), Make.mat(UI.DARK), ket + Vector3.UP * 5.4, Vector3.ONE, Vector3(PI / 2, 0, 0))
	var pan := Vector3(rim + 9.5, .2, 11.5); P(Make.tube(5.0, 4.4, 1.1, 40), Make.mat(Color("#3c3a44"), .4), pan + Vector3.UP * .5); P(Make.tube(4.6, 4.6, .1, 40), Make.mat(Color("#24222a"), .3), pan + Vector3.UP * 1.05); P(Make.ball(2.6), Make.mat(Color("#fffaf0")), pan + Vector3(.3, 1.1, 0), Vector3(1.2, .12, 1)); P(Make.ball(1.1), Make.mat(Color("#ffb52a"), .25), pan + Vector3(.5, 1.3, 0), Vector3(1, .6, 1)); P(Make.pill(.7, 9), Make.mat(Color("#8a4e2b"), .5), pan + Vector3(7.5, .9, 3.4), Vector3.ONE, Vector3(0, -.42, PI / 2))
	for k in 5: P(Make.tube(1.25, 1.45, 1.0), Make.mat([UI.ORANGE, UI.GOLD, UI.TEAL][k % 3]), Vector3((k - 2) * 4.2, .1, rim + 6.6)); B(Vector3(.35, .35, 2.4), cream, Vector3((k - 2) * 4.2, .7, rim + 6.6), .1)
	for k in 26: B(Vector3(5.6, 5.6, .5), [Color("#d9713f"), Color("#efdfb8"), Color("#e2a04a")][(k * 2 + k / 13) % 3], Vector3((k % 13 - 6) * 5.8, 2.6 + (k / 13) * 5.8, -22), .12, .3)
	for x: float in [-1.0, 1.0]: var s := Vector3(x * (rim + 3.4), 0, -rim * .75); P(Make.tube(.75, 1.05, 2.8), Make.mat(cream.lightened(.4) if x < 0 else Color("#5c3420")), s + Vector3.UP * 1.1); P(Make.ball(.8), chrome, s + Vector3.UP * 2.6, Vector3(1, .8, 1))
	for k in 9: var p := Vector2.from_angle(k * 1.9) * (rim + 2.2 + k % 3); P(Make.ball(.28), Make.mat([Color("#5fae3f"), Color("#e8842c"), Color("#5c3420")][k % 3]), Vector3(p.x, -.15, p.y))
	j.bake(self)
	if dark: var l := OmniLight3D.new(); l.position.y = 5; l.omni_range = rim * 2; l.light_color = Color("#ff7a30"); l.light_energy = .8; add_child(l)

func P(mesh: Mesh, mt: StandardMaterial3D, pos := Vector3.ZERO, sc := Vector3.ONE, rot := Vector3.ZERO) -> void: j.part(mesh, mt.albedo_color, pos, sc, rot)      # everything that never moves becomes one mesh
func B(size: Vector3, c: Color, pos := Vector3.ZERO, r := .08, _rough := .45) -> void: j.box(size, c, pos, Vector3.ZERO, r)

func dress(i: int, dark: bool) -> void:           # hat, health, aim arrow, lid, flames
	if not m.figs.has(i): var f0 := Fig.of(i); f0.scale = Vector3.ONE * 1.12 * m.kn("size"); f0.set_dark(dark); m.add_child(f0); m.figs[i] = f0; f0.position = m.S.p[i][0]
	var f: Fig = m.figs[i]; var c := Game.me.color(i); var h := Node3D.new(); if f.get("_hat"): f._hat.visible = false
	h.position = Vector3(0, f.top - .12, -.12); h.rotation = Vector3(-.34, 0, .1); f.body.add_child(h); hats[i] = h; var hm := Make.mat(c.darkened(.45), .7); var gold := Make.mat(Color("#ffd95a"), .3, .5)
	Make.add(h, Make.tube(.53, .57, .07), hm); Make.add(h, Make.tube(.2, .4, .5), hm, Vector3(0, .26, 0)); Make.add(h, Make.tube(.02, .2, .5), hm, Vector3(.07, .7, -.04), Vector3.ONE, Vector3(-.2, 0, -.32)); Make.add(h, Make.ring(.36, .44), gold, Vector3(0, .08, 0)); Make.add(h, Make.ball(.085), gold, Vector3(.17, .95, -.09))
	if f.tag: f.tag.position.y = 4.2
	bars[i] = Brawl.bar(f, 2.86); lag[i] = 1.0
	var a := MeshInstance3D.new(); a.mesh = arrow(); a.material_override = Brawl.soft(Color(c.lightened(.2), .9)); a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(a); arrows[i] = a
	var l := Node3D.new(); f.add_child(l); lids[i] = l; var gl := Brawl.soft(Color(.85, .93, 1, .34)); Make.add(l, Make.ball(1.12), gl, Vector3(0, .85, 0), Vector3(1, 1.05, 1)); Make.add(l, Make.ring(1.05, 1.2), Make.mat(Color("#e8eef2"), .2, .4), Vector3(0, .25, 0), Vector3(1, .7, 1)); Make.add(l, Make.ball(.2), Make.mat(Color("#2b1d18")), Vector3(0, 2.1, 0)); l.visible = false
	flames[i] = Brawl.smoke(f, Color("#ff9a2a"), 9, .42, .24, -5); flames[i].emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; flames[i].emission_sphere_radius = .45; flames[i].emitting = false
	var s := Node3D.new(); f.add_child(s); skates[i] = s; Make.box(s, Vector3(.8, .16, 1.3), Color("#ff5fa2"), Vector3(0, .02, 0), .06); s.visible = false; for q in 4: Make.add(s, Make.ball(.16), Make.mat(Color("#fff4dc")), Vector3([-.3, .3][q % 2], -.08, [-.45, .45][q / 2]))

static func arrow() -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-.34, 0, 0), Vector3(.34, 0, 0), Vector3(0, 0, .5)]); a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP]); var x := ArrayMesh.new(); x.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return x

# ---------------------------------------------------------------- every frame
func show_all(dt: float) -> void:
	var K := m.K; var S := m.S; if not S.has("q"): return
	m.show_figs(dt); plate.set_shader_parameter("safe", lerpf(plate.get_shader_parameter("safe") if plate.get_shader_parameter("safe") else 9.0, S.R, 1 - exp(-12 * dt))); plate.set_shader_parameter("next", S.N); plate.set_shader_parameter("warn", S.W)
	var far: float = maxf(3.5, S.R); var fight: bool = K.ph in ["fight", "won", "ready"]; var mc := Vector3.ZERO; var cnt := 0
	for i in m.ids:
		var f: Fig = m.figs[i]; var q: PackedInt32Array = S.q[i]; var on: bool = S.p[i][2] & Arena.ALIVE; var o: Array = K.own[i]; var b: ShaderMaterial = bars[i]; var hp: float = q[0] / (100.0 + 25 * o[5])
		lag[i] = maxf(hp, lag[i] - dt * .45) if hp <= lag[i] else hp; f.visible = true; var sz: float = (1.12 if on else .7) * m.kn("size"); f.scale = f.scale.lerp(Vector3.ONE * sz, 1 - exp(-8 * dt)); if f.tag: f.tag.visible = on
		if on: far = maxf(far, Vector2(S.p[i][0].x, S.p[i][0].z).length()); mc += S.p[i][0]; cnt += 1
		b.set_shader_parameter("hp", hp if on else -1.0); b.set_shader_parameter("lag", lag[i]); b.set_shader_parameter("cd", Vector3(q[1], q[2], q[3]) / 100.0 if on else Vector3(q[1] / 100.0, 1, 1)); b.set_shader_parameter("own", Vector3(1, 1, 1 if o[3] >= 0 else 0) if on else Vector3(1, 0, 0))
		var a: Node3D = arrows[i]; a.visible = on and fight; a.position = f.position * Vector3(1, 0, 1) + Vector3(sin(f.rotation.y), 0, cos(f.rotation.y)) * 1.05 * m.kn("size") + Vector3.UP * .06; a.rotation.y = f.rotation.y
		flames[i].emitting = q[4] & 1; lids[i].visible = q[4] & 2; lids[i].rotation.y += dt * 5; skates[i].visible = q[4] & 4
		if q[4] & 1: f.position.y += absf(sin(m.time * 15 + i)) * .16              # hot feet
		if S.p[i][2] & Arena.STUN and f.vel.length() > 4: f.rotation.x = lerpf(f.rotation.x, -.55, 1 - exp(-14 * dt))
		else: f.rotation.x = lerpf(f.rotation.x, 0, 1 - exp(-9 * dt))
	var k := 1 - exp(-20 * dt); m.sync(shot, S.s, make_shot)
	for s in S.s:
		var x: Node3D = shot[s[0]]; var to := Vector3(s[2].x, .85, s[2].y); x.position = x.position.lerp(to + Vector3(s[3].x, 0, s[3].y) * .02, k); var yaw := atan2(s[3].x, s[3].y); var spin: Node3D = x.get_child(0)
		match s[1]:
			S_.HANGER: spin.rotation.y += dt * 19
			S_.BALL: spin.rotation.x += dt * 14; x.rotation.y = yaw; x.position.y = .5 + absf(sin(m.time * 11 + s[0])) * .7
			S_.SOCK: x.rotation.y = lerp_angle(x.rotation.y, yaw, k); spin.rotation.z = sin(m.time * 12) * .35; spin.position.y = sin(m.time * 9) * .12
			S_.PLUNGER: x.rotation.y = yaw; var rope: Node3D = x.get_child(1); var d: Vector3 = m.figs[s[4]].position + Vector3.UP * .85 - x.position; rope.global_position = x.position + d / 2; rope.scale = Vector3(1, maxf(.1, d.length()), 1); if d.length() > .1: rope.global_basis = Basis(Quaternion(Vector3.UP, d.normalized())).scaled_local(Vector3(1, d.length(), 1))
			_: spin.rotation.y += dt * 8
	m.sync(well, S.w, make_well); for w in S.w: var x: MeshInstance3D = well[w[0]]; x.material_override.set_shader_parameter("k", clampf(w[2] * 2.5, 0, 1)); x.scale = x.scale.lerp(Vector3.ONE, 1 - exp(-10 * dt))
	m.sync(iron, S.i, make_iron)
	for w in S.i: var x: Node3D = iron[w[0]]; x.get_child(0).position.y = maxf(.6, w[2] * 17); x.get_child(1).scale = Vector3.ONE * (1.0 - w[2] * .55); x.get_child(2).scale = Vector3(1, .3, 1) * (1.0 + .05 * sin(m.time * 20))
	# camera: closer the smaller the plate gets
	var want := clampf((far + 1.9) * 2.1, 13.5, 40.0); zoom = lerpf(zoom, want, 1 - exp(-2.2 * dt)); mid = mid.lerp((mc / cnt * .3 if cnt else Vector3.ZERO), 1 - exp(-2 * dt))
	var a := deg_to_rad(54); var c := mid + Vector3(0, .6, -zoom * .05); m._home = Transform3D(Basis(), c + Vector3(0, sin(a), cos(a)) * zoom).looking_at(c)
	if shop: shop.visible = K.ph == "shop"; if K.ph == "shop": shop_view()

# ---------------------------------------------------------------- spells as things
func make_shot(s: Array) -> Node3D:
	var x := Node3D.new(); add_child(x); x.position = Vector3(s[2].x, .85, s[2].y); var b := Node3D.new(); x.add_child(b); var c: Color = T[s[1]].col; var z: float = lerpf(1, m.kn("size"), .5); b.scale = Vector3.ONE * z
	match s[1]:
		S_.FIRE: Make.add(b, Make.ball(.36), Make.mat(Color("#ffcf4a"), .3, 1.6)); Make.add(b, Make.ball(.5), Brawl.soft(Color(1, .42, .08, .55))); Brawl.smoke(x, Color(1, .45, .1, .85), 16, .38, .34 * z)
		S_.PEA: Make.add(b, Make.ball(.24), Make.mat(c))
		S_.SWAP: Make.add(b, Make.tube(.2, .28, .55), Make.mat(Color("#d9a566")), Vector3.ZERO, Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(b, Make.ring(.42, .54), Make.mat(c, .3, 1.4)); Brawl.smoke(x, Color(c, .7), 10, .3, .2)
		S_.SOCK:
			x.rotation.y = atan2(s[3].x, s[3].y); var w := Make.mat(c, .8); Make.add(b, Make.pill(.27, .95), w, Vector3(0, .3, -.2), Vector3.ONE, Vector3(-.35, 0, 0)); Make.add(b, Make.pill(.27, .9), w, Vector3(0, -.05, .15), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(b, Make.ball(.28), Make.mat(Color("#ee4b3a"), .8), Vector3(0, -.05, .5))
			for q in 2: Make.add(b, Make.tube(.29, .29, .1), Make.mat([Color("#ee4b3a"), Color("#2f7fe0")][q], .8), Vector3(0, .5 - q * .18, -.27 + q * .06), Vector3.ONE, Vector3(-.35, 0, 0)); Make.add(b, Make.ball(.09), Make.mat(UI.DARK), Vector3([-.13, .13][q], .2, .42))
			Brawl.smoke(x, Color(.65, .85, .3, .5), 8, .6, .22)
		S_.HANGER: for q in 3: Make.add(b, Make.pill(.09, [1.5, .95, .95][q]), Make.mat(c), [Vector3(0, 0, -.25), Vector3(-.37, 0, .06), Vector3(.37, 0, .06)][q], Vector3.ONE, [Vector3(0, 0, PI / 2), Vector3(0, .72, PI / 2), Vector3(0, -.72, PI / 2)][q]); 
		S_.DRAIN: Make.add(b, Make.ball(.4), Make.mat(Color("#2a1a66"), .2, .6)); Make.add(b, Make.ring(.42, .58), Make.mat(c.lightened(.3), .3, 1.2)); Brawl.smoke(x, Color(c, .7), 10, .4, .22)
		S_.BALL: Make.add(b, Make.ball(.42), Make.mat(c, .2, .35)); Make.add(b, Make.ring(.36, .47), Make.mat(Color("#fff4dc")), Vector3.ZERO, Vector3.ONE, Vector3(0, 0, PI / 2)); Brawl.smoke(x, Color(c, .55), 9, .3, .25)
		S_.PLUNGER: Make.add(b, Make.tube(.2, .45, .4), Make.mat(c), Vector3(0, 0, .2), Vector3.ONE, Vector3(-PI / 2, 0, 0)); Make.add(b, Make.pill(.07, 1.0), Make.mat(Color("#d99a56")), Vector3(0, 0, -.4), Vector3.ONE, Vector3(PI / 2, 0, 0)); var rope := Make.add(x, Make.tube(.05, .05, 1.0, 6), Make.mat(Color("#f4ead0"))); rope.top_level = true
		_: Make.add(b, Make.ball(.3), Make.mat(c))
	return x
func make_well(w: Array) -> Node3D: var q := QuadMesh.new(); q.size = Vector2(9.4, 9.4); q.orientation = PlaneMesh.FACE_Y; var mt := ShaderMaterial.new(); mt.shader = Brawl.shader("swirl", SWIRL); var x := Make.add(self, q, mt, Vector3(w[1].x, .07, w[1].y), Vector3.ONE * .1); x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return x
func make_iron(w: Array) -> Node3D:
	var x := Node3D.new(); add_child(x); x.position = Vector3(w[1].x, 0, w[1].y); var r := 2.35 * lerpf(1, m.kn("size"), .5); var b := Node3D.new(); x.add_child(b); Make.box(b, Vector3(1.5, .35, 2.4), Color("#cfd4d6"), Vector3.ZERO, .15, .2); Make.box(b, Vector3(1.3, .7, 2.0), Color("#3f7fe0"), Vector3(0, .5, -.1), .3); Make.add(b, Make.pill(.18, 1.7), Make.mat(UI.DARK), Vector3(0, 1.35, -.1), Vector3.ONE, Vector3(PI / 2, 0, 0)); b.position.y = 16
	var d := Make.add(x, Make.tube(r, r, .02, 40), Brawl.soft(Color(.35, .65, 1, .42)), Vector3(0, .05, 0)); d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; Make.add(x, Make.ring(r - .16, r), Make.mat(Color("#8fc4ff"), .3, 1.2), Vector3(0, .06, 0), Vector3(1, .3, 1)); return x

func effect(f: String, a: Array) -> void:
	match f:
		"hit": var fig: Fig = m.figs.get(a[0]); if fig: FX.burst(m, fig.position + Vector3.UP, Color("#ffd34a"), int(clampf(a[2] * .8, 4, 16)), 5 + a[2] * .3); Brawl.wave(self, fig.position + Vector3.UP * .8, .7 + a[2] * .09, Color(1, .95, .8, .9), .2); m._shake = maxf(m._shake, clampf(a[2] * .02, .1, .5))
		"ko": FX.word(m, a[1] + Vector3.UP * 1.9, "K.O.", Color("#ff5a3a")); Brawl.wave(self, a[1] + Vector3.UP * .3, 4.5, Game.me.color(a[0]), .5); Brawl.puff(self, a[1] + Vector3.UP * .5, Color(.25, .2, .22, .8), 1.0)
		"poof": for q in 2: Brawl.puff(self, a[q] + Vector3.UP * .6, Color(.82, .76, 1, .85), .75, 6); if q == 1: m.figs[a[2]].position = a[1]
		"zap": Brawl.zap(self, a[0], Color("#ffef6a")); m._shake = maxf(m._shake, .25)
		"iron": Brawl.wave(self, a[0] + Vector3.UP * .2, 3.4, Color("#bcdcff"), .4); Brawl.puff(self, a[0] + Vector3.UP * .3, Color(.9, .95, 1, .7), 1.3, 9); FX.burst(m, a[0] + Vector3.UP * .3, Color("#6fb0ff"), 14, 9)
		"splat": FX.burst(m, a[0], T[a[1]].col, 7, 5)
		"ring": Brawl.wave(self, a[0], a[1], a[2], .25)
		"cheer": var fig: Fig = m.figs.get(a[0]); if fig: fig.act("jump"); FX.burst(m, fig.position + Vector3.UP * 2, UI.GOLD, 24, 9)

# ---------------------------------------------------------------- salt shakers and shop, both change rarely
func keep() -> void:
	if not is_inside_tree() or not m.K.has("own"): return
	var K := m.K; var key := str(K.pil)
	if key != pil_key:
		pil_key = key; for x in pils: x.queue_free()
		pils.clear()
		for k in K.pil.size():
			var b := Node3D.new(); b.position = Vector3(K.pil[k].x, 0, K.pil[k].y); add_child(b); pils.append(b); Make.add(b, Make.tube(.6, .78, 1.7), Make.mat([Color("#f6efdc"), Color("#e2574a"), Color("#4a8fb8")][k % 3]), Vector3(0, .85, 0)); Make.add(b, Make.ring(.62, .84), Make.mat(Color("#cfd4d6"), .2, 0, .5), Vector3(0, .12, 0)); Make.add(b, Make.ball(.64), Make.mat(Color("#cfd4d6"), .2, 0, .5), Vector3(0, 1.75, 0), Vector3(1, .75, 1))
			for q in 5: Make.add(b, Make.ball(.07), Make.mat(UI.DARK), Vector3(cos(q * TAU / 5) * .3, 2.13, sin(q * TAU / 5) * .3))
	for i in bars: var o: Array = K.own[i]; bars[i].set_shader_parameter("c0", T[0].col); bars[i].set_shader_parameter("c1", T[o[1]].col); if o[3] >= 0: bars[i].set_shader_parameter("c2", T[o[3]].col)
	if shop: shop.queue_free(); shop = null; rows.clear(); texts.clear(); dones.clear()
	if K.ph == "shop": build_shop()

func build_shop() -> void:
	if DisplayServer.get_name() == "headless": return
	if not ui: ui = CanvasLayer.new(); ui.layer = 5; add_child(ui)
	shop = Control.new(); shop.set_anchors_preset(Control.PRESET_FULL_RECT); ui.add_child(shop); var K := m.K; var hud := Game.me.hud
	var bg := ColorRect.new(); bg.color = Color(UI.DARK, .5); bg.set_anchors_preset(Control.PRESET_FULL_RECT); shop.add_child(bg); var cnt := m.ids.size(); var cols := cnt if cnt <= 4 else ceili(cnt / 2.0); var big := cnt <= 4
	var all := UI.col(12); hud.place(all, Control.PRESET_CENTER, Vector2(0, 38), shop); var head := UI.outline(UI.text(L.t("Spell shop", "Zauberladen") + "   " + L.t("round %d of %d next", "gleich Runde %d von %d") % [K.r + 1, K.of], 40, UI.GOLD, 1000, true), 14); all.add_child(head)
	var g := GridContainer.new(); g.columns = cols; g.add_theme_constant_override("h_separation", 14); g.add_theme_constant_override("v_separation", 14); g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; all.add_child(g)
	for i in m.ids:
		var c := Game.me.color(i); var fg := UI.DARK if c.get_luminance() > .2 else UI.CREAM; var p := UI.panel(c, 20, 12, 7); p.custom_minimum_size.x = 446; g.add_child(p); var v := UI.col(7); p.add_child(v); rows[i] = []
		var h := UI.row(8); v.add_child(h); h.add_child(UI.grow(UI.text(Game.me.nm(i), 30, fg, 1000))); var dn := UI.text("", 24, fg, 1000); h.add_child(dn); dones[i] = dn; h.add_child(UI.text("%d ●" % K.coin[i], 34, fg, 1000))
		for x: Array in K.offer[i]:
			var t: Dictionary = T[x[0]]; var can: bool = x[2] <= K.coin[i] and not x[3]; var r := PanelContainer.new(); v.add_child(r); var q := UI.row(10); r.add_child(q); q.add_child(S_.Icon.new(x[0], 52 if big else 42))
			var nm := UI.text(L.p(t.n) + (" " + "I".repeat(x[1]) if x[1] > 1 else ""), 25 if big else 23, UI.DARK, 900); nm.clip_text = true; nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; q.add_child(UI.grow(nm)); var pr := UI.text("✓" if x[3] == 1 else "" if x[3] == 2 else "%d ●" % x[2], 25, UI.DARK, 1000); q.add_child(pr)
			r.modulate.a = 1.0 if can or x[3] == 1 else .5; rows[i].append([r, x[3]])
		var tx := UI.wrap(UI.text("", 21, fg, 800, true), 410); tx.custom_minimum_size.y = 58; tx.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; v.add_child(tx); texts[i] = tx
	var foot := UI.outline(UI.text(L.t("Stick: choose     A: buy     B: done", "Stick: aussuchen     A: kaufen     B: fertig"), 28, UI.CREAM, 900, true), 10); all.add_child(foot); UI.ignore(shop); shop_view()

func shop_view() -> void:
	for i in rows:
		var q: PackedInt32Array = m.S.q[i]; var off: Array = m.K.offer[i]; if off.is_empty(): continue
		var cur := clampi(q[5], 0, off.size() - 1); var done: bool = q[4] & 8
		if dones[i].get_meta("k", -1) == cur + 100 * int(done): continue
		dones[i].set_meta("k", cur + 100 * int(done)); dones[i].text = L.t("ready ", "fertig ") if done else ""
		for k in rows[i].size():
			var s := UI.sty(UI.CREAM if k == cur else Color("#e6d3a6") if rows[i][k][1] != 1 else Color("#bfe0a0"), 12, 5); s.content_margin_right = 14
			if k == cur: s.set_border_width_all(5); s.border_color = UI.DARK
			else: s.set_border_width_all(5); s.border_color = Color(0, 0, 0, 0)
			(rows[i][k][0] as PanelContainer).add_theme_stylebox_override("panel", s)
		var x: Array = off[cur]; var o: Array = m.K.own[i]; var t: Dictionary = T[x[0]]; var old: int = o[1] if t.slot == 1 else o[3] if t.slot == 2 else -1
		texts[i].text = L.p(t.d) + ("\n" + L.t("Button %s", "Knopf %s") % "ABC"[t.slot] + ("" if old < 0 or old == x[0] or x[3] else L.t(", replaces ", ", ersetzt ") + L.p(T[old].n)) if t.slot < 3 else "")
