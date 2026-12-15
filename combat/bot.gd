extends RefCounted

const Spacing = preload("res://combat/spacing.gd")
const B = preload("res://combat/balance.gd")
const Factions = preload("res://combat/factions.gd")
enum State { PATROL, ORDER, ENGAGE, SEARCH, SIGNAL, ADVANCE, FALLBACK }
var group := -1
var number := 0
var home := Vector3.ZERO
var candidate
var recognition := 0.0
var fallback := 0.0
var regrouped := false
var call_delay := 0.0
var state := State.ORDER
var memory := 0.0
var last_seen := Vector3.ZERO
var route := Vector3.INF
var repath := 0.0
var delay := 0.0
var burst := 0
var side := 1.0
var decision := 0.0
var maneuver := Vector3.ZERO
var contact_gap := 0.0
var cover_checked := false
var patrol_index := 0
var patrol: Array[Vector3] = []
# Кэш сканирования видимости: дорогой перебор с рейкастами идёт не каждый кадр.
var scan_timer := 0.0
var scanned = null

func configure_patrol(spawn: Vector3, index: int):
	side = -1.0 if index%2 == 0 else 1.0
	home = spawn
	number = index
	group = 0 if index<3 else (1 if index<5 else 2)
	var corners := [Vector3(-6,0,12),Vector3(1,0,8),Vector3(9,0,6),
		Vector3(-5,0,2),Vector3(6,0,1),Vector3(-8,0,-15),Vector3(2,0,-15),Vector3(9,0,-16)]
	patrol.assign([corners[index],spawn])

func investigate(point: Vector3, duration: float):
	if state == State.ENGAGE or memory>0 or fallback>0:
		return
	last_seen = home+(point-home).limit_length(8.0)
	memory = duration
	decision = 0

func scanned_target(u, dt):
	scan_timer -= dt
	if scan_timer<=0 or scanned == null or !scanned.alive:
		scanned = visible_target(u)
		# Сдвиг фазы по номеру бота: отряды не сканируют все в один кадр.
		scan_timer = B.SCAN_INTERVAL + float(number % 3) * B.SCAN_INTERVAL / 3.0
	return scanned if scanned != null and scanned.alive else null

func observe(u, dt):
	var seen = scanned_target(u, dt)
	if !seen:
		recognition = maxf(0,recognition-dt*1.6)
		if recognition<=0:
			candidate = null
		return null
	if candidate != seen:
		candidate = seen
		recognition = 0
	var heading: Vector3 = (seen.position-u.position).normalized()
	var edge := 1.5 if heading.dot(-u.basis.z)<0.75 else 1.0
	var base_time := B.RECOGNITION
	if u.faction != Factions.PLAYER:
		if u.battle.mission.alarm:
			base_time = B.ALARM_RECOGNITION
	else:
		base_time = B.ALLY_RECOGNITION
	if seen == u.marked:
		base_time *= 0.5
	recognition = minf(1,recognition+dt/(base_time*edge))
	if recognition<1:
		return null
	if u.faction != Factions.PLAYER and call_delay<=0:
		u.battle.mission.report(u,seen.position)
		call_delay = 4
	return seen

# Прямое попадание: пострадавший сразу знает, откуда прилетело, и зовёт свой отряд.
func alert_damage(u, source):
	if source == null or !source.alive:
		return
	memory = B.MEMORY if u.faction != Factions.PLAYER else 2.4
	last_seen = source.position
	candidate = source
	recognition = 1.0
	if u.faction != Factions.PLAYER:
		u.battle.mission.report(u,source.position)

func reset():
	cover_checked = false
	decision = 0
	contact_gap = 0
	memory = 0
	delay = B.REACTION
	route = Vector3.INF
	repath = 0
	burst = 0
	state = State.ORDER
	candidate = null
	recognition = 0
	scanned = null
	scan_timer = 0

func visible_target(u):
	var nearest = null
	var distance := B.ALLY_SIGHT if u.faction == Factions.PLAYER else B.SIGHT
	for other in u.battle.units:
		if !other.alive or other.downed or other.noncombatant or !Factions.hostile(u.faction, other.faction):
			continue
		var d: float = u.global_position.distance_to(other.global_position)
		var priority: bool = other == u.marked or other.sensor_mark_until > u.battle.elapsed
		if d > (45.0 if priority else distance):
			continue
		if d>1.3 and !priority:
			var heading: Vector3 = (other.position-u.position).normalized()
			var fov_half := deg_to_rad((B.FOV if u.faction != Factions.PLAYER else B.ALLY_FOV)/2)
			if heading.dot(-u.basis.z)<cos(fov_half):
				continue
		var hit: Dictionary = u.trace(other.eyes.global_position)
		if hit.get("collider") == other:
			if priority:
				return other
			nearest = other
			distance = d
	return nearest

