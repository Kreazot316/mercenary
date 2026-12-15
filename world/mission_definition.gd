extends RefCounted

## Описание операции как данные: точки, времена, тексты. Сцена боя и HUD читают
## определение вместо захардкоженных констант конкретной миссии.

var mission_id: String = "relay07"
var code: String = "07"
var title: String = "07 / УЗЕЛ СВЯЗИ"
var objective_label: String = "ТЕРМИНАЛ"
var objective_verb: String = "НАЧАТЬ ЗАГРУЗКУ"
var objective_goal: String = "ДОЙТИ ДО ТЕРМИНАЛА"
var objective_point := Vector3(0, 0, 3.8)
var exit_point := Vector3(0, 0, 20)
var panel_point := Vector3(-9, 0, 4)
var panel_enabled: bool = true
var objective_time: float = 30.0
var defense_radius: float = 5.0
# Optional field-intelligence pickup. It can be collected at any stage of the
# operation and pays out with the extraction, even on a tactical retreat.
var intel_point := Vector3(-15, 0, 12)
var intel_reward: int = 250
# Global campaign faction paying for this contract (WorldMap faction id).
var contractor_faction: int = 0
# Campaign faction currently defending the selected territory (WorldMap faction id).
var target_faction: int = -1
# Offered completion fee; contracts based on stronger garrisons pay more.
var contract_reward: int = 0
# Территория глобальной карты, на которую влияет исход операции.
var territory_id: int = -1
