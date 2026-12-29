extends Arena
# The rider's place in pl is the place of the vacuum. Swallowed ones come out at the back after a while, or all at once when it chokes on a sock.
const VR := 1.35; const SLOTS := 24
var plan: Array = []
var turn := -1
var who := 0
var pt := 0.0
var phase := "show"
var len_ := 15.0
var pts := {}
var belly := {}              # seat -> seconds left inside
var juice := 1.0             # what is left for sucking hard
var pull := false
var choke := 0.0
var cr: Array = []           # crumbs {p, t}
var sock: Array = []         # {p, v, by, t}
# picture
var bot_n: Node3D
var rim: MeshInstance3D
var bag: MeshInstance3D
var brush: Array = []
var wind: MeshInstance3D
var cn: MultiMeshInstance3D
var sn := []
var bat: MeshInstance3D
var tag: Label3D

func furniture() -> void: area = Rect2(-13, -7.5, 26, 15); walls = [Rect2(-7.4, -3.6, 1.1, 1.1), Rect2(-7.4, 2.4, 1.1, 1.1), Rect2(-1.9, -3.6, 1.1, 1.1), Rect2(-1.9, 2.4, 1.1, 1.1), Rect2(5.2, -1.6, 3.4, 2.4)]
func setup() -> void:
	phased = true; furniture(); var n := ids.size(); var o := ids.duplicate()
	for i in range(n - 1, 0, -1): var j := rng.randi() % (i + 1); var x: int = o[i]; o[i] = o[j]; o[j] = x
	var turns: int = [0, 0, 4, 6, 4, 5, 6, 7, 8][n]; len_ = [0, 0, 18, 14, 20, 17, 14.5, 12.5, 11][n]
	for t in turns: plan.append(o[t % n])
	for i in ids: pts[i] = 0; add_pl(i, Vector3.ZERO)
	for k in SLOTS: cr.append({"p": Vector2.ZERO, "t": 0.0}); lay(k, 0)
	next()
func lay(k: int, wait: float) -> void:
	for q in 20: cr[k].p = Vector2(rng.randf_range(-12.2, 12.2), rng.randf_range(-6.8, 6.8)); if not walls.any(func(w: Rect2) -> bool: return w.grow(.5).has_point(cr[k].p)): break
	cr[k].t = wait
func next() -> void:
	turn += 1; who = plan[turn]; phase = "show"; pt = 2.2; belly.clear(); juice = 1.0; choke = 0.0; pull = false; sock.clear(); var k := 0
	for i in ids:
		var o: Dictionary = pl[i]; o.on = true; o.v = Vector3.ZERO; o.stun = 0.0; o.safe = 0.0
		if i == who: o.p = Vector3(-11, 0, 0); o.f = PI / 2
		else: o.p = Vector3(3.5 + (k % 3) * 2.8, 0, -5.2 + (k / 3) * 5.0 + (k % 3) * .4); o.f = -PI / 2; k += 1
	for q in 3 + ids.size() / 3: sock.append({"p": Vector2(rng.randf_range(-3, 11), rng.randf_range(-6, 6)), "v": Vector2.ZERO, "by": 0, "t": 0.0})
	K = {"who": who, "turn": turn, "of": plan.size()}; limit = time + pt + len_; fx("say", [[Game.me.nm(who) + " vacuums!", Game.me.nm(who) + " saugt!"], Game.me.color(who)]); put()
static func pack2(a: Array) -> PackedByteArray:
	var b := PackedByteArray(); for v: Vector2 in a: b.append(clampi(roundi((v.x + 13.5) / 27 * 255), 0, 255)); b.append(clampi(roundi((v.y + 8) / 16 * 255), 0, 255))
	return b
