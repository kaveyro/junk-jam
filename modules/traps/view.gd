extends Node3D
# Picture of the booby-trapped attic. Reads only K and S of the module (and the clock).
const D := preload("res://modules/traps/things.gd")
const M := preload("res://modules/traps/main.gd")
const Junk := preload("res://kits/junk.gd")
const WALL := "shader_type spatial; render_mode unshaded, shadows_disabled; uniform vec3 a : source_color; uniform vec3 b : source_color; uniform vec3 sun : source_color; varying vec2 w;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.7, 78.2))) * 43758.5); }
void vertex() { w = VERTEX.xy; }
void fragment() { vec2 p = w; float r = floor(p.y / 2.6); float f = fract(p.y / 2.6); float sh = h(vec2(r, 3.0)); float x = p.x / 13.0 + sh * 7.0; vec2 c = vec2(floor(x), r);
 vec3 k = mix(a, b, .15 + .6 * h(c)); float g = sin(p.y * 9.0 + sin(p.x * .7 + h(c) * 20.0) * 1.6 + h(c) * 9.0); k *= .97 + .03 * g; k *= 1.0 - .42 * smoothstep(.965, .985, f) - .18 * smoothstep(.05, .0, f); k *= 1.0 - .35 * smoothstep(.006, .003, abs(fract(x) - .5) - .497 + .003);
 vec2 q = p - vec2(-2.0, 6.5); float d = length(q); float win = smoothstep(3.42, 3.36, d); float bars = max(smoothstep(.16, .12, abs(q.x)), smoothstep(.16, .12, abs(q.y))); float rim = smoothstep(3.95, 3.89, d);
 vec3 sky = mix(sun, vec3(.62, .84, .92), smoothstep(-3.0, 3.0, q.y)); sky = mix(sky, vec3(1.0, .97, .88), smoothstep(.75, .7, length((q - vec2(1.2, -.4)) * vec2(.8, 1.6))) * .8); sky = mix(sky, vec3(1.0, .97, .88), smoothstep(.75, .7, length((q - vec2(.3, -.7)) * vec2(.7, 1.6))) * .8);
 k += sun * .20 * exp(-max(d - 3.6, 0.0) * .22); vec2 s = vec2(p.x + (p.y - 6.5) * .75 + 2.0, p.y); k += sun * .10 * smoothstep(3.2, 2.0, abs(s.x)) * step(p.y, 6.0) * smoothstep(-14.0, 4.0, p.y);
 k = mix(k, a * .42, rim); k = mix(k, mix(sky, a * .5, bars), win); ALBEDO = k * mix(.5, 1.0, smoothstep(-13.0, 4.0, p.y)) * DIM; }"
const DARKS := " uniform float DIM = 1.0; "
var m: Module
var dark := false
var vt := 0.0
var things := {}              # number -> {n, k, o, parts}
var hands := {}
var dead := {}                # seat -> {p, v, w} tumbling out of the picture
var was := {}
var dots: MultiMeshInstance3D
var tray: Node3D
var lying := {}
var head: Label3D
var sub: Label3D
var board: Node3D
var rows := {}
var bt := 0.0
var flag: Node3D
var ph := ""
var told := -9.0
var night: OmniLight3D            # power cut: light only for building

func start() -> void:
	dark = m.knob.has("dark"); vt = m.time
	Make.world(self, Color("#8a5a3a"), Color("#f0c890"), dark, Color("#ffeccc"), Vector3(-48, -32, 0), -30.0); m.camera(Vector3(0, 2, 25), Vector3(0, 2, 0), 34)
	var q := QuadMesh.new(); q.size = Vector2(110, 60); var s := ShaderMaterial.new(); s.shader = Brawl.shader("traps_wall", WALL.replace("varying vec2 w;", DARKS + "varying vec2 w;")); s.set_shader_parameter("a", Color("#7d4f35")); s.set_shader_parameter("b", Color("#a8734a")); s.set_shader_parameter("sun", Color("#ffd58a")); s.set_shader_parameter("DIM", .14 if dark else 1.0)
	Make.add(self, q, s, Vector3(0, 6, -9))
	backdrop(); for k in m.base().size(): pillar(m.base()[k], k == 0, k == m.base().size() - 1)
	make_dots(); make_tray()
	if dark: night = OmniLight3D.new(); night.position = Vector3(0, 4, 13); night.omni_range = 26; night.light_energy = 2.2; night.light_color = Color("#ffd9a0"); add_child(night)
	for i in m.ids: dress(i)

