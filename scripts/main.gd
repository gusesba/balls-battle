extends Control

const GameData = preload("res://scripts/game_data.gd")
const GameState = preload("res://scripts/game_state.gd")
const CombatSimulation = preload("res://scripts/combat_simulation.gd")
const ArenaViewScript = preload("res://scripts/arena_view.gd")

var game_state
var combat = null
var selected_uid := -1

var message_label: Label
var selected_label: Label
var activity_label: Label
var start_button: Button
var new_run_button: Button
var buy_xp_button: Button
var reroll_button: Button
var arena_view
var fighter_buttons := []
var item_buttons := []
var stat_labels := {}

func _ready() -> void:
	anchors_preset = Control.PRESET_FULL_RECT
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	custom_minimum_size = Vector2.ZERO
	_build_ui()
	game_state = GameState.new(int(Time.get_unix_time_from_system()))
	_refresh_ui()
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	if combat == null:
		return
	combat.step(delta)
	arena_view.set_combat_state(combat.get_render_state())
	_update_live_activity()
	if combat.finished:
		game_state.resolve_combat_result(combat.winner, combat.summary)
		combat = null
		_normalize_selection()
		_refresh_ui()

func _build_ui() -> void:
	var root_margin := MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 14)
	root_margin.add_theme_constant_override("margin_top", 10)
	root_margin.add_theme_constant_override("margin_right", 14)
	root_margin.add_theme_constant_override("margin_bottom", 10)
	add_child(root_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 6)
	root_margin.add_child(root_vbox)

	var title_label := Label.new()
	title_label.text = "BALLS BATTLE"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 20)
	title_label.add_theme_color_override("font_color", Color("3a1214"))
	root_vbox.add_child(title_label)

	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 6)
	root_vbox.add_child(stats_row)
	for stat_name in ["Round", "Gold", "Trophies", "Lives", "Level"]:
		var card := _create_panel()
		card.custom_minimum_size = Vector2(100.0, 36.0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats_row.add_child(card)
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", Color("341216"))
		label.add_theme_font_size_override("font_size", 14)
		card.add_child(label)
		stat_labels[stat_name] = label

	message_label = Label.new()
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.add_theme_color_override("font_color", Color("3a1214"))
	message_label.add_theme_font_size_override("font_size", 12)
	root_vbox.add_child(message_label)

	var content_row := HBoxContainer.new()
	content_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_row.add_theme_constant_override("separation", 6)
	root_vbox.add_child(content_row)

	var shop_panel := _create_panel()
	shop_panel.custom_minimum_size = Vector2(228.0, 0.0)
	content_row.add_child(shop_panel)
	var shop_box := VBoxContainer.new()
	shop_box.add_theme_constant_override("separation", 4)
	shop_panel.add_child(shop_box)
	shop_box.add_child(_section_title("Shop"))
	shop_box.add_child(_minor_text("Fighters 3g. Items need selection."))
	for index in range(5):
		var fighter_button := _create_action_button()
		fighter_button.pressed.connect(_on_buy_fighter.bind(index))
		shop_box.add_child(fighter_button)
		fighter_buttons.append(fighter_button)
	shop_box.add_child(_section_title("Consumables"))
	for index in range(2):
		var item_button := _create_action_button()
		item_button.pressed.connect(_on_buy_item.bind(index))
		shop_box.add_child(item_button)
		item_buttons.append(item_button)
	var economy_row := HBoxContainer.new()
	economy_row.add_theme_constant_override("separation", 4)
	shop_box.add_child(economy_row)
	buy_xp_button = _create_action_button()
	buy_xp_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_xp_button.pressed.connect(_on_buy_xp)
	economy_row.add_child(buy_xp_button)
	reroll_button = _create_action_button()
	reroll_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reroll_button.pressed.connect(_on_reroll)
	economy_row.add_child(reroll_button)

	var arena_panel := _create_panel()
	arena_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arena_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_row.add_child(arena_panel)
	arena_view = ArenaViewScript.new()
	arena_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arena_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena_view.custom_minimum_size = Vector2(320.0, 360.0)
	arena_view.fighter_selected.connect(_on_fighter_selected)
	arena_view.move_requested.connect(_on_move_requested)
	arena_panel.add_child(arena_view)

	var info_panel := _create_panel()
	info_panel.custom_minimum_size = Vector2(228.0, 0.0)
	content_row.add_child(info_panel)
	var info_box := VBoxContainer.new()
	info_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_box.add_theme_constant_override("separation", 4)
	info_panel.add_child(info_box)
	info_box.add_child(_section_title("Selected Unit"))
	selected_label = Label.new()
	selected_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	selected_label.add_theme_color_override("font_color", Color("341216"))
	selected_label.add_theme_font_size_override("font_size", 12)
	selected_label.custom_minimum_size = Vector2(0.0, 56.0)
	info_box.add_child(selected_label)
	info_box.add_child(_section_title("Round Log"))
	activity_label = Label.new()
	activity_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	activity_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	activity_label.add_theme_color_override("font_color", Color("341216"))
	activity_label.add_theme_font_size_override("font_size", 12)
	info_box.add_child(activity_label)
	info_box.add_child(_section_title("Rules Snapshot"))
	info_box.add_child(_minor_text("Win 10 rounds to finish the run. Lose 5 lives and the season ends. Weapon Master activates with 2 different melee classes on the active board."))

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 6)
	root_vbox.add_child(action_row)
	start_button = _create_action_button()
	start_button.text = "Start Combat"
	start_button.custom_minimum_size = Vector2(150.0, 34.0)
	start_button.pressed.connect(_on_start_combat)
	action_row.add_child(start_button)
	new_run_button = _create_action_button()
	new_run_button.text = "New Run"
	new_run_button.custom_minimum_size = Vector2(126.0, 34.0)
	new_run_button.pressed.connect(_on_new_run)
	action_row.add_child(new_run_button)
	

