extends Area2D
@export var interact_type: String = "note" # note/door/chest
@export var payload: String = ""           # teks/loot id/door target

func interact():
	match interact_type:
		"note":
			GameState.emit_signal("hint", payload)
		"door":
			get_tree().change_scene_to_file(payload) # path scene tujuan
		"chest":
			if GameState.add_item(payload):
				queue_free()
