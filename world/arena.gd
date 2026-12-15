extends Node3D

const S = preload("res://world/shapes.gd")
const Missions = preload("res://world/missions.gd")
const B = preload("res://combat/balance.gd")

const MAP_X_MIN := -20
const MAP_X_MAX := 20
const MAP_Z_MIN := -24
const MAP_Z_MAX := 24
const SPINE_X := 0.0
const PLATFORM_WIDTH := 5.0
const PLATFORM_DEPTH := 5.0
const PLATFORM_RAMP_LENGTH := 5.0
# Half-integer centers align five-metre deck/ramp edges to one-metre nav cells.
const PLATFORM_CENTER_OFFSET_X := 11.5
const PLATFORM_THICKNESS := 0.32
const PLATFORM_Z_CHOICES := [-14.5,-6.5,1.5,9.5,17.5]
const PLAYER_SPAWNS := [
	Vector3(-1.5,0,19), Vector3(1.5,0,19),
	Vector3(-3.2,0,20.4), Vector3(3.2,0,20.4),
]
const GOLD := Color("ffbf5b")

var definition: RefCounted
var map_seed := 0
var rng := RandomNumberGenerator.new()
var platforms: Array[Dictionary] = []
var enemy_spawns: Array[Vector3] = []
var civilian_spawns: Array[Vector3] = []
var patrol_points: Array[Vector3] = []
var blocked: Array[Rect2] = []
var sight_occluders: Array[Dictionary] = []
var protected_paths: Array[Rect2] = []
var _nav_vertices := PackedVector3Array()
var _nav_vertex_ids: Dictionary = {}
var _nav_polygons: Array[PackedInt32Array] = []

func configure(mission_definition: RefCounted, seed_value: int) -> void:
	definition = mission_definition
	map_seed = seed_value

