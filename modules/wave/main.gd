extends Talk
const TURN := 16.0
const RV := 1.6
var qs := []
var order := []
var r := -1
var target := 50.0
var ndl := {}
var spd := {}
var lock := {}
var dial: Dial
func setup() -> void:
	order = shuffled(ids)
	if ids.size() < 4: order += shuffled(ids)
	qs = deck("wave", order.size()); start_talk()
func round_() -> void:
	r += 1; var g: int = order[r]; target = rng.randf_range(4, 96); lock.clear(); ndl.clear(); spd.clear()
	if Game.is_bot(Game.me.seat(g)): target = qs[r].c[rng.randi() % qs[r].c.size()][0] + rng.randf_range(-3, 3)
	for i in ids: if i != g: ndl[i] = 50.0; spd[i] = 0.0
	K.merge({"g": g, "s": qs[r].s, "c": r + 1, "of": order.size(), "clue": "", "t": -1.0, "res": {}}, true); var bar := ""; for k in 21: bar += "X" if k == roundi(target / 5) else "-"
	say(["%s knows the spot. Nobody else does." % Game.me.nm(g), "%s kennt die Stelle. Sonst niemand." % Game.me.nm(g)])
	ask(g, {"t": "text", "q": ["Your spot: %d %% of the way from “%s” to “%s”.\n%s\nWhat fits exactly there?" % [roundi(target), K.s[0][0], K.s[1][0], bar], "Deine Stelle: %d %% des Wegs von „%s“ nach „%s“.\n%s\nWas passt genau dorthin?" % [roundi(target), K.s[0][1], K.s[1][1], bar]], "max": 34, "spot": target}); begin("clue", 45)
func on_answer(id: int, v: Variant) -> void: if step_ == "clue" and id == K.g: K.clue = v
func next(s: String) -> void:
	match s:
		"hello", "show":
			if r + 1 < order.size(): round_()
			else: over = true
		"clue":
			if L.p(K.clue) == "": K.clue = ["(just guess)", "(einfach raten)"]
			quip("guess"); begin("turn", TURN, false)
		"turn":
			var good := []; var sum := 0; K.t = target; var res := {}
			for i in ndl: var d := absf(ndl[i] - target); var p := 100 if d < 4 else 60 if d < 10 else 30 if d < 18 else 0; res[i] = p; score(i, p); sum += p; if p >= 60: good.append(i)
			var own := int(sum / maxf(1, ndl.size())); score(K.g, own); res[K.g] = own; K.res = res; K["nd"] = ndl.duplicate(); cheer(good + ([K.g] if own > 40 else []), ndl.keys().filter(func(i: int) -> bool: return res[i] == 0))
			var full := ndl.keys().filter(func(i: int) -> bool: return res[i] == 100)
			if full: quip_late("exact", full[0])
			else: tell(["Hm. My inner needle was somewhere else too.", "Hm. Mein innerer Zeiger war auch woanders."] if good.is_empty() else line("lead", leader(), rng))
			begin("show", RV + 4.0, false, RV)
func lit() -> Array: return lock.keys() if step_ == "turn" else super()
func tick(dt: float) -> void:
	if step_ == "turn":
		for i in ndl:
			var p := pad(i)
			if p.hit[0] and lock.has(i): lock.erase(i)
			elif p.hit[0]: lock[i] = 1
			spd[i] = move_toward(spd[i], 0.0 if lock.has(i) else p.move.x * 62, 330 * dt); ndl[i] = clampf(ndl[i] + spd[i] * dt, 0, 100)
		if lock.size() == ndl.size() and left() > .7: limit = time + .7
		S["n"] = {}; for i in ndl: S.n[i] = roundf(ndl[i] * 10) / 10
	super(dt)
func bot_answer(_id: int, _f: Dictionary) -> Variant:
	var b: Array = qs[r].c[0]
	for c in qs[r].c: if absf(c[0] - target) < absf(b[0] - target): b = c
	return b[2 if L.de else 1]
func bot(id: int, p: Pad, _dt: float) -> void:
	p.move = Vector2.ZERO
	if step_ != "turn" or not ndl.has(id) or lock.has(id): return
	var want := clampf(target + sin(id * 9.7 + r * 3.1) * 22, 1, 99); var d: float = want - ndl[id]
	if TURN - left() < 1 + id % 3 * .5: p.move.x = sin(time * 3 + id)
	elif absf(d) > 1.5: p.move.x = clampf(d / 9, -1, 1)
	elif rng.randf() < .03: p.tap(0)
