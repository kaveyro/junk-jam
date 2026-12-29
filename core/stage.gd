class_name Stage extends Node3D
# The attic with the old console: background of the lobby, and the podium at the end. In the lobby everybody can run around with their figure.
var figs := {}
var cam: Camera3D
var podium := []
var t := 0.0
var cart: Node3D
var party := {}                          # seat -> seconds of dancing
var _st := {}                            # seat -> {p, v, f, y, vy, home, to, wait, key, cnt, down}
var _mini := {}
var _final := false
const AREA := Rect2(-4.4, -3.2, 12.6, 6.4)

func _ready() -> void:
	var e := Make.world(self, Color("#8fb4c8"), Color("#c99a63"), false, Color("#ffe3b0"), Vector3(-40, -58, 0), 0); e.ambient_light_color = Color("#ead2bf"); e.ambient_light_energy = .56
	Fig.warm(); Make.add(self, Fig.mesh("attic/attic"), Fig.material(Color("#a56d42"), Color("#1f8a83"), Color("#8a5a35"), 0, .75))
	var c := Node3D.new(); c.position = Vector3(1.5, 0, -7.0); add_child(c)          # the console
	Make.box(c, Vector3(10, 2.4, 4.6), Color("#efe0bf"), Vector3(0, 1.3, 0), .5); Make.box(c, Vector3(10.1, .5, 4.7), Color("#5c3b2a"), Vector3(0, .5, 0), .2, .6)
	for i in 4: Make.box(c, Vector3(.38, .1, 3.7), [Color("#8c3f22"), UI.ORANGE, UI.GOLD, UI.TEAL][i], Vector3(-4.0 + i * .46, 2.46, 0), .04); Make.box(c, Vector3(.38, 1.3, .1), [Color("#8c3f22"), UI.ORANGE, UI.GOLD, UI.TEAL][i], Vector3(-4.0 + i * .46, 1.55, 2.28), .04)
	Make.box(c, Vector3(4.6, .3, 1.7), Color("#2b1d18"), Vector3(.6, 2.4, -.4), .1)
	for i in 2: Make.add(c, Make.tube(.42, .48, .5), Make.mat([Color("#ee4b3a"), UI.TEAL][i]), Vector3(3.3 + i * 1.0, 2.5, 1.2)); Make.add(c, Make.ring(.2, .34), Make.mat(Color("#2b1d18")), Vector3(3.2 + i * .95, 1.55, 2.3), Vector3.ONE, Vector3(PI / 2, 0, 0))
	Make.add(c, Make.ball(.16), Make.mat(Color("#ff4a2a"), .3, 3.0), Vector3(4.2, 2.5, -1.3))
	cart = Node3D.new(); cart.position = Vector3(.6, 3.4, -.4); c.add_child(cart)
	Make.box(cart, Vector3(3.9, 3.0, 1.1), Color("#4c4a52"), Vector3.ZERO, .18); Make.box(cart, Vector3(3.2, 1.9, .1), UI.GOLD, Vector3(0, .25, .54), .1); Make.box(cart, Vector3(3.2, .5, .12), UI.ORANGE, Vector3(0, -.2, .55), .05)
	for s: float in [-1.0, 1.0]: Make.add(cart, Make.ball(.34), Make.mat(Color("#fbf6ea"), .3), Vector3(s * .45, .55, .6), Vector3(1, 1, .4)); Make.add(cart, Make.ball(.17), Make.mat(Color("#241a18"), .2), Vector3(s * .45 + .05, .5, .73), Vector3(1, 1, .4))
	_light()
	cam = Camera3D.new(); add_child(cam); cam.fov = 38; cam.look_at_from_position(Vector3(0, 4.6, 14), Vector3(0, 1.95, -2)); cam.current = true
	refresh()

