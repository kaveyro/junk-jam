class_name SPic
# What a player sees and hears: eyes, gun in hand, the others, shots, chips, flour clouds. Only looks at K, S and events.
class Swarm:                      # many small things in one draw call: [position, velocity, life, colour, size, spin]
	var a: Array = []
	var mm := MultiMesh.new()
	var top := 0
	func _init(to: Node3D, mesh: Mesh, n: int, glow := false) -> void:
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = n; mm.visible_instance_count = 0; top = n
		var i := MultiMeshInstance3D.new(); i.multimesh = mm; var t := StandardMaterial3D.new(); t.vertex_color_use_as_albedo = true; t.vertex_color_is_srgb = true; t.roughness = .5
		if glow: t.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		i.material_override = t; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.custom_aabb = AABB(Vector3(-60, -10, -60), Vector3(120, 40, 120)); to.add_child(i)
var s: Shooter
var m: SMap
var cam: Camera3D
var hud: SHud
var now := 0.0                   # the moment that is shown of the others
var who := 0                     # through whose eyes
var alive := false
var _snaps: Array = []
var _lt := -1.0
var _show := {}                  # seat -> [pos, look, flags, gun, hp, kit, life] interpolated
var guns := {}                   # seat -> [MeshInstance3D, gun]
var hand: Node3D
var hand_m: MeshInstance3D
var flash: MeshInstance3D
var _hand_gun := -1
var _kick := 0.0
var _bob := 0.0
var _sway := Vector2.ZERO
var _dip := 0.0
var _roll := 0.0
var _fov := 64.0
var _old_look := Vector2.ZERO
var chips: Swarm
var lines: Swarm
var darts: Swarm
var puffs: Swarm
var fly := {}                    # key -> {b, n}
var spots := {}
var heals: Array = []
var ears: Array = []
var _ear := 0
var _steps := {}
var _dead_at := {}
var killer := 0
var died := -9.0
var white := 0.0
var seen_at := {}                # enemy -> last time he gave himself away (small map)
var cart: Node3D
var ground: ShaderMaterial
var _seat_view := 0

func start(shooter: Shooter) -> void:
	s = shooter; m = s.m; ground = SLook.scene(s, m, s.knob.has("dark")).material_override
	cam = Camera3D.new(); cam.fov = _fov; cam.near = .04; cam.far = 220; s.add_child(cam); cam.current = true; s.cam = cam
	for i: int in s.ids:
		var f := Fig.of(i, s.team.get(i, -1)); f.set_dark(s.knob.has("dark")); s.add_child(f); s.figs[i] = f; f.visible = false
		if s.team: for q in f.get_children(): if q is MeshInstance3D and q.mesh is TorusMesh: q.material_override = Make.mat(Game.TEAMS[s.team[i]], .4, .6)
		var g := MeshInstance3D.new(); g.material_override = SBake.shader_mat(); f.add_child(g); guns[i] = [g, -1]
	hand = Node3D.new(); cam.add_child(hand); hand_m = MeshInstance3D.new(); hand_m.material_override = SBake.shader_mat(); hand_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; hand.add_child(hand_m)
	flash = MeshInstance3D.new(); var b := SBake.new()
	for i in 5: b.cyl(.0, .03, .24 + .08 * (i % 2), Vector3(sin(i * TAU / 5), cos(i * TAU / 5), 0) * .1, Color("#ffe08a"), 10, 5, Basis(Vector3.BACK, -i * TAU / 5))
	b.ball(.06, Vector3.ZERO, Color("#fff6d0"), 10, Vector3.ONE, Vector3.ZERO, 8)
	flash.mesh = b.done(); flash.material_override = SBake.shader_mat(); flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; hand.add_child(flash); flash.visible = false
	var cb := SBake.new(); cb.box(Vector3.ONE * .1, Vector3.ZERO, Color.WHITE, 0, .02); chips = Swarm.new(s, cb.done(), 220); lines = Swarm.new(s, BoxMesh.new(), 40, true); var d := SBake.new(); d.cyl(.03, .03, .2, Vector3.ZERO, Color.WHITE, 0, 6, Basis(Vector3.RIGHT, PI / 2)); darts = Swarm.new(s, d.done(), 70)
	var pm := SphereMesh.new(); pm.radial_segments = 14; pm.rings = 7; puffs = Swarm.new(s, pm, 110)
	for i in 14: var p := AudioStreamPlayer3D.new(); p.unit_size = 7; p.max_distance = 55; p.attenuation_filter_cutoff_hz = 20500; s.add_child(p); ears.append(p)
	for h in m.heals:
		var bk := SBake.new(); bk.box(Vector3(.75, .1, .3), Vector3.ZERO, Color("#f0b58a"), 0, .04); bk.box(Vector3(.28, .11, .26), Vector3.UP * .012, Color("#fff4e4"), 0, .02); var n := Make.add(s, bk.done(), SBake.shader_mat(), h + Vector3.UP * .7); heals.append(n)
	if s.S.has("cart"): _cart()
	var cl := CanvasLayer.new(); cl.layer = 5; s.add_child(cl); hud = SHud.new(); hud.s = s; hud.pic = self; hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(hud)