func solid(pos: Vector3,size: Vector3,color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = pos
	S.box(body,Vector3.ZERO,size,color)
	var collider := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	collider.shape = box_shape
	body.add_child(collider)
	return body

func block(x: float, z: float, w: float, d: float, h: float, yaw := 0.0) -> void:
	var half_x := absf(cos(yaw))*w*0.5+absf(sin(yaw))*d*0.5
	var half_z := absf(sin(yaw))*w*0.5+absf(cos(yaw))*d*0.5
	var rect := Rect2(Vector2(x-half_x,z-half_z),Vector2(half_x*2,half_z*2))
	blocked.append(rect)
	sight_occluders.append({"rect": rect, "height": h})
	var wall := solid(Vector3(x,h*0.5,z),Vector3(w,h,d),Color("44545d"))
	wall.rotation.y = yaw
	S.box(wall,Vector3(0,h*0.5-0.16,0),Vector3(w+0.12,0.12,d+0.12),Color("829398"))

func _add_protected_route(point: Vector3, radius: float) -> void:
	var min_x := maxf(MAP_X_MIN,float(point.x)-radius)
	var max_x := minf(MAP_X_MAX,float(point.x)+radius)
	var min_z := maxf(MAP_Z_MIN,float(point.z)-radius)
	var max_z := minf(MAP_Z_MAX,float(point.z)+radius)
	protected_paths.append(Rect2(Vector2(min_x,min_z),Vector2(max_x-min_x,max_z-min_z)))

func _prepare_protected_paths() -> void:
	protected_paths.clear()
	_add_protected_route(Vector3(0,0,0),2.4)
	for point in PLAYER_SPAWNS:
		_add_protected_route(point,1.8)
	_add_protected_route(definition.exit_point,2.1)
	_add_protected_route(definition.objective_point,2.1)
	if definition.panel_enabled:
		_add_protected_route(definition.panel_point,1.7)
	if definition.intel_reward > 0:
		_add_protected_route(definition.intel_point,1.7)

func relay_tower() -> void:
	var metal := Color("354854")
	var frame := Color("627982")
	for x in [-0.72,0.72]:
		for z in [-0.65,0.65]:
			S.box(self,Vector3(x,4.4,z),Vector3(0.13,8.8,0.13),frame)
	for y in range(1,9):
		var height := float(y)
		for side in [-1,1]:
			S.box(self,Vector3(0,height,side*0.67),Vector3(1.5,0.09,0.09),metal)
			S.box(self,Vector3(side*0.73,height,0),Vector3(0.09,0.09,1.4),metal)
		S.box(self,Vector3(0,height,0),Vector3(1.28,0.07,1.28),metal)
	S.box(self,Vector3(0,8.95,0),Vector3(1.8,0.2,1.8),Color("192a34"))
	S.box(self,Vector3(0,9.4,0),Vector3(1.1,0.72,1.1),Color("263746"))
	for side in [-1,1]:
		S.box(self,Vector3(side*0.7,9.4,0),Vector3(0.12,0.9,0.12),Color("829398"))
		S.box(self,Vector3(0,9.4,side*0.7),Vector3(0.12,0.9,0.12),Color("829398"))
	var beacon := OmniLight3D.new()
	beacon.position = Vector3(0,10.1,0)
	beacon.light_color = GOLD
	beacon.light_energy = 1.8
	beacon.omni_range = 8.0
	beacon.shadow_enabled = false
	add_child(beacon)
	for z in [4,6,8,10,12,14]:
		for side in [-1,1]:
			S.box(self,Vector3(side*2.25,0.12,z),Vector3(0.14,0.24,0.14),Color("233641"))
			S.box(self,Vector3(side*2.25,0.27,z),Vector3(0.18,0.08,0.18),Color("ffac40"),true)

func _build_perimeter() -> void:
	var concrete := Color("53656e")
	solid(Vector3(-21,2.1,0),Vector3(1,4.2,50),concrete)
	solid(Vector3(21,2.1,0),Vector3(1,4.2,50),concrete)
	for z in [-25,25]:
		solid(Vector3(0,2.1,z),Vector3(42,4.2,1),concrete)
	for x in range(-18,19,3):
		for z in [-24,24]:
			S.box(self,Vector3(x,4.3,z),Vector3(0.08,0.25,0.08),GOLD,true)
	for z in range(-21,22,3):
		for x in [-20,20]:
			S.box(self,Vector3(x,4.3,z),Vector3(0.08,0.25,0.08),GOLD,true)

func _build_fixed_landmarks() -> void:
	# A covered approach at the insertion edge and a broken barricade in the far sector.
	# Both leave the eastern service lane open as a guaranteed route across the map.
	block(-1.75,15,12.5,1,3.2)
	block(0,-13,8,1,3.2)
	relay_tower()
	for x in range(-18,19,6):
		S.box(self,Vector3(x,0.008,0),Vector3(0.018,0.012,48),Color("829198"))
	for z in range(-20,21,5):
		S.box(self,Vector3(0,0.008,z),Vector3(40,0.012,0.018),Color("829198"))
	S.box(self,Vector3(0,0.019,19.0),Vector3(4.2,0.014,0.09),Color("ffbf5b"),true)
	for z in range(8,20,3):
		for side in [-1,1]:
			S.box(self,Vector3(side*3.35,0.014,z),Vector3(0.08,0.018,1.15),Color("ad8950"))
	for z in [7,11,15]:
		S.box(self,Vector3(0,0.014,z),Vector3(1.15,0.018,0.085),Color("c49b59"))
	S.box(self,Vector3(0,0.014,9),Vector3(0.16,0.018,1.1),Color("57f5d6"),true)
	S.box(self,Vector3(-0.44,0.014,9.42),Vector3(0.88,0.018,0.16),Color("57f5d6"),true)
	S.box(self,Vector3(0.44,0.014,9.42),Vector3(0.88,0.018,0.16),Color("57f5d6"),true)

func _platform_rects(side: int, center_z: float) -> Array[Rect2]:
	var center_x := float(side)*PLATFORM_CENTER_OFFSET_X
	var deck_x_min := center_x-PLATFORM_WIDTH*0.5
	var deck_x_max := center_x+PLATFORM_WIDTH*0.5
	var z_min := float(center_z)-PLATFORM_DEPTH*0.5
	var z_max := float(center_z)+PLATFORM_DEPTH*0.5
	var top_x := deck_x_min if side < 0 else deck_x_max
	var bottom_x := top_x+float(side)*PLATFORM_RAMP_LENGTH
	var deck := Rect2(Vector2(deck_x_min,z_min),Vector2(PLATFORM_WIDTH,PLATFORM_DEPTH))
	var ramp := Rect2(Vector2(minf(top_x,bottom_x),z_min),Vector2(absf(bottom_x-top_x),PLATFORM_DEPTH))
	return [deck,ramp]

func _rect_hits_paths(rect: Rect2, margin := 0.0) -> bool:
	var candidate := rect.grow(margin)
	for safe_path in protected_paths:
		if candidate.intersects(safe_path):
			return true
	return false

func _platform_allowed(side: int, center_z: float) -> bool:
	var rects := _platform_rects(side,center_z)
	for rect in rects:
		if _rect_hits_paths(rect,0.55):
			return false
		for obstacle in blocked:
			if rect.grow(0.45).intersects(obstacle):
				return false
		for existing in platforms:
			if rect.grow(0.5).intersects(existing["deck_rect"]) or rect.grow(0.5).intersects(existing["ramp_rect"]):
				return false
	return true

func _build_platform(side: int, center_z: float) -> void:
	var height: float = float([2.0,2.4,2.8][rng.randi_range(0,2)])
	var center_x := float(side)*PLATFORM_CENTER_OFFSET_X
	var deck_x_min := center_x-PLATFORM_WIDTH*0.5
	var deck_x_max := center_x+PLATFORM_WIDTH*0.5
	var z_min := float(center_z)-PLATFORM_DEPTH*0.5
	var z_max := float(center_z)+PLATFORM_DEPTH*0.5
	var top_x := deck_x_min if side < 0 else deck_x_max
	var bottom_x := top_x+float(side)*PLATFORM_RAMP_LENGTH
	var deck_rect := Rect2(Vector2(deck_x_min,z_min),Vector2(PLATFORM_WIDTH,PLATFORM_DEPTH))
	var ramp_rect := Rect2(Vector2(minf(top_x,bottom_x),z_min),Vector2(absf(bottom_x-top_x),PLATFORM_DEPTH))
	blocked.append(deck_rect.grow(0.45))
	blocked.append(ramp_rect)
	var deck := solid(Vector3(center_x,height*0.5,float(center_z)),Vector3(PLATFORM_WIDTH,height,PLATFORM_DEPTH),Color("687d86"))
	S.box(deck,Vector3(0,height*0.5-0.18,0),Vector3(PLATFORM_WIDTH+0.04,0.16,PLATFORM_DEPTH+0.04),Color("263746"))
	S.box(deck,Vector3(0,height*0.5-0.28,0),Vector3(PLATFORM_WIDTH*0.72,0.08,PLATFORM_DEPTH*0.72),Color("40515d"))
	var slope := atan(height/(top_x-bottom_x))
	var ramp_center_x := (top_x+bottom_x)*0.5
	var ramp_center_y: float = (height-PLATFORM_THICKNESS*cos(slope))*0.5
	var sloped_length := sqrt(PLATFORM_RAMP_LENGTH*PLATFORM_RAMP_LENGTH+height*height)
	var ramp_size := Vector3(sloped_length,PLATFORM_THICKNESS,PLATFORM_DEPTH)
	var ramp_body := StaticBody3D.new()
	add_child(ramp_body)
	ramp_body.position = Vector3(ramp_center_x,ramp_center_y,float(center_z))
	ramp_body.rotation.z = slope
	S.box(ramp_body,Vector3.ZERO,ramp_size,Color("829398"))
	var ramp_collider := CollisionShape3D.new()
	ramp_collider.shape = BoxShape3D.new()
	ramp_collider.shape.size = ramp_size
	ramp_body.add_child(ramp_collider)
	for rail_side in [-1,1]:
		S.box(ramp_body,Vector3(0,0.2,rail_side*(PLATFORM_DEPTH*0.5-0.08)),Vector3(sloped_length,0.22,0.12),GOLD)
	platforms.append({
		"side": side,
		"center_x": center_x,
		"center_z": float(center_z),
		"height": height,
		"deck_x_min": deck_x_min,
		"deck_x_max": deck_x_max,
		"z_min": z_min,
		"z_max": z_max,
		"top_x": top_x,
		"bottom_x": bottom_x,
		"deck_rect": deck_rect,
		"ramp_rect": ramp_rect,
		"top_point": Vector3(center_x,height,float(center_z)),
		"bottom_point": Vector3(bottom_x+float(side)*0.5,0,float(center_z)),
	})

func _build_platforms() -> void:
	var sides := [-1,1]
	if rng.randi_range(0,1)==1:
		sides.reverse()
	for side in sides:
		var built := false
		var start := rng.randi_range(0,PLATFORM_Z_CHOICES.size()-1)
		for offset in range(PLATFORM_Z_CHOICES.size()):
			var center_z: float = PLATFORM_Z_CHOICES[(start+offset)%PLATFORM_Z_CHOICES.size()]
			if _platform_allowed(side,center_z):
				_build_platform(side,center_z)
				built = true
				break
		if !built:
			for center_z in PLATFORM_Z_CHOICES:
				if _platform_allowed(side,center_z):
					_build_platform(side,center_z)
					built = true
					break
		if !built:
			push_error("No safe raised platform location on side %d; seed=%d mission=%s" % [side,map_seed,definition.mission_id])

func _cell_is_clear(x: int, z: int) -> bool:
	var cell := Rect2(float(x),float(z),1.0,1.0)
	for obstacle in blocked:
		if cell.intersects(obstacle):
			return false
	return true

func _ground_reachable_cells(start_cell: Vector2i) -> Dictionary:
	var seen: Dictionary = {}
	if start_cell.x<MAP_X_MIN or start_cell.x>=MAP_X_MAX or start_cell.y<MAP_Z_MIN or start_cell.y>=MAP_Z_MAX or !_cell_is_clear(start_cell.x,start_cell.y):
		return seen
	var queue: Array[Vector2i] = [start_cell]
	seen[start_cell] = true
	var head := 0
	var directions := [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]
	while head<queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for direction in directions:
			var next: Vector2i = cell+direction
			if next.x<MAP_X_MIN or next.x>=MAP_X_MAX or next.y<MAP_Z_MIN or next.y>=MAP_Z_MAX or seen.has(next):
				continue
			if !_cell_is_clear(next.x,next.y):
				continue
			seen[next] = true
			queue.append(next)
	return seen

func ground_route_exists(start: Vector3,goal: Vector3) -> bool:
	var start_cell := Vector2i(floori(start.x),floori(start.z))
	var goal_cell := Vector2i(floori(goal.x),floori(goal.z))
	if start_cell.x<MAP_X_MIN or start_cell.x>=MAP_X_MAX or start_cell.y<MAP_Z_MIN or start_cell.y>=MAP_Z_MAX:
		return false
	if goal_cell.x<MAP_X_MIN or goal_cell.x>=MAP_X_MAX or goal_cell.y<MAP_Z_MIN or goal_cell.y>=MAP_Z_MAX:
		return false
	if !_cell_is_clear(start_cell.x,start_cell.y) or !_cell_is_clear(goal_cell.x,goal_cell.y):
		return false
	var queue: Array[Vector2i] = [start_cell]
	var seen: Dictionary = {}
	seen[start_cell] = true
	var head := 0
	var directions := [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]
	while head<queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		if cell==goal_cell:
			return true
		for direction in directions:
			var next: Vector2i = cell+direction
			if next.x<MAP_X_MIN or next.x>=MAP_X_MAX or next.y<MAP_Z_MIN or next.y>=MAP_Z_MAX or seen.has(next):
				continue
			if !_cell_is_clear(next.x,next.y):
				continue
			seen[next] = true
			queue.append(next)
	return false

func _critical_points() -> Array[Vector3]:
	var points: Array[Vector3] = [definition.exit_point,definition.objective_point]
	if definition.panel_enabled:
		points.append(definition.panel_point)
	if definition.intel_reward>0:
		points.append(definition.intel_point)
	for spawn in PLAYER_SPAWNS:
		points.append(spawn)
	for spawn in enemy_spawns:
		points.append(spawn)
	for spawn in civilian_spawns:
		points.append(spawn)
	for platform in platforms:
		points.append(platform["bottom_point"])
	for z in [19.0,12.0,5.0,-3.0,-11.0,-19.0]:
		points.append(Vector3(SPINE_X,0,z))
	return points

func _critical_routes_connected() -> bool:
	for platform in platforms:
		for edge in [platform["deck_x_min"],platform["deck_x_max"],platform["z_min"],platform["z_max"],platform["top_x"],platform["bottom_x"]]:
			if absf(float(edge)-float(roundi(float(edge))))>0.001:
				return false
	var reachable := _ground_reachable_cells(Vector2i(floori(definition.exit_point.x),floori(definition.exit_point.z)))
	if reachable.is_empty():
		return false
	for point in _critical_points():
		var cell := Vector2i(floori(point.x),floori(point.z))
		if !reachable.has(cell):
			return false
	return true

func _planar_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func _segment_intersects_rect(start: Vector2, finish: Vector2, rect: Rect2) -> bool:
	if rect.has_point(start) or rect.has_point(finish):
		return true
	var corners: Array[Vector2] = [
		rect.position,
		Vector2(rect.end.x,rect.position.y),
		rect.end,
		Vector2(rect.position.x,rect.end.y),
	]
	for index in range(corners.size()):
		if Geometry2D.segment_intersects_segment(start,finish,corners[index],corners[(index+1)%corners.size()]) != null:
			return true
	return false

func _has_start_sightline(from: Vector3, to: Vector3) -> bool:
	if _planar_distance(from,to)>B.SIGHT:
		return false
	var start := Vector2(from.x,from.z)
	var finish := Vector2(to.x,to.z)
	for occluder in sight_occluders:
		if float(occluder["height"])<=1.58:
			continue
		var rect: Rect2 = occluder["rect"]
		var safe_rect: Rect2 = rect.grow(-0.35)
		if _segment_intersects_rect(start,finish,safe_rect):
			return false
	return true

func _spawn_hidden_from_initial_squad(point: Vector3) -> bool:
	for player_spawn in PLAYER_SPAWNS:
		if _has_start_sightline(player_spawn,point):
			return false
	return true

func _is_near_key_point(point: Vector3, radius: float, include_spawns := false) -> bool:
	var key_points: Array[Vector3] = [definition.exit_point,definition.objective_point]
	if definition.panel_enabled:
		key_points.append(definition.panel_point)
	if definition.intel_reward > 0:
		key_points.append(definition.intel_point)
	if include_spawns:
		for spawn in PLAYER_SPAWNS:
			key_points.append(spawn)
	return _near_any(point,key_points,radius)

func _near_any(point: Vector3, key_points: Array[Vector3], radius: float) -> bool:
	for key_point in key_points:
		if _planar_distance(point,key_point)<radius:
			return true
	return false

func _choose_enemy_spawns() -> void:
	var candidates: Array[Vector3] = []
	for z in range(MAP_Z_MIN+2,MAP_Z_MAX-2,2):
		for x in range(MAP_X_MIN+2,MAP_X_MAX-2,2):
			var point := Vector3(float(x)+0.5,0,float(z)+0.5)
			if !_cell_is_clear(x,z) or _is_near_key_point(point,5.0,true):
				continue
			if _planar_distance(point,definition.objective_point)>24.0:
				continue
			if !_spawn_hidden_from_initial_squad(point):
				continue
			candidates.append(point)
	while enemy_spawns.size()<12 and !candidates.is_empty():
		var index := rng.randi_range(0,candidates.size()-1)
		var point: Vector3 = candidates.pop_at(index)
		var separated := true
		for other in enemy_spawns:
			if _planar_distance(point,other)<3.0:
				separated = false
				break
		if !separated or !ground_route_exists(point,Vector3(SPINE_X,0,point.z)):
			continue
		enemy_spawns.append(point)
		_add_protected_route(point,1.5)
	while enemy_spawns.size()<12:
		var placed := false
		for z in range(MAP_Z_MIN+2,MAP_Z_MAX-2,2):
			for x in range(MAP_X_MIN+2,MAP_X_MAX-2,2):
				var fallback := Vector3(float(x)+0.5,0,float(z)+0.5)
				if !_cell_is_clear(x,z) or _is_near_key_point(fallback,5.0,true):
					continue
				if _planar_distance(fallback,definition.objective_point)>24.0 or !ground_route_exists(fallback,definition.exit_point):
					continue
				if !_spawn_hidden_from_initial_squad(fallback):
					continue
				var separated := true
				for other in enemy_spawns:
					if _planar_distance(fallback,other)<3.0:
						separated = false
						break
				if !separated:
					continue
				enemy_spawns.append(fallback)
				_add_protected_route(fallback,1.5)
				placed = true
				break
			if placed:
				break
		if !placed:
			push_error("Unable to find a distinct reachable enemy spawn; seed=%d" % map_seed)
			if enemy_spawns.is_empty():
				break
			var safe_duplicate: Vector3 = enemy_spawns[0]
			enemy_spawns.append(safe_duplicate)
			_add_protected_route(safe_duplicate,1.5)

func _choose_civilian_spawns() -> void:
	var candidates: Array[Vector3] = []
	for z in range(-18,19,2):
		for x in range(-16,17,2):
			var point := Vector3(float(x)+0.5,0,float(z)+0.5)
			if !_cell_is_clear(x,z) or _is_near_key_point(point,5.0,true):
				continue
			var near_enemy := false
			for spawn in enemy_spawns:
				if _planar_distance(point,spawn)<5.0:
					near_enemy = true
					break
			if near_enemy or !ground_route_exists(point,definition.exit_point):
				continue
			candidates.append(point)
	while civilian_spawns.size()<2 and !candidates.is_empty():
		var point: Vector3 = candidates.pop_at(rng.randi_range(0,candidates.size()-1))
		var far_enough := true
		for spawn in civilian_spawns:
			if _planar_distance(point,spawn)<5.0:
				far_enough = false
				break
		if !far_enough:
			continue
		civilian_spawns.append(point)
		_add_protected_route(point,1.7)
	while civilian_spawns.size()<2:
		var placed := false
		for z in range(MAP_Z_MIN+2,MAP_Z_MAX-2,2):
			for x in range(MAP_X_MIN+2,MAP_X_MAX-2,2):
				var fallback := Vector3(float(x)+0.5,0,float(z)+0.5)
				if !_cell_is_clear(x,z) or _is_near_key_point(fallback,5.0,true):
					continue
				if !ground_route_exists(fallback,definition.exit_point):
					continue
				var separated := true
				for other in civilian_spawns:
					if _planar_distance(fallback,other)<5.0:
						separated = false
						break
				if !separated:
					continue
				var near_enemy := false
				for spawn in enemy_spawns:
					if _planar_distance(fallback,spawn)<5.0:
						near_enemy = true
						break
				if near_enemy:
					continue
				civilian_spawns.append(fallback)
				_add_protected_route(fallback,1.7)
				placed = true
				break
			if placed:
				break
		if !placed:
			push_error("Unable to find a distinct reachable civilian spawn; seed=%d" % map_seed)
			if civilian_spawns.is_empty():
				break
			var safe_duplicate: Vector3 = civilian_spawns[0]
			civilian_spawns.append(safe_duplicate)
			_add_protected_route(safe_duplicate,1.7)

func _add_random_cover() -> void:
	var placed := 0
	var attempts := 0
	while placed<9 and attempts<180:
		attempts += 1
		var x := rng.randf_range(-17.0,17.0)
		var z := rng.randf_range(-21.0,21.0)
		var w := float([2,3,4][rng.randi_range(0,2)])
		var d := float([1,1.5,2][rng.randi_range(0,2)])
		var h := float([1.18,1.35,2.4,3.0][rng.randi_range(0,3)])
		var yaw := 0.0 if rng.randi_range(0,1)==0 else PI*0.5
		var half_x := absf(cos(yaw))*w*0.5+absf(sin(yaw))*d*0.5
		var half_z := absf(sin(yaw))*w*0.5+absf(cos(yaw))*d*0.5
		var rect := Rect2(Vector2(x-half_x,z-half_z),Vector2(half_x*2,half_z*2))
		if rect.position.x < MAP_X_MIN+1 or rect.end.x > MAP_X_MAX-1 or rect.position.y < MAP_Z_MIN+1 or rect.end.y > MAP_Z_MAX-1:
			continue
		if _rect_hits_paths(rect,0.7):
			continue
		var overlaps := false
		for obstacle in blocked:
			if rect.grow(0.5).intersects(obstacle):
				overlaps = true
				break
		if overlaps:
			continue
		blocked.append(rect)
		var routes_remain_connected := _critical_routes_connected()
		blocked.pop_back()
		if !routes_remain_connected:
			continue
		block(x,z,w,d,h,yaw)
		placed += 1

func _queue_nav_polygon(corners: Array) -> void:
	var polygon := PackedInt32Array()
	for raw_point in corners:
		var point: Vector3 = raw_point
		var key := Vector3i(roundi(point.x*1000.0),roundi(point.y*1000.0),roundi(point.z*1000.0))
		var index: int
		if _nav_vertex_ids.has(key):
			index = int(_nav_vertex_ids[key])
		else:
			index = _nav_vertices.size()
			_nav_vertices.append(point)
			_nav_vertex_ids[key] = index
		polygon.append(index)
	_nav_polygons.append(polygon)

func _add_flat_nav_cell(x: int, z: int, height: float) -> void:
	_queue_nav_polygon([
		Vector3(x,height,z),
		Vector3(x+1,height,z),
		Vector3(x+1,height,z+1),
		Vector3(x,height,z+1),
	])

func _ramp_height(platform: Dictionary, x: float) -> float:
	var top_x := float(platform["top_x"])
	var bottom_x := float(platform["bottom_x"])
	var height := float(platform["height"])
	return height*clampf((x-bottom_x)/(top_x-bottom_x),0.0,1.0)

func build_navigation() -> void:
	_nav_vertices = PackedVector3Array()
	_nav_vertex_ids.clear()
	_nav_polygons.clear()
	for z in range(MAP_Z_MIN,MAP_Z_MAX):
		for x in range(MAP_X_MIN,MAP_X_MAX):
			if _cell_is_clear(x,z):
				_add_flat_nav_cell(x,z,0.0)
	for platform in platforms:
		var x_min := roundi(float(platform["deck_x_min"]))
		var x_max := roundi(float(platform["deck_x_max"]))
		var z_min := roundi(float(platform["z_min"]))
		var z_max := roundi(float(platform["z_max"]))
		var height := float(platform["height"])
		for z in range(z_min,z_max):
			for x in range(x_min,x_max):
				_add_flat_nav_cell(x,z,height)
		var ramp_min := mini(roundi(float(platform["top_x"])),roundi(float(platform["bottom_x"])))
		var ramp_max := maxi(roundi(float(platform["top_x"])),roundi(float(platform["bottom_x"])))
		for z in range(z_min,z_max):
			for x in range(ramp_min,ramp_max):
				_queue_nav_polygon([
					Vector3(x,_ramp_height(platform,float(x)),z),
					Vector3(x+1,_ramp_height(platform,float(x+1)),z),
					Vector3(x+1,_ramp_height(platform,float(x+1)),z+1),
					Vector3(x,_ramp_height(platform,float(x)),z+1),
				])
	var nav := NavigationMesh.new()
	nav.vertices = _nav_vertices
	for polygon in _nav_polygons:
		nav.add_polygon(polygon)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nav
	add_child(region)

func _build_patrol_points() -> void:
	patrol_points.clear()
	for z in [19.0,12.0,5.0,-3.0,-11.0,-19.0]:
		patrol_points.append(Vector3(SPINE_X,0,z))
	for platform in platforms:
		patrol_points.append(platform["top_point"])

func _ready() -> void:
	if definition == null:
		definition = Missions.relay07()
	if map_seed == 0:
		map_seed = int(Time.get_ticks_usec())
	rng.seed = map_seed
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-52,-32,0)
	sun.shadow_enabled = true
	sun.light_energy = 1.25
	sun.light_color = Color("ffe1bd")
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("7699ae")
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color("b9d8e7")
	sky.environment.ambient_light_energy = 0.57
	sky.environment.fog_enabled = true
	sky.environment.fog_light_color = Color("9dbdca")
	sky.environment.fog_density = 0.003
	sky.environment.glow_enabled = true
	sky.environment.glow_intensity = 0.42
	sky.environment.glow_strength = 0.82
	sky.environment.glow_bloom = 0.035
	add_child(sky)
	solid(Vector3(0,-0.25,0),Vector3(42,0.5,50),Color("697d87"))
	_prepare_protected_paths()
	_build_perimeter()
	_build_fixed_landmarks()
	_build_platforms()
	_choose_enemy_spawns()
	_choose_civilian_spawns()
	_add_random_cover()
	_build_patrol_points()
	build_navigation()
	if platforms.is_empty():
		push_error("Generated arena has no walkable raised platform; seed=%d" % map_seed)
	for point in _critical_points():
		if !ground_route_exists(definition.exit_point,point):
			push_error("Generated arena disconnected a critical point; seed=%d point=%s" % [map_seed,str(point)])
