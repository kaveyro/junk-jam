extends SceneTree
# godot --headless --path . -s tests/editor_maps.gd      checks all built-in maps, broken maps and share codes
func _init() -> void:
	var l := SMap.list("res://maps")
	for f in l:
		var m := SMap.make(l[f]); print(f, "  ", m.modes(), "  want ", l[f].get("for"))
		for p in m.problems(): if p[3] == "" or p[3] in l[f].get("for", []): print("   ! ", p[0], " cell ", Vector2i(p[2] % m.w, p[2] / m.w) if p[2] >= 0 else "", " ", p[3])
		var c := SMap.to_code(l[f]); if SMap.from_code(c) != l[f]: print("   ! code changes the map")
		for k in 60:                      # flipped and cut codes must never crash or pass as something strange
			var b := c; var at := 5 + randi() % (c.length() - 5); b = c.left(at) + "AbZ9-_"[randi() % 6] + c.substr(at + 1) if k % 2 else c.left(at); var x := SMap.from_code(b); if x and SMap.clean(x) != x: print("   ! strange")
	var bad := [null, 3, [], {}, {"v": 1}, {"v": 1, "w": 1e9, "h": 20, "rows": []}, {"v": 1, "w": 10, "h": 10, "rows": [1, 2, 3, 4, 5, 6, 7, 8, 9, 0]}, {"v": 1, "w": NAN, "h": INF, "rows": []}]
	var ok := SMap.empty(12, 12)
	for e in [["obj", [["zz", 1, 1, 0]]], ["obj", [["a", -4, 1, 0]]], ["obj", [["a", 1, 1]]], ["path", [[99, 1]]], ["path", 5], ["rows", ["x"]], ["obj", {}], ["v", 9], ["w", "12"], ["zones", [[1, 2, 0, 0, 1, 1]]], ["zones", [["a", "b", 50, 0, 1, 1]]], ["zones", [["a", "b", 0, 0, 1]]], ["signs", [["A", 1, 1, 9]]], ["signs", [["A", 99, 1, 0]]], ["signs", [3]]]: var x := ok.duplicate(true); x[e[0]] = e[1]; bad.append(x)
	for b in bad: if SMap.clean(b): print("! accepted ", b)
	for t in ["", "JJM1-", "JJM1-!!!!", "x".repeat(70000), "JJM1-" + Marshalls.raw_to_base64("a".repeat(9000000).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)).replace("+", "-").replace("/", "_").replace("=", "")]: if SMap.from_code(t): print("! accepted code")
	print("maps checked"); quit()
