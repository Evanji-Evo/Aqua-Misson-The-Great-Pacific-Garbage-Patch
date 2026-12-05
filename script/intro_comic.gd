extends CanvasLayer

signal intro_finished
signal ending_finished(ending_type: String)

const TEX_DAY := preload("res://asset_n/UI/Intro-1800x1200-half/1 - day.png")
const TEX_SUNSET := preload("res://asset_n/UI/Intro-1800x1200-half/2 - sunset.png")
const TEX_NET := preload("res://asset_n/UI/Intro-1800x1200-half/3 - net.png")
const TEX_TORNADO := preload("res://asset_n/UI/Intro-1800x1200-half/4 - tornado.png")
const TEX_SCARED := preload("res://asset_n/UI/Intro-1800x1200-half/5 - scared.png")
const TEX_AWAKE := preload("res://asset_n/UI/Intro-1800x1200-half/7 - awake.png")
const TEX_SITUATION := preload("res://asset_n/UI/Intro-1800x1200-half/8 - the situation.png")
const TEX_NOTICING := preload("res://asset_n/UI/Intro-1800x1200-half/9 - noticing.png")
const TEX_SWIM := preload("res://asset_n/UI/Intro-1800x1200-half/10 - swim.png")
const TEX_TO_SHIP := preload("res://asset_n/UI/Intro-1800x1200-half/11 - to ship.png")
const TEX_INSIDE := preload("res://asset_n/UI/Intro-1800x1200-half/12 - inside.png")
const TEX_EMPTY := preload("res://asset_n/UI/Intro-1800x1200-half/13 - empty.png")
const TEX_TUTORIAL := preload("res://asset_n/UI/Intro-1800x1200-half/14 - tutorial.png")
const TEX_READY := preload("res://asset_n/UI/Intro-1800x1200-half/15 - ready.png")

const TEX_BAD_1 := preload("res://asset_n/UI/ending/bad/bad1.png")
const TEX_BAD_2 := preload("res://asset_n/UI/ending/bad/bad2.png")

const TEX_GOOD_1 := preload("res://asset_n/UI/ending/good/good1.png")
const TEX_GOOD_2 := preload("res://asset_n/UI/ending/good/good2.png")
const TEX_GOOD_3 := preload("res://asset_n/UI/ending/good/good3.png")

const SFX_TORNADO := preload("res://assets/Sound/tornado_wind.mp3")

const EXIT_FADE_DURATION: float = 0.35

var is_active: bool = false
var is_closing: bool = false
var current_mode: String = "intro"
var sequence_token: int = 0
var active_tweens: Array[Tween] = []
var sfx_player: AudioStreamPlayer = null

@onready var root_control: Control = $Root
@onready var paper_backdrop: ColorRect = $Root/PaperBackdrop
@onready var page_stage: Control = $Root/PageStage
@onready var black_overlay: ColorRect = $Root/BlackOverlay
@onready var skip_hint_label: Label = $Root/SkipHintLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	sfx_player = AudioStreamPlayer.new()
	sfx_player.bus = "Master"
	sfx_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(sfx_player)


func start_intro() -> void:
	current_mode = "intro"
	var my_token := _begin_sequence(Color(0.95, 0.93, 0.87, 1))
	_run_comic_sequence(my_token)


func start_bad_ending() -> void:
	current_mode = "bad"
	var my_token := _begin_sequence(Color(0.11, 0.09, 0.12, 1))
	_run_bad_ending_sequence(my_token)


func start_good_ending() -> void:
	current_mode = "good"
	var my_token := _begin_sequence(Color(0.96, 0.92, 0.84, 1))
	_run_good_ending_sequence(my_token)


func _begin_sequence(backdrop_color: Color) -> int:
	sequence_token += 1
	var my_token := sequence_token

	is_active = true
	is_closing = false
	visible = true

	_kill_active_tweens()
	_clear_page_stage()
	root_control.modulate = Color(1, 1, 1, 1)
	black_overlay.color = Color(0, 0, 0, 1)
	paper_backdrop.color = backdrop_color

	skip_hint_label.modulate = Color(1, 1, 1, 0)
	var hint_tween := _make_tween()
	hint_tween.tween_property(skip_hint_label, "modulate:a", 0.9, 0.5)
	return my_token


