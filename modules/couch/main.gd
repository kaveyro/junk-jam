extends Slap
# Seen from above: x right, y away from the camera. Pairs carry furniture from the yard through the flat into the van, again and again.
# With an odd number one carrier works alone with a castor under the other end. With two players both share one piece and fight for coins.
const WALLS := [[-9.6, [-5.2, 4.6]], [-3.4, [0.0]], [2.8, [-5.0, 5.0]], [9.0, [0.2]]]        # x, doors
const DOOR := 1.75                             # half width
const H := 8.2
const GOAL := 11.8
const GOODS := {"sofa": [3.4, 1.35], "piano": [3.0, 1.3], "tub": [3.1, 1.4], "cow": [3.3, 1.2], "fridge": [3.0, 1.4]}
const LAMPY := ["crate", "tire", "duck", "gnome", "cactus", "toaster", "bowling", "suitcase"]
var pairs: Array = []                         # {m: [seats], b, n, trail, way, kind, ...}
var pl := {}
var pts := {}
var coins: Array = []
var coin_t := 1.0
var vac := 0
var vac_d := Vector2.RIGHT
var rush := false
# picture
var loads: Array = []
var marks: Array = []
var coin_n := {}
var vac_n: Node3D

static func up3(p: Vector2, h := 0.0) -> Vector3: return Vector3(p.x, h, -p.y)

func setup() -> void:
	start(0); ph.grav = Vector2.ZERO; ph.tall = false; ph.fric = .15
	for s: float in [-1.0, 1.0]: ph.body(Vector2(0, s * (H + .5)), [Phys.box(40, 1)], {"type": 0}); ph.body(Vector2(s * 15.9, 0), [Phys.box(1, 20)], {"type": 0})
	for w: Array in WALLS:
		var y := -H
		for d: float in w[1] + [99.0]: var e := minf(d - DOOR, H); ph.body(Vector2(w[0], (y + e) / 2), [Phys.box(.5, e - y)], {"type": 0}); y = d + DOOR
	var a := ids.duplicate()
	for k in range(a.size() - 1, 0, -1): var r := rng.randi() % (k + 1); var x: int = a[k]; a[k] = a[r]; a[r] = x
	while a:
		var m := [a.pop_back()]
		if a: m.append(a.pop_back())
		pairs.append({"m": m, "b": -1, "n": pairs.size(), "done": 0, "kind": "sofa", "trail": [], "way": [], "stuck": 0.0, "back": 0.0, "last": Vector2.ZERO, "pins": [], "cast": -1})
	for i in ids: pts[i] = 0; pl[i] = {"b": ph.body(Vector2.ZERO, [Phys.ball(.46)], {"dens": 2.2, "fix": true, "tag": i, "re": .1, "ld": 0.0}), "cd": 0.0, "heave": 0.0, "f": 0.0, "off": rng.randf() * 9, "end": 0}
	for q in pairs: fresh(q)
	for k in 7:
		var kind: String = LAMPY[k]; var p := Vector2(-6.5 + k % 3 * 6.2 + rng.randf_range(-1, 1), rng.randf_range(-6.5, 6.5)); clutter(kind, p)
	vac = ph.body(Vector2(6, 5), [Phys.ball(.85)], {"dens": 5.0, "re": .6, "ld": 0.0, "tag": "vac"}); vac_d = Vector2(-3, -2.4)
	K = {"pairs": pairs.map(func(q: Dictionary) -> Array: return q.m), "kind": pairs.map(func(q: Dictionary) -> String: return q.kind), "done": pairs.map(func(_q: Dictionary) -> int: return 0)}
	pack()
func clutter(kind: String, p: Vector2) -> void: put(ph.body(p, [Phys.ball(.55) if kind in ["tire", "duck", "bowling", "cactus", "gnome"] else Phys.box(1.1, .95)], {"dens": .45, "ld": 3.0, "ad": 3.0, "re": .4}), kind)

