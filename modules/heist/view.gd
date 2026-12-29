extends Node3D
# Night in the attic. Reads only K and S of the module.
const Junk := preload("res://kits/junk.gd")
const M := preload("res://modules/heist/main.gd")
const PLANKS := "shader_type spatial; uniform float dark = 1.0; varying vec2 w; float h(vec2 p) { return fract(sin(dot(p, vec2(12.7, 78.2))) * 43758.5); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() { float r = floor(w.y / 1.15); float x = w.x + h(vec2(r, 2.0)) * 9.0; float c = floor(x / 7.5); vec2 f = vec2(fract(x / 7.5) * 7.5, fract(w.y / 1.15) * 1.15); vec3 k = mix(vec3(.40, .27, .21), vec3(.31, .20, .17), h(vec2(c, r)));
 k *= .94 + .06 * sin(w.y * 26.0 + sin(x * 1.3) * 2.5 + h(vec2(c, r)) * 20.0); if (f.x < .05 || f.y < .05) k *= .5; if (length(vec2(min(f.x, 7.5 - f.x) - .25, f.y - .6)) < .06) k *= .55;
 vec2 q = w - vec2(5.0, -1.0); q.x += q.y * .45; vec2 a = abs(q) - vec2(4.4, 3.6); float win = smoothstep(.12, -.12, max(a.x, a.y)) * smoothstep(.12, .24, abs(q.x)) * smoothstep(.12, .24, abs(q.y)); float rug = step(6.15, w.y) * step(w.y, 9.35) * step(abs(w.x), 16.2); if (rug > .5) { float y = (w.y - 6.15) / 3.2; k = mix(vec3(.62, .22, .18), vec3(.82, .52, .20), step(.5, fract(y * 3.0 + .25))); if (y < .07 || y > .93) k = vec3(.88, .78, .58) * (.75 + .25 * step(.4, fract(w.x * 2.5))); k *= .92 + .08 * sin(w.x * 30.0) * sin(w.y * 30.0); }
 ALBEDO = k * dark; EMISSION = vec3(.30, .38, .62) * k * win * 1.5 * dark; ROUGHNESS = .7; }"
const BEAM := "shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled; uniform vec3 c : source_color; uniform float e = 1.0; void fragment() { float r = UV.x; ALBEDO = c * e; ALPHA = (.62 - .45 * r) * smoothstep(1.0, .86, r) * smoothstep(0.0, .1, 1.0 - abs(UV.y)); }"
var m: Module
var vacs: Array = []; var loot := {}; var bags := {}; var ducks := {}; var cases := {}; var env: Environment; var dawn := 0.0; var rings := {}
var dark := false

