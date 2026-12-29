extends Arena
var b := {"p": Vector3(0, .4, 0), "v": Vector3.ZERO}
var goals := [0, 0]
var owner_ := 0
var free_ := 0.0
var ch := {}
var wait := 1.0
var last := 0
var scored := -1                 # team that just scored, while they celebrate
var extra := false
var score_: Array = []
var marks := {}
var ball: Node3D
const W := 15.0; const H := 9.0; const G := 2.1
func setup() -> void: phased = true; area = Rect2(-W, -H, W * 2, H * 2); reset(); S = {"b": b.p, "g": goals, "c": ch, "w": -1}; pack()
func reset() -> void:
	var k := [0, 0]
	for i in ids: var t: int = team[i]; var s := -1.0 if t == 0 else 1.0; k[t] += 1; add_pl(i, Vector3(s * (3.5 + 3.4 * ((k[t] - 1) % 3)), 0, ([0, -3.5, 3.5, 0][(k[t] - 1) % 4])), -s * PI / 2); ch[i] = 0.0
	b = {"p": Vector3(0, .4, 0), "v": Vector3.ZERO}; owner_ = 0; wait = 1.0
func small(i: int) -> float: var mine := ids.filter(func(x: int) -> bool: return team[x] == team[i]).size(); return 1.0 + .1 * maxi(0, ids.size() - 2 * mine)       # the smaller team is quicker
func tick(dt: float) -> void:
	wait -= dt; free_ -= dt
	if time >= limit and goals[0] != goals[1] or time >= limit + 30: over = true
	elif time >= limit and not extra: extra = true; fx("say", [["Golden goal!", "Das nächste Tor gewinnt!"], UI.GOLD]); snd("whistle", .8)
	if wait > 0:
		if scored >= 0 and wait <= 1.0: scored = -1; reset()
		pack(); S.b = b.p; S.w = scored; return
	for i in ids:
		var p := pad(i); var o: Dictionary = pl[i]
		walk(i, p, dt, (6.3 if owner_ == i else 7.0) * small(i))
		if p.hit[1] and o.cd <= 0 and o.stun <= 0:
			dash(i, 15, 1.4)
			for e in ids: if team[e] != team[i] and pl[e].p.distance_to(o.p) < 2.3: push(e, (pl[e].p - o.p).normalized() * 9 + Vector3.UP * 4, .5); snd("hit"); if owner_ == e: owner_ = 0; b.v = Vector3(sin(o.f), 0, cos(o.f)) * 9
		if p.down(0): ch[i] = minf(1, ch[i] + dt * 1.6)
		elif ch[i] > 0:
			if owner_ == i or b.p.distance_to(o.p) < 1.9:
				var d := Vector3(sin(o.f), 0, cos(o.f)); b.v = d * lerpf(13, 27, ch[i]) + Vector3.UP * lerpf(1.5, 6.5, ch[i]); owner_ = 0; free_ = .3; last = i; fx("act", [i, "punch"]); snd("kick", 1.2 - ch[i] * .4)
			ch[i] = 0.0
	bump()
	if owner_ and pl[owner_].stun > 0: owner_ = 0
	if owner_ == 0 and free_ <= 0 and b.p.y < 1.4:
		var bd := 1.15 * kn("size")
		for i in ids: if pl[i].stun <= 0 and pl[i].p.distance_to(b.p) < bd: bd = pl[i].p.distance_to(b.p); owner_ = i; last = i
	if owner_:
		var o: Dictionary = pl[owner_]; var t: Vector3 = o.p + Vector3(sin(o.f), 0, cos(o.f)) * (.95 * kn("size")) + Vector3.UP * .4; b.v = (t - b.p) * 16; b.p += b.v * dt
		for i in ids: if team[i] != team[owner_] and pl[i].stun <= 0 and pl[i].p.distance_to(b.p) < .8 and rng.randf() < 2.2 * dt: owner_ = i; break
	else:
		b.v.y -= 24 * kn("grav") * dt; b.p += b.v * dt
		if b.p.y < .4: b.p.y = .4; b.v.y = -b.v.y * .55 if b.v.y < -2 else 0.0; var f := exp(-(.9 * kn("fric")) * dt); b.v.x *= f; b.v.z *= f
	var goal: bool = absf(b.p.z) < G and b.p.y < 2.6
	if absf(b.p.z) > H - .4: b.p.z = signf(b.p.z) * (H - .4); b.v.z *= -.75
	if absf(b.p.x) > W - .4 and not goal: b.p.x = signf(b.p.x) * (W - .4); b.v.x *= -.75; owner_ = 0 if owner_ and absf(b.v.x) > 6 else owner_
	if absf(b.p.x) > W + .5:
		var t := 1 if b.p.x < 0 else 0; goals[t] += 1; fx("say", [["GOAL!", "TOR!"], Game.TEAMS[t]]); snd("whistle"); snd("win"); fx("burst", [b.p, Game.TEAMS[t], 40]); fx("wave", [b.p, 5.0, Game.TEAMS[t]]); fx("shake", [.6]); scored = t; wait = 2.3
	S.b = b.p; S.g = goals; S.c = ch; pack()
