extends Node

const SAVE_DIR := "res://data/saves" # ganti ke "user://" saat build
const SLOTS := 3

func _ensure_dirs():
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)

func _scramble(s: String) -> String:
	# obfuscation ringan (XOR per char)
	var out := []
	for c in s.to_utf8_buffer():
		out.append(c ^ 73) # 73 arbitrary
	return PackedByteArray(out).get_string_from_utf8()

func save(slot:=1) -> void:
	_ensure_dirs()
	var data := {
		"hp": GameState.hp,
		"sanity": GameState.sanity,
		"inventory": GameState.inventory,
		"level": GameState.current_level,
		"checkpoint": str(GameState.checkpoint_path)
	}
	var json := JSON.stringify(data)
	var f := FileAccess.open("%s/slot_%d.json" % [SAVE_DIR, slot], FileAccess.WRITE)
	f.store_string(_scramble(json)); f.close()

func load(slot:=1) -> bool:
	var path = "%s/slot_%d.json" % [SAVE_DIR, slot]
	if !FileAccess.file_exists(path): return false
	var f := FileAccess.open(path, FileAccess.READ)
	var json := _scramble(f.get_as_text()); f.close()
	var parsed := JSON.parse_string(json)
	if typeof(parsed) != TYPE_DICTIONARY: return false
	GameState.hp = parsed.hp
	GameState.sanity = parsed.sanity
	GameState.inventory = parsed.inventory
	GameState.current_level = parsed.level
	GameState.checkpoint_path = parsed.checkpoint
	return true