func page() -> void:
	var v := sheet(1500); var h := UI.row(20); v.add_child(h); h.alignment = BoxContainer.ALIGNMENT_CENTER; var gc := Game.me.color(K.g); var own := Game.me.own_screen()
	if K.ph == "clue": small_(v, L.t("%s is looking for something that fits exactly. What will it be?", "%s sucht etwas, das genau passt. Was wird es wohl?") % Game.me.nm(K.g), 30, UI.BROWN)
	else:
		var c := card(h, L.t("%s says:  ", "%s sagt:  ") % Game.me.nm(K.g) + L.p(K.clue), gc, 44, 1200)
		if K.ph == "turn": pop_in(c.get_parent(), .1, "gong", 1.4)
	dial = Dial.new(); dial.custom_minimum_size = Vector2(1400, 452); dial.a = L.p(K.s[0]); dial.b = L.p(K.s[1]); v.add_child(dial); dial.open = 0.0
	if K.ph == "clue" and own == K.g: dial.t = Game.me.mine.get(own, {}).get("spot", -1.0); dial.open = 1
	if K.ph == "show":
		dial.t = K.t
		for i in K.nd: dial.pos[i] = K.nd[i]
		late(.2, func() -> void: drum(RV - .3)); late(RV - .1, func() -> void: Sfx.play("ding"); dial.create_tween().tween_property(dial, "open", 1.0, .5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
func view(dt: float) -> void:
	super(dt)
	if not dial or not is_instance_valid(dial): return
	if K.ph == "turn": for i in S.get("n", {}): dial.pos[i] = lerpf(dial.pos.get(i, 50.0), S.n[i], 1 - exp(-18 * dt))
	dial.queue_redraw()

class Dial extends Control:
	var pos := {}
	var t := -1.0
	var open := 0.0
	var a := ""
	var b := ""
	func pt(x: float, r: float) -> Vector2: return Vector2(size.x / 2, 432) + Vector2.LEFT.rotated(clampf(x, 0, 100) / 100 * PI) * r
	func wedge(x0: float, x1: float, r0: float, r1: float, c: Color) -> void:
		x0 = maxf(0, x0); x1 = minf(100, x1)
		if x1 - x0 < .05: return
		var p := PackedVector2Array(); var n := maxi(2, int((x1 - x0) / 2) + 1)
		for i in n + 1: p.append(pt(lerpf(x0, x1, float(i) / n), r1))
		for i in n + 1: p.append(pt(lerpf(x1, x0, float(i) / n), r0))
		draw_colored_polygon(p, c)
	func _draw() -> void:
		var R := 420.0; var f := UI.font(900)
		wedge(0, 100, 0, R + 10, UI.BROWN); for i in 25: wedge(i * 4, i * 4 + 4.05, 60, R, Color("#4f9bf0").lerp(Color("#fff0c8"), i / 12.0) if i < 12 else Color("#fff0c8").lerp(Color("#f0604f"), (i - 12) / 12.0))
		if t >= 0 and open > 0:
			for q in [[18.0, Color("#f7c325")], [10.0, Color("#ff8a2a")], [4.0, Color("#3fae55")]]: wedge(t - q[0] * open, t + q[0] * open, 60, R, q[1])
			var m := pt(t, R - 40); draw_circle(m, 26, UI.CREAM, true, -1, true); draw_string(f, m + Vector2(-26, 9), "100", HORIZONTAL_ALIGNMENT_CENTER, 52, 24, UI.DARK)
		for i in 11: draw_line(pt(i * 10, R - 14), pt(i * 10, R), UI.BROWN, 4, true)
		var ks := pos.keys(); ks.sort_custom(func(x: int, y: int) -> bool: return pos[x] < pos[y]); var lane := 0
		for k in ks.size():                # needles, names in changing height so that they can be read
			var c := Game.me.color(ks[k]); var x: float = pos[ks[k]]; lane = (lane + 1) % 4 if k > 0 and x - pos[ks[k - 1]] < 13 else 0; draw_line(pt(x, 40), pt(x, R - 4), UI.DARK, 11, true); draw_line(pt(x, 40), pt(x, R - 6), c, 7, true)
			var m := pt(x, R - 70 - lane * 52); var nm := Game.me.nm(ks[k]); var w := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 22; m.x = clampf(m.x, w / 2, size.x - w / 2)
			var st := UI.sty(c, 10, 0); st.set_border_width_all(3); st.border_color = UI.DARK; draw_style_box(st, Rect2(m - Vector2(w / 2, 18), Vector2(w, 36))); draw_string(f, m + Vector2(-w / 2, 8), nm, HORIZONTAL_ALIGNMENT_CENTER, w, 22, UI.DARK if c.get_luminance() > .2 else UI.CREAM)
		draw_circle(pt(50, 0), 58, UI.ORANGE, true, -1, true); draw_circle(pt(50, 0), 34, UI.CREAM, true, -1, true); draw_rect(Rect2(0, 434, size.x, 18), UI.CREAM)
		for q in [[0.0, a, Color("#2f6fc0")], [size.x - 270, b, Color("#c43a2c")]]:
			var s := 34 if str(q[1]).length() < 14 else 26; draw_multiline_string(f, Vector2(q[0], 385 if str(q[1]).length() < 15 else 350), q[1], HORIZONTAL_ALIGNMENT_CENTER, 270, s, 3, q[2])
