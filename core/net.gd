class_name Net extends Node
# Connection between computers and phones: everybody meets in a room of the small service in web/worker, addressed by four letters.
# One player hosts and decides, the others only send what they press.
signal msg(from: int, m: Array)          # from another computer
signal text(from: int, x: Dictionary)    # from a phone
signal came(peer: int, phone: bool)
signal gone(peer: int)
signal lost(why: Array)
signal joined
signal opened                            # host: the room is there, code is valid
const HOME := "https://junk-jam.zekit.workers.dev"
const ABC := "ABCDEFGHJKLMNPQRSTUVWXYZ"
var on := false                          # in a room, or on the way back into it
var client := false
var ready_ := false                      # the line is up
var code := ""
var peers := {}                          # host: peer -> is a phone
var rtt := {}                            # host: peer -> seconds there and back;  guest: 1 -> …
var lag := 0.0                           # tests: seconds of extra delay
var loss := 0.0                          # tests: share of dropped fast packets
var sent := 0                            # bytes and messages, for tests
var count := 0
var _ws: WebSocketPeer
var _key := ""
var _me := 1
var _all := []                           # waiting for everybody / for one
var _one := {}
var _fast := []
var _late := []
var _again := 0.0
var _since := 0.0
var _ping := 0.0
var _taken := 0

static func home() -> String:            # where page and room service live
	for x in OS.get_cmdline_user_args(): if x.begins_with("server="): return x.substr(7)
	if OS.has_feature("web"): return str(JavaScriptBridge.eval("location.origin", true))
	return HOME
static func short_home() -> String: return home().get_slice("://", 1)
static func ok_code(s: String) -> String:            # "ab cd", a whole link … -> ABCD or ""
	s = s.strip_edges().get_slice("#", s.count("#")).to_upper().replace(" ", "").replace("-", "")
	if s.length() != 4: return ""
	for c in s: if ABC.find(c) < 0: return ""
	return s

func id() -> int: return _me if on else 1
static func _token() -> String: return Crypto.new().generate_random_bytes(14).hex_encode()

func host() -> void:                     # opens a room; `opened` says when it is there
	leave(); on = true; client = false; _me = 1; _key = _token(); _taken = 0; _new_code(); _dial()
func _new_code() -> void:
	for x in OS.get_cmdline_user_args(): if x.begins_with("room="): code = x.substr(5); return
	code = ""; for b in Crypto.new().generate_random_bytes(4): code += ABC[b % ABC.length()]

func join(c: String) -> void:
	leave(); on = true; client = true; _me = -1; _key = _token(); code = c; _dial()

func _dial() -> void:
	_ws = WebSocketPeer.new(); _ws.inbound_buffer_size = 1 << 21; _ws.outbound_buffer_size = 1 << 20; _ws.max_queued_packets = 4096; ready_ = false; _again = 0
	var u := home().replace("http", "ws") + "/r/%s?k=%s%s" % [code, _key, "" if client else "&h=1"]
	if _ws.connect_to_url(u) != OK: _again = 1.0

func leave() -> void:
	if _ws: _flush(); _ws.close(1000)
	_ws = null; on = false; client = false; ready_ = false; code = ""; _me = 1; _since = 0; peers.clear(); rtt.clear(); _all.clear(); _one.clear(); _fast.clear(); _late.clear()

func _drop(why: Array) -> void: var was := client; leave(); if was: lost.emit(why)

func kick(p: int) -> void: send(["no", ["The host has closed the door.", "Der Host hat die Tür zugemacht."]], p)

func send(m: Array, to := 0, fast := false) -> void:
	if not on or not ready_ or not client and peers.is_empty(): return
	if fast and loss > 0 and randf() < loss: return
	if lag > 0: _late.append([Time.get_ticks_msec() + lag * 1000.0, var_to_bytes(m), to, fast]); return
	_queue(m, to, fast)

func _queue(m: Array, to: int, fast: bool) -> void:      # everything of one picture travels together
	if fast: _fast = m
	elif client or to == 0:
		if m[0] == "flow": _fast = []      # a picture of the old game must not arrive after the change to the new one
		_all.append(m)
	else:
		if not _all.is_empty(): _flush_list(_all, 0); _all = []      # keep the order
		_one.get_or_add(to, []).append(m)

