extends Slap
# Everyone rides an iron ball on a rope below a rail. Whoever touched a piece last (also through other pieces) gets the point when it breaks.
const RAIL := 14.0
const SH := [[-13.2, -.5, 6.4], [-6.6, 3.6, 5.0], [0.0, -1.6, 6.6], [6.6, 3.6, 5.0], [13.2, -.5, 6.4]]
const WARE := ["vase", "cup", "plates", "teapot", "cup", "vase", "plates", "duck"]
var pl := {}
var pts := {}
var who := {}                                 # body -> [seat, time]
var restock := 7.0
var sale := false
# picture
var ropes := {}
var cars := {}
var pets := {}

func br() -> float: return .85 * clampf(kn("size"), .75, 1.3)
func setup() -> void:
	start(-17)
	for s: Array in SH: ph.body(Vector2(s[0], s[1] - .25), [Phys.box(s[2], .5)], {"type": 0, "fr": .8})
	for s: float in [-1.0, 1.0]: ph.body(Vector2(s * 18.6, 5), [Phys.box(1, 40)], {"type": 0, "re": .5})
	for n in ids.size():
		var x := (n - (ids.size() - 1) / 2.0) * 32.0 / ids.size(); var c := ph.body(Vector2(x, RAIL), [Phys.box(.5, .3)], {"type": 1, "layer": 0, "mask": 0}); var b := ph.body(Vector2(x, RAIL - 5), [Phys.ball(br())], {"dens": 2.6, "re": .45, "fr": .3, "ld": .12, "ad": 2.0, "tag": ids[n]})
		pl[ids[n]] = {"c": c, "b": b, "r": ph.rod(c, b, ph.pos[c], ph.pos[b], 5.0, true), "l": 5.0, "cd": 0.0, "goal": 0, "gt": 0.0, "s": 1.0}; pts[ids[n]] = 0
	stock(true); for k in 80: ph.step(1.0 / 60)
	pack()

func stock(all := false) -> void:
	for n in SH.size():
		var s: Array = SH[n]; var free_ := []; var cnt := int(s[2] / 1.45)
		for k in cnt: var x: float = s[0] + (k - (cnt - 1) / 2.0) * 1.45; if not ph.find_at(Vector2(x, s[1] + .7), .6): free_.append(x)
		if free_.size() < (1 if all else cnt - 1): continue
		for x: float in free_:
			var k: String = WARE[rng.randi() % WARE.size()]; if n == 2 and absf(x - s[0]) < .1 or not all and rng.randf() < .05: k = "gold"
			put(ph.body(Vector2(x, s[1] + (.9 if all else 1.4)), Prop.shapes(k), Prop.opt(k)), k)
			if not all: fx("burst", [Vector3(x, s[1] + 1.2, .8), Color.WHITE, 4])
		if not all: snd("pop", .9); break                  # one shelf at a time

func tick(dt: float) -> void:
	dt *= sqrt(kn("speed"))
	if left() < 20 and not sale: sale = true; fx("say", [["SALE! Double points!", "SCHLUSSVERKAUF! Doppelte Punkte!"], UI.GOLD]); snd("bell")
	for i in ids:
		var o: Dictionary = pl[i]; var p := pad(i); var c: int = o.c; o.cd = maxf(0, o.cd - dt); var v := move_toward(ph.vel[c].x, p.move.x * 10.5, 30 * dt)
		if absf(ph.pos[c].x + v * dt) > 17.0: v = 0.0
		ph.vel[c] = Vector2(v, 0); o.l = clampf(o.l + p.move.y * 8.5 * dt, 2.6, 15.2); ph.rod_len[o.r] = move_toward(ph.rod_len[o.r], o.l, 9 * dt); ph.wake(o.b)
		if p.hit[0] and o.cd <= 0: o.cd = 1.3; var d := ph.pos[o.b] - ph.pos[c]; var tn := d.orthogonal().normalized(); var s := signf(ph.vel[o.b].dot(tn)); if absf(p.move.x) > .3: s = signf(p.move.x) * signf(tn.x); ph.vel[o.b] += tn * s * 11; snd("whoosh", .8); fx("act", [i, "punch"])
	restock -= dt
	if restock <= 0: restock = 1.6 if sale else 2.6; stock()
	ph.step(dt); thuds(dt, 4.0)
	for k in ph.ca.size():                                  # guilt travels from piece to piece
		if ph.ci[k] <= 0: continue
		var a := ph.ca[k]; var b := ph.cb[k]; var sa := blame(a); var sb := blame(b)
		if ph.tag[a] is int and ph.type[b] == 2 and not ph.tag[b] is int: who[b] = [ph.tag[a], time]
		elif ph.tag[b] is int and ph.type[a] == 2 and not ph.tag[a] is int: who[a] = [ph.tag[b], time]
		elif sa and not sb and ph.type[b] == 2 and ph.vel[a].length() > 1.0: who[b] = [sa, time]
		elif sb and not sa and ph.type[a] == 2 and ph.vel[b].length() > 1.0: who[a] = [sb, time]
	for h: Array in ph.hits:
		if ph.tag[h[0]] is int and ph.tag[h[1]] is int and h[3] > 5: fx("shake", [.25]); snd("gong", 1.6); fx("burst", [v3(h[2], .8), UI.GOLD, 10])
		for b: int in [h[0], h[1]]: if h[3] > 13 and slots.has(b): smash(b)
	for s in slots.size(): if slots[s] >= 0 and ph.pos[slots[s]].y < -5.2: smash(slots[s])
	pack()
