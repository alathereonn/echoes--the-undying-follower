extends Node

@export var cell_size: float = 64.0
@export var record_interval: float = 0.5  # setiap 0.5 detik catat posisi player

var _timer := 0.0
var _player: Node2D
var heatmap: Dictionary = {}  # key: Vector2i (grid), value: int (seberapa sering dilewati)

func _ready():
	_player = get_tree().get_first_node_in_group("player")

func _process(delta: float) -> void:
	if not _player:
		_player = get_tree().get_first_node_in_group("player")
		if not _player:
			return

	_timer += delta
	if _timer >= record_interval:
		_timer = 0.0
		_record_player_position(_player.global_position)

func _record_player_position(pos: Vector2) -> void:
	var cell := _world_to_cell(pos)
	var count := heatmap.get(cell, 0)
	heatmap[cell] = count + 1
	# optional: batasi maksimal
	if heatmap[cell] > 999:
		heatmap[cell] = 999

func _world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(floor(pos.x / cell_size), floor(pos.y / cell_size))

func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * cell_size + cell_size * 0.5, cell.y * cell_size + cell_size * 0.5)

func get_hottest_cell_near(pos: Vector2, max_distance_cells: int = 10) -> Vector2:
	if heatmap.is_empty():
		return pos

	var target_cell := _world_to_cell(pos)
	var best_cell := target_cell
	var best_score := -1

	for cell in heatmap.keys():
		var dist := cell.distance_to(target_cell)
		if dist <= max_distance_cells:
			var score := heatmap[cell]
			if score > best_score:
				best_score = score
				best_cell = cell

	return cell_to_world(best_cell)
