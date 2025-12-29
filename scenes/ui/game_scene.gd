extends Node2D

@onready var prophet: Node2D = $prophet
@onready var valac: Node2D = $valac
@onready var tilemap: TileMap = $TileMap
@onready var player: Node2D = $jasonblood

@export var pause_menu_scene: PackedScene
@export var pause_action: StringName = &"pause" # InputMap: pause = Esc (kamu sudah)
var _pause_instance: Node = null

var rng := RandomNumberGenerator.new()

@export var min_distance_from_player: float = 250.0  # jarak minimal dari player

# ===== TRIGGER TILE =====
@export var trigger_custom_data_key: StringName = &"enemy_trigger"
@export var trigger_layer: int = 0  # layer TileMap tempat lantai

# biar cuma 1x trigger
var _enemies_started: bool = false

# ===== PAUSE MENU RUNTIME =====
var _pause_menu: CanvasLayer = null


func _ready() -> void:
	rng.randomize()

	# musuh jangan aktif dulu
	_disable_enemy(prophet)
	_disable_enemy(valac)


func _physics_process(_delta: float) -> void:
	if _enemies_started:
		return
	if player == null or tilemap == null:
		return

	if _is_player_on_trigger_tile():
		_enemies_started = true
		_start_enemies()


# =========================
# START ENEMIES
# =========================
func _start_enemies() -> void:
	print("DEBUG: TRIGGER TILE KEINJEK -> START ENEMIES")

	# spawn Prophet random jauh dari player
	_spawn_prophet_far_random()

	# aktifkan logic musuh
	if prophet and "set_hunt_enabled" in prophet:
		prophet.call("set_hunt_enabled", true)

	if valac and "set_hunt_enabled" in valac:
		valac.call("set_hunt_enabled", true)


func _spawn_prophet_far_random() -> void:
	if prophet == null:
		return

	var used_cells := tilemap.get_used_cells(trigger_layer)
	if used_cells.is_empty():
		push_error("TileMap tidak punya used_cells di layer %d." % trigger_layer)
		return

	var p_pos := _pick_random_far_cell(used_cells, player.global_position, min_distance_from_player)
	prophet.global_position = p_pos

	print("Prophet spawn dist =", prophet.global_position.distance_to(player.global_position))


# =========================
# TRIGGER CHECK
# =========================
func _is_player_on_trigger_tile() -> bool:
	var local_pos: Vector2 = tilemap.to_local(player.global_position)
	var cell: Vector2i = tilemap.local_to_map(local_pos)

	var td: TileData = tilemap.get_cell_tile_data(trigger_layer, cell)
	if td == null:
		return false

	var v = td.get_custom_data(trigger_custom_data_key)
	return v == true


# =========================
# DISABLE ENEMY AT START
# =========================
func _disable_enemy(n: Node2D) -> void:
	if n == null:
		return

	# hide + disable collision
	n.visible = false
	if n is CollisionObject2D:
		n.collision_layer = 0
		n.collision_mask = 0

	# stop logic kalau scriptnya punya helper
	if "set_hunt_enabled" in n:
		n.call("set_hunt_enabled", false)


# -----------------------------
# ambil 1 posisi random yang jauh dari player (punya fallback paling jauh)
# -----------------------------
func _pick_random_far_cell(used_cells: Array, player_pos: Vector2, min_dist: float) -> Vector2:
	var candidates: Array[Vector2] = []

	for i in range(800):
		var cell = used_cells[rng.randi_range(0, used_cells.size() - 1)]
		var pos: Vector2 = tilemap.map_to_local(cell)
		var d := pos.distance_to(player_pos)
		if d >= min_dist:
			candidates.append(pos)

	if candidates.size() > 0:
		return candidates[rng.randi_range(0, candidates.size() - 1)]

	# fallback: paling jauh
	var best_pos: Vector2 = player_pos
	var best_d: float = -1.0
	for i in range(800):
		var cell2 = used_cells[rng.randi_range(0, used_cells.size() - 1)]
		var pos2: Vector2 = tilemap.map_to_local(cell2)
		var d2 := pos2.distance_to(player_pos)
		if d2 > best_d:
			best_d = d2
			best_pos = pos2

	print("WARN: tidak ada kandidat >= min_dist, pakai yang paling jauh. d =", best_d)
	return best_pos


# =========================
# PAUSE MENU (ADD)
# =========================
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()

		# kalau udah pause menu muncul, jangan spawn dobel
		if _pause_instance != null and is_instance_valid(_pause_instance):
			return

		if pause_menu_scene == null:
			push_error("pause_menu_scene belum di-assign di Inspector (GameScene).")
			return

		_pause_instance = pause_menu_scene.instantiate()
		add_child(_pause_instance) # biar ikut kebuang kalau scene ganti

		# kalau pause menu hilang, reset pointer
		_pause_instance.tree_exited.connect(func() -> void:
			_pause_instance = null
		)

func _open_pause_menu() -> void:
	if pause_menu_scene == null:
		push_error("GameScene: pause_menu_scene masih kosong di Inspector.")
		return

	# kalau sudah ada, jangan bikin lagi
	if is_instance_valid(_pause_menu):
		return

	var pm := pause_menu_scene.instantiate()
	if pm is CanvasLayer:
		_pause_menu = pm as CanvasLayer
	else:
		# kalau root pause menu kamu bukan CanvasLayer, tetap boleh, tapi kita simpan null
		_pause_menu = null

	# WAJIB: add ke current_scene (game_scene), bukan ke root!
	add_child(pm)

	# pause game
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _close_pause_menu() -> void:
	get_tree().paused = false

	if is_instance_valid(_pause_menu):
		_pause_menu.queue_free()
	_pause_menu = null