func _input(event: InputEvent) -> void:
	if not is_active or is_closing:
		return

	var is_escape := event.is_action_pressed("Mini_menu")
	if not is_escape and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		is_escape = true

	if is_escape:
		get_viewport().set_input_as_handled()
		AudioManager.play_click()
		_finish_intro()


func _run_comic_sequence(my_token: int) -> void:
	# Reveal comic page from black
	var open_tween := _make_tween()
	open_tween.tween_property(black_overlay, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	await open_tween.finished
	if _is_cancelled(my_token):
		return

	# Page 1: Peaceful fishing day -> sunset -> pulling the net
	var page1 := _create_page_container()
	await _reveal_panel(page1, {
		"texture": TEX_DAY,
		"rect": Rect2(0.05, 0.04, 0.50, 0.45),
		"tilt": -0.8,
		"enter": "left",
		"zoom_from": 1.0,
		"zoom_to": 1.03,
		"hold": 1.65,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _reveal_panel(page1, {
		"texture": TEX_SUNSET,
		"rect": Rect2(0.05, 0.51, 0.50, 0.45),
		"tilt": 0.7,
		"enter": "left",
		"zoom_from": 1.0,
		"zoom_to": 1.03,
		"hold": 1.65,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _reveal_panel(page1, {
		"texture": TEX_NET,
		"rect": Rect2(0.56, 0.04, 0.39, 0.92),
		"tilt": 0.9,
		"enter": "right",
		"zoom_from": 1.0,
		"zoom_to": 1.03,
		"hold": 1.8,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _turn_page(page1, 0.35, my_token)
	if _is_cancelled(my_token):
		return

	# Page 2: The tornado strikes!
	var page2 := _create_page_container()
	await _reveal_panel(page2, {
		"texture": TEX_TORNADO,
		"rect": Rect2(0.03, 0.05, 0.52, 0.66),
		"tilt": -1.4,
		"enter": "slam",
		"shake": 14.0,
		"zoom_from": 1.0,
		"zoom_to": 1.05,
		"hold": 2.0,
		"sfx": "tornado",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _reveal_panel(page2, {
		"texture": TEX_SCARED,
		"rect": Rect2(0.47, 0.29, 0.50, 0.65),
		"tilt": 1.8,
		"enter": "slam",
		"shake": 11.0,
		"zoom_from": 1.0,
		"zoom_to": 1.04,
		"hold": 1.65,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	# Timeskip beat (cut to black like panel 6 - timeskip.png)
	var black_in := _make_tween()
	black_in.tween_property(black_overlay, "color:a", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
	if sfx_player and sfx_player.playing:
		black_in.parallel().tween_property(sfx_player, "volume_db", -30.0, 0.35)
	await black_in.finished
	if _is_cancelled(my_token):
		return

	if sfx_player:
		sfx_player.stop()
		sfx_player.volume_db = 0.0
	page2.queue_free()

	await _wait_seconds(1.0, my_token)
	if _is_cancelled(my_token):
		return

	# Page 3: Waking up in the Great Pacific Garbage Patch
	var page3 := _create_page_container()
	var black_out := _make_tween()
	black_out.tween_property(black_overlay, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	await black_out.finished
	if _is_cancelled(my_token):
		return

	await _reveal_panel(page3, {
		"texture": TEX_AWAKE,
		"rect": Rect2(0.05, 0.04, 0.39, 0.92),
		"tilt": -0.7,
		"enter": "bottom",
		"zoom_from": 1.0,
		"zoom_to": 1.03,
		"hold": 1.75,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _reveal_panel(page3, {
		"texture": TEX_SITUATION,
		"rect": Rect2(0.45, 0.04, 0.50, 0.45),
		"tilt": 0.5,
		"enter": "right",
		"zoom_from": 1.04,
		"zoom_to": 1.0,
		"hold": 2.1,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _reveal_panel(page3, {
		"texture": TEX_NOTICING,
		"rect": Rect2(0.45, 0.51, 0.50, 0.45),
		"tilt": -1.0,
		"enter": "pop",
		"shake": 6.0,
		"zoom_from": 1.0,
		"zoom_to": 1.03,
		"hold": 1.65,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _turn_page(page3, 0.35, my_token)
	if _is_cancelled(my_token):
		return

	# Page 4: Swimming to and climbing onto the abandoned ship
	var page4 := _create_page_container()
	await _reveal_panel(page4, {
		"texture": TEX_SWIM,
		"rect": Rect2(0.03, 0.06, 0.50, 0.65),
		"tilt": -0.9,
		"enter": "left",
		"zoom_from": 1.0,
		"zoom_to": 1.04,
		"hold": 1.85,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _reveal_panel(page4, {
		"texture": TEX_TO_SHIP,
		"rect": Rect2(0.47, 0.29, 0.50, 0.65),
		"tilt": 1.1,
		"enter": "bottom",
		"zoom_from": 1.0,
		"zoom_to": 1.03,
		"hold": 1.9,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _turn_page(page4, 0.35, my_token)
	if _is_cancelled(my_token):
		return

	# Page 5: Inside the cabin -> fuel is empty!
	var page5 := _create_page_container()
	await _reveal_panel(page5, {
		"texture": TEX_INSIDE,
		"rect": Rect2(0.04, 0.05, 0.37, 0.90),
		"tilt": -0.6,
		"enter": "top",
		"zoom_from": 1.0,
		"zoom_to": 1.03,
		"hold": 1.85,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _reveal_panel(page5, {
		"texture": TEX_EMPTY,
		"rect": Rect2(0.41, 0.14, 0.56, 0.72),
		"tilt": 1.4,
		"enter": "slam",
		"shake": 10.0,
		"zoom_from": 1.0,
		"zoom_to": 1.02,
		"hold": 2.0,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _turn_page(page5, 0.35, my_token)
	if _is_cancelled(my_token):
		return

	# Page 6: Trash to Fuel manual -> lightbulb moment!
	var page6 := _create_page_container()
	await _reveal_panel(page6, {
		"texture": TEX_TUTORIAL,
		"rect": Rect2(0.03, 0.06, 0.54, 0.68),
		"tilt": -0.8,
		"enter": "left",
		"zoom_from": 1.0,
		"zoom_to": 1.0,
		"hold": 2.9,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _reveal_panel(page6, {
		"texture": TEX_READY,
		"rect": Rect2(0.49, 0.30, 0.48, 0.64),
		"tilt": 1.4,
		"enter": "pop",
		"zoom_from": 1.0,
		"zoom_to": 1.03,
		"hold": 1.9,
		"sfx": "success",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _wait_seconds(0.35, my_token)
	if _is_cancelled(my_token):
		return

	_finish_intro()


func _create_page_container() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_stage.add_child(page)
	return page


func _reveal_panel(page: Control, cfg: Dictionary, my_token: int) -> void:
	var norm_rect: Rect2 = cfg["rect"]
	var stage_size := page_stage.size
	if stage_size.x <= 0.0 or stage_size.y <= 0.0:
		stage_size = get_viewport().get_visible_rect().size

	var slot_pos := Vector2(norm_rect.position.x * stage_size.x, norm_rect.position.y * stage_size.y)
	var slot_size := Vector2(norm_rect.size.x * stage_size.x, norm_rect.size.y * stage_size.y)

	# Fit the comic frame to the texture's exact aspect ratio inside the slot so nothing is ever cropped
	var border_thickness := 7.0
	var tex: Texture2D = cfg["texture"]
	var tex_size := tex.get_size() if tex else Vector2(1800.0, 1200.0)
	var tex_aspect := tex_size.x / maxf(tex_size.y, 1.0)
	var max_inner := Vector2(
		maxf(slot_size.x - border_thickness * 2.0, 1.0),
		maxf(slot_size.y - border_thickness * 2.0, 1.0)
	)
	var inner_size := max_inner
	if max_inner.x / max_inner.y > tex_aspect:
		inner_size.x = max_inner.y * tex_aspect
	else:
		inner_size.y = max_inner.x / tex_aspect

	var panel_size := inner_size + Vector2(border_thickness * 2.0, border_thickness * 2.0)
	var panel_pos := slot_pos + (slot_size - panel_size) * 0.5

	# Outer holder for comic rotation, drop shadow, and entrance animation
	var holder := Control.new()
	holder.position = panel_pos
	holder.size = panel_size
	holder.pivot_offset = panel_size * 0.5
	holder.rotation_degrees = float(cfg.get("tilt", 0.0))
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Comic drop shadow
	var shadow := ColorRect.new()
	shadow.color = Color(0.0, 0.0, 0.0, 0.38)
	shadow.position = Vector2(10.0, 12.0)
	shadow.size = panel_size
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(shadow)

	# Crisp black comic ink border
	var border := ColorRect.new()
	border.color = Color(0.06, 0.06, 0.08, 1.0)
	border.size = panel_size
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(border)

	# Clipped inner viewport for subtle Ken Burns motion
	var clip_box := Control.new()
	clip_box.position = Vector2(border_thickness, border_thickness)
	clip_box.size = inner_size
	clip_box.clip_contents = true
	clip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(clip_box)

	var tex_rect := TextureRect.new()
	tex_rect.texture = tex
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.size = clip_box.size
	tex_rect.pivot_offset = clip_box.size * 0.5
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_box.add_child(tex_rect)

	var zoom_from: float = float(cfg.get("zoom_from", 1.0))
	var zoom_to: float = float(cfg.get("zoom_to", 1.07))
	tex_rect.scale = Vector2(zoom_from, zoom_from)

	# Entrance starting state
	var enter_style: String = String(cfg.get("enter", "pop"))
	holder.modulate = Color(1, 1, 1, 0)
	match enter_style:
		"left":
			holder.position = panel_pos + Vector2(-110.0, 0.0)
			holder.scale = Vector2(0.92, 0.92)
		"right":
			holder.position = panel_pos + Vector2(110.0, 0.0)
			holder.scale = Vector2(0.92, 0.92)
		"top":
			holder.position = panel_pos + Vector2(0.0, -90.0)
			holder.scale = Vector2(0.92, 0.92)
		"bottom":
			holder.position = panel_pos + Vector2(0.0, 90.0)
			holder.scale = Vector2(0.92, 0.92)
		"slam":
			holder.scale = Vector2(1.26, 1.26)
		_:
			holder.scale = Vector2(0.72, 0.72)

	page.add_child(holder)

	# Trigger SFX
	_play_panel_sfx(String(cfg.get("sfx", "")))

	# Entrance tween
	var enter_duration := 0.24 if enter_style == "slam" else 0.34
	var enter_trans := Tween.TRANS_QUINT if enter_style == "slam" else Tween.TRANS_BACK
	var enter_tween := _make_tween()
	enter_tween.set_parallel(true)
	enter_tween.tween_property(holder, "modulate:a", 1.0, 0.16)
	enter_tween.tween_property(holder, "position", panel_pos, enter_duration).set_trans(enter_trans).set_ease(Tween.EASE_OUT)
	enter_tween.tween_property(holder, "scale", Vector2.ONE, enter_duration).set_trans(enter_trans).set_ease(Tween.EASE_OUT)

	# Continuous Ken Burns motion while panel stays on page
	var hold_duration: float = float(cfg.get("hold", 1.8))
	var ken_burns := _make_tween()
	ken_burns.tween_property(tex_rect, "scale", Vector2(zoom_to, zoom_to), hold_duration + 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	await enter_tween.finished
	if _is_cancelled(my_token):
		return

	# Optional comic impact shake
	var shake_strength: float = float(cfg.get("shake", 0.0))
	if shake_strength > 0.0:
		var shake_tween := _make_tween()
		for i in range(6):
			var decay := 1.0 - float(i) / 6.0
			var offset := Vector2(
				randf_range(-shake_strength, shake_strength) * decay,
				randf_range(-shake_strength, shake_strength) * decay
			)
			shake_tween.tween_property(holder, "position", panel_pos + offset, 0.04)
		shake_tween.tween_property(holder, "position", panel_pos, 0.04)

	await _wait_seconds(hold_duration, my_token)


func _turn_page(page: Control, pause_before_turn: float, my_token: int) -> void:
	if pause_before_turn > 0.0:
		await _wait_seconds(pause_before_turn, my_token)
		if _is_cancelled(my_token):
			return

	var stage_width := page_stage.size.x
	if stage_width <= 0.0:
		stage_width = get_viewport().get_visible_rect().size.x

	var turn_tween := _make_tween()
	turn_tween.set_parallel(true)
	turn_tween.tween_property(page, "position:x", -stage_width * 0.22, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	turn_tween.tween_property(page, "modulate:a", 0.0, 0.30).set_trans(Tween.TRANS_SINE)
	await turn_tween.finished
	if is_instance_valid(page):
		page.queue_free()


func _play_panel_sfx(sfx_name: String) -> void:
	match sfx_name:
		"pluck":
			AudioManager.play_pluck()
		"success":
			AudioManager.play_success()
		"tornado":
			if sfx_player:
				sfx_player.stream = SFX_TORNADO
				sfx_player.volume_db = -6.0
				sfx_player.play()


func _wait_seconds(duration: float, my_token: int) -> void:
	if duration <= 0.0 or _is_cancelled(my_token):
		return
	await get_tree().create_timer(duration, true).timeout


func _is_cancelled(my_token: int) -> bool:
	return is_closing or not is_active or sequence_token != my_token


func _make_tween() -> Tween:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	active_tweens.append(tw)
	return tw


func _kill_active_tweens() -> void:
	for tw in active_tweens:
		if tw and tw.is_running():
			tw.kill()
	active_tweens.clear()


func _clear_page_stage() -> void:
	for child in page_stage.get_children():
		child.queue_free()


func _run_bad_ending_sequence(my_token: int) -> void:
	var open_tween := _make_tween()
	open_tween.tween_property(black_overlay, "color:a", 0.0, 0.4).set_trans(Tween.TRANS_SINE)
	await open_tween.finished
	if _is_cancelled(my_token):
		return

	var page := _create_page_container()
	await _reveal_panel(page, {
		"texture": TEX_BAD_1,
		"rect": Rect2(0.04, 0.06, 0.50, 0.66),
		"tilt": -1.2,
		"enter": "slam",
		"shake": 10.0,
		"zoom_from": 1.0,
		"zoom_to": 1.03,
		"hold": 2.0,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _reveal_panel(page, {
		"texture": TEX_BAD_2,
		"rect": Rect2(0.46, 0.28, 0.50, 0.66),
		"tilt": 1.1,
		"enter": "right",
		"zoom_from": 1.0,
		"zoom_to": 1.04,
		"hold": 2.6,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _wait_seconds(0.35, my_token)
	if _is_cancelled(my_token):
		return

	_finish_intro()


func _run_good_ending_sequence(my_token: int) -> void:
	var open_tween := _make_tween()
	open_tween.tween_property(black_overlay, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	await open_tween.finished
	if _is_cancelled(my_token):
		return

	# Page 1: Sailing home to the island -> villagers spotting the ship!
	var page1 := _create_page_container()
	await _reveal_panel(page1, {
		"texture": TEX_GOOD_1,
		"rect": Rect2(0.04, 0.06, 0.50, 0.65),
		"tilt": -0.9,
		"enter": "left",
		"zoom_from": 1.0,
		"zoom_to": 1.04,
		"hold": 2.1,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _reveal_panel(page1, {
		"texture": TEX_GOOD_2,
		"rect": Rect2(0.46, 0.29, 0.50, 0.65),
		"tilt": 1.2,
		"enter": "pop",
		"shake": 7.0,
		"zoom_from": 1.0,
		"zoom_to": 1.03,
		"hold": 2.2,
		"sfx": "pluck",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _turn_page(page1, 0.4, my_token)
	if _is_cancelled(my_token):
		return

	# Page 2: Big celebratory finale panel!
	var page2 := _create_page_container()
	await _reveal_panel(page2, {
		"texture": TEX_GOOD_3,
		"rect": Rect2(0.10, 0.06, 0.80, 0.88),
		"tilt": 0.0,
		"enter": "pop",
		"zoom_from": 1.0,
		"zoom_to": 1.04,
		"hold": 3.0,
		"sfx": "success",
	}, my_token)
	if _is_cancelled(my_token):
		return

	await _wait_seconds(0.4, my_token)
	if _is_cancelled(my_token):
		return

	_finish_intro()


func _finish_intro() -> void:
	if is_closing:
		return
	is_closing = true
	is_active = false
	sequence_token += 1
	var finished_mode := current_mode

	_kill_active_tweens()
	if sfx_player and sfx_player.playing:
		sfx_player.stop()
		sfx_player.volume_db = 0.0

	var exit_tween := create_tween()
	exit_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	exit_tween.tween_property(root_control, "modulate:a", 0.0, EXIT_FADE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await exit_tween.finished

	_clear_page_stage()
	visible = false
	if finished_mode == "intro":
		emit_signal("intro_finished")
	else:
		emit_signal("ending_finished", finished_mode)
