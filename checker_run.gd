extends RefCounted

enum RoundResult { PLAYER, BEAVER, DRAW }
enum Reward { RAIL, PIECE, ABILITY, PUDDLE }

const ROUNDS_PER_MATCH := 3
const MAX_DEFEATS := 2
const FIRST_ROUND_CAP := 1000
const ROUND_CAP_STEP := 200
const HIT_POINTS := 100
const KNOCKOUT_POINTS := 50

var scores := Vector2i.ZERO
var round_cap := FIRST_ROUND_CAP
var stage := 1
var round_number := 1
var round_results: Array[RoundResult] = []
var completed_turns := 0
var roster: Array[Checker.Icon] = []
var positions := PackedVector3Array()
var rail_slots: Array[int] = []
var puddles: Array[Dictionary] = []


func start(formation: PackedVector3Array) -> void:
	stage = 1
	round_number = 1
	round_results.clear()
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


func begin_round(opponent_stage: int) -> void:
	scores = Vector2i.ZERO
	round_cap = FIRST_ROUND_CAP + (opponent_stage - 1) * ROUND_CAP_STEP
	completed_turns = 0


func award(side: int, knockout: bool) -> int:
	var remaining := round_cap - scores.x - scores.y
	if remaining <= 0:
		return 0
	var points := mini(remaining, KNOCKOUT_POINTS if knockout else HIT_POINTS)
	scores[side] += points
	return points


func finish_turn() -> void:
	completed_turns += 1


func round_is_full() -> bool:
	return scores.x + scores.y >= round_cap


func round_result() -> RoundResult:
	if scores.x == scores.y:
		return RoundResult.DRAW
	return RoundResult.PLAYER if scores.x > scores.y else RoundResult.BEAVER


func finish_round(result: RoundResult) -> void:
	if result != RoundResult.DRAW:
		round_results.append(result)


func victories() -> int:
	return round_results.count(RoundResult.PLAYER)


func defeats() -> int:
	return round_results.count(RoundResult.BEAVER)
