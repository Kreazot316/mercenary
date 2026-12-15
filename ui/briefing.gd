extends Control

## Экран брифинга (отдельная сцена, не главный вход): ростер, казна, карта войны
## и выбор операции. Разблокированные победой операции можно переигрывать.

const Profile = preload("res://combat/mercenary.gd")
const Missions = preload("res://world/missions.gd")
const FrontMap = preload("res://ui/front_map.gd")
const MINT := Color("57f5d6")
const MUTED := Color("9ab2c3")
const RED := Color("ff715b")
const FACTION_COLORS := {0: Color("ffb347"), 1: Color("8fe08a"), 2: Color("9ed9ff")}
const FACTION_SHORT := {0: "СОЮЗ", 1: "КОЛЛЕКТИВ", 2: "НАСЛЕДНИКИ"}
const STATUS_NAMES := ["Годен", "Ранен", "Без сознания", "Погиб"]

var chosen: int = 0
var mission_buttons: Array = []

func _label(text: String, pos: Vector2, px: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", tint)
	add_child(label)
	return label

func _style_button(button: Button, accent: Color = MINT) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("132432")
	normal.border_color = Color(accent.r, accent.g, accent.b, 0.48)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("1b3442")
	hover.border_color = accent
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(accent.r, accent.g, accent.b, 0.24)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color("111c25")
	disabled.border_color = Color("293b48")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", Color("e4f0f3"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", MUTED)

func _enter_battle() -> void:
	get_tree().change_scene_to_file("res://battle.tscn")

