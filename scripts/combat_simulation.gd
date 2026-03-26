class_name CombatSimulation
extends RefCounted

const GameData = preload("res://scripts/game_data.gd")

const FIXED_DT := 1.0 / 60.0
const BASE_ARENA_SIZE := 620.0
const FREEZE_TIME := 3.0
const HARD_TIMEOUT := 60.0
const FINAL_TIMEOUT := 90.0
const SHRINK_RATE := 38.0
const MIN_ARENA_SIZE := 260.0

var rng := RandomNumberGenerator.new()
var round_number := 1
var freeze_remaining := FREEZE_TIME
var combat_elapsed := 0.0
var accumulator := 0.0
var launched := false
var current_arena_size := BASE_ARENA_SIZE

var fighters := []
var projectiles := []
var finished := false
var winner := "draw"
var summary := ""
var event_log := []

func _init(payload: Dictionary) -> void:
	round_number = int(payload.get("round_number", 1))
	rng.seed = max(int(payload.get("seed", 1)), 1)
	_spawn_team(payload.get("player_team", []), "player")
	_spawn_team(payload.get("enemy_team", []), "ghost")
	_append_event("Round %d iniciou." % round_number)

func step(delta: float) -> void:
	if finished:
		return
	accumulator += delta
	while accumulator >= FIXED_DT:
		accumulator -= FIXED_DT
		_fixed_step(FIXED_DT)
		if finished:
			break

func get_render_state() -> Dictionary:
	var fighter_draw := []
	for fighter in fighters:
		fighter_draw.append({
			"uid": fighter["uid"],
			"team": fighter["team"],
			"class_id": fighter["class_id"],
			"short_name": fighter["short_name"],
			"display_name": fighter["display_name"],
			"position": fighter["position"],
			"radius": fighter["radius"],
			"health": fighter["health"],
			"max_health": fighter["max_health"],
			"alive": fighter["alive"],
			"weapon_position": _visual_weapon_position(fighter),
			"weapon_radius": fighter["weapon_radius"],
		})
	var projectile_draw := []
	for projectile in projectiles:
		if projectile["alive"]:
			projectile_draw.append({
				"team": projectile["team"],
				"position": projectile["position"],
				"radius": projectile["radius"],
			})
	return {
		"base_size": BASE_ARENA_SIZE,
		"arena_rect": _arena_rect(),
		"freeze_remaining": freeze_remaining,
		"combat_elapsed": combat_elapsed,
		"fighters": fighter_draw,
		"projectiles": projectile_draw,
		"event_log": event_log.duplicate(),
		"round_number": round_number,
	}

func _fixed_step(dt: float) -> void:
	if freeze_remaining > 0.0:
		freeze_remaining = max(0.0, freeze_remaining - dt)
		if freeze_remaining == 0.0 and not launched:
			_launch_fighters()
		return
	combat_elapsed += dt
	if combat_elapsed >= HARD_TIMEOUT:
		current_arena_size = max(MIN_ARENA_SIZE, current_arena_size - SHRINK_RATE * dt)
	_update_fighters(dt)
	_resolve_fighter_collisions()
	_resolve_weapon_vs_weapon()
	_resolve_melee_hits()
	_update_projectiles(dt)
	_cleanup_projectiles()
	_check_end_state()

func _spawn_team(team_units: Array, team_name: String) -> void:
	var side_x := 118.0
	var base_angle := 0.0
	if team_name == "ghost":
		side_x = BASE_ARENA_SIZE - 118.0
		base_angle = PI
	var spacing := BASE_ARENA_SIZE / float(team_units.size() + 1)
	for index in range(team_units.size()):
		var unit = team_units[index].duplicate(true)
		unit["position"] = Vector2(side_x, spacing * float(index + 1))
		unit["velocity"] = Vector2.ZERO
		unit["pending_velocity"] = _roll_launch_velocity(base_angle, float(unit["max_speed"]))
		unit["angle"] = rng.randf_range(0.0, TAU)
		var spin_dir := 1.0
		if rng.randf() < 0.5:
			spin_dir = -1.0
		unit["rotation_speed"] = float(unit["rotation_speed"]) * spin_dir
		unit["weapon_size_multiplier"] = 1.0
		unit["fire_cooldown"] = float(unit["fire_interval"])
		unit["alive"] = true
		unit["weapon_hit_until"] = {}
		unit["body_hit_until"] = {}
		fighters.append(unit)

