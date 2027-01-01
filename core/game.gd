class_name Game extends Node
# The console: seats, devices, and the run through lobby, board, intro, game and result.
# The host decides everything. "flow" says where we are and is the same on every computer.
static var me: Game
static var testing := false
const VERSION := "0.4.0"
const MAX := 8
const CREAM := Color("#f8ebcf")
const COLORS := [Color("#ee4b3a"), Color("#2f7fe0"), Color("#f7c325"), Color("#3fae55"), Color("#9a5be0"), Color("#ff8a2a"), Color("#ff7fb6"), Color("#35c8d8")]
const TEAMS := [Color("#ee4b3a"), Color("#2f7fe0")]
const BOTNAMES := ["Fuse", "Dusty", "Pixel", "Rewind", "Static", "Tracking", "Turbo", "Glitch"]
const CROSS := {
	"moon": {"name": ["Moon Landing", "Mondlandung"], "tag": ["Hardly any gravity", "Kaum Schwerkraft"], "k": {"grav": .38}},
	"ice": {"name": ["Black Ice", "Glatteis"], "tag": ["Nobody can brake", "Keiner kann bremsen"], "k": {"fric": .13}},
	"dark": {"name": ["Power Cut", "Stromausfall"], "tag": ["Everyone only has a lamp", "Jeder hat nur eine Lampe"], "k": {"dark": 1.0}},
	"turbo": {"name": ["Fast Forward", "Vorspulen"], "tag": ["Everything runs faster", "Alles läuft schneller"], "k": {"speed": 1.35}},
	"giant": {"name": ["Jumbo", "Riesen"], "tag": ["Everyone is huge", "Alle sind riesig"], "k": {"size": 1.5}},
	"tiny": {"name": ["Mini", "Zwerge"], "tag": ["Everyone is tiny", "Alle sind winzig"], "k": {"size": .65}},
}
var seats: Array = []                    # {id, name, col, kind: kbm kb2 pad phone bot, peer, dev, gone}
var pads := {}                           # seat -> Pad
var flow := {"phase": "lobby"}
var opt := {"mode": "mix", "rounds": 8, "cross": true, "off": [], "noone": []}
var coins := {}
var skill := {}                          # genre -> seat -> average place, for fair teams
var board := {}                          # state of the board between two games
var forms := {}                          # host: seat -> open question
var mine := {}                           # this computer: seat -> open question
var mod: Module
var net: Net
var phones: Phones
var hud: Hud
var manual := false                      # tests call step() themselves
var _next_id := 1
var _uid := 1
var _t := 0.0
var _tick := 0
var _ready_ids := {}
var _recent := []
var _next_game := ""
var _next_cross := ""
var _armed := {}                         # stick has been let go since the question came
var _phone_seat := {}                    # phone connection -> seat
var _sent := {}

func _init() -> void: me = self

static func mark(n: String) -> void: if OS.has_feature("web"): JavaScriptBridge.eval("(window.TIMES||={}).gd_%s=%d" % [n, Time.get_ticks_msec()], true)

func _ready() -> void:
	mark("ready")
	var args := OS.get_cmdline_user_args()
	testing = args.has("test")
	Cfg.load_file(); Cfg.gfx()
	Filter.load_all()
	mark("lists"); Sfx.start(self)
	if not testing: opt.off = Cfg.d.off.filter(func(x: Variant) -> bool: return Filter.cat.has(x))
	for e in InputMap.action_get_events("ui_accept"): if e is InputEventKey and (e.physical_keycode == KEY_SPACE or e.keycode == KEY_SPACE): InputMap.action_erase_event("ui_accept", e)      # Space belongs to the figures
	if DisplayServer.get_name() != "headless" and not testing and not OS.has_feature("web"):
		get_window().mode = Window.MODE_FULLSCREEN if Cfg.d.full else Window.MODE_WINDOWED
		if not Cfg.d.full: get_window().size = Vector2i(1600, 900); get_window().move_to_center()
	Fig.warm(); mark("figs")
	net = Net.new(); net.name = "Net"; add_child(net)
	net.msg.connect(_net_msg); net.gone.connect(_net_gone); net.lost.connect(_net_lost); net.joined.connect(_net_joined)
	net.came.connect(_net_came); net.text.connect(phone_says); net.opened.connect(func() -> void: hud.connection_changed())
	phones = Phones.new(); add_child(phones)
	hud = Hud.new(); add_child(hud); mark("hud")
	Input.joy_connection_changed.connect(_joy)
	if testing: var r: Node = load("res://tests/run.gd").new(); add_child(r)
	else: add_seat("kbm", "kbm", my_name())
	_enter(); mark("lobby")
	if testing: return
	var c := Net.ok_code(str(JavaScriptBridge.eval("location.hash", true))) if OS.has_feature("web") else ""
	if c: hud.join_room(c)
	else: net.host()

