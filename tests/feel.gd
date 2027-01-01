extends RefCounted
# The controls of the platform fighter, pressed tick by tick and measured: every function has to answer.   godot --headless --path . -- test feel
const D := preload("res://modules/rumble/moves.gd")
var m: Module; var a := 0; var b := 0; var bad := 0
func t(n := 1) -> void:
	for k in n:
		for i in m.ids: m.pad(i).latch()
		m.time += 1.0 / 60; m.spawn = 99.0; m.gim = 9.0; m.tick(1.0 / 60)
func reset(x := 0.0, y := 0.0, foe := Vector2(8, 0)) -> Dictionary:
	m.items.clear(); m.life[a] = 3; m.life[b] = 3; m.over = false; m.time = 1.0; m.sudden = false
	for i: int in [a, b]: var p: Pad = m.pad(i); p.move = Vector2.ZERO; p.held = 0; m.put(i, Vector2(x, y) if i == a else foe); m.pl[i].inv = 0.0; m.pl[i].f = 1.0 if i == a else -1.0
	t(3); return m.pl[a]
func say(what: String, ok: bool, v: Variant = "") -> void:
	if not ok: bad += 1
	print(("ok    " if ok else "WRONG ") + what.rpad(46), v)
func top(o: Dictionary, n := 60) -> float:
	var h: float = o.p.y
	for k in n: t(); h = maxf(h, o.p.y)
	return h
