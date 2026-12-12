extends RefCounted

const Rails := preload("res://edge_rails.gd")
const Zones := preload("res://board_zones.gd")
const ActionCamera := preload("res://checker_action_camera.gd")
const MAX_SECONDS := 10.0
const MIN_POINT_SPACING_SQUARED := 0.000001

enum End { REST, EDGE, TELEPORT, SPECIAL }

class Path:
	var points := PackedVector3Array()
	var impacts := PackedVector3Array()
	var end := End.REST

class Disc:
	var piece: Checker
	var point: Vector3
	var previous: Vector3
	var velocity := Vector3.ZERO
	var undamped_velocity := Vector3.ZERO
	var radius: float
	var mass: float
	var bounce: float
	var friction: float
	var damp: float
	var power: float
	var fuse := -1.0
	var exploded: bool
	var blast_cooldown := 0
	var immovable := false
	var can_float := false
	var launch_dir := Vector3.ZERO
	var spin := 0.0
	var visited: int
	var boost := true
	var active := true
	var hovering: bool

	func _init(source: Checker) -> void:
		piece = source
		point = source.position.slide(Vector3.UP)
		previous = point
		radius = source.radius
		mass = source.mass
		damp = source.planar_body.linear_damp
		power = source.zone_power
		exploded = source.exploded
		blast_cooldown = source.blast_cooldown
		immovable = source.is_immovable()
		can_float = source.can_trigger_float()
		bounce = source.contact_material.bounce
		friction = source.contact_material.friction
		visited = source.zone_hits
		hovering = source.airborne


func trace(piece: Checker, velocity: Vector3, spin: float, pieces: Array[Checker],
		rails: Rails, zones: Zones) -> Path:
	var path := Path.new()
	var shooter := Disc.new(piece)
	path.points.append(shooter.point)
	if piece.glued:
		path.end = End.SPECIAL
		return path
	shooter.velocity = velocity
	shooter.spin = spin
	shooter.immovable = false
	shooter.launch_dir = velocity.slide(Vector3.UP).normalized()
	var shooter_is_sniper := piece.ability == Checker.Icon.SNIPER
	var discs: Array[Disc] = [shooter]
	for other in pieces:
		if other != piece and not other.falling and not other.is_intangible():
			discs.append(Disc.new(other))
	var ticks_per_second := Engine.physics_ticks_per_second
	var frame_time := 1.0 / ticks_per_second
	_brake(shooter, frame_time)
	var space := piece.planar_body.get_world_2d().space
	var slop := PhysicsServer2D.space_get_param(space, PhysicsServer2D.SPACE_PARAM_CONTACT_MAX_ALLOWED_PENETRATION)
	var bias := PhysicsServer2D.space_get_param(space, PhysicsServer2D.SPACE_PARAM_CONSTRAINT_DEFAULT_BIAS)
	slop /= Checker.PIXELS_PER_UNIT
	var rest_time := 0.0
	var slow_start := -1
	var slow_end := -1
	for tick in ceili(MAX_SECONDS / frame_time):
		var slow := tick >= slow_start and tick < slow_end
		var delta := frame_time * (ActionCamera.HIT_SPEED if slow else 1.0)
		for disc in discs:
			if not disc.active:
				continue
			disc.previous = disc.point
			disc.undamped_velocity = disc.velocity
			disc.velocity *= maxf(1.0 - disc.damp * delta, 0.0)
			disc.spin *= maxf(1.0 - disc.piece.planar_body.angular_damp * delta, 0.0)
			disc.point += disc.velocity * delta
		for i in discs.size():
			var a := discs[i]
			if not a.active:
				continue
			for j in range(i + 1, discs.size()):
				var b := discs[j]
				if not b.active:
					continue
				if not _collide(a, b, delta, slop, bias):
					continue
				var normal := a.previous.direction_to(b.previous)
				if (a.undamped_velocity - b.undamped_velocity).dot(normal) > Checker.IMPACT_SPEED:
					# The camera changes time scale after the current physics frame starts.
					if not slow:
						slow_start = tick + 2
					slow_end = tick + 2 + ceili(ActionCamera.CLOSEUP_DURATION * ticks_per_second)
				if shooter_is_sniper and (a == shooter or b == shooter):
					var other := b if a == shooter else a
					if not other.immovable and absf(shooter.launch_dir.dot(normal)) < 0.32:
						var speed := shooter.velocity.length()
						if speed > Checker.IMPACT_SPEED:
							shooter.velocity = shooter.launch_dir * speed
							shooter.spin = 0.0
				if a == shooter:
					path.impacts.append(a.previous)
				if not _trigger_contact(a, b):
					_append_point(path, shooter.point)
					path.end = End.SPECIAL
					return path
		var moving := false
		for disc in discs:
			if not disc.active:
				continue
			var end := _advance(disc, delta, rails, zones, path if disc == shooter else null)
			if disc == shooter and end != End.REST:
				path.end = end
				return path
			disc.active = end == End.REST
			moving = moving or (disc.active and
				(disc.velocity.length_squared() > Checker.REST_SPEED_SQUARED or absf(disc.spin) > 0.6))
		for bomb in discs:
			if bomb.fuse < 0.0:
				continue
			bomb.fuse -= delta
			if bomb.fuse > 0.0:
				moving = true
				continue
			bomb.exploded = true
			bomb.fuse = -1.0
			for disc in discs:
				if disc != bomb and disc.active:
					var impulse := Checker.blast_velocity(disc.point - bomb.point, bomb.power)
					if impulse.length_squared() >= 0.0001:
						disc.velocity += impulse
						moving = true
		_append_point(path, shooter.point)
		rest_time = 0.0 if moving else rest_time + delta
		if rest_time >= 0.083:
			break
	return path