func backdrop() -> void:
	var j := Junk.new(); var w := Color("#5e3a26")
	for x: float in [-17.5, 15.5]: j.box(Vector3(1.4, 40, 1.4), w, Vector3(x, 4, -7.6), Vector3.ZERO, .15); j.box(Vector3(1.0, 9, 1.0), w, Vector3(x + (3 if x < 0 else -3), 11.5, -7.5), Vector3(0, 0, -.8 if x < 0 else .8), .12)
	j.box(Vector3(44, 1.3, 1.3), w.darkened(.1), Vector3(0, 14.4, -7.4), Vector3.ZERO, .15)
	j.box(Vector3(11, .45, 2.4), Color("#8a5a3a"), Vector3(9.5, 4.6, -7.4), Vector3.ZERO, .1); j.box(Vector3(9, .45, 2.4), Color("#8a5a3a"), Vector3(-12, 1.6, -7.4), Vector3.ZERO, .1); j.box(Vector3(12, .45, 2.4), Color("#8a5a3a"), Vector3(6, -3.6, -7.4), Vector3.ZERO, .1)
	for k in 4: j.thing(["books", "bulb", "can", "ball"][k], Vector3(5.6 + k * 2.7, 4.83, -7.3), k * 1.3, .85, k + 1)
	for k in 3: j.thing(["mug", "cassette", "spool"][k], Vector3(-15 + k * 3, 1.83, -7.3), k * .8, .85, k + 3)
	for k in 4: j.thing(["tape", "jar", "die", "books"][k], Vector3(1.6 + k * 3, -3.37, -7.3), k * .5, .85, k)
	for k in 9: j.thing(["books", "brick", "can", "ball", "pot", "spool", "die", "mug", "ring"][k], Vector3(-17 + k * 4.3, -9.2, -4.5 - k % 2 * 2), k * 1.1, 1.3, k)
	var b := j.bake(self); b.material_override.albedo_color = Color(.44, .4, .42)          # in the shade, so nobody takes it for a platform