func my_name() -> String:
	if Cfg.d.name: return Cfg.d.name
	return L.t("Player", "Spieler")

func is_host() -> bool: return not net.client
static func is_bot(s: Dictionary) -> bool: return s.kind == "bot" or s.get("gone", false)
func seat(id: int) -> Dictionary:
	for s in seats: if s.id == id: return s
	return {"id": id, "name": "?", "col": 0, "kind": "bot", "peer": 0, "dev": "", "gone": true}
func seat_ids() -> Array: return seats.map(func(s: Dictionary) -> int: return s.id)
func local(s: Dictionary) -> bool: return s.peer == net.id() and not is_bot(s)
func my_seats() -> Array: return seats.filter(local)
func own_screen() -> int:                # seat that has this screen for itself, otherwise 0
	var a := my_seats()
	return a[0].id if a.size() == 1 and a[0].kind != "phone" else 0

# One person may use keyboard, mouse and a gamepad at once: the seat stays "kbm", the gamepad (mate) belongs to it on this computer only.
# What was touched last counts (Devices.read), so nobody else has to know.
var mate := -1                          # number of that gamepad, -1 = none
var using := "kbm"                      # what the person is holding right now: kbm or pad
func mate_on() -> bool: return mate >= 0 and mate in Input.get_connected_joypads()
func both(s: Dictionary) -> bool: return s.get("kind", "") == "kbm" and local(s) and mate_on()
func kinds(s: Dictionary) -> Array: return ["pad", "kbm"] if both(s) else [s.kind]
func paddev(s: Dictionary) -> int:      # the gamepad this seat is played with at the moment, otherwise -1
	if s.get("kind", "") == "pad": return int(s.dev.substr(4))
	return mate if using == "pad" and both(s) else -1
func mouse_only() -> bool: return numbered() and flow.phase in ["intro", "play"]
func set_mate(dev: int) -> void: mate = dev; using = "kbm" if dev < 0 else "pad"; hud.seats_changed(); hud.device_changed()
func _is_mate(dev: int) -> bool:         # does this gamepad belong to the person at the keyboard? Then it does not join.
	var a := my_seats(); var k := a.filter(func(s: Dictionary) -> bool: return s.kind == "kbm")
	if k.is_empty() or a.any(func(s: Dictionary) -> bool: return s.dev == "pad:%d" % dev): return false
	if dev == mate:
		if mouse_only(): hud.pop(["Mouse and keyboard now!", "Jetzt Maus und Tastatur!"])
		return true
	if hud._dlg == "who":                 # the question is open: its gamepad answers, others wait
		if dev != hud.asked: get_viewport().set_input_as_handled()
		return true
	if a.size() > 1 or mate_on(): return false
	if mate >= 0 or flow.phase != "lobby": set_mate(dev)       # plugged in again, or picked up in the middle of a game
	else: hud.who(dev)
	get_viewport().set_input_as_handled(); return true

func pad(id: int) -> Pad:
	if not pads.has(id): pads[id] = Pad.new()
	return pads[id]
func color(id: int) -> Color: return COLORS[seat(id).col % 8]
func nm(id: int) -> String: return seat(id).name

# ---------------------------------------------------------------- seats
func add_seat(kind: String, dev: String, nam: String, peer := 0, look: Variant = null) -> int:
	if peer == 0: peer = net.id()
	if net.client: net.send(["join", kind, dev, nam, look if look else my_look(kind)], 1); return 0
	for s in seats: if s.peer == peer and s.dev == dev and kind != "bot": s.erase("gone"); _seats_changed(); return s.id
	if seats.size() >= MAX:
		for s in seats: if s.kind == "bot" and flow.phase == "lobby" and kind != "bot": drop_seat(s.id); break
	if seats.size() >= MAX: return 0
	var used := seats.map(func(s: Dictionary) -> int: return s.col)
	var col := 0
	while col in used: col += 1
	nam = nam.strip_edges().left(12)
	if nam.is_empty(): nam = "P%d" % _next_id
	var names := seats.map(func(s: Dictionary) -> String: return s.name); var base := nam; var n := 2
	while nam in names: nam = "%s %d" % [base.left(10), n]; n += 1
	seats.append({"id": _next_id, "name": nam, "col": col, "kind": kind, "peer": peer, "dev": dev, "look": Look.clean(look if look else my_look(kind) if peer == net.id() else {})})
	_next_id += 1
	if flow.phase != "lobby": coins[_next_id - 1] = 0
	_seats_changed()
	return _next_id - 1

