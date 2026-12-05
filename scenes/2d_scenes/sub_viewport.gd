extends SubViewport

const INFERNO_SHADER: Shader = preload("res://assets/shaders/inferno_sonar.gdshader")
const MAX_SHADER_TRASH: int = 32
const MAX_SHADER_HAZARDS: int = 16

@onready var minimap_camera: Camera2D = $MiniMapWorld/MiniMapCamera
@onready var player_icon: Sprite2D = $MiniMapWorld/PlayerIcon
@onready var minimap_world: Node2D = $MiniMapWorld

# Sonar UI (in HUDLayer, child of MainCharacter)
var sonar_status_rect: ColorRect
var sonar_status_label: Label
var sonar_progress: ProgressBar

@export var icon_offset: Vector2 = Vector2.ZERO
@export var trash_offset: Vector2 = Vector2.ZERO
@export var map_scale: float = 1.0
@export var radar_world_range: float = 1650.0

# Sonar Ping & Radar Variables
var is_pinging: bool = false
var ping_radius: float = 0.0
var ping_speed: float = 650.0
var max_ping_radius: float = 1650.0
var trash_visibility_timers: Dictionary = {} # { trash_node: time_left }
var hazard_visibility_timers: Dictionary = {} # { hazard_node: time_left }
var trash_reveal_time: float = 6.5
var hazard_reveal_time: float = 4.5

# Cooldown
var sonar_cooldown: float = 0.0
var sonar_cooldown_max: float = 8.0

# Tracked world targets
var tracked_trash: Array[Node2D] = []
var tracked_hazards: Array[Node2D] = []

# Inferno Radar Display
var radar_layer: CanvasLayer = null
var radar_rect: ColorRect = null
var radar_material: ShaderMaterial = null
var radar_time: float = 0.0
var sweep_angle: float = 0.0

var player: CharacterBody2D
var player_anim: AnimatedSprite2D
var sonar_was_unlocked: bool = false
var sonar_panel: Control = null


func _ready() -> void:
	transparent_bg = true
	if minimap_camera:
		minimap_camera.enabled = false
	if minimap_world:
		minimap_world.visible = false

	# SubViewport -> SubViewportContainer -> MiniMapLayer -> MainCharacter
	player = get_parent().get_parent().get_parent() as CharacterBody2D
	if player:
		player_anim = player.get_node_or_null("ShipAnimation")

	var minimap_layer := get_parent().get_parent()
	if minimap_layer:
		minimap_layer.visible = Global.sonar_unlocked

	sonar_was_unlocked = Global.sonar_unlocked
	_setup_sonar_panel_ui()
	_setup_inferno_radar_display()
	call_deferred("refresh_trash_icons")


func _setup_sonar_panel_ui() -> void:
	if player == null:
		return
	var hud_layer := player.get_node_or_null("HUDLayer")
	if hud_layer == null:
		return

	sonar_panel = hud_layer.get_node_or_null("SonarPanel")
	if sonar_panel == null:
		return

	sonar_status_rect = sonar_panel.get_node_or_null("StatusRect")
	sonar_status_label = sonar_panel.get_node_or_null("StatusLabel")
	sonar_progress = sonar_panel.get_node_or_null("ProgressBar")

	if sonar_progress:
		var style_bg := StyleBoxFlat.new()
		style_bg.bg_color = Color(0.08, 0.03, 0.14, 0.9)
		style_bg.corner_radius_top_left = 5
		style_bg.corner_radius_top_right = 5
		style_bg.corner_radius_bottom_right = 5
		style_bg.corner_radius_bottom_left = 5

		var style_fill := StyleBoxFlat.new()
		style_fill.bg_color = Color(0.98, 0.56, 0.14, 1.0) # Inferno orange-gold
		style_fill.corner_radius_top_left = 5
		style_fill.corner_radius_top_right = 5
		style_fill.corner_radius_bottom_right = 5
		style_fill.corner_radius_bottom_left = 5

		sonar_progress.add_theme_stylebox_override("background", style_bg)
		sonar_progress.add_theme_stylebox_override("fill", style_fill)
		sonar_progress.show_percentage = false

	sonar_panel.visible = Global.sonar_unlocked


