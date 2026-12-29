extends Arena
# Everybody against one alarm clock. It announces every attack. After its last stomp it is dizzy: run up to it, hits count triple.
var b := {"p": Vector3(0, 0, -2), "y": 0.0, "hp": 1.0, "max": 1.0, "do": "wake", "t": 3.0, "n": 0, "a": 0.0, "to": Vector3.ZERO, "shut": 0.0}
var lives := {}
var down := {}               # seat -> [seconds lying, seconds of help]
var pts := {}
var hits := {}               # collected damage since the last "+"
var bul: Array = []          # [pos2, vel2]
var rings: Array = []        # [n, pos, radius]
var mini: Array = []         # {n, p, hp}
var arm := []                # [angle, length] while the hands sweep
var num := 0
var before := ""
var won := false
# picture
var clock: Node3D
var face: Node3D
var bells: Array = []
var brows: Array = []
var hands_n: Array = []
var sweep: Array = []
var snooze: MeshInstance3D
var stars: Node3D
var shade: MeshInstance3D
var bmm: MultiMeshInstance3D
var rn := {}
var mn := {}
var hearts := {}
var help := {}
var hpb: MeshInstance3D
var hour: Label3D

func setup() -> void:
	area = Rect2(-13, -7.5, 26, 15); var n := ids.size(); b.max = 500.0 * n + 100; b.hp = b.max
	for i in n: add_pl(ids[i], Vector3((i - (n - 1) / 2.0) * 2.4, 0, 4.5 + (i % 2)), PI); lives[ids[i]] = 3; pts[ids[i]] = 0.0; hits[ids[i]] = 0.0
	put()
func rage() -> int: return 0 if b.hp > b.max * .66 else 1 if b.hp > b.max * .33 else 2
func put() -> void:
	var v := PackedVector2Array(); for x in bul: v.append(x[0])
	S = {"b": [b.p, b.y, b.hp / b.max, b.do, b.t, b.to], "u": v, "r": rings, "m": mini.map(func(m: Dictionary) -> Array: return [m.n, m.p]), "h": arm, "l": lives, "d": down, "s": pts}; pack()
func up() -> Array: return ids.filter(func(i: int) -> bool: return not down.has(i))
func ouch(i: int, from: Vector3) -> void:
	if pl[i].safe > 0 or down.has(i): return
	lives[i] -= 1; var d: Vector3 = pl[i].p - from; d.y = 0; push(i, d.normalized() * 9 + Vector3.UP * 5, .3); pl[i].safe = 1.6; snd("hit"); fx("shake", [.3])
	if lives[i] <= 0:
		down[i] = [0.0, 0.0]; pts[i] = maxf(0, pts[i] - 8); pl[i].safe = 0.0; snd("wrong", .8); fx("at", [pl[i].p, ["Zzz…", "Zzz…"], Game.me.color(i).lightened(.3)])
		if up().is_empty(): b.hp = minf(b.max, b.hp + b.max * .07); fx("say", [["Everyone overslept!", "Alle verschlafen!"], Color("#ff8a6a")]); snd("buzz", .6); for e in down: down[e][0] = 6.5
func rise(i: int, h: int) -> void: down.erase(i); lives[i] = h; pl[i].safe = 2.0; pl[i].stun = 0.0; pl[i].v.y = 6; pl[i].air = true; snd("right"); fx("burst", [pl[i].p + Vector3.UP, Color("#8fe07a"), 16])
func next_move() -> void:
	var a := ["ring", "gears", "hands", "stomp", "minis"].filter(func(x: String) -> bool: return x != before); before = "stomp" if b.n % 3 == 2 and before != "stomp" else a[rng.randi() % a.size()]; b.n += 1
	b.do = "w_" + before; b.t = {"ring": .8, "gears": .7, "hands": 1.2, "stomp": .6, "minis": .8}[before]; b["k"] = 0; b.a = rng.randf() * TAU; arm = []
	if before == "hands": arm = [[b.a, 0.0]] if rage() == 0 else [[b.a, 0.0], [b.a + PI * .8, 0.0]]; snd("reload")
	else: snd("buzz", {"ring": 1.6, "gears": 1.0, "stomp": .5, "minis": 2.2}[before])
