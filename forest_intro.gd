extends Node3D

signal finished

const WALK_TIME := 10.5
const WALK_DISTANCE := 27.0
const FALL_START := 12.2
const FALL_DURATION := 0.95
const FALL_SOUND_AT := 12.99
const FADE_START := 13.15
const END_TIME := 14.2
const OPEN_TIME := 1.1
const SKIP_TIME := 0.4
const EYE_HEIGHT := 1.65
const IZBA_POSITION := Vector2(0.0, -40.0)
const TERRAIN_X := Vector2(-80.0, 80.0)
const TERRAIN_Z := Vector2(-135.0, 35.0)
const TERRAIN_STEP := 2.0
const FOOTSTEP_VOLUME_DB := -5.0

const SPRUCE_PATHS := [
	"res://assets/forest/spruce_tall.glb",
	"res://assets/forest/spruce_wide.glb",
	"res://assets/forest/spruce_young.glb",
]
const DEAD_SPRUCE_PATH := "res://assets/forest/dead_spruce.glb"
const IZBA_MODEL_PATH := "res://assets/forest/izba_exterior.glb"

@export var bark_material: Material
@export var rock_material: Material
@export var snow_material: Material

@onready var camera: Camera3D = $Camera
@onready var snow: GPUParticles3D = $Camera/Snow
@onready var blizzard_gusts: GPUParticles3D = $Camera/BlizzardGusts
@onready var window_light: OmniLight3D = $Izba/WindowLight
@onready var porch_light: OmniLight3D = $Izba/PorchLight
@onready var fade_layer: CanvasLayer = $FadeLayer
@onready var fade: ColorRect = $FadeLayer/Fade
@onready var vignette: ColorRect = $FadeLayer/Vignette
@onready var footsteps: AudioStreamPlayer = $Footsteps
@onready var fall_sound: AudioStreamPlayer = $FallSound

var build_on_ready := true
var _built := false
var _building := false
var _time := 0.0
var _step := 0.0
var _playing := false
var _fall_played := false
var _skip_at := -1.0
var _hills := FastNoiseLite.new()
var _bumps := FastNoiseLite.new()


func _ready() -> void:
	set_process(false)
	set_process_input(false)
	_hills.seed = 11
	_hills.frequency = 0.017
	_bumps.seed = 5
	_bumps.frequency = 0.06
	(footsteps.stream as AudioStreamMP3).loop = true
	if OS.has_feature("web"):
		$Moon.directional_shadow_max_distance = 24.0
		snow.amount = 2200
		snow.preprocess = 2.0
		blizzard_gusts.amount = 450
		blizzard_gusts.preprocess = 1.2
	if build_on_ready:
		_build_terrain()
		_build_forest()
		_build_props()
		_build_cabin()
		_built = true


func is_built() -> bool:
	return _built


func build_async() -> void:
	if _built:
		return
	if _building:
		while not _built and is_inside_tree():
			await get_tree().process_frame
		return
	_building = true
	_build_terrain()
	await get_tree().process_frame
	if not is_inside_tree():
		_building = false
		return
	var web_build := OS.has_feature("web")
	_scatter_glb_variants("Spruces", SPRUCE_PATHS, 950, 7, 4.1, 46.0, 9.2, Vector2(0.85, 1.45), 0.12, true, 0.04, not web_build)
	await get_tree().process_frame
	if not is_inside_tree():
		_building = false
		return
	_scatter_glb_variants("DeadSpruces", [DEAD_SPRUCE_PATH], 55, 23, 4.4, 42.0, 9.5, Vector2(0.85, 1.35), 0.15, false, 0.08, not web_build)
	await get_tree().process_frame
	if not is_inside_tree():
		_building = false
		return
	_build_props()
	await get_tree().process_frame
	if not is_inside_tree():
		_building = false
		return
	_build_cabin()
	_built = true
	_building = false


func play() -> void:
	_time = 0.0
	_step = 0.0
	_fall_played = false
	_skip_at = -1.0
	_playing = true
	fade.color.a = 1.0
	show()
	fade_layer.show()
	snow.emitting = true
	blizzard_gusts.emitting = true
	camera.make_current()
	_update_camera(0.0)
	footsteps.volume_db = -40.0
	footsteps.pitch_scale = 1.0
	footsteps.play()
	set_process(true)
	set_process_input(true)