static func un(b: PackedByteArray, k: int) -> Vector2: return Vector2(b[k * 2] / 255.0 * 27 - 13.5, b[k * 2 + 1] / 255.0 * 16 - 8)
func put() -> void: S = {"c": pack2(cr.map(func(x: Dictionary) -> Vector2: return x.p if x.t <= 0 else Vector2(-13.5, -8))), "k": sock.map(func(x: Dictionary) -> Vector2: return x.p), "s": pts, "b": belly.keys(), "j": [juice, pull, choke > 0]}; pack()
func gulp(i: int) -> void: belly[i] = 2.8; pl[i].on = false; pts[who] += 3; snd("pop", .5); snd("whoosh", 1.6); fx("shake", [.35]); fx("at", [pl[who].p + Vector3.UP, ["Slurp! +3", "Schlürf! +3"], UI.GOLD]); fx("burst", [pl[who].p + Vector3.UP * .6, Game.me.color(i), 16]); fx("fat", [])
func burp(i: int) -> void:
	var o: Dictionary = pl[i]; var v: Dictionary = pl[who]; belly.erase(i); o.on = true; var d := -Vector3(sin(v.f), 0, cos(v.f)).rotated(Vector3.UP, rng.randf_range(-.6, .6)); o.p = v.p + d * 1.9; push(i, d * 13 + Vector3.UP * 9, .5); o.safe = 1.8; snd("empty", .7); fx("burst", [o.p + Vector3.UP * .5, Color("#b5a08c"), 20])
func ride(dt: float) -> void:
	var o: Dictionary = pl[who]; var p := pad(who); choke = maxf(0, choke - dt); o.stun = maxf(0, o.stun - dt); var go_: bool = p.move.length() > .2 and choke <= 0 and o.stun <= 0
	pull = p.down(0) and juice > .05 and choke <= 0; juice = clampf(juice + (-.62 if pull else .3) * dt, 0, 1); if pull and fmod(time, .25) < dt: snd("buzz", 1.8)
	if go_: o.f = rotate_toward(o.f, atan2(p.move.x, p.move.y), 4.4 * dt)
	var f := Vector3(sin(o.f), 0, cos(o.f)); var top := (7.7 - belly.size() * .45 - (1.4 if pull else 0.0)) * kn("speed") + minf(1.2, time * .01)
	o.v = (o.v as Vector3).move_toward(f * top * p.move.length() if go_ else Vector3.ZERO, 15 * dt * maxf(.4, kn("fric"))); o.p += o.v * dt; o.p.y = 0; var was: Vector3 = o.p
	o.p.x = clampf(o.p.x, -13 + VR, 13 - VR); o.p.z = clampf(o.p.z, -7.5 + VR, 7.5 - VR); for w: Rect2 in walls: o.p = push_out(o.p, w, VR)
	var hit: Vector3 = o.p - was
	if hit.length() > .02:
		var n := hit.normalized(); var into: float = -(o.v as Vector3).dot(n)
		if into > 4.8: o.v += n * into * 1.5; o.stun = .35; snd("kick", .7); fx("shake", [.3]); fx("burst", [o.p - n * VR + Vector3.UP * .4, Color.WHITE, 8])
		elif into > 0: o.v += n * into
	var mouth: Vector3 = o.p + f * .9
	for i in ids:
		if i == who or not pl[i].on: continue
		var e: Dictionary = pl[i]; var d: Vector3 = e.p - o.p; d.y = 0
		if pull and d.length() < 5.6 and d.normalized().dot(f) > .72: e.p -= d.normalized() * lerpf(6.0, 2.6, d.length() / 5.6) * dt
		if d.length() < VR + rad():
			if d.normalized().dot(f) > .35 and e.safe <= 0 and choke <= 0 and e.p.y < 1.2: gulp(i)
			elif d.length() > .05: e.p += d.normalized() * (VR + rad() - d.length())
	for x in sock.duplicate():
		if x.p.distance_to(Vector2(mouth.x, mouth.z)) < 1.25 and choke <= 0:
			sock.erase(x); choke = 2.2; o.v = Vector3.ZERO; snd("glitch"); snd("wrong", .6); fx("shake", [.6]); fx("at", [o.p + Vector3.UP, ["Sock jam!", "Sockenstau!"], Color("#ff9a7a")]); fx("burst", [mouth + Vector3.UP * .5, Color("#f4efe2"), 22])
			if x.by and x.t > 0: pts[x.by] += 3; fx("at", [pl[x.by].p, "+3", UI.GOLD]); snd("coin")
			for i in belly.keys(): burp(i)
			break
	if belly.is_empty() and ids.all(func(i: int) -> bool: return i == who or not pl[i].on): pass
