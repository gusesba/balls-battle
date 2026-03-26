class_name GameState
extends RefCounted

const GameData = preload("res://scripts/game_data.gd")

var run_seed := 1
var rng := RandomNumberGenerator.new()

var round_number := 1
var trophies := 0
var lives := GameData.STARTING_LIVES
var gold := GameData.ROUND_GOLD
var player_xp := 0
var player_level := 1
var next_uid := 1
var current_phase := GameData.PHASE_MANAGEMENT
var last_message := ""
var last_result := "Nenhum combate ainda."

var board_slots := []
var bench_slots := []
var fighters := {}
var fighter_shop_offers := []
var item_shop_offers := []

func _init(seed_value: int = 1) -> void:
	run_seed = max(seed_value, 1)
	rng.seed = run_seed
	start_new_run()

func start_new_run() -> void:
	rng.seed = run_seed
	round_number = 1
	trophies = 0
	lives = GameData.STARTING_LIVES
	gold = GameData.ROUND_GOLD
	player_xp = 0
	player_level = 1
	next_uid = 1
	current_phase = GameData.PHASE_MANAGEMENT
	last_message = "Arraste unidades entre os slots para posicionar e combinar iguais."
	last_result = "Nenhum combate ainda."
	fighters.clear()
	board_slots = _make_empty_slots(GameData.MAX_BOARD_SIZE)
	bench_slots = _make_empty_slots(GameData.MAX_BENCH_SIZE)
	_refresh_shop_offers()

func get_team_size() -> int:
	return GameData.team_size_for_level(player_level)

func has_fighter(uid: int) -> bool:
	return fighters.has(uid)

func get_fighter(uid: int) -> Dictionary:
	return fighters.get(uid, {})

func buy_fighter(index: int) -> bool:
	if current_phase != GameData.PHASE_MANAGEMENT:
		last_message = "A loja so pode ser usada na fase de gerenciamento."
		return false
	if index < 0 or index >= fighter_shop_offers.size():
		return false
	var offer_id = fighter_shop_offers[index]
	if offer_id == null:
		last_message = "Essa oferta ja foi usada."
		return false
	if gold < GameData.BUY_FIGHTER_COST:
		last_message = "Ouro insuficiente para comprar lutador."
		return false
	var free_slot = _find_first_open_slot()
	if free_slot.is_empty():
		last_message = "Equipe e banco lotados."
		return false
	gold -= GameData.BUY_FIGHTER_COST
	var fighter = _create_fighter(offer_id)
	fighters[fighter["uid"]] = fighter
	_assign_unit_to_slot(fighter["uid"], free_slot["zone"], int(free_slot["index"]))
	fighter_shop_offers[index] = _random_fighter_offer()
	last_message = "%s recrutado." % fighter["display_name"]
	return true

func buy_item(index: int, target_uid: int) -> bool:
	if current_phase != GameData.PHASE_MANAGEMENT:
		last_message = "Itens so podem ser usados antes do combate."
		return false
	if not fighters.has(target_uid):
		last_message = "Selecione um lutador para receber o item."
		return false
	if index < 0 or index >= item_shop_offers.size():
		return false
	var item_id = item_shop_offers[index]
	if item_id == null:
		last_message = "Esse item ja foi usado."
		return false
	if gold < GameData.BUY_ITEM_COST:
		last_message = "Ouro insuficiente para comprar item."
		return false
	var item_def = GameData.get_item_def(item_id)
	var fighter = fighters[target_uid]
	fighter["temporary_max_hp_bonus"] += float(item_def.get("temporary_max_hp", 0.0))
	fighter["temporary_damage_bonus"] += float(item_def.get("temporary_damage", 0.0))
	fighter["permanent_max_hp_bonus"] += float(item_def.get("permanent_max_hp", 0.0))
	gold -= GameData.BUY_ITEM_COST
	item_shop_offers[index] = _random_item_offer()
	last_message = "%s recebeu %s." % [fighter["display_name"], item_def.get("name", item_id)]
	return true

