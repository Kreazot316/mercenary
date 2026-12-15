extends RefCounted

## Каталог операций. Новая операция = одна запись здесь + (при нужде) новая
## механика в operation.gd; существующие контракты переиспользуют определение.

const Definition = preload("res://world/mission_definition.gd")

static func relay07() -> RefCounted:
	var d = Definition.new()
	d.mission_id = "relay07"
	d.code = "07"
	d.title = "07 / УЗЕЛ СВЯЗИ"
	d.objective_label = "ТЕРМИНАЛ"
	d.objective_verb = "НАЧАТЬ ЗАГРУЗКУ"
	d.objective_goal = "ДОЙТИ ДО ТЕРМИНАЛА"
	d.objective_point = Vector3(0, 0, 3.8)
	d.exit_point = Vector3(0, 0, 20)
	d.panel_point = Vector3(-9, 0, 4)
	d.panel_enabled = true
	d.objective_time = 30.0
	d.defense_radius = 5.0
	d.territory_id = 5
	d.intel_point = Vector3(-15, 0, 12)
	d.intel_reward = 250
	d.contractor_faction = 0
	d.target_faction = 2
	return d

static func sabotage() -> RefCounted:
	# Тот же комплекс, противоположный конец карты: пройти насквозь к реактору на севере,
	# удержать заряд под огнём резерва и вернуться к той же точке эвакуации на юге.
	var d = Definition.new()
	d.mission_id = "sabotage12"
	d.code = "12"
	d.title = "12 / УЗЕЛ ПИТАНИЯ"
	d.objective_label = "РЕАКТОР"
	d.objective_verb = "УСТАНОВИТЬ ЗАРЯД"
	d.objective_goal = "ДОЙТИ ДО РЕАКТОРА"
	d.objective_point = Vector3(0, 0, -17)
	d.exit_point = Vector3(0, 0, 20)
	d.panel_point = Vector3(-9, 0, 4)
	d.panel_enabled = true
	d.objective_time = 20.0
	d.defense_radius = 4.0
	d.territory_id = 1
	d.intel_point = Vector3(15, 0, -8)
	d.intel_reward = 300
	d.contractor_faction = 0
	d.target_faction = 1
	return d

static func all() -> Array:
	return [relay07(), sabotage()]

static func by_index(index: int) -> RefCounted:
	var list: Array = all()
	return list[posmod(index, list.size())]
