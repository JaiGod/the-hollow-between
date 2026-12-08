extends RefCounted
## Pixel-art pipeline, stage 2: maps are ASCII grids; this bakes them into one
## 16px-per-tile texture (drawn at 2x).
##
## Every tile looks at its neighbours, which is what makes a map read as a
## place instead of a grid: forest canopies merge into one mass with trunks
## only along the bottom edge, paths have soft irregular borders, water has
## banks and a foam line, roofs have ridges and eaves, and anything tall casts
## a shadow onto the tile below it. All detail is deterministic (hashed from
## the tile position), so the same map always bakes identically.
## Light comes from the top-left, as in the sprites.

const TILE := 16

const SOLID := "#~Whrdxbt"
## Tiles that cast a shadow on the tile beneath them.
const TALL := "#hrbWd"
## Tiles a path blends into without a grass border.
const PATHLIKE := ",=fdp"

# --- tile colours (same hue families as data/art/sprites.json) ------------
const G0 := Color("1f3a2a")
const G1 := Color("2b4d33")
const G2 := Color("3a6440")
const G3 := Color("557f4b")
const G4 := Color("7fa35f")

const C0 := Color("11241c")
const C1 := Color("1a3326")
const C2 := Color("254a31")
const C3 := Color("36663f")
const C4 := Color("4f8a4e")
const C5 := Color("79ad62")

const P0 := Color("4b3a2c")
const P1 := Color("6e5741")
const P2 := Color("86694c")
const P3 := Color("a3845f")

const W0 := Color("1a2a4a")
const W1 := Color("22385e")
const W2 := Color("2e4f7c")
const W3 := Color("5f8fb4")
const W4 := Color("a6d0e0")
const BANK := Color("3b2e24")

const S0 := Color("2e2a3c")
const S1 := Color("4a4560")
const S2 := Color("6a6482")
const S3 := Color("8e88a6")

const T0 := Color("2e1d1a")
const T1 := Color("4a2e22")
const T2 := Color("6b4430")
const T3 := Color("8a5a3c")

const R0 := Color("3a1e34")
const R1 := Color("5a2e4e")
const R2 := Color("7a4466")
const R3 := Color("9a6080")

const H0 := Color("3e2618")
const H1 := Color("5e3a22")
const H2 := Color("7e5432")
const H3 := Color("a07448")

const F0 := Color("7a6650")
const F1 := Color("a08a6c")
const F2 := Color("c0ac88")
const F3 := Color("d8c8a4")
const PAPER := Color("f0e8d4")
const PAPER_LINE := Color("b8a888")

const LIGHT := Color("ffd878")
const LIGHT2 := Color("f0a840")
const OUTLINE := Color("1b1324")
const VOID := Color("0b0816")

const BOOKS := [Color("7a3040"), Color("34507a"), Color("4a6a34"), Color("a07a3a"), Color("5a3a7a"), Color("8a6f52"), Color("3a6a6a")]

static var _rows: Array = []
static var _w: int = 0
static var _h: int = 0


static func is_solid(ch: String) -> bool:
	return SOLID.contains(ch)


static func _hash(x: int, y: int, salt: int) -> int:
	var n := x * 374761393 + y * 668265263 + salt * 1274126177
	n = (n ^ (n >> 13)) * 1274126177
	return absi(n ^ (n >> 16))


static func _ch(tx: int, ty: int) -> String:
	if ty < 0 or ty >= _h or tx < 0 or tx >= _w:
		return "#"
	var row: String = _rows[ty]
	return row[tx] if tx < row.length() else "#"


static func bake(rows: Array) -> ImageTexture:
	return ImageTexture.create_from_image(bake_image(rows))


static func bake_image(rows: Array) -> Image:
	_rows = rows
	_h = rows.size()
	_w = 0
	for r in rows:
		_w = max(_w, (r as String).length())
	var img := Image.create(_w * TILE, _h * TILE, false, Image.FORMAT_RGBA8)
	for ty in _h:
		for tx in _w:
			_draw_tile(img, tx, ty, _ch(tx, ty))
	for ty in _h:
		for tx in _w:
			_shadow_pass(img, tx, ty)
	return img


