extends Node3D

signal node_selected(node_data: Dictionary)
signal node_hovered(node_data: Dictionary)
signal token_landed(node_data: Dictionary, bounce_index: int)

const Run := preload("res://checker_run.gd")
const Strategies := preload("res://checker_strategies.gd")

const BATTLE_TOKEN_SCENE := preload("res://assets/map/map_token_battle.glb")
const MINIBOSS_TOKEN_SCENE := preload("res://assets/map/map_token_miniboss.glb")
const BOSS_TOKEN_SCENE := preload("res://assets/map/map_token_boss.glb")

const CHEST_PORTRAIT := preload("res://assets/map/map_token_chest_portrait.png")
const GOLD_ALBEDO := preload("res://assets/map/map_token_boss_M_TokenGold_albedo.png")
const GOLD_NORMAL := preload("res://assets/map/map_token_boss_M_TokenGold_normal.png")
const GOLD_ROUGHNESS := preload("res://assets/map/map_token_boss_M_TokenGold_roughness.png")

const RING_SHADER := preload("res://assets/map/map_ring.gdshader")

const ROW_COUNT := 12
const MINIBOSS_STEPS := [4, 7]
const BOSS_STEP := 12
const CHEST_STEPS := [3, 6, 9]
const TABLE_TOP := 0.003

const SLOT_POSITIONS_3 := [
	Vector3(-1.24, TABLE_TOP, 0.36),
	Vector3(0.0, TABLE_TOP, 0.12),
	Vector3(1.24, TABLE_TOP, 0.36),
]
const BOSS_POSITION := Vector3(0.0, TABLE_TOP, 0.22)

const TOKEN_SCALES := {
	"battle": 2.65,
	"chest": 2.65,
	"miniboss": 2.55,
	"boss": 4.30,
}
const HIT_RADIUS := 0.46

const RIVAL_POOL := [Run.Rival.ORIGINAL, Run.Rival.BLUE, Run.Rival.CHEF]
const RIVAL_COLORS := {
	Run.Rival.ORIGINAL: Color("d93b3b"),
	Run.Rival.BLUE: Color("3a7be0"),
	Run.Rival.CHEF: Color("e8bd35"),
	Run.Rival.BOSS: Color("3db86a"),
}
const RIVAL_NAMES := {
	Run.Rival.ORIGINAL: "Красный бобёр",
	Run.Rival.BLUE: "Синий бобёр",
	Run.Rival.CHEF: "Жёлтый бобёр",
	Run.Rival.BOSS: "Зелёный босс",
}
const RIVAL_PORTRAITS := {
	Run.Rival.ORIGINAL: preload("res://assets/ui/match/beaver-original.png"),
	Run.Rival.BLUE: preload("res://assets/ui/match/beaver-blue.png"),
	Run.Rival.CHEF: preload("res://assets/ui/match/beaver-chef.png"),
	Run.Rival.BOSS: preload("res://assets/ui/match/beaver-boss.png"),
}

var nodes: Array[Dictionary] = []
var rows: Array[Array] = []
var current_row := 0
var current_id := -1
var completed_ids: Array[int] = []
var available_ids: Array[int] = []
var hovered_id := -1

var _clock := 0.0
var _selecting := false
var _drop_rng := RandomNumberGenerator.new()


func _ready() -> void:
	_drop_rng.randomize()
	set_process(false)


func current_step() -> int:
	return clampi(current_row + 1, 1, ROW_COUNT)


func is_boss_step() -> bool:
	return current_step() == BOSS_STEP


