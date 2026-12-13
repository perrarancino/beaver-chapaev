class_name Checker
extends Node3D

const RADIUS := 0.1705
const HALF_HEIGHT := 0.0748
const PIXELS_PER_UNIT := 100.0
const SLIDE_GRAVITY := 9.8
const TABLE_FRICTION := 5.4
const REST_SPEED_SQUARED := 0.0025
const IMPACT_SPEED := 0.32
const FLOAT_RANGE := RADIUS * 6.0
const FUSE_DURATION := 2.0
const BLAST_RANGE := 1.12
const BLAST_STRENGTH := 5.2
const FUSE_TIP := Vector3(0.792, 0.613, -0.352)
const FuseSparks := preload("res://assets/FX/checker_fuse.gd")
const KNOCKOUT_HOLD := 0.22
const KNOCKOUT_FADE := 0.55
const KNOCKOUT_DISSOLVE := preload("res://assets/FX/checker_knockout_dissolve.gdshader")
const KNOCKOUT_NOISE := preload("res://assets/FX/board_zone_noise.png")
const NORMAL_FRICTION := 0.24
const NORMAL_DAMP := 0.10
const NORMAL_BOUNCE := 0.10
const RUBBER_BOUNCE := 0.88
const RUBBER_FRICTION := 0.18
const ARMORED_MASS := 2.8
const ARMORED_FRICTION := 0.56
const SNIPER_FRICTION := 0.11
const SNIPER_DAMP := 0.025
const UNSTOPPABLE_MAX_HITS := 3
const SURFACE_SHADER := preload("res://assets/FX/checker_surface.gdshader")
const SURFACE_RIM_SHADER := preload("res://assets/FX/checker_surface_rim.gdshader")
const TELEPORT_DROP_TIME := 0.36
const TELEPORT_DROP_HEIGHT := 0.57
const GHOST_SHADER := preload("res://assets/FX/checker_ghost.gdshader")
const WIND_SHADER := preload("res://assets/FX/checker_wind.gdshader")
const FROZEN_ICE_SHADER := preload("res://assets/FX/checker_frozen_ice.gdshader")
const FROZEN_FROST_SHADER := preload("res://assets/FX/checker_frozen_frost.gdshader")
const ARC_ATLAS := preload("res://assets/FX/checker_strike_atlas.svg")
static var blue_flame_materials: Dictionary[StandardMaterial3D, ShaderMaterial] = {}
static var ember_materials: Dictionary[StandardMaterial3D, ShaderMaterial] = {}
static var electric_materials: Dictionary[StandardMaterial3D, ShaderMaterial] = {}
static var surface_rim_mesh: CylinderMesh
static var surface_rim_materials: Dictionary[int, ShaderMaterial] = {}
static var ghost_materials: Dictionary[int, ShaderMaterial] = {}
static var wind_mesh: CylinderMesh
static var _ice_shell_mat: ShaderMaterial
static var _ice_spire_mat: ShaderMaterial
static var _ice_frost_mat: ShaderMaterial
static var _ice_dome_mesh: ArrayMesh
static var _ice_spire_mesh: ArrayMesh
static var _ice_mote_mesh: SphereMesh
static var _ice_mote_ramp: Gradient
static var _shield_pip_mat: StandardMaterial3D
static var _cooldown_badge_tex: ImageTexture
static var _cooldown_ring_mat: StandardMaterial3D

enum Icon {
	NONE, GHOST, SNIPER, EXPLOSIVE, ARMORED, SNOWFLAKE, FLOATING, LIGHTNING, STICKY, RUBBER,
	LUCKY, UNSTOPPABLE,
}

signal struck(other: Checker)

const ICON_NAMES := {
	Icon.NONE: "Обычная",
	Icon.GHOST: "Призрачная",
	Icon.SNIPER: "Снайперская",
	Icon.EXPLOSIVE: "Взрывная",
	Icon.ARMORED: "Броневая",
	Icon.SNOWFLAKE: "Ледяная",
	Icon.FLOATING: "Парящая",
	Icon.LIGHTNING: "Молниеносная",
	Icon.STICKY: "Липкая",
	Icon.RUBBER: "Резиновая",
	Icon.LUCKY: "Удачная",
	Icon.UNSTOPPABLE: "Неудержимая",
}
const ICON_DETAILS := {
	Icon.NONE: "Стандартная шашка. Очки за столкновения с шашками соперника.",
	Icon.GHOST: "Проходит сквозь шашки и активирует их, затем материализуется и раздвигает соседей. Очки за пересечённых врагов за один пролёт.",
	Icon.SNIPER: "Повышенная скорость, точная траектория и лазер. Бонус за выбивание отмеченной цели, штраф за лишние выбитые шашки.",
	Icon.EXPLOSIVE: "Взрывается через 2 с после удара (перезарядка 1 ход); при попадании по ней взрыв вдвое слабее. Бонус за цепь от 3 шашек.",
	Icon.ARMORED: "Тяжёлая и медленная: бьёт сильнее на короткой дистанции. Двойной бонус за выбивание тяжеловесов и серии выбиваний.",
	Icon.SNOWFLAKE: "Замораживает первую задетую шашку врага на 1 ход. Очки с растущим множителем за серию заморозок без промаха.",
	Icon.FLOATING: "При ударе взлетает и неуязвима 1 ход (перезарядка 1 ход). Небольшой бонус за выживание каждый ход.",
	Icon.LIGHTNING: "При ударе пускает молнию по случайным врагам. Очки за поражённые цели и длину дуговой цепи.",
	Icon.STICKY: "При столкновении сцепляется с шашкой врага. Очки за удержание ключевой шашки и утягивание её за край стола.",
	Icon.RUBBER: "Высокая упругость и сильный отскок от шашек и бортиков. Очки за каскадные рикошеты.",
	Icon.LUCKY: "Каждый ход получает случайную способность другой шашки и даёт повышенные очки за выполнение её условий.",
	Icon.UNSTOPPABLE: "Не сдвигается первые 3 удара, но сама атакует и может упасть. Очки растут с числом задетых за удар врагов.",
}
const LUCKY_ROLLS: Array[Icon] = [
	Icon.GHOST, Icon.SNIPER, Icon.EXPLOSIVE, Icon.ARMORED, Icon.SNOWFLAKE,
	Icon.FLOATING, Icon.LIGHTNING, Icon.STICKY, Icon.RUBBER, Icon.UNSTOPPABLE,
]
const ICON_RADIUS := 0.1111
const ICON_DEPTH := 0.0319
const ICON_SEAT := 0.0517
const ICON_MODELS := {
	Icon.FLOATING: preload("res://assets/checkers/floating_emblem.glb"),
	Icon.LIGHTNING: preload("res://assets/checkers/lightning.fbx"),
	Icon.STICKY: preload("res://assets/checkers/sticky_emblem.glb"),
	Icon.RUBBER: preload("res://assets/checkers/rubber_emblem.glb"),
	Icon.GHOST: preload("res://assets/checkers/ghost_emblem.glb"),
	Icon.SNIPER: preload("res://assets/checkers/sniper_emblem.glb"),
	Icon.EXPLOSIVE: preload("res://assets/checkers/explosive.glb"),
	Icon.ARMORED: preload("res://assets/checkers/armored.fbx"),
	Icon.SNOWFLAKE: preload("res://assets/checkers/snowflake.glb"),
	Icon.LUCKY: preload("res://assets/checkers/lucky.glb"),
	Icon.UNSTOPPABLE: preload("res://assets/checkers/unstoppable.glb"),
}
const ICON_TEXTURES := {
	Icon.LUCKY: [
		preload("res://assets/checkers/lucky_albedo.webp"),
		preload("res://assets/checkers/lucky_normal.webp"),
	],
	Icon.UNSTOPPABLE: [
		preload("res://assets/checkers/unstoppable_albedo.webp"),
		preload("res://assets/checkers/unstoppable_normal.webp"),
	],
	Icon.GHOST: [
		preload("res://assets/checkers/ghost_albedo.webp"),
		preload("res://assets/checkers/ghost_normal.webp"),
	],
	Icon.SNIPER: [
		preload("res://assets/checkers/sniper_albedo.webp"),
		preload("res://assets/checkers/sniper_normal.webp"),
	],
	Icon.FLOATING: [
		preload("res://assets/checkers/floating_albedo.webp"),
		preload("res://assets/checkers/floating_normal.webp"),
	],
	Icon.LIGHTNING: [
		preload("res://assets/checkers/lightning_albedo.webp"),
		preload("res://assets/checkers/lightning_normal.webp"),
	],
	Icon.STICKY: [
		preload("res://assets/checkers/magnet_albedo.webp"),
		preload("res://assets/checkers/sticky_normal.webp"),
	],
	Icon.RUBBER: [
		preload("res://assets/checkers/rubber_albedo.webp"),
		preload("res://assets/checkers/rubber_normal.webp"),
	],
	Icon.EXPLOSIVE: [
		preload("res://assets/checkers/explosive_albedo.webp"),
		preload("res://assets/checkers/explosive_normal.webp"),
	],
	Icon.ARMORED: [
		preload("res://assets/checkers/armored_albedo.webp"),
		preload("res://assets/checkers/armored_normal.webp"),
	],
	Icon.SNOWFLAKE: [
		preload("res://assets/checkers/snowflake_albedo.webp"),
		preload("res://assets/checkers/snowflake_normal.webp"),
	],
}