func add_bot() -> void:
	var used := seats.map(func(s: Dictionary) -> String: return s.name)
	for n in BOTNAMES: if not n in used: add_seat("bot", "bot" + n, n); return

func drop_seat(id: int) -> void:
	if net.client: net.send(["drop", id], 1); return
	for s in seats.duplicate():
		if s.id != id: continue
		if flow.phase == "lobby" or s.kind == "bot" and flow.phase == "lobby": seats.erase(s)
		else: s["gone"] = true; _adopt(id)
	_seats_changed()

func _adopt(id: int) -> void:            # a bot takes over, also an open question
	pad(id).clear()
	if forms.has(id): forms[id]["at"] = _t + 1.0

func my_look(kind: String) -> Dictionary: return Look.clean(Cfg.d.look) if kind == "kbm" and Cfg.d.look else Look.random()
func set_look(id: int, look: Dictionary) -> void:
	if net.client: net.send(["look", id, look], 1); return
	seat(id)["look"] = Look.clean(look); _seats_changed()

func cycle_color(id: int) -> void:
	if net.client: net.send(["color", id], 1); return
	var used := seats.map(func(s: Dictionary) -> int: return s.col); var s := seat(id)
	for i in range(1, 8):
		var c: int = (s.col + i) % 8
		if not c in used: s.col = c; break
	_seats_changed()

func rename(id: int, nam: String) -> void:
	if net.client: net.send(["name", id, nam], 1); return
	seat(id).name = nam.strip_edges().left(12) if nam.strip_edges() else seat(id).name; _seats_changed()

func _seats_changed() -> void:
	if is_host(): net.send(["seats", seats])
	for c in _phone_seat: _phone_state(c)
	hud.seats_changed()

func _joy(dev: int, on: bool) -> void:
	if dev == mate: using = "kbm"; hud.seats_changed(); hud.device_changed()
	for s in seats:
		if s.peer == net.id() and s.dev == "pad:%d" % dev:
			if on: add_seat("pad", s.dev, s.name)
			elif flow.phase == "lobby": drop_seat(s.id)
			else: drop_seat(s.id); hud.pop([s.name + ": gamepad lost, a bot takes over", s.name + ": Controller weg, ein Bot übernimmt"])

var _kbm_used := false                    # the seat at the keyboard is there from the start; if nobody touches it, it makes room for phones
func _free_kbm() -> void:
	if _kbm_used or mate >= 0 or flow.phase != "lobby": return
	for s in seats: if s.peer == net.id() and s.dev == "kbm": drop_seat(s.id); return

func _input(e: InputEvent) -> void:      # unknown devices join with their main button
	if e is InputEventMouseMotion: Devices.moved += e.relative.length(); return
	if hud.typing(): return
	var kind := ""; var dev := ""
	if e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]: kind = "pad"; dev = "pad:%d" % e.device
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_E]: _kbm_used = true
		if e.physical_keycode == KEY_SPACE: kind = "kbm"; dev = "kbm"
		elif e.physical_keycode in [KEY_PERIOD, KEY_KP_0]: kind = "kb2"; dev = "kb2"
	if kind.is_empty() or kind == "pad" and _is_mate(e.device): return
	for s in seats: if s.peer == net.id() and s.dev == dev and not s.get("gone", false): return
	if flow.phase != "lobby" and not seats.any(func(s: Dictionary) -> bool: return s.dev == dev and s.peer == net.id()): return
	if kind == "pad" and mate == e.device: mate = -1
	add_seat(kind, dev, my_name() if kind == "kbm" else L.t("Player", "Spieler") + " %d" % (seats.size() + 1))
	Sfx.play("join"); get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- phones