func fresh(q: Dictionary) -> void:            # new load at the start
	if q.b >= 0: ph.drop(q.b)
	if q.cast >= 0: ph.drop(q.cast); q.cast = -1
	var g: Array = GOODS[q.kind]; var n := pairs.size(); var y: float = (q.n - (n - 1) / 2.0) * 3.8; var x := -12.6
	for r in 6: if ph.find_at(Vector2(x, y), 1.0) and r < 5: y = rng.randf_range(-6, 6)
	q.b = ph.body(Vector2(x, y), [Phys.box(g[0], g[1], Vector2.ZERO, 0, .25)], {"dens": .55, "ld": 1.2, "ad": 1.6, "re": .1, "grp": 10 + q.n, "tag": "load"}); q.pins = []; q["far"] = -99.0; q["jam"] = 0; q.trail = []; q.back = 0.0; q.stuck = 0.0
	for k in 2:
		var s := 1.0 - 2 * k; var at := Vector2(x + s * (g[0] / 2 + .3), y)
		if k < q.m.size(): var o: Dictionary = pl[q.m[k]]; o.end = k; ph.pos[o.b] = at; ph.vel[o.b] = Vector2.ZERO; ph.wake(o.b); ph.grp[o.b] = 10 + q.n; ph.replace(o.b); ph.pin(q.b, o.b, at, 9.0)
		else: q.cast = ph.body(at, [Phys.ball(.4)], {"dens": .5, "ld": .8, "grp": 10 + q.n}); ph.pin(q.b, q.cast, at, 9.0)
	q.way = []
	for w: Array in WALLS: var d: float = w[1][rng.randi() % w[1].size()]; q.way.append(Vector2(w[0] - 2.2, d)); q.way.append(Vector2(w[0] + 2.0, d))
	q.way.append(Vector2(15, 0))

func tick(dt: float) -> void:
	if left() < 25 and not rush: rush = true; fx("say", [["Overtime! Deliveries count 8!", "Überstunden! Lieferungen zählen 8!"], UI.ORANGE]); snd("honk")
	for q in pairs:
		var alone: bool = q.m.size() == 1
		for i: int in q.m:
			var o: Dictionary = pl[i]; var p := pad(i); o.cd = maxf(0, o.cd - dt); o.heave = maxf(0, o.heave - dt); var b: int = o.b; ph.wake(b); ph.wake(q.b)
			if p.hit[0] and o.cd <= 0 and p.move.length() > .2: o.cd = 1.5; o.heave = .3; snd("squeak", .8); fx("act", [i, "throw"]); fx("burst", [up3(ph.pos[b], .2), Color("#e8d9bd"), 5])
			var want := Vector2(p.move.x, -p.move.y) * (5.8 if not alone else 3.1) * kn("speed") * (1.9 if o.heave > 0 else 1.0); var dv := want - ph.vel[b]; var f := (60.0 if o.heave > 0 else 34.0) * kn("speed") * (.3 if kn("fric") < 1 else 1.0)
			ph.vel[b] += dv.limit_length(f * dt * (1.0 if p.move.length() > .1 else .8))
			if p.move.length() > .2: o.f = rotate_toward(o.f, atan2(p.move.x, p.move.y), 12 * dt)
	ph.vel[vac] = ph.vel[vac].move_toward(ph.vel[vac].normalized() * 3.4 if ph.vel[vac].length() > .3 else vac_d, 9 * dt); ph.wake(vac)
	if rng.randf() < dt * .3: ph.vel[vac] = ph.vel[vac].rotated(rng.randf_range(-.9, .9))
	ph.step(dt); thuds(dt, 3.4)
	for q in pairs:
		var c := ph.pos[q.b]
		if c.x > GOAL:
			q.done += 1; var v := 8 if rush else 5
			for i: int in q.m: pts[i] += v; fx("at", [up3(ph.pos[pl[i].b], 1.5), "+%d" % v, Game.me.color(i)])
			fx("burst", [up3(c, 1), UI.GOLD, 24]); snd("right"); snd("coin"); q.kind = GOODS.keys()[(GOODS.keys().find(q.kind) + 1 + rng.randi() % 3) % 5]; fresh(q); K.kind[q.n] = q.kind; K.done[q.n] = q.done; touch()
	coin_t -= dt
	if coin_t <= 0 and coins.size() < 3 + ids.size():
		coin_t = 1.6; var p := Vector2(rng.randf_range(-9, 8.5), rng.randf_range(-7.4, 7.4))
		if not WALLS.any(func(w: Array) -> bool: return absf(w[0] - p.x) < 1): coins.append([int(time * 60), p])
	for c: Array in coins.duplicate():
		for i in ids: if ph.pos[pl[i].b].distance_to(c[1]) < .95: pts[i] += 1; coins.erase(c); snd("coin", 1.2); fx("at", [up3(c[1], .8), "+1", Game.me.color(i)]); break
	pack()

