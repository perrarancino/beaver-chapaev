extends RefCounted

const Run := preload("res://checker_run.gd")

const ORDINARY_HIT_POINTS := 100
const KNOCKOUT_POINTS := 80

const FREEZE_BASE_POINTS := 115
const FREEZE_DEFENSIVE_POINTS := 90
const FREEZE_STREAK_STEP := 0.5
const FREEZE_STREAK_MAX_MULT := 3.0

const FLOATING_SURVIVAL_POINTS := 65
const FLOATING_HIT_POINTS := 75

const BLAST_SINGLE_ENEMY_POINTS := 70
const BLAST_MULTI_BASE_POINTS := 165
const BLAST_MULTI_EXTRA_POINTS := 55

const ARMORED_HIT_POINTS := 95
const ARMORED_KO_POINTS := 130
const ARMORED_HEAVY_KO_POINTS := 230
const ARMORED_MULTI_KO_BONUS := 180

const GHOST_CROSS_BASE := 110
const GHOST_CROSS_STEP := 45

const LIGHTNING_HIT_POINTS := 25
const LIGHTNING_LENGTH_RATE := 16.0
const LIGHTNING_MAX_SCORED_LENGTH := 6.0

const STICKY_ATTACH_POINTS := 80
const STICKY_ATTACH_KEY_POINTS := 110
const STICKY_HOLD_POINTS := 65
const STICKY_HOLD_KEY_POINTS := 105
const STICKY_DRAG_POINTS := 180
const STICKY_DRAG_KEY_POINTS := 250

const RUBBER_BOUNCE_BASE := 80
const RUBBER_BOUNCE_STEP := 50

const SNIPER_TARGET_KO_POINTS := 280
const SNIPER_OTHER_KO_POINTS := 80
const SNIPER_PRECISION_HIT_POINTS := 110
const SNIPER_MULTI_KO_BASE_PENALTY := 90
const SNIPER_MULTI_KO_EXTRA_PENALTY := 60

const LUCKY_BONUS_MULT := 1.5

const UNSTOPPABLE_HIT_BASE := 100
const UNSTOPPABLE_HIT_STEP := 55

var run: Run
var emit_cb: Callable

var active_striker: Checker
var active_ability: Checker.Icon = Checker.Icon.NONE
var active_is_lucky := false
var active_power := 1.0
var turn := 0

var sniper_shot_target: Checker
var sniper_shot_target_id := -1
var sniper_knocked_out_ids: Array[int] = []
var sniper_hit_enemy_ids: Array[int] = []
var sniper_popup_origin := Vector3.INF

var scored_hit_ids: Array[int] = []
var unstoppable_hit_ids: Array[int] = []
var ghost_crossed_enemies := 0

var rubber_bounces := 0
var rubber_hit_enemy := false
var rubber_last_bounce_time := -1.0
var rubber_last_other_id := 0

var armored_knockouts := 0
var ice_froze_this_shot := false

var active_blasts: Array[Dictionary] = []
var sticky_drag_claims: Dictionary[int, Dictionary] = {}
var drag_awarded_ids: Array[int] = []


func setup(run_ref: Run, emit_callback: Callable) -> void:
	run = run_ref
	emit_cb = emit_callback


func clear_shot() -> void:
	active_striker = null
	active_ability = Checker.Icon.NONE
	active_is_lucky = false
	active_power = 1.0
	turn = 0
	sniper_shot_target = null
	sniper_shot_target_id = -1
	sniper_knocked_out_ids.clear()
	sniper_hit_enemy_ids.clear()
	sniper_popup_origin = Vector3.INF
	scored_hit_ids.clear()
	unstoppable_hit_ids.clear()
	ghost_crossed_enemies = 0
	rubber_bounces = 0
	rubber_hit_enemy = false
	rubber_last_bounce_time = -1.0
	rubber_last_other_id = 0
	armored_knockouts = 0
	ice_froze_this_shot = false
	active_blasts.clear()
	sticky_drag_claims.clear()
	drag_awarded_ids.clear()


