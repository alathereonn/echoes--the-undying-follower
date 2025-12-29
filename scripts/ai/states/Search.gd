extends Node

@export var ai_path: NodePath
@onready var ai: CharacterBody2D = get_node(ai_path)
@onready var sm = ai.sm

var search_points: Array[Vector2] = []
var current_index: int = 0
var wait_timer: float = 0.0
const WAIT_AT_POINT: float = 0.75


func enter() -> void:
	search_points.clear()
	current_index = 0
	wait_timer = 0.0

	# 1. last known position
	if ai.last_known_position != Vector2.ZERO:
		search_points.append(ai.last_known_position)

	# 2. beberapa hide spot favorit -> untuk ambush
	var hide_list: Array[Vector2] = ai.get_top_hide_spots(3)
	for p in hide_list:
		search_points.append(p)


func update(delta: float) -> void:
	# kalau lihat pemain pas search
	if _can_see_player():
		sm.set_state(get_parent().get_node("Chase"))
		return

	if current_index >= search_points.size():
		# selesai search, kembali patrol
		sm.set_state(get_parent().get_node("Patrol"))
		return

	var target: Vector2 = search_points[current_index]
	var dist: float = ai.global_position.distance_to(target)

	if dist < 8.0:
		# diam sebentar di titik ini (efek Prophet lagi "dengerin"/"ngendus")
		wait_timer += delta
		ai.velocity = Vector2.ZERO
		ai.move_and_slide()

		if wait_timer >= WAIT_AT_POINT:
			wait_timer = 0.0
			current_index += 1
	else:
		var dir: Vector2 = (target - ai.global_position).normalized()
		ai.velocity = dir * 90.0
		ai.move_and_slide()


func _can_see_player() -> bool:
	if !ai.player:
		return false
	var to_player: Vector2 = ai.player.global_position - ai.global_position
	if to_player.length() > 450.0:
		return false
	return true