func pack() -> void:
	var l := pairs.map(func(q: Dictionary) -> int: return q.b); var v := {}
	for i in ids: l.append(pl[i].b); v[i] = [snappedf(pl[i].f, .01), ph.vel[pl[i].b].snapped(Vector2.ONE * .1), int(pl[i].heave > 0), pts[i]]
	l.append(vac); S = {"d": pack_b(l), "v": v, "c": coins.map(func(c: Array) -> Array: return [c[0], c[1]])}; send_slots()

func goal_x(i: int) -> float:
	for q in pairs: if i in q.m: return ph.pos[q.b].x + 15
	return 0.0
func rank() -> Array: return rank_by(func(i: int) -> float: return pts[i] * 1000 + (roundf(goal_x(i)) if ids.size() > 2 else 0.0))
func chip(id: int) -> String: return "%d" % S.v[id][3] if S.has("v") else ""

func bot(id: int, p: Pad, dt: float) -> void:
	var q: Dictionary = pairs[0]
	for x in pairs: if id in x.m: q = x
	var o: Dictionary = pl[id]; var me := ph.pos[o.b]; var front := ph.at(q.b, Vector2(GOODS[q.kind][0] / 2 + .3, 0)); var to := front
	if o.end == 0:                                            # leads: waypoints, looks after jams
		while q.way.size() > 1 and (me.distance_to(q.way[0]) < 1.1 or me.x > q.way[0].x + .6 and me.x > q.way[0].x + 1.7 - float(absf(me.y - q.way[0].y) < 1.6)): q.way.pop_front()
		if q.trail.is_empty() or q.trail[-1].distance_to(me) > .35: q.trail.append(me); if q.trail.size() > 60: q.trail.pop_front()
		q.stuck = q.stuck + dt if me.distance_to(q.last) < .5 else 0.0
		if q.stuck == 0.0: q.last = me
		if q.back <= 0 and me.x > q.get("far", -99.0) + 1.5: q["far"] = me.x; q["jam"] = 0
		q.back -= dt
		if q.stuck > 1.6: q.stuck = 0.0; q["jam"] = q.get("jam", 0) + 1; q.back = rng.randf_range(.4, .8) * mini(3, q.jam); q["dodge"] = Vector2(rng.randf_range(-1.2, -.5), rng.randf_range(-1, 1)); if q.jam > 1: retreat(q, me)
		to = q.way[0]
		if q.back > 0: p.move = Vector2(q.dodge.x, -q.dodge.y).limit_length(1); return
	else:                                                     # follows where the other end has been
		var len_: float = GOODS[q.kind][0] + .7; to = ph.pos[pl[q.m[0]].b]; var best := INF
		for t: Vector2 in q.trail: var d := absf(t.distance_to(ph.pos[pl[q.m[0]].b]) - len_); if d < best: best = d; to = t
		if best > 1.5: to = ph.pos[pl[q.m[0]].b]
		if q.back > 0: p.move = Vector2(q.dodge.x, q.dodge.y if q.jam < 2 else -q.dodge.y).limit_length(1); return
	for c: Array in coins: if c[1].distance_to(me) < (3.0 if o.end == 0 and ids.size() > 2 else 2.2) and c[1].x > me.x - (1.0 if o.end == 0 else 9.0) and wall_free(me, c[1]): to = c[1]
	var d := to - me; d = d.rotated(sin(time * 1.3 + o.off) * .16); var m := Vector2(d.x, -d.y)
	p.move = m.limit_length(1) if m.length() > .25 else Vector2.ZERO
	if q.stuck > .7 and rng.randf() < .05 or rng.randf() < .004: p.tap(0)
func retreat(q: Dictionary, me: Vector2) -> void:      # start this door again, perhaps through the other one
	for k in WALLS.size():
		if WALLS[k][0] < me.x + .3: continue
		var d: float = WALLS[k][1][rng.randi() % WALLS[k][1].size()]; q.way = [Vector2(WALLS[k][0] - 3.0, d), Vector2(WALLS[k][0] - 1.4, d), Vector2(WALLS[k][0] + 2.0, d)] + q.way.filter(func(w: Vector2) -> bool: return w.x > WALLS[k][0] + 2.2); break
	q.dodge = (Vector2(me.x - 3, q.way[0].y) - me).normalized(); q.trail = [ph.pos[pl[q.m[-1]].b], me]
