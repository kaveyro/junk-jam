extends Module
# A row of micro games. All of them only need the stick and one button.
const Junk = preload("res://kits/junk.gd")
const DIR := [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]
const ARROW := ["◀", "▲", "▶", "▼"]
const TASK := {
	"mash": [["MASH THE BUTTON!", "KNOPF HÄMMERN!"], 4.0], "still": [["DON'T TOUCH ANYTHING!", "NICHTS ANFASSEN!"], 3.0], "arrow": [["THIS WAY!", "DA LANG!"], 2.6], "contra": [["THE OTHER WAY!", "ANDERSRUM!"], 2.8],
	"stop": [["STOP IN THE GREEN!", "IM GRÜNEN STOPPEN!"], 5.0], "go": [["PRESS ON GREEN!", "BEI GRÜN DRÜCKEN!"], 5.5], "three": [["PRESS EXACTLY %d TIMES!", "GENAU %d-MAL DRÜCKEN!"], 4.0], "spin": [["SPIN THE STICK!", "STICK KREISEN!"], 4.0],
	"count": [["HOW MANY DUCKS?   ◀ %d   ▲ %d   ▶ %d", "WIE VIELE ENTEN?   ◀ %d   ▲ %d   ▶ %d"], 4.5], "sum": [["%s = ?   ◀ %d   ▲ %d   ▶ %d", "%s = ?   ◀ %d   ▲ %d   ▶ %d"], 5.0], "max": [["BIGGEST NUMBER?   ◀ %d   ▲ %d   ▶ %d", "GRÖSSTE ZAHL?   ◀ %d   ▲ %d   ▶ %d"], 3.6], "hold": [["HOLD FOR %d SECONDS!", "%d SEKUNDEN HALTEN!"], 5.0]}
var pts := {}
var cur := ""
var dur := 0.0
var t := 0.0
var d := {}                    # data of the task
var st := {}                   # seat -> own progress
var ok := {}                   # seat -> 0 open, 1 done, 2 failed
var gap := 1.0
var bag := []
var figs := {}
var bulbs := {}
var bars := {}
var big: Label3D
var ducks := []
var lamp: MeshInstance3D
var shown := ""
var num := 0
var first := 0                 # the quickest one gets an extra point
var zone: Node3D
var clock: Node3D
const QUICK := ["mash", "arrow", "contra", "go", "spin", "count", "sum", "max"]
func setup() -> void:
	for i in ids: pts[i] = 0; ok[i] = 0; st[i] = 0.0
	put()