func _collide(a: Disc, b: Disc, delta: float, slop: float, bias: float) -> bool:
	var offset := b.previous - a.previous
	var clearance := a.radius + b.radius
	var distance_squared := offset.length_squared()
	if distance_squared >= clearance * clearance or distance_squared <= 0.000001:
		return false
	var distance := sqrt(distance_squared)
	var normal := offset / distance
	var inv_a := 0.0 if a.immovable else 1.0 / a.mass
	var inv_b := 0.0 if b.immovable else 1.0 / b.mass
	var inverse_mass := inv_a + inv_b
	if inverse_mass <= 0.0:
		return false
	# The rigid body solver corrects overlap separately from its velocity impulse.
	var correction := normal * (maxf(clearance - distance - slop, 0.0) * bias / inverse_mass)
	a.point -= correction * inv_a
	b.point += correction * inv_b
	var closing := (a.velocity - b.velocity).dot(normal)
	if closing <= 0.0:
		return false

	var restitution := minf(a.bounce + b.bounce, 1.0)
	var incoming := (a.undamped_velocity - b.undamped_velocity).dot(normal)
	var impulse := (closing + maxf(incoming, 0.0) * restitution) / inverse_mass
	var tangent := Vector3.UP.cross(normal)
	var slip := (a.velocity - b.velocity).dot(tangent) + a.spin * a.radius + b.spin * b.radius
	var grip := minf(a.friction, b.friction) * impulse
	var tangential_impulse := clampf(slip / (3.0 * inverse_mass), -grip, grip)
	var transfer := normal * impulse + tangent * tangential_impulse
	a.velocity -= transfer * inv_a
	b.velocity += transfer * inv_b
	if not a.immovable:
		a.spin -= 2.0 * tangential_impulse * inv_a / a.radius
	if not b.immovable:
		b.spin -= 2.0 * tangential_impulse * inv_b / b.radius
	a.point -= transfer * (delta * inv_a)
	b.point += transfer * (delta * inv_b)
	return true


func _trigger_contact(a: Disc, b: Disc) -> bool:
	if a.piece.glued or b.piece.glued:
		return false
	if a.can_float or b.can_float:
		return false
	for disc in [a, b]:
		match disc.piece.ability:
			Checker.Icon.LIGHTNING:
				return false
			Checker.Icon.STICKY:
				if a.piece.side != b.piece.side:
					return false
			Checker.Icon.EXPLOSIVE:
				if not disc.exploded and disc.blast_cooldown <= 0 and disc.fuse < 0.0:
					disc.fuse = Checker.FUSE_DURATION
	return true