func start() -> void:
	dark = m.knob.has("dark"); env = Make.world(self, Color("#39457e"), Color("#59508a"), false, Color("#a9bcff"), Vector3(-52, 38, 0)); env.ambient_light_color = Color("#7380cc"); env.ambient_light_energy = .2 if dark else .58
	m.camera(Vector3(0, 25.5, 16.6), Vector3(0, 0, 1.1), 36.5); var g := PlaneMesh.new(); g.size = Vector2(33.2, 18.4); var gm := ShaderMaterial.new(); gm.shader = Brawl.shader("heist_planks", PLANKS); gm.set_shader_parameter("dark", .5 if dark else 1.0); Make.add(self, g, gm, Vector3(0, 0, .3))
	var j := Junk.new(); var wall := Color("#6d5478"); j.box(Vector3(34.4, 2.6, .8), wall, Vector3(0, 1.0, -9.3), Vector3.ZERO, .1); j.box(Vector3(34.6, .5, 1.0), Color("#c9a06a"), Vector3(0, 2.35, -9.3), Vector3.ZERO, .1); j.box(Vector3(34.4, .7, .95), Color("#c9a06a"), Vector3(0, .3, -9.25), Vector3.ZERO, .06)
	for s: float in [-1.0, 1.0]: j.box(Vector3(.8, 1.4, 19.4), wall, Vector3(s * 17, .4, .4), Vector3.ZERO, .1); j.box(Vector3(1.0, .35, 19.6), Color("#c9a06a"), Vector3(s * 17, 1.2, .4), Vector3.ZERO, .08)
	j.box(Vector3(34.6, 1, 1.0), Color("#c9a06a"), Vector3(0, -.45, 10), Vector3.ZERO, .1); j.box(Vector3(34, 1, 20), Color("#4a3230"), Vector3(0, -.6, .3), Vector3.ZERO, .1)
	for x: float in [-13.0, -4.5, 4.5, 13.0]:                 # pictures of ancestors on the wall
		j.box(Vector3(1.9, 1.5, .15), Color("#d9a441"), Vector3(x, 1.35, -8.84), Vector3(-.12, 0, sin(x) * .06), .06); j.box(Vector3(1.55, 1.15, .1), Color("#8fb0a0"), Vector3(x, 1.36, -8.75), Vector3(-.12, 0, sin(x) * .06), .03); j.ball(.38, Junk.COL[absi(int(x)) % 7], Vector3(x, 1.3, -8.72), Vector3(1, 1.1, .25)); for e: float in [-.13, .13]: j.ball(.09, Junk.WHITE, Vector3(x + e, 1.4, -8.6))
	for q: Array in M.rooms(m.K.sd): furniture(j, q[0], q[1])
	for s: float in [-1.0, 1.0]:
		for q in 6: j.thing(Junk.TOYS[(q + int(s) + 1) % 7] if q % 2 else Junk.DESK[(q + int(s) + 1) % 7], Vector3(s * (20.5 + q % 2 * 1.6), -1.2, -9 + q * 3.6), q * 1.3, 1.25, q + 2)
		j.box(Vector3(9, 1, 24), Color("#5b3d3a"), Vector3(s * 22, -1.7, 0), Vector3.ZERO, .1)
	j.bake(self)
	for k in m.K.ids.size(): suitcase(m.K.ids[k], M.home(k, m.K.ids.size()))
	for k in (m.S.v as Array).size(): vacs.append(vacuum(k))
	for i in m.ids: bags[i] = []

func furniture(j: Junk, r: Rect2, k: int) -> void:
	var c := r.get_center(); var p := Vector3(c.x, 0, c.y); var w := r.size.x; var d := r.size.y
	match k:
		0:                                   # moving boxes
			j.box(Vector3(w, 1.7, d), Color("#c39059"), p + Vector3.UP * .85, Vector3.ZERO, .06); j.box(Vector3(w + .02, .03, .35), Color("#e6cf98"), p + Vector3.UP * 1.71, Vector3.ZERO, .01); j.box(Vector3(w * .5, .9, d * .7), Color("#b17f4b"), p + Vector3(-w * .15, 2.15, 0), Vector3(0, .25, 0), .05); j.box(Vector3(w * .5, .03, .25), Color("#e6cf98"), p + Vector3(-w * .15, 2.61, 0), Vector3(0, .25, 0), .01)
		1:                                   # a pile of books
			for q in 4: j.box(Vector3(w - q % 2 * .3, .42, d - q * .08), Junk.COL[(int(c.x * 3) + q * 2 + 21) % 7], p + Vector3(sin(q * 2.0) * .12, .21 + q * .42, 0), Vector3(0, sin(q * 3.0) * .06, 0), .07); j.box(Vector3(w - .15 - q % 2 * .3, .28, d - q * .08 + .03), Color("#efe6d2"), p + Vector3(sin(q * 2.0) * .12 + .08, .21 + q * .42, .04), Vector3(0, sin(q * 3.0) * .06, 0), .03)
			j.tube(.28, .4, .3, Color("#d9a441"), p + Vector3(w * .2, 1.85, 0)); j.tube(.13, .13, .8, Color("#f8ebcf"), p + Vector3(w * .2, 2.35, 0))
		2:                                   # trunk
			j.box(Vector3(w, 1.2, d), Color("#3f7d78"), p + Vector3.UP * .6, Vector3.ZERO, .08); j.box(Vector3(w, .4, d), Color("#4b938c"), p + Vector3.UP * 1.4, Vector3.ZERO, .18)
			for s: float in [-.3, .3]: j.box(Vector3(.3, 1.3, d + .08), Color("#d9a441"), p + Vector3(w * s, .62, 0), Vector3.ZERO, .04)
			j.box(Vector3(.5, .5, .15), Color("#d9a441"), p + Vector3(0, 1.0, d / 2 + .03), Vector3.ZERO, .05)
		3:                                   # sofa cushion fort
			j.box(Vector3(w, 1.0, d), Color("#b8503f"), p + Vector3.UP * .5, Vector3.ZERO, .3); j.box(Vector3(w * .48, .5, d * .86), Color("#d0705a"), p + Vector3(-w * .24, 1.15, .08), Vector3.ZERO, .22); j.box(Vector3(w * .48, .5, d * .86), Color("#d0705a"), p + Vector3(w * .24, 1.15, .08), Vector3.ZERO, .22); j.box(Vector3(w, 1.1, .45), Color("#a34535"), p + Vector3(0, 1.4, -d / 2 + .25), Vector3.ZERO, .2)
		_:                                   # toy blocks
			for x in 2: j.box(Vector3(w / 2 - .06, 1.3, d), Junk.COL[(x * 2 + int(c.y) + 9) % 7], p + Vector3((x - .5) * w / 2, .65, 0), Vector3.ZERO, .12); j.box(Vector3(w / 4, .04, d * .45), Color("#efe6d2"), p + Vector3((x - .5) * w / 2, 1.31, 0), Vector3.ZERO, .01)
			j.box(Vector3(1.2, 1.2, 1.2), Color("#e8ac34"), p + Vector3(.2, 1.9, 0), Vector3(0, .5, 0), .12)

