extends Module
# Side view, x to the right, y up. The ball bounces off heads all by itself, the hit button gives it direction.
const Junk = preload("res://kits/junk.gd")
const W := 11.5; const NET := 4.3; const WIN := 5; const FUSE := 11.0; const TOP := 11.6
const KIND := {"beach": [1.0, 17.0, .15, ["Beach ball", "Wasserball"]], "balloon": [1.15, 6.5, 1.3, ["Balloon!", "Luftballon!"]], "melon": [.95, 27.0, .0, ["Melon!", "Melone!"]], "jumbo": [1.9, 14.0, .2, ["Jumbo ball!", "Riesenball!"]], "sock": [.7, 20.0, .1, ["Sock ball!", "Sockenball!"]]}      # radius, gravity, drag, name
var pl := {}; var goals := [0, 0]; var figs := {}
var b := {"p": Vector2(0, 8), "v": Vector2.ZERO, "k": "beach"}
var wait := 1.5; var rally := 0; var side := 0; var last := 0; var kinds := []; var tv := 0.0; var touch_ := 0.0; var fuse := FUSE; var cnt := 0; var cs := -1
var ball: Node3D; var wash := []; var mark: Node3D; var sh_: Node3D; var glow: Node3D; var shown := ""; var wind := 0.0

func setup() -> void: 
	var k := [0, 0]
	for i in ids: var t: int = team[i]; var s := -1.0 if t == 0 else 1.0; pl[i] = {"p": Vector2(s * (3.5 + (k[t] % 4) * 2.3), 0), "v": Vector2.ZERO, "f": -s, "g": true, "cd": 0.0, "stun": 0.0, "n": k[t]}; k[t] += 1
	side = rng.randi() % 2; serve(); snap()
func few(i: int) -> float: var m := ids.filter(func(x: int) -> bool: return team[x] == team[i]).size(); return 1.0 + .09 * maxi(0, ids.size() - 2 * m)
func size() -> float: return kn("size") * 1.2
func serve() -> void:
	if kinds.is_empty(): kinds = ["beach", "balloon", "melon", "jumbo", "sock"]; if goals[0] + goals[1] > 0: kinds.shuffle()
	b = {"p": Vector2((-1 if side == 0 else 1) * 5.5, 9.5), "v": Vector2.ZERO, "k": kinds.pop_front()}; wait = 1.3; rally = 0; fuse = FUSE; cnt = 0; cs = -1
func tick(dt: float) -> void:
	wait -= dt
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); var s := -1.0 if team[i] == 0 else 1.0; var r := .5 * size(); o.cd = maxf(0, o.cd - dt); o.stun = maxf(0, o.stun - dt)
		o.v.x = move_toward(o.v.x, p.move.x * 8.6 * kn("speed") * few(i) if o.stun <= 0 else 0.0, dt * (80.0 if o.g else 45.0)); o.v.y -= 36 * kn("grav") * dt * (1.6 if p.move.y > .6 and o.v.y < 3 else 1.0)
		if p.move.x: o.f = signf(p.move.x)
		if p.hit[0] and o.g and o.stun <= 0: o.v.y = 14.5 * (1.0 if kn("grav") == 1 else .75); o.g = false; fx("act", [i, "jump"]); snd("jump")
		if p.hit[1] and o.cd <= 0 and o.stun <= 0: strike(i, p)
		o.p += o.v * dt
		if o.p.y <= 0: o.p.y = 0; o.v.y = 0; o.g = true
		o.p.x = clampf(o.p.x, -W + r, -r - .15) if s < 0 else clampf(o.p.x, r + .15, W - r)
	for x in ids: for y in ids: if x < y and team[x] == team[y]: var d: float = pl[y].p.x - pl[x].p.x; if absf(d) < .9 * size() and absf(pl[y].p.y - pl[x].p.y) < 1.2: var q := (signf(d) if d else 1.0) * dt * 2.2; pl[x].p.x -= q; pl[y].p.x += q
	if wait <= 0: fly(dt * (1.0 + minf(.85, rally * .035)))          # the longer the rally, the faster the ball
	snap()
	if goals.max() >= WIN: over = true
