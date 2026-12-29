extends Arena
# Every piece of junk hops about on its own, some of it is steered by players. slot[seat] = number of the thing. Points show up when a round is over.
const KINDS := ["pot", "can", "books", "ball", "mug", "jar"]
const HOP := .34; const STEP := 1.25
var hunt: Array = []         # hunters of this round
var slot := {}               # seat -> thing, for those who are still hidden
var th: Array = []           # things {p, a, b, t (0..1 in the air), wait, run, dir, rat}
var tries := {}
var pts := {}
var seen := {}               # points on the scoreboard
var plan: Array = []         # who hunts when
var rnd := -1
var phase := "show"          # show, play, end
var pt := 0.0
var len_ := 20.0
var mar: Array = []          # marbles [n, pos]
var num := 0
# picture
var tn: Array = []
var mn := {}
var swat := {}
var tag := {}
var lab: Label3D
var bank := {}

func setup() -> void:
	phased = true; area = Rect2(-13, -7.5, 26, 15); var n := ids.size(); var o := ids.duplicate()
	for i in range(o.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var x: int = o[i]; o[i] = o[j]; o[j] = x
	var per := 2 if n >= 6 else 1; var rounds: int = [0, 0, 6, 6, 4, 5, 3, 7, 4][n]; len_ = [0, 0, 18, 17, 21, 17, 27, 12, 21][n]
	for r in rounds: plan.append(range(per).map(func(k: int) -> int: return o[(r * per + k) % n]))
	for i in ids: pts[i] = 0; add_pl(i, Vector3.ZERO)
	next()
func next() -> void:
	rnd += 1; phase = "show"; pt = 2.6; hunt = plan[rnd].duplicate(); slot.clear(); th.clear(); mar.clear(); tries.clear(); seen = pts.duplicate()
	var hid := ids.filter(func(i: int) -> bool: return not i in hunt); var n := 22 + hid.size(); var kinds := []
	for k in n:
		var p := Vector3.ZERO
		for q in 40:
			p = Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-6.4, 6.4)); if p.length() > 2.6 and th.all(func(x: Dictionary) -> bool: return x.p.distance_to(p) > 1.9): break
		th.append({"p": p, "a": p, "b": p, "t": 1.0, "wait": rng.randf() * 1.5, "run": 0, "dir": Vector3.ZERO, "rat": rng.randf_range(2, 9)}); kinds.append([rng.randi() % KINDS.size(), rng.randi() % 5, snappedf(rng.randf_range(-.5, .5), .1)])
	for k in hid.size(): slot[hid[k]] = k * (n / maxi(1, hid.size()))
	for i in ids: var o: Dictionary = pl[i]; o.on = i in hunt; o.stun = 0.0; o.v = Vector3.ZERO
	for k in hunt.size(): pl[hunt[k]].p = Vector3((k - (hunt.size() - 1) / 2.0) * 1.8, 0, 0); tries[hunt[k]] = ceili(float(hid.size()) / hunt.size()) + (3 if ids.size() > 2 else 2)
	for k in 5: marble()
	K = {"k": kinds, "slot": slot.duplicate(), "hunt": hunt.duplicate(), "r": rnd, "of": plan.size()}; limit = time + pt + len_; put()
func marble() -> void: num += 1; mar.append([num, Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-6.5, 6.5))])
func put() -> void:
	var v := PackedVector3Array(); for x in th: v.append(x.p)
	S = {"j": v, "m": mar, "t": tries, "s": seen, "f": phase, "x": slot.values() if phase == "end" else []}; pack()
func hop(x: Dictionary, d: Vector3) -> void:
	if x.t < 1 or x.wait > 0 or d.length() < .3: return
	x.a = x.p; x.b = x.p + d.normalized() * STEP; x.b.x = clampf(x.b.x, -12.3, 12.3); x.b.z = clampf(x.b.z, -6.8, 6.8); x.t = 0.0
