extends Node3D
# The table: a drawer front, jar lids as bumpers, spoons as flippers. Reads only S and constants.
const M := preload("res://modules/pinball/main.gd")
const Junk := preload("res://kits/junk.gd")
const PAINT := "shader_type spatial; render_mode shadows_disabled; uniform float dim = 1.0; varying vec2 w; void vertex() { w = VERTEX.xz; }
float ring(vec2 p, float r, float b) { return smoothstep(b, b - .05, abs(length(p) - r)); }
void fragment() { vec3 k = vec3(.10, .30, .34); float a = atan(w.x, 7.5 - w.y); float s = step(.5, fract(a * 5.0 / 3.14159 + .25)); k = mix(k, vec3(.13, .38, .41), s); vec2 c = w - vec2(0.0, -1.0); float l = length(c);
 k = mix(k, vec3(.86, .36, .18), ring(c, 6.9, .42)); k = mix(k, vec3(.95, .70, .24), ring(c, 6.05, .3)); k = mix(k, vec3(.97, .90, .74), ring(c, 5.45, .16)); vec2 q = vec2(abs(w.x) - 8.9, w.y - 1.0); k = mix(k, vec3(.95, .70, .24), ring(q, 1.9, .16)); k = mix(k, vec3(.86, .36, .18), ring(q, 2.35, .12));
 float an = atan(c.x, c.y); float st = smoothstep(.02, .0, l - 4.4 + abs(fract(an * 5.0 / 6.28318 + .5) - .5) * 4.6); k = mix(k, vec3(.16, .44, .47), st * .8); float z = step(6.2, w.y); k = mix(k, vec3(.36, .12, .10), z * step(2.3, abs(w.x)) * step(abs(w.x), 9.9)); ALBEDO = k * dim; ROUGHNESS = .35; }"
var m: M
var flips: Array = []
var bumps: Array = []
var cans: Array = []
var pot: Node3D
var potm: StandardMaterial3D
var balls := {}
var fall := {}
var t := 0.0
var lamps: Array = []

