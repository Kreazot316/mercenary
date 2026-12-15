extends RefCounted

## Регистрация действий ввода кодом: такие настройки не зависят от ручной
## сериализации InputEvent в project.godot и одинаково работают везде.
## Вызывается один раз из battle._ready(); повторные вызовы безопасны.

static func _add_key(action: String, keycode: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and event.physical_keycode == keycode:
			return
	var key_event := InputEventKey.new()
	key_event.physical_keycode = keycode
	InputMap.action_add_event(action, key_event)

static func _add_mouse(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for event in InputMap.action_get_events(action):
		if event is InputEventMouseButton and event.button_index == button:
			return
	var mouse_event := InputEventMouseButton.new()
	mouse_event.button_index = button
	InputMap.action_add_event(action, mouse_event)

static func register_all() -> void:
	_add_key("move_forward", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("sprint", KEY_SHIFT)
	_add_key("jump", KEY_SPACE)
	_add_key("crouch", KEY_CTRL)
	_add_key("crouch", KEY_C)
	_add_key("reload", KEY_R)
	_add_key("interact", KEY_E)
	_add_key("orders", KEY_Q)
	_add_key("pause", KEY_ESCAPE)
	_add_key("retreat", KEY_T)
	_add_key("stim", KEY_G)
	_add_key("fullscreen", KEY_F11)
	_add_key("confirm", KEY_ENTER)
	_add_key("confirm", KEY_KP_ENTER)
	_add_key("select_all", KEY_0)
	for i in range(1, 5):
		_add_key("switch_%d" % i, KEY_1 + i - 1)
	_add_mouse("fire", MOUSE_BUTTON_LEFT)
	_add_mouse("aim", MOUSE_BUTTON_RIGHT)