func suitcase(i: int, h: Vector2) -> void:
	var o := Node3D.new(); add_child(o); o.position = Vector3(h.x, 0, h.y + .55); var c := Game.me.color(i); var j := Junk.new(); j.box(Vector3(2.7, .7, 1.5), c, Vector3(0, .35, 0), Vector3.ZERO, .18); j.box(Vector3(2.4, .1, 1.2), c.darkened(.6), Vector3(0, .68, 0), Vector3.ZERO, .04); for s: float in [-.8, .8]: j.box(Vector3(.22, .74, 1.54), Color("#d9a441"), Vector3(s, .35, 0), Vector3.ZERO, .04)
	j.bake(self).reparent(o, false); var lid := Node3D.new(); lid.position = Vector3(0, .7, .7); o.add_child(lid); var l := Make.box(lid, Vector3(2.7, .35, 1.5), c.lightened(.08), Vector3(0, .1, -.72), .16); l.name = "l"; lid.rotation.x = 1.75
	var pad := Make.add(self, Make.tube(1.65, 1.65, .02), Make.mat(Color(c.lightened(.2), .4), .5), Vector3(h.x, .02, h.y)); pad.cast_shadow = 0; var t := Make.label(o, "0", Vector3(0, .95, .1), 110, c.lightened(.45), false); t.rotation.x = -1.0; cases[i] = [o, lid, t, 0]

