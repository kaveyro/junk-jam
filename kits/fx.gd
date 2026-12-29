class_name FX
# Short effects. They only exist in the picture and never touch the rules.
static func burst(to: Node3D, pos: Vector3, c: Color, n := 14, speed := 6.0) -> void:
	if DisplayServer.get_name() == "headless": return
	var p := CPUParticles3D.new(); p.mesh = Make.round_box(Vector3.ONE * .2, .05); p.material_override = Make.mat(c); p.position = pos
	p.one_shot = true; p.explosiveness = 1; p.amount = n; p.lifetime = .9; p.direction = Vector3.UP; p.spread = 75; p.gravity = Vector3(0, -16, 0)
	p.initial_velocity_min = speed * .5; p.initial_velocity_max = speed; p.angular_velocity_min = -400; p.angular_velocity_max = 400; p.particle_flag_rotate_y = true
	p.scale_amount_min = .5; p.scale_amount_max = 1.3
	var cu := Curve.new(); cu.add_point(Vector2(0, 1)); cu.add_point(Vector2(.7, .9)); cu.add_point(Vector2(1, 0)); p.scale_amount_curve = cu
	to.add_child(p); p.emitting = true
	var w := p.create_tween(); w.tween_interval(1.3); w.tween_callback(p.queue_free)

static func boom(to: Node3D, pos: Vector3, r := 2.0) -> void:
	if DisplayServer.get_name() == "headless": return
	for i in 2:
		var m := MeshInstance3D.new(); m.mesh = Make.ball(1.0); var c := [Color("#ffd84a"), Color("#ff7a2a")][i] as Color
		var mt := StandardMaterial3D.new(); mt.albedo_color = c; mt.emission_enabled = true; mt.emission = c; mt.emission_energy_multiplier = 2.0; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.material_override = mt; m.position = pos; m.scale = Vector3.ONE * .2; to.add_child(m)
		var t := m.create_tween().set_parallel(); t.tween_property(m, "scale", Vector3.ONE * r * (1.0 - i * .3), .28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
		t.tween_property(mt, "albedo_color:a", 0.0, .38).set_delay(.08); t.chain().tween_callback(m.queue_free)
	var l := OmniLight3D.new(); l.light_color = Color("#ffb14a"); l.omni_range = r * 4; l.light_energy = 6; l.position = pos + Vector3.UP; to.add_child(l)
	var tw := l.create_tween(); tw.tween_property(l, "light_energy", 0.0, .35); tw.tween_callback(l.queue_free)
	burst(to, pos, Color("#3a2f2a"), 12, 9)
	burst(to, pos, Color("#ffb14a"), 12, 11)

static var _said: Array = []             # [where, when, text] of the last words: neighbours stack up, repeats are dropped
static func word(to: Node3D, pos: Vector3, text: Variant, c := Color.WHITE) -> void:
	if DisplayServer.get_name() == "headless": return
	var now := Time.get_ticks_msec(); _said = _said.filter(func(x: Array) -> bool: return now - x[1] < 650); var up := 0.0
	for x: Array in _said:
		if (x[0] as Vector3).distance_squared_to(pos) < 5.0:
			if x[2] == str(text): return
			up += .85
	if up > 2.6: return
	_said.append([pos, now, str(text)]); pos.y += up
	var l := Make.label(to, L.p(text), pos + Vector3.UP * 1.2, 80, c)
	l.scale = Vector3.ONE * .3
	var t := l.create_tween(); t.tween_property(l, "scale", Vector3.ONE, .22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, "position:y", pos.y + 2.6, .9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(l, "modulate:a", 0.0, .25); t.parallel().tween_property(l, "outline_modulate:a", 0.0, .25); t.tween_callback(l.queue_free)

static func ring(to: Node3D, pos: Vector3, r := 3.0, c := Color.WHITE, t := .35) -> void:      # a wave on the floor
	if DisplayServer.get_name() == "headless": return
	var k := StandardMaterial3D.new(); k.albedo_color = c; k.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; k.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var m := Make.add(to, Make.ring(.84, 1.0), k, pos + Vector3.UP * .15, Vector3(.2, .4, .2)); var w := m.create_tween().set_parallel()
	w.tween_property(m, "scale", Vector3(r, .4, r), t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); w.tween_property(k, "albedo_color:a", 0.0, t * .6).set_delay(t * .5); w.chain().tween_callback(m.queue_free)
