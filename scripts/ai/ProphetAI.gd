extends CharacterBody2D

@onready var sm := $StateMachine

var is_banished: bool = false
var _orig_layer: int
var _orig_mask: int
var _banish_timer: Timer
@export var banish_duration: float = 5.0

var player: CharacterBody2D
const CELL_SIZE: float = 64.0 # masih bisa kamu pakai buat heatmap nanti

func _ready() -> void:
	player = get_tree().get_first_node_in_group("player") as CharacterBody2D

	_orig_layer = collision_layer
	_orig_mask  = collision_mask

	_banish_timer = Timer.new()
	_banish_timer.one_shot = true
	add_child(_banish_timer)
	_banish_timer.timeout.connect(_on_banish_timeout)

	sm.set_state($StateMachine/Patrol)


func _physics_process(delta: float) -> void:
	if is_banished:
		return

	# sementara cuma jalanin state (heatmap dll bisa kamu balikin nanti)
	sm.tick(delta)


# ==================================
#   FUNGSI JIMAT
# ==================================
func repel_from(origin: Vector2) -> void:
	if is_banished:
		return

	print("DEBUG PROPHET: repel_from dipanggil")

	var away_dir: Vector2 = (global_position - origin).normalized()
	global_position += away_dir * 32.0

	_start_banish()


func _start_banish() -> void:
	print("DEBUG PROPHET: mulai banish")
	is_banished = true

	visible = false
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO

	_banish_timer.start(banish_duration)


func _on_banish_timeout() -> void:
	print("DEBUG PROPHET: banish selesai, respawn")
	_respawn_at_random()
	is_banished = false

	visible = true
	collision_layer = _orig_layer
	collision_mask = _orig_mask

	sm.set_state($StateMachine/Chase)


func _respawn_at_random() -> void:
	var spawns: Array = get_tree().get_nodes_in_group("prophet_spawn")
	if spawns.size() > 0:
		var idx: int = randi() % spawns.size()
		var spawn_point := spawns[idx] as Node2D
		global_position = spawn_point.global_position
	else:
		if player:
			global_position = player.global_position + Vector2(400.0, 0.0)