func vacuum(k: int) -> Dictionary:
	var o := Node3D.new(); add_child(o); var j := Junk.new(); var c: Color = [Color("#dfe3ea"), Color("#f0c9a8"), Color("#a9d6cc"), Color("#e6b8c8"), Color("#cfd48f")][k % 5]
	j.tube(1.15, 1.25, .5, c, Vector3(0, .45, 0), Vector3.ZERO, 28); j.tube(1.3, 1.3, .22, Color("#3b3a4c"), Vector3(0, .28, 0), Vector3.ZERO, 28); j.tube(.8, 1.0, .18, c.lightened(.2), Vector3(0, .78, 0), Vector3.ZERO, 24)
	for s: float in [-1.0, 1.0]: j.ball(.3, c.darkened(.25), Vector3(s * 1.2, .3, 0), Vector3(.6, 1, 1.5)); j.box(Vector3(.5, .05, .12), Color("#b9a176"), Vector3(s * .9, .08, .95), Vector3(0, s * .6, 0), .02)
	j.tube(.0, .62, 1.3, Color("#5b6fc4"), Vector3(-.12, 1.4, -.25), Vector3(-.35, 0, .28), 16); j.tube(.66, .66, .22, Junk.WHITE, Vector3(0, .9, -.1), Vector3(-.2, 0, .1)); j.ball(.22, Junk.WHITE, Vector3(-.32, 2.02, -.5)); j.bake(self).reparent(o, false)          # nightcap
	var eyes := []; for s: float in [-.36, .36]: var e := Make.add(o, Make.ball(.24), Make.mat(Color("#fdf6e4"), .2), Vector3(s, .78, .85), Vector3(1, 1, .6)); var u := Make.add(e, Make.ball(.12), Make.mat(Color("#241a18"), .2), Vector3(0, 0, .2)); var lid := Make.add(o, Make.ball(.26), Make.mat(c.darkened(.15)), Vector3(s, .82, .84), Vector3(1, 1, .65)); eyes.append([e, lid, u])
	var bm := ShaderMaterial.new(); bm.shader = Brawl.shader("heist_beam", BEAM); var b := MeshInstance3D.new(); b.mesh = ImmediateMesh.new(); b.material_override = bm; b.cast_shadow = 0; b.custom_aabb = AABB(Vector3(-20, -1, -20), Vector3(40, 4, 40)); add_child(b)
	var z := Make.label(o, "z", Vector3(0, 2.4, 0), 90, Color("#c9d4ff")); return {"n": o, "e": eyes, "b": b, "m": bm, "z": z, "ph": k * 1.7, "k": 0.0}

static func thing(k: int, to: Node) -> Node3D:
	var o := Node3D.new(); to.add_child(o); var j := Junk.new(); var gold := Color("#f2b93c")
	match k:
		0: j.tube(.42, .42, .16, Color("#e0584a"), Vector3(0, .1, 0)); j.part(Make.ring(.3, .44), Color("#f08a78"), Vector3(0, .18, 0), Vector3(1, .7, 1)); for q in 4: j.tube(.06, .06, .04, Junk.DARK, Vector3([-.11, .11][q % 2], .19, [-.11, .11][q / 2]))
		1: j.box(Vector3(.16, .1, 1.1), Color("#d5dbe4"), Vector3(0, .1, .25), Vector3.ZERO, .04); j.ball(.3, Color("#d5dbe4"), Vector3(0, .12, -.5), Vector3(1, .4, 1.35))
		2: j.tube(.45, .45, .34, Color("#3fa39a"), Vector3(0, .55, 0), Vector3(PI / 2, 0, 0)); j.tube(.36, .36, .36, Junk.WHITE, Vector3(0, .55, 0), Vector3(PI / 2, 0, 0)); j.box(Vector3(.06, .28, .05), Junk.DARK, Vector3(0, .66, .2), Vector3.ZERO, .01); j.box(Vector3(.2, .06, .05), Junk.DARK, Vector3(.08, .55, .2), Vector3.ZERO, .01); for s: float in [-.3, .3]: j.ball(.2, gold, Vector3(s, 1.0, 0)); j.box(Vector3(.1, .3, .1), gold, Vector3(s, .12, 0), Vector3(0, 0, s), .03)
		3: j.ball(.5, gold, Vector3(0, .5, 0), Vector3(1.1, .9, 1.1)); j.tube(.2, .3, .15, gold.lightened(.2), Vector3(0, .95, 0)); j.ball(.11, gold.lightened(.3), Vector3(0, 1.1, 0)); j.tube(.07, .14, .6, gold, Vector3(.65, .6, 0), Vector3(0, 0, -.8)); j.part(Make.ring(.2, .3), gold, Vector3(-.6, .55, 0), Vector3.ONE, Vector3(PI / 2, 0, 0))
	if DisplayServer.get_name() != "headless": j.bake(o, .3)
	return o

