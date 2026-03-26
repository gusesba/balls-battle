class_name ArenaView
extends Control

signal fighter_selected(uid)
signal move_requested(from_zone, from_index, to_zone, to_index)

const GameData = preload("res://scripts/game_data.gd")

const BACKGROUND_COLOR := Color("d777ad")
const PANEL_COLOR := Color("e48fc0")
const SURFACE_COLOR := Color("f09ac6")
const BORDER_COLOR := Color("351214")
const SOFT_COLOR := Color("f7d6e5")
const LOCKED_COLOR := Color("b86f96")
const ENEMY_COLOR := Color("f16f76")
const PLAYER_COLOR := Color("f4de49")
const BOARD_LAYOUT := [
	Vector2(0.20, 0.24),
	Vector2(0.50, 0.18),
	Vector2(0.80, 0.24),
	Vector2(0.34, 0.68),
	Vector2(0.66, 0.68),
]

var mode := GameData.PHASE_MANAGEMENT
var management_state := {}
var combat_state := {}
var selected_uid := -1
var drag_payload := {}
var drag_position := Vector2.ZERO
var press_position := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func set_management_state(state: Dictionary, current_selected_uid: int) -> void:
	mode = GameData.PHASE_MANAGEMENT
	management_state = state
	selected_uid = current_selected_uid
	queue_redraw()

func set_combat_state(state: Dictionary) -> void:
	mode = GameData.PHASE_COMBAT
	combat_state = state
	drag_payload = {}
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if mode != GameData.PHASE_MANAGEMENT:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var picked = _pick_fighter(event.position)
			if picked.is_empty():
				return
			drag_payload = picked
			press_position = event.position
			drag_position = event.position
			emit_signal("fighter_selected", int(picked["uid"]))
			queue_redraw()
		else:
			if drag_payload.is_empty():
				return
			var drop_slot = _pick_slot(event.position)
			var travel: float = event.position.distance_to(press_position)
			if drop_slot.is_empty():
				if travel < 10.0:
					emit_signal("fighter_selected", int(drag_payload["uid"]))
			else:
				if String(drop_slot["zone"]) == String(drag_payload["zone"]) and int(drop_slot["index"]) == int(drag_payload["index"]):
					emit_signal("fighter_selected", int(drag_payload["uid"]))
				else:
					emit_signal("move_requested", drag_payload["zone"], int(drag_payload["index"]), drop_slot["zone"], int(drop_slot["index"]))
			drag_payload = {}
			queue_redraw()
	elif event is InputEventMouseMotion:
		if drag_payload.is_empty():
			return
		drag_position = event.position
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND_COLOR, true)
	_draw_confetti()
	_draw_shell()
	if mode == GameData.PHASE_MANAGEMENT:
		_draw_management()
	else:
		_draw_combat()

func _draw_management() -> void:
	if management_state.is_empty():
		_draw_title("Prepare Squad", Vector2(size.x * 0.5, size.y * 0.5))
		return
	var arena = _board_rect()
	var bench = _bench_rect(arena)
	_draw_title("Prepare Squad", Vector2(size.x * 0.5, 36.0))
	_draw_arena_frame(arena)
	_draw_bench_frame(bench)
	var board_slots = management_state.get("board_slots", [])
	var board_centers = _board_slot_centers(arena)
	for index in range(board_centers.size()):
		var slot_data = board_slots[index]
		_draw_slot(board_centers[index], _board_slot_radius(arena), bool(slot_data.get("unlocked", true)))
		var fighter = slot_data.get("fighter")
		if fighter != null:
			var draw_center = board_centers[index]
			if _is_dragging_slot("board", index):
				draw_center = drag_position
			_draw_management_token(draw_center, fighter, bool(fighter.get("selected", false)), _board_token_scale(arena))
	var bench_slots = management_state.get("bench_slots", [])
	var bench_centers = _bench_slot_centers(bench)
	for index in range(bench_centers.size()):
		var slot_data = bench_slots[index]
		_draw_slot(bench_centers[index], _bench_slot_radius(bench), true)
		var fighter = slot_data.get("fighter")
		if fighter != null:
			var draw_center = bench_centers[index]
			if _is_dragging_slot("bench", index):
				draw_center = drag_position
			_draw_management_token(draw_center, fighter, bool(fighter.get("selected", false)), _bench_token_scale(bench))
	_draw_center_text("Drag to move  |  Drop on same class to merge", Vector2(size.x * 0.5, bench.position.y + bench.size.y + 32.0), 15, BORDER_COLOR)

