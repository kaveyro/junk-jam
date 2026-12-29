extends Cars
# Item race on a big worktop with a camera that follows the pack. Track points are one metre apart, prog = metres driven.
const TR := [[Vector2(-28, 12), Vector2(-14, 16), Vector2(0, 12), Vector2(12, 16), Vector2(27, 15), Vector2(32, 3), Vector2(22, -5), Vector2(11, 0), Vector2(3, -6), Vector2(8, -15), Vector2(-4, -18), Vector2(-14, -12), Vector2(-10, -1), Vector2(-19, 2), Vector2(-26, -7), Vector2(-34, 1)],
	[Vector2(-30, 14), Vector2(-10, 16), Vector2(10, 14), Vector2(28, 14), Vector2(33, 2), Vector2(20, -2), Vector2(8, 4), Vector2(-6, 4), Vector2(-15, -3), Vector2(-5, -8), Vector2(10, -7), Vector2(24, -11), Vector2(12, -18), Vector2(-12, -18), Vector2(-28, -14), Vector2(-34, 0)]]
const LAPS := 3; const HALF := 3.3; const GAP := 4.0; const RAMP := 4.5
const ITEMS := {"chili": ["Chili", "Chili"], "butter": ["Butter", "Butter"], "pepper": ["Pepper", "Pfeffer"], "egg": ["Egg", "Ei"], "toast": ["Toaster", "Toaster"], "lid": ["Lid", "Deckel"], "spoon": ["Spoon", "Löffel"]}
var cv := PackedVector2Array(); var L_ := 0
var prog := {}; var item := {}; var shield := {}; var hot := {}
var tins := []; var pads := []; var drop := []; var eggs := []; var lemon := []
var jump_at := 0
var done := []; var n := 0; var tv := 0.0
var tn := []; var dn := {}; var en := {}; var ln := []; var icon := {}; var ring_ := {}; var place := {}

func curve() -> void:
	var a: Array = TR[K.t]; var c := Curve2D.new(); c.bake_interval = .25
	for i in a.size() + 1: for k in (12 if i < a.size() else 1): c.add_point((a[i % a.size()] as Vector2).cubic_interpolate(a[(i + 1) % a.size()], a[(i - 1 + a.size()) % a.size()], a[(i + 2) % a.size()], k / 12.0))
	cv = spread_out(c)
	for k in 45:                                              # soft bends, the road is wide
		var b := cv.duplicate()
		for i in b.size(): cv[i] = (b[i - 1] + b[i] * 2 + b[(i + 1) % b.size()]) / 4
	c = Curve2D.new(); c.bake_interval = .25
	for q in cv: c.add_point(q)
	c.add_point(cv[0]); cv = spread_out(c); L_ = cv.size()
	jump_at = int(L_ * [.47, .855][K.t]); pads.clear(); tins.clear(); lemon.clear()
	for f: float in [.13, .36, .66]: pads.append([int(L_ * f), [-1.6, 1.6, 0.0][int(f * 10) % 3]])
	for f: float in [.22, .55, .8]: for s: float in [-2.1, -.7, .7, 2.1]: tins.append([int(L_ * f), s])
	for f: float in [.3, .73]: lemon.append(int(L_ * f))
func spread_out(c: Curve2D) -> PackedVector2Array:
	var a := PackedVector2Array(); var l := c.get_baked_length(); for i in int(l): a.append(c.sample_baked(l * i / int(l)))
	return a
func at(i: float, side := 0.0, y := 0.0) -> Vector3: var a := cv[posmod(int(floor(i)), L_)].lerp(cv[posmod(int(floor(i)) + 1, L_)], i - floor(i)); var d := dir(i).orthogonal() * side; return Vector3(a.x + d.x, y, a.y + d.y)
func dir(i: float) -> Vector2: return (cv[posmod(int(i) + 1, L_)] - cv[posmod(int(i) - 1, L_)]).normalized()
func setup() -> void:
	K = {"t": rng.randi() % TR.size()}; curve(); area = Rect2(-41, -25, 82, 50); tin_wait.resize(tins.size()); tin_wait.fill(0.0)
	for k in ids.size(): var i := ids[k] as int; var g := -4 - (k / 2) * 3 - k % 2; var d := dir(g); add_pl(i, at(g, 1.5 if k % 2 else -1.5), atan2(d.x, d.y)); prog[i] = float(g); item[i] = ""; shield[i] = 0.0; hot[i] = 0.0; place[i] = k + 1
	snap()
