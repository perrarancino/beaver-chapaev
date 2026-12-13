extends Node3D

const Beaver := preload("res://beaver.gd")
const Run := preload("res://checker_run.gd")
const Scoring := preload("res://checker_scoring.gd")
const RunMap := preload("res://checker_map.gd")
const DefeatScreen := preload("res://defeat_screen.gd")
const MatchHud := preload("res://checker_match_hud.gd")
const ShotPlanner := preload("res://checker_shot_planner.gd")
const Trajectory := preload("res://checker_trajectory.gd")
const Profile := preload("res://checker_profile.gd")
const CheckerSettings := preload("res://checker_settings.gd")
const Presentation := preload("res://checker_presentation.gd")
const Props := preload("res://checker_props.gd")
const BEAVER_SCENE := preload("res://beaver_opponent.tscn")
const BURNING_WINDOW_SHADER := preload("res://assets/izba/burning_window.gdshader")
const Rails := preload("res://edge_rails.gd")
const BoardZones := preload("res://board_zones.gd")
const Fairy := preload("res://assets/lilith/lilith.gd")
const LIGHT_PIECE := preload("res://piece_light.tscn")
const DARK_PIECE := preload("res://piece_dark.tscn")
const CheckerStrikeEffects := preload("res://assets/FX/checker_strike_effects.gd")
const CheckerTrails := preload("res://assets/FX/checker_trails.gd")
const CheckerBlast := preload("res://assets/FX/checker_blast.gd")
const STICKY_SLIME_SHADER := preload("res://assets/FX/checker_sticky_slime.gdshader")
const SNIPER_LASER_SHADER := preload("res://assets/FX/checker_sniper_laser.gdshader")
const FOREST_INTRO_SCENE_PATH := "res://forest_intro.tscn"
const Soundtrack := preload("res://soundtrack.gd")
const TABLE_TOP := 0.003
const BLINK_MATERIAL := preload("res://blink_eye_material.tres")
const BOARD_TOP := TABLE_TOP
const TABLE_RADIUS := Rails.TABLE_RADIUS
const FLOOR_Y := -2.1
const ROOM_FLOOR := Rect2(-7.50, -9.30, 14.98, 16.72)
const PIECE_Y := 0.077
const TURN_REST_TIME := 0.083
const CAMERA_SCROLL_STEP := 0.125
const CAMERA_SCROLL_SPEED := 11.0
const BOARD_ROTATION_SPEED := 0.006
const OPENING_VIEW := 0.27
const TABLE_FOV := 56.0
const REWARD_CASE_SCENE := preload("res://assets/props/reward_case.glb")
const REWARD_CASE_POSITION := Vector3(0.0, TABLE_TOP, -0.35)
const REWARD_CASE_ROTATION := Vector3.ZERO
const REWARD_CASE_SCALE := 1.0
const REWARD_CASE_OPEN_ANGLE := -1.68
const WEB_OPENING_SAMPLES := 2
const PUDDLE_CLEARANCE := 0.58
const PURCHASED_RAIL_SLOTS := [1, 2]
const FORMATION := [
	Vector2(-1.34, 0.52), Vector2(-0.66, 0.62), Vector2(0.0, 0.78),
	Vector2(0.66, 0.62), Vector2(1.34, 0.52),
]
const OPPONENTS := {
	Run.Rival.ORIGINAL: Beaver.Opponent.ORIGINAL, Run.Rival.BLUE: Beaver.Opponent.BLUE,
	Run.Rival.CHEF: Beaver.Opponent.CHEF, Run.Rival.BOSS: Beaver.Opponent.BOSS,
}
const ELITE_ROOM_COLORS := [Color("ff5750"), Color("ff363a"), Color("ff5140"), Color("ed4b66")]
const BOARD_CAMERA_POSITION := Vector3(0.0, 4.35, 4.45)
const FLOAT_HEIGHT := 0.27
const FLOAT_RANGE := Checker.FLOAT_RANGE
const FLOAT_LIFT_SPEED := 1.35
const PIECE_CLEARANCE := 0.008
const SHOT_IMPULSE := 3.0
const DRAG_DEAD_ZONE := 12.0
const MIN_PULL_STRENGTH := 0.4
const MAX_PULL_STRENGTH := 2.8
const NOSE_HIT_RADII := Vector2(0.38, 0.23)
var pieces: Array[Checker] = []
var run := Run.new()
var scoring := Scoring.new()
var run_map := RunMap.new()
var profile := Profile.new()
var presentation := Presentation.new()
var map_tooltip: PanelContainer
var map_tooltip_title: Label
var map_tooltip_detail: Label
var relic_banner: PanelContainer
var relic_banner_label: Label


var shot_knockouts: Array[bool] = [false, false]
var contacts: Array[Array] = []
var links: Array[Dictionary] = []
var lightning: Array[Dictionary] = []
var active_striker: Checker
var _shot_clock := 0.0
var sniper_launch_dir := Vector3.ZERO
var sniper_targets: Array[Checker] = [null, null]
var sniper_reticle: Node3D
var _sniper_reticle_clock := 0.0
var selected: Checker
var aiming := false
var drag_start := Vector2.ZERO
var strike_offset := Vector3.ZERO
var turn := 0 # 0 player, 1 beaver
var phase := "menu":
	set(value):
		phase = value
		var player_turn := _is_player_turn()
		for piece in pieces:
			piece.show_turn_aura(player_turn)
var still_time := 0.0
var rest_poses: Dictionary[Checker, Transform3D] = {}
var phasing_piece: Checker
var ghost_previous_position := Vector2.ZERO
var ghost_contacts: Array[Checker] = []
var shot_planner := ShotPlanner.new()
var action_camera := preload("res://checker_action_camera.gd").new()
var camera: Camera3D
var beaver_camera_transform: Transform3D
var board_camera_transform: Transform3D
var camera_view := 0.0
var camera_view_target := 0.0
var hearth_camera_transform: Transform3D
var hearth_fov: float
var opening_round_prepared := false
var cursor_camera_offset := Vector2.ZERO
var blink_eye: ColorRect
var placement_hint: Label
var placement_marker: MeshInstance3D
var placement_material: StandardMaterial3D
var pending_reward: Dictionary
var reward_choices: Array[Dictionary] = []
var reward_note := ""
var defeat_notice := ""
var intro_played := false
var reward_case: Node3D
var reward_case_lid: Node3D
var debug_stage_requested := 0
var debug_run := false
var normal_room_colors: Array[Color] = []
var burning_window_material := ShaderMaterial.new()


var match_hud := MatchHud.new()
var score_popups := Control.new()
var _pause_layer: CanvasLayer
var _pause_open := false
var _pause_volume_rows: Array[Dictionary] = []
var _pause_screen_btn: Button
var _pause_resume_btn: Button
var round_title: Label
var round_title_tween: Tween
var preview: MeshInstance3D
var preview_mesh := ImmediateMesh.new()
var preview_material := ShaderMaterial.new()
var preview_launch := Vector3.ZERO
var preview_spin := 0.0
var trajectory := Trajectory.new()
var effects_mesh := ImmediateMesh.new()
var effects_material := StandardMaterial3D.new()
var strike_effects := CheckerStrikeEffects.new()
var checker_trails := CheckerTrails.new()
var zones := BoardZones.new()
var blast_effects := Node3D.new()
var sticky_slime_mesh := SphereMesh.new()
var rng := RandomNumberGenerator.new()
var orbiting := false
var nose_dragging := false
var nose_grabbed := false
var nose_drag_start := Vector2.ZERO
var nose_drag_anchor := Vector3.ZERO
@onready var background_music: Soundtrack = $BackgroundMusic
@onready var checker_strike_sound: AudioStreamPlayer = $CheckerSounds/Strike
@onready var checker_hit_sound: AudioStreamPlayer = $CheckerSounds/Hit
@onready var checker_explosion_sound: AudioStreamPlayer = $CheckerSounds/Explosion
@onready var checker_lightning_sound: AudioStreamPlayer = $CheckerSounds/Lightning
@onready var checker_ghost_touch_sound: AudioStreamPlayer = $CheckerSounds/GhostTouch
@onready var board_pivot: Node3D = $BoardPivot
@onready var rails: Rails = $BoardPivot/Rails
@onready var lilith: Fairy = $Lilith
@onready var beaver: Beaver = $Beaver
@onready var beaver_voice = $Beaver/Voice
@onready var aim_arrow: MeshInstance3D = $AimArrow
@onready var aim_material := aim_arrow.material_override as ShaderMaterial
@onready var room_lights: Array[Light3D] = [$KeyLight, $BeaverFill, $Izba/PendantLight, $Izba/WindowLight]
@onready var elite_fire: Node3D = $Izba/EliteFire
@onready var lodge_window: MeshInstance3D = $Izba/WinterLodge/Izba/WinterWindow/SnowyPines
@onready var normal_window_override := lodge_window.material_override
@onready var defeat_screen: DefeatScreen = $DefeatScreen
var forest_intro: Node3D

func _ready() -> void:
	CheckerSettings.ensure_audio_buses()
	CheckerSettings.load_and_apply()
	background_music.process_mode = Node.PROCESS_MODE_ALWAYS
	for sfx: AudioStreamPlayer in [
		checker_strike_sound, checker_hit_sound, checker_explosion_sound,
		checker_lightning_sound, checker_ghost_touch_sound,
	]:
		sfx.bus = &"SFX"
	rng.randomize()
	for light in room_lights:
		normal_room_colors.append(light.light_color)
	var window_source := lodge_window.get_active_material(0) as BaseMaterial3D
	burning_window_material.shader = BURNING_WINDOW_SHADER
	burning_window_material.set_shader_parameter("landscape", window_source.emission_texture)
	_start_lamp_flicker()
	camera = $Camera3D
	hearth_fov = camera.fov
	action_camera.camera = camera
	action_camera.room_bounds = ROOM_FLOOR
	action_camera.fall_occluder = beaver
	beaver_camera_transform = camera.transform.translated(Vector3(0.0, 0.10, 0.28))
	board_camera_transform = Transform3D(Basis.IDENTITY, BOARD_CAMERA_POSITION).looking_at(
		Vector3(0.0, BOARD_TOP, 0.0))
	var hearth: Vector3 = $Izba/Hearth.global_position
	hearth_camera_transform = Transform3D(Basis.IDENTITY,
		hearth + Vector3(-0.20, 0.58, 3.25)).looking_at(hearth + Vector3(0.47, 0.205, 0.0))
	profile.load_progress()
	scoring.setup(run, _on_score_awarded)
	if OS.has_feature("web"):
		# Camera-mounted props have their own lights, including the moving firelight.
		for lamp: Light3D in find_children("*", "Light3D", true, false):
			lamp.light_cull_mask &= ~Presentation.Props.PROP_LAYER
	camera.add_child(presentation)
	presentation.setup(camera, profile, $Izba/Hearth/Firelight)
	presentation.play_requested.connect(_start_run)
	presentation.reward_selected.connect(_choose_reward)
	defeat_screen.return_requested.connect(_on_defeat_return)
	if OS.has_feature("web"):
		# The room still receives shadows from the board, pieces and beaver.
		for mesh: MeshInstance3D in $Izba.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_enable_anisotropic_filtering($Izba)
	_enable_anisotropic_filtering($BoardPivot/Table)
	lilith.configure_table(board_pivot.global_position + Vector3.UP * BOARD_TOP, TABLE_RADIUS, rails)
	_build_ui()
	_build_preview()
	var slime_material := ShaderMaterial.new()
	slime_material.shader = STICKY_SLIME_SHADER
	sticky_slime_mesh.material = slime_material
	sticky_slime_mesh.radial_segments = 32
	sticky_slime_mesh.rings = 16
	board_pivot.add_child(checker_trails)
	zones.name = &"BoardZones"
	board_pivot.add_child(zones)
	board_pivot.add_child(strike_effects)
	board_pivot.add_child(blast_effects)
	_build_sniper_reticle()
	run_map.name = &"RunMap"
	run_map.hide()
	board_pivot.add_child(run_map)
	run_map.node_selected.connect(_on_map_node_selected)
	run_map.node_hovered.connect(_on_map_node_hovered)
	run_map.token_landed.connect(_on_map_token_landed)
	get_window().focus_exited.connect(_end_player_drag)
	_build_placement_marker()
	if OS.has_feature("web"):
		_update_web_render_scale()
		get_viewport().size_changed.connect(_update_web_render_scale)
		phase = "loading"
		background_music.menu()
		_prepare_web_opening.call_deferred()
	else:
		_show_menu("")


func _update_web_render_scale() -> void:
	var vp := get_viewport()
	var h := float(vp.size.y)
	if h > 1440.0:
		vp.scaling_3d_scale = clampf(1440.0 / h, 0.67, 1.0)
	else:
		vp.scaling_3d_scale = 1.0


