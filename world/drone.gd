extends Node3D

## Дрон-разведчик Эхо: висит над разведчиком и подсвечивает противников
## сенсорной меткой (та же система, что у «Вектора», но короче и по площади).
## Тела у дрона нет: пули и рейкасты его игнорируют, враги его не атакуют.

const S = preload("res://world/shapes.gd")
const B = preload("res://combat/balance.gd")

var battle = null
var scout = null
var scan_timer := 0.0
var t := 0.0
var rotor: Node3D

func setup(game, scout_unit: Node3D) -> void:
	battle = game
	scout = scout_unit
	S.box(self, Vector3.ZERO, Vector3(0.34, 0.16, 0.5), Color("22384c"))
	S.box(self, Vector3(0, 0.02, -0.27), Vector3(0.12, 0.08, 0.05), Color("57f5d6"), true)
	rotor = Node3D.new()
	rotor.position = Vector3(0, 0.13, 0)
	add_child(rotor)
	S.box(rotor, Vector3.ZERO, Vector3(0.62, 0.03, 0.08), Color("9ab2c3"))
	S.box(rotor, Vector3.ZERO, Vector3(0.08, 0.03, 0.62), Color("9ab2c3"))
	if scout != null:
		global_position = scout.global_position + Vector3(0, 3.0, 0)

func _physics_process(dt: float) -> void:
	if battle == null or battle.paused or battle.finished:
		return
	t += dt
	var anchor = scout
	if anchor == null or !anchor.alive or anchor.downed:
		anchor = battle.active
	if anchor == null:
		return
	var target: Vector3 = anchor.global_position + anchor.basis * Vector3(0, 0, 2.2) + Vector3(0, 3.1 + sin(t * 2.2) * 0.18, 0)
	global_position = global_position.move_toward(target, 9.0 * dt)
	if rotor != null:
		rotor.rotation.y += dt * 25.0
	scan_timer -= dt
	if scan_timer <= 0:
		scan_timer = B.DRONE_SCAN
		scan()

func scan() -> void:
	if scout == null or battle == null:
		return
	for foe in battle.units:
		if !foe.alive or foe.downed or !scout.is_hostile_to(foe):
			continue
		if global_position.distance_to(foe.eyes.global_position) > B.DRONE_SIGHT:
			continue
		var hit: Dictionary = scout.trace(foe.eyes.global_position, global_position)
		if hit.get("collider") == foe:
			foe.sensor_mark_until = maxf(foe.sensor_mark_until, battle.elapsed + B.DRONE_MARK_TIME)