func target_pos() -> Vector3: var a := up(); return pl[a[rng.randi() % a.size()]].p if a else Vector3(0, 0, 2)
func boss(dt: float) -> void:
	var q := rage(); var sp := kn("speed"); b.t -= dt
	match b.do:
		"wake", "rest": if b.t <= 0: next_move()
		"w_ring":
			if b.t <= 0:
				num += 1; rings.append([num, b.p, 1.2]); snd("gong", 1.2); fx("shake", [.3]); b.k += 1
				if b.k > q + (1 if ids.size() > 4 else 0): b.do = "rest"; b.t = 1.6 - q * .3
				else: b.t = 1.0 - q * .12
		"w_gears": if b.t <= 0: b.do = "gears"; b.t = 2.6 + q * .5
		"gears":
			b.a += dt * (1.5 + q * .4); b["e"] = b.get("e", 0.0) - dt * sp
			if b.e <= 0 and bul.size() < 105:
				b.e = .24 - q * .03; snd("tick", 1.4)
				for k in 3 + q: var v := Vector2.from_angle(b.a + k * TAU / (3 + q)); bul.append([Vector2(b.p.x, b.p.z) + v * 1.7, v * (4.2 + q * .5) * sp])
			if b.t <= 0: b.do = "rest"; b.t = 1.4 - q * .3
		"w_hands": if b.t <= 0: b.do = "hands"; b.t = 4.2 + q * .6; b["way"] = 1 if rng.randf() < .5 else -1; snd("whoosh", .5)
		"hands":
			for k in arm.size():
				arm[k][1] = move_toward(arm[k][1], [10.5, 7.0][k], dt * 16); arm[k][0] += (1.05 + q * .28) * sp * dt * b.way * [1.0, 1.0][k]
				for i in up():
					var d := Vector2(pl[i].p.x - b.p.x, pl[i].p.z - b.p.z); var u := Vector2.from_angle(arm[k][0]); var al := d.dot(u)
					if al > .8 and al < arm[k][1] and absf(d.cross(u)) < .28 + rad() * .6 and pl[i].p.y < .75: ouch(i, pl[i].p - Vector3(-u.y, 0, u.x) * b.way)
			if b.t <= 0: arm = []; b.do = "rest"; b.t = 1.4 - q * .3
		"w_stomp": if b.t <= 0: b.do = "fly"; b.t = 1.25 - q * .12; b["from"] = b.p; b.to = target_pos(); snd("jump", .5)
		"fly":
			var l: float = 1.25 - q * .12; var u: float = 1 - maxf(0, b.t) / l; b.y = sin(u * PI) * 6.5; b.p = (b.from as Vector3).lerp(b.to, smoothstep(.1, .9, u))
			if u < .5: var a := up(); if a: a.sort_custom(func(x: int, y: int) -> bool: return pl[x].p.distance_to(b.to) < pl[y].p.distance_to(b.to)); b.to = (b.to as Vector3).move_toward(pl[a[0]].p * Vector3(1, 0, 1), dt * 4.5)
			b.to = Vector3(clampf(b.to.x, -10.5, 10.5), 0, clampf(b.to.z, -5, 5))
			if b.t <= 0:
				b.y = 0.0; b.p = b.to; b.k += 1; fx("boom", [b.p + Vector3.UP * .3, 3.0]); num += 1; rings.append([num, b.p, 2.0])
				for i in up(): if Vector2(pl[i].p.x - b.p.x, pl[i].p.z - b.p.z).length() < 2.7: ouch(i, b.p)
				if b.k > q: b.do = "dizzy"; b.t = 3.6; snd("ding", .6); fx("at", [b.p + Vector3.UP * 2.5, ["Snooze! Go!", "Schlummertaste! Los!"], Color("#a8f07a")])
				else: b.do = "w_stomp"; b.t = .4
		"dizzy": if b.t <= 0: b.do = "rest"; b.t = .7
		"w_minis":
			if b.t <= 0: for k in 2 + q + ids.size() / 3: num += 1; var v := Vector2.from_angle(rng.randf() * TAU); mini.append({"n": num, "p": b.p + Vector3(v.x, 0, v.y) * 2.2, "hp": 3.0}); snd("pop")
			if b.t <= 0: b.do = "rest"; b.t = 2.2 - q * .4
	if b.do in ["rest", "wake", "w_ring", "gears", "w_gears"]: b.p = b.p.move_toward(Vector3(sin(time * .3) * 5, 0, -1.5 + sin(time * .5) * 2), dt * .9)
