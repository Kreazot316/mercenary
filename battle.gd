extends Node3D

const Operation = preload("res://world/operation.gd")
var mission := Operation.new()
const Spacing = preload("res://combat/spacing.gd")
const Tracer = preload("res://world/tracer.gd")
const Arena = preload("res://world/arena.gd")
const S = preload("res://world/shapes.gd")
const Fighter = preload("res://combat/fighter.tscn")
const HUD = preload("res://ui/hud.gd")
const RIFLE = preload("res://combat/rifle.tres")
const GEAR = [RIFLE,preload("res://combat/heavy.tres"),preload("res://combat/long.tres"),preload("res://combat/light.tres")]
const ROLES = ["Штурмовик","Пулемётчик","Снайпер","Разведчик"]
const HEALTH = [100,145,80,90]
const SPEED = [5.2,4.2,4.85,6.35]
const COLORS = [Color("46ebd0"),Color("ffc352"),Color("ab96ff"),Color("71caff")]
const NAMES = ["Вега","Бастион","Иней","Эхо"]

var handoff := 0.0
var origin := Vector3.ZERO
var speech := ""
var speaker
var speech_time := 0.0
var hold_labels := []
var hold_rings := []
var target_labels := []
var recipients := []
var navigation_ready := false
var formation_timer := 0.0
var formation_origin := Vector3.ZERO
var formation_basis := Basis.IDENTITY
var hud := HUD.new()
var units := []
var squad := []
var active
var driver := preload("res://combat/player.gd").new()
var enemies := 8
var finished := false
var menu := false
var pending := -1
var block_fire := false
var marker := Node3D.new()
var notice := ""
var notice_time := 0.0

func _ready():
	# Keep the layout usable if an open editor saves old window defaults.
	var window := get_window()
	if window.content_scale_mode == Window.CONTENT_SCALE_MODE_DISABLED:
		window.content_scale_size = Vector2i(1280,720)
		window.content_scale_factor = 1.0
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	add_child(Arena.new())
	add_child(mission)
	for i in range(Arena.SPAWNS.size()):
		var u = Fighter.instantiate()
		add_child(u)
		units.append(u)
		u.position = Arena.SPAWNS[i]
		if i < 4:
			squad.append(u)
			u.role = ROLES[i]
			u.max_hp = HEALTH[i]
			u.hp = u.max_hp
			u.speed = SPEED[i]
			u.accent = COLORS[i]
			var tag := Label3D.new()
			tag.text = "◇  "+NAMES[i]
			tag.modulate = u.accent
			prepare_label(tag)
			hold_labels.append(tag)
			u.setup(self,i,NAMES[i],0,GEAR[i])
		else:
			u.setup(self,i,"Дрон %d" % i,1,RIFLE)
			u.rotation.y = PI
			u.bot.configure_patrol(u.position,i-4)
	select_unit(squad[0])
	add_child(marker)
	for i in range(12):
		var angle := TAU*i/12
		var piece := S.box(marker,Vector3(sin(angle),0.05,cos(angle))*0.7,Vector3(0.28,0.04,0.09),Color("49fff2"),true)
		piece.rotation.y = angle
	S.box(marker,Vector3(0,0.55,0),Vector3(0.055,1.1,0.055),Color("49fff2"),true)
	marker.hide()
	for member in squad:
		var ring := marker.duplicate() as Node3D
		ring.scale = Vector3(0.85,0.12,0.85)
		add_child(ring)
		hold_rings.append(ring)
		var target_label := Label3D.new()
		target_label.text = "▽  ЦЕЛЬ"
		target_label.modulate = Color("ff8264")
		prepare_label(target_label)
		target_labels.append(target_label)
	add_child(hud)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if "--smoke" in OS.get_cmdline_user_args():
		smoke_test()

func prepare_label(tag: Label3D):
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.fixed_size = true
	tag.pixel_size = 0.0015
	tag.font_size = 28
	tag.hide()
	add_child(tag)

func say(u, line: String, important := false):
	if u.faction or (important and speech_time > 2.25):
		return
	if !important and (u.speech_delay > 0 or speech_time > 0.75):
		return
	u.speech_delay = 4
	speech_time = 2.6
	speaker = u
	speech = line

