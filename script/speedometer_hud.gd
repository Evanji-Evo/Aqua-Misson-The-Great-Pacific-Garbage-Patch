extends Control

@onready var needle: Line2D = $SpeedometerPanel/Needle
@onready var speed_label: Label = $SpeedometerPanel/SpeedLabel
@onready var burn_status_label: Label = $BurnStatus/Label

var player: CharacterBody2D = null
var minimap_script = null
var max_speed: float = 200.0

# Speedometer settings
var center_position: Vector2 = Vector2(75, 75)
var needle_length: float = 50.0
var min_angle: float = 135.0
var max_angle: float = 405.0


func _ready() -> void:
	await get_tree().process_frame
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		player = players[0]
		if "MaxShipsSPEED" in player:
			max_speed = player.MaxShipsSPEED
		else:
			max_speed = 200.0

		var minimap_layer := player.get_node_or_null("MiniMapLayer")
		if minimap_layer:
			var container := minimap_layer.get_node_or_null("SubViewportContainer")
			if container:
				minimap_script = container.get_node_or_null("SubViewport")

	_setup_gauge_visuals()


func _setup_gauge_visuals() -> void:
	var outer_circle := $SpeedometerPanel/OuterCircle
	if outer_circle:
		var points := PackedVector2Array()
		var radius := needle_length + 5
		var segments := 32
		for i in range(segments + 1):
			var t := float(i) / segments
			var angle_deg: float = lerp(min_angle, max_angle, t)
			var angle_rad := deg_to_rad(angle_deg)
			points.append(center_position + Vector2(cos(angle_rad), sin(angle_rad)) * radius)
		outer_circle.points = points

	_update_mark($SpeedometerPanel/MinMark, min_angle)
	_update_mark($SpeedometerPanel/MidMark, (min_angle + max_angle) / 2.0)
	_update_mark($SpeedometerPanel/MaxMark, max_angle)


func _update_mark(line_node: Line2D, angle_deg: float) -> void:
	if line_node:
		var angle_rad := deg_to_rad(angle_deg)
		var dir := Vector2(cos(angle_rad), sin(angle_rad))
		var start_pos := center_position + dir * (needle_length + 2)
		var end_pos := center_position + dir * (needle_length + 10)
		line_node.points = PackedVector2Array([start_pos, end_pos])


func _process(_delta: float) -> void:
	_update_burn_status()

	if player == null:
		return

	var current_speed := player.velocity.length()

	if speed_label:
		speed_label.text = "%d" % current_speed

	var speed_ratio: float = clampf(current_speed / max_speed, 0.0, 1.0)
	var angle_deg: float = lerp(min_angle, max_angle, speed_ratio)
	var angle := deg_to_rad(angle_deg)

	var needle_end := center_position + Vector2(cos(angle), sin(angle)) * needle_length
	needle.points[1] = needle_end


func _update_burn_status() -> void:
	if not burn_status_label:
		return

	var burned := HoldingItem.stage_trash_burned
	var total := Global.stage_trash_goal

	burn_status_label.text = "Stage %d / %d\nDibakar: %d / %d" % [
		Global.current_stage,
		Global.MAX_STAGES,
		burned,
		total
	]

	if total > 0 and burned >= total:
		burn_status_label.modulate = Color(0.2, 1.0, 0.4)
	else:
		burn_status_label.modulate = Color(1.0, 1.0, 1.0)