func _light() -> void:                   # the sun falls through the dusty window
	var w := OmniLight3D.new(); w.position = Vector3(6.4, 8.8, -8.2); w.omni_range = 13; w.light_energy = 1.1; w.light_color = Color("#ffe6b0"); add_child(w)
	var b := OmniLight3D.new(); b.position = Vector3(-1.6, 9.6, -4.4); b.omni_range = 15; b.light_energy = .8; b.light_color = Color("#ffb867"); add_child(b); Make.add(self, Make.ball(.3), Make.mat(Color("#ffd98a"), .3, 1.6), Vector3(-1.6, 10.2, -5.2))
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = "shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled; void fragment() { float e = smoothstep(0.0, .25, UV.x) * smoothstep(1.0, .75, UV.x); ALBEDO = vec3(1.0, .84, .5) * e * pow(1.0 - UV.y, 1.3) * (.15 + .03 * sin(TIME * .7 + UV.x * 5.0)); }"
	for i in 3:
		var im := ImmediateMesh.new(); im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP); var a := 6.6 + (i - 1) * 1.15; var q := -1.5 + i * 2.2
		for p: Array in [[Vector3(a - .55, 9.4 + (.5 if i == 1 else 0.0), -10.4), Vector2(0, 0)], [Vector3(a + .55, 9.4 + (.5 if i == 1 else 0.0), -10.4), Vector2(1, 0)], [Vector3(q - .9, 0, 2.5), Vector2(0, 1)], [Vector3(q + 1.1, 0, 2.5), Vector2(1, 1)]]: im.surface_set_uv(p[1]); im.surface_add_vertex(p[0])
		im.surface_end(); Make.add(self, im, m).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if DisplayServer.get_name() == "headless": return
	var d := CPUParticles3D.new(); d.amount = 60; d.lifetime = 14; d.preprocess = 14; d.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; d.emission_box_extents = Vector3(8, 4, 5); d.position = Vector3(2, 5, -3); d.gravity = Vector3(0, -.03, 0); d.initial_velocity_max = .18; d.spread = 180
	var s := SphereMesh.new(); s.radius = .025; s.height = .05; s.radial_segments = 5; s.rings = 3; d.mesh = s; d.material_override = Make.mat(Color("#fff0c4"), .9, .9); d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(d)

func refresh() -> void:                  # somebody came, left or changed clothes
	var g := Game.me; var n := g.seats.size(); var ids := g.seat_ids()
	if g.flow.phase == "final":
		if not _final: _podium()
		return
	for id: int in figs.keys(): if not id in ids: figs[id].queue_free(); figs.erase(id); _st.erase(id); if _mini.has(id): _undress(id)
	for i in n:
		var s: Dictionary = g.seats[i]; var home := Vector3((i - (n - 1) / 2.0) * minf(1.9, 12.4 / maxf(1, n)) + 1.8, 0, -.7 + (i % 2) * 1.5); var key := str([s.name, s.col, s.get("look")]); var o: Dictionary = _st.get(s.id, {})
		if o.is_empty(): o = {"p": home + Vector3(0, 0, 0), "v": Vector3.ZERO, "f": -home.x * .03, "y": 5.0 if _st.size() and t > .5 else 0.0, "vy": 0.0, "to": home, "wait": randf_range(2, 9), "key": "", "cnt": g.pad(s.id).cnt.duplicate(), "down": 0.0, "seen": -9.0}; _st[s.id] = o
		o.home = home
		if o.key != key:
			var old: Fig = figs.get(s.id); var f := Fig.of(s.id); f.lively = true; f.position = o.p; f.rotation.y = o.f; f.tag.position.y += .34 * (i % 2); add_child(f); figs[s.id] = f; o.key = key
			if old: old.queue_free(); f.act("hop"); FX.burst(self, o.p + Vector3.UP, g.color(s.id), 8, 4)

