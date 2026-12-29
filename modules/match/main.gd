extends Arena
const N := 4; const T := 3.7
const PIC := ["★", "♥", "♣", "♦", "♫", "☀"]
const COL := [Color("#f7c325"), Color("#ee4b3a"), Color("#3fae55"), Color("#2f7fe0"), Color("#9a5be0"), Color("#ff8a2a")]
var grid_ := []
var ph := "look"              # look, hide, call, drop
var t := 5.0
var round_ := 0
var want := 0
var lost := {}
var tiles := []
var big: Array = []
var life := {}
func setup() -> void:
	fence = false; circle_spawn(2.4); for i in ids: life[i] = 3
	deal(); pack()
func deal() -> void:
	round_ += 1; grid_.clear(); var kinds := mini(3 + round_ / 2, 6)
	for k in N * N: grid_.append(k % kinds)
	for i in range(N * N - 1, 0, -1): var j := rng.randi() % (i + 1); var x: int = grid_[i]; grid_[i] = grid_[j]; grid_[j] = x
	want = grid_[rng.randi() % (N * N)]; ph = "look"; t = maxf(2.2, 5.0 - round_ * .35); K = {"g": grid_.duplicate(), "r": round_}; put()
func put() -> void: S["h"] = ph; S["w"] = want if ph in ["call", "drop"] else -1; S["t"] = t; S["l"] = life
static func cell(p: Vector3) -> int: var x := floori(p.x / T + N / 2.0); var y := floori(p.z / T + N / 2.0); return -1 if x < 0 or y < 0 or x >= N or y >= N else y * N + x
func floor_at(p: Vector3) -> float: var c := cell(p); return -INF if c < 0 or ph == "drop" and grid_[c] != want else 0.0
func tick(dt: float) -> void:
	t -= dt * kn("speed")
	if t <= 0:
		match ph:
			"look": ph = "hide"; t = .7
			"hide": ph = "call"; t = maxf(1.7, 4.2 - round_ * .3); snd("whistle")
			"call": ph = "drop"; t = 2.2; snd("boom", 1.5); fx("shake", [.5])
			"drop":
				deal(); touch(); snd("ding"); for i in ids: if not pl[i].on and life[i] > 0: add_pl(i, Vector3(rng.randf_range(-3, 3), 6, rng.randf_range(-3, 3))); pl[i].safe = 1.0
	for i in alive():
		var o: Dictionary = pl[i]; walk(i, pad(i), dt, 6.6, 60, 9.5)
		if pad(i).hit[1]: shove(i, 1.9, 13, .8, .4)
		if o.p.y < -7: o.on = false; life[i] -= 1; lost[i] = round_; fx("boom", [Vector3(o.p.x, -2, o.p.z), 2.0]); snd("splash"); fx("at", [Vector3(o.p.x, 0, o.p.z), "-♥", Color("#ee4b3a")])
	bump(); put(); pack()
	if ids.filter(func(i: int) -> bool: return life[i] > 0).size() <= 1: over = true
func rank() -> Array: return rank_by(func(i: int) -> int: return life[i] * 1000 + lost.get(i, 0) if life[i] > 0 else lost[i])
func chip(id: int) -> String: var n: int = S.get("l", {}).get(id, 3); return "♥".repeat(n) if n > 0 else "✕"
func bot(id: int, p: Pad, _dt: float) -> void:
	p.move = Vector2.ZERO
	if ph in ["call", "drop"]:
		if mem(id, "r", 0) != round_: remember(id, "r", round_); remember(id, "ok", rng.randf() < .88 - round_ * .02); remember(id, "t", t - rng.randf_range(.2, .8))
		if t > mem(id, "t", 0.0): return
		var b := -1; var bd := INF
		for k in N * N: if (grid_[k] == want) == mem(id, "ok", true): var d: float = pl[id].p.distance_to(mid(k)); if d < bd: bd = d; b = k
		if b >= 0: go(id, p, mid(b), .7)
	elif rng.randf() < .3: go(id, p, Vector3(sin(id * 2 + time * .5), 0, cos(id * 3 + time * .4)) * 3, 1)
static func mid(k: int) -> Vector3: return Vector3((k % N + .5 - N / 2.0) * T, 0, (k / N + .5 - N / 2.0) * T)
func build() -> void:
	Make.world(self, Color("#c4763a"), Color("#fbe3b8"), false); camera(Vector3(0, 17.5, 13.5), Vector3(0, 0, -.2), 42); decor(Junk.TOYS, Color("#8a5a48"), Rect2(-13, -9, 26, 18), -6.5, 5, 1.3)
	for k in N * N: var b := Make.box(self, Vector3(T - .15, .6, T - .15), Color("#e4cf9e"), mid(k) + Vector3.DOWN * .3, .14); var l := Make.label(b, "", Vector3(0, .32, 0), 300, UI.DARK, false); l.outline_size = 24; l.rotation.x = -PI / 2; l.name = "l"; tiles.append(b)
	for x: float in [-1.0, 1.0]: var o := Node3D.new(); o.position = Vector3(x * 11.2, .5, -1.5); o.rotation = Vector3(-.75, 0, 0); add_child(o); Make.box(o, Vector3(5.2, 5.2, .5), Color("#e0b060"), Vector3.ZERO, .4); Make.box(o, Vector3(4.6, 4.6, .2), UI.DARK, Vector3(0, 0, .2), .3); big.append(Make.label(o, "?", Vector3(0, 0, .4), 480, UI.CREAM, false))
	make_figs()
func view(dt: float) -> void:
	show_figs(dt); var k := 1 - exp(-12 * dt); for b: Label3D in big: b.text = PIC[S.w] if S.w >= 0 else "?" if S.h == "hide" else "%d" % ceili(S.t); b.modulate = COL[S.w] if S.w >= 0 else UI.CREAM
	for i in N * N: var b: Node3D = tiles[i]; var g: int = K.g[i]; var l: Label3D = b.get_node("l"); var vis: bool = S.h in ["look", "drop"]; l.text = PIC[g] if vis else ""; l.modulate = COL[g]; b.position.y = lerpf(b.position.y, -9.0 if S.h == "drop" and g != S.w else -.3, k * (.35 if S.h == "drop" else 1.0))