func pillar(b: Array, first: bool, last: bool) -> void:
	var j := Junk.new(); var w: float = b[1] - b[0]; var x: float = (b[0] + b[1]) / 2.0; var y: float = b[2]; var g := RandomNumberGenerator.new(); g.seed = int(b[0] * 7 + b[2]); var k := 0
	match int(b[3]):
		0, 3:                                                   # start: suitcases, finish: chest of drawers
			while y > -11:
				if last:
					j.box(Vector3(w, 2.6, 3.4), Color("#a9633a"), Vector3(x, y - 1.3, 0), Vector3.ZERO, .1); j.box(Vector3(w - .5, 2.0, .14), Color("#c67c48"), Vector3(x, y - 1.4, 1.7), Vector3.ZERO, .06); for s: float in [-1.0, 1.0]: j.ball(.2, Color("#f2b134"), Vector3(x + s * w * .24, y - 1.4, 1.86))
				else:
					var c: Color = [Color("#b8553a"), Color("#3d7f86"), Color("#d79a3e"), Color("#77558f")][k % 4]; var in_ := 0.0 if k == 0 else g.randf_range(0, .3)
					j.box(Vector3(w - in_, 2.56, 3.2), c, Vector3(x, y - 1.3, 0), Vector3.ZERO, .22); for s: float in [-.32, .32]: j.box(Vector3(.3, 2.6, 3.28), c.darkened(.35), Vector3(x + s * w, y - 1.3, 0), Vector3.ZERO, .08); j.box(Vector3(.36, .4, .1), Color("#f2b134"), Vector3(x + s * w, y - 1.0, 1.66), Vector3.ZERO, .04)
					j.box(Vector3(.9, .16, .2), INK, Vector3(x, y - 1.2, 1.75), Vector3.ZERO, .06); j.box(Vector3(.7, .5, .06), Color("#f6ead0"), Vector3(x - .1, y - 1.9, 1.62), Vector3(0, 0, .15), .02)
				y -= 2.6; k += 1
			if last: j.box(Vector3(w + .1, .22, 3.6), Color("#8a4a2a"), Vector3(x, b[2] - .11, 0), Vector3.ZERO, .08)
		1:                                                       # books
			while y > -11:
				var h := g.randf_range(.7, 1.15); var c: Color = Junk.COL[(k * 3 + int(b[0]) + 20) % 7]; var ww := w - (0.0 if k == 0 else g.randf_range(.05, .45)); var off := 0.0 if k == 0 else g.randf_range(-.12, .12)
				j.box(Vector3(ww, h, 3.0), c, Vector3(x + off, y - h / 2, 0), Vector3.ZERO, .1); j.box(Vector3(ww - .5, .09, .06), Color("#f2d27a"), Vector3(x + off, y - h * .28, 1.5), Vector3.ZERO, .02); j.box(Vector3(ww - .5, .09, .06), Color("#f2d27a"), Vector3(x + off, y - h * .74, 1.5), Vector3.ZERO, .02)
				y -= h; k += 1
		2:                                                       # toy bricks
			while y > -11:
				var c: Color = Junk.COL[(k * 2 + int(b[0]) + 20) % 7]; j.box(Vector3(w, 1.5, 2.8), c, Vector3(x, y - .75, 0), Vector3.ZERO, .12); for s in int(w): j.box(Vector3(.5, .16, .06), c.lightened(.18), Vector3(b[0] + .5 + s, y - .75, 1.41), Vector3.ZERO, .03)
				y -= 1.5; k += 1
	j.bake(self)
	if last:
		flag = Node3D.new(); flag.position = Vector3(11.2, b[2], -.4); add_child(flag); Make.add(flag, Make.pill(.08, 3.6), Make.mat(Color("#f6ead0")), Vector3(0, 1.8, 0)); Make.add(flag, Make.ball(.18), Make.mat(UI.GOLD, .3, .3), Vector3(0, 3.65, 0))
		for c in 12: Make.box(flag, Vector3(.46, .46, .08), INK if (c % 4 + c / 4) % 2 else Color("#fff6e0"), Vector3(.3 + c % 4 * .45, 3.2 - c / 4 * .45, 0), .02).set_meta("c", c % 4)
const INK := Color("#3a2a24")

func make_dots() -> void:                                        # corners of the building grid
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var b := BoxMesh.new(); b.size = Vector3(.09, .09, .02); mm.mesh = b; mm.instance_count = 27 * 13; var k := 0
	for x in 27: for y in 13: mm.set_instance_transform(k, Transform3D(Basis(), Vector3(x - 13, y - 4, -1.6))); k += 1
	dots = MultiMeshInstance3D.new(); dots.multimesh = mm; dots.material_override = Brawl.soft(Color(1, .95, .8, .6)); add_child(dots); dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func make_tray() -> void:                                        # the cardboard box with the loot
	tray = Node3D.new(); tray.position = Vector3(0, 2.4, 3.0); add_child(tray); var c := Color("#c99a62"); var n: int = m.ids.size() + 2; var w := (ceili(n / 2.0) if n > 5 else n) * 3.3 + 1.6; var h := 7.0 if n > 5 else 4.4
	Make.box(tray, Vector3(w, h, .3), c.darkened(.28), Vector3(0, 0, -1.2), .1, .95); for s: float in [-1.0, 1.0]: Make.box(tray, Vector3(.3, h, 2.4), c, Vector3(s * w / 2, 0, -.2), .08, .95); Make.box(tray, Vector3(w + .3, .3, 2.4), c.darkened(.08), Vector3(0, s * h / 2, -.2), .08, .95)
	for s: float in [-1.0, 1.0]: var f := Make.box(tray, Vector3(2.6, h, .16), c.lightened(.08), Vector3(s * (w / 2 + 1.1), 0, .55), .06, .95); f.rotation.y = s * -.55
	var l := Make.label(tray, L.t("GRAB ONE!", "SCHNAPP DIR EINS!"), Vector3(0, h / 2 + .75, 1), 110, UI.GOLD); l.pixel_size = .011
	head = Make.label(self, "", Vector3(0, 7.9, 1), 84, UI.CREAM); head.pixel_size = .009; sub = Make.label(self, "", Vector3(0, 7.1, 1), 50, UI.GOLD); sub.pixel_size = .009
	board = Node3D.new(); board.position = Vector3(0, 2.0, 5.0); add_child(board)