func stop() -> void:
	_playing = false
	set_process(false)
	set_process_input(false)
	snow.emitting = false
	blizzard_gusts.emitting = false
	footsteps.stop()
	fall_sound.stop()
	fade_layer.hide()
	hide()


func _input(event: InputEvent) -> void:
	if not _playing or _skip_at >= 0.0:
		return
	var pressed := false
	if event is InputEventMouseButton and event.pressed:
		pressed = true
	elif event is InputEventKey and event.pressed and not event.echo:
		pressed = event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	if pressed:
		_skip_at = _time
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_time += delta
	_update_camera(delta)
	_update_footsteps()
	if not _fall_played and _skip_at < 0.0 and _time >= FALL_SOUND_AT:
		_fall_played = true
		fall_sound.play()
	var flicker := sin(_time * 13.0) * 0.14 + sin(_time * 29.0) * 0.08
	window_light.light_energy = 2.6 + flicker
	porch_light.light_energy = 1.4 + flicker * 0.5
	var alpha := clampf(1.0 - _time / OPEN_TIME, 0.0, 1.0)
	var blackout := smoothstep(2.8, FALL_START, _time) * 0.52 + smoothstep(6.0, FALL_START, _time) * (0.06 * (sin(_time * 2.6) * 0.5 + 0.5))
	alpha = maxf(alpha, blackout)
	alpha = maxf(alpha, clampf((_time - FADE_START) / (END_TIME - FADE_START), 0.0, 1.0))
	if _skip_at >= 0.0:
		alpha = maxf(alpha, clampf((_time - _skip_at) / SKIP_TIME, 0.0, 1.0))
	fade.color.a = alpha
	if _time >= END_TIME or (_skip_at >= 0.0 and _time - _skip_at >= SKIP_TIME):
		_playing = false
		set_process(false)
		set_process_input(false)
		footsteps.stop()
		fade.color.a = 1.0
		finished.emit()


func _step_rate() -> float:
	var dizzy := smoothstep(5.5, 11.8, _time)
	return lerpf(1.0, 0.62, dizzy)


func _update_footsteps() -> void:
	# The recording lands two steps per second at normal speed; pitch follows the pace.
	footsteps.pitch_scale = _step_rate()
	var fade_in := clampf(_time / 1.0, 0.0, 1.0)
	var fade_out := 1.0 - clampf((_time - (FALL_START - 0.2)) / 0.9, 0.0, 1.0)
	var level := fade_in * fade_out
	if _skip_at >= 0.0:
		level *= 1.0 - clampf((_time - _skip_at) / SKIP_TIME, 0.0, 1.0)
	footsteps.volume_db = FOOTSTEP_VOLUME_DB if level >= 0.999 else linear_to_db(maxf(level, 0.0001)) + FOOTSTEP_VOLUME_DB


func terrain_height(x: float, z: float) -> float:
	var side := smoothstep(4.0, 18.0, absf(x))
	var mass := _hills.get_noise_2d(x, z) * 0.5 + 0.5
	var hills := pow(mass, 1.4) * 9.0 * side + _bumps.get_noise_2d(x, z) * 0.7 * side
	var trail := sin(z * 0.09) * 0.28 + _bumps.get_noise_2d(x * 0.3, z) * 0.22
	var flat := smoothstep(8.0, 20.0, Vector2(x, z).distance_to(IZBA_POSITION))
	return (hills + trail) * flat


func _update_camera(delta: float) -> void:
	var walk := clampf(_time / WALK_TIME, 0.0, 1.0)
	var advance := WALK_DISTANCE * (1.3 * walk - 0.3 * walk * walk)
	if _time > WALK_TIME:
		advance += 1.6 * (1.0 - exp(-(_time - WALK_TIME) * 0.9))
	var dizzy := smoothstep(5.5, 11.8, _time)
	_step += TAU * _step_rate() * delta
	var fall := clampf((_time - FALL_START) / FALL_DURATION, 0.0, 1.0)
	fall *= fall

	var bob := absf(sin(_step)) * 0.055 * (1.0 + 1.8 * dizzy)
	var sway_x := sin(_step) * 0.04 * (1.0 + dizzy) + sin(_time * 0.4) * 0.5 + fall * 0.35
	var z := -(advance + fall * 0.5)
	var ground := terrain_height(sway_x, z)
	var height := ground + lerpf(EYE_HEIGHT + bob - 0.02, 0.22, fall)
	var roll := sin(_step) * 0.014 + (sin(_time * 0.9) * 0.05 + sin(_time * 2.3) * 0.02) * dizzy + fall * 1.35
	var pitch := -0.05 + sin(_step * 2.0) * 0.012 - dizzy * 0.1 + sin(_time * 1.1) * 0.05 * dizzy - fall * 0.25
	var yaw := sin(_time * 0.35) * 0.05 + sin(_time * 0.9) * 0.04 * dizzy
	camera.position = Vector3(sway_x, height, z)
	camera.basis = Basis.from_euler(Vector3(pitch, yaw, roll))
	camera.fov = 74.0 - dizzy * 9.0
	(vignette.material as ShaderMaterial).set_shader_parameter("strength",
		clampf(0.28 + smoothstep(1.5, FALL_START, _time) * 0.72, 0.0, 1.0))