func strike(i: int, p: Pad) -> void:
	var o: Dictionary = pl[i]; o.cd = .4; fx("act", [i, "punch"]); var s := 1.0 if team[i] == 0 else -1.0; var c: Vector2 = o.p + Vector2(0, 1.3 * size()); var kr: float = KIND[b.k][0]
	if wait > 0 or c.distance_to(b.p) > 1.75 * size() + kr: snd("whoosh"); return
	var heat := 1.0 + minf(.5, rally * .025); var third: bool = cnt == 2 and cs == team[i]; hit_by(i)
	if not o.g and b.p.y > NET - .6: b.v = Vector2(s, clampf(.12 - p.move.y * .55 - (b.p.y - NET) * .06, -.75, .8)).normalized() * 19.5 * heat; fx("smash", [i]); snd("kick", .7); fx("shake", [.35]); fx("burst", [Vector3(b.p.x, b.p.y, .5), UI.GOLD, 14])
	elif not third: b.v = Vector2(s * (4.5 + 3.5 * p.move.x * s), 12.5 * sqrt(KIND[b.k][1] / 17.0) * (1.25 if b.k == "balloon" else 1.0)); snd("kick", 1.2); fx("burst", [Vector3(b.p.x, b.p.y - kr, .5), Color.WHITE, 6])
func hit_by(i: int) -> void:
	cnt = cnt + 1 if cs == team[i] else 1; cs = team[i]; last = i; rally += 1; touch_ = time; if b.k == "sock" and rally % 6 == 5: fx("at", [Vector3(b.p.x, b.p.y, 0), ["Smelly!", "Mief!"], Color("#a8c66c")])
	if cnt >= 3: over_(team[i])
func over_(t: int) -> void:                                 # three touches, then the ball has to leave
	var s := 1.0 if t == 0 else -1.0; var g: float = KIND[b.k][1] * kn("grav"); var h := maxf(1.5, NET + 1.8 + KIND[b.k][0] - b.p.y); var up := sqrt(2 * g * h); var far: float = s * rng.randf_range(3, W - 1.5) - b.p.x
	b.v = Vector2(far / (up / g * 2.1) * (1.0 + KIND[b.k][2] * .9), up * (1.0 + KIND[b.k][2] * .35)); cnt = 0; snd("boost", 1.2); fx("at", [Vector3(b.p.x, b.p.y + 1, 0), ["Over!", "Rüber!"], UI.CREAM])
func fly(dt: float) -> void:
	var k: Array = KIND[b.k]; var r: float = k[0]
	b.v.y -= k[1] * kn("grav") * dt; b.v *= exp(-k[2] * dt); b.v = b.v.limit_length(24); b.p += b.v * dt
	if absf(b.p.x) > W - r: b.p.x = signf(b.p.x) * (W - r); b.v.x *= -.85; snd("tick", .6)
	if b.p.y > TOP - r: b.p.y = TOP - r; b.v.y = -absf(b.v.y) * .6
	for i in ids:                                                 # heads
		var o: Dictionary = pl[i]; var c: Vector2 = o.p + Vector2(0, .95 * size()); var d: Vector2 = b.p - c; var m := r + .72 * size()
		if d.length() < m:
			d = d.normalized(); b.p = c + d * m; var rel: float = (b.v - o.v).dot(d)
			if rel < 0:
				b.v -= d * rel * 1.35; b.v += d * 6.0 * sqrt(k[1] / 17.0); b.v.y = maxf(b.v.y, 7.5 * sqrt(k[1] / 17.0)); if time - touch_ > .12: snd("pop", .9 if r > 1 else 1.2); hit_by(i)
				if b.k == "melon" and rel < -12: o.stun = .5; fx("act", [i, "hurt"]); snd("hit", .7); fx("burst", [Vector3(b.p.x, b.p.y, .5), Color("#d8483a"), 10])
	var q := Vector2(0, clampf(b.p.y, 0, NET)); var n: Vector2 = b.p - q                       # washing line
	if n.length() < r + .12:
		n = n.normalized() if n.length() > .01 else Vector2.UP; b.p = q + n * (r + .12); var v: float = b.v.dot(n); if v < 0: b.v -= n * v * 1.6; fx("net", [b.v.x])
		if absf(b.v.x) < .6 and b.p.y > NET: b.v.x += .8 * (1 if rng.randf() < .5 else -1)
	var old := fuse; fuse -= dt / (1.0 + minf(.85, rally * .035)); if fuse < 3.6 and floorf(fuse * 2.0) != floorf(old * 2.0): snd("beep", 1.0 + (3.6 - fuse) * .15)
	if fuse <= 0: fx("pop", [Vector3(b.p.x, b.p.y, 0)]); snd("boom"); fx("shake", [.6]); for i in ids: if pl[i].p.distance_to(b.p) < 4.0: pl[i].stun = .7; pl[i].v += Vector2(signf(pl[i].p.x - b.p.x) * 7, 9); pl[i].g = false; fx("act", [i, "hurt"])
	if b.p.y < r or fuse <= 0:
		var t := 1 if b.p.x < 0 else 0; goals[t] += 1; side = 1 - t; fx("say", [["Point!", "Punkt!"], Game.TEAMS[t]]); snd("whistle"); fx("burst", [Vector3(b.p.x, b.p.y - .5, 0), Game.TEAMS[t], 30]); fx("shake", [.4])
		if b.k == "melon": fx("burst", [Vector3(b.p.x, b.p.y - .5, .5), Color("#d8483a"), 26]); snd("splash")
		if goals.max() < WIN: serve(); fx("at", [Vector3(b.p.x, 7.6, 0), KIND[b.k][3], UI.CREAM])
