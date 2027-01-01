extends RefCounted
# Numbers about the platform fighter: how long a round takes, how often somebody falls without being hit, which weapons and moves land.   godot --headless --path . -- test brawl [n=4] [arena=2] [games=5]
func go(t: Node, a: Dictionary) -> void:
	var g: Game = t.g; var D := preload("res://modules/rumble/moves.gd"); var used := {}; var hit := {}; var kos := []; var own := 0; var secs := []; var late := 0; var wp := {}; var gad := 0
	for s in int(a.get("games", "5")):
		t.fill(int(a.get("n", "4"))); seed(s * 11 + 3); g.start_single("rumble", "none"); g._start_play(); var m := g.mod; var was := {}
		while g.mod == m and not m.over:
			g.step(1.0 / 60)
			if g.mod != m: break
			for i in m.ids:
				var o: Dictionary = m.pl[i]; var k: String = str(o.mv)
				if o.mv >= 0 and was.get(i, [0, 0])[0] != o.ms: used[k] = used.get(k, 0) + 1; wp[o.wp] = wp.get(o.wp, 0) + 1
				if o.mv >= 0 and o.got and was.get(i, [0, false])[1] != o.ms: hit[k] = hit.get(k, 0) + 1; was[i] = [o.ms, o.ms]
				else: was[i] = [o.ms, was.get(i, [0, 0])[1]]
				if o.gad: gad += 1
		secs.append(roundi(m.time)); late += int(m.sudden)
		for l in m.log_:
			if l[0]: kos.append(l[1])
			else: own += 1
		if g.flow.phase != "lobby": g.to_lobby()
	kos.sort(); print("n=%s arena=%s seconds %s sudden death %d, knocked out %d (damage median %d, a quarter below %d, a quarter above %d), fell alone %d" % [a.get("n", "4"), a.get("arena", "?"), secs, late, kos.size(), kos[kos.size() / 2], kos[kos.size() / 4], kos[kos.size() * 3 / 4], own])
	var names := ["NL", "NL2", "NL3", "SL", "DL", "NA", "SA", "DA", "REC", "GP", "NS", "SS", "DS"]; var line := ""; for k in 13: line += "%s %d/%d  " % [names[k], hit.get(str(k), 0), used.get(str(k), 0)]
	print("  ", line); print("   weapons ", wp, "  ticks with a thing in the hand ", gad)
