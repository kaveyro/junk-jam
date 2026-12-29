extends Slap
# Five bodies per wrestler: trunk, two arms, two legs. Springs try to stand and walk, everything else is physics.
# The shelf consists of planks that hang together, sway, and break off from the outside.
const HEIGHT := 1.45
var pl := {}                                  # seat -> {b: [trunk, arm, arm, leg, leg], tw: [4 springs], ...}
var pts := {}
var wins := {}
var planks: Array = []
var gone := []
var junk: Array = []
var rt := 0.0                                 # time in this round, negative = countdown
var rnd := 0
var done := 0.0
var order: Array = []
var sway := 0.0
# picture
var limbs := {}
var boards: Array = []
var dolls := {}

class After extends Node:                     # runs behind the figures and puts hands and feet where the physics has them
	var f: Callable
	func _process(_dt: float) -> void: f.call()

func plank_n() -> int: return 5
func plank_w() -> float: return (8.6 + ids.size() * 1.35) / plank_n()

func setup() -> void:
	limit = 115; phased = true
	for i in ids: pts[i] = 0; wins[i] = 0
	new_round()

func new_round() -> void:
	rnd += 1; rt = -.9; done = 0.0; gone = []; order = []; sway = rng.randf() * TAU; start(); slots.clear(); slot_k = PackedByteArray(); planks.clear(); junk.clear()
	for k in plank_n(): planks.append(ph.body(Vector2((k - 2) * plank_w(), -.3), [Phys.box(plank_w(), .6)], {"type": 1, "fr": .9}))
	var a := ids.duplicate()
	for k in range(a.size() - 1, 0, -1): var r := rng.randi() % (k + 1); var x: int = a[k]; a[k] = a[r]; a[r] = x
	for k in a.size(): born(a[k], (k - (a.size() - 1) / 2.0) * (plank_w() * 5 - 2.4) / maxf(1, a.size() - 1), k + 1)
	K = {"round": rnd, "wins": wins.duplicate()}; pack()
	if ph.ticks == 0 and rnd > 1: touch()

func born(i: int, x: float, g: int) -> void:
	var o := {"on": true, "f": -signf(x) if x else 1.0, "stun": 0.0, "cd": 0.0, "ph": rng.randf() * TAU, "arm": 0.0, "pin": [-1, -1], "who": 0, "gt": 0.0, "gcd": 0.0, "by": 0, "byt": 0.0, "hold": 0.0, "mind": 0.0, "jt": 0.0, "bc": 0.0, "tw": []}
	var q := Vector2(x, .25); var opt := {"grp": g, "fr": .75, "re": .25, "tag": i, "ad": .8}
	var t := ph.body(q, [Phys.pill(Vector2(0, .62), Vector2(0, HEIGHT), .4)], opt); o["b"] = [t]
	for s: float in [-1.0, 1.0]:
		var m := ph.body(q, [Phys.pill(Vector2(s * .38, 1.05), Vector2(s * 1.0, .75), .1), Phys.ball(.2, Vector2(s * 1.05, .72))], opt.merged({"dens": .7}, true)); o.b.append(m)
		ph.pin(t, m, q + Vector2(s * .34, 1.08)); o.tw.append(ph.twist(t, m, Phys.SPRING, 0, 9.0, 4.0, .5))
	for s: float in [-1.0, 1.0]:
		var m := ph.body(q, [Phys.pill(Vector2(s * .17, .52), Vector2(s * .19, .2), .12), Phys.ball(.2, Vector2(s * .2, .12))], opt.merged({"dens": 1.6, "fr": 1.0, "re": .05}, true)); o.b.append(m)
		ph.hinge(t, m, q + Vector2(s * .17, .56), -1.3, 1.3); o.tw.append(ph.twist(t, m, Phys.SPRING, 0, 40.0, 9.0, .8))
	pl[i] = o

func shove(i: int, v: Vector2) -> void: for b: int in pl[i].b: ph.wake(b); ph.vel[b] += v
func let_go(i: int, throw := false) -> void:
	var o: Dictionary = pl[i]
	for k in 2: if o.pin[k] >= 0: ph.unpin(o.pin[k]); o.pin[k] = -1
	if throw and o.who and pl[o.who].on: shove(o.who, Vector2(o.f * 8.5, 7.0)); ph.om[pl[o.who].b[0]] -= o.f * 9; pl[o.who].stun = .7; pl[o.who].by = i; pl[o.who].byt = 4.0; snd("whoosh", .8); fx("act", [i, "throw"])
	o.who = 0; o.gcd = .55

