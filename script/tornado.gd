extends CharacterBody2D

@export var base_speed: float = 30.0
@export var speed_variation: float = 200.0
@export var wander_radius: float = 1500.0
@export var trigger_distance: float = 290.0
@export var damage_per_second: float = 10.0
@export var visual_scale: float = 2.2

var player: CharacterBody2D = null
var player_hitbox: Node2D = null
var spawn_position: Vector2
var time_offset: float
var speed_multiplier: float
var sine_frequency: float
var cosine_frequency: float
var sine_amplitude: float
var cosine_amplitude: float
var anim: AnimatedSprite2D = null

# Procedural vortex animation state
var anim_time: float = 0.0
var base_anim_scale: Vector2 = Vector2(2.2, 2.2)
var debris_particles: Array[Dictionary] = []
var wind_rings: Array[Dictionary] = []


func _ready() -> void:
	anim = $AnimatedSprite2D
	if anim:
		base_anim_scale = Vector2(visual_scale, visual_scale)
		anim.scale = base_anim_scale
		anim.play("default")

	# Add audio player
	var audio := AudioStreamPlayer2D.new()
	audio.stream = load("res://assets/Sound/tornado_wind.mp3")
	audio.autoplay = true
	audio.max_distance = 1100
	audio.bus = "Master"
	add_child(audio)

	spawn_position = global_position

	# Randomize movement parameters for unique behavior
	time_offset = randf() * TAU
	speed_multiplier = randf_range(0.5, 1.5)
	sine_frequency = randf_range(0.3, 0.8)
	cosine_frequency = randf_range(0.4, 0.9)
	sine_amplitude = randf_range(0.6, 1.0)
	cosine_amplitude = randf_range(0.6, 1.0)

	_init_procedural_vortex()

	player = get_tree().get_first_node_in_group("player")
	if player == null:
		push_error("Player not found! Make sure MainCharacter is in 'player' group")
		return

	if player.has_node("Ship'sCollisionShape"):
		player_hitbox = player.get_node("Ship'sCollisionShape")
	else:
		player_hitbox = player

	add_to_group("tornado")


func _init_procedural_vortex() -> void:
	debris_particles.clear()
	for i in range(18):
		debris_particles.append({
			"angle": randf() * TAU,
			"height": randf(), # 0.0 (base) -> 1.0 (top)
			"speed": randf_range(3.2, 6.5),
			"rise_speed": randf_range(0.28, 0.55),
			"size": randf_range(5.0, 11.0),
			"radius_mult": randf_range(0.85, 1.25),
			"color": Color(0.85, 0.93, 0.96, 0.85) if i % 3 == 0 else Color(0.28, 0.36, 0.42, 0.88),
		})

	wind_rings.clear()
	for i in range(4):
		wind_rings.append({
			"phase": float(i) / 4.0,
			"angle_offset": randf() * TAU,
			"spin_speed": randf_range(3.5, 5.5) * (1.0 if i % 2 == 0 else -1.0),
		})


func _physics_process(delta: float) -> void:
	anim_time += delta

	# Random wandering movement using sine and cosine
	var time := Time.get_ticks_msec() / 1000.0 + time_offset
	var x_movement := sin(time * sine_frequency) * sine_amplitude
	var y_movement := cos(time * cosine_frequency) * cosine_amplitude
	var movement_direction := Vector2(x_movement, y_movement).normalized()

	var current_speed := (base_speed + sin(time * 0.5) * speed_variation) * speed_multiplier
	velocity = movement_direction * current_speed

	var distance_from_spawn := global_position.distance_to(spawn_position)
	if distance_from_spawn > wander_radius:
		var to_spawn := (spawn_position - global_position).normalized()
		velocity += to_spawn * current_speed * 2.0

	move_and_slide()

	_update_procedural_animation(delta)

	if player_hitbox:
		var distance_to_player := global_position.distance_to(player_hitbox.global_position)
		if distance_to_player <= trigger_distance:
			_apply_continuous_effect(delta)


func _update_procedural_animation(delta: float) -> void:
	if anim:
		# Organic squash-and-stretch + swaying funnel lean based on movement
		var squash_x := 1.0 + sin(anim_time * 6.5 + time_offset) * 0.08 + cos(anim_time * 11.0) * 0.03
		var squash_y := 1.0 + cos(anim_time * 6.5 + time_offset) * 0.07
		anim.scale = Vector2(base_anim_scale.x * squash_x, base_anim_scale.y * squash_y)

		var velocity_lean := clampf(velocity.x / 260.0, -0.18, 0.18)
		var sway := sin(anim_time * 4.2 + time_offset) * 0.07
		anim.rotation = lerp_angle(anim.rotation, velocity_lean + sway, minf(delta * 6.0, 1.0))

		# Subtle vortex bobbing
		anim.position = Vector2(
			sin(anim_time * 7.5 + time_offset) * 6.0,
			cos(anim_time * 5.0 + time_offset) * 5.0
		)

	# Advance swirling debris particles
	for p in debris_particles:
		p["angle"] = fmod(float(p["angle"]) + float(p["speed"]) * delta, TAU)
		p["height"] = float(p["height"]) + float(p["rise_speed"]) * delta
		if float(p["height"]) > 1.0:
			p["height"] = 0.0
			p["angle"] = randf() * TAU

	# Advance expanding foam/wind rings
	for r in wind_rings:
		r["phase"] = fmod(float(r["phase"]) + delta * 0.65, 1.0)
		r["angle_offset"] = float(r["angle_offset"]) + float(r["spin_speed"]) * delta

	queue_redraw()


func _draw() -> void:
	# 1. Expanding swirling water-foam & wind rings around the tornado base
	for r in wind_rings:
		var phase: float = float(r["phase"])
		var alpha := sin(phase * PI) * 0.42
		var rx := lerpf(55.0, 195.0, phase)
		var ry := rx * 0.42
		var base_y := 85.0 - phase * 18.0
		var a0: float = float(r["angle_offset"])
		var arc_len := PI * 1.15
		var segments := 14
		var prev_pt := Vector2(cos(a0) * rx, base_y + sin(a0) * ry)
		for s in range(1, segments + 1):
			var a := a0 + arc_len * (float(s) / float(segments))
			var pt := Vector2(cos(a) * rx, base_y + sin(a) * ry)
			draw_line(prev_pt, pt, Color(0.84, 0.95, 1.0, alpha), 4.0)
			prev_pt = pt

	# 2. Orbiting pixel-art debris & spray spiraling up the funnel
	for p in debris_particles:
		var h: float = float(p["height"])
		var angle: float = float(p["angle"])
		var radius := lerpf(62.0, 165.0, h) * float(p["radius_mult"])
		var px := cos(angle) * radius
		var py := lerpf(95.0, -145.0, h) + sin(angle) * (radius * 0.34)
		var sz: float = float(p["size"]) * lerpf(0.75, 1.15, h)
		var col: Color = p["color"]
		col.a *= sin(h * PI)
		draw_rect(Rect2(px - sz * 0.5, py - sz * 0.5, sz, sz), col, true)


func _apply_continuous_effect(delta: float) -> void:
	if player == null:
		return

	if player.has_method("take_damage"):
		player.take_damage(damage_per_second * delta)

	_apply_knockback_to_player()


func _apply_knockback_to_player() -> void:
	if player_hitbox == null:
		return

	var away_direction := (player_hitbox.global_position - global_position).normalized()
	var knockback_force := 520.0

	if "knockback" in player:
		player.knockback += away_direction * knockback_force
