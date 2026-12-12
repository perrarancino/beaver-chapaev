extends Node3D

signal play_requested
signal reward_selected(index: int)

enum MenuItem { ROGUELIKE, FRIENDS, CHECKERS, SETTINGS }

const Run := preload("res://checker_run.gd")
const Props := preload("res://checker_props.gd")
const Profile := preload("res://checker_profile.gd")
const Zones := preload("res://board_zones.gd")
const CatalogIcon := preload("res://checker_catalog_icon.gd")
const FONT := preload("res://assets/fonts/FF_troublemarker.otf")
const WARM_WHITE := Color("ffead0")
const GOLD := Color("efbd7b")
const PLAQUE_SIZE := Vector2(1.65, 0.42)
const ENGRAVING_RESOLUTION := Vector2i(768, 192)
const PLAQUE_HITBOX := AABB(
	Vector3(-PLAQUE_SIZE.x * 0.5, -PLAQUE_SIZE.y * 0.5, Props.PLAQUE_BACK),
	Vector3(PLAQUE_SIZE.x, PLAQUE_SIZE.y, Props.PLAQUE_FRONT - Props.PLAQUE_BACK))
const CASE_FONT := preload("res://assets/fonts/PT_Serif-Web-Bold.ttf")
const REWARD_SPACING := 0.49
const REWARD_WELL_Y := 0.095
const REWARD_HITBOX := AABB(Vector3(-0.20, -0.02, -0.20), Vector3(0.40, 0.30, 0.40))
const MENU_DEPTH := 0.95
const MENU_SCALE := 0.26
const ACTIVE_MENU_ITEMS := [MenuItem.ROGUELIKE, MenuItem.CHECKERS, MenuItem.SETTINGS]
const CATALOG_ITEM_SIZE := Vector2(104, 103)
const CATALOG_ITEM_GAP := 12
const CATALOG_SECTION_GAP := 30

var camera: Camera3D
var profile: Profile
var mode := ""
var _group: Node3D
var _items: Array[Dictionary] = []
var _hearth_light: OmniLight3D
var _menu_firelight: OmniLight3D
var _interface: CanvasLayer
var _page: Control
var _catalog_scroll: ScrollContainer
var _clock := 0.0
var _focus := -1
var _hovered := -1
var _accepting := false
var _notice := ""
var _reward_panel: PanelContainer
var _reward_title: Label
var _reward_detail: Label
var _reward_note := ""
var _well_rim_mats: Array[BaseMaterial3D] = []
var _case_active_slot := -1
var _shop_rng := RandomNumberGenerator.new()
var _catalog_entries: Array[Dictionary] = []
var _catalog_status: Label
var _catalog_unlock_btn: Button
var _catalog_detail: Label
var _rolling_unlock := false


func setup(view: Camera3D, wallet: Profile, hearth_light: OmniLight3D) -> void:
	_shop_rng.randomize()
	camera = view
	profile = wallet
	_hearth_light = hearth_light
	_menu_firelight = _prop_light(Vector3.ZERO, _hearth_light.light_color, 0.0)
	_menu_firelight.omni_range = 1.68
	_menu_firelight.omni_attenuation = 1.4
	_menu_firelight.hide()
	_interface = CanvasLayer.new()
	_interface.layer = 3
	add_child(_interface)
	get_viewport().size_changed.connect(_layout)