@export_enum("Light", "Dark") var side: int = 0
@export var icon: Icon = Icon.NONE
var ability: Icon:
	get: return _lucky_ability if icon == Icon.LUCKY else icon
var _lucky_ability := Icon.NONE
var falling := false
var slot := -1
var incoming_velocity := Vector3.ZERO
var fuse := -1.0
var exploded := false
var fuse_origin := Vector3.ZERO
var _fuse_sparks: FuseSparks
var lightning_used := false
var freeze_used := false
var frozen_turns := 0
var frozen_applied_turn := -1
var ghost_phasing := false
var solid_materials: Dictionary[MeshInstance3D, Material] = {}
var glued := false:
	set(value):
		glued = value
		if glued:
			if stretch_tween and stretch_tween.is_running():
				stretch_tween.kill()
			stretch_amount = 0.0
			_impact_basis = Basis.IDENTITY
			_update_visual_pose()
var airborne := false
var airborne_until_turn := -1
var float_cooldown := 0
var float_cooldown_until_turn := -1
var blast_cooldown := 0
var blast_cooldown_until_turn := -1
var blast_power_scale := 1.0
var unstoppable_shield := 0
var unstoppable_attacking := false
var _last_shield_hit_times: Dictionary[int, float] = {}
var wind_effect: MeshInstance3D
var wind_lift := 0.0
var wind_transition: Tween
var _hover_time := 0.0
var hovering := false:
	set(value):
		if hovering == value:
			return
		hovering = value
		if wind_effect:
			if hovering:
				wind_effect.show()
			if wind_transition and wind_transition.is_running():
				wind_transition.kill()
			wind_transition = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			wind_transition.tween_method(_set_wind_lift, wind_lift, float(hovering), 0.20)
			set_physics_process(true)
var status_fx: Node3D
var _ice_shell: Node3D
var _ice_particles: CPUParticles3D
var _ice_tween: Tween
var _shield_pips: Node3D
var _surface_rim_node: MeshInstance3D
var _cooldown_indicator: Node3D
var _cooldown_tween: Tween
var rail_boost_used := false
var zone_hits := 0
var zone_speed_pending := false
var zone_power := 1.0
var size_scale := 1.0
var _visual_size := 1.0
var _resize_tween: Tween
var _teleport_drop_age := -1.0
var _teleport_ground_y := 0.0
var _teleport_angles := Vector3.ZERO
var _teleport_squash := 0.0
var _teleport_rebound := 0.0
var _teleport_settle: Tween
var _teleport_collision_layer := 0
var _teleport_collision_mask := 0
var fall_velocity := Vector3.ZERO
var _fall_spin := 0.0
var _sliding_on_table := false
var _knockout_meshes: Array[MeshInstance3D] = []
var _fall_settled := false
var _knockout_time := 0.0
var stretch_tween: Tween
var stretch_amount := 0.0
var _impact_basis := Basis.IDENTITY
@onready var planar_body: RigidBody2D = $PlanarBody
@onready var planar_shape: CollisionShape2D = $PlanarBody/CollisionShape2D
@onready var contact_material: PhysicsMaterial = planar_body.physics_material_override
@onready var turn_aura := get_node_or_null("TurnAura") as MeshInstance3D
@onready var visual: Node3D = $Visual
var mass: float:
	get: return planar_body.mass
var radius: float:
	get: return RADIUS * size_scale
var teleport_dropping: bool:
	get: return _teleport_drop_age >= 0.0
var half_height: float:
	get: return HALF_HEIGHT * size_scale
var linear_velocity: Vector3:
	get: return _board_basis() * from_plane(planar_body.linear_velocity)


func _ready() -> void:
	set_physics_process(false)
	planar_shape.shape = planar_shape.shape.duplicate()
	place_on_board(position, rotation.y)
	planar_body.body_entered.connect(_report_contact)
	_refresh_contact_properties()
	if icon == Icon.SNOWFLAKE or icon == Icon.EXPLOSIVE or icon == Icon.LIGHTNING:
		_coat_surface()
		_add_surface_rim()
	elif icon == Icon.FLOATING or icon == Icon.LUCKY:
		_add_wind()
		wind_effect.visible = icon == Icon.FLOATING
	if icon != Icon.NONE:
		var emblem := _build_emblem(icon)
		emblem.name = "Emblem"
		visual.add_child(emblem)
	status_fx = Node3D.new()
	status_fx.name = &"StatusFX"
	add_child(status_fx)
	if icon == Icon.UNSTOPPABLE:
		unstoppable_shield = UNSTOPPABLE_MAX_HITS
		sync_unstoppable_freeze()
		_update_unstoppable_visual()
	_update_cooldown_visual()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if hovering:
		_hover_time += delta
	elif is_zero_approx(wind_lift):
		_hover_time = 0.0
		set_physics_process(false)
	_update_visual_pose()


static func to_plane(vector: Vector3) -> Vector2:
	return Vector2(vector.x, vector.z) * PIXELS_PER_UNIT


static func from_plane(vector: Vector2, height := 0.0) -> Vector3:
	return Vector3(vector.x / PIXELS_PER_UNIT, height, vector.y / PIXELS_PER_UNIT)


static func slide_distance(speed: float, drag: float, friction: float) -> float:
	return speed / drag - friction / (drag * drag) * log(1.0 + drag * speed / friction)


static func speed_after_slide(speed: float, drag: float, friction: float, remaining: float) -> float:
	var low := 0.0
	var high := speed
	for step in 8:
		var guess := (low + high) * 0.5
		if slide_distance(guess, drag, friction) < remaining:
			low = guess
		else:
			high = guess
	return (low + high) * 0.5


static func sweep_disc(offset: Vector3, direction: Vector3, clearance: float) -> float:
	var projection := offset.dot(direction)
	var gap := clearance * clearance - (offset - direction * projection).length_squared()
	if projection <= 0.0 or gap <= 0.0:
		return INF
	return maxf(projection - sqrt(gap), 0.0)


func place_on_board(point: Vector3, yaw: float) -> void:
	position = point
	rotation = Vector3(0.0, yaw, 0.0)
	planar_body.position = to_plane(point)
	# Positive 2D rotation maps to negative yaw on the XZ plane.
	planar_body.rotation = -yaw


func sync_planar_position() -> void:
	position = from_plane(planar_body.position, position.y)
	rotation = Vector3(0.0, -planar_body.rotation, 0.0)