func tick(dt: float) -> void:
	dt *= sqrt(kn("speed")); rt += dt; shelf(dt)
	for i in ids:
		var o: Dictionary = pl[i]; if o.on: drive(i, o, pad(i), dt)
	ph.step(dt)
	for h: Array in ph.hits: bump(h)
	for s in slots.size(): if slots[s] >= 0 and ph.pos[slots[s]].y < -9: toss(s)
	for i in ids:
		var o: Dictionary = pl[i]
		if o.on and (ph.pos[o.b[0]].y < -5.5 or absf(ph.pos[o.b[0]].x) > 24): out(i)
	var a := ids.filter(func(i: int) -> bool: return pl[i].on)
	if a.size() <= 1 and done <= 0:
		done = 1.9
		if a: pts[a[0]] += ids.size(); wins[a[0]] += 1; order.append(a[0]); fx("say", [["%s stays up!" % Game.me.nm(a[0]), "%s bleibt oben!" % Game.me.nm(a[0])], Game.me.color(a[0])]); snd("right"); K["wins"] = wins.duplicate(); touch()
	if done > 0:
		done -= dt
		if done <= 0:
			if rnd >= (7 if ids.size() < 4 else 5) or left() < 6: over = true
			else: new_round(); snd("gong")
	pack()

func out(i: int) -> void:
	var o: Dictionary = pl[i]; o.on = false; let_go(i); pts[i] += order.size(); order.append(i)
	for k in ids: if pl[k].who == i: let_go(k)
	var q := ph.pos[o.b[0]]; fx("boom", [v3(Vector2(clampf(q.x, -17, 17), -5)), 2.4]); snd("splat")
	if o.byt > 0 and o.by != i and pl[o.by].on: pts[o.by] += 1; fx("at", [v3(ph.pos[pl[o.by].b[0]] + Vector2.UP), "+1", Game.me.color(o.by)])
	for b: int in o.b: ph.drop(b)

func shelf(dt: float) -> void:                # sways, sheds its ends, gets visitors from above
	var amp := clampf((rt - 5) * .014, 0, .2) + .02 * float(rnd > 2); var a := sin(rt * .9 + sway) * amp if rt > 0 else 0.0
	for k in 5:
		if k in gone: continue
		var b: int = planks[k]; var q := Vector2((k - 2) * plank_w(), -.3).rotated(a); ph.vel[b] = (q - ph.pos[b]) / dt; ph.om[b] = (a - ph.ang[b]) / dt
	var fall := 10.0
	for k: int in [0, 4, 1, 3] if rnd % 2 else [4, 0, 3, 1]:
		if not k in gone and rt > fall:
			gone.append(k); var b: int = planks[k]; fx("burst", [v3(ph.pos[b], 1), Color("#b87a48"), 16]); snd("crack"); fx("shake", [.4]); ph.vel[b] = Vector2(0, -3); ph.om[b] = -1.2 if k < 2 else 1.2; ph.type[b] = 1
		fall += 4.5
	for k: int in gone: ph.vel[planks[k]].y -= 26 * dt * kn("grav")
	if rt > 6.5 + junk.size() * 5.0 and done <= 0 and junk.size() < 4:
		var kind: String = ["cow", "duck", "tire", "melon", "fish", "cake", "tv", "toilet", "sofa"][rng.randi() % 9]; var x := rng.randf_range(-1, 1) * plank_w() * 1.8; junk.append(put(ph.body(Vector2(x, 13), Prop.shapes(kind), Prop.opt(kind, {"dens": .5, "om": rng.randf_range(-3, 3)})), kind)); snd("slide_down", 1.2)

