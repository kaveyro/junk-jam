extends Arena
var w := 13
var h := 11
var m := PackedByteArray()          # 0 free, 1 stone, 2 crate, 3 bomb+, 4 range+, 5 speed+
var bo: Array = []                  # [cell, time left, range, owner]
var fire := {}                      # cell -> time
var life := {}
var kills := {}
var hot := {}
var nodes := {}
var bn := {}
var died := {}
var cur := {}                       # tapping fingers of those who are out
var order: Array = []               # cells in the order the stones close in
var sd := -1.0                      # sudden death: how many stones have dropped
var stones := {}
var flames := {}
var warn := {}
var marks := {}
const LATE := 58.0
func setup() -> void:
	if ids.size() > 4: w = 17; h = 13
	elif ids.size() == 2: w = 11; h = 9
	m.resize(w * h); K = {"w": w, "h": h}
	for c in w * h: var x := c % w; var y := c / w; m[c] = 1 if x == 0 or y == 0 or x == w - 1 or y == h - 1 or (x % 2 == 0 and y % 2 == 0) else 2 if rng.randf() < (.5 if ids.size() == 2 else .68) else 0
	var sp := spots()
	for i in ids.size():
		var c: int = sp[i]; add_pl(ids[i], pos(c)); pl[ids[i]].merge({"n": 1, "r": 2, "s": 0}); life[ids[i]] = 3; kills[ids[i]] = 0
		for d in [0, 1, -1, w, -w]: if m[c + d] == 2: m[c + d] = 0
	fence = false; spiral(); put()
func put() -> void: S = {"m": m, "b": bo, "f": fire, "l": life, "d": floori(sd), "c": cur}; pack()
func spiral() -> void:              # inwards ring by ring, the 5 x 3 in the middle goes last
	order = []
	for r in range(1, h / 2 - 1):
		for x in range(r, w - r): order.append(r * w + x)
		for y in range(r + 1, h - r): order.append(y * w + w - 1 - r)
		for x in range(w - 2 - r, r - 1, -1): order.append((h - 1 - r) * w + x)
		for y in range(h - 2 - r, r, -1): order.append(y * w + r)
	var mid := w * (h / 2) + w / 2; var rest := range(w * h).filter(func(c: int) -> bool: var x := c % w; var y := c / w; return x > 0 and y > 0 and x < w - 1 and y < h - 1 and c != mid and not order.has(c)); rest.sort_custom(func(a: int, b: int) -> bool: return pos(a).length() > pos(b).length()); order.append_array(rest)
func lose(i: int) -> void:
	var o: Dictionary = pl[i]; life[i] -= 1; o.on = false; o.cd = 2.0; died[i] = time; fx("boom", [o.p + Vector3.UP, 1.4]); fx("burst", [o.p + Vector3.UP, Game.me.color(i), 24]); fx("shake", [.35]); snd("wrong")
	if life[i] <= 0: cur[i] = o.p; o.cd = 3.0; fx("at", [o.p, ["Out!", "Raus!"], Game.me.color(i)])
func home(i: int) -> Vector3:        # own corner, later the free cell farthest from the others
	var c: int = spots()[ids.find(i)]; if m[c] != 1 and sd < 0: return pos(c)
	var best := pos(w * (h / 2) + w / 2); var bs := -1.0; var d := danger()
	for k in m.size():
		if solid(k) or d.has(k): continue
		var s := rng.randf(); for e in alive(): s = minf(s + 9, pl[e].p.distance_to(pos(k)))
		if s > bs: bs = s; best = pos(k)
	return best