func _cart() -> void:
	cart = Node3D.new(); s.add_child(cart); var b := SBake.new(); var side := Basis(Vector3.BACK, PI / 2)
	b.box(Vector3(1.3, .16, 1.9), Vector3(0, .42, 0), Color("#d9a566"), 1, .05); b.box(Vector3(1.3, .42, .1), Vector3(0, .66, .9), Color("#ee8a3a"), 0, .03); b.box(Vector3(1.3, .42, .1), Vector3(0, .66, -.9), Color("#ee8a3a"), 0, .03)
	for x: float in [-.68, .68]: for z: float in [-.62, .62]: b.cyl(.27, .27, .16, Vector3(x, .28, z), Color("#46404c"), 0, 16, side); b.cyl(.13, .13, .18, Vector3(x, .28, z), Color("#ffcf3a"), 0, 10, side)
	for i in 3: b.cyl(.5 - i * .13, .52 - i * .13, .3, Vector3(0, .65 + i * .3, 0), [Color("#fff1dc"), Color("#ff9cc0"), Color("#fff1dc")][i], 0, 22)
	for i in 8: b.ball(.07, Vector3(sin(i * TAU / 8) * .44, .84, cos(i * TAU / 8) * .44), Color("#e2323c"), 0, Vector3.ONE, Vector3.ZERO, 8)
	b.cyl(.03, .03, .3, Vector3(0, 1.66, 0), Color("#35c8d8"), 0, 8); b.ball(.06, Vector3(0, 1.86, 0), Color("#ffd25a"), 10, Vector3(1, 1.5, 1))
	Make.add(cart, b.done(), SBake.shader_mat())

# ---------------------------------------------------------------- sound
func ear(n: String, pitch: float, at: Vector3, db := 0.0) -> void:
	var st := Sfx.snd(n)
	if st == null or Game.testing: return
	_ear = (_ear + 1) % ears.size(); var p: AudioStreamPlayer3D = ears[_ear]; p.stream = st; p.position = at; p.pitch_scale = clampf(pitch * randf_range(.95, 1.05), .3, 4); p.volume_db = db; p.play()
func snd(n: String, pitch := 1.0, db := 0.0) -> void: Sfx.play(n, pitch, db)

# ---------------------------------------------------------------- what I do myself is seen at once
func own(id: int, c: SCtl) -> void:
	for e: Array in c.out:
		match e[0]:
			"shot": _shot(id, e[1], e[2], e[3], e[4], true)
			"jump": snd("jump", 1.2, -14)
			"land": _dip = clampf(-e[1] * .016, .04, .22); snd("step", .7, -4)
			"spring": snd("boost", 1.3, -6)
			"load": snd("reload", 1.0, -4)
			"loaded": snd("tick", .8, -4)
			"empty": snd("empty", 1.0, -4)
			"draw": snd("tick", 1.4, -8); _kick = -.5
			"ab": if e[1] == "dash": snd("whoosh", 1.2)

func shown(id: int) -> Array: return _show.get(id, [])