func _board_basis() -> Basis:
	var board := get_parent_node_3d()
	return board.global_basis if board else Basis.IDENTITY


func set_zone_power(multiplier: float) -> void:
	if zone_power == multiplier:
		return
	zone_power = multiplier
	_refresh_contact_properties()


func roll_lucky_ability(rng: RandomNumberGenerator, _current_turn := 0) -> void:
	if icon != Icon.LUCKY:
		return
	if ghost_phasing:
		end_ghost_phase()
	_lucky_ability = LUCKY_ROLLS[rng.randi_range(0, LUCKY_ROLLS.size() - 1)]
	freeze_used = false
	lightning_used = false
	exploded = false
	fuse = -1.0
	if is_instance_valid(_fuse_sparks):
		_fuse_sparks.queue_free()
		_fuse_sparks = null
	blast_cooldown = 0
	blast_cooldown_until_turn = -1
	float_cooldown = 0
	float_cooldown_until_turn = -1
	unstoppable_attacking = false
	unstoppable_shield = UNSTOPPABLE_MAX_HITS if ability == Icon.UNSTOPPABLE else 0
	if wind_effect:
		wind_effect.visible = ability == Icon.FLOATING or hovering
	_refresh_contact_properties()
	sync_unstoppable_freeze()
	_update_unstoppable_visual()
	_update_blast_cooldown_visual()
	_update_cooldown_visual()


func ignores_puddles() -> bool:
	return false


func _refresh_contact_properties() -> void:
	planar_body.mass = ARMORED_MASS * zone_power if ability == Icon.ARMORED else 1.0
	planar_body.linear_damp = SNIPER_DAMP / zone_power if ability == Icon.SNIPER else NORMAL_DAMP
	match ability:
		Icon.RUBBER:
			contact_material.friction = RUBBER_FRICTION
			contact_material.bounce = minf(0.98, RUBBER_BOUNCE * zone_power)
		Icon.ARMORED:
			contact_material.friction = ARMORED_FRICTION
			contact_material.bounce = 0.0
		Icon.SNIPER:
			contact_material.friction = SNIPER_FRICTION
			contact_material.bounce = NORMAL_BOUNCE
		_:
			contact_material.friction = NORMAL_FRICTION
			contact_material.bounce = NORMAL_BOUNCE


func resize_in_zone(multiplier: float) -> void:
	if size_scale == multiplier:
		return
	position.y += HALF_HEIGHT * (multiplier - size_scale)
	size_scale = multiplier
	(planar_shape.shape as CircleShape2D).radius = radius * PIXELS_PER_UNIT
	if _resize_tween and _resize_tween.is_running():
		_resize_tween.kill()
	_update_visual_pose()
	_resize_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_resize_tween.tween_method(func(value: float) -> void:
		_visual_size = value
		_update_visual_pose(), _visual_size, multiplier, 0.18)


func apply_slide_friction(delta: float, stopping_distance := INF) -> void:
	if planar_body.sleeping:
		return
	planar_body.linear_velocity = planar_body.linear_velocity.move_toward(
		Vector2.ZERO, braking(linear_velocity.length_squared(), contact_material.friction,
			stopping_distance) * PIXELS_PER_UNIT * delta)


static func braking(speed_squared: float, friction: float, stopping_distance: float) -> float:
	return maxf(friction * SLIDE_GRAVITY, speed_squared / (2.0 * stopping_distance))


func apply_planar_impulse(velocity: Vector3, offset: Vector3) -> void:
	var world_to_board := _board_basis().inverse()
	var planar_velocity := to_plane(world_to_board * velocity)
	planar_body.sleeping = false
	planar_body.linear_velocity += planar_velocity
	if not offset.is_zero_approx():
		planar_body.apply_torque_impulse(to_plane(world_to_board * offset).cross(planar_velocity) * mass)


func stop_motion() -> void:
	planar_body.linear_velocity = Vector2.ZERO
	planar_body.angular_velocity = 0.0
	planar_body.sleeping = true


func begin_teleport_drop() -> void:
	stop_motion()
	incoming_velocity = Vector3.ZERO
	planar_body.freeze = true
	_teleport_collision_layer = planar_body.collision_layer
	_teleport_collision_mask = planar_body.collision_mask
	planar_body.collision_layer = 0
	planar_body.collision_mask = 0
	_teleport_ground_y = position.y
	_teleport_drop_age = 0.0
	position.y += TELEPORT_DROP_HEIGHT
	if stretch_tween and stretch_tween.is_running():
		stretch_tween.kill()
	if _teleport_settle and _teleport_settle.is_running():
		_teleport_settle.kill()
	stretch_amount = 0.0
	_impact_basis = Basis.IDENTITY
	_teleport_squash = 0.0
	_teleport_rebound = 0.0
	_teleport_angles = Vector3(0.26, -0.38, -0.19)
	_update_visual_pose()
	reset_physics_interpolation()


func advance_teleport_drop(delta: float) -> bool:
	_teleport_drop_age += delta
	var progress := clampf(_teleport_drop_age / TELEPORT_DROP_TIME, 0.0, 1.0)
	position.y = _teleport_ground_y + TELEPORT_DROP_HEIGHT * (1.0 - progress * progress)
	_teleport_angles = Vector3(0.26, -0.38, -0.19) * (1.0 - progress)
	_update_visual_pose()
	return progress >= 1.0


func finish_teleport_drop() -> void:
	_teleport_drop_age = -1.0
	planar_body.freeze = false
	planar_body.collision_layer = _teleport_collision_layer
	planar_body.collision_mask = _teleport_collision_mask
	stop_motion()
	sync_unstoppable_freeze()
	_set_teleport_settle(0.0)
	_teleport_settle = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_teleport_settle.tween_method(_set_teleport_settle, 0.0, 1.0, 0.23)


func _set_teleport_settle(progress: float) -> void:
	_teleport_squash = 0.23 * (1.0 - smoothstep(0.0, 0.34, progress))
	_teleport_rebound = 0.042 * sin(PI * smoothstep(0.20, 0.94, progress))
	_teleport_angles = Vector3(-0.13, 0.0, 0.095) * sin(progress * TAU) * (1.0 - progress)
	_update_visual_pose()


func show_turn_aura(active: bool) -> void:
	if turn_aura:
		turn_aura.visible = active and not falling and not is_frozen()


func set_turn_aura_selected(active: bool) -> void:
	if turn_aura:
		turn_aura.set_instance_shader_parameter("is_selected", active)