func _draw_combat() -> void:
	if combat_state.is_empty():
		_draw_title("Player VS Ghost", Vector2(size.x * 0.5, size.y * 0.5))
		return
	var board = _board_rect()
	_draw_title("Player VS Ghost", Vector2(size.x * 0.5, 36.0))
	_draw_arena_frame(board)
	var base_size := float(combat_state.get("base_size", 620.0))
	var sim_arena: Rect2 = combat_state.get("arena_rect", Rect2(Vector2.ZERO, Vector2(base_size, base_size)))
	var active_rect = Rect2(_combat_to_screen(sim_arena.position, board, base_size), sim_arena.size / base_size * board.size)
	draw_rect(active_rect, Color(1.0, 1.0, 1.0, 0.04), true)
	draw_rect(active_rect, BORDER_COLOR, false, 5.0)
	for projectile in combat_state.get("projectiles", []):
		var projectile_position = _combat_to_screen(projectile["position"], board, base_size)
		var projectile_radius = _combat_scale(float(projectile["radius"]), board, base_size)
		var projectile_color = PLAYER_COLOR
		if projectile["team"] == "ghost":
			projectile_color = ENEMY_COLOR
		draw_circle(projectile_position, projectile_radius, projectile_color)
	for fighter in combat_state.get("fighters", []):
		var alpha := 1.0
		if not fighter["alive"]:
			alpha = 0.22
		var center = _combat_to_screen(fighter["position"], board, base_size)
		var weapon_position = _combat_to_screen(fighter["weapon_position"], board, base_size)
		var radius = _combat_scale(float(fighter["radius"]), board, base_size)
		var weapon_radius = _combat_scale(float(fighter["weapon_radius"]), board, base_size)
		var colors = _team_colors(String(fighter["team"]))
		var body_fill = colors[0].darkened(0.06)
		var outline = colors[1]
		if fighter["team"] == "ghost":
			body_fill = body_fill.darkened(0.25)
			draw_circle(center + Vector2(3.0, 3.0), radius + 3.0, Color(0.32, 0.07, 0.10, 0.24 * alpha))
		var body_color = Color(body_fill.r, body_fill.g, body_fill.b, alpha)
		var outline_color = Color(outline.r, outline.g, outline.b, alpha)
		if float(fighter["weapon_radius"]) > 0.0:
			draw_line(center, weapon_position, outline_color, maxf(2.0, weapon_radius * 0.45))
			draw_circle(weapon_position, maxf(3.0, weapon_radius), Color(outline_color.r, outline_color.g, outline_color.b, 0.92 * alpha))
		draw_circle(center, radius, body_color)
		draw_arc(center, radius + 2.0, 0.0, TAU, 32, outline_color, 3.0)

		_draw_center_text(str(int(ceil(float(fighter["health"])))), center + Vector2(0.0, radius + 13.0), 14, BORDER_COLOR)
	var freeze_remaining := float(combat_state.get("freeze_remaining", 0.0))
	if freeze_remaining > 0.0:
		_draw_center_text(str(int(ceil(freeze_remaining))), board.get_center(), 72, BORDER_COLOR, SOFT_COLOR)
		_draw_center_text("Freeze", board.get_center() + Vector2(0.0, 48.0), 18, BORDER_COLOR)
	var elapsed := float(combat_state.get("combat_elapsed", 0.0))
	var footer := "Time %.1fs" % elapsed
	if elapsed >= 60.0:
		footer += "  |  Arena shrinking"
	_draw_center_text(footer, Vector2(size.x * 0.5, board.position.y + board.size.y + 34.0), 15, BORDER_COLOR)
	var events: Array = combat_state.get("event_log", [])
	if not events.is_empty():
		_draw_center_text(String(events[events.size() - 1]), Vector2(size.x * 0.5, board.position.y + board.size.y + 58.0), 14, BORDER_COLOR)

