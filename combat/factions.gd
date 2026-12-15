extends RefCounted

## Фракции и матрица враждебности. Номер faction хранит сторону бойца;
## проверки «враг ли это» проходят через hostile(), чтобы разные государства
## оставались враждебными друг другу, а нейтралы — небоевыми.

const PLAYER := 0
const ENEMY := 1 # Индустриальный союз
const NEUTRAL := 2
const HEIR := 3 # Наследники
const COLLECTIVE := 4

static func is_combatant(faction: int) -> bool:
	return faction == PLAYER or faction == ENEMY or faction == HEIR or faction == COLLECTIVE

static func hostile(a: int, b: int) -> bool:
	return is_combatant(a) and is_combatant(b) and a != b

# Map IDs 0/1/2 are mapped to NPC sides; combat ID 0 stays reserved for the squad.
static func from_campaign_faction(faction: int) -> int:
	match faction:
		0:
			return ENEMY
		1:
			return COLLECTIVE
		2:
			return HEIR
		_:
			return ENEMY

static func accent_color(faction: int) -> Color:
	match faction:
		ENEMY:
			return Color("ffb347")
		COLLECTIVE:
			return Color("8fe08a")
		HEIR:
			return Color("9ed9ff")
		_:
			return Color("d8e6ee")
