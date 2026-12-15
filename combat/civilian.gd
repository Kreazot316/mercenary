extends RefCounted

## Контроллер некомбатанта: бродит около дома, при тревоге бежит к точке эвакуации.
## Оружия нет; Fighter настраивается с gear=null, урона не получает и не наносит.

const Spacing = preload("res://combat/spacing.gd")

var home := Vector3.ZERO
var target := Vector3.INF
var routed := Vector3.INF
var decision := 0.0
var fleeing := false
var stuck_time := 0.0
var last_position := Vector3.ZERO
var walk_sampled := false
var detour_time := 0.0
var detour_point := Vector3.ZERO

func tick(u, dt):
	u.wish = Vector3.ZERO
	if !u.battle.navigation_ready:
		return
	decision -= dt
	var mission = u.battle.mission
	if mission != null and mission.definition.objective_type == "rescue" and u == mission.rescue_target and !mission.rescue_released:
		target = u.position
		routed = u.position
		detour_time = 0.0
		u.wish = Vector3.ZERO
		u.agent.target_position = u.global_position
		last_position = u.position
		walk_sampled = true
		return
	if mission != null and mission.alarm and !fleeing:
		fleeing = true
		target = Spacing.place(u,mission.exit_point,[])
	if decision <= 0 or u.position.distance_to(target) < 0.8:
		decision = randf_range(4.0,9.0)
		if fleeing:
			target = Spacing.place(u,mission.exit_point,[])
		else:
			target = Spacing.place(u,home+Vector3(randf_range(-6,6),0,randf_range(-6,6)),[])
	if routed.distance_to(target)>0.25:
		routed = target
		detour_time = 0.0
		u.agent.target_position = target
	if detour_time>0.0:
		detour_time = maxf(0.0,detour_time-dt)
		if detour_time>0.0:
			u.agent.target_position = detour_point
		else:
			u.agent.target_position = routed
	var step: Vector3 = u.agent.get_next_path_position()-u.position
	step.y = 0
	var motion := Vector3.ZERO
	var wants_progress: bool = !u.agent.is_navigation_finished() and u.position.distance_to(routed)>0.6
	if wants_progress:
		motion = step.normalized()
	for other in u.battle.units:
		if other == u or !other.alive or absf(u.position.y-other.position.y)>1.15:
			continue
		var gap: Vector3 = u.position-other.position
		gap.y = 0
		if gap.length()<1.2 and gap.length()>0.01:
			motion += gap.normalized()*(1.2-gap.length())
	if walk_sampled and wants_progress:
		var drift := Vector2(u.position.x-last_position.x,u.position.z-last_position.z).length()
		stuck_time = stuck_time+dt if drift<0.025 else maxf(0.0,stuck_time-dt*2.0)
	else:
		stuck_time = maxf(0.0,stuck_time-dt*2.0)
	last_position = u.position
	walk_sampled = true
	if stuck_time>1.1 and detour_time<=0.0:
		stuck_time = 0.0
		for offset in [Vector3(2,0,0),Vector3(-2,0,0),Vector3(0,0,2),Vector3(0,0,-2)]:
			var detour := Spacing.place(u,u.global_position+offset,[])
			if detour.distance_to(u.global_position)<0.8:
				continue
			detour_point = detour
			detour_time = 1.35
			u.agent.target_position = detour_point
			break
	u.wish = motion.limit_length()*u.speed*(0.9 if fleeing else 0.5)
	if motion.length()>0.1:
		u.rotation.y = atan2(-motion.x,-motion.z)