static func water_tiles(rows: Array) -> Array:
	## Tile coords of open water, for the animated glint overlay.
	var out: Array = []
	for ty in rows.size():
		var row: String = rows[ty]
		for tx in row.length():
			if row[tx] == "~":
				out.append(Vector2i(tx, ty))
	return out


# ----------------------------------------------------------------- helpers

static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _bump(v: int, period: int, height: float) -> int:
	## Scalloped edge: a row of rounded bumps `period` px apart.
	var f := float(posmod(v, period)) / period * 2.0 - 1.0
	return int(round(height * sqrt(maxf(0.0, 1.0 - f * f))))


# ------------------------------------------------------------------- tiles

static func _draw_tile(img: Image, tx: int, ty: int, ch: String) -> void:
	match ch:
		".", "\"", ":":
			_grass(img, tx, ty, ch)
		",":
			_path(img, tx, ty)
		"#":
			_tree(img, tx, ty)
		"t":
			_grass(img, tx, ty, ".")
			_stump(img, tx, ty)
		"~":
			_water(img, tx, ty)
		"=":
			_bridge(img, tx, ty)
		"W":
			_wall(img, tx, ty)
		"f":
			_plaza(img, tx, ty)
		"r":
			_roof(img, tx, ty)
		"h":
			_house_wall(img, tx, ty, false)
		"d":
			_house_wall(img, tx, ty, true)
		"p":
			_paper_floor(img, tx, ty)
		"b":
			_shelves(img, tx, ty)
		"x", "*":
			_void(img, tx, ty)
		_:
			img.fill_rect(Rect2i(tx * TILE, ty * TILE, TILE, TILE), Color.MAGENTA)


static func _grass_pixel(gx: int, gy: int) -> Color:
	var hv := _hash(gx, gy, 3)
	if hv % 23 == 0:
		return G2
	if hv % 61 == 0:
		return G0
	return G1


static func _grass(img: Image, tx: int, ty: int, ch: String) -> void:
	var ox := tx * TILE
	var oy := ty * TILE
	for y in TILE:
		for x in TILE:
			img.set_pixel(ox + x, oy + y, _grass_pixel(ox + x, oy + y))
	# tufts: little three-blade clumps, never a single noisy pixel
	for i in 3:
		var hv := _hash(tx, ty, 10 + i)
		var x := 2 + hv % 12
		var y := 4 + (hv / 16) % 11
		_px(img, ox + x, oy + y, G2)
		_px(img, ox + x - 1, oy + y - 1, G3)
		_px(img, ox + x + 1, oy + y - 1, G3)
		if hv % 3 == 0:
			_px(img, ox + x + 1, oy + y - 2, G4)
	# Unfinished edges: grass that meets unpainted sky is outlined in pencil.
	for side: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		if not "*x".contains(_ch(tx + side.x, ty + side.y)):
			continue
		for i in TILE:
			if (ox + oy + i) % 4 == 3:
				continue
			var x: int = i if side.x == 0 else (0 if side.x < 0 else TILE - 1)
			var y: int = i if side.y == 0 else (0 if side.y < 0 else TILE - 1)
			_px(img, ox + x, oy + y, PAPER_LINE)
	if ch == "\"":
		for i in 3:
			var hv := _hash(tx, ty, 20 + i)
			var x := 3 + hv % 10
			var y := 3 + (hv / 16) % 10
			var petal: Color = [Color("c0a0ff"), Color("fff6e6"), Color("e8a0b8")][hv % 3]
			_px(img, ox + x, oy + y + 1, G3)
			_px(img, ox + x, oy + y + 2, G3)
			_px(img, ox + x - 1, oy + y, petal)
			_px(img, ox + x + 1, oy + y, petal)
			_px(img, ox + x, oy + y - 1, petal)
			_px(img, ox + x, oy + y, LIGHT)
	elif ch == ":":
		# memory moss: soft glowing clusters
		for i in 4:
			var hv := _hash(tx, ty, 30 + i)
			var x := 2 + hv % 12
			var y := 2 + (hv / 16) % 12
			_px(img, ox + x, oy + y, Color("6fa0e0"))
			_px(img, ox + x + 1, oy + y, Color("3a5aa8"))
			_px(img, ox + x, oy + y + 1, Color("3a5aa8"))
			if hv % 2 == 0:
				_px(img, ox + x, oy + y, Color("b4e4ff"))


