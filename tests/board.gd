extends Node
# Whole board matches with bots.   test board [n=2,5,8] [rounds=6] [id=attic]      Minigames are only simulated for a few seconds unless "real" is given.
# Pictures: test board shots n=8 id=attic at=1:intro,1:plan,1:move,2:show,3:ask,…  (round:phase[:seconds])   -> shots/board_<id>_<round>_<phase>.jpg
func go(r: Node, a: Dictionary) -> void:
	var g := Game.me; var bad := 0
	if a.has("shots"): await pics(r, a, g); return
	if a.has("net"): await online(r, a, g); return
	var boards: Array = [a.id] if a.has("id") else load("res://boards/map.gd").all()
	if not a.has("real"): g.opt.off = Filter.cat.keys().filter(func(x: String) -> bool: return not x in ["spin", "crumble", "soccer", "surge", "trivia", "tanks", "bumper", "photo"])      # quick ones
	for id: String in boards: for ns: String in (a.get("n", "2,5,8") as String).split(","):
		var n := int(ns); r.fill(n); seed(int(a.get("seed", "3")) + n); g.opt["board"] = id; g.opt.rounds = int(a.get("rounds", "6")); g.start("board"); var k := 0; var bt := []; var t := 0.0; var big := 0; var kb := 0; var buys := 0; var ev := {}; var seen: Module = null; var t0 := Time.get_ticks_msec()
		while g.flow.phase != "final" and k < 60 * 60 * 40:
			var ph: String = g.flow.phase; var m := g.mod
			if ph == "board": t += 1 / 60.0; seen = m; if k % 30 == 0: big = maxi(big, var_to_bytes(m.S).size()); kb = maxi(kb, var_to_bytes(m.K).size())
			if ph == "play" and not a.has("real") and m.time > .3: m.over = true
			g.step(1 / 60.0); k += 1
			if ph == "board" and g.flow.phase != "board": bt.append(snappedf(t, .1)); t = 0; for x in seen.auto: ev[x] = ev.get(x, 0) + seen.auto[x]
		var c: Dictionary = g.board.get("carts", {}); var cs := c.keys().map(func(i: int) -> int: return c[i].size()); cs.sort(); var co := g.coins.values(); co.sort()
		var ok: bool = g.flow.phase == "final" and c.size() == n and cs.max() > 0 and co.min() >= 0 and bt.size() == g.opt.rounds + 1; if not ok: bad += 1
		print("%s %s n=%d  board phases %s s  cartridges %s  coins %s  S %dB K %dB  %s" % ["ok  " if ok else "FAIL", id, n, bt, cs, co, big, kb, "%s  (%ds)" % [ev, (Time.get_ticks_msec() - t0) / 1000]]); g.to_lobby()
	print("BOARD ", "OK" if bad == 0 else "%d FAILED" % bad)

func pics(r: Node, a: Dictionary, g: Game) -> void:
	L.de = a.has("de"); var human := a.has("human"); r.fill(int(a.get("n", "8")))
	if human: for i in mini(int(a.human) if a.human is String else 8, g.seats.size()): g.seats[i].kind = "pad"; g.seats[i].dev = "pad:%d" % (90 + i)
	seed(int(a.get("seed", "3"))); g.opt["board"] = a.get("id", "attic"); g.opt.rounds = int(a.get("rounds", "6")); g.start("board"); var at: Array = Array((a.get("at", "1:intro,1:plan") as String).split(",")); var k := 0; var since := 0.0; var last := ""; var said := 0.0
	while at and k < 60 * 900 and g.flow.phase != "final":
		var w: PackedStringArray = at[0].split(":"); var need := float(w[2]) if w.size() > 2 else 1.0; var now := "%s:%s" % [g.board.get("round", 0), g.mod.K.get("ph", "") if g.flow.phase == "board" else g.flow.phase]
		if now != last: since = 0; last = now
		if g.board.get("round", 0) > int(w[0]): print("missed ", at.pop_front()); continue
		var hit: bool = now == w[0] + ":" + w[1]
		if g.flow.phase == "play" and g.mod.time > .5: g.mod.over = true
		if human and g.forms and since - (said if said < since else 0.0) > float(a.get("think", "2.5")): said = since; for i in g.forms.keys(): var f: Dictionary = g.forms[i]; g.answer(i, g.mod.bot_answer(i, f)); break
		g.step(1 / 60.0); k += 1; since += 1 / 60.0
		if g.flow.phase == "board": await r.get_tree().process_frame
		if hit and since >= need: await r.snap("board_%s_%s_%s%s" % [g.opt.board, w[0], w[1], a.get("name", "")]); at.pop_front()
	if at: print("missed ", at)

# Two real programs over the room service:  test board net=host room=ABCD server=http://127.0.0.1:8787   and the same with net=guest
func online(r: Node, a: Dictionary, g: Game) -> void:
	g.manual = false; g.seats.clear(); var tree := r.get_tree(); var end := Time.get_ticks_msec() + 75000; var saw := {}; var asked := {}; var far := 0.0; var n := 0
	if a.net == "host":
		g.add_seat("kbm", "kbm", "Hosty"); g.net.host(); while g.seats.size() < 2 and Time.get_ticks_msec() < end: await tree.process_frame
	else: await tree.create_timer(1.5).timeout; g.net.join(a.room)
	if a.net == "host": for i in 3: g.add_bot()
	if a.net == "host": await tree.create_timer(1).timeout; g.opt["board"] = a.get("id", "attic"); g.opt.rounds = 6; g.start("board"); g.net.sent = 0
	var wait := {}; var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() < end and (g.net.ready_ or n < 200):
		n += 1; await tree.process_frame
		if a.net == "host" and g.mod and g.flow.phase == "play" and g.mod.time > .5: g.mod.over = true
		if g.flow.phase in ["intro", "result"]: for s in g.my_seats(): g.pad(s.id).tap(0)
		if g.flow.phase == "board" and g.mod: saw["%s:%s" % [g.mod.K.round, g.mod.K.ph]] = 1; for i in g.mod.figs: if n % 20 == 0: far = maxf(far, g.mod.figs[i].position.distance_to(g.mod.S.p[i]))
		for i in g.mine.keys(): var f: Dictionary = g.mine[i]; asked[f.kind] = 1; if not wait.has(f.uid): wait[f.uid] = Time.get_ticks_msec() + 900
		for i in g.mine.keys(): if Time.get_ticks_msec() > wait[g.mine[i].uid]: g.answer(i, n % g.mine[i].o.size())
	print("%s %s: phases %s, own questions %s, figure off by at most %.2f, %.1f KB/s" % ["ok  " if saw.size() > 5 and asked.has("card") else "FAIL", a.net, saw.keys(), asked.keys(), far, g.net.sent / 1.024 / maxf(1, Time.get_ticks_msec() - t0)]); g.net.leave(); await tree.create_timer(.3).timeout
