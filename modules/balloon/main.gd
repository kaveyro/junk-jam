extends Module
# A dare: everybody pumps, the bursting point is the same for all and unknown. Tie the knot in time, or throw your only needle at somebody greedy.
const Junk := preload("res://kits/junk.gd")
const ROUNDS := 5; const FLY := 1.15; const SECS := 14.0
enum {PUMP, SAFE_, POP}
var pl := {}
var pts := {}
var burst := 20               # secret: at how many strokes it goes bang
var needles: Array = []       # [from, to, 0..1]
var pt := 0.0
var figs := {}; var nd := {}; var ndl := {}; var bulbs: Array = []; var board: Label3D; var ring := {}; var seen := {}

func setup() -> void:
	phased = true; K = {"ids": ids.duplicate(), "r": 0, "ph": "go"}
	for i in ids: pts[i] = 0
	new_round()
func new_round() -> void:
	K.r += 1; K.ph = "go"; pt = 0; limit = time + SECS + 1.2; needles.clear(); burst = [rng.randi_range(9, 18), rng.randi_range(18, 32), rng.randi_range(18, 32), rng.randi_range(30, 48)][rng.randi() % 4]
	for i in ids: pl[i] = {"n": 0, "st": PUMP, "cd": 0.0, "nee": 1, "to": next_(i, 1, i), "stick": false, "fib": rng.randf_range(-.13, .13), "k": 0}
	if is_inside_tree(): touch(); fx("say", [["Last round: double!", "Letzte Runde: doppelt!"] if K.r == ROUNDS else ["Round %d" % K.r, "Runde %d" % K.r], UI.GOLD])
	put()
func next_(i: int, d: int, from: int) -> int:
	var k := ids.find(from); for q in ids.size(): k = posmod(k + d, ids.size()); if ids[k] != i: return ids[k]
	return 0
func strain(i: int) -> float: return clampf(pl[i].n / float(burst) + pl[i].fib * minf(1, pl[i].n / 8.0), 0, 1.1)
func put() -> void:
	var d := {}; for i in ids: var o: Dictionary = pl[i]; d[i] = [o.n, o.st, roundi(strain(i) * 100), o.nee, o.to]
	S = {"p": d, "n": needles, "s": pts, "b": burst if K.ph == "sum" else 0}

func tick(dt: float) -> void:
	pt += dt * kn("speed")
	if K.ph == "go":
		if pt > 1.2:
			for i in ids: play(i, pl[i], pad(i), dt)
		for q in needles.duplicate():
			q[2] += dt / FLY * kn("speed"); if q[2] < 1: continue
			needles.erase(q); var o: Dictionary = pl[q[1]]
			if o.st == PUMP: bang(q[1], q[0])
			else: fx("ting", [q[1]])
		if time >= limit:
			for i in ids: if pl[i].st == PUMP: knot(i)
		if needles.is_empty() and ids.all(func(i: int) -> bool: return pl[i].st != PUMP): sum_up()
	elif pt > 2.8:
		if K.r >= ROUNDS: over = true
		else: new_round()
	put()
func play(i: int, o: Dictionary, p: Pad, dt: float) -> void:
	o.cd = maxf(0, o.cd - dt); var x := 0 if absf(p.move.x) < .5 else int(signf(p.move.x))
	if x and not o.stick: o.to = next_(i, x, o.to); if o.nee: snd("tick", 1.4)
	o.stick = x != 0
	if p.hit[2] and o.nee and o.to: o.nee = 0; needles.append([i, o.to, 0.0]); fx("throw", [i, o.to])
	if o.st != PUMP: return
	if p.hit[1] and o.n > 0: knot(i); return
	if o.cd <= 0 and (p.hit[0] or p.down(0)):
		o.cd = .1 if p.hit[0] else .2; o.n += 1; fx("pump", [i, o.n, roundi(strain(i) * 100)])
		if o.n >= burst: bang(i, 0)
func knot(i: int) -> void: pl[i].st = SAFE_; fx("knot", [i, pl[i].n])
func bang(i: int, by: int) -> void:
	pl[i].st = POP; fx("bang", [i, by, pl[i].n])
	if by: pts[by] += 3 * dbl()
