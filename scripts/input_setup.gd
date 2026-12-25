extends Node
# Автозагрузка: регистрирует клавиши управления в коде.
# Все клавиши меняются ТОЛЬКО здесь.

func _ready() -> void:
	_add(&"move_left", [KEY_A, KEY_LEFT])
	_add(&"move_right", [KEY_D, KEY_RIGHT])
	_add(&"move_up", [KEY_W, KEY_UP])
	_add(&"move_down", [KEY_S, KEY_DOWN])
	_add(&"jump", [KEY_SPACE])
	_add(&"switch_character", [KEY_TAB])
	_add(&"menu", [KEY_ESCAPE])  # настройки игры
	_add(&"interact", [KEY_F])
	_add(&"attack", [KEY_J])
	_add(&"costume", [KEY_R])
	_add(&"costume_cycle", [KEY_C])
	_add(&"reload", [KEY_Q])  # перезарядка оружия
	_add(&"inventory", [KEY_I])  # инвентарь
	_add(&"debug_hurt", [KEY_T])    # тест: урон 10
	_add(&"debug_power", [KEY_Y])   # тест: потратить 25 силы
	_add(&"debug_heal", [KEY_U])    # тест: вылечить 10
	_add(&"weapon_wheel", [KEY_E])  # колесо оружия: держать — открыто, отпустить — взять
	_add_mouse(&"weapon_next", MOUSE_BUTTON_WHEEL_DOWN)  # в колесе: следующий ствол категории
	_add_mouse(&"weapon_prev", MOUSE_BUTTON_WHEEL_UP)    # в колесе: предыдущий ствол категории
	_add_mouse(&"shoot", MOUSE_BUTTON_LEFT)
	_add_mouse(&"wheel_confirm", MOUSE_BUTTON_LEFT)  # ЛКМ в «колесе» героев = подтвердить выбор


func _add(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k as Key
		InputMap.action_add_event(action, ev)


func _add_mouse(action: StringName, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