static func _path(img: Image, tx: int, ty: int) -> void:
	var ox := tx * TILE
	var oy := ty * TILE
	for y in TILE:
		for x in TILE:
			var hv := _hash(ox + x, oy + y, 5)
			var c := P1
			if hv % 7 == 0:
				c = P2
			elif hv % 19 == 0:
				c = P0
			img.set_pixel(ox + x, oy + y, c)
	for i in 2:
		var hv := _hash(tx, ty, 40 + i)
		var x := 2 + hv % 11
		var y := 2 + (hv / 16) % 11
		_px(img, ox + x, oy + y, P3)
		_px(img, ox + x + 1, oy + y, P3)
		_px(img, ox + x, oy + y + 1, P0)
		_px(img, ox + x + 1, oy + y + 1, P0)
	var up := not PATHLIKE.contains(_ch(tx, ty - 1))
	var down := not PATHLIKE.contains(_ch(tx, ty + 1))
	var left := not PATHLIKE.contains(_ch(tx - 1, ty))
	var right := not PATHLIKE.contains(_ch(tx + 1, ty))
	for y in TILE:
		for x in TILE:
			var gx := ox + x
			var gy := oy + y
			# distance into the grass border on each open side (1-2 px, irregular)
			var edge := 99
			if up:
				edge = mini(edge, y - (1 + _hash(gx, ty, 7) % 2))
			if down:
				edge = mini(edge, (TILE - 1 - y) - (1 + _hash(gx, ty + 1, 7) % 2))
			if left:
				edge = mini(edge, x - (1 + _hash(tx, gy, 8) % 2))
			if right:
				edge = mini(edge, (TILE - 1 - x) - (1 + _hash(tx + 1, gy, 8) % 2))
			# rounded outer corners
			var r := 4.0
			if up and left and x < 4 and y < 4 and Vector2(x, y).distance_to(Vector2(r, r)) > r:
				edge = -1
			if up and right and x > 11 and y < 4 and Vector2(x, y).distance_to(Vector2(15 - r, r)) > r:
				edge = -1
			if down and left and x < 4 and y > 11 and Vector2(x, y).distance_to(Vector2(r, 15 - r)) > r:
				edge = -1
			if down and right and x > 11 and y > 11 and Vector2(x, y).distance_to(Vector2(15 - r, 15 - r)) > r:
				edge = -1
			if edge < 0:
				img.set_pixel(gx, gy, _grass_pixel(gx, gy))
			elif edge == 0:
				img.set_pixel(gx, gy, P0)