func _prop_light(point: Vector3, color: Color, energy: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = point
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.light_cull_mask = Props.PROP_LAYER
	lamp.omni_range = 5.0
	add_child(lamp)
	return lamp


func show_menu(notice := "") -> void:
	_clear_page()
	_new_group()
	_notice = notice
	mode = "menu"
	_group.position.z = -MENU_DEPTH
	var names := ["Рогалик", "With Friends", "Шашки", "Настройки"]
	var rows := [0.59, 0.10, -0.52, -1.00]
	for i in names.size():
		var item := Node3D.new()
		item.position = Vector3(0, rows[i], 0)
		_group.add_child(item)
		item.rotation = Vector3(-0.075, 0.15 + i * 0.021, (i - 1) * 0.018)
		var engraving := _engraving_mask(item, names[i])
		var wood := Props.plaque(item, PLAQUE_SIZE, engraving, float(i) * 5.3)
		if i == MenuItem.FRIENDS:
			wood.set_shader_parameter("brightness", 0.72)
		_items.append({"node": item, "wood": wood, "highlight": 0.0, "rest": item.rotation})
	_sign(_group, "Скоро", Vector3(0, -0.21, 0), 0.0026, GOLD)
	if not notice.is_empty():
		_sign(_group, notice, Vector3(-0.2, -1.32, 0), 0.0034, GOLD)
	Props.overlay_layers(_group)
	_layout()
	_menu_firelight.show()
	_update_firelight()
	_accepting = true


func _update_firelight() -> void:
	# Reproject the room's firelight onto the near plane where the wooden signs sit.
	var projected := camera.unproject_position(_hearth_light.global_position)
	var point := camera.to_local(camera.project_position(projected, 0.62))
	point.x += 0.017 * sin(_clock * 3.8)
	point.y += 0.023 * sin(_clock * 5.6 + 0.5)
	var shimmer := 1.0 + 0.077 * sin(_clock * 9.3) + 0.032 * sin(_clock * 17.8 + 0.8)
	var intensity := maxf(0.0, (_hearth_light.light_energy - 1.48) * 1.02) * shimmer
	_menu_firelight.position = point
	_menu_firelight.light_energy = intensity * 1.10
	for item in _items:
		var wood: ShaderMaterial = item.wood
		wood.set_shader_parameter("fire_point", point)
		wood.set_shader_parameter("fire_energy", intensity)


func _engraving_mask(parent: Node, title: String) -> Texture2D:
	var canvas := SubViewport.new()
	canvas.name = &"EngravingMask"
	canvas.size = ENGRAVING_RESOLUTION
	canvas.disable_3d = true
	canvas.transparent_bg = true
	parent.add_child(canvas)
	var letter_mask := Label.new()
	letter_mask.text = title
	letter_mask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter_mask.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	letter_mask.add_theme_font_override("font", FONT)
	const BASE_SIZE := 82
	var title_width := FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, BASE_SIZE).x
	var font_size := floori(BASE_SIZE * minf(1.0, ENGRAVING_RESOLUTION.x * 0.68 / maxf(title_width, 1.0)))
	letter_mask.add_theme_font_size_override("font_size", font_size)
	letter_mask.add_theme_color_override("font_color", Color.WHITE)
	letter_mask.add_theme_constant_override("outline_size", 0)
	canvas.add_child(letter_mask)
	letter_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var optical_offset := roundf(font_size * 0.25)
	letter_mask.offset_top = optical_offset
	letter_mask.offset_bottom = optical_offset
	canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
	return canvas.get_texture()


func leave_menu() -> void:
	_accepting = false
	mode = ""
	var moving := _group
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(moving, "position:y", moving.position.y - 0.22, 0.28)
	tween.parallel().tween_property(moving, "scale", moving.scale * 0.62, 0.28)
	tween.tween_callback(_clear_group)


func show_rewards(rewards: Array[Dictionary], note: String, case_model: Node3D) -> void:
	mode = "rewards"
	_new_group()
	_group.top_level = true
	_group.global_transform = case_model.global_transform
	_well_rim_mats.clear()
	_case_active_slot = -1
	for i in 3:
		var rim_mesh := case_model.find_child("WellRim_%d" % i, true, false) as MeshInstance3D
		if is_instance_valid(rim_mesh):
			var base_mat := rim_mesh.get_active_material(0)
			var rim_mat := (base_mat.duplicate() if base_mat is BaseMaterial3D else Props.material(Color("d9a25c"), 0.28, 0.90)) as BaseMaterial3D
			rim_mat.emission_enabled = true
			rim_mat.emission = Color("ffd573")
			rim_mat.emission_energy_multiplier = 0.0
			rim_mesh.set_surface_override_material(0, rim_mat)
			_well_rim_mats.append(rim_mat)
		else:
			_well_rim_mats.append(null)
	for i in rewards.size():
		_add_reward(rewards[i], i, case_model)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffdfb8")
	lamp.light_energy = 0.85
	lamp.omni_range = 2.8
	lamp.position = Vector3(0.0, 0.95, 0.25)
	_group.add_child(lamp)
	_build_reward_panel(note)


