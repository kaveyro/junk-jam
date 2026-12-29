extends SceneTree
# Which symbols used in our texts are missing in our own fonts?   godot --headless --path . -s tests/symbols.gd
func _init() -> void:
	var f: Font = load("res://assets/nunito.woff2"); var bad := {}; var todo := ["res://"]
	while todo:
		var d: String = todo.pop_back()
		for x in DirAccess.get_directories_at(d): if not x.begins_with(".") and not x in ["web", "tests", "tools", "blender", "docs"]: todo.append(d.path_join(x))
		for n in DirAccess.get_files_at(d): if n.get_extension() in ["gd", "json"]: for c in FileAccess.get_file_as_string(d.path_join(n)): if c.unicode_at(0) > 126 and not f.has_char(c.unicode_at(0)): bad.get_or_add(c, {})[n if n != "main.gd" else d.get_file()] = 1
	for c in bad: print(c, " U+%X " % c.unicode_at(0), bad[c].keys())
	print("SYMBOLS ", "OK" if bad.is_empty() else "MISSING %d" % bad.size()); quit()
