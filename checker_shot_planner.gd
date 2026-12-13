extends RefCounted

enum Difficulty { TRAINING, STANDARD, EXPERT }

const Beaver := preload("res://beaver.gd")
const Rails := preload("res://edge_rails.gd")
const Zones := preload("res://board_zones.gd")
const AIM_OFFSETS := [0.0, -0.58, 0.58]
const POWER_STEPS := [0.28, 0.52, 0.76, 1.0]
const TRAINING_POWER_STEPS := [0.52, 1.0]
const STRENGTH_LIMIT := [1.85, 2.31, 2.62]
const BANK_DIRECTIONS := [0, 8, 16]
const AIM_ERROR_DEGREES := [18.0, 5.0, 1.5]
const POWER_ERROR := [0.20, 0.09, 0.025]
const MIN_IMPACT_SPEED := 0.12
const THINK_SLICE_USEC := 5500

class Shot:
	var piece: Checker
	var setup: Beaver.ShotSetup
	var direction: Vector3
	var strength: float
	var score := -INF

class Slide:
	var position: Vector3
	var velocity: Vector3
	var target: Checker
	var mass: float
	var radius: float
	var drag: float
	var friction: float
	var visited: int
	var rail_boost := true
	var rail_bounces := 0
	var ghost_rivals: Array[Checker] = []
	var exited := false
	var teleported := false


func choose(beaver: Beaver, board: Node3D, rails: Rails, zones: Zones, pieces: Array[Checker],
		impulse: float, ai_skill: float, completed_turns: int, rng: RandomNumberGenerator,
		elite := false, sniper_target: Checker = null) -> Shot:
	var active: Array[Checker] = []
	var rivals: Array[Checker] = []
	var obstacles: Dictionary[Checker, Vector3] = {}
	for piece in pieces:
		if not is_instance_valid(piece) or piece.is_queued_for_deletion() or piece.falling or piece.teleport_dropping:
			continue
		active.append(piece)
		if not piece.is_intangible():
			obstacles[piece] = _flat(piece.position)
		if piece.side == 0:
			rivals.append(piece)
	if rivals.is_empty():
		return null

	var skill := clampf(ai_skill, 0.0, 1.0)
	var best := Shot.new()
	var board_basis := board.global_basis
	var deadline := Time.get_ticks_usec() + THINK_SLICE_USEC
	var training := skill < 0.20
	var aims := [0.0] if training else AIM_OFFSETS
	var powers := TRAINING_POWER_STEPS if training else POWER_STEPS
	var max_strength := _strength_limit(skill, elite)
	var bank_directions := 0 if skill < 0.25 else (8 if skill < 0.60 else 14)
	var strength_cost := 0.02 if elite else 0.045
	for piece in active:
		if piece.side == 0 or piece.is_frozen():
			continue
		var origin := _flat(piece.position)
		var headings := PackedVector3Array()
		for rival in rivals:
			var offset := _flat(rival.position) - origin
			var distance := offset.length()
			if distance < 0.001:
				continue
			var aim_width := minf(0.90, (piece.radius + rival.radius) / distance)
			for aim: float in aims:
				headings.append((offset / distance).rotated(Vector3.UP, aim * aim_width))
			if piece.ability == Checker.Icon.SNIPER and rival == sniper_target:
				for fine_aim: float in [-0.25, 0.0, 0.25]:
					headings.append((offset / distance).rotated(Vector3.UP, fine_aim * aim_width))
		# The additional headings cover banks and moves back in from the rim.
		var inward := -origin.normalized() if origin.length_squared() > 0.0001 else Vector3.BACK
		headings.append(inward)
		for i in bank_directions:
			headings.append(Vector3.BACK.rotated(Vector3.UP, TAU * i / bank_directions))
		var visited_headings: Dictionary[int, bool] = {}
		for direction in headings:
			var key := roundi(atan2(direction.x, direction.z) * 36.0)
			if visited_headings.has(key):
				continue
			visited_headings[key] = true
			if Time.get_ticks_usec() >= deadline:
				await beaver.get_tree().process_frame
				if not is_instance_valid(beaver):
					return null
				deadline = Time.get_ticks_usec() + THINK_SLICE_USEC
			var world_direction := board_basis * direction
			var setup := beaver.shot_setup(piece.global_position, world_direction, piece.size_scale)
			if setup == null:
				continue
			for fraction: float in powers:
				var strength := max_strength * fraction
				var speed := strength * impulse * piece.shot_multiplier() / piece.mass
				var result := _slide(piece, origin, direction * speed, rails, zones, obstacles, null, null, piece.ability == Checker.Icon.GHOST)
				var score := _score_shot(piece, result, rails, zones, obstacles, completed_turns, not training, sniper_target)
				score -= 0.048 * setup.cost + strength_cost * strength
				if score > best.score:
					best.score = score
					best.piece = piece
					best.setup = setup
					best.direction = world_direction
					best.strength = strength
	if best.piece == null:
		return null
	_apply_inaccuracy(best, beaver, skill, rng, elite)
	return best