func blame(b: int) -> int: return who[b][0] if who.has(b) and time - who[b][1] < 5 else 0
func smash(b: int) -> void:
	var s := slots.find(b); if s < 0: return
	var k: String = KINDS[slot_k[s]]; var q := ph.pos[b]; var i := blame(b); who.erase(b); toss(s); snd("glass", rng.randf_range(.9, 1.4)); fx("burst", [v3(q + Vector2(0, .3), .5), {"gold": UI.GOLD, "vase": Color("#3a78c2"), "cup": Color("#f08aa8"), "teapot": Color("#1f9a90"), "duck": Color("#f2bd2c")}.get(k, Color("#f3ecdc")), 12])
	if i: var n := (5 if k == "gold" else 1) * (2 if sale else 1); pts[i] += n; fx("at", [v3(q + Vector2(0, .6), 1), "+%d" % n, Game.me.color(i)]); if k == "gold": snd("right"); fx("shake", [.4])

func pack() -> void:
	S = {"d": pack_b(ids.map(func(i: int) -> int: return pl[i].b)), "c": ids.map(func(i: int) -> float: return snappedf(ph.pos[pl[i].c].x, .01)), "v": ids.map(func(i: int) -> Vector2: return ph.vel[pl[i].b].snapped(Vector2.ONE * .1)), "pt": ids.map(func(i: int) -> int: return pts[i])}; send_slots()
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return "%d" % S.pt[ids.find(id)] if S.has("pt") else ""

func bot(id: int, p: Pad, dt: float) -> void:
	var o: Dictionary = pl[id]; o.gt -= dt
	if o.gt < 0 or not slots.has(o.goal):
		var a := slots.filter(func(b: int) -> bool: return b >= 0); if a.is_empty(): p.move = Vector2.ZERO; return
		var best: int = a[0]; var bd := INF
		for b: int in a: var d := absf(ph.pos[b].x - ph.pos[o.c].x) + rng.randf() * 9 - (6.0 if slot_k[slots.find(b)] == KINDS.find("gold") else 0.0); if d < bd: bd = d; best = b
		o.goal = best; o.gt = rng.randf_range(2.5, 4.5); o.s = signf(ph.pos[best].x - ph.pos[o.c].x)
	var q := ph.pos[o.goal]; var c := ph.pos[o.c]; var b := ph.pos[o.b]; var want := RAIL - q.y - .1; var x: float = q.x + o.s * 3.6 - c.x
	if absf(x) < .8: o.s = -o.s
	p.move = Vector2(clampf(x, -1, 1), clampf((want - o.l) * 1.5, -1, 1))
	if absf(b.x - q.x) < 4.5 and absf(b.x - q.x) > 1.5 and signf(q.x - b.x) == signf(ph.vel[o.b].x) and rng.randf() < .06: p.tap(0)