static func _tree(img: Image, tx: int, ty: int) -> void:
	var ox := tx * TILE
	var oy := ty * TILE
	var open_up := _ch(tx, ty - 1) != "#"
	var open_down := _ch(tx, ty + 1) != "#"
	var open_left := _ch(tx - 1, ty) != "#"
	var open_right := _ch(tx + 1, ty) != "#"
	for y in TILE:
		for x in TILE:
			var gx := ox + x
			var gy := oy + y
			img.set_pixel(gx, gy, _canopy_pixel(gx, gy))
	# Ground showing beside or below the forest edge
	for y in TILE:
		for x in TILE:
			var gx := ox + x
			var gy := oy + y
			var top := 2 + 2 - _bump(gx, 8, 2.0)
			var bottom := 10 + _bump(gx + 4, 8, 2.0)
			var lft := 2 + 2 - _bump(gy, 7, 2.0)
			var rgt := 13 - 2 + _bump(gy + 3, 7, 2.0)
			var outside := (open_up and y < top) or (open_down and y > bottom) \
				or (open_left and x < lft) or (open_right and x > rgt)
			if outside:
				img.set_pixel(gx, gy, G0 if open_down and y > bottom else _grass_pixel(gx, gy))
				continue
			# outlines + rim light
			if open_up and y == top:
				img.set_pixel(gx, gy, C0)
			elif open_up and y == top + 1:
				img.set_pixel(gx, gy, C5)
			elif open_down and y == bottom:
				img.set_pixel(gx, gy, C0)
			elif open_down and y == bottom - 1:
				img.set_pixel(gx, gy, C1)
			elif open_left and x == lft:
				img.set_pixel(gx, gy, C0)
			elif open_left and x == lft + 1:
				img.set_pixel(gx, gy, C4)
			elif open_right and x == rgt:
				img.set_pixel(gx, gy, C0)
			elif open_right and x == rgt - 1:
				img.set_pixel(gx, gy, C1)
	# Trunks only where the forest meets open ground below
	if open_down and _hash(tx, ty, 51) % 4 != 0:
		var hv := _hash(tx, ty, 50)
		var cx := 4 + hv % 8
		var wide := 1 if hv % 3 == 0 else 0
		for y in range(10 + _bump(ox + cx, 8, 2.0), TILE):
			var flare := 1 if y == TILE - 1 else 0
			for x in range(cx - 1 - flare, cx + 3 + wide + flare):
				var c := T2
				if x == cx - 1 - flare or x == cx + 2 + wide + flare:
					c = OUTLINE
				elif x == cx:
					c = T3
				elif x >= cx + 1 + wide:
					c = T1
				_px(img, ox + x, oy + y, c)


static func _canopy_pixel(gx: int, gy: int) -> Color:
	## Overlapping leaf clumps on a staggered grid; lower rows overlap upper
	## ones like scales, each clump lit from the top-left.
	# Clump centres sit on a 10x7 staggered grid, jittered so no two
	# neighbouring clumps line up. The lowest clump covering a pixel wins.
	var j := floori(gy / 7.0)
	var best_cy := -99999
	var result := C1 if _hash(gx, gy, 9) % 4 else C0
	for row: int in [j - 1, j, j + 1]:
		var off: int = 5 if posmod(row, 2) == 1 else 0
		var i := floori((gx + off) / 10.0)
		for col: int in [i - 1, i, i + 1]:
			var hv := _hash(col, row, 22)
			var cx: int = col * 10 + 5 - off + (hv % 3) - 1
			var cy: int = row * 7 + 3 + ((hv / 3) % 3) - 1
			var rad: float = 5.2 + float((hv / 9) % 3) * 0.4
			var dx: int = gx - cx
			var dy: int = gy - cy
			var d := sqrt(float(dx * dx + dy * dy))
			if d <= rad and cy > best_cy:
				best_cy = cy
				var lit: float = (dx + dy * 1.3) / rad
				if d > rad - 1.0 and dy >= 0:
					result = C1
				elif lit < -0.95:
					result = C5 if (dx + dy) % 3 == 0 else C4
				elif lit < -0.35:
					result = C4 if _hash(gx, gy, 23) % 3 == 0 else C3
				elif lit < 0.45:
					result = C3 if _hash(gx, gy, 24) % 4 else C2
				else:
					result = C2
	return result


static func _stump(img: Image, tx: int, ty: int) -> void:
	var ox := tx * TILE
	var oy := ty * TILE
	for x in range(3, 13):
		_px(img, ox + x, oy + 14, G0)
	for y in range(7, 14):
		for x in range(4, 12):
			var c := T2
			if x == 4 or x == 11 or y == 13:
				c = OUTLINE
			elif x == 5:
				c = T3
			elif x == 10:
				c = T1
			_px(img, ox + x, oy + y, c)
	for y in range(5, 8):
		for x in range(4, 12):
			var c := Color("c8a070")
			if y == 5 and (x == 4 or x == 11):
				continue
			if x == 4 or x == 11 or y == 5:
				c = OUTLINE
			elif (x == 7 or x == 8) and y == 6:
				c = Color("a88a66")
			_px(img, ox + x, oy + y, c)