func _setup_inferno_radar_display() -> void:
	radar_layer = CanvasLayer.new()
	radar_layer.name = "InfernoRadarLayer"
	add_child(radar_layer)

	radar_rect = ColorRect.new()
	radar_rect.name = "InfernoRadarRect"
	radar_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	radar_rect.color = Color(1, 1, 1, 1)

	radar_material = ShaderMaterial.new()
	radar_material.shader = INFERNO_SHADER
	radar_material.set_shader_parameter("pixel_res", 96.0)
	radar_rect.material = radar_material

	radar_layer.add_child(radar_rect)


func _enable_sonar_ui() -> void:
	var minimap_layer := get_parent().get_parent()
	if minimap_layer:
		minimap_layer.visible = true
	if sonar_panel:
		sonar_panel.visible = true


func _disable_sonar_ui() -> void:
	var minimap_layer := get_parent().get_parent()
	if minimap_layer:
		minimap_layer.visible = false
	if sonar_panel:
		sonar_panel.visible = false


func refresh_trash_icons() -> void:
	tracked_trash.clear()
	tracked_hazards.clear()
	trash_visibility_timers.clear()
	hazard_visibility_timers.clear()
	is_pinging = false
	ping_radius = 0.0

	if player == null:
		return
	var level_root := player.get_parent()
	if level_root == null:
		return

	_scan_scene_targets(level_root)
	print("Minimap: Found ", tracked_trash.size(), " trash objects")


func _scan_scene_targets(node: Node) -> void:
	if node is Node2D and node != player:
		if _is_trash_node(node):
			tracked_trash.append(node as Node2D)
		elif _is_hazard_node(node):
			tracked_hazards.append(node as Node2D)

	for child in node.get_children():
		_scan_scene_targets(child)


func _is_trash_node(node: Node) -> bool:
	if node.is_in_group("trash"):
		return true
	if node.get_script() != null:
		var script_path: String = node.get_script().resource_path
		if "trash" in script_path.to_lower():
			return true
	if node.name == "Trash":
		return true
	if node.name.begins_with("Trash") and not ("Wall" in node.name or "Pile" in node.name):
		var suffix := node.name.substr(5)
		if suffix == "" or suffix.is_valid_int():
			return true
	return false


func _is_hazard_node(node: Node) -> bool:
	if node.is_in_group("tornado"):
		return true
	var n := node.name
	return n.begins_with("Kraken") or n.begins_with("Tornado") or n.begins_with("Whirlpool")


func _process(delta: float) -> void:
	if Global.sonar_unlocked and not sonar_was_unlocked:
		_enable_sonar_ui()
		sonar_was_unlocked = true
	elif not Global.sonar_unlocked and sonar_was_unlocked:
		_disable_sonar_ui()
		sonar_was_unlocked = false

	radar_time += delta
	sweep_angle = fmod(sweep_angle + delta * 1.45, TAU)

	_process_sonar(delta)
	_update_radar_shader()


func _process_sonar(delta: float) -> void:
	if sonar_cooldown > 0.0:
		sonar_cooldown = maxf(0.0, sonar_cooldown - delta)

	if sonar_status_rect and sonar_status_label and sonar_progress:
		if sonar_cooldown <= 0.0:
			sonar_status_rect.color = Color(0.99, 0.72, 0.14) # Inferno gold
			sonar_status_label.text = "Sonar [K] Siap"
			sonar_progress.value = 100.0
		else:
			sonar_status_rect.color = Color(0.58, 0.12, 0.38) # Inferno magenta
			sonar_status_label.text = "Sonar Mengisi"
			sonar_progress.value = ((sonar_cooldown_max - sonar_cooldown) / maxf(sonar_cooldown_max, 0.01)) * 100.0

	# Trigger active ping on [K]
	if Global.sonar_unlocked and Input.is_physical_key_pressed(KEY_K) and not is_pinging and sonar_cooldown <= 0.0:
		is_pinging = true
		ping_radius = 0.0
		sonar_cooldown = sonar_cooldown_max
		AudioManager.play_sonar()

	var ship_center := _get_ship_center()

	# Expand active ping wave and reveal trash & hazards it crosses
	if is_pinging:
		var prev_radius := ping_radius
		ping_radius += ping_speed * delta
		if ping_radius >= max_ping_radius:
			is_pinging = false
		else:
			for trash in tracked_trash:
				if not is_instance_valid(trash) or trash.is_queued_for_deletion():
					continue
				var dist := ship_center.distance_to(trash.global_position)
				if dist <= ping_radius and dist >= prev_radius - 60.0:
					trash_visibility_timers[trash] = trash_reveal_time

			for hazard in tracked_hazards:
				if not is_instance_valid(hazard) or hazard.is_queued_for_deletion():
					continue
				var dist := ship_center.distance_to(hazard.global_position)
				if dist <= ping_radius and dist >= prev_radius - 60.0:
					hazard_visibility_timers[hazard] = hazard_reveal_time

	# Decay visibility timers
	for key in trash_visibility_timers.keys():
		if not is_instance_valid(key) or key.is_queued_for_deletion():
			trash_visibility_timers.erase(key)
			continue
		trash_visibility_timers[key] = float(trash_visibility_timers[key]) - delta
		if float(trash_visibility_timers[key]) <= 0.0:
			trash_visibility_timers.erase(key)

	for key in hazard_visibility_timers.keys():
		if not is_instance_valid(key) or key.is_queued_for_deletion():
			hazard_visibility_timers.erase(key)
			continue
		hazard_visibility_timers[key] = float(hazard_visibility_timers[key]) - delta
		if float(hazard_visibility_timers[key]) <= 0.0:
			hazard_visibility_timers.erase(key)