func begin_shot(striker: Checker, turn_side: int, marked_sniper_target: Checker = null) -> void:
	clear_shot()
	active_striker = striker
	turn = turn_side
	if is_instance_valid(striker):
		active_ability = striker.ability
		active_is_lucky = striker.icon == Checker.Icon.LUCKY
		active_power = striker.zone_power
	if is_instance_valid(marked_sniper_target) and not marked_sniper_target.falling:
		sniper_shot_target = marked_sniper_target
		sniper_shot_target_id = marked_sniper_target.get_instance_id()


func _grant(side: int, raw_points: int, is_lucky: bool, origin: Vector3,
		tag := "", major := false, allow_lucky := true) -> int:
	if not run or raw_points == 0:
		return 0
	if raw_points > 0:
		var lucky_boost := is_lucky and allow_lucky
		var final_pts := roundi(raw_points * LUCKY_BONUS_MULT) if lucky_boost else raw_points
		var granted := run.award_points(side, final_pts)
		if granted > 0 and emit_cb.is_valid():
			var final_tag := tag
			if lucky_boost:
				final_tag = "Удача!" if tag.is_empty() else "Удача! " + tag
			emit_cb.call(side, granted, origin, final_tag, major)
		return granted
	var delta := run.award_points(side, raw_points)
	if emit_cb.is_valid():
		emit_cb.call(side, raw_points, origin, tag, true)
	return delta


func _propagate_blasts(a: Checker, b: Checker, contact_origin: Vector3) -> void:
	var a_id := a.get_instance_id()
	var b_id := b.get_instance_id()
	for blast in active_blasts:
		var pushed_ids: Array[int] = blast.pushed_ids
		var enemy_ids: Array[int] = blast.enemy_pushed_ids
		var added := false
		if a_id in pushed_ids and b_id not in pushed_ids and b_id != blast.bomb_id:
			pushed_ids.append(b_id)
			if b.side != blast.owner and b_id not in enemy_ids:
				enemy_ids.append(b_id)
			added = true
		elif b_id in pushed_ids and a_id not in pushed_ids and a_id != blast.bomb_id:
			pushed_ids.append(a_id)
			if a.side != blast.owner and a_id not in enemy_ids:
				enemy_ids.append(a_id)
			added = true
		if added and pushed_ids.size() >= 3 and not enemy_ids.is_empty():
			var count := pushed_ids.size()
			var awarded := int(blast.multi_awarded)
			if awarded == 0:
				var pts := roundi((BLAST_MULTI_BASE_POINTS + BLAST_MULTI_EXTRA_POINTS * (count - 3)) * float(blast.power))
				_grant(int(blast.owner), pts, bool(blast.is_lucky), contact_origin, "Взрыв ×%d" % count, true)
			elif count > awarded:
				var pts := roundi(BLAST_MULTI_EXTRA_POINTS * (count - awarded) * float(blast.power))
				_grant(int(blast.owner), pts, bool(blast.is_lucky), contact_origin, "Цепь ×%d" % count, true)
			blast.multi_awarded = count


