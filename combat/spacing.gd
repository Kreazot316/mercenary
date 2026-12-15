extends RefCounted

const GAP := 1.65

static func available(point: Vector3, reserved: Array) -> bool:
	for other in reserved:
		if point.distance_squared_to(other) < GAP*GAP:
			return false
	return true

# Project candidates, then check the route actually ends on the requested island.
static func place(u, preferred: Vector3, reserved: Array) -> Vector3:
	var map: RID = u.agent.get_navigation_map()
	if !map.is_valid() or NavigationServer3D.map_get_iteration_id(map)==0:
		return u.global_position
	for i in range(33):
		var candidate := preferred
		if i > 0:
			var angle := (i-1)*TAU/8
			candidate += Vector3(cos(angle),0,sin(angle))*GAP*ceilf(i/8.0)
		var point := NavigationServer3D.map_get_closest_point(map,candidate)
		if !available(point,reserved):
			continue
		var path := NavigationServer3D.map_get_path(map,u.global_position,point,true)
		if !path.is_empty() and path[-1].distance_to(point)<0.25:
			return point
	return NavigationServer3D.map_get_closest_point(map,u.global_position)

static func assign(group: Array, center: Vector3, hold: bool, facing: Basis):
	var reserved := []
	for i in range(group.size()):
		var u = group[i]
		var preferred := center
		if hold:
			preferred = u.position
		elif group.size()>1:
			var angle := TAU*i/group.size()+PI/4
			preferred += facing*Vector3(cos(angle),0,sin(angle))*1.65
		u.destination = place(u,preferred,reserved)
		reserved.append(u.destination)

static func follow(squad: Array, leader, facing: Basis):
	var reserved := [leader.position]
	for u in squad:
		if u.alive and !u.downed and u != leader and u.order in [u.Order.HOLD,u.Order.MOVE]:
			reserved.append(u.destination)
	for i in range(squad.size()):
		var u = squad[i]
		if !u.alive or u.downed or u == leader or u.order != u.Order.FOLLOW:
			continue
		var offset := Vector3(-2.2 if i%2==0 else 2.2,0,1.8 if i<2 else 4.1)
		var goal: Vector3 = leader.position+facing*offset
		if goal.distance_to(u.follow_point)>1.25 or !available(u.follow_point,reserved):
			u.follow_point = place(u,goal,reserved)
		reserved.append(u.follow_point)
