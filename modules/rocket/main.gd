extends Slap
# Side view. Cans fly in front of the shelves, only loose cargo rests on them. A can with a flame, a rope of three beads and a magnet. Everything is a body: ropes get tangled, cargo swings, cans crash.
const HX := 16.0
const TOP := 15.4
const GOODS := {"duck": 2, "book": 2, "banana": 2, "teapot": 3, "gnome": 3, "crate": 3, "toaster": 4, "tv": 5, "washer": 6, "cow": 7, "piano": 9}
const SHELF := [[-9.6, 8.4, 5.6], [9.6, 8.4, 5.6], [0.0, 5.6, 5.0], [0.0, 11.4, 5.0]]
const LINK := .62
var pl := {}
var pts := {}
var free_at := {}                             # slot -> shelf place, frees when the thing is gone
var spots: Array = []
var next := .1
var last := ""
var trays := {}
# picture
var cans := {}
var flames := {}
var lines := {}
var beads := {}

func pad_x(n: int) -> float: return (n - (ids.size() - 1) / 2.0) * minf(5.4, 31.0 / ids.size())
func pad_w() -> float: return minf(3.9, 31.0 / ids.size() - .75)
func setup() -> void:
	start(-9.5); limit = 90; half = true; ph.sub = 6
	for q: Array in [[0, -1, 50, 2], [0, TOP + 1, 50, 2], [HX + 1, 8, 2, 40], [-HX - 1, 8, 2, 40]]: ph.body(Vector2(q[0], q[1]), [Phys.box(q[2], q[3])], {"type": 0, "re": .2, "tag": "wall"})
	for s: Array in SHELF:
		ph.body(Vector2(s[0], s[1] - .2), [Phys.box(s[2], .4, Vector2.ZERO, 0, .05)], {"type": 0, "fr": .9, "layer": 2, "tag": "shelf"})
		for k: float in [-.32, 0, .32]: spots.append([Vector2(s[0] + k * s[2], s[1]), -1])
	for n in ids.size(): pts[ids[n]] = 0; launch(ids[n], n)
	pack()
func launch(i: int, n: int) -> void:
	var p := Vector2(pad_x(n), 2.9); var b := ph.body(p, [Phys.box(.86, 1.0, Vector2(0, -.05), 0, .1), Phys.ball(.4, Vector2(0, .5))], {"dens": 1.0, "fr": .5, "re": .45, "ad": 3.0, "ld": .35, "grp": 10 + n, "mask": ~2, "tag": i}); var o := {"b": b, "n": n, "c": [], "j": -1, "s": -1, "stun": 0.0, "cd": 0.0, "burn": 0.0, "to": -1, "wait": 0.0, "stuck": 0.0}; var q := Vector2(0, -.6); var prev := b
	for k in 3: var c := ph.body(p + Vector2(0, -.6 - (k + 1) * LINK), [Phys.ball(.1 if k < 2 else .24)], {"dens": 4.0 if k < 2 else 2.2, "fix": true, "ld": .5, "fr": .3, "grp": 10 + n, "mask": ~2, "tag": "bead"}); ph.rod(prev, c, ph.at(prev, q) if k == 0 else ph.pos[prev], ph.pos[c], LINK, true); o.c.append(c); prev = c
	ph.rod(b, o.c[2], ph.at(b, q), ph.pos[o.c[2]], LINK * 3 + .06, true); pl[i] = o
func let_go(o: Dictionary) -> void:
	if o.s >= 0 and slots[o.s] >= 0: ph.mask[slots[o.s]] = -1
	if o.j >= 0: ph.unpin(o.j); o.j = -1
	o.j = -1; o.s = -1; o.cd = .7