func _advance(disc: Disc, delta: float, rails: Rails, zones: Zones, path: Path) -> End:
	var movement := disc.point - disc.previous
	var distance := movement.length()
	if distance <= 0.000001:
		return End.REST
	var direction := movement / distance
	_brake(disc, delta)
	var rail := rails.trace(disc.previous, direction, distance, disc.radius) if not disc.hovering else null
	if rail:
		disc.point = disc.previous + direction * rail.distance - rail.normal * 0.006
		if disc.velocity.dot(rail.normal) > Rails.MIN_BOUNCE_SPEED:
			var boost := disc.boost or disc.piece.ability == Checker.Icon.RUBBER
			disc.velocity = Rails.reflected_velocity(disc.velocity, rail.normal, boost)
			disc.boost = false
			if path:
				_append_point(path, disc.point)
				path.impacts.append(disc.point)
	if not disc.piece.ignores_puddles():
		var visited := disc.visited
		var zone := zones.first_entry(disc.previous, disc.point, visited)
		while zone:
			visited |= 1 << zone.kind
			disc.visited |= 1 << zone.kind
			match zone.kind:
				Zones.Kind.TELEPORT:
					if path:
						var fraction := zone.entry_fraction(_plane(disc.previous), _plane(disc.point))
						_append_point(path, disc.previous.lerp(disc.point, fraction))
					return End.TELEPORT
				Zones.Kind.SPEED:
					disc.velocity *= Zones.SPEED_MULTIPLIER
				Zones.Kind.SHRINK:
					disc.radius = Checker.RADIUS * Zones.SHRINK_SCALE
					disc.visited &= ~(1 << Zones.Kind.GROW)
				Zones.Kind.GROW:
					disc.radius = Checker.RADIUS * Zones.GROW_SCALE
					disc.visited &= ~(1 << Zones.Kind.SHRINK)
				Zones.Kind.POWER:
					_apply_power(disc)
			zone = zones.first_entry(disc.previous, disc.point, visited)
	if disc.point.length_squared() <= Rails.TABLE_RADIUS * Rails.TABLE_RADIUS:
		pass
	elif disc.hovering:
		var limit := Rails.TABLE_RADIUS - disc.radius - 0.04
		if disc.point.length_squared() > limit * limit:
			disc.point = disc.point.normalized() * limit
			disc.velocity = disc.velocity.slide(disc.point.normalized())
	else:
		if path:
			var edge := Rails.ray_exit_distance(_plane(disc.previous), _plane(direction), Rails.TABLE_RADIUS)
			_append_point(path, disc.previous + direction * minf(edge, distance))
		return End.EDGE
	return End.REST


func _brake(disc: Disc, delta: float) -> void:
	var room := INF
	if disc.hovering:
		room = maxf(Rails.ray_exit_distance(_plane(disc.point), _plane(disc.velocity.normalized()),
			Rails.TABLE_RADIUS - disc.radius - 0.04), 0.04)
	disc.velocity = disc.velocity.move_toward(Vector3.ZERO,
		Checker.braking(disc.velocity.length_squared(), disc.friction, room) * delta)


func _apply_power(disc: Disc) -> void:
	disc.power = Zones.POWER_MULTIPLIER
	match disc.piece.ability:
		Checker.Icon.SNIPER:
			disc.damp = Checker.SNIPER_DAMP / Zones.POWER_MULTIPLIER
		Checker.Icon.ARMORED:
			disc.mass = Checker.ARMORED_MASS * Zones.POWER_MULTIPLIER
		Checker.Icon.RUBBER:
			disc.bounce = minf(0.98, Checker.RUBBER_BOUNCE * Zones.POWER_MULTIPLIER)


func _append_point(path: Path, point: Vector3) -> void:
	if path.points[-1].distance_squared_to(point) > MIN_POINT_SPACING_SQUARED:
		path.points.append(point)


func _plane(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
