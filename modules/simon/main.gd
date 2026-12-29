extends Talk
const RULES := [["same", "Do the same", "Mach es genauso"], ["mirror", "OPPOSITE direction!", "ENTGEGENGESETZTE Richtung!"], ["back", "BACKWARDS! Last one first", "RÜCKWÄRTS! Das Letzte zuerst"], ["skip", "Leave out the BLUE one", "Lass das BLAUE weg"]]
const PLAN := [[0, 3], [0, 4], [1, 4], [0, 6], [2, 4], [3, 7], [1, 6], [0, 8]]
const NOTE := [.75, 1.0, 1.26, 1.5]
var r := -1
var want := []
var got := {}
var out := {}
var fin := {}
var lamps := []
var glow := [0.0, 0.0, 0.0, 0.0]
var seen := -1
var nums := {}
func setup() -> void: start_talk()
func round_() -> void:
	r += 1; var seq := []; got.clear(); out.clear(); fin.clear()
	while seq.size() < PLAN[r][1]:
		var d := rng.randi() % 4
		if seq.size() < 2 or seq[-1] != d or seq[-2] != d: seq.append(d)
	var m: int = PLAN[r][0]
	if m == 3 and (seq.count(0) < 2 or seq.count(0) > 4): seq = shuffled([0, 0, 1, 2, 3, 1 + rng.randi() % 3, 1 + rng.randi() % 3])
	want = seq.duplicate()
	if m == 1: want = want.map(func(d: int) -> int: return (d + 2) % 4)
	if m == 2: want.reverse()
	if m == 3: want = want.filter(func(d: int) -> bool: return d != 0)
	for i in ids: got[i] = 0
	K.merge({"seq": seq, "m": m, "c": r + 1, "want": want, "ok": [], "gap": maxf(.36, .72 - r * .045)}, true); say(["", ""] if m == 0 and r > 0 else ["New rule. I was bored.", "Neue Regel. Mir war langweilig."] if m else ["I blink, you copy. Easy.", "Ich blinke, ihr macht nach. Leicht."]); begin("play", 1.5 + seq.size() * K.gap + .15, false)
func lit() -> Array: return fin.keys() if step_ == "copy" else []
func span_() -> float: return 3.5 + want.size() * .95
func tick(dt: float) -> void:
	if step_ == "copy":
		for i in ids:
			var d := flick(i)
			if d < 0 or out.has(i) or fin.has(i): continue
			if want[got[i]] == d:
				got[i] += 1; fx("ok", [i, d, got[i]])
				if got[i] == want.size(): fin[i] = left() / span_()
			else: out[i] = 1; fx("no", [i])
		if ids.all(func(i: int) -> bool: return out.has(i) or fin.has(i)) and left() > .6: limit = time + .6
	S["g"] = ids.map(func(i: int) -> int: return got.get(i, 0)) if step_ == "copy" else []
	super(dt)
func next(s: String) -> void:
	match s:
		"play": say(RULES[K.m].slice(1)); begin("copy", span_(), false)
		"copy":
			var k := 2 if r == PLAN.size() - 1 else 1
			for i in ids: score(i, (got[i] * 8 + (30 + int(fin[i] * 40) if fin.has(i) else 0)) * k)
			K.ok = fin.keys(); cheer(fin.keys(), out.keys())
			if fin.size() == 1: tell(line("one", fin.keys()[0], rng))
			else: quip_late("none" if fin.is_empty() else "all" if fin.size() == ids.size() else "lead", leader())
			begin("show", 3.6, false, .5)
		_:
			if r + 1 < PLAN.size(): round_()
			else: over = true
func bot(id: int, p: Pad, dt: float) -> void:
	if step_ != "copy" or out.has(id) or fin.has(id): p.move = Vector2.ZERO; return
	if not bot_push(id, p, dt) or rng.randf() > .12 or span_() - left() < .5: return
	var d: int = want[got[id]]
	if rng.randf() < .02 + got[id] * .02 + (.03 if K.m else 0.0): d = rng.randi() % 4
	bot_push(id, p, 0, d)
