extends RefCounted
## Pixel-art pipeline, stage 1: sprites.
## Art is authored as ASCII in tools/build_sprites.py and exported to
## res://data/art/sprites.json (palette + sprites + animations). This file
## turns rows into cached textures. A hand-drawn PNG at
## res://art/sprites/<name>.png takes priority over the ASCII version.

const DATA_PATH := "res://data/art/sprites.json"

static var _cache: Dictionary = {}
static var _data: Dictionary = {}
static var _palette: Dictionary = {}


static func _ensure() -> void:
	if not _data.is_empty():
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	_data = parsed if parsed is Dictionary else {"palette": {}, "sprites": {}, "anims": {}}
	for ch in _data.get("palette", {}):
		_palette[ch] = Color(_data["palette"][ch])


static func color(ch: String) -> Color:
	## Shared palette lookup, so tiles, UI and effects use the same colours.
	_ensure()
	return _palette.get(ch, Color.MAGENTA)


static func has(sprite_name: String) -> bool:
	_ensure()
	return _data["sprites"].has(sprite_name) or ResourceLoader.exists("res://art/sprites/%s.png" % sprite_name)


static func has_anim(anim_name: String) -> bool:
	_ensure()
	return _data["anims"].has(anim_name)


static func anim_frames(anim_name: String) -> Array:
	_ensure()
	return _data["anims"].get(anim_name, {}).get("frames", [])


static func anim_fps(anim_name: String) -> float:
	_ensure()
	return float(_data["anims"].get(anim_name, {}).get("fps", 4.0))


static func anim_texture(anim_name: String, t: float) -> Texture2D:
	## Frame of `anim_name` at time t (seconds). Falls back to a still sprite.
	var frames := anim_frames(anim_name)
	if frames.is_empty():
		return texture(anim_name)
	var i := int(floor(t * anim_fps(anim_name))) % frames.size()
	return texture(frames[i])


static func texture(sprite_name: String) -> Texture2D:
	if _cache.has(sprite_name):
		return _cache[sprite_name]
	_ensure()
	var override_path := "res://art/sprites/%s.png" % sprite_name
	if ResourceLoader.exists(override_path):
		_cache[sprite_name] = load(override_path)
		return _cache[sprite_name]
	var rows: Array = _data["sprites"].get(sprite_name, _data["sprites"].get("sign", ["k"]))
	var img := image_from_rows(rows)
	var tex := ImageTexture.create_from_image(img)
	_cache[sprite_name] = tex
	return tex


static func image(sprite_name: String) -> Image:
	_ensure()
	return image_from_rows(_data["sprites"].get(sprite_name, ["k"]))


static func image_from_rows(rows: Array) -> Image:
	_ensure()
	var w := 0
	for r in rows:
		w = max(w, (r as String).length())
	var img := Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if _palette.has(ch):
				img.set_pixel(x, y, _palette[ch])
	return img
