extends Node

var hp: int = 100
var sanity: int = 100
var inventory: Array = [] # max 6
var current_level: String = "st_mercy_asylum"
var checkpoint_path: NodePath

signal hint(text)

func add_item(item_id: String) -> bool:
	if inventory.size() >= 6: return false
	inventory.append(item_id); return true