func build() -> void:
	super(); var wall := Node3D.new(); add_child(wall); wall.position = Vector3(1.2, 4.3, -2.6); wall.scale = Vector3.ONE * .9; var c := Vector3.ZERO; Make.box(wall, Vector3(8.4, 4.7, .5), Color("#3a2a55"), c + Vector3(0, 0, -.35), .3); Make.box(wall, Vector3(8.1, 4.4, .5), Color("#efe0bd"), c + Vector3(0, 0, -.25), .28)
	for i in 4:
		var o: Vector3 = c + [Vector3(-2.5, 0, .1), Vector3(0, 1.22, .1), Vector3(2.5, 0, .1), Vector3(0, -1.22, .1)][i]; var m := StandardMaterial3D.new(); m.albedo_color = FOUR[i].darkened(.35); m.emission_enabled = true; m.emission = FOUR[i]; m.emission_energy_multiplier = 0; m.roughness = .4
		Make.box(wall, Vector3(2.5, 1.95, .3), Color("#2a1f3d"), o + Vector3(0, 0, -.02), .25); var b := Make.add(wall, Make.round_box(Vector3(2.25, 1.7, .4), .22), m, o + Vector3(0, 0, .12)); lamps.append([b, m])
	for x: float in [-1.0, 1.0]: Make.box(self, Vector3(.4, 2.4, .4), Color("#3a2a55"), Vector3(1.2 + x * 3, 1.2, -2.8))
func flash(d: int) -> void: glow[d] = 1.0
func on_fx(n: String, a: Array) -> void:
	if n == "ok": figs[a[0]].act("jump"); Sfx.play("beep", NOTE[a[1]] * 1.5, -8)
	elif n == "no": figs[a[0]].act("hurt"); Sfx.play("wrong", 1.2, -4); float_up(desks[a[0]].at, L.t("Oops!", "Ups!"), Color("#ff8a7a"), 40)
	else: super(n, a)
func view(dt: float) -> void:
	super(dt)
	var k := int(floorf((_clk - 1.2) / K.gap)) if K.ph == "play" else int(_clk / .2)
	if K.ph == "play" and _clk > 1.2 and k != seen and k < K.seq.size(): seen = k; flash(K.seq[k]); Sfx.play("ding", NOTE[K.seq[k]])
	if K.ph == "show" and k != seen and k < K.want.size(): seen = k; flash(K.want[k])
	for i in 4: glow[i] = maxf(0, glow[i] - dt * (3.2 if K.ph == "play" else 5.0)); lamps[i][1].emission_energy_multiplier = glow[i] * 1.5; lamps[i][1].albedo_color = FOUR[i].darkened(.35 * (1 - glow[i])); lamps[i][0].scale = Vector3.ONE * (1 + glow[i] * .09)
	var g: Array = S.get("g", [])
	for j in g.size(): if is_instance_valid(nums.get(ids[j])): nums[ids[j]].text = "%d / %d" % [g[j], K.want.size()]
func page() -> void:
	seen = -1; var t := L.t("Round %d of %d  ·  ", "Runde %d von %d  ·  ") % [K.c, PLAN.size()]
	top_(t + (L.t("Watch closely!", "Genau hinschauen!") if K.ph == "play" else L.t(RULES[K.m][1], RULES[K.m][2]) if K.ph == "copy" else L.t("Right: ", "Geschafft: ") + str(K.ok.size()) + " / " + str(ids.size())), 42, UI.ORANGE if K.ph == "copy" and K.m else UI.DARK)
	if K.ph != "copy": return
	for i in ids: var v := at_(Vector3(desks[i].at.x, 2.4, .9), 130); var p := UI.panel(UI.CREAM, 12, 6, 4); p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(p); var l := UI.text("0", 24, UI.DARK, 900, true); p.add_child(l); nums[i] = l