func end_attack(u):
	u.order = u.Order.FOLLOW
	u.marked = null
	u.lost_time = 0
	notice = "Атака завершена · Следовать"
	notice_time = 1.4

func select_unit(u):
	if !u.alive or active == u or finished:
		return
	if active:
		origin = active.position
		handoff = 1.6
		active.possess(active.bot)
		say(u,["Беру командование.","Прикрою группу.","Держу дальний сектор.","Иду первым."][squad.find(u)],true)
	active = u
	formation_timer = 0
	formation_basis = u.basis
	formation_origin = u.position
	active.possess(driver)
	pending = -1
	menu = false

func casualty(unit):
	recipients.erase(unit)
	if unit.faction:
		enemies -= 1
		var survivors := []
		for other in units:
			if other.alive and other.faction and other.bot.group == unit.bot.group:
				survivors.append(other)
		if survivors.size()==1:
			survivors[0].bot.fallback = 3.5
		for member in squad:
			if member.alive and member.marked == unit:
				end_attack(member)
	elif unit == active:
		for member in squad:
			if member.alive:
				select_unit(member)
				return
	if !active.alive:
		finished = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func choose_group(include_active: bool):
	recipients.clear()
	for member in squad:
		if member.alive and (include_active or member != active):
			recipients.append(member)

func _input(event):
	if event is InputEventKey and event.pressed and !event.echo:
		var key = event.physical_keycode
		if key == KEY_F11 or event.keycode == KEY_F11:
			var window := get_window()
			window.mode = Window.MODE_WINDOWED if window.mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN] else Window.MODE_FULLSCREEN
			return
		if finished:
			if key == KEY_ENTER or key == KEY_R:
				get_tree().reload_current_scene()
			return
		if key == KEY_ESCAPE:
			pending = -1
			menu = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			return
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		if key == KEY_E and !menu and pending < 0:
			mission.interact()
		elif key == KEY_Q:
			menu = !menu and pending == -1
			pending = -1
			if menu:
				choose_group(false)
		elif menu and key == KEY_0:
			choose_group(true)
		elif key >= KEY_1 and key <= KEY_4:
			var idx: int = key-KEY_1
			if menu and event.shift_pressed:
				var member = squad[idx]
				if member in recipients:
					recipients.erase(member)
				elif member.alive:
					recipients.append(member)
			elif menu:
				if recipients.is_empty():
					return
				menu = false
				if idx < 2:
					issue(idx)
				else:
					pending = idx
			else:
				select_unit(squad[idx])
	if finished:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and !menu:
		driver.look(active,event.relative)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if !event.pressed:
			block_fire = false
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			block_fire = true
		elif pending >= 0:
			block_fire = true
			pick_target()

func pick_target():
	var hit: Dictionary = active.trace(active.sight_origin()+active.sight_direction()*110,active.sight_origin())
	if hit:
		if pending == active.Order.MOVE and hit.normal.y > 0.9 and hit.position.y < 0.1:
			issue(pending,hit.position)
			return
		if pending == active.Order.ATTACK and hit.collider is CharacterBody3D and hit.collider.faction:
			issue(pending,hit.collider.position,hit.collider)
			return
	notice = "Цель недоступна"
	notice_time = 1

func issue(order: int, point := Vector3.ZERO, target = null):
	pending = -1
	if !navigation_ready:
		notice = "Подготовка маршрутов"
		notice_time = 1
		return
	if recipients.is_empty():
		notice = "Нет живых получателей"
		notice_time = 1
		return
	if order in [active.Order.HOLD,active.Order.MOVE]:
		Spacing.assign(recipients,point,order == active.Order.HOLD,active.basis)
	var acknowledged := false
	for u in recipients:
		u.order = order
		u.marked = target
		u.lost_time = 0
		if order == active.Order.ATTACK:
			u.destination = point
		if !acknowledged and u != active:
			acknowledged = true
			say(u,active.callsign+", "+["иду за тобой.","держим позицию.","выдвигаемся.","цель принята."][order],true)
		u.bot.reset()
	formation_timer = 0
	notice = "%s   /   Бойцов: %d" % [active.ORDERS[order],recipients.size()]
	notice_time = 1.6

