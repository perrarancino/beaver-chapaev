extends RefCounted

## Strategic enemy formations, role layouts, and scaling rules.

const STRATEGIES: Array[Dictionary] = [
	{
		"id": "wedge_5",
		"name": "Клин",
		"description": "Тяжёлый таран впереди и быстрые фланги.",
		"min_step": 1,
		"max_step": 4,
		"positions": [
			Vector2(0.0, -0.45),
			Vector2(-0.62, -0.82),
			Vector2(0.62, -0.82),
			Vector2(-1.24, -1.20),
			Vector2(1.24, -1.20),
		],
		"roles": [
			[0, Checker.Icon.ARMORED],
			[1, Checker.Icon.SNOWFLAKE],
			[2, Checker.Icon.SNOWFLAKE],
			[3, Checker.Icon.RUBBER],
			[4, Checker.Icon.SNIPER],
		],
	},
	{
		"id": "arc_5",
		"name": "Дуга",
		"description": "Широкий полукруг для перекрёстных рикошетов.",
		"min_step": 1,
		"max_step": 4,
		"positions": [
			Vector2(-1.35, -0.60),
			Vector2(-0.68, -0.92),
			Vector2(0.0, -1.06),
			Vector2(0.68, -0.92),
			Vector2(1.35, -0.60),
		],
		"roles": [
			[2, Checker.Icon.ARMORED],
			[0, Checker.Icon.LIGHTNING],
			[4, Checker.Icon.LIGHTNING],
			[1, Checker.Icon.EXPLOSIVE],
			[3, Checker.Icon.RUBBER],
		],
	},
	{
		"id": "ambush_5",
		"name": "Засада",
		"description": "Липкий передовой заслон и взрывной тыл.",
		"min_step": 1,
		"max_step": 4,
		"positions": [
			Vector2(-0.55, -0.50),
			Vector2(0.55, -0.50),
			Vector2(-1.15, -1.25),
			Vector2(0.0, -1.45),
			Vector2(1.15, -1.25),
		],
		"roles": [
			[0, Checker.Icon.STICKY],
			[1, Checker.Icon.STICKY],
			[3, Checker.Icon.GHOST],
			[2, Checker.Icon.EXPLOSIVE],
			[4, Checker.Icon.SNIPER],
		],
	},
	{
		"id": "wall_7",
		"name": "Крепостная стена",
		"description": "Плотный передний щит прикрывает призрачный резерв.",
		"min_step": 4,
		"max_step": 8,
		"positions": [
			Vector2(-1.20, -0.55),
			Vector2(-0.40, -0.55),
			Vector2(0.40, -0.55),
			Vector2(1.20, -0.55),
			Vector2(-0.85, -1.25),
			Vector2(0.0, -1.35),
			Vector2(0.85, -1.25),
		],
		"roles": [
			[1, Checker.Icon.ARMORED],
			[2, Checker.Icon.ARMORED],
			[5, Checker.Icon.GHOST],
			[0, Checker.Icon.STICKY],
			[3, Checker.Icon.STICKY],
			[4, Checker.Icon.EXPLOSIVE],
			[6, Checker.Icon.LIGHTNING],
		],
	},
	{
		"id": "diamond_7",
		"name": "Алмазный строй",
		"description": "Таран спереди, бомба в центре и ледяные края.",
		"min_step": 4,
		"max_step": 8,
		"positions": [
			Vector2(0.0, -0.45),
			Vector2(-0.58, -0.92),
			Vector2(0.58, -0.92),
			Vector2(-1.18, -1.28),
			Vector2(1.18, -1.28),
			Vector2(0.0, -1.42),
			Vector2(0.0, -1.92),
		],
		"roles": [
			[0, Checker.Icon.ARMORED],
			[1, Checker.Icon.RUBBER],
			[2, Checker.Icon.RUBBER],
			[5, Checker.Icon.EXPLOSIVE],
			[3, Checker.Icon.SNOWFLAKE],
			[4, Checker.Icon.SNOWFLAKE],
			[6, Checker.Icon.FLOATING],
		],
	},
	{
		"id": "pincer_8",
		"name": "Клещи",
		"description": "Два ударных фланга сжимают центр стола.",
		"min_step": 5,
		"max_step": 9,
		"positions": [
			Vector2(-1.42, -0.48),
			Vector2(-1.12, -0.95),
			Vector2(-0.75, -1.42),
			Vector2(1.42, -0.48),
			Vector2(1.12, -0.95),
			Vector2(0.75, -1.42),
			Vector2(-0.32, -1.05),
			Vector2(0.32, -1.05),
		],
		"roles": [
			[0, Checker.Icon.SNOWFLAKE],
			[3, Checker.Icon.SNOWFLAKE],
			[6, Checker.Icon.EXPLOSIVE],
			[7, Checker.Icon.EXPLOSIVE],
			[1, Checker.Icon.STICKY],
			[4, Checker.Icon.STICKY],
			[2, Checker.Icon.GHOST],
			[5, Checker.Icon.LIGHTNING],
		],
	},
	{
		"id": "bastion_8",
		"name": "Бастион",
		"description": "Тройная броня на передовой и молнии поддержки.",
		"min_step": 5,
		"max_step": 9,
		"positions": [
			Vector2(-0.68, -0.52),
			Vector2(0.0, -0.45),
			Vector2(0.68, -0.52),
			Vector2(-1.25, -1.08),
			Vector2(0.0, -1.05),
			Vector2(1.25, -1.08),
			Vector2(-0.62, -1.65),
			Vector2(0.62, -1.65),
		],
		"roles": [
			[1, Checker.Icon.ARMORED],
			[0, Checker.Icon.ARMORED],
			[2, Checker.Icon.ARMORED],
			[4, Checker.Icon.EXPLOSIVE],
			[3, Checker.Icon.LIGHTNING],
			[5, Checker.Icon.LIGHTNING],
			[6, Checker.Icon.FLOATING],
			[7, Checker.Icon.GHOST],
		],
	},
	{
		"id": "trident_9",
		"name": "Трезубец",
		"description": "Три пробивные колонны с призраками в тылу.",
		"min_step": 6,
		"max_step": 10,
		"positions": [
			Vector2(-1.28, -0.50),
			Vector2(-1.22, -1.02),
			Vector2(-1.10, -1.54),
			Vector2(0.0, -0.44),
			Vector2(0.0, -0.96),
			Vector2(0.0, -1.48),
			Vector2(1.28, -0.50),
			Vector2(1.22, -1.02),
			Vector2(1.10, -1.54),
		],
		"roles": [
			[0, Checker.Icon.SNOWFLAKE],
			[3, Checker.Icon.ARMORED],
			[6, Checker.Icon.SNOWFLAKE],
			[1, Checker.Icon.LIGHTNING],
			[7, Checker.Icon.LIGHTNING],
			[4, Checker.Icon.EXPLOSIVE],
			[2, Checker.Icon.GHOST],
			[5, Checker.Icon.LUCKY],
			[8, Checker.Icon.GHOST],
		],
	},
	{
		"id": "phalanx_10",
		"name": "Двухрядная фаланга",
		"description": "10 шашек в 2 ряда: тяжёлый авангард и призрачный тыл.",
		"min_step": 7,
		"max_step": 11,
		"positions": [
			Vector2(-1.40, -0.54),
			Vector2(-0.70, -0.54),
			Vector2(0.0, -0.54),
			Vector2(0.70, -0.54),
			Vector2(1.40, -0.54),
			Vector2(-1.40, -1.16),
			Vector2(-0.70, -1.16),
			Vector2(0.0, -1.16),
			Vector2(0.70, -1.16),
			Vector2(1.40, -1.16),
		],
		"roles": [
			[1, Checker.Icon.ARMORED],
			[2, Checker.Icon.ARMORED],
			[3, Checker.Icon.ARMORED],
			[6, Checker.Icon.GHOST],
			[7, Checker.Icon.GHOST],
			[8, Checker.Icon.GHOST],
			[0, Checker.Icon.STICKY],
			[4, Checker.Icon.STICKY],
			[5, Checker.Icon.EXPLOSIVE],
			[9, Checker.Icon.LIGHTNING],
		],
	},
	{
		"id": "chaos_ring_10",
		"name": "Вихрь",
		"description": "Резиновые рикошеты и парящая защита по дуге.",
		"min_step": 7,
		"max_step": 11,
		"positions": [
			Vector2(-1.60, -0.52),
			Vector2(-1.12, -1.06),
			Vector2(-0.42, -1.50),
			Vector2(0.42, -1.50),
			Vector2(1.12, -1.06),
			Vector2(1.60, -0.52),
			Vector2(-0.66, -0.54),
			Vector2(0.0, -0.82),
			Vector2(0.66, -0.54),
			Vector2(0.0, -1.96),
		],
		"roles": [
			[6, Checker.Icon.RUBBER],
			[8, Checker.Icon.RUBBER],
			[7, Checker.Icon.EXPLOSIVE],
			[1, Checker.Icon.LIGHTNING],
			[4, Checker.Icon.LIGHTNING],
			[0, Checker.Icon.SNOWFLAKE],
			[5, Checker.Icon.SNOWFLAKE],
			[2, Checker.Icon.FLOATING],
			[3, Checker.Icon.FLOATING],
			[9, Checker.Icon.LUCKY],
		],
	},
	{
		"id": "avalanche_11",
		"name": "Лавина",
		"description": "11 шашек в три эшелона: прорыв на один раунд.",
		"min_step": 9,
		"max_step": 11,
		"positions": [
			Vector2(-1.14, -0.48),
			Vector2(-0.38, -0.48),
			Vector2(0.38, -0.48),
			Vector2(1.14, -0.48),
			Vector2(-1.42, -1.02),
			Vector2(-0.50, -1.02),
			Vector2(0.50, -1.02),
			Vector2(1.42, -1.02),
			Vector2(-0.84, -1.56),
			Vector2(0.0, -1.62),
			Vector2(0.84, -1.56),
		],
		"roles": [
			[1, Checker.Icon.ARMORED],
			[2, Checker.Icon.ARMORED],
			[5, Checker.Icon.EXPLOSIVE],
			[6, Checker.Icon.EXPLOSIVE],
			[0, Checker.Icon.SNOWFLAKE],
			[3, Checker.Icon.SNOWFLAKE],
			[4, Checker.Icon.LIGHTNING],
			[7, Checker.Icon.LIGHTNING],
			[9, Checker.Icon.GHOST],
			[8, Checker.Icon.FLOATING],
			[10, Checker.Icon.UNSTOPPABLE],
		],
	},
]