func throw_at(i: int, o: Dictionary) -> void:
	var to: Vector3 = b.p; var m := {}; var d := Vector2(to.x - o.p.x, to.z - o.p.z).length()
	for x in mini: var l: float = x.p.distance_to(o.p); if l < 5 and l < d: d = l; m = x; to = x.p
	o.cd = .34; o.f = atan2(to.x - o.p.x, to.z - o.p.z); fx("act", [i, "throw"]); fx("slip", [i, to + Vector3.UP * (1.6 if m.is_empty() else .4)]); snd("whoosh", 1.8)
	if m: m.hp -= 2; if m.hp <= 0: mini.erase(m); pts[i] += 4; fx("burst", [m.p + Vector3.UP * .4, UI.GOLD, 12]); snd("crack", 1.4); fx("at", [m.p, "+4", UI.GOLD])
	if m: return
	var dmg := lerpf(3.2, 1.3, clampf((d - 2.5) / 7, 0, 1))
	if b.do == "dizzy" and d < 3.9: dmg *= 3.0; fx("burst", [b.p + Vector3.UP * 2.8, Color("#a8f07a"), 5])
	b.hp -= dmg; pts[i] += dmg; hits[i] += dmg
	if hits[i] >= 50: hits[i] -= 50; fx("at", [o.p, "+50", UI.GOLD]); snd("coin", 1.2)
	if b.hp <= 0 and not won: won = true; over = true; pts[i] += 5; fx("boom", [b.p + Vector3.UP * 1.5, 6.0]); fx("say", [["Back to sleep!", "Weiterschlafen!"], UI.GOLD]); snd("win"); bul.clear(); rings.clear(); mini.clear(); arm = []; b.do = "dead"
func tick(dt: float) -> void:
	boss(dt)
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i)
		if down.has(i):
			var d: Array = down[i]; o.stun = .1; walk(i, p, dt); d[0] += dt; var helper := 0
			for e in up(): if pl[e].p.distance_to(o.p) < 2.0: helper = e
			if helper: d[1] += dt; if d[1] >= 1.3: rise(i, 2); pts[helper] += 15; fx("at", [pl[helper].p, "+15", Color("#8fe07a")])
			if down.has(i) and d[0] > 9: rise(i, 2)
			continue
		walk(i, p, dt, 6.6 if not p.down(0) else 5.2, 60, 10.5 if false else 0.0)
		if p.hit[1] and not o.air and o.stun <= 0: o.v.y = 10.5; o.air = true; fx("act", [i, "jump"]); snd("jump")
		if p.hit[2] and mem(i, "roll", 0.0) <= time: var c: float = o.cd; o.cd = 0.0; dash(i, 15, c); remember(i, "roll", time + 1.4)
		if p.down(0) and o.cd <= 0 and o.stun <= 0 and not over: throw_at(i, o)
		var q := Vector2(o.p.x - b.p.x, o.p.z - b.p.z); if b.y < 1 and q.length() < 1.9 and q.length() > .01: q = q.normalized() * 1.9; o.p.x = b.p.x + q.x; o.p.z = b.p.z + q.y
	bump(.7)
	for x in bul: x[0] += x[1] * dt
	bul = bul.filter(func(x: Array) -> bool: return absf(x[0].x) < 13.4 and absf(x[0].y) < 8)
	for x in bul.duplicate(): for i in up(): if x[0].distance_to(Vector2(pl[i].p.x, pl[i].p.z)) < rad() * .75 + .28 and pl[i].p.y < 1.1 and pl[i].safe <= 0: ouch(i, Vector3(x[0].x, 0, x[0].y)); bul.erase(x); break
	for r in rings.duplicate():
		r[2] += 7.2 * kn("speed") * dt; if r[2] > 20: rings.erase(r)
		for i in up(): if absf(Vector2(pl[i].p.x - r[1].x, pl[i].p.z - r[1].z).length() - r[2]) < .4 and pl[i].p.y < .6: ouch(i, r[1])
	for m in mini.duplicate():
		var a := up(); if a.is_empty(): continue
		a.sort_custom(func(x: int, y: int) -> bool: return pl[x].p.distance_to(m.p) < pl[y].p.distance_to(m.p)); var d: Vector3 = pl[a[0]].p - m.p; d.y = 0; m.p += d.normalized().rotated(Vector3.UP, sin(time * 4 + m.n) * .6) * (3.0 + rage() * .5) * dt * kn("speed")
		if d.length() < .95 and pl[a[0]].p.y < 1: mini.erase(m); ouch(a[0], m.p); fx("boom", [m.p + Vector3.UP * .4, 1.4])
	if left() < 12 and left() + dt >= 12: fx("say", [["Almost seven!", "Gleich sieben Uhr!"], Color("#ff8a6a")]); snd("whistle")
	put()