func dress(i: int) -> void:
	var f := Fig.of(i); f.scale = Vector3.ONE * .76 * m.kn("size"); f.set_dark(dark); f.process_priority = -1; m.add_child(f); m.figs[i] = f; var a: Array = m.S.p[i]; f.position = Vector3(a[0].x, a[0].y, 0)
	if f.tag: f.tag.pixel_size = .015; f.tag.visible = m.ids.size() < 6
	var h := Node3D.new(); add_child(h); hands[i] = {"n": h, "k": -9, "o": null}; var c := Game.me.color(i); var g := Node3D.new(); h.add_child(g); hands[i]["g"] = g; g.rotation.z = -.35
	Make.add(g, Make.ball(.42), Make.mat(c), Vector3(.35, -.75, .3), Vector3(1, 1.05, .6)); Make.add(g, Make.pill(.14, .7), Make.mat(c), Vector3(.12, -.25, .3)); for q in 3: Make.add(g, Make.ball(.17), Make.mat(c.darkened(.08)), Vector3(.36 + q * .17, -.42 - q * .07, .42)); Make.add(g, Make.ball(.16), Make.mat(c.darkened(.08)), Vector3(-.05, -.7, .4))
	Make.add(g, Make.tube(.3, .34, .3), Make.mat(Color("#fff4dc")), Vector3(.42, -1.2, .3)); var l := Make.label(h, Game.me.nm(i), Vector3(.8, -1.7, .4), 44, c.lightened(.35)); l.pixel_size = .009
	var fr := Node3D.new(); add_child(fr); hands[i]["f"] = fr; fr.visible = false

# ---------------------------------------------------------------- objects
func keyed() -> void:
	var want := {}
	for o: Array in m.K.obj:
		want[o[0]] = 1; if things.has(o[0]): continue
		var c := D.mid(o); var n := D.model(o[1], o[4]); n.position = Vector3(c.x, c.y, 0); add_child(n); var t := {"n": n, "k": o[1], "o": o, "c": c, "age": 0.0, "hit": 9.0}; things[o[0]] = t
		if o[5]:
			var s := D.size(o[1], o[4]); var st := Vector3(s.x / 2.0 - .2, -s.y / 2.0 + .2, 1.2 if o[1] in [D.PLANK, D.JAM, D.SOAP, D.LIFT, D.BISCUIT, D.BOOKS] else .75)
			if o[1] in [D.JAM, D.SOAP, D.LIFT, D.BISCUIT, D.PLANK] and o[4] % 2 == 0: st.y = .26
			elif o[1] == D.PLANK: st.x = 0
			elif o[1] in [D.SAW, D.PINS, D.BOOT]: st = Vector3(0, 0, .5)
			Make.add(n, Make.ball(.17), Make.mat(Color("#fff6e0")), st, Vector3(1, 1, .3)); Make.add(n, Make.ball(.13), Make.mat(Game.me.color(o[5]), .4, .3), st + Vector3(0, 0, .03), Vector3(1, 1, .4))
		if o[1] == D.TOASTER:
			var b := Node3D.new(); add_child(b); t["shot"] = b; Make.box(b, Vector3(.62, .62, .2), Color("#c98a45"), Vector3.ZERO, .1, .8); Make.box(b, Vector3(.48, .48, .23), Color("#f0cf94"), Vector3.ZERO, .08, .9)
		if o[1] == D.FAN: t["air"] = breeze(D.DIRS[o[4]], c)
	for k: int in things.keys():
		if not want.has(k):
			for e: String in ["n", "shot", "air"]: if things[k].has(e): things[k][e].queue_free()
			things.erase(k)
	if ph != m.K.ph: ph = m.K.ph; phase()
	if ph == "pick":
		for k in m.K.box.size():
			if m.K.got.has(k):
				if lying.has(k): lying[k].queue_free(); lying.erase(k)
			elif not lying.has(k):
				var n := Node3D.new(); add_child(n); lying[k] = n; var p: Vector2 = M.slot(k, m.K.box.size()); n.position = Vector3(p.x, p.y, 3.2); var q := D.model(m.K.box[k]); n.add_child(q); var s: Array = D.T[m.K.box[k]].s; q.scale = Vector3.ONE * (.8 if s[0] > 2 else 1.05 if s[0] > 1 else 1.4)
				if m.K.box[k] == D.BOOT: q.scale = Vector3.ONE * .62; q.position.y = 1.0
				if m.K.box[k] == D.LIFT: for z in q.get_children(): if z is MeshInstance3D and z.mesh is CapsuleMesh: z.visible = false
				var l := Make.label(n, L.p(D.T[m.K.box[k]].n), Vector3(0, -1.35, .6), 46, UI.CREAM); l.pixel_size = .009