func snap() -> void:
	var d := {}
	for i in pl: var o: Dictionary = pl[i]; d[i] = [o.p, o.v, o.f, int(o.g) | int(o.stun > 0) << 1]
	S = {"p": d, "b": b.p, "k": b.k, "g": goals, "w": wait > 0, "f": maxf(0, 3.6 - fuse)}
func rank() -> Array: return rank_teams(goals[0], goals[1])
func chip(id: int) -> String: return str(S.g[team[id]]) if S.has("g") else ""

func land(h: float) -> Array:                               # where and when the ball comes down to height h
	var k: Array = KIND[b.k]; var p: Vector2 = b.p; var v: Vector2 = b.v; var t := 0.0
	while t < 3.0:
		t += .04; v.y -= k[1] * kn("grav") * .04; v *= exp(-k[2] * .04); p += v * .04; if absf(p.x) > W - k[0]: p.x = signf(p.x) * (W - k[0]); v.x *= -.85
		if absf(p.x) < k[0] and p.y < NET: v.x *= -.6; p.x = signf(b.p.x) * k[0]
		if p.y < h and v.y < 0: break
	return [p.x, t]
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; var s := -1.0 if team[id] == 0 else 1.0; p.move = Vector2.ZERO
	if time > o.get("lt", 0.0): o["lt"] = time + rng.randf_range(.2, .42); var q := land(2.2 + KIND[b.k][0] * .6); o["lx"] = q[0] + rng.randfn(0, .3 + minf(1.1, b.v.length() * .035 + rally * .03)); o["ld"] = q[1]
	var x: float = o.get("lx", 0.0); var mates := ids.filter(func(i: int) -> bool: return team[i] == team[id]); var home: float = s * (3.0 + o.n * 2.4 if mates.size() > 1 else 5.0)
	var mine: bool = x * s > -.3
	if mine: for i in mates: if i != id and absf(pl[i].p.x - x) < absf(o.p.x - x) - .3: mine = false
	var to: float = x + s * .5 if mine else home
	if absf(to - o.p.x) > .25: p.move.x = clampf((to - o.p.x) * 1.4, -1, 1)
	if wait > 0 or not mine and b.p.distance_to(o.p) > 3: return
	var d: Vector2 = b.p - o.p - Vector2(0, 1.3 * size()); var near_: bool = d.length() < 1.6 * size() + KIND[b.k][0]
	if o.g and absf(d.x) < 1.6 and b.v.y < 1 and b.p.y > 4.2 and b.p.y < 7.5 and b.p.x * s < 7 and rng.randf() < .16: p.tap(0)          # go up for a smash
	if near_ and o.cd <= 0:
		if not o.g:
			p.move.y = clampf(.3 + rng.randf_range(-.5, .4), -1, 1); if b.p.y > NET - .4 and rng.randf() < .3: p.tap(1)
		elif b.v.y < 2 and rng.randf() < .16: p.move.x = -s * (.9 if absf(o.p.x) > 4 else .2 if rng.randf() < .5 else 1.0); p.tap(1)