func dbl() -> int: return 2 if K.r == ROUNDS else 1
func sum_up() -> void:
	var best := 0; K.ph = "sum"; pt = 0; limit = time + 3
	for i in ids: if pl[i].st == SAFE_: best = maxi(best, pl[i].n); pts[i] += pl[i].n * dbl()
	for i in ids: if best and pl[i].st == SAFE_ and pl[i].n == best: pts[i] += 10 * dbl(); fx("best", [i, 10 * dbl()])
	if best == 0: fx("say", [["All popped!", "Alle geplatzt!"], Color("#ff8a6a")]); snd("aww")
	touch()
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.get("s", {}).get(id, 0))
func bot(i: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[i]; p.move = Vector2.ZERO
	if K.ph != "go" or pt < 1.3: return
	if not o.has("cour"): o.cour = rng.randf_range(.5, .97); o.pace = rng.randf_range(.05, .11); o.mean = rng.randf() < .55; o.alert = rng.randf() < .65
	if o.st == PUMP:
		if needles.any(func(q: Array) -> bool: return q[1] == i and q[2] > .45) and o.alert and rng.randf() < .15: p.tap(1); return
		if strain(i) + rng.randf_range(-.03, .03) > o.cour and o.n > 5 and rng.randf() < .2: p.tap(1)
		elif rng.randf() < o.pace: p.tap(0)
	if o.nee and o.mean and rng.randf() < .05:
		var b := 0; for e in ids: if e != i and pl[e].st == PUMP and pl[e].n > 9 and (b == 0 or pl[e].n > pl[b].n): b = e
		if b == 0: return
		if o.to == b:
			if rng.randf() < .3: p.tap(2)
		else: p.move.x = 1

# ---------------------------------------------------------------- picture: a fair stall in the attic
func spot(i: int) -> Vector3: var c: int = K.ids.size(); var k: int = K.ids.find(i); var gap := minf(4.4, 21.5 / c); return Vector3((k - (c - 1) / 2.0) * gap, 0, (.9 if k % 2 else -.7) if c > 4 else 0.0)
static func size_(n: int) -> float: return .32 + .235 * sqrt(n)
func build() -> void:
	var dark := knob.has("dark"); Make.world(self, Color("#7a4a86"), Color("#f0b070"), dark); camera(Vector3(0, 5.6, 17.5), Vector3(0, 4.15, 0), 40); var j := Junk.new()
	j.box(Vector3(27, 1.2, 8), Color("#8a5230"), Vector3(0, -.6, .2), Vector3.ZERO, .2); for k in 13: j.box(Vector3(.06, .04, 7.8), Color("#6b3d22"), Vector3(-12 + k * 2, .01, .2), Vector3.ZERO, .01)
	for k in 13: j.box(Vector3(2.02, 1.0, .2), Color("#d9503a") if k % 2 else Color("#f8ebcf"), Vector3(-12 + k * 2, -.6, 4.3), Vector3.ZERO, .05)
	for k in 17: j.box(Vector3(1.9, 13, .3), Color("#a34a40") if k % 2 else Color("#d6bd96"), Vector3(-15.2 + k * 1.9, 5, -4.4), Vector3.ZERO, .05)
	for k in 17: j.ball(.95, Color("#f0dcb4") if k % 2 else Color("#c9543f"), Vector3(-15.2 + k * 1.9, 9.7, -2.6), Vector3(1, 1.1, .4)); j.box(Vector3(1.9, 2, .5), Color("#f0dcb4") if k % 2 else Color("#c9543f"), Vector3(-15.2 + k * 1.9, 10.8, -2.6), Vector3.ZERO, .05)
	for s: float in [-1.0, 1.0]: j.tube(.4, .4, 13, Color("#f2b134"), Vector3(s * 12.8, 5, -1.8)); j.ball(.65, Color("#d9503a"), Vector3(s * 12.8, 11.6, -1.8)); j.thing("ball", Vector3(s * 12, 0, 2.7), 0, .9, 2 + int(s)); j.thing("die", Vector3(s * 13.5, 0, .8), .5, .8, 1); j.thing("ring", Vector3(s * 14.6, 0, -1.4), 0, 1.2, 1)
	j.box(Vector3(7.4, 1.5, .3), Color("#2b1d18"), Vector3(0, 9.1, -2.0), Vector3.ZERO, .3); j.box(Vector3(7.8, 1.9, .2), Color("#f2b134"), Vector3(0, 9.1, -2.12), Vector3.ZERO, .3); j.bake(self); board = Make.label(self, "", Vector3(0, 9.1, -1.75), 100, UI.CREAM, false)
	for k in 14: bulbs.append(Make.add(self, Make.ball(.16), Make.mat(Color("#ffe9a8"), .3, .9), Vector3(-3.7 + k % 7 * 1.233, 10.0 if k < 7 else 8.2, -1.95)))
	for i in ids:
		var c := Game.me.color(i); var p := spot(i); var b := Junk.new(); b.tube(.95, 1.05, .35, c, Vector3(0, .17, 0)); b.box(Vector3(.75, .16, 1.0), Color("#3a2a24"), Vector3(.95, .1, .5), Vector3.ZERO, .05); b.tube(.12, .12, 1.2, Color("#c3c8d2"), Vector3(.95, .7, .5)); b.bake(self).position = p
		var o := Node3D.new(); o.position = p; add_child(o); var h := Node3D.new(); o.add_child(h); h.position = Vector3(.95, 1.35, .5); Make.box(h, Vector3(.85, .16, .2), c.lightened(.2), Vector3.ZERO, .06); Make.add(h, Make.tube(.06, .06, .9), Make.mat(Color("#c3c8d2"), .2), Vector3(0, -.45, 0))
		var a := Node3D.new(); o.add_child(a); a.position = Vector3(0, 2.75, 0); var bm := Make.mat(c, .1).duplicate() as StandardMaterial3D; bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bm.albedo_color.a = .93; var skin := Make.add(a, Make.ball(1.0), bm, Vector3(0, 1.1, 0), Vector3(1, 1.12, 1)); Make.add(a, Make.tube(.0, .16, .22, 10), Make.mat(c.darkened(.2)), Vector3(0, -.05, 0)); Make.add(skin, Make.ball(.16), Make.mat(Color(1, 1, 1, .75), .1), Vector3(-.42, .55, .66), Vector3(1.3, .8, .4))
		var eyes := []; for s: float in [-.3, .3]: var e := Make.add(skin, Make.ball(.2), Make.mat(Color("#fdf6e4"), .2), Vector3(s, .12, .9), Vector3(1, 1.1, .5)); Make.add(e, Make.ball(.09), Make.mat(Color("#241a18"), .2), Vector3(0, 0, .17)); eyes.append(e)
		var mo := Make.add(skin, Make.ball(.13), Make.mat(Color("#4a1f1c"), .4), Vector3(0, -.3, .92), Vector3(1.2, .4, .4)); var l := Make.label(o, "", Vector3(0, 0, 1.4), 90, UI.CREAM); l.pixel_size = .008; var bow := Make.add(a, Make.ball(.2), Make.mat(Color("#f8ebcf"), .4), Vector3(0, -.02, .1), Vector3(1.8, .7, .7)); bow.visible = false
		var f := Fig.of(i); f.scale = Vector3.ONE * 1.12; f.position = p + Vector3(0, .35, 0); f.set_dark(dark); add_child(f); figs[i] = f; if f.tag: f.tag.position = Vector3(0, .25, 1.15)
		var nn := Make.add(o, Make.tube(.0, .06, .9, 8), Make.mat(Color("#dfe5ea"), .15, 0, .5), Vector3(-.85, 1.5, .5), Vector3.ONE, Vector3(0, 0, .5)); Make.add(nn, Make.ball(.13), Make.mat(c.lightened(.3)), Vector3(0, -.5, 0)); nd[i] = {"o": o, "h": h, "a": a, "m": bm, "e": eyes, "mo": mo, "l": l, "bow": bow, "nn": nn, "s": .3, "sq": 0.0}
		var r := Make.label(self, "▼", Vector3.ZERO, 90, c.lightened(.25)); r.visible = false; ring[i] = r
func view(dt: float) -> void:
	if not S.has("p"): return
	var now := Time.get_ticks_msec() / 1000.0; var k := 1 - exp(-12 * dt); board.text = L.t("ROUND ", "RUNDE ") + "%d/%d" % [K.r, ROUNDS] if not S.b else L.t("BANG AT %d", "KNALL BEI %d") % S.b
	for q in bulbs.size(): bulbs[q].scale = Vector3.ONE * (1.25 if (int(now * 5) + q) % 3 == 0 else .8)
	for i in S.p:
		var a: Array = S.p[i]; var d: Dictionary = nd[i]; var st: int = a[1]; var u: float = a[2] / 100.0; var r := size_(a[0]); d.s = lerpf(d.s, r, k); d.sq = lerpf(d.sq, 0, 1 - exp(-9 * dt)); var bl: Node3D = d.a; var shake_ := maxf(0, u - .55) * .22 if st == PUMP else 0.0
		bl.visible = st != POP; bl.scale = Vector3(1 + d.sq * .18, 1 - d.sq * .12, 1 + d.sq * .18) * d.s; bl.rotation.z = sin(now * 1.7 + i) * .07 + sin(now * 47) * shake_ * .4; bl.position = Vector3(sin(now * 53 + i) * shake_, 2.75 + (.25 * sin(now * 2 + i) + .5 if st == SAFE_ else 0.0), 0); d.bow.visible = st == SAFE_
		var c := Game.me.color(i); d.m.albedo_color = Color(c.lerp(Color.WHITE, clampf(u * .42, 0, .42)), .95 - .2 * clampf(u, 0, 1)); for e in d.e: e.scale = Vector3(1, 1.1, .5) * (.8 + .75 * clampf(u, 0, 1)) if st == PUMP else Vector3(1.1, .35, .5)
		d.mo.scale = Vector3(1.2 + u * .5, .4 + 1.6 * maxf(0, u - .4), .4) if st == PUMP else Vector3(2.2, .35, .4)
		d.l.text = str(a[0]) if a[0] and st != POP else ("✕" if st == POP else ""); d.l.position = Vector3(0, 2.75 + d.s * 2.45 + .35 if st != POP else 3.6, .6); d.l.modulate = UI.GOLD if st == SAFE_ else Color("#ff7a5a") if st == POP else UI.CREAM; d.h.position.y = lerpf(d.h.position.y, 1.35, 1 - exp(-14 * dt)); d.nn.visible = a[3] > 0
		if Game.me.flow.phase == "play": figs[i].mood = "cheer" if st == SAFE_ else "sad" if st == POP else "scared" if u > .72 else ""
		var rg: Label3D = ring[i]; rg.visible = a[3] > 0 and K.ph == "go" and a[4] and not Game.me.is_bot(Game.me.seat(i)); if rg.visible: var kk: int = K.ids.find(i); rg.position = spot(a[4]) + Vector3((kk - 3.5) * .22, 2.6, 1.6)
	var on := {}
	for q: Array in S.n:
		on[q[0]] = 1; if not ndl.has(q[0]): var x := Node3D.new(); add_child(x); Make.add(x, Make.tube(.0, .09, 1.5, 8), Make.mat(Color("#eef3f6"), .1, 0, .5), Vector3.ZERO, Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(x, Make.ball(.2), Make.mat(Game.me.color(q[0])), Vector3(0, 0, -.8)); ndl[q[0]] = x
		var from := spot(q[0]) + Vector3(-.8, 1.6, .8); var to := spot(q[1]) + Vector3(0, 3.4, .9); var u: float = q[2]; var p := from.lerp(to, u) + Vector3(0, sin(u * PI) * 3.4, sin(u * PI) * 2.4); var x: Node3D = ndl[q[0]]; if p.distance_to(x.position) > .02: x.look_at_from_position(p, p - (p - x.position), Vector3.UP if absf((p - x.position).normalized().y) < .98 else Vector3.RIGHT)
	for i in ndl.keys(): if not on.has(i): ndl[i].queue_free(); ndl.erase(i)
func on_fx(e: String, a: Array) -> void:
	var p := spot(a[0]) if a and a[0] is int else Vector3.ZERO
	match e:
		"pump": nd[a[0]].h.position.y = .85; nd[a[0]].sq = 1.0; Sfx.play("squeak" if a[2] > 70 and randf() < .5 else "bubble", .8 + a[1] * .022, -4); figs[a[0]].act("land")
		"knot": FX.word(self, p + Vector3(0, 2, 1.5), ["Tied: %d" % a[1], "Knoten: %d" % a[1]], UI.GOLD); Sfx.play("ding"); figs[a[0]].act("jump")
		"throw": figs[a[0]].act("throw"); Sfx.play("throw", 1.3); FX.word(self, spot(a[1]) + Vector3(0, 2.2, 1.8), ["Needle!", "Nadel!"], Color("#ff8a6a"))
		"ting": FX.burst(self, p + Vector3(0, 3.4, 1), Color("#eef3f6"), 8); Sfx.play("clang", 1.6); FX.word(self, p + Vector3(0, 2.4, 1.6), ["Too late!", "Zu spät!"], UI.CREAM)
		"bang":
			var r := size_(a[2]); FX.burst(self, p + Vector3(0, 2.75 + r, .5), Game.me.color(a[0]), int(14 + a[2]), 6 + r * 4); FX.ring(self, p + Vector3(0, .4, 0), 2 + r, Color.WHITE); _shake = maxf(_shake, .25 + r * .22); Sfx.play("boom", 1.7 - r * .3); Sfx.play("pop", .6); figs[a[0]].act("break")
			if a[1]: FX.word(self, p + Vector3(0, 2.6, 1.5), "%s +3" % Game.me.nm(a[1]), Game.me.color(a[1]).lightened(.3))
		"best": Game.me.hud.pop(["%s: biggest balloon! +%d" % [Game.me.nm(a[0]), a[1]], "%s: größter Ballon! +%d" % [Game.me.nm(a[0]), a[1]]], Game.me.color(a[0]).lightened(.2)); Sfx.play("cheer"); FX.burst(self, p + Vector3(0, 4, 1), UI.GOLD, 26, 9)
