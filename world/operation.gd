extends Node3D

const B = preload("res://combat/balance.gd")
const S = preload("res://world/shapes.gd")
const Missions = preload("res://world/missions.gd")
const Definition = preload("res://world/mission_definition.gd")
const Factions = preload("res://combat/factions.gd")
const Fighter = preload("res://combat/fighter.tscn")
const RefugeeController = preload("res://combat/civilian.gd")
enum Phase { APPROACH, DEFEND, EXTRACT }

var definition: RefCounted
var title: String = ""
var objective_point := Vector3.ZERO
var exit_point := Vector3.ZERO
var panel_point := Vector3.ZERO
# Подходы врагов при общей тревоге: смещения вокруг точки задания (порядок = номер бота).
var approach_points: Array[Vector3] = []
var phase := Phase.APPROACH
var alarm := false
var progress := 0.0
var defended := false
var won := false
var runner
var panel_time := 0.0
var detection := 0.0
var local := false
var objective_marker := Label3D.new()
var exit_marker := Label3D.new()
var panel_marker := Label3D.new()
var intel_marker := Label3D.new()
var intel_recovered := false
var objective_recovered := false
var intel_cache: Node3D
var intel_pulse := 0.0
var detonation_left := 0.0
var objective_target
var rescue_target
var rescue_gate: Array[Node3D] = []
var rescue_released := false
@onready var game := get_parent()

func _init(definition_in: RefCounted = null):
	definition = definition_in if definition_in != null else Missions.relay07()
	title = definition.title
	objective_point = definition.objective_point
	exit_point = definition.exit_point
	panel_point = definition.panel_point
	for offset in [Vector3(-6,0,2.2), Vector3(-2,0,3.2), Vector3(6,0,2.2), Vector3(-4,0,-0.8), Vector3(4,0,-0.8), Vector3(-3,0,1.2), Vector3(1,0,2.2), Vector3(3,0,0.2)]:
		approach_points.append(objective_point + offset)

func _build_console(pos: Vector3, color: Color) -> void:
	var base: Vector3 = pos+Vector3(0,0,-0.97)
	S.box(self,base+Vector3.UP*0.68,Vector3(1.05,1.36,0.42),Color("192838"))
	S.box(self,base+Vector3(0,1.03,0.22),Vector3(0.85,0.46,0.04),color,true)
	S.box(self,base+Vector3(-0.39,0.29,0.24),Vector3(0.12,0.26,0.05),Color("425c6b"))
	var console_light := OmniLight3D.new()
	console_light.position = pos+Vector3(0,1.7,0)
	console_light.light_color = color
	console_light.light_energy = 1.15
	console_light.omni_range = 5.5
	console_light.shadow_enabled = false
	add_child(console_light)

func _build_primary_object() -> void:
	if definition.objective_type == Definition.TYPE_RECOVER:
		S.box(self,objective_point+Vector3.UP*0.28,Vector3(1.0,0.48,0.82),Color("26394a"))
		S.box(self,objective_point+Vector3.UP*0.58,Vector3(0.74,0.14,0.58),Color("57f5d6"),true)
		S.box(self,objective_point+Vector3(0,0.68,-0.3),Vector3(0.52,0.12,0.035),Color("10202d"))
	elif definition.objective_type == Definition.TYPE_RESCUE:
		for side in [-1,1]:
			S.box(self,objective_point+Vector3(side*0.9,1.15,0),Vector3(0.12,2.3,1.6),Color("40515d"))
		S.box(self,objective_point+Vector3(0,2.25,0),Vector3(1.9,0.12,1.6),Color("263746"))
		for bar in [-0.5,0,0.5]:
			var gate_bar := S.box(self,objective_point+Vector3(bar,1.1,-0.75),Vector3(0.07,2.0,0.07),Color("829398"))
			rescue_gate.append(gate_bar)

