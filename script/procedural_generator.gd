class_name ProceduralGenerator
extends Node2D

## Procedural stage generator scaffold.
## Currently provides working placeholder generation so all 10 stages can be played and tested.
## Replace or expand the _generate_* methods below when implementing the full procedural mechanic.

@export_group("Prefabs")
@export var trash_scenes: Array[PackedScene] = [
	preload("res://Objects/trash.tscn"),
	preload("res://Objects/trash_2.tscn"),
	preload("res://Objects/trash_3.tscn"),
	preload("res://Objects/trash_4.tscn"),
	preload("res://Objects/trash_5.tscn"),
	preload("res://Objects/trash_6.tscn"),
]
@export var tornado_scene: PackedScene = preload("res://scenes/2d_scenes/tornado.tscn")
@export var kraken_scene: PackedScene = preload("res://scenes/2d_scenes/kraken.tscn")
@export var whirlpool_scene: PackedScene = preload("res://scenes/2d_scenes/Whirlpool.tscn")

@export_group("Arena Layout")
@export var base_arena_half_size: Vector2 = Vector2(1536.0, 1024.0)
@export var arena_growth_per_stage: Vector2 = Vector2(256.0, 128.0)
@export var min_player_safe_radius: float = 350.0
@export var min_trash_spacing: float = 180.0

@export_group("Gameplay & Hazards")
@export var spawn_placeholder_hazards: bool = true
@export var hidden_trash_start_stage: int = 4

var bounds_container: Node2D
var obstacles_container: Node2D
var trash_container: Node2D
var hazards_container: Node2D


func _ready() -> void:
	_ensure_containers()


func _ensure_containers() -> void:
	bounds_container = _get_or_create_container("GeneratedBounds")
	obstacles_container = _get_or_create_container("GeneratedObstacles")
	trash_container = _get_or_create_container("GeneratedTrash")
	hazards_container = _get_or_create_container("GeneratedHazards")


func _get_or_create_container(container_name: String) -> Node2D:
	var existing := get_node_or_null(container_name) as Node2D
	if existing:
		return existing
	var node := Node2D.new()
	node.name = container_name
	add_child(node)
	return node


func clear_stage() -> void:
	_ensure_containers()
	for container in [bounds_container, obstacles_container, trash_container, hazards_container]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()


func generate_stage(stage_number: int, player: CharacterBody2D, ocean_tilemap: TileMapLayer = null) -> Dictionary:
	clear_stage()

	var half_size := base_arena_half_size + arena_growth_per_stage * float(maxi(stage_number - 1, 0))
	var arena_rect := Rect2(-half_size, half_size * 2.0)
	var player_spawn := Vector2.ZERO

	if ocean_tilemap:
		_generate_ocean_floor(ocean_tilemap, arena_rect)

	_generate_boundaries(arena_rect, player)

	if player and player.has_method("reset_for_stage"):
		player.reset_for_stage(player_spawn)

	_generate_obstacles(stage_number, arena_rect, player_spawn)
	var trash_goal := _generate_trash(stage_number, arena_rect, player_spawn)
	_generate_hazards(stage_number, arena_rect, player_spawn)

	return {
		"stage": stage_number,
		"trash_goal": trash_goal,
		"arena_rect": arena_rect,
		"player_spawn": player_spawn,
	}


func _generate_ocean_floor(tilemap: TileMapLayer, arena_rect: Rect2) -> void:
	tilemap.clear()
	var tile_size := Vector2(512.0, 256.0)
	if tilemap.tile_set:
		tile_size = Vector2(tilemap.tile_set.tile_size)

	var margin_tiles := 2
	var min_x := floori(arena_rect.position.x / tile_size.x) - margin_tiles
	var max_x := ceili((arena_rect.position.x + arena_rect.size.x) / tile_size.x) + margin_tiles
	var min_y := floori(arena_rect.position.y / tile_size.y) - margin_tiles
	var max_y := ceili((arena_rect.position.y + arena_rect.size.y) / tile_size.y) + margin_tiles

	for tx in range(min_x, max_x + 1):
		for ty in range(min_y, max_y + 1):
			var atlas_x := 0 if (absi(tx + ty) % 3 != 0) else 1
			tilemap.set_cell(Vector2i(tx, ty), 0, Vector2i(atlas_x, 0))