func phone_says(c: int, x: Dictionary) -> void:
	if x.get("j") is String:
		_phone_seat[c] = -1
		add_seat("phone", "phone:%d" % c, x.j); _free_kbm()
		Sfx.play("join"); _phone_state(c)
		return
	var id := _seat_of(c)
	if id <= 0: return
	if x.get("m") is Array and x.m.size() == 2:
		var p := pad(id)
		p.move = Vector2(x.m[0], x.m[1]).limit_length(1.0) if x.m[0] is float and x.m[1] is float and absf(x.m[0]) < 9 and absf(x.m[1]) < 9 else Vector2.ZERO
		p.held = int(x.h) & 31 if x.get("h") is float else 0
		var n: Variant = x.get("c", [])
		if n is Array and n.size() in [3, 5]: for i in n.size(): if n[i] is float: p.cnt[i] = int(n[i])
	if x.has("d") and mine.has(id) and x.get("u") is float and int(x.u) == mine[id].uid and (x.d is String and x.d.length() < 200 or x.d is Array and x.d.size() < 3000): draft(id, x.d)
	if x.has("a") and mine.has(id) and x.get("u") is float and int(x.u) == mine[id].uid: answer(id, x.a)
	if x.has("bye"): drop_seat(id)

func _seat_of(c: int) -> int:
	for s in seats: if s.peer == net.id() and s.dev == "phone:%d" % c: return s.id
	return 0

func _phone_state(c: int) -> void:
	var id := _seat_of(c)
	if id == 0: phones.send(c, {"t": "full"}); return
	var btn: Array = [["Stick", "Stick"], ["OK", "OK"]]
	if mod and not mod.info.is_empty(): btn = mod.info.get("btn", btn)
	elif flow.phase == "lobby": btn = [["Walk", "Laufen"], ["Jump", "Springen"], ["Shove", "Schubsen"], ["Dress up", "Anziehen"]]
	phones.send(c, {"t": "pad", "game": mod.info.get("name", "") if mod else "", "btn": btn, "col": color(id).to_html(false), "name": nm(id), "phase": flow.phase})
	if mine.has(id): phones.send(c, {"t": "form", "f": mine[id]})
	else: phones.send(c, {"t": "form", "f": null})

func buzz(id: int, ms := 180) -> void:       # the controller of a seat trembles, if it belongs to this computer
	var s := seat(id)
	if testing or s.peer != net.id(): return
	if paddev(s) >= 0: Input.start_joy_vibration(paddev(s), .35, .7, ms / 1000.0)
	elif s.kind == "phone": phones.send(int(s.dev.substr(6)), {"t": "buzz", "ms": ms})

func phone_gone(c: int) -> void:
	var id := _seat_of(c); _phone_seat.erase(c)
	if id: drop_seat(id)

func _tell_phone(id: int) -> void: for c in _phone_seat: if _seat_of(c) == id: _phone_state(c)

# ---------------------------------------------------------------- questions (choice, text, drawing)
func ask(id: int, form: Dictionary) -> void:
	form = form.duplicate(true); form["uid"] = _uid; _uid += 1
	form["at"] = _t + randf_range(1.2, 5.0) * form.get("botspeed", 1.0)
	forms[id] = form
	_show_form(id, form)

func _show_form(id: int, form: Variant) -> void:
	var s := seat(id)
	if is_bot(s): return
	if s.peer != net.id(): net.send(["form", id, form], s.peer); return
	if form == null: mine.erase(id)
	else: mine[id] = form; _armed[id] = false
	if s.kind == "phone": _tell_phone(id)
	hud.forms_changed()

func unask(id := 0) -> void:             # 0 = everyone
	for i in forms.keys(): if id in [0, i]: forms.erase(i); _show_form(i, null)

func draft(id: int, v: Variant) -> void:      # not sent off yet: counts when the time runs out, so that nobody loses a picture for want of a click
	if not mine.has(id) or mine[id].get("keep", false): return
	if net.client: net.send(["draft", id, mine[id].uid, v], 1)
	elif forms.has(id): forms[id]["draft"] = v
func take_drafts() -> void:
	for i in forms.keys(): if forms.has(i) and forms[i].has("draft"): var v: Variant = forms[i].draft; forms[i].erase("draft"); answer(i, v)