func _roll_launch_velocity(base_angle: float, max_speed: float) -> Vector2:
	var angle := base_angle + rng.randf_range(-0.65, 0.65)
	var launch_speed := rng.randf_range(max_speed * 0.55, max_speed * 0.82)
	return Vector2.RIGHT.rotated(angle) * launch_speed

func _launch_fighters() -> void:
	launched = true
	for fighter in fighters:
		fighter["velocity"] = fighter["pending_velocity"]
	_append_event("Combate liberado.")

func _update_fighters(dt: float) -> void:
	for fighter in fighters:
		if not fighter["alive"]:
			continue
		fighter["angle"] = wrapf(float(fighter["angle"]) + float(fighter["rotation_speed"]) * dt, 0.0, TAU)
		var velocity: Vector2 = fighter["velocity"]
		var max_speed := float(fighter["max_speed"])
		if velocity.length() > max_speed:
			velocity = velocity.normalized() * max_speed
		fighter["velocity"] = velocity
		fighter["position"] += velocity * dt
		_bounce_entity(fighter)
		if fighter["class_id"] == "bow":
			fighter["fire_cooldown"] -= dt
			if float(fighter["fire_cooldown"]) <= 0.0:
				_spawn_bow_projectiles(fighter)
				fighter["fire_cooldown"] += float(fighter["fire_interval"])

func _resolve_fighter_collisions() -> void:
	for i in range(fighters.size()):
		var fighter_a = fighters[i]
		if not fighter_a["alive"]:
			continue
		for j in range(i + 1, fighters.size()):
			var fighter_b = fighters[j]
			if not fighter_b["alive"]:
				continue
			var delta: Vector2 = fighter_b["position"] - fighter_a["position"]
			var distance := delta.length()
			var min_distance := float(fighter_a["radius"]) + float(fighter_b["radius"])
			if distance == 0.0:
				delta = Vector2.RIGHT
				distance = 0.001
			if distance > min_distance:
				continue
			var normal := delta / distance
			var overlap := min_distance - distance
			fighter_a["position"] -= normal * overlap * 0.5
			fighter_b["position"] += normal * overlap * 0.5
			var a_velocity: Vector2 = fighter_a["velocity"]
			var b_velocity: Vector2 = fighter_b["velocity"]
			var a_normal := normal * a_velocity.dot(normal)
			var b_normal := normal * b_velocity.dot(normal)
			fighter_a["velocity"] = a_velocity - a_normal + b_normal
			fighter_b["velocity"] = b_velocity - b_normal + a_normal
			_bounce_entity(fighter_a)
			_bounce_entity(fighter_b)
			if fighter_a["team"] != fighter_b["team"]:
				if fighter_a["class_id"] == "runner":
					_apply_runner_hit(fighter_a, fighter_b)
				if fighter_b["class_id"] == "runner":
					_apply_runner_hit(fighter_b, fighter_a)

func _resolve_weapon_vs_weapon() -> void:
	for i in range(fighters.size()):
		var fighter_a = fighters[i]
		if not _has_melee_hitbox(fighter_a):
			continue
		var hitbox_a = _melee_hitbox(fighter_a)
		for j in range(i + 1, fighters.size()):
			var fighter_b = fighters[j]
			if not _has_melee_hitbox(fighter_b):
				continue
			if fighter_a["team"] == fighter_b["team"]:
				continue
			var hitbox_b = _melee_hitbox(fighter_b)
			if hitbox_a["position"].distance_to(hitbox_b["position"]) > float(hitbox_a["radius"]) + float(hitbox_b["radius"]):
				continue
			fighter_a["rotation_speed"] = -float(fighter_a["rotation_speed"])
			fighter_b["rotation_speed"] = -float(fighter_b["rotation_speed"])
			var normal: Vector2 = hitbox_b["position"] - hitbox_a["position"]
			if normal == Vector2.ZERO:
				normal = Vector2.RIGHT
			else:
				normal = normal.normalized()
			fighter_a["velocity"] -= normal * 18.0
			fighter_b["velocity"] += normal * 18.0

