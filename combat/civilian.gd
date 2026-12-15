extends RefCounted

## Контроллер некомбатанта: бродит около дома, при тревоге бежит к точке эвакуации.
## Оружия нет; Fighter настраивается с gear=null, урона не получает и не наносит.

const Spacing = preload("res://combat/spacing.gd")

var home := Vector3.ZERO
var target := Vector3.INF
var routed := Vector3.INF
var decision := 0.0
var fleeing := false

func tick(u, dt):
	u.wish = Vector3.ZERO
	if !u.battle.navigation_ready:
		return
	decision -= dt
	var mission = u.battle.mission
	if mission != null and mission.alarm and !fleeing:
		fleeing = true
		target = Spacing.place(u, mission.exit_point, [])
	if decision <= 0 or u.position.distance_to(target) < 0.8:
		decision = randf_range(4.0, 9.0)
		if fleeing:
			target = Spacing.place(u, mission.exit_point, [])
		else:
			target = Spacing.place(u, home + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)), [])
	if routed != target:
		routed = target
		u.agent.target_position = target
	var step: Vector3 = u.agent.get_next_path_position() - u.position
	step.y = 0
	var motion := Vector3.ZERO
	if !u.agent.is_navigation_finished() and u.position.distance_to(target) > 0.3:
		motion = step.normalized()
	for other in u.battle.units:
		if other == u or !other.alive:
			continue
		var gap: Vector3 = u.position - other.position
		gap.y = 0
		if gap.length() < 1.2 and gap.length() > 0.01:
			motion += gap.normalized() * (1.2 - gap.length())
	u.wish = motion.limit_length() * u.speed * (0.9 if fleeing else 0.5)
	if motion.length() > 0.1:
		u.rotation.y = atan2(-motion.x, -motion.z)
