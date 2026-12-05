extends CanvasLayer

enum FailureReason {
	FUEL_RAN_OUT,
	CAUGHT_BY_KRAKEN
}

var failure_reason: FailureReason = FailureReason.FUEL_RAN_OUT


func _ready() -> void:
	visible = false
	AudioManager.connect_buttons(self)


func show_game_over(reason: FailureReason) -> void:
	failure_reason = reason
	visible = true

	await get_tree().process_frame

	var title_label := $Panel/TitleLabel
	var reason_label := $Panel/ReasonLabel
	var message_label := $Panel/MessageLabel

	if title_label:
		title_label.text = "KAMU KALAH!"

	var stats_line := "\nStage Tercapai: %d / %d | Total Dibakar: %d" % [
		Global.current_stage,
		Global.MAX_STAGES,
		HoldingItem.total_trash_burned
	]

	if reason_label and message_label:
		match failure_reason:
			FailureReason.FUEL_RAN_OUT:
				reason_label.text = "Bahan Bakar Habis!"
				message_label.text = "Kapal kehabisan bahan bakar.\nBakar sampah lebih cepat untuk mengisi ulang bahan bakar." + stats_line
			FailureReason.CAUGHT_BY_KRAKEN:
				reason_label.text = "Tertangkap Kraken!"
				message_label.text = "Kraken menangkapmu!\nHindari Kraken dengan hati-hati di laut." + stats_line

	get_tree().paused = true
	AudioManager.play_click()


func _on_retry_button_pressed() -> void:
	get_tree().paused = false
	Global.reset_run_state()
	Global.should_play_intro = false
	get_tree().reload_current_scene()


func _on_menu_button_pressed() -> void:
	get_tree().paused = false
	Global.reset_run_state()
	Global.change_scene_to(Global.SCENE_PATH.main_menu)