func _resolve_melee_hits() -> void:
	for attacker in fighters:
		if not _has_melee_hitbox(attacker):
			continue
		var hitbox = _melee_hitbox(attacker)
		for defender in fighters:
			if not defender["alive"] or attacker["team"] == defender["team"]:
				continue
			if hitbox["position"].distance_to(defender["position"]) > float(hitbox["radius"]) + float(defender["radius"]):
				continue
			if not _attack_ready(attacker, "weapon_hit_until", int(defender["uid"]), 0.42):
				continue
			var damage := float(attacker["base_damage"]) + float(attacker["weapon_damage"]) + float(attacker["bonus_damage"])
			var landed := _apply_damage_from_source(attacker, defender, damage, "melee")
			if landed:
				_apply_on_hit_effect(attacker)

func _spawn_bow_projectiles(archer: Dictionary) -> void:
	var projectile_count := mini(int(archer["projectiles_per_shot"]), 100)
	var spread: float = minf(0.9, 0.08 * float(projectile_count - 1))
	for index in range(projectile_count):
		var offset := 0.0
		if projectile_count > 1:
			offset = lerpf(-spread * 0.5, spread * 0.5, float(index) / float(projectile_count - 1))
		var direction := Vector2.RIGHT.rotated(float(archer["angle"]) + offset)
		var spawn_position: Vector2 = archer["position"] + direction * (float(archer["radius"]) + 8.0)
		projectiles.append({
			"alive": true,
			"team": archer["team"],
			"owner_uid": int(archer["uid"]),
			"position": spawn_position,
			"velocity": direction * float(archer["projectile_speed"]),
			"radius": float(archer["projectile_radius"]),
			"damage": float(archer["base_damage"]) + float(archer["weapon_damage"]),
			"remaining_wall_bounces": int(archer["projectile_wall_bounces"]),
		})

func _update_projectiles(dt: float) -> void:
	for projectile in projectiles:
		if not projectile["alive"]:
			continue
		projectile["position"] += projectile["velocity"] * dt
		if _bounce_projectile_from_walls(projectile):
			continue
		if _projectile_bounced_from_weapon(projectile):
			continue
		for defender in fighters:
			if not defender["alive"] or defender["team"] == projectile["team"]:
				continue
			if projectile["position"].distance_to(defender["position"]) > float(projectile["radius"]) + float(defender["radius"]):
				continue
			_damage_unit(defender, float(projectile["damage"]), "%s acertou a distancia." % defender["display_name"])
			_award_bow_hit(int(projectile["owner_uid"]))
			projectile["alive"] = false
			break

func _projectile_bounced_from_weapon(projectile: Dictionary) -> bool:
	for fighter in fighters:
		if not _has_melee_hitbox(fighter):
			continue
		if fighter["team"] == projectile["team"]:
			continue
		var hitbox = _melee_hitbox(fighter)
		if projectile["position"].distance_to(hitbox["position"]) > float(projectile["radius"]) + float(hitbox["radius"]):
			continue
		var normal: Vector2 = projectile["position"] - hitbox["position"]
		if normal == Vector2.ZERO:
			normal = Vector2.RIGHT
		else:
			normal = normal.normalized()
		projectile["velocity"] = projectile["velocity"].bounce(normal)
		projectile["position"] = hitbox["position"] + normal * (float(hitbox["radius"]) + float(projectile["radius"]) + 2.0)
		fighter["rotation_speed"] = -float(fighter["rotation_speed"])
		if fighter["class_id"] == "shield":
			projectile["team"] = fighter["team"]
			projectile["owner_uid"] = int(fighter["uid"])
		return true
	return false