func breeze(d: Vector2, c: Vector2) -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.mesh = Make.round_box(Vector3(.7, .05, .05), .02); p.material_override = Brawl.soft(Color(1, 1, 1, .5)); p.amount = 12; p.lifetime = .62; p.position = Vector3(c.x + d.x * .6, c.y + d.y * .6, 0); p.rotation.z = d.angle(); p.direction = Vector3.RIGHT; p.spread = 2; p.gravity = Vector3.ZERO
	p.initial_velocity_min = 8; p.initial_velocity_max = 10; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(.1, .6, .5); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(p); return p

func phase() -> void:
	if night: night.visible = ph != "run"
	tray.visible = ph == "pick"; dots.visible = ph == "place"; board.visible = ph == "score"
	for k in lying: lying[k].queue_free()
	lying.clear(); if ph != "score": dead.clear(); was.clear()
	head.visible = ph in ["place", "ready"]; sub.visible = head.visible
	if ph == "place": head.text = L.t("Build it in!", "Bau es ein!"); sub.text = L.t("A = place    B = turn", "A = hinstellen    B = drehen")
	elif ph == "ready": head.text = L.t("Get ready …", "Gleich geht's los …"); sub.text = L.t("Round %d of %d", "Runde %d von %d") % [m.K.r, m.K.of]
	elif ph == "score": results()
	for i in hands: hands[i].n.visible = false; hands[i].f.visible = false

func results() -> void:                                          # who got what: bars that grow
	for c in board.get_children(): c.queue_free()
	rows.clear(); bt = 0; var K: Dictionary = m.K; var n: int = m.ids.size(); var rh := minf(1.15, 7.4 / n); var h := n * rh + 2.6
	Make.box(board, Vector3(17.6, h, .3), Color("#c99a62"), Vector3(0, 0, -.4), .2, .95); Make.box(board, Vector3(17.0, h - .6, .2), Color("#7a4c30"), Vector3(0, 0, -.22), .15, .95)
	var txt := L.t("Too easy! Everybody made it, no points.", "Zu leicht! Alle im Ziel, keine Punkte.") if K.get("easy") else L.t("Nobody made it! Only distance and traps count.", "Keiner im Ziel! Nur Weite und Fallen zählen.") if K.get("none") else L.t("Round %d of %d", "Runde %d von %d") % [K.r, K.of]
	var t := Make.label(board, txt, Vector3(0, h / 2 - .85, .2), 72, UI.GOLD); t.pixel_size = .008; var top := 12.0; for i in m.ids: top = maxf(top, K.pts[i])
	var l: Array = m.ids.duplicate(); l.sort_custom(func(a: int, b: int) -> bool: return K.pts[a] > K.pts[b] or K.pts[a] == K.pts[b] and a < b); var y := h / 2 - 1.75 - rh * .2
	for i: int in l:
		var g: Array = K.gain.get(i, [0, 0, 0, 0]); var c := Game.me.color(i); var plus: int = g[0] + g[1] + g[2] + g[3]; var nm := Make.label(board, Game.me.nm(i), Vector3(-7.9, y, .1), 46, c.lightened(.35)); nm.pixel_size = .0085; nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		Make.box(board, Vector3(9.0, rh * .62, .1), Color("#5a3422"), Vector3(.1, y, -.08), .05); var b := Make.box(board, Vector3(1, rh * .56, .3), c, Vector3(-4.4, y, .05), .1); var e: Array = []
		var why := []; for q: Array in [[g[0], L.t("flag", "Ziel")], [g[1], L.t("furthest", "am weitesten") if K.get("none") else L.t("first", "Erster")], [g[3], L.t("solo", "allein")], [g[2], L.t("traps", "Fallen")]]: if q[0]: why.append("%s +%d" % [q[1], q[0]])
		var w := Make.label(board, "  ".join(why), Vector3(-4.1, y, .5), 46, UI.CREAM); w.pixel_size = .008; w.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var s := Make.label(board, str(K.pts[i]), Vector3(6.6, y, .1), 60, UI.CREAM); s.pixel_size = .0085; e = [b, (K.pts[i] - plus) / top * 9.0, K.pts[i] / top * 9.0, s, K.pts[i] - plus, K.pts[i]]; rows[i] = e; y -= rh

