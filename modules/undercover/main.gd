extends Arena
# Seats use figures from the crowd: slot[seat] = figure number. Pictures only know figure numbers.
const LAMPS := [Vector3(-13, 0, -7), Vector3(13, 0, -7), Vector3(0, 0, 0), Vector3(-13, 0, 7), Vector3(13, 0, 7)]
var slot := {}
var ai := {}
var got := {}
var kills := {}
var down := []
var crowd := {}
var bulbs := []
var glow := [0.0, 0.0, 0.0, 0.0, 0.0]
var ring_: Node3D
var thin := 0.0                    # late in the match the crowd goes home
var late := false
const R := Vector2(17, 11)
func alive() -> Array: return pl.keys().filter(func(f: int) -> bool: return pl[f].on)      # the whole crowd counts
func setup() -> void:
	area = Rect2(-15, -9, 30, 18); var n := 26 + ids.size() * 2; var a := range(1000, 1000 + n); a.shuffle()
	for k in n: add_pl(1000 + k, Vector3(rng.randf_range(-14, 14), 0, rng.randf_range(-8, 8)), rng.randf() * TAU); ai[1000 + k] = {"t": rng.randf() * 2, "d": Vector2.ZERO}
	for i in ids.size(): slot[ids[i]] = a[i]; got[ids[i]] = []; kills[ids[i]] = 0; ai.erase(a[i])
	K = {"n": n, "slot": slot}; S = {"g": {}, "k": kills}; pack()
func pack() -> void:                 # 6 bytes each, the crowd is large
	var b := PackedByteArray(); b.resize(K.n * 6)
	for k in K.n: var o: Dictionary = pl[1000 + k]; var q: int = k * 6; b.encode_u16(q, int(clampf(o.p.x + R.x, 0, 34) * 1900)); b.encode_u16(q + 2, int(clampf(o.p.z + R.y, 0, 22) * 2900)); b[q + 4] = int(fposmod(o.f, TAU) / TAU * 255); b[q + 5] = int(o.on) * ALIVE | int(o.stun > 0) * STUN | mini(15, int(Vector2(o.v.x, o.v.z).length() * 2)) << 4
	S["q"] = b
func tick(dt: float) -> void:
	for i in ids:
		var f: int = slot[i]; var p := pad(i)
		if not pl[f].on: continue
		walk(f, p, dt, 5.2 if p.down(1) else 2.7, 40)
		if p.hit[0] and pl[f].stun <= 0:
			for h in shove(f, 1.9, 11, 1.0, 1.6):
				var v: Variant = slot.find_key(h)
				if v != null: caught(v, i)
				else: pl[f].stun = 1.8; snd("wrong"); fx("at", [pl[h].p, ["Hey!", "He!"]])                 # hitting the innocent hurts and gives you away
		for l in 5: if pl[f].p.distance_to(LAMPS[l]) < 1.7 and not l in got[i]: got[i].append(l); fx("lamp", [l]); snd("ding", .7 + got[i].size() * .15); if got[i].size() == 4: fx("say", [["Somebody needs just one more lamp!", "Jemandem fehlt nur noch eine Lampe!"], UI.ORANGE])
		if got[i].size() == 5: over = true; fx("say", [Game.me.nm(i) + "!", Game.me.color(i)]); fx("burst", [pl[f].p + Vector3.UP, Game.me.color(i), 40]); snd("win")
	if time > limit - 45:
		if not late: late = true; fx("say", [["The crowd goes home!", "Die Menge geht nach Hause!"]]); snd("gong")
		thin -= dt; if thin <= 0 and ai.size() > 5: thin = 1.6; var x: int = ai.keys()[rng.randi() % ai.size()]; ai.erase(x); pl[x].on = false; fx("burst", [pl[x].p + Vector3.UP, Color("#a99c86"), 8]); snd("pop")
	for f in ai:
		var o: Dictionary = ai[f]; o.t -= dt
		if o.t <= 0:
			o.t = rng.randf_range(.5, 2.6); o.d = Vector2.RIGHT.rotated(rng.randf() * TAU) if rng.randf() < .68 else Vector2.ZERO
			if rng.randf() < .3: var l: Vector3 = LAMPS[rng.randi() % 5] - pl[f].p; o.d = Vector2(l.x, l.z).normalized(); o.t = 3
		var q := Pad.new(); q.move = o.d; walk(f, q, dt, 2.7, 40)
	bump(.6); var c := {}; for i in ids: c[i] = got[i].size()
	S.g = c; S.k = kills; pack()
