class_name Pad extends RefCounted
# What one seat is pressing, no matter where it comes from: gamepad, keyboard, phone, bot or network.
enum {A, B, C, D, E}            # D and E only in games with "keys" in module.json
var move := Vector2.ZERO        # x right, y down the screen
var aim := Vector2.ZERO         # zero = aim where you walk
var held := 0                   # bit per button
var cnt := [0, 0, 0, 0, 0]            # press counter, so that short presses survive the network
var ext := []                   # extra data of a kit (shooter: position, view)
var hit := [false, false, false, false, false]  # pressed since the last tick, only valid inside Module.tick
var _seen := [0, 0, 0, 0, 0]

func down(b: int) -> bool: return held & (1 << b) != 0

func press(b: int, on := true) -> void:
	if on and not down(b): cnt[b] = (cnt[b] + 1) % 250
	held = (held | (1 << b)) if on else (held & ~(1 << b))

func tap(b: int) -> void: cnt[b] = (cnt[b] + 1) % 250

func latch() -> void:
	for i in 5:
		hit[i] = cnt[i] != _seen[i]
		_seen[i] = cnt[i]

func clear() -> void:
	move = Vector2.ZERO; aim = Vector2.ZERO; held = 0; ext = []
	for i in 5: _seen[i] = cnt[i]; hit[i] = false

func pack() -> Array: return [move.snapped(Vector2(.04, .04)), aim.snapped(Vector2(.01, .01)), held, cnt[0], cnt[1], cnt[2], cnt[3], cnt[4], ext]

func unpack(a: Array) -> void:           # comes from other computers, so nothing is taken for granted
	if a.size() != 9 or not a[0] is Vector2 or not a[1] is Vector2 or not a[2] is int or not a[8] is Array: return
	if not (a[0].is_finite() and a[1].is_finite()): return
	move = a[0].limit_length(1.0); aim = a[1].limit_length(1.0); held = a[2] & 31
	for i in 5: if a[3 + i] is int: cnt[i] = a[3 + i]
	ext = a[8]