func tick(dt: float) -> void:
	pt -= dt
	if phase == "show":
		if pt <= 0: phase = "play"; pt = len_; snd("go", 1.2)
		put(); return
	if phase == "end":
		if pt <= 0:
			if turn + 1 >= plan.size(): over = true
			else: next(); touch()
		put(); return
	for i in belly.keys(): belly[i] -= dt; if belly[i] <= 0: burp(i)
	ride(dt)
	for i in ids:
		if i == who or not pl[i].on: continue
		var o: Dictionary = pl[i]; var p := pad(i); walk(i, p, dt, 6.5)
		if p.hit[1]: dash(i, 14, 1.8)
		if p.hit[0] and mem(i, "k", 0.0) <= time and o.stun <= 0:
			remember(i, "k", time + .5); fx("act", [i, "punch"]); snd("whoosh", 1.3); var f := Vector2(sin(o.f), cos(o.f)); var vac := Vector2(pl[who].p.x - o.p.x, pl[who].p.z - o.p.z); if vac.length() < 10 and vac.normalized().dot(f) > .75: f = vac.normalized()
			for x in sock: var d: Vector2 = x.p - Vector2(o.p.x, o.p.z); if d.length() < 1.9: x.v = f * 15; x.by = i; x.t = 2.5; snd("kick", 1.3)
			for e in ids: if e != who and e != i and pl[e].on and pl[e].safe <= 0: var d: Vector3 = pl[e].p - o.p; if d.length() < 1.7 and Vector2(d.x, d.z).normalized().dot(f) > .4: push(e, Vector3(f.x, .5, f.y) * 9, .3); snd("hit")
		for k in SLOTS: if cr[k].t <= 0 and cr[k].p.distance_to(Vector2(o.p.x, o.p.z)) < .95: lay(k, rng.randf_range(3, 7)); pts[i] += 1; snd("tick", 1.5); fx("burst", [o.p + Vector3.UP * .4, Color("#e8b86a"), 4])
	for k in SLOTS: cr[k].t -= dt
	bump_()
	for x in sock:
		x.t -= dt; x.p += x.v * dt; x.v = x.v.move_toward(Vector2.ZERO, 11 * dt); if absf(x.p.x) > 12.5: x.v.x *= -.7
		if absf(x.p.y) > 7: x.v.y *= -.7
		x.p = x.p.clamp(Vector2(-12.5, -7), Vector2(12.5, 7)); for w: Rect2 in walls: var q := push_out(Vector3(x.p.x, 0, x.p.y), w, .5); x.p = Vector2(q.x, q.z)
	if sock.size() < 3 and rng.randf() < dt * .22: sock.append({"p": Vector2(rng.randf_range(-11, 11), rng.randf_range(-6, 6)), "v": Vector2.ZERO, "by": 0, "t": 0.0}); snd("pop", 1.4)
	if pt <= 0: phase = "end"; pt = 1.4; pull = false; snd("whistle"); for i in belly.keys(): burp(i)
	put()