func show_(dt: float) -> void:
	var S: Dictionary = m.S; if not S.has("v"): return
	var now := Time.get_ticks_msec() / 1000.0; var k := 1 - exp(-16 * dt); dawn = move_toward(dawn, 1.0 if S.l else 0.0, dt / 14); if dawn > 0: env.ambient_light_color = Color("#7380cc").lerp(Color("#f2a98a"), dawn * .75); env.ambient_light_energy = (.2 if dark else .58) + dawn * .14
	for q in mini(vacs.size(), S.v.size()):
		var a: Array = S.v[q]; var v: Dictionary = vacs[q]; var o: Node3D = v.n; o.position = o.position.lerp(Vector3(a[0].x, 0, a[0].y), k) if o.position.distance_to(Vector3(a[0].x, 0, a[0].y)) < 3 else Vector3(a[0].x, 0, a[0].y); o.rotation.y = lerp_angle(o.rotation.y, a[1], k)
		var st: int = a[2]; var up := 1.0 if st == M.HUNT else .65 if st in [M.HEAR, M.LOST] else maxf(0, a[3] / 100.0 * .7); v.k = lerpf(v.k, up, 1 - exp(-9 * dt)); var wob := .05 * sin(now * (22 if st == M.HUNT else 5) + v.ph); o.rotation.z = wob; o.scale = Vector3.ONE * (1.18 + .06 * sin(now * 9) if st == M.FULL else 1.0)
		for e in v.e: e[1].position.y = .82 + .3 * v.k; e[1].scale = Vector3(1, 1 - .55 * v.k, .65); e[0].visible = v.k > .12; e[2].position.x = .06 * sin(now * 3 + v.ph) if st == M.LOST else 0.0
		v.z.visible = st in [M.NAP, M.FULL]; var u := fmod(now * .7 + v.ph, 1.0); v.z.position = Vector3(.3 + u * .5, 1.9 + u * 1.3, 0); v.z.modulate.a = 1 - u; v.z.outline_modulate.a = 1 - u; v.z.text = "z" if st == M.NAP else "burp"
		beam(v, st, a[3] / 100.0)
	var on := {}; var it: PackedInt32Array = S.i
	for x in range(0, it.size() - 1, 2):
		var n := it[x] >> 3; on[n] = 1; if not loot.has(n): var t := thing(it[x] & 7, self); t.position = M.un(it[x + 1]); loot[n] = t; t.scale = Vector3.ONE * .1; var gl := Make.add(t, Make.ring(.75, .9), Make.mat([Color("#e0584a"), Color("#d5dbe4"), Color("#3fa39a"), Color("#f2b93c")][it[x] & 7], .4, .9), Vector3(0, .04, 0), Vector3(1, .3, 1)); gl.cast_shadow = 0
		loot[n].rotation.y = now * .8 + n; loot[n].scale = loot[n].scale.lerp(Vector3.ONE * (1.25 + .08 * sin(now * 4 + n)), k * .5)
	for n in loot.keys(): if not on.has(n): loot[n].queue_free(); loot.erase(n)
	for i in m.ids:
		var b: Array = S.b[i]; var have: Array = bags[i]; var f: Fig = m.figs[i]
		while have.size() > b.size(): have.pop_back().queue_free()
		while have.size() < b.size(): have.append(thing(b[have.size()], self))
		for q in have.size(): var y: float = (2.15 + q * .62) * f.scale.y; var want := f.position + Vector3(sin(now * 5 + q) * .05 * q, y, 0) - Vector3(f.vel.x, 0, f.vel.z) * .02 * q; have[q].position = want; have[q].rotation.y = f.rotation.y + q; have[q].scale = Vector3.ONE * 1.05
		if f.tag: f.tag.position.y = 2.5 + b.size() * .62
		if S.p.has(i): var sn: bool = S.p[i][2] & M.SNEAK; f.body.scale.y = lerpf(f.body.scale.y, .72 if sn else 1.0, k) if f.body else 1.0
		var c: Array = cases[i]; c[1].rotation.x = lerpf(c[1].rotation.x, 1.75, 1 - exp(-5 * dt)); if c[3] != S.s[i]: c[3] = S.s[i]; c[2].text = str(c[3])
	var od := {}
	for d in S.d: od[d[0]] = 1; if ducks.has(d[0]) and not d[2]: ducks[d[0]].scale = Vector3(1, 1 - .25 * maxf(0, sin(now * 11)), 1)
	for d in ducks.keys(): if not od.has(d) and ducks[d].has_meta("t") and now - ducks[d].get_meta("t") > 1.2: ducks[d].queue_free(); ducks.erase(d)