func answer(id: int, v: Variant) -> void:
	if net.client:
		if not mine.has(id): return
		net.send(["ans", id, mine[id].uid, v], 1)
		if not mine[id].get("keep", false): mine.erase(id); _tell_phone(id); hud.forms_changed()
		return
	if not forms.has(id): return
	var f: Dictionary = forms[id]
	match f.t:                             # never trust what comes in
		"choice":
			if not (v is int or v is float) or int(v) < 0 or int(v) >= f.o.size(): return
			v = int(v)
		"text":
			if not v is String: return
			v = v.strip_edges().replace("\n", " ").left(f.get("max", 40))
			if v.is_empty(): return
		"draw":
			if not v is Array or v.size() > 3000: return
		"info": return
	if not f.get("keep", false): forms.erase(id); _show_form(id, null)
	if f.get("flag", false): var l: Dictionary = seat(id).look.duplicate(); l["art"] = Paint.pack(v); set_look(id, l); return
	if mod: mod.on_answer(id, v)

func numbered() -> bool: return mod != null and mod.info.get("need", "") == "mouse"      # where WASD runs, choices are made with 1, 2, 3
func _form_devices() -> void:            # up to four options can be picked with stick or buttons, without anybody seeing which
	for id: int in mine.keys():
		var f: Dictionary = mine[id]; var s := seat(id)
		if s.kind == "phone" or f.t != "choice" or f.o.size() > 4 or hud.typing() or numbered(): continue
		var k := -1
		var d := paddev(s)
		if d >= 0:
			for i in 4: if Input.is_joy_button_pressed(d, [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_B, JOY_BUTTON_A][i]) or Input.is_joy_button_pressed(d, [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN][i]): k = i
		var m := pad(id).move
		if k < 0 and m.length() > .7: k = (0 if m.x < 0 else 2) if absf(m.x) > absf(m.y) else (1 if m.y < 0 else 3)
		if f.o.size() == 1 and (k >= 0 or pad(id).down(0)): k = 0      # only "go on"
		if k < 0: _armed[id] = true
		elif _armed.get(id, false) and k < f.o.size(): _armed[id] = false; Sfx.play("tick"); answer(id, k)

func _bots_answer() -> void:
	for id: int in forms.keys():
		var f: Dictionary = forms[id]
		if is_bot(seat(id)) and f.t != "info" and _t >= f.at and mod:
			var v: Variant = mod.bot_answer(id, f)
			if v == null: f.at = _t + 1.0
			elif forms.has(id): f.at = _t + randf_range(1.5, 4.0); answer(id, v)

# ---------------------------------------------------------------- network
func _net_joined() -> void: net.send(["hello", VERSION, Filter.cat.size(), my_name(), my_look("kbm")], 1)

func _net_lost(why: Array) -> void:
	seats.clear(); _next_id = 1; mine.clear(); forms.clear()
	flow = {"phase": "lobby"}; _enter()
	add_seat("kbm", "kbm", my_name()); hud.pop(why); hud.connection_changed()
	if not testing: net.host()

func _net_came(peer: int, phone: bool) -> void:
	if phone:
		phones.came(peer); if _phone_seat.has(peer): _phone_state(peer)
	elif seats.any(func(s: Dictionary) -> bool: return s.peer == peer): net.send(["seats", seats], peer); net.send(["flow", _full_flow()], peer)      # the line was cut for a moment

func _net_gone(peer: int) -> void:
	if net.client: return
	for s in seats.duplicate(): if s.peer == peer: drop_seat(s.id)