func _podium() -> void:
	_final = true; for f in figs.values(): f.queue_free()
	figs.clear(); var o := order()
	for i in o.size():
		var x: float = [0.0, -2.6, 2.6][i] if i < 3 else [-4.4, 4.4, -5.6, 5.6, -6.75][mini(i - 3, 4)]; var h: float = [2.4, 1.6, 1.0][i] if i < 3 else .0
		if h > 0: Make.box(self, Vector3(2.4, h, 2.2), [UI.GOLD, Color("#c9c5bd"), Color("#c07a45")][i], Vector3(x, h / 2, 1), .12); Make.label(self, str(i + 1), Vector3(x, h / 2, 2.25), 110, UI.DARK, false)
		var f := Fig.of(o[i]); f.position = Vector3(x, h, 1.0 if i < 3 else 1.6); f.mood = "cheer" if i < 3 else "wave" if i % 2 else "sad"; if i >= 3: f.gaze = Vector3(0, 3.6, 1); f.rotation.y = -signf(x) * .45
		add_child(f); figs[o[i]] = f
	if DisplayServer.get_name() == "headless": return
	for k in 4:
		var p := CPUParticles3D.new(); p.mesh = Make.round_box(Vector3(.16, .02, .1), .01); p.material_override = Make.mat([UI.GOLD, UI.TEAL, UI.ORANGE, Color("#ff7fb6")][k]); p.amount = 34; p.lifetime = 6; p.preprocess = 3; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(8, .5, 3); p.position = Vector3(0, 9.5, 0)
		p.gravity = Vector3(0, -1.2, 0); p.initial_velocity_max = .8; p.spread = 180; p.angular_velocity_min = -300; p.angular_velocity_max = 300; p.particle_flag_rotate_y = true; p.damping_min = .3; p.damping_max = .5; add_child(p)

static func order() -> Array:          # final ranking: cartridges on the board, then coins
	var g := Game.me; var c: Dictionary = g.flow.get("carts", {}); var a := g.seat_ids()
	a.sort_custom(func(x: int, y: int) -> bool: return [c.get(x, []).size(), g.coins.get(x, 0)] > [c.get(y, []).size(), g.coins.get(y, 0)])
	return a

func _undress(id: int) -> void:
	if Game.me.seat(id).get("kind", "") == "kbm" and Game.me.local(Game.me.seat(id)): Cfg.d.look = Game.me.seat(id).look.duplicate(); Cfg.save()
	if is_instance_valid(_mini.get(id)): _mini[id].queue_free()
	_mini.erase(id)
func dress(id: int) -> void:             # button C: change clothes
	var g := Game.me; var s := g.seat(id)
	if g.hud._dlg != "" or not g.local(s): return
	if s.kind in ["kbm", "kb2"] and g.paddev(s) < 0: Builder.open(g.hud, id); return
	if _mini.has(id): _undress(id); Sfx.play("pop"); return
	var m := Builder.Mini.new(); m.id = id; m.stage = self; _mini[id] = m; g.hud.screen.add_child(m); Sfx.play("pop")

func _process(dt: float) -> void:
	t += dt; dt = minf(dt, .05); cart.position.y = 3.4 + absf(sin(t * 1.3)) * .16; cart.rotation.z = sin(t * 7) * .012 + (sin(t * 40) * .03 if fmod(t, 5.0) < .25 else 0.0)
	if Game.me.flow.phase != "lobby" or is_queued_for_deletion(): return
	var ids := figs.keys()
	for id: int in ids: _play(id, dt)
	_share(dt)
	for i in ids.size(): for j in range(i + 1, ids.size()):       # bumping into each other
		var a: Dictionary = _st[ids[i]]; var b: Dictionary = _st[ids[j]]; var d: Vector3 = b.p - a.p; d.y = 0; var l := d.length()
		if l > 1.05 or l < .001 or absf(a.y - b.y) > 1.2: continue
		d /= l; var k := (1.05 - l) / 2; a.p -= d * k; b.p += d * k; var hit: float = (a.v - b.v).dot(d)
		if hit > 4.5: b.v += d * hit * .9; a.v -= d * hit * .4; b.vy = 4.0; b.y = maxf(b.y, .02); b.down = .5; figs[ids[j]].act("hurt"); figs[ids[i]].act("punch"); Sfx.play("hit", randf_range(.9, 1.2), -8); FX.burst(self, b.p + Vector3.UP, Color.WHITE, 5, 4)
		elif hit > .5: figs[ids[j]].gaze = a.p + Vector3.UP * 1.2; b.seen = t