func beam(v: Dictionary, st: int, see: float) -> void:
	var b: ImmediateMesh = v.b.mesh; b.clear_surfaces(); v.b.visible = st != M.FULL
	if st == M.FULL: return
	var p := Vector2(v.n.position.x, v.n.position.z); var f: float = v.n.rotation.y; var c := Color("#ffe07a").lerp(Color("#ff5a3a"), 1.0 if st == M.HUNT else see); v.m.set_shader_parameter("c", c); v.m.set_shader_parameter("e", 1.0 + see * .4)
	var far := M.SEE * (1.25 if st == M.HUNT else 1.0); b.surface_begin(Mesh.PRIMITIVE_TRIANGLES); var last := Vector3.ZERO; var lu := Vector2.ZERO; var o := Vector3(p.x, .07, p.y)
	for q in 23:
		var u := q / 11.0 - 1; var a := f + u * M.WIDE; var d := Vector2(sin(a), cos(a)); var l: float = m.ray(p, d, far); var e := Vector3(p.x + d.x * l, .07, p.y + d.y * l)
		if q > 0: for t: Array in [[o, Vector2(0, u)], [last, lu], [e, Vector2(l / far, u)]]: b.surface_set_uv(t[1]); b.surface_add_vertex(t[0])
		last = e; lu = Vector2(l / far, u)
	b.surface_end()

func effect(n: String, a: Array) -> void:
	match n:
		"step": FX.ring(self, a[0], a[1] * .55, Color(.65, .72, 1, .35), .4); Sfx.play("step", 1.0, -9)
		"mark": FX.word(self, a[0] + Vector3.UP * 1.4, a[1], Color("#ff5a3a") if a[1] == "!" else Color("#ffe07a")); FX.word(self, a[0] + Vector3(.1, 1.4, 0), a[1], Color("#ff5a3a") if a[1] == "!" else Color("#ffe07a"))
		"squeak": FX.ring(self, a[0], 6, Color(1, .85, .3, .45), .5); Sfx.play("squeak", 1.2)
		"duck":
			var d := Node3D.new(); add_child(d); ducks[a[0]] = d; d.set_meta("t", Time.get_ticks_msec() / 1000.0); var y := Color("#ffd02a"); Make.add(d, Make.ball(.5), Make.mat(y), Vector3(0, .42, 0), Vector3(1, .8, 1.25)); Make.add(d, Make.ball(.32), Make.mat(y), Vector3(0, .98, .3)); Make.add(d, Make.ball(.15), Make.mat(Color("#ff7a1f")), Vector3(0, .95, .62), Vector3(1.2, .5, 1)); for s: float in [-.14, .14]: Make.add(d, Make.ball(.06), Make.mat(UI.DARK), Vector3(s, 1.08, .56))
			d.position = a[1]; var t := d.create_tween(); t.tween_method(func(u: float) -> void: d.position = (a[1] as Vector3).lerp(a[2], u) + Vector3.UP * sin(u * PI) * 3; d.rotation.x = u * TAU, 0.0, 1.0, .5)
		"bank":
			var c: Array = cases[a[0]]; c[1].rotation.x = .2; FX.burst(self, c[0].position + Vector3.UP, UI.GOLD, 8 + a[1] * 2, 8); FX.word(self, c[0].position + Vector3.UP * 1.4, "+%d" % a[1], UI.GOLD); Sfx.play("register" if a[1] > 5 else "coin"); if m.figs.has(a[0]): m.figs[a[0]].act("jump")
			if a[2] >= 4: Game.me.hud.pop(["%s cleans up: +%d!" % [Game.me.nm(a[0]), a[1]], "%s räumt ab: +%d!" % [Game.me.nm(a[0]), a[1]]], Game.me.color(a[0]).lightened(.2))
		"slurp":
			FX.burst(self, a[1] + Vector3.UP, Color("#b9b0c8"), 22, 7); FX.word(self, a[1] + Vector3.UP, ["Slurp!", "Schlürf!"], Color("#ff8a6a")); Sfx.play("slide_down", 1.1); Sfx.play("toot", .8); m._shake = maxf(m._shake, .4); if m.figs.has(a[0]): m.figs[a[0]].act("hurt")