func enable_rewards() -> void:
	_accepting = true


func rewards_are_ready() -> bool:
	return mode == "rewards" and _accepting


func hide_rewards() -> void:
	_accepting = false
	_clear_page()
	_reward_panel = null
	_well_rim_mats.clear()
	_clear_group()
	mode = ""


func _build_reward_panel(note: String) -> void:
	_reward_note = note
	_reward_panel = PanelContainer.new()
	_reward_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interface.add_child(_reward_panel)
	_reward_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	var finish := StyleBoxFlat.new()
	finish.bg_color = Color("211711ee")
	finish.border_color = Color("966638")
	finish.set_border_width_all(1)
	finish.set_corner_radius_all(6)
	finish.content_margin_left = 18.0
	finish.content_margin_right = 18.0
	finish.content_margin_top = 8.0
	finish.content_margin_bottom = 10.0
	_reward_panel.add_theme_stylebox_override("panel", finish)
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_panel.add_child(lines)
	_reward_title = _text(lines, "Выбери одно усиление", 22, GOLD)
	_reward_detail = _text(lines, note, 15, WARM_WHITE)
	for label in [_reward_title, _reward_detail]:
		label.add_theme_font_override("font", CASE_FONT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_layout()


func _add_reward(reward: Dictionary, index: int, case_model: Node3D) -> void:
	var anchor := Node3D.new()
	var slot_node := case_model.find_child("Slot%d" % index, true, false) as Node3D
	anchor.position = slot_node.position if is_instance_valid(slot_node) else Vector3((index - 1) * REWARD_SPACING, REWARD_WELL_Y, 0.0)
	_group.add_child(anchor)
	var item_model := Node3D.new()
	anchor.add_child(item_model)
	var title := ""
	var detail := ""
	match reward.kind:
		Run.Reward.RAIL:
			item_model.add_child(Props.fortification(0.28, 0.10, 0.13))
			title = "Бортик"
			detail = "Поставит на край стола бортик, от которого отскакивают шашки."
		Run.Reward.PIECE:
			var piece := Props.checker(item_model, Checker.Icon.NONE)
			piece.position.y = Checker.HALF_HEIGHT
			title = "Ещё шашка"
			detail = "Добавит шашку в твою расстановку. Место на столе выбираешь ты."
		Run.Reward.ABILITY:
			var piece := Props.checker(item_model, reward.effect)
			piece.position.y = Checker.HALF_HEIGHT
			title = Checker.ICON_NAMES[reward.effect]
			detail = Checker.ICON_DETAILS[reward.effect]
		Run.Reward.PUDDLE:
			var flask := Props.flask(Zones.COLORS[reward.effect])
			flask.scale = Vector3.ONE * 0.68
			flask.rotation.x = -PI * 0.5
			flask.position.y = 0.135
			item_model.add_child(flask)
			title = Profile.POTIONS[reward.effect].name
			detail = Profile.POTIONS[reward.effect].detail
	_items.append({"node": anchor, "model": item_model, "title": title, "detail": detail})


func _new_group() -> void:
	_clear_group()
	_group = Node3D.new()
	add_child(_group)


func _clear_group() -> void:
	_menu_firelight.hide()
	_items.clear()
	_focus = -1
	_hovered = -1
	if is_instance_valid(_group):
		_group.hide()
		_group.queue_free()
	_group = null


func _sign(parent: Node3D, text: String, point: Vector3, pixel_size: float, color := WARM_WHITE) -> Label3D:
	var label := Label3D.new()
	label.font = FONT
	label.font_size = 64
	label.outline_size = 9
	label.outline_modulate = Color("33221e")
	label.modulate = color
	label.pixel_size = pixel_size * 30.0 / label.font_size
	label.text = text
	label.position = point
	parent.add_child(label)
	return label


func _layout() -> void:
	if mode == "shop" and is_instance_valid(_catalog_scroll):
		_layout_catalog()
	var viewport_size := get_viewport().get_visible_rect().size
	if mode == "rewards" and is_instance_valid(_reward_panel):
		var half_width := minf(275.0, (viewport_size.x - 28.0) * 0.5)
		_reward_panel.offset_left = -half_width
		_reward_panel.offset_right = half_width
		_reward_panel.offset_top = 14.0
		return
	if mode == "menu" and is_instance_valid(_group):
		var aspect := viewport_size.x / maxf(viewport_size.y, 1.0)
		_group.scale = Vector3.ONE * MENU_SCALE * clampf(aspect / 0.94, 0.25, 1.0)
		_group.position.x = clampf((aspect - 0.96) * 0.47, 0.0, 0.41)


func update(delta: float, cursor: Vector2) -> void:
	if mode not in ["menu", "rewards"] or not is_instance_valid(_group):
		return
	_clock += delta
	if mode == "menu":
		_update_firelight()
	_hovered = _item_at(cursor) if _accepting else -1
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if _hovered >= 0 else Input.CURSOR_ARROW)
	var highlight := _hovered if _hovered >= 0 else _focus
	if mode == "rewards":
		_reward_title.text = _items[highlight].title if highlight >= 0 else "Выбери одно усиление"
		_reward_detail.text = _items[highlight].detail if highlight >= 0 else _reward_note
	var blend := 1.0 - exp(-delta * 12.0)
	if mode == "rewards":
		_case_active_slot = highlight
		for i in _well_rim_mats.size():
			var rim_mat := _well_rim_mats[i]
			if is_instance_valid(rim_mat):
				rim_mat.emission_energy_multiplier = lerpf(
					rim_mat.emission_energy_multiplier,
					0.85 if i == highlight else 0.0,
					blend)
	for i in _items.size():
		var item := _items[i]
		var active := i == highlight
		if mode == "menu":
			_tilt_plaque(item, active, i == _hovered, cursor, blend)
		else:
			var model: Node3D = item.model
			model.rotation.y = lerp_angle(model.rotation.y, 0.22 if active else 0.0, blend)
			model.position.y = lerpf(model.position.y, 0.055 if active else 0.0, blend)