func buy_xp() -> bool:
	if current_phase != GameData.PHASE_MANAGEMENT:
		last_message = "XP so pode ser comprado fora do combate."
		return false
	if gold < GameData.BUY_XP_COST:
		last_message = "Ouro insuficiente para comprar XP."
		return false
	gold -= GameData.BUY_XP_COST
	player_xp += 1
	var old_level = player_level
	player_level = GameData.resolve_player_level(player_xp)
	if player_level > old_level:
		last_message = "Level up: agora voce pode usar %d lutadores." % get_team_size()
	else:
		last_message = "+1 XP comprado."
	return true

func reroll_shop() -> bool:
	if current_phase != GameData.PHASE_MANAGEMENT:
		last_message = "A loja nao pode ser atualizada durante o combate."
		return false
	if gold < GameData.REROLL_COST:
		last_message = "Ouro insuficiente para reroll."
		return false
	gold -= GameData.REROLL_COST
	_refresh_shop_offers()
	last_message = "Loja atualizada."
	return true

func move_unit(from_zone: String, from_index: int, to_zone: String, to_index: int) -> bool:
	if current_phase != GameData.PHASE_MANAGEMENT:
		last_message = "Reposicionamento so vale antes do combate."
		return false
	if not _slot_exists(from_zone, from_index) or not _slot_exists(to_zone, to_index):
		return false
	if not _slot_unlocked(to_zone, to_index):
		last_message = "Esse slot ainda esta bloqueado pelo seu nivel."
		return false
	var source_slots = _get_slots_for_zone(from_zone)
	var target_slots = _get_slots_for_zone(to_zone)
	var source_uid = source_slots[from_index]
	if source_uid == null:
		return false
	var target_uid = target_slots[to_index]
	if from_zone == to_zone and from_index == to_index:
		last_message = "Selecione um novo destino para mover."
		return false
	if target_uid == null:
		target_slots[to_index] = source_uid
		source_slots[from_index] = null
		last_message = "Lutador reposicionado."
		return true
	if _can_merge(source_uid, target_uid):
		_merge_into(target_uid, source_uid)
		source_slots[from_index] = null
		last_message = "Unidades combinadas."
		return true
	target_slots[to_index] = source_uid
	source_slots[from_index] = target_uid
	last_message = "Slots trocados."
	return true

func begin_combat() -> Dictionary:
	if current_phase != GameData.PHASE_MANAGEMENT:
		last_message = "Combate ja esta em andamento."
		return {}
	var player_team = _build_player_team_for_combat()
	if player_team.is_empty():
		last_message = "Posicione pelo menos um lutador nos slots ativos."
		return {}
	current_phase = GameData.PHASE_COMBAT
	last_message = "Combate iniciado. Aguarde 3 segundos de congelamento."
	return {
		"round_number": round_number,
		"seed": int(run_seed + round_number * 509 + trophies * 31 + lives * 17),
		"player_team": player_team,
		"enemy_team": _build_ghost_team(),
	}

func resolve_combat_result(result: String, summary: String) -> void:
	last_result = summary
	_consume_temporary_buffs()
	if result == "player":
		trophies += 1
		last_message = "Vitoria. Trofeus: %d/%d." % [trophies, GameData.WIN_TROPHIES]
	elif result == "ghost":
		lives -= 1
		last_message = "Derrota. Vidas restantes: %d." % lives
	else:
		last_message = "Empate. Nenhum trofeu ou vida alterado."
	if trophies >= GameData.WIN_TROPHIES:
		current_phase = GameData.PHASE_GAME_OVER
		last_message = "Voce venceu a temporada com 10 trofeus."
		return
	if lives <= 0:
		current_phase = GameData.PHASE_GAME_OVER
		last_message = "Suas 5 vidas acabaram. Fim de jogo."
		return
	round_number += 1
	gold += GameData.ROUND_GOLD
	var old_level = player_level
	player_xp += 1
	player_level = GameData.resolve_player_level(player_xp)
	if player_level > old_level:
		last_message += " Novo slot desbloqueado."
	current_phase = GameData.PHASE_MANAGEMENT
	_refresh_shop_offers()