func tick(u, dt):
	u.crouch(false)
	u.aiming = false
	if !u.battle.navigation_ready:
		return
	delay -= dt
	repath -= dt
	memory -= dt
	decision -= dt
	if u.ammo == 0:
		u.reload_weapon()
	if u.faction == Factions.PLAYER and u.hp <= u.max_hp * 0.3 and u.stim_charges > 0:
		u.use_stim()
	call_delay -= dt
	fallback -= dt
	var mission = u.battle.mission
	if u.faction != Factions.PLAYER and mission.runner == u and u.alive:
		if state != State.SIGNAL:
			state = State.SIGNAL
			maneuver = Spacing.place(u,mission.panel_point,[])
			recognition = 0
			scan_timer = 0
		walk(u,maneuver)
		return
	var enemy = observe(u,dt)
	if u.faction != Factions.PLAYER and fallback>0:
		if state != State.FALLBACK:
			state = State.FALLBACK
			maneuver = Spacing.place(u,home,[])
			scan_timer = 0
		walk(u,maneuver)
		return
	if u.order == u.Order.ATTACK:
		if enemy == u.marked:
			u.lost_time = 0
		else:
			u.lost_time += dt
			if u.lost_time >= 7 or u.position.distance_to(u.destination)<1.1:
				u.battle.end_attack(u)
	if enemy:
		if state != State.ENGAGE and (memory <= 0 or contact_gap>0.45):
			if u.faction == Factions.PLAYER:
				u.battle.say(u,u.battle.active.callsign+", вижу противника!")
			delay = B.REACTION if u.faction != Factions.PLAYER else B.ALLY_REACTION
			burst = 0
		if state != State.ENGAGE:
			decision = 0
		contact_gap = 0
		state = State.ENGAGE
		last_seen = enemy.global_position
		memory = B.MEMORY if u.faction != Factions.PLAYER else 2.4
		if enemy == u.marked:
			u.destination = last_seen
		var delta: Vector3 = enemy.eyes.global_position-u.eyes.global_position
		if u.faction != Factions.PLAYER:
			combat_move(u,delta)
		elif u.order == u.Order.HOLD:
			if u.position.distance_to(u.destination)>u.hold_radius:
				cover_checked = false
				walk(u,u.destination,false)
			else:
				if !cover_checked:
					maneuver = hold_step(u,true)
					cover_checked = true
				walk(u,maneuver,false)
		elif delta.length()>17 and u.order == u.Order.ATTACK:
			walk(u,last_seen,false)
		face(u,delta)
		var sniper: bool = u.role == "Снайпер"
		u.aiming = sniper
		var error := B.ENEMY_ERROR if u.faction != Factions.PLAYER else B.ALLY_ERROR
		error += delta.length()*B.DISTANCE_ERROR
		if sniper:
			error *= B.SNIPER_FACTOR
		if u.wish.length()>0.1:
			error += B.MOVE_ERROR
		if delay <= 0 and u.fire(delta.normalized(),error):
			burst += 1
			if burst >= (B.HEAVY_BURST if u.role == "Пулемётчик" else B.BURST):
				burst = 0
				delay = B.HEAVY_PAUSE if u.role == "Пулемётчик" else B.PAUSE
		return
	contact_gap += dt
	if u.faction != Factions.PLAYER:
		if mission.alarm and (memory<=0 or (group==2 and mission.phase==mission.Phase.DEFEND and state!=State.ENGAGE and state!=State.SEARCH)):
			if state != State.ADVANCE:
				state = State.ADVANCE
				maneuver = Spacing.place(u,mission.approach_points[number],[])
			walk(u,maneuver)
			if u.position.distance_to(maneuver)<0.6:
				face(u,mission.objective_point-u.position)
		elif memory > 0:
			if contact_gap < 0.4:
				return
			if state != State.SEARCH or decision <= 0:
				state = State.SEARCH
				decision = 3.2
				side *= -1
				var offset := Vector3(side*2.7,0,1.4) if contact_gap>3 else Vector3.ZERO
				var goal := last_seen+offset
				if !mission.alarm:
					goal = home+(goal-home).limit_length(7 if group==1 else 9)
				maneuver = Spacing.place(u,goal,[])
			walk(u,maneuver)
		else:
			if state != State.PATROL or u.position.distance_to(maneuver)<0.8 or decision <= 0:
				state = State.PATROL
				maneuver = Spacing.place(u,patrol[patrol_index],[])
				patrol_index = (patrol_index+1)%patrol.size()
				decision = 16
			walk(u,maneuver)
		return
	if u.order == u.Order.HOLD and memory > 0 and u.position.distance_to(u.destination)<u.hold_radius:
		if state != State.SEARCH:
			state = State.SEARCH
			maneuver = hold_step(u,false)
			side *= -1
		walk(u,maneuver)
		face(u,last_seen-u.position)
		return
	state = State.ORDER
	cover_checked = false
	if u.order == u.Order.FOLLOW:
		walk(u,u.follow_point)
	else:
		walk(u,u.destination)