func drive(i: int, o: Dictionary, p: Pad, dt: float) -> void:
	for k: String in ["stun", "cd", "gcd", "byt", "jt", "bc"]: o[k] = maxf(0, o[k] - dt)
	var t: int = o.b[0]; var stand := false; var able: bool = o.stun <= 0 and rt > 0; var mx := p.move.x if able else 0.0
	for k: int in o.b: ph.wake(k)
	for k: int in [3, 4]: if ph.gnd[o.b[k]] >= 0: stand = true
	var lie := ph.gnd[t] >= 0 or ph.gnd[o.b[1]] >= 0 or ph.gnd[o.b[2]] >= 0; var a := wrapf(ph.ang[t], -PI, PI); ph.ang[t] = ph.ang[t]
	if absf(mx) > .25: o.f = signf(mx)
	if o.stun <= 0:
		var k := 190.0 if stand else 120.0 if lie else 30.0; ph.om[t] += ((-mx * .22 - a) * k - ph.om[t] * (15.0 if stand or lie else 4.0)) * dt
	if stand or lie:
		var w := mx * 5.4 * (1.0 if stand else .5); var v := ph.vel[t].x; ph.vel[t].x = move_toward(v, w, (34.0 if mx else 12.0) * (.25 if kn("fric") < 1 else 1.0) * dt) if able else v
	elif mx: ph.vel[t].x = move_toward(ph.vel[t].x, mx * 5, 9 * dt)
	o.ph += dt * (3.0 + absf(ph.vel[t].x) * 2.6); o.mind -= dt                       # legs: a walk, and sometimes an idea of their own
	if o.mind < 0: o.mind = rng.randf_range(.6, 2.4); o["kink"] = [rng.randf_range(-.7, .7), rng.randf_range(-.7, .7)]
	for k in 2:
		var s := sin(o.ph + k * PI) * (.75 if absf(mx) > .2 else .12) - a * .5 + (o.kink[k] as float) * (.55 if o.mind < .35 else 0.0)
		if o.jt > .25: s = (o.f as float) * (.9 if k else .5)                             # kick while jumping
		elif not stand and not lie: s = (k * 2 - 1) * .5
		ph.tw_x[o.tw[2 + k]] = s if o.stun <= 0 else 0.0; ph.tw_max[o.tw[2 + k]] = 40.0 if o.stun <= 0 else 2.0
	var hold: bool = able and p.down(1) and o.gcd <= 0
	for k in 2:                                                                          # arms: reach forward or wave about
		var side := k * 2 - 1.0; var rest := -.45 * side; var goal := rest + sin(o.ph * .7 + k * 2) * .35
		if hold: goal = (.55 if side == o.f else PI - .55) * o.f if o.who == 0 else (1.0 if side == o.f else PI - 1.0) * o.f
		elif not stand: goal = side * 1.1 + sin(o.ph * 3 + k) * .5
		ph.tw_x[o.tw[k]] = goal; ph.tw_max[o.tw[k]] = 26.0 if hold else 7.0 if o.stun <= 0 else .5
		if hold and o.pin[k] < 0:
			for b: int in ph.touching(o.b[1 + k]):
				var e: Variant = ph.tag[b]; var pt := ph.at(o.b[1 + k], Vector2(side * 1.05, .72))
				if e is int and e != i and pl[e].on and (o.who == 0 or o.who == e):
					o.pin[k] = ph.pin(o.b[1 + k], b, pt, 14.0, 130.0); if o.who == 0: o.gt = 0.0; snd("pop", .7); fx("burst", [v3(pt, .6), Color.WHITE, 5])
				elif b in planks and pt.y < .3 and absf(pt.x) > absf(ph.pos[b].x): o.pin[k] = ph.pin(o.b[1 + k], b, pt, 14.0, 160.0)      # hang on to the edge
				if o.pin[k] >= 0:
					if e is int: o.who = e
					break
	var holding: bool = o.pin[0] >= 0 or o.pin[1] >= 0
	if holding:
		o.gt += dt
		if not hold or o.gt > 2.6 or o.who and not pl[o.who].on: let_go(i, o.gt > .15 and o.who != 0)
	if able and p.hit[0] and o.cd <= 0 and (stand or lie or holding):
		o.cd = .55; o.jt = .5; var up := Vector2(-sin(clampf(a, -.8, .8)) * .8 + mx * .35, 1); shove(i, up * (9.6 if o.who == 0 else 6.5)); snd("jump", rng.randf_range(.85, 1.15)); fx("act", [i, "jump"])
		if holding and o.who == 0: let_go(i)
		for k in ids: if pl[k].who == i: pl[k].gt += .8                                   # wriggle out