func _enable_anisotropic_filtering(root: Node) -> void:
	for mesh_node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh_node.material_override is BaseMaterial3D:
			(mesh_node.material_override as BaseMaterial3D).texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if mesh_node.mesh == null:
			continue
		for surface in mesh_node.mesh.get_surface_count():
			var mat := mesh_node.get_active_material(surface) as BaseMaterial3D
			if mat:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func _prepare_web_opening() -> void:
	var curtain := CanvasLayer.new()
	curtain.layer = 20
	add_child(curtain)
	var background := ColorRect.new()
	background.color = Color("100b09")
	curtain.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var message := _label(background, "Загрузка сцены…", 24, Color("ffead0"))
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var room_layers := camera.cull_mask
	camera.cull_mask = 0
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	camera.cull_mask = room_layers

	# Render the opening through the actual game viewport so WebGL links its variants before Play.
	_prepare_opening_round()
	lilith.start_hearth_idle(hearth_camera_transform.origin, $Izba/Hearth.global_position, $Izba/FairySeat.global_position)
	lilith.depart_hearth(1.06)
	beaver.show()
	for sample in range(WEB_OPENING_SAMPLES + 1):
		var progress := float(sample) / WEB_OPENING_SAMPLES
		camera.transform = hearth_camera_transform.interpolate_with(_table_camera_transform(), progress)
		camera.fov = lerpf(hearth_fov, TABLE_FOV, progress)
		await RenderingServer.frame_post_draw
	for piece in pieces:
		piece.show_turn_aura(true)
	selected = pieces[0]
	_draw_aim(Vector3.FORWARD)
	checker_trails.warm_up(selected)
	selected = null
	strike_effects.warm_up(Vector3(0.0, BOARD_TOP, 0.0))
	var knockout_probes: Array[Checker] = []
	for probe_pos: Vector3 in [Vector3(0.0, PIECE_Y, 0.0), Vector3(TABLE_RADIUS + 0.15, TABLE_TOP - 0.15, 0.2)]:
		var probe := DARK_PIECE.instantiate() as Checker
		probe.position = probe_pos
		board_pivot.add_child(probe)
		probe.leave_board(Vector3.FORWARD)
		probe.animate_fall(0.5, TABLE_TOP, TABLE_RADIUS, FLOOR_Y, ROOM_FLOOR)
		knockout_probes.append(probe)
	var popup_probe := _label(score_popups, "+1234567890", roundi(20.0 * match_hud.readability_scale), MatchHud.PLAYER_COLOR)
	_set_blink(0.01)
	run_map.generate(rng)
	run_map.show()
	run_map.present_step(0.0)
	for id: int in run_map.available_ids:
		var node: Dictionary = run_map.nodes[id]
		var pin := node.get("pin") as Node3D
		var ring := node.get("ring") as MeshInstance3D
		if pin:
			pin.visible = true
			pin.position.y = 0.0
		if ring:
			ring.visible = true
	zones.add_field(BoardZones.Kind.SPEED, Vector3(0.0, BOARD_TOP, 0.0), 0.0)
	zones.flash(Vector3(0.0, BOARD_TOP + 0.022, 0.0), BoardZones.Kind.TELEPORT)
	await RenderingServer.frame_post_draw
	aim_arrow.hide()
	checker_trails.clear()
	strike_effects.clear()
	for probe in knockout_probes:
		board_pivot.remove_child(probe)
		probe.queue_free()
	popup_probe.queue_free()
	_set_blink(0.0)
	run_map.deactivate()
	run_map.hide()
	zones.clear()

	if forest_intro == null:
		var intro_scene := load(FOREST_INTRO_SCENE_PATH) as PackedScene
		forest_intro = intro_scene.instantiate() as Node3D
		forest_intro.position = Vector3(300.0, 0.0, 0.0)
		add_child(forest_intro)
	forest_intro.warm_up()
	await RenderingServer.frame_post_draw
	forest_intro.stop()
	camera.make_current()

	opening_round_prepared = true
	_show_menu("")
	phase = "loading"
	await RenderingServer.frame_post_draw
	phase = "menu"
	curtain.queue_free()

func _start_lamp_flicker() -> void:
	var key_light: SpotLight3D = $KeyLight
	var pendant_light: OmniLight3D = $Izba/PendantLight
	var diffuser: MeshInstance3D = $Izba/WinterLodge/Izba/HangingLamp/Diffuser
	var glass := diffuser.get_active_material(0).duplicate() as StandardMaterial3D
	diffuser.set_surface_override_material(0, glass)
	var key_energy := key_light.light_energy
	var pendant_energy := pendant_light.light_energy
	var glass_energy := glass.emission_energy_multiplier
	var set_level := func(level: float) -> void:
		key_light.light_energy = key_energy * level
		pendant_light.light_energy = pendant_energy * level
		glass.emission_energy_multiplier = glass_energy * level
	_schedule_lamp_flicker(set_level)

func _schedule_lamp_flicker(set_level: Callable) -> void:
	var flicker := create_tween().set_trans(Tween.TRANS_SINE)
	flicker.tween_interval(randf_range(22.0, 40.0))
	flicker.tween_method(set_level, 1.0, 0.72, 0.065)
	flicker.tween_method(set_level, 0.72, 0.97, 0.075)
	flicker.tween_method(set_level, 0.97, 0.86, 0.055)
	flicker.tween_method(set_level, 0.86, 1.0, 0.14)
	flicker.finished.connect(_schedule_lamp_flicker.bind(set_level), CONNECT_ONE_SHOT)

func _label(parent: Control, text_value: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = text_value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("0b1019"))
	l.add_theme_constant_override("outline_size", roundi(size * 0.3))
	parent.add_child(l)
	return l

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.add_child(match_hud)
	match_hud.name = &"MatchHud"
	match_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	match_hud.offset_left = MatchHud.MARGIN
	match_hud.offset_right = -MatchHud.MARGIN
	match_hud.offset_top = MatchHud.MARGIN
	match_hud.offset_bottom = MatchHud.MARGIN + MatchHud.HEIGHT
	match_hud.hide()
	root.add_child(score_popups)
	score_popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_popups.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	placement_hint = _label(root, "", 20, Color("ffefd2"))
	placement_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	placement_hint.offset_top = -84
	placement_hint.offset_bottom = -18
	placement_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	placement_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	placement_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	placement_hint.hide()
	round_title = _label(root, "", 50, Color("ffdb9c"))
	round_title.name = &"RoundTitle"
	round_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	round_title.anchor_bottom = 0.84
	round_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	round_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	round_title.add_theme_color_override("font_outline_color", Color("291209"))
	round_title.add_theme_constant_override("outline_size", 12)
	round_title.resized.connect(func() -> void: round_title.pivot_offset = round_title.size * 0.5)
	round_title.hide()
	_build_map_tooltip(root)
	_build_relic_banner(root)
	_build_pause_menu()
	var eyelids := CanvasLayer.new()
	eyelids.layer = 12
	add_child(eyelids)
	blink_eye = ColorRect.new()
	blink_eye.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blink_eye.material = BLINK_MATERIAL
	eyelids.add_child(blink_eye)
	blink_eye.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blink_eye.hide()


func _build_map_tooltip(root: Control) -> void:
	map_tooltip = PanelContainer.new()
	map_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_tooltip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	map_tooltip.offset_left = -260
	map_tooltip.offset_right = 260
	map_tooltip.offset_top = 14
	var style := StyleBoxFlat.new()
	style.bg_color = Color("211711ee")
	style.border_color = Color("966638")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 12.0
	map_tooltip.add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 4)
	map_tooltip.add_child(col)
	map_tooltip_title = _label(col, "", 20, Color("efbd7b"))
	map_tooltip_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_tooltip_title.add_theme_font_override("font", Presentation.CASE_FONT)
	map_tooltip_detail = _label(col, "", 14, Color("ffead0"))
	map_tooltip_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_tooltip_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_tooltip_detail.add_theme_font_override("font", Presentation.CASE_FONT)
	map_tooltip.hide()
	root.add_child(map_tooltip)


func _build_relic_banner(root: Control) -> void:
	relic_banner = PanelContainer.new()
	relic_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	relic_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	relic_banner.offset_left = -220
	relic_banner.offset_right = 220
	relic_banner.offset_top = -52
	relic_banner.offset_bottom = 52
	var style := StyleBoxFlat.new()
	style.bg_color = Color("281a11f2")
	style.border_color = Color("ffd068")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 18.0
	style.content_margin_bottom = 18.0
	relic_banner.add_theme_stylebox_override("panel", style)
	relic_banner_label = _label(relic_banner, "Вам дался релик!", 30, Color("ffd477"))
	relic_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	relic_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	relic_banner_label.add_theme_font_override("font", Presentation.CASE_FONT)
	relic_banner.hide()
	root.add_child(relic_banner)


class PauseInputHandler extends Node:
	var pause_layer: CanvasLayer
	var on_escape: Callable

	func _input(event: InputEvent) -> void:
		if not is_instance_valid(pause_layer) or not pause_layer.visible:
			return
		if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed and not event.echo:
			get_viewport().set_input_as_handled()
			if on_escape.is_valid():
				on_escape.call()


func _build_pause_menu() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 15
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_layer.hide()
	add_child(_pause_layer)

	var esc_handler := PauseInputHandler.new()
	esc_handler.pause_layer = _pause_layer
	esc_handler.on_escape = _close_pause_menu
	_pause_layer.add_child(esc_handler)

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.04, 0.025, 0.018, 0.72)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(backdrop)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", CheckerSettings.make_panel_style())
	center.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)

	var title := Label.new()
	title.text = "Настройки"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", Presentation.CASE_FONT)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", CheckerSettings.GOLD)
	col.add_child(title)

	_pause_volume_rows = CheckerSettings.build_volume_controls(col)
	_pause_screen_btn = CheckerSettings.make_button(col, CheckerSettings.fullscreen_label(), func() -> void:
		CheckerSettings.toggle_fullscreen()
		_pause_screen_btn.text = CheckerSettings.fullscreen_label())
	_pause_resume_btn = CheckerSettings.make_button(col, "Продолжить", _close_pause_menu)
	CheckerSettings.make_button(col, "В главное меню", _exit_to_main_menu_from_pause)


func _open_pause_menu() -> void:
	if _pause_open:
		return
	_end_player_drag()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	CheckerSettings.sync_volume_controls(_pause_volume_rows)
	if is_instance_valid(_pause_screen_btn):
		_pause_screen_btn.text = CheckerSettings.fullscreen_label()
	_pause_open = true
	_pause_layer.show()
	get_tree().paused = true
	if is_instance_valid(_pause_resume_btn):
		_pause_resume_btn.grab_focus()


func _close_pause_menu() -> void:
	if not _pause_open:
		return
	_pause_open = false
	_pause_layer.hide()
	get_tree().paused = false


func _exit_to_main_menu_from_pause() -> void:
	var prev_phase := phase
	_close_pause_menu()
	if prev_phase in ["reward", "reward_transition"]:
		presentation.hide_rewards()
		if is_instance_valid(reward_case):
			reward_case.hide()
	elif prev_phase == "placement":
		_leave_placement()
	run_map.deactivate()
	run_map.hide()
	map_tooltip.hide()
	relic_banner.hide()
	_set_elite_atmosphere(false)
	action_camera.restore()
	_return_to_menu("", 0.0)


func _set_blink(progress: float) -> void:
	blink_eye.visible = progress > 0.001
	(blink_eye.material as ShaderMaterial).set_shader_parameter("closed", clampf(progress, 0.0, 1.0))




func _on_score_awarded(award_side: int, points: int, origin: Vector3, tag := "", major := false) -> void:
	match_hud.show_scores(run.scores, run.round_cap)
	_show_score_popup(points, origin, major, award_side, tag)


