extends CharacterBody2D

const SHIP_VISUAL_OFFSET: Vector2 = Vector2(274.0, 86.0)

var knockback: Vector2 = Vector2.ZERO
var knockback_decay := 10.0  # how fast it fades away

@onready var ship_anim: AnimatedSprite2D = $ShipAnimation
@onready var granular_engine = $GranularEngine
@onready var pickup_ui = $PickupUI
@onready var timer_bar = $HUDLayer/TimerBar if has_node("HUDLayer/TimerBar") else null

# Character movement variables
const MaxShipsSPEED = 200.0
const BOOST_SPEED_MULTIPLIER = 1.55
const LOW_FUEL_SPEED_MULTIPLIER = 0.85
var acceleration = 2.0
var deceleration = 5.0
var last_facing := "South"
var is_boosting: bool = false

var health: float = 100.0
var active_burn_target: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("player")
	if pickup_ui:
		pickup_ui.visible = false


func get_ship_world_center() -> Vector2:
	return global_position + SHIP_VISUAL_OFFSET


func reset_for_stage(ship_center_world_pos: Vector2) -> void:
	global_position = ship_center_world_pos - SHIP_VISUAL_OFFSET
	velocity = Vector2.ZERO
	knockback = Vector2.ZERO
	active_burn_target = null
	update_burn_ui(false)
	AudioManager.stop_crane()


func update_animation() -> void:
	if ship_anim == null:
		return

	var direction := get_facing_direction()

	if velocity.length() < 10:
		ship_anim.play(_safe_anim("Idle_", direction))
	else:
		ship_anim.play(_safe_anim("Moving_", direction))


func get_facing_direction() -> String:
	if velocity.length() < 10:
		return last_facing

	var dir := velocity.normalized()
	var facing := ""
	var flip_needed := false

	if dir.y < -0.3:
		if dir.x > 0.3:
			facing = "North_east"
			flip_needed = false
		elif dir.x < -0.3:
			facing = "North_east"
			flip_needed = true
		else:
			facing = "North"
			flip_needed = false
	elif dir.y > 0.3:
		if dir.x > 0.3:
			facing = "South_west"
			flip_needed = true
		elif dir.x < -0.3:
			facing = "South_west"
			flip_needed = false
		else:
			facing = "South"
			flip_needed = false
	else:
		if dir.x > 0.2:
			facing = "East"
			flip_needed = false
		elif dir.x < -0.2:
			facing = "East"
			flip_needed = true
		else:
			return last_facing

	ship_anim.flip_h = flip_needed
	last_facing = facing
	return facing


func _safe_anim(prefix: String, direction: String) -> String:
	var candidate := prefix + direction
	if ship_anim.sprite_frames and ship_anim.sprite_frames.has_animation(candidate):
		return candidate
	var fallback := prefix + last_facing
	if ship_anim.sprite_frames and ship_anim.sprite_frames.has_animation(fallback):
		return fallback
	return prefix + "South"


func _physics_process(_delta: float) -> void:
	var input_dir := Input.get_vector("left", "right", "up", "down")

	var fuel_ratio := 1.0
	if timer_bar and timer_bar.has_method("get_fuel_ratio"):
		fuel_ratio = timer_bar.get_fuel_ratio()

	is_boosting = Input.is_action_pressed("booster") and input_dir != Vector2.ZERO and fuel_ratio > 0.08
	var effective_max_speed: float = MaxShipsSPEED
	var effective_accel: float = acceleration
	if is_boosting:
		effective_max_speed *= BOOST_SPEED_MULTIPLIER
		effective_accel *= 1.8
	elif fuel_ratio < 0.15:
		effective_max_speed *= LOW_FUEL_SPEED_MULTIPLIER

	if input_dir.x != 0:
		velocity.x += input_dir.x * effective_accel
	else:
		velocity.x = move_toward(velocity.x, 0, deceleration)

	if input_dir.y != 0:
		velocity.y += input_dir.y * effective_accel
	else:
		velocity.y = move_toward(velocity.y, 0, deceleration)

	velocity += knockback

	velocity.x = clamp(velocity.x, -effective_max_speed, effective_max_speed)
	velocity.y = clamp(velocity.y, -effective_max_speed, effective_max_speed)

	move_and_slide()

	knockback = knockback.move_toward(Vector2.ZERO, knockback_decay)

	update_animation()

	if granular_engine:
		granular_engine.update_physics(velocity.length(), MaxShipsSPEED, get_process_delta_time())


func get_speed_ratio() -> float:
	return velocity.length() / MaxShipsSPEED


func try_start_burn(target: Node) -> bool:
	if active_burn_target != null and is_instance_valid(active_burn_target) and active_burn_target != target:
		return false
	active_burn_target = target
	return true


func clear_burn_target(target: Node) -> void:
	if active_burn_target == target:
		active_burn_target = null
		update_burn_ui(false)


func update_burn_ui(show_ui: bool, progress: float = 0.0, max_value: float = 1.0) -> void:
	if pickup_ui:
		pickup_ui.visible = show_ui
		if show_ui:
			var bar = pickup_ui.get_node_or_null("ProgressBar")
			if bar:
				bar.max_value = max_value
				bar.value = progress


func refill_fuel(amount: float) -> void:
	if timer_bar == null:
		timer_bar = get_node_or_null("HUDLayer/TimerBar")
	if timer_bar and timer_bar.has_method("add_time"):
		timer_bar.add_time(amount)


func take_damage(amount: float) -> void:
	health -= amount
	if timer_bar == null:
		timer_bar = get_node_or_null("HUDLayer/TimerBar")
	if timer_bar and timer_bar.has_method("consume_fuel"):
		timer_bar.consume_fuel(amount * 0.45)
	if health <= 0:
		die()


func die() -> void:
	print("Player died")
	AudioManager.stop_crane()

	var level_init := get_tree().get_first_node_in_group("level_init")
	if level_init and level_init.has_method("show_game_over"):
		level_init.show_game_over(0)
	else:
		Global.reset_run_state()
		get_tree().reload_current_scene()
