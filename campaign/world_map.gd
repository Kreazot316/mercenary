extends RefCounted

## Глобальная карта как данные: 12 территорий сеткой 4x3, три фракции, сила гарнизонов.
## Каждую неделю (в кампании — после каждой операции) война идёт без игрока:
## территории восстанавливают силу к фракционной базе и атакуют слабых соседей.
## Детерминированно (без rand): карта воспроизводима и легко сохраняется.

const MissionResult = preload("res://combat/mission_result.gd")

const COLS := 4
const ROWS := 3
const COUNT := COLS * ROWS
# Доменные id фракций карты (отдельное пространство имён от боевых id в combat/factions.gd).
const IND := 0    # Индустриальный союз (юг)
const COLLECTIVE := 1  # Коллектив (север)
const HEIR := 2   # Наследники (средний запад)
const CONTESTED := -1
const BASE_STRENGTH := {0: 68, 1: 68, 2: 54, -1: 30}
const NAMES := ["Сев. порт", "Пепелище", "Грибной шов", "Старые машины", "Западные копи", "Перевал", "Речной узел", "Пепельная степь", "Южный рынок", "Заводской район", "Доки", "Свободные земли"]
const INITIAL := [1, 1, 1, 1, 2, 2, -1, 0, 0, 0, 0, 0]

var territories: Array = []
var week: int = 0

func _init() -> void:
	_build_default()

func _build_default() -> void:
	territories.clear()
	week = 0
	for i in range(COUNT):
		var row: int = floori(float(i)/float(COLS))
		var col: int = i % COLS
		var neighbors: Array[int] = []
		for delta in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var nr: int = row + delta[0]
			var nc: int = col + delta[1]
			if nr >= 0 and nr < ROWS and nc >= 0 and nc < COLS:
				neighbors.append(nr * COLS + nc)
		var faction: int = INITIAL[i]
		territories.append({
			"id": i,
			"name": NAMES[i],
			"controller": faction,
			"strength": int(BASE_STRENGTH[faction]) + ((i * 37) % 23) - 11,
			"neighbors": neighbors,
			"cooldown": 0,
		})

func controller_of(id: int) -> int:
	return int(territories[id]["controller"])

func strength_of(id: int) -> int:
	return int(territories[id]["strength"])

func counts() -> Dictionary:
	var result := {}
	for t in territories:
		var f: int = int(t["controller"])
		result[f] = int(result.get(f, 0)) + 1
	return result

## Один ход войны. Возвращает id захваченных территорий за эту неделю.
func tick_week() -> Array:
	week += 1
	for t in territories:
		if int(t["cooldown"]) > 0:
			t["cooldown"] = int(t["cooldown"]) - 1
		var base: int = int(BASE_STRENGTH[int(t["controller"])]) + (((int(t["id"]) * 13) % 17) - 8)
		var strength: int = int(t["strength"])
		if strength < base:
			strength = mini(base, strength + 6)
		elif strength > base:
			strength = maxi(base, strength - 2)
		t["strength"] = strength
	var planned: Array = []
	for t in territories:
		var faction: int = int(t["controller"])
		if faction == CONTESTED:
			continue
		for n_id in t["neighbors"]:
			var target: Dictionary = territories[n_id]
			var gate: bool = ((int(t["id"]) * 31 + week * 17 + int(n_id) * 7) % 10) < 6
			if int(target["controller"]) != faction and int(target["cooldown"]) == 0 and int(t["strength"]) > int(target["strength"]) + 16 and gate:
				planned.append([int(n_id), faction, int(t["id"])])
				break
	var captured: Array = []
	var taken: Dictionary = {}
	for entry in planned:
		var target_id: int = entry[0]
		if target_id in taken:
			continue
		taken[target_id] = true
		var target: Dictionary = territories[target_id]
		target["controller"] = int(entry[1])
		target["strength"] = maxi(15, int(int(target["strength"]) * 0.7))
		target["cooldown"] = 3
		var source: Dictionary = territories[int(entry[2])]
		source["strength"] = maxi(15, int(source["strength"]) - 8)
		captured.append(target_id)
	return captured

