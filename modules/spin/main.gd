extends Arena
const R := 7.6
var a1 := 0.0                # low arm: jump.  high arm: only hits people in the air
var a2 := PI
var pts := {}
var rnd := 1
var rt := 0.0                # time in this round
var pause := 0.0
var arm: Array = []
func setup() -> void:
	fence = false; circle_spawn(4.2); aim_arms(); for i in ids: pts[i] = 0
	S = {"a": [a1, a2], "s": pts}; pack()
func aim_arms() -> void:                 # both ends of both arms start in a gap between two players
	var n := ids.size(); a1 = .4 + TAU * (rng.randi() % n + (.5 if n % 2 == 0 else .25)) / n; a2 = a1 + PI
func floor_at(p: Vector3) -> float: return 0.0 if Vector2(p.x, p.z).length() < R else -INF
func pace() -> float: return (1.15 + rt * .055 + time * .006) * smoothstep(1.4, 5.0, rt) * kn("speed")
func tick(dt: float) -> void:
	rt += dt; var sp := pace()
	if pause > 0:
		pause -= dt; sp *= .4
		if pause <= 0: rnd += 1; rt = 0.0; circle_spawn(4.2); aim_arms(); fx("say", [["Round %d" % rnd, "Runde %d" % rnd]]); snd("whistle")
	a1 += sp * dt; a2 -= sp * .62 * dt * signf(sin(time * .22) + .55)
	for i in alive():
		var o: Dictionary = pl[i]; walk(i, pad(i), dt, 5.8, 55, 10.5)
		if pad(i).hit[1]: shove(i, 1.9, 12, .9, .4)
		arm_hit(i, a1, sp, 0.0, .85); arm_hit(i, a2, sp * .62, 1.75, 2.6)
		if o.p.y < -5:
			o.on = false; fx("burst", [Vector3(o.p.x, -3.5, o.p.z), Color.WHITE, 26]); snd("splash"); fx("shake", [.3])
			if pause <= 0: for e in alive(): pts[e] += 1; fx("at", [pl[e].p, "+1", Game.me.color(e).lightened(.4)])
	bump()
	if pause <= 0 and alive().size() <= 1:
		pause = 1.8; for e in alive(): fx("say", [Game.me.nm(e) + "!", Game.me.color(e)]); fx("burst", [pl[e].p + Vector3.UP, UI.GOLD, 24])
		snd("win"); if time > limit - 12: over = true
	S.a = [a1, a2]; S.s = pts; pack()
func arm_hit(i: int, ang: float, sp: float, low: float, high: float) -> void:
	var o: Dictionary = pl[i]; var d := Vector2.from_angle(ang); var p := Vector2(o.p.x, o.p.z); var al := p.dot(d)
	if o.safe > 0 or absf(al) < .7 or absf(p.dot(d.orthogonal())) > .3 + rad() * .7 or o.p.y > high or o.p.y + 1.7 * kn("size") < low: return
	var t := Vector2(-d.y, d.x) * signf(al); push(i, Vector3(t.x, 0, t.y) * (7 + absf(al) * sp * 1.1) + Vector3(p.x, 0, p.y).normalized() * 4 + Vector3.UP * 7, .6); o.safe = .5; snd("hit")
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.get("s", {}).get(id, 0))
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; var q := Vector2(o.p.x, o.p.z); go(id, p, Vector3(cos(id * 2.4 + time * .2), 0, sin(id * 2.4 + time * .2)) * 4, .8); p.press(0, false)
	var sp := pace(); var skill_ := .13 + .05 * sin(id * 7.0)
	for h: float in [0.0, PI]: var g := fposmod(q.angle() - a1 - h, TAU); if g < sp * (skill_ + .1) + .1 and g > .02 and not o.air and rng.randf() < .35: p.tap(0)
	if q.length() > 6: p.move = -q.normalized()
func build() -> void:
	Make.world(self, Color("#4a83b8"), Color("#dff0f5"), knob.has("dark")); camera(Vector3(0, 15.5, 14), Vector3(0, 0, -.1), 42); decor(Junk.LAUNDRY, Color("#7f9bb0"), Rect2(-13.5, -11, 27, 22), -5.5, 9, 1.4)
	Make.add(self, Make.tube(R, R - .5, 1.2, 64), Make.mat(Color("#e9edf0"), .3, 0, .3), Vector3(0, -.6, 0)); Make.add(self, Make.ring(R - .25, R + .15), Make.mat(Color("#8fa3b0"), .3, 0, .6), Vector3(0, 0, 0), Vector3(1, .6, 1))
	for k in 24: var an := TAU * k / 24; for q: float in [3.0, 5.4]: Make.add(self, Make.tube(.2, .2, .02), Make.mat(Color("#7d909c")), Vector3(cos(an + q) * q, .005, sin(an + q) * q))
	Make.add(self, Make.tube(.6, .8, 3.0), Make.mat(UI.ORANGE), Vector3(0, 1.5, 0)); var foam := Junk.new(); for k in 30: foam.ball(.8 + k * 7 % 10 * .1, Color("#eef4f8"), Vector3(cos(k * 2.4) * (8.2 + k % 4 * 1.1), -4.9, sin(k * 2.4) * (8.2 + k % 4 * 1.1)))
	foam.bake(self, .3)
	for k in 2: var n := Node3D.new(); n.position.y = [.45, 2.2][k]; add_child(n); Make.add(n, Make.pill(.3, R * 2 - .3), Make.mat([Color("#ee4b3a"), Color("#f7c325")][k]), Vector3.ZERO, Vector3.ONE, Vector3(0, 0, PI / 2)); arm.append(n)
	make_figs()
func view(dt: float) -> void: show_figs(dt); for k in 2: arm[k].rotation.y = lerp_angle(arm[k].rotation.y, -S.a[k], 1 - exp(-30 * dt))
