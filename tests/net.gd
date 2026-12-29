extends RefCounted
# Host and guest as two real programs over the room service (see tests/net.sh). Real time, checks that both see the same.
var t: Node
var g: Game
func go(from: Node, a: Dictionary) -> void:
	t = from; g = Game.me; g.manual = false; g.seats.clear()
	if a.has("lag"): g.net.lag = float(a.lag)
	if a.net == "host": await host(a)
	else: await guest(a)
	g.net.leave(); await t.get_tree().create_timer(.3).timeout; t.get_tree().quit()
func until(c: Callable, s := 15.0) -> bool:
	var e := Time.get_ticks_msec() + s * 1000
	while Time.get_ticks_msec() < e:
		if c.call(): return true
		await t.get_tree().process_frame
	return false
func say(ok: bool, x: String) -> void: print("ok   " if ok else "FAIL ", x)
func host(a: Dictionary) -> void:
	g.add_seat("kbm", "kbm", "Hosty"); g.net.host()
	say(await until(func() -> bool: return g.net.ready_), "room " + g.net.code)
	say(await until(func() -> bool: return g.seats.size() >= 3 + int(a.get("phones", "0"))), "guests in the lobby: %s" % [g.seats.map(func(s: Dictionary) -> String: return s.name + "/" + s.kind)])
	for id: String in (a.get("mod", "crumble,trivia") as String).split(","):
		for s in g.seats: g.pads[s.id] = Pad.new()
		if id == "board":                  # a whole evening on the board, games are skipped; only errors on the guests count
			while g.seats.size() < 6: g.add_bot()
			g.opt.rounds = 3; g.start("board"); var b0 := Time.get_ticks_msec(); var ph := {}
			while Time.get_ticks_msec() - b0 < 80000 and g.flow.phase != "final":
				ph[g.flow.phase] = 1
				for s in g.seats: if g.flow.phase in ["intro", "result"]: g.ready_up(s.id)
				if g.flow.phase == "play" and g.mod.time > 2 and not g.mod.over: g.skip()
				await t.get_tree().process_frame
			say(ph.size() > 3, "board: %s round %s" % [ph.keys(), g.board.get("round")]); g.to_lobby(); await t.get_tree().create_timer(.7).timeout; continue
		seed(3); g.start_single(id, "none"); await until(func() -> bool: return g.flow.phase == "play", 30.0); g.net.sent = 0; g.net.count = 0; var moved := {}; var t0 := Time.get_ticks_msec()
		while g.flow.phase == "play" and Time.get_ticks_msec() - t0 < 9000:
			for s in g.seats: if s.kind != "bot" and pad_on(s.id): moved[s.name] = 1
			await t.get_tree().process_frame
		say(true, "%s: %d messages/s, %.1f KB/s, delay %s ms" % [id, g.net.count / 9, g.net.sent / 9216.0, g.net.rtt.values().map(func(x: float) -> int: return int(x * 1000))]); say(moved.size() >= g.net.peers.size(), "sticks seen from %s" % [moved.keys()])
		g.to_lobby(); await t.get_tree().create_timer(.7).timeout
	if a.has("cut"): g.net._ws.close(); g.net._ws = null; g.net.ready_ = false; g.net._again = 1.0; await t.get_tree().create_timer(3).timeout; say(g.net.ready_, "host is back in its room"); g.add_bot(); await t.get_tree().create_timer(1).timeout
func pad_on(id: int) -> bool: return g.pad(id).move.length() > .3
func guest(a: Dictionary) -> void:
	await t.get_tree().create_timer(1.5).timeout; var lost := [null]; g.net.lost.connect(func(w: Array) -> void: lost[0] = w)
	g.net.join(a.room); say(await until(func() -> bool: return g.net.id() > 1 and g.seats.size() >= 2), "guest is in as %d" % g.net.id())
	var seen := {}; var kinds := {}; var worst := 0.0; var last := 0.0; var e := Time.get_ticks_msec() + 120000
	while lost[0] == null and Time.get_ticks_msec() < e:
		for s in g.my_seats(): g.pad(s.id).move = Vector2.from_angle(Time.get_ticks_msec() / 700.0)
		kinds[g.flow.phase] = 1
		if g.mod and g.flow.phase == "play":
			if not seen.has(g.flow.mod): seen[g.flow.mod] = [0, null]
			if g.mod.S.hash() != seen[g.flow.mod][1]: seen[g.flow.mod] = [seen[g.flow.mod][0] + 1, g.mod.S.hash()]; worst = maxf(worst, (Time.get_ticks_msec() - last) / 1000.0) if last else 0.0; last = Time.get_ticks_msec()
		else: last = 0
		await t.get_tree().process_frame
	say(seen.size() > 0, "guest saw phases %s, pictures %s, longest gap %.2f s, end: %s" % [kinds.keys(), seen.keys().map(func(k: String) -> String: return "%s %d" % [k, seen[k][0]]), worst, lost[0]])