func get_management_view_state(selected_uid: int = -1) -> Dictionary:
	return {
		"round_number": round_number,
		"team_size": get_team_size(),
		"board_slots": _serialize_slots(board_slots, true, selected_uid),
		"bench_slots": _serialize_slots(bench_slots, false, selected_uid),
	}

func describe_fighter(uid: int) -> String:
	if not fighters.has(uid):
		return "Selecione um lutador para ver detalhes e aplicar consumiveis."
	var fighter = fighters[uid]
	var fighter_def = GameData.get_fighter_def(fighter["class_id"])
	var lines := []
	lines.append("%s  Lv.%d" % [fighter_def.get("name", fighter["class_id"]), int(fighter["level"])])
	lines.append("Merge XP: %d / 3" % int(fighter["merge_xp"]))
	lines.append("HP permanente: +%d" % int(fighter["permanent_max_hp_bonus"]))
	lines.append("Buff proximo combate: +%d HP, +%d dano" % [int(fighter["temporary_max_hp_bonus"]), int(fighter["temporary_damage_bonus"])])
	lines.append("Classe: %s" % fighter["class_id"].capitalize())
	return "\n".join(lines)

func _build_player_team_for_combat() -> Array:
	var active_ids := []
	for index in range(get_team_size()):
		var uid = board_slots[index]
		if uid != null and fighters.has(uid):
			active_ids.append(uid)
	if active_ids.is_empty():
		return []
	var has_synergy = _has_weapon_master(active_ids)
	var team := []
	for uid in active_ids:
		var fighter = fighters[uid]
		team.append(_compose_combat_unit(fighter, "player", has_synergy, 0.0, 0.0))
	return team

func _build_ghost_team() -> Array:
	var ghost_rng := RandomNumberGenerator.new()
	ghost_rng.seed = int(run_seed * 41 + round_number * 971 + trophies * 13)
	var ghost_xp: int = mini(7, maxi(round_number - 1, 0) + int(round_number / 3))
	var ghost_level := GameData.resolve_player_level(ghost_xp)
	var team_size := GameData.team_size_for_level(ghost_level)
	var class_ids = GameData.get_fighter_ids()
	var picks := []
	for index in range(team_size):
		picks.append(class_ids[ghost_rng.randi_range(0, class_ids.size() - 1)])
	var melee_found := {}
	for class_id in picks:
		if GameData.is_melee(class_id):
			melee_found[class_id] = true
	var has_synergy = melee_found.size() >= 2
	var hp_bonus := float(max(round_number - 1, 0) * 3)
	var damage_bonus := float(max(round_number - 1, 0)) * 0.12
	var team := []
	for index in range(picks.size()):
		var class_id = picks[index]
		var level := 1
		var level_two_chance: float = clampf(float(round_number - 2) * 0.12, 0.0, 0.7)
		if ghost_rng.randf() < level_two_chance:
			level = 2
		var fighter := {
			"uid": -1000 - index,
			"class_id": class_id,
			"display_name": GameData.get_fighter_def(class_id).get("name", class_id),
			"level": level,
			"merge_xp": 0,
			"permanent_max_hp_bonus": 0.0,
			"temporary_max_hp_bonus": 0.0,
			"temporary_damage_bonus": 0.0,
		}
		team.append(_compose_combat_unit(fighter, "ghost", has_synergy, hp_bonus, damage_bonus))
	return team

