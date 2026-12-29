extends Arena
# Basketball with a bin that has feet. Everyone for themselves, several paper balls, the last seconds bring a golden bin.
const W := 11.6; const H := 6.8; const BIG := 1.18; const MOUTH := 1.75; const RUSH := 28.0
var ball := []                  # {p, v, own, by, from, free}
var bin := []                   # {p, v, t, rest, gold, hop}
var pts := {}
var ch := {}
var bn := []
var tn := []
var mark := {}
var rush := false
var lid := [0.0, 0.0]

func setup() -> void:
	area = Rect2(-W, -H, W * 2, H * 2); circle_spawn(5.0)
	for i in ids: pts[i] = 0; ch[i] = 0.0
	for k in clampi(ids.size() + 1, 3, 7): var a := k * 2.4; ball.append({"p": Vector3(cos(a) * (3.0 + k % 3), .4, sin(a) * (2.5 + k % 3)), "v": Vector3.ZERO, "own": 0, "by": 0, "from": Vector3.ZERO, "free": 0.0})
	bin = [new_bin(Vector3.ZERO, false)]; snap()
func new_bin(p: Vector3, gold: bool) -> Dictionary: return {"p": p, "v": Vector3.ZERO, "to": p, "rest": 1.0, "gold": gold, "y": 0.0, "vy": 0.0}
func rad() -> float: return .5 * BIG * kn("size")
func grav() -> float: return 24.0 * kn("grav")
func reach(c: float) -> float: return lerpf(2.5, 17.0, c)
func flight(r: float) -> float: return .5 + r * .042
func br(b: Dictionary) -> float: return .95 if b.gold else 1.2

func tick(dt: float) -> void:
	if not rush and left() < RUSH: rush = true; bin.append(new_bin(Vector3(0, 0, -H + 2), true)); fx("say", [["Golden bin: double points!", "Goldene Tonne: doppelte Punkte!"], UI.GOLD]); snd("boost")
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); var has := held(i)
		walk(i, p, dt, 6.0 if has >= 0 else 7.2, 60)
		if p.hit[1] and not o.air and o.stun <= 0: o.v.y = 11.5; o.air = true; fx("act", [i, "jump"]); snd("jump")
		if has >= 0 and o.stun > 0: drop(has, o.v * .4 + Vector3(rng.randf_range(-3, 3), 7, rng.randf_range(-3, 3))); has = -1; ch[i] = 0.0
		if has < 0:
			ch[i] = 0.0
			if p.hit[0]: shove(i, 1.9, 13, .7, .5); o["arm"] = false
			if not p.down(0): o["arm"] = true
		elif p.down(0) and o.get("arm", true): ch[i] = minf(1, ch[i] + dt * .95 * kn("speed"))
		elif ch[i] > 0: throw(i, has)
		elif not p.down(0): o["arm"] = true
		if has >= 0 and o.air: for b: Dictionary in bin: if flat(b.p - o.p) < 1.9 * kn("size") + .3 and o.v.y < 6: ch[i] = 0.0; score(i, ball[has], b, 2, true); break
	bump()
	for k in bin.size(): run_bin(bin[k], k, dt)
	for b: Dictionary in ball: fly(b, dt)
	snap()
func flat(v: Vector3) -> float: return Vector2(v.x, v.z).length()
func held(i: int) -> int:
	for k in ball.size(): if ball[k].own == i: return k
	return -1
func drop(k: int, v: Vector3) -> void: var b: Dictionary = ball[k]; b.own = 0; b.v = v; b.by = 0; b.free = .45
func throw(i: int, k: int) -> void:
	var b: Dictionary = ball[k]; var o: Dictionary = pl[i]; var r := reach(ch[i]); var d := Vector3(sin(o.f), 0, cos(o.f)); ch[i] = 0.0
	for q: Dictionary in bin:                        # a little help: nearly right becomes right
		var t: Vector3 = q.p + q.v * flight(r) - o.p; t.y = 0
		if absf(t.length() - r) < 1.5 and t.normalized().dot(d) > .965: d = d.slerp(t.normalized(), .8); r = lerpf(r, t.length(), .7); break
	var T := flight(r); b.p = o.p + Vector3.UP * 1.9; b.own = 0; b.by = i; b.from = o.p; b.free = .35; b.v = d * (r / T) + Vector3.UP * ((MOUTH - b.p.y) / T + .5 * grav() * T); fx("act", [i, "throw"]); snd("whoosh", 1.2)
