extends Arena
# Dodgeball, two halves. A dumpling is dangerous until it touches the floor. Rounds until one side is empty, three rounds win.
const W := 12.4; const H := 7.0; const BIG := 1.2; const WIN := 4
var ball := []                  # {p, v, own, by, free}
var won := [0, 0]; var ch := {}; var shut := {}; var lives := {}; var wait := 1.6; var rt := 0.0; var edge := 0.0; var n_out := 0; var best := {}
var bn := []; var glove := {}; var pot := {}; var walls_ := []; var tv := 0.0

func rad() -> float: return .5 * BIG * kn("size")
func back_x() -> float: return W - edge
func setup() -> void:
	area = Rect2(-W, -H, W * 2, H * 2); for i in ids: best[i] = 0
	fresh(); snap()
func fresh() -> void:
	var c := [ids.filter(func(i: int) -> bool: return team[i] == 0).size(), ids.filter(func(i: int) -> bool: return team[i] == 1).size()]; var k := [0, 0]
	for i in ids:
		var t: int = team[i]; var s := -1.0 if t == 0 else 1.0; add_pl(i, Vector3(s * (W - 2.2 - (k[t] % 2) * 1.8), 0, (k[t] - (c[t] - 1) / 2.0) * 2.8), -s * PI / 2)
		lives[i] = (2 if ids.size() < 5 else 1) + int(k[t] < c[1 - t] - c[t]); ch[i] = 0.0; shut[i] = 0.0; k[t] += 1; pl[i]["bench"] = -1
	ball.clear(); var n := clampi(ids.size() / 2 + 2, 3, 6)
	for q in n: ball.append({"p": Vector3(0, .5, (q - (n - 1) / 2.0) * 2.3), "v": Vector3.ZERO, "own": 0, "by": 0, "free": 0.0})
	wait = 1.4; rt = 0.0; edge = 0.0; n_out = 0
func held(i: int) -> int:
	for k in ball.size(): if ball[k].own == i: return k
	return -1
func tick(dt: float) -> void:
	wait -= dt; rt += dt
	if wait > 0: snap(); return
	if rt > 22: edge = minf(6.0, edge + dt * .3)
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); var s := -1.0 if team[i] == 0 else 1.0
		if o.bench >= 0: continue
		shut[i] = maxf(0, shut[i] - dt); var h := held(i)
		walk(i, p, dt, 7.0 * (.72 if ch[i] > 0 else 1.0), 62)
		if p.hit[2] and dash(i, 15, 1.0): o.safe = .24; fx("act", [i, "jump"])
		if p.hit[1] and o.cd <= .3 and o.stun <= 0 and shut[i] <= 0: shut[i] = 1.0; fx("act", [i, "throw"]); fx("glove", [i]); snd("tick", .8)
		if h >= 0:
			if p.down(0) and o.stun <= 0: ch[i] = minf(1, ch[i] + dt * 1.5)
			elif ch[i] > 0: throw(i, h)
		else: ch[i] = 0.0
		o.p.x = clampf(o.p.x, -back_x() + rad(), -.45) if s < 0 else clampf(o.p.x, .45, back_x() - rad())
	bump()
	for b in ball: fly(b, dt)
	var c := [0, 0]; for i in ids: if pl[i].bench < 0: c[team[i]] += 1
	if c[0] == 0 or c[1] == 0:
		var t := 0 if c[0] else 1; won[t] += 1; fx("say", [["Round for Red!", "Runde für Rot!"] if t == 0 else ["Round for Blue!", "Runde für Blau!"], Game.TEAMS[t]]); snd("whistle"); fx("party", [t])
		if won[t] >= WIN: over = true; snap(); return
		fresh(); wait = 2.2
	snap()
func throw(i: int, k: int) -> void:
	var o: Dictionary = pl[i]; var d := Vector3(sin(o.f), 0, cos(o.f)); var sp := lerpf(14, 25, ch[i]) * sqrt(kn("speed")); var bd := .9; var to := d
	for e in ids: if team[e] != team[i] and pl[e].bench < 0: var q: Vector3 = pl[e].p + pl[e].v * (pl[e].p.distance_to(o.p) / sp) * .6 - o.p; q.y = 0; q = q.normalized(); if q.dot(d) > bd: bd = q.dot(d); to = q
	d = d.slerp(to, .75) if to != d else d; var b: Dictionary = ball[k]; b.own = 0; b.by = i; b.free = .12; b.p = o.p + Vector3.UP * 1.2 + d * .9; b.v = d * sp + Vector3.UP * 3.0; ch[i] = 0.0; fx("act", [i, "throw"]); snd("whoosh", 1.0 + sp * .01)