func bump_() -> void: var v: Dictionary = pl[who]; v.on = false; bump(); v.on = true
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return "%d" % S.s[id] if S.has("s") else ""
func bot(id: int, p: Pad, dt: float) -> void:
	p.move = Vector2.ZERO; p.press(0, false); var o: Dictionary = pl[id]
	if phase != "play" or not o.on: return
	var w: float = mem(id, "w", 0.0) - dt; remember(id, "w", w)
	if id == who:
		var prey := ids.filter(func(i: int) -> bool: return i != who and pl[i].on and pl[i].safe < .6)
		if prey.is_empty(): p.move = Vector2(-o.p.x, -o.p.z).normalized() * .6; return
		if w <= 0 or not mem(id, "e", 0) in prey: remember(id, "e", near(id, prey)); remember(id, "w", 1.6)
		var e: Dictionary = pl[mem(id, "e")]; var d: Vector3 = e.p + e.v * .3 - o.p; d.y = 0; p.move = Vector2(d.x, d.z).normalized()
		for s in sock: var q: Vector2 = s.p - Vector2(o.p.x, o.p.z); if q.length() < 2.8 and q.normalized().dot(p.move) > .6 and id % 3: p.move = p.move.rotated(.9 * signf(p.move.cross(-q) + .01))
		for r: Rect2 in walls: var q := r.get_center() - Vector2(o.p.x, o.p.z); if q.length() < 3.4 and q.normalized().dot(p.move) > .7: p.move = p.move.rotated(.8 * signf(p.move.cross(-q) + .01))
		p.press(0, d.length() < 5 and d.normalized().dot(Vector3(sin(o.f), 0, cos(o.f))) > .75 and (juice > .4 or mem(id, "p", false))); remember(id, "p", p.down(0)); return
	var v: Vector3 = o.p - pl[who].p; v.y = 0; var vf := Vector3(sin(pl[who].f), 0, cos(pl[who].f)); var danger := v.length() < (5.2 if v.normalized().dot(vf) > .3 else 2.8) and choke <= 0
	var best := {}
	for s in sock: if s.p.distance_to(Vector2(o.p.x, o.p.z)) < 3.0 and v.length() < 9: best = s
	if best and v.length() > 2.4 and choke <= 0:
		if go(id, p, Vector3(best.p.x, 0, best.p.y), 1.2) < 1.7: p.move = Vector2(-v.x, -v.z).normalized() * .4; if rng.randf() < .12: p.tap(0)
	elif danger:
		var side := Vector3(-v.z, 0, v.x).normalized() * (1 if id % 2 else -1); var g := v.normalized() + side * .7 - Vector3(o.p.x / 12, 0, o.p.z / 6.5) * 1.1; p.move = Vector2(g.x, g.z).normalized(); if v.length() < 3.2 and rng.randf() < .05: p.tap(1)
	else:
		if w <= 0 or cr[mem(id, "c", 0)].t > 0:
			var bk := 0; var bd := INF
			for k in SLOTS: if cr[k].t <= 0: var d: float = cr[k].p.distance_to(Vector2(o.p.x, o.p.z)) - cr[k].p.distance_to(Vector2(pl[who].p.x, pl[who].p.z)) * .5 + rng.randf() * 2; if d < bd: bd = d; bk = k
			remember(id, "c", bk); remember(id, "w", 2.0)
		var c: Vector2 = cr[mem(id, "c", 0)].p; go(id, p, Vector3(c.x, 0, c.y), .2)