const BOSS_STRATEGIES: Array[Dictionary] = [
	{
		"id": "boss_royal_phalanx",
		"name": "Королевская фаланга",
		"description": "Элитный строй из 11 шашек: стена брони, взрывное ядро и призраки.",
		"positions": [
			Vector2(-1.44, -0.50),
			Vector2(-0.72, -0.50),
			Vector2(0.0, -0.50),
			Vector2(0.72, -0.50),
			Vector2(1.44, -0.50),
			Vector2(-1.14, -1.06),
			Vector2(-0.38, -1.06),
			Vector2(0.38, -1.06),
			Vector2(1.14, -1.06),
			Vector2(-0.56, -1.64),
			Vector2(0.56, -1.64),
		],
		"roles": [
			[1, Checker.Icon.ARMORED],
			[2, Checker.Icon.ARMORED],
			[3, Checker.Icon.ARMORED],
			[6, Checker.Icon.EXPLOSIVE],
			[7, Checker.Icon.EXPLOSIVE],
			[5, Checker.Icon.GHOST],
			[8, Checker.Icon.GHOST],
			[0, Checker.Icon.LIGHTNING],
			[4, Checker.Icon.LIGHTNING],
			[9, Checker.Icon.FLOATING],
			[10, Checker.Icon.LUCKY],
		],
	},
	{
		"id": "boss_silver_storm",
		"name": "Шквал серебра",
		"description": "12 шашек в три ряда с липкими флангами и цепью молний.",
		"positions": [
			Vector2(-1.14, -0.48),
			Vector2(-0.38, -0.48),
			Vector2(0.38, -0.48),
			Vector2(1.14, -0.48),
			Vector2(-1.56, -1.02),
			Vector2(-0.78, -1.02),
			Vector2(0.0, -1.02),
			Vector2(0.78, -1.02),
			Vector2(1.56, -1.02),
			Vector2(-0.88, -1.60),
			Vector2(0.0, -1.66),
			Vector2(0.88, -1.60),
		],
		"roles": [
			[1, Checker.Icon.ARMORED],
			[2, Checker.Icon.ARMORED],
			[0, Checker.Icon.STICKY],
			[3, Checker.Icon.STICKY],
			[6, Checker.Icon.EXPLOSIVE],
			[5, Checker.Icon.LIGHTNING],
			[7, Checker.Icon.LIGHTNING],
			[4, Checker.Icon.SNOWFLAKE],
			[8, Checker.Icon.SNOWFLAKE],
			[9, Checker.Icon.GHOST],
			[11, Checker.Icon.GHOST],
			[10, Checker.Icon.UNSTOPPABLE],
		],
	},
	{
		"id": "boss_deadly_circus",
		"name": "Смертельный цирк",
		"description": "11 шашек: резиновый авангард, ледяное кольцо и штормовой центр.",
		"positions": [
			Vector2(-0.52, -0.46),
			Vector2(0.52, -0.46),
			Vector2(-1.46, -0.82),
			Vector2(-1.32, -1.38),
			Vector2(-0.52, -1.78),
			Vector2(0.52, -1.78),
			Vector2(1.32, -1.38),
			Vector2(1.46, -0.82),
			Vector2(-0.56, -1.06),
			Vector2(0.0, -1.24),
			Vector2(0.56, -1.06),
		],
		"roles": [
			[0, Checker.Icon.RUBBER],
			[1, Checker.Icon.RUBBER],
			[9, Checker.Icon.EXPLOSIVE],
			[8, Checker.Icon.LIGHTNING],
			[10, Checker.Icon.LIGHTNING],
			[2, Checker.Icon.SNOWFLAKE],
			[7, Checker.Icon.SNOWFLAKE],
			[3, Checker.Icon.GHOST],
			[6, Checker.Icon.GHOST],
			[4, Checker.Icon.FLOATING],
			[5, Checker.Icon.LUCKY],
		],
	},
]


