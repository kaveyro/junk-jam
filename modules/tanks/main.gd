extends Arena
const MAPS := [["....................", "....##........##....", "....................", "..#......##......#..", "..#..............#..", "..#..............#..", "..#......##......#..", "....................", "....##........##....", "...................."],
	["....................", ".###............###.", ".........##.........", ".........##.........", "....#..........#....", "....#..........#....", ".........##.........", ".........##.........", ".###............###.", "...................."],
	["....................", "...#....#..#....#...", "...#....#..#....#...", "...#............#...", ".........##.........", ".........##.........", "...#............#...", "...#....#..#....#...", "...#....#..#....#...", "...................."]]
var sh: Array = []                 # shells [pos, vel, bounces, owner, id]
var mines: Array = []              # [pos, owner, age]
var pts := {}
var n := 0
var tn := {}
var sn := {}
var mn := {}
var anchor := {}
var up: Array = []                 # presents [n, pos, kind]  0 triple shot, 1 shield
var next := 6.0
var hotb := false
var un := {}
func setup() -> void: area = Rect2(-20, -10, 40, 20); K = {"m": rng.randi() % MAPS.size()}; make_walls(); start()
func start() -> void:
	for i in ids.size(): add_pl(ids[i], spawn_at(i)); pl[ids[i]].merge({"tri": 0, "sh": false}); pts[ids[i]] = 0
	S = {"s": sh, "m": mines, "t": pts, "u": up, "x": {}}; pack()
func spawn_at(i: int) -> Vector3: return [Vector3(-18, 0, -8), Vector3(18, 0, 8), Vector3(18, 0, -8), Vector3(-18, 0, 8), Vector3(0, 0, -8.6), Vector3(0, 0, 8.6), Vector3(-18, 0, 0), Vector3(18, 0, 0)][i % 8]
func make_walls() -> void: walls = []; for y in 10: for x in 20: if MAPS[K.m][y][x] == "#": walls.append(Rect2(-20 + x * 2, -10 + y * 2, 2, 2))
func hits(p: Vector3) -> bool: return not area.has_point(Vector2(p.x, p.z)) or walls.any(func(w: Rect2) -> bool: return w.has_point(Vector2(p.x, p.z)))
func rad() -> float: return .85 * kn("size")
func tick(dt: float) -> void:
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i)
		if not o.on:
			o.cd -= dt
			if o.cd <= 0:
				var best := 0; var bd := -1.0
				for k in 8:
					var d := 99.0
					for e in alive(): d = minf(d, spawn_at(k).distance_to(pl[e].p))
					if d + rng.randf() > bd: bd = d; best = k
				o.on = true; o.p = spawn_at(best); o.safe = 2; o.v = Vector3.ZERO
			continue
		walk(i, p, dt, 6.2, 40)
		if p.hit[0] and sh.filter(func(s: Array) -> bool: return s[3] == i).size() < (6 if hotb else 3) + (3 if o.tri else 0) and o.cd <= .0:
			var d := Vector3(sin(o.f), 0, cos(o.f)); var q: Vector3 = o.p + d * 1.45 * kn("size")
			if not hits(q):
				for a: float in ([-.2, 0.0, .2] if o.tri else [0.0]): n += 1; sh.append([q, d.rotated(Vector3.UP, a) * (18 if hotb else 15) * kn("speed"), 3 if hotb else 2, i, n])
				o.tri = maxi(0, o.tri - 1); o.cd = .3; o.v -= d * 4; snd("kick", 1.4); fx("burst", [q + Vector3.UP * .9, Color("#ffe2a0"), 5])
		if p.hit[1] and mines.filter(func(m: Array) -> bool: return m[1] == i).size() < 2: mines.append([o.p, i, 0.0]); snd("tick")
		for u in up.duplicate():
			if u[1].distance_to(o.p) > 1.5: continue
			up.erase(u); snd("coin"); fx("at", [o.p, [["Triple shot!", "Dreifachschuss!"], ["Shield!", "Schild!"]][u[2]], UI.GOLD])
			if u[2] == 0: o.tri = 4
			else: o.sh = true
	next -= dt
	if next <= 0 and up.size() < 3:
		next = 7.0
		for t in 20: var q := Vector3(rng.randi_range(-8, 8) * 2 + 1, 0, rng.randi_range(-4, 3) * 2 + 1); if not hits(q) and up.all(func(u: Array) -> bool: return u[1].distance_to(q) > 5): n += 1; up.append([n, q, rng.randi() % 2]); fx("wave", [q, 2.0, UI.GOLD]); break
	if not hotb and time > limit - 25: hotb = true; fx("say", [["Hot barrels!", "Heiße Rohre!"], UI.ORANGE]); snd("gong")

	bump()
	for s in sh.duplicate():
		for k in 2:
			var q: Vector3 = s[0] + s[1] * dt / 2; var fx_ := hits(Vector3(q.x, 0, s[0].z)); var fz := hits(Vector3(s[0].x, 0, q.z))
			if fx_ or fz:
				if fx_: s[1].x *= -1
				if fz: s[1].z *= -1
				s[2] -= 1; snd("tick", 1.6)
			else: s[0] = q
		if s[2] < 0: sh.erase(s); fx("burst", [s[0] + Vector3.UP * .8, Color("#ffcf3f"), 6]); continue
		for i in alive(): if pl[i].safe <= 0 and pl[i].p.distance_to(s[0]) < rad() + .15: sh.erase(s); die(i, s[3]); break
	for i in sh.size(): for j in range(i + 1, sh.size()): if i < sh.size() and j < sh.size() and sh[i][0].distance_to(sh[j][0]) < .5: fx("burst", [sh[i][0], UI.GOLD, 10]); sh.remove_at(j); sh.remove_at(i); break
	for m in mines.duplicate():
		m[2] += dt
		if m[2] > 1 and (m[2] > 12 or alive().any(func(i: int) -> bool: return pl[i].p.distance_to(m[0]) < 1.7) or sh.any(func(s: Array) -> bool: return s[0].distance_to(m[0]) < .8)):
			mines.erase(m); fx("boom", [m[0] + Vector3.UP * .5, 3.0]); fx("shake", [.4]); for i in alive(): if pl[i].safe <= 0 and pl[i].p.distance_to(m[0]) < 3.2: die(i, m[1])
	S.s = sh.map(func(s: Array) -> Array: return [s[4], s[0], s[1], s[3]]); S.m = mines; S.t = pts; S.u = up; S.x = {}; for i in ids: if pl[i].tri or pl[i].sh: S.x[i] = int(pl[i].tri > 0) + 2 * int(pl[i].sh)
	pack()