func hold_step(u, seek_cover: bool) -> Vector3:
	var lateral: Vector3 = (last_seen-u.destination).cross(Vector3.UP).normalized()
	var map: RID = u.agent.get_navigation_map()
	var space: PhysicsDirectSpaceState3D = u.get_world_3d().direct_space_state
	var seen_eye := last_seen+Vector3.UP*1.58
	var reserved := []
	for ally in u.battle.squad:
		if ally != u and ally.alive:
			reserved.append(ally.position)
	for factor in [0.0,side,-side] if seek_cover else [side,-side]:
		var goal: Vector3 = u.destination+lateral*factor*u.hold_radius*0.72
		var point := Spacing.place(u,goal,reserved)
		if point.distance_to(u.destination)>u.hold_radius:
			continue
		var high := PhysicsRayQueryParameters3D.create(point+Vector3.UP*1.58,seen_eye,1)
		if space.intersect_ray(high):
			continue
		if seek_cover:
			var low := PhysicsRayQueryParameters3D.create(point+Vector3.UP*0.8,seen_eye,1)
			if !space.intersect_ray(low):
				continue
		var inside := true
		for corner in NavigationServer3D.map_get_path(map,u.position,point,true):
			if corner.distance_to(u.destination)>u.hold_radius:
				inside = false
				break
		if inside:
			return point
	return u.destination

func combat_move(u, delta: Vector3):
	if number%2==0 and delta.length()<14 and delta.length()>6:
		return
	if decision <= 0:
		decision = randf_range(2.1,3.8)
		var heading := Vector3(delta.x,0,delta.z).normalized()
		side *= -1
		var goal: Vector3 = u.position+heading.cross(Vector3.UP)*side*randf_range(1.7,3.2)
		if delta.length()<7 and u.weapon.reach>50:
			goal -= heading*4
		elif delta.length()>16 or (delta.length()>10 and randf()<0.45):
			goal += heading*minf(6,delta.length()-9)
		if !u.battle.mission.alarm:
			goal = home+(goal-home).limit_length(6 if group==1 else 8)
		var occupied := []
		for other in u.battle.units:
			if other != u and other.alive and other.faction == u.faction:
				occupied.append(other.position)
		maneuver = Spacing.place(u,goal,occupied)
	walk(u,maneuver,false)

func face(u, direction: Vector3):
	if direction.length_squared() < 0.001:
		return
	u.rotation.y = atan2(-direction.x,-direction.z)
	u.eyes.rotation.x = asin(clampf(direction.normalized().y,-1,1))

func walk(u, goal: Vector3, turn := true):
	goal.y = 0
	if goal.distance_squared_to(route)>0.01 or (repath <= 0 and u.agent.is_navigation_finished() and u.position.distance_to(goal)>0.4):
		route = goal
		repath = 0.35
		u.agent.target_position = goal
	var step: Vector3 = u.agent.get_next_path_position()-u.position
	step.y = 0
	var motion := Vector3.ZERO
	if !u.agent.is_navigation_finished() and u.position.distance_to(goal)>0.16:
		motion = step.normalized()
	for ally in u.battle.units:
		if ally == u or !ally.alive or ally.faction != u.faction:
			continue
		var gap: Vector3 = u.position-ally.position
		gap.y = 0
		if gap.length()<1.45 and u.position.distance_to(goal)>0.3:
			motion += gap.normalized()*(1.45-gap.length())*1.25
			if motion.length()<0.35 and step.length()>0.3:
				motion += step.normalized().cross(Vector3.UP)*0.55
	u.wish = motion.limit_length()*u.speed*(0.5 if u.faction != Factions.PLAYER else 0.95)
	if turn and motion.length()>0.1:
		face(u,motion)
