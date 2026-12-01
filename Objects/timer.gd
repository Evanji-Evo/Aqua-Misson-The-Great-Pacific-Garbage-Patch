extends TextureProgressBar

signal time_expired

@onready var time_label = $Label if has_node("Label") else null

@export var use_global_initial_time: bool = true
@export var total_time: float = 180.0
var time_left: float = 0.0
var elapsed_time: float = 0.0
var refill_flash_timer: float = 0.0


func _ready() -> void:
	if use_global_initial_time:
		total_time = Global.INITIAL_RUN_TIME

	reset_timer()
	set_process(true)


func reset_timer() -> void:
	time_left = total_time
	elapsed_time = 0.0
	refill_flash_timer = 0.0
	max_value = total_time
	value = total_time
	update_label()


func _process(delta: float) -> void:
	if refill_flash_timer > 0.0:
		refill_flash_timer = maxf(0.0, refill_flash_timer - delta)

	if time_left > 0.0:
		elapsed_time += delta
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			value = 0.0
			update_label()
			_on_time_expired()
			return

		value = time_left
		update_label()


func add_time(amount: float) -> void:
	if amount <= 0.0 or time_left <= 0.0:
		return

	time_left = minf(time_left + amount, max_value)
	value = time_left
	refill_flash_timer = 0.4
	update_label()


func get_elapsed_time() -> float:
	return elapsed_time


func get_time_left() -> float:
	return time_left


func update_label() -> void:
	if not time_label:
		return

	var minutes := floori(time_left / 60.0)
	var seconds := floori(fmod(time_left, 60.0))
	time_label.text = "%02d:%02d" % [minutes, seconds]

	if refill_flash_timer > 0.0:
		time_label.modulate = Color(0.2, 1.0, 0.4)
	elif time_left <= 30.0:
		time_label.modulate = Color(1.0, 0.0, 0.0)
	else:
		time_label.modulate = Color(1.0, 1.0, 1.0)


func _on_time_expired() -> void:
	emit_signal("time_expired")
	print("Time's up!")

	var level_init := get_tree().get_first_node_in_group("level_init")
	if level_init and level_init.has_method("show_game_over"):
		level_init.show_game_over(0)
	else:
		Global.reset_run_state()
		get_tree().reload_current_scene()