func top() -> int:                 # whoever leads alone is worth two
	var a := ids.duplicate(); a.sort_custom(func(x: int, y: int) -> bool: return pts[x] > pts[y]); return a[0] if a.size() > 2 and pts[a[0]] > pts[a[1]] and pts[a[0]] > 2 else 0
func die(i: int, by: int) -> void:
	if pl[i].sh: pl[i].sh = false; pl[i].safe = .8; fx("wave", [pl[i].p, 2.2, Color("#8fe0ff")]); snd("ding"); return
	var v := (2 if top() == i else 1) if by != i else -1; pl[i].on = false; pl[i].cd = 1.8; pl[i].tri = 0; pts[by] += v; fx("boom", [pl[i].p + Vector3.UP * .6, 2.0]); fx("shake", [.3]); fx("at", [pl[i].p, "%+d" % v, Game.me.color(by).lightened(.3)]); if v > 0: snd("coin")
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.get("t", {}).get(id, 0))
func clear_line(a: Vector3, b: Vector3) -> bool: 
	var d := b - a; var k := int(d.length() / .6)
	for i in range(1, k): if hits(a + d * i / k): return false
	return true
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; var e := near(id)
	if not o.on or e == 0: return
	if int(time * 60 + id * 7) % 9 == 0:
		var see := clear_line(o.p, pl[e].p); var d: Vector3 = pl[e].p + pl[e].v * .5 - o.p; var a := atan2(d.x, d.z) + rng.randf_range(-.16, .16)
		p.aim = Vector2(sin(a), cos(a)) if see else p.move
		if see and rng.randf() < .3: p.tap(0)
		elif rng.randf() < .02: p.tap(1)
		if time > mem(id, "t", 0.0): remember(id, "to", pl[e].p if rng.randf() < .5 else Vector3(rng.randf_range(-18, 18), 0, rng.randf_range(-9, 9))); remember(id, "t", time + rng.randf_range(.8, 2))
	go(id, p, mem(id, "to", o.p), 2)
	for w: Rect2 in walls: if w.grow(1.3).has_point(Vector2(o.p.x + p.move.x, o.p.z + p.move.y)): p.move = p.move.rotated(1.1 if id % 2 else -1.1); break
	for s in sh: if s[0].distance_to(o.p) < 4 and (o.p - s[0]).normalized().dot(s[1].normalized()) > .85: p.move = Vector2(-s[1].z, s[1].x).normalized() * (1 if id % 2 else -1); break