static func _water(img: Image, tx: int, ty: int) -> void:
	var ox := tx * TILE
	var oy := ty * TILE
	var land := func(ch: String) -> bool: return ch != "~" and ch != "="
	var up: bool = land.call(_ch(tx, ty - 1))
	var down: bool = land.call(_ch(tx, ty + 1))
	var left: bool = land.call(_ch(tx - 1, ty))
	var right: bool = land.call(_ch(tx + 1, ty))
	var deep := not (up or down or left or right)
	for y in TILE:
		for x in TILE:
			var gx := ox + x
			var gy := oy + y
			var c := W1
			if deep and _hash(gx / 4, gy / 3, 11) % 6 == 0:
				c = W0
			var d := 99
			if up: d = mini(d, y)
			if down: d = mini(d, TILE - 1 - y)
			if left: d = mini(d, x)
			if right: d = mini(d, TILE - 1 - x)
			var r := 5.0
			var corner := -1.0
			if up and left and x < 5 and y < 5: corner = Vector2(x, y).distance_to(Vector2(r, r)) - r
			if up and right and x > 10 and y < 5: corner = Vector2(x, y).distance_to(Vector2(15 - r, r)) - r
			if down and left and x < 5 and y > 10: corner = Vector2(x, y).distance_to(Vector2(r, 15 - r)) - r
			if down and right and x > 10 and y > 10: corner = Vector2(x, y).distance_to(Vector2(15 - r, 15 - r)) - r
			if corner > 0.0:
				img.set_pixel(gx, gy, _grass_pixel(gx, gy))
				continue
			if corner > -1.0 and corner <= 0.0:
				d = 0
			match d:
				0: c = BANK
				1: c = W4 if (gx + gy) % 2 == 0 else W3
				2: c = W3 if _hash(gx, gy, 12) % 3 == 0 else W2
				3: c = W2
			img.set_pixel(gx, gy, c)
	# inner corners: a pinch of foam where only the diagonal is land
	for pair in [[-1, -1, 0, 0], [1, -1, 15, 0], [-1, 1, 0, 15], [1, 1, 15, 15]]:
		if land.call(_ch(tx + pair[0], ty + pair[1])) and not land.call(_ch(tx + pair[0], ty)) and not land.call(_ch(tx, ty + pair[1])):
			_px(img, ox + pair[2], oy + pair[3], BANK)
			_px(img, ox + pair[2] - pair[0], oy + pair[3], W4)
			_px(img, ox + pair[2], oy + pair[3] - pair[1], W4)


static func _bridge(img: Image, tx: int, ty: int) -> void:
	var ox := tx * TILE
	var oy := ty * TILE
	var across_x := _ch(tx, ty - 1) == "~" or _ch(tx, ty + 1) == "~"  # travel is horizontal
	for y in TILE:
		for x in TILE:
			var a := x if across_x else y   # position along the travel axis
			var b := y if across_x else x   # position across it
			var c := T2
			if a % 4 == 0:
				c = T1
			elif a % 4 == 1:
				c = T3
			if b <= 1 or b >= 14:
				c = W1  # water visible past the deck
			elif b == 2 or b == 13:
				c = OUTLINE
			elif b == 3:
				c = T3 if (a % 6) else T0
			img.set_pixel(ox + x, oy + y, c)


static func _wall(img: Image, tx: int, ty: int) -> void:
	var ox := tx * TILE
	var oy := ty * TILE
	for y in TILE:
		for x in TILE:
			var off := 0 if (y / 4) % 2 == 0 else 4
			var c := S2
			if y % 4 == 0 or (x + off) % 8 == 0:
				c = S0
			elif y % 4 == 1:
				c = S3
			img.set_pixel(ox + x, oy + y, c)