var tin_wait := []
func seg(p: Vector3, i: int) -> Vector2: var d := dir(i); var q := Vector2(p.x, p.z) - cv[posmod(i, L_)]; return Vector2(q.dot(d), q.dot(d.orthogonal()))       # metres along and beside the track, seen from point i
func floor_at(p: Vector3) -> float:
	var s := seg(p, jump_at)
	if absf(s.y) > HALF + .8 or s.x < -RAMP or s.x > GAP: return 0.0
	return -INF if s.x > 0 else 1.3 * (s.x + RAMP) / RAMP
func nearest(p: Vector3, around: float) -> float:
	var b := around; var bd := INF
	for k in range(-10, 11): var d := cv[posmod(int(around) + k, L_)].distance_squared_to(Vector2(p.x, p.z)); if d < bd: bd = d; b = floorf(around) + k
	return b + clampf(seg(p, int(b)).x, -.5, .5)
func lemon_side(k: int, t: float) -> float: return sin(t * 1.3 + k * 2.0) * (HALF + 1.5)

func tick(dt: float) -> void:
	var lead: float = prog.values().max(); var order := ids.duplicate(); order.sort_custom(func(x: int, y: int) -> bool: return prog[x] > prog[y])
	for i in ids: if not i in done: place[i] = order.find(i) + 1
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); var fin: bool = i in done
		if fin: p = Pad.new(); steer(i, p, 7, 0)
		hot[i] = maxf(0, hot[i] - dt); shield[i] = maxf(0, shield[i] - dt)
		var g := nearest(o.p, prog[i]); if absf(g - prog[i]) < 9: prog[i] = g
		var s := seg(o.p, int(g)); var off := absf(s.y) > HALF + .3; var was: float = o.p.y; var before := seg(o.p, jump_at).x
		if hot[i] > 0: var d := Vector3(sin(o.f), 0, cos(o.f)); o.v += d * 45 * dt; o.fuel = 1.0
		drive(i, p, dt, (13.5 if not off or hot[i] > 0 else 7.0) * (.6 if fin else 1.0) * (1 + .0035 * clampf(lead - g, 0, 70)), 28, 5.2, 5.0)
		var now := seg(o.p, jump_at)
		if before <= 0 and now.x > 0 and was > .7 and absf(now.y) < HALF + .8: o.v.y = 9.0 * sqrt(kn("grav")) + 1; o.air = true; snd("jump", .7); var h := Vector2(o.v.x, o.v.z); if h.length() < 11: h = h.normalized() * 11; o.v.x = h.x; o.v.z = h.y
		if o.p.y < -1.2: snd("splash"); fx("burst", [o.p + Vector3.UP * 1.5, Color("#8fd0e6"), 26]); home(i, jump_at + GAP + 4)
		if absf(s.y) > 9 or g < lead - 52 and not fin: 
			if g < lead - 52: fx("at", [o.p, ["Taxi!", "Taxi!"], Game.me.color(i)]); snd("boost"); home(i, lead - 34)
			else: home(i, g)
		if prog[i] >= L_ * LAPS and not fin: done.append(i); place[i] = done.size(); item[i] = ""; snd("right"); fx("say", ["%d. %s" % [done.size(), Game.me.nm(i)], Game.me.color(i)]); fx("burst", [o.p + Vector3.UP * 2, Game.me.color(i), 30])
		for q in pads: if not o.air and at(q[0], q[1]).distance_to(o.p) < 1.6 and time > o.get("pad", 0.0): o["pad"] = time + 1; var d := dir(q[0]); o.v = Vector3(d.x, 0, d.y) * 21; o.f = atan2(d.x, d.y); snd("boost"); fx("burst", [o.p, UI.GOLD, 10])
		for k in tins.size(): if tin_wait[k] <= 0 and at(tins[k][0], tins[k][1]).distance_to(o.p) < 1.45 and not fin:
			tin_wait[k] = 4.0; snd("coin"); fx("burst", [at(tins[k][0], tins[k][1], .8), Color("#c9c5bd"), 8]); if item[i] == "": item[i] = luck(i)
		for k in lemon.size(): var q := at(lemon[k], lemon_side(k, time)); if q.distance_to(o.p) < 1.9 and o.p.y < 1.5 and o.safe <= 0: var d: Vector3 = (o.p - q).normalized(); o.v = d * 11 + Vector3.UP * 5; o.stun = .35; o.safe = .6; snd("kick", .7); fx("shake", [.2])
		if p.hit[1] and item[i] != "" and not fin and o.stun <= 0: use(i); item[i] = ""
	for k in tins.size(): tin_wait[k] = maxf(0, tin_wait[k] - dt)
	for x in drop.duplicate():
		x[3] -= dt
		if x[3] <= 0: drop.erase(x); continue
		for i in ids:
			var o: Dictionary = pl[i]; var d: float = o.p.distance_to(x[1])
			if x[2] == i and x[3] > x[5] - 1.0 or o.safe > 0: continue
			if x[0] == "butter" and d < 1.4: drop.erase(x); hurt(i, x[2]); snd("splash", 1.4); break
			if x[0] == "pepper" and d < 2.9:
				if fmod(time + i, .5) < dt: o.v = o.v.rotated(Vector3.UP, rng.randf_range(-1.1, 1.1)) * .8 + Vector3.UP * 3; o.f += rng.randf_range(-.9, .9); fx("sneeze", [i])
	for e in eggs.duplicate():
		e[1] += (24.0 * kn("speed")) * dt; e[3] += dt; e[4] = lerpf(e[4], 0, dt * 1.5); var q := at(e[1], e[4]); var hit := false
		for i in ids: if i != e[2] and pl[i].safe <= 0 and pl[i].p.distance_to(q) < 1.7: hurt(i, e[2]); hit = true; fx("splat", [i]); break
		if hit or e[3] > 3.5: eggs.erase(e); fx("burst", [q + Vector3.UP * .6, Color("#f0b428") if hit else Color.WHITE, 16])
	crash(.9)
	for i in ids: if hot[i] > 0 and pl[i].has("byt") and is_equal_approx(pl[i].byt, time) and pl[pl[i].by].safe <= 0: hurt(pl[i].by, i)
	snap()
	if done.size() >= maxi(1, ids.size() - 1): over = true