func _generate_boundaries(arena_rect: Rect2, player: CharacterBody2D) -> void:
	var border_body := StaticBody2D.new()
	border_body.name = "ArenaBorder"
	bounds_container.add_child(border_body)

	var wall_thickness := 400.0
	var half_thick := wall_thickness * 0.5
	var w := arena_rect.size.x + wall_thickness * 2.0
	var h := arena_rect.size.y + wall_thickness * 2.0
	var cx := arena_rect.position.x + arena_rect.size.x * 0.5
	var cy := arena_rect.position.y + arena_rect.size.y * 0.5

	var walls := [
		{"pos": Vector2(cx, arena_rect.position.y - half_thick), "size": Vector2(w, wall_thickness)},
		{"pos": Vector2(cx, arena_rect.end.y + half_thick), "size": Vector2(w, wall_thickness)},
		{"pos": Vector2(arena_rect.position.x - half_thick, cy), "size": Vector2(wall_thickness, h)},
		{"pos": Vector2(arena_rect.end.x + half_thick, cy), "size": Vector2(wall_thickness, h)},
	]

	for wall_def in walls:
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = wall_def["size"]
		col.shape = shape
		col.position = wall_def["pos"]
		border_body.add_child(col)

	if player:
		var cam := player.get_node_or_null("GameCamera") as Camera2D
		if cam:
			cam.limit_left = int(arena_rect.position.x)
			cam.limit_top = int(arena_rect.position.y)
			cam.limit_right = int(arena_rect.end.x)
			cam.limit_bottom = int(arena_rect.end.y)


func _generate_obstacles(_stage_number: int, _arena_rect: Rect2, _player_spawn: Vector2) -> void:
	# Hook for procedural obstacle / trash-pile island generation.
	pass


func _generate_trash(stage_number: int, arena_rect: Rect2, player_spawn: Vector2) -> int:
	var trash_count := Global.get_stage_trash_goal(stage_number)
	if trash_scenes.is_empty():
		push_warning("ProceduralGenerator: No trash_scenes configured!")
		return 0

	var spawn_bounds := arena_rect.grow(-180.0)
	var placed_positions: Array[Vector2] = []
	var hidden_quota := 0
	if Global.sonar_unlocked and stage_number >= hidden_trash_start_stage:
		hidden_quota = maxi(1, trash_count / 4)

	for i in range(trash_count):
		var pos := _pick_valid_position(spawn_bounds, player_spawn, min_player_safe_radius, placed_positions, min_trash_spacing)
		placed_positions.append(pos)

		var scene := trash_scenes[randi() % trash_scenes.size()]
		var trash_node := scene.instantiate()
		trash_node.name = "Trash%d" % (i + 1)
		trash_node.position = pos
		if i < hidden_quota and "is_hidden_trash" in trash_node:
			trash_node.is_hidden_trash = true
		trash_container.add_child(trash_node)

	return trash_count


func _generate_hazards(stage_number: int, arena_rect: Rect2, player_spawn: Vector2) -> void:
	if not spawn_placeholder_hazards:
		return

	var spawn_bounds := arena_rect.grow(-280.0)
	var placed_hazards: Array[Vector2] = []

	# Spawn tornadoes first so Krakens discover them in _ready()
	if tornado_scene and stage_number >= 3:
		var tornado_count := mini(stage_number - 2, 3)
		for i in range(tornado_count):
			var pos := _pick_valid_position(spawn_bounds, player_spawn, 550.0, placed_hazards, 450.0)
			placed_hazards.append(pos)
			var tornado := tornado_scene.instantiate()
			tornado.name = "Tornado%d" % (i + 1)
			tornado.position = pos
			hazards_container.add_child(tornado)

	if kraken_scene and stage_number >= 5:
		var kraken_count := 1 if stage_number < 8 else 2
		for i in range(kraken_count):
			var pos := _pick_valid_position(spawn_bounds, player_spawn, 750.0, placed_hazards, 650.0)
			placed_hazards.append(pos)
			var kraken := kraken_scene.instantiate()
			kraken.name = "Kraken%d" % (i + 1)
			kraken.position = pos
			hazards_container.add_child(kraken)


func _pick_valid_position(
	bounds: Rect2,
	avoid_origin: Vector2,
	min_origin_dist: float,
	existing_positions: Array[Vector2],
	min_spacing: float
) -> Vector2:
	var best_pos := bounds.get_center()
	var best_score := -1.0

	for _attempt in range(32):
		var candidate := Vector2(
			randf_range(bounds.position.x, bounds.end.x),
			randf_range(bounds.position.y, bounds.end.y)
		)
		var origin_dist := candidate.distance_to(avoid_origin)
		if origin_dist < min_origin_dist:
			continue

		var nearest_other := INF
		for other in existing_positions:
			nearest_other = minf(nearest_other, candidate.distance_to(other))

		if nearest_other >= min_spacing:
			return candidate

		if nearest_other > best_score:
			best_score = nearest_other
			best_pos = candidate

	if best_score >= 0.0:
		return best_pos

	# Fallback along safe ring around origin
	var fallback_angle := randf() * TAU
	var fallback_pos := avoid_origin + Vector2(cos(fallback_angle), sin(fallback_angle)) * min_origin_dist
	fallback_pos.x = clampf(fallback_pos.x, bounds.position.x, bounds.end.x)
	fallback_pos.y = clampf(fallback_pos.y, bounds.position.y, bounds.end.y)
	return fallback_pos