func rattle(k: int) -> void: fx("rat", [k]); snd("tick", .6 + (k % 5) * .15)
func tick(dt: float) -> void:
	pt -= dt
	if phase == "show":
		if pt <= 0: phase = "play"; pt = len_; snd("go", 1.2)
		put(); return
	if phase == "end":
		if pt <= 0:
			if rnd + 1 >= plan.size(): over = true
			else: next(); touch()
		put(); return
	for i in slot:                                                    # hidden players
		var x: Dictionary = th[slot[i]]; var p := pad(i); hop(x, Vector3(p.move.x, 0, p.move.y))
		if p.hit[0] and x.rat <= 0: x.rat = 4.0; rattle(slot[i]); pts[i] += 1
	var calm := lerpf(1.0, 2.2, 1 - pt / len_)                         # the real junk gets lazier, so late movers stand out
	for k in th.size():
		var x: Dictionary = th[k]; x.wait -= dt; x.rat -= dt
		if x.t < 1:
			x.t = minf(1, x.t + dt / HOP * kn("speed")); x.p = x.a.lerp(x.b, x.t); x.p.y = sin(x.t * PI) * .75
			if x.t >= 1:
				x.p.y = 0; x.wait = .05
				for y: Dictionary in th: if y != x: var d: Vector3 = x.p - y.p; d.y = 0; if d.length() < 1.35 and d.length() > .01: x.p += d.normalized() * (1.35 - d.length()) * .5
				for m in mar.duplicate(): if x.p.distance_to(m[1]) < 1.1: mar.erase(m); marble(); fx("burst", [m[1] + Vector3.UP * .4, Color("#9fe8ff"), 8]); snd("coin", 1.3); if slot.find_key(k) != null: pts[slot.find_key(k)] += 2
		if slot.values().has(k): continue
		if x.rat <= 0: x.rat = rng.randf_range(5, 14); rattle(k)
		if x.wait <= 0 and x.t >= 1:
			if x.run <= 0:
				x.wait = rng.randf_range(.5, 3.2) * calm; x.run = rng.randi_range(1, 6); x.dir = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
				if rng.randf() < .4: var b: Array = mar[rng.randi() % mar.size()]; x.dir = b[1] - x.p; x.run = 7
			else: x.run -= 1; x.dir = x.dir.rotated(Vector3.UP, rng.randf_range(-.4, .4)); hop(x, x.dir); if rng.randf() < .2: x.wait = .3
	for i in ids:                                                     # hunters
		var o: Dictionary = pl[i]
		if not o.on: continue
		walk(i, pad(i), dt, 6.6); if pad(i).hit[1]: dash(i, 13, 1.6)
		for x in th: var d: Vector3 = o.p - x.p; d.y = 0; if d.length() < 1.15 and d.length() > .01: o.p += d.normalized() * (1.15 - d.length())
		if pad(i).hit[0] and o.cd <= 0 and o.stun <= 0 and tries.get(i, 0) > 0: swing(i, o)
	bump()
	if slot.is_empty():
		for i in hunt: pts[i] += 2
		finish(["All found!", "Alle gefunden!"])
	elif pt <= 0 or tries.values().all(func(t: int) -> bool: return t <= 0) and pl.values().all(func(o: Dictionary) -> bool: return not o.on or o.stun <= 0): finish(["Got away!", "Entwischt!"])
	put()
func finish(t: Array) -> void:
	for i in slot: pts[i] += 3
	phase = "end"; pt = 2.4; seen = pts.duplicate(); fx("say", [t, UI.GOLD]); snd("whistle")
	for i in slot: fx("at", [th[slot[i]].p, [Game.me.nm(i) + "!", Game.me.nm(i) + "!"], Game.me.color(i).lightened(.2)]); fx("burst", [th[slot[i]].p + Vector3.UP, Game.me.color(i), 14])