static func _plaza(img: Image, tx: int, ty: int) -> void:
	var ox := tx * TILE
	var oy := ty * TILE
	for y in TILE:
		for x in TILE:
			var gx := ox + x
			var gy := oy + y
			var row := gy / 5
			var off := (row % 2) * 3
			var lx := posmod(gx + off, 6)
			var ly := gy % 5
			var stone := _hash((gx + off) / 6, row, 13)
			var c := S2 if stone % 4 else S3
			if lx == 0 or ly == 0:
				c = S1
			elif lx == 1 or ly == 1:
				c = c.lightened(0.15)
			elif lx == 5 or ly == 4:
				c = c.darkened(0.15)
			img.set_pixel(gx, gy, c)
	# curb where the plaza meets grass
	var sides := [[0, -1], [0, 1], [-1, 0], [1, 0]]
	for s in sides:
		if _ch(tx + s[0], ty + s[1]) == "f":
			continue
		for i in TILE:
			var x: int = i if s[0] == 0 else (0 if s[0] < 0 else TILE - 1)
			var y: int = i if s[1] == 0 else (0 if s[1] < 0 else TILE - 1)
			_px(img, ox + x, oy + y, S0)


static func _roof(img: Image, tx: int, ty: int) -> void:
	var ox := tx * TILE
	var oy := ty * TILE
	var top := _ch(tx, ty - 1) != "r"
	var bottom := _ch(tx, ty + 1) != "r"
	var left := _ch(tx - 1, ty) != "r"
	var right := _ch(tx + 1, ty) != "r"
	for y in TILE:
		for x in TILE:
			var gx := ox + x
			var gy := oy + y
			var band := gy / 4
			var off := (band % 2) * 4
			var c := R1
			if gy % 4 == 0 or posmod(gx + off, 8) == 0:
				c = R0
			elif gy % 4 == 1:
				c = R2
			if top and y <= 2:
				c = [OUTLINE, R3, R2][y]
			if bottom and y >= 14:
				c = R0 if y == 14 else OUTLINE
			if (left and x == 0) or (right and x == TILE - 1):
				c = OUTLINE
			img.set_pixel(gx, gy, c)


static func _house_wall(img: Image, tx: int, ty: int, door: bool) -> void:
	var ox := tx * TILE
	var oy := ty * TILE
	var under_roof := _ch(tx, ty - 1) == "r"
	var bottom := not "hd".contains(_ch(tx, ty + 1))
	var left := not "hd".contains(_ch(tx - 1, ty))
	var right := not "hd".contains(_ch(tx + 1, ty))
	for y in TILE:
		for x in TILE:
			var gx := ox + x
			var c := H2
			if gx % 4 == 0:
				c = H0
			elif gx % 4 == 1:
				c = H3
			if under_roof and y <= 3:
				c = c.darkened(0.45 if y <= 1 else 0.25)
			if bottom and y >= 14:
				c = S1 if y == 14 else S0
			if (left and x == 0) or (right and x == TILE - 1):
				c = OUTLINE
			img.set_pixel(gx, oy + y, c)
	if door:
		for y in range(3, TILE):
			for x in range(3, 13):
				var c := H1 if x % 3 else H0
				if x == 3 or x == 12 or y == 3:
					c = OUTLINE
				elif y == 4:
					c = H0
				_px(img, ox + x, oy + y, c)
		_px(img, ox + 10, oy + 10, LIGHT)
		_px(img, ox + 10, oy + 11, LIGHT2)
		for x in range(4, 12):
			_px(img, ox + x, oy + 15, LIGHT2)  # warm light under the door
	elif not left and not right and _hash(tx, ty, 14) % 2 == 0:
		# lit window: frame, four panes, a sill
		for y in range(5, 13):
			for x in range(3, 13):
				var c := LIGHT
				if x == 3 or x == 12 or y == 5 or y == 12:
					c = OUTLINE
				elif x == 7 or x == 8 or y == 8:
					c = H0
				elif y == 6 or x == 4:
					c = Color("fff4c8")
				elif y > 9:
					c = LIGHT2
				_px(img, ox + x, oy + y, c)
		for x in range(2, 14):
			_px(img, ox + x, oy + 13, H3)