func _tilt_plaque(item: Dictionary, active: bool, hovered: bool, cursor: Vector2, blend: float) -> void:
	var node: Node3D = item.node
	var tilt: Vector3 = item.rest
	if active:
		var pointer := Vector2.ZERO
		if hovered:
			var offset := cursor - camera.unproject_position(node.global_position)
			var spread := get_viewport().get_visible_rect().size.y * 0.16
			pointer = (offset / maxf(spread, 1.0)).limit_length()
		tilt = Vector3(-0.28 + pointer.y * 0.13, -0.68 + pointer.x * 0.12, 0.035)
	item.highlight = lerpf(item.highlight, 1.0 if active else 0.0, blend)
	var wood: ShaderMaterial = item.wood
	wood.set_shader_parameter("highlight", item.highlight)
	node.position.z = lerpf(node.position.z, 0.17 if active else 0.0, blend)
	node.rotation = node.rotation.lerp(tilt, blend)


func _item_at(cursor: Vector2) -> int:
	var origin := camera.project_ray_origin(cursor)
	var direction := camera.project_ray_normal(cursor)
	if mode == "menu":
		return _plaque_at(origin, direction)
	for i in _items.size():
		var item := _items[i]
		var node: Node3D = item.node
		var local_origin := node.to_local(origin)
		var local_direction := node.to_local(origin + direction) - local_origin
		if REWARD_HITBOX.intersects_ray(local_origin, local_direction) != null:
			return i
	return -1


func _plaque_at(origin: Vector3, direction: Vector3) -> int:
	for i in ACTIVE_MENU_ITEMS:
		var node: Node3D = _items[i].node
		var local_origin := node.to_local(origin)
		var local_direction := node.to_local(origin + direction) - local_origin
		if PLAQUE_HITBOX.intersects_ray(local_origin, local_direction) != null:
			return i
	# Keep the pointer on the same row when the board swings inward at the edges.
	var rest_hit: Variant = Plane(_group.global_basis.z.normalized(), _group.global_position).intersects_ray(origin, direction)
	if rest_hit != null:
		var point := _group.to_local(rest_hit)
		for i in ACTIVE_MENU_ITEMS:
			var node: Node3D = _items[i].node
			if absf(point.x) <= PLAQUE_SIZE.x * 0.5 and absf(point.y - node.position.y) <= PLAQUE_SIZE.y * 0.5:
				return i
	return -1