func _ready() -> void:
	# Smoke-прогоны идут по главному входу: сразу в бой, smoke сам завершит процесс.
	if "--smoke" in OS.get_cmdline_user_args():
		call_deferred("_enter_battle")
		return
	Campaign.selected_contract_territory = -1
	Campaign.selected_contractor_faction = -1
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("0a1620")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var header_glow := ColorRect.new()
	header_glow.color = Color("274653")
	header_glow.position = Vector2(60, 27)
	header_glow.size = Vector2(58, 3)
	header_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(header_glow)
	chosen = clampi(Campaign.mission_index, 0, Missions.all().size() - 1)
	_label("MERCENARY  /  БРИФИНГ", Vector2(60, 36), 34, MINT)
	_label("Казна: %d кр.    Операций выполнено: %d    Неделя войны: %d" % [Campaign.credits, Campaign.missions_done, Campaign.world_map.week], Vector2(60, 92), 18, MUTED)
	_label("НАЁМНИКИ", Vector2(60, 140), 20, MINT)
	var front_map := FrontMap.new()
	front_map.position = Vector2(1070, 132)
	front_map.size = Vector2(790, 470)
	front_map.setup(Campaign)
	add_child(front_map)
	var recruit_button := Button.new()
	recruit_button.text = "Нанять · %d кр." % Campaign.RECRUIT_COST
	recruit_button.position = Vector2(280, 134)
	recruit_button.size = Vector2(230, 34)
	recruit_button.add_theme_font_size_override("font_size", 16)
	_style_button(recruit_button, Color("ffbd64"))
	recruit_button.disabled = Campaign.credits < Campaign.RECRUIT_COST or Campaign.roster.size() >= Campaign.MAX_ROSTER
	recruit_button.pressed.connect(func() -> void:
		if Campaign.buy_recruit():
			get_tree().reload_current_scene()
	)
	add_child(recruit_button)
	var y := 176.0
	for p in Campaign.roster:
		var tint: Color = p.accent if p.status != Profile.STATUS_DEAD else RED
		var line := "%s    %s    %s    Убийств: %d    Операций: %d    Ранг: %d" % [p.display_name, p.role, STATUS_NAMES[clampi(p.status, 0, 3)], p.kills, p.missions, p.veteran_rank()]
		_label(line, Vector2(60, y), 18, tint)
		if p.status == Profile.STATUS_WOUNDED or p.status == Profile.STATUS_DOWNED:
			var heal_button := Button.new()
			heal_button.text = "Лечить · %d кр." % Campaign.HEAL_COST
			heal_button.position = Vector2(820, y - 4)
			heal_button.size = Vector2(180, 30)
			heal_button.add_theme_font_size_override("font_size", 15)
			_style_button(heal_button, Color("ff8b79"))
			heal_button.disabled = Campaign.credits < Campaign.HEAL_COST
			var sid: String = p.stable_id
			heal_button.pressed.connect(func() -> void:
				if Campaign.buy_heal(sid):
					get_tree().reload_current_scene()
			)
			add_child(heal_button)
		y += 34.0
	_label("КАРТА ВОЙНЫ", Vector2(60, y + 24), 20, MINT)
	var counts: Dictionary = Campaign.world_map.counts()
	_label("Индустриальный союз: %d    Коллектив: %d    Наследники: %d    Спорные: %d" % [int(counts.get(0, 0)), int(counts.get(1, 0)), int(counts.get(2, 0)), int(counts.get(-1, 0))], Vector2(60, y + 60), 18, MUTED)
	_label("ОПЕРАЦИИ", Vector2(60, y + 110), 20, MINT)
	var defs: Array = Missions.all()
	for i in range(defs.size()):
		var button := Button.new()
		button.position = Vector2(60, y + 146 + 52 * i)
		button.custom_minimum_size = Vector2(520, 42)
		button.size = Vector2(520, 42)
		button.add_theme_font_size_override("font_size", 20)
		_style_button(button)
		button.disabled = i > Campaign.mission_index
		button.pressed.connect(func() -> void:
			chosen = i
			Campaign.selected_contract_territory = -1
			Campaign.selected_contractor_faction = -1
			front_map.queue_redraw()
			_refresh_buttons()
		)
		add_child(button)
		mission_buttons.append(button)
	var deploy := Button.new()
	deploy.text = "В БОЙ"
	deploy.position = Vector2(60, y + 146 + 52 * defs.size() + 24)
	deploy.custom_minimum_size = Vector2(280, 54)
	deploy.size = Vector2(280, 54)
	deploy.add_theme_font_size_override("font_size", 24)
	_style_button(deploy)
	deploy.pressed.connect(func() -> void:
		Campaign.selected_mission_index = chosen
		get_tree().change_scene_to_file("res://battle.tscn")
	)
	add_child(deploy)
	_label("WASD/мышь — движение и обзор · 1–4 — сменить бойца · Q — приказы · Esc — пауза · T — отступить в зоне эвакуации", Vector2(60, y + 146 + 52 * defs.size() + 96), 15, MUTED)
	var contract_y: float = y + 146 + 52 * defs.size() + 140
	_label("КОНТРАКТЫ СЕЙЧАС", Vector2(60, contract_y), 20, MINT)
	var offers: Array = Campaign.world_map.contracts(Campaign.mission_index)
	if offers.is_empty():
		_label("Фронт стабилен — активных целей нет", Vector2(60, contract_y + 36), 17, MUTED)
	for oi in range(offers.size()):
		var offer: Dictionary = offers[oi]
		var offer_button := Button.new()
		offer_button.position = Vector2(60, contract_y + 36 + 46 * oi)
		offer_button.size = Vector2(640, 38)
		offer_button.add_theme_font_size_override("font_size", 17)
		var op_index: int = int(offer["operation_index"])
		var contractor_id: int = int(offer["contractor_faction"])
		var target_faction: int = int(offer["target_faction"])
		var target_id: int = int(offer["territory_id"])
		var contract_reward: int = int(offer["contract_reward"])
		var target_short := str(FACTION_SHORT.get(target_faction, "СПОРНЫЕ"))
		var target_name := str(offer["territory_name"])
		var target_strength := int(offer["target_strength"])
		offer_button.text = "%s · %s→%s · %s · %d / +%d кр." % [
			defs[op_index].title,
			FACTION_SHORT[contractor_id],
			target_short,
			target_name,
			target_strength,
			contract_reward,
		]
		offer_button.tooltip_text = "%s выступает заказчиком с территории «%s». Цель контролирует %s (сила %d). Базовая выплата: %d кр.; при отступлении платится часть." % [
			Campaign.faction_name(contractor_id),
			str(offer["frontier_name"]),
			Campaign.faction_name(target_faction),
			target_strength,
			contract_reward,
		]
		_style_button(offer_button, FACTION_COLORS.get(contractor_id, MINT))
		if op_index > Campaign.mission_index:
			offer_button.disabled = true
		offer_button.pressed.connect(func() -> void:
			chosen = op_index
			Campaign.selected_contract_territory = target_id
			Campaign.selected_contractor_faction = contractor_id
			front_map.queue_redraw()
			_refresh_buttons()
		)
		add_child(offer_button)
	_refresh_buttons()

func _refresh_buttons() -> void:
	var defs: Array = Missions.all()
	for i in range(mission_buttons.size()):
		var locked: bool = i > Campaign.mission_index
		var marker := "▶ " if i == chosen else "  "
		var suffix := "  (закрыта)" if locked else ""
		mission_buttons[i].text = marker + defs[i].title + suffix