func wall_free(a: Vector2, b: Vector2) -> bool: return not WALLS.any(func(w: Array) -> bool: return (a.x - w[0]) * (b.x - w[0]) < 0)

# ---------------------------------------------------------------- picture
func build() -> void:
	Make.world(self, Color("#4a8f8a"), Color("#ecd6a8"), dark(), Color("#fff1d6"), Vector3(-60, -30, 0), -8); camera(Vector3(.4, 25.5, 14.5), Vector3(.4, 0, .1), 36)
	var j := Junk.new(); var rooms := [Color("#8fb573"), Color("#e2b878"), Color("#d99a8a"), Color("#8fb9c9"), Color("#8d8a92")]; var x0 := -16.4
	for r in 5:
		var x1: float = WALLS[r][0] if r < 4 else 16.4; j.box(Vector3(x1 - x0, .6, H * 2 + 1), rooms[r], Vector3((x0 + x1) / 2, -.3, 0), Vector3.ZERO, .05)
		if r in [1, 3]:                                        # floorboards and tiles
			for k in 8: j.box(Vector3(x1 - x0 - .5, .04, .07), rooms[r].darkened(.14), Vector3((x0 + x1) / 2, .0, -H + 1 + k * 2.05), Vector3.ZERO, .01)
		if r == 3: for k in 2: j.box(Vector3(.07, .04, H * 2), rooms[r].darkened(.14), Vector3(x0 + 2.1 + k * 2.05, .0, 0), Vector3.ZERO, .01)
		x0 = x1
	j.box(Vector3(3.6, .06, 7), Color("#b8463c"), Vector3(-.3, 0, 0), Vector3.ZERO, .02); j.box(Vector3(3.0, .08, 6.4), Color("#e0a04a"), Vector3(-.3, 0, 0), Vector3.ZERO, .02); j.box(Vector3(2.4, .1, 5.8), Color("#b8463c"), Vector3(-.3, 0, 0), Vector3.ZERO, .02)
	var wall := Color("#f3e6c8"); var cap := Color("#8a4e35")
	for s: float in [-1.0, 1.0]: j.box(Vector3(33.4, 1.5 if s < 0 else .7, .7), wall, Vector3(0, .6 if s < 0 else .2, s * (H + .4)), Vector3.ZERO, .08); j.box(Vector3(33.6, .2, .9), cap, Vector3(0, 1.4 if s < 0 else .6, s * (H + .4)), Vector3.ZERO, .06)
	for w: Array in WALLS:
		var y := -H
		for d: float in w[1] + [99.0]:
			var e := minf(d - DOOR, H); j.box(Vector3(.5, 1.3, e - y), wall, Vector3(w[0], .6, -(y + e) / 2), Vector3.ZERO, .05); j.box(Vector3(.66, .2, e - y + .1), cap, Vector3(w[0], 1.28, -(y + e) / 2), Vector3.ZERO, .06)
			if d < 50: j.box(Vector3(.9, .05, DOOR * 2 - .3), Color("#c98d53"), Vector3(w[0], .02, -d), Vector3.ZERO, .02)
			y = d + DOOR
	for k in 9: j.box(Vector3(.8, .05, .9), Color("#f2b134") if k % 2 else UI.DARK, Vector3(GOAL, .02, -H + 1.05 + k * 1.8), Vector3.ZERO, .02)      # ramp of the van
	j.box(Vector3(2.4, 2.4, 2.4), Color("#d9502f"), Vector3(18.2, 1.0, -3.2), Vector3.ZERO, .3); j.box(Vector3(2.4, 2.4, 2.4), Color("#d9502f"), Vector3(18.2, 1.0, 3.2), Vector3.ZERO, .3); j.box(Vector3(3.4, 3.0, 13), Color("#f3e6c8"), Vector3(18.4, .9, 0), Vector3.ZERO, .25); j.box(Vector3(.3, 1.0, 13.2), Color("#ef6a2f"), Vector3(16.7, 1.0, 0), Vector3.ZERO, .08)
	for t: Array in [["pot", -8.6, 7.3], ["books", -4.6, -7.2], ["pot", 1.9, 7.3], ["mug", -2.5, -7.3], ["ball", 3.8, 0.5], ["jar", 8.1, 7.2], ["books", 8.0, -7.0], ["tree", -15.2, 7.0], ["tree", -15.3, -6.8], ["pot", -10.7, .0]]: j.thing(t[0], Vector3(t[1], 0, -t[2]), t[1], .42, int(t[2] * 3) + 9)
	j.bake(self, .7); Make.label(self, L.t("VAN", "LASTER"), Vector3(14.1, .1, 0), 170, Color("#f3e6c8"), false).rotation = Vector3(-PI / 2, PI / 2, 0)
	for n in K.pairs.size():
		var r := Node3D.new(); add_child(r); var m: Array = K.pairs[n]; for k in m.size(): Make.box(r, Vector3(1.9 if m.size() > 1 else 3.8, .05, 2.0), Game.me.color(m[k]), Vector3((.95 - k * 1.9) if m.size() > 1 else 0.0, .06, 0), .02)
		loads.append([r, null, ""]); marks.append(Make.label(r, "", Vector3(0, 2.6, 0), 90, Color.WHITE))
	for i in ids: var f := Fig.of(i); f.set_dark(dark()); add_child(f); figs[i] = f; f.position = up3(p_of(S.d, K.pairs.size() + ids.find(i)))
	var v := Junk.new(); v.tube(.85, .9, .4, Color("#3a3f4a"), Vector3(0, .25, 0), Vector3.ZERO, 26); v.tube(.6, .62, .1, Color("#5a6272"), Vector3(0, .47, 0), Vector3.ZERO, 24); v.ball(.13, Color("#ff5a3a"), Vector3(.45, .55, 0)); v.box(Vector3(.25, .3, 1.2), Color("#5a6272"), Vector3(.78, .25, 0), Vector3.ZERO, .1); Prop.eyes(v, Vector3(0, .62, .1), .2, .16); vac_n = v.bake(self)