func bump(h: Array) -> void:                  # kicks and head-butts throw people over
	var a: Variant = ph.tag[h[0]]; var b: Variant = ph.tag[h[1]]; var v: float = h[3]
	if v > 6 and (a is int) != (b is int) and not (h[0] in planks or h[1] in planks): var i: int = a if a is int else b; if pl[i].on: pl[i].stun = maxf(pl[i].stun, .8); snd("boing", .9); fx("burst", [v3(h[2], .7), UI.GOLD, 10]); return
	if not (a is int and b is int) or a == b or v < 4.2 or not pl[a].on or not pl[b].on or pl[a].bc > 0 or pl[b].bc > 0: return
	var va := ph.vel[pl[a].b[0]].length() + (4.0 if pl[a].jt > 0 else 0.0); var vb := ph.vel[pl[b].b[0]].length() + (4.0 if pl[b].jt > 0 else 0.0); var w: int = b if va >= vb else a; var o: int = a if w == b else b
	var d := (ph.pos[pl[w].b[0]] - ph.pos[pl[o].b[0]]).normalized(); shove(w, (d * Vector2(1, .4) + Vector2(0, .5)) * clampf(v * .6, 2.5, 7)); ph.om[pl[w].b[0]] -= signf(d.x) * v * .7; pl[w].stun = maxf(pl[w].stun, clampf(v * .055, .2, .7)); pl[w].bc = .35; pl[w].by = o; pl[w].byt = 3.0
	for k in ids: if pl[k].who == w and v > 7 or k == w: let_go(k)
	snd("hit", clampf(1.3 - v * .04, .6, 1.2)); fx("burst", [v3(h[2], .7), UI.GOLD, clampi(int(v), 4, 12)]); fx("shake", [clampf(v * .03, 0, .4)]); fx("act", [w, "hurt"])

func pack() -> void:
	var l := []; var f := []
	for i in ids: l.append_array(pl[i].b if pl[i].on else [-1, -1, -1, -1, -1]); f.append(int(pl[i].on) | int(pl[i].f > 0) << 1 | int(pl[i].stun > 0) << 2 | int(pl[i].who != 0) << 3)
	S = {"d": pack_b(l), "f": PackedByteArray(f), "pl": pack_b(planks), "pt": ids.map(func(i: int) -> int: return pts[i]), "rt": snappedf(rt, .1)}; send_slots()

func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i] * 100 + wins[i])
func chip(id: int) -> String: return "%d" % S.pt[ids.find(id)] if S.has("pt") else ""