func _show_score_popup(points: int, origin: Vector3, knockout: bool, award_side := -1, _tag := "") -> void:
	var popup_side := turn if award_side < 0 else award_side
	var base_size := 20.0 if knockout else 16.0
	var font_size := roundi(base_size * match_hud.readability_scale)
	var side_color := MatchHud.PLAYER_COLOR if popup_side == 0 else MatchHud.BEAVER_COLOR
	var color := Color("ff5c57") if points < 0 else (side_color if knockout else side_color.lightened(0.37))
	var label_text := ("+%d" % points) if points >= 0 else ("%d" % points)
	var popup := _label(score_popups, label_text, font_size, color)
	popup.reset_size()
	popup.pivot_offset = popup.size * 0.5
	popup.scale = Vector2.ONE * 0.6
	var direction := -1.0 if score_popups.get_child_count() % 2 == 0 else 1.0
	var drift := (popup.size.x * 0.45 + randf_range(8.0, 15.0)) * direction
	popup.rotation_degrees = signf(drift) * 8.0
	_position_score_popup(0.0, popup, origin, drift)
	var tween := popup.create_tween().set_ignore_time_scale(true).set_parallel()
	tween.tween_method(_position_score_popup.bind(popup, origin, drift), 0.0, 1.0, 0.82)
	tween.tween_property(popup, "scale", Vector2.ONE * 1.08, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "scale", Vector2.ONE * 0.95, 0.20).set_delay(0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "rotation_degrees", 0.0, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, 0.34).set_delay(0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(popup.queue_free)


func _position_score_popup(progress: float, popup: Label, origin: Vector3, drift: float) -> void:
	var area := score_popups.size
	var anchor := camera.unproject_position(origin)
	if camera.is_position_behind(origin):
		var camera_side := camera.global_basis.x.dot(origin - camera.global_position)
		anchor = Vector2(0.0 if camera_side < 0.0 else area.x, area.y * 0.55)
	var rise := (14.0 if drift < 0.0 else 10.0) + 48.0 * (1.0 - pow(1.0 - progress, 2.0))
	rise *= match_hud.readability_scale
	var spread := 1.26 - pow(1.0 - progress, 4.0)
	var center := anchor + Vector2(drift * spread, -rise)
	var margin := (popup.pivot_offset * 1.3 + Vector2(10.0, 10.0)).min(area * 0.5)
	var top := minf(match_hud.popup_clearance() + margin.y, area.y * 0.5)
	center = center.clamp(Vector2(margin.x, top), area - margin)
	popup.position = center - popup.pivot_offset


func _clear_score_popups() -> void:
	for popup in score_popups.get_children():
		popup.hide()
		popup.queue_free()

func _show_menu(notice: String) -> void:
	background_music.menu()
	phase = "menu"
	run_map.deactivate()
	run_map.hide()
	map_tooltip.hide()
	relic_banner.hide()
	_set_elite_atmosphere(false)
	cursor_camera_offset = Vector2.ZERO
	camera.transform = hearth_camera_transform
	camera.fov = hearth_fov
	beaver.hide()
	lilith.start_hearth_idle(hearth_camera_transform.origin, $Izba/Hearth.global_position, $Izba/FairySeat.global_position)
	presentation.show_menu(notice)


func _start_run(debug_stage := 0) -> void:
	if phase != "menu":
		return
	phase = "transition"
	debug_run = debug_stage != 0
	if not debug_run:
		background_music.stage(1, RunMap.BOSS_STEP)
	presentation.leave_menu()
	var formation := PackedVector3Array()
	for point: Vector2 in FORMATION:
		formation.append(Vector3(point.x, PIECE_Y, point.y))
	run.start(formation, maxi(1, debug_stage))
	run_map.generate(rng)
	pending_reward = {}
	reward_choices.clear()
	board_pivot.rotation.y = 0.0
	opening_round_prepared = false
	cursor_camera_offset = Vector2.ZERO

	if debug_run:
		_prepare_opening_round(maxi(1, debug_stage))
		beaver.show()
		lilith.depart_hearth(1.06)
		var debug_flight := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		debug_flight.tween_property(camera, "transform", _table_camera_transform(), 1.12)
		debug_flight.parallel().tween_property(camera, "fov", TABLE_FOV, 1.12)
		await debug_flight.finished
		_begin_round_play()
		return

	_clear_round()
	beaver.hide()
	_set_elite_atmosphere(false)
	camera_view = 0.74
	camera_view_target = 0.74
	if not intro_played:
		intro_played = true
		await _play_forest_intro(true)
		return
	lilith.depart_hearth(1.06)
	var flight := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	flight.tween_property(camera, "transform", _table_camera_transform(), 1.12)
	flight.parallel().tween_property(camera, "fov", TABLE_FOV, 1.12)
	await flight.finished
	_show_map()


func _play_forest_intro(open_map := false) -> void:
	if forest_intro == null:
		var scene := load(FOREST_INTRO_SCENE_PATH) as PackedScene
		forest_intro = scene.instantiate() as Node3D
		forest_intro.position = Vector3(300.0, 0.0, 0.0)
		add_child(forest_intro)
	forest_intro.play()
	await forest_intro.finished
	# The screen is black: put the camera on the tabletop, then wake up and rise above the table.
	var table := _table_camera_transform()
	var tabletop := Transform3D(Basis.IDENTITY, Vector3(table.origin.x, TABLE_TOP + 0.22, table.origin.z)).looking_at(
		Vector3(0.0, TABLE_TOP + 0.2, 0.0))
	camera.transform = tabletop
	camera.fov = TABLE_FOV
	camera.make_current()
	_set_blink(1.0)
	forest_intro.stop()
	forest_intro.queue_free()
	forest_intro = null
	lilith.depart_hearth(1.06)
	var wake := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	wake.tween_method(_set_blink, 1.0, 0.62, 0.9)
	wake.tween_method(_set_blink, 0.62, 0.9, 0.4)
	wake.tween_method(_set_blink, 0.9, 0.0, 0.9)
	var rise := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	rise.tween_interval(0.5)
	rise.tween_property(camera, "transform", table, 2.6)
	await wake.finished
	await rise.finished
	if open_map:
		_show_map()
	else:
		_begin_round_play()


func _prepare_opening_round(first_stage := 1) -> void:
	var formation := PackedVector3Array()
	for point: Vector2 in FORMATION:
		formation.append(Vector3(point.x, PIECE_Y, point.y))
	run.start(formation, first_stage)
	pending_reward = {}
	reward_choices.clear()
	board_pivot.rotation.y = 0.0
	_switch_opponent()
	_prepare_round()
	camera_view = OPENING_VIEW
	camera_view_target = OPENING_VIEW


func _switch_opponent() -> void:
	var opponent: Beaver.Opponent = OPPONENTS[run.rival()]
	var elite := run.is_elite()
	_set_elite_atmosphere(elite)
	if beaver.opponent == opponent and beaver.enraged == elite:
		return
	_replace_beaver(_spawn_beaver(opponent, elite))


func _spawn_beaver(opponent: Beaver.Opponent, elite: bool) -> Beaver:
	var next := BEAVER_SCENE.instantiate() as Beaver
	next.opponent = opponent
	next.enraged = elite
	add_child(next)
	return next


func _replace_beaver(next: Beaver) -> void:
	remove_child(beaver)
	beaver.queue_free()
	beaver = next
	beaver_voice = next.get_node("Voice")
	action_camera.fall_occluder = next



func _set_elite_atmosphere(elite: bool) -> void:
	for i in room_lights.size():
		room_lights[i].light_color = ELITE_ROOM_COLORS[i] if elite else normal_room_colors[i]
	elite_fire.visible = elite
	lodge_window.material_override = burning_window_material if elite else normal_window_override


func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	action_camera.restore()


func _table_camera_transform() -> Transform3D:
	return beaver_camera_transform.interpolate_with(board_camera_transform, camera_view)


func _update_camera(delta: float) -> void:
	if action_camera.mode != action_camera.Mode.IDLE:
		action_camera.update(delta)
		return
	if phase == "reward" and presentation.rewards_are_ready():
		camera.transform = _reward_camera_transform()
	if phase in ["transition", "loading", "reward", "reward_transition", "defeat"]:
		return
	var area := get_viewport().get_visible_rect()
	var cursor := get_viewport().get_mouse_position()
	var blend := 1.0 - exp(-CAMERA_SCROLL_SPEED * delta)
	camera_view = lerpf(camera_view, camera_view_target, blend)
	if not (aiming or orbiting or nose_dragging):
		var target := Vector2.ZERO
		if area.has_point(cursor) and get_window().has_focus():
			target = ((cursor - area.get_center()) * 2.0 / area.size).limit_length()
		cursor_camera_offset = cursor_camera_offset.lerp(target, blend)
	var base := hearth_camera_transform if phase == "menu" else _table_camera_transform()
	var drift := cursor_camera_offset
	base = base.translated_local(Vector3(drift.x * 0.095, -drift.y * 0.065, 0))
	base = base.rotated_local(Vector3.UP, -drift.x * 0.014)
	camera.transform = base.rotated_local(Vector3.RIGHT, -drift.y * 0.012)
	if aiming:
		_draw_aim(_aim_vector(cursor))


func _clear_round() -> void:
	_clear_score_popups()
	_clear_board()
	zones.clear()


func _clear_board() -> void:
	action_camera.new_shot()
	_end_player_drag()
	_clear_links()
	phasing_piece = null
	ghost_contacts.clear()
	scoring.clear_shot()
	active_striker = null
	_shot_clock = 0.0
	sniper_launch_dir = Vector3.ZERO
	sniper_targets = [null, null]
	if is_instance_valid(sniper_reticle):
		sniper_reticle.hide()
	_reset_stillness()
	contacts.clear()
	lightning.clear()
	for blast: Node3D in blast_effects.get_children():
		blast.hide()
		blast.queue_free()
	effects_mesh.clear_surfaces()
	checker_trails.clear()
	strike_effects.clear()
	for piece in pieces:
		board_pivot.remove_child(piece)
		piece.queue_free()
	pieces.clear()


func _prepare_round() -> void:
	_clear_round()
	run.begin_round()
	match_hud.reset_round(beaver.opponent, run)
	rails.set_slots(run.rail_slots)
	for puddle in run.puddles:
		zones.add_field(puddle.effect, puddle.position, puddle.angle)
	turn = 0
	_rack_pieces()


func _rack_pieces() -> void:
	for slot in run.positions.size():
		_make_piece(0, run.roster[slot], run.positions[slot], slot)
	var formation := run.enemy_formation(PIECE_Y)
	var enemies := run.enemies(formation.size())
	for slot in formation.size():
		_make_piece(1, enemies[slot], formation[slot], slot)
	for piece in pieces:
		piece.roll_lucky_ability(rng, 0)



func _make_piece(side: int, icon: Checker.Icon, pos: Vector3, slot: int) -> Checker:
	var scene := LIGHT_PIECE if side == 0 else DARK_PIECE
	var body := scene.instantiate() as Checker
	body.icon = icon
	body.slot = slot
	body.position = pos
	board_pivot.add_child(body)
	body.struck.connect(_queue_contact.bind(body))
	pieces.append(body)
	body.show_turn_aura(_is_player_turn())
	return body

func _input(event: InputEvent) -> void:
	if (OS.is_debug_build() or OS.has_feature("web")) and event is InputEventKey and event.pressed and not event.echo:
		var stage := _debug_stage_from_key(event)
		if stage != 0 and (phase != "menu" or presentation.mode == "menu"):
			debug_stage_requested = stage
			get_viewport().set_input_as_handled()
			return
	if phase == "loading":
		get_viewport().set_input_as_handled()
		return
	if phase == "defeat":
		return
	if action_camera.mode != action_camera.Mode.IDLE and event is InputEventKey and event.keycode == KEY_SPACE and event.pressed:
		get_viewport().set_input_as_handled()
		if not event.echo:
			action_camera.skip()
		return
	if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed and not event.echo:
		if _pause_open:
			_close_pause_menu()
			get_viewport().set_input_as_handled()
			return
		if presentation.handle_input(event):
			get_viewport().set_input_as_handled()
			return
		if phase == "placement":
			_cancel_placement()
			get_viewport().set_input_as_handled()
			return
		if phase in ["aim", "moving", "windup", "player_strike", "map", "reward", "frozen_skip"]:
			_open_pause_menu()
			get_viewport().set_input_as_handled()
			return

	# A drag can end over the volume control.
	if nose_dragging and event is InputEventMouse:
		if event is InputEventMouseMotion:
			if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
				_end_nose_drag()
			elif nose_grabbed and event.relative.length_squared() > 49.0:
				beaver_voice.react_to_nose_pull()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_end_nose_drag()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		if orbiting:
			if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
				_finish_board_rotation()
			else:
				board_pivot.rotation.y = wrapf(
					board_pivot.rotation.y + event.relative.x * BOARD_ROTATION_SPEED, -PI, PI)
		elif aiming:
			_draw_aim(_aim_vector(event.position))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if orbiting:
			_finish_board_rotation()
		elif aiming:
			var piece := selected
			var shot := _aim_vector(event.position)
			var offset := strike_offset
			_cancel_aim()
			if not shot.is_zero_approx():
				_player_kick(piece, shot, offset)
		else:
			return
		get_viewport().set_input_as_handled()


func _debug_stage_from_key(event: InputEventKey) -> int:
	if event.shift_pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return 0
	var key := event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key >= KEY_1 and key <= KEY_9:
		return key - KEY_0
	if key >= KEY_KP_1 and key <= KEY_KP_9:
		return key - KEY_KP_0
	match key:
		KEY_0, KEY_KP_0: return 10
		KEY_MINUS: return 11
		KEY_EQUAL: return 12
	return 0


func _is_player_turn() -> bool:
	return phase == "aim" and turn == 0

func _unhandled_input(event: InputEvent) -> void:
	if presentation.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if phase == "map":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if run_map.click_hovered():
				get_viewport().set_input_as_handled()
		elif (event is InputEventMouseButton and event.pressed
				and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]):
			var direction := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
			var steps: float = event.factor if event.factor > 0.0 else 1.0
			camera_view_target = clampf(camera_view_target + direction * steps * CAMERA_SCROLL_STEP, 0.35, 1.0)
			get_viewport().set_input_as_handled()
		return
	if phase == "placement":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if not _place_reward(event.position):
				placement_hint.text = _placement_message() + "\nПопробуй другое место."
			get_viewport().set_input_as_handled()
		return
	if phase in ["menu", "transition", "reward", "reward_transition", "round_end", "defeat"]:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _can_drag_nose():
			var nose := beaver.nose_transform()
			if _nose_hit(event.position, nose):
				nose_dragging = true
				nose_drag_start = event.position
				nose_drag_anchor = nose.origin
				get_viewport().set_input_as_handled()
				return
	if (event is InputEventMouseButton and event.pressed
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]):
		var direction := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
		var steps: float = event.factor if event.factor > 0.0 else 1.0
		camera_view_target = clampf(camera_view_target + direction * steps * CAMERA_SCROLL_STEP, 0.0, 1.0)
		get_viewport().set_input_as_handled()
		return
	if not _is_player_turn() or action_camera.mode != action_camera.Mode.IDLE or aiming or orbiting:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var ray_start := camera.project_ray_origin(event.position)
		var hit := _piece_hit(event.position)
		var picked := hit.get("collider") as Checker
		if picked and picked.side == 0 and not picked.is_frozen():
			selected = picked
			picked.set_turn_aura_selected(true)
			drag_start = event.position
			var hit_point: Vector3 = hit.position
			strike_offset = (hit_point - picked.global_position).slide(Vector3.UP)
			aiming = true
		elif _is_table_drag(ray_start, camera.project_ray_normal(event.position)):
			_begin_board_rotation()


func _can_drag_nose() -> bool:
	return (_is_player_turn() and action_camera.mode == action_camera.Mode.IDLE
		and not aiming and not orbiting and beaver.can_grab_nose())


func _nose_hit(cursor: Vector2, nose: Transform3D) -> bool:
	if camera.is_position_behind(nose.origin):
		return false
	var hit: Variant = Plane(nose.basis.z, nose.origin).intersects_ray(
		camera.project_ray_origin(cursor), camera.project_ray_normal(cursor))
	if hit == null:
		return false
	var local_hit := nose.affine_inverse() * (hit as Vector3)
	# The grip point sits to the side of the center of the nose.
	var hit_offset := Vector2(local_hit.x + 0.21, local_hit.y)
	return (hit_offset / NOSE_HIT_RADII).length_squared() <= 1.0


func _update_nose_drag(cursor: Vector2) -> bool:
	var available := _can_drag_nose()
	if nose_dragging and not available:
		_end_nose_drag()
	if not nose_dragging:
		var hovering := (available and get_viewport().get_visible_rect().has_point(cursor)
			and _nose_hit(cursor, beaver.nose_transform()))
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hovering else Input.CURSOR_ARROW)
		return false

	Input.set_default_cursor_shape(Input.CURSOR_DRAG)
	lilith.reach_for_nose(beaver.nose_transform().origin, beaver.global_rotation.y)
	if lilith.has_nose_grip():
		var depth := maxf(camera.near, -camera.to_local(nose_drag_anchor).z)
		var offset := camera.project_position(cursor, depth) - camera.project_position(nose_drag_start, depth)
		if nose_grabbed:
			beaver.pull_nose(offset)
		else:
			beaver.grab_nose(offset)
			nose_grabbed = true
			beaver_voice.react_to_nose_pull()
	return true


func _end_nose_drag() -> void:
	if not nose_dragging:
		return
	nose_dragging = false
	lilith.release_nose()
	if nose_grabbed:
		beaver.release_nose()
		nose_grabbed = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _piece_hit(cursor: Vector2) -> Dictionary:
	var origin := camera.project_ray_origin(cursor)
	var ray := camera.project_ray_normal(cursor)
	var nearest := INF
	var result := {}
	for piece in pieces:
		if piece.falling:
			continue
		var radius := piece.radius * Checker.PIXELS_PER_UNIT
		var height := piece.global_position.y
		var top: Variant = Plane(Vector3.UP, height + piece.half_height).intersects_ray(origin, ray)
		var bottom: Variant = Plane(Vector3.UP, height - piece.half_height).intersects_ray(origin, ray)
		if top == null or bottom == null:
			continue
		var from := Checker.to_plane(top)
		var to := Checker.to_plane(bottom)
		var center := Checker.to_plane(piece.global_position)
		var entry := 0.0 if from.distance_squared_to(center) <= radius * radius else (
			Geometry2D.segment_intersects_circle(from, to, center, radius))
		if entry < 0.0:
			continue
		var point := (top as Vector3).lerp(bottom, entry)
		var distance := origin.distance_squared_to(point)
		if distance < nearest:
			nearest = distance
			result = {"collider": piece, "position": point}
	return result

