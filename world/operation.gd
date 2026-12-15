extends Node3D

const B = preload("res://combat/balance.gd")
const S = preload("res://world/shapes.gd")
const Missions = preload("res://world/missions.gd")
const Factions = preload("res://combat/factions.gd")
enum Phase { APPROACH, DEFEND, EXTRACT }

var definition: Resource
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
@onready var game := get_parent()

func _init(definition_in: Resource = null):
	definition = definition_in if definition_in != null else Missions.relay07()
	title = definition.title
	objective_point = definition.objective_point
	exit_point = definition.exit_point
	panel_point = definition.panel_point
	for offset in [Vector3(-6,0,2.2), Vector3(-2,0,3.2), Vector3(6,0,2.2), Vector3(-4,0,-0.8), Vector3(4,0,-0.8), Vector3(-3,0,1.2), Vector3(1,0,2.2), Vector3(3,0,0.2)]:
		approach_points.append(objective_point + offset)

func _ready():
	var teal := Color("58fada")
	var orange := Color("ffac40")
	var consoles := [[objective_point, teal]]
	if definition.panel_enabled:
		consoles.append([panel_point, orange])
	for entry in consoles:
		var pos: Vector3 = entry[0]
		var color: Color = entry[1]
		var base: Vector3 = pos+Vector3(0,0,-0.97)
		S.box(self,base+Vector3.UP*0.68,Vector3(1.05,1.36,0.42),Color("192838"))
		S.box(self,base+Vector3(0,1.03,0.22),Vector3(0.85,0.46,0.04),color,true)
	for label in [objective_marker,exit_marker,panel_marker]:
		game.prepare_label(label)
		label.no_depth_test = true
		label.modulate = teal
		label.pixel_size = 0.00115
	objective_marker.position = objective_point+Vector3.UP*2.35
	panel_marker.position = panel_point+Vector3.UP*2
	panel_marker.modulate = orange
	exit_marker.position = exit_point+Vector3.UP*1.9
	objective_marker.text = "%s   /   %s" % [definition.code, definition.objective_label]
	panel_marker.text = "ПАНЕЛЬ ТРЕВОГИ"
	exit_marker.text = "ЭВАКУАЦИЯ"
	for center_radius in [[exit_point,B.EXIT_RADIUS],[objective_point,definition.defense_radius]]:
		var center: Vector3 = center_radius[0]
		var radius: float = center_radius[1]
		for i in range(40):
			var angle := TAU*i/40
			var tile := S.box(self,center+Vector3(sin(angle)*radius,0.02,cos(angle)*radius),Vector3(radius*0.1,0.02,0.08),teal,true)
			tile.rotation.y = angle

func interact():
	if phase != Phase.APPROACH:
		return
	if game.active.position.distance_to(objective_point)>B.USE_RADIUS:
		game.notice = "Подойдите к точке задания"
		game.notice_time = 1.4
		return
	phase = Phase.DEFEND
	raise_alarm()

func raise_alarm():
	alarm = true
	runner = null
	panel_time = 0

func report(observer, point: Vector3):
	if !alarm and definition.panel_enabled and !runner and observer.bot.group != 2:
		runner = observer
		panel_time = 0
	for other in game.units:
		if !other.alive or other.faction != Factions.ENEMY or other == observer:
			continue
		if other.bot.group == observer.bot.group and other.position.distance_to(observer.position)<=B.RADIO:
			other.bot.investigate(point,B.MEMORY)

func noise(source):
	if source.faction:
		return
	for other in game.units:
		if other.alive and other.faction == Factions.ENEMY and other.position.distance_to(source.position)<B.HEARING:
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

func tick(dt):
	detection = 0
	local = false
	for enemy in game.units:
		if enemy.faction != Factions.ENEMY or !enemy.alive:
			continue
		local = local or enemy.bot.memory > 0
		if enemy.bot.candidate == game.active:
			detection = maxf(detection,enemy.bot.recognition)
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
	if phase == Phase.DEFEND:
		defended = occupied(objective_point,definition.defense_radius)
		if defended:
			progress = minf(progress+dt,definition.objective_time)
		if progress>=definition.objective_time:
			phase = Phase.EXTRACT
	if phase == Phase.EXTRACT and occupied(exit_point,B.EXIT_RADIUS):
		won = true
		game.finished = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	objective_marker.visible = phase != Phase.EXTRACT
	exit_marker.visible = phase == Phase.EXTRACT
	panel_marker.visible = definition.panel_enabled and runner != null and !alarm
