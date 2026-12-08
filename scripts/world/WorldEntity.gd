extends Node2D
## Anything placed on a map: NPCs, enemies, save lanterns, items, signs,
## puzzle stones, blockers and inspectable objects. Behaviour is chosen by
## data["type"]. Sprites animate from the anims declared in
## tools/build_sprites.py (an NPC named "mira" plays "mira_idle" if it exists).

const SpriteLib = preload("res://scripts/art/SpriteLib.gd")

var data: Dictionary = {}
var kind: String = ""
var sprite: Sprite2D
var origin: Vector2
var t: float = 0.0
var disabled_until: float = 0.0
var light: PointLight2D
var still_name: String = ""
var anim_name: String = ""
var react_t: float = 0.0   # >0 while doing a little "noticed you" hop


func setup(d: Dictionary) -> void:
	data = d
	kind = d.get("type", "npc")
	origin = position
	t = randf() * 10.0
	sprite = Sprite2D.new()
	sprite.scale = Vector2(2, 2)
	add_child(sprite)
	refresh_sprite()
	if d.get("flip", false):
		sprite.flip_h = true
	if kind == "save":
		light = PointLight2D.new()
		light.texture = _glow_texture()
		light.color = Color("ffd98a")
		light.energy = 0.0
		light.texture_scale = 2.5
		light.position = Vector2(0, -20)
		add_child(light)


func refresh_sprite() -> void:
	var sname: String = data.get("sprite", "")
	match kind:
		"save": sname = "lantern"
		"stone": sname = "stone_lit" if GameState.get_flag("stone_lit." + data.get("id", "")) or GameState.get_flag(data.get("solved_flag", "")) else "stone"
		"item": sname = data.get("sprite", "shard")
		"sign": sname = "sign"
		"blocker": sname = "stone"
		"enemy": sname = DB.enemy(data.get("enemy", "")).get("sprite", "lostling")
	for alt in data.get("sprite_if", []):
		if GameState.check(alt.get("if", "")):
			sname = alt["sprite"]
			break
	still_name = sname
	anim_name = sname + "_idle" if SpriteLib.has_anim(sname + "_idle") else ""
	for alt in data.get("anim_if", []):
		if GameState.check(alt.get("if", "")):
			anim_name = alt["anim"]
			break
	if sname == "":
		sprite.texture = null
		return
	sprite.texture = SpriteLib.anim_texture(anim_name, t) if anim_name != "" else SpriteLib.texture(sname)
	_place_sprite()
	if kind == "blocker":
		sprite.texture = SpriteLib.texture("stone")
		sprite.modulate = Color("6a4a8a")


func _place_sprite() -> void:
	## Feet on the entity's origin, whatever the sprite height.
	if sprite.texture:
		sprite.offset = Vector2(0, -sprite.texture.get_height() / 2.0 + 2.0)


static func _glow_texture() -> Texture2D:
	var g := GradientTexture2D.new()
	g.width = 128
	g.height = 128
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	g.gradient = grad
	return g


func is_active() -> bool:
	## Hidden when its condition fails or it's been resolved (picked up, spared...).
	if data.has("if") and not GameState.check(data["if"]):
		return false
	if data.has("unless") and GameState.check(data["unless"]):
		return false
	var id: String = data.get("id", "")
	if kind == "enemy" and (GameState.get_flag("resolved." + id)):
		return false
	if kind == "item" and GameState.get_flag("picked." + id):
		return false
	return true


func is_solid() -> bool:
	if not visible:
		return false
	if kind == "inspect":
		return data.get("solid", false)
	return kind in ["npc", "save", "sign", "stone", "blocker"]


func blocker_rect() -> Rect2:
	if kind == "blocker" or (kind == "inspect" and sprite.texture == null):
		return Rect2(position + Vector2(-16, -28), Vector2(32, 32))  # whole tile
	return Rect2(position + Vector2(-13, -12), Vector2(26, 14))


func interact_rect() -> Rect2:
	return Rect2(position + Vector2(-18, -30), Vector2(36, 36))


func notice() -> void:
	## Small hop when talked to: people look up when you speak to them.
	react_t = 0.25


func _process(delta: float) -> void:
	t += delta
	if anim_name != "" and sprite.texture != null:
		sprite.texture = SpriteLib.anim_texture(anim_name, t)
	var lift := 0.0
	if react_t > 0.0:
		react_t = maxf(0.0, react_t - delta)
		lift = -2.0 if react_t > 0.12 else -1.0
	if kind == "enemy" and visible:
		var wander: float = data.get("wander", 24.0)
		position = (origin + Vector2(sin(t * 0.7) * wander, cos(t * 0.45) * wander * 0.4)).round()
		sprite.modulate.a = 0.4 if Time.get_ticks_msec() / 1000.0 < disabled_until else 1.0
	elif data.get("float", false) or kind == "item":
		# Whole-pixel float so the art never sub-pixel smears.
		lift += round(sin(t * 2.2) * 1.5)
	if sprite.texture:
		sprite.offset.y = -sprite.texture.get_height() / 2.0 + 2.0 + lift
	if light:
		var ow := get_parent().get_parent()
		var dl = ow.get("daylight") if ow else null
		var night: float = 1.0 - float(dl) if dl != null else 0.3
		light.energy = 0.35 + night * 0.9 + sin(t * 3.0) * 0.05