func stretch_on_impact(world_direction: Vector3, strength: float) -> void:
	if glued or is_immovable():
		return
	var peak := lerpf(0.19, 0.49, clampf(strength, 0.0, 1.0))
	if stretch_amount > peak:
		return
	if stretch_tween and stretch_tween.is_running():
		stretch_tween.kill()
	var axis := (_board_basis().inverse() * world_direction).slide(Vector3.UP).normalized()
	stretch_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	stretch_tween.tween_method(_apply_impact_stretch.bind(axis), stretch_amount, peak, 0.028).set_trans(
		Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	stretch_tween.tween_interval(0.045)
	stretch_tween.tween_method(_apply_impact_stretch.bind(axis), peak, -peak * 0.16, 0.16).set_trans(
		Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


	stretch_tween.tween_method(_apply_impact_stretch.bind(axis), -peak * 0.16, 0.0, 0.11).set_trans(
		Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _apply_impact_stretch(amount: float, board_axis: Vector3) -> void:
	stretch_amount = amount
	var axis := basis.inverse() * board_axis
	var alignment := Basis(Vector3.UP, atan2(-axis.z, axis.x))
	var scale_along_impact := Basis.from_scale(Vector3(1.0 + amount, 1.0 - amount * 0.32, 1.0 - amount * 0.71))
	_impact_basis = alignment * scale_along_impact * alignment.transposed()
	_update_visual_pose()


func _update_visual_pose() -> void:
	var yaw := angle_difference(0.0, _hover_time * 0.85)
	var pitch := sin(_hover_time * 4.5) * 0.14
	var roll := sin(_hover_time * 3.5 + 0.8) * 0.11
	var sway := Basis.from_euler(Vector3(pitch, yaw, roll) * wind_lift)
	var squash := Vector3(1.0 + _teleport_squash * 0.23, 1.0 - _teleport_squash, 1.0 + _teleport_squash * 0.23)
	visual.basis = (Basis.from_euler(_teleport_angles) * _impact_basis * sway).scaled(squash * _visual_size)
	var base_shift := HALF_HEIGHT * (_visual_size * squash.y - size_scale) + _teleport_rebound
	visual.position.y = base_shift + sin(_hover_time * 4.1) * 0.014 * wind_lift
	if turn_aura:
		turn_aura.scale = Vector3.ONE * _visual_size
		turn_aura.position.y = -0.0572 * _visual_size + base_shift
	if status_fx:
		status_fx.position.y = visual.position.y
		status_fx.scale = Vector3.ONE * _visual_size


func _coat_surface() -> void:
	var materials := ember_materials
	match icon:
		Icon.SNOWFLAKE: materials = blue_flame_materials
		Icon.LIGHTNING: materials = electric_materials
	for part: MeshInstance3D in [$Visual/OuterRim, $Visual/InnerInsert/Body,
			$Visual/InnerInsert/Trim, $Visual/InnerInsert/Face]:
		var base := part.get_active_material(0) as StandardMaterial3D
		if not base:
			continue
		if not materials.has(base):
			var coating := ShaderMaterial.new()
			coating.shader = SURFACE_SHADER
			coating.set_shader_parameter("blue_flame", icon == Icon.SNOWFLAKE)
			if icon == Icon.LIGHTNING:
				coating.set_shader_parameter("electric", true)
				coating.set_shader_parameter("arc_atlas", ARC_ATLAS)
			coating.set_shader_parameter("base_color", base.albedo_color)
			coating.set_shader_parameter("base_roughness", base.roughness)
			coating.set_shader_parameter("metal", base.metallic)
			if base.albedo_texture:
				coating.set_shader_parameter("wood_texture", base.albedo_texture)
			if base.normal_enabled and base.normal_texture:
				coating.set_shader_parameter("has_normal", true)
				coating.set_shader_parameter("surface_normal", base.normal_texture)
			materials[base] = coating
		part.material_override = materials[base]
		part.set_instance_shader_parameter("is_rim", part == $Visual/OuterRim)
		part.set_instance_shader_parameter("part_offset", to_local(part.global_position))


func _add_surface_rim() -> void:
	if surface_rim_mesh == null:
		surface_rim_mesh = CylinderMesh.new()
		surface_rim_mesh.top_radius = RADIUS
		surface_rim_mesh.bottom_radius = RADIUS + 0.004
		surface_rim_mesh.height = 0.118
		surface_rim_mesh.radial_segments = 48
		surface_rim_mesh.rings = 0
		surface_rim_mesh.cap_top = false
		surface_rim_mesh.cap_bottom = false
	if not surface_rim_materials.has(icon):
		var rim_material := ShaderMaterial.new()
		rim_material.shader = SURFACE_RIM_SHADER
		rim_material.set_shader_parameter("icy", icon == Icon.SNOWFLAKE)
		if icon == Icon.LIGHTNING:
			rim_material.set_shader_parameter("electric", true)
			rim_material.set_shader_parameter("arc_atlas", ARC_ATLAS)
		surface_rim_materials[icon] = rim_material
	var rim := MeshInstance3D.new()
	rim.name = "SurfaceEffect"
	rim.mesh = surface_rim_mesh
	rim.material_override = surface_rim_materials[icon]
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.position.y = 0.046
	if icon == Icon.LIGHTNING:
		rim.scale = Vector3(1.15, 1.13, 1.15)
	_surface_rim_node = rim
	$Visual.add_child(rim)


func _apply_ghost_look() -> void:
	# The inner cylinder would stack another see-through layer under the face.
	$Visual/InnerInsert/Body.hide()
	var emblem := visual.get_node_or_null("Emblem")
	for part: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		if not part.visible:
			continue
		var is_emblem := emblem != null and emblem.is_ancestor_of(part)
		var variant := side * 2 + int(is_emblem)
		if not ghost_materials.has(variant):
			var material := ShaderMaterial.new()
			material.shader = GHOST_SHADER
			material.set_shader_parameter("emblem", is_emblem)
			material.set_shader_parameter("hostile", side == 1)
			ghost_materials[variant] = material
		solid_materials[part] = part.material_override
		part.material_override = ghost_materials[variant]


func _add_wind() -> void:
	if not wind_mesh:
		var material := ShaderMaterial.new()
		material.shader = WIND_SHADER
		wind_mesh = CylinderMesh.new()
		wind_mesh.top_radius = 0.236
		wind_mesh.bottom_radius = 0.177
		wind_mesh.height = 0.24
		wind_mesh.radial_segments = 40
		wind_mesh.rings = 3
		wind_mesh.cap_top = false
		wind_mesh.cap_bottom = false
		wind_mesh.material = material
	wind_effect = MeshInstance3D.new()
	wind_effect.name = "WindVortex"
	wind_effect.mesh = wind_mesh
	wind_effect.custom_aabb = AABB(Vector3(-0.47, -0.51, -0.47), Vector3(0.94, 0.74, 0.94))
	wind_effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wind_effect.position.y = 0.055
	add_child(wind_effect)


func _set_wind_lift(amount: float) -> void:
	wind_lift = amount
	if is_zero_approx(amount) and icon == Icon.LUCKY and ability != Icon.FLOATING and not hovering:
		wind_effect.hide()
	wind_effect.set_instance_shader_parameter("hover_amount", amount)


func _build_emblem(kind: Icon) -> Node3D:
	var model := (ICON_MODELS[kind] as PackedScene).instantiate() as Node3D
	var emblem := model.get_child(0) as MeshInstance3D
	var bounds := emblem.get_aabb()
	var center := bounds.get_center()
	var radius_squared := 0.0
	var vertices: PackedVector3Array = emblem.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex in vertices:
		radius_squared = maxf(radius_squared, Vector2(vertex.x - center.x, vertex.y - center.y).length_squared())
	var face_scale := ICON_RADIUS / sqrt(radius_squared)
	var depth_scale := face_scale if kind == Icon.EXPLOSIVE else ICON_DEPTH / bounds.size.z
	# Imported emblems face +Z. Lay them face-up with the underside seated in the insert.
	var basis := Basis(Vector3.RIGHT, -PI / 2.0).scaled(Vector3(face_scale, depth_scale, face_scale))
	var underside := Vector3(center.x, center.y, bounds.position.z)
	emblem.transform = Transform3D(basis, Vector3.UP * ICON_SEAT - basis * underside)
	emblem.layers = 3
	if ICON_TEXTURES.has(kind):
		var textures: Array = ICON_TEXTURES[kind]
		var material := StandardMaterial3D.new()
		material.albedo_texture = textures[0]
		material.emission_enabled = true
		material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		material.emission_texture = textures[0]
		material.emission = Color.WHITE
		material.emission_energy_multiplier = 0.23
		material.roughness = 0.52
		material.normal_enabled = true
		material.normal_texture = textures[1]
		emblem.material_override = material
	return model


func _report_contact(body: Node) -> void:
	var other := body.get_parent() as Checker
	if other:
		struck.emit(other)


func start_fuse(power_scale := 1.0) -> void:
	fuse = FUSE_DURATION
	blast_power_scale = power_scale
	fuse_origin = global_position
	_fuse_sparks = FuseSparks.new()
	var tip := Vector3.UP * (ICON_SEAT + ICON_DEPTH)
	if icon == Icon.EXPLOSIVE:
		var model := visual.get_node("Emblem") as Node3D
		var emblem := model.get_child(0) as MeshInstance3D
		tip = model.transform * (emblem.transform * FUSE_TIP)
	_fuse_sparks.position = tip + Vector3.UP * 0.006
	visual.add_child(_fuse_sparks)


func tick_fuse(delta: float) -> bool:
	fuse -= delta
	if fuse <= 0.0:
		return true
	if is_instance_valid(_fuse_sparks):
		_fuse_sparks.set_heat(1.0 - fuse / FUSE_DURATION)
	return false


func finish_fuse(current_turn := 0) -> void:
	fuse = -1.0
	exploded = true
	blast_cooldown = 1
	blast_cooldown_until_turn = current_turn + 2
	blast_power_scale = 1.0
	if is_instance_valid(_fuse_sparks):
		_fuse_sparks.burst()
	_fuse_sparks = null
	_update_blast_cooldown_visual()
	_update_cooldown_visual()


func is_intangible() -> bool:
	return teleport_dropping or airborne or ghost_phasing


func is_frozen() -> bool:
	return frozen_turns > 0


func is_immovable() -> bool:
	return (ability == Icon.UNSTOPPABLE and unstoppable_shield > 0
		and not unstoppable_attacking and not falling and not teleport_dropping and not airborne)


func is_heavyweight() -> bool:
	return ability == Icon.ARMORED or ability == Icon.UNSTOPPABLE or size_scale > 1.05 or mass > 1.2


func apply_freeze(current_turn: int) -> void:
	if falling:
		return
	frozen_turns = 1
	frozen_applied_turn = current_turn
	show_turn_aura(false)
	_update_frozen_visual()


func tick_freeze_turn(turn_just_ended: int, current_turn: int) -> void:
	if frozen_turns <= 0:
		return
	if side == turn_just_ended and frozen_applied_turn < current_turn - 1:
		frozen_turns = maxi(0, frozen_turns - 1)
		_update_frozen_visual()


func can_trigger_float() -> bool:
	return (ability == Icon.FLOATING and not airborne and float_cooldown <= 0
		and not falling and not teleport_dropping)


func begin_airborne(current_turn: int) -> void:
	if falling:
		return
	airborne = true
	airborne_until_turn = current_turn + 2
	hovering = true
	planar_body.collision_layer = 0
	planar_body.collision_mask = 0
	sync_unstoppable_freeze()


func should_land_airborne(current_turn: int) -> bool:
	return airborne and airborne_until_turn >= 0 and current_turn >= airborne_until_turn


func end_airborne(cooldown_until_turn: int) -> void:
	airborne = false
	airborne_until_turn = -1
	hovering = false
	float_cooldown = 1
	float_cooldown_until_turn = cooldown_until_turn
	if not falling and not ghost_phasing and not teleport_dropping:
		planar_body.collision_layer = 1
		planar_body.collision_mask = 1
	sync_unstoppable_freeze()
	_update_cooldown_visual()


func can_prime_blast() -> bool:
	return (ability == Icon.EXPLOSIVE and fuse < 0.0 and blast_cooldown <= 0
		and not exploded and not falling and not teleport_dropping)


func tick_cooldowns(current_turn: int) -> void:
	var changed := false
	if float_cooldown > 0 and float_cooldown_until_turn >= 0 and current_turn >= float_cooldown_until_turn:
		float_cooldown = 0
		float_cooldown_until_turn = -1
		changed = true
	if blast_cooldown > 0 and blast_cooldown_until_turn >= 0 and current_turn >= blast_cooldown_until_turn:
		blast_cooldown = 0
		blast_cooldown_until_turn = -1
		exploded = false
		_update_blast_cooldown_visual()
		changed = true
	if changed:
		_update_cooldown_visual()


func begin_ghost_phase() -> void:
	if ability != Icon.GHOST or ghost_phasing:
		return
	ghost_phasing = true
	planar_body.collision_layer = 0
	planar_body.collision_mask = 0
	_apply_ghost_look()


func end_ghost_phase() -> void:
	if not ghost_phasing:
		return
	ghost_phasing = false
	if not falling and not airborne and not teleport_dropping:
		planar_body.collision_layer = 1
		planar_body.collision_mask = 1
	if not solid_materials.is_empty():
		for part: MeshInstance3D in solid_materials:
			if is_instance_valid(part):
				part.material_override = solid_materials[part]
		solid_materials.clear()
	$Visual/InnerInsert/Body.show()


func spend_ghost() -> void:
	end_ghost_phase()


func sync_unstoppable_freeze() -> void:
	if process_mode == Node.PROCESS_MODE_DISABLED or falling or teleport_dropping:
		return
	var immovable := is_immovable()
	planar_body.freeze_mode = RigidBody2D.FREEZE_MODE_STATIC
	planar_body.freeze = immovable
	if immovable:
		stop_motion()


func absorb_unstoppable_hit(attacker: Checker, time_sec: float) -> bool:
	if not is_immovable():
		return false
	var aid := attacker.get_instance_id() if is_instance_valid(attacker) else 0
	var prev: float = _last_shield_hit_times.get(aid, -1.0)
	if prev >= 0.0 and (time_sec - prev) < 0.08:
		return false
	_last_shield_hit_times[aid] = time_sec
	unstoppable_shield = maxi(0, unstoppable_shield - 1)
	_update_unstoppable_visual()
	if unstoppable_shield == 0:
		sync_unstoppable_freeze()
	return true


static func _add_outward_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, center: Vector3) -> void:
	var centroid := (a + b + c) / 3.0
	var normal := (c - a).cross(b - a)
	if normal.dot(centroid - center) < 0.0:
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)
	else:
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)


