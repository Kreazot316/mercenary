extends Node

## Состояние компании между операциями (autoload `Campaign`).
## Держит ростер постоянных наёмников, деньги и счётчик выходов; применяет
## MissionResult после боя и (кроме smoke-прогонов) сохраняет всё в user://.
## Переживает перезагрузку сцены боя, поэтому потери не «перематываются» через Enter.

const Profile = preload("res://combat/mercenary.gd")
const Roster = preload("res://combat/roster.gd")
const MissionResult = preload("res://combat/mission_result.gd")
const Missions = preload("res://world/missions.gd")
const WorldMap = preload("res://campaign/world_map.gd")
const SAVE_PATH := "user://campaign.cfg"
# Версия формата сейва: при несовпадении кампания начинается заново, а не читается криво.
const SAVE_VERSION := 1
const SQUAD_SIZE := 4
const MAX_ROSTER := 8
const START_CREDITS := 500
const REWARD_VICTORY := 800
const REWARD_RETREAT := 200
const HEAL_COST := 150
const RECRUIT_COST := 300

const WEAPONS_BY_PATH := {
	"res://combat/rifle.tres": preload("res://combat/rifle.tres"),
	"res://combat/heavy.tres": preload("res://combat/heavy.tres"),
	"res://combat/long.tres": preload("res://combat/long.tres"),
	"res://combat/light.tres": preload("res://combat/light.tres"),
}

var roster: Array = []
var credits: int = START_CREDITS
var missions_done: int = 0
# Индекс следующей операции в каталоге Missions; продвижение — после победы.
var mission_index: int = 0
# Выбор брифинга на следующую операцию; -1 = идти по прогрессии побед.
var selected_mission_index: int = -1
var next_recruit: int = 1
# Война на глобальной карте идёт и без игрока: неделя на каждую операцию.
var world_map = WorldMap.new()
var _smoke: bool = false

func _ready() -> void:
	_smoke = "--smoke" in OS.get_cmdline_user_args()
	if _smoke or not FileAccess.file_exists(SAVE_PATH) or not load_campaign():
		reset_campaign()

func reset_campaign() -> void:
	roster = Roster.default_roster()
	credits = START_CREDITS
	missions_done = 0
	mission_index = 0
	selected_mission_index = -1
	next_recruit = 1
	world_map = WorldMap.new()

func battle_mission_index() -> int:
	return selected_mission_index if selected_mission_index >= 0 else mission_index

func current_definition() -> Resource:
	return Missions.by_index(battle_mission_index())

## Лечение между операциями. DOWNED в ростер попадает только из старых сейвов;
## живые раненые после боя имеют статус WOUNDED.
func buy_heal(stable_id: String) -> bool:
	var p: Resource = profile_by_id(stable_id)
	if p == null:
		return false
	if p.status != Profile.STATUS_WOUNDED and p.status != Profile.STATUS_DOWNED:
		return false
	if credits < HEAL_COST:
		return false
	credits -= HEAL_COST
	p.status = Profile.STATUS_FIT
	if not _smoke:
		save_campaign()
	return true

func buy_recruit() -> bool:
	if credits < RECRUIT_COST or roster.size() >= MAX_ROSTER:
		return false
	credits -= RECRUIT_COST
	roster.append(Roster.replacement(next_recruit))
	next_recruit += 1
	if not _smoke:
		save_campaign()
	return true

func profile_by_id(stable_id: String) -> Resource:
	for p in roster:
		if p.stable_id == stable_id:
			return p
	return null

func deployable() -> Array:
	var alive: Array = []
	for p in roster:
		if p.is_deployable():
			alive.append(p)
	return alive

## Отряд на операцию: первые SQUAD_SIZE дееспособных. Если дееспособных нет —
## компания фактически уничтожена, начинаем с чистого листа.
func deployed_squad() -> Array:
	var ready: Array = deployable()
	if ready.is_empty():
		reset_campaign()
		ready = deployable()
	return ready.slice(0, mini(SQUAD_SIZE, ready.size()))