func _process(dt):
	notice_time -= dt
	handoff = maxf(0,handoff-dt)
	speech_time -= dt
	for i in range(squad.size()):
		var member = squad[i]
		var tag = hold_labels[i]
		tag.visible = member.alive and member.order in [member.Order.HOLD,member.Order.MOVE]
		hold_rings[i].visible = tag.visible
		if tag.visible:
			var symbol := "◇ " if member.order == member.Order.HOLD else "↓ "
			tag.text = symbol+member.callsign
			hold_rings[i].position = member.destination
			tag.position = member.destination + Vector3.UP*2.15

func _physics_process(dt):
	if finished:
		return
	mission.tick(dt)
	formation_timer -= dt
	if !navigation_ready:
		var map: RID = active.agent.get_navigation_map()
		navigation_ready = NavigationServer3D.map_get_iteration_id(map)>0 and NavigationServer3D.map_get_closest_point_owner(map,active.position).is_valid()
		if !navigation_ready:
			return
	if formation_timer <= 0:
		formation_timer = 0.45
		if formation_origin.distance_to(active.position)>1.1:
			formation_origin = active.position
			formation_basis = active.basis
		Spacing.follow(squad,active,formation_basis)
	var shown := []
	for i in range(squad.size()):
		var member = squad[i]
		var label = target_labels[i]
		label.hide()
		if !member.alive or member.order != member.Order.ATTACK:
			continue
		if !is_instance_valid(member.marked) or !member.marked.alive:
			end_attack(member)
			continue
		if member.marked in shown:
			continue
		shown.append(member.marked)
		var hit: Dictionary = active.trace(member.marked.eyes.global_position)
		if hit.get("collider") == member.marked:
			label.position = member.marked.position+Vector3.UP*2.2
			label.show()

func effect(muzzle: Marker3D, end: Vector3, impact: bool):
	var line := Tracer.new()
	add_child(line)
	line.setup(muzzle,end)
	if impact:
		var spark := S.box(self,end,Vector3.ONE*0.12,Color("ffea92"),true)
		create_tween().tween_property(spark,"scale",Vector3.ZERO,0.15).finished.connect(spark.queue_free)
	get_tree().create_timer(0.055).timeout.connect(line.queue_free)