func build() -> void:
	make_walls(); Make.world(self, Color("#c9b56a"), Color("#f7e7bb"), knob.has("dark")); camera(Vector3(0, 29.5, 17), Vector3(0, 0, .1), 40); checker(20, 10, 2, Color("#d9c98f"), Color("#d2c084")); decor(Junk.TOOLS, Color("#7a5a44"), area.grow(.6), -1.3, 4)
	for w: Rect2 in walls: var c := w.get_center(); Make.box(self, Vector3(1.96, 1.5, 1.96), [Color("#ee6b4b"), Color("#f7c325"), Color("#2f9fa0")][int(c.x + 40) / 2 % 3], Vector3(c.x, .75, c.y), .14)
	for z: float in [-10.4, 10.4]: Make.box(self, Vector3(41.6, 1.2, .8), Color("#8a5a35"), Vector3(0, .3, z), .15, .8)
	for x: float in [-20.4, 20.4]: Make.box(self, Vector3(.8, 1.2, 20), Color("#8a5a35"), Vector3(x, .3, 0), .15, .8)
	for i in ids:
		var t := Node3D.new(); var c := Game.me.color(i); add_child(t); anchor[i] = t; var hull := Node3D.new(); t.add_child(hull); Make.box(hull, Vector3(1.3, .5, 1.7), c, Vector3(0, .5, 0), .14); for x: float in [-.7, .7]: Make.box(hull, Vector3(.36, .55, 1.9), Color("#33302e"), Vector3(x, .3, 0), .2)
		var tu := Node3D.new(); t.add_child(tu); Make.add(tu, Make.tube(.42, .52, .45), Make.mat(c.lightened(.25)), Vector3(0, .95, 0)); Make.add(tu, Make.tube(.13, .15, 1.2), Make.mat(Color("#4a4744")), Vector3(0, .95, .85), Vector3.ONE, Vector3(PI / 2, 0, 0))
		var f := Fig.of(i); f.scale = Vector3.ONE * .55; f.position.y = 1.0; f.mood = "sit"; tu.add_child(f); f.tag.scale = Vector3.ONE * 1.9; f.tag.position.y += .5; var bb := Make.add(t, Make.ball(1.35), Make.mat(Color(.55, .9, 1, .3), .1, .3), Vector3.UP * .8); bb.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; t.set_meta("b", bb); var st := Make.add(t, Make.ring(1.05, 1.25), Make.mat(UI.GOLD, .3, 1.2), Vector3.UP * .1); t.set_meta("r", st); t.scale = Vector3.ONE * kn("size"); t.set_meta("h", hull); t.set_meta("t", tu); tn[i] = t; f.set_dark(knob.has("dark")); t.position = S.p[i][0]
func view(dt: float) -> void:
	var k := 1 - exp(-20 * dt)
	for i in ids:
		var a: Array = S.p[i]; var t: Node3D = tn[i]; t.visible = a[2] & ALIVE and (not a[2] & SAFE or fmod(time, .2) < .12); t.position = t.position.lerp(a[0], k) if t.position.distance_to(a[0]) < 4 else a[0]; t.get_meta("t").rotation.y = lerp_angle(t.get_meta("t").rotation.y, a[1], k); if a[3].length() > .6: t.get_meta("h").rotation.y = lerp_angle(t.get_meta("h").rotation.y, atan2(a[3].x, a[3].z), k * .6)
	for i in ids: var x: int = S.x.get(i, 0); tn[i].get_meta("b").visible = x & 2; tn[i].get_meta("r").visible = x & 1
	sync(un, S.u, func(u: Array) -> Node3D: var j := Junk.new(); j.box(Vector3(1.1, .9, 1.1), [Color("#f0a22e"), Color("#4fb6dd")][u[2]], Vector3.ZERO, Vector3.ZERO, .14); j.box(Vector3(1.16, .94, .22), Color("#f6efe0"), Vector3.ZERO, Vector3.ZERO, .04); j.box(Vector3(.22, .94, 1.16), Color("#f6efe0"), Vector3.ZERO, Vector3.ZERO, .04); j.ball(.22, Color("#f6efe0"), Vector3(0, .55, 0)); var o := j.bake(self); o.position = u[1] + Vector3.UP * .7; return o)
	for u in S.u: un[u[0]].rotation.y += dt * 1.5; un[u[0]].position.y = .75 + sin(time * 3 + u[0]) * .12
	var on := {}
	for s in S.s:
		on[s[0]] = 1; var p3: Vector3 = s[1] + Vector3.UP * .95
		if not sn.has(s[0]): sn[s[0]] = Make.add(self, Make.pill(.25, .85), Make.mat(Game.me.color(s[3]).lightened(.25), .3, 1.1), p3)
		var q: Node3D = sn[s[0]]; q.position = q.position.lerp(p3, .6); q.basis = Basis(Vector3.UP.cross(s[2]).normalized(), PI / 2)
	for x in sn.keys(): if not on.has(x): sn[x].queue_free(); sn.erase(x)
	var mk_ := {}
	for m in S.m:
		var key := str(m[0]); mk_[key] = 1
		if not mn.has(key): mn[key] = Make.add(self, Make.tube(.5, .68, .26), Make.mat(Game.me.color(m[1])), m[0] + Vector3.UP * .13); var l := Make.add(mn[key], Make.ball(.2), Make.mat(Color("#ff3a20"), .3, 2.0), Vector3.UP * .18); l.name = "l"
		mn[key].get_node("l").visible = m[2] < 1 or fmod(time, .4) < .2
	for x in mn.keys(): if not mk_.has(x): mn[x].queue_free(); mn.erase(x)