func fly(b: Dictionary, dt: float) -> void:
	b.free = maxf(0, b.free - dt)
	if b.own:
		var o: Dictionary = pl[b.own]; b.p = o.p + Vector3(sin(o.f) * .1, 2.0 * kn("size") * BIG + .15, cos(o.f) * .1); return
	var old: Vector3 = b.p; b.v.y -= grav() * dt; b.p += b.v * dt
	for q: Dictionary in bin:
		var top: float = MOUTH + q.y; var d := flat(b.p - q.p)
		if b.v.y < 0 and old.y >= top and b.p.y < top and d < br(q):
			if b.by: var far := flat(b.from - q.p); score(b.by, b, q, 3 if far > 9 else 2 if far > 5 else 1, false)
			else: spit(b, q)
			return
		if b.p.y < top and d < br(q) + .3:                                      # off the side
			var n: Vector3 = b.p - q.p; n.y = 0; n = n.normalized() if n.length() > .01 else Vector3.RIGHT; b.p = q.p + n * (br(q) + .3) + Vector3.UP * b.p.y
			if b.v.dot(n) < 0: b.v -= n * b.v.dot(n) * 1.6; b.by = 0
	if b.p.y < .4:
		b.p.y = .4; b.by = 0; b.v.y = -b.v.y * .5 if b.v.y < -3 else 0.0; var f := exp(-1.6 * kn("fric") * dt) if b.v.y == 0 else .8; b.v.x *= f; b.v.z *= f
	if absf(b.p.x) > W - .4: b.p.x = signf(b.p.x) * (W - .4); b.v.x *= -.6
	if absf(b.p.z) > H - .4: b.p.z = signf(b.p.z) * (H - .4); b.v.z *= -.6
	if b.free > 0: return
	for i in ids:
		if held(i) < 0 and pl[i].stun <= 0 and flat(pl[i].p - b.p) < .95 * maxf(1, kn("size")) and absf(b.p.y - pl[i].p.y - .8) < 1.3 and (b.by == 0 or b.v.y < 0): b.own = i; b.by = 0; snd("pop", 1.3); return
func score(i: int, b: Dictionary, q: Dictionary, n: int, dunk: bool) -> void:
	if q.gold: n *= 2
	pts[i] += n; fx("at", [q.p + Vector3.UP * 1.6, ["DUNK! +%d" % n, "STOPFER! +%d" % n] if dunk else "+%d" % n, Game.me.color(i)]); fx("burst", [q.p + Vector3.UP * 2, Game.me.color(i), 10 + n * 5]); fx("gulp", [bin.find(q)]); snd("right", .85 + n * .08)
	if dunk: fx("shake", [.4]); pl[i].v = (pl[i].p - q.p).normalized() * 7 + Vector3.UP * 9; pl[i].air = true; snd("boom", 1.5)
	elif n >= 3: fx("shake", [.25])
	spit(b, q); q.rest = 0.0; q.to = far_spot(q)
func spit(b: Dictionary, q: Dictionary) -> void: var a := rng.randf() * TAU; b.own = 0; b.by = 0; b.free = .6; b.p = q.p + Vector3.UP * 2.4; b.v = Vector3(cos(a) * rng.randf_range(4, 8), 12, sin(a) * rng.randf_range(3, 6)); q.vy = 5.0
func far_spot(q: Dictionary) -> Vector3:                        # the bin runs where nobody is
	var best := Vector3.ZERO; var bd := -INF
	for k in 9:
		var t := Vector3(rng.randf_range(-W + 2.5, W - 2.5), 0, rng.randf_range(-H + 2.2, H - 2.2)); var d := 99.0
		for i in ids: d = minf(d, flat(pl[i].p - t))
		d += minf(5, flat(q.p - t)) * .4
		if d > bd: bd = d; best = t
	return best
