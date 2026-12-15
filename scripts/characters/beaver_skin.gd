@tool
extends RefCounted

# Each T-pose has a different palm centre and wingspan in the source GLB.
const PALMS := [Vector3(.5,.403,.086), Vector3(.47,.424,.053),
	Vector3(.476,.369,.134), Vector3(.506,.491,.101)]
static var meshes := {}

static func bind(part: MeshInstance3D, rig: Skeleton3D, variant: int, frame: Transform3D) -> void:
	var palm: Vector3 = PALMS[variant]
	var skin := Skin.new()
	# Keep the original joint indices and authored weights on the green suit.
	if part.skin != null:
		for i in part.skin.get_bind_count():
			var joint := rig.find_bone(part.skin.get_bind_name(i))
			skin.add_bind(joint,rig.get_bone_global_rest(joint).affine_inverse()*frame)
		if not meshes.has("suit"):
			meshes["suit"] = suit_mesh(part.mesh,part.skin)
		part.mesh = meshes["suit"]
	else:
		for i in rig.get_bone_count():
			skin.add_bind(i,rig.get_bone_global_rest(i).affine_inverse()*frame)
		var id := str(variant)+"/"+part.name
		if not meshes.has(id):
			meshes[id] = weighted_mesh(part.mesh,rig,palm,part.name=="Apron",part.position.y)
		part.mesh = meshes[id]
	part.reparent(rig,false)
	part.transform = Transform3D.IDENTITY
	part.skin = skin
	part.skeleton = NodePath("..")
	part.custom_aabb = AABB(Vector3(-2,-2,-2),Vector3(4,4,4))

static func weighted_mesh(source: ArrayMesh, rig: Skeleton3D, palm: Vector3, apron: bool, dy: float) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for i in source.get_blend_shape_count():
		mesh.add_blend_shape(source.get_blend_shape_name(i))
	mesh.blend_shape_mode = source.blend_shape_mode
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for point in arrays[Mesh.ARRAY_VERTEX]:
			var p: Vector3 = point + Vector3.UP*dy
			var x := absf(p.x)
			var side := ".L" if p.x > 0 else ".R"
			var head := smoothstep(.44,.565,p.y)
			var waist := smoothstep(.13,.32,p.y)
			var ids := ["pelvis","chest","head","pelvis"]
			var w := [1.0-waist,waist-head,head,0.0]
			var joint := rig.get_bone_global_rest(rig.find_bone("forearm"+side)).origin
			var elbow := (joint + Vector3(0,.89,.1))/1.84
			var axis := elbow.lerp(palm,smoothstep(elbow.x,palm.x,x))
			var distance := Vector2(p.y-axis.y,p.z-axis.z).length()
			if not apron and x>.145 and distance<.24:
				var arm := smoothstep(.145,.238,x) * (1.0-smoothstep(.079,.148,distance))
				var fore := smoothstep(.238,.34,x/palm.x*.5)
				var hand := smoothstep(.345,.425,x/palm.x*.5)
				ids = ["chest","upper_arm"+side,"forearm"+side,"hand"+side]
				w = [1.0-arm,arm*(1.0-fore),arm*(fore-hand),arm*hand]
				if p.y>.53 and x<.225:
					ids[0] = "head"
			elif not apron and p.y<.2:
				var leg := (1.0-smoothstep(.096,.19,p.y))*smoothstep(-.18,-.07,p.z)*smoothstep(.015,.083,x)
				var foot := 1.0-smoothstep(.04,.087,p.y)
				ids = ["pelvis","thigh"+side,"shin"+side,"foot"+side]
				w = [1.0-leg,leg*(1.0-leg),leg*leg*(1.0-foot),leg*leg*foot]
			for i in 4:
				bones.append(rig.find_bone(ids[i]))
				weights.append(w[i])
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,source.surface_get_blend_shape_arrays(surface))
		mesh.surface_set_material(surface,source.surface_get_material(surface))
	return mesh

# The jacket, white cuffs and hands are disconnected surfaces. The original
# cuff follows only the forearm, leaving a gap during a long checker reach.
static func suit_mesh(source: ArrayMesh, original: Skin) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var binds := {}
	for i in original.get_bind_count():
		binds[String(original.get_bind_name(i))] = i
	for i in source.get_blend_shape_count():
		mesh.add_blend_shape(source.get_blend_shape_name(i))
	mesh.blend_shape_mode = source.blend_shape_mode
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		if surface in [1,2]:
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			for i in arrays[Mesh.ARRAY_VERTEX].size():
				var p: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
				var x := absf(p.x)
				if x < .292 or p.y < .39:
					continue
				var side := ".L" if p.x > 0 else ".R"
				var hand := smoothstep(.295,.376,x)
				for slot in 4:
					bones[i*4+slot] = binds[("hand" if slot == 0 else "forearm")+side]
					weights[i*4+slot] = hand if slot == 0 else (1.0-hand if slot == 1 else 0.0)
			arrays[Mesh.ARRAY_BONES] = bones
			arrays[Mesh.ARRAY_WEIGHTS] = weights
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,source.surface_get_blend_shape_arrays(surface))
		mesh.surface_set_material(surface,source.surface_get_material(surface))
	return mesh