func _cancel_aim() -> void:
	lilith.cancel_aim()
	if is_instance_valid(selected):
		selected.set_turn_aura_selected(false)
	selected = null
	aiming = false
	strike_offset = Vector3.ZERO
	aim_arrow.hide()
	preview.hide()
	preview_launch = Vector3.ZERO

func _end_player_drag() -> void:
	_end_nose_drag()
	_finish_board_rotation()
	_cancel_aim()

func _draw_aim(shot: Vector3) -> void:
	aim_arrow.visible = not shot.is_zero_approx()
	if not aim_arrow.visible:
		preview.hide()
		return
	var direction := shot.normalized()
	var strength := shot.length()
	if selected.ability == Checker.Icon.SNIPER:
		aim_arrow.hide()
		_draw_trajectory(selected, direction, strength)
		return
	preview.hide()
	var power := clampf(strength / MAX_PULL_STRENGTH, 0.0, 1.0)
	var start := _on_board(selected.global_position) + direction * (selected.radius + 0.025)
	var length := lerpf(0.46, 1.72, power)
	if selected.hovering:
		start.y += selected.global_position.y - (PIECE_Y + selected.half_height - Checker.HALF_HEIGHT)
	else:
		length = minf(length, maxf(_edge_distance(start, direction), 0.34))
	aim_arrow.global_position = start + direction * length * 0.5
	aim_arrow.rotation.y = atan2(direction.x, direction.z)
	aim_arrow.scale.z = length
	aim_material.set_shader_parameter("arrow_length", length)
	aim_material.set_shader_parameter("pull_amount",
		clampf(inverse_lerp(MIN_PULL_STRENGTH, MAX_PULL_STRENGTH, strength), 0.0, 1.0))

func _build_preview() -> void:
	preview_material.shader = SNIPER_LASER_SHADER
	preview_material.render_priority = 90
	preview = MeshInstance3D.new()
	preview.mesh = preview_mesh
	preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	preview.hide()
	add_child(preview)
	effects_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	effects_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	effects_material.no_depth_test = true
	effects_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	effects_material.vertex_color_use_as_albedo = true
	effects_material.albedo_color = Color.WHITE
	effects_material.render_priority = 80
	var effects := MeshInstance3D.new()
	effects.mesh = effects_mesh
	effects.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(effects)

func _on_board(point: Vector3) -> Vector3:
	return Vector3(point.x, BOARD_TOP, point.z)

func _edge_distance(start: Vector3, direction: Vector3, margin := 0.015) -> float:
	var origin := board_pivot.to_local(start)
	var local_direction := board_pivot.global_basis.inverse() * direction
	return Rails.ray_exit_distance(Vector2(origin.x, origin.z),
		Vector2(local_direction.x, local_direction.z), TABLE_RADIUS - margin)

func _draw_trajectory(piece: Checker, direction: Vector3, strength: float) -> void:
	var to_board := board_pivot.global_basis.inverse()
	var launch := to_board * _shot_velocity(piece, direction, strength)
	var lever := to_board * _shot_lever(piece, direction, strike_offset)
	var spin := 2.0 * lever.cross(launch).y / (piece.radius * piece.radius)
	if piece.zone_speed_pending:
		launch *= BoardZones.SPEED_MULTIPLIER
	if launch.is_equal_approx(preview_launch) and is_equal_approx(spin, preview_spin):
		preview.show()
		return
	preview_launch = launch
	preview_spin = spin
	var path := trajectory.trace(piece, launch, spin, pieces, rails, zones)
	var beam := Color("ff794a")
	preview_mesh.clear_surfaces()
	preview_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, preview_material)
	var traveled := 0.0
	for i in range(1, path.points.size()):
		var start := _laser_point(path.points[i - 1])
		var finish := _laser_point(path.points[i])
		var length := start.distance_to(finish)
		var clip := clampf(piece.radius + 0.018 - traveled, 0.0, length)
		if clip < length:
			_laser_strip(start.lerp(finish, clip / length), finish, 0.103, traveled + clip, beam)
		traveled += length
	for impact in path.impacts:
		_laser_marker(_laser_point(impact), 0.046, beam, false)
	var end_color := Color("ffd16e")
	match path.end:
		Trajectory.End.EDGE: end_color = Color("ff4848")
		Trajectory.End.TELEPORT: end_color = Color("ca91ff")
		Trajectory.End.SPECIAL: end_color = Color("ceadbe")
	_laser_marker(_laser_point(path.points[-1]), 0.105, end_color, true)
	preview_mesh.surface_end()
	preview.show()


func _laser_point(point: Vector3) -> Vector3:
	return board_pivot.to_global(point) + Vector3.UP * 0.105


func _laser_marker(center: Vector3, radius: float, color: Color, crosshair: bool) -> void:
	for i in 32:
		var start := center + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 32.0) * radius
		var finish := center + Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 32.0) * radius
		_laser_strip(start, finish, 0.041, 0.0, color)
	if crosshair:
		for axis in [Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT, Vector3.BACK]:
			_laser_strip(center + axis * radius * 0.73, center + axis * radius * 1.33, 0.052, 0.0, color)
		_laser_strip(center - Vector3.RIGHT * 0.018, center + Vector3.RIGHT * 0.018, 0.042, 0.0, color)


func _laser_strip(start: Vector3, finish: Vector3, width: float, distance: float, color: Color) -> void:
	var across := (finish - start).normalized().cross(Vector3.UP) * width * 0.5
	var end_distance := distance + start.distance_to(finish)
	preview_mesh.surface_set_color(color)
	for point in [
		[start + across, Vector2(distance, 0.0)], [finish + across, Vector2(end_distance, 0.0)],
		[finish - across, Vector2(end_distance, 1.0)], [start + across, Vector2(distance, 0.0)],
		[finish - across, Vector2(end_distance, 1.0)], [start - across, Vector2(distance, 1.0)],
	]:
		preview_mesh.surface_set_uv(point[1])
		preview_mesh.surface_add_vertex(point[0])


func _draw_line(mesh: ImmediateMesh, start: Vector3, end: Vector3, width: float) -> void:
	var across := (end - start).normalized().cross(Vector3.UP) * width * 0.5
	for point in [start + across, end + across, end - across, start + across, end - across, start - across]:
		mesh.surface_add_vertex(point)

func _begin_board_rotation() -> void:
	orbiting = true
	strike_effects.clear()
	# The board follows the mouse at render speed. The resting discs follow their parent.
	for piece in pieces:
		piece.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _finish_board_rotation() -> void:
	if not orbiting:
		return
	orbiting = false
	for piece in pieces:
		piece.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		piece.reset_physics_interpolation()

func _is_table_drag(ray_start: Vector3, ray_direction: Vector3) -> bool:
	var hit = Plane(Vector3.UP, TABLE_TOP).intersects_ray(ray_start, ray_direction)
	if hit == null:
		return false
	return hit.z > 0.5 and Vector2(hit.x, hit.z).length_squared() <= TABLE_RADIUS * TABLE_RADIUS

func _pull_strength(drag: Vector2) -> float:
	if drag.length() < 0.001:
		return 0.0
	var direction := drag.normalized()
	var viewport_size := get_viewport().get_visible_rect().size
	var available := INF
	if direction.x > 0.0001:
		available = minf(available, (viewport_size.x - drag_start.x) / direction.x)
	elif direction.x < -0.0001:
		available = minf(available, -drag_start.x / direction.x)
	if direction.y > 0.0001:
		available = minf(available, (viewport_size.y - drag_start.y) / direction.y)
	elif direction.y < -0.0001:
		available = minf(available, -drag_start.y / direction.y)
	return clampf(drag.length() / maxf(available, 1.0) * MAX_PULL_STRENGTH,
		MIN_PULL_STRENGTH, MAX_PULL_STRENGTH)

func _aim_vector(cursor: Vector2) -> Vector3:
	var drag := cursor - drag_start
	if not is_instance_valid(selected) or drag.length_squared() <= DRAG_DEAD_ZONE * DRAG_DEAD_ZONE:
		return Vector3.ZERO
	var origin := _on_board(selected.global_position)
	# Use a nearby point on the screen ray so long pulls never shoot above the plane's horizon.
	var sample := camera.unproject_position(origin) - drag.normalized() * 12.0
	var plane := Plane(Vector3.UP, origin.y)
	var hit: Variant = plane.intersects_ray(
		camera.project_ray_origin(sample), camera.project_ray_normal(sample))
	if hit == null:
		return Vector3.ZERO
	return origin.direction_to(hit) * _pull_strength(drag)

func _update_lilith() -> void:
	var viewport := get_viewport()
	var cursor := viewport.get_mouse_position()
	if _update_nose_drag(cursor):
		return
	var look_target := Vector3.INF
	if phase not in ["menu", "transition"] and action_camera.mode == action_camera.Mode.IDLE and viewport.get_visible_rect().has_point(cursor):
		var hit: Variant = Plane(Vector3.UP, BOARD_TOP + 0.56).intersects_ray(
			camera.project_ray_origin(cursor), camera.project_ray_normal(cursor))
		if hit != null:
			look_target = hit
	lilith.track_cursor(look_target)

	if not aiming or not is_instance_valid(selected):
		return
	var shot := _aim_vector(cursor)
	var direction := (-camera.global_basis.z).slide(Vector3.UP).normalized()
	if not shot.is_zero_approx():
		direction = shot.normalized()
	lilith.aim(_kick_contact(selected, direction, strike_offset),
		direction, shot.length() / MAX_PULL_STRENGTH)


func _kick_contact(piece: Checker, direction: Vector3, offset: Vector3) -> Vector3:
	var lateral := offset.slide(direction).limit_length(piece.radius * 0.75)
	var depth := sqrt(piece.radius * piece.radius - lateral.length_squared())
	return piece.global_position + lateral - direction * depth + Vector3.UP * (0.035 * piece.size_scale)


func _player_kick(piece: Checker, shot: Vector3, offset: Vector3) -> void:
	phase = "player_strike"
	var direction := shot.normalized()
	var strength := shot.length()
	await lilith.kick(_kick_contact(piece, direction, offset), direction, strength / MAX_PULL_STRENGTH)
	lilith.recover(direction)
	if is_instance_valid(piece) and not piece.is_queued_for_deletion():
		_shoot(piece, direction, strength, offset)
	else:
		phase = "aim"


func _shoot(piece: Checker, direction: Vector3, strength: float, offset := Vector3.ZERO) -> void:
	if piece.airborne:
		_land_airborne_piece(piece, true)
	if piece.ability == Checker.Icon.UNSTOPPABLE:
		piece.unstoppable_attacking = true
		piece.sync_unstoppable_freeze()
	if piece.ability == Checker.Icon.GHOST:
		_release_piece_links(piece)
		piece.begin_ghost_phase()
	_begin_shot_resolution(piece)
	if piece.ability == Checker.Icon.SNIPER:
		sniper_launch_dir = direction.slide(Vector3.UP).normalized()
		piece.planar_body.angular_velocity = 0.0
	if piece.is_intangible() and piece.ghost_phasing:
		phasing_piece = piece
		ghost_previous_position = Checker.to_plane(piece.global_position)
	piece.incoming_velocity = _shot_velocity(piece, direction, strength)
	var lever := _shot_lever(piece, direction, offset)
	_push(piece, piece.incoming_velocity, lever)
	_apply_zone_speed(piece)
	piece.incoming_velocity = piece.linear_velocity
	checker_strike_sound.play()
	var intensity := clampf(piece.incoming_velocity.length() / 6.0, 0.12, 1.0)
	piece.stretch_on_impact(direction, intensity)

func _shot_velocity(piece: Checker, direction: Vector3, strength: float) -> Vector3:
	return direction * strength * SHOT_IMPULSE * piece.shot_multiplier() / piece.mass

func _shot_lever(piece: Checker, direction: Vector3, offset: Vector3) -> Vector3:
	if piece.ability == Checker.Icon.SNIPER:
		return Vector3.ZERO
	return offset.slide(direction).limit_length(piece.radius) * 0.30

func _begin_shot_resolution(striker: Checker = null) -> void:
	active_striker = striker
	_shot_clock = 0.0
	sniper_launch_dir = Vector3.ZERO
	scoring.begin_shot(striker, turn, sniper_targets[turn])
	action_camera.new_shot()
	phase = "moving"
	shot_knockouts.fill(false)
	for piece in pieces:
		piece.incoming_velocity = Vector3.ZERO
		piece.freeze_used = false
		piece.lightning_used = false
		piece.rail_boost_used = false
		piece._last_shield_hit_times.clear()
	_reset_stillness()

func _is_off_board(world_position: Vector3, margin := 0.0) -> bool:
	return _is_outside_board(board_pivot.to_local(world_position), margin)

func _is_outside_board(local: Vector3, margin: float) -> bool:
	var radius := TABLE_RADIUS - margin
	return Vector2(local.x, local.z).length_squared() > radius * radius

func _queue_contact(other: Checker, body: Checker) -> void:
	if phase == "moving":
		contacts.append([body, other])

func _pair_id(a: Checker, b: Checker) -> Vector2i:
	return Vector2i(mini(a.slot + a.side * 100, b.slot + b.side * 100),
		maxi(a.slot + a.side * 100, b.slot + b.side * 100))

func _resolve_contacts() -> void:
	var processed := {}
	for pair in contacts:
		var a: Checker = pair[0]
		var b: Checker = pair[1]
		if not is_instance_valid(a) or not is_instance_valid(b) or a.falling or b.falling:
			continue
		var key := _pair_id(a, b)
		if not processed.has(key):
			var direction := Checker.from_plane(b.planar_body.position - a.planar_body.position).normalized()
			_touch(a, b, board_pivot.global_basis * direction)
			processed[key] = true
	contacts.clear()
	if phasing_piece != null and not phasing_piece.teleport_dropping:
		_resolve_ghost_contacts()