func _get_ship_center() -> Vector2:
	if player == null:
		return Vector2.ZERO
	if player.has_method("get_ship_world_center"):
		return player.get_ship_world_center()
	return player.global_position


func _update_radar_shader() -> void:
	if radar_material == null or player == null:
		return

	var ship_center := _get_ship_center()
	var range_px := maxf(radar_world_range, 1.0)

	# Pack detected trash heat signatures
	var t_positions := PackedVector2Array()
	var t_intensities := PackedFloat32Array()
	t_positions.resize(MAX_SHADER_TRASH)
	t_intensities.resize(MAX_SHADER_TRASH)

	var t_count := 0
	for trash in tracked_trash:
		if t_count >= MAX_SHADER_TRASH:
			break
		if not is_instance_valid(trash) or trash.is_queued_for_deletion():
			continue

		var rel := (trash.global_position - ship_center) / range_px
		if rel.length() > 1.05:
			continue

		# Active ping reveal + faint passive echo when very close
		var inten := 0.0
		if trash_visibility_timers.has(trash):
			inten = clampf(float(trash_visibility_timers[trash]) / trash_reveal_time, 0.0, 1.0)
		elif rel.length() < 0.35:
			inten = lerpf(0.45, 0.0, rel.length() / 0.35)

		if inten > 0.02:
			t_positions[t_count] = rel
			t_intensities[t_count] = inten
			t_count += 1

	# Pack nearby/pinged hazard signatures
	var h_positions := PackedVector2Array()
	var h_intensities := PackedFloat32Array()
	h_positions.resize(MAX_SHADER_HAZARDS)
	h_intensities.resize(MAX_SHADER_HAZARDS)

	var h_count := 0
	for hazard in tracked_hazards:
		if h_count >= MAX_SHADER_HAZARDS:
			break
		if not is_instance_valid(hazard) or hazard.is_queued_for_deletion():
			continue

		var rel := (hazard.global_position - ship_center) / range_px
		if rel.length() > 1.05:
			continue

		var inten := 0.0
		if hazard_visibility_timers.has(hazard):
			inten = clampf(float(hazard_visibility_timers[hazard]) / hazard_reveal_time, 0.0, 1.0)
		elif rel.length() < 0.55:
			inten = lerpf(0.65, 0.15, rel.length() / 0.55)

		if inten > 0.02:
			h_positions[h_count] = rel
			h_intensities[h_count] = inten
			h_count += 1

	radar_material.set_shader_parameter("time_sec", radar_time)
	radar_material.set_shader_parameter("sweep_angle", sweep_angle)
	radar_material.set_shader_parameter("ping_radius", (ping_radius / range_px) if is_pinging else -1.0)
	radar_material.set_shader_parameter("world_offset", ship_center * 0.0022)
	radar_material.set_shader_parameter("trash_count", t_count)
	radar_material.set_shader_parameter("trash_pos", t_positions)
	radar_material.set_shader_parameter("trash_intensity", t_intensities)
	radar_material.set_shader_parameter("hazard_count", h_count)
	radar_material.set_shader_parameter("hazard_pos", h_positions)
	radar_material.set_shader_parameter("hazard_intensity", h_intensities)