func event(e: Array) -> void:
	match e[0]:
		"s": if not s.ctls.has(e[1]): _shot(e[1], e[2], e[3], e[4], e[5], false)
		"h": _hurt(e[1], e[2], e[3], e[4])
		"d": _death(e[1], e[2], e[3], e[4])
		"x":
			if fly.has(e[1]):
				var f: Dictionary = fly[e[1]]; fly.erase(e[1]); f.n.queue_free()
				if f.b.gi >= 0 and SGuns.g(f.b.gi).has("paint"): ear("splash", 1.6, e[2], -10); chip(e[2], f.c, 5, 3)
				elif f.b.gi >= 0: chip(e[2], f.c, 7, 4); ear("hit", 1.4, e[2], -8)
		"t": _throw({"by": e[1], "gi": -1, "k": e[2], "p": e[3], "v": e[4], "gr": SGuns.THROW[e[2]][1], "hop": 1 if e[2] == "flash" else 0, "walls": e[2] != "blob", "t": 0.0}, e[5]); ear("whoosh", 1.0, e[3], -4)
		"bo":
			if e[3] >= 0: FX.boom(s, e[1], e[2] * .75); chip(e[1], Color(SGuns.g(e[3]).col), 24, 8); ear("splash" if e[3] == SGuns.no("balloon") else "boom", 1.2, e[1], 2)
			else: var pc: Color = Game.TEAMS[s.team.get(e[4], 0)]; FX.ring(s, e[1], e[2] * 1.3, pc); chip(e[1], pc, 26, 7, 1.6); ear("splash", .8, e[1], 3)      # a paint bomb
		"k": if s.ctls.has(e[1]): s.ctls[e[1]].v += e[2]; s.ctls[e[1]].ground = false
		"pf": ear("whoosh", .6, e[1]); chip(e[1], Color("#f4efe4"), 20, 5)
		"fl": var w: float = s.dazzle(e[1], cam.position, -cam.basis.z) if alive and s.foe(e[2], who) else 0.0; white = maxf(white, w); ear("crack", 1.3, e[1], 4); FX.boom(s, e[1] + Vector3.UP * .3, 1.2)
		"hl": ear("ding", 1.2, e[2]); chip(e[2] + Vector3.UP * .6, Color("#8fe07a"), 14, 4)
		"ld": ear("gong", 1.8, s.figs[e[1]].position, -6)
		"cl": ear("ding", .6, s.figs[e[1]].position)
		"so": ear("splash", .7, s.figs[e[1]].position)
		"ds": if e[1] != who: ear("whoosh", 1.2, s.figs[e[1]].position)

func chip(at: Vector3, c: Color, n: int, sp: float, size := 1.0) -> void:
	for i in n:
		if chips.a.size() >= chips.top: chips.a.pop_front()
		chips.a.append([at, Vector3(randf_range(-1, 1), randf_range(.1, 1.3), randf_range(-1, 1)) * sp, randf_range(.5, 1.1), c.lightened(randf() * .3), randf_range(.5, 1.2) * size, randf() * 9])

func muzzle(id: int, gi: int) -> Vector3:
	var z: float = SGuns.MUZ[SGuns.ID[gi]]
	if id == who and alive: return hand_m.global_transform * Vector3(0, .09, z)
	var g: MeshInstance3D = guns[id][0]; return g.global_transform * Vector3(0, .09, z) if s.figs[id].visible else s.figs[id].position + Vector3.UP

func gun_color(id: int, gi: int) -> Color: return Game.TEAMS[s.team[id]] if SGuns.g(gi).has("paint") and s.team else Color(SGuns.g(gi).col)