func handle_input(event: InputEvent) -> bool:
	if mode in ["shop", "settings"]:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			if mode == "shop" and _rolling_unlock:
				return true
			show_menu(_notice)
			return true
		return false
	if not _accepting or _items.is_empty():
		return false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var item := _item_at(event.position)
		if item >= 0:
			_activate(item)
			return true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN, KEY_TAB]:
			var direction := -1 if event.keycode in [KEY_LEFT, KEY_UP] or event.shift_pressed else 1
			var selectable := ACTIVE_MENU_ITEMS if mode == "menu" else range(_items.size())
			var current := selectable.find(_focus)
			var next := posmod((0 if direction < 0 and current < 0 else current) + direction, selectable.size())
			_focus = selectable[next]
			return true
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_activate(maxi(_focus, 0))
			return true
	return false


func _activate(index: int) -> void:
	_accepting = false
	if mode == "rewards":
		reward_selected.emit(index)
	else:
		match index:
			MenuItem.ROGUELIKE: play_requested.emit()
			MenuItem.CHECKERS: _open_shop()
			MenuItem.SETTINGS: _open_settings()


func _show_page(shade: Color) -> void:
	_clear_group()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	_page = CenterContainer.new()
	_interface.add_child(_page)
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = shade
	_interface.add_child(backdrop)
	_interface.move_child(backdrop, 0)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _new_page(title: String) -> VBoxContainer:
	_show_page(Color(0.045, 0.026, 0.019, 0.76))
	var panel := PanelContainer.new()
	_page.add_child(panel)
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("2b1d19")
	frame.border_color = Color("805831")
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(12)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_content_margin(side, 18)
	panel.add_theme_stylebox_override("panel", frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	_text(column, title, 30, WARM_WHITE)
	return column


func _open_shop() -> void:
	mode = "shop"
	_rolling_unlock = false
	_catalog_entries.clear()
	_show_page(Color(0.033, 0.022, 0.018, 0.81))
	_page.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_page.gui_input.connect(_catalog_background_input)

	_catalog_scroll = ScrollContainer.new()
	_catalog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_catalog_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_catalog_scroll.follow_focus = true
	_page.add_child(_catalog_scroll)

	var catalog := VBoxContainer.new()
	catalog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	catalog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	catalog.add_theme_constant_override("separation", 16)
	_catalog_scroll.add_child(catalog)

	var header := VBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 8)
	catalog.add_child(header)

	_catalog_status = _text(header, "", 19, GOLD)
	_catalog_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_catalog_status.add_theme_font_override("font", CASE_FONT)

	var btn_wrap := CenterContainer.new()
	header.add_child(btn_wrap)
	_catalog_unlock_btn = _button(btn_wrap, "Открыть случайную шашку", _trigger_random_unlock)
	_catalog_unlock_btn.custom_minimum_size = Vector2(260, 40)

	_add_catalog_items(catalog, Profile.ABILITIES)

	_catalog_detail = _text(catalog, "Наведи на открытую шашку, чтобы прочитать её способность.", 14, WARM_WHITE)
	_catalog_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_catalog_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_catalog_detail.add_theme_font_override("font", CASE_FONT)

	_refresh_catalog_header()
	_layout_catalog()


func _refresh_catalog_header() -> void:
	if not is_instance_valid(_catalog_status) or not is_instance_valid(_catalog_unlock_btn):
		return
	var locked := profile.locked_abilities()
	if locked.is_empty():
		_catalog_status.text = "Все шашки открыты!"
		_catalog_unlock_btn.hide()
		return
	_catalog_unlock_btn.show()
	_catalog_unlock_btn.disabled = _rolling_unlock or profile.unlock_tokens <= 0
	if profile.unlock_tokens > 0:
		_catalog_status.text = "Доступно случайных открытий: %d" % profile.unlock_tokens
	else:
		_catalog_status.text = "Заверши забег, чтобы открыть случайную шашку"


