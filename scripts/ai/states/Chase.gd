extends Node

@export var ai_path: NodePath
@onready var ai: CharacterBody2D = get_node(ai_path)
@onready var sm = ai.sm

var last_seen_pos: Vector2 = Vector2.ZERO
var lost_timer: float = 0.0
const MAX_LOST_TIME: float = 2.0


func enter() -> void:
	lost_timer = 0.0


func update(delta: float) -> void:
	if ai.player:
		if _can_see_player():
			last_seen_pos = ai.player.global_position
			lost_timer = 0.0
		else:
			lost_timer += delta

	if lost_timer >= MAX_LOST_TIME:
		ai.last_known_position = last_seen_pos
		sm.set_state(get_parent().get_node("Search"))
		return

	# kejar pemain / last_seen_pos
	var target: Vector2
	if ai.player:
		target = ai.player.global_position
	else:
		target = last_seen_pos

	var dir: Vector2 = target - ai.global_position
	if dir.length() > 4.0:
		dir = dir.normalized()
		ai.velocity = dir * 140.0 # speed chase
		ai.move_and_slide()


func _can_see_player() -> bool:
	if !ai.player:
		return false

	var to_player: Vector2 = ai.player.global_position - ai.global_position
	if to_player.length() > 500.0:
		return false

	# bisa tambah raycast di sini
	return true