func spots() -> Array: return [w + 1, w * (h - 1) - 2, w * 2 - 2, w * (h - 2) + 1, w + w / 2 + (w / 2 + 1) % 2, w * (h - 2) + w / 2 + (w / 2 + 1) % 2, w * (h / 2 + (h / 2 + 1) % 2) + 1, w * (h / 2 + (h / 2 + 1) % 2) + w - 2]
func pos(c: int) -> Vector3: return Vector3((c % w - (w - 1) / 2.0) * 2, 0, (c / w - (h - 1) / 2.0) * 2)
func cell(p: Vector3) -> int: return clampi(roundi(p.z / 2 + (h - 1) / 2.0), 0, h - 1) * w + clampi(roundi(p.x / 2 + (w - 1) / 2.0), 0, w - 1)
func solid(c: int) -> bool: return m[c] in [1, 2]
func tick(dt: float) -> void:
	for i in ids:
		var o: Dictionary = pl[i]
		if not o.on:
			o.cd -= dt
			if life[i] > 0: if o.cd <= 0: o.on = true; o.p = home(i); o.safe = 2.5; o.v = Vector3.ZERO; fx("wave", [o.p, 2.0, Game.me.color(i)])
			if life[i] <= 0:
				var q := pad(i); cur[i] = (cur[i] + Vector3(q.move.x, 0, q.move.y) * 11 * dt).clamp(pos(w + 1), pos(w * (h - 1) - 2)); var k := cell(cur[i])
				if q.hit[0] and o.cd <= 0 and not solid(k) and not bo.any(func(b: Array) -> bool: return b[0] == k): bo.append([k, 2.3, 1, i]); o.cd = 5.0; snd("tick")
			continue
		var old: Vector3 = o.p; walk(i, pad(i), dt, 5.2 + o.s * .8, 90); var c := cell(o.p)
		for dy in [-1, 0, 1]: for dx in [-1, 0, 1]:
			var k: int = c + dy * w + dx
			if k < 0 or k >= m.size(): continue
			var bomb := bo.any(func(b: Array) -> bool: return b[0] == k) and cell(old) != k
			if solid(k) or bomb: var q := pos(k); o.p = push_out(o.p, Rect2(q.x - 1, q.z - 1, 2, 2), .72)
		if m[c] > 2: fx("at", [o.p, [["+1 bomb", "+1 Bombe"], ["Bigger bang", "Mehr Wumms"], ["Faster", "Schneller"]][m[c] - 3], UI.GOLD]); o[["n", "r", "s"][m[c] - 3]] += 1; m[c] = 0; snd("coin")
		if pad(i).hit[0] and bo.filter(func(b: Array) -> bool: return b[3] == i).size() < o.n and not bo.any(func(b: Array) -> bool: return b[0] == c): bo.append([c, 2.3, o.r, i]); snd("tick")
	var q := []
	for b in bo.duplicate(): b[1] -= dt; if b[1] <= 0 or fire.has(b[0]): q.append(b)
	for b in q: blow(b)
	for c in fire.keys():
		fire[c] -= dt
		for i in ids:
			var o: Dictionary = pl[i]
			if o.on and o.safe <= 0 and cell(o.p) == c:
				lose(i); if hot[c] != i: kills[hot[c]] += 1; fx("at", [pl[hot[c]].p if pl[hot[c]].on else o.p, "✹ +1", Game.me.color(hot[c]).lightened(.3)])
		if fire[c] <= 0: fire.erase(c)
	if time > LATE:
		if sd < 0: fx("say", [["The walls close in!", "Die Wände rücken an!"], UI.ORANGE]); snd("gong"); sd = 0
		var was := int(sd); sd += dt * (2.2 + order.size() / 60.0)
		for k in range(was, mini(int(sd), order.size())):
			var c: int = order[k]; if m[c] == 1: continue
			m[c] = 1; snd("kick", .7); bo = bo.filter(func(b: Array) -> bool: return b[0] != c)
			for i in alive(): if cell(pl[i].p) == c: lose(i)
	put()
	if ids.filter(func(i: int) -> bool: return life[i] > 0).size() < 2 or sd >= order.size() + 9: over = true
func blow(b: Array) -> void:
	bo.erase(b); fx("boom", [pos(b[0]) + Vector3.UP * .6, 1.6]); fx("shake", [.18]); fire[b[0]] = .45; hot[b[0]] = b[3]
	for d: int in [1, -1, w, -w]:
		for k in range(1, b[2] + 1):
			var c: int = b[0] + d * k
			if m[c] == 1: break
			fire[c] = .45; hot[c] = b[3]
			if m[c] == 2: m[c] = 3 + rng.randi() % 3 if rng.randf() < .34 else 0; break
			if m[c] > 2: m[c] = 0
func rank() -> Array: return rank_by(func(i: int) -> int: return life[i] * 1000 + kills[i] * 10 if life[i] > 0 else int(died[i]))
func chip(id: int) -> String: var n_: int = S.get("l", {}).get(id, 3); return "♥".repeat(n_) if n_ > 0 else "✕"
func danger() -> Dictionary:
	var d := {}
	for c in fire: d[c] = 0.0
	if sd >= 0: for k in range(int(sd), mini(int(sd) + 7, order.size())): d[order[k]] = .6 + (k - sd) * .3
	for b in bo:
		d[b[0]] = minf(d.get(b[0], 9), b[1])
		for s: int in [1, -1, w, -w]:
			for k in range(1, b[2] + 1):
				var c: int = b[0] + s * k
				if solid(c): break
				d[c] = minf(d.get(c, 9), b[1])
	return d