# Guests see the same lobby: the host tells ten times a second where people walk (not bots, not who stands still).
var _told := {}; var _tell := 0.0
func _share(dt: float) -> void:
	var g := Game.me; _tell -= dt
	if _tell > 0 or not g.is_host() or g.seats.all(func(s: Dictionary) -> bool: return s.peer == g.net.id()): return
	_tell = .1; var d := {}
	for id: int in _st:
		if g.is_bot(g.seat(id)): continue
		var o: Dictionary = _st[id]; var m := g.pad(id).move; var a := [snappedf(o.p.x, .02), snappedf(o.p.z, .02), snappedf(m.x, .1), snappedf(m.y, .1), g.pad(id).cnt.slice(0, 3)]
		if o.to == null and _told.get(id) != a: _told[id] = a; d[id] = a
	if d: g.net.send(["walk", d], 0, true)
func walk(d: Dictionary) -> void:         # guest
	for id: int in d:
		var o: Dictionary = _st.get(id, {}); var a: Array = d[id]
		if o.is_empty(): continue
		var p := Vector3(a[0], 0, a[1]); o.to = null; o.wait = 7.0
		if Game.me.local(Game.me.seat(id)):
			if o.p.distance_to(p) > 2.5: o.p = p
			continue
		o.net = p; o.move = Vector2(a[2], a[3]); o.ncnt = a[4]

func _play(id: int, dt: float) -> void:
	var o: Dictionary = _st[id]; var f: Fig = figs[id]; var p := Game.me.pad(id); var move := p.move if not _mini.has(id) and Game.me.hud._dlg == "" else Vector2.ZERO
	var hit := [false, false, false]; var cnt: Array = o.get("ncnt", p.cnt)
	if o.has("net"): move = o.move; o.p = (o.p as Vector3).lerp(o.net + Vector3(move.x, 0, move.y) * .3, 1 - exp(-7 * dt))
	for i in 3: hit[i] = cnt[i] != o.cnt[i]; o.cnt[i] = cnt[i]
	if hit[2]: dress(id)
	o.down = maxf(0, o.down - dt); o.wait -= dt; party[id] = party.get(id, 0.0) - dt
	var want := Vector3(move.x, 0, move.y) * 5.5
	if move.length() > .2: o.to = null; o.wait = 7.0; o.seen = t - 3
	elif o.wait < 0 and party[id] <= 0:      # nobody steers: stroll about, go home
		o.wait = randf_range(3, 10); o.to = o.home if o.to != o.home or randf() < .4 else o.home + Vector3(randf_range(-1.6, 1.6), 0, randf_range(-1.6, 1.4))
	if move.length() <= .2 and o.to is Vector3: var d: Vector3 = o.to - o.p; d.y = 0; want = d.limit_length(1.0) * 2.4 if d.length() > .12 else Vector3.ZERO
	if o.down > 0: want = Vector3.ZERO
	o.v = (o.v as Vector3).move_toward(want, (14.0 if o.down > 0 else 34.0) * dt); o.p += o.v * dt; o.p.x = clampf(o.p.x, AREA.position.x, AREA.end.x); o.p.z = clampf(o.p.z, AREA.position.y, AREA.end.y)
	if not _mini.has(id) and Game.me.hud._dlg == "":
		if hit[0] and o.y <= 0: o.vy = 8.5; o.y = .01; f.act("jump"); Sfx.play("jump", randf_range(.9, 1.1), -10)
		if hit[1]: o.v += Vector3(sin(o.f), 0, cos(o.f)) * 9; f.act("punch"); Sfx.play("whoosh", 1.1, -10)
	if o.y > 0: o.vy -= 24 * dt; o.y += o.vy * dt; if o.y <= 0: o.y = 0.0; f.act("land")
	if o.v.length() > .5 and o.down <= 0: o.f = rotate_toward(o.f, atan2(o.v.x, o.v.z), 12 * dt)
	elif o.v.length() <= .5: o.f = rotate_toward(o.f, -o.p.x * .04, 2.5 * dt)
	f.position = o.p + Vector3.UP * o.y; f.rotation.y = o.f; f.vel = o.v; f.air = o.y > .05; f.mood = "stun" if o.down > .1 else "cheer" if party[id] > 0 or p.held & 1 and o.y <= 0 and p.held & 2 else ""
	if t - o.seen > 3.0: o.seen = t + randf_range(0, 2); var a := figs.values(); var q: Fig = a[randi() % a.size()]; f.gaze = null if q == f or randf() < .3 else cam.position if randf() < .4 else q.position + Vector3.UP * 1.2
