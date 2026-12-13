extends RefCounted

const Strategies := preload("res://checker_strategies.gd")

enum RoundResult { PLAYER, BEAVER, DRAW }
enum Reward { RAIL, PIECE, ABILITY, PUDDLE }

enum Rival { ORIGINAL, BLUE, CHEF, BOSS }
enum LevelState { PLAYING, CLEARED, LOST, DRAW_REPLAY }

const LEVEL_COUNT := 12
const HIT_POINTS := 100
const KNOCKOUT_POINTS := 50

var scores := Vector2i.ZERO
var round_cap := 0
var stage := 1
var round_results: Array[RoundResult] = []
var completed_turns := 0
var freeze_streak := Vector2i.ZERO
var roster: Array[Checker.Icon] = []
var positions := PackedVector3Array()
var rail_slots: Array[int] = []
var puddles: Array[Dictionary] = []

var current_node_id := -1
var current_rival: Rival = Rival.ORIGINAL
var current_challenge := "Первый щелчок"
var current_round_limit := 3
var current_round_cap := 950
var current_enemy_positions: Array[Vector2] = []
var current_enemy_icons: Array[Checker.Icon] = []
var is_miniboss := false
var is_boss := false


func start(formation: PackedVector3Array, first_stage := 1) -> void:
	stage = clampi(first_stage, 1, LEVEL_COUNT)
	round_results.clear()
	positions = formation.duplicate()
	roster.resize(positions.size())
	roster.fill(Checker.Icon.NONE)
	rail_slots.clear()
	puddles.clear()
	current_node_id = -1
	_apply_default_encounter(stage)


func _apply_default_encounter(step: int) -> void:
	var fallback_rng := RandomNumberGenerator.new()
	fallback_rng.seed = step * 997
	is_miniboss = step in [4, 7]
	is_boss = step == LEVEL_COUNT
	current_rival = Rival.BOSS if is_boss else (([Rival.ORIGINAL, Rival.BLUE, Rival.CHEF][step % 3]) as Rival)
	var strategy := Strategies.pick_strategy(step, is_miniboss, is_boss, fallback_rng)
	current_challenge = strategy.name
	current_enemy_positions.assign(strategy.positions)
	current_enemy_icons = Strategies.build_enemy_icons(strategy, step, is_miniboss, is_boss)
	current_round_limit = Strategies.rounds_for_count(current_enemy_positions.size())
	current_round_cap = Strategies.round_cap_for(step, current_enemy_positions.size())


func set_encounter(node: Dictionary) -> void:
	current_node_id = int(node.get("id", -1))
	stage = clampi(int(node.get("step", 1)), 1, LEVEL_COUNT)
	var kind: String = node.get("kind", "battle")
	is_miniboss = kind == "miniboss"
	is_boss = kind == "boss"
	current_rival = int(node.get("rival", Rival.ORIGINAL)) as Rival
	current_challenge = str(node.get("strategy_name", "Бой"))
	current_enemy_positions.assign(node.get("enemy_positions", []))
	current_enemy_icons.assign(node.get("enemy_icons", []))
	current_round_limit = int(node.get("round_limit", Strategies.rounds_for_count(current_enemy_positions.size())))
	current_round_cap = int(node.get("round_cap", Strategies.round_cap_for(stage, current_enemy_positions.size())))
	round_results.clear()
	scores = Vector2i.ZERO
	freeze_streak = Vector2i.ZERO


func reset_current_battle() -> void:
	round_results.clear()
	scores = Vector2i.ZERO
	freeze_streak = Vector2i.ZERO


func rival() -> Rival:
	return current_rival


func challenge() -> String:
	return current_challenge


func wins_required() -> int:
	return round_limit() / 2 + 1


func round_limit() -> int:
	return current_round_limit


func round_number() -> int:
	return round_results.size() + 1


func is_elite() -> bool:
	return is_miniboss or is_boss


