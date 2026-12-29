extends Arena
# K.d = kind of every card, S.t = 0 face down, seat = open, -1 = gone. K.g = the golden kind.
const KINDS := ["mug", "lemon", "apple", "berry", "pot", "sock", "brick", "die", "ball", "tree", "ring", "bulb", "spool", "books", "can", "jar", "egg", "battery"]
const DX := 3.15
const DZ := 3.4
var pts := {}
var t := []
var shut := []
var own := {}
var seen := {}
var goal := {}
var deals := 0
var tiles := []
var stamp := -1
func cols() -> int: return 5 if ids.size() < 4 else 6 if ids.size() < 6 else 7
func at(k: int) -> Vector3: return Vector3((k % cols() - (cols() - 1) / 2.0) * DX, 0, (k / cols() - 1.5) * DZ)
func setup() -> void:
	area = Rect2(-11.6, -7.4, 23.2, 14.8); circle_spawn(4.5)
	for i in ids: pts[i] = 0; seen[i] = {}; goal[i] = -1
	deal(); pack()
func deal() -> void:
	deals += 1; var n := cols() * 4; var kinds := KINDS.duplicate(); var d := []
	for k in range(kinds.size() - 1, 0, -1): var j := rng.randi() % (k + 1); var x: String = kinds[k]; kinds[k] = kinds[j]; kinds[j] = x
	for k in n / 2: d.append(k); d.append(k)
	for k in range(n - 1, 0, -1): var j := rng.randi() % (k + 1); var x: int = d[k]; d[k] = d[j]; d[j] = x
	K = {"d": d, "k": kinds.slice(0, n / 2), "g": rng.randi() % (n / 2), "n": deals}; t = range(n).map(func(_k: int) -> int: return 0); shut = range(n).map(func(_k: int) -> float: return 0.0)
	for i in ids: own[i] = -1; seen[i].clear(); goal[i] = -1
	touch()
func under(p: Vector3) -> int:
	var b := 0
	for k in t.size(): if at(k).distance_squared_to(p) < at(b).distance_squared_to(p): b = k
	return b if absf(at(b).x - p.x) < DX * .52 and absf(at(b).z - p.z) < DZ * .52 else -1
func flip(id: int) -> void:
	var k := under(pl[id].p)
	if k < 0 or t[k] != 0: return
	t[k] = id; pl[id].cd = .25; shut[k] = 6.0; snd("whoosh", 1.3); fx("act", [id, "land"])
	for i in ids: if i == id or rng.randf() < .25: seen[i][k] = K.d[k]
	for j in t.size():
		if j == k or t[j] <= 0 or K.d[j] != K.d[k]: continue
		var gold: bool = K.d[k] == K.g; var who: int = t[j]; pts[id] += 3 if gold else 1; t[j] = -1; t[k] = -1
		for q in [j, k]: fx("burst", [at(q) + Vector3.UP * .6, UI.GOLD if gold else Game.me.color(id), 14])
		fx("at", [pl[id].p, "+3" if gold else "+1", UI.GOLD]); snd("win" if gold else "right", 1.1); fx("act", [id, "jump"]); own[id] = -1
		if who != id: fx("at", [pl[who].p, ["Hey!", "He!"], Color("#ff8a7a")]); fx("act", [who, "hurt"])
		return
	if own[id] >= 0 and t[own[id]] == id and own[id] != k: shut[own[id]] = .85; shut[k] = .85; own[id] = -1; snd("empty")
	else: own[id] = k