func bot(id: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[id]; p.move = Vector2.ZERO
	if not o.on or rt < 0: p.press(1, false); return
	var q := ph.pos[o.b[0]]; var half := plank_w() * 2.5; var lo := -half; var hi := half
	for k: int in gone:
		if k < 2: lo = maxf(lo, (k - 1.5) * plank_w())
		else: hi = minf(hi, (k - 2.5) * plank_w())
	var e := 0; var ed := INF
	for i in ids: if i != id and pl[i].on: var d := ph.pos[pl[i].b[0]].distance_to(q); if d < ed: ed = d; e = i
	var edge := minf(q.x - lo, hi - q.x)
	if e == 0: p.move.x = signf((lo + hi) / 2 - q.x) * .6; p.press(1, false); return
	var x := ph.pos[pl[e].b[0]].x - q.x; o.hold -= dt
	if o.who:                                                # carry to the nearer edge and throw
		var s := 1.0 if hi - q.x < q.x - lo else -1.0; p.move.x = s
		if edge < 1.6 and o.f == s or o.gt > 2.2: p.press(1, false)
		return
	if edge < 1.3 or q.y < .3:
		p.move.x = signf((lo + hi) / 2 - q.x)
		if (q.y < .6 or edge < .5) and rng.randf() < .12: p.tap(0)
		p.press(1, q.y < .2); return
	p.move.x = signf(x) if ed > 1.1 else signf(x) * .5
	if o.get("lazy", 0.0) > 0: o.lazy -= dt; p.move.x *= -.6
	elif rng.randf() < .006: o["lazy"] = rng.randf_range(.3, .9)
	if ed < 3.2 and ed > 1.4 and rng.randf() < .035: p.tap(0)
	if ed < 1.9 and o.hold < 0 and rng.randf() < .06: p.press(1); o.hold = rng.randf_range(.8, 2.0)
	elif o.hold < 0: p.press(1, false)

# ---------------------------------------------------------------- picture
func build() -> void:
	Make.world(self, Color("#2f8f86"), Color("#e6d3a0"), dark(), Color("#fff1d6"), Vector3(-44, -26, 0), -16); room(Color("#4aa39a"), Color("#3a8c84"), -7.5, -6.5, 8, ["books", "pencil", "cassette", "tape", "mug", "bulb"], 36.0)
	var w := plank_w() * 5; camera(Vector3(0, 3.6, maxf(16.0, w * 1.2)), Vector3(0, 1.7, 0), 38)
	for k in 5:
		var j := Junk.new(); j.box(Vector3(plank_w() - .06, .6, 3.0), Color("#b06a3c") if k % 2 else Color("#c07a48"), Vector3.ZERO, Vector3.ZERO, .1); j.box(Vector3(plank_w() - .04, .16, 3.12), Color("#f2b134"), Vector3(0, .24, 0), Vector3.ZERO, .05)
		for q: float in [-.38, .38]: j.ball(.1, Color("#d8dde0"), Vector3(plank_w() * q, -.05, 1.52), Vector3(1, 1, .5))
		boards.append(j.bake(self))
	var u := Junk.new()                       # the pile of laundry they fall into, two big shelf brackets
	for i in 46: var c: Color = Junk.COL[i % 7]; u.ball(1.9, c.lerp(Color.WHITE, .12), Vector3(-26 + i * 1.18, -7.3 + sin(i * 2.3) * .5, -1.5 + (i * 7 % 5) * 1.1), Vector3(1.25, .7, 1))
	for i in 14: u.thing("sock", Vector3(-19 + i * 3.0, -5.9 + sin(i * 1.7) * .4, 1.2 + i % 3), i * 1.3, .55, i)
	u.box(Vector3(w * .22, .7, .6), Color("#6a3f28"), Vector3(0, -1.1, 0), Vector3.ZERO, .1); u.box(Vector3(.8, 7, .6), Color("#6a3f28"), Vector3(0, -4.2, -.6), Vector3.ZERO, .1); u.ball(.55, Color("#d8dde0"), Vector3(0, -.95, .5), Vector3(1, 1, .5)); u.bake(self, .8)
	for i in ids:
		var f := Fig.of(i); f.set_dark(dark()); add_child(f); figs[i] = f; var c := Game.me.color(i); var a := []
		for k in 4: a.append(Make.add(self, Make.pill(.5, 2.0), Make.mat(c.darkened(.12 if k > 1 else 0.0)), Vector3(0, -50, 0)))
		limbs[i] = a; dolls[i] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	var n := After.new(); n.f = place_hands; n.process_priority = 50; add_child(n)

func view(dt: float) -> void:
	show_slots(dt)
	for k in 5: glide(boards[k], p_of(S.pl, k), a_of(S.pl, k), dt)
	for n in ids.size():
		var i: int = ids[n]; var f: Fig = figs[i]; var fl: int = S.f[n]; var p := p_of(S.d, n * 5); var a := a_of(S.d, n * 5); var on := fl & 1 == 1
		if on and not f.visible or f.position.distance_to(v3(p)) > 4: f.position = v3(p); f.set_meta("a", a); f.set_meta("y", .5 if fl & 2 else -.5)
		f.visible = on
		for m: Node3D in limbs[i]: m.visible = on
		if not on: continue
		var k := 1 - exp(-32 * dt); f.position = f.position.lerp(v3(p), k); f.set_meta("a", lerp_angle(f.get_meta("a", a), a, k)); f.set_meta("y", lerpf(f.get_meta("y", .5), .75 if fl & 2 else -.75, 1 - exp(-10 * dt)))
		f.basis = Basis(Vector3.BACK, f.get_meta("a")) * Basis(Vector3.UP, f.get_meta("y")); f.mood = "stun" if fl & 4 else "cheer" if done_() and Game.me.flow.phase == "play" else ""
		for q in 4:
			var b := n * 5 + 1 + q; var side := q % 2 * 2 - 1.0; var tip := p_of(S.d, b) + (Vector2(side * 1.05, .72) if q < 2 else Vector2(side * .2, .1)).rotated(a_of(S.d, b))
			dolls[i][q] = dolls[i][q].lerp(tip, k) if dolls[i][q].distance_to(tip) < 4 else tip
func done_() -> bool: return Array(S.f).filter(func(x: int) -> bool: return x & 1 == 1).size() <= 1
func place_hands() -> void:
	for i in ids:
		var f: Fig = figs[i]; if not f.visible or Game.me.flow.phase == "result": continue
		var a: float = f.get_meta("a", 0.0)
		for q in 4:
			var side := q % 2 * 2 - 1.0; var root := v3(Vector2(f.position.x, f.position.y) + (Vector2(side * .34, 1.08) if q < 2 else Vector2(side * .17, .56)).rotated(a), (side * .32 if q < 2 else side * .16)); var tip := v3(dolls[i][q], side * (.5 if q < 2 else .2)); var d := tip - root; var l := maxf(.05, d.length())
			(f.hands[q] if q < 2 else f.feet[q - 2]).global_position = tip
			var m: Node3D = limbs[i][q]; var y := d / l; var x := y.cross(Vector3.BACK).normalized(); m.transform = Transform3D(Basis(x * .2, y * (l + .1) / 2, x.cross(y) * .2), (root + tip) / 2)
