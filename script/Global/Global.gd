extends Node

# Developer & Game Settings
const DEVELOPER_MODE = false
const FRESH_START = false
const SONAR_ENABLED_BY_DEFAULT = true

# Save file path & schema version
const SAVE_FILE = "user://save_data.json"
const SAVE_VERSION: int = 2

# Procedural Run Configuration
const MAX_STAGES: int = 10
const MAX_FUEL: float = 100.0
const INITIAL_RUN_TIME: float = MAX_FUEL
const FUEL_REFILL_PER_TRASH: float = 18.0
const BASE_STAGE_TRASH_REQ: int = 5
const TRASH_REQ_STEP_PER_STAGE: int = 3

# Scene Paths
const SCENE_PATH: Dictionary = {
	"main_menu" = "res://scenes/UI_scenes/main_menu.tscn",
	"procedural_game" = "res://scenes/2d_scenes/procedural_game.tscn",
	"game_over" = "res://scenes/UI_scenes/game_over_ui.tscn",
}

# Persistent progress & settings
var sonar_unlocked: bool = SONAR_ENABLED_BY_DEFAULT
var best_stage_reached: int = 1
var best_trash_burned: int = 0

# Active procedural run state
var current_stage: int = 1
var stage_trash_goal: int = 0
var total_trash_in_level: int = 0
var should_play_intro: bool = true


func _ready() -> void:
	get_tree().debug_collisions_hint = false

	if FRESH_START:
		reset_progress()
		return

	load_game()


func start_new_run() -> void:
	reset_run_state()
	should_play_intro = true
	change_scene_to(SCENE_PATH.procedural_game)


func reset_run_state() -> void:
	current_stage = 1
	stage_trash_goal = 0
	total_trash_in_level = 0
	HoldingItem.reset()


func get_stage_trash_goal(stage_number: int) -> int:
	var clamped_stage := maxi(stage_number, 1)
	return BASE_STAGE_TRASH_REQ + (clamped_stage - 1) * TRASH_REQ_STEP_PER_STAGE


func get_stage_fuel_refill(stage_number: int) -> float:
	var clamped_stage := maxi(stage_number, 1)
	return maxf(12.0, 20.0 - float(clamped_stage - 1) * 0.8)


func set_sonar_enabled(enabled: bool) -> void:
	sonar_unlocked = enabled
	save_game()


func record_stage_progress(stage_number: int, total_burned: int) -> void:
	best_stage_reached = maxi(best_stage_reached, stage_number)
	best_trash_burned = maxi(best_trash_burned, total_burned)
	save_game()


func change_scene_to(scene_path: String) -> void:
	get_tree().change_scene_to_file(scene_path)

	var key := ""
	for k in SCENE_PATH:
		if SCENE_PATH[k] == scene_path:
			key = k
			break

	if key == "procedural_game":
		if should_play_intro and current_stage == 1:
			AudioManager.play_intro_music()
		else:
			AudioManager.play_level_music()
	else:
		AudioManager.play_menu_music()


# Save/Load System
func save_game() -> void:
	var save_data := {
		"save_version": SAVE_VERSION,
		"sonar_unlocked": sonar_unlocked,
		"best_stage_reached": best_stage_reached,
		"best_trash_burned": best_trash_burned,
	}

	var file := FileAccess.open(SAVE_FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(save_data))
		file.close()
	else:
		print("Failed to save game")


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_FILE):
		sonar_unlocked = SONAR_ENABLED_BY_DEFAULT
		best_stage_reached = 1
		best_trash_burned = 0
		return

	var file := FileAccess.open(SAVE_FILE, FileAccess.READ)
	if file:
		var json_string := file.get_as_text()
		file.close()

		var json := JSON.new()
		if json.parse(json_string) == OK and json.data is Dictionary:
			var save_data: Dictionary = json.data
			var version: int = int(save_data.get("save_version", 1))
			if version < SAVE_VERSION:
				# Migrate legacy fixed-level save data to procedural defaults
				sonar_unlocked = SONAR_ENABLED_BY_DEFAULT
				best_stage_reached = 1
				best_trash_burned = 0
				save_game()
			else:
				sonar_unlocked = save_data.get("sonar_unlocked", SONAR_ENABLED_BY_DEFAULT)
				best_stage_reached = save_data.get("best_stage_reached", 1)
				best_trash_burned = save_data.get("best_trash_burned", 0)
		else:
			print("Failed to parse save file")
	else:
		print("Failed to load game")


func reset_progress() -> void:
	sonar_unlocked = SONAR_ENABLED_BY_DEFAULT
	best_stage_reached = 1
	best_trash_burned = 0
	reset_run_state()
	save_game()