func _net_msg(from: int, m: Array) -> void:
	if net.client:
		match m[0]:
			"seats": seats = m[1]; hud.seats_changed()
			"flow": flow = m[1]; coins = flow.get("coins", coins); board = flow.get("board", board); _enter()
			"k": if mod and m[2] == mod.get_meta("run"): mod.K = m[1]; mod.on_key("")      # setup() of the next game already sends, while the old one is still on screen here
			"s": if mod and m[4] == mod.get_meta("run"): mod.S = m[1]; mod.time = m[2]; mod.limit = m[3]
			"fx": if mod and m[3] == mod.get_meta("run"): mod.do_fx(m[1], m[2])
			"form": _show_form(m[1], m[2])
			"ready": _ready_ids = m[1]; hud.ready_changed(_ready_ids)
			"walk": if hud.stage: hud.stage.walk(m[1])
			"no": net.leave(); _net_lost(m[1])
		return
	match m[0]:                            # requests from guests; everything is checked
		"hello":
			if m.size() != 5 or not m[3] is String or m[1] != VERSION or m[2] != Filter.cat.size(): net.send(["no", ["Your version differs from the host's.", "Deine Fassung passt nicht zu der des Hosts."]], from); return
			net.send(["seats", seats], from); net.send(["flow", _full_flow()], from)
			add_seat("kbm", "kbm", m[3], from, m[4])
		"join": if m.size() == 5 and m[1] in ["kbm", "kb2", "pad", "phone"] and m[2] is String and m[3] is String: add_seat(m[1], m[2].left(40), m[3], from, m[4])
		"pad":
			if m.size() == 2 and m[1] is Dictionary: for id in m[1]: if id is int and m[1][id] is Array and seat(id).peer == from: pad(id).unpack(m[1][id])
		"ans": if m.size() == 4 and m[1] is int and seat(m[1]).peer == from and forms.has(m[1]) and m[2] is int and forms[m[1]].uid == m[2]: answer(m[1], m[3])
		"draft": if m.size() == 4 and m[1] is int and seat(m[1]).peer == from and forms.has(m[1]) and m[2] is int and forms[m[1]].uid == m[2] and (m[3] is String and m[3].length() < 200 or m[3] is Array and m[3].size() < 3000): forms[m[1]]["draft"] = m[3]
		"drop": if m.size() == 2 and m[1] is int and seat(m[1]).peer == from: drop_seat(m[1])
		"color": if m.size() == 2 and m[1] is int and seat(m[1]).peer == from: cycle_color(m[1])
		"look": if m.size() == 3 and m[1] is int and m[2] is Dictionary and seat(m[1]).peer == from: set_look(m[1], m[2])
		"name": if m.size() == 3 and m[1] is int and m[2] is String and seat(m[1]).peer == from: rename(m[1], m[2])

func send_keep() -> void:
	if is_host(): net.send(["k", mod.K, mod.get_meta("run")]); mod.on_key("")
func send_fx(n: String, a: Array) -> void:
	if not is_host() or not mod: return
	net.send(["fx", n, a, mod.get_meta("run")]); mod.do_fx(n, a)

# ---------------------------------------------------------------- run
func _go(f: Dictionary) -> void:
	flow = f; flow["coins"] = coins; flow["mode"] = opt.mode
	if mod and is_host(): flow["K"] = mod.K; flow["S"] = mod.S
	net.send(["flow", _full_flow()])
	_enter()

func _full_flow() -> Dictionary:
	var f := flow.duplicate()
	if mod: f["K"] = mod.K; f["S"] = mod.S
	return f

func _enter() -> void:                   # every computer: react to a new phase
	_t = 0; _ready_ids.clear()
	var want: String = flow.get("mod", "")
	if flow.phase in ["lobby", "final"] or want.is_empty(): _drop_mod()
	elif is_host(): pass                   # the host has already built it in _load
	elif mod == null or mod.get_meta("run", -1) != flow.run: _make_mod(); mod.K = flow.K; mod.S = flow.S; _build_mod()
	else: mod.K = flow.K; mod.S = flow.S
	if flow.phase == "lobby": mine.clear()
	Sfx.music({"lobby": "lobby", "final": "final"}.get(flow.phase, Sfx.for_game(mod.info) if mod else "lobby"))
	for c in _phone_seat: _phone_state(c)
	hud.phase_changed()
	if flow.phase != "play" and not testing: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _drop_mod() -> void:
	unask(); mine.clear()
	if mod: remove_child(mod); mod.queue_free(); mod = null

func _make_mod() -> void:
	_drop_mod()
	var id: String = flow.mod
	var path := "res://boards/board.gd" if id == "board" else "res://modules/%s/main.gd" % id
	mod = load(path).new()
	mod.info = Filter.cat.get(id, {"name": ["Board", "Brett"], "btn": [["Choose", "Wählen"], ["OK", "OK"]], "genre": "board", "music": "board"})
	mod.set_meta("run", flow.run); mod.ids = flow.ids; mod.team = flow.get("team", {}); mod.rng.seed = flow.seed
	mod.limit = mod.info.get("secs", 90)
	if flow.get("cross", ""): mod.knob = CROSS[flow.cross].k
	mod.visible = false

func _build_mod() -> void:
	add_child(mod); mod.build(); mod.on_key(""); mod.visible = true

func _load(f: Dictionary) -> void:       # host: put a cartridge in
	f["run"] = _uid; _uid += 1; f["seed"] = randi(); f["ids"] = seat_ids()
	if Filter.cat.get(f.mod, {}).get("teams", "") == "two": f["team"] = make_teams(Filter.cat[f.mod].genre)
	flow = f; _make_mod(); mod.setup(); _build_mod()

