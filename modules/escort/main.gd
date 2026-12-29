extends Shooter
# Push the Cart: one cart with a birthday cake in the middle, both teams push it towards the other side. More toys at the cart = faster.
# S.s: metres along the track (red start 0, blue start end)   S.n: how many of each team stand at it   S.ph: 0 choose, 1 push
const NEAR := 3.3
var want := {}

func setup() -> void:
	base("escort", [{"name": ["Soup Doc: heals", "Suppendoktor: heilt"], "guns": [SGuns.no("smg"), SGuns.no("cork")], "ab": "heal", "abn": -1, "abcd": 12.0, "hp": 115}, {"name": ["Pot Lid: shield", "Topfdeckel: Schild"], "guns": [SGuns.no("corn"), SGuns.no("cork")], "ab": "shield", "abn": -1, "abcd": 10.0, "hp": 175, "spd": .9}, {"name": ["Zip: dash", "Flitzer: Sprint"], "guns": [SGuns.no("band"), SGuns.no("pan")], "ab": "dash", "abn": -1, "abcd": 4.5, "hp": 100, "spd": 1.06}])
	again = 4.5; var n := [0, 0]; for i in ids: n[team[i]] += 1
	S.merge({"s": m.path_len / 2, "n": [0, 0], "ph": 0, "stop": true, "mute": true, "sec": {}, "v": 0.0}); _place()
	for i in ids: pl[i]["plus"] = 1.0 + .45 * maxf(0, float(n[1 - team[i]]) / maxf(1, n[team[i]]) - 1); set_kit(i, rng.randi() % 3); spawn(i, 0.0); _choose(i)

func _choose(i: int) -> void: ask(i, {"t": "choice", "q": ["Who do you want to be?", "Wer willst du sein?"], "o": K.kits.map(func(k: Dictionary) -> Array: return k.name), "botspeed": .3})
func on_answer(id: int, v: Variant) -> void:
	want[id] = int(v)
	if S.ph == 0 or not pl[id].on: set_kit(id, int(v))
func bot_answer(id: int, _f: Dictionary) -> Variant:
	for k in [0, 1, 2]: if not ids.any(func(i: int) -> bool: return i != id and team[i] == team[id] and pl[i].kit == k): return k
	return rng.randi() % 3
func _place() -> void: var a := m.on_path(S.s); var b := m.on_path(minf(m.path_len, S.s + .8)); S["cart"] = a; if a.distance_to(b) > .1: S["cd"] = (b - a).normalized()

func rules(dt: float) -> void:
	if S.ph == 0:
		if time > 6: S.ph = 1; S.stop = false; S.mute = false; Game.me.unask(); snd("go"); for i in ids: pl[i].hp = kit(i).hp * pl[i].plus; pl[i].max = pl[i].hp
		return
	var d := {}; var n := [0, 0]
	for i in ids:
		if not pl[i].on: d[i] = ceili(pl[i].back - time)
		elif pl[i].p.distance_to(S.cart) < NEAR: n[team[i]] += 1
	S["sec"] = d; S["n"] = n; var diff: int = n[0] - n[1]; var late := 1.0 + .5 * time / limit
	var goal_v := signf(diff) * (.75 + .3 * (absi(diff) - 1)) * (.6 if n[0] and n[1] else 1.0) * late
	var ahead: float = (S.s / m.path_len * 2 - 1) * signf(diff); if ahead > .3: goal_v *= lerpf(1.0, .6, minf(1, (ahead - .3) / .5))      # the last metres are uphill
	S["v"] = move_toward(S.v, goal_v, dt * 2.5); S["s"] = clampf(S.s + S.v * dt, 0, m.path_len); _place()
	for x in S.sm:                       # soup kitchen
		if x[2] > 0: for i in alive(x[2] - 1): if pl[i].p.distance_to(x[0]) < 3.6: pl[i].hp = minf(pl[i].max, pl[i].hp + 22 * dt)
	if S.s >= m.path_len or S.s <= 0: over = true; fx("say", [["Red delivers the cake!", "Rot liefert den Kuchen!"] if S.s > 0 else ["Blue delivers the cake!", "Blau liefert den Kuchen!"], Game.TEAMS[0 if S.s > 0 else 1].lightened(.25)]); snd("win")

func killed(id: int, _by: int, _gun: int) -> void: if not Game.is_bot(Game.me.seat(id)): _choose(id)
func spawn(id: int, safe := 1.5) -> void:
	if S.get("ph", 0): Game.me.unask(id)
	super(id, safe)
func rank() -> Array: return rank_teams(S.s, m.path_len - S.s)
func hud_text() -> Array:
	if S.ph == 0: return [[["Pick someone", "Such dir jemanden aus"], UI.GOLD]]
	var n: Array = S.n; if n[0] == n[1]: return [[["Nobody moves the cart", "Keiner bewegt den Karren"] if n[0] == 0 else ["Tug of war!", "Unentschieden am Karren!"], UI.CREAM]]
	var t := 0 if n[0] > n[1] else 1; return [[["Red pushes  ×%d" % (n[0] - n[1]), "Rot schiebt  ×%d" % (n[0] - n[1])] if t == 0 else ["Blue pushes  ×%d" % (n[1] - n[0]), "Blau schiebt  ×%d" % (n[1] - n[0])], Game.TEAMS[t].lightened(.3)]]
func hud_marks() -> Array: return [[S.cart, "◆", UI.GOLD]]
func hud_draw(h: SHud) -> void:          # the way of the cart
	var w := 620.0; var x := h.size.x / 2 - w / 2; var y := 92.0; var k: float = S.s / maxf(1, m.path_len); h.box(Rect2(x - 5, y - 5, w + 10, 30), UI.DARK, 15); h.box(Rect2(x, y, maxf(20, w * k), 20), Game.TEAMS[0], 10); h.box(Rect2(x + w * k, y, maxf(20, w * (1 - k)), 20), Game.TEAMS[1], 10)
	h.draw_line(Vector2(x + w / 2, y), Vector2(x + w / 2, y + 20), UI.DARK, 3); h.draw_circle(Vector2(x + w * k, y + 10), 21, UI.DARK); h.draw_circle(Vector2(x + w * k, y + 10), 16, UI.GOLD)

func goal(id: int, b: SBot) -> Dictionary:
	if S.ph == 0: return {"p": pl[id].p, "stay": true}
	var a := id * 2.4 + int(time / 5) * 1.3; var c: Vector3 = S.cart; var p := c + Vector3(cos(a), 0, sin(a)) * 2.3; var i := m.cell(p)
	if i < 0 or not m.open(i) or m.height(i) > c.y + .6: p = c + (pl[id].p - c).limit_length(2.0)
	var home: Array = m.spawns["b" if team[id] == 0 else "a"]
	return {"p": p, "stay": pl[id].p.distance_to(c) < NEAR - .3, "look": home[0][0] + Vector3.UP * 1.3, "run": pl[id].p.distance_to(c) > 14 and not b._vis}
