extends Arena
var who: Array = []                # per package [holder, fuse, hold, beep]
var lost := {}
var held := {}
var pack_n: Array = []
func setup() -> void:
	for i in ids: lost[i] = 0; held[i] = 0.0
	area = Rect2(-11, -7.5, 22, 15); walls = [Rect2(-6, -3.5, 2.4, 2.4), Rect2(3.6, 1.1, 2.4, 2.4), Rect2(3.6, -3.5, 2.4, 2.4), Rect2(-6, 1.1, 2.4, 2.4)]
	circle_spawn(6); var a := ids.duplicate(); a.shuffle(); K = {"n": 2 if ids.size() > 5 else 1}
	for k in K.n: who.append([0, 10.0 + k * 4, 0.0, 0.0]); give(k, a[k])
	put()
func put() -> void: S = {"w": who.map(func(w: Array) -> Array: return [w[0], w[1]]), "l": lost}; pack()
func has(i: int) -> bool: return who.any(func(w: Array) -> bool: return w[0] == i)
func give(k: int, i: int) -> void:
	var old: int = who[k][0]; who[k][0] = i; who[k][2] = .35; pl[i].carry = true
	if old: pl[old].carry = has(old); pl[old].safe = .7
func tick(dt: float) -> void:
	for i in ids:
		walk(i, pad(i), dt, 7.7 if has(i) else 6.8)
		if pad(i).hit[0]: dash(i, 13)
	for k in who.size():
		var w: Array = who[k]; w[1] -= dt; w[2] -= dt; w[3] -= dt; held[w[0]] += dt
		if w[3] <= 0: w[3] = clampf(w[1] * .09, .09, 1.0); snd("beep", 1.0 + maxf(0, 3 - w[1]) * .2 + k * .12)
		if w[2] <= 0: for i in ids: if not has(i) and pl[i].safe <= 0 and pl[i].p.distance_to(pl[w[0]].p) < rad() * 2 + .35: fx("act", [w[0], "punch"]); fx("burst", [pl[i].p + Vector3.UP * 2, UI.GOLD, 8]); give(k, i); snd("pop"); break
		if w[1] <= 0:
			var h: int = w[0]; fx("boom", [pl[h].p + Vector3.UP, 3.0]); fx("wave", [pl[h].p, 5.0, UI.ORANGE]); fx("shake", [.8]); lost[h] += 1; fx("at", [pl[h].p, "✹", Game.me.color(h).lightened(.3)])
			for i in ids: var d: Vector3 = pl[i].p - pl[h].p; if d.length() < 5: push(i, (d.normalized() if i != h else Vector3.ZERO) * 12 + Vector3.UP * 12, 1.0)
			var a := ids.filter(func(i: int) -> bool: return not has(i)); if a.is_empty(): a = [h]
			a.sort_custom(func(x: int, y: int) -> bool: return lost[x] * 100 + held[x] < lost[y] * 100 + held[y]); give(k, a[0]); w[2] = 1.2; var u := clampf(time / limit, 0, 1); w[1] = rng.randf_range(lerpf(8, 4, u), lerpf(11.5, 6.5, u))
	bump(); put()
func rank() -> Array: return rank_by(func(i: int) -> int: return -lost[i] * 10000 - int(held[i]))
func chip(id: int) -> String: return "✹ %d" % S.get("l", {}).get(id, 0)
func bot(id: int, p: Pad, _dt: float) -> void:
	if has(id):
		var c := ids.filter(func(i: int) -> bool: return not has(i) and pl[i].safe <= 0); if c: var e := near(id, c); var d := go(id, p, pl[e].p + pl[e].v * .25, 0); if d < 4 and rng.randf() < .04: p.tap(0)
		return
	var d := Vector3.ONE * 99; for w in who: var q: Vector3 = pl[id].p - pl[w[0]].p; if q.length() < d.length(): d = q
	if d.length() < 6:
		var g: Vector3 = d.normalized() * 1.2 - pl[id].p.normalized() * clampf(pl[id].p.length() / 8, 0, 1.3) + Vector3(sin(time * 2 + id), 0, cos(time * 1.7 + id)) * .5; p.move = Vector2(g.x, g.z).normalized(); if d.length() < 2.4 and rng.randf() < .06: p.tap(0)
	else: p.move = Vector2(sin(time * .9 + id * 2), cos(time * .7 + id)) * .5
func build() -> void:
	Make.world(self, Color("#4db1b8"), Color("#cdeee0"), knob.has("dark")); camera(Vector3(0, 21, 14), Vector3(0, 0, .8), 38); board(Vector3(23, 1, 16), Color("#e2cc9c"), Color("#1f8a83"))
	decor(Junk.DESK, Color("#a8714a"), Rect2(-11.5, -8, 23, 16), -1.3, 4)
	for x in [-4.8, 4.8]: for z in [-2.3, 2.3]: var b := Make.box(self, Vector3(2.4, 1.0, 2.4), Color("#c98d53"), Vector3(x, .5, z), .1, .85); Make.box(b, Vector3(2.45, .06, .5), Color("#efd9a5"), Vector3(0, .5, 0), .02); Make.box(b, Vector3(.8, .03, .5), Color("#f6efe0"), Vector3(-.6, .5, .8), .01)
	make_figs()
	for k in K.n: var q := Node3D.new(); add_child(q); Make.box(q, Vector3.ONE * 1.15, [Color("#c8432c"), Color("#5a4bb0")][k], Vector3.ZERO, .12); Make.box(q, Vector3(1.19, .22, 1.19), UI.GOLD, Vector3.ZERO, .03); Make.box(q, Vector3(.22, 1.19, 1.19), UI.GOLD, Vector3.ZERO, .03); var l := Make.add(q, Make.ball(.2), Make.mat(Color("#ffdd55"), .3, 3), Vector3(0, .72, 0)); l.name = "l"; var r := Make.add(self, Make.ring(.95, 1.25), Make.mat(Color("#ff4a2a"), .3, 1.4), Vector3.ZERO); q.set_meta("r", r); pack_n.append(q)
func view(dt: float) -> void:
	show_figs(dt)
	for k in pack_n.size():
		var w: Array = S.w[k]; var q: Node3D = pack_n[k]; var f: Fig = figs[w[0]]; q.position = q.position.lerp(f.position + Vector3.UP * 2.7 * kn("size"), 1 - exp(-22 * dt)); var u := clampf(1 - w[1] / 6.0, 0, 1); q.scale = Vector3.ONE * (1 + u * .4 * absf(sin(time * (6 + u * 26)))); q.rotation.y += dt * (1 + u * 4); q.get_node("l").visible = fmod(time, .5 - u * .38) < .1 + (1 - u) * .15
		var r: Node3D = q.get_meta("r"); r.position = f.position * Vector3(1, 0, 1) + Vector3.UP * .07; r.scale = Vector3(1, .4, 1) * (1 + .15 * sin(time * 8)) * kn("size")