# --- picture ---
func build() -> void:
	furniture(); Make.world(self, Color("#b5683a"), Color("#efd6a8"), knob.has("dark")); camera(Vector3(0, 21.5, 15), Vector3(0, 0, .5), 41)
	var j := Junk.new(); var ring := [Color("#8a4a2c"), Color("#c0703a"), Color("#d9a24e"), Color("#a85a34"), Color("#c98a4a"), Color("#8f5236")]
	for k in 6: j.box(Vector3(27 - k * 3.6, .3, 16 - k * 2.6), ring[k], Vector3(0, -.15 + k * .012, 0), Vector3.ZERO, .14)
	for k in 44: for s: float in [-1, 1]: j.box(Vector3(.14, .08, 1.0), Color("#ead2a0"), Vector3(k * .62 - 13.3, -.2, s * 8.4), Vector3(0, sin(k * 7.0) * .15, 0), .04)        # fringe
	j.box(Vector3(34, .6, 21), Color("#7a5236"), Vector3(0, -.75, 0), Vector3.ZERO, .2)
	for k in 4: var w: Rect2 = walls[k]; var c := Vector3(w.get_center().x, 0, w.get_center().y); j.tube(.5, .36, 3.4, Color("#5c3a26"), c + Vector3.UP * 1.7); j.tube(.52, .52, .3, Color("#c9a24a"), c + Vector3.UP * .15)
	j.box(Vector3(6.8, .5, .5), Color("#5c3a26"), Vector3(-4.1, 3.3, -3.05), Vector3.ZERO, .1); j.box(Vector3(.5, .5, 6.2), Color("#5c3a26"), Vector3(-6.85, 3.3, 0), Vector3.ZERO, .1); j.box(Vector3(.5, .5, 6.2), Color("#5c3a26"), Vector3(-1.35, 3.3, 0), Vector3.ZERO, .1)      # a chair without its seat, so that nobody hides under it
	var w5: Rect2 = walls[4]; var c5 := Vector3(w5.get_center().x, 0, w5.get_center().y); j.box(Vector3(3.4, 1.3, 2.4), Color("#3f7f78"), c5 + Vector3.UP * .65, Vector3.ZERO, .45); j.box(Vector3(2.9, .3, 1.9), Color("#5a9a90"), c5 + Vector3.UP * 1.3, Vector3.ZERO, .14); for k in 4: j.ball(.12, Color("#d9a24e"), c5 + Vector3([-.8, .8, -.8, .8][k], 1.45, [-.45, -.45, .45, .45][k]), Vector3(1, .5, 1))       # footstool
	for k in 3: j.box(Vector3(8.4, 2.6, 3.0), Color("#8f6f3a") if k % 2 else Color("#a5803f"), Vector3((k - 1) * 8.6, .2, -11.4), Vector3.ZERO, .7); j.box(Vector3(7.4, 1.4, .3), Color("#c9a24e"), Vector3((k - 1) * 8.6, .9, -9.9), Vector3.ZERO, .14)             # sofa
	for s: float in [-1, 1]: j.box(Vector3(2.0, .5, 4.4), Color("#4a7fc0"), Vector3(17.4 + s * 1.3, -.3, 3.6 - s * .5), Vector3(0, .15 * s, 0), .24); j.box(Vector3(2.0, 1.1, 2.0), Color("#5f93d0"), Vector3(17.4 + s * 1.3, 0, 4.6 - s * .5), Vector3(0, .15 * s, 0), .45)         # slippers
	j.box(Vector3(1.6, .5, 4.6), Color("#33302f"), Vector3(-17, -.3, 2.6), Vector3(0, .4, 0), .2); for k in 8: j.ball(.2, Junk.COL[k % 7], Vector3(-17, .0, 2.6) + Vector3((k % 2) * .6 - .3, 0, (k / 2) * .7 - 1.2).rotated(Vector3.UP, .4), Vector3(1, .5, 1))         # remote control
	j.thing("can", Vector3(-17.2, -.5, -5.6), 0, 1.3, 1); j.thing("mug", Vector3(17.2, -.5, -4.8), .6, 1.3, 2); j.bake(self, .8); make_figs()
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = Make.round_box(Vector3(.46, .34, .4), .12); mm.instance_count = SLOTS; cn = MultiMeshInstance3D.new(); cn.multimesh = mm; cn.material_override = Make.mat(Color("#f2d79a"), .8, .15); add_child(cn)
	bot_n = Node3D.new(); add_child(bot_n); Make.add(bot_n, Make.tube(1.28, 1.38, .5, 48), Make.mat(Color("#4d4b55"), .25), Vector3(0, .4, 0)); Make.add(bot_n, Make.tube(1.15, 1.25, .1, 48), Make.mat(Color("#77747f"), .2), Vector3(0, .68, 0)); rim = Make.add(bot_n, Make.ring(1.18, 1.42), Make.mat(Color.WHITE, .3, .4), Vector3(0, .45, 0), Vector3(1, 1.3, 1))
	Make.box(bot_n, Vector3(1.7, .3, .7), Color("#1f1a1c"), Vector3(0, .26, 1.08), .1); for k in 6: Make.add(bot_n, Make.tube(.11, .02, .26, 8), Make.mat(Color("#f4efe2")), Vector3((k - 2.5) * .28, .36, 1.36))
	for s: float in [-1, 1]: Make.add(bot_n, Make.ball(.24), Make.mat(Color.WHITE, .2), Vector3(s * .5, .78, .82), Vector3(1, 1, .8)); Make.add(bot_n, Make.ball(.11), Make.mat(Color("#d8301f"), .2, .8), Vector3(s * .46, .82, 1.0)); Make.box(bot_n, Vector3(.55, .1, .12), Color("#1f1a1c"), Vector3(s * .5, 1.0, .88), .03).rotation.z = s * .4; var b := Node3D.new(); b.position = Vector3(s * 1.05, .12, .95); bot_n.add_child(b); for k in 3: Make.box(b, Vector3(1.0, .05, .09), Color("#e8c04a"), Vector3.ZERO, .02).rotation.y = k * 1.05
	for q in bot_n.get_children(): if q.get_child_count() == 3: brush.append(q)
	bag = Make.add(bot_n, Make.ball(.7), Make.mat(Color("#c9b08c"), .9), Vector3(0, .7, -1.1), Vector3(.8, .7, .7)); wind = Make.add(bot_n, Make.tube(.8, 2.4, 4.4, 24), Make.mat(Color(.85, .95, 1, .28), .9, .3), Vector3(0, .6, 3.5), Vector3(1, 1, .3), Vector3(-PI / 2, 0, 0))
	bat = Make.box(bot_n, Vector3(1.6, .14, .14), Color("#7ed05a"), Vector3(0, .8, -.55), .05)
	for k in 6: var s := Node3D.new(); add_child(s); var c: Color = Junk.COL[k % 7]; Make.add(s, Make.pill(.3, 1.3), Make.mat(Color("#f4efe2"), .95), Vector3(0, .3, 0), Vector3.ONE, Vector3(PI / 2, 0, 0)); Make.add(s, Make.pill(.29, .95), Make.mat(c, .95), Vector3(.3, .3, .55), Vector3.ONE, Vector3(0, 0, PI / 2)); Make.add(s, Make.tube(.32, .32, .2), Make.mat(c, .95), Vector3(0, .3, -.35), Vector3.ONE, Vector3(PI / 2, 0, 0)); sn.append(s)
	tag = Make.label(self, "", Vector3(0, 1.6, -9.4), 76, UI.CREAM)