func rank() -> Array: return rank_by(func(i: int) -> int: return int(pts[i]))
func chip(id: int) -> String: return "%d" % int(S.s[id]) if S.has("s") else ""
func bot(id: int, p: Pad, _dt: float) -> void:
	p.press(0, false); p.move = Vector2.ZERO
	if down.has(id) or over: return
	var o: Dictionary = pl[id]; var me_ := Vector2(o.p.x, o.p.z); var bp := Vector2(b.p.x, b.p.z); var skill_ := .62 + .3 * sin(id * 3.7); var flee := Vector2.ZERO
	for x in bul: var d: Vector2 = me_ - x[0]; if d.length() < 2.2 and (x[1] as Vector2).dot(d) > 0: var s: Vector2 = (x[1] as Vector2).orthogonal().normalized(); flee += s * signf(s.dot(d) + .01) * (2.4 - d.length())
	for m in mini: var d := me_ - Vector2(m.p.x, m.p.z); if d.length() < 2.4: flee += d.normalized() * 1.2
	if b.do == "fly" or b.do == "w_stomp": var d := me_ - Vector2(b.to.x, b.to.z); if d.length() < 4 and b.do == "fly": flee += d.normalized() * 3
	var react := rng.randf() < skill_ * .55
	for r in rings: var g: float = me_.distance_to(Vector2(r[1].x, r[1].z)) - r[2]; if g > .2 and g < 1.6 and react and not o.air: p.tap(1)
	for h in arm: var u := Vector2.from_angle(h[0]); var d := me_ - bp; var ahead: float = u.angle_to(d) * float(b.get("way", 1)); if d.length() < h[1] + .4 and ahead > 0 and ahead < 1.9 / maxf(1.5, d.length()) + .12 and react and not o.air: p.tap(1)
	var want := bp + (me_ - bp).normalized().rotated(sin(time * .6 + id * 2) * .35) * (5.2 + sin(id * 2.0) * 1.4)
	if b.do == "dizzy": want = bp + Vector2.from_angle(id * TAU / ids.size() + .6) * 2.5
	for e in down: if e != id and pl[e].p.distance_to(o.p) < 9 and near(e, up()) == id: want = Vector2(pl[e].p.x, pl[e].p.z)
	want.x = clampf(want.x, -12, 12); want.y = clampf(want.y, -6.5, 6.5); var go_ := want - me_
	p.move = flee.normalized() if flee.length() > .4 and rng.randf() < skill_ + .2 else go_.normalized() if go_.length() > .7 else Vector2.ZERO
	if flee.length() > 2.5 and rng.randf() < .03: p.tap(2)
	p.press(0, fmod(time * .5 + id * .31, 1.0) < .75)