func swing(i: int, o: Dictionary) -> void:
	var f := Vector3(sin(o.f), 0, cos(o.f)); var b := -1; var bd := 2.6; o.cd = .55; fx("swat", [i]); fx("act", [i, "punch"])
	for k in th.size(): var d: Vector3 = th[k].p - o.p; d.y = 0; if d.length() < bd and (d.normalized().dot(f) > .5): bd = d.length(); b = k
	if b < 0: snd("whoosh"); return
	tries[i] -= 1; var who: Variant = slot.find_key(b); fx("hit", [b])
	if who == null: o.stun = .9; snd("wrong"); fx("at", [th[b].p, ["Just junk!", "Nur Gerümpel!"], UI.CREAM]); fx("burst", [th[b].p + Vector3.UP, Color("#b09a7a"), 10]); return
	pts[i] += 3; slot.erase(who); snd("right"); fx("shake", [.5]); fx("boom", [th[b].p + Vector3.UP * .6, 1.6]); fx("at", [th[b].p, [Game.me.nm(who) + "!", Game.me.nm(who) + "!"], Game.me.color(who).lightened(.2)])
	var q: Dictionary = pl[who]; q.on = true; q.p = th[b].p; q.v = Vector3.UP * 8; q.air = true; q.stun = .6; tries[who] = 1; th[b].p = Vector3(0, -40, 0); th[b].a = th[b].p; th[b].b = th[b].p; th[b].wait = 999.0; th[b].rat = 999.0      # found: joins the hunt with one swing
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return "%d" % S.s[id] if S.has("s") else ""
func bot(id: int, p: Pad, dt: float) -> void:
	p.move = Vector2.ZERO
	if phase != "play": return
	var w: float = mem(id, "w", 0.0) - dt; remember(id, "w", w)
	if slot.has(id):
		var x: Dictionary = th[slot[id]]; var fear := false
		for i in ids: if pl[i].on and tries.get(i, 0) > 0 and pl[i].p.distance_to(x.p) < 3.6: fear = true
		if w <= 0:
			var r := rng.randf(); remember(id, "w", rng.randf_range(.5, 2.4)); var to: Vector3 = x.p
			if r < (.15 if fear else .62): var b: Array = mar[0]; for m in mar: if m[1].distance_to(x.p) < b[1].distance_to(x.p): b = m
			if r < (.15 if fear else .62):
				var bd := INF
				for m in mar: if m[1].distance_to(x.p) < bd: bd = m[1].distance_to(x.p); to = m[1]
			elif r < .75 and not fear: to = Vector3(rng.randf_range(-11, 11), 0, rng.randf_range(-6, 6))
			remember(id, "to", to)
		var g: Vector3 = mem(id, "to", x.p) - x.p; g.y = 0; if g.length() > .7: p.move = Vector2(g.x, g.z).normalized()
		if not fear and x.rat <= 0 and rng.randf() < .012: p.tap(0)
	elif pl[id].on and tries.get(id, 0) > 0:
		var k: int = mem(id, "k", -1)
		if w <= 0 or k >= th.size() or k >= 0 and th[k].p.y < -1:
			k = slot.values()[rng.randi() % slot.size()] if slot and rng.randf() < .28 else rng.randi() % th.size(); remember(id, "k", k); remember(id, "w", rng.randf_range(2.2, 4))
		if k < 0 or th[k].p.y < -1: return
		if go(id, p, th[k].p, 1.5) < 1.75: var d: Vector3 = th[k].p - pl[id].p; p.move = Vector2(d.x, d.z).normalized() * .3; if rng.randf() < .05: p.tap(0); remember(id, "w", 0.0)
	elif pl[id].on: go(id, p, Vector3(sin(time + id) * 9, 0, cos(time * .7 + id) * 5), 1)

# --- picture ---
func build() -> void:
	area = Rect2(-13, -7.5, 26, 15); Make.world(self, Color("#6f8a4a"), Color("#d9c9a0"), knob.has("dark")); camera(Vector3(0, 21.5, 15), Vector3(0, 0, .5), 41)
	var j := Junk.new(); j.box(Vector3(28.4, 1, 17.4), Color("#5c4a34"), Vector3(0, -.75, 0), Vector3.ZERO, .3)
	for k in 13: j.box(Vector3(1.94, .3, 15.6), [Color("#b08c62"), Color("#a5815a"), Color("#b8956c")][k % 3], Vector3(k * 2 - 12, -.15, 0), Vector3.ZERO, .05); for z: float in [-6.8, 6.8]: j.tube(.09, .09, .02, Color("#4d4a4c"), Vector3(k * 2 - 12, .01, z))
	for k in 5: j.box(Vector3(5.2, .5, .5), Color("#7a5a3a"), Vector3(k * 5.6 - 11.2, .1, -8.4), Vector3.ZERO, .12)
	j.box(Vector3(.35, .35, 15), Color("#c98d53"), Vector3(-15.6, 0, -.5), Vector3(0, .12, 0), .15); for k in 7: j.box(Vector3(2.4, .16, .16), Color("#8f9a9f"), Vector3(-15.8 - k * .0, .3, 5.2 + k * .34), Vector3(0, .12, 0), .06)          # a rake
	j.tube(1.9, 1.5, 2.6, Color("#7f9aa3"), Vector3(17, .2, -4), Vector3.ZERO, 28); j.tube(1.7, 1.7, .04, Color("#4a8fb0"), Vector3(17, 1.4, -4), Vector3.ZERO, 28); j.tube(.18, .3, 2.6, Color("#7f9aa3"), Vector3(19.0, 1.0, -3.4), Vector3(0, 0, -.8)); j.part(Make.ring(1.2, 1.5), Color("#6b858e"), Vector3(17, 1.7, -4), Vector3.ONE, Vector3(PI / 2, .4, 0))   # watering can
	for k in 3: j.box(Vector3(2.6, 2.0, 1.8), [Color("#d9a032"), Color("#8c5a38"), Color("#4f8a5a")][k], Vector3(16.4 + (k % 2) * .4, -.3 + k * .02, 1.4 + k * 2.4), Vector3(0, k * .2, 0), .5)
	for k in 4: j.thing(["tree", "pot", "tree", "pot"][k], Vector3([-11, -4.5, 3.5, 11][k], -1, -10.6), k, 1.4, k)
	j.bake(self, .8)
	lab = Make.label(self, "", Vector3(0, .6, -9.2), 84, UI.CREAM)
	for k in KINDS.size() * 5:
		var q := Junk.new(); q.thing(KINDS[k / 5], Vector3.ZERO, 0, [.62, .62, .8, .7, .66, .7][k / 5], k % 5)
		var top: float = [1.3, 1.15, .85, 1.0, 1.0, .95][k / 5]; q.base = Transform3D(); var z: float = [.72, .66, .95, .6, .74, .68][k / 5]
		for s: float in [-1, 1]: q.ball(.15, Color.WHITE, Vector3(s * .2, top * .8, z), Vector3(1, 1.25, .6)); q.ball(.075, Color("#1b1210"), Vector3(s * .19, top * .8, z + .08), Vector3(1, 1.25, .6))
		var m := q.bake(self); bank[k] = [m.mesh, m.material_override]; m.queue_free()
	make_figs()
	for i in ids:
		var s := Node3D.new(); s.position = Vector3(.62, .95, .2); figs[i].add_child(s); Make.add(s, Make.pill(.05, 1.5), Make.mat(Color("#e8d9b0")), Vector3(0, .75, 0)); Make.box(s, Vector3(.8, .95, .07), Game.me.color(i).lightened(.15), Vector3(0, 1.8, 0), .03); for a in 3: Make.box(s, Vector3(.7, .05, .09), Color("#f4e9cc"), Vector3(0, 1.5 + a * .3, 0), .02)
		swat[i] = s; tag[i] = Make.label(figs[i], "", Vector3(0, 2.95, 0), 60, UI.GOLD)
