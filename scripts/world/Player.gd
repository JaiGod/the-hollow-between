extends Node2D
## Overworld player. Position is at the feet; collision is a small foot box
## checked against the map by the Overworld (no physics engine needed, which
## keeps movement crisp and identical on every platform).

const SpriteLib = preload("res://scripts/art/SpriteLib.gd")

const SPEED := 112.0
const RUN_MULT := 1.65
const STEP_EVERY := 26.0   # px walked per footstep sound

var overworld
var facing: Vector2 = Vector2.DOWN
var sprite: Sprite2D
var anim_t: float = 0.0
var idle_t: float = 0.0
var moving: bool = false
var trail: Array = []  # recent positions, used by following companions
var step_accum: float = 0.0
var stat_accum: float = 0.0


func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.scale = Vector2(2, 2)
	add_child(sprite)
	_update_sprite(0.0)


func foot_rect(at: Vector2) -> Rect2:
	return Rect2(at + Vector2(-9, -8), Vector2(18, 9))


func _physics_process(delta: float) -> void:
	if overworld == null or overworld.is_busy():
		moving = false
		_update_sprite(delta)
		return
	var dir: Vector2 = InputConfig.move_vector()
	if dir.length() > 1.0:
		dir = dir.normalized()
	moving = dir.length() > 0.2
	if moving:
		if absf(dir.x) > absf(dir.y):
			facing = Vector2(signf(dir.x), 0)
		else:
			facing = Vector2(0, signf(dir.y))
		var running := Input.is_action_pressed("cancel")
		var speed := SPEED * (RUN_MULT if running else 1.0)
		var motion := dir * speed * delta
		var before := position
		# Axis-separated so you slide along walls instead of sticking.
		var nx := position + Vector2(motion.x, 0)
		if overworld.can_stand(foot_rect(nx)):
			position = nx
		var ny := position + Vector2(0, motion.y)
		if overworld.can_stand(foot_rect(ny)):
			position = ny
		var walked := position.distance_to(before)
		anim_t += delta * (speed / SPEED)
		step_accum += walked
		stat_accum += walked
		if step_accum > STEP_EVERY / (1.3 if running else 1.0):
			step_accum = 0.0
			AudioManager.footstep(overworld.tile_at(position + Vector2(0, -4)))
		if stat_accum > 32.0:
			stat_accum = 0.0
			GameState.stats["steps"] = GameState.stat("steps") + 1
		if trail.is_empty() or trail[0].distance_to(position) > 2.0:
			trail.push_front(position)
			if trail.size() > 80:
				trail.pop_back()
		overworld.on_player_moved()
	else:
		step_accum = STEP_EVERY * 0.6  # first step after stopping sounds promptly
	_update_sprite(delta)


func _dir_name() -> String:
	if facing == Vector2.UP:
		return "up"
	if facing == Vector2.DOWN:
		return "down"
	return "side"


func _update_sprite(delta: float) -> void:
	var d := _dir_name()
	if moving:
		idle_t = 0.0
		sprite.texture = SpriteLib.anim_texture("player_%s_walk" % d, anim_t)
	else:
		idle_t += delta
		sprite.texture = SpriteLib.anim_texture("player_%s_idle" % d, idle_t)
	sprite.flip_h = d == "side" and facing.x < 0
	sprite.offset.y = -sprite.texture.get_height() / 2.0 + 2.0