func generate(rng: RandomNumberGenerator) -> void:
	_clear_visuals()
	nodes.clear()
	rows.clear()
	current_row = 0
	current_id = -1
	completed_ids.clear()
	available_ids.clear()
	hovered_id = -1
	_selecting = false

	for row in ROW_COUNT:
		var step := row + 1
		var is_miniboss := step in MINIBOSS_STEPS
		var is_boss := step == BOSS_STEP
		var is_chest_row := step in CHEST_STEPS
		var count := 1 if is_boss else 3
		var row_ids: Array[int] = []
		var chest_index := rng.randi_range(0, count - 1) if is_chest_row else -1
		var used_strategies: Array[String] = []
		var row_rivals := RIVAL_POOL.duplicate()
		row_rivals.shuffle()

		for col in count:
			var base_pos: Vector3 = BOSS_POSITION if is_boss else SLOT_POSITIONS_3[col]
			var jitter_x := 0.0 if is_boss else rng.randf_range(-0.045, 0.045)
			var jitter_z := 0.0 if is_boss else rng.randf_range(-0.04, 0.04)
			var pos := Vector3(base_pos.x + jitter_x, TABLE_TOP, base_pos.z + jitter_z)

			var kind := "battle"
			if is_boss:
				kind = "boss"
			elif is_miniboss:
				kind = "miniboss"
			elif col == chest_index:
				kind = "chest"

			var id := nodes.size()
			var data := {
				"id": id,
				"row": row,
				"step": step,
				"slot": col,
				"kind": kind,
				"pos": pos,
				"rest_yaw": 0.0 if is_boss else rng.randf_range(-0.11, 0.11),
			}
			if kind != "chest":
				var rival: int = Run.Rival.BOSS if is_boss else row_rivals[col % row_rivals.size()]
				var strategy := Strategies.pick_strategy(step, is_miniboss, is_boss, rng, used_strategies)
				used_strategies.append(strategy.id)
				var enemy_positions: Array = strategy.positions
				var enemy_icons := Strategies.build_enemy_icons(strategy, step, is_miniboss, is_boss)
				data["rival"] = rival
				data["rival_name"] = RIVAL_NAMES[rival]
				data["strategy_id"] = strategy.id
				data["strategy_name"] = strategy.name
				data["strategy_desc"] = strategy.description
				data["enemy_positions"] = enemy_positions
				data["enemy_icons"] = enemy_icons
				data["round_limit"] = Strategies.rounds_for_count(enemy_positions.size())
				data["round_cap"] = Strategies.round_cap_for(step, enemy_positions.size())
			nodes.append(data)
			row_ids.append(id)
		rows.append(row_ids)

	available_ids.assign(rows[0])


func present_step(initial_delay := 0.04) -> void:
	_clear_visuals()
	hovered_id = -1
	_selecting = false
	_clock = 0.0
	if rows.is_empty():
		return
	current_row = clampi(current_row, 0, rows.size() - 1)
	available_ids.assign(rows[current_row])

	for i in available_ids.size():
		var node := nodes[available_ids[i]]
		_build_node_visual(node, i, initial_delay)
	_refresh_visuals()
	set_process(true)


func deactivate() -> void:
	set_process(false)
	_selecting = false
	hovered_id = -1
	_clear_visuals()


func complete_node(id: int) -> void:
	if id < 0 or id >= nodes.size():
		return
	if id not in completed_ids:
		completed_ids.append(id)
	current_id = id
	current_row = clampi(int(nodes[id].row) + 1, 0, ROW_COUNT - 1)
	available_ids.assign(rows[current_row])
	hovered_id = -1


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	for id: int in available_ids:
		_step_token_motion(nodes[id], delta)


func update_hover(cursor: Vector2, camera: Camera3D, _delta: float) -> void:
	if _selecting or not visible:
		return
	var hit_plane := Plane(Vector3.UP, global_position.y + TABLE_TOP + 0.08)
	var world_hit: Variant = hit_plane.intersects_ray(
		camera.project_ray_origin(cursor), camera.project_ray_normal(cursor))
	var next_hover := -1
	if world_hit != null:
		var local_hit := to_local(world_hit as Vector3)
		var best_dist := INF
		for id: int in available_ids:
			var node := nodes[id]
			if not _is_node_interactive(node):
				continue
			var mult := 1.75 if node.kind == "boss" else (1.12 if node.kind == "miniboss" else 1.0)
			var radius := HIT_RADIUS * mult
			var dist := Vector2(local_hit.x - node.pos.x, local_hit.z - node.pos.z).length()
			if dist <= radius and dist < best_dist:
				best_dist = dist
				next_hover = id
	if next_hover != hovered_id:
		hovered_id = next_hover
		_refresh_visuals()
		if hovered_id >= 0:
			var info := nodes[hovered_id].duplicate()
			info["available"] = true
			info["completed"] = hovered_id in completed_ids
			node_hovered.emit(info)
		else:
			node_hovered.emit({})