func _shot(id: int, gi: int, yaw: float, pitch: float, n: int, mine: bool) -> void:
	var g := SGuns.g(gi); var sh: Array = _show.get(id, []); if not mine and sh.is_empty(): return
	var from: Vector3 = s.ctls[id].p + Vector3.UP * s.ctls[id].eye() if mine else sh[0] + Vector3.UP * (.92 if sh[2] & SCtl.DUCK else 1.45); var mz := muzzle(id, gi); var c := gun_color(id, gi); var shot: String = g.get("shot", "")
	if id == who: _kick = 1.0; if shot in ["", "ball"]: flash.visible = true; flash.rotation.z = randf() * 3; flash.scale = Vector3.ONE * (randf_range(.5, .8) if g.c < .2 else 1.1); flash.set_meta("t", .045)
	if mine or id == who: snd(g.snd[0], g.snd[1], -5)
	else: ear(g.snd[0], g.snd[1], from, 2); seen_at[id] = s.time
	if not mine and shot == "melee": s.figs[id].act("punch")
	match shot:
		"":
			for i in int(g.get("n", 1)):
				var d := SGuns.dir(yaw, pitch)
				if g.has("n"): var e := SGuns.pellet(id, n, i, g.ps); d = SGuns.dir(yaw + e.x, pitch + e.y)
				var far := m.ray(from, d, 90.0); var nr := m.rn; var solid := m.rc >= 0
				if s.S.has("cart"): var tc := m._cyl(s._bar(), from, d, far); if tc > 0: far = tc; solid = false
				for t: int in s.ids:
					if t == id or not _show.has(t) or not _show[t][2] & Shooter.ON or not s.foe(id, t): continue
					var p: Vector3 = _show[t][0]; var r := Shooter.ray_fig(from, d, Vector4(p.x, p.y, p.z, 1.0 if _show[t][2] & SCtl.DUCK else 0.0), far)
					if r.x > 0: far = r.x; solid = false
				var to := from + d * far
				if lines.a.size() < lines.top: lines.a.append([mz, (to - mz).normalized() * 170, (to - mz).length() / 170, c.lightened(.35), .022 if id == who else .03, 0.0])
				if solid:
					chip(to, c.lerp(Color("#e8dcc0"), .4), 3 if g.has("n") else 4, 2.2, .55)
					if darts.a.size() >= darts.top: darts.a.pop_front()
					darts.a.append([to - d * .05, d + nr * -.2, c])
		"ball":
			for i in int(g.get("n", 1)): var e := SGuns.pellet(id, n, i, g.get("ps", 0.0)); var d := SGuns.dir(yaw + e.x, pitch + e.y); _throw({"by": id, "gi": gi, "k": SGuns.ID[gi], "p": from + d * .3, "v": d * g.vel, "gr": g.grav, "hop": g.get("hop", 0), "t": 0.0, "off": mz - from - d * .3}, id * 100000 + n % 20000 * 5 + i)

static var _bm := {}
func _throw(b: Dictionary, key: int) -> void:
	var c: Color = gun_color(b.by, b.gi) if b.gi >= 0 else Game.TEAMS[s.team.get(b.by, 0)] if b.k == "blob" else Color("#efe6d2"); var k: String = b.k + c.to_html()
	if not _bm.has(k):
		var q := SBake.new()
		match b.k:
			"toast": q.box(Vector3(.4, .09, .42), Vector3.ZERO, Color("#8a4f22"), 0, .04); q.box(Vector3(.32, .1, .34), Vector3.ZERO, Color("#e8b56a"), 0, .03)
			"duck": q.ball(.24, Vector3.ZERO, c, 0, Vector3(1, .8, 1.1)); q.ball(.16, Vector3(0, .24, .12), c); q.ball(.07, Vector3(0, .22, .3), Color("#ff7a1f"), 0, Vector3(1.4, .5, 1))
			"balloon": q.ball(.24, Vector3.ZERO, c, 0, Vector3(1, 1, 1.15))
			"smoke": q.ball(.2, Vector3.ZERO, Color("#efe6d2"), 8); q.cyl(.05, .11, .14, Vector3.UP * .2, Color("#b98a57"), 8, 8)
			"flash": q.ball(.15, Vector3.ZERO, Color("#fff6c8"), 10); q.cyl(.07, .07, .16, Vector3.DOWN * .17, Color("#a9adb5"), 7, 10)
			"blob": q.ball(.26, Vector3.ZERO, c, 10)
			_: q.ball(.13 if b.k == "spray" else .22, Vector3.ZERO, c, 0, Vector3.ONE, Vector3.ZERO, 8)
		_bm[k] = q.done()
	if fly.has(key): fly[key].n.queue_free()
	var n := Make.add(s, _bm[k], SBake.shader_mat(), b.p); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; fly[key] = {"b": b, "n": n, "c": c}

