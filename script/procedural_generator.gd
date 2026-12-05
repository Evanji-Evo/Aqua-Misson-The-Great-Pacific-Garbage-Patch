class_name ProceduralGenerator
extends Node2D

## Perlin-noise procedural generator for all 10 stages.
## Uses the new oceanTilemap and wasteTilemap in res://asset_n/tilemap/,
## spawns all 6 trash variants, and scales map size, wall density, trash goals,
## and Whirlpool / Tornado / Kraken threats across stages 1..10.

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
@export var base_arena_half_size: Vector2 = Vector2(1800.0, 1200.0)
@export var arena_growth_per_stage: Vector2 = Vector2(380.0, 260.0)
@export var min_player_safe_radius: float = 540.0
@export var min_trash_spacing: float = 240.0

@export_group("Perlin Noise")
@export var wall_noise_frequency: float = 0.00082
@export var detail_noise_frequency: float = 0.0014
@export var ocean_noise_frequency: float = 0.0011

@export_group("Gameplay & Hazards")
@export var spawn_hazards: bool = true
@export var hidden_trash_start_stage: int = 3

var bounds_container: Node2D
var obstacles_container: Node2D
var trash_container: Node2D
var hazards_container: Node2D

# Each entry is Vector3(world_x, world_y, clearance_radius) for generated waste walls
var placed_wall_circles: Array[Vector3] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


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
	placed_wall_circles.clear()
	for container in [bounds_container, obstacles_container, trash_container, hazards_container]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()


func generate_stage(
	stage_number: int,
	player: CharacterBody2D,
	ocean_tilemap: TileMapLayer = null,
	waste_tilemap: Node2D = null
) -> Dictionary:
	clear_stage()
	rng.randomize()

	var clamped_stage := clampi(stage_number, 1, Global.MAX_STAGES)
	var stage_index := clamped_stage - 1
	var half_size := base_arena_half_size + arena_growth_per_stage * float(stage_index)
	var arena_rect := Rect2(-half_size, half_size * 2.0)
	var player_spawn := Vector2.ZERO

	var base_seed := rng.randi()

	if ocean_tilemap:
		_generate_ocean_floor(ocean_tilemap, arena_rect, base_seed)

	_generate_boundaries(arena_rect, player)

	if waste_tilemap:
		_generate_waste_walls(waste_tilemap, clamped_stage, arena_rect, player_spawn, base_seed + 101)

	if player and player.has_method("reset_for_stage"):
		player.reset_for_stage(player_spawn)

	var trash_goal := _generate_trash(clamped_stage, arena_rect, player_spawn)
	_generate_hazards(clamped_stage, arena_rect, player_spawn)

	return {
		"stage": clamped_stage,
		"trash_goal": trash_goal,
		"arena_rect": arena_rect,
		"player_spawn": player_spawn,
	}


func _make_perlin_noise(noise_seed: int, frequency: float, octaves: int = 3) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.seed = noise_seed
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.fractal_lacunarity = 2.0
	noise.fractal_gain = 0.5
	return noise


func _generate_ocean_floor(tilemap: TileMapLayer, arena_rect: Rect2, noise_seed: int) -> void:
	tilemap.clear()

	# Base ocean water layer (1024x512 single tile at source 0, atlas 0:0)
	var tile_size := Vector2(1024.0, 512.0)
	if tilemap.tile_set:
		tile_size = Vector2(tilemap.tile_set.tile_size)

	var margin_tiles := 3
	var min_x := floori(arena_rect.position.x / tile_size.x) - margin_tiles
	var max_x := ceili(arena_rect.end.x / tile_size.x) + margin_tiles
	var min_y := floori(arena_rect.position.y / tile_size.y) - margin_tiles
	var max_y := ceili(arena_rect.end.y / tile_size.y) + margin_tiles

	for tx in range(min_x, max_x + 1):
		for ty in range(min_y, max_y + 1):
			tilemap.set_cell(Vector2i(tx, ty), 0, Vector2i(0, 0))

	# Perlin noise animated ocean detail child layers in asset_n/tilemap/oceanTilemap.tscn
	var ocean_noise := _make_perlin_noise(noise_seed, ocean_noise_frequency, 3)
	var detail_noise := _make_perlin_noise(noise_seed + 37, ocean_noise_frequency * 1.6, 2)

	var ripple_layer := tilemap.get_node_or_null("RippleLayer") as TileMapLayer
	var tiny_wave_layer := tilemap.get_node_or_null("tinyWave") as TileMapLayer
	var water_move_layer := tilemap.get_node_or_null("waterMove") as TileMapLayer

	_fill_ocean_detail_layer(ripple_layer, arena_rect, ocean_noise, 0.34, 0.72, 2)
	_fill_ocean_detail_layer(tiny_wave_layer, arena_rect, detail_noise, 0.28, 0.85, 2)
	_fill_ocean_detail_layer(water_move_layer, arena_rect, ocean_noise, -0.75, -0.32, 2)


