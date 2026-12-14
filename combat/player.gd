extends RefCounted

func down(key: Key) -> bool:
	return Input.is_physical_key_pressed(key)

func look(unit, motion: Vector2):
	var sensitivity: float = 0.0022*unit.camera.fov/78.0
	unit.rotate_y(-motion.x*sensitivity)
	unit.eyes.rotation.x = clampf(unit.eyes.rotation.x-motion.y*sensitivity,-1.48,1.48)

func tick(unit, _dt):
	unit.aiming = false
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or unit.battle.menu:
		return
	unit.crouch(down(KEY_CTRL) or down(KEY_C))
	unit.aiming = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var axis := Vector3(int(down(KEY_D))-int(down(KEY_A)),0,int(down(KEY_S))-int(down(KEY_W)))
	var pace := 0.46 if unit.crouched or unit.aiming else (1.55 if down(KEY_SHIFT) else 1.0)
	unit.wish = unit.basis*axis.normalized()*unit.speed*pace
	if down(KEY_SPACE) and unit.is_on_floor() and !unit.crouched:
		unit.velocity.y = 7
	if down(KEY_R):
		unit.reload_weapon()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and !unit.battle.block_fire:
		unit.fire()
