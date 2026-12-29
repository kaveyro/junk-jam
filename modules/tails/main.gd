extends Arena
var has := {}
var pts := {}
var sock := {}
var twice := false
func setup() -> void:
	area = Rect2(-12, -7.5, 24, 15); walls = [Rect2(-6.5, -3.5, 2, 2), Rect2(4.5, 1.5, 2, 2), Rect2(-1, -1, 2, 2), Rect2(4.5, -4.5, 3, 1.5), Rect2(-7.5, 3, 3, 1.5)]; circle_spawn(6); var a := ids.duplicate()
	for i in ids: pts[i] = 0.0; has[i] = false
	for k in maxi(1, ids.size() / 2): has[a.pop_at(rng.randi() % a.size())] = true
	S = {"h": has, "s": pts}; pack()
func tick(dt: float) -> void:
	if not twice and time > limit - 20: twice = true; fx("say", [["Golden socks: double!", "Goldene Socken: doppelt!"], UI.GOLD]); snd("gong")
	for i in ids:
		var o: Dictionary = pl[i]; walk(i, pad(i), dt, 6.7 if has[i] else 7.3); if has[i]: pts[i] += dt * (2 if twice else 1)
		if pad(i).hit[1]: dash(i, 14, 2.2)
		if pad(i).hit[0] and not has[i] and o.cd <= .0 or not has[i] and o.dash > 0:
			var got := false
			for e in ids: if has[e] and pl[e].safe <= 0 and pl[e].p.distance_to(o.p) < 1.75 * kn("size") and not got: got = true; has[e] = false; has[i] = true; o.safe = 1.0; pl[e].stun = .35; pl[e].cd = 0.0; snd("pop"); fx("act", [e, "hurt"]); fx("wave", [o.p, 1.8, Game.me.color(i)]); fx("burst", [pl[e].p + Vector3.UP * .5, Game.me.color(e), 10])
			if pad(i).hit[0]: fx("act", [i, "punch"]); if not got: o.cd = .35; snd("whoosh")
	bump(); S.h = has; S.g = twice; S.s = pts; pack()
func rank() -> Array: return rank_by(func(i: int) -> int: return int(pts[i] * 10))
func chip(id: int) -> String: return "%d" % int(S.s[id]) if S.has("s") else ""
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]
	if has[id]:
		var away := Vector3.ZERO; for e in ids: if not has[e]: var d: Vector3 = o.p - pl[e].p; away += d.normalized() / maxf(.5, d.length())
		away += Vector3(-o.p.x / 12, 0, -o.p.z / 7) * .55; var side := Vector3(-away.z, 0, away.x) * sin(time * 1.3 + id) * .5; p.move = Vector2(away.x + side.x, away.z + side.z).normalized(); if rng.randf() < .012: p.tap(1)
		return
	var b := 0; var bd := INF
	for e in ids: if has[e]: var d: float = pl[e].p.distance_to(o.p); if d < bd: bd = d; b = e
	if b: go(id, p, pl[b].p + pl[b].v * .25, .2)
	if bd < 1.6 and rng.randf() < .12: p.tap(0)
	elif bd < 4 and rng.randf() < .01: p.tap(1)
func build() -> void:
	Make.world(self, Color("#c96a8a"), Color("#fbe6d2"), knob.has("dark")); camera(Vector3(0, 21, 14.5), Vector3(0, 0, .1), 40); decor(Junk.LAUNDRY, Color("#a07080"), area, -1.3, 11); board(Vector3(24, 1, 15), Color("#dcc09c"), Color("#8a4e2b"))
	var c := [Color("#ee6b4b"), Color("#1f8a83"), Color("#f2b134"), Color("#7a5ac0"), Color("#4a8ad0")]; walls = [Rect2(-6.5, -3.5, 2, 2), Rect2(4.5, 1.5, 2, 2), Rect2(-1, -1, 2, 2), Rect2(4.5, -4.5, 3, 1.5), Rect2(-7.5, 3, 3, 1.5)]
	for k in walls.size(): var w: Rect2 = walls[k]; Make.box(self, Vector3(w.size.x, 1.2, w.size.y), c[k], Vector3(w.get_center().x, .6, w.get_center().y), .3)
	make_figs()
	for i in ids: var n := Node3D.new(); n.position = Vector3(0, .75, -.45); figs[i].add_child(n); n.scale = Vector3.ONE * 1.25; var gl := Make.add(n, Make.ball(.3), Make.mat(UI.GOLD, .3, 1.6), Vector3(0, -.62, -1.75)); gl.name = "g"; for k in 5: Make.add(n, Make.pill(.15, .5), Make.mat(Color.WHITE if k % 2 else Color("#ee4b3a")), Vector3(0, -k * .1, -k * .3), Vector3.ONE, Vector3(1.25, 0, 0)); Make.add(n, Make.pill(.17, .55), Make.mat(Color("#ee4b3a")), Vector3(0, -.62, -1.4)); sock[i] = n
func view(dt: float) -> void: show_figs(dt); for i in ids: sock[i].visible = S.h[i]; sock[i].get_node("g").visible = S.get("g", false); sock[i].rotation.y = sin(time * 9 + i) * .35