func home(i: int, g: float) -> void: var o: Dictionary = pl[i]; var s := seg(at(g), jump_at).x; if s > -6 and s < GAP + 1: g += 9; prog[i] = g; var d := dir(g); o.p = at(g, 0, 4); o.v = Vector3(d.x, 0, d.y) * 5; o.f = atan2(d.x, d.y); o.stun = 0.0; o.safe = 1.2
func luck(i: int) -> String:                                  # the further back, the better
	var u: float = (place[i] - 1.0) / maxf(1, ids.size() - 1); var bag := ["butter", "butter", "pepper", "lid"] if u < .25 else ["egg", "egg", "pepper", "butter", "toast", "lid", "chili"] if u < .7 else ["chili", "chili", "egg", "toast", "spoon", "spoon"]
	return bag[rng.randi() % bag.size()]
func use(i: int) -> void:
	var o: Dictionary = pl[i]; var d := Vector3(sin(o.f), 0, cos(o.f)); n += 1
	match item[i]:
		"chili": hot[i] = 1.7; snd("boost"); fx("at", [o.p, ["HOT!", "SCHARF!"], Color("#ff5a3a")])
		"butter": drop.append(["butter", (o.p - d * 2.2) * Vector3(1, 0, 1), i, 25.0, n, 25.0]); snd("pop", .8)
		"pepper": drop.append(["pepper", (o.p - d * 3) * Vector3(1, 0, 1), i, 6.0, n, 6.0]); snd("whoosh", .6)
		"egg": eggs.append([n, prog[i] + 2.0, i, 0.0, seg(o.p, int(prog[i])).y]); snd("whoosh", 1.3)
		"lid": shield[i] = 8.0; snd("ding", .8)
		"spoon": var g: float = prog[i] + 26; o.safe = 1.4; home(i, g); snd("jump", .6); fx("at", [o.p, ["Whee!", "Huiii!"], Game.me.color(i)])
		"toast":
			fx("ring", [o.p]); snd("boom", 1.4); fx("shake", [.4])
			for e in ids: if e != i and pl[e].p.distance_to(o.p) < 8: hurt(e, i)