func _resolve_ghost_contacts() -> void:
	var point := Checker.to_plane(phasing_piece.global_position)
	for other in pieces:
		if other == phasing_piece or other.falling or other.is_intangible() or other in ghost_contacts:
			continue
		var center := Checker.to_plane(other.global_position)
		var radius := (phasing_piece.radius + other.radius) * Checker.PIXELS_PER_UNIT
		var nearest := Geometry2D.get_closest_point_to_segment(center, ghost_previous_position, point)
		if center.distance_squared_to(nearest) <= radius * radius:
			ghost_contacts.append(other)
			var origin := other.global_position + Vector3.UP * other.half_height
			scoring.on_ghost_cross(phasing_piece, other, origin)
			checker_ghost_touch_sound.play()
			_push(other, phasing_piece.linear_velocity * ((phasing_piece.zone_power - 1.0) * 0.85))
			_trigger_contact(other, phasing_piece, true, 1.0)
	ghost_previous_position = point

func _push(piece: Checker, velocity: Vector3, offset := Vector3.ZERO) -> void:
	if piece.falling or piece.teleport_dropping or piece.is_immovable() or velocity.length_squared() < 0.0001:
		return
	piece.apply_planar_impulse(velocity, offset)

func _touch(a: Checker, b: Checker, normal: Vector3) -> void:
	var a_immovable := a.is_immovable()
	var b_immovable := b.is_immovable()
	var a_speed := a.incoming_velocity.dot(normal)
	var b_speed := -b.incoming_velocity.dot(normal)
	var closing_speed := a_speed + b_speed
	var a_struck := a_speed >= b_speed
	var contact_point := a.position.lerp(b.position, a.radius / (a.radius + b.radius))
	if closing_speed > Checker.IMPACT_SPEED:
		var target := b if a_struck else a
		if a.side != b.side:
			target = a if a.side != turn else b
		var origin := board_pivot.to_global(contact_point) + Vector3.UP * target.half_height
		scoring.on_checker_collision(a, b, origin, _shot_clock)
		checker_hit_sound.play()
		var intensity := clampf(closing_speed / 4.7, 0.08, 1.0)
		action_camera.hit(board_pivot.to_global(contact_point), lilith.global_position if turn == 0 else Vector3.INF)
		var icon := a.ability if a_struck else b.ability
		if not strike_effects.element_planes.has(icon):
			icon = b.ability if a_struck else a.ability
		strike_effects.impact(contact_point, board_pivot.global_basis.inverse() * normal, intensity, icon)
		if not a_immovable:
			a.stretch_on_impact(normal, intensity * (0.72 if a_struck else 1.0))
		if not b_immovable:
			b.stretch_on_impact(normal, intensity * (1.0 if a_struck else 0.72))
		if a_immovable:
			a.absorb_unstoppable_hit(b, _shot_clock)
		if b_immovable:
			b.absorb_unstoppable_hit(a, _shot_clock)
	if (is_instance_valid(active_striker) and active_striker.ability == Checker.Icon.SNIPER
			and (a == active_striker or b == active_striker) and not sniper_launch_dir.is_zero_approx()):
		var other := b if a == active_striker else a
		if not other.is_immovable() and absf(sniper_launch_dir.dot(normal)) < 0.32:
			var speed := active_striker.linear_velocity.length()
			if speed > Checker.IMPACT_SPEED:
				active_striker.planar_body.linear_velocity = Checker.to_plane(
					board_pivot.global_basis.inverse() * (sniper_launch_dir * speed))
				active_striker.planar_body.angular_velocity = 0.0
	_trigger_contact(a, b, false, closing_speed)
	_trigger_contact(b, a, false, closing_speed)

func _trigger_contact(piece: Checker, other: Checker, from_ghost := false, closing_speed := 1.0) -> void:
	if piece.falling or other.falling:
		return
	var impact := from_ghost or closing_speed > 0.15
	match piece.ability:
		Checker.Icon.SNOWFLAKE:
			if (impact and not piece.freeze_used and other.side != piece.side
					and not other.is_frozen() and not other.is_intangible()):
				piece.freeze_used = true
				other.apply_freeze(run.completed_turns)
				strike_effects.impact(other.position, Vector3.UP, 0.75, Checker.Icon.SNOWFLAKE)
				scoring.on_freeze(piece, other, other.global_position + Vector3.UP * other.half_height)
		Checker.Icon.FLOATING:
			if impact and piece.can_trigger_float():
				_activate_float_takeoff(piece)
		Checker.Icon.EXPLOSIVE:
			if impact and piece.can_prime_blast():
				var power_scale := 1.0 if (piece == active_striker and not from_ghost) else 0.5
				piece.start_fuse(power_scale)
		Checker.Icon.LIGHTNING:
			if impact and not piece.lightning_used:
				piece.lightning_used = true
				lightning.append({
					"side": piece.side,
					"is_lucky": piece.icon == Checker.Icon.LUCKY,
					"next": other,
					"origin": _on_board(piece.global_position),
					"visual_origin": piece.global_position + Vector3.UP * piece.half_height,
					"seen": [],
					"delay": 0.0,
					"power": piece.zone_power,
					"total_length": 0.0,
				})
		Checker.Icon.STICKY:
			if (other.side != piece.side and not other.is_intangible()
					and not piece.glued and not other.glued):
				_stick_pieces(piece, other)
				scoring.on_sticky_attach(piece, other, other.global_position + Vector3.UP * other.half_height)
				_push(other, piece.incoming_velocity * ((piece.zone_power - 1.0) * 0.5))

func _stick_pieces(a: Checker, b: Checker) -> void:
	if a.glued or b.glued:
		return
	_space_sticky_pair(a, b, true)
	var middle := (a.planar_body.global_position + b.planar_body.global_position) * 0.5
	var axis := a.planar_body.global_position.direction_to(b.planar_body.global_position)
	var across := axis.orthogonal() * ((a.radius + b.radius) * Checker.PIXELS_PER_UNIT * 0.31)
	# Two anchors keep the edges together when either checker spins.
	var joints: Array[PinJoint2D] = []
	for anchor: Vector2 in [middle - across, middle + across]:
		var joint := PinJoint2D.new()
		add_child(joint)
		joint.global_position = anchor
		joint.node_a = joint.get_path_to(a.planar_body)
		joint.node_b = joint.get_path_to(b.planar_body)
		joints.append(joint)
	a.glued = true
	b.glued = true
	a.planar_body.sleeping = false
	b.planar_body.sleeping = false
	var slime := MeshInstance3D.new()
	slime.name = "StickySlime"
	slime.mesh = sticky_slime_mesh
	slime.custom_aabb = AABB(Vector3.ONE * -0.6, Vector3.ONE * 1.2)
	slime.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slime.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	board_pivot.add_child(slime)
	var link := {
		"bodies": [a, b],
		"joints": joints,
		"slime": slime,
		"sticky_piece": a,
		"bound_enemy": b,
		"owner": a.side,
		"created_turn": run.completed_turns,
	}
	links.append(link)
	_update_sticky_slime(link)

func _space_sticky_pair(a: Checker, b: Checker, close_gap := false) -> void:
	var offset := b.planar_body.position - a.planar_body.position
	var distance := offset.length()
	var correction := (a.radius + b.radius) * Checker.PIXELS_PER_UNIT - distance
	if absf(correction) < 0.001 or (correction < 0.0 and not close_gap):
		return
	var axis := offset / distance if distance > 0.001 else Vector2.RIGHT
	var a_immovable := a.is_immovable()
	var b_immovable := b.is_immovable()
	if a_immovable and b_immovable:
		return
	var share := 0.0 if a_immovable else (1.0 if b_immovable else b.mass / (a.mass + b.mass))
	a.planar_body.position -= axis * correction * share
	b.planar_body.position += axis * correction * (1.0 - share)
	a.sync_planar_position()
	b.sync_planar_position()

func _update_sticky_slime(link: Dictionary) -> void:
	var a: Checker = link.bodies[0]
	var b: Checker = link.bodies[1]
	var slime: MeshInstance3D = link.slime
	var start := board_pivot.to_local(a.get_global_transform_interpolated().origin)
	var end := board_pivot.to_local(b.get_global_transform_interpolated().origin)
	var flat_offset := (end - start).slide(Vector3.UP)
	var distance := flat_offset.length()
	var forward := flat_offset / distance if distance > 0.001 else Vector3.RIGHT
	# Bury both ends in the rims so the gel meets the curved sides of the checkers.
	var inset := minf((a.radius + b.radius) * 0.5 - 0.065, distance * 0.4)
	var span := end - start - forward * (inset * 2.0)
	var axis := span.normalized() if span.length_squared() > 0.000001 else forward
	var side := forward.cross(Vector3.UP)
	var up := side.cross(axis)
	var shape := Basis(side * 0.24, axis * maxf(span.length(), 0.015), up * 0.092)
	slime.transform = Transform3D(shape, start.lerp(end, 0.5))

func _release_link(index: int) -> void:
	var link := links[index]
	for joint: PinJoint2D in link.joints:
		joint.node_a = NodePath()
		joint.node_b = NodePath()
		joint.queue_free()
	for piece: Checker in link.bodies:
		piece.glued = false
	link.slime.hide()
	link.slime.queue_free()
	links.remove_at(index)

func _clear_links() -> void:
	for i in range(links.size() - 1, -1, -1):
		_release_link(i)

func _tick_effects(delta: float) -> bool:
	var armed := false
	for piece in pieces:
		if piece.fuse >= 0.0 and not piece.teleport_dropping:
			if piece.tick_fuse(delta):
				_explode(piece)
			else:
				armed = true
	for i in range(lightning.size() - 1, -1, -1):
		var chain := lightning[i]
		chain.delay -= delta
		if chain.delay <= 0.0 and not _lightning_hop(chain):
			if not chain.seen.is_empty():
				scoring.on_lightning_chain_end(
					int(chain.side),
					bool(chain.get("is_lucky", false)),
					float(chain.power),
					float(chain.get("total_length", 0.0)),
					chain.seen.size(),
					chain.visual_origin)
			lightning.remove_at(i)
	return armed or not lightning.is_empty()

func _explode(bomb: Checker) -> void:
	var power_scale := bomb.blast_power_scale
	bomb.finish_fuse(run.completed_turns)
	var center := _on_board(bomb.fuse_origin if bomb.falling else bomb.global_position)
	var blast := CheckerBlast.new()
	blast.position = board_pivot.to_local(center) + Vector3.UP * 0.038
	blast.rotation.y = bomb.rotation.y
	blast.scale = Vector3.ONE * bomb.zone_power * (1.0 if power_scale >= 0.99 else 0.72)
	blast_effects.add_child(blast)
	checker_explosion_sound.play()
	var pushed_pieces: Array[Checker] = []
	for piece in pieces:
		if piece == bomb or piece.falling or piece.is_intangible():
			continue
		var offset := _on_board(piece.global_position) - center
		var impulse := Checker.blast_velocity(offset, bomb.zone_power, power_scale)
		if impulse.length_squared() < 0.0001:
			continue
		if piece.can_trigger_float() and impulse.length() > Checker.IMPACT_SPEED:
			_activate_float_takeoff(piece)
			pushed_pieces.append(piece)
		elif not piece.is_immovable():
			_push(piece, impulse)
			pushed_pieces.append(piece)
	scoring.on_blast_explode(bomb, center + Vector3.UP * 0.08, pushed_pieces)

func _lightning_hop(chain: Dictionary) -> bool:
	var target: Checker = chain.next
	if not _can_receive_lightning(target, chain.side, chain.seen):
		target = _find_lightning_target(chain.origin, chain.side, chain.seen)
	if not target:
		return false
	if chain.seen.is_empty():
		checker_lightning_sound.play()
	var endpoint := _on_board(target.global_position)
	var hop_distance := endpoint.distance_to(chain.origin)
	chain.total_length = float(chain.get("total_length", 0.0)) + hop_distance
	var target_top := target.global_position + Vector3.UP * target.half_height
	strike_effects.lightning_arc(board_pivot.to_local(chain.visual_origin), board_pivot.to_local(target_top))
	_push(target, (endpoint - chain.origin).normalized() * (0.56 * chain.power))
	chain.seen.append(target)
	scoring.on_lightning_hop(int(chain.side), bool(chain.get("is_lucky", false)),
		float(chain.power), target, target_top, chain.seen.size())
	chain.origin = endpoint
	chain.visual_origin = target_top
	chain.next = null
	chain.delay = 0.10
	return chain.seen.size() < roundi(4.0 * chain.power)

func _can_receive_lightning(piece: Checker, source_side: int, seen: Array) -> bool:
	return (is_instance_valid(piece) and piece.side != source_side and not piece.falling
		and not piece.is_intangible() and piece not in seen)

func _find_lightning_target(_origin: Vector3, source_side: int, seen: Array) -> Checker:
	var available: Array[Checker] = []
	for piece in pieces:
		if _can_receive_lightning(piece, source_side, seen):
			available.append(piece)
	if available.is_empty():
		return null
	return available[rng.randi_range(0, available.size() - 1)]

func _process(delta: float) -> void:
	if debug_stage_requested != 0 and _can_jump_to_debug_stage():
		var stage := debug_stage_requested
		debug_stage_requested = 0
		_jump_to_debug_stage(stage)
		return
	_update_camera(delta)
	if phase not in ["menu", "loading", "defeat"]:
		_update_lilith()
	var cursor := get_viewport().get_mouse_position()
	presentation.update(delta, cursor)
	if phase == "map":
		run_map.update_hover(cursor, camera, delta)
	elif phase == "placement":
		_update_placement_marker(cursor)
	checker_trails.update_trails(delta, pieces, phase == "moving")
	for link in links:
		_update_sticky_slime(link)
	strike_effects.tick(delta)
	_update_sniper_reticle(delta)
	var armed: Array[Checker] = []
	if phase == "moving":
		for p in pieces:
			if p.fuse >= 0.0:
				armed.append(p)
	if effects_mesh.get_surface_count() > 0:
		effects_mesh.clear_surfaces()
	if armed.is_empty():
		return
	effects_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, effects_material)
	for bomb in armed:
		var position := bomb.fuse_origin if bomb.falling else bomb.get_global_transform_interpolated().origin
		var center := _on_board(position)
		var brightness := 0.54 + sin(bomb.fuse * lerpf(24.0, 8.0, bomb.fuse * 0.5)) * 0.28
		_draw_ring(center, bomb.radius * 1.22, 0.019, Color(1.0, 0.60, 0.28, brightness))
	effects_mesh.surface_end()

