extends Cars
const W := 21.0; const H := 12.0; const G := 4.2; const T := 4.6; const R := 1.45
var b := {"p": Vector3(0, R, 0), "v": Vector3.ZERO}
var goals := [0, 0]
var wait := 1.2
var ball: Node3D
var sh_: Node3D
var scored := -1
var extra := false
var score_: Array = []
func setup() -> void: phased = true; area = Rect2(-W, -H, W * 2, H * 2); reset(); S = {"b": b.p, "g": goals, "w": -1}; pack()
func reset() -> void:
	var k := [0, 0]
	for i in ids: var t: int = team[i]; var s := -1.0 if t == 0 else 1.0; add_pl(i, Vector3(s * (10 + 3.5 * (k[t] / 2)), 0, [0, 0, 5, -5][k[t]] + (3.0 if k[t] == 0 else -3.0)), -s * PI / 2); k[t] += 1
	var last := scored; scored = -1; b = {"p": Vector3(0, R + 3, 0), "v": Vector3(0 if last < 0 else 6 if last == 0 else -6, 0, rng.randf_range(-7, 7))}; wait = 1.2       # the ball rolls towards those who conceded
func tick(dt: float) -> void:
	wait -= dt
	if time >= limit and goals[0] != goals[1] or time >= limit + 35: over = true
	elif time >= limit and not extra: extra = true; fx("say", [["Golden goal!", "Das nächste Tor gewinnt!"], UI.GOLD]); snd("whistle", .8)
	if wait > 0:
		if scored >= 0 and wait <= 1.2: reset()
		S.b = b.p; S.w = scored; pack(); return
	for i in ids:
		var o: Dictionary = pl[i]; var few := maxi(0, ids.size() - 2 * ids.filter(func(x: int) -> bool: return team[x] == team[i]).size())
		if pad(i).hit[1] and not o.air: o.v.y = 11.5; o.air = true; snd("jump", .7)
		drive(i, pad(i), dt, 14 * (1 + .1 * few), 32, 6.0, 5.5)
		var d: Vector3 = b.p - (o.p + Vector3.UP * .7); var l := d.length(); var rr := R + rad()
		if l < rr:
			d = d / maxf(l, .01); b.p += d * (rr - l); var rel: float = (o.v - b.v).dot(d)
			if rel > 0: b.v += d * rel * 1.45 + Vector3.UP * rel * .22; o.v -= d * rel * .25; o["touch"] = time; if rel > 4: snd("kick", .8); fx("burst", [b.p - d * R, Color.WHITE, 8])
	crash(1.0); b.v.y -= 17 * kn("grav") * dt; b.v = b.v.limit_length(34); b.p += b.v * dt
	if b.p.y < R: b.p.y = R; b.v.y = -b.v.y * .68 if b.v.y < -1.5 else 0.0; var f := exp(-.55 * kn("fric") * dt); b.v.x *= f; b.v.z *= f
	if b.p.y > 11: b.p.y = 11; b.v.y = -absf(b.v.y) * .7
	if absf(b.p.z) > H - R: b.p.z = signf(b.p.z) * (H - R); b.v.z *= -.8
	var inside: bool = absf(b.p.z) < G - .5 and b.p.y < T
	if absf(b.p.x) > W - R and not inside: b.p.x = signf(b.p.x) * (W - R); b.v.x *= -.8
	if absf(b.p.x) > W + .8:
		var t := 1 if b.p.x < 0 else 0; goals[t] += 1; fx("boom", [b.p, 7.0]); fx("say", [["GOAL!", "TOR!"], Game.TEAMS[t]]); snd("whistle"); fx("shake", [1.0]); fx("wave", [b.p * Vector3(1, 0, 1), 8.0, Game.TEAMS[t]]); snd("win"); scored = t; wait = 2.6; for i in ids: var d: Vector3 = pl[i].p - b.p; d.y = 0; if d.length() < 9: push(i, d.normalized() * 13 + Vector3.UP * 9, .6)
	S.b = b.p; S.g = goals; pack()
