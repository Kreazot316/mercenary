extends Control

## Картографическая сводка брифинга: узлы территорий, контроль, гарнизоны
## и репутация компании. Вся графика — векторная, без внешних ассетов.

const FACTION_COLORS := {
	0: Color("ffb347"), # Индустриальный союз
	1: Color("8fe08a"), # Коллектив
	2: Color("9ed9ff"), # Наследники
	-1: Color("8798a4"),
}

var campaign
var font := ThemeDB.fallback_font

func setup(campaign_state) -> void:
	campaign = campaign_state
	queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	if campaign == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("101d29"), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color("2c4859"), false, 1.2, true)
	draw_string(font, Vector2(22, 31), "ТЕАТР ОПЕРАЦИЙ", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("57f5d6"))
	draw_string(font, Vector2(size.x - 22, 31), "НЕДЕЛЯ %02d   /   12 СЕКТОРОВ" % campaign.world_map.week, HORIZONTAL_ALIGNMENT_RIGHT, -1, 12, Color("9ab2c3"))

	var territories: Array = campaign.world_map.territories
	var columns := 4
	var gap_x := 10.0
	var gap_y := 9.0
	var origin := Vector2(22, 51)
	var card_w := (size.x - 44.0 - gap_x * (columns - 1)) / columns
	var card_h := 64.0
	var centers: Array[Vector2] = []
	for i in range(territories.size()):
		var col := i % columns
		var row := int(i / columns)
		var card_pos := origin + Vector2(col * (card_w + gap_x), row * (card_h + gap_y))
		centers.append(card_pos + Vector2(card_w * 0.5, card_h * 0.5))

	# Соединения рисуются первыми, чтобы карточки оставались поверх линии фронта.
	for i in range(territories.size()):
		for neighbor_id in territories[i]["neighbors"]:
			if int(neighbor_id) > i:
				draw_line(centers[i], centers[int(neighbor_id)], Color("3a5261"), 2.0, true)

	for i in range(territories.size()):
		var territory: Dictionary = territories[i]
		var col := i % columns
		var row := int(i / columns)
		var card_pos := origin + Vector2(col * (card_w + gap_x), row * (card_h + gap_y))
		var card := Rect2(card_pos, Vector2(card_w, card_h))
		var faction_id: int = int(territory["controller"])
		var faction_color: Color = FACTION_COLORS.get(faction_id, FACTION_COLORS[-1])
		draw_rect(card, Color("152432"), true)
		draw_rect(card, Color(faction_color.r, faction_color.g, faction_color.b, 0.10), true)
		draw_rect(Rect2(card_pos, Vector2(4, card_h)), faction_color, true)
		draw_circle(card_pos + Vector2(18, 20), 4.5, faction_color)
		draw_string(font, card_pos + Vector2(30, 24), str(territory["name"]), HORIZONTAL_ALIGNMENT_LEFT, card_w - 42, 12, Color("e3eef2"))
		draw_string(font, card_pos + Vector2(12, 44), "%02d  /  %s" % [i + 1, campaign.faction_name(faction_id)], HORIZONTAL_ALIGNMENT_LEFT, card_w - 46, 10, Color("9ab2c3"))
		draw_string(font, card_pos + Vector2(card_w - 12, 44), str(int(territory["strength"])), HORIZONTAL_ALIGNMENT_RIGHT, -1, 11, faction_color)
		var bar := Rect2(card_pos + Vector2(12, 53), Vector2(card_w - 24, 4))
		draw_rect(bar, Color("263746"), true)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(territory["strength"]) / 100.0, 0.0, 1.0), bar.size.y)), faction_color, true)
		if int(campaign.selected_contract_territory) == i:
			draw_rect(card.grow(2.0), Color("57f5d6"), false, 2.0, true)

	var divider_y := 281.0
	draw_line(Vector2(22, divider_y), Vector2(size.x - 22, divider_y), Color("2c4859"), 1.0, true)
	draw_string(font, Vector2(22, 307), "РЕПУТАЦИЯ КОМПАНИИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("57f5d6"))
	draw_string(font, Vector2(size.x - 22, 307), "ВЛИЯЕТ НА ОПЛАТУ КОНТРАКТА", HORIZONTAL_ALIGNMENT_RIGHT, -1, 10, Color("718b9a"))

	var faction_ids := [0, 1, 2]
	var bar_x := 250.0
	var bar_w := size.x - bar_x - 78.0
	var zero_x := bar_x + bar_w * 0.5
	for i in range(faction_ids.size()):
		var faction_id: int = faction_ids[i]
		var y := 342.0 + i * 34.0
		var tint: Color = FACTION_COLORS[faction_id]
		var standing: int = campaign.faction_reputation(faction_id)
		var standing_text := "+%d" % standing if standing > 0 else str(standing)
		draw_circle(Vector2(28, y - 4), 4.0, tint)
		draw_string(font, Vector2(42, y), campaign.faction_name(faction_id), HORIZONTAL_ALIGNMENT_LEFT, 190, 12, Color("d4e0e7"))
		draw_rect(Rect2(bar_x, y - 10, bar_w, 7), Color("263746"), true)
		draw_line(Vector2(zero_x, y - 12), Vector2(zero_x, y - 1), Color("93a8b4"), 1.0, true)
		var reach := absf(float(standing)) / 100.0 * bar_w * 0.5
		var fill_x := zero_x if standing >= 0 else zero_x - reach
		draw_rect(Rect2(fill_x, y - 10, reach, 7), tint, true)
		draw_string(font, Vector2(size.x - 24, y), standing_text, HORIZONTAL_ALIGNMENT_RIGHT, -1, 12, tint)

	draw_string(font, Vector2(22, size.y - 15), "ПОБЕДЫ УКРЕПЛЯЮТ ЗАКАЗЧИКА · ПРОВАЛЫ МЕНЯЮТ БАЛАНС СИЛ", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("718b9a"))