func caught(v: int, by: int) -> void:              # the caught one loses a lamp and slips into another figure
	kills[by] += 1; var h: int = slot[v]; fx("say", [[Game.me.nm(v) + " got caught!", Game.me.nm(v) + " ist aufgeflogen!"], Game.me.color(v)]); fx("burst", [pl[h].p + Vector3.UP, Game.me.color(v), 30]); fx("shake", [.4]); snd("coin")
	if got[v]: got[v].pop_back()
	var free := ai.keys().filter(func(f: int) -> bool: return pl[f].p.distance_to(pl[h].p) > 6); if free.is_empty(): free = ai.keys()
	if free: slot[v] = free[rng.randi() % free.size()]; ai.erase(slot[v]); ai[h] = {"t": 3.0, "d": Vector2.ZERO}; pl[h].stun = 2.0; touch()
func rank() -> Array: return rank_by(func(i: int) -> int: return (1000 if got[i].size() == 5 else 0) + got[i].size() * 2 + kills[i] * 2)
func chip(id: int) -> String: return "✹%d" % S.get("k", {}).get(id, 0) + (" " + "●".repeat(S.get("g", {}).get(id, 0)) if Game.me.flow.phase != "play" or Game.me.own_screen() == id else "")
func bot(id: int, p: Pad, _dt: float) -> void:
	var f: int = slot[id]; var t: float = mem(f, "t", 0.0)
	if time > t:
		var open := range(5).filter(func(l: int) -> bool: return not l in got[id]); remember(f, "t", time + rng.randf_range(1.5, 4)); var r := rng.randf()
		remember(f, "to", LAMPS[open[rng.randi() % open.size()]] if r < .55 and open else Vector3(rng.randf_range(-14, 14), 0, rng.randf_range(-8, 8))); remember(f, "w", r > .85)
	if mem(f, "w", false): p.move = Vector2.ZERO
	else: go(f, p, mem(f, "to", Vector3.ZERO), 1)
	var e := near(f)
	if e and slot.values().has(e) and pl[e].p.distance_to(pl[f].p) < 1.7 and rng.randf() < .012: p.move = Vector2(pl[e].p.x - pl[f].p.x, pl[e].p.z - pl[f].p.z).normalized(); p.tap(0)
func build() -> void:
	area = Rect2(-15, -9, 30, 18); Make.world(self, Color("#b7a588"), Color("#efe2c8"), knob.has("dark")); camera(Vector3(0, 25, 17), Vector3(0, 0, -.2), 40); checker(15, 9, 2, Color("#d8c9a9"), Color("#cfbe9a")); decor(Junk.LAUNDRY, Color("#8a6f5a"), area, -1.3, 5)
	for l in LAMPS: Make.add(self, Make.tube(1.6, 1.7, .08), Make.mat(Color("#8c3f22"), .7), l + Vector3.UP * .04); Make.add(self, Make.tube(.08, .16, 2.4), Make.mat(Color("#4a3128")), l + Vector3.UP * 1.2); bulbs.append(Make.add(self, Make.ball(.42), Make.mat(Color("#8d8371"), .3).duplicate(), l + Vector3.UP * 2.6))
	for k in K.n: var f := Fig.make(1000 + k, 0, Color("#a99c86")); f.scale = Vector3.ONE * kn("size"); add_child(f); figs[1000 + k] = f; var a := one(k); f.position = a[0]; if knob.has("dark") and k % 3 == 0: f.set_dark(true)
	ring_ = Make.add(self, Make.ring(.55, .7), Make.mat(UI.GOLD, .3, .7), Vector3.ZERO); ring_.visible = false
func one(k: int) -> Array: var b: PackedByteArray = S.q; var q: int = k * 6; var y := b[q + 4] / 255.0 * TAU; var fl := b[q + 5]; return [Vector3(b.decode_u16(q) / 1900.0 - R.x, 0, b.decode_u16(q + 2) / 2900.0 - R.y), y, fl & 15, Vector3(sin(y), 0, cos(y)) * (fl >> 4) / 2.0]
func view(dt: float) -> void:
	var k := 1 - exp(-smooth * dt)
	for n in K.n:
		var a := one(n); var f: Fig = figs[1000 + n]; f.position = f.position.lerp(a[0], k); f.rotation.y = lerp_angle(f.rotation.y, a[1], k); f.vel = a[3]; f.visible = a[2] & ALIVE; f.mood = "stun" if a[2] & STUN else ""
	var me_ := Game.me.own_screen(); ring_.visible = K.slot.has(me_)              # with your own screen you may see who you are
	if ring_.visible: ring_.position = figs[K.slot[me_]].position + Vector3.UP * .05
	for l in 5: glow[l] = maxf(0, glow[l] - dt * .8); var m: StandardMaterial3D = bulbs[l].material_override; m.emission_enabled = true; m.emission = Color("#ffcf5a"); m.emission_energy_multiplier = glow[l] * 5
func on_fx(n: String, a: Array) -> void: super(n, a); if n == "lamp": glow[a[0]] = 1.0
