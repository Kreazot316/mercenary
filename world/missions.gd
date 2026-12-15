extends RefCounted

## Каталог операций. Новые сценарии используют общие боевые системы, но разные
## условия завершения: удержание, установка заряда, извлечение, спасение, устранение.

const Definition = preload("res://world/mission_definition.gd")

static func relay07() -> RefCounted:
	var d = Definition.new()
	d.mission_id = "relay07"
	d.code = "07"
	d.title = "07 / УЗЕЛ СВЯЗИ"
	d.objective_type = Definition.TYPE_HOLD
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
	var d = Definition.new()
	d.mission_id = "sabotage12"
	d.code = "12"
	d.title = "12 / УЗЕЛ ПИТАНИЯ"
	d.objective_type = Definition.TYPE_SABOTAGE
	d.objective_label = "РЕАКТОР"
	d.objective_verb = "УСТАНОВИТЬ ЗАРЯД"
	d.objective_goal = "ДОЙТИ ДО РЕАКТОРА"
	d.objective_point = Vector3(0, 0, -17)
	d.exit_point = Vector3(0, 0, 20)
	d.panel_point = Vector3(-9, 0, 4)
	d.panel_enabled = true
	d.objective_time = 8.0
	d.detonation_time = 55.0
	d.defense_radius = 4.0
	d.territory_id = 1
	d.intel_point = Vector3(15, 0, -8)
	d.intel_reward = 300
	d.contractor_faction = 0
	d.target_faction = 1
	return d

static func recover() -> RefCounted:
	var d = Definition.new()
	d.mission_id = "recovery18"
	d.code = "18"
	d.title = "18 / ЧЁРНЫЙ ЯЩИК"
	d.objective_type = Definition.TYPE_RECOVER
	d.objective_label = "БОРТОВОЙ РЕГИСТРАТОР"
	d.objective_verb = "ИЗЪЯТЬ НОСИТЕЛЬ"
	d.objective_goal = "НАЙТИ ЧЁРНЫЙ ЯЩИК"
	d.objective_point = Vector3(-10, 0, -10)
	d.exit_point = Vector3(0, 0, 20)
	d.panel_enabled = false
	d.objective_time = 0.0
	d.defense_radius = 2.0
	d.territory_id = 6
	d.intel_point = Vector3(14, 0, 10)
	d.intel_reward = 275
	d.contractor_faction = 1
	d.target_faction = 0
	return d

static func rescue() -> RefCounted:
	var d = Definition.new()
	d.mission_id = "rescue24"
	d.code = "24"
	d.title = "24 / ПЛЕННЫЙ СВЯЗИСТ"
	d.objective_type = Definition.TYPE_RESCUE
	d.objective_label = "ПЛЕННЫЙ СВЯЗИСТ"
	d.objective_verb = "ОСВОБОДИТЬ ПЛЕННОГО"
	d.objective_goal = "ДОЙТИ ДО ПЛЕННОГО"
	d.objective_point = Vector3(-10, 0, -11)
	d.exit_point = Vector3(0, 0, 20)
	d.panel_enabled = false
	d.objective_time = 0.0
	d.defense_radius = 2.0
	d.territory_id = 9
	d.intel_point = Vector3(14, 0, -8)
	d.intel_reward = 250
	d.contractor_faction = 2
	d.target_faction = 1
	return d

static func eliminate() -> RefCounted:
	var d = Definition.new()
	d.mission_id = "hunt31"
	d.code = "31"
	d.title = "31 / ОХОТА НА КОМАНДИРА"
	d.objective_type = Definition.TYPE_ELIMINATE
	d.objective_label = "КОМАНДИР ГАРНИЗОНА"
	d.objective_verb = "УСТРАНИТЬ ЦЕЛЬ"
	d.objective_goal = "НАЙТИ И УСТРАНИТЬ ЦЕЛЬ"
	d.objective_point = Vector3(0, 0, -16)
	d.exit_point = Vector3(0, 0, 20)
	d.panel_enabled = false
	d.objective_time = 0.0
	d.defense_radius = 2.0
	d.territory_id = 10
	d.intel_point = Vector3(-14, 0, 10)
	d.intel_reward = 300
	d.contractor_faction = 0
	d.target_faction = 2
	return d

static func all() -> Array:
	return [relay07(),sabotage(),recover(),rescue(),eliminate()]

static func by_index(index: int) -> RefCounted:
	var list: Array = all()
	return list[posmod(index,list.size())]
