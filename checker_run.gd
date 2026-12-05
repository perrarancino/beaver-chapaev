extends RefCounted

enum RoundResult { PLAYER, BEAVER, DRAW }
enum Reward { RAIL, PIECE, ABILITY, PUDDLE }

const OPPONENTS_PER_CIRCUIT := 3
const CIRCUITS := 2
const WINS_PER_OPPONENT := 2
const SUBROUNDS_PER_OPPONENT := 2 * WINS_PER_OPPONENT - 1
const FIRST_ROUND_CAP := 1000
const ROUND_CAP_STEP := 200
const HIT_POINTS := 100
const KNOCKOUT_POINTS := 50
const LINEUPS := [
	[Checker.Icon.NONE, Checker.Icon.NONE, Checker.Icon.NONE, Checker.Icon.NONE, Checker.Icon.NONE],
	[Checker.Icon.ARMORED, Checker.Icon.NONE, Checker.Icon.NONE, Checker.Icon.NONE, Checker.Icon.NONE],
	[Checker.Icon.ARMORED, Checker.Icon.NONE, Checker.Icon.EXPLOSIVE, Checker.Icon.NONE, Checker.Icon.SNOWFLAKE],
]
const ELITE_LINEUPS := [
	[Checker.Icon.ARMORED, Checker.Icon.LUCKY, Checker.Icon.LIGHTNING, Checker.Icon.RUBBER, Checker.Icon.NONE],
	[Checker.Icon.FLOATING, Checker.Icon.STICKY, Checker.Icon.ARMORED, Checker.Icon.UNSTOPPABLE, Checker.Icon.SNOWFLAKE],
	[Checker.Icon.EXPLOSIVE, Checker.Icon.GHOST, Checker.Icon.LIGHTNING, Checker.Icon.LUCKY, Checker.Icon.UNSTOPPABLE],
]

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
var opponent_upgrades: Dictionary[int, Checker.Icon] = {}


func start(formation: PackedVector3Array, first_stage := 1) -> void:
	stage = first_stage
	round_number = 1
	round_results.clear()
	positions = formation.duplicate()
	roster.resize(positions.size())
	roster.fill(Checker.Icon.NONE)
	rail_slots.clear()
	puddles.clear()
	opponent_upgrades.clear()


func opponent_index() -> int:
	return (stage - 1) % OPPONENTS_PER_CIRCUIT


func is_elite() -> bool:
	return stage > OPPONENTS_PER_CIRCUIT


func is_final_opponent() -> bool:
	return stage == OPPONENTS_PER_CIRCUIT * CIRCUITS


func advance_opponent() -> void:
	stage += 1
	round_results.clear()
	opponent_upgrades.clear()


func enemies(count: int) -> Array[Checker.Icon]:
	var result: Array[Checker.Icon] = []
	result.resize(count)
	result.fill(Checker.Icon.NONE)
	var lineup: Array = (ELITE_LINEUPS if is_elite() else LINEUPS)[opponent_index()]
	for slot in mini(count, lineup.size()):
		result[slot] = opponent_upgrades.get(slot, lineup[slot])
	return result


func upgrade_opponent(count: int, abilities: Array[int], rng: RandomNumberGenerator) -> Checker.Icon:
	var lineup := enemies(count)
	var ordinary_slots: Array[int] = []
	for slot in lineup.size():
		if lineup[slot] == Checker.Icon.NONE:
			ordinary_slots.append(slot)
	var slot := (rng.randi_range(0, lineup.size() - 1) if ordinary_slots.is_empty()
		else ordinary_slots[rng.randi_range(0, ordinary_slots.size() - 1)])
	# Sniper only draws a preview for the player. The bot already plans its shots.
	var choices := abilities.filter(func(effect: int) -> bool:
		return effect != Checker.Icon.SNIPER and effect != lineup[slot])
	var upgrade: Checker.Icon = choices[rng.randi_range(0, choices.size() - 1)]
	opponent_upgrades[slot] = upgrade
	return upgrade


func offer(abilities: Array[int], potions: Array[int], rail_available: bool,
		rng: RandomNumberGenerator) -> Array[Dictionary]:
	var upgrades := abilities.filter(func(effect: int) -> bool: return roster.count(effect) < roster.size())
	var ability: int = upgrades[rng.randi_range(0, upgrades.size() - 1)]
	var utility := {"kind": Reward.RAIL}
	if not rail_available or rng.randf() < 0.5:
		utility = {"kind": Reward.PUDDLE, "effect": potions[rng.randi_range(0, potions.size() - 1)]}
	return [{"kind": Reward.PIECE}, {"kind": Reward.ABILITY, "effect": ability}, utility]


func begin_round() -> void:
	scores = Vector2i.ZERO
	round_cap = FIRST_ROUND_CAP + opponent_index() * ROUND_CAP_STEP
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
