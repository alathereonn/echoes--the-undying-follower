extends Area2D
class_name KeyPickup

@export var amount: int = 1
@export var require_interact: bool = true

@export var message: String = "A key to escape the hell."
@export var pickup_sfx: AudioStream

var _player_inside := false
var _player_ref: jasonblood = null
var _taken := false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _process(_delta: float) -> void:
	if _taken:
		return
	if not require_interact:
		return
	if not _player_inside:
		return

	if Input.is_action_just_pressed("interact"):
		_collect()

func _collect() -> void:
	if _taken:
		return
	if _player_ref == null:
		return

	_taken = true

	# IMPORTANT: cache player dulu (biar gak jadi nil kalau body_exited kepanggil)
	var player := _player_ref

	# tambah key
	player.add_key(amount)

	# bikin text progress pakai cached player (AMAN)
	var txt := "%s (%d/%d)" % [message, player.keys, player.keys_needed_to_win]

	# cari message box
	var box := get_tree().get_first_node_in_group("message_box") as MessageBox
	if box == null:
		print("DEBUG KEY: MessageBox NOT FOUND (group 'message_box')")
		queue_free()
		return

	# === UBAH: jangan set stream manual lagi, cukup isi pickup_sfx di MessageBox Inspector ===
	# tampilkan box + pakai SFX pickup
	box.open(txt, MessageBox.SfxType.PICKUP)

	# hide + matiin collision SETELAH semua siap (biar gak ngerusak _player_ref)
	visible = false
	monitoring = false
	monitorable = false
	set_process(false)

	# hapus key setelah message ditutup
	box.closed.connect(func():
		queue_free()
	, CONNECT_ONE_SHOT)

func _on_body_entered(body: Node) -> void:
	if _taken:
		return
	if body is jasonblood:
		_player_inside = true
		_player_ref = body
		if not require_interact:
			_collect()

func _on_body_exited(body: Node) -> void:
	# IMPORTANT: kalau sudah diambil, jangan reset reference lagi
	if _taken:
		return
	if body is jasonblood:
		_player_inside = false
		_player_ref = null