func _create_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("f2a4cb")
	style.border_color = Color("371216")
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.content_margin_left = 8
	style.content_margin_top = 6
	style.content_margin_right = 8
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)
	return panel

func _create_action_button() -> Button:
	var button := Button.new()
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size = Vector2(0.0, 34.0)
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", Color("321013"))
	button.add_theme_stylebox_override("normal", _button_style(Color("f7ef73"), Color("371216")))
	button.add_theme_stylebox_override("hover", _button_style(Color("fff49a"), Color("371216")))
	button.add_theme_stylebox_override("pressed", _button_style(Color("eadb5b"), Color("371216")))
	button.add_theme_stylebox_override("disabled", _button_style(Color("d0b98a"), Color("7d5d4f")))
	return button

func _button_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 8
	style.content_margin_top = 6
	style.content_margin_right = 8
	style.content_margin_bottom = 6
	return style

func _section_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("371216"))
	return label

func _minor_text(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", Color("4a1c1f"))
	label.add_theme_font_size_override("font_size", 12)
	return label

func _refresh_ui() -> void:
	_normalize_selection()
	_refresh_stats()
	_refresh_shop()
	_refresh_side_panel()
	_refresh_buttons()
	if combat == null:
		arena_view.set_management_state(game_state.get_management_view_state(selected_uid), selected_uid)
	message_label.text = game_state.last_message

func _refresh_stats() -> void:
	var next_level_text := "MAX"
	var xp_to_next := GameData.xp_to_next_level(game_state.player_xp, game_state.player_level)
	if game_state.player_level < 5:
		next_level_text = "%d xp" % xp_to_next
	stat_labels["Round"].text = "Round %d" % game_state.round_number
	stat_labels["Gold"].text = "Gold\n%d" % game_state.gold
	stat_labels["Trophies"].text = "Trophies\n%d / %d" % [game_state.trophies, GameData.WIN_TROPHIES]
	stat_labels["Lives"].text = "Lives\n%d / %d" % [game_state.lives, GameData.STARTING_LIVES]
	stat_labels["Level"].text = "Level %d\nNext: %s" % [game_state.player_level, next_level_text]

func _refresh_shop() -> void:
	for index in range(fighter_buttons.size()):
		var class_id = game_state.fighter_shop_offers[index]
		var button = fighter_buttons[index]
		if class_id == null:
			button.text = "Sold"
			button.tooltip_text = ""
			continue
		var fighter_def = GameData.get_fighter_def(class_id)
		button.text = "%s [%s]\nCost 3" % [fighter_def.get("name", class_id), fighter_def.get("short", class_id)]
		button.tooltip_text = "Auto battler class: %s" % fighter_def.get("name", class_id)
	for index in range(item_buttons.size()):
		var item_id = game_state.item_shop_offers[index]
		var button = item_buttons[index]
		if item_id == null:
			button.text = "Used"
			button.tooltip_text = ""
			continue
		var item_def = GameData.get_item_def(item_id)
		button.text = "%s\nCost 2" % item_def.get("name", item_id)
		button.tooltip_text = item_def.get("description", item_id)
	buy_xp_button.text = "Buy XP\nCost 3"
	reroll_button.text = "Reroll Shop\nCost 1"

func _refresh_side_panel() -> void:
	selected_label.text = game_state.describe_fighter(selected_uid)
	if combat != null:
		_update_live_activity()
	else:
		activity_label.text = "%s\n\n%s" % [game_state.last_result, game_state.last_message]

func _update_live_activity() -> void:
	if combat == null:
		return
	var render_state = combat.get_render_state()
	var events: Array = render_state.get("event_log", [])
	var lines := ["Round %d em combate" % render_state.get("round_number", game_state.round_number)]
	for event_line in events:
		lines.append(String(event_line))
	activity_label.text = "\n".join(lines)

func _refresh_buttons() -> void:
	var in_management: bool = combat == null and game_state.current_phase == GameData.PHASE_MANAGEMENT
	for button in fighter_buttons:
		button.disabled = not in_management
	for button in item_buttons:
		button.disabled = not in_management or selected_uid == -1
	buy_xp_button.disabled = not in_management
	reroll_button.disabled = not in_management
	start_button.disabled = not in_management
	new_run_button.disabled = false
	if game_state.current_phase == GameData.PHASE_GAME_OVER:
		start_button.disabled = true
		new_run_button.disabled = false

func _normalize_selection() -> void:
	if selected_uid != -1 and not game_state.has_fighter(selected_uid):
		selected_uid = -1

func _on_buy_fighter(index: int) -> void:
	game_state.buy_fighter(index)
	_refresh_ui()

func _on_buy_item(index: int) -> void:
	game_state.buy_item(index, selected_uid)
	_refresh_ui()

func _on_buy_xp() -> void:
	game_state.buy_xp()
	_refresh_ui()

func _on_reroll() -> void:
	game_state.reroll_shop()
	_refresh_ui()

func _on_start_combat() -> void:
	var payload = game_state.begin_combat()
	if payload.is_empty():
		_refresh_ui()
		return
	combat = CombatSimulation.new(payload)
	arena_view.set_combat_state(combat.get_render_state())
	_refresh_buttons()
	_refresh_side_panel()
	message_label.text = game_state.last_message

func _on_new_run() -> void:
	combat = null
	selected_uid = -1
	game_state.start_new_run()
	_refresh_ui()

func _on_fighter_selected(uid: int) -> void:
	selected_uid = uid
	_refresh_side_panel()
	if combat == null:
		arena_view.set_management_state(game_state.get_management_view_state(selected_uid), selected_uid)
	_refresh_buttons()

func _on_move_requested(from_zone: String, from_index: int, to_zone: String, to_index: int) -> void:
	game_state.move_unit(from_zone, from_index, to_zone, to_index)
	_normalize_selection()
	_refresh_ui()