func _draw_ring(center: Vector3, radius: float, width: float, color: Color) -> void:
	effects_mesh.surface_set_color(color)
	for i in 32:
		var from := center + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 32.0) * radius
		var to := center + Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + 1) / 32.0) * radius
		_draw_line(effects_mesh, from, to, width)

func _contain_piece(piece: Checker, margin: float) -> void:
	var radial := piece.position.slide(Vector3.UP)
	var radius := TABLE_RADIUS - margin
	if radial.length_squared() <= radius * radius:
		return
	var normal := radial.normalized()
	var point := normal * radius + Vector3.UP * piece.position.y
	var velocity := Checker.from_plane(piece.planar_body.linear_velocity)
	velocity -= normal * maxf(velocity.dot(normal), 0.0)
	piece.place_on_board(point, piece.rotation.y)
	piece.planar_body.linear_velocity = Checker.to_plane(velocity)


func _bounce_on_rail(piece: Checker, previous: Vector3) -> void:
	if piece.hovering:
		return
	var movement := (piece.position - previous).slide(Vector3.UP)
	var distance := movement.length()
	if distance <= 0.00001:
		return
	var direction := movement / distance
	var contact := rails.trace(previous, direction, distance, piece.radius)
	if contact == null:
		return
	var normal := contact.normal
	var velocity := Checker.from_plane(piece.planar_body.linear_velocity)
	var speed := velocity.dot(normal)
	var point := previous + direction * contact.distance - normal * 0.006
	point.y = piece.position.y
	piece.place_on_board(point, piece.rotation.y)
	PhysicsServer2D.body_set_state(piece.planar_body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM,
		piece.planar_body.global_transform)
	if speed <= Rails.MIN_BOUNCE_SPEED:
		return
	var boost := not piece.rail_boost_used or piece.ability == Checker.Icon.RUBBER
	var outgoing := Rails.reflected_velocity(velocity, normal, boost)
	piece.planar_body.sleeping = false
	piece.planar_body.linear_velocity = Checker.to_plane(outgoing)
	piece.incoming_velocity = piece.linear_velocity
	piece.rail_boost_used = true
	if speed > 0.25:
		checker_hit_sound.play()
		scoring.on_rail_bounce(piece, piece.global_position + Vector3.UP * piece.half_height, _shot_clock)
		piece.stretch_on_impact(board_pivot.global_basis * normal, clampf(speed / 5.0, 0.1, 0.95))

func _resolve_board_edge(piece: Checker) -> void:
	if piece.airborne:
		_contain_piece(piece, piece.radius + 0.04)
		return
	if _is_outside_board(piece.position, 0.0):
		_eliminate(piece)

func _eliminate(piece: Checker) -> void:
	if piece == phasing_piece:
		_end_ghost_phase()
	var active_link := {}
	for link in links:
		if piece in link.bodies:
			active_link = link
			break
	if not active_link.is_empty() and piece == active_link.get("sticky_piece"):
		var bound_enemy: Checker = active_link.get("bound_enemy")
		if is_instance_valid(bound_enemy) and not bound_enemy.falling:
			scoring.register_sticky_drag_claim(
				bound_enemy,
				int(active_link.get("owner", piece.side)),
				piece.icon == Checker.Icon.LUCKY,
				piece.zone_power)
	_release_piece_links(piece)
	piece.fuse_origin = piece.global_position
	var outward := Vector3.ZERO
	if not _is_outside_board(piece.position, -piece.radius - 0.015):
		outward = board_pivot.global_basis * piece.position.slide(Vector3.UP).normalized()
	scoring.on_knockout(piece, piece.global_position + Vector3.UP * piece.half_height, active_link)
	for idx in 2:
		if sniper_targets[idx] == piece:
			sniper_targets[idx] = null
	piece.leave_board(outward)
	action_camera.fall(piece, board_pivot.global_position)
	if not shot_knockouts[piece.side]:
		shot_knockouts[piece.side] = true
		beaver_voice.react_to_knockout(piece.side == 1)


func _release_piece_links(piece: Checker) -> void:
	for i in range(links.size() - 1, -1, -1):
		if piece in links[i].bodies:
			_release_link(i)

func _start_zone_turn() -> void:
	for piece in pieces:
		if piece.falling:
			continue
		var occupied := null if piece.ignores_puddles() else zones.at(piece.position)
		piece.zone_hits = 0
		piece.zone_speed_pending = false
		piece.set_zone_power(BoardZones.POWER_MULTIPLIER
			if occupied and occupied.kind == BoardZones.Kind.POWER else 1.0)
		var size := 1.0
		if occupied:
			match occupied.kind:
				BoardZones.Kind.SHRINK: size = BoardZones.SHRINK_SCALE
				BoardZones.Kind.GROW: size = BoardZones.GROW_SCALE
				BoardZones.Kind.SPEED: piece.zone_speed_pending = true
			if occupied.kind != BoardZones.Kind.TELEPORT:
				piece.zone_hits = 1 << occupied.kind
				occupied.pulse()
		_resize_zone_piece(piece, size)


func _visit_board_zones(piece: Checker, previous: Vector3) -> bool:
	if piece.ignores_puddles():
		return false
	var visited := piece.zone_hits
	var zone := zones.first_entry(previous, piece.position, visited)
	while zone:
		visited |= 1 << zone.kind
		piece.zone_hits |= 1 << zone.kind
		zone.pulse()
		match zone.kind:
			BoardZones.Kind.TELEPORT:
				return true
			BoardZones.Kind.SPEED:
				piece.zone_speed_pending = true
			BoardZones.Kind.POWER:
				piece.set_zone_power(BoardZones.POWER_MULTIPLIER)
			BoardZones.Kind.SHRINK:
				_resize_zone_piece(piece, BoardZones.SHRINK_SCALE)
				piece.zone_hits &= ~(1 << BoardZones.Kind.GROW)
			BoardZones.Kind.GROW:
				_resize_zone_piece(piece, BoardZones.GROW_SCALE)
				piece.zone_hits &= ~(1 << BoardZones.Kind.SHRINK)
		zone = zones.first_entry(previous, piece.position, visited)
	return false


func _apply_zone_speed(piece: Checker) -> void:
	if not piece.zone_speed_pending or piece.planar_body.linear_velocity.length_squared() < 0.01:
		return
	piece.planar_body.sleeping = false
	piece.planar_body.linear_velocity *= BoardZones.SPEED_MULTIPLIER
	piece.incoming_velocity = piece.linear_velocity
	piece.zone_speed_pending = false


func _resize_zone_piece(piece: Checker, size: float) -> void:
	var radius := Checker.RADIUS * size
	if size > piece.size_scale and not piece.hovering and not _zone_position_clear(piece.position, piece, radius):
		var nearby := _nearby_zone_position(piece, radius)
		if nearby == Vector3.INF:
			return
		_reposition_zone_piece(piece, nearby)
	piece.resize_in_zone(size)


func _nearby_zone_position(piece: Checker, radius: float) -> Vector3:
	for ring in range(1, 9):
		for i in ring * 8:
			var offset := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / (ring * 8)) * (ring * 0.046)
			var point := piece.position + offset
			if _zone_position_clear(point, piece, radius):
				return point
	return Vector3.INF


func _zone_position_clear(point: Vector3, piece: Checker, radius: float) -> bool:
	if _is_outside_board(point, radius + PIECE_CLEARANCE) or rails.overlaps_disc(point, radius):
		return false
	var center := Checker.to_plane(point)
	for other in pieces:
		if other == piece or other.falling:
			continue
		var clearance := (radius + other.radius + PIECE_CLEARANCE) * Checker.PIXELS_PER_UNIT
		if other.planar_body.position.distance_squared_to(center) < clearance * clearance:
			return false
	return true


func _teleport_landing(piece: Checker) -> Vector3:
	const RANDOM_ATTEMPTS := 60
	const SPIRAL_ATTEMPTS := 40
	var limit := Rails.INNER_RADIUS - piece.radius - 0.025
	var height := PIECE_Y + piece.half_height - Checker.HALF_HEIGHT
	var angle_offset := rng.randf_range(0.0, TAU)
	for attempt in RANDOM_ATTEMPTS + SPIRAL_ATTEMPTS:
		var random_sample := attempt < RANDOM_ATTEMPTS
		var angle := rng.randf_range(0.0, TAU) if random_sample else angle_offset + attempt * 2.39996
		var area_fraction := rng.randf() if random_sample else float(attempt - RANDOM_ATTEMPTS) / SPIRAL_ATTEMPTS
		var distance := sqrt(area_fraction) * limit
		var point := Vector3(cos(angle) * distance, height, sin(angle) * distance)
		var field := zones.at(point)
		if field and field.kind == BoardZones.Kind.TELEPORT:
			continue
		if _zone_position_clear(point, piece, piece.radius):
			return point
	return Vector3.INF


func _teleport_from_zone(piece: Checker) -> void:
	var landing := _teleport_landing(piece)
	if landing == Vector3.INF:
		return
	var flash_height := BOARD_TOP + 0.022
	zones.flash(Vector3(piece.position.x, flash_height, piece.position.z), BoardZones.Kind.TELEPORT)
	_reposition_zone_piece(piece, landing)
	piece.hovering = false
	piece.begin_teleport_drop()
	zones.flash(Vector3(landing.x, flash_height, landing.z), BoardZones.Kind.TELEPORT, 0.40)


func _finish_zone_drop(piece: Checker) -> void:
	if not _zone_position_clear(piece.position, piece, piece.radius):
		var clear_point := _nearby_zone_position(piece, piece.radius)
		if clear_point == Vector3.INF:
			clear_point = _teleport_landing(piece)
		if clear_point != Vector3.INF:
			_reposition_zone_piece(piece, clear_point)
	piece.finish_teleport_drop()
	zones.flash(Vector3(piece.position.x, BOARD_TOP + 0.022, piece.position.z), BoardZones.Kind.TELEPORT)
	checker_hit_sound.play()


func _reposition_zone_piece(piece: Checker, point: Vector3) -> void:
	_release_piece_links(piece)
	piece.place_on_board(point, piece.rotation.y)
	PhysicsServer2D.body_set_state(piece.planar_body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM,
		piece.planar_body.global_transform)
	piece.reset_physics_interpolation()
	checker_trails.forget(piece)
	if piece == phasing_piece:
		ghost_previous_position = Checker.to_plane(piece.global_position)


func _physics_process(delta: float) -> void:
	if phase != "moving": return
	_shot_clock += delta
	var departures: Array[Checker] = []
	for p in pieces:
		if p.teleport_dropping:
			if not p.advance_teleport_drop(delta):
				continue
			_finish_zone_drop(p)
		if not p.falling:
			var previous := p.position
			p.sync_planar_position()
			if p.ability == Checker.Icon.SNIPER:
				p.planar_body.angular_velocity = 0.0
			var stopping_distance := INF
			if p.airborne:
				stopping_distance = maxf(_edge_distance(p.global_position, p.linear_velocity.normalized(), p.radius + 0.04), 0.04)
			p.apply_slide_friction(delta, stopping_distance)
			_bounce_on_rail(p, previous)
			if _visit_board_zones(p, previous):
				departures.append(p)
			_apply_zone_speed(p)
	_resolve_contacts()
	for piece in departures:
		_teleport_from_zone(piece)
	var pending := _tick_effects(delta)
	for link in links:
		_space_sticky_pair(link.bodies[0], link.bodies[1])
	var moving := false
	var falling := false
	for i in range(pieces.size() - 1, -1, -1):
		var p := pieces[i]
		if p.teleport_dropping:
			moving = true
			continue
		if not p.falling:
			_resolve_board_edge(p)
			if not p.falling:
				var height := PIECE_Y + p.half_height - Checker.HALF_HEIGHT + (FLOAT_HEIGHT if p.airborne else 0.0)
				p.global_position.y = move_toward(p.global_position.y, height, FLOAT_LIFT_SPEED * delta)
		if p.falling:
			if p.animate_fall(delta, TABLE_TOP, TABLE_RADIUS, FLOOR_Y, ROOM_FLOOR):
				if p.visible:
					p.hide()
					action_camera.forget_fall(p)
				if p.fuse < 0.0:
					pieces.remove_at(i)
					p.queue_free()
					continue
			falling = true
		else:
			p.incoming_velocity = p.linear_velocity
			moving = moving or p.is_in_motion()
	if (phasing_piece != null and not phasing_piece.teleport_dropping
			and phasing_piece.linear_velocity.length_squared() <= Checker.REST_SPEED_SQUARED):
		_materialize_ghost()
		_reset_stillness()
		return
	if moving or falling or pending or not _rest_poses_are_stable():
		_reset_stillness()
		return
	still_time += delta
	if still_time < TURN_REST_TIME or action_camera.mode != action_camera.Mode.IDLE:
		return
	_finish_shot()

func _reset_stillness() -> void:
	still_time = 0.0
	rest_poses.clear()

func _rest_poses_are_stable() -> bool:
	for p in pieces:
		var pose := p.global_transform
		if not rest_poses.has(p):
			rest_poses[p] = pose
			continue
		var rest_pose := rest_poses[p]
		var drift := pose.origin - rest_pose.origin
		if drift.length_squared() > 0.006 * 0.006:
			return false
		var angle := pose.basis.get_rotation_quaternion().angle_to(rest_pose.basis.get_rotation_quaternion())
		if absf(angle) > deg_to_rad(3.0):
			return false
	return true

func _find_ghost_landing(piece: Checker) -> Vector3:
	var origin := piece.global_position
	if _ghost_landing_is_clear(origin, piece):
		return origin
	const SEARCH_STEP := Checker.RADIUS / 3.0
	var search_rings := ceili(TABLE_RADIUS * 2.4 / SEARCH_STEP)
	for ring in range(1, search_rings + 1):
		for i in ring * 8:
			var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / (ring * 8))
			var point := origin + direction * (SEARCH_STEP * ring)
			if _ghost_landing_is_clear(point, piece):
				return point
	return origin