func _strength_limit(skill: float, elite: bool) -> float:
	return lerpf(1.88, 2.52, skill) * (1.04 if elite else 1.0)


func _apply_inaccuracy(shot: Shot, beaver: Beaver, skill: float, rng: RandomNumberGenerator,
		elite: bool) -> void:
	# Perturb the chosen shot so higher difficulty stays sharp yet playable.
	var angle_error := lerpf(15.5, 3.0, skill)
	var power_error := lerpf(0.18, 0.05, skill)
	if shot.piece.ability == Checker.Icon.SNIPER:
		angle_error *= 0.25
		power_error *= 0.40
	var angle := angle_error * rng.randf_range(-1.0, 1.0)
	if (elite or skill >= 0.65) and rng.randf() < 0.14:
		angle += rng.randf_range(4.5, 8.5) * (-1.0 if angle < 0.0 else 1.0)
		power_error = maxf(power_error, 0.11)
	for fraction: float in [1.0, 0.5]:
		var direction := shot.direction.rotated(Vector3.UP, deg_to_rad(angle * fraction))
		var setup := beaver.shot_setup(shot.piece.global_position, direction, shot.piece.size_scale)
		if setup != null:
			shot.direction = direction
			shot.setup = setup
			break
	shot.strength *= 1.0 + rng.randf_range(-power_error, power_error)
	shot.strength = minf(shot.strength, _strength_limit(skill, elite))


func _slide(piece: Checker, origin: Vector3, initial_velocity: Vector3, rails: Rails, zones: Zones,
		obstacles: Dictionary[Checker, Vector3], ignore: Checker = null, continuation: Slide = null, phasing := false) -> Slide:
	var result := continuation
	if result == null:
		result = Slide.new()
		result.mass = piece.mass
		result.radius = piece.radius
		result.drag = piece.planar_body.linear_damp
		result.friction = piece.contact_material.friction * Checker.SLIDE_GRAVITY
		result.visited = piece.zone_hits
		if piece.zone_speed_pending:
			initial_velocity *= Zones.SPEED_MULTIPLIER
	result.position = origin
	result.velocity = initial_velocity
	result.target = null
	for segment in 8:
		var speed := result.velocity.length()
		if speed < MIN_IMPACT_SPEED:
			break
		var direction := result.velocity / speed
		var travel := Checker.slide_distance(speed, result.drag, result.friction)
		var edge := _edge_distance(origin, direction)
		var distance := minf(travel, edge)
		var target: Checker
		if not phasing:
			for other in obstacles:
				if other == piece or other == ignore:
					continue
				var intersection := Checker.sweep_disc(obstacles[other] - origin, direction, result.radius + other.radius)
				if intersection < distance:
					distance = intersection
					target = other
		var rail := rails.trace(origin, direction, distance, result.radius)
		if rail != null:
			distance = rail.distance
			target = null

		var end := origin + direction * distance
		var zone := null if piece.ignores_puddles() else zones.first_entry(origin, end, result.visited)
		if zone:
			var fraction := zone.entry_fraction(Vector2(origin.x, origin.z), Vector2(end.x, end.z))
			distance *= fraction
		var seg_start := origin
		origin += direction * distance
		result.position = origin
		if phasing:
			var p0 := Vector2(seg_start.x, seg_start.z)
			var p1 := Vector2(origin.x, origin.z)
			for other in obstacles:
				if other == piece or other.side == piece.side or other in result.ghost_rivals:
					continue
				var center := Vector2(obstacles[other].x, obstacles[other].z)
				var clearance := result.radius + other.radius
				var nearest := Geometry2D.get_closest_point_to_segment(center, p0, p1)
				if center.distance_squared_to(nearest) <= clearance * clearance:
					result.ghost_rivals.append(other)
		if zone == null and target == null and rail == null:
			result.exited = edge <= travel
			break

		result.velocity = direction * Checker.speed_after_slide(speed, result.drag, result.friction, travel - distance)
		if zone:
			result.visited |= 1 << zone.kind
			match zone.kind:
				Zones.Kind.TELEPORT:
					result.teleported = true
					break
				Zones.Kind.SPEED: result.velocity *= Zones.SPEED_MULTIPLIER
				Zones.Kind.POWER:
					if piece.ability == Checker.Icon.SNIPER:
						result.drag = Checker.SNIPER_DAMP / Zones.POWER_MULTIPLIER
					elif piece.ability == Checker.Icon.ARMORED:
						result.mass = Checker.ARMORED_MASS * Zones.POWER_MULTIPLIER
				Zones.Kind.SHRINK:
					result.radius = Checker.RADIUS * Zones.SHRINK_SCALE
					result.visited &= ~(1 << Zones.Kind.GROW)
				Zones.Kind.GROW:
					result.radius = Checker.RADIUS * Zones.GROW_SCALE
					result.visited &= ~(1 << Zones.Kind.SHRINK)
		elif target != null:
			result.target = target
			break
		elif rail != null:
			if result.velocity.dot(rail.normal) <= 0.025:
				break
			var boost := result.rail_boost or piece.ability == Checker.Icon.RUBBER
			result.velocity = Rails.reflected_velocity(result.velocity, rail.normal, boost)
			result.rail_boost = false
			result.rail_bounces += 1
			origin -= rail.normal * 0.006
	return result