func _draw_confetti() -> void:
	var offsets = [
		Vector2(48, 52), Vector2(126, 86), Vector2(204, 46), Vector2(286, 88),
		Vector2(372, 34), Vector2(452, 76), Vector2(520, 44), Vector2(602, 78),
		Vector2(82, 188), Vector2(154, 230), Vector2(262, 198), Vector2(590, 204),
	]
	for point in offsets:
		draw_circle(point, 4.5, Color(1.0, 1.0, 1.0, 0.25))
		draw_circle(point + Vector2(8.0, 4.0), 2.2, Color(1.0, 0.91, 0.95, 0.25))

func _draw_shell() -> void:
	var outer = Rect2(Vector2(10.0, 10.0), size - Vector2(20.0, 20.0))
	draw_rect(outer, PANEL_COLOR, true)
	draw_rect(outer, BORDER_COLOR, false, 4.0)

func _draw_arena_frame(arena: Rect2) -> void:
	draw_rect(arena, SURFACE_COLOR, true)
	draw_rect(arena, BORDER_COLOR, false, 5.0)

func _draw_bench_frame(bench: Rect2) -> void:
	draw_rect(bench, Color(0.98, 0.77, 0.87, 0.65), true)
	draw_rect(bench, BORDER_COLOR, false, 4.0)

func _draw_title(text: String, center: Vector2) -> void:
	_draw_center_text(text, center, 26, Color("f7ef73"), BORDER_COLOR)

func _draw_slot(center: Vector2, radius: float, unlocked: bool) -> void:
	var fill = Color(1.0, 1.0, 1.0, 0.15)
	if not unlocked:
		fill = LOCKED_COLOR
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 32, BORDER_COLOR, 3.0)
	if not unlocked:
		draw_line(center + Vector2(-12.0, -12.0), center + Vector2(12.0, 12.0), BORDER_COLOR, 2.0)
		draw_line(center + Vector2(-12.0, 12.0), center + Vector2(12.0, -12.0), BORDER_COLOR, 2.0)

func _draw_management_token(center: Vector2, fighter: Dictionary, is_selected: bool, scale: float = 1.0) -> void:
	var colors = _team_colors("player")
	var radius := 24.0 * scale
	if int(fighter.get("level", 1)) >= 2:
		radius += 4.0
	if is_selected:
		draw_circle(center, radius + 7.0, Color(0.98, 0.95, 0.55, 0.42))
	draw_circle(center + Vector2(2.0, 4.0), radius + 2.0, Color(0.25, 0.05, 0.1, 0.18))
	draw_circle(center, radius, colors[0])
	draw_arc(center, radius + 1.0, 0.0, TAU, 32, colors[1], 3.0)

	_draw_center_text("%d" % int(fighter["level"]), center + Vector2(0.0, radius + 12.0), int(12 * scale), BORDER_COLOR)
	if float(fighter.get("temporary_max_hp_bonus", 0.0)) > 0.0 or float(fighter.get("temporary_damage_bonus", 0.0)) > 0.0:
		draw_circle(center + Vector2(radius - 2.0, -radius + 2.0), 6.5, Color("f7ef73"))
	if int(fighter.get("merge_xp", 0)) > 0:
		_draw_center_text("%d/3" % int(fighter["merge_xp"]), center + Vector2(0.0, -radius - 10.0), int(11 * scale), BORDER_COLOR)

func _team_colors(team: String) -> Array:
	if team == "ghost":
		return [ENEMY_COLOR, BORDER_COLOR]
	return [PLAYER_COLOR, BORDER_COLOR]

func _draw_center_text(text: String, center: Vector2, font_size: int, color: Color, shadow_color: Color = Color("2f0b12")) -> void:
	var font = ThemeDB.fallback_font
	if font == null:
		return
	var extents = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var origin = Vector2(center.x - extents.x * 0.5, center.y + font_size * 0.35)
	draw_string(font, origin + Vector2(2.0, 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, shadow_color)
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)

func _board_rect() -> Rect2:
	var side := minf(size.x - 70.0, size.y - 210.0)
	side = maxf(side, 280.0)
	return Rect2(Vector2((size.x - side) * 0.5, 70.0), Vector2(side, side))

