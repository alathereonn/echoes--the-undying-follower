extends Node
var current: Node
func set_state(n: Node):
	if current && "exit" in current: current.exit()
	current = n
	if current && "enter" in current: current.enter()
func tick(delta):
	if current && "update" in current: current.update(delta)