func on_key(_n: String) -> void:
	if not K.has("who") or not rim: return
	rim.material_override = Make.mat(Game.me.color(K.who), .3, .5); tag.text = L.t("Turn %d of %d", "Runde %d von %d") % [K.turn + 1, K.of]; if S.has("p"): bot_n.position = S.p[K.who][0]
func view(dt: float) -> void:
	show_figs(dt); if not S.has("c"): return
	var k := 1 - exp(-22 * dt); var a: Array = S.p[K.who]; bot_n.position = a[0] if bot_n.position.distance_to(a[0]) > 4 else bot_n.position.lerp(a[0] + a[3] * .03, k); bot_n.rotation.y = lerp_angle(bot_n.rotation.y, a[1], k); var bad: bool = S.j[2]; bot_n.position.y = absf(sin(time * 45)) * (.18 if bad else .03)
	bot_n.rotation.z = sin(time * 38) * .12 if bad else 0.0; var f: Fig = figs[K.who]; f.position = bot_n.position + Vector3.UP * .72; f.rotation.y = bot_n.rotation.y; f.vel = Vector3.ZERO; f.air = false; f.mood = "stun" if bad else "sit"
	var n: int = S.b.size(); bag.scale = bag.scale.lerp(Vector3(.8, .7, .7) * (1 + n * .42 + sin(time * 13) * .05 * mini(n, 1)), 1 - exp(-8 * dt)); bag.position.z = -1.0 - n * .12; for b in brush: b.rotation.y += dt * 16
	wind.visible = S.j[1]; wind.scale = Vector3(1 + sin(time * 30) * .06, 1, .3); bat.scale.x = maxf(.03, S.j[0]); bat.material_override = Make.mat(Color("#7ed05a") if S.j[0] > .3 else Color("#ee4b3a"), .4, .6)
	for q in SLOTS: var v := un(S.c, q); cn.multimesh.set_instance_transform(q, Transform3D(Basis(Vector3.UP, q * 1.9).scaled(Vector3.ONE * (1.0 + sin(time * 4 + q) * .08)), Vector3(v.x, .2, v.y) if v.x > -13.3 else Vector3(0, -9, 0)))
	for q in sn.size(): sn[q].visible = q < S.k.size(); if sn[q].visible: var to := Vector3(S.k[q].x, 0, S.k[q].y); var d: Vector3 = to - sn[q].position; sn[q].position = to if d.length() > 4 else sn[q].position.lerp(to, k); sn[q].rotation.y += d.length() * 1.6
func on_fx(n: String, a: Array) -> void: super(n, a); if n == "fat": bot_n.scale = Vector3(1.25, .8, 1.25); create_tween().tween_property(bot_n, "scale", Vector3.ONE, .45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