static func _build_ice_dome_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	const SEGMENTS := 9
	var base_ring: Array[Vector3] = []
	var shoulder_ring: Array[Vector3] = []
	var crown_ring: Array[Vector3] = []
	for i in SEGMENTS:
		var a := TAU * float(i) / float(SEGMENTS)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var r_base := RADIUS * 1.24 + sin(float(i) * 2.7 + 0.4) * 0.015
		var r_shoulder := RADIUS * 1.15 + cos(float(i) * 3.1) * 0.014
		var r_crown := RADIUS * 0.78 + sin(float(i) * 4.1 + 1.1) * 0.014
		var y_shoulder := HALF_HEIGHT * 1.35 + cos(float(i) * 2.3) * 0.010
		var y_crown := HALF_HEIGHT * 2.15 + sin(float(i) * 3.5) * 0.012
		base_ring.append(dir * r_base)
		shoulder_ring.append(dir * r_shoulder + Vector3.UP * y_shoulder)
		crown_ring.append(dir * r_crown + Vector3.UP * y_crown)
	var apex := Vector3(0.016, HALF_HEIGHT * 2.65, -0.012)
	var center := Vector3(0.0, HALF_HEIGHT * 1.1, 0.0)
	for i in SEGMENTS:
		var j := (i + 1) % SEGMENTS
		_add_outward_tri(st, base_ring[i], base_ring[j], shoulder_ring[j], center)
		_add_outward_tri(st, base_ring[i], shoulder_ring[j], shoulder_ring[i], center)
		_add_outward_tri(st, shoulder_ring[i], shoulder_ring[j], crown_ring[j], center)
		_add_outward_tri(st, shoulder_ring[i], crown_ring[j], crown_ring[i], center)
		_add_outward_tri(st, crown_ring[i], crown_ring[j], apex, center)
	st.generate_normals()
	return st.commit()


