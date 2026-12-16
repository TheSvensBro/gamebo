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
	_add(&"interact", [KEY_E])


func _add(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k as Key
		InputMap.action_add_event(action, ev)
