extends Node

@export var ai_path: NodePath
@onready var ai: CharacterBody2D = get_node(ai_path)
@onready var sm = ai.sm

var patrol_target: Vector2 = Vector2.ZERO


func enter() -> void:
	_choose_new_patrol_target()


func _choose_new_patrol_target() -> void:
	patrol_target = ai.next_patrol_point()


func update(delta: float) -> void:
	# cek pemain dulu
	if _can_see_player():
		sm.set_state(get_parent().get_node("Chase"))
		return

	# gerak ke patrol_target
	var dir: Vector2 = patrol_target - ai.global_position
	if dir.length() < 8.0:
		_choose_new_patrol_target()
	else:
		dir = dir.normalized()
		ai.velocity = dir * 80.0 # speed patroli
		ai.move_and_slide()


func _can_see_player() -> bool:
	if !ai.player:
		return false

	var to_player: Vector2 = ai.player.global_position - ai.global_position
	if to_player.length() > 400.0: # jarak pandang
		return false

	# tambahkan raycast / line-of-sight kalau mau
	return true