func _bench_rect(board_rect: Rect2) -> Rect2:
	return Rect2(Vector2(board_rect.position.x, board_rect.position.y + board_rect.size.y + 16.0), Vector2(board_rect.size.x, 82.0))

func _board_slot_centers(board_rect: Rect2) -> Array:
	var centers := []
	for point in BOARD_LAYOUT:
		centers.append(board_rect.position + point * board_rect.size)
	return centers

func _bench_slot_centers(bench_rect: Rect2) -> Array:
	var centers := []
	var spacing := bench_rect.size.x / 8.0
	for index in range(8):
		centers.append(Vector2(bench_rect.position.x + spacing * (index + 0.5), bench_rect.get_center().y))
	return centers

func _board_slot_radius(board_rect: Rect2) -> float:
	return clampf(board_rect.size.x * 0.095, 26.0, 34.0)

func _board_token_scale(board_rect: Rect2) -> float:
	return clampf(board_rect.size.x / 360.0, 0.74, 1.0)

func _bench_spacing(bench_rect: Rect2) -> float:
	return bench_rect.size.x / 8.0

func _bench_slot_radius(bench_rect: Rect2) -> float:
	return clampf(_bench_spacing(bench_rect) * 0.34, 14.0, 25.0)

func _bench_token_scale(bench_rect: Rect2) -> float:
	return clampf(_bench_spacing(bench_rect) / 52.0, 0.56, 0.82)

func _board_pick_radius(board_rect: Rect2) -> float:
	return _board_slot_radius(board_rect) + 4.0

func _bench_pick_radius(bench_rect: Rect2) -> float:
	return _bench_slot_radius(bench_rect) + 4.0

func _board_drop_radius(board_rect: Rect2) -> float:
	return _board_slot_radius(board_rect) + 8.0

func _bench_drop_radius(bench_rect: Rect2) -> float:
	return _bench_slot_radius(bench_rect) + 6.0

func _pick_fighter(point: Vector2) -> Dictionary:
	var board_rect = _board_rect()
	var board_slots = management_state.get("board_slots", [])
	var board_centers = _board_slot_centers(board_rect)
	for index in range(min(board_centers.size(), board_slots.size())):
		var fighter = board_slots[index].get("fighter")
		if fighter != null and point.distance_to(board_centers[index]) <= _board_pick_radius(board_rect):
			return {"zone": "board", "index": index, "uid": fighter["uid"]}
	var bench_rect = _bench_rect(board_rect)
	var bench_slots = management_state.get("bench_slots", [])
	var bench_centers = _bench_slot_centers(bench_rect)
	for index in range(min(bench_centers.size(), bench_slots.size())):
		var fighter = bench_slots[index].get("fighter")
		if fighter != null and point.distance_to(bench_centers[index]) <= _bench_pick_radius(bench_rect):
			return {"zone": "bench", "index": index, "uid": fighter["uid"]}
	return {}

func _pick_slot(point: Vector2) -> Dictionary:
	var board_rect = _board_rect()
	var board_slots = management_state.get("board_slots", [])
	var board_centers = _board_slot_centers(board_rect)
	for index in range(min(board_centers.size(), board_slots.size())):
		if not bool(board_slots[index].get("unlocked", true)):
			continue
		if point.distance_to(board_centers[index]) <= _board_drop_radius(board_rect):
			return {"zone": "board", "index": index}
	var bench_rect = _bench_rect(board_rect)
	var bench_centers = _bench_slot_centers(bench_rect)
	for index in range(bench_centers.size()):
		if point.distance_to(bench_centers[index]) <= _bench_drop_radius(bench_rect):
			return {"zone": "bench", "index": index}
	return {}

func _is_dragging_slot(zone: String, index: int) -> bool:
	return not drag_payload.is_empty() and String(drag_payload["zone"]) == zone and int(drag_payload["index"]) == index

func _combat_to_screen(point: Vector2, board_rect: Rect2, base_size: float) -> Vector2:
	return board_rect.position + point / base_size * board_rect.size

func _combat_scale(value: float, board_rect: Rect2, base_size: float) -> float:
	return value * board_rect.size.x / base_size