static func _build_ice_spire_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	const SIDES := 5
	var base_ring: Array[Vector3] = []
	var shoulder_ring: Array[Vector3] = []
	for i in SIDES:
		var a := TAU * float(i) / float(SIDES)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var jitter := 1.0 + 0.14 * sin(float(i) * 2.4)
		base_ring.append(dir * (0.032 * jitter))
		shoulder_ring.append(dir * (0.023 * jitter) + Vector3.UP * 0.095)
	var apex := Vector3(0.004, 0.148, -0.003)
	var center := Vector3(0.0, 0.06, 0.0)
	for i in SIDES:
		var j := (i + 1) % SIDES
		_add_outward_tri(st, base_ring[i], base_ring[j], shoulder_ring[j], center)
		_add_outward_tri(st, base_ring[i], shoulder_ring[j], shoulder_ring[i], center)
		_add_outward_tri(st, shoulder_ring[i], shoulder_ring[j], apex, center)
	st.generate_normals()
	return st.commit()


static func _ensure_ice_resources() -> void:
	if _ice_shell_mat == null:
		_ice_shell_mat = ShaderMaterial.new()
		_ice_shell_mat.shader = FROZEN_ICE_SHADER
		_ice_shell_mat.set_shader_parameter("noise_tex", KNOCKOUT_NOISE)
		_ice_shell_mat.set_shader_parameter("alpha_core", 0.36)
		_ice_shell_mat.set_shader_parameter("alpha_rim", 0.92)
		_ice_shell_mat.set_shader_parameter("emission_strength", 0.85)
	if _ice_spire_mat == null:
		_ice_spire_mat = ShaderMaterial.new()
		_ice_spire_mat.shader = FROZEN_ICE_SHADER
		_ice_spire_mat.set_shader_parameter("noise_tex", KNOCKOUT_NOISE)
		_ice_spire_mat.set_shader_parameter("deep_color", Vector3(0.14, 0.50, 0.78))
		_ice_spire_mat.set_shader_parameter("mid_color", Vector3(0.50, 0.86, 1.0))
		_ice_spire_mat.set_shader_parameter("rim_color", Vector3(0.92, 0.99, 1.0))
		_ice_spire_mat.set_shader_parameter("alpha_core", 0.54)
		_ice_spire_mat.set_shader_parameter("alpha_rim", 0.96)
		_ice_spire_mat.set_shader_parameter("emission_strength", 1.05)
	if _ice_frost_mat == null:
		_ice_frost_mat = ShaderMaterial.new()
		_ice_frost_mat.shader = FROZEN_FROST_SHADER
		_ice_frost_mat.set_shader_parameter("noise_tex", KNOCKOUT_NOISE)
	if _ice_dome_mesh == null:
		_ice_dome_mesh = _build_ice_dome_mesh()
	if _ice_spire_mesh == null:
		_ice_spire_mesh = _build_ice_spire_mesh()
	if _ice_mote_mesh == null:
		_ice_mote_mesh = SphereMesh.new()
		_ice_mote_mesh.radius = 0.011
		_ice_mote_mesh.height = 0.022
		_ice_mote_mesh.radial_segments = 4
		_ice_mote_mesh.rings = 1
		var mote_mat := StandardMaterial3D.new()
		mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mote_mat.vertex_color_use_as_albedo = true
		mote_mat.albedo_color = Color(0.85, 0.97, 1.0, 1.0)
		_ice_mote_mesh.material = mote_mat
	if _ice_mote_ramp == null:
		_ice_mote_ramp = Gradient.new()
		_ice_mote_ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
		_ice_mote_ramp.colors = PackedColorArray([
			Color(0.55, 0.90, 1.0, 0.0),
			Color(0.82, 0.97, 1.0, 0.92),
			Color(0.58, 0.90, 1.0, 0.72),
			Color(0.55, 0.90, 1.0, 0.0),
		])


func _update_frozen_visual() -> void:
	if not status_fx:
		return
	if frozen_turns <= 0:
		if is_instance_valid(_ice_shell):
			_ice_shell.hide()
		if is_instance_valid(_ice_particles):
			_ice_particles.emitting = false
		return
	var was_hidden := not is_instance_valid(_ice_shell) or not _ice_shell.visible
	if not is_instance_valid(_ice_shell):
		_ensure_ice_resources()
		_ice_shell = Node3D.new()
		_ice_shell.name = &"IceShell"
		status_fx.add_child(_ice_shell)

		var frost_plane := PlaneMesh.new()
		frost_plane.size = Vector2(RADIUS * 4.4, RADIUS * 4.4)
		var frost_patch := MeshInstance3D.new()
		frost_patch.name = &"FrostPatch"
		frost_patch.mesh = frost_plane
		frost_patch.material_override = _ice_frost_mat
		frost_patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		frost_patch.position = Vector3(0.0, -HALF_HEIGHT + 0.008, 0.0)
		_ice_shell.add_child(frost_patch)

		var dome := MeshInstance3D.new()
		dome.name = &"IceDome"
		dome.mesh = _ice_dome_mesh
		dome.material_override = _ice_shell_mat
		dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dome.position = Vector3(0.0, -HALF_HEIGHT + 0.004, 0.0)
		_ice_shell.add_child(dome)

		const SPIRE_ANGLES := [0.15, 0.88, 1.54, 2.26, 2.95, 3.68, 4.42, 5.10, 5.76]
		const SPIRE_SCALES := [1.18, 0.74, 1.05, 0.66, 1.26, 0.82, 1.12, 0.70, 0.94]
		const SPIRE_TILTS := [0.34, 0.52, 0.28, 0.56, 0.30, 0.46, 0.36, 0.50, 0.40]
		const SPIRE_RADII := [1.02, 1.12, 0.96, 1.14, 1.00, 1.08, 0.98, 1.10, 1.04]
		for i in SPIRE_ANGLES.size():
			var angle: float = SPIRE_ANGLES[i]
			var spire := MeshInstance3D.new()
			spire.mesh = _ice_spire_mesh
			spire.material_override = _ice_spire_mat
			spire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var dir := Vector3(cos(angle), 0.0, sin(angle))
			spire.position = dir * (RADIUS * SPIRE_RADII[i]) + Vector3(0.0, -HALF_HEIGHT + 0.010, 0.0)
			spire.basis = (Basis(Vector3.UP, -angle + 0.18 * sin(float(i)))
				* Basis(Vector3.FORWARD, SPIRE_TILTS[i])
				* Basis(Vector3.UP, float(i) * 0.7))
			spire.scale = Vector3.ONE * SPIRE_SCALES[i]
			_ice_shell.add_child(spire)

		_ice_particles = CPUParticles3D.new()
		_ice_particles.name = &"FrostMotes"
		_ice_particles.amount = 14
		_ice_particles.lifetime = 1.15
		_ice_particles.local_coords = true
		_ice_particles.mesh = _ice_mote_mesh
		_ice_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ice_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		_ice_particles.emission_ring_axis = Vector3.UP
		_ice_particles.emission_ring_radius = RADIUS * 1.18
		_ice_particles.emission_ring_inner_radius = RADIUS * 0.82
		_ice_particles.emission_ring_height = HALF_HEIGHT * 1.4
		_ice_particles.direction = Vector3.UP
		_ice_particles.spread = 46.0
		_ice_particles.initial_velocity_min = 0.05
		_ice_particles.initial_velocity_max = 0.13
		_ice_particles.gravity = Vector3(0.0, 0.05, 0.0)
		_ice_particles.angular_velocity_min = -90.0
		_ice_particles.angular_velocity_max = 90.0
		_ice_particles.scale_amount_min = 0.55
		_ice_particles.scale_amount_max = 1.15
		_ice_particles.color_ramp = _ice_mote_ramp
		_ice_shell.add_child(_ice_particles)

	_ice_shell.show()
	if is_instance_valid(_ice_particles):
		_ice_particles.emitting = true
	if was_hidden:
		if _ice_tween and _ice_tween.is_running():
			_ice_tween.kill()
		_ice_shell.scale = Vector3(0.72, 0.45, 0.72)
		_ice_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_ice_tween.tween_property(_ice_shell, "scale", Vector3.ONE, 0.20)


