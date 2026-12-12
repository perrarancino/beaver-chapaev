extends RefCounted

const LIGHT_PIECE := preload("res://piece_light.tscn")
const WOOD_SHADER := preload("res://assets/ui/menu_wood.gdshader")
const PROP_LAYER := 4
const PLAQUE_FRONT := 0.118
const PLAQUE_BACK := -0.100


static func material(color: Color, roughness := 0.55, metallic := 0.0) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = roughness
	result.metallic = metallic
	return result


static func mesh(parent: Node3D, shape: Mesh, finish: Material, point: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = finish
	node.position = point
	parent.add_child(node)
	return node


static func _block(parent: Node3D, size: Vector3, finish: Material, point: Vector3) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	mesh(parent, shape, finish, point)


static func _cylinder(parent: Node3D, top: float, base: float, height: float,
		finish: Material, point: Vector3) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = base
	shape.height = height
	shape.radial_segments = 24
	return mesh(parent, shape, finish, point)


static func fortification(width: float, depth: float, height: float) -> Node3D:
	var result := Node3D.new()
	var dark := material(Color("704424"))
	var plank := material(Color("a56837"))
	var top := material(Color("b57c49"))
	_block(result, Vector3(width, height * 0.69, depth), plank, Vector3(0, height * 0.345, 0))
	_block(result, Vector3(width * 0.97, height * 0.16, depth * 1.02), dark, Vector3(0, height * 0.22, 0))
	for i in 5:
		var x := width * (float(i) / 5.0 - 0.4)
		_block(result, Vector3(width * 0.126, height * 0.31, depth), top, Vector3(x, height * 0.845, 0))
	return result


static func chest() -> Node3D:
	var result := Node3D.new()
	var wood := material(Color("7b4926"), 0.62)
	var dark_wood := material(Color("522e16"), 0.72)
	var brass := material(Color("d9a25c"), 0.32, 0.62)
	var gold := material(Color("ffd068"), 0.25, 0.78)
	gold.emission_enabled = true
	gold.emission = Color("a97622")
	gold.emission_energy_multiplier = 0.25
	# Lower chest body
	_block(result, Vector3(0.24, 0.10, 0.16), wood, Vector3(0.0, 0.05, 0.0))
	# Lid base & rounded top
	_block(result, Vector3(0.25, 0.045, 0.17), dark_wood, Vector3(0.0, 0.122, 0.0))
	_block(result, Vector3(0.24, 0.032, 0.13), wood, Vector3(0.0, 0.155, 0.0))
	# Brass side straps
	for side: float in [-0.082, 0.082]:
		_block(result, Vector3(0.022, 0.112, 0.168), brass, Vector3(side, 0.056, 0.0))
		_block(result, Vector3(0.022, 0.068, 0.174), brass, Vector3(side, 0.135, 0.0))
	# Golden front clasp
	_block(result, Vector3(0.042, 0.052, 0.020), gold, Vector3(0.0, 0.102, 0.088))
	return result


static func flask(color: Color) -> Node3D:
	var result := Node3D.new()
	var liquid := material(color, 0.19, 0.19)
	liquid.emission_enabled = true
	liquid.emission = color
	liquid.emission_energy_multiplier = 0.18
	var glass := material(color.lightened(0.35), 0.18, 0.32)
	var brass := material(Color("ce9a56"), 0.34, 0.57)
	var cork := material(Color("a7693a"), 0.85)
	var bulb := SphereMesh.new()
	bulb.radius = 0.185
	bulb.height = 0.39
	bulb.radial_segments = 24
	bulb.rings = 12
	mesh(result, bulb, liquid, Vector3(0, -0.045, 0))
	_cylinder(result, 0.071, 0.112, 0.125, glass, Vector3(0, 0.123, 0))
	_cylinder(result, 0.083, 0.083, 0.035, brass, Vector3(0, 0.183, 0))
	_cylinder(result, 0.065, 0.055, 0.07, cork, Vector3(0, 0.218, 0))
	_cylinder(result, 0.13, 0.137, 0.026, brass, Vector3(0, -0.187, 0))
	return result


static func checker(parent: Node3D, icon: Checker.Icon) -> Checker:
	var result := LIGHT_PIECE.instantiate() as Checker
	result.icon = icon
	result.process_mode = Node.PROCESS_MODE_DISABLED
	var body := result.get_node("PlanarBody") as RigidBody2D
	body.collision_layer = 0
	body.collision_mask = 0
	body.freeze = true
	parent.add_child(result)
	return result


static func overlay_layers(root: Node3D) -> void:
	for node: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		node.layers = PROP_LAYER
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func plaque(parent: Node3D, size: Vector2, engraving: Texture2D, grain_seed: float) -> ShaderMaterial:
	var wood := ShaderMaterial.new()
	wood.shader = WOOD_SHADER
	wood.set_shader_parameter("plaque_size", size)
	wood.set_shader_parameter("engraving", engraving)
	wood.set_shader_parameter("grain_seed", grain_seed)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var rings: Array[PackedVector3Array] = [
		_plaque_outline(size - Vector2.ONE * 0.066, 0.062, PLAQUE_FRONT),
		_plaque_outline(size - Vector2.ONE * 0.026, 0.080, 0.101),
		_plaque_outline(size, 0.094, 0.067),
		_plaque_outline(size, 0.094, -0.068),
		_plaque_outline(size - Vector2.ONE * 0.042, 0.078, PLAQUE_BACK),
	]
	var front: PackedVector3Array = rings.front()
	var back: PackedVector3Array = rings.back()
	for i in front.size():
		var j := (i + 1) % front.size()
		_triangle(surface, Vector3(0, 0, PLAQUE_FRONT), front[j], front[i])
		for k in rings.size() - 1:
			var upper := rings[k]
			var lower := rings[k + 1]
			_triangle(surface, upper[i], upper[j], lower[j])
			_triangle(surface, upper[i], lower[j], lower[i])
		_triangle(surface, Vector3(0, 0, PLAQUE_BACK), back[i], back[j])
	surface.generate_normals()
	mesh(parent, surface.commit(), wood, Vector3.ZERO)

	var bronze := material(Color("84522e"), 0.47, 0.47)
	var brass := material(Color("d9a25c"), 0.33, 0.58)
	var slot_material := material(Color("49311f"), 0.76)
	for side: float in [-1.0, 1.0]:
		var x := side * (size.x * 0.5 - 0.143)
		var washer := _cylinder(parent, 0.037, 0.041, 0.010, bronze, Vector3(x, 0, PLAQUE_FRONT + 0.002))
		washer.rotation.x = PI * 0.5
		var pin := _cylinder(parent, 0.027, 0.033, 0.020, brass, Vector3(x, 0, PLAQUE_FRONT + 0.012))
		pin.rotation.x = PI * 0.5
		var cut := BoxMesh.new()
		cut.size = Vector3(0.034, 0.005, 0.0015)
		var slot := mesh(parent, cut, slot_material, Vector3(x, 0, PLAQUE_FRONT + 0.022))
		slot.rotation.z = side * 0.63
	return wood



static func _plaque_outline(size: Vector2, corner: float, depth: float) -> PackedVector3Array:
	var x := size.x * 0.5
	var y := size.y * 0.5
	return PackedVector3Array([
		Vector3(-x + corner, -y, depth), Vector3(x - corner, -y, depth),
		Vector3(x, -y + corner, depth), Vector3(x, y - corner, depth),
		Vector3(x - corner, y, depth), Vector3(-x + corner, y, depth),
		Vector3(-x, y - corner, depth), Vector3(-x, -y + corner, depth),
	])


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