# ---------------------------------------------------------------- every frame
func show_all(dt: float) -> void:
	if not m.S.has("p") or not m.K.has("ph"): return
	vt += dt; vt = m.time if absf(vt - m.time) > .2 else lerpf(vt, m.time, 1 - exp(-5 * dt))
	var asp := get_viewport().get_visible_rect().size.aspect(); var o := Vector3(0, 2, 0); m._home = Transform3D(Basis(), o + Vector3(0, .8, maxf(13.3 / asp, 7.6) / tan(deg_to_rad(17)))).looking_at(o)
	objects(dt); people(dt); fingers(dt)
	if flag: for c in flag.get_children(): if c.has_meta("c"): var k: int = c.get_meta("c"); c.position.z = sin(vt * 5 - k * .9) * .06 * (k + 1)
	if ph == "pick": for k in lying: lying[k].rotation.y = sin(vt * 1.6 + k) * .5; lying[k].scale = Vector3.ONE * (1 + .04 * sin(vt * 4 + k * 2))
	if ph == "score":
		bt += dt; board.scale = Vector3.ONE * minf(1, .5 + bt * 3) * (1 + .06 * maxf(0, sin(minf(bt * 6, PI))))
		for i in rows: var e: Array = rows[i]; var u := smoothstep(.5, 1.5, bt); var w := maxf(.12, lerpf(e[1], e[2], u)); e[0].scale.x = w; e[0].position.x = -4.4 + w / 2; e[3].text = str(roundi(lerpf(e[4], e[5], u)))

func objects(dt: float) -> void:
	for n: int in things:
		var t: Dictionary = things[n]; var x: Node3D = t.n; t.age += dt; t.hit += dt; var c: Vector2 = t.c; var s := 1.0
		if t.age < .4 and m.time > .5: s = 1 + sin(t.age / .4 * PI) * .25 * (1 - t.age)
		x.scale = Vector3.ONE * s
		match t.k:
			D.SAW: x.get_node("spin").rotation.z = -vt * 9
			D.FAN: for g in x.get_children(): var b := g.get_node_or_null("blade"); if b: b.rotation.x = vt * 25
			D.BOOT: x.get_node("rope").rotation.z = D.swing(n, vt)
			D.LIFT: x.position.y = c.y + D.lift(n, vt)
			D.SPRING: var u := exp(-t.hit * 6) * sin(t.hit * 32) if t.hit < 1 else 0.0; x.get_node("pad").scale.y = 1 + u * .8
			D.TRAP: var g: Node3D = x.get_node("bar"); g.rotation.z = lerpf(g.rotation.z, -PI if n in m.S.s else 0.0, 1 - exp(-30 * dt))
			D.BISCUIT:
				var g: Node3D = x.get_node("cookie"); var a: float = vt - m.S.c[n] if m.S.c.has(n) else -1.0; g.visible = a < D.CRUMB
				if a >= 0 and a < D.CRUMB: g.position = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * .05
				elif t.get("full", true) and a >= D.CRUMB: FX.burst(self, Vector3(c.x, c.y + .2, 0), Color("#d79a4e"), 16, 4); Sfx.play("crack", 1.0, -4)
				t["full"] = g.visible; if a < 0: g.position = Vector3.ZERO
			D.TOASTER:
				var w := D.toast(n, vt); var far := 0.0
				for h: Array in m.haz.get(floori(c.x), []): if h[2] == n: far = h[5]
				var b: Node3D = t.shot; b.visible = w > .3 and w < absf(far); b.position = Vector3(c.x + w * signf(far), c.y, 0); b.rotation = Vector3(0, 0, -vt * 9 * signf(far)); if w < 0 or w > D.SHOT * D.TOAST - 2.5: x.scale = Vector3(1.12, .9, 1.1)

