extends Node3D

const B = preload("res://combat/balance.gd")
const S = preload("res://world/shapes.gd")
const TERMINAL = Vector3(0,0,3.8)
const EXIT = Vector3(0,0,20)
const PANEL = Vector3(-9,0,4)
enum Phase { APPROACH, DEFEND, EXTRACT }
var phase := Phase.APPROACH
var alarm := false
var progress := 0.0
var defended := false
var won := false
var runner
var panel_time := 0.0
var detection := 0.0
var local := false
var terminal_label := Label3D.new()
var exit_label := Label3D.new()
var panel_label := Label3D.new()
@onready var game := get_parent()

func _ready():
	var teal := Color("58fada")
	var orange := Color("ffac40")
	for pos in [TERMINAL,PANEL]:
		var color := teal if pos == TERMINAL else orange
		var base: Vector3 = pos+Vector3(0,0,-0.97)
		S.box(self,base+Vector3.UP*0.68,Vector3(1.05,1.36,0.42),Color("192838"))
		S.box(self,base+Vector3(0,1.03,0.22),Vector3(0.85,0.46,0.04),color,true)
	for label in [terminal_label,exit_label,panel_label]:
		game.prepare_label(label)
		label.no_depth_test = true
		label.modulate = teal
		label.pixel_size = 0.00115
	terminal_label.position = TERMINAL+Vector3.UP*2.35
	panel_label.position = PANEL+Vector3.UP*2
	panel_label.modulate = orange
	exit_label.position = EXIT+Vector3.UP*1.9
	terminal_label.text = "07   /   ТЕРМИНАЛ"
	panel_label.text = "ПАНЕЛЬ ТРЕВОГИ"
	exit_label.text = "ЭВАКУАЦИЯ"
	for center in [EXIT,TERMINAL]:
		var radius := B.EXIT_RADIUS if center == EXIT else B.DEFENSE_RADIUS
		for i in range(40):
			var angle := TAU*i/40
			var tile := S.box(self,center+Vector3(sin(angle)*radius,0.02,cos(angle)*radius),Vector3(radius*0.1,0.02,0.08),teal,true)
			tile.rotation.y = angle

func interact():
	if phase != Phase.APPROACH:
		return
	if game.active.position.distance_to(TERMINAL)>B.USE_RADIUS:
		game.notice = "Подойдите к терминалу"
		game.notice_time = 1.4
		return
	phase = Phase.DEFEND
	raise_alarm()

func raise_alarm():
	alarm = true
	runner = null
	panel_time = 0

func report(observer, point: Vector3):
	if !alarm and !runner and observer.bot.group != 2:
		runner = observer
		panel_time = 0
	for other in game.units:
		if !other.alive or !other.faction or other == observer:
			continue
		if other.bot.group == observer.bot.group and other.position.distance_to(observer.position)<=B.RADIO:
			other.bot.investigate(point,B.MEMORY)

func noise(source):
	if source.faction:
		return
	for other in game.units:
		if other.alive and other.faction and other.position.distance_to(source.position)<B.HEARING:
			var rough: Vector3 = source.position + Vector3(randf_range(-3,3),0,randf_range(-3,3))
			other.bot.investigate(rough,3.8)

func can_retreat() -> bool:
	# Отступить можно, пока кто-то из своих жив да стоит в зоне эвакуации.
	return phase != Phase.EXTRACT and occupied(EXIT,B.EXIT_RADIUS)

func occupied(point: Vector3, radius: float) -> bool:
	for member in game.squad:
		if member.alive and !member.downed and member.position.distance_to(point) <= radius:
			return true
	return false

func tick(dt):
	detection = 0
	local = false
	for enemy in game.units:
		if !enemy.faction or !enemy.alive:
			continue
		local = local or enemy.bot.memory > 0
		if enemy.bot.candidate == game.active:
			detection = maxf(detection,enemy.bot.recognition)
	if runner:
		if !runner.alive:
			runner = null
			panel_time = 0
		elif runner.position.distance_to(PANEL)<1.15:
			panel_time += dt
			if panel_time>=B.PANEL_TIME:
				raise_alarm()
		else:
			panel_time = 0
	if phase == Phase.DEFEND:
		defended = occupied(TERMINAL,B.DEFENSE_RADIUS)
		if defended:
			progress = minf(progress+dt,B.TERMINAL_TIME)
		if progress>=B.TERMINAL_TIME:
			phase = Phase.EXTRACT
	if phase == Phase.EXTRACT and occupied(EXIT,B.EXIT_RADIUS):
		won = true
		game.finished = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	terminal_label.visible = phase != Phase.EXTRACT
	exit_label.visible = phase == Phase.EXTRACT
	panel_label.visible = runner != null and !alarm