func make_teams(genre: String) -> Dictionary:       # balanced by how people did in this genre so far
	var a := seat_ids(); a.shuffle(); var sk: Dictionary = skill.get(genre, {})
	a.sort_custom(func(x: int, y: int) -> bool: return sk.get(x, .5) > sk.get(y, .5))
	var t := {}; var flip := randi() % 2
	for i in a.size(): t[a[i]] = ([0, 1, 1, 0][i % 4] + flip) % 2
	return t

func start(mode := "") -> void:
	if not is_host(): return
	if mode: opt.mode = mode
	while seats.size() < 2: add_bot()
	coins.clear(); for s in seats: coins[s.id] = 0
	board = {}; _recent.clear(); _next_game = ""; _next_cross = ""
	_round(1)

func start_single(id: String, cross := "") -> void:
	opt.mode = "single"; coins.clear(); for s in seats: coins[s.id] = 0
	_next_game = id; _next_cross = cross; _round(1)

func _round(n: int) -> void:
	board["round"] = n
	if opt.mode == "board": _load({"mod": "board", "phase": "board", "round": n}); _go(flow)
	else: _intro()

func pool() -> Array: return Filter.fits(seats, opt)

func _pick() -> String:
	var a := pool()
	if a.is_empty(): a = Filter.fits(seats)
	var fresh := a.filter(func(x: String) -> bool: return not x in _recent)
	if fresh.is_empty(): _recent = _recent.slice(-1); fresh = a.filter(func(x: String) -> bool: return not x in _recent)
	if fresh.is_empty(): fresh = a
	var g := {}                            # first the genre, then the game: no genre takes over
	for x in fresh: g.get_or_add(Filter.cat[x].genre, []).append(x)
	return g.values().pick_random().pick_random()

func _intro() -> void:
	var id := _next_game if _next_game and Filter.check(Filter.cat[_next_game], seats).is_empty() else _pick()
	var k: Array = Filter.cat[id].get("cross", []); var c := ""
	if _next_cross: c = _next_cross if _next_cross in k or _next_cross == "none" else k.pick_random() if k else ""
	elif opt.cross and k and opt.mode != "single" and randf() < .4: c = k.pick_random()
	if c == "none": c = ""
	_next_game = ""; _next_cross = ""
	_recent.append(id)
	_load({"mod": id, "phase": "intro", "cross": c, "round": board.get("round", 1)}); _go(flow)

func ready_up(id: int) -> void:
	if flow.phase in ["intro", "result", "final"] and not _ready_ids.has(id): _ready_ids[id] = true; Sfx.play("tick"); net.send(["ready", _ready_ids]); hud.ready_changed(_ready_ids)

func board_done() -> void:              # after the last game there is one more board phase, with the special prizes
	board = mod.K.duplicate(true)
	if board.get("done", false): _go({"phase": "final", "carts": board.get("carts", {})})
	else: _intro()
func set_next(id: String, cross: String) -> void: _next_game = id; _next_cross = cross

func _finish() -> void:                  # host: a game is over, hand out coins
	var r: Array = mod.rank(); var n := 0
	for g in r: n += g.size()
	var big := 2 if mod.info.length == "large" else 1
	var table := [10, 6, 4, 2] if n <= 4 else [10, 8, 6, 5, 4, 3, 2, 1]
	var gain := {}; var i := 0
	var two: bool = not mod.team.is_empty() and not mod.info.get("solo_rank", false)
	for g in r:
		for id in g: gain[id] = (8 if r.size() == 2 and i == 0 else 5 if r.size() == 1 else 3) * big if two else table[mini(i, table.size() - 1)] * big
		i += g.size()
	var sk: Dictionary = skill.get_or_add(mod.info.genre, {}); var place := 0
	for g in r:
		for id in g: sk[id] = lerpf(sk.get(id, .5), 1.0 - float(place) / maxf(1, n - 1), .4)
		place += g.size()
	for id in gain: coins[id] = coins.get(id, 0) + gain[id]
	unask()
	_go({"phase": "result", "mod": flow.mod, "run": flow.run, "ids": flow.ids, "seed": flow.seed, "team": flow.get("team", {}), "cross": flow.get("cross", ""), "rank": r, "gain": gain, "round": flow.round, "rounds": opt.rounds})

