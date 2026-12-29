extends Arena
# Curling with yourself as the stone. Everybody aims at the same time, then all slide at once. Four rounds of two slides.
const R := 9.6; const BIG := 1.25; const ROUNDS := 4; const RINGS := [[1.35, 5], [2.9, 3], [4.5, 2], [6.1, 1]]
const AIM := 5.0
var pts := {}; var ch := {}; var up := {}; var lock := {}; var brk := {}
var rnd := 0; var slide := 0; var ph := "aim"; var pt := 0.0; var shots := []
var salt := []; var ar := {}; var sal := []; var plate: Node3D; var spin_ := {}; var tv := 0.0; var rings := []

func rad() -> float: return .5 * BIG * kn("size")
func decel() -> float: return 7.0 * (.35 + .65 * kn("fric"))
func center(t: float, r: int) -> Vector3: return Vector3(cos(t * .8) * 2.4, 0, sin(t * .8) * 1.9) if r == 2 else Vector3.ZERO
func setup() -> void:
	fence = false; for i in ids: pts[i] = 0
	round_(); snap()
func round_() -> void:
	circle_spawn(R - 1.5); slide = 0; salt.clear()
	if rnd >= 1: var a0 := rng.randf() * TAU; for k in 3 + int(rnd == 3): var a := a0 + TAU * k / (3 + int(rnd == 3)); salt.append(Vector3(cos(a) * 5.3, 0, sin(a) * 5.3))
	aim_()
func aim_() -> void:
	ph = "aim"; pt = AIM / kn("speed")
	for i in ids: ch[i] = 0.0; up[i] = true; lock[i] = false; brk[i] = 0; if not pl[i].on: var a := rng.randf() * TAU; pl[i].p = Vector3(cos(a), 0, sin(a)) * (R - 1.0); pl[i].on = true; pl[i].f = atan2(-cos(a), -sin(a)); pl[i].safe = .8
	for i in ids: pl[i].v = Vector3.ZERO; pl[i].air = false
func floor_at(p: Vector3) -> float: return 0.0 if Vector2(p.x, p.z).length() < R + .1 else -INF
func tick(dt: float) -> void:
	pt -= dt
	match ph:
		"aim":
			for i in ids:
				var o: Dictionary = pl[i]; var p := pad(i); o.safe = maxf(0, o.safe - dt)
				if lock[i]: continue
				if p.move.length() > .25: o.f = rotate_toward(o.f, atan2(p.move.x, p.move.y), (3.0 if ch[i] > 0 else 8.0) * dt)
				if p.down(0): ch[i] += dt * .85 * (1 if up[i] else -1); up[i] = false if ch[i] >= 1 else true if ch[i] <= .04 else up[i]; ch[i] = clampf(ch[i], .03, 1)
				elif ch[i] > 0: lock[i] = true; snd("tick", 1.2)
			if fmod(pt, 1.0) < dt and pt > .5 and pt < 3.5: snd("beep")
			if pt <= 0 or ids.all(func(i: int) -> bool: return lock[i]) and pt < AIM - 1.2:
				ph = "go"; pt = 6.0; snd("whoosh", .8); snd("go")
				for i in ids: var o: Dictionary = pl[i]; if ch[i] > 0: o.v = Vector3(sin(o.f), 0, cos(o.f)) * lerpf(3.5, 17.5, ch[i]); fx("act", [i, "jump"])
		"go":
			for i in ids: move(i, dt)
			hits()
			if pt <= 0 or pt < 5.4 and ids.all(func(i: int) -> bool: return not pl[i].on or pl[i].v.length() < .15 and not pl[i].air):
				slide += 1
				if slide < 2: aim_()
				else: count()
		"count":
			if pt <= 0: 
				rnd += 1
				if rnd >= ROUNDS: over = true; snap(); return
				round_(); fx("say", [[["Mind the salt!", "Achtung, Salz!"], ["The plate is moving!", "Der Teller wandert!"], ["Last round: double points!", "Letzte Runde: doppelte Punkte!"]][rnd - 1], UI.GOLD])
	snap()
func move(i: int, dt: float) -> void:
	var o: Dictionary = pl[i]; if not o.on: return
	o.safe = maxf(0, o.safe - dt)
	if floor_at(o.p) == -INF or o.p.y < 0:
		o.air = true; o.v.y -= 30 * dt; o.p += o.v * dt
		if o.p.y < -6: o.on = false; o.air = false; snd("splash"); fx("burst", [Vector3(o.p.x, -1, o.p.z), Game.me.color(i), 20])
		return
	if pad(i).hit[0] and brk[i] == 0 and o.v.length() > 1: brk[i] = 1; snd("crack", 1.5); fx("burst", [o.p, Color("#f2d667"), 10])
	var l: float = o.v.length(); o.v = o.v / maxf(l, .001) * maxf(0, l - decel() * (3.2 if brk[i] == 1 else 1.0) * dt); o.p += o.v * dt
	if rnd == 2 and l < 2: var c := center(time, 2) - center(time - dt, 2); if ring(i) >= 0: o.p += c                        # whoever sits on the plate rides along
	for q: Vector3 in salt:
		var d: Vector3 = o.p - q; d.y = 0; var m := rad() + .75
		if d.length() < m: d = d.normalized(); o.p = q + d * m; if o.v.dot(d) < 0: o.v = o.v.bounce(d) + d * 3; snd("ding", 1.4); fx("salt", [salt.find(q)])