func _ready():
	var teal := Color("58fada")
	var orange := Color("ffac40")
	if definition.objective_type in [Definition.TYPE_HOLD,Definition.TYPE_SABOTAGE]:
		_build_console(objective_point,teal)
		if definition.panel_enabled:
			_build_console(panel_point,orange)
	else:
		_build_primary_object()
	intel_cache = Node3D.new()
	intel_cache.position = definition.intel_point
	add_child(intel_cache)
	S.box(intel_cache,Vector3(0,0.08,0),Vector3(1.2,0.16,0.9),Color("26394a"))
	S.box(intel_cache,Vector3(0,0.37,0),Vector3(0.9,0.46,0.67),Color("182a3b"))
	S.box(intel_cache,Vector3(0,0.65,-0.16),Vector3(0.66,0.34,0.035),Color("10202d"))
	S.box(intel_cache,Vector3(0,0.65,-0.135),Vector3(0.52,0.22,0.025),teal,true)
	S.box(intel_cache,Vector3(-0.49,0.38,0),Vector3(0.12,0.22,0.12),orange,true)
	S.box(intel_cache,Vector3(0.49,0.38,0),Vector3(0.12,0.22,0.12),teal,true)
	var intel_light := OmniLight3D.new()
	intel_light.position = Vector3(0,1.1,0)
	intel_light.light_color = teal
	intel_light.light_energy = 0.9
	intel_light.omni_range = 4.0
	intel_light.shadow_enabled = false
	intel_cache.add_child(intel_light)
	for i in range(24):
		var angle := TAU*float(i)/24.0
		var tile := S.box(intel_cache,Vector3(sin(angle)*0.82,0.025,cos(angle)*0.82),Vector3(0.24,0.025,0.055),teal,true)
		tile.rotation.y = angle
	for label in [objective_marker,exit_marker,panel_marker,intel_marker]:
		game.prepare_label(label)
		label.no_depth_test = true
		label.modulate = teal
		label.pixel_size = 0.00115
	objective_marker.position = objective_point+Vector3.UP*2.35
	panel_marker.position = panel_point+Vector3.UP*2
	panel_marker.modulate = orange
	exit_marker.position = exit_point+Vector3.UP*1.9
	intel_marker.position = definition.intel_point+Vector3.UP*1.8
	intel_marker.modulate = Color("8fffe9")
	objective_marker.text = "%s   /   %s" % [definition.code,definition.objective_label]
	exit_marker.text = "ЭВАКУАЦИЯ"
	if definition.objective_type == Definition.TYPE_SABOTAGE:
		exit_marker.text = "ЭВАКУАЦИЯ   /   ДО ВЗРЫВА"
	elif definition.objective_type == Definition.TYPE_RESCUE:
		exit_marker.text = "ЭВАКУАЦИЯ СВЯЗИСТА"
	panel_marker.text = "ПАНЕЛЬ ТРЕВОГИ"
	intel_marker.text = "ДАННЫЕ   /   +%d кр." % definition.intel_reward
	var objective_radius: float = definition.defense_radius if definition.objective_type in [Definition.TYPE_HOLD,Definition.TYPE_SABOTAGE] else B.USE_RADIUS
	for center_radius in [[exit_point,B.EXIT_RADIUS],[objective_point,objective_radius]]:
		var center: Vector3 = center_radius[0]
		var radius: float = center_radius[1]
		for i in range(40):
			var angle := TAU*i/40
			var tile := S.box(self,center+Vector3(sin(angle)*radius,0.02,cos(angle)*radius),Vector3(radius*0.1,0.02,0.08),teal,true)
			tile.rotation.y = angle

func spawn_rescue_target() -> void:
	if definition.objective_type != Definition.TYPE_RESCUE or rescue_target != null:
		return
	var hostage = Fighter.instantiate()
	hostage.position = definition.objective_point
	hostage.accent = Color("a8c5d7")
	hostage.noncombatant = true
	hostage.speed = 3.4
	game.add_child(hostage)
	game.units.append(hostage)
	hostage.setup(game,90,"Связист",Factions.NEUTRAL,null)
	hostage.controller = RefugeeController.new()
	hostage.controller.home = definition.objective_point
	hostage.rotation.y = PI
	rescue_target = hostage

func register_objective_target(target: Node3D) -> void:
	objective_target = target

func _begin_extraction() -> void:
	phase = Phase.EXTRACT
	if definition.objective_type == Definition.TYPE_SABOTAGE:
		detonation_left = definition.detonation_time
		game.notice = "Заряд установлен · покиньте сектор"
		game.notice_time = 2.2
	elif definition.objective_type == Definition.TYPE_HOLD:
		game.notice = "Загрузка завершена · к эвакуации"
		game.notice_time = 2.2

func interact():
	if !intel_recovered and game.active.position.distance_to(definition.intel_point) <= B.USE_RADIUS:
		intel_recovered = true
		intel_cache.hide()
		intel_marker.hide()
		game.notice = "Разведданные извлечены · премия %d кр." % definition.intel_reward
		game.notice_time = 2.2
		game.say(game.active,"Пакет данных у меня.",false)
		return
	if phase != Phase.APPROACH:
		return
	if definition.objective_type == Definition.TYPE_ELIMINATE:
		game.notice = "Устраните командира гарнизона"
		game.notice_time = 1.5
		return
	if game.active.position.distance_to(objective_point)>B.USE_RADIUS:
		game.notice = "Подойдите к точке задания или заберите данные"
		game.notice_time = 1.4
		return
	match definition.objective_type:
		Definition.TYPE_RECOVER:
			objective_recovered = true
			raise_alarm()
			_begin_extraction()
			game.say(game.active,"Носитель у меня. Уходим.",true)
		Definition.TYPE_RESCUE:
			if rescue_target == null or !rescue_target.alive:
				game.notice = "Связист не отвечает"
				game.notice_time = 1.5
				return
			rescue_released = true
			for gate_bar in rescue_gate:
				if is_instance_valid(gate_bar):
					gate_bar.queue_free()
			rescue_gate.clear()
			raise_alarm()
			_begin_extraction()
			game.say(game.active,"Связист освобождён. К точке эвакуации!",true)
		_:
			phase = Phase.DEFEND
			raise_alarm()