func rank() -> Array: return rank_teams(goals[0], goals[1])
func chip(id: int) -> String: return str(S.g[team[id]]) if S.has("g") else ""
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; var s := 1.0 if team[id] == 0 else -1.0; var mates := ids.filter(func(i: int) -> bool: return team[i] == team[id]); mates.sort_custom(func(x: int, y: int) -> bool: return pl[x].p.distance_squared_to(b.p) < pl[y].p.distance_squared_to(b.p))
	var q: Vector3 = b.p + b.v * .35; var goal := Vector3(s * W, 0, 0); var d := (goal - q).normalized(); p.press(0, false)
	if mates[0] == id or mates.size() == 1:
		var back := q - Vector3(d.x, 0, d.z) * 3.2; var good: bool = (q - o.p).normalized().dot(d) > .55
		q += Vector3(0, 0, sin(time * 1.3 + id * 2.1)) * .9; go(id, p, q if good else back, 0); p.press(0, good and o.get("fuel", 0) > .25); if good and b.p.y > 2.6 and b.p.distance_to(o.p) < 4 and rng.randf() < .1: p.tap(1)
	elif mates[-1] == id:                               # the last one guards the goal and meets the ball
		var g := Vector3(-s * (W - 2.2), 0, clampf(b.p.z + b.v.z * .3, -3.6, 3.6)); var hot: bool = b.p.distance_to(g) < 8 and b.p.x * s < o.p.x * s + 9; go(id, p, q if hot else g, .8); p.press(0, hot and o.get("fuel", 0) > .3)
	else: go(id, p, Vector3(b.p.x - s * (5 + 2 * mates.find(id)), 0, clampf(b.p.z * .5 + (4 if id % 2 else -4), -H + 2, H - 2)), 1.5)
func build() -> void:
	Make.world(self, Color("#3d7fc4"), Color("#d8ecf2"), knob.has("dark")); camera(Vector3(0, 28, 22.5), Vector3(0, 0, .3), 43); board(Vector3(W * 2 + 2, 1, H * 2 + 2), Color("#3f9a68"), Color("#c9b48c")); decor(Junk.YARD, Color("#6f7f96"), area.grow(1.4), -1.3, 8); score_ = tally(10.0, 0.0, 900); for i in 7: Make.box(self, Vector3(3, .02, H * 2), Color("#48a873"), Vector3(-18 + i * 6, .005, 0), .005, .9)
	Make.add(self, Make.ring(3.8, 4.0), Make.mat(Color.WHITE), Vector3.ZERO, Vector3(1, .2, 1)); Make.box(self, Vector3(.2, .03, H * 2), Color.WHITE, Vector3(0, .01, 0), .01)
	for z: float in [-H - .3, H + .3]: Make.box(self, Vector3(W * 2 + 1.2, 1.2, .5), Color("#f3e3bd"), Vector3(0, .5, z), .15)
	for t in 2:
		var x := (W + .3) * (-1 if t == 0 else 1); var c: Color = Game.TEAMS[t]
		for z: float in [-1.0, 1.0]: Make.box(self, Vector3(.5, 1.2, H - G), Color("#f3e3bd"), Vector3(x, .5, z * (H + G) / 2), .15); Make.add(self, Make.tube(.22, .22, T), Make.mat(c), Vector3(x, T / 2, z * G))
		Make.add(self, Make.tube(.22, .22, G * 2 + .4), Make.mat(c), Vector3(x, T, 0), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(self, Make.round_box(Vector3(2.2, T, G * 2), .1), Make.mat(Color(c, .25)), Vector3(x + signf(x) * 1.2, T / 2, 0))
	make_cars(); ball = Node3D.new(); add_child(ball); Make.add(ball, Make.ball(R), Make.mat(Color("#f6f1e4"), .3)); for i in 3: Make.add(ball, Make.ring(R * .96, R * 1.02), Make.mat(UI.ORANGE), Vector3.ZERO, Vector3.ONE, Vector3([0, PI / 2, 0][i], 0, [0, 0, PI / 2][i])); sh_ = Make.add(self, Make.ring(1.0, 1.2), Make.mat(Color(0, 0, 0, .35)), Vector3.ZERO, Vector3(1, .1, 1))
func view(dt: float) -> void:
	show_cars(dt); var o := ball.position; ball.position = o.lerp(S.b, 1 - exp(-26 * dt)) if o.distance_to(S.b) < 8 else S.b; var d := ball.position - o; d.y = 0
	if d.length() > .001: ball.rotate(Vector3.UP.cross(d).normalized(), d.length() / R)
	for t in 2: score_[t].text = str(S.g[t])
	_home.origin.x = lerpf(_home.origin.x, clampf(ball.position.x * .1, -2, 2), 1 - exp(-2 * dt)); sh_.position = Vector3(ball.position.x, .04, ball.position.z)
