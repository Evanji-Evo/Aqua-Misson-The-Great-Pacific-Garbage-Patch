extends CanvasLayer

signal next_stage_requested

var completed_stage: int = 1
var max_stages: int = Global.MAX_STAGES


func _ready() -> void:
	visible = false
	AudioManager.connect_buttons(self)


func show_stage_complete(
	stage: int,
	total_stages: int,
	stage_burned: int,
	stage_goal: int,
	total_burned: int,
	elapsed_time: float = 0.0
) -> void:
	completed_stage = stage
	max_stages = total_stages
	visible = true

	await get_tree().process_frame

	var title_label := $Panel/TitleLabel
	var summary_label := $Panel/SummaryLabel
	var next_button := $Panel/ButtonContainer/NextButton

	var is_final_stage := stage >= total_stages

	if next_button:
		next_button.visible = not is_final_stage

	if title_label:
		if is_final_stage:
			title_label.text = "MISI SELESAI!"
		else:
			title_label.text = "STAGE %d / %d SELESAI!" % [stage, total_stages]

	if summary_label:
		var minutes := floori(elapsed_time / 60.0)
		var seconds := floori(fmod(elapsed_time, 60.0))
		var time_str := "%02d:%02d" % [minutes, seconds]

		var summary_text := "Sampah Stage: %d / %d\n" % [stage_burned, stage_goal]
		summary_text += "Total Dibakar: %d\n" % total_burned
		summary_text += "Waktu Berjalan: %s" % time_str
		if is_final_stage:
			summary_text += "\nLautan Berhasil Dibersihkan!"
		summary_label.text = summary_text

	get_tree().paused = true
	AudioManager.play_success()


func _on_next_button_pressed() -> void:
	get_tree().paused = false
	visible = false

	if completed_stage >= max_stages:
		Global.reset_run_state()
		Global.change_scene_to(Global.SCENE_PATH.main_menu)
	else:
		emit_signal("next_stage_requested")


func _on_menu_button_pressed() -> void:
	get_tree().paused = false
	Global.reset_run_state()
	Global.change_scene_to(Global.SCENE_PATH.main_menu)