func people(dt: float) -> void:
	var k := 1 - exp(-28 * dt); var S := m.S
	for i in m.ids:
		if not S.p.has(i): continue
		var a: Array = S.p[i]; var f: Fig = m.figs[i]; var fl: int = a[2]; var play: bool = Game.me.flow.phase == "play"
		if dead.has(i):                                          # tumbles towards the camera and out of the picture
			var d: Dictionary = dead[i]; d.t += dt; d.v.y -= 26 * dt; f.position += d.v * dt; f.rotation += d.w * dt; f.visible = f.position.y > -9 and not d.t > 2.4; f.vel = Vector3.ZERO; f.air = true; continue
		f.visible = not fl & M.OUT and ph != "pick" and ph != "place"
		if ph == "score" and fl & M.DONE: f.visible = true
		if not f.visible: continue
		var z: float = .0 if m.ids.size() < 3 else ((i * 37) % 5 - 2) * .16; var to := Vector3(a[0].x, a[0].y, z); var v := Vector3(a[1].x, a[1].y, 0); if fl & M.DONE: v = Vector3.ZERO
		to += v * .012; f.position = to if f.position.distance_to(to) > 3 or not was.has(i) else f.position.lerp(to, k); was[i] = 1; f.air = not fl & M.GROUND_ and not fl & M.DONE; f.vel = v if fl & M.GROUND_ else v * .4
		f.rotation = Vector3(0, lerp_angle(f.rotation.y, a[3] * (1.15 if v.length() > .4 else .75) * (-1 if fl & M.WALL else 1), 1 - exp(-16 * dt)), 0)
		if play: f.mood = "cheer" if fl & M.DONE else ""