func rank() -> Array: return rank_teams(goals[0], goals[1])
func chip(id: int) -> String: return str(S.g[team[id]]) if S.has("g") else ""
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; var s := 1.0 if team[id] == 0 else -1.0; var mates := ids.filter(func(i: int) -> bool: return team[i] == team[id]); p.aim = Vector2.ZERO
	var keeper: bool = mates.size() > 1 and mates[-1] == id; var field := mates.filter(func(i: int) -> bool: return mates.size() == 1 or i != mates[-1])
	field.sort_custom(func(x: int, y: int) -> bool: return pl[x].p.distance_squared_to(b.p) < pl[y].p.distance_squared_to(b.p))
	if owner_ == id: ball_bot(id, p, s, mates); return
	p.press(0, false)
	if keeper:                                         # stands between ball and goal, comes out when the ball is close
		var g := Vector3(-s * (W - 1.0), 0, 0); var free: bool = owner_ == 0 or team[owner_] != team[id]; var q: Vector3 = b.p + b.v * .22
		if free and b.p.distance_to(g) < 5.2 and mates.all(func(i: int) -> bool: return i == id or pl[i].p.distance_to(b.p) > 1.8):
			go(id, p, q, .1); if owner_ and pl[owner_].p.distance_to(o.p) < 2 and rng.randf() < .04: p.tap(1)
		else:
			var shot: bool = b.v.x * s < -9; var t: float = (g.x - b.p.x) / b.v.x if shot else 0.0; var z: float = b.p.z + b.v.z * t if shot else b.p.z * .32; go(id, p, Vector3(g.x + s * .7, 0, clampf(z, -G - .3, G + .3)), .2)
			if shot and absf(z - o.p.z) > 1.1 and absf(b.p.x - g.x) < 7 and rng.randf() < .09: p.aim = Vector2(0, signf(z - o.p.z)); p.tap(1)
		return
	if field[0] == id:
		go(id, p, b.p + b.v * .15, .1); if owner_ and team[owner_] != team[id] and pl[owner_].p.distance_to(o.p) < 2 and rng.randf() < .035: p.tap(1)
		return
	var k := field.find(id); var ours: bool = owner_ != 0 and team[owner_] == team[id]           # run free ahead, or fall back
	go(id, p, Vector3(clampf(b.p.x + s * (5.0 if ours else -4.0 - k), -W + 3, W - 3), 0, clampf(b.p.z * .3 + (5.0 if k % 2 else -5.0) * (1 if ours else .6) + sin(time * .9 + id), -H + 1, H - 1)), .8)
func ball_bot(id: int, p: Pad, s: float, mates: Array) -> void:
	var o: Dictionary = pl[id]; var goal := Vector3(s * (W + 1), 0, 0); var d: Vector3 = goal - o.p; var foe := 0; var fd := 1e9
	for e in ids: if team[e] != team[id] and pl[e].stun <= 0: var l: float = pl[e].p.distance_to(o.p); if l < fd: fd = l; foe = e
	if ch[id] <= 0: remember(id, "z", rng.randf_range(-1, 1) * (G + .9)); remember(id, "pw", rng.randf_range(.35, .95)); remember(id, "pass", 0)
	var to: int = mem(id, "pass", 0)
	if ch[id] <= 0 and fd < 2.4 and rng.randf() < .05:
		for e in mates: if e != id and (pl[e].p.x - o.p.x) * s > -2 and pl[e].p.distance_to(o.p) > 4 and pl[e].p.distance_to(o.p) < 12: to = e; remember(id, "pass", e); remember(id, "pw", .2)
	if to: var q: Vector3 = pl[to].p + pl[to].v * .4 - o.p; p.aim = Vector2(q.x, q.z).normalized(); p.move = p.aim; p.press(0, ch[id] < .2); return
	if d.length() < 9.5 or ch[id] > 0: var q: Vector3 = goal + Vector3(0, 0, mem(id, "z", 0.0)) - o.p; p.aim = Vector2(q.x, q.z).normalized(); p.move = p.aim * .7; p.press(0, ch[id] < mem(id, "pw", .5)); return
	p.press(0, false); var w := d.normalized()
	if foe and fd < 4.5: var a: Vector3 = o.p - pl[foe].p; w += a.normalized() * .5 + Vector3(0, 0, signf(a.z) * .9)
	w.z += sin(time * 1.7 + id) * .25 - o.p.z / H * .8 * float(absf(o.p.z) > H - 2.5); p.move = Vector2(w.x, w.z).normalized()
