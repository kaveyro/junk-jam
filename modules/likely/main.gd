extends Talk
# Everybody points at once. The names lie in a ring, the stick points at one of them, nobody sees it before the end.
const N := 7
const SECS := 12.0
var qs := []
var cur := -1
var aim_at := {}            # seat -> place in the ring that is pointed at
var hold := {}
var locked := {}
func setup() -> void: qs = deck("likely", N); start_talk()
func nq() -> void: cur += 1; aim_at.clear(); hold.clear(); locked.clear(); K.merge({"q": qs[cur], "c": cur + 1, "v": {}}, true); quip("last" if cur == N - 1 else "point"); begin("ask", SECS, false)
func spot(k: int) -> Vector2: return Vector2.UP.rotated(TAU * k / ids.size())
func toward(m: Vector2) -> int:
	var b := 0
	for k in ids.size(): if spot(k).dot(m) > spot(b).dot(m): b = k
	return b
func lit() -> Array: return aim_at.keys() if step_ == "ask" else []
func tick(dt: float) -> void:
	if step_ == "ask":
		for i in ids:
			var p := pad(i)
			if locked.has(i): continue
			if p.move.length() > .6:
				var k := toward(p.move.normalized()); var h: Array = hold.get(i, [-1, 0.0]); h = [k, h[1] + dt if h[0] == k else 0.0]; hold[i] = h
				if h[1] > .09 and aim_at.get(i, -1) != k: aim_at[i] = k
			else: hold.erase(i)
			if p.hit[0] and aim_at.has(i): locked[i] = true
		if locked.size() == ids.size() and left() > .5: limit = time + .5
		S["at"] = aim_at.duplicate(); S["lk"] = locked.keys()
	super(dt)
func next(s: String) -> void:
	if s == "ask":
		var c := {}; var v := {}
		for i in aim_at: v[i] = ids[aim_at[i]]; c[v[i]] = c.get(v[i], 0) + 1
		var top: int = c.values().max() if c else 0; var best := c.keys().filter(func(i: int) -> bool: return c[i] == top)
		for i in v: if c[v[i]] == top and top > 1: score(i, 50); _mood[i] = "cheer"
		K.v = v
		if best and top > 1: quip_late("pointed", best[rng.randi() % best.size()])
		var t := .8 + top * .22; begin("show", t + 4.0, false, t)
	elif cur + 1 < N: nq()
	else: over = true
func bot(id: int, p: Pad, _dt: float) -> void:
	p.move = Vector2.ZERO
	if step_ != "ask" or locked.has(id): return
	var h := hash([id, cur, 7]); var when := 2.0 + h % 50 / 10.0; var gone := SECS - left()
	if gone > when: p.move = spot((cur * 5 + (0 if h % 3 else h / 7)) % ids.size())
	if gone > when + .4: p.tap(0)
func page() -> void:
	var c := Control.new(); c.set_anchors_preset(Control.PRESET_CENTER_TOP); c.position = Vector2(168, 400); box.add_child(c); c.offset_left = 168; c.offset_top = 402
	var back := UI.panel(UI.CREAM, 60, 30, 10); c.add_child(back); back.position = Vector2(-770, -308); back.size = Vector2(1540, 616)
	var q := UI.wrap(UI.text(L.t("Who would most likely %s?", "Wer würde am ehesten %s?") % L.p(K.q), 46 if L.p(K.q).length() < 34 else 39, UI.DARK, 900, true), 700); c.add_child(q); q.position = Vector2(-350, -120); q.size = Vector2(700, 170); q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var hint := UI.wrap(UI.text(("%d / %d   ·   " % [K.c, N]) + (L.t("Push the stick towards a name and hold. A locks it.", "Stick zu einem Namen drücken und halten. A legt fest.") if K.ph == "ask" else L.t("The majority scores.", "Die Mehrheit bekommt Punkte.")), 24, UI.ORANGE, 800, true), 800); c.add_child(hint); hint.position = Vector2(-400, 58); hint.size.x = 800
	var most := 0; var cards := {}
	for i in ids: most = maxi(most, K.v.values().count(i))
	for k in ids.size():
		var i: int = ids[k]; var o := spot(k) * Vector2(590, 238); var col := Game.me.color(i); var p := UI.panel(col, 18, 10, 6); p.name = "n%d" % k; p.custom_minimum_size = Vector2(270, 0); c.add_child(p); var vb := UI.col(4); p.add_child(vb); var n: int = K.v.values().count(i)
		vb.add_child(UI.text(Game.me.nm(i) + ("   ×%d" % n if n and K.ph == "show" else ""), 34, ink(col), 1000, true)); cards[k] = p
		if K.ph == "show":
			var by: Array = K.v.keys().filter(func(x: int) -> bool: return K.v[x] == i)
			if by:
				var f := HFlowContainer.new(); f.alignment = FlowContainer.ALIGNMENT_CENTER; f.custom_minimum_size.x = 250; vb.add_child(f)
				for x in by: var b := UI.panel(Game.me.color(x), 9, 4, 0); (b.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(2); (b.get_theme_stylebox("panel") as StyleBoxFlat).border_color = UI.CREAM; (b.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 0; b.add_child(UI.text(Game.me.nm(x), 17, ink(Game.me.color(x)), 900)); f.add_child(b); pop_in(b, .6 + by.find(x) * .22, "pop", 1 + by.find(x) * .12)
			if n < most: late(K.rv, func() -> void: p.modulate = Color(1, 1, 1, .45))
			else: late(K.rv, func() -> void: UI.bounce(p, 1.4, .4); Sfx.play("ding"))
		p.resized.connect(func() -> void: p.position = o - p.size / 2)
	set_meta("cards", cards)
func view(dt: float) -> void:
	super(dt)
	if K.ph != "ask": return
	var me_ := Game.me.own_screen(); var cs: Dictionary = get_meta("cards", {})           # only on the own screen: where do I point
	for k in cs: if is_instance_valid(cs[k]): cs[k].scale = cs[k].scale.lerp(Vector2.ONE * (1.18 if me_ and S.get("at", {}).get(me_, -1) == k else 1.0), .3); cs[k].pivot_offset = cs[k].size / 2