func _terrain_normal(x: float, z: float) -> Vector3:
	var e := 0.6
	return Vector3(terrain_height(x - e, z) - terrain_height(x + e, z), 2.0 * e,
		terrain_height(x, z - e) - terrain_height(x, z + e)).normalized()


func _build_terrain() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := int((TERRAIN_X.y - TERRAIN_X.x) / TERRAIN_STEP)
	var rows := int((TERRAIN_Z.y - TERRAIN_Z.x) / TERRAIN_STEP)
	var stride := columns + 1
	for row in rows + 1:
		var z := TERRAIN_Z.x + row * TERRAIN_STEP
		for column in stride:
			var x := TERRAIN_X.x + column * TERRAIN_STEP
			surface.set_normal(_terrain_normal(x, z))
			surface.set_uv(Vector2(x, z) / 6.0)
			surface.add_vertex(Vector3(x, terrain_height(x, z), z))
	for row in rows:
		for column in columns:
			var i00 := row * stride + column
			var i10 := i00 + 1
			var i01 := i00 + stride
			var i11 := i01 + 1
			surface.add_index(i00)
			surface.add_index(i10)
			surface.add_index(i01)
			surface.add_index(i10)
			surface.add_index(i11)
			surface.add_index(i01)
	$Ground.mesh = surface.commit()


func _scatter_point(rng: RandomNumberGenerator, min_x: float, max_x: float) -> Vector3:
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var x := side * rng.randf_range(min_x, max_x)
	var z := rng.randf_range(12.0, -105.0)
	return Vector3(x, terrain_height(x, z), z)


func _near_izba(point: Vector3, radius: float) -> bool:
	return Vector2(point.x, point.z).distance_to(IZBA_POSITION) < radius


func _add_multimesh(label: StringName, mesh: Mesh, transforms: Array[Transform3D], parent: Node = self, cast_shadows := true) -> void:
	if transforms.is_empty():
		return
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = mesh
	group.instance_count = transforms.size()
	for i in transforms.size():
		group.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = group
	if not cast_shadows:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


func _extract_glb_meshes(path: String) -> Array[Dictionary]:
	var scene := load(path) as PackedScene
	var inst := scene.instantiate()
	var results: Array[Dictionary] = []
	for m: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		var tf := m.transform
		var p := m.get_parent()
		while p != null and p != inst:
			if p is Node3D:
				tf = p.transform * tf
			p = p.get_parent()
		results.append({"mesh": m.mesh, "transform": tf})
	inst.free()
	return results


func _scatter_glb_variants(group_name: String, paths: Array, count: int, seed_val: int,
		min_x: float, max_x: float, izba_clearance: float,
		scale_range: Vector2, y_sink: float, glades := false, tilt_max := 0.0, cast_shadows := true) -> void:
	var variants: Array[Array] = []
	var buckets: Array[Array] = []
	for path: String in paths:
		variants.append(_extract_glb_meshes(path))
		var arr: Array[Transform3D] = []
		buckets.append(arr)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var placed := 0
	var attempts := 0
	while placed < count and attempts < count * 6:
		attempts += 1
		var point := _scatter_point(rng, min_x, max_x)
		if _near_izba(point, izba_clearance):
			continue
		if glades and _bumps.get_noise_2d(point.x * 0.45, point.z * 0.45) > 0.42 and absf(point.x) > 5.0:
			continue
		var s := rng.randf_range(scale_range.x, scale_range.y)
		var sy := s * rng.randf_range(0.88, 1.18)
		var basis := Basis(Vector3.UP, rng.randf() * TAU)
		if tilt_max > 0.0:
			basis = basis * Basis.from_euler(Vector3(rng.randf_range(-tilt_max, tilt_max), 0.0, rng.randf_range(-tilt_max, tilt_max)))
		basis = basis.scaled(Vector3(s, sy, s))
		var idx := rng.randi() % variants.size()
		buckets[idx].append(Transform3D(basis, point - Vector3(0.0, y_sink, 0.0)))
		placed += 1

	for i in variants.size():
		var base_transforms: Array = buckets[i]
		for j in variants[i].size():
			var part: Dictionary = variants[i][j]
			var part_tf: Transform3D = part.transform
			var final_transforms: Array[Transform3D] = []
			for tf: Transform3D in base_transforms:
				final_transforms.append(tf * part_tf)
			_add_multimesh(StringName("%s_%d_%d" % [group_name, i, j]), part.mesh, final_transforms, self, cast_shadows)


