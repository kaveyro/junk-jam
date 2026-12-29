extends Talk
# K.sw = [[slot a, slot b, start, seconds, fake]]: every computer shows the same shuffle on its own clock.
const N := 8
const PICK := 5.0
const Y := 2.35
var r := -1
var pick := {}
var when := {}
var cups := []
var ball: MeshInstance3D
var gold: MeshInstance3D
var done := 0
func setup() -> void: start_talk()
func round_() -> void:
	r += 1; pick.clear(); when.clear(); var n := 3 if r < 3 else 4; var sw := []; var t := 2.3; var last := []
	for k in 4 + r + r / 2:
		var a := rng.randi() % n; var b := (a + 1 + rng.randi() % (n - 1)) % n
		if [mini(a, b), maxi(a, b)] == last: b = (b + 1) % n if (b + 1) % n != a else (b + 2) % n
		last = [mini(a, b), maxi(a, b)]; var d: float = maxf(.21, .62 - r * .055) * rng.randf_range(.85, 1.15); sw.append([a, b, t, d, r > 1 and rng.randf() < .18]); t += d + (.03 if r > 3 else .09)
	var ba := rng.randi() % n; K.merge({"k": n, "sw": sw, "b": ba, "g": (ba + 1 + rng.randi() % (n - 1)) % n if r in [4, 7] else -1, "c": r + 1, "p": {}, "end": t}, true)
	say(["Two balls! Only the golden one counts.", "Zwei Kugeln! Nur die goldene zählt."] if K.g >= 0 else [["My hands are quicker. I have none.", "Meine Hände sind schneller. Ich habe keine."], ["Do not blink now.", "Jetzt bloß nicht blinzeln."], ["Honest game. Mostly.", "Ehrliches Spiel. Meistens."], ["Watch the cup. No, the other one.", "Schau auf den Becher. Nein, den anderen."]][rng.randi() % 4])
	begin("mix", t + .25, false)
func slots() -> Array:                      # slot -> cup after the whole shuffle
	var o := range(K.k)
	for s in K.sw:
		if not s[4]: var x: int = o[s[0]]; o[s[0]] = o[s[1]]; o[s[1]] = x
	return o
func dirs() -> Array: return [0, 1, 2] if K.k == 3 else [0, 1, 3, 2]          # slot -> direction of the stick
func goal() -> int: return K.g if K.g >= 0 else K.b
func lit() -> Array: return pick.keys() if step_ == "pick" else []
func tick(dt: float) -> void:
	if step_ == "pick":
		for i in ids:
			var s := dirs().find(flick(i))
			if s >= 0: pick[i] = s; when[i] = left() / PICK
		if pick.size() == ids.size() and left() > .8: limit = time + .8
	super(dt)
func next(s: String) -> void:
	match s:
		"mix": say(["And now?", "Na, wo ist sie?"]); begin("pick", PICK, false)
		"pick":
			var o := slots(); var good := []; var k := 2 if r == N - 1 else 1
			for i in ids: if pick.has(i) and o[pick[i]] == goal(): good.append(i); score(i, (60 + int(when[i] * 40)) * k)
			K.p = pick.duplicate(); cheer(good, ids.filter(func(i: int) -> bool: return not i in good))
			if good.size() == 1: tell(line("one", good[0], rng))
			else: quip_late("none" if good.is_empty() else "all" if good.size() == ids.size() else "some")
			begin("show", 5.0, false, 1.9)
		_:
			if r + 1 < N: round_()
			else: over = true
func bot(id: int, p: Pad, dt: float) -> void:
	if step_ != "pick": p.move = Vector2.ZERO; return
	if not bot_push(id, p, dt) or pick.has(id) or PICK - left() < .6 + (id * 5 + r) % 7 * .3: return
	var s := slots().find(goal())
	if rng.randf() < .12 + r * .07: s = rng.randi() % int(K.k)
	bot_push(id, p, 0, dirs()[s])