func _ghost_landing_is_clear(position: Vector3, piece: Checker) -> bool:
	if _is_off_board(position) or rails.overlaps_disc(board_pivot.to_local(position), piece.radius):
		return false
	for other in pieces:
		if other == piece or other.falling or other.is_intangible():
			continue
		var offset := (other.global_position - position).slide(Vector3.UP)
		var clearance := piece.radius + other.radius + PIECE_CLEARANCE
		if offset.length_squared() < clearance * clearance:
			return false
	return true

func _activate_float_takeoff(piece: Checker) -> void:
	if not piece.can_trigger_float():
		return
	_release_piece_links(piece)
	var radial := piece.position.slide(Vector3.UP)
	var safe_limit := TABLE_RADIUS - piece.radius - 0.04
	if radial.length_squared() > safe_limit * safe_limit:
		var clamped := radial.normalized() * safe_limit
		piece.place_on_board(Vector3(clamped.x, piece.position.y, clamped.z), piece.rotation.y)
		PhysicsServer2D.body_set_state(piece.planar_body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM,
			piece.planar_body.global_transform)
	piece.stop_motion()
	piece.begin_airborne(run.completed_turns)
	strike_effects.impact(piece.position, Vector3.UP, 0.55, Checker.Icon.FLOATING)

func _land_airborne_piece(piece: Checker, mid_shot: bool) -> void:
	if not is_instance_valid(piece) or not piece.airborne:
		return
	if not _zone_position_clear(piece.position, piece, piece.radius):
		var nearby := _nearby_zone_position(piece, piece.radius)
		if nearby != Vector3.INF:
			_reposition_zone_piece(piece, nearby)
	var cooldown_until := run.completed_turns + (2 if mid_shot else 1)
	piece.end_airborne(cooldown_until)
	piece.position.y = PIECE_Y + piece.half_height - Checker.HALF_HEIGHT
	piece.reset_physics_interpolation()

func _build_sniper_reticle() -> void:
	sniper_reticle = Node3D.new()
	sniper_reticle.name = &"SniperReticle"
	sniper_reticle.hide()
	board_pivot.add_child(sniper_reticle)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("ff5c3a")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.render_priority = 25
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ground_ring := TorusMesh.new()
	ground_ring.inner_radius = 0.205
	ground_ring.outer_radius = 0.235
	ground_ring.rings = 32
	ground_ring.ring_segments = 8
	var ground_node := Props.mesh(sniper_reticle, ground_ring, mat, Vector3(0.0, 0.025, 0.0))
	ground_node.scale = Vector3(1.0, 0.28, 1.0)
	ground_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var overhead := Node3D.new()
	overhead.name = &"OverheadCrosshair"
	overhead.position.y = 0.27
	sniper_reticle.add_child(overhead)
	var sky_ring := TorusMesh.new()
	sky_ring.inner_radius = 0.088
	sky_ring.outer_radius = 0.114
	sky_ring.rings = 28
	sky_ring.ring_segments = 8
	var sky_node := Props.mesh(overhead, sky_ring, mat, Vector3.ZERO)
	sky_node.scale = Vector3(1.0, 0.34, 1.0)
	sky_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dot := SphereMesh.new()
	dot.radius = 0.022
	dot.height = 0.044
	var dot_node := Props.mesh(overhead, dot, mat, Vector3.ZERO)
	dot_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tick := BoxMesh.new()
	tick.size = Vector3(0.020, 0.010, 0.072)
	for i in 4:
		var angle := PI * 0.5 * float(i)
		var g_tick := Props.mesh(sniper_reticle, tick, mat, Vector3(sin(angle) * 0.245, 0.025, cos(angle) * 0.245))
		g_tick.rotation.y = angle
		g_tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s_tick := Props.mesh(overhead, tick, mat, Vector3(sin(angle) * 0.128, 0.0, cos(angle) * 0.128))
		s_tick.rotation.y = angle
		s_tick.scale = Vector3(0.85, 0.85, 0.72)
		s_tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _refresh_sniper_target(for_side: int) -> void:
	var has_sniper := false
	var enemies: Array[Checker] = []
	for piece in pieces:
		if not is_instance_valid(piece) or piece.falling:
			continue
		if piece.side == for_side:
			if piece.ability == Checker.Icon.SNIPER:
				has_sniper = true
		else:
			enemies.append(piece)
	if not has_sniper or enemies.is_empty():
		sniper_targets[for_side] = null
		return
	var current: Checker = sniper_targets[for_side]
	if is_instance_valid(current) and current in enemies:
		return
	sniper_targets[for_side] = enemies[rng.randi_range(0, enemies.size() - 1)]

func _update_sniper_reticle(delta: float) -> void:
	if not is_instance_valid(sniper_reticle):
		return
	var target: Checker = sniper_targets[turn]
	var show_reticle := (is_instance_valid(target) and not target.falling
		and (phase in ["aim", "player_strike", "windup"]
			or (phase == "moving" and is_instance_valid(active_striker)
				and active_striker.ability == Checker.Icon.SNIPER)))
	if not show_reticle:
		sniper_reticle.hide()
		return
	_sniper_reticle_clock += delta
	var aimed := is_instance_valid(selected) and selected.ability == Checker.Icon.SNIPER
	sniper_reticle.show()
	sniper_reticle.position = Vector3(target.position.x, target.position.y, target.position.z)
	sniper_reticle.rotation.y += delta * (2.1 if aimed else 1.2)
	var pulse := (1.12 if aimed else 1.0) + 0.08 * sin(_sniper_reticle_clock * 5.2)
	sniper_reticle.scale = Vector3.ONE * pulse
	var overhead := sniper_reticle.get_node_or_null("OverheadCrosshair") as Node3D
	if overhead:
		overhead.position.y = 0.25 + sin(_sniper_reticle_clock * 3.4) * 0.025

func _materialize_ghost() -> void:
	var piece := phasing_piece
	var destination := _find_ghost_landing(piece)
	var push_reach := 0.24 * piece.zone_power
	for other in pieces:
		if other == piece or other.falling or other.is_intangible():
			continue
		var offset := (other.global_position - piece.global_position).slide(Vector3.UP)
		var clearance := piece.radius + other.radius + push_reach
		var depth := clearance - offset.length()
		if depth > 0.0:
			var direction := offset.normalized()
			if direction.is_zero_approx():
				direction = (other.global_position - destination).slide(Vector3.UP).normalized()
			if direction.is_zero_approx():
				direction = Vector3.FORWARD
			_push(other, direction * lerpf(0.32, 1.35, depth / clearance))
	piece.place_on_board(board_pivot.to_local(destination), piece.rotation.y)
	PhysicsServer2D.body_set_state(piece.planar_body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM,
		piece.planar_body.global_transform)
	checker_trails.forget(piece)
	piece.reset_physics_interpolation()
	piece.stop_motion()
	strike_effects.impact(board_pivot.to_local(destination), Vector3.UP, 0.45, Checker.Icon.GHOST)
	_end_ghost_phase()

func _end_ghost_phase() -> void:
	if is_instance_valid(phasing_piece):
		phasing_piece.end_ghost_phase()
	phasing_piece = null
	ghost_contacts.clear()

func _finish_shot() -> void:
	action_camera.restore()
	run.finish_turn()
	contacts.clear()
	if is_instance_valid(active_striker):
		active_striker.unstoppable_attacking = false
		active_striker.sync_unstoppable_freeze()
	scoring.on_shot_end(pieces, links, run.completed_turns)
	var sides_on_board := 0
	for piece in pieces:
		if not piece.falling:
			piece.tick_freeze_turn(turn, run.completed_turns)
			if piece.should_land_airborne(run.completed_turns):
				_land_airborne_piece(piece, false)
			piece.tick_cooldowns(run.completed_turns)
			piece.stop_motion()
			piece.sync_unstoppable_freeze()
			sides_on_board |= 1 << piece.side
	active_striker = null
	sniper_launch_dir = Vector3.ZERO
	if sides_on_board != 3:
		phase = "round_end"
		var result: Run.RoundResult
		if sides_on_board == 1:
			result = Run.RoundResult.PLAYER
		elif sides_on_board == 2:
			result = Run.RoundResult.BEAVER
		else:
			result = run.round_result()
		_resolve_round(result)
		return
	if run.round_is_decided():
		phase = "round_end"
		_resolve_round(run.round_result())
		return
	turn = 1 - turn
	_begin_turn()


