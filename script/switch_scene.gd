extends Node


func _ready() -> void:
	AudioManager.connect_buttons(self)


func _on_play_pressed() -> void:
	Global.start_new_run()


func _on_quit_pressed() -> void:
	get_tree().quit()