func on_key(_n: String) -> void:                  # new round: new junk
	if not K.has("k") or not lab: return
	for n in tn: n.queue_free()
	tn.clear()
	for k in K.k.size():
		var n := Node3D.new(); n.position = S.j[k] if S.has("j") else Vector3.ZERO; add_child(n); var b: Array = bank[K.k[k][0] * 5 + K.k[k][1]]; Make.add(n, b[0], b[1]).rotation.y = K.k[k][2]; tn.append(n)
	var me_ := Game.me.own_screen(); if K.slot.has(me_): Make.add(tn[K.slot[me_]], Make.ring(.95, 1.12), Make.mat(Game.me.color(me_), .3, .8), Vector3(0, .06, 0))
	lab.text = L.t("Round %d of %d: ", "Runde %d von %d: ") % [K.r + 1, K.of] + " & ".join(K.hunt.map(func(i: int) -> String: return Game.me.nm(i))) + (L.t(" hunts", " jagt") if K.hunt.size() == 1 else L.t(" hunt", " jagen"))
func view(dt: float) -> void:
	show_figs(dt)
	if not S.has("j") or S.j.size() != tn.size(): return
	var k := 1 - exp(-24 * dt)
	for a in tn.size():
		var n: Node3D = tn[a]; var q: Vector3 = S.j[a]; var up := q.y - n.position.y; if n.position.distance_to(q) > 5: n.position = q
		n.position = n.position.lerp(q, k); var s := 1.0 + clampf(up * .8, -.25, .25); var g: float = 1.0 + (.18 * absf(sin(time * 8)) if a in S.x else 0.0); n.scale = n.scale.lerp(Vector3(g / sqrt(s), s * g, g / sqrt(s)), k); n.rotation.z = lerpf(n.rotation.z, 0, 1 - exp(-7 * dt))
	sync(mn, S.m, func(m: Array) -> Node3D: var b := Make.add(self, Make.ball(.27), Make.mat(Color("#5fc8ea"), .08, .35), m[1] + Vector3.UP * .27); Make.add(b, Make.ball(.13), Make.mat(Color("#f7d24a"), .3, .4), Vector3(.05, .15, .1)); b.scale = Vector3.ONE * .1; b.create_tween().tween_property(b, "scale", Vector3.ONE, .3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); return b)
	for i in ids: swat[i].rotation.x = lerpf(swat[i].rotation.x, -.25, 1 - exp(-9 * dt)); swat[i].visible = S.t.get(i, 0) > 0; tag[i].text = str(S.t[i]) if S.t.has(i) else ""; tag[i].modulate = UI.GOLD if S.t.get(i, 0) > 0 else Color("#ff8a6a")
func on_fx(n: String, a: Array) -> void:
	super(n, a)
	match n:
		"rat": if a[0] < tn.size(): var t := create_tween(); var q: Node3D = tn[a[0]]; t.tween_method(func(u: float) -> void: if is_instance_valid(q): q.rotation.z = sin(u * 30) * .22 * (1 - u), 0.0, 1.0, .5); FX.word(self, S.j[a[0]] + Vector3.UP * .2, "~", UI.CREAM)
		"swat": swat[a[0]].rotation.x = 1.7
		"hit": if a[0] < tn.size(): tn[a[0]].scale = Vector3(1.5, .35, 1.5)