func _layout_catalog() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var window_width := float(get_window().size.x)
	# Keep the icons readable when the game's virtual canvas shrinks to a narrow window.
	var page_scale := maxf(1.0, viewport_size.x / maxf(window_width, 1.0))
	var area := viewport_size / page_scale
	_page.scale = Vector2.ONE * page_scale
	_page.size = area

	var max_width := CATALOG_ITEM_SIZE.x * 5 + CATALOG_ITEM_GAP * 4
	var width := clampf(area.x - 32.0, CATALOG_ITEM_SIZE.x, max_width)
	var stride := CATALOG_ITEM_SIZE.x + CATALOG_ITEM_GAP
	var columns := maxi(1, floori((width + CATALOG_ITEM_GAP) / stride))
	var checker_rows := ceili(float(Profile.ABILITIES.size()) / columns)
	var height := checker_rows * CATALOG_ITEM_SIZE.y + maxi(0, checker_rows - 1) * CATALOG_ITEM_GAP + 146.0
	_catalog_scroll.custom_minimum_size = Vector2(width, minf(height, maxf(area.y - 40.0, 64.0)))


func _catalog_background_input(event: InputEvent) -> void:
	if _rolling_unlock:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _catalog_scroll.get_rect().has_point(event.position):
			_page.accept_event()
			show_menu(_notice)


func _add_catalog_items(parent: VBoxContainer, items: Dictionary) -> void:
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("h_separation", CATALOG_ITEM_GAP)
	row.add_theme_constant_override("v_separation", CATALOG_ITEM_GAP)
	parent.add_child(row)
	var empty_style := StyleBoxEmpty.new()
	for effect: int in items:
		var button := Button.new()
		button.custom_minimum_size = CATALOG_ITEM_SIZE
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(state, empty_style)
		row.add_child(button)

		var content := VBoxContainer.new()
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_theme_constant_override("separation", 0)
		button.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		var icon := CatalogIcon.new()
		icon.potion = false
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(icon)
		var caption := _text(content, "", 13, GOLD)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.custom_minimum_size.y = 24
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.add_theme_color_override("font_outline_color", Color("170f0c"))
		caption.add_theme_constant_override("outline_size", 5)

		var unlocked := profile.is_unlocked(effect, false)
		var entry := {"effect": effect, "button": button, "icon": icon, "caption": caption, "revealed": unlocked}
		_catalog_entries.append(entry)
		_write_catalog_caption(effect, button, caption)
		if unlocked:
			icon.show_item(effect)
		var highlight := func() -> void:
			if _rolling_unlock:
				return
			var active := button.is_hovered() or button.has_focus()
			icon.highlighted = active
			if active and is_instance_valid(_catalog_detail):
				if entry.revealed:
					_catalog_detail.text = "%s — %s" % [Checker.ICON_NAMES[effect], Checker.ICON_DETAILS[effect]]
				else:
					_catalog_detail.text = "Закрытая шашка · Открой случайно после забега."
		button.mouse_entered.connect(highlight)
		button.mouse_exited.connect(highlight)
		button.focus_entered.connect(highlight)
		button.focus_exited.connect(highlight)
		button.pressed.connect(_open_catalog_item.bind(entry))


func _write_catalog_caption(effect: int, button: Button, caption: Label) -> void:
	var unlocked := profile.is_unlocked(effect, false)
	var title: String = Checker.ICON_NAMES[effect] if unlocked else "???"
	_set_catalog_caption(caption, title, WARM_WHITE if unlocked else GOLD)
	button.accessibility_name = title if unlocked else "Закрытая шашка"
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW if unlocked else Control.CURSOR_POINTING_HAND