static func rounds_for_count(piece_count: int) -> int:
	if piece_count <= 6:
		return 3
	if piece_count <= 10:
		return 2
	return 1


static func round_cap_for(step: int, piece_count: int) -> int:
	return snappedi(roundi((500 + step * 55 + maxi(0, piece_count - 5) * 35) * 1.75), 50)


static func ability_budget(step: int, piece_count: int, is_miniboss: bool, is_boss: bool) -> int:
	var budget := 0
	if is_boss:
		budget = 9
	elif step == 1:
		budget = 0
	elif step == 2:
		budget = 1
	elif step == 3:
		budget = 2
	elif step <= 5:
		budget = 3 if is_miniboss else 2
	elif step <= 7:
		budget = 5 if is_miniboss else 4
	elif step <= 9:
		budget = 5
	else:
		budget = 7
	if is_miniboss and step > 5:
		budget = maxi(budget, 5)
	return clampi(budget, 0, piece_count)


static func pick_strategy(step: int, is_miniboss: bool, is_boss: bool, rng: RandomNumberGenerator,
		exclude_ids: Array[String] = []) -> Dictionary:
	if is_boss:
		return BOSS_STRATEGIES[rng.randi_range(0, BOSS_STRATEGIES.size() - 1)]
	var effective_step := clampi(step + (1 if is_miniboss else 0), 1, 11)
	var pool: Array[Dictionary] = []
	for entry in STRATEGIES:
		if effective_step >= entry.min_step and effective_step <= entry.max_step and entry.id not in exclude_ids:
			pool.append(entry)
	if pool.is_empty():
		for entry in STRATEGIES:
			if effective_step >= entry.min_step and effective_step <= entry.max_step:
				pool.append(entry)
	if pool.is_empty():
		pool = STRATEGIES.duplicate()
	return pool[rng.randi_range(0, pool.size() - 1)]


static func build_enemy_icons(strategy: Dictionary, step: int, is_miniboss: bool, is_boss: bool) -> Array[Checker.Icon]:
	var positions: Array = strategy.positions
	var icons: Array[Checker.Icon] = []
	icons.resize(positions.size())
	icons.fill(Checker.Icon.NONE)
	var roles: Array = strategy.roles
	var budget := mini(ability_budget(step, positions.size(), is_miniboss, is_boss), roles.size())
	for i in budget:
		var pair: Array = roles[i]
		var slot: int = pair[0]
		if slot >= 0 and slot < icons.size():
			icons[slot] = pair[1]
	return icons
