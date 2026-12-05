extends Control

@onready var main_menu = $"."


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioManager.connect_buttons(self)


func _on_resume_pressed() -> void:
	main_menu.visible = false
	get_tree().paused = false


func _on_restart_pressed() -> void:
	get_tree().paused = false
	Global.reset_run_state()
	Global.should_play_intro = false
	get_tree().reload_current_scene()


func _on_quit_pressed() -> void:
	get_tree().paused = false
	Global.reset_run_state()
	Global.change_scene_to(Global.SCENE_PATH.main_menu)