func hits() -> void:
	var a := ids.filter(func(i: int) -> bool: return pl[i].on and not pl[i].air)
	for x in a.size(): for y in range(x + 1, a.size()):
		var u: Dictionary = pl[a[x]]; var w: Dictionary = pl[a[y]]; var d: Vector3 = w.p - u.p; d.y = 0; var l := d.length()
		if l >= rad() * 2 or l < .001: continue
		d /= l; var k := rad() * 2 - l; u.p -= d * k / 2; w.p += d * k / 2; var rel: float = (u.v - w.v).dot(d)
		if rel <= 0: continue
		var e := 1.0 if rnd < 3 else 1.2; u.v -= d * rel * e; w.v += d * rel * e
		if rel > 2: snd("hit", 1.3 - rel * .03); fx("burst", [(u.p + w.p) / 2 + Vector3.UP * .7, UI.GOLD, int(5 + rel)]); fx("shake", [minf(.5, rel * .03)]); fx("act", [a[x], "hurt"]); fx("act", [a[y], "hurt"]); fx("spin", [a[x], a[y], rel])
func ring(i: int) -> int:
	if not pl[i].on or pl[i].air: return -1
	var l: float = Vector2(pl[i].p.x, pl[i].p.z).distance_to(Vector2(center(time, rnd).x, center(time, rnd).z))
	for k in RINGS.size(): if l < RINGS[k][0] + .15: return k
	return -1
func count() -> void:
	ph = "count"; pt = 2.6; snd("ding"); var m := 2 if rnd == 3 else 1
	for i in ids: var k := ring(i); if k >= 0: pts[i] += RINGS[k][1] * m; fx("at", [pl[i].p + Vector3.UP, "+%d" % (RINGS[k][1] * m), Game.me.color(i)]); fx("cheer", [i]); if k == 0: fx("burst", [pl[i].p + Vector3.UP, Game.me.color(i), 26]); snd("right")
func snap() -> void: S = {"c": ch, "k": lock, "s": pts, "f": ph, "t": pt, "a": salt, "r": rnd, "n": slide}; pack()
func rank() -> Array: return rank_by(func(i: int) -> float: return pts[i] - (minf(20, pl[i].p.length()) * .01 if pl[i].on else .3))          # level: who sits closer
func chip(id: int) -> String: return "" if not S.has("s") else str(S.s[id]) + (" ✓" if S.f == "aim" and S.k[id] else "")

func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]
	if ph == "go": if brk[id] == 0 and o.on and rng.randf() < .3: 
		var c := center(time + .3, rnd); var l: float = o.v.length(); var stop: float = l * l / 2 / decel(); var d: Vector3 = c - o.p; d.y = 0
		if l > 2 and d.length() < l * l / 6 / decel() + .6 and stop > d.length() + 1.5: p.tap(0)
	if ph != "aim": p.press(0, false); p.move = Vector2.ZERO; remember(id, "w", null); return
	if mem(id, "w") == null:
		var c := center(time + AIM * .5 + 1.6, rnd); var d: Vector3 = c - o.p; d.y = 0; var l := d.length(); var v := sqrt(2 * decel() * maxf(.1, l)); var stay := false
		if slide == 1:
			if ring(id) in [0, 1] and rng.randf() < .8: stay = true
			var e := 0; for i in ids: if i != id and ring(i) == 0: e = i
			if e and rng.randf() < .7: d = pl[e].p - o.p; v = minf(17, sqrt(2 * decel() * d.length()) * 1.25); stay = false
		remember(id, "w", [Vector2(d.x, d.z).normalized().rotated(rng.randfn(0, .07)), clampf((v * rng.randf_range(.9, 1.1) - 3.5) / 14.0, .03, 1), time + rng.randf_range(.3, 2.0), stay])
	var w: Array = mem(id, "w"); p.move = w[0]
	if w[3] or time < w[2] or lock[id]: p.press(0, false); return
	p.press(0, ch[id] < w[1])