func _fill_ocean_detail_layer(
	layer: TileMapLayer,
	arena_rect: Rect2,
	noise: FastNoiseLite,
	min_val: float,
	max_val: float,
	stride: int
) -> void:
	if layer == null or layer.tile_set == null:
		return
	layer.clear()

	var tsize := Vector2(layer.tile_set.tile_size)
	if tsize.x <= 0.0 or tsize.y <= 0.0:
		return

	var min_x := floori(arena_rect.position.x / tsize.x)
	var max_x := ceili(arena_rect.end.x / tsize.x)
	var min_y := floori(arena_rect.position.y / tsize.y)
	var max_y := ceili(arena_rect.end.y / tsize.y)

	for tx in range(min_x, max_x + 1, maxi(stride, 1)):
		for ty in range(min_y, max_y + 1, maxi(stride, 1)):
			var world_pos := Vector2((float(tx) + 0.5) * tsize.x, (float(ty) + 0.5) * tsize.y)
			var n := noise.get_noise_2d(world_pos.x, world_pos.y)
			if n >= min_val and n <= max_val:
				layer.set_cell(Vector2i(tx, ty), 0, Vector2i(0, 0))


func _generate_waste_walls(
	waste_root: Node2D,
	stage_number: int,
	arena_rect: Rect2,
	player_spawn: Vector2,
	noise_seed: int
) -> void:
	# Clear all TileMapLayer children of WasteTilemap
	for child in waste_root.get_children():
		if child is TileMapLayer:
			(child as TileMapLayer).clear()

	var pile1 := waste_root.get_node_or_null("TrashPile1") as TileMapLayer
	var pile2 := waste_root.get_node_or_null("TrashPile2") as TileMapLayer
	var seaweed := waste_root.get_node_or_null("SeaWeedPile") as TileMapLayer
	var nets := waste_root.get_node_or_null("TangledNetsPile") as TileMapLayer
	var coral := waste_root.get_node_or_null("Coral") as TileMapLayer
	var sharp_stone := waste_root.get_node_or_null("SharpStonePile") as TileMapLayer
	var shadow_layer := waste_root.get_node_or_null("ShadowAnimation") as TileMapLayer

	# ShadowAnimation is the first child of WasteTilemap (after TileMapOcean, before obstacle layers),
	# so z_index = 0 renders it ABOVE the ocean water and BEHIND SeaWeedPile/TangledNetsPile/Coral/SharpStonePile.
	if shadow_layer:
		shadow_layer.z_index = 0

	var wall_noise := _make_perlin_noise(noise_seed, wall_noise_frequency * 1.15, 3)
	var type_noise := _make_perlin_noise(noise_seed + 211, detail_noise_frequency * 1.1, 2)
	var jitter_noise := _make_perlin_noise(noise_seed + 409, 0.0045, 2)

	# Difficulty scaling: higher stages create denser organic walls & tighter channels
	var stage_t := float(stage_number - 1) / float(maxi(Global.MAX_STAGES - 1, 1))
	var wall_threshold := lerpf(0.24, 0.11, stage_t)
	var interior_bounds := arena_rect.grow(-240.0)

	# All WasteTilemap layers now use a fine 128x128 grid so tiles can be placed freely
	# without rigid 300/500px blocky alignment.
	var cell_size := 128.0
	var min_gx := floori(interior_bounds.position.x / cell_size)
	var max_gx := ceili(interior_bounds.end.x / cell_size) - 1
	var min_gy := floori(interior_bounds.position.y / cell_size)
	var max_gy := ceili(interior_bounds.end.y / cell_size) - 1

	# Collect candidate cells where Perlin noise exceeds the wall threshold, then place
	# with organic spacing so formations look natural and non-rigid.
	for gx in range(min_gx, max_gx + 1, 2):
		for gy in range(min_gy, max_gy + 1, 2):
			# Per-cell organic 128px offset (-1, 0, or +1 cell) breaks up grid rigidity
			var jx := int(round(jitter_noise.get_noise_2d(float(gx) * 37.0, float(gy) * 19.0)))
			var jy := int(round(jitter_noise.get_noise_2d(float(gx) * 19.0 + 500.0, float(gy) * 37.0 - 300.0)))
			var cell := Vector2i(clampi(gx + jx, min_gx, max_gx), clampi(gy + jy, min_gy, max_gy))
			var world_center := Vector2((float(cell.x) + 0.5) * cell_size, (float(cell.y) + 0.5) * cell_size)

			if not interior_bounds.has_point(world_center):
				continue
			if world_center.distance_to(player_spawn) < min_player_safe_radius:
				continue

			var n := wall_noise.get_noise_2d(world_center.x, world_center.y)
			if n <= wall_threshold:
				continue

			var t := type_noise.get_noise_2d(world_center.x, world_center.y)
			var is_large_obstacle := n > wall_threshold + 0.10 or t > 0.05

			if is_large_obstacle:
				# 500x500 sprite half-size is 250px -> require full non-overlapping clearance (265px)
				var large_radius := 265.0
				if not _is_clear_of_walls(world_center, large_radius):
					continue

				var placed_static := false
				var shadow_source := 1 # default shadow-large
				if t < -0.25 and sharp_stone:
					var stone_x := absi(cell.x * 3 + cell.y * 5) % 3
					sharp_stone.set_cell(cell, 0, Vector2i(stone_x, 0))
					shadow_source = 0 if stone_x == 2 else 1
					placed_static = true
				elif t < 0.05 and coral:
					var coral_x := absi(cell.x + cell.y) % 2
					coral.set_cell(cell, 0, Vector2i(coral_x, 0))
					shadow_source = 0 if coral_x == 0 else 1
					placed_static = true
				elif t < 0.32 and nets:
					var net_x := absi(cell.x + cell.y) % 2
					nets.set_cell(cell, 0, Vector2i(net_x, 0))
					shadow_source = 2 # shadow-medium
					placed_static = true
				elif seaweed:
					var weed_x := absi(cell.x * 5 + cell.y * 3) % 3
					seaweed.set_cell(cell, 0, Vector2i(weed_x, 0))
					shadow_source = 2 if weed_x == 2 else 3 # shadow-narrow for tall seaweed
					placed_static = true

				# Pair the matching animated water shadow directly behind SeaWeedPile, TangledNetsPile, Coral, and SharpStonePile ONLY
				if placed_static and shadow_layer:
					shadow_layer.set_cell(cell, shadow_source, Vector2i(0, 0))

				if placed_static:
					placed_wall_circles.append(Vector3(world_center.x, world_center.y, large_radius))
			else:
				# 300x300 sprite half-size is 150px -> require full non-overlapping clearance (170px)
				var small_radius := 170.0
				if not _is_clear_of_walls(world_center, small_radius):
					continue

				if t >= 0.0 and pile1:
					pile1.set_cell(cell, 0, Vector2i(0, 0))
					placed_wall_circles.append(Vector3(world_center.x, world_center.y, small_radius))
				elif pile2:
					pile2.set_cell(cell, 0, Vector2i(0, 0))
					placed_wall_circles.append(Vector3(world_center.x, world_center.y, small_radius))