func run_bin(q: Dictionary, k: int, dt: float) -> void:
	var heat := time / limit; q.rest -= dt; q.vy -= 30 * dt; q.y = maxf(0, q.y + q.vy * dt)
	if q.y == 0: q.vy = 0
	var d: Vector3 = q.to - q.p; d.y = 0
	if d.length() < .6 or rng.randf() < .15 * dt:
		if q.rest < -1.0: q.rest = rng.randf_range(.9, 2.2) * (1.2 - heat * .7)
		q.to = far_spot(q)
	var sp := (0.0 if q.rest > 0 else lerpf(2.4, 5.4, heat) * (1.2 if q.gold else 1.0)) * kn("speed")
	q.v = q.v.move_toward(d.normalized() * sp, 14 * dt); q.p += q.v * dt
	if q.v.length() > 1.5 and q.y == 0 and rng.randf() < .5 * dt: q.vy = 6
	for j in bin.size(): if j != k: var e: Vector3 = q.p - bin[j].p; e.y = 0; if e.length() < 3 and e.length() > .01: q.p += e.normalized() * dt * 3
	for i in ids:
		var o: Dictionary = pl[i]; var e: Vector3 = o.p - q.p; e.y = 0; var m := br(q) + rad() * .8
		if e.length() < m and o.p.y < 1.4: o.p = q.p + e.normalized() * m + Vector3.UP * o.p.y; if q.v.length() > 3.6 and q.v.dot(e) > 0 and o.stun <= 0 and o.safe <= 0: push(i, e.normalized() * 8 + Vector3.UP * 5, .4); o.safe = 1.2; snd("hit", .7)
	q.p.x = clampf(q.p.x, -W + 1.3, W - 1.3); q.p.z = clampf(q.p.z, -H + 1.3, H - 1.3)
func snap() -> void:
	S = {"b": ball.map(func(b: Dictionary) -> Vector3: return b.p), "o": ball.map(func(b: Dictionary) -> int: return b.own), "c": ch, "s": pts, "t": bin.map(func(q: Dictionary) -> Array: return [q.p + Vector3.UP * q.y, q.v, q.gold, q.rest > 0])}
	for i in ids: pl[i].carry = held(i) >= 0
	pack()
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.s[id]) if S.has("s") else ""

func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; var h := held(id); var q: Dictionary = bin[-1] if bin.size() > 1 and id % 3 else bin[0]; p.aim = Vector2.ZERO
	if h >= 0:
		var t: Vector3 = q.p + q.v * .7 - o.p; t.y = 0; var want: float = mem(id, "r", 6.0); var l := t.length()
		if ch[id] == 0 and not p.down(0):
			go(id, p, q.p - t.normalized() * (0.0 if want < 3 else want), .6)
			if want < 3:
				if flat(q.p - o.p) < 2.9 and rng.randf() < .2: p.tap(1)
			elif absf(l - want) < 2.5 and o.stun <= 0 and rng.randf() < .05: p.press(0); remember(id, "e", rng.randf_range(-1.1, 1.1) * (.4 + l * .07)); remember(id, "a", rng.randf_range(-.1, .1))
		else:
			var d := Vector2(t.x, t.z).normalized().rotated(mem(id, "a", 0.0)); p.move = d * .25; p.aim = d
			if reach(ch[id]) >= l + mem(id, "e", 0.0) or ch[id] >= 1: p.press(0, false); remember(id, "r", [2.0, 5.0, 6.5, 8.0, 10.5][rng.randi() % 5])
		return
	p.press(0, false); var bk := -1; var bd := INF
	for k in ball.size():
		if ball[k].own or ball[k].free > .3: continue
		var d := flat(ball[k].p - o.p)
		if d < bd and (bk < 0 or not ids.any(func(i: int) -> bool: return i != id and held(i) < 0 and flat(pl[i].p - ball[k].p) < d * .7)): bd = d; bk = k
	var e := near(id)
	if e and held(e) >= 0 and flat(pl[e].p - o.p) < 6 and (bk < 0 or bd > 4):
		go(id, p, pl[e].p, .5)
		if flat(pl[e].p - o.p) < 1.7 and rng.randf() < .12: p.tap(0)
	elif bk >= 0: go(id, p, ball[bk].p + ball[bk].v * Vector3(.3, 0, .3), .1)
	else: go(id, p, q.p + Vector3(cos(id * 2.0), 0, sin(id * 2.0)) * 4, 1)
	if e and flat(pl[e].p - o.p) < 1.5 and rng.randf() < .008: p.tap(0)