## Влияние исхода операции игрока на карту. Победа передаёт целевую территорию
## фракции-заказчику и ослабляет соседних противников; неудача истощает регион.
func apply_operation(territory_id: int, outcome: int, contractor_faction: int = IND) -> void:
	if territory_id < 0 or territory_id >= COUNT:
		return
	var beneficiary := contractor_faction if contractor_faction in [IND, COLLECTIVE, HEIR] else IND
	var target: Dictionary = territories[territory_id]
	if outcome == MissionResult.OUTCOME_VICTORY:
		target["controller"] = beneficiary
		target["cooldown"] = 3
		target["strength"] = mini(95, int(target["strength"]) + 15)
		for n_id in target["neighbors"]:
			var neighbor: Dictionary = territories[int(n_id)]
			if int(neighbor["controller"]) != beneficiary:
				neighbor["strength"] = maxi(10, int(neighbor["strength"]) - 10)
	elif outcome == MissionResult.OUTCOME_RETREAT:
		target["strength"] = maxi(10, int(target["strength"]) - 5)
	else:
		target["strength"] = maxi(10, int(target["strength"]) - 15)
		target["cooldown"] = 0

## Плата растёт с оценкой силы целевого гарнизона и не выходит за предсказуемый диапазон.
static func contract_reward_for_strength(strength: int) -> int:
	return 150 + clampi(strength, 0, 100) * 2

## Каждая сила предлагает контракт против слабейшего доступного соседа на фронте.
## После первых двух операций тип задания зависит от сектора: извлечение,
## спасение или устранение цели. Закрытые типы остаются запасом до их открытия.
func contracts(max_operation_index: int = 1) -> Array:
	var offers: Array = []
	for contractor in [IND, COLLECTIVE, HEIR]:
		var best_open: Dictionary = {}
		var best_open_strength := 101
		var best_locked: Dictionary = {}
		var best_locked_strength := 101
		for source in territories:
			if int(source["controller"]) != contractor:
				continue
			for n_id in source["neighbors"]:
				var target: Dictionary = territories[int(n_id)]
				var target_faction := int(target["controller"])
				if target_faction == contractor or target_faction == CONTESTED:
					continue
				var target_row: int = floori(float(n_id)/float(COLS))
				var operation_index: int = 1 if target_row == 0 else 0
				if max_operation_index >= 2 and target_row == 1:
					operation_index = 2+posmod(int(n_id)+contractor,3)
				var offer := {
					"territory_id": int(n_id),
					"territory_name": str(target["name"]),
					"target_strength": int(target["strength"]),
					"contract_reward": contract_reward_for_strength(int(target["strength"])),
					"target_faction": target_faction,
					"contractor_faction": contractor,
					"frontier_name": str(source["name"]),
					"operation_index": operation_index,
				}
				var strength := int(target["strength"])
				if operation_index <= max_operation_index:
					if best_open.is_empty() or strength < best_open_strength:
						best_open = offer
						best_open_strength = strength
				elif best_locked.is_empty() or strength < best_locked_strength:
					best_locked = offer
					best_locked_strength = strength
		if not best_open.is_empty():
			offers.append(best_open)
		elif not best_locked.is_empty():
			offers.append(best_locked)
	offers.sort_custom(func(a, b) -> bool:
		if int(a["target_strength"]) == int(b["target_strength"]):
			return int(a["contractor_faction"]) < int(b["contractor_faction"])
		return int(a["target_strength"]) < int(b["target_strength"])
	)
	return offers

func serialize_controllers() -> Array:
	var out: Array = []
	for t in territories:
		out.append(int(t["controller"]))
	return out

func serialize_strengths() -> Array:
	var out: Array = []
	for t in territories:
		out.append(int(t["strength"]))
	return out

func deserialize(controllers: Array, strengths: Array, week_in: int) -> bool:
	if controllers.size() != COUNT or strengths.size() != COUNT:
		return false
	for i in range(COUNT):
		territories[i]["controller"] = int(controllers[i])
		territories[i]["strength"] = int(strengths[i])
		territories[i]["cooldown"] = 0
	week = week_in
	return true