func _compose_combat_unit(fighter: Dictionary, team: String, has_synergy: bool, bonus_hp: float, bonus_damage: float) -> Dictionary:
	var fighter_def = GameData.get_fighter_def(fighter["class_id"])
	var level = int(fighter["level"])
	var shield_growth = fighter_def.get("shield_growth_pct", {})
	var shield_cap = fighter_def.get("shield_growth_cap", {})
	var runner_keep = fighter_def.get("runner_speed_keep", {})
	var runner_growth = fighter_def.get("runner_speed_growth", {})
	var sword_growth = fighter_def.get("on_hit_damage_gain", {})
	var damage_scale := 1.0
	if has_synergy:
		damage_scale = 1.2
	var max_health := GameData.BASE_HEALTH + float(fighter.get("permanent_max_hp_bonus", 0.0)) + float(fighter.get("temporary_max_hp_bonus", 0.0)) + bonus_hp
	var base_damage := (GameData.BASE_DAMAGE + float(fighter.get("temporary_damage_bonus", 0.0)) + bonus_damage) * damage_scale
	return {
		"uid": int(fighter["uid"]),
		"display_name": fighter_def.get("name", fighter["class_id"]),
		"short_name": fighter_def.get("short", fighter["class_id"]),
		"team": team,
		"class_id": fighter["class_id"],
		"level": level,
		"max_health": max_health,
		"health": max_health,
		"base_damage": base_damage,
		"weapon_damage": float(fighter_def.get("damage_by_level", {}).get(level, 1.0)),
		"radius": float(fighter_def.get("radius", 18.0)),
		"orbit_distance": float(fighter_def.get("orbit_distance", 0.0)),
		"weapon_radius": float(fighter_def.get("weapon_radius", 0.0)),
		"base_weapon_radius": float(fighter_def.get("weapon_radius", 0.0)),
		"base_rotation_speed": float(fighter_def.get("base_rotation_speed", 1.0)),
		"rotation_speed": float(fighter_def.get("base_rotation_speed", 1.0)),
		"max_speed": float(fighter_def.get("max_speed", 120.0)),
		"base_max_speed": float(fighter_def.get("max_speed", 120.0)),
		"bonus_damage": 0.0,
		"projectiles_per_shot": 1,
		"projectile_wall_bounces": 1,
		"fire_interval": float(fighter_def.get("fire_interval", 3.0)),
		"projectile_speed": float(fighter_def.get("projectile_speed", 0.0)),
		"projectile_radius": float(fighter_def.get("projectile_radius", 0.0)),
		"dagger_rotation_gain": float(fighter_def.get("dagger_rotation_gain", 1.0)),
		"max_rotation_multiplier": float(fighter_def.get("max_rotation_multiplier", 1.0)),
		"shield_growth_pct": float(shield_growth.get(level, 0.0)),
		"shield_growth_cap": float(shield_cap.get(level, 1.0)),
		"runner_speed_keep": float(runner_keep.get(level, 1.0)),
		"runner_speed_growth": float(runner_growth.get(level, 1.0)),
		"runner_speed_cap_multiplier": float(fighter_def.get("runner_speed_cap_multiplier", 1.0)),
		"on_hit_damage_gain": float(sword_growth.get(level, 0.0)),
		"weapon_master": has_synergy,
	}

func _serialize_slots(slots: Array, is_board: bool, selected_uid: int) -> Array:
	var payload := []
	for index in range(slots.size()):
		var uid = slots[index]
		var unlocked = true
		if is_board:
			unlocked = index < get_team_size()
		var entry := {
			"index": index,
			"unlocked": unlocked,
			"fighter": null,
		}
		if uid != null and fighters.has(uid):
			var fighter = fighters[uid]
			var fighter_def = GameData.get_fighter_def(fighter["class_id"])
			entry["fighter"] = {
				"uid": uid,
				"class_id": fighter["class_id"],
				"display_name": fighter_def.get("name", fighter["class_id"]),
				"short_name": fighter_def.get("short", fighter["class_id"]),
				"level": fighter["level"],
				"merge_xp": fighter["merge_xp"],
				"selected": uid == selected_uid,
				"temporary_max_hp_bonus": fighter["temporary_max_hp_bonus"],
				"temporary_damage_bonus": fighter["temporary_damage_bonus"],
			}
		payload.append(entry)
	return payload