# ---------------------------------------------------------------- picture: a desk pad with office stuff
func build() -> void:
	Make.world(self, Color("#5b7a8c"), Color("#f0dfc0"), knob.has("dark")); camera(Vector3(0, 18.6, 13.6), Vector3(0, 0, .75), 39.5)
	board(Vector3(W * 2 + 1.4, 1, H * 2 + 1.4), Color("#3f7f78"), Color("#6b432b"))
	for i in 11: Make.box(self, Vector3(.05, .02, H * 2 + 1), Color("#4b8d86"), Vector3(-10 + i * 2, 0, 0), .005, .9)
	for i in 7: Make.box(self, Vector3(W * 2 + 1, .02, .05), Color("#4b8d86"), Vector3(0, 0, -6 + i * 2), .005, .9)
	var ink := Make.mat(Color("#e9dcb8"), .9); Make.add(self, Make.ring(2.7, 2.85), ink, Vector3.ZERO, Vector3(1, .15, 1)); Make.add(self, Make.ring(6.0, 6.15), ink, Vector3.ZERO, Vector3(1, .06, 1))
	var pc := [Color("#e2574c"), Color("#f2b134"), Color("#3a78c2"), Color("#e2574c"), Color("#4a9a5a"), Color("#f2b134")]
	for s: float in [-1.0, 1.0]:
		for k in 2: pencil(Vector3((k * 2 - 1) * 6.0, .32, s * (H + .45)), 11.6, pc[k + int(s + 1)], PI / 2 * s)
		pencil(Vector3(s * (W + .45), .32, 0), H * 2, pc[4 + int(s > 0)], 0.0 if s > 0 else PI)
	mug(Vector3(-15.0, 0, -5)); Make.box(self, Vector3(3.6, .5, 3.6), Color("#f2d64b"), Vector3(15.4, -.6, -4.8), .04, .9).rotation.y = .3; Make.box(self, Vector3(3.5, .12, 3.5), Color("#ff9ac0"), Vector3(15.3, -.28, -4.7), .02, .9).rotation.y = .5
	Make.box(self, Vector3(2, 1.2, 4), Color("#f4f0ea"), Vector3(-14.6, -.2, 3.4), .25, .8).rotation.y = -.5; Make.box(self, Vector3(2.05, 1.25, 2), Color("#3a78c2"), Vector3(-14.15, -.2, 4.25), .1, .8).rotation.y = -.5
	for k in 3: clip(Vector3(14.2 + k * .8, -.7, 2.6 + k * 1.5), k * 1.1)
	for n in 2: tn.append(bin_node(n == 1))
	make_figs(); for f: Fig in figs.values(): f.scale *= BIG
	for v: Vector3 in S.b: var b := Node3D.new(); add_child(b); bn.append(b); var m := Make.mat(Color("#f6f3ea"), .95); Make.add(b, crumple(), m); b.position = v
	for i in ids:
		var c := Game.me.color(i); var r := Node3D.new(); add_child(r); mark[i] = r; r.visible = false; Make.add(r, Make.ring(.62, .85), Make.mat(c, .4, 1.2), Vector3(0, .12, 0), Vector3(1, .3, 1))
		for k in 7: Make.add(r, Make.ball(.11), Make.mat(c, .4, 1.2))
