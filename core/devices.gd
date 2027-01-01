class_name Devices
# Reads gamepads, keyboard and mouse into a Pad.
static var wheel := 0
static var moved := 0.0                  # how far the mouse went lately

static func k(c: int) -> bool: return Input.is_physical_key_pressed(c)
static func dead(v: Vector2) -> Vector2: return v if v.length() > .22 else Vector2.ZERO

static func _pad(d: int) -> Array:       # [stick, second stick, [A, B, C]]
	var m := dead(Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y)))
	m += Vector2(int(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_LEFT)), int(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_DOWN)) - int(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_UP)))
	var a := dead(Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y)))
	var b := [Input.is_joy_button_pressed(d, JOY_BUTTON_A) or Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) > .4, Input.is_joy_button_pressed(d, JOY_BUTTON_B) or Input.is_joy_button_pressed(d, JOY_BUTTON_X) or Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT) > .4, Input.is_joy_button_pressed(d, JOY_BUTTON_Y) or Input.is_joy_button_pressed(d, JOY_BUTTON_RIGHT_SHOULDER)]
	return [m, a, b]

# A game with five buttons ("keys":"brawl"): jump, light, heavy, dodge, throw. Everything has a key of its own.
static func five(g: Game) -> bool: return g.mod != null and g.flow.phase == "play" and g.mod.info.get("keys", "") == "brawl"
static func _pad5(d: int) -> Array:
	return [Input.is_joy_button_pressed(d, JOY_BUTTON_A), Input.is_joy_button_pressed(d, JOY_BUTTON_X), Input.is_joy_button_pressed(d, JOY_BUTTON_Y), Input.is_joy_button_pressed(d, JOY_BUTTON_B) or Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) > .4 or Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT) > .4,
		Input.is_joy_button_pressed(d, JOY_BUTTON_LEFT_SHOULDER) or Input.is_joy_button_pressed(d, JOY_BUTTON_RIGHT_SHOULDER)]

static func read(s: Dictionary, p: Pad, g: Game) -> void:
	if Game.testing: return
	var m := Vector2.ZERO; var a := Vector2.ZERO; var b := [false, false, false, false, false]; var v := five(g)
	if g.hud.typing() or g.hud.menu_open(): p.move = m; p.aim = a; p.held = 0; return
	match s.kind:
		"kbm":
			m = Vector2(int(k(KEY_D)) - int(k(KEY_A)), int(k(KEY_S)) - int(k(KEY_W)))
			var ui := g.hud.mouse_over_ui()
			b = [k(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not ui, k(KEY_SHIFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not ui, k(KEY_E) or k(KEY_Q)]
			if v:
				b = [k(KEY_SPACE), k(KEY_J) or k(KEY_C) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not ui, k(KEY_K) or k(KEY_X) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not ui, k(KEY_L) or k(KEY_Z) or k(KEY_SHIFT), k(KEY_H) or k(KEY_V) or k(KEY_E)]
				if not g.seats.any(func(x: Dictionary) -> bool: return x.kind == "kb2" and x.peer == s.peer): m += Vector2(int(k(KEY_RIGHT)) - int(k(KEY_LEFT)), int(k(KEY_DOWN)) - int(k(KEY_UP)))
			if g.both(s):                       # the gamepad beside it: what was touched last counts, never both
				var q := _pad(g.mate); if v: q[2] = _pad5(g.mate)
				var on_k: bool = m != Vector2.ZERO or true in b or moved > 25; var on_p: bool = q[0] != Vector2.ZERO or q[1] != Vector2.ZERO or true in q[2]; moved *= .85
				var now := "kbm" if g.mouse_only() or on_k and not on_p else "pad" if on_p and not on_k else g.using
				if now != g.using: g.using = now; g.hud.device_changed()
				if now == "pad": m = q[0]; a = q[1]; b = q[2]
			if g.paddev(s) < 0 and g.mod and g.mod.has_method("mouse_aim"): a = g.mod.mouse_aim(s.id)
		"kb2":
			m = Vector2(int(k(KEY_RIGHT)) - int(k(KEY_LEFT)), int(k(KEY_DOWN)) - int(k(KEY_UP)))
			b = [k(KEY_PERIOD) or k(KEY_KP_0), k(KEY_COMMA) or k(KEY_KP_1), k(KEY_MINUS) or k(KEY_SLASH) or k(KEY_KP_2)]
			if v: b += [k(KEY_M) or k(KEY_KP_3), k(KEY_N) or k(KEY_KP_ENTER)]
		"pad":
			var q := _pad(int(s.dev.substr(4))); m = q[0]; a = q[1]; b = _pad5(int(s.dev.substr(4))) if v else q[2]
	p.move = m.limit_length(1.0); p.aim = a.limit_length(1.0)
	for i in b.size(): p.press(i, b[i])
	if g.mod and g.mod.has_method("local_input"): p.ext = g.mod.local_input(s.id, p)

static func label(kind: String, i: int, brawl := false) -> String:      # what a button is called on this device: 0 = stick, 1.. = A B C
	if brawl: return {"kbm": [L.t("WASD / arrows", "WASD / Pfeile"), L.t("Space", "Leertaste"), "J / C", "K / X", L.t("L / Z / Shift", "L / Z / Umschalt"), "H / V"], "kb2": [L.t("Arrows", "Pfeile"), ".  /  Num 0", ",  /  Num 1", "-  /  Num 2", "M  /  Num 3", "N  /  Num Enter"],
		"pad": ["Stick", "A / ✕", "X / □", "Y / △", "B / ○ / RT", "LB / RB"], "phone": ["●", "A", "B", "C", "D", "E"]}.get(kind, ["", "", "", "", "", ""])[i]
	return {"kbm": ["WASD", L.t("Space / LMB", "Leertaste / LMT"), L.t("Shift / RMB", "Umschalt / RMT"), "E"], "kb2": [L.t("Arrows", "Pfeile"), ".  /  Num 0", ",  /  Num 1", "-  /  Num 2"],
		"pad": [L.t("Stick", "Stick"), "A / RT", "B / LT", "Y / RB"], "phone": ["●", "A", "B", "C"]}.get(kind, ["", "", "", ""])[i]
