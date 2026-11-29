extends RefCounted

enum RoundResult { PLAYER, BEAVER, DRAW }
enum Reward { RAIL, PIECE, ABILITY, PUDDLE }

const ROUNDS_PER_MATCH := 3
const MAX_DEFEATS := 2
const ACTION_MULTIPLIERS := [1.0, 1.2, 1.5, 2.0, 2.7, 3.9]

var score := 0
var streak := 0
var actions := 0
var stage := 1
var round_results: Array[RoundResult] = []
var completed_turns := 0
var roster: Array[Checker.Icon] = []
var positions := PackedVector3Array()
var rail_slots: Array[int] = []
var puddles: Array[Dictionary] = []


func start(formation: PackedVector3Array) -> void:
	score = 0
	streak = 0
	begin_player_turn()
	stage = 1
	round_results.clear()
	completed_turns = 0
	positions = formation.duplicate()
	roster.resize(positions.size())
	roster.fill(Checker.Icon.NONE)
	rail_slots.clear()
	puddles.clear()


func enemies(opponent_stage: int, count: int) -> Array[Checker.Icon]:
	var result: Array[Checker.Icon] = []
	result.resize(count)
	result.fill(Checker.Icon.NONE)
	if opponent_stage >= 2:
		result[0] = Checker.Icon.ARMORED
	if opponent_stage >= 3:
		result[2] = Checker.Icon.EXPLOSIVE
		result[4] = Checker.Icon.SNOWFLAKE
	return result


func offer(abilities: Array[int], potions: Array[int], rng: RandomNumberGenerator) -> Array[Dictionary]:
	var ability := abilities[rng.randi_range(0, abilities.size() - 1)]
	if stage == 1:
		return [{"kind": Reward.RAIL}, {"kind": Reward.PIECE}, {"kind": Reward.ABILITY, "effect": ability}]
	var utility := Reward.PIECE if not rail_slots.is_empty() else Reward.RAIL
	if rail_slots.is_empty() and roster.size() == 5 and rng.randf() < 0.5:
		utility = Reward.PIECE
	var potion := potions[rng.randi_range(0, potions.size() - 1)]
	return [{"kind": utility}, {"kind": Reward.PUDDLE, "effect": potion},
		{"kind": Reward.ABILITY, "effect": ability}]


func begin_player_turn() -> void:
	actions = 0


func action_multiplier() -> float:
	return ACTION_MULTIPLIERS[clampi(actions - 1, 0, ACTION_MULTIPLIERS.size() - 1)]


func award(knockout: bool) -> int:
	if actions == 0:
		streak += 1
	actions += 1
	var base := 500 if knockout else 100
	var points := roundi(base * action_multiplier() * streak)
	score += points
	return points


func finish_turn(player_turn: bool) -> void:
	if player_turn and actions == 0:
		streak = 0
	completed_turns += 1


func finish_round(result: RoundResult) -> void:
	if result != RoundResult.DRAW:
		round_results.append(result)


func victories() -> int:
	return round_results.count(RoundResult.PLAYER)


func defeats() -> int:
	return round_results.count(RoundResult.BEAVER)