func _build_forest() -> void:
	var web_build := OS.has_feature("web")
	_scatter_glb_variants("Spruces", SPRUCE_PATHS, 950, 7, 4.1, 46.0, 9.2, Vector2(0.85, 1.45), 0.12, true, 0.04, not web_build)
	_scatter_glb_variants("DeadSpruces", [DEAD_SPRUCE_PATH], 55, 23, 4.4, 42.0, 9.5, Vector2(0.85, 1.35), 0.15, false, 0.08, not web_build)


func _build_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41

	var rock := SphereMesh.new()
	rock.radius = 0.5
	rock.height = 1.0
	rock.radial_segments = 9
	rock.rings = 5
	rock.material = rock_material
	var rocks: Array[Transform3D] = []
	while rocks.size() < 95:
		var point := _scatter_point(rng, 2.5, 48.0)
		if _near_izba(point, 8.0):
			continue
		var size := rng.randf_range(0.45, 1.55)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)))
		basis = basis.scaled(Vector3(size * rng.randf_range(1.0, 1.6), size * rng.randf_range(0.55, 0.95), size))
		rocks.append(Transform3D(basis, point + Vector3(0, size * 0.1, 0)))
	_add_multimesh(&"Boulders", rock, rocks)

	var mound := SphereMesh.new()
	mound.radius = 0.5
	mound.height = 1.0
	mound.radial_segments = 10
	mound.rings = 5
	mound.material = snow_material
	var mounds: Array[Transform3D] = []
	while mounds.size() < 80:
		var point := _scatter_point(rng, 2.2, 40.0)
		if _near_izba(point, 6.5):
			continue
		var size := rng.randf_range(0.8, 2.2)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size * 1.5, size * 0.36, size))
		mounds.append(Transform3D(basis, point - Vector3(0, size * 0.04, 0)))
	_add_multimesh(&"SnowMounds", mound, mounds, self, not OS.has_feature("web"))

	var stump := CylinderMesh.new()
	stump.top_radius = 0.24
	stump.bottom_radius = 0.32
	stump.height = 0.68
	stump.radial_segments = 8
	stump.rings = 1
	stump.material = bark_material
	var stumps: Array[Transform3D] = []
	while stumps.size() < 36:
		var point := _scatter_point(rng, 2.6, 36.0)
		if _near_izba(point, 8.0):
			continue
		var size := rng.randf_range(0.8, 1.5)
		stumps.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.6, 1.2), size)),
			point + Vector3(0, 0.14, 0)))
	_add_multimesh(&"Stumps", stump, stumps)

	var fallen := CylinderMesh.new()
	fallen.top_radius = 0.18
	fallen.bottom_radius = 0.24
	fallen.height = 3.6
	fallen.radial_segments = 7
	fallen.rings = 1
	fallen.material = bark_material
	var fallen_logs: Array[Transform3D] = []
	while fallen_logs.size() < 24:
		var point := _scatter_point(rng, 2.8, 36.0)
		if _near_izba(point, 8.5):
			continue
		var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.BACK, PI * 0.5 + rng.randf_range(-0.08, 0.08))
		basis = basis.scaled(Vector3(1.0, rng.randf_range(0.8, 1.6), 1.0))
		fallen_logs.append(Transform3D(basis, point + Vector3(0, 0.2, 0)))
	_add_multimesh(&"FallenLogs", fallen, fallen_logs)


func _build_cabin() -> void:
	var cabin := (load(IZBA_MODEL_PATH) as PackedScene).instantiate() as Node3D
	cabin.name = &"IzbaModel"
	$Izba.add_child(cabin)