static func _paper_floor(img: Image, tx: int, ty: int) -> void:
	var ox := tx * TILE
	var oy := ty * TILE
	for y in TILE:
		for x in TILE:
			var gx := ox + x
			var gy := oy + y
			var c := F2
			if gy % 4 == 0 or posmod(gx + (gy / 4) * 7, 24) == 0:
				c = F0
			elif gy % 4 == 1:
				c = F3
			elif _hash(gx, gy, 15) % 17 == 0:
				c = F1
			img.set_pixel(gx, gy, c)
	if _hash(tx, ty, 16) % 5 == 0:
		# a loose page, dropped and never refiled
		var px := 2 + _hash(tx, ty, 17) % 8
		var py := 3 + _hash(tx, ty, 18) % 7
		for y in 5:
			for x in 6:
				_px(img, ox + px + x, oy + py + y, PAPER_LINE if (y == 2 and x > 0 and x < 5) else PAPER)
		for x in 6:
			_px(img, ox + px + x + 1, oy + py + 5, F0)


static func _shelves(img: Image, tx: int, ty: int) -> void:
	var ox := tx * TILE
	var oy := ty * TILE
	var top := _ch(tx, ty - 1) != "b"
	var left := _ch(tx - 1, ty) != "b"
	var right := _ch(tx + 1, ty) != "b"
	img.fill_rect(Rect2i(ox, oy, TILE, TILE), H0)
	for shelf in [[2, 6], [9, 13]]:
		var x := 1
		var n := 0
		while x < TILE - 1:
			var hv := _hash(tx * 31 + x, ty * 7 + shelf[0], 19)
			var bw := 1 + hv % 2
			var bh := 3 + (hv / 4) % 3
			if hv % 11 == 0:
				x += 2  # a gap where a book is missing
				continue
			var col: Color = BOOKS[(hv / 8) % BOOKS.size()]
			for bx in bw:
				for by in bh:
					var c := col
					if by == 0:
						c = col.lightened(0.25)
					_px(img, ox + x + bx, oy + shelf[1] - by, c)
			x += bw
			n += 1
		for x2 in TILE:
			_px(img, ox + x2, oy + shelf[1] + 1, H2)
			_px(img, ox + x2, oy + shelf[1] + 2, H1)
	if top:
		for x in TILE:
			_px(img, ox + x, oy, OUTLINE)
			_px(img, ox + x, oy + 1, H3)
	for y in TILE:
		if left:
			_px(img, ox, oy + y, OUTLINE)
			_px(img, ox + 1, oy + y, H2)
		if right:
			_px(img, ox + TILE - 1, oy + y, OUTLINE)
			_px(img, ox + TILE - 2, oy + y, H1)


static func _void(img: Image, tx: int, ty: int) -> void:
	var ox := tx * TILE
	var oy := ty * TILE
	img.fill_rect(Rect2i(ox, oy, TILE, TILE), VOID)
	for i in 2:
		var hv := _hash(tx, ty, 60 + i)
		_px(img, ox + hv % TILE, oy + (hv / 16) % TILE, Color("4a3a6a"))
	var hv2 := _hash(tx, ty, 62)
	if hv2 % 4 == 0:
		_px(img, ox + hv2 % 14 + 1, oy + (hv2 / 16) % 14 + 1, Color("8a7ac0"))
	if hv2 % 13 == 0:
		var sx := ox + 4 + hv2 % 8
		var sy := oy + 4 + (hv2 / 32) % 8
		_px(img, sx, sy, Color("fff6e6"))
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			_px(img, sx + d.x, sy + d.y, Color("c0a0ff"))


static func _shadow_pass(img: Image, tx: int, ty: int) -> void:
	## Anything tall darkens the top of the walkable tile beneath it.
	var ch := _ch(tx, ty)
	if TALL.contains(ch) or ch == "x" or ch == "*":
		return
	var above := _ch(tx, ty - 1)
	if not TALL.contains(above):
		return
	var ox := tx * TILE
	var oy := ty * TILE
	var depth := 4 if above == "#" else 3
	for y in depth:
		for x in TILE:
			var gx := ox + x
			var gy := oy + y
			var strong := y < depth - 2 or (y == depth - 2 and (gx + gy) % 2 == 0)
			if strong or (y == depth - 1 and _hash(gx, gy, 21) % 3 == 0):
				img.set_pixel(gx, gy, img.get_pixel(gx, gy).darkened(0.38))