# ---------------------------------------------------------------- picture: a garden made of cardboard
func build() -> void:
	Make.world(self, Color("#4f9fd0"), Color("#cfe4dc"), knob.has("dark"), Color("#fff1d6"), Vector3(-46, -24, 0), 0); camera(Vector3(0, 6.4, 23), Vector3(0, 5.0, 0), 37)
	Make.box(self, Vector3(60, 34, .5), Color("#6fb2d4"), Vector3(0, 12, -9), .1, .9)
	for k in 5: var x := -17.0 + k * 8.5; for j in 4: Make.add(self, Make.ball(1.5), Make.mat(Color("#dfe9ea"), .9), Vector3(x + j * 1.5, 9.5 + (k * 7 % 4) * 1.1 + sin(j * 1.1) * .6, -8.6), Vector3(1, .9, .25) * (.8 + .25 * (j % 2)))
	for k in 6: Make.add(self, Make.tube(7, 7, .4, 40), Make.mat(Color("#5f9e57").darkened(.08 * (k % 2)), .9), Vector3(-17.5 + k * 7, -2.6 + (k % 3) * .7, -7.5 + (k % 2) * .5), Vector3.ONE, Vector3(PI / 2, 0, 0))
	Make.box(self, Vector3(60, 2, 13), Color("#5a9f4a"), Vector3(0, -1.01, -1), .1, .95); Make.box(self, Vector3(W * 2 + .3, .1, 4.4), Color("#d9bd84"), Vector3(0, 0, 0), .04, .95)
	for t in 2: Make.box(self, Vector3(W - .2, .04, .16), Game.TEAMS[t], Vector3((t - .5) * W, .06, 2.1), .02); Make.add(self, Make.tube(.16, .16, 6), Make.mat(Color("#8a5a35")), Vector3((t * 2 - 1) * (W + .35), 3, 0)); Make.box(self, Vector3(.4, 6, 3.4), Color(Game.TEAMS[t], .16), Vector3((t * 2 - 1) * (W + .35), 3, 0), .1)
	var fence_ := Junk.new(); for k in 30: var x := -22.0 + k * 1.52; fence_.box(Vector3(1.2, 2.6 + (k % 3) * .12, .2), Color("#c9a26a").darkened(.05 * (k % 2)), Vector3(x, 1.3, -5.4)); if k % 5 == 0: fence_.thing(["pot", "can", "books", "tree", "mug", "pot"][(k / 5) % 6], Vector3(x + .6, 0, -3.7), k, .95, k)
	for x: float in [-14.5, -16.8, 14.5, 17]: fence_.thing("tree" if absf(x) < 15 else "pot", Vector3(x, 0, -1.8), x, 1.2, 2)
	fence_.bake(self)
	Make.add(self, Make.tube(.14, .2, NET + .5), Make.mat(Color("#8a5a35")), Vector3(0, NET / 2, -1.7)); Make.add(self, Make.tube(.14, .2, NET + .5), Make.mat(Color("#8a5a35")), Vector3(0, NET / 2, 1.7)); Make.add(self, Make.tube(.05, .05, 3.6), Make.mat(Color("#eadfc6")), Vector3(0, NET, 0), Vector3.ONE, Vector3(PI / 2, 0, 0))
	for k in 4:
		var n := Node3D.new(); n.position = Vector3(0, NET, -1.2 + k * .8); n.rotation.y = .5; add_child(n); wash.append(n); var c: Color = [Color("#d8483a"), Color("#e3b43c"), Color("#f0ece2"), Color("#3f8f86")][k]; var h: float = [3.0, 2.2, 3.6, 2.6][k]
		Make.add(n, Make.round_box(Vector3(.14, h, .7), .06), Course.pattern("stripes", c, c.lightened(.25), .8, true, .9), Vector3(0, -h / 2, 0)); Make.box(n, Vector3(.24, .3, .12), Color("#c98d53"), Vector3(0, 0, .2), .03)
	for i in ids: var f := Fig.of(i, team[i]); f.scale = Vector3.ONE * size(); f.set_dark(knob.has("dark")); add_child(f); figs[i] = f; f.position = Vector3(S.p[i][0].x, 0, 0)
	ball = Node3D.new(); add_child(ball); ball.position = Vector3(S.b.x, S.b.y, 0); mark = Make.add(self, Make.tube(0, .45, .8, 3), Make.mat(UI.CREAM), Vector3(0, 10.6, 1)); glow = Make.add(self, Make.ball(1.0), Make.mat(Color(1, .25, .1, .45), .5, 1.2)); sh_ = Make.add(self, Make.tube(.9, .9, .02), Make.mat(Color(0, 0, 0, .3)), Vector3(0, .08, 0))