func smoke_test():
	while !navigation_ready:
		await get_tree().physics_frame
	for enemy in units.slice(4):
		assert(enemy.bot.visible_target(enemy)==null)
	assert(!mission.alarm and !mission.local)
	var first = active
	for u in squad:
		select_unit(u)
		for zoom in [false,true]:
			u.aiming = zoom
			u.camera.fov = u.weapon.zoom_fov if zoom else 78.0
			u.model.position = Vector3(0,-0.17,-0.44) if zoom else Vector3(0.26,-0.23,-0.5)
			var center: Vector3 = u.sight_direction()
			var start: Vector3 = u.sight_origin()
			assert(center.angle_to(-u.camera.global_basis.z)<0.001)
			assert(u.camera.unproject_position(start+center*10).distance_to(hud.size/2)<0.1)
			var cone := deg_to_rad(u.spread_degrees())
			var index := get_child_count()
			var fired: bool = u.fire()
			assert(fired)
			var line = get_child(index)
			assert(line.muzzle == u.muzzle())
			assert((line.global_transform*Vector3(0,0,0.5)).distance_to(u.muzzle().global_position)<0.001)
			assert((line.global_transform*Vector3(0,0,-0.5)).distance_to(line.endpoint)<0.001)
			assert(center.angle_to(line.endpoint-start)<=cone+0.001)
			u.cooldown = 0
			u.eyes.rotation.x = 0
	select_unit(first)
	choose_group(false)
	assert(recipients.size()==3 and first not in recipients)
	choose_group(true)
	issue(first.Order.MOVE,Vector3(0,0,18))
	var places := []
	for u in squad:
		assert(Spacing.available(u.destination,places))
		places.append(u.destination)
	issue(first.Order.HOLD)
	places.clear()
	for u in squad:
		assert(Spacing.available(u.destination,places))
		places.append(u.destination)
	for i in [3,2,1,0]:
		select_unit(squad[i])
		assert(active.order == first.Order.HOLD and active.destination == places[i])
	for i in range(4):
		recipients.assign([squad[i]])
		issue(i,Vector3(0,0,18),units[4] if i==3 else null)
	for i in range(4):
		assert(squad[i].order == i)
	assert(squad[2].destination.distance_to(Vector3(0,0,18))<0.01)
	choose_group(true)
	issue(first.Order.HOLD)
	var guard = squad[1]
	# Simulate lost contact while leaving paths, environment and movement active.
	for unit in units:
		unit.collision_layer = 0
		if unit.faction:
			unit.bot.reset()
	guard.position.x += 1.3
	guard.bot.state = guard.bot.State.ENGAGE
	guard.bot.memory = 0.1
	guard.bot.last_seen = guard.position + Vector3.FORWARD*5
	var patrol_start: Vector3 = units[10].position
	for i in range(38):
		await get_tree().physics_frame
	for unit in units:
		unit.collision_layer = 2
	assert(guard.position.distance_to(guard.destination)<0.35)
	assert(units[10].bot.state == units[10].bot.State.PATROL)
	assert(units[10].position.distance_to(patrol_start)>0.6)
	print("SMOKE OK / 8 camera shots, orders, spacing, guard return, patrol")
	issue(first.Order.FOLLOW)
	first.hp = 73
	first.ammo -= 2
	first.reload_weapon()
	var before := [first.position,first.hp,first.weapon,first.ammo,first.reserve,first.reload_left]
	select_unit(squad[1])
	assert(first.controller == first.bot and active.camera.current)
	for idx in [2,3,1,0]:
		select_unit(squad[idx])
		assert(active == squad[idx] and active.camera.current and active.controller == driver)
	assert(active == first and active.controller == driver and active.camera.current)
	assert(before == [first.position,first.hp,first.weapon,first.ammo,first.reserve,first.reload_left])
	first.take_damage(100)
	select_unit(first)
	assert(active == squad[1] and !finished)
	for i in range(8):
		await get_tree().physics_frame
	assert(squad[2].agent.is_target_reachable())
	var window := get_window()
	var original := window.content_scale_size
	assert(window.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS)
	assert(window.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND)
	for requested in [Vector2i(1024,768),Vector2i(1600,720)]:
		window.size = requested
		await get_tree().process_frame
		if window.size != requested:
			# The dummy display can ignore native resize requests.
			window.content_scale_size = requested
			await get_tree().process_frame
		var viewport_size := window.get_visible_rect().size
		print("RESIZE requested=", requested, " native=",window.size," viewport=",viewport_size," HUD=",hud.size)
		assert(hud.size.distance_to(viewport_size) < 1.5)
		if window.size == requested:
			assert(absf(hud.size.aspect()-Vector2(requested).aspect()) < 0.01)
	window.content_scale_size = original
	print("SMOKE OK / rapid possession, inventory, death, navigation, HUD")
	var patrol = units[4]
	active.position = Vector3(-7,0,9)
	mission.noise(active)
	assert(patrol.bot.memory>0 and units[10].bot.memory<=0)
	mission.report(patrol,active.position)
	assert(!mission.alarm and mission.runner == patrol and units[8].bot.memory<=0)
	patrol.position = mission.PANEL
	mission.tick(2.1)
	assert(mission.alarm)
	for enemy in units.slice(4):
		enemy.take_damage(999)
	assert(enemies==0 and !finished)
	mission.alarm = false
	for member in squad:
		member.position = Vector3(7,0,10)
	active.position = mission.TERMINAL
	mission.interact()
	assert(mission.alarm and mission.phase==mission.Phase.DEFEND)
	mission.tick(10)
	active.position = Vector3(7,0,9)
	mission.tick(30)
	assert(mission.progress==10)
	active.position = mission.TERMINAL
	mission.tick(20)
	assert(mission.phase==mission.Phase.EXTRACT and !finished)
	active.position = mission.EXIT
	mission.tick(0.1)
	assert(finished and mission.won)
	print("SMOKE OK / detection, noise, local report, alarm panel, hold, extraction")
	get_tree().quit()
