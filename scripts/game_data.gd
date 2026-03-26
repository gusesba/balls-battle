class_name GameData
extends RefCounted

const PHASE_MANAGEMENT := "management"
const PHASE_COMBAT := "combat"
const PHASE_GAME_OVER := "game_over"

const STARTING_LIVES := 5
const WIN_TROPHIES := 10
const ROUND_GOLD := 10

const BASE_HEALTH := 50.0
const BASE_DAMAGE := 1.0

const MAX_BOARD_SIZE := 5
const MAX_BENCH_SIZE := 8

const BUY_FIGHTER_COST := 3
const BUY_ITEM_COST := 2
const BUY_XP_COST := 3
const REROLL_COST := 1

const LEVEL_ORDER := [1, 2, 3, 4, 5]
const PLAYER_LEVEL_THRESHOLDS := {
	1: 0,
	2: 2,
	3: 3,
	4: 5,
	5: 7,
}
const TEAM_SLOTS_BY_LEVEL := {
	1: 2,
	2: 3,
	3: 4,
	4: 5,
	5: 5,
}

const FIGHTER_DEFS := {
	"sword": {
		"name": "Sword",
		"short": "SW",
		"color": Color("f7d64d"),
		"accent": Color("5a1d12"),
		"melee": true,
		"damage_by_level": {1: 1.0, 2: 2.0},
		"on_hit_damage_gain": {1: 1.0, 2: 2.0},
		"orbit_distance": 32.0,
		"weapon_radius": 10.0,
		"base_rotation_speed": 2.7,
		"max_speed": 150.0,
		"radius": 18.0,
	},
	"dagger": {
		"name": "Dagger",
		"short": "DG",
		"color": Color("ff8b7a"),
		"accent": Color("5a2020"),
		"melee": true,
		"damage_by_level": {1: 1.0, 2: 2.0},
		"dagger_rotation_gain": 1.2,
		"max_rotation_multiplier": 4.0,
		"orbit_distance": 26.0,
		"weapon_radius": 8.0,
		"base_rotation_speed": 3.5,
		"max_speed": 160.0,
		"radius": 17.0,
	},
	"bow": {
		"name": "Bow",
		"short": "BW",
		"color": Color("f4a241"),
		"accent": Color("5a2c15"),
		"melee": false,
		"damage_by_level": {1: 1.0, 2: 2.0},
		"fire_interval": 3.0,
		"projectile_speed": 340.0,
		"projectile_radius": 5.0,
		"orbit_distance": 20.0,
		"weapon_radius": 7.0,
		"base_rotation_speed": 1.6,
		"max_speed": 138.0,
		"radius": 18.0,
	},
	"shield": {
		"name": "Shield",
		"short": "SH",
		"color": Color("7bc6ff"),
		"accent": Color("173a5b"),
		"melee": true,
		"damage_by_level": {1: 1.0, 2: 1.5},
		"shield_growth_pct": {1: 0.02, 2: 0.04},
		"shield_growth_cap": {1: 2.0, 2: 3.0},
		"orbit_distance": 22.0,
		"weapon_radius": 12.0,
		"base_rotation_speed": 2.2,
		"max_speed": 122.0,
		"radius": 19.0,
	},
	"runner": {
		"name": "Runner",
		"short": "RN",
		"color": Color("9df266"),
		"accent": Color("234918"),
		"melee": false,
		"damage_by_level": {1: 0.0, 2: 0.0},
		"runner_speed_keep": {1: 0.25, 2: 0.5},
		"runner_speed_growth": {1: 1.1, 2: 1.2},
		"runner_speed_cap_multiplier": 3.2,
		"orbit_distance": 0.0,
		"weapon_radius": 0.0,
		"base_rotation_speed": 1.4,
		"max_speed": 180.0,
		"radius": 17.0,
	},
}

const ITEM_DEFS := {
	"apple": {
		"name": "Apple",
		"description": "+20 HP no proximo combate",
		"temporary_max_hp": 20.0,
		"temporary_damage": 0.0,
		"permanent_max_hp": 0.0,
	},
	"training_sword": {
		"name": "Training Sword",
		"description": "+1 dano no proximo combate",
		"temporary_max_hp": 0.0,
		"temporary_damage": 1.0,
		"permanent_max_hp": 0.0,
	},
	"heart": {
		"name": "Heart",
		"description": "+5 HP maximo permanente",
		"temporary_max_hp": 0.0,
		"temporary_damage": 0.0,
		"permanent_max_hp": 5.0,
	},
}

const MELEE_CLASSES := ["sword", "dagger", "shield"]

static func resolve_player_level(total_xp: int) -> int:
	var resolved_level := 1
	for level in LEVEL_ORDER:
		if total_xp >= int(PLAYER_LEVEL_THRESHOLDS[level]):
			resolved_level = level
	return resolved_level

static func team_size_for_level(level: int) -> int:
	return int(TEAM_SLOTS_BY_LEVEL.get(level, TEAM_SLOTS_BY_LEVEL[5]))

static func next_level_threshold(level: int) -> int:
	if level >= 5:
		return -1
	return int(PLAYER_LEVEL_THRESHOLDS[level + 1])

static func xp_to_next_level(total_xp: int, level: int) -> int:
	var threshold := next_level_threshold(level)
	if threshold == -1:
		return 0
	return max(0, threshold - total_xp)

static func get_fighter_ids() -> Array:
	return FIGHTER_DEFS.keys()

static func get_item_ids() -> Array:
	return ITEM_DEFS.keys()

static func get_fighter_def(class_id: String) -> Dictionary:
	return FIGHTER_DEFS.get(class_id, {})

static func get_item_def(item_id: String) -> Dictionary:
	return ITEM_DEFS.get(item_id, {})

static func is_melee(class_id: String) -> bool:
	return class_id in MELEE_CLASSES