func on_checker_collision(a: Checker, b: Checker, contact_origin: Vector3, time_sec: float) -> void:
	_propagate_blasts(a, b, contact_origin)
	if active_ability == Checker.Icon.SNIPER:
		for candidate: Checker in [a, b]:
			if candidate.side != turn:
				var cid := candidate.get_instance_id()
				if cid not in sniper_hit_enemy_ids:
					sniper_hit_enemy_ids.append(cid)
				sniper_popup_origin = contact_origin
		return
	if active_ability == Checker.Icon.RUBBER and (a == active_striker or b == active_striker):
		var other := b if a == active_striker else a
		var other_id := other.get_instance_id()
		if not (other_id == rubber_last_other_id and (time_sec - rubber_last_bounce_time) < 0.06):
			rubber_last_other_id = other_id
			rubber_last_bounce_time = time_sec
			rubber_bounces += 1
			if other.side != turn:
				rubber_hit_enemy = true
			if rubber_hit_enemy and (other.side != turn or rubber_bounces >= 2):
				var tag := "" if rubber_bounces == 1 else "×%d" % rubber_bounces
				_grant(turn, roundi((RUBBER_BOUNCE_BASE + RUBBER_BOUNCE_STEP * (rubber_bounces - 1)) * active_power),
					active_is_lucky, contact_origin, tag, rubber_bounces >= 2)
		return
	if active_ability == Checker.Icon.FLOATING:
		for candidate: Checker in [a, b]:
			if candidate.side != turn:
				var cid := candidate.get_instance_id()
				if cid not in scored_hit_ids:
					scored_hit_ids.append(cid)
					_grant(turn, roundi(FLOATING_HIT_POINTS * active_power), active_is_lucky, contact_origin)
		return
	if active_ability == Checker.Icon.UNSTOPPABLE:
		for candidate: Checker in [a, b]:
			if candidate.side != turn:
				var cid := candidate.get_instance_id()
				if cid not in unstoppable_hit_ids:
					unstoppable_hit_ids.append(cid)
					var count := unstoppable_hit_ids.size()
					var pts := roundi((UNSTOPPABLE_HIT_BASE + UNSTOPPABLE_HIT_STEP * (count - 1)) * active_power)
					var tag := "" if count == 1 else "×%d" % count
					_grant(turn, pts, active_is_lucky, contact_origin, tag, count >= 2)
		return
	if active_ability == Checker.Icon.ARMORED:
		for candidate: Checker in [a, b]:
			if candidate.side != turn:
				var cid := candidate.get_instance_id()
				if cid not in scored_hit_ids:
					scored_hit_ids.append(cid)
					_grant(turn, roundi(ARMORED_HIT_POINTS * active_power), active_is_lucky, contact_origin)
		return
	if active_ability == Checker.Icon.NONE:
		for candidate: Checker in [a, b]:
			if candidate.side != turn:
				var cid := candidate.get_instance_id()
				if cid not in scored_hit_ids:
					scored_hit_ids.append(cid)
					_grant(turn, ORDINARY_HIT_POINTS, active_is_lucky, contact_origin)


func on_rail_bounce(piece: Checker, origin: Vector3, time_sec: float) -> void:
	if active_ability != Checker.Icon.RUBBER or piece != active_striker:
		return
	if rubber_last_other_id == -999 and (time_sec - rubber_last_bounce_time) < 0.06:
		return
	rubber_last_other_id = -999
	rubber_last_bounce_time = time_sec
	rubber_bounces += 1
	if rubber_hit_enemy and rubber_bounces >= 2:
		_grant(turn, roundi((RUBBER_BOUNCE_BASE + RUBBER_BOUNCE_STEP * (rubber_bounces - 1)) * active_power),
			active_is_lucky, origin, "×%d" % rubber_bounces, true)


func on_freeze(ice_piece: Checker, _frozen_enemy: Checker, origin: Vector3) -> void:
	var is_lucky := ice_piece.icon == Checker.Icon.LUCKY
	if ice_piece == active_striker and ice_piece.side == turn:
		ice_froze_this_shot = true
		run.freeze_streak[turn] += 1
		var streak := run.freeze_streak[turn]
		var mult := minf(1.0 + FREEZE_STREAK_STEP * float(streak - 1), FREEZE_STREAK_MAX_MULT)
		var tag := "" if streak < 2 else ("×%.1f" % mult if not is_equal_approx(mult, roundf(mult)) else "×%d" % roundi(mult))
		_grant(turn, roundi(FREEZE_BASE_POINTS * mult * ice_piece.zone_power),
			is_lucky, origin, tag, streak >= 2)
	else:
		_grant(ice_piece.side, roundi(FREEZE_DEFENSIVE_POINTS * ice_piece.zone_power),
			is_lucky, origin, "Лёд", false)


func on_ghost_cross(ghost_piece: Checker, crossed: Checker, origin: Vector3) -> void:
	if crossed.side == ghost_piece.side:
		return
	ghost_crossed_enemies += 1
	var pts := roundi((GHOST_CROSS_BASE + GHOST_CROSS_STEP * (ghost_crossed_enemies - 1)) * ghost_piece.zone_power)
	var tag := "" if ghost_crossed_enemies == 1 else "×%d" % ghost_crossed_enemies
	_grant(ghost_piece.side, pts, ghost_piece.icon == Checker.Icon.LUCKY, origin, tag, ghost_crossed_enemies >= 2)


