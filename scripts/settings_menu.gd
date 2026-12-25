class_name SettingsMenu
extends CanvasLayer
# Настройки игры (ESC). ВСЕ строки рабочие:
#   Реплики героев — субтитр / облачко;
#   Экран — окно / полный экран;
#   Разрешение — 1280x720 ... 3840x2160 (окно реально меняется);
#   Сглаживание — гладкие спрайты / пиксельные;
#   Эффекты — полные / упрощённые (переход между героями).
# Управление: W/S — выбор строки, A/D — менять значение, клик — тоже, ESC — закрыть.
# На время меню игра стоит на паузе (process_mode = ALWAYS у самого меню).

var _sel := 0
var _opened := false
var _buttons: Array = []
var _labels: Array = []
var _res_slider: HSlider
var _res_label: Label


func _ready() -> void:
	layer = 45
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS  # работает, даже когда игра на паузе

	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.78)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.07, 0.13, 0.97)
	sb.border_color = Color(0.4, 0.7, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = Vector2(85, 18)
	add_child(panel)

	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(310, 0)
	panel.add_child(v)

	var title := Label.new()
	title.text = "НАСТРОЙКИ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 16)
	v.add_child(title)

	_add_row(v, "Реплики героев:")
	_add_row(v, "Экран:")
	_add_res_row(v)  # разрешение — ПОЛЗУНОК, как в играх
	_add_row(v, "Сглаживание:")
	_add_row(v, "Эффекты:")
	_add_row(v, "Сложность:")

	var hint := Label.new()
	hint.text = "W/S — выбор · A/D — значение (A — меньше) · клик · ESC — закрыть"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 9)
	hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
	v.add_child(hint)

	_update_all()


func _add_res_row(v: VBoxContainer) -> void:
	# строка «Разрешение» с ползунком: тянешь — окно меняется
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var l := Label.new()
	l.text = "Разрешение:"
	l.add_theme_font_size_override("font_size", 11)
	row.add_child(l)
	_res_slider = HSlider.new()
	_res_slider.min_value = 0
	_res_slider.max_value = Settings.GFX_NAMES.size() - 1
	_res_slider.step = 1
	_res_slider.custom_minimum_size = Vector2(120, 18)
	_res_slider.value = Settings.graphics_level
	_res_slider.value_changed.connect(_on_res_changed)
	_res_slider.drag_ended.connect(_on_res_drag_ended)
	row.add_child(_res_slider)
	_res_label = Label.new()
	_res_label.custom_minimum_size = Vector2(82, 0)
	_res_label.add_theme_font_size_override("font_size", 10)
	row.add_child(_res_label)
	_buttons.append(null)  # место строки 2 (ползунок вместо кнопки)
	_labels.append(l)


func _on_res_changed(val: float) -> void:
	Settings.graphics_level = int(val)
	_res_label.text = Settings.GFX_NAMES[clampi(int(val), 0, Settings.GFX_NAMES.size() - 1)]


func _on_res_drag_ended(changed: bool) -> void:
	# применяем, когда отпустили ползунок — окно не дёргается при перетаскивании
	if changed:
		Settings.apply_window()
		Settings.save_settings()


func _add_row(v: VBoxContainer, label: String) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 11)
	row.add_child(l)
	var b := Button.new()
	b.custom_minimum_size = Vector2(175, 26)
	b.add_theme_font_size_override("font_size", 11)
	var idx := _buttons.size()
	b.pressed.connect(func() -> void:
		_sel = idx
		_change_value(1))
	row.add_child(b)
	_buttons.append(b)
	_labels.append(l)


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("menu") and not WeaponWheel.blocks_menu():  # пока открыто колесо оружия (держат E), Esc не действует
		_set_open(not _opened)
	if not _opened:
		return
	if Input.is_action_just_pressed("move_up"):
		_sel = wrapi(_sel - 1, 0, _buttons.size())
		_update_all()
	if Input.is_action_just_pressed("move_down"):
		_sel = wrapi(_sel + 1, 0, _buttons.size())
		_update_all()
	if Input.is_action_just_pressed("move_left"):
		_change_value(-1)
	if Input.is_action_just_pressed("move_right"):
		_change_value(1)


func _change_value(dir: int) -> void:
	match _sel:
		0:
			Settings.speech_bubbles = not Settings.speech_bubbles
		1:
			Settings.fullscreen = not Settings.fullscreen
		2:
			Settings.graphics_level = wrapi(Settings.graphics_level + dir, 0, Settings.GFX_NAMES.size())
			_res_slider.value = Settings.graphics_level
			Settings.apply_window()
			Settings.save_settings()
		3:
			Settings.smooth = not Settings.smooth
		4:
			Settings.fx_high = not Settings.fx_high
		5:
			Settings.difficulty = 1 - Settings.difficulty
	Settings.apply_all()
	Settings.save_settings()
	_update_all()


func _set_open(v: bool) -> void:
	_opened = v
	visible = v
	# игра ЗАМИРАЕТ полностью: герои, пули, диалоги — всё стоит
	get_tree().paused = v
	get_tree().call_group("crosshair", "hide_crosshair")
	if v:
		_update_all()
	else:
		for p in get_tree().get_nodes_in_group("players"):
			if p.active and p.weapon != "":
				get_tree().call_group("crosshair", "show_crosshair")
				break


func _update_all() -> void:
	_buttons[0].text = "ОБЛАЧКО" if Settings.speech_bubbles else "СУБТИТР"
	_buttons[1].text = "ПОЛНЫЙ ЭКРАН" if Settings.fullscreen else "ОКНО"
	_res_slider.set_value_no_signal(Settings.graphics_level)
	_res_label.text = Settings.GFX_NAMES[clampi(Settings.graphics_level, 0, Settings.GFX_NAMES.size() - 1)]
	_buttons[3].text = "ГЛАДКОЕ (HD)" if Settings.smooth else "ПИКСЕЛЬНОЕ"
	_buttons[4].text = "ПОЛНЫЕ" if Settings.fx_high else "УПРОЩЁННЫЕ"
	_buttons[5].text = "СЛОЖНАЯ" if Settings.difficulty == 1 else "ЛЁГКАЯ"
	for i in _labels.size():
		_labels[i].add_theme_color_override("font_color",
			Color(1.0, 0.9, 0.4) if i == _sel else Color.WHITE)