# ---------------------------------------------------------------- picture: a round table with a plate as target
func build() -> void:
	Make.world(self, Color("#6b4a78"), Color("#efd2a2"), knob.has("dark")); camera(Vector3(0, 20.6, 13.8), Vector3(0, -.2, .95), 41.5)
	Make.add(self, Make.tube(R + .3, R - .1, .7, 72), Course.pattern("planks", Color("#8a5a35"), Color("#a66f3f"), .3, false, .3), Vector3(0, -.36, 0)); Make.add(self, Make.ring(R - .1, R + .5), Make.mat(Color("#6b432b"), .3), Vector3(0, -.2, 0), Vector3(1, .8, 1)); Make.add(self, Make.tube(1.2, 1.8, 14), Make.mat(Color("#6b432b")), Vector3(0, -7.6, 0))
	for k in 9: var a := k * 2.4; Make.add(self, Make.tube(1.0, 1.0, .02, 24), Make.mat(Color(.95, .82, .4, .5), .03), Vector3(cos(a) * (3 + k * .65), .005, sin(a) * (3 + k * .65)), Vector3(1.5 - k % 3 * .4, 1, 1 + k % 2 * .3), Vector3(0, a, 0))
	plate = Node3D.new(); add_child(plate); var cols := [Color("#d8483a"), Color("#eadfc6"), Color("#3f7fb5"), Color("#eadfc6")]
	for k in range(3, -1, -1): var m := Make.add(plate, Make.tube(RINGS[k][0], RINGS[k][0], .02, 64), Make.mat(cols[k], .35), Vector3(0, .05 - k * .01, 0)); rings.append(m)
	for k in 4: var l := Make.label(plate, str(RINGS[k][1]), Vector3(0, .08, [0.0, 2.15, 3.7, 5.3][k]), 90, UI.DARK if k % 2 else UI.CREAM, false); l.rotation.x = -PI / 2; l.outline_size = 0
	var jk := Junk.new(); var g := RandomNumberGenerator.new(); g.seed = 3                     # chairs and floor things around, deep below
	for k in 14: var a := TAU * k / 14 + .2; jk.thing(Junk.PICNIC[g.randi() % 7], Vector3(cos(a) * 17, -6, sin(a) * 13.5), g.randf() * TAU, 1.7, k); jk.base = Transform3D(Basis(), Vector3(cos(a) * 17, -10.6, sin(a) * 13.5)); jk.tube(2.8, 2.8, 9.2, [Color("#8c5bb0"), Color("#c9693f"), Color("#4d9e93")][k % 3].darkened(.2)); jk.tube(3.0, 3.0, .5, Color("#d9c9a6"), Vector3(0, 4.5, 0))
	jk.bake(self)
	for k in 4: var n := Node3D.new(); add_child(n); sal.append(n); n.visible = false; Make.add(n, Make.tube(.5, .75, 1.3, 20), Make.mat(Color("#dfe9ee"), .08), Vector3(0, .65, 0)); Make.add(n, Make.ball(.55), Make.mat(Color("#a9b0b6"), .15, 0, .5), Vector3(0, 1.35, 0), Vector3(1, .8, 1)); Make.label(n, "S", Vector3(0, .7, .72), 70, UI.DARK, false).outline_size = 0
	make_figs()
	for i in ids: figs[i].scale *= BIG; var c := Game.me.color(i); var am := Make.mat(c.lightened(.1), .5, .5); var a := Node3D.new(); add_child(a); ar[i] = a; Make.add(a, Make.round_box(Vector3(.34, .06, 1), .02), am, Vector3(0, 0, .5)); Make.add(a, Make.tube(0, .5, .9, 3), am, Vector3(0, 0, 1.3), Vector3(1, 1, .2), Vector3(PI / 2, 0, 0)); spin_[i] = 0.0
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	match n:
		"spin": for k in 2: spin_[a[k]] = (1 if k else -1) * minf(18, a[2] * 1.6)
		"salt": sal[a[0]].scale = Vector3(1.3, .7, 1.3); FX.burst(self, sal[a[0]].position + Vector3.UP * 1.6, Color.WHITE, 10)
		"cheer": figs[a[0]].act("jump")
func view(dt: float) -> void:
	tv = time if absf(tv + dt - time) > .2 or Game.me.flow.phase != "play" else lerpf(tv + dt, time, .15)
	var old := {}; for i in ids: old[i] = figs[i].rotation.y
	show_figs(dt); plate.position = center(tv, S.r)
	for k in 4: sal[k].visible = k < S.a.size(); sal[k].scale = sal[k].scale.lerp(Vector3.ONE, 1 - exp(-8 * dt)); if k < S.a.size(): sal[k].position = S.a[k]
	for i in ids:
		var f: Fig = figs[i]; var sp: float = S.p[i][3].length(); f.vel = Vector3.ZERO; spin_[i] = lerpf(spin_[i], 0, 1 - exp(-1.8 * dt))
		if S.f == "go": f.mood = "stun" if sp > 11 else "sit" if sp > .3 else ""; f.rotation.y = old[i] + spin_[i] * dt if absf(spin_[i]) > .5 else f.rotation.y
		elif S.f == "aim": f.mood = "aim" if S.c[i] > 0 and not S.k[i] else ""
		elif S.f == "count": f.mood = "cheer" if Vector2(S.p[i][0].x - plate.position.x, S.p[i][0].z - plate.position.z).length() < RINGS[2][0] else "sad"
		var a: Node3D = ar[i]; a.visible = S.f == "aim" and S.p[i][2] & ALIVE; var d := Vector3(sin(S.p[i][1]), 0, cos(S.p[i][1])); a.position = S.p[i][0] + d * .8 + Vector3.UP * .15; a.rotation.y = S.p[i][1]; var l: float = .7 + S.c[i] * 4.2; a.get_child(0).scale.z = l; a.get_child(0).position.z = l / 2; a.get_child(1).position.z = l + .4