func hurt(i: int, by: int) -> void:
	var o: Dictionary = pl[i]
	if o.safe > 0 or i in done: return
	if shield[i] > 0: shield[i] = 0.0; o.safe = .8; snd("ding", 1.3); fx("burst", [o.p + Vector3.UP, Color("#c9c5bd"), 14]); return
	o.stun = 1.0; o.v = o.v * .25 + Vector3.UP * 8; o.safe = 1.9; hot[i] = 0.0; snd("wrong"); fx("burst", [o.p + Vector3.UP, Color.WHITE, 14]); fx("spin", [i])
	if by != i: fx("at", [pl[by].p, ["Got you!", "Erwischt!"], Game.me.color(by)])
func snap() -> void:
	var g := {}; for i in ids: g[i] = int(prog[i])
	S = {"b": tin_wait.map(func(x: float) -> bool: return x <= 0), "o": drop.map(func(x: Array) -> Array: return [x[4], x[0], x[1]]), "e": eggs.map(func(e: Array) -> Array: return [e[0], at(e[1], e[4])]), "i": item.duplicate(), "g": g, "d": done, "h": ids.map(func(i: int) -> int: return int(shield[i] > 0) + 2 * int(hot[i] > 0)), "q": place.duplicate()}; pack()
func rank() -> Array: var r := done.map(func(i: int) -> Array: return [i]); var a := ids.filter(func(i: int) -> bool: return not i in done); a.sort_custom(func(x: int, y: int) -> bool: return prog[x] > prog[y]); return r + a.map(func(i: int) -> Array: return [i])
func chip(id: int) -> String: return "" if not S.has("g") else "%d." % S.q[id] if id in S.d else "%d/%d %s" % [clampi(S.g[id] / maxi(1, L_) + 1, 1, LAPS), LAPS, L.p(ITEMS.get(S.i[id], [""]))]

func steer(id: int, p: Pad, ahead: float, side: float) -> void: var t := at(prog[id] + ahead, side); var o: Vector3 = pl[id].p; p.move = Vector2(t.x - o.x, t.z - o.z).normalized()
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]; var g: float = prog[id]; var side: float = clampf(sin(id * 2.4 + g * .02) * 1.7, -2, 2); var bend := absf(dir(g + 2).angle_to(dir(g + 13)))
	for q in pads: var u := fposmod(q[0] - g, L_); if u < 14: side = q[1]
	if item[id] == "": for k in tins.size(): if tin_wait[k] <= 0 and k % 4 == id % 4: var u := fposmod(tins[k][0] - g, L_); if u < 12: side = tins[k][1]
	for x in drop: var u := seg(x[1], int(g)); if u.x > 0 and u.x < 11 and absf(u.y - side) < 1.8 and id % 4: side = u.y + (2.4 if u.y < 0 else -2.4)
	for k in lemon.size(): var u := fposmod(lemon[k] - g, L_); if u < 13: var y := lemon_side(k, time + u / 13); if absf(y - side) < 2.4: side = clampf(y + (3 if y < 0 else -3), -2.8, 2.8)
	var j := fposmod(jump_at - g, L_); if j < 12: side = clampf(side, -1, 1)
	steer(id, p, 5.5 + id % 3, side); p.press(0, bend < .6 and o.get("fuel", 1.0) > (.12 if p.down(0) else .6) or j < 5)
	if item[id] == "": return
	var near_ := ids.any(func(e: int) -> bool: return e != id and pl[e].p.distance_to(o.p) < 6); var behind := ids.any(func(e: int) -> bool: return prog[e] < g - 2 and prog[e] > g - 14)
	var good: bool = {"chili": bend < .5, "butter": behind, "pepper": behind, "egg": place[id] > 1, "toast": near_, "lid": rng.randf() < .01, "spoon": true}[item[id]]
	if rng.randf() < (.03 if good else .001): p.tap(1)