func put() -> void: S = {"c": cur, "t": t, "u": dur, "d": d, "o": ok, "p": pts, "s": st, "g": gap, "n": num}
func next_task() -> void:
	if bag.is_empty():
		bag = TASK.keys()
		for i in range(bag.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var x: String = bag[i]; bag[i] = bag[j]; bag[j] = x
	cur = bag.pop_back(); num += 1; t = 0; dur = maxf(1.7, TASK[cur][1] * (1.0 - minf(.4, time * .0045)) / kn("speed")); d = {}
	first = 0; for i in ids: ok[i] = 0; st[i] = 0.0; pad(i).latch()
	match cur:
		"sum": var a := rng.randi_range(2, 9); var b := rng.randi_range(2, 9); var k := rng.randi() % 3; d["k"] = k; d["q"] = "%d + %d" % [a, b]; d["o"] = [a + b - k, a + b - k + 1, a + b - k + 2]
		"max":
			var o := [rng.randi_range(11, 98), rng.randi_range(11, 98), rng.randi_range(11, 98)]
			if o[1] == o[0]: o[1] += 1
			if o[2] in [o[0], o[1]]: o[2] = 10
			d["o"] = o; d["k"] = o.find(o.max())
		"arrow", "contra": d["k"] = rng.randi() % 4
		"stop": d["w"] = rng.randf_range(.25, .75); d["v"] = rng.randf_range(.7, 1.15)
		"go": d["at"] = dur * rng.randf_range(.3, .75); d["fake"] = d.at * .55
		"three": d["n"] = rng.randi_range(2, 6)
		"hold": d["n"] = rng.randi_range(1, 3); dur = d.n + 1.8
		"count":
			var c := rng.randi_range(4, 11); var k := rng.randi() % 3; d["c"] = c; d["k"] = k; d["o"] = [c - k, c - k + 1, c - k + 2]; d["r"] = rng.randi()
	snd("tick")
static func bar(x: Dictionary, tt: float) -> float: return pingpong(tt * x.v, 1.0)
func win(i: int, yes: bool) -> void: if ok[i] == 0: ok[i] = 1 if yes else 2; snd("ding" if yes else "wrong"); if yes and first == 0 and cur in QUICK: first = i; pts[i] += 1; fx("at", [Vector3(xof(i), 3.0, 1.5), ["Quickest! +1", "Am schnellsten! +1"], UI.GOLD])
func xof(i: int) -> float: return (ids.find(i) - (ids.size() - 1) / 2.0) * minf(2.7, 19.0 / ids.size())
func tick(dt: float) -> void:
	if gap > 0:
		gap -= dt; if gap <= 0: next_task()
		put(); return
	t += dt
	for i in ids:
		var p := pad(i)
		if ok[i]: continue
		match cur:
			"mash": if p.hit[0]: st[i] += 1.0 / 14; if st[i] >= 1: win(i, true)
			"still": if t > .5 and (p.hit[0] or p.hit[1] or p.move.length() > .4): win(i, false)
			"arrow", "contra": if p.move.length() > .75 and t > .2: var k := range(4).map(func(x: int) -> float: return DIR[x].dot(p.move)); var g: int = k.find(k.max()); win(i, g == (d.k if cur == "arrow" else (d.k + 2) % 4))
			"stop": if p.hit[0] and t > .2: st[i] = bar(d, t); win(i, absf(st[i] - d.w) < .1)
			"go": if p.hit[0] and t > .15: win(i, t >= d.at)
			"three": if p.hit[0]: st[i] += 1; if st[i] > d.n: win(i, false)
			"spin":
				var a: float = p.move.angle() if p.move.length() > .5 else 99.0; var l: float = d.get(i, 99.0); d[i] = a
				if a < 90 and l < 90: st[i] += absf(angle_difference(l, a)) / TAU / 4; if st[i] >= 1: win(i, true)
			"count", "sum", "max": if p.move.length() > .75 and t > .4 and p.move.y < .5: win(i, (0 if p.move.x < -.5 else 2 if p.move.x > .5 else 1) == d.k)
			"hold":
				if p.down(0): st[i] += dt
				elif st[i] > 0: win(i, absf(st[i] - d.n) < .35)
	if t >= dur or ids.all(func(i: int) -> bool: return ok[i] > 0):
		for i in ids:
			if ok[i] == 0: ok[i] = 1 if cur == "still" or cur == "three" and st[i] == d.n else 2
			if ok[i] == 1: pts[i] += 1
		gap = 1.15; snd("pop")
	put()
func rank() -> Array: return rank_by(func(i: int) -> int: return pts[i])
func chip(id: int) -> String: return str(S.get("p", {}).get(id, 0))
func bot(id: int, p: Pad, _dt: float) -> void:
	p.move = Vector2.ZERO; var good := (hash([id, num]) % 100) < 72; var r := .5 + (hash([num, id]) % 100) * .008
	if cur != "hold": p.press(0, false)
	if gap > 0 or ok[id]: p.press(0, false); return
	match cur:
		"mash": if rng.randf() < (.13 if good else .05): p.tap(0)
		"still": if not good and t > 1 and t < 1.03: p.tap(0)
		"arrow": if t > r: p.move = DIR[d.k if good else (d.k + 1) % 4]
		"contra": if t > r: p.move = DIR[(d.k + 2) % 4 if good else d.k]
		"stop": if t > r and absf(bar(d, t) - d.w) < (.05 if good else .3): p.tap(0)
		"go": if t > (d.at + r * .35 if good else d.fake + .1): p.tap(0)
		"three": if t > .4 and st[id] < d.n + (0 if good else 1) and rng.randf() < .09: p.tap(0)
		"spin": p.move = Vector2.RIGHT.rotated(t * (11.0 if good else 4.0))
		"count", "sum", "max": if t > r + .6: p.move = DIR[d.k if good else (d.k + 1) % 3]
		"hold": p.press(0, t > .3 and st[id] < d.n - (0.0 if good else .6))
func build() -> void:
	Make.world(self, Color("#2f3a5c"), Color("#c06a4a"), false); camera(Vector3(0, 5.2, 15.5), Vector3(0, 4.25, 0), 43); board(26)
	var j := Junk.new(); for k in 10: var sx := -1.0 if k % 2 else 1.0; j.thing(["battery", "bulb", "spool", "screw", "can", "nut", "books", "bulb", "tape", "die"][k], Vector3(sx * (10.2 + k / 2 % 3 * 1.9), 0, -2.4 + k / 2 * .95), k * 1.3, .75, k)
	for k in 5: j.tube(.05, .05, 2.4, Color("#2b1d18"), Vector3(-7.2 + k * 3.6, 10.6, -2)); for x: float in [-9.0, 9.0]: j.box(Vector3(.5, 9, .5), Color("#5c3420"), Vector3(x, 4.5, -2.2), Vector3.ZERO, .1)
	j.bake(self); zone = Make.box(self, Vector3(2.6, 1.9, .1), Color("#3fdc6a"), Vector3(0, 6.2, -1.6), .1); zone.visible = false; clock = Make.box(self, Vector3(15, .22, .14), UI.ORANGE, Vector3(0, 5.2, -1.55), .05)
	for k in ids.size():
		var i: int = ids[k]; var x := xof(i); Make.add(self, Make.tube(1.0, 1.15, .7), Make.mat(Game.me.color(i)), Vector3(x, .35, 1.5)); var f := Fig.of(i); f.position = Vector3(x, .7, 1.5); add_child(f); figs[i] = f
		bulbs[i] = Make.add(self, Make.ball(.26), Make.mat(Color("#7d766a")).duplicate(), Vector3(x, 3.75, 1.5)); var b := Node3D.new(); b.position = Vector3(x, .35, 2.7); add_child(b); Make.box(b, Vector3(1.7, .28, .1), Color("#2b1d18"), Vector3.ZERO, .05); var q := Make.box(b, Vector3(1.6, .2, .12), UI.GOLD, Vector3(0, 0, .03), .05); bars[i] = q; b.visible = false
	Make.box(self, Vector3(17, 5, .6), Color("#efe0bf"), Vector3(0, 7.1, -2), .4); Make.box(self, Vector3(16, 4.2, .1), Color("#24303c"), Vector3(0, 7.1, -1.7), .3)
	big = Make.label(self, "", Vector3(0, 8.1, -1.4), 120, UI.CREAM, false); big.width = 1500; big.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; lamp = Make.add(self, Make.ball(.8), Make.mat(Color("#ee4b3a")).duplicate(), Vector3(0, 6.2, -1.2)); lamp.visible = false
	for k in 12: var u := Node3D.new(); add_child(u); u.visible = false; Make.add(u, Make.ball(.42), Make.mat(Color("#f7c325")), Vector3.ZERO, Vector3(1.2, .8, .7)); Make.add(u, Make.ball(.27), Make.mat(Color("#f7c325")), Vector3(.35, .42, 0)); Make.add(u, Make.ball(.12), Make.mat(Color("#ff7a1f")), Vector3(.65, .4, 0), Vector3(1.4, .5, 1)); Make.add(u, Make.ball(.05), Make.mat(Color("#111111")), Vector3(.42, .5, .23)); ducks.append(u)
func board(w: float) -> void: Make.box(self, Vector3(w, 1, 12), Color("#8a4e2b"), Vector3(0, -.5, 0), .2, .6); Make.box(self, Vector3(60, 30, .5), Color("#7a3a2a"), Vector3(0, 10, -4), .05, .9)
func view(dt: float) -> void:
	var c: String = S.c; var x: Dictionary = S.d; var key := "%d%s" % [S.n, S.g > 0]
	if c == "": return
	if key != shown:
		shown = key
		for u in ducks: u.visible = false
		var tx := L.p(TASK[c][0])
		if c == "three" or c == "hold": tx = tx % x.n
		if c in ["count", "max"]: tx = tx % x.o
		if c == "sum": tx = tx % ([x.q] + x.o)
		big.text = tx if S.g <= 0 else "✔ %d / %d" % [S.o.values().count(1), ids.size()]; big.scale = Vector3.ONE * 1.35; big.position.y = 8.1 if c in ["go", "arrow", "contra", "stop", "count"] else 7.1
		if c == "count" and S.g <= 0:
			var r := RandomNumberGenerator.new(); r.seed = x.r
			for k: int in x.c: ducks[k].visible = true; ducks[k].position = Vector3(-6.3 + (k % 6) * 2.45 + r.randf_range(-.6, .6), 5.65 + (k / 6) * 1.1, -1.3); ducks[k].rotation.y = 0.0 if r.randf() < .5 else PI
	clock.visible = S.g <= 0; clock.scale.x = clampf(1 - S.t / maxf(S.u, .1), .001, 1); zone.visible = c == "stop" and S.g <= 0; if zone.visible: zone.position.x = lerpf(-6.5, 6.5, x.w)
	big.scale = big.scale.lerp(Vector3.ONE, 1 - exp(-12 * dt)); lamp.visible = S.g <= 0 and c in ["go", "arrow", "contra", "stop"]
	if c in ["arrow", "contra"] and S.g <= 0: lamp.visible = false; big.text = L.p(TASK[c][0]) + "\n" + ARROW[x.k]; big.position.y = 7.1
	var m: StandardMaterial3D = lamp.material_override; m.albedo_color = Color("#3fdc6a") if c == "go" and S.t >= x.get("at", 99.0) else Color("#ffcf3f") if c == "go" and S.t > x.fake else Color("#ee4b3a"); m.emission_enabled = true; m.emission = m.albedo_color; m.emission_energy_multiplier = 1.6; lamp.position.x = 0
	if c == "stop" and S.g <= 0: lamp.position.x = lerpf(-6.5, 6.5, bar(x, S.t)); m.albedo_color = Color("#3fdc6a") if absf(bar(x, S.t) - x.w) < .1 else Color("#ee4b3a"); m.emission = m.albedo_color
	for i in ids:
		var o: int = S.o[i]; var f: Fig = figs[i]; f.mood = "cheer" if o == 1 else "sad" if o == 2 else ""; var bm: StandardMaterial3D = bulbs[i].material_override; bm.emission_enabled = o > 0; bm.albedo_color = [Color("#7d766a"), Color("#3fdc6a"), Color("#ee4b3a")][o]; bm.emission = bm.albedo_color; bm.emission_energy_multiplier = 1.8
		var w := clampf(S.s[i] / (x.get("n", 1) if c in ["three", "hold"] else 1), 0, 1) if c in ["mash", "spin", "three", "hold"] else 0.0; bars[i].get_parent().visible = w > 0; bars[i].scale.x = maxf(.02, w)