func _hurt(id: int, by: int, dmg: int, head: bool) -> void:
	var p: Vector3 = _show[id][0] + Vector3.UP * 1.1 if _show.has(id) else Vector3.ZERO
	if id != who or not alive: s.figs[id].act("hurt"); chip(p, Game.TEAMS[s.team[id]] if s.team else Game.me.color(id), 6 if dmg > 30 else 3, 3.5)
	if by == who and id != who: hud.hit(id, p, dmg, head); snd("tick" if not head else "ding", 1.5 if not head else 1.7, 0)
	if id == who and alive: hud.ouch(_show[by][0] if _show.has(by) and by != id else p, dmg); snd("hit", .9, -3); _roll += .05 * (1 if randf() < .5 else -1)

func _death(id: int, by: int, gi: int, head: bool) -> void:
	var p: Vector3 = _show[id][0] if _show.has(id) else s.figs[id].position; var c: Color = Game.TEAMS[s.team[id]] if s.team else Game.me.color(id)
	_dead_at[id] = Time.get_ticks_msec() / 1000.0; s.figs[id].position = p; s.figs[id].visible = true; s.figs[id].act("break"); chip(p + Vector3.UP, c, 26, 7, 1.8); chip(p + Vector3.UP, Color("#fff4dc"), 8, 6, 1.4); ear("crack", 1.1, p, 2)
	hud.kill(by, id, gi, head)
	if by == who and by != id: snd("coin", 1.2); hud.big_kill(id)
	if id == who: killer = by; died = Time.get_ticks_msec() / 1000.0; snd("wrong", .8, -6)

# ---------------------------------------------------------------- every picture
func _blend(dt: float) -> void:
	if s.time != _lt: _lt = s.time; _snaps.append([s.time, s.S.p]); while _snaps.size() > 14: _snaps.pop_front()
	if _snaps.is_empty(): return
	var goal: float = _snaps[-1][0] - (.1 if Game.me.net.client else .034); now += dt; var err := goal - now; now = goal if absf(err) > .4 else now + err * minf(1, dt * 4)
	var a: Array = _snaps[0]; var b: Array = _snaps[-1]
	for i in range(_snaps.size() - 1, 0, -1): if _snaps[i - 1][0] <= now: a = _snaps[i - 1]; b = _snaps[i]; break
	var k := clampf((now - a[0]) / maxf(.001, b[0] - a[0]), 0, 1)
	for id: int in b[1]:
		var y: Array = b[1][id]; var x: Array = a[1].get(id, y)
		if x[6] != y[6] or x[0].distance_to(y[0]) > 4: x = y
		_show[id] = [x[0].lerp(y[0], k), Vector2(lerp_angle(x[1].x, y[1].x, k), lerpf(x[1].y, y[1].y, k)), y[2], y[3], y[4], y[5], y[6], (y[0] - x[0]) / maxf(.02, b[0] - a[0])]

func _choose() -> void:                   # through whose eyes do I look?
	var me: int = s.me()
	if Game.testing: me = s.ids[clampi(_seat_view, 0, s.ids.size() - 1)]
	if not me in s.ids: me = s.ids[0]
	var lives := func(i: int) -> bool: return _show.has(i) and _show[i][2] & Shooter.ON != 0
	if lives.call(me): who = me; alive = true; return
	alive = false
	if Time.get_ticks_msec() / 1000.0 - died < 2.2 or not s.S.get("watch", false): who = me; return
	var mates := s.ids.filter(func(i: int) -> bool: return i != me and lives.call(i) and not s.foe(me, i))
	if mates.is_empty(): mates = s.ids.filter(lives)
	if mates.is_empty(): who = me; return
	if not who in mates: who = mates[0]
	alive = true

func view(dt: float) -> void:
	if not s.S.has("p"): return
	for x in OS.get_cmdline_user_args(): if Game.testing and x.begins_with("eye="): _seat_view = int(x.substr(4))
	if Game.testing and "draws" in OS.get_cmdline_user_args() and Engine.get_process_frames() % 40 == 0: push_error("draws=%d prims=%d nodes=%d view=%.2fms" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.TIME_PROCESS) * 1000])
	_blend(dt); _choose(); _figures(dt); _camera(dt); _things(dt); hud.queue_redraw()

func ctl() -> SCtl:                       # whose gun is this? only known for people here and for bots of the host
	return s.ctls.get(who) if s.ctls.has(who) else s.bots[who].ctl if s.bots.has(who) else null