func click_hovered() -> bool:
	if _selecting or hovered_id < 0 or hovered_id not in available_ids:
		return false
	var node := nodes[hovered_id]
	if not _is_node_interactive(node):
		return false
	node_selected.emit(node)
	return true


func play_pick_animation(picked_id: int) -> void:
	_selecting = true
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for id: int in available_ids:
		var node := nodes[id]
		var holder := node.get("visual") as Node3D
		var pin := node.get("pin") as Node3D
		var ring_mat := node.get("ring_mat") as ShaderMaterial
		if not is_instance_valid(holder) or not is_instance_valid(pin):
			continue
		if id == picked_id:
			var base_s: float = node.get("base_scale", 1.0)
			tween.tween_property(holder, "scale", Vector3.ONE * base_s * 1.18, 0.14)
			tween.tween_property(pin, "position:y", pin.position.y + 0.14, 0.14)
			tween.tween_property(pin, "rotation:x", 0.24, 0.14)
			if is_instance_valid(ring_mat):
				ring_mat.set_shader_parameter("glow_strength", 2.4)
		else:
			tween.tween_property(holder, "scale", Vector3.ONE * 0.01, 0.16).set_ease(Tween.EASE_IN)
			tween.tween_property(pin, "position:y", -0.05, 0.16).set_ease(Tween.EASE_IN)
	await tween.finished


func _is_node_interactive(node: Dictionary) -> bool:
	return bool(node.get("landed", false)) or int(node.get("bounce_count", 0)) >= 1