func _generate_boundaries(arena_rect: Rect2, player: CharacterBody2D) -> void:
	# Invisible solid boundary walls inset slightly inside arena_rect so the ship
	# can never sail out of bounds and the camera never reveals out-of-bounds space.
	var border_body := StaticBody2D.new()
	border_body.name = "ArenaBorder"
	border_body.collision_layer = 1
	border_body.collision_mask = 1
	bounds_container.add_child(border_body)

	var ship_inset := 80.0
	var playable := arena_rect.grow(-ship_inset)
	var wall_thickness := 600.0
	var half_thick := wall_thickness * 0.5
	var w := playable.size.x + wall_thickness * 2.0
	var h := playable.size.y + wall_thickness * 2.0
	var cx := playable.position.x + playable.size.x * 0.5
	var cy := playable.position.y + playable.size.y * 0.5

	var walls := [
		{"pos": Vector2(cx, playable.position.y - half_thick), "size": Vector2(w, wall_thickness)},
		{"pos": Vector2(cx, playable.end.y + half_thick), "size": Vector2(w, wall_thickness)},
		{"pos": Vector2(playable.position.x - half_thick, cy), "size": Vector2(wall_thickness, h)},
		{"pos": Vector2(playable.end.x + half_thick, cy), "size": Vector2(wall_thickness, h)},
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
			cam.limit_smoothed = false
			cam.limit_left = int(arena_rect.position.x)
			cam.limit_top = int(arena_rect.position.y)
			cam.limit_right = int(arena_rect.end.x)
			cam.limit_bottom = int(arena_rect.end.y)


func _generate_trash(stage_number: int, arena_rect: Rect2, player_spawn: Vector2) -> int:
	var trash_count := Global.get_stage_trash_goal(stage_number)
	if trash_scenes.is_empty():
		push_warning("ProceduralGenerator: No trash_scenes configured!")
		return 0

	var spawn_bounds := arena_rect.grow(-340.0)
	var placed_positions: Array[Vector2] = []
	var hidden_quota := 0
	if Global.sonar_unlocked and stage_number >= hidden_trash_start_stage:
		hidden_quota = clampi(int(round(float(trash_count) * (0.20 + float(stage_number - hidden_trash_start_stage) * 0.025))), 1, trash_count / 2)

	# Build a shuffled bag of all 6 trash scenes so every variant appears evenly
	var variant_indices: Array[int] = []
	while variant_indices.size() < trash_count:
		var bag: Array[int] = []
		for idx in range(trash_scenes.size()):
			bag.append(idx)
		for idx in range(bag.size() - 1, 0, -1):
			var swap_idx := rng.randi_range(0, idx)
			var tmp := bag[idx]
			bag[idx] = bag[swap_idx]
			bag[swap_idx] = tmp
		variant_indices.append_array(bag)

	for i in range(trash_count):
		var pos := _pick_valid_position(
			spawn_bounds,
			player_spawn,
			min_player_safe_radius * 0.72,
			placed_positions,
			min_trash_spacing,
			120.0
		)
		placed_positions.append(pos)

		var scene := trash_scenes[variant_indices[i]]
		var trash_node := scene.instantiate()
		trash_node.name = "Trash%d" % (i + 1)
		trash_node.position = pos
		if i < hidden_quota and "is_hidden_trash" in trash_node:
			trash_node.is_hidden_trash = true
		trash_container.add_child(trash_node)

	return trash_count


func _generate_hazards(stage_number: int, arena_rect: Rect2, player_spawn: Vector2) -> void:
	if not spawn_hazards:
		return

	var spawn_bounds := arena_rect.grow(-420.0)
	var placed_hazards: Array[Vector2] = []
	var stage_index := float(stage_number - 1)

	# 1) Whirlpools: active from Stage 1 (1 -> 7 across 10 stages)
	if whirlpool_scene:
		var whirlpool_count := clampi(1 + int(floor(stage_index * 0.7)), 1, 7)
		for i in range(whirlpool_count):
			var pos := _pick_valid_position(spawn_bounds, player_spawn, 620.0, placed_hazards, 560.0, 200.0)
			placed_hazards.append(pos)
			var whirlpool := whirlpool_scene.instantiate()
			whirlpool.name = "Whirlpool%d" % (i + 1)
			whirlpool.position = pos
			if "outer_knockback_radius" in whirlpool:
				whirlpool.outer_knockback_radius = 190.0 + stage_index * 12.0
			if "damage_per_second" in whirlpool:
				whirlpool.damage_per_second = 6.0 + stage_index * 1.2
			hazards_container.add_child(whirlpool)

	# 2) Tornadoes: spawn BEFORE Krakens so Krakens discover them in _ready() (Stage 2+: 1 -> 6)
	if tornado_scene and stage_number >= 2:
		var tornado_count := clampi(stage_number - 1, 1, 6)
		for i in range(tornado_count):
			var pos := _pick_valid_position(spawn_bounds, player_spawn, 700.0, placed_hazards, 580.0, 180.0)
			placed_hazards.append(pos)
			var tornado := tornado_scene.instantiate()
			tornado.name = "Tornado%d" % (i + 1)
			tornado.position = pos
			if "base_speed" in tornado:
				tornado.base_speed = 35.0 + stage_index * 6.0
			if "speed_variation" in tornado:
				tornado.speed_variation = 180.0 + stage_index * 14.0
			if "damage_per_second" in tornado:
				tornado.damage_per_second = 10.0 + stage_index * 1.5
			hazards_container.add_child(tornado)

	# 3) Krakens: Stage 3+ escalating from 1 up to 4 on Stage 10, faster & wider detection each stage
	if kraken_scene and stage_number >= 3:
		var kraken_count := 1
		if stage_number >= 10:
			kraken_count = 4
		elif stage_number >= 8:
			kraken_count = 3
		elif stage_number >= 6:
			kraken_count = 2

		for i in range(kraken_count):
			var pos := _pick_valid_position(spawn_bounds, player_spawn, 860.0, placed_hazards, 720.0, 220.0)
			placed_hazards.append(pos)
			var kraken := kraken_scene.instantiate()
			kraken.name = "Kraken%d" % (i + 1)
			kraken.position = pos
			if "detection_radius" in kraken:
				kraken.detection_radius = 300.0 + stage_index * 22.0
			if "chase_speed" in kraken:
				kraken.chase_speed = 145.0 + stage_index * 9.0
			if "lurk_speed" in kraken:
				kraken.lurk_speed = 52.0 + stage_index * 4.0
			hazards_container.add_child(kraken)


func _is_clear_of_walls(world_pos: Vector2, extra_radius: float) -> bool:
	for wall in placed_wall_circles:
		var dx := world_pos.x - wall.x
		var dy := world_pos.y - wall.y
		var min_dist := wall.z + extra_radius
		if dx * dx + dy * dy < min_dist * min_dist:
			return false
	return true


func _pick_valid_position(
	bounds: Rect2,
	avoid_origin: Vector2,
	min_origin_dist: float,
	existing_positions: Array[Vector2],
	min_spacing: float,
	wall_clearance: float = 120.0
) -> Vector2:
	var best_pos := bounds.get_center()
	var best_score := -1.0

	for _attempt in range(60):
		var candidate := Vector2(
			rng.randf_range(bounds.position.x, bounds.end.x),
			rng.randf_range(bounds.position.y, bounds.end.y)
		)
		var origin_dist := candidate.distance_to(avoid_origin)
		if origin_dist < min_origin_dist:
			continue

		if not _is_clear_of_walls(candidate, wall_clearance):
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

	# Fallback along safe ring around player_spawn (guaranteed clear of walls)
	for _retry in range(24):
		var fallback_angle := rng.randf() * TAU
		var fallback_dist := rng.randf_range(min_origin_dist, min_origin_dist + 180.0)
		var fallback_pos := avoid_origin + Vector2(cos(fallback_angle), sin(fallback_angle)) * fallback_dist
		fallback_pos.x = clampf(fallback_pos.x, bounds.position.x, bounds.end.x)
		fallback_pos.y = clampf(fallback_pos.y, bounds.position.y, bounds.end.y)
		if _is_clear_of_walls(fallback_pos, wall_clearance * 0.5):
			return fallback_pos

	return avoid_origin + Vector2(min_origin_dist, 0.0)