static func crumple() -> ArrayMesh:                               # a crumpled sheet of paper
	var s := SphereMesh.new(); s.radius = .46; s.height = .92; s.radial_segments = 9; s.rings = 5; var a := s.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size(): v[i] *= 1.0 + .16 * sin(v[i].x * 23 + v[i].y * 31) * cos(v[i].z * 27)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for i: int in a[Mesh.ARRAY_INDEX]: st.set_smooth_group(-1); st.add_vertex(v[i])
	st.generate_normals(); return st.commit()
func pencil(p: Vector3, l: float, c: Color, ry: float) -> void:
	var n := Node3D.new(); n.position = p; n.rotation = Vector3(0, ry, 0); add_child(n); var q := Vector3(PI / 2, 0, 0)
	Make.add(n, Make.tube(.36, .36, l - 2.0, 6), Make.mat(c, .4), Vector3(0, 0, -.2), Vector3.ONE, q); Make.add(n, Make.tube(.0, .36, .9, 6), Make.mat(Color("#e6bd86"), .7), Vector3(0, 0, l / 2 - .75), Vector3.ONE, q); Make.add(n, Make.ball(.13), Make.mat(c.darkened(.3)), Vector3(0, 0, l / 2 - .42), Vector3(1, 1, 1.8))
	Make.add(n, Make.tube(.38, .38, .5), Make.mat(Color("#c9c5bd"), .25, 0, .6), Vector3(0, 0, -l / 2 + .55), Vector3.ONE, q); Make.add(n, Make.pill(.34, .9), Make.mat(Color("#ef8f9d"), .8), Vector3(0, 0, -l / 2 + .15), Vector3.ONE, q)