func _reflect_projectile(projectile: Dictionary, defender: Dictionary) -> void:
	var normal: Vector2 = projectile["position"] - defender["position"]
	if normal == Vector2.ZERO:
		normal = Vector2.LEFT
	else:
		normal = normal.normalized()
	projectile["team"] = defender["team"]
	projectile["owner_uid"] = int(defender["uid"])
	projectile["velocity"] = projectile["velocity"].bounce(normal)
	projectile["position"] = defender["position"] + normal * (float(defender["radius"]) + float(projectile["radius"]) + 2.0)

func _apply_runner_hit(runner: Dictionary, defender: Dictionary) -> void:
	if not _attack_ready(runner, "body_hit_until", int(defender["uid"]), 0.5):
		return
	var velocity: Vector2 = runner["velocity"]
	var momentum_damage := maxf(1.0, velocity.length() / 90.0)
	if int(runner["level"]) >= 2:
		momentum_damage *= 1.25
	_apply_damage_from_source(runner, defender, momentum_damage, "runner")
	runner["velocity"] = velocity * float(runner["runner_speed_keep"])
	var cap_speed := float(runner["base_max_speed"]) * float(runner["runner_speed_cap_multiplier"])
	runner["max_speed"] = min(cap_speed, float(runner["max_speed"]) * float(runner["runner_speed_growth"]))

func _apply_damage_from_source(attacker: Dictionary, defender: Dictionary, amount: float, attack_kind: String) -> bool:
	if amount <= 0.0 or not attacker["alive"] or not defender["alive"]:
		return false
	_damage_unit(defender, amount, "%s sofreu impacto." % defender["display_name"])
	return true

func _apply_on_hit_effect(attacker: Dictionary) -> void:
	match attacker["class_id"]:
		"sword":
			attacker["bonus_damage"] += float(attacker["on_hit_damage_gain"])
		"dagger":
			var sign_value := 1.0
			if float(attacker["rotation_speed"]) < 0.0:
				sign_value = -1.0
			var next_speed := absf(float(attacker["rotation_speed"])) * float(attacker["dagger_rotation_gain"])
			var cap_speed := float(attacker["base_rotation_speed"]) * float(attacker["max_rotation_multiplier"])
			attacker["rotation_speed"] = sign_value * min(cap_speed, next_speed)
		"shield":
			var next_multiplier := float(attacker["weapon_size_multiplier"]) + float(attacker["shield_growth_pct"])
			attacker["weapon_size_multiplier"] = min(float(attacker["shield_growth_cap"]), next_multiplier)
			attacker["weapon_radius"] = float(attacker["base_weapon_radius"]) * float(attacker["weapon_size_multiplier"])

func _award_bow_hit(owner_uid: int) -> void:
	for fighter in fighters:
		if int(fighter["uid"]) == owner_uid and fighter["class_id"] == "bow":
			fighter["projectile_wall_bounces"] = int(fighter["projectile_wall_bounces"]) + 1
			return

func _damage_unit(unit: Dictionary, amount: float, message: String) -> void:
	if not unit["alive"]:
		return
	unit["health"] = max(0.0, float(unit["health"]) - amount)
	if float(unit["health"]) <= 0.0:
		unit["alive"] = false
		unit["velocity"] = Vector2.ZERO
		_append_event("%s caiu." % unit["display_name"])
	elif amount >= 4.0:
		_append_event(message)

func _attack_ready(attacker: Dictionary, map_name: String, target_uid: int, cooldown: float) -> bool:
	var history: Dictionary = attacker[map_name]
	if history.has(target_uid) and float(history[target_uid]) > combat_elapsed:
		return false
	history[target_uid] = combat_elapsed + cooldown
	return true

func _has_melee_hitbox(fighter: Dictionary) -> bool:
	return fighter["alive"] and GameData.is_melee(fighter["class_id"])

func _melee_hitbox(fighter: Dictionary) -> Dictionary:
	return {
		"position": _visual_weapon_position(fighter),
		"radius": float(fighter["weapon_radius"]),
	}

func _visual_weapon_position(fighter: Dictionary) -> Vector2:
	var orbit_distance := float(fighter["orbit_distance"])
	if orbit_distance <= 0.0:
		return fighter["position"]
	return fighter["position"] + Vector2.RIGHT.rotated(float(fighter["angle"])) * orbit_distance