func _after_result() -> void:
	var n: int = board.get("round", 1)
	if opt.mode == "single": to_lobby()
	elif n >= opt.rounds and opt.mode != "board": _go({"phase": "final", "carts": board.get("carts", {})})
	else: _round(n + 1)

func to_lobby() -> void:
	if not is_host(): return
	for s in seats.duplicate(): if s.get("gone", false): seats.erase(s)
	_drop_mod(); _go({"phase": "lobby"}); _seats_changed()

func skip() -> void:
	if is_host() and flow.phase in ["intro", "play"] and mod: mod.over = true; _over_t = 9; if flow.phase == "intro": _next_round_free()
func _next_round_free() -> void: _intro() if opt.mode != "single" else to_lobby()

var _over_t := 0.0
func _physics_process(dt: float) -> void: if not manual: step(dt)

func step(dt: float) -> void:
	_t += dt; _tick += 1
	for s in seats: if local(s) and s.kind != "phone": Devices.read(s, pad(s.id), self)
	_form_devices()
	if net.client:
		if _tick % 2: return
		var d := {}
		for s in my_seats(): d[s.id] = pad(s.id).pack()
		if d and d != _sent: _sent = d; net.send(["pad", d], 1, true)      # only what has changed, every message costs
		return
	match flow.phase:
		"intro", "result", "final":
			var all := true; var human := false
			for s in seats:
				if is_bot(s): continue
				human = true
				pad(s.id).latch()
				if _t > .6 and pad(s.id).hit[0]: ready_up(s.id)
				if not _ready_ids.has(s.id): all = false
			var wait: float = {"intro": 60.0 if numbered() else 25.0, "result": 14.0, "final": 1e9}[flow.phase]
			if _t > 1.2 and (all and human) or _t > wait or (testing and _t > .2 and flow.phase != "final"):
				if flow.phase == "intro": _over_t = 0; _start_play()
				elif flow.phase == "result": _after_result()
				else: to_lobby()
		"play", "board":
			_bots_answer()
			if mod == null: return
			for id in mod.ids:
				var p := pad(id)
				if is_bot(seat(id)): mod.bot(id, p, dt)
				p.latch()
			if not mod.over:
				mod.time += dt; mod.tick(dt)
				if mod and flow.phase == "play" and not mod.phased and mod.time >= mod.limit: mod.over = true
				if mod and mod.over and flow.phase == "play": send_fx("say", [["Finish!", "Schluss!"]]); send_fx("snd", ["gong", 1.0])
			elif flow.phase == "play":
				_over_t += dt
				if _over_t > 1.7: _finish(); return
			if mod and _tick % 2 == 0: net.send(["s", mod.S, mod.time, mod.limit, mod.get_meta("run")], 0, true)

func _start_play() -> void:
	for id in mod.ids: pad(id).clear()
	mod.time = 0; flow.phase = "play"; _go(flow)
	send_fx("say", [["Go!", "Los!"]]); send_fx("snd", ["go", 1.0])

var _hands := ""
var _shown := ""
func _from_page() -> void:                 # for tests/web.mjs and web/shader.mjs: start a game from outside ("+" fills up with bots, "lobby" goes back)
	var p: Variant = JavaScriptBridge.eval("var p=window.PLAY||'';window.PLAY='';p", true)
	if not p is String or p.is_empty(): return
	if p == "skip": skip(); return
	if p == "go":
		if flow.phase == "intro" and mod: _start_play()
		return
	if flow.phase != "lobby": to_lobby()
	while p.ends_with("+") and seats.size() < 8: add_bot()
	p = p.trim_suffix("+")
	if p in ["mix", "board"]: opt.rounds = 2; start(p)
	elif Filter.cat.has(p): start_single(p, "none")

func _process(dt: float) -> void:
	if OS.has_feature("web") and _shown != flow.phase: _shown = flow.phase; JavaScriptBridge.eval("window.PHASE='%s'" % _shown, true)
	if OS.has_feature("web") and _hands != using + str(my_seats().size()): _hands = using + str(my_seats().size()); JavaScriptBridge.eval("window.HANDS='%s'" % _hands, true)      # for tests/both.mjs
	if OS.has_feature("web") and is_host() and Engine.get_process_frames() % 30 == 0: _from_page()
	if mod and mod.is_inside_tree(): mod.view(dt); mod.shake_view(dt)