func mug(p: Vector3) -> void:
	Make.add(self, Make.tube(1.5, 1.35, 3.0), Make.mat(Color("#e9e2d2")), p); Make.add(self, Make.tube(1.32, 1.32, .1), Make.mat(Color("#4a2a1a"), .1), p + Vector3.UP * 1.47); Make.add(self, Make.ring(.65, 1.0), Make.mat(Color("#e9e2d2")), p + Vector3(1.75, 0, .3), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(self, Make.tube(1.51, 1.46, .5), Make.mat(UI.TEAL), p + Vector3.UP * .3)
func clip(p: Vector3, a: float) -> void:
	var m := Make.mat([Color("#c9c5bd"), Color("#e2574c"), Color("#3a78c2")][int(a) % 3], .25, 0, .3); var n := Node3D.new(); n.position = p; n.rotation.y = a; add_child(n)
	for k in 2: Make.add(n, Make.ring(.32 - k * .1, .42 - k * .1), m, Vector3(0, .05, 0), Vector3(1, 1, 2.6 - k * .4))
func bin_node(gold: bool) -> Node3D:
	var n := Node3D.new(); add_child(n); n.visible = not gold; var c := UI.GOLD if gold else Color("#e2574c"); var m := Make.mat(c, .3); var r := .85 if gold else 1.08; var b := Node3D.new(); n.add_child(b); b.name = "b"
	Make.add(b, Make.tube(r, r * .78, 1.45), m, Vector3(0, .95, 0)); Make.add(b, Make.tube(r * .9, r * .9, .05), Make.mat(Color("#2a1613"), .9), Vector3(0, 1.67, 0)); Make.add(b, Make.ring(r * .88, r * 1.12), Make.mat(Color("#fff4dc")), Vector3(0, 1.68, 0))
	for k in 2: Make.add(b, Make.tube(r * (.97 - k * .1), r * (.94 - k * .1), .16), Make.mat(c.darkened(.28)), Vector3(0, 1.28 - k * .62, 0))
	for x: float in [-1.0, 1.0]:
		Make.add(b, Make.ball(.24), Make.mat(Color.WHITE, .2), Vector3(x * .34 * r, 1.12, r * .84), Vector3(1, 1.2, .6)); Make.add(b, Make.ball(.12), Make.mat(Color("#1b1210"), .15), Vector3(x * .3 * r, 1.12, r * .84 + .13), Vector3(1, 1.2, .6))
		Make.box(b, Vector3(.42, .1, .1), c.darkened(.45), Vector3(x * .36 * r, 1.46, r * .95), .04).rotation.z = x * .35
		var f := Make.add(n, Make.ball(.32), Make.mat(Color("#fff4dc")), Vector3(x * .42, .2, .1), Vector3(1, .7, 1.4)); f.name = "f%d" % int(x + 1)
	Make.add(b, Make.ball(.16), Make.mat(Color("#2a1613")), Vector3(0, .78, r * .82), Vector3(1.3, .8, .4)); var ld := Node3D.new(); ld.name = "lid"; ld.position = Vector3(0, 1.72, -r); b.add_child(ld); Make.add(ld, Make.tube(r * .5, r * 1.02, .22), Make.mat(c.lightened(.12)), Vector3(0, 0, r)); Make.add(ld, Make.ball(.16), Make.mat(Color("#fff4dc")), Vector3(0, .18, r))
	return n
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	if n == "gulp": lid[a[0]] = 1.0
func view(dt: float) -> void:
	show_figs(dt)
	for k in bn.size(): var b: Node3D = bn[k]; var to: Vector3 = S.b[k]; var d := to - b.position; b.position = to if d.length() > 5 else b.position.lerp(to, 1 - exp(-26 * dt)); b.rotate(Vector3(d.z, .1, -d.x).normalized(), minf(.5, d.length() * 2)); b.scale = Vector3.ONE * (1.0 if S.o[k] else 1.15)
	for k in tn.size():
		var n: Node3D = tn[k]; n.visible = k < S.t.size()
		if not n.visible: continue
		var a: Array = S.t[k]; var sp: float = a[1].length(); n.position = n.position.lerp(a[0], 1 - exp(-20 * dt)) if n.position.distance_to(a[0]) < 5 else a[0]; n.rotation.y = lerp_angle(n.rotation.y, atan2(a[1].x, a[1].z) if sp > .4 else 0.0, 1 - exp(-7 * dt)); lid[k] = maxf(0, lid[k] - dt * 1.6)
		var ph := time * (6 + sp * 2.4); var b: Node3D = n.get_node("b"); b.rotation = Vector3(sp * .03, 0, sin(ph) * .09 * minf(1, sp)); b.scale = Vector3(1 + lid[k] * .3 * absf(sin(lid[k] * 9)), 1 - lid[k] * .25 * sin(lid[k] * 12) + (sin(time * 9) * .025 if a[3] else 0.0), 1 + lid[k] * .3 * absf(sin(lid[k] * 9)))
		(b.get_node("lid") as Node3D).rotation.x = -1.9 + (1.7 * sin(lid[k] * PI) if lid[k] > 0 else 0.12 * sin(ph))
		for x in 2: var f: Node3D = n.get_node("f%d" % (x * 2)); var u := ph + x * PI; f.position = Vector3((x * 2 - 1) * .42, .2 + maxf(0, sin(u)) * .3 * minf(1, sp), .1 + cos(u) * .35 * minf(1, sp))
	for i: int in S.c:
		var c: float = S.c[i]; var m: Node3D = mark[i]; m.visible = c > 0
		if c <= 0: continue
		var r := reach(c); var a: Array = S.p[i]; var d := Vector3(sin(a[1]), 0, cos(a[1])); var e: Vector3 = a[0] + d * r; m.position = Vector3(e.x, 0, e.z); m.get_child(0).scale = Vector3(1, .3, 1) * (1 + .12 * sin(time * 16))
		for k in 7: var u := (k + 1) / 8.0; m.get_child(k + 1).position = d * r * (u - 1) + Vector3.UP * (lerpf(1.9, MOUTH, u) + 4 * u * (1 - u) * .125 * grav() * flight(r) * flight(r))