## Применить итог боя к ростеру. Возвращает выплаченную награду.
func record_result(result: Resource) -> int:
	missions_done += 1
	if result.territory_id >= 0:
		world_map.apply_operation(result.territory_id, result.outcome)
	world_map.tick_week()
	if result.outcome == MissionResult.OUTCOME_VICTORY:
		if result.mission_index_used >= 0:
			mission_index = maxi(mission_index, result.mission_index_used + 1)
		else:
			mission_index += 1
	var reward: int = 0
	if result.outcome == MissionResult.OUTCOME_VICTORY:
		reward = REWARD_VICTORY
	elif result.outcome == MissionResult.OUTCOME_RETREAT:
		reward = REWARD_RETREAT
	result.reward = reward
	credits += reward
	for stable_id in result.participant_ids:
		var p: Resource = profile_by_id(stable_id)
		if p == null:
			continue
		p.missions += 1
		p.experience += int(result.shots_by_id.get(stable_id, 0)) / 10
		if stable_id in result.squad_lost:
			p.status = Profile.STATUS_DEAD
		elif stable_id in result.squad_wounded:
			# Лечение между операциями стоит денег; без денег ранение остаётся.
			if credits >= HEAL_COST:
				credits -= HEAL_COST
				p.status = Profile.STATUS_FIT
			else:
				p.status = Profile.STATUS_WOUNDED
	# Пополнение: компания не остаётся без отряда после гибели бойца.
	while deployable().size() < SQUAD_SIZE and roster.size() < MAX_ROSTER:
		roster.append(Roster.replacement(next_recruit))
		next_recruit += 1
	if not _smoke:
		save_campaign()
	return reward

func save_campaign() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("campaign", "version", SAVE_VERSION)
	cfg.set_value("campaign", "credits", credits)
	cfg.set_value("campaign", "missions_done", missions_done)
	cfg.set_value("campaign", "mission_index", mission_index)
	cfg.set_value("campaign", "next_recruit", next_recruit)
	cfg.set_value("world", "controllers", world_map.serialize_controllers())
	cfg.set_value("world", "strengths", world_map.serialize_strengths())
	cfg.set_value("world", "week", world_map.week)
	for i in range(roster.size()):
		var p: Resource = roster[i]
		var section := "profile_%d" % i
		cfg.set_value(section, "stable_id", p.stable_id)
		cfg.set_value(section, "display_name", p.display_name)
		cfg.set_value(section, "role", p.role)
		cfg.set_value(section, "accent", [p.accent.r, p.accent.g, p.accent.b, p.accent.a])
		cfg.set_value(section, "max_hp", p.max_hp)
		cfg.set_value(section, "speed", p.speed)
		cfg.set_value(section, "weapon_path", p.weapon_path)
		cfg.set_value(section, "status", p.status)
		cfg.set_value(section, "experience", p.experience)
		cfg.set_value(section, "kills", p.kills)
		cfg.set_value(section, "missions", p.missions)
	return cfg.save(SAVE_PATH) == OK

func load_campaign() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	if int(cfg.get_value("campaign", "version", 0)) != SAVE_VERSION:
		return false
	credits = int(cfg.get_value("campaign", "credits", START_CREDITS))
	missions_done = int(cfg.get_value("campaign", "missions_done", 0))
	mission_index = int(cfg.get_value("campaign", "mission_index", 0))
	next_recruit = int(cfg.get_value("campaign", "next_recruit", 1))
	var saved_controllers: Array = cfg.get_value("world", "controllers", [])
	var saved_strengths: Array = cfg.get_value("world", "strengths", [])
	world_map.deserialize(saved_controllers, saved_strengths, int(cfg.get_value("world", "week", 0)))
	roster.clear()
	var i := 0
	while cfg.has_section("profile_%d" % i):
		var section := "profile_%d" % i
		var p = Profile.new()
		p.stable_id = str(cfg.get_value(section, "stable_id", "unit_%d" % i))
		p.display_name = str(cfg.get_value(section, "display_name", "?"))
		p.role = str(cfg.get_value(section, "role", "Штурмовик"))
		var rgba: Array = cfg.get_value(section, "accent", [1.0, 1.0, 1.0, 1.0])
		p.accent = Color(rgba[0], rgba[1], rgba[2], rgba[3])
		p.max_hp = int(cfg.get_value(section, "max_hp", 100))
		p.speed = float(cfg.get_value(section, "speed", 5.2))
		p.weapon_path = str(cfg.get_value(section, "weapon_path", "res://combat/rifle.tres"))
		p.weapon_res = WEAPONS_BY_PATH.get(p.weapon_path, WEAPONS_BY_PATH["res://combat/rifle.tres"])
		p.status = int(cfg.get_value(section, "status", Profile.STATUS_FIT))
		p.experience = int(cfg.get_value(section, "experience", 0))
		p.kills = int(cfg.get_value(section, "kills", 0))
		p.missions = int(cfg.get_value(section, "missions", 0))
		roster.append(p)
		i += 1
	return not roster.is_empty()