func start() -> void:
	var dark: bool = m.knob.has("dark"); Make.world(m, Color("#a8583a"), Color("#f0c080"), dark, Color("#fff1d6"), Vector3(-62, -25, 0)); m.camera(Vector3(0, 21.5, 14.6), Vector3(0, 0, 1.2), 40)
	var sh := ShaderMaterial.new(); sh.shader = Brawl.shader("pinball_paint", PAINT); sh.set_shader_parameter("dim", .8); Make.add(m, Make.round_box(Vector3(26.6, .4, 22), .1), sh, Vector3(0, -.2, 1.6)); var j := Junk.new(); var W := Color("#a9633a"); var R := Color("#e9c07a")
	j.box(Vector3(30, 1.6, 24.5), W.darkened(.2), Vector3(0, -1.25, 1.2), Vector3.ZERO, .3)
	for w: Array in M.WALLS:                                        # rails: wood outside, rubber where it kicks
		var a: Vector2 = w[0]; var b: Vector2 = w[1]; var d := b - a; var c := Color("#e8432f") if w[2] else W; var yaw := atan2(d.x, d.y); var mid := (a + b) / 2; j.box(Vector3(.36, 1.1, d.length() + .3), c, Vector3(mid.x, .5, mid.y), Vector3(0, yaw, 0), .14)
		if not w[2]: j.box(Vector3(.5, .16, d.length() + .4), R, Vector3(mid.x, 1.1, mid.y), Vector3(0, yaw, 0), .07)
	j.box(Vector3(29.4, 1.5, 1.2), W, Vector3(0, .1, -9.7), Vector3.ZERO, .25); for s: float in [-1.0, 1.0]: j.box(Vector3(1.4, 1.5, 24), W, Vector3(s * 14.1, .1, 1.4), Vector3.ZERO, .25); j.box(Vector3(3.2, .5, 5), W.lightened(.08), Vector3(s * 11.7, .1, 9.6), Vector3.ZERO, .1)
	j.box(Vector3(4.2, .8, 5), W.lightened(.08), Vector3(0, .1, 9.7), Vector3.ZERO, .1); j.thing("button", Vector3(0, .5, 9.0), 0, 1.1, 2)
	for k in 7: j.thing(["books", "jar", "bulb", "cassette", "tape", "can", "brick"][k], Vector3(-13.5 + k * 4.5, -.9 + .5, -12.8), k * .7, 1.0, k + 2)
	for s: float in [-1.0, 1.0]: for k in 4: j.thing(["pencil", "screw", "spool", "battery"][k], Vector3(s * 17.6, -2.0, -6 + k * 4.6), k + s, 1.0, k + 1)
	j.box(Vector3(46, 1.4, 36), Color("#6f4430"), Vector3(0, -2.75, 0), Vector3.ZERO, .4); j.bake(m)
	for f in 4:
		var n := Node3D.new(); var q: Vector2 = M.FLIPS[f][0]; n.position = Vector3(q.x, .5, q.y); m.add_child(n); flips.append(n); var o: Array = m.owners(f); var c1 := Game.me.color(o[0]); var c2 := Game.me.color(o[-1])
		Make.add(n, Make.pill(M.FR, M.FL + M.FR * 2), Make.mat(c1, .3, .25), Vector3(M.FL / 2, 0, 0), Vector3(1.25, 1, 1), Vector3(0, 0, PI / 2)); if o.size() > 1: Make.add(n, Make.pill(M.FR * 1.08, 1.5), Make.mat(c2, .3, .25), Vector3(M.FL - .45, .02, 0), Vector3(1.25, 1, 1), Vector3(0, 0, PI / 2))
		Make.add(n, Make.tube(.42, .46, .9), Make.mat(Color("#f6ead0")), Vector3.ZERO); Make.add(n, Make.ball(.2), Make.mat(Color("#b4bcc4"), .2, 0, .4), Vector3(0, .5, 0))
	for k in M.BUMPS.size():
		var n := Node3D.new(); var q: Vector2 = M.BUMPS[k][0]; var r: float = M.BUMPS[k][1]; n.position = Vector3(q.x, 0, q.y); m.add_child(n); var g := StandardMaterial3D.new(); g.roughness = .25; g.emission_enabled = true
		Make.add(n, Make.tube(r * .8, r * .92, 1.0), Make.mat(Color("#f6ead0")), Vector3(0, .5, 0)); Make.add(n, Make.ring(r * .8, r * 1.02), Make.mat(Color("#b4bcc4"), .2, 0, .4), Vector3(0, .3, 0)); var cap := Node3D.new(); cap.position.y = 1.1; n.add_child(cap); Make.add(cap, Make.tube(r * .85, r * 1.05, .4), g); Make.add(cap, Make.ball(r * .84), g, Vector3(0, .18, 0), Vector3(1, .32, 1)); Make.add(cap, Make.ring(r * .4, r * .55), Make.mat(Color("#fff6e0"), .3, .4), Vector3(0, .4, 0), Vector3(1, .5, 1))
		bumps.append({"cap": cap, "g": g, "n": int(m.S.u[k][1]), "h": 9.0})
	for k in 6: var n := Node3D.new(); var q: Vector2 = M.AIMS[k]; n.position = Vector3(q.x, 0, q.y); m.add_child(n); cans.append(n); Make.add(n, Make.tube(.45, .45, 1.2), Make.mat([Color("#d9503a"), Color("#f2b134")][k % 2]), Vector3(0, .6, 0)); Make.add(n, Make.tube(.47, .47, .4), Make.mat(Color("#f6ead0")), Vector3(0, .6, 0)); Make.add(n, Make.tube(.4, .4, .05), Make.mat(Color("#b4bcc4"), .2, 0, .4), Vector3(0, 1.21, 0))
	pot = Node3D.new(); pot.position = Vector3(M.POT.x, 0, M.POT.y); m.add_child(pot); potm = StandardMaterial3D.new(); potm.emission_enabled = true; Make.add(pot, Make.tube(1.0, 1.0, .06, 30), potm, Vector3(0, .04, 0)); Make.add(pot, Make.ring(.95, 1.2), Make.mat(Color("#b4bcc4"), .2, 0, .5), Vector3(0, .06, 0), Vector3(1, .6, 1)); var l := Make.label(pot, "+5", Vector3(0, .12, 0), 90, UI.CREAM, false); l.rotation.x = -PI / 2
	for k in 26: var a := TAU * k / 26; var b := StandardMaterial3D.new(); b.emission_enabled = true; b.albedo_color = Color("#ffe08a"); b.emission = Color("#ffc040"); lamps.append(b); Make.add(m, Make.ball(.15), b, Vector3(sin(a) * 7.55, .05, -1 + cos(a) * 7.55 if absf(-1 + cos(a) * 7.55) < 8.0 else -8.0), Vector3(1, .6, 1)).visible = cos(a) * 7.55 - 1 < 5.6
	for i in m.ids: ball(i)

func ball(i: int) -> void:
	var c := Game.me.color(i); var r: float = m.rad(); var n := Node3D.new(); m.add_child(n); var f := Fig.of(i); f.scale = Vector3.ONE * r * 1.02; f.position.y = -r * .9; f.set_dark(m.knob.has("dark")); n.add_child(f); m.figs[i] = f; if f.tag: f.tag.pixel_size = .017; f.tag.visible = m.ids.size() < 7
	var g := Node3D.new(); n.add_child(g); Make.add(g, Make.ring(r * .93, r * 1.05), Make.mat(c, .3, .35), Vector3.ZERO, Vector3(1, 1.3, 1)); Make.add(g, Make.ring(r * .95, r * 1.03), Make.mat(Color("#fff6e0"), .3), Vector3.ZERO, Vector3.ONE, Vector3(PI / 2, 0, 0))
	var s := StandardMaterial3D.new(); s.albedo_color = Color(c.lightened(.5), .13); s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.roughness = .05; s.rim_enabled = true; s.rim = 1.0; Make.add(n, Make.ball(r), s).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Make.add(n, Make.tube(r * 1.0, r * 1.25, .03), Brawl.soft(Color(c, .45)), Vector3(0, -r + .05, 0)); balls[i] = {"n": n, "g": g, "f": f}; var p: Vector2 = m.S.b[i][0]; n.position = Vector3(p.x, r, p.y)

