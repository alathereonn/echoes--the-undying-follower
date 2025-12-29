extends Area2D
class_name LorePaper

@export var paper: CanvasItem
@export_multiline var lore_text: String = "..."
@export var one_time: bool = true

# kertas default di bawah player (player Z=1 -> paper Z=0)
@export var paper_z_index: int = 0
@export var below_player_offset: int = -1

var _player_inside := false
var _opened := false
var _reader: LoreReader = null


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	# tampil dulu sebelum dibuka
	visible = true
	monitoring = true
	monitorable = true
	set_process(true)

	# Z kertas (jangan negatif biar gak ketutup TileMap)
	z_as_relative = true
	z_index = paper_z_index

	var spr := get_node_or_null("Sprite2D")
	if spr and spr is CanvasItem:
		spr.z_as_relative = true
		spr.z_index = z_index


func _process(_delta: float) -> void:
	z_index = -4
	if _opened:
		return
	if not _player_inside:
		return

	if Input.is_action_just_pressed("interact"):
		_open_lore()


func _open_lore() -> void:
	_reader = get_tree().get_first_node_in_group("lore_reader") as LoreReader
	if _reader == null:
		push_warning("LoreReader belum ada di scene (group 'lore_reader').")
		return

	# kalau reader lagi kebuka, jangan reopen
	if _reader.is_open():
		return

	_opened = true

	# biar gak kepencet dobel
	set_process(false)
	monitoring = false
	monitorable = false

	# connect close hanya untuk paper ini
	var cb := Callable(self, "_on_reader_closed")
	if not _reader.lore_closed.is_connected(cb):
		_reader.lore_closed.connect(cb)

	_reader.open_text(lore_text)


func _on_reader_closed() -> void:
	# pastiin ini paper yang memang dibuka
	if not _opened:
		return

	# disconnect
	if _reader:
		var cb := Callable(self, "_on_reader_closed")
		if _reader.lore_closed.is_connected(cb):
			_reader.lore_closed.disconnect(cb)

	if one_time:
		visible = false
		call_deferred("queue_free")
	else:
		# kalau bukan one_time, bisa dipakai lagi
		_opened = false
		monitoring = true
		monitorable = true
		set_process(true)


func _on_body_entered(body: Node) -> void:
	if body is jasonblood:
		_player_inside = true

		# paper selalu 1 tingkat di bawah player
		var player_z := (body as CanvasItem).z_index
		var target_z := player_z + below_player_offset

		# jangan lebih kecil dari paper_z_index (biar stabil)
		if target_z < paper_z_index:
			target_z = paper_z_index

		z_index = target_z
		var spr := get_node_or_null("Sprite2D")
		if spr and spr is CanvasItem:
			spr.z_index = z_index


func _on_body_exited(body: Node) -> void:
	if body is jasonblood:
		_player_inside = false