func fly(b: Dictionary, dt: float) -> void:
	b.free = maxf(0, b.free - dt)
	if b.own: var o: Dictionary = pl[b.own]; b.p = o.p + Vector3(sin(o.f + .6), 0, cos(o.f + .6)) * .75 * BIG * kn("size") + Vector3.UP * (1.1 + ch[b.own] * .7); return
	b.v.y -= (9.0 if b.by else 26.0) * kn("grav") * dt; b.p += b.v * dt
	if b.p.y < .45: b.p.y = .45; b.v.y = -b.v.y * .5 if b.v.y < -3 else 0.0; b.by = 0
	if b.v.y == 0: var f := exp(-1.3 * kn("fric") * dt); b.v.x *= f; b.v.z *= f
	if absf(b.p.x) > back_x() - .4: b.p.x = signf(b.p.x) * (back_x() - .4); b.v.x *= -.55; b.by = 0
	if absf(b.p.z) > H - .4: b.p.z = signf(b.p.z) * (H - .4); b.v.z *= -.6; b.by = 0
	if absf(b.p.x) < .5 and b.by == 0 and b.v.length() < 1.5: b.p.x += dt * .8 * (1 if b.p.z > 0 else -1)          # nobody can reach the middle line
	for i in ids:
		var o: Dictionary = pl[i]; if o.bench >= 0 or b.own: continue
		var d := Vector2(o.p.x - b.p.x, o.p.z - b.p.z).length()
		if b.by == 0:
			if d < 1.05 * maxf(1, kn("size")) and b.p.y < 1.6 and b.free <= 0 and held(i) < 0 and o.stun <= 0: b.own = i; snd("pop", 1.2)
			continue
		if team[i] == team[b.by] or d > (1.35 if shut[i] > .62 else .85 * kn("size") + .15) or absf(b.p.y - o.p.y - 1) > 1.4: continue
		if shut[i] > .62 and held(i) < 0:                      # caught!
			var th: int = b.by; b.own = i; b.by = 0; best[i] += 2; shut[i] = 0.0; fx("say", [["Caught!", "Gefangen!"], Game.TEAMS[team[i]]]); fx("at", [o.p, ["Got it!", "Hab ihn!"], Game.me.color(i)]); snd("right"); fx("shake", [.25])
			if pl[th].bench < 0: out(th, i)
			var m := ids.filter(func(e: int) -> bool: return team[e] == team[i] and pl[e].bench >= 0); if m: m.sort_custom(func(x: int, y: int) -> bool: return pl[x].bench < pl[y].bench); back(m[0])
			return
		if o.safe > 0: continue
		var by: int = b.by; b.by = 0; b.v = b.v * -.25 + Vector3.UP * 6; b.free = .3; fx("burst", [b.p, Color("#efe2bd"), 20]); fx("shake", [.35]); snd("hit", .8); best[by] += 1
		lives[i] -= 1
		if lives[i] > 0: push(i, Vector3(signf(o.p.x) * 9, 5, 0), .5); o.safe = 1.2; snd("ding", .7)
		else: out(i, by)
		return
func out(i: int, by: int) -> void: var h := held(i); ch[i] = 0.0; pl[i].bench = n_out; n_out += 1; fx("poof", [pl[i].p]); fx("at", [pl[i].p, ["Out!", "Raus!"], Game.me.color(by)]); if h >= 0: ball[h].own = 0; ball[h].free = .3
func back(i: int) -> void: var s := -1.0 if team[i] == 0 else 1.0; pl[i].bench = -1; pl[i].p = Vector3(s * (back_x() - 1.2), 5, 0); pl[i].v = Vector3.ZERO; pl[i].safe = 1.4; pl[i].stun = 0.0; lives[i] = 1; fx("at", [pl[i].p * Vector3(1, 0, 1), ["Back in!", "Wieder da!"], Game.me.color(i)]); snd("boost")
func seat_(i: int) -> Vector3: var t: int = team[i]; var m := ids.filter(func(e: int) -> bool: return team[e] == t); var k := m.find(i); return Vector3((-1 if t == 0 else 1) * (3.4 + k * 1.6), -.1, -H - 2.5 + (k % 2) * .5)
func snap() -> void:
	for i in ids: if pl[i].bench >= 0: pl[i].p = seat_(i); pl[i].v = Vector3.ZERO; pl[i].f = 0.0; pl[i].air = false; pl[i].stun = 0.0; pl[i].safe = 0.0
	S = {"b": ball.map(func(b: Dictionary) -> Array: return [b.p, b.by]), "c": ch, "w": won, "o": ids.map(func(i: int) -> int: return (1 if pl[i].bench >= 0 else 0) + (2 if lives[i] > 1 else 0)), "e": edge}; pack()