func _bounce_projectile_from_walls(projectile: Dictionary) -> bool:
	var rect = _arena_rect()
	var position: Vector2 = projectile["position"]
	var velocity: Vector2 = projectile["velocity"]
	var radius := float(projectile["radius"])
	var bounced := false
	if position.x - radius < rect.position.x:
		position.x = rect.position.x + radius
		velocity.x = absf(velocity.x)
		bounced = true
	elif position.x + radius > rect.position.x + rect.size.x:
		position.x = rect.position.x + rect.size.x - radius
		velocity.x = -absf(velocity.x)
		bounced = true
	if position.y - radius < rect.position.y:
		position.y = rect.position.y + radius
		velocity.y = absf(velocity.y)
		bounced = true
	elif position.y + radius > rect.position.y + rect.size.y:
		position.y = rect.position.y + rect.size.y - radius
		velocity.y = -absf(velocity.y)
		bounced = true
	if not bounced:
		projectile["position"] = position
		projectile["velocity"] = velocity
		return false
	var remaining := int(projectile.get("remaining_wall_bounces", 0))
	if remaining <= 0:
		projectile["alive"] = false
		return true
	projectile["remaining_wall_bounces"] = remaining - 1
	projectile["position"] = position
	projectile["velocity"] = velocity
	return false

func _bounce_entity(entity: Dictionary) -> void:
	var rect = _arena_rect()
	var position: Vector2 = entity["position"]
	var velocity: Vector2 = entity["velocity"]
	var radius := float(entity["radius"])
	if position.x - radius < rect.position.x:
		position.x = rect.position.x + radius
		velocity.x = absf(velocity.x)
	elif position.x + radius > rect.position.x + rect.size.x:
		position.x = rect.position.x + rect.size.x - radius
		velocity.x = -absf(velocity.x)
	if position.y - radius < rect.position.y:
		position.y = rect.position.y + radius
		velocity.y = absf(velocity.y)
	elif position.y + radius > rect.position.y + rect.size.y:
		position.y = rect.position.y + rect.size.y - radius
		velocity.y = -absf(velocity.y)
	entity["position"] = position
	entity["velocity"] = velocity

func _arena_rect() -> Rect2:
	var offset := (BASE_ARENA_SIZE - current_arena_size) * 0.5
	return Rect2(Vector2(offset, offset), Vector2(current_arena_size, current_arena_size))

func _cleanup_projectiles() -> void:
	var alive_projectiles := []
	for projectile in projectiles:
		if projectile["alive"]:
			alive_projectiles.append(projectile)
	projectiles = alive_projectiles

func _check_end_state() -> void:
	var player_alive := _alive_count("player")
	var ghost_alive := _alive_count("ghost")
	if player_alive == 0 and ghost_alive == 0:
		_finish("draw", "Empate: as duas equipes foram eliminadas.")
		return
	if ghost_alive == 0:
		_finish("player", "Vitoria no round %d." % round_number)
		return
	if player_alive == 0:
		_finish("ghost", "Derrota no round %d." % round_number)
		return
	if combat_elapsed < FINAL_TIMEOUT:
		return
	var player_health := _health_sum("player")
	var ghost_health := _health_sum("ghost")
	if absf(player_health - ghost_health) < 1.0:
		_finish("draw", "Empate por resistencia apos arena encolhida.")
	elif player_health > ghost_health:
		_finish("player", "Vitoria por vida restante apos suddendeath.")
	else:
		_finish("ghost", "Derrota por vida restante apos suddendeath.")

func _alive_count(team_name: String) -> int:
	var total := 0
	for fighter in fighters:
		if fighter["alive"] and fighter["team"] == team_name:
			total += 1
	return total

func _health_sum(team_name: String) -> float:
	var total := 0.0
	for fighter in fighters:
		if fighter["alive"] and fighter["team"] == team_name:
			total += float(fighter["health"])
	return total

func _finish(result: String, text: String) -> void:
	finished = true
	winner = result
	summary = text
	_append_event(text)

func _append_event(text: String) -> void:
	event_log.append(text)
	while event_log.size() > 6:
		event_log.remove_at(0)