func tick(dt: float) -> void:
	next -= dt
	if next <= 0:
		next = 1.1
		var open_ := spots.filter(func(s: Array) -> bool: return s[1] < 0)
		if open_.size() > maxi(1, 9 - ids.size()):
			var s: Array = open_[rng.randi() % open_.size()]; var pool := GOODS.keys(); var hi := 6 + int(time / limit * 6); var k := last
			while k == last: k = pool[rng.randi() % mini(hi, pool.size())]
			last = k; var b := ph.body(s[0] + Vector2(0, 1.0), Prop.shapes(k, .8), Prop.opt(k, {"dens": .25 + .035 * GOODS[k], "ad": 1.0, "tag": k})); var sl := put(b, k); s[1] = sl; fx("burst", [v3(s[0] + Vector2.UP, .5), Color.WHITE, 6])
	for i in ids: fly(i, dt)
	var new := phys(dt); thuds(dt, 5.0)
	for h: Array in ph.hits:
		for k in 2:
			var i: Variant = ph.tag[h[k]]; var w: Variant = ph.tag[h[1 - k]]
			if i is int and pl.has(i) and h[3] > (6.5 if w is int else 8.5) and pl[i].stun <= 0: var o: Dictionary = pl[i]; o.stun = 1.2; let_go(o); snd("clang", rng.randf_range(.8, 1.2)); fx("act", [i, "hurt"]); fx("shake", [.25]); fx("burst", [v3(h[2], .6), UI.ORANGE, 12]); ph.om[o.b] += rng.randf_range(-7, 7)
	for s in slots.size():
		if slots[s] < 0: continue
		var b: int = slots[s]; var q := ph.pos[b]; var hung := ids.any(func(i: int) -> bool: return pl[i].s == s)
		for c in spots: if c[1] == s and q.distance_to(c[0]) > 1.6: c[1] = -1
		if q.y < 2.1 and ph.gnd[b] >= 0 and ph.vel[b].length() < 2.2 and not ph.tag[ph.gnd[b]] is int:       # lies on the ground
			for n in ids.size():
				if absf(q.x - pad_x(n)) < pad_w() / 2 + .1: trays[s] = trays.get(s, 0.0) + dt; if trays[s] > .25: bank(s, n)
				if slots[s] < 0: break
		if slots[s] >= 0 and not hung and (not q.is_finite() or absf(q.x) > HX + 1 or q.y > TOP + 1): gone(s)
	if new: pack()
func bank(s: int, n: int) -> void: var i: int = ids[n]; var v: int = GOODS[KINDS[slot_k[s]]]; pts[i] += v; var q := ph.pos[slots[s]]; snd("register" if v > 4 else "coin"); fx("at", [v3(q + Vector2.UP * .8, .8), "+%d" % v, Game.me.color(i)]); fx("burst", [v3(q, .7), Game.me.color(i), 10 + v]); gone(s)
func gone(s: int) -> void:
	for i in ids: if pl[i].s == s: let_go(pl[i])
	for c in spots: if c[1] == s: c[1] = -1
	trays.erase(s); toss(s)

func fly(i: int, dt: float) -> void:
	var o: Dictionary = pl[i]; var p := pad(i); var b: int = o.b; var sp := kn("speed")
	for k: String in ["stun", "cd"]: o[k] = maxf(0, o[k] - dt)
	var a := wrapf(ph.ang[b], -PI, PI); var want := 0.0                                # 0 = upright; the stick tilts the nose, let go = straightens itself
	if p.move.length() > .25 and o.stun <= 0: want = clampf(-p.move.x * 1.15, -1.15, 1.15); if p.move.y > .6: want = -signf(p.move.x if absf(p.move.x) > .15 else 1.0) * 2.4
	if o.stun <= 0: ph.om[b] += (wrapf(want - a, -PI, PI) * 95 - ph.om[b] * 13) * dt; ph.wake(b)
	var on: bool = p.down(0) and o.stun <= 0; o.burn = 1.0 if on else 0.0
	if on: var f := Vector2(-sin(a), cos(a)); var m: float = 1.15 + (ph.mass(slots[o.s]) * .72 if o.s >= 0 else 0.0); ph.push(b, f * 24.0 * sp * m * dt)
	if ph.vel[b].length() > 11 * sp: ph.vel[b] *= 1 - 4 * dt
	if p.hit[1] and o.s >= 0: let_go(o); snd("pop")
	var c: int = o.c[2]
	if o.s < 0 and o.cd <= 0 and o.stun <= 0:
		for s in slots.size():
			if slots[s] < 0 or ids.any(func(e: int) -> bool: return pl[e].s == s): continue
			var t: int = slots[s]
			if ph.pos[t].distance_to(ph.pos[c]) < 1.9 and ph.inside(t, ph.pos[c], .42): o.s = s; ph.mask[t] = ~2; o.j = ph.pin(c, t, ph.pos[c], 9.0); snd("grab"); fx("at", [v3(ph.pos[t] + Vector2.UP, .8), "%d" % GOODS[KINDS[slot_k[s]]], Color.WHITE]); break
	elif o.s >= 0 and (slots[o.s] < 0 or ph.pos[c].distance_to(ph.pos[slots[o.s]]) > 2.6): let_go(o); snd("slip")
	if ph.pos[b].distance_to(ph.pos[c]) > 4.5 or absf(ph.pos[b].x) > HX + .5 or ph.pos[b].y < -.5: let_go(o); for k in 4: var e: int = ([b] + o.c)[k]; ph.move_to(e, Vector2(pad_x(o.n), 2.9 - k * LINK), 0); ph.vel[e] = Vector2.ZERO

func pack() -> void:
	var l := []
	for i in ids: l.append(pl[i].b); l.append_array(pl[i].c)
	S = {"d": pack_b(l), "v": ids.map(func(i: int) -> Array: return [int(pl[i].burn > 0) | int(pl[i].stun > 0) << 1 | int(pl[i].s >= 0) << 2, pts[i]])}; send_slots()
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return "%d" % S.v[ids.find(id)][1] if S.has("v") else ""