func _set_catalog_caption(caption: Label, title: String, color: Color) -> void:
	const FONT_SIZE := 13
	var width := FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var fit := minf(1.0, (CATALOG_ITEM_SIZE.x - 4.0) / maxf(width, 1.0))
	caption.add_theme_font_size_override("font_size", maxi(9, floori(FONT_SIZE * fit)))
	caption.add_theme_color_override("font_color", color)
	caption.text = title


func _open_catalog_item(entry: Dictionary) -> void:
	if _rolling_unlock or entry.revealed:
		return
	if profile.unlock_tokens > 0:
		_trigger_random_unlock()
		return
	var caption: Label = entry.caption
	var button: Button = entry.button
	var effect: int = entry.effect
	if caption.text != "Нужен забег":
		_set_catalog_caption(caption, "Нужен забег", WARM_WHITE)
		var feedback := caption.create_tween()
		feedback.tween_interval(0.95)
		feedback.tween_callback(_write_catalog_caption.bind(effect, button, caption))


func _trigger_random_unlock() -> void:
	if _rolling_unlock or profile.unlock_tokens <= 0:
		return
	var candidates: Array[Dictionary] = []
	for entry in _catalog_entries:
		if not entry.revealed:
			candidates.append(entry)
	var unlocked := profile.unlock_random_ability(_shop_rng)
	if unlocked < 0:
		_refresh_catalog_header()
		return

	_rolling_unlock = true
	_refresh_catalog_header()
	var target_entry: Dictionary = {}
	for entry in _catalog_entries:
		(entry.icon as CatalogIcon).highlighted = false
		if entry.effect == unlocked:
			target_entry = entry

	if candidates.size() > 1:
		var steps := 10
		var last_idx := -1
		for step in steps:
			if mode != "shop" or not is_instance_valid(_page):
				_rolling_unlock = false
				return
			var idx := _shop_rng.randi_range(0, candidates.size() - 1)
			if idx == last_idx:
				idx = (idx + 1) % candidates.size()
			last_idx = idx
			for c in candidates:
				(c.icon as CatalogIcon).highlighted = false
			(candidates[idx].icon as CatalogIcon).highlighted = true
			await get_tree().create_timer(lerpf(0.055, 0.16, float(step) / float(steps - 1))).timeout

	if mode != "shop" or not is_instance_valid(_page) or target_entry.is_empty():
		_rolling_unlock = false
		return

	for c in candidates:
		(c.icon as CatalogIcon).highlighted = false
	var icon: CatalogIcon = target_entry.icon
	var caption: Label = target_entry.caption
	var button: Button = target_entry.button
	icon.highlighted = true
	target_entry.revealed = true
	caption.modulate.a = 0.0
	await icon.animate_open(unlocked).finished
	if mode != "shop" or not is_instance_valid(caption):
		_rolling_unlock = false
		return
	_write_catalog_caption(unlocked, button, caption)
	caption.create_tween().tween_property(caption, "modulate:a", 1.0, 0.16)
	if is_instance_valid(_catalog_detail):
		_catalog_detail.text = "Открыта шашка: %s — %s" % [Checker.ICON_NAMES[unlocked], Checker.ICON_DETAILS[unlocked]]
	_rolling_unlock = false
	_refresh_catalog_header()


func _open_settings() -> void:
	mode = "settings"
	var column := _new_page("Настройки")
	_text(column, "Громкость", 18, WARM_WHITE)
	var slider := HSlider.new()
	slider.custom_minimum_size.x = minf(310.0, get_viewport().get_visible_rect().size.x - 58.0)
	slider.value = 0.0 if AudioServer.is_bus_mute(0) else db_to_linear(AudioServer.get_bus_volume_db(0)) * 100.0
	slider.value_changed.connect(func(percent: float) -> void:
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(percent / 100.0, 0.001)))
		AudioServer.set_bus_mute(0, is_zero_approx(percent)))
	column.add_child(slider)
	_button(column, "Назад", func() -> void: show_menu(_notice)).grab_focus()


func _text(parent: Control, title: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(90, 38)
	button.add_theme_font_size_override("font_size", 18)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(button)
	button.pressed.connect(action)
	return button


func _clear_page() -> void:
	_catalog_scroll = null
	for child in _interface.get_children():
		_interface.remove_child(child)
		child.queue_free()