func fingers(dt: float) -> void:
	if not ph in ["pick", "place"]: return
	for i in m.S.h:
		var a: Array = m.S.h[i]; var h: Dictionary = hands[i]; var n: Node3D = h.n; n.visible = a[3] < 2; var z := 4.6 if ph == "pick" else 1.6; var to := Vector3(a[0].x, a[0].y, z)
		if n.position.distance_to(to) > 5: n.position = to
		n.position = n.position.lerp(to, 1 - exp(-24 * dt)); var key := str([a[1], a[2] if a[1] >= 0 else 0, ph]); var fr: Node3D = h.f
		if str(h.k) != key:
			h.k = key; if h.o: h.o.queue_free(); h.o = null
			for c in fr.get_children(): c.queue_free()
			if a[1] >= 0:
				var o := D.model(a[1], a[2]); add_child(o); h.o = o
				if ph == "place":
					var s := D.size(a[1], a[2]); for q: Array in [[Vector3(s.x + .1, .1, .1), Vector3(0, s.y / 2.0, 0)], [Vector3(s.x + .1, .1, .1), Vector3(0, -s.y / 2.0, 0)], [Vector3(.1, s.y + .1, .1), Vector3(s.x / 2.0, 0, 0)], [Vector3(.1, s.y + .1, .1), Vector3(-s.x / 2.0, 0, 0)]]: Make.box(fr, q[0], Game.me.color(i), q[1], .03).material_override = Make.mat(Game.me.color(i), .5, .6)
					if a[1] == D.BOOT: for q in 9: var an := -1.2 + q * .3; Make.add(fr, Make.ball(.09), Make.mat(Game.me.color(i), .5, .6), Vector3(sin(an), -cos(an), 0) * D.ROPE)
					if a[1] == D.FAN: for q in 4: var d: Vector2 = D.DIRS[a[2]] * (1.2 + q * 1.3); Make.add(fr, Make.ball(.13 - q * .015), Make.mat(Color.WHITE, .5, .5), Vector3(d.x, d.y, 0))
					if a[1] == D.TOASTER: for q in 5: Make.add(fr, Make.ball(.1), Make.mat(UI.GOLD, .5, .5), Vector3((1.2 + q * 1.2) * (-1 if a[2] % 2 else 1), 0, 0))
					if a[1] == D.LIFT: for q in 4: Make.add(fr, Make.ball(.1), Make.mat(UI.GOLD, .5, .5), Vector3(0, 1.0 + q * 1.0, 0))
		fr.visible = ph == "place" and a[3] == 1; h.g.scale = Vector3.ONE * (1.0 if ph == "pick" else .7)
		if h.o:
			h.o.visible = a[3] < 2
			if ph == "pick": h.o.position = n.position + Vector3(0, .5, -.3); h.o.scale = Vector3.ONE * .8
			else:
				var s := D.size(a[1], a[2]); var c := Vector2(roundi(a[0].x - s.x / 2.0), roundi(a[0].y - s.y / 2.0)) + Vector2(s) / 2.0; fr.position = Vector3(c.x, c.y, 1.3); h.o.position = h.o.position.lerp(Vector3(c.x, c.y, .25), 1 - exp(-26 * dt)) if h.o.position.distance_to(fr.position) < 4 else Vector3(c.x, c.y, .25)
				var bad: bool = not a[4]; h.o.scale = Vector3.ONE * (.92 if bad else 1.0); h.o.rotation.z = sin(vt * 30) * .05 if bad else 0.0; fr.scale = Vector3.ONE * (1 + .03 * sin(vt * 8)); for q in fr.get_children(): if q is MeshInstance3D and bad != q.get_meta("bad", false): q.set_meta("bad", bad); if not q.has_meta("m"): q.set_meta("m", q.material_override)
				for q in fr.get_children(): q.material_override = Make.mat(Color("#ff2a1a"), .5, 1.0) if bad else q.get_meta("m", q.material_override)

func effect(n: String, a: Array) -> void:
	match n:
		"act": if m.figs.has(a[0]): m.figs[a[0]].act(a[1])
		"at3": FX.word(self, Vector3(a[0].x, a[0].y, 5), a[1], a[2])
		"placed": pass
		"spring": if things.has(a[0]): things[a[0]].hit = 0.0
		"late": FX.word(self, m.figs[a[0]].position, ["Too slow!", "Zu langsam!"], UI.CREAM); dead[a[0]] = {"v": Vector3(0, 9, 5), "w": Vector3(2, 3, 5), "t": 0.0}
		"mouse":
			if vt - told > 6: told = vt; FX.word(self, Vector3(clampf(a[0].x, -7, 7), a[0].y, 1), ["Impossible! A mouse ate it.", "Unmöglich! Das fraß eine Maus."], UI.CREAM)
			FX.burst(self, Vector3(a[0].x, a[0].y, 1), Color("#d9b27c"), 18)
		"ko":
			var f: Fig = m.figs[a[0]]; var p := Vector3(a[2].x, a[2].y + .6, .3); f.act("hurt"); var k: int = a[1]; var c := Game.me.color(a[0])
			dead[a[0]] = {"v": Vector3(-signf(a[3].x + .01) * 3.5, 14, 6.5), "w": Vector3(3, 4, 9 * (1 if a[3].x < 0 else -1)), "t": 0.0}
			if k < 0: dead[a[0]].v = Vector3(0, 0, 0); Sfx.play("fall"); FX.burst(self, Vector3(p.x, -5.4, 1), Color("#e8d8b8"), 14, 9); return
			Sfx.play({D.SAW: "zap", D.TRAP: "clang", D.PINS: "pop", D.TOASTER: "sizzle"}.get(k, "hit")); Sfx.play("ouch"); FX.burst(self, p, c, 14, 8); Brawl.wave(self, p, 1.6, Color("#fff4dc"), .3, Vector3(PI / 2, 0, 0))
			if k == D.TOASTER: FX.burst(self, p, Color("#c98a45"), 10, 6)