func slot_z(_i: int) -> float: return 0.0
func show_slots(dt: float) -> void:
	super(dt)
	for i in slot_n.size(): if slot_n[i]: var p := p_of(S.b, i); var a := a_of(S.b, i); slot_n[i].position = up3(p, .62); slot_n[i].rotation = Vector3(0, a, 0)

func flat(n: Node3D, p: Vector2, a: float, dt: float, h := 0.0) -> void:
	var q := up3(p, h); var k := 1 - exp(-28 * dt)
	if n.position.distance_to(q) > 4: n.position = q; n.rotation.y = a
	n.position = n.position.lerp(q, k); n.rotation.y = lerp_angle(n.rotation.y, a, k)
func view(dt: float) -> void:
	show_slots(dt); var np: int = K.pairs.size()
	for n in np:
		var l: Array = loads[n]; flat(l[0], p_of(S.d, n), a_of(S.d, n), dt); var kind: String = K.kind[n]
		if l[2] != kind:
			if l[1]: l[1].queue_free()
			l[2] = kind; var m := Prop.node(kind); l[1] = m; l[0].add_child(m); m.scale = Vector3.ONE * {"sofa": 1.3, "piano": 1.36, "tub": 1.3, "cow": 1.25, "fridge": 1.36}[kind]
			if kind == "fridge": m.rotation = Vector3(-PI / 2, 0, PI / 2)
		l[1].position.y = 1.5 + sin(time * 9 + n) * .05; l[1].rotation.x = sin(time * 7 + n) * .05 - (PI / 2 if kind == "fridge" else 0.0); marks[n].text = "✔%d" % K.done[n] if K.done[n] else ""
	for k in ids.size():
		var i: int = ids[k]; var f: Fig = figs[i]; var v: Array = S.v[i]; var q := up3(p_of(S.d, np + k)); f.position = q if f.position.distance_to(q) > 4 else f.position.lerp(q, 1 - exp(-28 * dt)); f.rotation.y = lerp_angle(f.rotation.y, v[0], 1 - exp(-16 * dt)); f.vel = up3(v[1])
		if Game.me.flow.phase == "play": f.mood = "carry"
	flat(vac_n, p_of(S.d, np + ids.size()), time * 1.5, dt)
	sync(coin_n, S.c, func(c: Array) -> Node3D: var m := Make.add(self, Make.tube(.42, .42, .12), Make.mat(UI.GOLD, .3), up3(c[1], .6)); m.rotation.x = PI / 2; return m)
	for c: Node3D in coin_n.values(): c.rotation = Vector3(PI / 2, 0, 0); c.rotate_y(time * 3)