func _begin_round_play() -> void:
	background_music.stage(run.stage, RunMap.BOSS_STEP, run.is_elite())
	if round_title_tween != null:
		round_title_tween.kill()
	round_title.text = "%s\nРаунд %d из %d" % [run.challenge(), run.round_number(), run.round_limit()]
	round_title.scale = Vector2(0.75, 0.55)
	round_title.rotation_degrees = -7.0
	round_title.modulate.a = 0.0
	round_title.show()
	round_title_tween = round_title.create_tween().set_ignore_time_scale(true).set_parallel()
	round_title_tween.tween_property(round_title, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	round_title_tween.tween_property(round_title, "rotation_degrees", 0.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	round_title_tween.tween_property(round_title, "modulate:a", 1.0, 0.13)
	round_title_tween.chain().tween_interval(0.72)
	round_title_tween.chain().tween_property(round_title, "scale", Vector2(1.16, 0.78), 0.29).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	round_title_tween.tween_property(round_title, "rotation_degrees", 4.0, 0.29)
	round_title_tween.tween_property(round_title, "modulate:a", 0.0, 0.29).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	round_title_tween.chain().tween_callback(round_title.hide)
	_begin_turn()


func _begin_turn() -> void:
	match_hud.show()
	for piece in pieces:
		if not piece.falling and piece.side == turn:
			piece.roll_lucky_ability(rng, run.completed_turns)
	_start_zone_turn()
	_refresh_sniper_target(turn)
	var has_own_piece := false
	var can_act := false
	for piece in pieces:
		if not piece.falling and piece.side == turn:
			has_own_piece = true
			if not piece.is_frozen():
				can_act = true
				break
	if has_own_piece and not can_act:
		_skip_frozen_turn()
		return
	if turn == 1:
		_bot_shoot()
	else:
		phase = "aim"


func _skip_frozen_turn() -> void:
	phase = "frozen_skip"
	_show_round_banner("Все шашки заморожены!")
	await get_tree().create_timer(0.85).timeout
	if phase != "frozen_skip":
		return
	_finish_shot()


func _resolve_round(result: Run.RoundResult) -> void:
	run.finish_round(result)
	match_hud.show_result(result, run.round_results)
	await get_tree().create_timer(0.68).timeout

	match run.level_state():
		Run.LevelState.PLAYING:
			await _advance_with_blink(false)
			return
		Run.LevelState.DRAW_REPLAY:
			_show_round_banner("Ничья!\nБой начинается заново")
			await get_tree().create_timer(1.15).timeout
			run.reset_current_battle()
			await _advance_with_blink(false)
			return
		Run.LevelState.LOST:
			var unlocked_after_loss := false if debug_run else profile.grant_run_unlock()
			defeat_notice = "Этап %d/%d · победы %d" % [run.stage, RunMap.ROW_COUNT, run.victories()]
			if unlocked_after_loss:
				defeat_notice += "   ·   Можно открыть новую шашку!"
			_show_defeat()
			return

	background_music.result(true)
	run_map.complete_node(run.current_node_id)
	if run.is_miniboss or run.is_boss:
		await _show_relic_banner()
	if run.is_boss:
		var unlocked_after_win := false if debug_run else profile.grant_run_unlock()
		var win_notice := "Босс повержен! Вам дался релик!"
		if unlocked_after_win:
			win_notice += "   ·   Можно открыть новую шашку!"
		await _return_to_menu(win_notice)
		return

	reward_note = "Бой %d/%d пройден" % [run.stage, RunMap.ROW_COUNT]
	if run.is_miniboss:
		reward_note += "   ·   Вам дался релик!"
	reward_choices = run.offer(profile.abilities(), rng)
	_show_rewards()


func _show_round_banner(text_value: String) -> void:
	if round_title_tween != null:
		round_title_tween.kill()
	round_title.text = text_value
	round_title.scale = Vector2(0.75, 0.55)
	round_title.rotation_degrees = -5.0
	round_title.modulate.a = 0.0
	round_title.show()
	round_title_tween = round_title.create_tween().set_ignore_time_scale(true).set_parallel()
	round_title_tween.tween_property(round_title, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	round_title_tween.tween_property(round_title, "rotation_degrees", 0.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	round_title_tween.tween_property(round_title, "modulate:a", 1.0, 0.14)
	round_title_tween.chain().tween_interval(0.55)
	round_title_tween.chain().tween_property(round_title, "modulate:a", 0.0, 0.25)
	round_title_tween.chain().tween_callback(round_title.hide)


func _show_relic_banner() -> void:
	relic_banner_label.text = "Вам дался релик!"
	relic_banner.modulate.a = 0.0
	relic_banner.show()
	var tween := relic_banner.create_tween().set_ignore_time_scale(true)
	tween.tween_property(relic_banner, "modulate:a", 1.0, 0.22)
	tween.tween_interval(1.25)
	tween.tween_property(relic_banner, "modulate:a", 0.0, 0.25)
	await tween.finished
	relic_banner.hide()


func _show_map(drop_delay := 0.04) -> void:
	phase = "map"
	beaver_voice.fade_out(0.30)
	background_music.stage(run_map.current_step(), RunMap.BOSS_STEP)
	_end_player_drag()
	_clear_round()
	rails.set_slots([])
	match_hud.hide()
	beaver.hide()
	_set_elite_atmosphere(false)
	board_pivot.rotation.y = 0.0
	camera_view_target = 0.74
	run_map.show()
	run_map.present_step(drop_delay)
	_on_map_node_hovered({})
	map_tooltip.show()


func _play_map_sound(stream: AudioStream, volume_db: float, pitch: float) -> void:
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.bus = &"SFX"
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _on_map_token_landed(node: Dictionary, bounce_index: int) -> void:
	if phase != "map":
		return
	if bounce_index == 0:
		if node.kind == "boss":
			_play_map_sound(checker_strike_sound.stream, 1.0, 0.72)
			_play_map_sound(checker_hit_sound.stream, 0.0, 0.68)
		elif node.kind == "chest":
			_play_map_sound(checker_hit_sound.stream, -1.0, 1.12)
		else:
			_play_map_sound(checker_hit_sound.stream, -1.5, rng.randf_range(0.88, 1.04))
	else:
		_play_map_sound(checker_hit_sound.stream, -10.5, rng.randf_range(1.06, 1.18))


func _rounds_word(count: int) -> String:
	return "раунд" if count == 1 else ("раунда" if count in [2, 3, 4] else "раундов")


func _on_map_node_hovered(node: Dictionary) -> void:
	if phase != "map":
		return
	if node.is_empty():
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		if run_map.is_boss_step():
			map_tooltip_title.text = "Этап %d/%d · Финальный босс" % [run_map.current_step(), RunMap.ROW_COUNT]
			map_tooltip_detail.text = "Наведи на большую фишку босса на столе и нажми, чтобы начать решающий бой."
		else:
			map_tooltip_title.text = "Этап %d/%d · Выбери фишку" % [run_map.current_step(), RunMap.ROW_COUNT]
			map_tooltip_detail.text = "Наведи на одну из трёх фишек на столе и нажми, чтобы выбрать."
		return
	var available := bool(node.get("available", false))
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if available else Input.CURSOR_ARROW)
	if node.kind == "chest":
		map_tooltip_title.text = "Золотой сундук · Этап %d/%d" % [node.step, RunMap.ROW_COUNT]
		map_tooltip_detail.text = "Выбор из 3 усилений шашек." + (" Нажми, чтобы открыть." if available else "")
		return
	var prefix := "Бой"
	if node.kind == "miniboss":
		prefix = "Мини-босс (релик)"
	elif node.kind == "boss":
		prefix = "БОСС (релик)"
	map_tooltip_title.text = "%s · %s (%d/%d)" % [prefix, node.rival_name, node.step, RunMap.ROW_COUNT]
	var rounds: int = node.round_limit
	map_tooltip_detail.text = "Стратегия: «%s» · %d шашек · %d %s\n%s" % [
		node.strategy_name, node.enemy_positions.size(), rounds, _rounds_word(rounds), node.strategy_desc
	]


func _on_map_node_selected(node: Dictionary) -> void:
	if phase != "map":
		return
	phase = "transition"
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	_play_map_sound(checker_hit_sound.stream, -2.5, 1.16)
	await run_map.play_pick_animation(node.id)
	run_map.deactivate()
	run_map.hide()
	map_tooltip.hide()
	if node.kind == "chest":
		run_map.complete_node(node.id)
		reward_choices = run.offer(profile.abilities(), rng)
		reward_note = "Сундук · Выбери усиление шашки"
		_show_rewards()
		return
	run.set_encounter(node)
	await _blink(true)
	_switch_opponent()
	beaver.show()
	_prepare_round()
	camera_view = OPENING_VIEW
	camera_view_target = OPENING_VIEW
	cursor_camera_offset = Vector2.ZERO
	camera.transform = _table_camera_transform()
	await _blink(false)
	_begin_round_play()


func _find_case_lid() -> Node3D:
	return reward_case.find_child("LidPivot", true, false) as Node3D


func _ensure_reward_case() -> void:
	if is_instance_valid(reward_case):
		return
	reward_case = REWARD_CASE_SCENE.instantiate() as Node3D
	add_child(reward_case)
	reward_case.position = REWARD_CASE_POSITION
	reward_case.rotation = REWARD_CASE_ROTATION
	reward_case.scale = Vector3.ONE * REWARD_CASE_SCALE
	reward_case_lid = _find_case_lid()


func _reward_camera_transform() -> Transform3D:
	var area := get_viewport().get_visible_rect().size
	var aspect := area.x / maxf(area.y, 1.0)
	var target := REWARD_CASE_POSITION + Vector3(0.0, 0.14, -0.05)
	var distance := maxf(1.0, 1.45 / aspect)
	var vantage := target + Vector3(0.0, 1.38, 1.05) * distance
	return Transform3D(Basis.IDENTITY, vantage).looking_at(target)


func _show_rewards() -> void:
	phase = "reward"
	beaver_voice.fade_out(0.40)
	background_music.menu()
	match_hud.hide()
	_clear_round()
	_ensure_reward_case()
	reward_case.position = REWARD_CASE_POSITION
	reward_case.rotation = REWARD_CASE_ROTATION
	reward_case.scale = Vector3.ONE * REWARD_CASE_SCALE
	if is_instance_valid(reward_case_lid):
		reward_case_lid.rotation.x = 0.0
	reward_case.show()
	presentation.show_rewards(reward_choices, reward_note, reward_case)
	var reveal := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	reveal.tween_property(camera, "transform", _reward_camera_transform(), 0.65)
	if is_instance_valid(reward_case_lid):
		reveal.tween_property(reward_case_lid, "rotation:x", REWARD_CASE_OPEN_ANGLE, 0.48).set_delay(0.14)
	await reveal.finished
	presentation.enable_rewards()


func _hide_rewards() -> void:
	presentation.hide_rewards()
	var reverse := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if is_instance_valid(reward_case_lid):
		reverse.tween_property(reward_case_lid, "rotation:x", 0.0, 0.28)
	reverse.tween_property(camera, "transform", _table_camera_transform(), 0.38)
	await reverse.finished
	reward_case.hide()


func _choose_reward(index: int) -> void:
	if phase != "reward" or index < 0 or index >= reward_choices.size():
		return
	phase = "reward_transition"
	pending_reward = reward_choices[index]
	if pending_reward.kind == Run.Reward.RAIL:
		run.rail_slots.append(PURCHASED_RAIL_SLOTS[run.rail_slots.size()])
		pending_reward = {}
		await _hide_rewards()
		await _return_to_map_with_blink()
		return
	_prepare_player_placement_board()
	camera_view_target = 0.89
	await _hide_rewards()
	phase = "placement"
	placement_hint.text = _placement_message()
	placement_hint.show()
	if pending_reward.kind == Run.Reward.ABILITY:
		for piece in pieces:
			piece.show_turn_aura(true)


func _prepare_player_placement_board() -> void:
	_clear_round()
	rails.set_slots(run.rail_slots)
	for slot in run.positions.size():
		_make_piece(0, run.roster[slot], run.positions[slot], slot)


func _build_placement_marker() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.88
	ring.outer_radius = 1.0
	ring.rings = 32
	ring.ring_segments = 12
	placement_material = StandardMaterial3D.new()
	placement_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	placement_marker = Props.mesh(board_pivot, ring, placement_material, Vector3.ZERO)
	placement_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	placement_marker.hide()


func _placement_message() -> String:
	match pending_reward.kind:
		Run.Reward.ABILITY:
			return "Выбери свою шашку для усиления · Esc — к наградам"
		Run.Reward.PUDDLE:
			return "Выбери свободное место для лужи · Esc — к наградам"
		_:
			return "Щёлкни по свободному месту на своей половине · Esc — к наградам"


func _table_point(cursor: Vector2) -> Variant:
	var top := Plane(Vector3.UP, board_pivot.global_position.y + TABLE_TOP)
	var world: Variant = top.intersects_ray(camera.project_ray_origin(cursor), camera.project_ray_normal(cursor))
	return board_pivot.to_local(world) if world != null else null


func _placement_space_clear(point: Vector3, puddle: bool) -> bool:
	var radius := PUDDLE_CLEARANCE if puddle else Checker.RADIUS
	if _is_outside_board(point, radius + 0.10) or rails.overlaps_disc(point, radius + 0.03):
		return false
	if not puddle and point.z < 0.18:
		return false
	for piece in pieces:
		var separation := radius + piece.radius + 0.11
		if point.slide(Vector3.UP).distance_to(piece.position.slide(Vector3.UP)) < separation:
			return false
	for field in zones.fields:
		if Vector2(point.x, point.z).distance_to(field.center) < radius + PUDDLE_CLEARANCE + 0.03:
			return false
	return true


func _upgrade_target(cursor: Vector2) -> Checker:
	var piece := _piece_hit(cursor).get("collider") as Checker
	if piece and piece.side == 0 and piece.icon != pending_reward.effect:
		return piece
	return null


func _update_placement_marker(cursor: Vector2) -> void:
	var point: Variant
	var radius := Checker.RADIUS + 0.05
	var valid := false
	if pending_reward.kind == Run.Reward.ABILITY:
		var target := _upgrade_target(cursor)
		if target:
			point = target.position
			valid = true
	else:
		var puddle: bool = pending_reward.kind == Run.Reward.PUDDLE
		radius = PUDDLE_CLEARANCE if puddle else radius
		point = _table_point(cursor)
		if point != null and not _is_outside_board(point, 0.0):
			valid = _placement_space_clear(point, puddle)
		else:
			point = null
	placement_marker.visible = point != null
	if point != null:
		placement_marker.position = Vector3(point.x, TABLE_TOP + 0.015, point.z)
		placement_marker.scale = Vector3(radius, 0.12, radius)
		placement_material.albedo_color = Color("a6efa4") if valid else Color("e27660")
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if valid else Input.CURSOR_ARROW)


func _place_reward(cursor: Vector2) -> bool:
	if pending_reward.kind == Run.Reward.ABILITY:
		var piece := _upgrade_target(cursor)
		if not piece:
			return false
		run.roster[piece.slot] = pending_reward.effect
	else:
		var puddle: bool = pending_reward.kind == Run.Reward.PUDDLE
		var hit: Variant = _table_point(cursor)
		if hit == null or not _placement_space_clear(hit, puddle):
			return false
		var point: Vector3 = hit
		if puddle:
			run.puddles.append({"effect": pending_reward.effect, "position": point, "angle": rng.randf_range(0.0, TAU)})
		else:
			run.positions.append(Vector3(point.x, PIECE_Y, point.z))
			run.roster.append(Checker.Icon.NONE)
	_leave_placement()
	_return_to_map_with_blink()
	return true


func _return_to_map_with_blink() -> void:
	phase = "transition"
	await _blink(true)
	_show_map(0.14)
	camera_view = 0.74
	camera_view_target = 0.74
	cursor_camera_offset = Vector2.ZERO
	camera.transform = _table_camera_transform()
	await _blink(false)


func _leave_placement() -> void:
	placement_marker.hide()
	placement_hint.hide()
	pending_reward = {}
	for piece in pieces:
		piece.show_turn_aura(false)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _cancel_placement() -> void:
	_leave_placement()
	_show_rewards()


func _can_jump_to_debug_stage() -> bool:
	return (phase in ["aim", "placement", "map"]
		or (phase == "menu" and presentation.mode == "menu")
		or (phase == "reward" and presentation.rewards_are_ready()))


func _jump_to_debug_stage(stage: int) -> void:
	if phase == "menu":
		await _start_run(stage)
		return
	var previous_phase := phase
	phase = "transition"
	beaver_voice.fade_out(0.20)
	_end_player_drag()
	run_map.deactivate()
	run_map.hide()
	map_tooltip.hide()
	if previous_phase == "reward":
		await _hide_rewards()
	elif previous_phase == "placement":
		_leave_placement()
	await _blink(true)
	debug_run = true
	_prepare_opening_round(stage)
	beaver.show()
	cursor_camera_offset = Vector2.ZERO
	camera.transform = _table_camera_transform()
	camera.fov = TABLE_FOV
	await _blink(false)
	_begin_round_play()


func _advance_with_blink(next_opponent: bool) -> void:
	phase = "transition"
	beaver_voice.fade_out(0.18 if next_opponent else 0.28)
	await _blink(true)
	if next_opponent:
		run.advance_opponent()
		_switch_opponent()
	_prepare_round()
	camera_view = OPENING_VIEW
	camera_view_target = OPENING_VIEW
	cursor_camera_offset = Vector2.ZERO
	camera.transform = _table_camera_transform()
	await _blink(false)
	_begin_round_play()


func _show_defeat() -> void:
	phase = "defeat"
	beaver_voice.fade_out(0.40)
	background_music.result(false)
	_end_player_drag()
	if round_title_tween != null:
		round_title_tween.kill()
	round_title.hide()
	match_hud.hide()
	if defeat_notice.is_empty():
		defeat_notice = "Уровень %d · победы %d/%d" % [run.stage, run.victories(), run.wins_required()]
	defeat_screen.show_defeat(run.stage, run.challenge(), run.victories(), run.wins_required(), run.scores)


func _on_defeat_return() -> void:
	if phase != "defeat":
		return
	await _return_to_menu(defeat_notice, 0.0)


func _return_to_menu(notice: String, delay := 0.40) -> void:
	phase = "transition"
	beaver_voice.fade_out(0.35)
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	await _blink(true)
	defeat_screen.dismiss()
	_clear_round()
	rails.set_slots([])
	match_hud.hide()
	_show_menu(notice)
	await _blink(false)


func _blink(closing: bool) -> void:
	var motion := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_method(_set_blink, 0.0 if closing else 1.0, 1.0 if closing else 0.0,
		0.18 if closing else 0.24)
	await motion.finished



func _bot_shoot() -> void:
	phase = "windup"
	await beaver.wait_for_stance()
	if phase != "windup":
		return
	var elite := run.is_elite()
	var shot := await shot_planner.choose(beaver, board_pivot, rails, zones, pieces,
		SHOT_IMPULSE, run.ai_skill(), run.completed_turns, rng, elite, sniper_targets[1])
	if phase != "windup":
		return
	if shot == null:
		_begin_shot_resolution()
		return
	var piece := shot.piece
	if is_instance_valid(piece) and not piece.is_queued_for_deletion():
		beaver_voice.speak_if_idle(&"aim")
		var ready := await beaver.wind_up(piece.global_position, shot.direction, shot.setup, piece.size_scale)
		if phase != "windup":
			if ready:
				beaver.recover()
			return
		if ready and is_instance_valid(piece) and not piece.is_queued_for_deletion():
			var hit := await beaver.strike(piece.global_position, shot.direction, piece.size_scale)
			if phase != "windup":
				beaver.recover()
				return
			if hit and is_instance_valid(piece) and not piece.is_queued_for_deletion():
				_shoot(piece, shot.direction, shot.strength)
				beaver.recover(shot.direction)
				return
		if ready:
			await beaver.recover()
	if phase != "windup":
		return
	_begin_shot_resolution()