func _clear_visuals() -> void:
	for node in nodes:
		node.erase("visual")
		node.erase("pin")
		node.erase("ring")
		node.erase("ring_mat")
		node.erase("portrait_mat")
		node.erase("faction_mat")
		node.erase("gold_body_mat")
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _build_node_visual(node: Dictionary, slot_index: int, initial_delay: float) -> void:
	var is_boss: bool = node.kind == "boss"
	var base_scale: float = TOKEN_SCALES.get(node.kind, 2.0)

	var holder := Node3D.new()
	holder.position = node.pos
	holder.scale = Vector3.ONE * base_scale
	add_child(holder)

	var ring_size := 0.56 if is_boss else (0.46 if node.kind == "miniboss" else 0.42)
	var ring_plane := PlaneMesh.new()
	ring_plane.size = Vector2(ring_size, ring_size)
	var ring_mat := ShaderMaterial.new()
	ring_mat.shader = RING_SHADER
	ring_mat.set_shader_parameter("ring_color", _ring_color_for(node, false))
	ring_mat.set_shader_parameter("pulse_speed", 3.2)
	ring_mat.set_shader_parameter("glow_strength", 0.0)
	var ring := MeshInstance3D.new()
	ring.mesh = ring_plane
	ring.material_override = ring_mat
	ring.position = Vector3(0.0, 0.004, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	holder.add_child(ring)

	var pin := Node3D.new()
	pin.visible = false
	holder.add_child(pin)

	if node.kind == "chest":
		_populate_chest_token(node, pin)
	else:
		_populate_rival_token(node, pin)

	# Drop-in physics state
	var stagger := 0.0 if is_boss else float(slot_index) * 0.13
	var start_y := 0.95 if is_boss else 1.15
	var rest_tilt := 0.12 if is_boss else 0.14
	var air_rx := _drop_rng.randf_range(-0.32, 0.32)
	var air_rz := _drop_rng.randf_range(-0.34, 0.34)
	var air_ry := float(node.rest_yaw) + _drop_rng.randf_range(-0.55, 0.55)

	pin.position.y = start_y
	pin.rotation = Vector3(air_rx, air_ry, air_rz)

	node["visual"] = holder
	node["pin"] = pin
	node["ring"] = ring
	node["ring_mat"] = ring_mat
	node["base_scale"] = base_scale
	node["rest_tilt"] = rest_tilt
	node["drop_delay"] = initial_delay + stagger
	node["drop_timer"] = 0.0
	node["drop_started"] = false
	node["drop_y"] = start_y
	node["drop_vel"] = -1.15 if is_boss else -0.75
	node["bounce_count"] = 0
	node["landed"] = false
	node["impact_flash"] = 0.0
	node["squash"] = 0.0
	node["tilt_x"] = air_rx
	node["tilt_z"] = air_rz
	node["yaw"] = air_ry
	node["tilt_vx"] = 0.0
	node["tilt_vz"] = 0.0
	node["hover_blend"] = 0.0


func _populate_chest_token(node: Dictionary, pin: Node3D) -> void:
	var token := BATTLE_TOKEN_SCENE.instantiate() as Node3D
	pin.add_child(token)

	var body_mesh := token.find_child("Battle_TokenBody", true, false) as MeshInstance3D
	if is_instance_valid(body_mesh):
		var gold_body := StandardMaterial3D.new()
		gold_body.albedo_texture = GOLD_ALBEDO
		gold_body.albedo_color = Color("ffd86b")
		gold_body.normal_enabled = true
		gold_body.normal_texture = GOLD_NORMAL
		gold_body.roughness_texture = GOLD_ROUGHNESS
		gold_body.roughness = 0.28
		gold_body.metallic = 0.84
		gold_body.metallic_specular = 0.85
		gold_body.emission_enabled = true
		gold_body.emission = Color("ffd866")
		gold_body.emission_energy_multiplier = 0.22
		body_mesh.set_surface_override_material(0, gold_body)
		node["gold_body_mat"] = gold_body

	var frame_mesh := token.find_child("Battle_TokenFrame", true, false) as MeshInstance3D
	if is_instance_valid(frame_mesh):
		var gold_frame := StandardMaterial3D.new()
		gold_frame.albedo_texture = GOLD_ALBEDO
		gold_frame.albedo_color = Color("fff0a8")
		gold_frame.normal_enabled = true
		gold_frame.normal_texture = GOLD_NORMAL
		gold_frame.roughness_texture = GOLD_ROUGHNESS
		gold_frame.roughness = 0.16
		gold_frame.metallic = 0.92
		gold_frame.metallic_specular = 0.92
		gold_frame.emission_enabled = true
		gold_frame.emission = Color("ffe484")
		gold_frame.emission_energy_multiplier = 0.24
		frame_mesh.set_surface_override_material(0, gold_frame)

	var faction_mesh := token.find_child("FactionRing", true, false) as MeshInstance3D
	if is_instance_valid(faction_mesh):
		var gold_ring := StandardMaterial3D.new()
		gold_ring.albedo_color = Color("ffe67a")
		gold_ring.roughness = 0.20
		gold_ring.metallic = 0.72
		gold_ring.metallic_specular = 0.80
		gold_ring.emission_enabled = true
		gold_ring.emission = Color("ffda5e")
		gold_ring.emission_energy_multiplier = 0.36
		faction_mesh.set_surface_override_material(0, gold_ring)
		node["faction_mat"] = gold_ring

	var portrait_mesh := token.find_child("PortraitDisc", true, false) as MeshInstance3D
	if is_instance_valid(portrait_mesh):
		var portrait_mat := StandardMaterial3D.new()
		portrait_mat.albedo_texture = CHEST_PORTRAIT
		portrait_mat.roughness = 0.85
		portrait_mat.metallic = 0.0
		portrait_mat.metallic_specular = 0.05
		portrait_mat.emission_enabled = true
		portrait_mat.emission_texture = CHEST_PORTRAIT
		portrait_mat.emission = Color(1.0, 0.94, 0.80)
		portrait_mat.emission_energy_multiplier = 0.24
		portrait_mesh.set_surface_override_material(0, portrait_mat)
		node["portrait_mat"] = portrait_mat


func _populate_rival_token(node: Dictionary, pin: Node3D) -> void:
	var token_scene: PackedScene = BATTLE_TOKEN_SCENE
	if node.kind == "boss":
		token_scene = BOSS_TOKEN_SCENE
	elif node.kind == "miniboss":
		token_scene = MINIBOSS_TOKEN_SCENE
	var token := token_scene.instantiate() as Node3D
	pin.add_child(token)

	var rival: int = node.rival
	var rival_color: Color = RIVAL_COLORS[rival]
	var portrait_tex: Texture2D = RIVAL_PORTRAITS[rival]

	var portrait_mesh := token.find_child("PortraitDisc", true, false) as MeshInstance3D
	if is_instance_valid(portrait_mesh):
		var portrait_mat := StandardMaterial3D.new()
		portrait_mat.albedo_texture = portrait_tex
		portrait_mat.roughness = 0.78
		portrait_mat.metallic = 0.0
		portrait_mat.metallic_specular = 0.12
		portrait_mat.emission_enabled = true
		portrait_mat.emission_texture = portrait_tex
		portrait_mat.emission = Color(1.0, 0.94, 0.85)
		portrait_mat.emission_energy_multiplier = 0.10
		portrait_mesh.set_surface_override_material(0, portrait_mat)
		node["portrait_mat"] = portrait_mat

	var faction_mesh := token.find_child("FactionRing", true, false) as MeshInstance3D
	if is_instance_valid(faction_mesh):
		var faction_mat := StandardMaterial3D.new()
		faction_mat.albedo_color = rival_color
		faction_mat.roughness = 0.62
		faction_mat.metallic = 0.08
		faction_mat.metallic_specular = 0.20
		faction_mat.emission_enabled = true
		faction_mat.emission = rival_color
		faction_mat.emission_energy_multiplier = 0.12
		faction_mesh.set_surface_override_material(0, faction_mat)
		node["faction_mat"] = faction_mat


func _step_token_motion(node: Dictionary, delta: float) -> void:
	var holder := node.get("visual") as Node3D
	var pin := node.get("pin") as Node3D
	var ring := node.get("ring") as MeshInstance3D
	var ring_mat := node.get("ring_mat") as ShaderMaterial
	if not is_instance_valid(holder) or not is_instance_valid(pin):
		return

	var dt := minf(delta, 0.05)
	var drop_timer: float = float(node.drop_timer) + dt
	node["drop_timer"] = drop_timer
	var drop_delay: float = float(node.drop_delay)
	if drop_timer < drop_delay:
		return

	if not bool(node.drop_started):
		node["drop_started"] = true
		pin.visible = true

	var is_boss: bool = node.kind == "boss"
	var landed: bool = bool(node.landed)
	var drop_y: float = float(node.drop_y)
	var drop_vel: float = float(node.drop_vel)
	var bounce_count: int = int(node.bounce_count)
	var rest_tilt: float = float(node.rest_tilt)
	var rest_yaw: float = float(node.rest_yaw)

	if not landed:
		var gravity := -14.5 if is_boss else -15.5
		drop_vel += gravity * dt
		drop_y += drop_vel * dt

		if drop_y <= 0.0:
			drop_y = 0.0
			if bounce_count < 2 and absf(drop_vel) > 0.65:
				token_landed.emit(node, bounce_count)
				if bounce_count == 0:
					if is_instance_valid(ring):
						ring.visible = true
					node["impact_flash"] = 1.0
					node["squash"] = 0.16 if is_boss else 0.12
					node["tilt_vx"] = _drop_rng.randf_range(-2.2, 2.2)
					node["tilt_vz"] = _drop_rng.randf_range(-3.0, 3.0)
				else:
					node["impact_flash"] = maxf(float(node.impact_flash), 0.35)
					node["squash"] = 0.05
				var restitution := (0.24 if is_boss else 0.28) if bounce_count == 0 else 0.20
				drop_vel = -drop_vel * restitution
				bounce_count += 1
			else:
				drop_y = 0.0
				drop_vel = 0.0
				landed = true

		node["drop_y"] = drop_y
		node["drop_vel"] = drop_vel
		node["bounce_count"] = bounce_count
		node["landed"] = landed

	# Angular settle & wobble
	var tilt_x := float(node.tilt_x)
	var tilt_z := float(node.tilt_z)
	var tilt_vx := float(node.tilt_vx)
	var tilt_vz := float(node.tilt_vz)
	var yaw := float(node.yaw)

	if bounce_count == 0:
		tilt_x = lerpf(tilt_x, rest_tilt, minf(1.0, dt * 5.0))
		tilt_z = lerpf(tilt_z, 0.0, minf(1.0, dt * 4.5))
		yaw = lerpf(yaw, rest_yaw, minf(1.0, dt * 6.0))
	else:
		# Damped spring toward rest tilt after impact
		var target_tx := rest_tilt + (0.09 * float(node.hover_blend))
		tilt_vx += ((target_tx - tilt_x) * 85.0 - tilt_vx * 11.0) * dt
		tilt_vz += ((-tilt_z) * 95.0 - tilt_vz * 11.5) * dt
		tilt_x += tilt_vx * dt
		tilt_z += tilt_vz * dt
		yaw = lerpf(yaw, rest_yaw, minf(1.0, dt * 12.0))

	node["tilt_x"] = tilt_x
	node["tilt_z"] = tilt_z
	node["tilt_vx"] = tilt_vx
	node["tilt_vz"] = tilt_vz
	node["yaw"] = yaw

	# Decay squash and impact ring flash
	var squash := maxf(0.0, float(node.squash) - dt * 1.45)
	node["squash"] = squash
	var impact_flash := maxf(0.0, float(node.impact_flash) - dt * 2.4)
	node["impact_flash"] = impact_flash

	if not _selecting:
		var is_hover: bool = int(node.id) == hovered_id and _is_node_interactive(node)
		var hover_target := 1.0 if is_hover else 0.0
		var hover_blend := lerpf(float(node.hover_blend), hover_target, minf(1.0, dt * 14.0))
		node["hover_blend"] = hover_blend

		var idle_float := (0.014 + sin(_clock * 3.4 + float(node.id) * 1.1) * 0.007) if landed else 0.0
		var hover_lift := hover_blend * (0.048 if is_boss else 0.062)
		pin.position.y = drop_y + idle_float + hover_lift
		pin.rotation = Vector3(tilt_x + hover_blend * 0.11, yaw, tilt_z)

		var base_scale: float = float(node.base_scale)
		var pulse := sin(_clock * 4.0 + float(node.id) * 0.9) * 0.022 if landed else 0.0
		var hover_scale := 1.0 + hover_blend * (0.08 if is_boss else 0.12) + pulse
		var sx := base_scale * hover_scale * (1.0 + squash * 0.55)
		var sy := base_scale * hover_scale * (1.0 - squash * 0.85)
		holder.scale = Vector3(sx, sy, sx)

		if is_instance_valid(ring_mat) and is_instance_valid(ring) and ring.visible:
			var base_glow := 1.38 if is_hover else (1.15 if node.kind == "chest" else 0.95)
			ring_mat.set_shader_parameter("glow_strength", base_glow + impact_flash * 1.45)
			var ring_expand := 1.0 + impact_flash * 0.18 + hover_blend * 0.08
			ring.scale = Vector3(ring_expand, 1.0, ring_expand)


func _ring_color_for(node: Dictionary, is_hover: bool) -> Color:
	if node.kind == "chest":
		return Color("fff0a8") if is_hover else Color("ffd45c")
	if node.kind == "boss":
		return Color("ffdf82") if is_hover else Color("f2b84b")
	return Color("ffe68a") if is_hover else Color(1.0, 0.78, 0.34, 0.96)


func _refresh_visuals() -> void:
	for id: int in available_ids:
		var node := nodes[id]
		var ring_mat := node.get("ring_mat") as ShaderMaterial
		var portrait_mat := node.get("portrait_mat") as StandardMaterial3D
		var faction_mat := node.get("faction_mat") as StandardMaterial3D
		var gold_body_mat := node.get("gold_body_mat") as StandardMaterial3D
		var is_hover := id == hovered_id

		if is_instance_valid(ring_mat):
			ring_mat.set_shader_parameter("ring_color", _ring_color_for(node, is_hover))
			ring_mat.set_shader_parameter("pulse_speed", 4.6 if is_hover else 3.2)

		if is_instance_valid(portrait_mat):
			portrait_mat.albedo_color = Color.WHITE
			if node.kind == "chest":
				portrait_mat.emission_energy_multiplier = 0.34 if is_hover else 0.24
			else:
				portrait_mat.emission_energy_multiplier = 0.20 if is_hover else 0.10

		if is_instance_valid(faction_mat):
			if node.kind == "chest":
				faction_mat.emission_energy_multiplier = 0.48 if is_hover else 0.36
			else:
				var base_col: Color = RIVAL_COLORS[node.rival]
				faction_mat.albedo_color = base_col
				faction_mat.emission_energy_multiplier = 0.22 if is_hover else 0.12

		if is_instance_valid(gold_body_mat):
			gold_body_mat.emission_energy_multiplier = 0.34 if is_hover else 0.22