# ---------------------------------------------------------------- picture
func ribbon(w0: float, w1: float, y: float, m: Material, every := 1) -> void:          # a band along the track from side w0 to side w1
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in L_:
		if every > 1 and (i / every) % 2: continue
		var q := [at(i, w0, y), at(i, w1, y), at(i + 1, w1, y), at(i + 1, w0, y)]
		for k: int in [0, 1, 2, 0, 2, 3]: st.set_normal(Vector3.UP); st.add_vertex(q[k])
	var mm := m.duplicate() as StandardMaterial3D; mm.cull_mode = BaseMaterial3D.CULL_DISABLED; mm.rim_enabled = false; Make.add(self, st.commit(), mm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func build() -> void:
	curve(); Make.world(self, Color("#7a5a3a"), Color("#f0d9b0"), knob.has("dark")); camera(Vector3(0, 26, 19), Vector3(0, 0, 0), 40)
	Make.add(self, Make.round_box(Vector3(90, 1, 58), .3), Course.pattern("check", Color("#3f8f86"), Color("#37827a"), .125, false, .35), Vector3(0, -.5, 0)); Make.box(self, Vector3(91.5, 1.6, 59.5), Color("#6b432b"), Vector3(0, -1.2, 0), .4)
	ribbon(-HALF - .55, -HALF, .035, Make.mat(Color("#eadfc6"), .6)); ribbon(HALF, HALF + .55, .035, Make.mat(Color("#eadfc6"), .6)); ribbon(-HALF - .55, -HALF, .045, Make.mat(Color("#cf4433"), .6), 2); ribbon(HALF, HALF + .55, .045, Make.mat(Color("#cf4433"), .6), 2); ribbon(-HALF, HALF, .03, Make.mat(Color("#c79a62"), .9)); ribbon(-.1, .1, .045, Make.mat(Color("#e6c78f"), .9), 2)
	var still := Node3D.new(); add_child(still); var d0 := dir(0); for y in 3: for x in 10: var b := Make.box(still, Vector3(.66, .02, .66), Color("#ece4d2") if (x + y) % 2 else Color("#2b1d18"), at(y * .66, (x - 4.5) * .66, .05), .005); b.rotation.y = atan2(d0.x, d0.y)
	for s: float in [-1, 1]: Make.add(self, Make.tube(.22, .28, 5), Course.pattern("tape", Color("#cf4433"), Color("#eadfc6"), .5, true), at(1, s * (HALF + 1.2), 2.5))
	var ban := Make.box(self, Vector3(HALF * 2 + 3, 1.2, .25), Color("#cf4433"), at(1, 0, 5), .1); ban.rotation.y = atan2(d0.x, d0.y); var lb := Make.label(ban, L.t("KITCHEN RALLY", "KÜCHENRALLYE"), Vector3(0, 0, -.2), 70, UI.CREAM, false); lb.rotation.y = PI; Make.label(ban, L.t("KITCHEN RALLY", "KÜCHENRALLYE"), Vector3(0, 0, .2), 70, UI.CREAM, false)
	var j := Node3D.new(); j.position = at(jump_at); j.rotation.y = atan2(dir(jump_at).x, dir(jump_at).y); still.add_child(j)          # ramp = cutting board, gap = sink
	var rb := Make.add(j, Make.round_box(Vector3(HALF * 2 + 1.2, .3, RAMP + .3), .1), Course.pattern("planks", Color("#96612f"), Color("#c98d53"), .3, true), Vector3(0, .5, -RAMP / 2)); rb.rotation.x = -atan2(1.3, RAMP); for x: float in [-2, 0, 2]: var la := Make.label(rb, "»", Vector3(x, .17, 0), 260, UI.CREAM, false); la.outline_size = 0; la.rotation = Vector3(-PI / 2, -PI / 2, 0)
	Make.box(j, Vector3(HALF * 2 + 2.6, .3, GAP + .4), Color("#b9bfc4"), Vector3(0, .05, GAP / 2), .12, .2); Make.box(j, Vector3(HALF * 2 + 1.7, .1, GAP - .5), Color("#3f9fc4"), Vector3(0, .2, GAP / 2), .04, .05); for k in 7: Make.add(j, Make.ball(.35), Make.mat(Color("#e4f0f4"), .2), Vector3(-3 + k, .22, 1 + k * 5 % 3))
	for q in pads: var b := Make.box(still, Vector3(2.4, .06, 2.6), Color("#d9662a"), at(q[0], q[1], .05), .02); b.rotation.y = atan2(dir(q[0]).x, dir(q[0]).y); for k in 2: var l := Make.label(b, "»", Vector3(0, .05, -.5 + k), 170, Color("#ffd98a"), false); l.outline_size = 0; l.rotation = Vector3(-PI / 2, -PI / 2, 0)
	for q in tins: var b := Make.add(self, Make.tube(.55, .55, 1.0, 20), Make.mat(Color("#b9bfc4"), .25, 0, .4), at(q[0], q[1], .75)); Make.add(b, Make.tube(.57, .57, .6, 20), Make.mat(Color("#cf4433"))); Make.label(b, "?", Vector3(0, .1, 0), 80, UI.CREAM); tn.append(b)
	Course.merge(still, false)
	for k in lemon.size(): var b := Make.add(self, Make.ball(1.1), Make.mat(Color("#e0b92c"), .45), Vector3.ZERO, Vector3(1, 1, 1.3)); Make.add(b, Make.ball(.3), Make.mat(Color("#c9a020")), Vector3(0, 0, 1.0)); ln.append(b)
	var jk := Junk.new(); var r := RandomNumberGenerator.new(); r.seed = K.t + 5; var got := []
	for k in 260:
		var q := Vector2(r.randf_range(-42, 42), r.randf_range(-26, 25)); var c := INF; for i in range(0, L_, 2): c = minf(c, cv[i].distance_to(q))
		if c < HALF + 2.9 or got.any(func(v: Vector2) -> bool: return v.distance_to(q) < 4.6): continue
		got.append(q); var kind: String = Junk.KITCHEN[got.size() % Junk.KITCHEN.size()]; jk.thing(kind, Vector3(q.x, 0, q.y), r.randf() * TAU, r.randf_range(.8, 1.05), got.size())
		if got.size() % 14 == 0: jk.bake(self); jk = Junk.new()
	jk.bake(self); make_cars(); for i in ids: Course.merge(cn[i].get_meta("b")); Course.puffs(smoke[i], .16)
	for i in ids: for x: Node in figs[i].find_children("*", "GeometryInstance3D", true, false): (x as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF          # tiny in their cars, the car's own shadow is enough
	for i in ids: var h := Node3D.new(); anchor[i].add_child(h); h.position.y = 3.1; icon[i] = h; h.set_meta("k", ""); ring_[i] = Make.add(anchor[i], Make.ball(1.75), Make.mat(Color(.75, .85, .95, .28), .1), Vector3(0, .8, 0), Vector3(1, .8, 1.1)); ring_[i].visible = false
static func thing(k: String, to: Node3D) -> void:
	match k:
		"chili": Make.add(to, Make.tube(.02, .26, 1.0), Make.mat(Color("#d8321f"), .2), Vector3(0, .1, 0), Vector3.ONE, Vector3(0, 0, -1.2)); Make.add(to, Make.ball(.2), Make.mat(Color("#3a9a50")), Vector3(-.45, .28, 0))
		"butter": Make.box(to, Vector3(1.0, .45, .6), Color("#f0cf4a"), Vector3(0, .1, 0), .08)
		"pepper": Make.add(to, Make.tube(.2, .32, .7), Make.mat(Color("#4a4048")), Vector3.ZERO); Make.add(to, Make.ball(.24), Make.mat(Color("#c9c5bd"), .2), Vector3(0, .45, 0))
		"egg": Make.add(to, Make.ball(.42), Make.mat(Color("#f4ead6")), Vector3(0, .1, 0), Vector3(1, 1.3, 1))
		"toast": Make.box(to, Vector3(1.0, .7, .6), Color("#b9bfc4"), Vector3.ZERO, .2, .2); Make.box(to, Vector3(.6, .5, .14), Color("#c98d53"), Vector3(0, .45, 0), .06)
		"lid": Make.add(to, Make.ball(.6), Make.mat(Color("#b9bfc4"), .2, 0, .4), Vector3.ZERO, Vector3(1, .4, 1)); Make.add(to, Make.ball(.15), Make.mat(Color("#2b1d18")), Vector3(0, .3, 0))
		"spoon": Make.box(to, Vector3(.14, .9, .14), Color("#a8713f"), Vector3(0, -.1, 0), .05); Make.add(to, Make.ball(.3), Make.mat(Color("#a8713f")), Vector3(0, .5, 0), Vector3(1, 1.3, .5))
func on_fx(n_: String, a: Array) -> void:
	super(n_, a)
	match n_:
		"spin": if cn.has(a[0]): var b: Node3D = cn[a[0]].get_meta("b"); b.create_tween().tween_property(b, "rotation:y", TAU * 2, .95).from(0.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		"sneeze": FX.word(self, cn[a[0]].position, ["Achoo!", "Hatschi!"], Color("#e8e0d0")); FX.burst(self, cn[a[0]].position + Vector3.UP, Color("#6b6068"), 8)
		"splat": var e := Make.add(cn[a[0]].get_meta("b"), Make.tube(.9, .9, .08), Make.mat(Color("#f4f0e6")), Vector3(0, 1.3, .9), Vector3(1, 1, .9), Vector3(.9, 0, 0)); Make.add(e, Make.ball(.4), Make.mat(Color("#f0a818"), .2), Vector3(0, .05, 0), Vector3(1, .5, 1)); get_tree().create_timer(3.0).timeout.connect(func() -> void: if is_instance_valid(e): e.queue_free())
		"ring": var r := Make.add(self, Make.ring(.85, 1.0), Make.mat(Color("#ffcf6a"), .3, 2.0), a[0] + Vector3.UP * .6); var t := r.create_tween(); t.tween_property(r, "scale", Vector3(8, 2, 8), .35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD); t.tween_callback(r.queue_free)
func view(dt: float) -> void:
	tv = time if absf(tv + dt - time) > .2 or Game.me.flow.phase != "play" else lerpf(tv + dt, time, .15); show_cars(dt)
	for i in tn.size(): tn[i].visible = S.b[i]; tn[i].position.y = .75 + sin(tv * 3 + i) * .12
	for k in ln.size(): var x := lemon_side(k, tv); ln[k].position = at(lemon[k], x, 1.05); var d := dir(lemon[k]); ln[k].rotation = Vector3(0, atan2(d.x, d.y), 0); ln[k].rotate_object_local(Vector3.BACK, x / 1.1)
	sync(dn, S.o, func(x: Array) -> Node3D:
		var q := Node3D.new(); add_child(q); q.position = x[2]
		if x[1] == "butter": Make.add(q, Make.tube(1.15, 1.25, .1), Make.mat(Color("#f0cf4a"), .08), Vector3(0, .06, 0)); Make.box(q, Vector3(.9, .4, .6), Color("#f4dc78"), Vector3(0, .25, 0), .1)
		else: for k in 9: Make.add(q, Make.ball(.95), Make.mat(Color(.36, .32, .36, .5), 1.0), Vector3(cos(k * 2.4) * (k * .24), .7 + k % 3 * .5, sin(k * 2.4) * (k * .24)))
		return q)
	sync(en, S.e, func(x: Array) -> Node3D: return Make.add(self, Make.ball(.6), Make.mat(Color("#f4ead6")), x[1], Vector3(1, 1, 1.3)))
	for e in S.e: var q: Node3D = en[e[0]]; q.position = q.position.lerp(e[1] + Vector3.UP * .6, 1 - exp(-25 * dt)); q.rotate_x(dt * 14)
	for k in ids.size():
		var i: int = ids[k]; var h: Node3D = icon[i]; ring_[i].visible = S.h[k] & 1; smoke[i].emitting = smoke[i].emitting or S.h[k] & 2 != 0; h.rotation.y = -anchor[i].rotation.y + tv * 1.5
		if h.get_meta("k") != S.i[i]:
			h.set_meta("k", S.i[i]); for c in h.get_children(): c.queue_free()
			thing(S.i[i], h)
	var own := Game.me.own_screen(); var c := Vector3.ZERO; var z := 22.0
	if ids.has(own): var a: Array = S.p[own]; c = a[0] + a[3] * .45; z = 21.0
	else:
		var lo := Vector2(1e9, 1e9); var hi := -lo; var act := ids.filter(func(i: int) -> bool: return not i in S.d); if act.is_empty(): act = ids
		for i in act: var q: Vector3 = S.p[i][0]; lo = lo.min(Vector2(q.x, q.z)); hi = hi.max(Vector2(q.x, q.z))
		c = Vector3((lo.x + hi.x) / 2, 0, (lo.y + hi.y) / 2); z = clampf(maxf((hi.x - lo.x + 11) * .8, (hi.y - lo.y + 9) * 1.35), 20, 46)
	c.y = 0; _home.origin = _home.origin.lerp(c + Vector3(0, z * .82, z * .6), 1 - exp(-3.2 * dt))