func build() -> void:
	Make.world(self, Color("#5aa9d8"), Color("#e2f1cf"), knob.has("dark")); camera(Vector3(0, 21, 16.5), Vector3(0, 0, .55), 40)
	board(Vector3(W * 2 + 2, 1, H * 2 + 1), Color("#6ba85a"), Color("#8a5a35")); decor(Junk.YARD, Color("#b8824f"), area.grow(1), -1.3, 5); score_ = tally(8.0); for i in 5: Make.box(self, Vector3(3, .02, H * 2), Color("#78b566"), Vector3(-12 + i * 6, .005, 0), .005, .9)
	var wh := Make.mat(Color("#f4f4e6"), .8); Make.add(self, Make.round_box(Vector3(.14, .03, H * 2), .01), wh, Vector3(0, .02, 0)); Make.add(self, Make.ring(2.6, 2.75), wh, Vector3(0, .0, 0), Vector3(1, .3, 1))
	for z: float in [-H - .3, H + .3]: Make.box(self, Vector3(W * 2 + 1, .9, .3), Color("#c98d53"), Vector3(0, .45, z), .08, .8)
	for t in 2:
		var x := (W + .15) * (-1 if t == 0 else 1)
		for z: float in [-1.0, 1.0]: Make.add(self, Make.tube(.14, .14, 2.8), Make.mat(Game.TEAMS[t]), Vector3(x, 1.4, z * G)); Make.box(self, Vector3(.3, .9, H - G), Color("#c98d53"), Vector3(x, .45, z * (H + G) / 2), .08, .8)
		Make.add(self, Make.tube(.14, .14, G * 2 + .3), Make.mat(Game.TEAMS[t]), Vector3(x, 2.8, 0), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(self, Make.round_box(Vector3(1.6, 2.6, G * 2), .05), Make.mat(Color(1, 1, 1, .16)), Vector3(x + signf(x) * .9, 1.3, 0))
	make_figs(); ball = Node3D.new(); add_child(ball); Make.add(ball, Make.ball(.42), Make.mat(Color.WHITE, .4)); for v: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3(1, 1, 1).normalized(), Vector3(-1, -1, 1).normalized(), Vector3(-1, 1, -1).normalized(), Vector3(1, -1, -1).normalized()]: Make.add(ball, Make.ball(.13), Make.mat(Color("#2b1d18")), v * .33)
func view(dt: float) -> void:
	show_figs(dt); var o := ball.position; ball.position = o.lerp(S.b, 1 - exp(-24 * dt)); var d := ball.position - o; if d.length() > .001: ball.rotate(Vector3.UP.cross(d).normalized() if Vector3.UP.cross(d).length() > .001 else Vector3.RIGHT, d.length() / .42)
	for t in 2: score_[t].text = str(S.g[t])
	if S.w >= 0: for i in ids: figs[i].mood = "cheer" if team[i] == S.w else "sad"
	_home.origin.x = lerpf(_home.origin.x, clampf(ball.position.x * .16, -2, 2), 1 - exp(-2 * dt))
	for i in ids:                                      # how hard the shot will be
		if not marks.has(i): marks[i] = Make.add(self, Make.ring(.8, 1.0), Make.mat(UI.GOLD, .3, 1.2), Vector3.ZERO)
		var c: float = S.c.get(i, 0.0); marks[i].visible = c > .05; marks[i].position = figs[i].position + Vector3.UP * .06; marks[i].scale = Vector3(.6 + c * .8, .3, .6 + c * .8)
