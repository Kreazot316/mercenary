extends RefCounted

## Итог одной операции: что бой сообщает кампании на выходе.
## Данные, а не узлы сцены — так результат можно сохранять и показывать на экране итогов.

# Исходы константами, а не enum — по той же причине, что в mercenary.gd.
const OUTCOME_VICTORY := 0
const OUTCOME_DEFEAT := 1
const OUTCOME_RETREAT := 2

var outcome: int = OUTCOME_DEFEAT
var enemies_killed: int = 0
var duration: float = 0.0
var reward: int = 0
var contract_reward: int = 0 # Номинал, показанный в брифинге.
var contract_paid: int = 0 # Фактическая выплата с учётом исхода и репутации.
var intel_recovered: bool = false
var bonus_reward: int = 0
var mission_index_used: int = -1
var territory_id: int = -1
var contractor_faction: int = 0
var target_faction: int = -1
var reputation_changes: Dictionary = {}
var participant_ids: Array[String] = []
var squad_lost: Array[String] = []
var squad_wounded: Array[String] = []
var shots_by_id: Dictionary = {}

func is_victory() -> bool:
	return outcome == OUTCOME_VICTORY