func tick(dt: float) -> void:
	for i in ids:
		walk(i, pad(i), dt, 7.6)
		if pad(i).hit[0] and pl[i].stun <= 0 and pl[i].cd <= 0: flip(i)
		if pad(i).hit[1]: shove(i, 1.9, 13, .9, .4)
	bump()
	for k in t.size():
		if t[k] <= 0: continue
		shut[k] -= dt
		if shut[k] <= 0:
			if own[t[k]] == k: own[t[k]] = -1
			t[k] = 0; snd("tick", .7)
	if t.all(func(x: int) -> bool: return x < 0):
		if left() > 25: deal(); fx("say", [["New cards!", "Neue Karten!"], UI.GOLD]); snd("gong")
		else: over = true
	S.t = t; S.s = pts; pack()
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.s[id]) if S.has("s") else "0"
func bot(id: int, p: Pad, _dt: float) -> void:
	var m: Dictionary = seen[id]; var g: int = goal[id]; p.move = Vector2.ZERO
	if g < 0 or t[g] != 0:
		g = -1; var free_ := range(t.size()).filter(func(k: int) -> bool: return t[k] == 0)
		for k: int in free_:
			if not m.has(k) or g >= 0: continue
			for j in t.size(): if j != k and t[j] >= 0 and m.get(j, -1) == m[k] and (own[id] < 0 or j == own[id] or t[j] > 0): g = k
		if g < 0 and free_: var un := free_.filter(func(k: int) -> bool: return not m.has(k)); g = (un if un else free_)[rng.randi() % (un if un else free_).size()]
		goal[id] = g
	if g >= 0 and go(id, p, at(g), .5) < .6:
		p.move = Vector2.ZERO
		if rng.randf() < .16: p.tap(0)
	elif rng.randf() < .01: p.tap(1)
func build() -> void:
	Make.world(self, Color("#c9683a"), Color("#fbe6c8"), knob.has("dark")); camera(Vector3(0, 21, 13.2), Vector3(0, 0, .5), 40); board(Vector3(24, 1, 15.4), Color("#4f8f6a"), Color("#7a4a2b")); decor(Junk.TOYS, Color("#9a6840"), Rect2(-12, -7.7, 24, 15.4)); make_figs()
func deck_() -> void:
	for x in tiles: x.n.queue_free()
	tiles.clear()
	for k in K.d.size():
		var n := Node3D.new(); add_child(n); n.position = at(k); var gold: bool = K.d[k] == K.g; Make.box(n, Vector3(2.6, .14, 2.85), Color("#2f6fae"), Vector3(0, .07, 0), .06); Make.box(n, Vector3(2.1, .04, 2.35), Color("#5f9fe0"), Vector3(0, .14, 0), .02); Make.box(n, Vector3(.8, .05, .8), UI.GOLD, Vector3(0, .15, 0), .02).rotation.y = PI / 4
		Make.box(n, Vector3(2.5, .1, 2.75), UI.GOLD if gold else Color("#fff4dc"), Vector3(0, -.04, 0), .04); var rim := Make.box(n, Vector3(2.62, .06, 2.87), Color.WHITE, Vector3(0, -.005, 0), .03); rim.material_override = StandardMaterial3D.new()
		var o := Node3D.new(); n.add_child(o); o.rotation.x = PI; o.position.y = -.1; var j := Junk.new(); j.thing(K.k[K.d[k]], Vector3.ZERO, .35, .62, K.d[k]); j.bake(o); o.visible = false; tiles.append({"n": n, "o": o, "rim": rim, "a": 0.0, "g": 0.0})
func view(dt: float) -> void:
	show_figs(dt)
	if stamp != K.n: stamp = K.n; deck_()
	var st: Array = S.get("t", [])
	for k in mini(st.size(), tiles.size()):
		var x: Dictionary = tiles[k]; x.a = move_toward(x.a, 1.0 if st[k] != 0 else 0.0, dt * 5); x.g = move_toward(x.g, 1.0 if st[k] < 0 else 0.0, dt * 2.2)
		var n: Node3D = x.n; n.rotation.x = x.a * PI; n.position.y = .02 + sin(x.a * PI) * 1.3 + x.a * .12 + maxf(0, x.g - .4) * 3; x.o.visible = x.a > .4; x.o.scale = Vector3.ONE * clampf(x.a * 2 - 1, .01, 1); n.scale = Vector3.ONE * maxf(.01, 1 - smoothstep(.45, 1, x.g)); n.visible = x.g < 1
		if st[k] > 0: x.rim.material_override.albedo_color = Game.me.color(st[k])