# --- picture ---
func build() -> void:
	area = Rect2(-13, -7.5, 26, 15); Make.world(self, Color("#2f3a78"), Color("#8f86b8"), knob.has("dark"), Color("#d8dcff")); camera(Vector3(0, 20.5, 16.5), Vector3(0, 0, .2), 41)
	var j := Junk.new(); j.box(Vector3(29, 1.2, 18), Color("#5a4060"), Vector3(0, -.8, 0), Vector3.ZERO, .4); j.box(Vector3(27.4, .3, 16.4), Color("#6e5478"), Vector3(0, -.15, 0), Vector3.ZERO, .12)
	j.tube(7.4, 7.4, .04, Color("#c9bfd8"), Vector3(0, .012, 0), Vector3.ZERO, 48); j.tube(6.6, 6.6, .05, Color("#8f7fae"), Vector3(0, .016, 0), Vector3.ZERO, 48); j.tube(3.4, 3.4, .06, Color("#c9bfd8"), Vector3(0, .02, 0), Vector3.ZERO, 40); j.tube(2.8, 2.8, .07, Color("#8f7fae"), Vector3(0, .024, 0), Vector3.ZERO, 40)
	for k in 28: var a := k * TAU / 28; j.tube(.85, .85, .035, Color("#c9bfd8"), Vector3(cos(a) * 7.5, .01, sin(a) * 7.35), Vector3.ZERO, 14)
	j.tube(2.0, 2.4, .8, Color("#c98d53"), Vector3(-17.6, -.8, -7), Vector3.ZERO, 28); j.tube(.3, .3, 3.0, Color("#c98d53"), Vector3(-17.6, 1, -7)); j.tube(1.7, 2.9, 2.9, Color("#f2cf7a"), Vector3(-17.6, 3.8, -7), Vector3.ZERO, 32)       # bedside lamp
	for k in 3: j.box(Vector3(5.2 - k * .4, .8, 3.8), [Color("#3f7f8a"), Color("#c0563a"), Color("#d9a441")][k], Vector3(17.6, -.9 + k * .82, -5.6), Vector3(0, .2 - k * .15, 0), .14); j.box(Vector3(4.9 - k * .4, .56, 3.7), Color("#ece2cc"), Vector3(17.7, -.9 + k * .82, -5.5), Vector3(0, .2 - k * .15, 0), .05)
	j.tube(1.3, 1.1, 3.0, Color("#8fb8d8"), Vector3(17.4, .2, 2.6), Vector3.ZERO, 28); j.tube(1.15, 1.15, .05, Color("#5f9ac8"), Vector3(17.4, 1.5, 2.6), Vector3.ZERO, 28)
	for s: float in [-1, 1]: j.part(Make.ring(1.0, 1.2), Color("#2f2a33"), Vector3(-17.2, -.7, 3.4 + s * 1.35), Vector3(1, 1, 1)); j.box(Vector3(2.6, .14, .14), Color("#2f2a33"), Vector3(-15.0, -.7, 3.4 + s * 2.4), Vector3.ZERO, .05)
	j.box(Vector3(.2, .14, .7), Color("#2f2a33"), Vector3(-17.2, -.7, 3.4), Vector3.ZERO, .05)
	for k in 6: j.ball(.35, [Color("#e8604a"), Color("#4aa86a"), Color("#e8b33a")][k % 3], Vector3(-16.4 + k % 3 * .9, -1, -1.6 + (k / 3) * .9), Vector3(1, .6, 1))
	j.bake(self)
	var l := OmniLight3D.new(); l.position = Vector3(-15.5, 5, -5); l.light_color = Color("#ffc46a"); l.omni_range = 17; l.light_energy = 1.3; add_child(l)
	clock = Node3D.new(); add_child(clock); var red := Color("#d8432f"); var gold := Color("#e0ab3a")
	face = Node3D.new(); face.position.y = 1.95; clock.add_child(face)
	Make.add(face, Make.tube(1.75, 1.75, 1.0, 48), Make.mat(red, .25), Vector3.ZERO, Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(face, Make.ring(1.5, 1.85), Make.mat(gold, .25, 0, .4), Vector3(0, 0, .5), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(face, Make.tube(1.52, 1.52, .06, 48), Make.mat(Color("#f4ead0"), .6), Vector3(0, 0, .52), Vector3.ONE, Vector3(PI / 2, 0, 0))
	for k in 12: var a := k * TAU / 12; Make.box(face, Vector3(.09, .28 if k % 3 == 0 else .16, .05), UI.DARK, Vector3(sin(a) * 1.3, cos(a) * 1.3, .56), .02).rotation.z = -a
	for s: float in [-1, 1]:
		Make.add(face, Make.ball(.38), Make.mat(Color.WHITE, .2), Vector3(s * .52, .28, .58), Vector3(1, 1.15, .4)); Make.add(face, Make.ball(.17), Make.mat(Color("#1b1210"), .15), Vector3(s * .46, .24, .74), Vector3(1, 1.15, .4)); brows.append(Make.box(face, Vector3(.8, .16, .14), UI.DARK, Vector3(s * .52, .74, .7), .05))
		var bl := Node3D.new(); bl.position = Vector3(s * 1.05, 1.62, 0); bl.rotation.z = -s * .5; face.add_child(bl); bells.append(bl); Make.add(bl, Make.ball(.62), Make.mat(gold, .2, 0, .4), Vector3(0, .1, 0), Vector3(1, .75, 1)); Make.add(bl, Make.ball(.13), Make.mat(gold), Vector3(0, .62, 0))
		Make.add(clock, Make.pill(.2, 1.0), Make.mat(gold, .25, 0, .4), Vector3(s * .95, .42, 0), Vector3.ONE, Vector3(0, 0, s * .4)); Make.add(clock, Make.ball(.34), Make.mat(red.darkened(.3)), Vector3(s * 1.15, .14, .12), Vector3(1, .6, 1.4))
	for k in 2: var h := Node3D.new(); h.position = Vector3(0, -.12, .6 + k * .03); face.add_child(h); Make.box(h, Vector3([.13, .09][k], [.8, 1.15][k], .05), UI.DARK, Vector3(0, [.35, .5][k], 0), .02); hands_n.append(h)
	Make.add(face, Make.ball(.13), Make.mat(red), Vector3(0, -.12, .66)); Make.box(face, Vector3(.7, .14, .06), UI.DARK, Vector3(0, -.72, .58), .06)
	snooze = Make.add(face, Make.tube(.42, .5, .3), Make.mat(Color("#7ed05a"), .3, .2).duplicate(), Vector3(0, 1.85, 0)); stars = Node3D.new(); stars.position.y = 4.4; clock.add_child(stars); for k in 5: var q := Make.add(stars, Make.ball(.17), Make.mat(UI.GOLD, .3, 1.5), Vector3(cos(k * 1.257) * 1.5, 0, sin(k * 1.257) * 1.5)); q.scale = Vector3(1, .5, 1)
	for k in 2: var h := Node3D.new(); add_child(h); Make.add(h, Make.pill(.2, 1.0), Make.mat(Color("#ff6a4a"), .3, 1.2), Vector3(.5, 0, 0), Vector3.ONE, Vector3(0, 0, PI / 2)); sweep.append(h)
	shade = Make.add(self, Make.tube(2.7, 2.7, .03, 40), Make.mat(Color(1, .25, .15, .55), .6, .6), Vector3.ZERO)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var gj := Junk.new(); gj.tube(.3, .3, .16, Color("#f7c84a")); for k in 6: gj.box(Vector3(.2, .16, .22), Color("#f7c84a"), Vector3(cos(k * PI / 3) * .34, 0, sin(k * PI / 3) * .34), Vector3(0, -k * PI / 3, 0), .03)
	gj.tube(.13, .13, .18, Color("#a8481f")); var gm := gj.bake(self); mm.mesh = gm.mesh; gm.queue_free(); mm.instance_count = 110; mm.visible_instance_count = 0; bmm = MultiMeshInstance3D.new(); bmm.multimesh = mm; var gmat: StandardMaterial3D = gm.material_override.duplicate(); gmat.emission_enabled = true; gmat.emission = Color("#c9701a"); gmat.emission_energy_multiplier = .6; bmm.material_override = gmat; add_child(bmm)
	var bar := Node3D.new(); bar.position = Vector3(0, .8, -9.4); bar.rotation.x = -.85; add_child(bar); Make.box(bar, Vector3(15.4, .95, .2), UI.DARK, Vector3.ZERO, .2); hpb = Make.add(bar, Make.round_box(Vector3(15, .62, .24), .15), Make.mat(Color("#ee5a3a"), .4, .35), Vector3(0, 0, .04)); hour = Make.label(self, "", Vector3(0, 1.3, -9.2), 70, UI.CREAM)
	make_figs()
	for i in ids:
		var a := []; var n := Node3D.new(); n.position.y = 2.1; figs[i].add_child(n); for k in 3: a.append(Make.add(n, Make.ball(.13), Make.mat(Color("#ff5a6a"), .3, .6), Vector3((k - 1) * .36, 0, 0)))
		hearts[i] = [n, a]; help[i] = Make.add(self, Make.ring(1.75, 1.95), Make.mat(Color("#8fe07a"), .3, 1.0), Vector3.ZERO, Vector3(1, .4, 1)); if figs[i].tag: figs[i].tag.position.y = 2.6
func view(dt: float) -> void:
	show_figs(dt); if not S.has("b"): return
	var s: Array = S.b; var k := 1 - exp(-22 * dt); clock.position = clock.position.lerp(s[0] + Vector3.UP * s[1], k); var do: String = s[3]; var warn := do.begins_with("w_"); var diz := do == "dizzy"; clock.visible = do != "dead"
	face.rotation = face.rotation.lerp(Vector3(-.42 + (sin(time * 3) * .12 if diz else 0.0), sin(time * .7) * .15 if not diz else sin(time * 4) * .5, sin(time * 55) * .09 if warn else sin(time * 2.2) * .05 if not diz else sin(time * 5) * .2), k)
	var sq := .8 if do == "w_stomp" else 1.15 if do == "fly" else 1.0 + absf(sin(time * 4)) * .03; clock.scale = clock.scale.lerp(Vector3(2 - sq, sq, 2 - sq) * 1.12, k)
	for q in 2: bells[q].position.y = 1.62 + (absf(sin(time * 60 + q)) * .12 if warn or do == "gears" else 0.0); brows[q].rotation.z = lerpf(brows[q].rotation.z, (-1 if q == 0 else 1) * (-.25 if diz else .32 + (1 - s[2]) * .25), k)
	hands_n[1].rotation.z = -(1 - s[2]) * TAU + time * (9 if do == "hands" else 0); hands_n[0].rotation.z = -PI - (1 - s[2]) * .5; hour.text = "%d:%02d" % [6 if s[2] > 0 else 7, int((1 - s[2]) * 60) % 60]
	(snooze.material_override as StandardMaterial3D).emission_energy_multiplier = 1.5 + sin(time * 14) if diz else .1; snooze.scale = Vector3.ONE * (1.5 + sin(time * 14) * .2 if diz else 1.0); stars.visible = diz; stars.rotation.y += dt * 4
	hpb.scale.x = lerpf(hpb.scale.x, maxf(.005, s[2]), k); hpb.position.x = -(1 - hpb.scale.x) * 7.5
	shade.visible = do in ["fly", "w_stomp"] and s[5] != Vector3.ZERO and (do == "fly"); if shade.visible: shade.position = s[5] + Vector3.UP * .06; shade.scale = Vector3.ONE * (1.0 + sin(time * 20) * .05)
	for q in 2:
		sweep[q].visible = S.h.size() > q; if not sweep[q].visible: continue
		var h: Array = S.h[q]; var len_: float = h[1] if h[1] > .1 else 10.0; sweep[q].position = s[0] + Vector3.UP * (.45 if h[1] > .1 else .05); sweep[q].rotation.y = -h[0]; var th := 1.0 if h[1] > .1 else .25 + .15 * sin(time * 25); sweep[q].scale = Vector3(len_, th, th)
	var mm := bmm.multimesh; var u: PackedVector2Array = S.u; mm.visible_instance_count = mini_(u.size(), 110)
	for q in mini_(u.size(), 110): mm.set_instance_transform(q, Transform3D(Basis(Vector3.UP, time * 6 + q) * Basis(Vector3.RIGHT, .3), Vector3(u[q].x, .7, u[q].y)))
	sync(rn, S.r, func(r: Array) -> Node3D: return Make.add(self, Make.ring(.95, 1.0), Make.mat(Color("#ffd84a"), .3, 1.4), r[1]))
	for r in S.r: var q: Node3D = rn[r[0]]; q.position = r[1] + Vector3.UP * .2; var c := lerpf(q.scale.x, r[2], .6); q.scale = Vector3(c, 5.0, c)
	sync(mn, S.m, tiny)
	for m in S.m: var n: Node3D = mn[m[0]]; n.position = n.position.lerp(m[1], k); n.position.y = absf(sin(time * 12 + m[0])) * .3; n.rotation.z = sin(time * 40 + m[0]) * .15
	for i in ids:
		var f: Fig = figs[i]; var dn: bool = S.d.has(i); f.rotation.x = lerpf(f.rotation.x, -1.35 if dn else 0.0, 1 - exp(-10 * dt)); if dn: f.position.y = .35; f.mood = "stun"
		help[i].visible = dn; if dn: help[i].position = S.p[i][0] + Vector3.UP * .1; help[i].scale = Vector3(1, .4, 1) * (1 - S.d[i][1] / 1.3 * .65)
		hearts[i][0].visible = not dn; hearts[i][0].global_rotation = Vector3.ZERO; for q in 3: hearts[i][1][q].visible = S.l[i] > q
func tiny(m: Array) -> Node3D:
	var n := Node3D.new(); n.position = m[1]; add_child(n); var lie := Vector3(PI / 2 - .4, 0, 0)
	Make.add(n, Make.tube(.42, .42, .3), Make.mat(Color("#4aa8c0")), Vector3(0, .5, 0), Vector3.ONE, lie); Make.add(n, Make.tube(.34, .34, .32), Make.mat(Color("#f4ead0")), Vector3(0, .5, .02), Vector3.ONE, lie)
	for x: float in [-.25, .25]: Make.add(n, Make.ball(.16), Make.mat(UI.GOLD), Vector3(x, 1.0, 0)); Make.add(n, Make.ball(.07), Make.mat(Color("#1b1210")), Vector3(x * .5, .62, .22))
	return n
static func mini_(a: int, c: int) -> int: return a if a < c else c
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	if n == "slip" and DisplayServer.get_name() != "headless":
		var q := Node3D.new(); var c := Game.me.color(a[0]); q.position = figs[a[0]].position + Vector3.UP * 1.2; add_child(q); Make.add(q, Make.pill(.16, .7), Make.mat(c), Vector3.ZERO, Vector3(1.2, 1, .6), Vector3(PI / 2, 0, 0)); Make.add(q, Make.ball(.2), Make.mat(c.lightened(.3)), Vector3(0, .1, .15), Vector3(1.1, .8, 1)); q.scale = Vector3.ONE * 1.3
		var t := q.create_tween().set_parallel(); t.tween_property(q, "position", a[1], .2); t.tween_property(q, "rotation", Vector3(9, 3, 0), .2); t.chain().tween_callback(func() -> void: FX.burst(self, a[1], c, 3, 4); clock.scale *= 1.03; q.queue_free())