func bot(id: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[id]; var q := ph.pos[o.b]; var v := ph.vel[o.b]; var goal := Vector2(pad_x(o.n), 7.0)
	if o.s >= 0:
		var x := pad_x(o.n); var c := ph.pos[slots[o.s]]; var over := absf(c.x - x) < pad_w() * .4; goal = Vector2(x, (3.6 if over and absf(v.x) < 2.5 else maxf(5.0, q.y - .5) if absf(q.x - x) < 4 else maxf(7.2, q.y)))
		if over and c.y < 2.4 and absf(ph.vel[slots[o.s]].x) < 1.5: p.tap(1)
	else:
		o.wait -= dt
		if o.to < 0 or slots[o.to] < 0 or o.wait < 0 or ids.any(func(e: int) -> bool: return e != id and pl[e].s == o.to):
			o.to = -1; o.wait = 7.0; var best := INF
			for s in slots.size():
				if slots[s] < 0 or ids.any(func(e: int) -> bool: return e != id and (pl[e].s == s or pl[e].to == s and pl[e].s < 0)): continue
				var c: float = ph.pos[slots[s]].distance_to(q) - GOODS[KINDS[slot_k[s]]] * 1.3 + rng.randf() * 3; if c < best: best = c; o.to = s
		if o.to >= 0:
			var t := ph.pos[slots[o.to]]; goal = Vector2(t.x, t.y + 2.75); if absf(q.x - t.x) > 1.6: goal.y += 1.3
	if o.s < 0 and o.to >= 0 and slots[o.to] >= 0:               # it lies on my own head: drop away from under it
		var t := ph.pos[slots[o.to]]
		if t.y > q.y and t.y < q.y + 2.0 and absf(t.x - q.x) < 1.2 and not spots.any(func(c: Array) -> bool: return c[1] == o.to): p.move = Vector2(-signf(t.x - q.x + .01) * .9, 0); p.press(0, fmod(time, .5) < .1); return
	var d := goal - q; var ax := clampf(d.x * .9, -4.2, 4.2) - v.x; p.move = Vector2(clampf(ax * .32, -.75, .75), 0); p.press(0, v.y < clampf(d.y * 1.3, -3.2, 4.5))

# ---------------------------------------------------------------- picture
func slot_z(_i: int) -> float: return .1
func picture(kind: String, _s: int) -> Node3D: var n := Prop.node(kind); n.scale = Vector3.ONE * .8; return n
func build() -> void:
	Make.world(self, Color("#46507e"), Color("#e8c9a0"), dark(), Color("#fff1d6"), Vector3(-38, -28, 0), -30); camera(Vector3(0, 8.6, 27.5), Vector3(0, 8.05, 0), 38); var wood := Color("#a86c3c")
	var j := Junk.new(); j.box(Vector3(60, 30, .3), Color("#5b6aa8"), Vector3(0, 10, -4), Vector3.ZERO, .02); var g := RandomNumberGenerator.new(); g.seed = 8
	for k in 34: var q := Vector3(g.randf_range(-19, 19), g.randf_range(2, 18), -3.8); j.box(Vector3(.34, .34, .06), Color("#f7e08a").lerp(Color("#8fa0d8"), g.randf() * .8), q, Vector3(0, 0, .78), .04)
	j.ball(2.1, Color("#f4e2a8"), Vector3(-13.6, 14.2, -3.7), Vector3(1, 1, .1)); j.ball(1.8, Color("#5b6aa8"), Vector3(-12.7, 14.7, -3.6), Vector3(1, 1, .1))
	j.box(Vector3(44, 1.6, 7), wood, Vector3(0, -.8, 0), Vector3.ZERO, .15); for k in 11: j.box(Vector3(.05, .04, 7), wood.darkened(.3), Vector3(-15 + k * 3, .0, 0), Vector3.ZERO, .01)
	for s: Array in SHELF: j.box(Vector3(s[2], .4, 2.2), Color("#d99a56"), Vector3(s[0], s[1] - .2, -.9), Vector3.ZERO, .1); j.box(Vector3(s[2] + .1, .12, 2.3), Color("#f0c07a"), Vector3(s[0], s[1] - .06, -.9), Vector3.ZERO, .05); for k: float in [-.42, .42]: j.box(Vector3(.24, 1.0, 2.2), Color("#b87838"), Vector3(s[0] + k * s[2], s[1] - .8, -1.6), Vector3(.0, 0, 0), .06)
	for k in 10: j.thing(["pencil", "tape", "screw", "spool", "nut", "brick", "battery", "can", "bulb", "peg"][k], Vector3(-15.5 + k * 3.45, 0, -2.5), k * 1.3, .9, k)
	for n in ids.size(): var c := Game.me.color(ids[n]); var x := pad_x(n); var w := pad_w(); j.box(Vector3(w, .16, 2.8), c, Vector3(x, .06, .2), Vector3.ZERO, .07); j.box(Vector3(w - .5, .18, 2.3), Color("#fbf6ea"), Vector3(x, .07, .2), Vector3.ZERO, .05); j.box(Vector3(w * .5, .2, .4), c, Vector3(x, .08, .2), Vector3.ZERO, .04); j.box(Vector3(.4, .2, w * .4), c, Vector3(x, .08, .2), Vector3.ZERO, .04); for s: float in [-1.0, 1.0]: j.ball(.17, Color("#ffe27a"), Vector3(x + s * (w / 2 - .12), .2, 1.5))
	j.bake(self, .6)
	for i in ids:
		var h := Node3D.new(); add_child(h); cans[i] = h; var c := Game.me.color(i); var a := Junk.new(); a.tube(.46, .46, 1.0, c, Vector3(0, -.05, 0), Vector3.ZERO, 20); a.tube(.47, .47, .34, Color("#fbf6ea"), Vector3(0, -.08, 0), Vector3.ZERO, 20); for y: float in [-.53, .43]: a.tube(.49, .49, .08, Color("#cfd6da"), Vector3(0, y, 0), Vector3.ZERO, 20)
		a.tube(.2, .32, .24, Color("#6b737a"), Vector3(0, -.66, 0), Vector3.ZERO, 14); for s: float in [-1.0, 1.0]: a.box(Vector3(.32, .5, .1), c.darkened(.2), Vector3(s * .56, -.42, 0), Vector3(0, 0, s * .3), .05)
		a.bake(h, .3); var f := Fig.of(i); f.scale = Vector3.ONE * .82; f.position = Vector3(0, .42, 0); f.set_dark(dark()); h.add_child(f); figs[i] = f
		var fl := Node3D.new(); fl.position = Vector3(0, -.78, 0); h.add_child(fl); Make.add(fl, Make.tube(.24, .02, 1.0, 10), Make.mat(Color("#ff8a2a"), .5, 1.6), Vector3(0, -.5, 0)); Make.add(fl, Make.tube(.13, .01, .6, 10), Make.mat(Color("#fff0a0"), .5, 2.2), Vector3(0, -.3, .08)); flames[i] = fl
		var ls := []; for k in 3: ls.append(Make.add(self, Make.tube(.055, .055, 1, 6), Make.mat(Color("#f2e6c8"), .8)))
		lines[i] = ls; var mg := Junk.new(); mg.box(Vector3(.5, .18, .24), Color("#d9432f"), Vector3(0, .1, 0), Vector3.ZERO, .07); for s: float in [-1.0, 1.0]: mg.box(Vector3(.17, .3, .24), Color("#d9432f"), Vector3(s * .165, -.04, 0), Vector3.ZERO, .05); mg.box(Vector3(.18, .12, .25), Color("#eef2f4"), Vector3(s * .165, -.2, 0), Vector3.ZERO, .03)
		var m := Node3D.new(); add_child(m); mg.bake(m, .3); beads[i] = m
func view(dt: float) -> void:
	show_slots(dt)
	for n in ids.size():
		var i: int = ids[n]; var v: Array = S.v[n]; var h: Node3D = cans[i]; glide(h, p_of(S.d, n * 4), a_of(S.d, n * 4), dt, .9); var f: Fig = figs[i]; var fl: Node3D = flames[i]; var on := float(v[0] & 1); fl.scale = fl.scale.lerp(Vector3.ONE * maxf(.01, on * (1 + sin(time * 70 + n) * .18)), 1 - exp(-26 * dt)); fl.visible = fl.scale.x > .05
		if Game.me.flow.phase == "play": f.mood = "stun" if v[0] & 2 else "cheer" if v[0] & 4 else ""
		var p := h.position + h.basis.y * -.6 + Vector3(0, 0, 0); var m: Node3D = beads[i]
		for k in 3:
			var q := v3(p_of(S.d, n * 4 + 1 + k), .9 - k * .15); var e: Vector3 = lines[i][k].get_meta("e", q); e = q if e.distance_to(q) > 4 else e.lerp(q, 1 - exp(-32 * dt)); lines[i][k].set_meta("e", e); var d := e - p; var l := maxf(.05, d.length()); var y := d / l; var x := y.cross(Vector3.BACK).normalized(); lines[i][k].transform = Transform3D(Basis(x, y * l, x.cross(y)), (p + e) / 2); if k == 2: m.position = e; m.rotation.z = lerp_angle(m.rotation.z, atan2(-y.x, y.y) + PI, .3)
			p = e
