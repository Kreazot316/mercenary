extends RefCounted

func look(unit, motion: Vector2):
	var sensitivity: float = 0.0022*unit.camera.fov/78.0
	unit.rotate_y(-motion.x*sensitivity)
	unit.eyes.rotation.x = clampf(unit.eyes.rotation.x-motion.y*sensitivity,-1.48,1.48)

func tick(unit, _dt):
	unit.aiming = false
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or unit.battle.menu:
		return
	unit.crouch(Input.is_action_pressed("crouch"))
	unit.aiming = Input.is_action_pressed("aim")
	var axis: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var pace := 0.46 if unit.crouched or unit.aiming else (1.55 if Input.is_action_pressed("sprint") else 1.0)
	unit.wish = unit.basis*Vector3(axis.x,0,axis.y).normalized()*unit.speed*pace
	if Input.is_action_pressed("jump") and unit.is_on_floor() and !unit.crouched:
		unit.velocity.y = 7
	if Input.is_action_pressed("reload"):
		unit.reload_weapon()
	if Input.is_action_pressed("fire") and !unit.battle.block_fire:
		unit.fire()