func raise_alarm():
	alarm = true
	runner = null
	panel_time = 0

func report(observer, point: Vector3):
	if observer.faction == Factions.PLAYER or !Factions.is_combatant(observer.faction):
		return
	if !alarm and definition.panel_enabled and !runner and observer.bot.group != 2:
		runner = observer
		panel_time = 0
	for other in game.units:
		if !other.alive or other.faction != observer.faction or other == observer:
			continue
		if other.bot.group == observer.bot.group and other.position.distance_to(observer.position)<=B.RADIO:
			other.bot.investigate(point,B.MEMORY)

func noise(source):
	if !Factions.is_combatant(source.faction):
		return
	for other in game.units:
		if !other.alive or !Factions.hostile(source.faction,other.faction):
			continue
		if other.position.distance_to(source.position)<B.HEARING:
			var rough: Vector3 = source.position + Vector3(randf_range(-3,3),0,randf_range(-3,3))
			other.bot.investigate(rough,3.8)

func can_retreat() -> bool:
	# Отступить можно, пока кто-то из своих жив да стоит в зоне эвакуации.
	return phase != Phase.EXTRACT and occupied(exit_point,B.EXIT_RADIUS)

func occupied(point: Vector3, radius: float) -> bool:
	for member in game.squad:
		if member.alive and !member.downed and member.position.distance_to(point) <= radius:
			return true
	return false

func _escort_reached_extraction() -> bool:
	if definition.objective_type != Definition.TYPE_RESCUE:
		return true
	return rescue_released and rescue_target != null and rescue_target.alive and rescue_target.position.distance_to(exit_point) <= B.EXIT_RADIUS

func tick(dt):
	detection = 0
	local = false
	intel_pulse += dt
	if !intel_recovered and intel_cache != null:
		intel_cache.scale = Vector3.ONE * (1.0 + sin(intel_pulse * 2.2) * 0.025)
	if definition.objective_type == Definition.TYPE_ELIMINATE and phase == Phase.APPROACH and objective_target != null and !objective_target.alive:
		raise_alarm()
		_begin_extraction()
		game.say(game.active,"Командир устранён. Отходим.",true)
	if runner:
		if !runner.alive:
			runner = null
			panel_time = 0
		elif definition.panel_enabled and runner.position.distance_to(panel_point)<1.15:
			panel_time += dt
			if panel_time>=B.PANEL_TIME:
				raise_alarm()
		else:
			panel_time = 0
	for enemy in game.units:
		if !enemy.alive or enemy.faction == Factions.PLAYER or !Factions.is_combatant(enemy.faction):
			continue
		local = local or enemy.bot.memory > 0
		if enemy.bot.candidate == game.active:
			detection = maxf(detection,enemy.bot.recognition)
	if phase == Phase.DEFEND:
		defended = occupied(objective_point,definition.defense_radius)
		if defended:
			progress = minf(progress+dt,definition.objective_time)
		if progress>=definition.objective_time:
			_begin_extraction()
	if phase == Phase.EXTRACT:
		if definition.objective_type == Definition.TYPE_SABOTAGE and detonation_left > 0.0:
			detonation_left = maxf(0.0,detonation_left-dt)
			if detonation_left <= 0.0 and !(occupied(exit_point,B.EXIT_RADIUS) and _escort_reached_extraction()):
				game.finished = true
				game.notice = "Заряд сдетонировал · отряд не успел эвакуироваться"
				game.notice_time = 3.0
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if occupied(exit_point,B.EXIT_RADIUS) and _escort_reached_extraction():
			won = true
			game.finished = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	objective_marker.visible = phase != Phase.EXTRACT
	exit_marker.visible = phase == Phase.EXTRACT
	panel_marker.visible = definition.panel_enabled and runner != null and !alarm
	intel_marker.visible = !intel_recovered
	if definition.objective_type == Definition.TYPE_ELIMINATE and objective_target != null and objective_target.alive:
		objective_marker.position = objective_target.position+Vector3.UP*2.35