func ai_skill() -> float:
	var base := (float(stage - 1) / float(LEVEL_COUNT - 1)) * 0.70
	var bonus := 0.08 if is_miniboss else (0.10 if is_boss else 0.0)
	return clampf(0.08 + base + bonus, 0.08, 0.86)


func enemy_formation(height: float) -> PackedVector3Array:
	var formation := PackedVector3Array()
	for pos_2d: Vector2 in current_enemy_positions:
		formation.append(Vector3(pos_2d.x, height, pos_2d.y))
	return formation


func enemies(count: int) -> Array[Checker.Icon]:
	var result: Array[Checker.Icon] = []
	result.resize(count)
	result.fill(Checker.Icon.NONE)
	for i in mini(count, current_enemy_icons.size()):
		result[i] = current_enemy_icons[i]
	return result


func level_state() -> LevelState:
	var player_wins := round_results.count(RoundResult.PLAYER)
	var beaver_wins := round_results.count(RoundResult.BEAVER)
	var remaining := round_limit() - round_results.size()
	if player_wins > beaver_wins + remaining:
		return LevelState.CLEARED
	if beaver_wins > player_wins + remaining:
		return LevelState.LOST
	if remaining <= 0:
		if player_wins > beaver_wins:
			return LevelState.CLEARED
		if beaver_wins > player_wins:
			return LevelState.LOST
		return LevelState.DRAW_REPLAY
	return LevelState.PLAYING


func offer(abilities: Array[int], rng: RandomNumberGenerator) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var can_add_piece := roster.size() < 12
	if can_add_piece:
		result.append({"kind": Reward.PIECE})
	var target_abilities := 2 if can_add_piece else 3
	var fresh := abilities.filter(func(effect: int) -> bool: return roster.count(effect) < roster.size())
	var pool := fresh.duplicate() if not fresh.is_empty() else abilities.duplicate()
	pool.shuffle()
	var picked: Array[int] = []
	for effect: int in pool:
		if picked.size() >= target_abilities:
			break
		if effect not in picked:
			picked.append(effect)
	if picked.size() < target_abilities and not abilities.is_empty():
		var backup := abilities.duplicate()
		backup.shuffle()
		for effect: int in backup:
			if picked.size() >= target_abilities:
				break
			if effect not in picked:
				picked.append(effect)
	for effect: int in picked:
		result.append({"kind": Reward.ABILITY, "effect": effect})
	while result.size() < 3:
		if not abilities.is_empty():
			result.append({"kind": Reward.ABILITY, "effect": abilities[rng.randi_range(0, abilities.size() - 1)]})
		else:
			result.append({"kind": Reward.PIECE})
	return result


func begin_round() -> void:
	scores = Vector2i.ZERO
	round_cap = current_round_cap + 100 * (round_number() - 1)
	completed_turns = 0
	freeze_streak = Vector2i.ZERO


func award_points(side: int, amount: int) -> int:
	if amount == 0:
		return 0
	if amount > 0:
		var remaining := round_cap - scores.x - scores.y
		if remaining <= 0:
			return 0
		var granted := mini(remaining, amount)
		scores[side] += granted
		return granted
	var prev := scores[side]
	scores[side] = maxi(0, scores[side] + amount)
	return scores[side] - prev


func award(side: int, knockout: bool) -> int:
	return award_points(side, KNOCKOUT_POINTS if knockout else HIT_POINTS)


func finish_turn() -> void:
	completed_turns += 1


func round_is_full() -> bool:
	return scores.x + scores.y >= round_cap


func majority_target() -> int:
	return round_cap / 2 + 1


func round_is_decided() -> bool:
	return round_is_full() or scores.x >= majority_target() or scores.y >= majority_target()


func round_result() -> RoundResult:
	if scores.x == scores.y:
		return RoundResult.DRAW
	return RoundResult.PLAYER if scores.x > scores.y else RoundResult.BEAVER


func finish_round(result: RoundResult) -> void:
	round_results.append(result)


func victories() -> int:
	return round_results.count(RoundResult.PLAYER)
