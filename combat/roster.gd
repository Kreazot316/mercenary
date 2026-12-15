extends RefCounted

## Фабрика профилей: стартовый состав компании и пополнение после потерь.
## Единственное место со стартовыми именами/характеристиками (раньше — пять
## параллельных массивов в battle.gd).

const Profile = preload("res://combat/mercenary.gd")
const RIFLE = preload("res://combat/rifle.tres")
const HEAVY = preload("res://combat/heavy.tres")
const LONG = preload("res://combat/long.tres")
const LIGHT = preload("res://combat/light.tres")

const ROLE_STATS := {
	"Штурмовик": {"hp": 100, "speed": 5.2},
	"Пулемётчик": {"hp": 145, "speed": 4.2},
	"Снайпер": {"hp": 80, "speed": 4.85},
	"Разведчик": {"hp": 90, "speed": 6.35},
}
const ROLE_WEAPONS := {
	"Штурмовик": "res://combat/rifle.tres",
	"Пулемётчик": "res://combat/heavy.tres",
	"Снайпер": "res://combat/long.tres",
	"Разведчик": "res://combat/light.tres",
}
const RECRUIT_NAMES := ["Миран", "Саша", "Кира", "Добрыня", "Ульяна", "Фрол", "Злата", "Остап"]
const RECRUIT_ROLES := ["Штурмовик", "Пулемётчик", "Снайпер", "Разведчик"]
const RECRUIT_COLORS := ["ffb347", "c0e86e", "ff8fb2", "9be8ff", "e6d7ff", "ffd76e", "8fffc9", "ffa8a8"]

static func make_profile(stable_id: String, title: String, role: String, accent: Color, weapon: Resource, weapon_path: String) -> Resource:
	var p = Profile.new()
	p.stable_id = stable_id
	p.display_name = title
	p.role = role
	p.accent = accent
	p.speed = ROLE_STATS[role]["speed"]
	p.max_hp = ROLE_STATS[role]["hp"]
	p.weapon_res = weapon
	p.weapon_path = weapon_path
	return p

static func default_roster() -> Array:
	return [
		make_profile("vega", "Вега", "Штурмовик", Color("46ebd0"), RIFLE, "res://combat/rifle.tres"),
		make_profile("bastion", "Бастион", "Пулемётчик", Color("ffc352"), HEAVY, "res://combat/heavy.tres"),
		make_profile("iney", "Иней", "Снайпер", Color("ab96ff"), LONG, "res://combat/long.tres"),
		make_profile("echo", "Эхо", "Разведчик", Color("71caff"), LIGHT, "res://combat/light.tres"),
	]

static func replacement(index: int) -> Resource:
	var role: String = RECRUIT_ROLES[(index - 1) % RECRUIT_ROLES.size()]
	var path: String = ROLE_WEAPONS[role]
	var weapon: Resource = load(path)
	return make_profile("recruit_%03d" % index, RECRUIT_NAMES[(index - 1) % RECRUIT_NAMES.size()], role, Color(RECRUIT_COLORS[(index - 1) % RECRUIT_COLORS.size()]), weapon, path)
