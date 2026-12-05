extends Node2D

@export var outer_knockback_radius: float = 200.0 # Outer ring that pushes the ship away
@export var catch_radius: float = 50.0 # Inner center that triggers Game Over
@export var knockback_force: float = 500.0
@export var damage_per_second: float = 0.0 # Set > 0 if you also want damage over time like the tornado
@export var game_over_id: int = 1

var player: Node2D = null
var player_hitbox: Node2D = null
@onready var anim: AnimatedSprite2D = $WhirlPoolAnimation if has_node("WhirlPoolAnimation") else null

func _ready() -> void:
	if anim:
		anim.play("default")
	player = get_tree().get_first_node_in_group("player")
	if player:
		_assign_player_hitbox()

func _assign_player_hitbox() -> void:
	# Uses the exact same Ship'sCollisionShape lookup as your tornado script
	if player.has_node("Ship'sCollisionShape"):
		player_hitbox = player.get_node("Ship'sCollisionShape")
	else:
		player_hitbox = player

func _physics_process(delta: float) -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
		_assign_player_hitbox()

	var distance_to_player = global_position.distance_to(player_hitbox.global_position)

	# 1. Center check: Instant Game Over (from Kraken)
	if distance_to_player <= catch_radius:
		_catch_player()
	# 2. Outer ring check: Knockback & optional damage (from Tornado)
	elif distance_to_player <= outer_knockback_radius:
		_apply_knockback_and_damage(delta)

func _apply_knockback_and_damage(delta: float) -> void:
	if damage_per_second > 0.0 and player.has_method("take_damage"):
		player.take_damage(damage_per_second * delta)

	var away_direction = (player_hitbox.global_position - global_position).normalized()
	if "knockback" in player:
		player.knockback += away_direction * knockback_force

func _catch_player() -> void:
	print("Whirlpool caught the player! Game Over!")
	
	var level_init = get_tree().get_first_node_in_group("level_init")
	if level_init and level_init.has_method("show_game_over"):
		level_init.show_game_over(game_over_id)
	else:
		get_tree().reload_current_scene()