func show_all(dt: float) -> void:
	var S := m.S; if not S.has("b"): return
	t += dt; var r: float = m.rad(); var k0 := 1 - exp(-32 * dt)
	for i in m.ids:
		var a: Array = S.b[i]; var b: Dictionary = balls[i]; var n: Node3D = b.n
		if not a[2] & M.IN:
			if fall.has(i): fall[i] += dt; n.position += Vector3(0, -9 * dt, 5 * dt); n.visible = fall[i] < .5
			else: n.visible = false
			continue
		fall.erase(i); var v := Vector3(a[1].x, 0, a[1].y); var to := Vector3(a[0].x, r, a[0].y) + v * .014; n.position = to if n.position.distance_to(to) > 4 else n.position.lerp(to, k0); n.visible = not a[2] & M.SAFE or fmod(t, .2) < .13
		if v.length() > .2: b.g.basis = Basis(Vector3(v.z, 0, -v.x).normalized(), v.length() / r * dt) * b.g.basis
		b.g.basis = b.g.basis.orthonormalized(); var f: Fig = b.f; f.vel = v * .5; f.air = v.length() > 13; if v.length() > 1: f.rotation.y = lerp_angle(f.rotation.y, atan2(v.x, maxf(v.z, 2.0)), 1 - exp(-5 * dt))
		if Game.me.flow.phase == "play": f.mood = "scared" if a[0].y > 6 and a[1].y > 0 else ""
	for f in 4: flips[f].rotation.y = lerp_angle(flips[f].rotation.y, -float(S.f[f]) if M.FLIPS[f][1] > 0 else PI + float(S.f[f]), 1 - exp(-60 * dt))
	for k in bumps.size():
		var u: Dictionary = bumps[k]; u.h += dt; var c := Game.me.color(S.u[k][0]) if S.u[k][0] else Color("#8a8078"); u.g.albedo_color = c; u.g.emission = c; u.g.emission_energy_multiplier = .12 + 1.3 * exp(-u.h * 6) + .1 * sin(t * 4 + k); u.cap.position.y = 1.1 - .4 * exp(-u.h * 9); u.cap.scale = Vector3.ONE * (1 + .2 * exp(-u.h * 7))
	for k in 6: cans[k].rotation.x = lerpf(cans[k].rotation.x, -PI / 2 if S.d[k] else 0.0, 1 - exp(-14 * dt)); cans[k].position.y = .3 * absf(sin(cans[k].rotation.x))
	var open: bool = S.j > 0; var bl := .5 + .5 * sin(t * 11); potm.albedo_color = Color("#ffcf3a") if open else Color("#4a2f28"); potm.emission = Color("#ffb020"); potm.emission_energy_multiplier = .6 + bl if open else 0.0; pot.scale = Vector3.ONE * (1 + .08 * bl if open else 1.0)
	for k in lamps.size(): lamps[k].emission_energy_multiplier = 1.6 if (k + int(t * (12 if open or m.left() < 20 else 5))) % 4 == 0 else .15

func effect(n: String, a: Array) -> void:
	var at := func(p: Vector2, y := .8) -> Vector3: return Vector3(p.x, y, p.y)
	match n:
		"act": if m.figs.has(a[0]): m.figs[a[0]].act(a[1])
		"bump": bumps[a[0]].h = 0.0; var p: Vector2 = M.BUMPS[a[0]][0]; FX.ring(m, at.call(p, .2), 2.4, Color("#fff4d0"), .25)
		"kick": FX.burst(m, at.call(a[0]), Color("#fff0c0"), 5, 5)
		"clack": FX.burst(m, at.call(a[0]), Color("#fff6e8"), 6, 5)
		"can": FX.burst(m, at.call(M.AIMS[a[0]]), Color("#f2b134"), 10, 6)
		"nudge": FX.ring(m, balls[a[0]].n.position - Vector3.UP * .6, 1.9, Game.me.color(a[0]).lightened(.3), .25)
		"gone": fall[a[0]] = 0.0; FX.burst(m, at.call(a[1], .3), Game.me.color(a[0]), 12, 8)
		"out": balls[a[0]].n.position = at.call(a[1]); FX.burst(m, at.call(a[1]), Game.me.color(a[0]).lightened(.3), 10, 6)
		"jack": FX.burst(m, at.call(M.POT, .6), Color("#ffd23a"), 34, 11); FX.word(m, at.call(M.POT, 1.0), ["JACKPOT!", "JACKPOT!"], UI.GOLD); m.figs[a[0]].act("hop"); Sfx.play("yay")
