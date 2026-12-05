extends CanvasLayer

@onready var mini_menu = $Mini_menu


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("Mini_menu"):
		return

	var level_init := get_tree().get_first_node_in_group("level_init")
	if level_init and (level_init.get("is_stage_finished") or level_init.get("is_intro_active")):
		return

	mini_menu.visible = !mini_menu.visible
	get_tree().paused = mini_menu.visible