# ---------------------------------------------------------------- picture
func build() -> void:
	Make.world(self, Color("#a83c4c"), Color("#f0cfa8"), dark(), Color("#fff1d6"), Vector3(-42, -26, 0), -18); room(Color("#e58f86"), Color("#d9776f"), -6.6, -6.0, 12, [], 38.0); camera(Vector3(0, 6.2, 35), Vector3(0, 5.5, 0), 35)
	for s: Array in SH: slab(s[2], .5, 2.6, Vector3(s[0], s[1], 0), Color("#8a5535"), Color("#f4ead2"), 0.0 if s[1] > 3 else 8.0)
	var j := Junk.new(); j.box(Vector3(42, .5, .7), Color("#6d7884"), Vector3(0, RAIL + .55, 0), Vector3.ZERO, .1); for k in 13: j.box(Vector3(.3, 1.4, .3), Color("#56606b"), Vector3(-18 + k * 3, RAIL + 1.4, 0), Vector3.ZERO, .04)
	for s: Array in SH: if s[1] > 3: for x: float in [-1.0, 1.0]: j.box(Vector3(.3, 1.5, 4.5), Color("#6a3f28"), Vector3(s[0] + x * 1.8, s[1] - .9, -2.6), Vector3.ZERO, .08)
	j.box(Vector3(60, .8, 9), Color("#7f4a30"), Vector3(0, -6.2, -1.5), Vector3.ZERO, .05); j.box(Vector3(9, 2.0, .2), Color("#f4ead2"), Vector3(0, 10.6, -5.6), Vector3(0, 0, .02), .15); j.box(Vector3(9.4, 2.4, .16), Color("#c9973f"), Vector3(0, 10.6, -5.7), Vector3(0, 0, .02), .15); j.bake(self, .7)
	var l := Make.label(self, L.t("Fine China", "Feines Porzellan"), Vector3(0, 10.6, -5.4), 120, Color("#a83c4c"), false); l.rotation.z = .02; l.outline_size = 0
	for i in ids:
		var c := Game.me.color(i); var t := Junk.new(); t.box(Vector3(1.3, .5, 1.1), c, Vector3(0, .1, 0), Vector3.ZERO, .14); for x: float in [-.4, .4]: t.tube(.22, .22, 1.2, UI.DARK, Vector3(x, .4, 0), Vector3(PI / 2, 0, 0), 12)
		cars[i] = t.bake(self); ropes[i] = Make.add(self, Make.tube(.075, .075, 1.0, 8), Make.mat(Color("#4a3a30")))
		var h := Node3D.new(); add_child(h); pets[i] = h; var b := Junk.new(); var r := br(); b.ball(r, Color("#48505a")); b.part(Make.ring(r * .86, r * 1.05), c, Vector3.ZERO, Vector3(1, 2.2, 1)); b.bake(h, .3); var f := Fig.of(i); f.scale = Vector3.ONE * 1.0 * clampf(kn("size"), .75, 1.3); f.position.y = r * .82; f.set_dark(dark()); h.add_child(f); figs[i] = f
func view(dt: float) -> void:
	show_slots(dt); var k := 1 - exp(-32 * dt)
	for n in ids.size():
		var i: int = ids[n]; var c: Node3D = cars[i]; var top := Vector3(S.c[n], RAIL, 0); c.position = c.position.lerp(top, k); var h: Node3D = pets[i]; var p := v3(p_of(S.d, n)); h.position = h.position.lerp(p, k) if h.position.distance_to(p) < 5 else p
		var d := c.position - h.position; var a := clampf(atan2(-d.x, d.y), -1.4, 1.4); h.rotation.z = lerp_angle(h.rotation.z, a, k); var l := d.length(); var y := d / l; ropes[i].transform = Transform3D(Basis(y.cross(Vector3.BACK).normalized(), y * l, Vector3.BACK), (c.position + h.position) / 2 + Vector3(0, 0, -.3))
		var f: Fig = figs[i]; var v: Vector2 = S.v[n]; f.rotation.y = lerp_angle(f.rotation.y, clampf(v.x * .15, -1.1, 1.1), .1); if Game.me.flow.phase == "play": f.mood = "scared" if v.length() > 13 else "cheer" if v.length() > 7 else "sit"
