extends TextureProgressBar

signal time_expired
signal fuel_empty

@onready var fuel_label: Label = $Label if has_node("Label") else null
@onready var status_label: Label = $StatusLabel if has_node("StatusLabel") else null
@onready var canister_icon: TextureRect = $CanisterIcon if has_node("CanisterIcon") else null

@export var use_global_max_fuel: bool = true
@export var max_fuel: float = 100.0
@export var base_idle_drain: float = 0.55
@export var move_drain_at_full_speed: float = 1.15
@export var boost_extra_drain: float = 2.2
@export var stage_drain_step: float = 0.045
@export var low_fuel_threshold: float = 0.25

var fuel: float = 100.0
var elapsed_time: float = 0.0
var refill_flash_timer: float = 0.0
var damage_flash_timer: float = 0.0
var last_refill_amount: float = 0.0
var pulse_time: float = 0.0
var canister_base_pos: Vector2 = Vector2(-82.0, -12.0)
var player: CharacterBody2D = null
var is_depleted: bool = false


func _ready() -> void:
	if use_global_max_fuel:
		max_fuel = Global.MAX_FUEL
	if canister_icon:
		canister_base_pos = canister_icon.position

	player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	reset_timer()
	set_process(true)


func reset_timer() -> void:
	fuel = max_fuel
	elapsed_time = 0.0
	refill_flash_timer = 0.0
	damage_flash_timer = 0.0
	last_refill_amount = 0.0
	pulse_time = 0.0
	is_depleted = false
	max_value = max_fuel
	value = fuel
	_update_visuals()


func on_stage_started(stage_number: int) -> void:
	# Carry over fuel tension across stages, granting a fair stage-clear bonus
	var bonus := maxf(24.0, 42.0 - float(stage_number - 1) * 1.8)
	fuel = clampf(maxf(fuel + bonus, max_fuel * 0.6), 0.0, max_fuel)
	refill_flash_timer = 0.55
	last_refill_amount = bonus
	value = fuel
	_update_visuals()


func _process(delta: float) -> void:
	if is_depleted:
		return

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as CharacterBody2D

	elapsed_time += delta
	pulse_time += delta

	if refill_flash_timer > 0.0:
		refill_flash_timer = maxf(0.0, refill_flash_timer - delta)
	if damage_flash_timer > 0.0:
		damage_flash_timer = maxf(0.0, damage_flash_timer - delta)

	# Dynamic fuel drain: idle + speed-proportional cruise + heavy boost + stage pressure
	var speed_ratio := 0.0
	var boosting := false
	if player:
		if player.has_method("get_speed_ratio"):
			speed_ratio = clampf(player.get_speed_ratio(), 0.0, 1.6)
		if "is_boosting" in player:
			boosting = bool(player.is_boosting)

	var stage_mult := 1.0 + float(maxi(Global.current_stage - 1, 0)) * stage_drain_step
	var drain_rate := base_idle_drain + move_drain_at_full_speed * minf(speed_ratio, 1.0)
	if boosting:
		drain_rate += boost_extra_drain
	drain_rate *= stage_mult

	fuel = maxf(0.0, fuel - drain_rate * delta)
	value = fuel

	if fuel <= 0.0:
		is_depleted = true
		_update_visuals()
		_on_fuel_empty()
		return

	_update_visuals()


func add_time(amount: float) -> void:
	add_fuel(amount)


func add_fuel(amount: float) -> void:
	if amount <= 0.0 or is_depleted:
		return

	fuel = minf(fuel + amount, max_fuel)
	value = fuel
	last_refill_amount = amount
	refill_flash_timer = 0.55
	_update_visuals()


func consume_fuel(amount: float) -> void:
	if amount <= 0.0 or is_depleted:
		return

	fuel = maxf(0.0, fuel - amount)
	value = fuel
	damage_flash_timer = 0.35
	if fuel <= 0.0:
		is_depleted = true
		_update_visuals()
		_on_fuel_empty()
		return
	_update_visuals()


func get_fuel_ratio() -> float:
	if max_fuel <= 0.0:
		return 0.0
	return clampf(fuel / max_fuel, 0.0, 1.0)


func is_low_fuel() -> bool:
	return get_fuel_ratio() <= low_fuel_threshold


func get_elapsed_time() -> float:
	return elapsed_time


func get_time_left() -> float:
	return fuel


func _update_visuals() -> void:
	var ratio := get_fuel_ratio()
	var pct := int(ceil(ratio * 100.0))
	var boosting := player != null and ("is_boosting" in player) and bool(player.is_boosting)

	# Color-shift the progress fill cleanly by fuel health
	if refill_flash_timer > 0.0:
		tint_progress = Color(0.25, 1.0, 0.45, 1.0)
	elif damage_flash_timer > 0.0:
		tint_progress = Color(1.0, 0.25, 0.15, 1.0)
	elif ratio <= low_fuel_threshold:
		var blink := 0.55 + 0.45 * sin(pulse_time * 12.0)
		tint_progress = Color(1.0, 0.18 * blink, 0.15 * blink, 1.0)
	elif ratio <= 0.5:
		tint_progress = Color(1.0, 0.72, 0.18, 1.0)
	else:
		tint_progress = Color(0.22, 0.88, 0.45, 1.0)

	if fuel_label:
		if refill_flash_timer > 0.0:
			fuel_label.text = "+%d%% FUEL!" % int(round(last_refill_amount))
			fuel_label.modulate = Color(0.35, 1.0, 0.5)
		elif ratio <= low_fuel_threshold:
			fuel_label.text = "LOW FUEL %d%%!" % pct
			fuel_label.modulate = Color(1.0, 0.3, 0.25)
		elif boosting:
			fuel_label.text = "BOOST! %d%%" % pct
			fuel_label.modulate = Color(1.0, 0.88, 0.35)
		else:
			fuel_label.text = "FUEL %d%%" % pct
			fuel_label.modulate = Color(1.0, 1.0, 1.0)

	if status_label:
		status_label.text = "STAGE %d/%d  |  TRASH %d/%d  |  [SPACE] BOOST" % [
			Global.current_stage,
			Global.MAX_STAGES,
			HoldingItem.stage_trash_burned,
			Global.stage_trash_goal,
		]

	if canister_icon:
		if refill_flash_timer > 0.0:
			var pop := 1.0 + 0.18 * (refill_flash_timer / 0.55)
			canister_icon.scale = Vector2(pop, pop)
			canister_icon.position = canister_base_pos
			canister_icon.modulate = Color(0.6, 1.0, 0.65)
		elif ratio <= low_fuel_threshold:
			var pulse := 1.0 + 0.12 * absf(sin(pulse_time * 10.0))
			canister_icon.scale = Vector2(pulse, pulse)
			canister_icon.position = canister_base_pos + Vector2(sin(pulse_time * 36.0) * 2.5, 0.0)
			canister_icon.modulate = Color(1.0, 0.45, 0.45)
		else:
			canister_icon.scale = Vector2.ONE
			canister_icon.position = canister_base_pos
			canister_icon.modulate = Color(1.0, 1.0, 1.0)


func _on_fuel_empty() -> void:
	emit_signal("fuel_empty")
	emit_signal("time_expired")
	print("Fuel ran out!")

	var level_init := get_tree().get_first_node_in_group("level_init")
	if level_init and level_init.has_method("show_game_over"):
		level_init.show_game_over(0)
	else:
		Global.reset_run_state()
		get_tree().reload_current_scene()