func path(c: int, d: Dictionary, good: Callable) -> int:       # first step to the nearest good cell
	var seen := {c: c}; var q := [c]
	while q:
		var x: int = q.pop_front()
		if good.call(x):
			while seen[x] != c and seen[x] != x: x = seen[x]
			return x
		for s in [1, -1, w, -w]:
			var y: int = x + s
			if seen.has(y) or solid(y) or bo.any(func(b: Array) -> bool: return b[0] == y) or d.get(y, 9) < .5: continue
			seen[y] = x; q.append(y)
	return -1
func bot(id: int, p: Pad, _dt: float) -> void:
	var o: Dictionary = pl[id]
	if not o.on:
		if life[id] <= 0 and cur.has(id): var e := near(id); p.move = Vector2.ZERO; if e: var v: Vector3 = pl[e].p + Vector3(sin(time + id), 0, cos(time * 1.3 + id)) * 2 - cur[id]; p.move = Vector2(v.x, v.z).limit_length(1); if v.length() < 1.5 and rng.randf() < .02: p.tap(0)
		return
	var c := cell(o.p); var d := danger()
	if int(time * 60 + id * 3) % 8 == 0:
		var t := -1
		if d.has(c): t = path(c, d, func(x: int) -> bool: return not d.has(x))
		else:
			var tgt := func(x: int) -> bool:
				for s: int in [1, -1, w, -w]: if m[x + s] == 2 or ids.any(func(e: int) -> bool: return e != id and pl[e].on and cell(pl[e].p) in [x + s, x + 2 * s] and not solid(x + s)): return not d.has(x)
				return m[x] > 2
			if tgt.call(c) and m[c] <= 2 and bo.filter(func(b: Array) -> bool: return b[3] == id).is_empty():
				bo.append([c, 2.3, o.r, id]); var dd := danger(); bo.pop_back()       # only if there is a way out afterwards
				if path(c, d, func(x: int) -> bool: return not dd.has(x)) >= 0 and rng.randf() < .5: p.tap(0)
			t = path(c, d, tgt) if not bo.any(func(b: Array) -> bool: return b[3] == id) else c
			if t >= 0 and t != c and d.has(t): t = c
		remember(id, "to", t if t >= 0 else c)
	go(id, p, pos(mem(id, "to", c)), .12)
func brick(j: Junk, c: int, p: Vector3) -> void:
	var g: Color = [Color("#d9564a"), Color("#e9b23c"), Color("#3f8fb0"), Color("#5da564")][(c * 7 + c / w * 3) % 4]; var x := c % w; var y := c / w
	if x == 0 or y == 0 or x == w - 1 or y == h - 1: j.box(Vector3(1.96, 1.3, 1.96), Color("#b98552").darkened(.08 * ((x + y) % 2)), p + Vector3.UP * .65, Vector3.ZERO, .14)
	else: j.box(Vector3(1.9, 1.6, 1.9), g, p + Vector3.UP * .8, Vector3.ZERO, .16); j.box(Vector3(1.3, .06, 1.3), g.lightened(.22), p + Vector3.UP * 1.6, Vector3.ZERO, .02)
func build() -> void:
	w = K.w; h = K.h; spiral(); Make.world(self, Color("#6d7fa8"), Color("#e6d9c6"), knob.has("dark")); camera(Vector3(0, w * 2.12 if w > 11 else 25.0, h * 1.35), Vector3(0, 0, -.35), 40); checker(w, h, 2, Color("#d9cfae"), Color("#cbbf98")); area = Rect2(-w, -h, w * 2, h * 2); decor(Junk.TOYS, Color("#7d5a44"), area, -1.3, 3); make_figs()
	var j := Junk.new(); var cr := Junk.new(); for x: float in [0.0]: cr.box(Vector3(1.8, 1.5, 1.8), Color("#cf9a60"), Vector3.ZERO, Vector3.ZERO, .1)
	for y: float in [-.35, .35]: cr.box(Vector3(1.86, .2, 1.86), Color("#a2703f"), Vector3(0, y, 0), Vector3.ZERO, .04)
	cr.box(Vector3(.22, .06, 1.8), Color("#a2703f"), Vector3(0, .75, 0), Vector3(0, .78, 0), .02); var proto := cr.bake(self); proto.visible = false
	for c in w * h:
		if S.m[c] == 1: brick(j, c, pos(c)); stones[c] = 1
		elif S.m[c] == 2: var b := MeshInstance3D.new(); b.mesh = proto.mesh; b.material_override = proto.material_override; b.position = pos(c) + Vector3.UP * .75; b.rotation.y = PI / 2 * (c % 4); add_child(b); nodes[c] = b
	j.bake(self, .6)
	for i in ids: marks[i] = Make.add(self, Make.ring(.6, .85), Make.mat(Game.me.color(i), .3, .8), Vector3(0, 1.7, 0)); marks[i].visible = false