func rank() -> Array:
	if won[0] != won[1]: return rank_teams(won[0], won[1])
	var c := [0, 0]; for i in ids: c[team[i]] += 0 if pl[i].bench >= 0 else 1
	return rank_teams(c[0], c[1])
func chip(id: int) -> String: return "" if not S.has("w") else "★".repeat(S.w[team[id]]) + "·".repeat(WIN - S.w[team[id]])

func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; p.move = Vector2.ZERO; p.aim = Vector2.ZERO
	if o.bench >= 0 or wait > 0: p.press(0, false); return
	var s := -1.0 if team[id] == 0 else 1.0; var h := held(id)
	for b in ball:                                               # something is coming
		if b.by == 0 or team[b.by] == team[id]: continue
		var q: Vector3 = o.p - b.p; var v := Vector2(b.v.x, b.v.z); var t := clampf(Vector2(q.x, q.z).dot(v) / maxf(1, v.length_squared()), 0, 2); var miss := Vector2(q.x, q.z) - v * t
		if t < .02 or t > .75 or miss.length() > 1.4: continue
		if mem(id, "ball") != b.p.round() and t < .65 and not mem(id, "saw", false): remember(id, "saw", true); remember(id, "how", rng.randf()); remember(id, "wake", time + rng.randf_range(.05, .3))
		if time < mem(id, "wake", 0.0): break
		var how: float = mem(id, "how", 0.0)
		if how < .3 and h < 0:
			p.aim = -v.normalized(); if t < .2: p.tap(1)
		elif how < .5 and t < .3: p.move = v.orthogonal().normalized() * (1 if miss.dot(v.orthogonal()) > 0 else -1); p.tap(2)
		elif how < .85: p.move = v.orthogonal().normalized() * (1.0 if miss.dot(v.orthogonal()) > 0 else -1.0)
		if h < 0 or how >= .3: return
	if not ball.any(func(b: Dictionary) -> bool: return b.by != 0 and team[b.by] != team[id]): remember(id, "saw", false)
	if h >= 0:
		var e: int = mem(id, "e", 0)
		if e == 0 or pl[e].bench >= 0:
			var a := ids.filter(func(x: int) -> bool: return team[x] != team[id] and pl[x].bench < 0); if a.is_empty(): return
			e = a[rng.randi() % a.size()]; remember(id, "e", e); remember(id, "go", time + rng.randf_range(.2, 1.3)); remember(id, "c", rng.randf_range(.3, 1.0)); remember(id, "a", rng.randfn(0, .09))
		var d: Vector3 = pl[e].p - o.p; p.aim = Vector2(d.x, d.z).normalized().rotated(mem(id, "a", 0.0)); go(id, p, Vector3(s * (1.6 + id % 3), 0, clampf(pl[e].p.z * .6 + sin(time * 1.7 + id) * 2.5, -H + 1, H - 1)), .7)
		if time > mem(id, "go", 0.0):
			p.press(0, ch[id] < mem(id, "c", .6)); if ch[id] >= mem(id, "c", .6): remember(id, "e", 0)
		else: p.press(0, false)
		return
	p.press(0, false); var bk := -1; var bd := INF
	for k in ball.size():
		var b: Dictionary = ball[k]; if b.own or b.by or b.p.x * s < -.6: continue
		var d: float = b.p.distance_to(o.p); if d < bd and not ids.any(func(i: int) -> bool: return i != id and team[i] == team[id] and pl[i].bench < 0 and held(i) < 0 and pl[i].p.distance_to(b.p) < d * .8): bd = d; bk = k
	if bk >= 0: go(id, p, ball[bk].p, .1)
	else: go(id, p, Vector3(s * (back_x() * .62), 0, sin(time * 1.1 + id * 2.0) * (H - 1.5)), .5)

