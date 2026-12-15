extends Resource

## Постоянный профиль наёмника. Живёт вне сцены боя: стабильный id не зависит
## от позиции в отряде, статус/убийства/операции переживают перезапуск сцены боя.

# Статусы вынесены в константы: доступ Profile.STATUS_* через preload надёжнее, чем enum.
const STATUS_FIT := 0
const STATUS_WOUNDED := 1
const STATUS_DOWNED := 2
const STATUS_DEAD := 3

@export var stable_id: String = ""
@export var display_name: String = ""
@export var role: String = ""
@export var accent: Color = Color.WHITE
@export var max_hp: int = 100
@export var speed: float = 5.2
@export var weapon_path: String = "res://combat/rifle.tres"

var weapon_res: Resource
var status: int = STATUS_FIT
var experience: int = 0
var kills: int = 0
var missions: int = 0

func is_deployable() -> bool:
	return status != STATUS_DEAD and status != STATUS_DOWNED

func veteran_rank() -> int:
	# Три небольших ступени роста вместо тяжёлого дерева навыков.
	return clampi(int(float(experience) / 35.0), 0, 3)

func effective_max_hp() -> int:
	return max_hp + veteran_rank() * 5

func deployment_hp() -> int:
	# Раненый выходит в бой ослабленным: долечивание — между операциями, за деньги.
	var effective_hp := effective_max_hp()
	if status == STATUS_WOUNDED or status == STATUS_DOWNED:
		return int(float(effective_hp) * 0.7)
	return effective_hp