func look_ball(k: String) -> void:
	shown = k; for c in ball.get_children(): c.queue_free()
	var r: float = KIND[k][0]
	match k:
		"beach", "jumbo": Make.add(ball, Make.ball(r), Course.pattern("stripes", Color("#d8483a") if k == "beach" else Color("#8c5bb0"), Color("#efe6d2"), .5 / r, true, .3))
		"balloon": Make.add(ball, Make.ball(r), Make.mat(Color("#e0609a"), .12), Vector3.ZERO, Vector3(1, 1.12, 1)); Make.add(ball, Make.tube(.02, .2, .3), Make.mat(Color("#c04a82")), Vector3(0, -r * 1.15, 0)); Make.add(ball, Make.tube(.03, .03, 1.2), Make.mat(Color("#efe6d2")), Vector3(0, -r * 1.7, 0))
		"melon": Make.add(ball, Make.ball(r), Make.mat(Color("#3f8a4a"), .3), Vector3.ZERO, Vector3(1.12, 1, 1)); for j in 4: Make.add(ball, Make.ring(r * .93, r * 1.03), Make.mat(Color("#7dbb5e")), Vector3.ZERO, Vector3(1, .6, 1), Vector3(j * PI / 4, 0, PI / 2))
		"sock": Make.add(ball, Make.ball(r), Course.pattern("stripes", Color("#3f8f86"), Color("#efe6d2"), 1.1, true, 1.0)); Make.add(ball, Make.pill(.24, .8), Make.mat(Color("#cf6f3c"), .9), Vector3(r * .75, .2, 0), Vector3.ONE, Vector3(0, 0, .8))
func on_fx(n: String, a: Array) -> void:
	match n:
		"act": if figs.has(a[0]): figs[a[0]].act(a[1])
		"pop": for k in 3: FX.burst(self, a[0], [Color("#e2643a"), UI.GOLD, Color("#efe6d2")][k], 26, 9 + k * 3)
		"net": wind = clampf(a[0] * .12, -1, 1)
		"smash": var r := Make.add(self, Make.ring(.8, 1.0), Make.mat(UI.GOLD, .3, 1.5), ball.position, Vector3.ONE * .4, Vector3(PI / 2, 0, 0)); var t := r.create_tween(); t.tween_property(r, "scale", Vector3.ONE * 2.6, .22); t.tween_callback(r.queue_free)
func view(dt: float) -> void:
	tv += dt; if shown != S.k: look_ball(S.k)
	var k := 1 - exp(-26 * dt); wind = lerpf(wind, 0, 1 - exp(-2 * dt)); for j in wash.size(): wash[j].rotation.z = sin(tv * 2.2 + j) * .06 + wind * sin(tv * 9 + j * .7)
	for i in S.p:
		var a: Array = S.p[i]; var f: Fig = figs[i]; var q := Vector3(a[0].x, a[0].y, (ids.find(i) % 4 - 1.5) * .55); f.position = f.position.lerp(q + Vector3(a[1].x, a[1].y, 0) * .02, k) if f.position.distance_to(q) < 5 else q
		f.rotation.y = lerp_angle(f.rotation.y, a[2] * 1.05, k * .6); f.vel = Vector3(a[1].x, 0, 0); f.air = not a[3] & 1; f.mood = "stun" if a[3] & 2 else ""
	var to := Vector3(S.b.x, S.b.y, 0); var old := ball.position; ball.position = old.lerp(to, k) if old.distance_to(to) < 5 else to
	if S.k == "balloon": ball.rotation = Vector3(0, tv * .5, clampf((old.x - ball.position.x) * 2, -.5, .5))
	else: ball.rotate(Vector3.BACK, (old.x - ball.position.x) / float(KIND[S.k][0]))
	ball.scale = Vector3.ONE * (1 + .06 * sin(tv * 9)) if S.w else Vector3.ONE * (1 + S.f * .05 + (.1 * absf(sin(S.f * S.f * 3.2)) if S.f > 0 else 0.0)); glow.visible = S.f > 0; glow.position = ball.position; glow.scale = ball.scale * float(KIND[S.k][0]) * (1.04 + .08 * absf(sin(S.f * S.f * 3.2))); mark.visible = ball.position.y > 11.8; mark.position.x = ball.position.x; sh_.position.x = ball.position.x; sh_.scale = Vector3.ONE * clampf(1.4 - ball.position.y * .07, .4, 1.4) * float(KIND[S.k][0])