var _far_t := 0.0
var _shad := {}                           # seat -> [on, [parts with a shadow]]
func _shade(id: int, on: bool) -> void:
	if not _shad.has(id): _shad[id] = [true, s.figs[id].find_children("*", "GeometryInstance3D", true, false).filter(func(n: GeometryInstance3D) -> bool: return n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)]
	if _shad[id][0] == on: return
	_shad[id][0] = on
	for n in _shad[id][1]: if is_instance_valid(n): n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func _figures(dt: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	_far_t -= dt
	if _far_t <= 0:                      # only close figures throw a shadow, far ones have their ring
		_far_t = .4
		for i: int in s.figs: _shade(i, s.figs[i].position.distance_to(cam.position) < 11)
	for i: int in _show:
		var a: Array = _show[i]; var f: Fig = s.figs[i]; var fl: int = a[2]; var on := fl & Shooter.ON != 0
		if not on:
			f.visible = t - _dead_at.get(i, -9.0) < .6 and i != who; f.vel = Vector3.ZERO; f.mood = ""; guns[i][0].visible = false
		else:
			guns[i][0].visible = true; f.position = a[0]; f.rotation.y = a[1].x; f.vel = a[7]; f.air = fl & SCtl.AIR; f.visible = not (i == who and alive) and (not fl & Shooter.SAFE or fmod(t, .2) < .13); f.mood = "aim" if Game.me.flow.phase == "play" else f.mood
			var low := .38 if fl & SCtl.SLIDE else .72 if fl & SCtl.DUCK else 1.0; f.scale.y = lerpf(f.scale.y, low, 1 - exp(-18 * dt))
			var g: Array = guns[i]; if g[1] != a[3]: g[1] = a[3]; g[0].mesh = SGuns.model(a[3], Game.TEAMS[s.team.get(i, 0)])
			g[0].position = Vector3(-.26, 1.0, .42) + Vector3(0, sin(a[1].y) * .3, 0); g[0].rotation = Vector3(-a[1].y + (.7 if fl & SCtl.LOAD else 0.0), 0, 0); g[0].scale = Vector3.ONE * 1.25
			var sp := Vector2(a[7].x, a[7].z).length(); var st: float = _steps.get(i, 0.0)
			if not fl & SCtl.AIR: st += sp * dt
			if st > 2.1:
				st = 0
				if sp > 3.4:               # somebody runs: one step, not one per picture
					if i == who: snd("step", 1.0, -14)
					else: ear("step", .85, a[0], 1 if s.foe(who, i) else -8)
			_steps[i] = st
		if f.tag: f.tag.visible = f.visible and on and not s.foe(who, i); f.tag.pixel_size = clampf(cam.position.distance_to(f.position) * .0009, .0025, .03)
	if s.S.has("cart") and cart: var p := cart.position; cart.position = p.lerp(s.S.cart, 1 - exp(-12 * dt)) if p.distance_to(s.S.cart) < 3 else s.S.cart; var d: Vector3 = s.S.get("cd", Vector3.FORWARD); cart.rotation.y = lerp_angle(cart.rotation.y, atan2(d.x, d.z), 1 - exp(-6 * dt))

func _camera(dt: float) -> void:
	var a: Array = _show.get(who, []); if a.is_empty(): return
	_dip = move_toward(_dip, 0, dt * .9); _kick = lerpf(_kick, 0, 1 - exp(-14 * dt)); _roll = lerpf(_roll, 0, 1 - exp(-8 * dt)); white = maxf(0, white - dt)
	hand.visible = alive
	if not alive:                         # look at the one who did it, from above the place
		var at: Vector3 = a[0] + Vector3.UP * 1.0; var k: Vector3 = _show[killer][0] + Vector3.UP if _show.has(killer) and killer != who else at + Vector3(sin(a[1].x), 0, cos(a[1].x)); var d := k - at; d.y = 0; d = d.normalized() if d.length() > .1 else Vector3.FORWARD
		var from := at - d * 3.4 + Vector3.UP * 2.6; var l := (from - at).length(); var free := m.ray(at, (from - at) / l, l); from = at + (from - at) / l * maxf(.4, free - .25)
		cam.position = cam.position.lerp(from, 1 - exp(-7 * dt)) if cam.position.distance_to(from) < 12 else from; cam.basis = cam.basis.slerp(Basis.looking_at(k - cam.position if k.distance_to(cam.position) > .5 else d), 1 - exp(-7 * dt)).orthonormalized(); cam.fov = 64; return
	var c := ctl(); var mine: bool = s.ctls.has(who); var p: Vector3 = a[0]; var look: Vector2 = a[1]; var e := .92 if a[2] & SCtl.DUCK else 1.45; var v: Vector3 = a[7]; var zoom := 1.0; var g := SGuns.g(a[3])
	if mine: p = c.old.lerp(c.p, Engine.get_physics_interpolation_fraction()) if c.old.distance_to(c.p) < 2 else c.p; look = Vector2(c.yaw + c.rec.x, c.pitch + c.rec.y); e = c.eye(); v = c.v
	if c:
		zoom = lerpf(1.0, g.zoom, c.aim); if mine: p.y += c.step_off
	else: _dip = _dip
	var sp := Vector2(v.x, v.z).length(); var gr: bool = not a[2] & SCtl.AIR; _bob += dt * sp * 1.75 if gr else 0.0; var bk := clampf(sp / 6, 0, 1) * (1.0 if gr else 0.0) / zoom
	var side := v.dot(Vector3(-cos(look.x), 0, sin(look.x))); _roll = lerpf(_roll, -side * .0032, 1 - exp(-9 * dt)); var jig := s._shake * s._shake * .05
	cam.position = p + Vector3.UP * (e - _dip + absf(sin(_bob)) * .035 * bk); cam.rotation = Vector3(look.y + randf_range(-1, 1) * jig, look.x + PI + randf_range(-1, 1) * jig, _roll)
	_fov = lerpf(_fov, 64.0 / zoom + (6 if a[2] & (SCtl.DASH | SCtl.SLIDE) else 0), 1 - exp(-16 * dt)); cam.fov = _fov
	# the hand
	if _hand_gun != a[3] or hand_m.mesh == null: _hand_gun = a[3]; hand_m.mesh = SGuns.model(a[3], Game.TEAMS[s.team.get(who, 0)]); _kick = -1.2
	var dl := Vector2(angle_difference(_old_look.x, look.x), look.y - _old_look.y); _old_look = look; _sway = _sway.lerp((dl / maxf(dt, .001) * .006).limit_length(.05), 1 - exp(-12 * dt))
	var ld: float = clampf(c.load_t / maxf(.1, g.rel), 0, 1) if c else 1.0 if a[2] & SCtl.LOAD else 0.0; var dip := sin(ld * PI); var am := c.aim if c else 0.0; var kick := maxf(_kick, 0); var up := minf(_kick, 0); var melee: bool = g.get("shot", "") == "melee"; var sw := sin(kick * PI) if melee else 0.0
	var at := Vector3(.21, -.21, -.47).lerp(Vector3(.0, -.115, -.36), am); at += Vector3(_sway.x + sin(_bob) * .011 * bk, -_sway.y * .6 - absf(cos(_bob)) * .012 * bk - dip * .16 + up * .16, kick * .045 if not melee else -sw * .22)
	hand.position = at; hand.rotation = Vector3(kick * .07 - dip * .75 + up * .6 - (sw * .9 if melee else 0.0) + _sway.y, PI + _sway.x * 1.4 + (sw * .7 if melee else 0.0), -dip * .4 + (sw * .5)); hand_m.scale = Vector3.ONE * (.42 if not melee else .5); hand_m.visible = not (g.has("ads") and am > .9)
	flash.position = Vector3(0, .05, (SGuns.MUZ[SGuns.ID[a[3]]] + .03) * .42); if flash.visible: flash.set_meta("t", flash.get_meta("t", 0.0) - dt); flash.visible = flash.get_meta("t") > 0 and hand_m.visible

func _draw_swarm(w: Swarm, fn: Callable) -> void:
	w.mm.visible_instance_count = w.a.size()
	for i in w.a.size(): fn.call(w.mm, i, w.a[i])

func _things(dt: float) -> void:
	var keep := []
	for x: Array in chips.a:
		x[2] -= dt; if x[2] <= 0: continue
		x[1].y -= 15 * dt; x[0] += x[1] * dt; if x[0].y < .05 and x[1].y < 0: x[0].y = .05; x[1] *= Vector3(.5, -.35, .5)
		keep.append(x)
	chips.a = keep; _draw_swarm(chips, func(mm: MultiMesh, i: int, x: Array) -> void: mm.set_instance_transform(i, Transform3D(Basis(Vector3(.6, .8, 0), x[5] + x[2] * 9).scaled(Vector3.ONE * x[4] * minf(1, x[2] * 3)), x[0])); mm.set_instance_color(i, x[3]))
	keep = []
	for x: Array in lines.a: x[2] -= dt; if x[2] > -.02: x[0] += x[1] * minf(dt, maxf(0, x[2] + dt)); keep.append(x)
	lines.a = keep; _draw_swarm(lines, func(mm: MultiMesh, i: int, x: Array) -> void: var d: Vector3 = x[1].normalized(); mm.set_instance_transform(i, Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < .98 else Vector3.RIGHT) * Basis.from_scale(Vector3(x[4], x[4], 1.5)), x[0] - d * .4)); mm.set_instance_color(i, x[3]))
	if darts.mm.visible_instance_count != darts.a.size() or darts.a.size() == darts.top: _draw_swarm(darts, func(mm: MultiMesh, i: int, x: Array) -> void: var d: Vector3 = x[1].normalized(); mm.set_instance_transform(i, Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < .98 else Vector3.RIGHT), x[0])); mm.set_instance_color(i, x[2]))
	for k in fly.keys():
		var f: Dictionary = fly[k]; var end := Shooter.fly(m, f.b, dt); f.n.position = f.b.p + f.b.get("off", Vector3.ZERO) * maxf(0, 1 - f.b.t * 5); f.n.rotation += Vector3(7, 3, 0) * dt
		if end: f.n.visible = false
		if f.b.t > 6.2 or end and f.b.t > 3: f.n.queue_free(); fly.erase(k)
	# flour clouds and soup
	puffs.a = []; var t := Time.get_ticks_msec() / 1000.0
	for x: Array in s.S.get("sm", []):
		var left: float = x[1] - s.time
		if x[2] == 0:
			var k := smoothstep(0, .6, 13 - left) * smoothstep(0, 1.2, left)
			for i in 17: var a := i * 2.4; var r := sqrt(i / 17.0) * 1.75; puffs.a.append([x[0] + Vector3(cos(a + t * .1) * r, .5 + fmod(i * .71, 1.0) * 1.7 + sin(t * .7 + i) * .1, sin(a + t * .1) * r) * Vector3(k, 1, k), (1.35 + .4 * sin(i * 3.0)) * k * 1.25, Color("#efe9dc").darkened(.05 * (i % 4))])
		else: for i in 9: var a := i * TAU / 9 + t; var u := fmod(t * .7 + i * .37, 1.0); puffs.a.append([x[0] + Vector3(cos(a) * 3 * (.4 + .6 * fmod(i * .6, 1.0)), u * 1.6, sin(a) * 3 * (.4 + .6 * fmod(i * .6, 1.0))), .25 * sin(u * PI), Color("#ff9d4a") if i % 2 else Color("#8fe07a")])
	_draw_swarm(puffs, func(mm: MultiMesh, i: int, x: Array) -> void: mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(.01, x[1])), x[0])); mm.set_instance_color(i, x[2]))
	for i in heals.size(): heals[i].visible = s.S.hl & (1 << i) != 0; heals[i].rotation = Vector3(.5, t * 1.8, 0); heals[i].position.y = m.heals[i].y + .7 + sin(t * 2.4) * .08
	for i: int in _show:                  # pot lids
		var on: bool = _show[i][2] & Shooter.LID != 0
		if on and not spots.has(i): var b := SBake.new(); b.cyl(.55, .72, .1, Vector3.ZERO, Color("#c3c9d2"), 7, 24, Basis(Vector3.RIGHT, PI / 2)); b.ball(.1, Vector3(0, 0, .1), Color("#ee4b3a")); spots[i] = Make.add(s, b.done(), SBake.shader_mat())
		elif not on and spots.has(i): spots[i].queue_free(); spots.erase(i)
		if on: var a: Array = _show[i]; spots[i].position = a[0] + Vector3.UP * (.95 if i != who else .75) + Vector3(sin(a[1].x), 0, cos(a[1].x)) * .85; spots[i].rotation.y = a[1].x