func build() -> void:
	super(); shelf(Y); var red := Make.mat(Color("#e2483d"), .3); var ring := Make.mat(UI.GOLD, .3)
	for i in 4:
		var c := Node3D.new(); add_child(c); cups.append(c); Make.add(c, Make.tube(.5, .72, 1.5, 32), red, Vector3(0, .75, 0)); Make.add(c, Make.tube(.75, .77, .16, 32), ring, Vector3(0, .1, 0)); Make.add(c, Make.tube(.585, .625, .22, 32), ring, Vector3(0, .95, 0)); Make.add(c, Make.tube(.4, .5, .08, 32), red, Vector3(0, 1.53, 0))
	ball = Make.add(self, Make.ball(.34), Make.mat(Color("#fff3d6"), .3)); gold = Make.add(self, Make.ball(.34), Make.mat(Color("#ffc61a"), .2, .35, .3))
func sx(k: int) -> float: return 1.2 + (k - (K.k - 1) / 2.0) * (2.9 if K.k == 3 else 2.35)
func view(dt: float) -> void:
	super(dt); var play: bool = K.has("sw"); ball.visible = play; gold.visible = play and K.g >= 0
	for i in 4: cups[i].visible = play and i < K.k
	if not play: return
	var t := _clk if K.ph == "mix" else 999.0; var o := range(K.k); var pos := {}; var j := 0
	for s in K.sw:
		if t < s[2]: break
		j += 1; var e: float = (t - s[2]) / s[3]
		if e >= 1:
			if not s[4]: var x: int = o[s[0]]; o[s[0]] = o[s[1]]; o[s[1]] = x
			continue
		e = smoothstep(0, 1, e) if not s[4] else sin(e * PI) * .3; var m := (sx(s[0]) + sx(s[1])) / 2; var h := (sx(s[1]) - sx(s[0])) / 2
		pos[o[s[0]]] = Vector3(m - h * cos(e * PI), 0, .75 * sin(e * PI)); pos[o[s[1]]] = Vector3(m + h * cos(e * PI), 0, -.75 * sin(e * PI))
	if K.ph == "mix" and j > done: Sfx.play("whoosh", 1.1 + randf() * .5, -7)
	done = j if K.ph == "mix" else 0
	for k in o.size():
		var c: int = o[k]; var p: Vector3 = pos.get(c, Vector3(sx(k), 0, 0)); var up := 0.0
		if K.ph == "mix": up = smoothstep(.3, .6, _clk) * (1 - smoothstep(1.6, 1.9, _clk))
		if K.ph == "show": up = smoothstep(0, .3, _clk - _lift(c))
		cups[c].position = p + Vector3(0, Y + up * 1.25, -1.5 - up * .3); cups[c].rotation.x = -up * .5
		var b: MeshInstance3D = ball if c == K.b else gold if c == K.g else null
		if b: b.position = p + Vector3(0, Y + .34, -1.5 + (up * .15)); b.visible = up > .02
func _lift(c: int) -> float: return 1.7 if c == goal() else .35 + .35 * (c if c < goal() else c - 1)
func page() -> void:
	top_(L.t("Round %d of %d", "Runde %d von %d") % [K.c, N] + (L.t("  ·  Find the GOLDEN ball!", "  ·  Finde die GOLDENE Kugel!") if K.g >= 0 else "") + (L.t("  ·  Double points", "  ·  Doppelte Punkte") if K.c == N else ""), 40)
	if K.ph == "mix": return
	var o := slots()
	for k in K.k:
		var v := at_(Vector3(sx(k), Y + (1.75 if K.ph == "pick" else 1.5), -1.2)); v.position.y -= 90 if K.ph == "pick" else 0
		if K.ph == "pick": var a := Arrow.of(dirs()[k], 74, FOUR[dirs()[k]]); a.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(a); pop_in(a, .05 * k, "tick"); continue
		var w := ids.filter(func(i: int) -> bool: return K.p.get(i, -1) == k)
		if w: who(v, w, 22, .1)
		late(_lift(o[k]), func() -> void: Sfx.play("ding" if o[k] == goal() else "empty"))