func go(r: Node, _a: Dictionary) -> void:
	var g: Game = r.g; r.fill(2); seed(4); g.start_single("rumble", "none"); g._start_play(); m = g.mod; a = m.ids[0]; b = m.ids[1]; var p: Pad = m.pad(a)
	m.K.m = 0; m.K.b = {a: 0, b: 0}
	var o := reset(); p.move.x = 1; var n := 0
	while o.v.x < 9 and n < 60: t(); n += 1
	say("run: ticks to full speed", n <= 8, n); p.move.x = 0; n = 0
	while absf(o.v.x) > .2 and n < 60: t(); n += 1
	say("stop: ticks", n <= 8, n)
	o = reset(); p.move.y = -1; t(20); say("stick up does not jump", o.g); p.move.y = 0
	o = reset(-8); p.tap(0); t(); say("jump starts in the same tick", o.v.y > 10, o.v.y); say("jump height", true, snappedf(top(o) , .1))
	o = reset(-8); p.tap(0); t(22); var y1: float = o.p.y; p.tap(0); t(22); var y2: float = o.p.y; p.tap(0); t(22); var y3: float = o.p.y; p.tap(0); t(3); say("two jumps in the air, no third", y2 > y1 + 1.5 and y3 > y2 + 1.5 and o.v.y < 6, [snappedf(y1, .1), snappedf(y2, .1), snappedf(y3, .1)])
	o = reset(-8); p.tap(0); t(26); p.move.y = 1; t(1); p.move.y = 0; t(1); say("fast fall after a short press down", o.fast and o.v.y < -18, snappedf(o.v.y, .1))
	o = reset(-4); p.move.x = 1; t(); p.tap(3); t(6); var vd: float = o.v.x; say("dash", vd > 15 and o.g and o.dg <= 0, snappedf(vd, .1)); p.tap(0); var x0: float = o.p.x; t(); n = 0
	while not o.g and n < 90: t(); n += 1
	say("dash jump goes far", o.p.x - x0 > 9, snappedf(o.p.x - x0, .1))
	o = reset(); p.tap(3); t(3); say("dodge on the spot, cannot be hit", o.dg > 0 and o.inv > 0 and absf(o.v.x) < .1)
	o = reset(-4); p.tap(0); t(12); p.move = Vector2(1, 0); x0 = o.p.x; p.tap(3); t(18); say("dodge in the air with a direction", o.p.x - x0 > 2.0, snappedf(o.p.x - x0, .1)); p.move.x = 0
	o = reset(-4); p.tap(0); t(14); y1 = o.p.y; p.tap(3); t(8); p.move.x = 1; p.tap(2); t(2); say("gravity cancel: big hit in the air", o.mv == D.SS and not o.g, o.mv); t(8); say("   and it hangs there", absf(o.p.y - y1) < 1.0, snappedf(o.p.y - y1, .01)); p.move.x = 0
	for c: Array in [["light neutral", Vector2.ZERO, 1, D.NL], ["light up", Vector2(0, -1), 1, D.NL], ["light side", Vector2(-1, 0), 1, D.SL], ["light down", Vector2(0, 1), 1, D.DL], ["heavy neutral", Vector2.ZERO, 2, D.NS], ["heavy side", Vector2(1, 0), 2, D.SS], ["heavy down", Vector2(0, 1), 2, D.DS]]:
		o = reset(); p.move = c[1]; p.tap(c[2]); t(2); say("ground " + c[0], o.mv == c[3] and o.g, o.mv)
	for c: Array in [["light neutral", Vector2.ZERO, 1, D.NA], ["light side", Vector2(1, 0), 1, D.SA], ["light down", Vector2(0, 1), 1, D.DA], ["heavy: recovery", Vector2.ZERO, 2, D.REC], ["heavy down: ground pound", Vector2(0, 1), 2, D.GP]]:
		o = reset(-4); p.tap(0); t(14); p.move = c[1]; p.tap(c[2]); t(2); say("air " + c[0], o.mv == c[3], o.mv)
	o = reset(-6, 3.3); t(5); p.move.y = 1; p.tap(1); t(3); say("light down on a soft shelf does not fall through", o.g and o.mv == D.DL, o.p); o = reset(-6, 3.3); t(5); p.move.y = 1; t(25); say("down on a soft shelf drops", o.p.y < 2.5, snappedf(o.p.y, .1))
	o = reset(0, 0, Vector2(1.2, 0)); p.tap(1); t(9); p.tap(1); t(9); p.tap(1); t(14); say("three punches in a row land", m.pl[b].dmg >= 9, snappedf(m.pl[b].dmg, .1))
	o = reset(0, 0, Vector2(1.5, 0)); p.move.y = 1; p.tap(1); n = 0
	while not o.got and n < 30: t(); n += 1
	p.move.y = 0; p.tap(0); t(12); p.move.x = signf(m.pl[b].p.x - o.p.x); var d1: float = m.pl[b].dmg; p.tap(1); t(22); say("combo: light down, jump, light in the air", m.pl[b].dmg > d1, [snappedf(d1, .1), snappedf(m.pl[b].dmg, .1)])
	o = reset(0, 0, Vector2(5, 0)); p.press(2); t(40); say("big hit waits while the button is down", o.ch > .4 and o.mv == D.NS, snappedf(o.ch, .01)); p.press(2, false); t(12); say("   and goes off when let go", o.ch == 0 or o.mt > .16)
	o = reset(); m.n += 1; m.items.append({"n": m.n, "k": D.DROP, "p": o.p, "v": Vector2.ZERO, "st": 1, "own": 0, "t": 9.0, "hit": []}); p.tap(4); t(2); say("pick up with the throw button", o.wp in D.pair(0), D.W[o.wp].n[0]); t(5); p.move.x = 1; p.tap(4); t(2); say("throw it", o.wp == 0 and m.items.size() == 1)
	o = reset(); m.n += 1; m.items.append({"n": m.n, "k": D.DROP, "p": o.p, "v": Vector2.ZERO, "st": 1, "own": 0, "t": 9.0, "hit": []}); p.tap(1); t(2); say("pick up with the light button", o.wp > 0)
	o = reset(0, 0, Vector2(5, 0)); m.pl[b].wp = D.PAN; o.wp = D.PIN; p.move.x = 1; p.tap(4); t(25); say("a throw that hits disarms", m.pl[b].wp == 0 and m.pl[b].dmg > 0, m.pl[b].dmg)
	for k: int in [D.BOMB, D.MINE, D.BURR]: o = reset(0, 0, Vector2(5, 0)); o.gad = k; p.move.x = 1; p.tap(4); t(40); p.move.x = 0; m.pl[b].p = Vector2(m.items[0].p.x if m.items else 5.0, 0); t(130); say("thing %d hurts" % k, m.pl[b].dmg > 5, snappedf(m.pl[b].dmg, .1))
	o = reset(-9.6 * float(m.K.w) - 1.2, -.9); p.move.x = 1; o.v = Vector2(4, -2); t(25); say("slides slowly down the wall", o.wall > 0 and o.v.y > -4, [o.p, o.v]); p.tap(0); t(2); say("jumps off the wall", o.v.x < -5 and o.v.y > 10, o.v)
	o = reset(-14, -3); o.air = 2; p.move.x = 1; for c: int in [0, 0, 2]: p.move.y = 0; p.tap(c); t(24)
	t(40); say("comes back from far below", o.on and o.p.y > -1, o.p)
	for w in D.W.size():
		var line := (D.W[w].n[0] as String).rpad(16)
		for mv in 13: var q := D.mv(w, mv); var f: float = D.W[w].w[3] * 60; line += "%2d/%2d " % [roundi(q.t[0] * f), roundi((q.t[0] + q.t[1] + q.t[2]) * f)]
		print(line)
	print("feel: %s" % ("ALL OK" if not bad else "%d WRONG" % bad)); g.to_lobby()