# ---------------------------------------------------------------- picture
func build() -> void:
	Make.world(self, Color("#33507e"), Color("#dfe3e6"), knob.has("dark")); camera(Vector3(0, 19.5, 13.2), Vector3(0, 0, -.35), 40); decor(Junk.KITCHEN, Color("#a9744a"), Rect2(-W, -H - 2.6, W * 2, H * 2 + 2.6), -.95, 4, .9)
	Make.box(self, Vector3(W * 2 + 1.6, .9, H * 2 + 1.6), Color("#5c3b2a"), Vector3(0, -.62, 0), .3)
	for t in 2: Make.add(self, Make.round_box(Vector3(W, .3, H * 2), .08), Course.pattern("check", Color("#c56a55") if t == 0 else Color("#5d86b8"), Color("#bb604c") if t == 0 else Color("#547cae"), .25, false, .8), Vector3((t - .5) * W, -.15, 0))
	Make.box(self, Vector3(.3, .06, H * 2), Color("#eee3c8"), Vector3(0, .01, 0), .02); for z: float in [-H - .35, H + .35]: Make.box(self, Vector3(W * 2 + 1.4, .7, .4), Color("#eadfc6"), Vector3(0, .1, z), .15)
	for t in 2: var s := t * 2 - 1.0; var w := Make.add(self, Make.round_box(Vector3(.6, 1.1, H * 2), .2), Course.pattern("tape", Game.TEAMS[t].darkened(.1), Color("#eadfc6"), .5), Vector3(s * (W + .3), .35, 0)); walls_.append(w); Make.add(self, Make.tube(4.0, 3.0, .7, 40), Make.mat(Color("#e6ddc9")), Vector3(s * 5.8, -.6, -H - 2.4), Vector3(1, 1, .42)); Make.add(self, Make.tube(3.6, 3.6, .05, 40), Make.mat(Color("#c9893a"), .1), Vector3(s * 5.8, -.27, -H - 2.4), Vector3(1, 1, .4))
	make_figs(); for f: Fig in figs.values(): f.scale *= BIG
	for i in ids: pot[i] = Make.add(figs[i], Make.tube(.5, .55, .4), Make.mat(Color("#a9b0b6"), .2, 0, .5), Vector3(0, 1.95, 0)); Make.add(pot[i], Make.pill(.07, .8), Make.mat(Color("#2b1d18")), Vector3(0, 0, -.75), Vector3.ONE, Vector3(PI / 2, 0, 0))
	for v in S.b: var n := Node3D.new(); bn.append(n); add_child(n); var tr := Make.add(n, Make.ball(.62), Make.mat(Color(1, .8, .3, .35), .5)); tr.name = "hot"; n.position = v[0]; Make.add(n, Make.ball(.5), Make.mat(Color("#ead9a6"), .75)); for k in 6: Make.add(n, Make.ball(.09), Make.mat(Color("#7fa54a"), .8), Vector3(sin(k * 2.4), cos(k * 2.0), cos(k * 2.4)).normalized() * .45)
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	match n:
		"glove": glove[a[0]] = .4; var r := Make.add(figs[a[0]], Make.ring(.75, .9), Make.mat(UI.GOLD, .3, 1.2), Vector3(0, .9, .5), Vector3.ONE * .5, Vector3(PI / 2, 0, 0)); var t := r.create_tween(); t.tween_property(r, "scale", Vector3.ONE * 1.15, .1); t.tween_interval(.24); t.tween_property(r, "scale", Vector3.ONE * .01, .08); t.tween_callback(r.queue_free)
		"poof": for k in 3: FX.burst(self, a[0] + Vector3.UP, [Color("#efe2bd"), Color("#7fa54a"), Color.WHITE][k], 12, 7)
		"party": for k in 4: FX.burst(self, Vector3((a[0] - .5) * W, 1, -5 + k * 3), [Game.TEAMS[a[0]], UI.GOLD][k % 2], 18, 10)
func view(dt: float) -> void:
	show_figs(dt)
	for k in ids.size():
		var i: int = ids[k]; var f: Fig = figs[i]; pot[i].visible = S.o[k] & 2 != 0
		if S.o[k] & 1: f.mood = "sit"; f.position = f.position.lerp(S.p[i][0], .2)
		elif S.c[i] > 0: f.mood = "aim"
	for k in bn.size():
		var n: Node3D = bn[k]; if k >= S.b.size(): n.visible = false; continue
		var to: Vector3 = S.b[k][0]; var d := to - n.position; n.position = to if d.length() > 5 else n.position.lerp(to, 1 - exp(-28 * dt)); n.rotate(Vector3(d.z, .1, -d.x).normalized(), minf(.6, d.length() * 2)); n.get_node("hot").visible = S.b[k][1] != 0
	for t in 2: walls_[t].position.x = lerpf(walls_[t].position.x, (t * 2 - 1.0) * (W + .3 - S.e), .2)
