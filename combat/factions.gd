extends RefCounted

## Фракции и матрица враждебности. Бинарное faction 0/1 остаётся полем бойца,
## но все проверки «враг ли это» теперь идут через hostile(): нейтралы и
## некомбатанты не являются целями и не наносят урона.

const PLAYER := 0
const ENEMY := 1
const NEUTRAL := 2

static func is_combatant(faction: int) -> bool:
	return faction == PLAYER or faction == ENEMY

static func hostile(a: int, b: int) -> bool:
	return is_combatant(a) and is_combatant(b) and a != b