func send_text(to: int, d: Dictionary) -> void:      # to a phone
	if ready_ and peers.get(to, false): var b := JSON.stringify(d).to_utf8_buffer(); b.insert(0, to); _put(b)

func _flush() -> void:
	if not ready_: return
	for p in _one: _flush_list(_one[p], p)
	_one.clear()
	if _fast and (client or _ws.get_current_outbound_buffered_amount() < 40000): _all.append(_fast)      # a slow line skips pictures instead of lagging behind
	_fast = []
	if _all: _flush_list(_all, 0); _all = []

func _flush_list(l: Array, to: int) -> void:
	if not client and to == 0 and not peers.values().has(false): return
	var b := var_to_bytes(l)
	if not client: b.insert(0, to)
	_put(b)
func _put(b: PackedByteArray) -> void: sent += b.size(); count += 1; _ws.put_packet(b)

func _got(from: int, b: PackedByteArray) -> void:
	var l: Variant = bytes_to_var(b)       # never contains objects
	if not l is Array: return
	for m: Variant in l:
		if not m is Array or m.is_empty() or not m[0] is String: continue
		match m[0]:
			"you": if client and m.size() == 2 and m[1] is int: _me = m[1]; joined.emit()
			"ping":
				if m.size() != 3: continue
				if client: rtt[1] = clampf((Time.get_ticks_msec() - int(m[1])) / 1000.0, 0, 2)
				elif m[2] is float: rtt[from] = clampf(m[2], 0, 1) if is_finite(m[2]) else 0.1; send(["ping", m[1], 0.0], from)
			_: msg.emit(from, m)
		if not on: return

func _process(dt: float) -> void:
	if not on: return
	while not _late.is_empty() and _late[0][0] <= Time.get_ticks_msec(): var x: Array = _late.pop_front(); _queue(bytes_to_var(x[1]), x[2], x[3])
	if _again > 0:
		_again -= dt
		if _again <= 0: _dial()
		return
	_ws.poll(); var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not ready_: ready_ = true; _since = 0; if not client: opened.emit()
		while on and _ws and _ws.get_available_packet_count() > 0:
			var b := _ws.get_packet()
			if client: _got(1, b); continue
			if b.size() < 2: continue
			var p := b[0]
			match b[1]:
				0, 1:
					peers[p] = b[1] == 1
					if b[1] == 0: _flush(); _flush_list([["you", p]], p)
					came.emit(p, b[1] == 1)
				2: _left(p)
				3: _from(p, b.slice(2))
		if client and on:
			_ping -= dt
			if _ping <= 0: _ping = 2.0; send(["ping", Time.get_ticks_msec(), float(rtt.get(1, .08))])
		if on: _flush()
	elif st == WebSocketPeer.STATE_CLOSED:
		var c := _ws.get_close_code(); var was := ready_; ready_ = false
		if c == 4009 and not client and _taken < 8 and not was: _taken += 1; _new_code(); _dial(); return
		if c == 4004: _drop(["There is no room with this code.", "Es gibt keinen Raum mit diesem Code."]); return
		if c == 4010: _drop(["The host has left.", "Der Host ist weg."]); return
		if c == 4013: _drop(["This room is full.", "Der Raum ist voll."]); return
		if c == 4001 or c == 4029: _drop(["The connection was closed.", "Die Verbindung wurde geschlossen."]); return
		_since += 1.2
		if _since > (24.0 if client else 60.0): _drop(["Connection lost.", "Verbindung verloren."]); return
		_again = 1.0                       # try to get back into the room

func _left(p: int) -> void:
	if not peers.has(p): return
	var phone: bool = peers[p]
	peers.erase(p); rtt.erase(p)
	if phone: Game.me.phones.left(p)
	else: gone.emit(p)

func _from(p: int, b: PackedByteArray) -> void:
	if not peers.has(p): return
	if not peers[p]: _got(p, b); return
	var x: Variant = JSON.parse_string(b.get_string_from_utf8())
	if x is Dictionary: text.emit(p, x)

func _notification(w: int) -> void: if w == NOTIFICATION_WM_CLOSE_REQUEST and on: leave()