func _score_shot(piece: Checker, shot: Slide, rails: Rails, zones: Zones, obstacles: Dictionary[Checker, Vector3],
		completed_turns: int, predict_follow_up: bool, sniper_target: Checker = null) -> float:
	if piece.ability == Checker.Icon.GHOST:
		var ghost_bonus := 0.0
		for idx in shot.ghost_rivals.size():
			ghost_bonus += 1.30 + 0.25 * float(idx)
		if not shot.exited:
			var push_reach := piece.radius + 0.24 * piece.zone_power
			for other in obstacles:
				if other.side != piece.side:
					if shot.position.distance_to(obstacles[other]) < push_reach + other.radius:
						ghost_bonus += 0.35
		if piece.icon == Checker.Icon.LUCKY:
			ghost_bonus *= 1.25
		return ghost_bonus + _position_score(piece, shot, completed_turns)

	var target := shot.target
	if target == null:
		var idle_score := _position_score(piece, shot, completed_turns)
		if piece.ability == Checker.Icon.FLOATING and piece.float_cooldown > 0 and not shot.exited:
			var landing := shot.position.length()
			if landing > 1.50:
				idle_score -= 0.75 * smoothstep(1.50, Rails.TABLE_RADIUS, landing)
		return idle_score
	var center := obstacles[target]
	var normal := shot.position.direction_to(center)
	var impact := maxf(shot.velocity.dot(normal), 0.0)
	var rival := target.side != piece.side
	var contact_score := 0.30 * minf(impact, 4.0) if rival else -0.42
	if not predict_follow_up:
		return contact_score + _position_score(piece, shot, completed_turns)
	var launched := shot.velocity
	var transferred := Vector3.ZERO
	if piece.is_intangible():
		transferred = shot.velocity * ((piece.zone_power - 1.0) * 0.85)
		contact_score *= 0.55
	elif target.is_immovable():
		var restitution := minf(piece.contact_material.bounce + target.contact_material.bounce, 1.0)
		launched -= normal * impact * (1.0 + restitution)
		transferred = Vector3.ZERO
		contact_score *= 0.35
	else:
		var bounce := piece.contact_material.bounce + target.contact_material.bounce
		var momentum := impact * (1.0 + bounce) / (shot.mass + target.mass)
		launched -= normal * momentum * target.mass
		transferred = normal * momentum * shot.mass
		if piece.glued or target.glued:
			transferred *= 0.65
		elif rival and (piece.ability == Checker.Icon.STICKY or target.ability == Checker.Icon.STICKY):
			launched = shot.velocity * shot.mass / (shot.mass + target.mass)
			transferred = launched

	var striker_end := _slide(piece, shot.position, launched, rails, zones, obstacles, target, shot)
	var target_end := _slide(target, center, transferred, rails, zones, obstacles, piece)
	var ability_bonus := 0.0

	if rival and piece.ability == Checker.Icon.SNOWFLAKE and not target.is_frozen():
		ability_bonus += 0.95 + (0.65 if target.icon != Checker.Icon.NONE else 0.0)
	elif rival and piece.ability == Checker.Icon.SNIPER and is_instance_valid(sniper_target):
		if target == sniper_target:
			ability_bonus += 4.0 if target_end.exited else 1.4
		elif target_end.exited:
			ability_bonus -= 1.5
	elif piece.ability == Checker.Icon.EXPLOSIVE and piece.can_prime_blast():
		var blast_range := Checker.BLAST_RANGE * piece.zone_power
		var blast_sq := blast_range * blast_range
		var rivals_in_blast := 0
		var allies_in_blast := 0
		var rim_rivals := 0
		for other in obstacles:
			if other == piece:
				continue
			if other == target and target_end.exited:
				continue
			var pos := target_end.position if other == target else obstacles[other]
			if striker_end.position.distance_squared_to(pos) <= blast_sq:
				if other.side != piece.side:
					rivals_in_blast += 1
					if pos.length() > 1.35:
						rim_rivals += 1
				else:
					allies_in_blast += 1
		ability_bonus += 0.85 * float(rivals_in_blast) + (1.1 if rivals_in_blast >= 2 else 0.0) + 0.6 * float(rim_rivals) - 0.65 * float(allies_in_blast)
	elif rival and piece.ability == Checker.Icon.LIGHTNING:
		var rivals_count := 0
		for other in obstacles:
			if other.side != piece.side:
				rivals_count += 1
		ability_bonus += 0.75 + 0.35 * float(mini(rivals_count, 4))
	elif rival and piece.ability == Checker.Icon.STICKY and not piece.glued and not target.glued:
		ability_bonus += 1.10 if target.icon != Checker.Icon.NONE else 0.55
		if target_end.exited:
			ability_bonus += 1.6
		elif target_end.position.length() > center.length():
			ability_bonus += 0.6
		if striker_end.exited and not target_end.exited:
			ability_bonus -= 1.5
	elif rival and piece.ability == Checker.Icon.RUBBER:
		if striker_end.target != null:
			ability_bonus += 1.35 if striker_end.target.side != piece.side else 0.60
		ability_bonus += 0.55 * float(mini(shot.rail_bounces + striker_end.rail_bounces, 3))
	elif rival and piece.ability == Checker.Icon.ARMORED and target.is_heavyweight():
		ability_bonus += 1.8 if target_end.exited else 0.55
	elif rival and piece.ability == Checker.Icon.UNSTOPPABLE:
		if striker_end.target != null and striker_end.target.side != piece.side:
			ability_bonus += 1.4
		if striker_end.exited and piece.unstoppable_shield > 0:
			ability_bonus -= 1.5
	elif piece.ability == Checker.Icon.FLOATING:
		if piece.can_trigger_float() and rival:
			ability_bonus += 0.80
		elif piece.float_cooldown > 0 and not striker_end.exited and striker_end.position.length() > 1.50:
			ability_bonus -= 0.75 * smoothstep(1.50, Rails.TABLE_RADIUS, striker_end.position.length())

	if piece.icon == Checker.Icon.LUCKY:
		ability_bonus *= 1.25
	contact_score += ability_bonus

	if rival and target.ability == Checker.Icon.EXPLOSIVE and not target.exploded and target.blast_cooldown <= 0:
		contact_score -= 0.32 if striker_end.position.distance_squared_to(target_end.position) < 0.85 else 0.12
	if rival and target.ability == Checker.Icon.LIGHTNING:
		contact_score -= 0.20
	if rival and target.can_trigger_float():
		contact_score -= 8.0 if target_end.exited else 0.45
	return contact_score + _position_score(piece, striker_end, completed_turns) + _position_score(target, target_end, completed_turns)


func _position_score(piece: Checker, result: Slide, _completed_turns: int) -> float:
	var ally := piece.side == 1
	var landing := result.position.length()
	if result.exited:
		if ally:
			return -10.0
		return 8.0
	if result.teleported:
		return -0.68 if ally else -0.15
	var start := _flat(piece.position).length()
	var rim_change := smoothstep(1.65, Rails.TABLE_RADIUS, landing) - smoothstep(1.65, Rails.TABLE_RADIUS, start)
	if ally:
		return -1.4 * rim_change + 0.16 * (start - landing)
	return 1.8 * rim_change + 0.24 * (landing - start)


func _flat(point: Vector3) -> Vector3:
	return Vector3(point.x, 0.0, point.z)


func _edge_distance(origin: Vector3, direction: Vector3) -> float:
	return Rails.ray_exit_distance(Vector2(origin.x, origin.z), Vector2(direction.x, direction.z), Rails.TABLE_RADIUS)
