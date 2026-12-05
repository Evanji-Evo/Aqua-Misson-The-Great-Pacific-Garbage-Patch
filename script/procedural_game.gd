extends Node2D

var level_complete_ui_scene = preload("res://scenes/UI_scenes/level_complete_ui.tscn")
var game_over_ui_scene = preload("res://scenes/UI_scenes/game_over_ui.tscn")

var level_complete_ui_instance = null
var game_over_ui_instance = null
var is_stage_finished: bool = false
var is_intro_active: bool = false
var pending_game_over_reason: int = 0

@onready var player: CharacterBody2D = $MainCharacter
@onready var generator: Node2D = $ProceduralGenerator
@onready var ocean_tilemap: TileMapLayer = $TileMapOcean
@onready var waste_tilemap: Node2D = get_node_or_null("WasteTilemap")
@onready var intro_comic: CanvasLayer = get_node_or_null("IntroComic")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("level_init")
	add_to_group("procedural_game")

	level_complete_ui_instance = level_complete_ui_scene.instantiate()
	add_child(level_complete_ui_instance)
	if level_complete_ui_instance.has_signal("next_stage_requested"):
		level_complete_ui_instance.next_stage_requested.connect(advance_to_next_stage)

	game_over_ui_instance = game_over_ui_scene.instantiate()
	add_child(game_over_ui_instance)

	_start_stage(Global.current_stage)

	if intro_comic and intro_comic.has_signal("ending_finished") and not intro_comic.ending_finished.is_connected(_on_ending_finished):
		intro_comic.ending_finished.connect(_on_ending_finished)

	if Global.should_play_intro and Global.current_stage == 1 and intro_comic and intro_comic.has_method("start_intro"):
		is_intro_active = true
		if intro_comic.has_signal("intro_finished") and not intro_comic.intro_finished.is_connected(_on_intro_finished):
			intro_comic.intro_finished.connect(_on_intro_finished)
		get_tree().paused = true
		AudioManager.play_intro_music()
		intro_comic.start_intro()
	else:
		AudioManager.play_level_music()


func _on_intro_finished() -> void:
	is_intro_active = false
	Global.should_play_intro = false
	if player:
		var timer_node := player.get_node_or_null("HUDLayer/TimerBar")
		if timer_node and timer_node.has_method("reset_timer"):
			timer_node.reset_timer()
	AudioManager.play_level_music()
	get_tree().paused = false


func _start_stage(stage_number: int) -> void:
	is_stage_finished = false
	HoldingItem.reset_stage()

	var stage_info: Dictionary = generator.generate_stage(stage_number, player, ocean_tilemap, waste_tilemap)
	Global.stage_trash_goal = stage_info.get("trash_goal", Global.get_stage_trash_goal(stage_number))
	Global.total_trash_in_level = Global.stage_trash_goal

	if player and stage_number > 1:
		var fuel_bar := player.get_node_or_null("HUDLayer/TimerBar")
		if fuel_bar and fuel_bar.has_method("on_stage_started"):
			fuel_bar.on_stage_started(stage_number)

	_refresh_minimap_and_sonar()


func _refresh_minimap_and_sonar() -> void:
	if not player:
		return
	var minimap_viewport := player.get_node_or_null("MiniMapLayer/SubViewportContainer/SubViewport")
	if minimap_viewport and minimap_viewport.has_method("refresh_trash_icons"):
		minimap_viewport.call_deferred("refresh_trash_icons")


func _process(_delta: float) -> void:
	if not is_stage_finished:
		_check_stage_complete()


func _check_stage_complete() -> void:
	if Global.stage_trash_goal > 0 and HoldingItem.stage_trash_burned >= Global.stage_trash_goal:
		_on_stage_complete()


func _on_stage_complete() -> void:
	is_stage_finished = true
	AudioManager.stop_crane()
	Global.record_stage_progress(Global.current_stage, HoldingItem.total_trash_burned)

	# After finishing all stages, play the Good Ending comic and return to Main Menu
	if Global.current_stage >= Global.MAX_STAGES:
		if intro_comic and intro_comic.has_method("start_good_ending"):
			is_intro_active = true
			get_tree().paused = true
			AudioManager.play_intro_music()
			intro_comic.start_good_ending()
			return
		Global.reset_run_state()
		Global.change_scene_to(Global.SCENE_PATH.main_menu)
		return

	var elapsed_time := 0.0
	if player:
		var timer_node := player.get_node_or_null("HUDLayer/TimerBar")
		if timer_node and timer_node.has_method("get_elapsed_time"):
			elapsed_time = timer_node.get_elapsed_time()

	if level_complete_ui_instance and level_complete_ui_instance.has_method("show_stage_complete"):
		level_complete_ui_instance.show_stage_complete(
			Global.current_stage,
			Global.MAX_STAGES,
			HoldingItem.stage_trash_burned,
			Global.stage_trash_goal,
			HoldingItem.total_trash_burned,
			elapsed_time
		)


func advance_to_next_stage() -> void:
	if Global.current_stage >= Global.MAX_STAGES:
		Global.reset_run_state()
		Global.change_scene_to(Global.SCENE_PATH.main_menu)
		return

	Global.current_stage += 1
	_start_stage(Global.current_stage)


func show_game_over(reason: int) -> void:
	if is_stage_finished:
		return
	is_stage_finished = true
	pending_game_over_reason = reason
	AudioManager.stop_crane()
	Global.record_stage_progress(Global.current_stage, HoldingItem.total_trash_burned)

	# Play the Bad Ending comic before showing the Game Over screen
	if intro_comic and intro_comic.has_method("start_bad_ending"):
		is_intro_active = true
		get_tree().paused = true
		intro_comic.start_bad_ending()
		return

	if game_over_ui_instance and game_over_ui_instance.has_method("show_game_over"):
		game_over_ui_instance.show_game_over(reason)


func _on_ending_finished(ending_type: String) -> void:
	is_intro_active = false
	if ending_type == "good":
		get_tree().paused = false
		Global.reset_run_state()
		Global.change_scene_to(Global.SCENE_PATH.main_menu)
	elif ending_type == "bad":
		if game_over_ui_instance and game_over_ui_instance.has_method("show_game_over"):
			game_over_ui_instance.show_game_over(pending_game_over_reason)