func _update_unstoppable_visual() -> void:
	if not status_fx or process_mode == Node.PROCESS_MODE_DISABLED:
		if is_instance_valid(_shield_pips):
			_shield_pips.hide()
		return
	var show_pips := ability == Icon.UNSTOPPABLE and unstoppable_shield > 0 and not falling
	if not show_pips:
		if is_instance_valid(_shield_pips):
			_shield_pips.hide()
		return
	if not is_instance_valid(_shield_pips):
		if _shield_pip_mat == null:
			_shield_pip_mat = StandardMaterial3D.new()
			_shield_pip_mat.albedo_color = Color(1.0, 0.80, 0.34)
			_shield_pip_mat.metallic = 0.65
			_shield_pip_mat.roughness = 0.25
			_shield_pip_mat.emission_enabled = true
			_shield_pip_mat.emission = Color(1.0, 0.68, 0.18)
			_shield_pip_mat.emission_energy_multiplier = 0.95
		_shield_pips = Node3D.new()
		_shield_pips.name = &"ShieldPips"
		status_fx.add_child(_shield_pips)
		var gem_mesh := CylinderMesh.new()
		gem_mesh.top_radius = 0.015
		gem_mesh.bottom_radius = 0.023
		gem_mesh.height = 0.038
		gem_mesh.radial_segments = 6
		for i in UNSTOPPABLE_MAX_HITS:
			var angle := TAU * float(i) / float(UNSTOPPABLE_MAX_HITS)
			var pip := MeshInstance3D.new()
			pip.mesh = gem_mesh
			pip.material_override = _shield_pip_mat
			pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pip.position = Vector3(cos(angle) * RADIUS * 0.92, HALF_HEIGHT + 0.036, sin(angle) * RADIUS * 0.92)
			_shield_pips.add_child(pip)
	_shield_pips.show()
	for i in _shield_pips.get_child_count():
		_shield_pips.get_child(i).visible = i < unstoppable_shield


func _update_blast_cooldown_visual() -> void:
	if is_instance_valid(_surface_rim_node) and icon == Icon.EXPLOSIVE:
		_surface_rim_node.visible = blast_cooldown <= 0


func is_on_cooldown() -> bool:
	return (ability == Icon.EXPLOSIVE and blast_cooldown > 0) or (ability == Icon.FLOATING and float_cooldown > 0)


static func _sd_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var pa := p - a
	var ba := b - a
	var h := clampf(pa.dot(ba) / maxf(ba.length_squared(), 0.0001), 0.0, 1.0)
	return (pa - ba * h).length()


static func _sd_triangle(p: Vector2, p0: Vector2, p1: Vector2, p2: Vector2) -> float:
	var e0 := p1 - p0
	var e1 := p2 - p1
	var e2 := p0 - p2
	var v0 := p - p0
	var v1 := p - p1
	var v2 := p - p2
	var pq0 := v0 - e0 * clampf(v0.dot(e0) / maxf(e0.length_squared(), 0.0001), 0.0, 1.0)
	var pq1 := v1 - e1 * clampf(v1.dot(e1) / maxf(e1.length_squared(), 0.0001), 0.0, 1.0)
	var pq2 := v2 - e2 * clampf(v2.dot(e2) / maxf(e2.length_squared(), 0.0001), 0.0, 1.0)
	var s := signf(e0.x * e2.y - e0.y * e2.x)
	var d := Vector2(
		minf(minf(pq0.length_squared(), pq1.length_squared()), pq2.length_squared()),
		minf(minf(s * (v0.x * e0.y - v0.y * e0.x), s * (v1.x * e1.y - v1.y * e1.x)), s * (v2.x * e2.y - v2.y * e2.x))
	)
	return -sqrt(d.x) * signf(d.y)


