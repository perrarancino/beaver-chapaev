extends RefCounted

const Zones := preload("res://board_zones.gd")
const SAVE_PATH := "user://checker_unlocks.cfg"
const WIN_COINS := [20, 35, 55]

const ABILITIES := {
	Checker.Icon.NONE: 0,
	Checker.Icon.ARMORED: 0,
	Checker.Icon.SNOWFLAKE: 0,
	Checker.Icon.EXPLOSIVE: 0,
	Checker.Icon.SNIPER: 0,
	Checker.Icon.RUBBER: 25,
	Checker.Icon.STICKY: 35,
	Checker.Icon.GHOST: 45,
	Checker.Icon.FLOATING: 55,
	Checker.Icon.LIGHTNING: 65,
	Checker.Icon.UNSTOPPABLE: 40,
	Checker.Icon.LUCKY: 50,
}
const POTIONS := {
	Zones.Kind.SPEED: {"name": "Ускоряющее", "detail": "Лужа разгоняет шашки, которые через неё проезжают.", "cost": 0},
	Zones.Kind.POWER: {"name": "Усиление", "detail": "Лужа усиливает способности шашек.", "cost": 30},
	Zones.Kind.SHRINK: {"name": "Уменьшение", "detail": "Лужа делает шашки меньше и легче.", "cost": 35},
	Zones.Kind.GROW: {"name": "Рост", "detail": "Лужа делает шашки крупнее и тяжелее.", "cost": 40},
	Zones.Kind.TELEPORT: {"name": "Телепорт", "detail": "Лужа переносит шашку в другое место стола.", "cost": 50},
}

var coins := 0
var owned_abilities: Array[int] = []
var owned_potions: Array[int] = []
var save_path := SAVE_PATH


func load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(save_path) != OK:
		return
	coins = maxi(0, int(config.get_value("player", "coins", 0)))
	owned_abilities = _read_owned(config.get_value("player", "abilities", []), ABILITIES)
	owned_potions = _read_owned(config.get_value("player", "potions", []), POTIONS)


func _read_owned(values: Variant, catalog: Dictionary) -> Array[int]:
	var owned: Array[int] = []
	if values is Array:
		for value in values:
			if value is int and catalog.has(value) and value not in owned:
				owned.append(value)
	return owned


func save_progress() -> Error:
	var config := ConfigFile.new()
	config.set_value("player", "coins", coins)
	config.set_value("player", "abilities", owned_abilities)
	config.set_value("player", "potions", owned_potions)
	return config.save(save_path)


func reward_for_win(opponent_index: int, elite: bool) -> int:
	var earned: int = WIN_COINS[opponent_index] * (2 if elite else 1)
	coins += earned
	var result := save_progress()
	if result != OK:
		push_warning("Не удалось сохранить прогресс шашек: %s" % error_string(result))
	return earned


func cost(effect: int, potion: bool) -> int:
	if potion:
		return POTIONS[effect].cost if POTIONS.has(effect) else -1
	return ABILITIES.get(effect, -1)


func is_unlocked(effect: int, potion: bool) -> bool:
	return cost(effect, potion) == 0 or effect in (owned_potions if potion else owned_abilities)


func buy(effect: int, potion: bool) -> Error:
	var price := cost(effect, potion)
	if price <= 0 or price > coins or is_unlocked(effect, potion):
		return ERR_UNAVAILABLE
	var owned := owned_potions if potion else owned_abilities
	owned.append(effect)
	coins -= price
	var result := save_progress()
	if result != OK:
		owned.pop_back()
		coins += price
	return result


func abilities() -> Array[int]:
	var unlocked: Array[int] = []
	for effect: int in ABILITIES:
		if effect != Checker.Icon.NONE and is_unlocked(effect, false):
			unlocked.append(effect)
	return unlocked


func potions() -> Array[int]:
	var unlocked: Array[int] = []
	for effect: int in POTIONS:
		if is_unlocked(effect, true):
			unlocked.append(effect)
	return unlocked
