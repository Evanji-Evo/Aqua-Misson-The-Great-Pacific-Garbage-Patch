extends Node2D

@export var is_hidden_trash: bool = false  # Set to true for sonar-only trash
@export var burn_delay: float = 0.75  # Fast onboard burn duration (seconds)
@export var fuel_refill_amount: float = -1.0  # < 0 uses Global.FUEL_REFILL_PER_TRASH

var area_enter: bool = false
var is_burning: bool = false
var burn_timer: float = 0.0

@onready var press_E = $"Press[E]"
@onready var press_label: Label = $"Press[E]/Label" if has_node("Press[E]/Label") else null
@onready var sprite: Sprite2D = $Sprite2D
@onready var trash_area: Area2D = $Trash_area
@onready var trash_body = $TrashBody if has_node("TrashBody") else null
@onready var body_collision = $TrashBody/CollisionShape2D if has_node("TrashBody/CollisionShape2D") else null

var player: CharacterBody2D = null


func _ready() -> void:
	add_to_group("trash")
	player = get_tree().get_first_node_in_group("player")

	if press_label:
		press_label.text = "TEKAN [P] UNTUK BAKAR"

	# Hidden trash (sonar-only) disables physical collision but keeps Area2D for onboard burning
	if is_hidden_trash:
		if sprite:
			sprite.visible = false
		if trash_body:
			trash_body.set_collision_layer_value(1, false)
			trash_body.set_collision_mask_value(1, false)
		if body_collision:
			body_collision.disabled = true
		if press_E:
			press_E.visible = false


func _process(delta: float) -> void:
	if not is_burning:
		return

	if not is_instance_valid(player) or not area_enter:
		_cancel_burn()
		return

	burn_timer += delta

	if player.has_method("update_burn_ui"):
		player.update_burn_ui(true, burn_timer, burn_delay)

	if burn_timer >= burn_delay:
		_complete_burn()


func _is_player_area(area: Area2D) -> bool:
	var owner_node := area.get_parent()
	return owner_node != null and owner_node.is_in_group("player")


func _on_trash_area_area_entered(area: Area2D) -> void:
	if not _is_player_area(area):
		return
	if player == null:
		player = area.get_parent() as CharacterBody2D
	area_enter = true
	if press_E:
		press_E.visible = not is_burning


func _on_trash_area_area_exited(area: Area2D) -> void:
	if not _is_player_area(area):
		return
	area_enter = false
	if press_E:
		press_E.visible = false
	_cancel_burn()


func _input(event: InputEvent) -> void:
	if area_enter and event.is_action_pressed("Pick_up") and not is_burning:
		_start_burn()


func _start_burn() -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player")

	if player and player.has_method("try_start_burn"):
		if not player.try_start_burn(self):
			return

	is_burning = true
	burn_timer = 0.0

	if player and player.has_method("update_burn_ui"):
		player.update_burn_ui(true, 0.0, burn_delay)

	if press_E:
		press_E.visible = false

	AudioManager.play_crane()


func _cancel_burn() -> void:
	if not is_burning:
		return

	is_burning = false
	burn_timer = 0.0

	if is_instance_valid(player) and player.has_method("clear_burn_target"):
		player.clear_burn_target(self)

	if press_E and area_enter:
		press_E.visible = true

	AudioManager.stop_crane()


func _complete_burn() -> void:
	is_burning = false
	AudioManager.stop_crane()
	AudioManager.play_pluck()

	if is_instance_valid(player) and player.has_method("clear_burn_target"):
		player.clear_burn_target(self)

	HoldingItem.stage_trash_burned += 1
	HoldingItem.total_trash_burned += 1

	var refill: float = Global.get_stage_fuel_refill(Global.current_stage) if fuel_refill_amount < 0.0 else fuel_refill_amount
	if is_instance_valid(player) and player.has_method("refill_fuel"):
		player.refill_fuel(refill)

	queue_free()


func _exit_tree() -> void:
	if is_burning:
		is_burning = false
		AudioManager.stop_crane()
		if is_instance_valid(player) and player.has_method("clear_burn_target"):
			player.clear_burn_target(self)
