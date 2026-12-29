class_name QR
# Small QR code writer: bytes, versions 1 to 5, error level L, mask 0. Enough for an address.
const CAP := [17, 32, 53, 78, 106]
const DATA := [19, 34, 55, 80, 108]
const ECC := [7, 10, 15, 20, 26]

static func make(text: String) -> Array:      # rows of bools, [] if the text is too long
	var b := text.to_utf8_buffer(); var v := 0
	while v < 5 and CAP[v] < b.size(): v += 1
	if v == 5: return []
	var bits := []
	_put(bits, 4, 4); _put(bits, b.size(), 8)
	for x in b: _put(bits, x, 8)
	var total: int = DATA[v] * 8
	for i in mini(4, total - bits.size()): bits.append(0)
	while bits.size() % 8: bits.append(0)
	var pad := 0
	while bits.size() < total: _put(bits, [0xEC, 0x11][pad % 2], 8); pad += 1
	var d := []
	for i in DATA[v]:
		var x := 0
		for j in 8: x = x * 2 + bits[i * 8 + j]
		d.append(x)
	d.append_array(_rs(d, ECC[v]))
	var n := 21 + v * 4
	var m := []; var f := []                   # module on/off, reserved
	for y in n:
		var r1 := []; r1.resize(n); r1.fill(false); m.append(r1)
		var r2 := []; r2.resize(n); r2.fill(false); f.append(r2)
	for c in [[0, 0], [n - 7, 0], [0, n - 7]]:
		for y in range(-1, 8): for x in range(-1, 8):
			var X: int = c[0] + x; var Y: int = c[1] + y
			if X < 0 or Y < 0 or X >= n or Y >= n: continue
			var q := maxi(absi(x - 3), absi(y - 3))
			m[Y][X] = q != 2 and q < 4; f[Y][X] = true
	for i in range(8, n - 8):
		m[6][i] = i % 2 == 0; f[6][i] = true
		m[i][6] = i % 2 == 0; f[i][6] = true
	if v > 0:
		var c := n - 7
		for y in range(-2, 3): for x in range(-2, 3): m[c + y][c + x] = maxi(absi(x), absi(y)) != 1; f[c + y][c + x] = true
	m[n - 8][8] = true; f[n - 8][8] = true
	var fmt := 0b01 << 3; var r := fmt         # level L, mask 0
	for i in 10: r = (r << 1) ^ ((r >> 9) * 0x537)
	fmt = ((fmt << 10) | (r & 0x3FF)) ^ 0x5412
	for i in 15:
		var on := (fmt >> i) & 1 == 1
		var p1: Array = [8, i] if i < 6 else [8, i + 1] if i < 8 else [7, 8] if i == 8 else [14 - i, 8]      # x, y around the top left corner
		var p2: Array = [n - 1 - i, 8] if i < 8 else [8, n - 15 + i]
		for p in [p1, p2]: m[p[1]][p[0]] = on; f[p[1]][p[0]] = true
	var k := 0; var x := n - 1; var up := true
	while x > 0:
		if x == 6: x -= 1
		for i in n:
			var y := n - 1 - i if up else i
			for xx: int in [x, x - 1]:
				if f[y][xx]: continue
				var bit := false
				if k < d.size() * 8: bit = (d[k >> 3] >> (7 - (k & 7))) & 1 == 1
				k += 1
				m[y][xx] = bit != ((xx + y) % 2 == 0)
		x -= 2; up = not up
	return m

static func _put(a: Array, v: int, n: int) -> void: for i in n: a.append((v >> (n - 1 - i)) & 1)

static func _mul(a: int, b: int) -> int:
	var r := 0
	for i in 8:
		if b & 1: r ^= a
		b >>= 1; a <<= 1
		if a & 256: a ^= 0x11D
	return r

static func _rs(d: Array, n: int) -> Array:
	var g := [1]; var root := 1
	for i in n:
		var h := []; h.resize(g.size() + 1); h.fill(0)
		for j in g.size(): h[j] ^= g[j]; h[j + 1] ^= _mul(g[j], root)
		g = h; root = _mul(root, 2)
	var r := []; r.resize(n); r.fill(0)
	for x in d:
		var k: int = x ^ r[0]
		r.remove_at(0); r.append(0)
		for j in n: r[j] ^= _mul(g[j + 1], k)
	return r

static func texture(text: String) -> ImageTexture:
	var m := make(text); if m.is_empty(): return null
	var n := m.size(); var im := Image.create(n + 8, n + 8, false, Image.FORMAT_L8); im.fill(Color.WHITE)
	for y in n: for x in n: if m[y][x]: im.set_pixel(x + 4, y + 4, Color.BLACK)
	return ImageTexture.create_from_image(im)