func view(dt: float) -> void:
	show_figs(dt)
	for c in w * h:
		var v: int = S.m[c]
		if v == 1 and not stones.has(c): stones[c] = 1; var j := Junk.new(); brick(j, c, Vector3.ZERO); var q := j.bake(self, .6); q.position = pos(c) + Vector3.UP * 9; q.create_tween().tween_property(q, "position:y", 0.0, .22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); if nodes.has(c): nodes[c].queue_free(); nodes.erase(c)
		var k: int = nodes[c].get_meta("k", 2) if nodes.has(c) else 0
		if v == 1 or v == k: continue
		if nodes.has(c): nodes[c].queue_free(); nodes.erase(c); if k == 2: FX.burst(self, pos(c) + Vector3.UP, Color("#c98d53"), 10)
		if v > 2: var i := v - 3; nodes[c] = Make.box(self, Vector3(1.1, .35, 1.1), [Color("#2b2b38"), Color("#ff6a2a"), Color("#35c8d8")][i], pos(c) + Vector3.UP * .3, .1); nodes[c].set_meta("k", v); Make.label(nodes[c], ["●", "✹", "»"][i], Vector3(0, .5, 0), 60)
	var seen := {}
	for b in S.b:
		seen[b[0]] = 1
		if not bn.has(b[0]): var x := Make.add(self, Make.ball(.62), Make.mat(Color("#23232e"), .25), pos(b[0]) + Vector3.UP * .62); Make.add(x, Make.tube(.16, .2, .25), Make.mat(Color("#8a8a99")), Vector3(0, .65, 0)); Make.add(x, Make.ball(.12), Make.mat(Color("#ffcf3f"), .3, 4), Vector3(0, .85, 0)); x.material_override = x.material_override.duplicate(); bn[b[0]] = x
		var u: float = 1 - b[1] / 2.3; bn[b[0]].scale = Vector3.ONE * (.75 + .15 * b[2] / (b[2] + 1.0) + .25 * u + .1 * sin(b[1] * (12 + 26 * u))); bn[b[0]].material_override.albedo_color = Color("#23232e").lerp(Color("#ff3a20"), 1.0 if b[1] < .55 and fmod(b[1], .16) < .08 else 0.0)
	for c in bn.keys(): if not seen.has(c): bn[c].queue_free(); bn.erase(c)
	sync(flames, S.f.keys().map(func(c: int) -> Array: return [c]), func(a: Array) -> Node3D: var o := Node3D.new(); o.position = pos(a[0]); add_child(o); Make.add(o, Make.ball(.95), Make.mat(Color("#ff7a22"), .4, 1.3), Vector3.UP * .5); Make.add(o, Make.ball(.6), Make.mat(Color("#ffe08a"), .4, 1.6), Vector3(0, .95, .1)); return o)
	for c in S.f: if flames.has(c): var q: Node3D = flames[c]; var u: float = S.f[c] / .45; q.scale = Vector3.ONE * (.25 + .85 * sin(clampf(u * 1.1, 0, 1) * PI * .85 + .3)); q.rotation.y += dt * 9
	var soon := []
	if S.d >= 0: for k in range(S.d, mini(S.d + 7, order.size())): if S.m[order[k]] != 1: soon.append([order[k], k - S.d])
	sync(warn, soon, func(a: Array) -> Node3D: return Make.add(self, Make.round_box(Vector3(1.8, .05, 1.8), .1), Make.mat(Color("#ff4a2a"), .4, .8), pos(a[0]) + Vector3.UP * .05))
	for a in soon: warn[a[0]].scale = Vector3(1, 1, 1) * (1.0 - a[1] * .1)
	for i in ids: marks[i].visible = S.c.has(i); if S.c.has(i): marks[i].position = marks[i].position.lerp(S.c[i] + Vector3.UP * 1.75, .3)