func on_blast_explode(bomb: Checker, center: Vector3, pushed_pieces: Array[Checker]) -> void:
	var bomb_id := bomb.get_instance_id()
	var pushed_ids: Array[int] = []
	var enemy_pushed_ids: Array[int] = []
	for p in pushed_pieces:
		var pid := p.get_instance_id()
		if pid not in pushed_ids:
			pushed_ids.append(pid)
		if p.side != bomb.side and pid not in enemy_pushed_ids:
			enemy_pushed_ids.append(pid)
	var blast := {
		"owner": bomb.side,
		"is_lucky": bomb.icon == Checker.Icon.LUCKY,
		"bomb_id": bomb_id,
		"origin": center,
		"pushed_ids": pushed_ids,
		"enemy_pushed_ids": enemy_pushed_ids,
		"multi_awarded": 0,
		"power": bomb.zone_power,
	}
	active_blasts.append(blast)
	if not enemy_pushed_ids.is_empty():
		var is_lucky := bomb.icon == Checker.Icon.LUCKY
		if pushed_ids.size() >= 3:
			var pts := roundi((BLAST_MULTI_BASE_POINTS + BLAST_MULTI_EXTRA_POINTS * (pushed_ids.size() - 3)) * bomb.zone_power)
			_grant(bomb.side, pts, is_lucky, center, "Взрыв ×%d" % pushed_ids.size(), true)
			blast.multi_awarded = pushed_ids.size()
		else:
			var pts := roundi(BLAST_SINGLE_ENEMY_POINTS * enemy_pushed_ids.size() * bomb.zone_power)
			_grant(bomb.side, pts, is_lucky, center, "Взрыв", false)


func on_lightning_hop(source_side: int, is_lucky: bool, power: float,
		_target: Checker, origin: Vector3, hop_index: int) -> void:
	_grant(source_side, roundi(LIGHTNING_HIT_POINTS * power), is_lucky, origin, "⚡%d" % hop_index, false)


func on_lightning_chain_end(source_side: int, is_lucky: bool, power: float,
		total_length: float, hits: int, origin: Vector3) -> void:
	if hits >= 1 and total_length > 0.1:
		var scored_len := minf(total_length, LIGHTNING_MAX_SCORED_LENGTH)
		var bonus := roundi(scored_len * LIGHTNING_LENGTH_RATE * power)
		if bonus >= 15:
			_grant(source_side, bonus, is_lucky, origin, "Цепь %.1fм" % total_length, hits >= 3)


func on_sticky_attach(sticky_piece: Checker, bound_enemy: Checker, origin: Vector3) -> void:
	var is_key := bound_enemy.icon != Checker.Icon.NONE
	var raw := roundi((STICKY_ATTACH_KEY_POINTS if is_key else STICKY_ATTACH_POINTS) * sticky_piece.zone_power)
	_grant(sticky_piece.side, raw, sticky_piece.icon == Checker.Icon.LUCKY, origin, "Связка", false)


func register_sticky_drag_claim(bound_enemy: Checker, sticky_owner: int, is_lucky: bool, power: float) -> void:
	if not is_instance_valid(bound_enemy):
		return
	sticky_drag_claims[bound_enemy.get_instance_id()] = {
		"owner": sticky_owner,
		"is_lucky": is_lucky,
		"power": power,
	}