static func _build_cooldown_badge_texture() -> ImageTexture:
	const SIZE := 128
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var center := Vector2(63.5, 63.5)
	var bg_col := Color(0.10, 0.07, 0.055, 0.92)
	var border_col := Color("c9924a")
	var arc_col := Color("ffd073")
	var glyph_col := Color("ffead0")
	var arrow_p0 := center + Vector2(-33.0, -12.5)
	var arrow_p1 := center + Vector2(-42.5, 1.0)
	var arrow_p2 := center + Vector2(-23.5, 1.0)
	var top_a := center + Vector2(-8.5, -13.0)
	var top_b := center + Vector2(8.5, -13.0)
	var bot_a := center + Vector2(-8.5, 13.0)
	var bot_b := center + Vector2(8.5, 13.0)
	var waist := center
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(float(x), float(y))
			var rel := p - center
			var r := rel.length()
			var bg_alpha := 1.0 - smoothstep(52.5, 54.5, r)
			if bg_alpha <= 0.001:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var col := Color(bg_col.r, bg_col.g, bg_col.b, bg_col.a * bg_alpha)
			var border_mask := smoothstep(46.5, 48.0, r) * (1.0 - smoothstep(52.0, 53.8, r))
			col = col.lerp(Color(border_col.r, border_col.g, border_col.b, bg_alpha), border_mask)

			# 270-degree recharge arc sweeping clockwise from 12 o'clock to 9 o'clock.
			var ang := fposmod(atan2(rel.y, rel.x) + PI * 0.5, TAU)
			var radial_arc := absf(r - 33.0) - 4.0
			var arc_dist := radial_arc
			if ang > 1.5 * PI:
				var d_start := (p - (center + Vector2(0.0, -33.0))).length() - 4.0
				var d_end := (p - (center + Vector2(-33.0, 0.0))).length() - 4.0
				arc_dist = minf(d_start, d_end)
			var arrow_dist := _sd_triangle(p, arrow_p0, arrow_p1, arrow_p2)
			var arc_alpha := 1.0 - smoothstep(-0.7, 1.1, minf(arc_dist, arrow_dist))
			col = col.lerp(Color(arc_col.r, arc_col.g, arc_col.b, 1.0), arc_alpha)

			# Center hourglass silhouette.
			var d_top_tri := _sd_triangle(p, top_a + Vector2(1.0, 1.5), top_b + Vector2(-1.0, 1.5), waist)
			var d_bot_tri := _sd_triangle(p, bot_a + Vector2(1.0, -1.5), waist, bot_b + Vector2(-1.0, -1.5))
			var d_top_cap := _sd_segment(p, top_a, top_b) - 1.7
			var d_bot_cap := _sd_segment(p, bot_a, bot_b) - 1.7
			var glyph_dist := minf(minf(d_top_tri, d_bot_tri), minf(d_top_cap, d_bot_cap))
			var glyph_alpha := 1.0 - smoothstep(-0.7, 1.0, glyph_dist)
			col = col.lerp(Color(glyph_col.r, glyph_col.g, glyph_col.b, 1.0), glyph_alpha)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _update_cooldown_visual() -> void:
	var active := status_fx != null and process_mode != Node.PROCESS_MODE_DISABLED and not falling and is_on_cooldown()
	if not active:
		if _cooldown_tween and _cooldown_tween.is_running():
			_cooldown_tween.kill()
		if is_instance_valid(_cooldown_indicator):
			_cooldown_indicator.hide()
		return
	if not is_instance_valid(_cooldown_indicator):
		if _cooldown_badge_tex == null:
			_cooldown_badge_tex = _build_cooldown_badge_texture()
		if _cooldown_ring_mat == null:
			_cooldown_ring_mat = StandardMaterial3D.new()
			_cooldown_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_cooldown_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_cooldown_ring_mat.albedo_color = Color(0.95, 0.72, 0.34, 0.72)
			_cooldown_ring_mat.no_depth_test = true
			_cooldown_ring_mat.render_priority = 20
		_cooldown_indicator = Node3D.new()
		_cooldown_indicator.name = &"CooldownIndicator"
		status_fx.add_child(_cooldown_indicator)

		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = RADIUS * 1.03
		ring_mesh.outer_radius = RADIUS * 1.13
		ring_mesh.rings = 32
		ring_mesh.ring_segments = 8
		var ring := MeshInstance3D.new()
		ring.name = &"CooldownRing"
		ring.mesh = ring_mesh
		ring.material_override = _cooldown_ring_mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = Vector3(0.0, -HALF_HEIGHT + 0.015, 0.0)
		ring.scale = Vector3(1.0, 0.25, 1.0)
		_cooldown_indicator.add_child(ring)

		var badge := Sprite3D.new()
		badge.name = &"CooldownBadge"
		badge.texture = _cooldown_badge_tex
		badge.pixel_size = 0.0020
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		badge.no_depth_test = true
		badge.render_priority = 22
		badge.shaded = false
		badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		badge.position = Vector3(0.0, HALF_HEIGHT + 0.145, 0.0)
		_cooldown_indicator.add_child(badge)

	_cooldown_indicator.show()
	var badge_node := _cooldown_indicator.get_node_or_null("CooldownBadge") as Sprite3D
	if badge_node and (_cooldown_tween == null or not _cooldown_tween.is_running()):
		badge_node.position.y = HALF_HEIGHT + 0.145
		badge_node.scale = Vector3.ONE
		_cooldown_tween = create_tween().set_loops()
		_cooldown_tween.tween_property(badge_node, "position:y", HALF_HEIGHT + 0.165, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_cooldown_tween.parallel().tween_property(badge_node, "scale", Vector3.ONE * 1.06, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_cooldown_tween.tween_property(badge_node, "position:y", HALF_HEIGHT + 0.145, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_cooldown_tween.parallel().tween_property(badge_node, "scale", Vector3.ONE, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func is_in_motion() -> bool:
	return not planar_body.sleeping and (linear_velocity.length_squared() > REST_SPEED_SQUARED
		or absf(planar_body.angular_velocity) > 0.6)


static func blast_velocity(offset: Vector3, power: float, strength_scale := 1.0) -> Vector3:
	var strength := BLAST_STRENGTH * power * strength_scale * (1.0 - offset.length() / (BLAST_RANGE * power))
	return offset.normalized() * maxf(strength, 0.0)


func shot_multiplier() -> float:
	match ability:
		Icon.ARMORED: return 1.0 + 1.55 * zone_power
		Icon.SNIPER: return 1.0 + 0.35 * zone_power
		_: return 1.0


func leave_board(outward: Vector3) -> void:
	falling = true
	airborne = false
	hovering = false
	frozen_turns = 0
	unstoppable_attacking = false
	_prepare_knockout()
	show_turn_aura(false)
	_update_cooldown_visual()
	if wind_effect:
		wind_effect.hide()
	if status_fx:
		status_fx.hide()
	fall_velocity = linear_velocity
	# A slow piece still tips clear of the raised board after its center crosses the edge.
	fall_velocity += outward * maxf(1.18 - fall_velocity.dot(outward), 0.0)
	_fall_spin = clampf(-planar_body.angular_velocity, -20.0, 20.0)
	stop_motion()
	planar_body.freeze = true
	planar_body.collision_layer = 0
	planar_body.collision_mask = 0


func animate_fall(delta: float, table_y: float, table_radius: float, floor_y: float, room: Rect2) -> bool:
	if not _fall_settled:
		_advance_fall(delta, table_y, table_radius, floor_y, room)
	return _update_knockout(delta / maxf(Engine.time_scale, 0.001))


func _advance_fall(delta: float, table_y: float, table_radius: float, floor_y: float, room: Rect2) -> void:

	var start := global_position
	var tabletop := table_y + half_height
	var floor := floor_y + half_height
	var radius_squared := table_radius * table_radius
	if not _sliding_on_table:
		fall_velocity.y -= SLIDE_GRAVITY * delta
	var point := start + fall_velocity * delta
	if _sliding_on_table:
		_sliding_on_table = Vector2(point.x, point.z).length_squared() <= radius_squared
		if _sliding_on_table:
			fall_velocity = fall_velocity.move_toward(Vector3.ZERO, TABLE_FRICTION * delta)
			_fall_spin = move_toward(_fall_spin, 0.0, 20.0 * delta)
			if fall_velocity.is_zero_approx() and is_zero_approx(_fall_spin):
				_fall_settled = true
	elif start.y >= tabletop and point.y < tabletop:
		var contact := start.lerp(point, inverse_lerp(start.y, point.y, tabletop))
		if Vector2(contact.x, contact.z).length_squared() <= radius_squared:
			_sliding_on_table = true
			fall_velocity = fall_velocity.slide(Vector3.UP) * 0.84
			_fall_spin *= 0.62
			point = contact
	var wall_x := clampf(point.x, room.position.x + radius, room.end.x - radius)
	var wall_z := clampf(point.z, room.position.y + radius, room.end.y - radius)
	if wall_x != point.x:
		point.x = wall_x
		fall_velocity.x *= -0.25
	if wall_z != point.z:
		point.z = wall_z
		fall_velocity.z *= -0.25
	if point.y <= floor:
		point.y = floor
		_fall_settled = true
	global_position = point
	rotation.y += _fall_spin * delta


func _prepare_knockout() -> void:
	# Project the whole checker into a single baked pattern, across its separate meshes.
	var inverse_visual := visual.global_transform.affine_inverse()
	var u_axis := Vector3(1.0, 0.27, 0.17) / (RADIUS * 2.0)
	var v_axis := Vector3(-0.18, 0.64, 1.0) / (RADIUS * 2.0)
	for part: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		if not part.visible or part.mesh == null:
			continue
		if part.material_override:
			part.material_override = _knockout_material(part.material_override)
		else:
			for surface in part.mesh.get_surface_count():
				part.set_surface_override_material(surface, _knockout_material(part.get_active_material(surface)))
		var relative := inverse_visual * part.global_transform
		var transposed := relative.basis.transposed()
		var u := transposed * u_axis
		var v := transposed * v_axis
		part.set_instance_shader_parameter("knockout_u", Vector4(u.x, u.y, u.z,
			u_axis.dot(relative.origin) + slot * 0.23))
		part.set_instance_shader_parameter("knockout_v", Vector4(v.x, v.y, v.z,
			v_axis.dot(relative.origin) + side * 0.37))
		_knockout_meshes.append(part)


func _knockout_material(base: Material) -> ShaderMaterial:
	if base is ShaderMaterial:
		var shader_material := base as ShaderMaterial
		shader_material.set_shader_parameter("knockout_noise", KNOCKOUT_NOISE)
		return shader_material

	var material := ShaderMaterial.new()
	material.shader = KNOCKOUT_DISSOLVE
	material.set_shader_parameter("knockout_noise", KNOCKOUT_NOISE)
	var standard := base as StandardMaterial3D
	if standard:
		material.render_priority = standard.render_priority
		material.set_shader_parameter("tint", standard.albedo_color)
		material.set_shader_parameter("albedo_texture", standard.albedo_texture)
		material.set_shader_parameter("roughness", standard.roughness)
		material.set_shader_parameter("metallic", standard.metallic)
		if standard.normal_enabled and standard.normal_texture:
			material.set_shader_parameter("normal_texture", standard.normal_texture)
			material.set_shader_parameter("normal_strength", standard.normal_scale)
		if standard.emission_enabled:
			material.set_shader_parameter("emission", standard.emission)
			material.set_shader_parameter("emission_texture", standard.emission_texture)
			material.set_shader_parameter("emission_strength", standard.emission_energy_multiplier)
	return material


func _update_knockout(delta: float) -> bool:
	_knockout_time += delta
	if _knockout_time < KNOCKOUT_HOLD:
		return false
	var progress := smoothstep(KNOCKOUT_HOLD, KNOCKOUT_HOLD + KNOCKOUT_FADE, _knockout_time)
	for part in _knockout_meshes:
		part.set_instance_shader_parameter("knockout_progress", progress)
	if progress < 1.0:
		return false
	_fall_settled = true
	return true