func _create_fighter(class_id: String) -> Dictionary:
	var uid = next_uid
	next_uid += 1
	var fighter_def = GameData.get_fighter_def(class_id)
	return {
		"uid": uid,
		"class_id": class_id,
		"display_name": fighter_def.get("name", class_id),
		"level": 1,
		"merge_xp": 0,
		"permanent_max_hp_bonus": 0.0,
		"temporary_max_hp_bonus": 0.0,
		"temporary_damage_bonus": 0.0,
	}

func _refresh_shop_offers() -> void:
	fighter_shop_offers.clear()
	item_shop_offers.clear()
	for index in range(5):
		fighter_shop_offers.append(_random_fighter_offer())
	for index in range(2):
		item_shop_offers.append(_random_item_offer())

func _random_fighter_offer() -> String:
	var ids = GameData.get_fighter_ids()
	return ids[rng.randi_range(0, ids.size() - 1)]

func _random_item_offer() -> String:
	var ids = GameData.get_item_ids()
	return ids[rng.randi_range(0, ids.size() - 1)]

func _make_empty_slots(size: int) -> Array:
	var result := []
	for index in range(size):
		result.append(null)
	return result

func _find_first_open_slot() -> Dictionary:
	for index in range(get_team_size()):
		if board_slots[index] == null:
			return {"zone": "board", "index": index}
	for index in range(bench_slots.size()):
		if bench_slots[index] == null:
			return {"zone": "bench", "index": index}
	return {}

func _assign_unit_to_slot(uid: int, zone: String, index: int) -> void:
	_remove_unit_from_slots(uid)
	var slots = _get_slots_for_zone(zone)
	slots[index] = uid

func _remove_unit_from_slots(uid: int) -> void:
	for index in range(board_slots.size()):
		if board_slots[index] == uid:
			board_slots[index] = null
	for index in range(bench_slots.size()):
		if bench_slots[index] == uid:
			bench_slots[index] = null

func _get_slots_for_zone(zone: String) -> Array:
	if zone == "board":
		return board_slots
	return bench_slots

func _slot_exists(zone: String, index: int) -> bool:
	if zone == "board":
		return index >= 0 and index < board_slots.size()
	if zone == "bench":
		return index >= 0 and index < bench_slots.size()
	return false

func _slot_unlocked(zone: String, index: int) -> bool:
	if zone == "board":
		return index < get_team_size()
	return true

func _can_merge(source_uid: int, target_uid: int) -> bool:
	if not fighters.has(source_uid) or not fighters.has(target_uid):
		return false
	var source = fighters[source_uid]
	var target = fighters[target_uid]
	return source["class_id"] == target["class_id"] and int(source["level"]) == int(target["level"])

func _merge_into(target_uid: int, source_uid: int) -> void:
	var target = fighters[target_uid]
	target["merge_xp"] += 1
	target["temporary_max_hp_bonus"] = max(float(target["temporary_max_hp_bonus"]), float(fighters[source_uid]["temporary_max_hp_bonus"]))
	target["temporary_damage_bonus"] = max(float(target["temporary_damage_bonus"]), float(fighters[source_uid]["temporary_damage_bonus"]))
	target["permanent_max_hp_bonus"] += float(fighters[source_uid]["permanent_max_hp_bonus"])
	if int(target["level"]) < 2 and int(target["merge_xp"]) >= 3:
		target["level"] = 2
		target["merge_xp"] = 0
	fighters.erase(source_uid)

func _has_weapon_master(active_ids: Array) -> bool:
	var found := {}
	for uid in active_ids:
		if not fighters.has(uid):
			continue
		var class_id = fighters[uid]["class_id"]
		if GameData.is_melee(class_id):
			found[class_id] = true
	return found.size() >= 2

func _consume_temporary_buffs() -> void:
	for uid in fighters.keys():
		var fighter = fighters[uid]
		fighter["temporary_max_hp_bonus"] = 0.0
		fighter["temporary_damage_bonus"] = 0.0