func on_knockout(piece: Checker, origin: Vector3, active_sticky_link: Dictionary = {}) -> void:
	var piece_id := piece.get_instance_id()
	var drag_claim := {}
	if not active_sticky_link.is_empty() and piece == active_sticky_link.get("bound_enemy"):
		var sp: Checker = active_sticky_link.get("sticky_piece")
		drag_claim = {
			"owner": int(active_sticky_link.get("owner", -1)),
			"is_lucky": is_instance_valid(sp) and sp.icon == Checker.Icon.LUCKY,
			"power": sp.zone_power if is_instance_valid(sp) else 1.0,
		}
	elif sticky_drag_claims.has(piece_id):
		drag_claim = sticky_drag_claims[piece_id]

	var rewarded_turn := false
	if not drag_claim.is_empty() and int(drag_claim.get("owner", -1)) != piece.side and piece_id not in drag_awarded_ids:
		var claim_owner := int(drag_claim.owner)
		var is_key := piece.icon != Checker.Icon.NONE
		var raw := roundi((STICKY_DRAG_KEY_POINTS if is_key else STICKY_DRAG_POINTS) * float(drag_claim.get("power", 1.0)))
		_grant(claim_owner, raw, bool(drag_claim.get("is_lucky", false)), origin, "Утянул!", true)
		drag_awarded_ids.append(piece_id)
		rewarded_turn = claim_owner == turn

	if piece.side == turn:
		return

	if active_ability == Checker.Icon.SNIPER:
		if piece_id not in sniper_knocked_out_ids:
			sniper_knocked_out_ids.append(piece_id)
		sniper_popup_origin = origin
		return

	if active_ability == Checker.Icon.ARMORED:
		armored_knockouts += 1
		if piece.is_heavyweight():
			_grant(turn, roundi(ARMORED_HEAVY_KO_POINTS * active_power),
				active_is_lucky, origin, "Тяжеловес ×2", true)
		else:
			_grant(turn, roundi(ARMORED_KO_POINTS * active_power),
				active_is_lucky, origin, "", true)
		if armored_knockouts >= 2:
			_grant(turn, roundi(ARMORED_MULTI_KO_BONUS * active_power),
				active_is_lucky, origin + Vector3.UP * 0.12, "Таран ×%d" % armored_knockouts, true)
		return

	if not rewarded_turn:
		_grant(turn, KNOCKOUT_POINTS, false, origin, "", true, false)


func on_shot_end(pieces: Array[Checker], links: Array[Dictionary], turn_completed: int) -> void:
	if active_ability == Checker.Icon.SNOWFLAKE and not ice_froze_this_shot:
		run.freeze_streak[turn] = 0

	if active_ability == Checker.Icon.SNIPER:
		var fallback_origin := active_striker.global_position + Vector3.UP * 0.15 if is_instance_valid(active_striker) else Vector3(0.0, 0.25, 0.0)
		var origin := sniper_popup_origin if sniper_popup_origin != Vector3.INF else fallback_origin
		if sniper_knocked_out_ids.size() == 1:
			if sniper_knocked_out_ids[0] == sniper_shot_target_id:
				_grant(turn, roundi(SNIPER_TARGET_KO_POINTS * active_power), active_is_lucky, origin, "Цель!", true)
			else:
				_grant(turn, SNIPER_OTHER_KO_POINTS, false, origin, "Мимо цели", false, false)
		elif sniper_knocked_out_ids.size() >= 2:
			var penalty := -(SNIPER_MULTI_KO_BASE_PENALTY + SNIPER_MULTI_KO_EXTRA_PENALTY * (sniper_knocked_out_ids.size() - 2))
			_grant(turn, penalty, false, origin, "Лишние!", true, false)
		elif sniper_knocked_out_ids.is_empty() and sniper_hit_enemy_ids.size() == 1 and sniper_hit_enemy_ids[0] == sniper_shot_target_id:
			_grant(turn, roundi(SNIPER_PRECISION_HIT_POINTS * active_power), active_is_lucky, origin, "Прицел", false)

	for piece in pieces:
		if not is_instance_valid(piece) or piece.falling:
			continue
		if piece.side == turn and piece.ability == Checker.Icon.FLOATING:
			_grant(turn, roundi(FLOATING_SURVIVAL_POINTS * piece.zone_power),
				piece.icon == Checker.Icon.LUCKY, piece.global_position + Vector3.UP * (piece.half_height + 0.08),
				"Выжил", false)

	for link in links:
		if int(link.get("owner", -1)) != turn or int(link.get("created_turn", 999999)) + 1 >= turn_completed:
			continue
		var sticky_piece: Checker = link.get("sticky_piece")
		var bound_enemy: Checker = link.get("bound_enemy")
		if not is_instance_valid(sticky_piece) or not is_instance_valid(bound_enemy):
			continue
		if sticky_piece.falling or bound_enemy.falling:
			continue
		var is_key := bound_enemy.icon != Checker.Icon.NONE
		var raw := roundi((STICKY_HOLD_KEY_POINTS if is_key else STICKY_HOLD_POINTS) * sticky_piece.zone_power)
		_grant(turn, raw, sticky_piece.icon == Checker.Icon.LUCKY,
			bound_enemy.global_position + Vector3.UP * bound_enemy.half_height,
			"Удержание!" if is_key else "Связка", is_key)
