class_name ComicIntro
extends CanvasLayer
# Комикс-кат-сцена предыстории из 4 кадров с плавными переходами.
# Показывается при старте игры. Спрайты ищутся в assets/sprites/intro/intro_frame_1..4.png.
# Если файлов нет — рисуются стильные неоновые комикс-панели с текстом.
# Пропуск / следующий кадр по Пробел / Enter / F / ЛКМ или кнопке «Пропустить».

signal intro_finished

const INTRO_PATH := "res://assets/sprites/intro/intro_frame_%d.png"
const FADE_TIME := 0.4
const FRAME_DURATION := 6.0  # автоматическая смена кадра через 6 секунд

const FRAMES_DATA := [
	{
		"title": "КАДР 1: ВТОРЖЕНИЕ",
		"text": "Ночь. Секретный подземный научный комплекс.\nНеизвестный оперативник в чёрном костюме проникает в лабораторию через вентиляцию и открывает огонь по охране.",
		"color": Color(0.35, 0.65, 1.0)
	},
	{
		"title": "КАДР 2: ПОХИЩЕНИЕ ДАННЫХ",
		"text": "Человек в чёрном пробирается к главному терминалу в глубине комплекса.\nОн взламывает серверы и скачивает секретные файлы проекта на зашифрованный диск.",
		"color": Color(1.0, 0.8, 0.3)
	},
	{
		"title": "КАДР 3: ШАЛЬНАЯ ПУЛЯ",
		"text": "Ответный огонь выжившей охраны! Трассирующая пуля пробивает гигантские стеклянные капсулы.\nСтекло трескается, неоновая жидкость выплёскивается под давлением.",
		"color": Color(1.0, 0.35, 0.35)
	},
	{
		"title": "КАДР 4: ПРОБУЖДЕНИЕ",
		"text": "Капсулы разлетаются на осколки. Герои вываливаются на холодный пол в клубах пара,\nвыдёргивая кислородные трубки. Память стёрта. Сирены мигают красным... Игра начинается!",
		"color": Color(0.45, 0.95, 0.65)
	}
]

var _current_frame := 0
var _texture_rect: TextureRect
var _title_label: Label
var _text_label: Label
var _fade_rect: ColorRect
var _skip_btn: Button
var _stub_panel: Node2D
var _animating := false
var _auto_timer := 0.0


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Затемнение заднего плана
	var back := ColorRect.new()
	back.color = Color(0.02, 0.02, 0.05, 0.95)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)

	# Спрайт картинки кадра (16:9 по центру)
	_texture_rect = TextureRect.new()
	_texture_rect.position = Vector2(40, 20)
	_texture_rect.size = Vector2(400, 175)
	_texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_texture_rect.texture_filter = Control.TEXTURE_FILTER_LINEAR
	add_child(_texture_rect)

	# Заглушка, если PNG-картинки нет
	_stub_panel = StubPanel.new()
	_stub_panel.position = Vector2(40, 20)
	add_child(_stub_panel)

	# Нижняя панель текста (комикс-плашка)
	var text_panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.14, 0.9)
	sb.border_color = Color(0.4, 0.7, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	text_panel.add_theme_stylebox_override("panel", sb)
	text_panel.position = Vector2(40, 198)
	text_panel.size = Vector2(400, 64)
	add_child(text_panel)

	var vbox := VBoxContainer.new()
	text_panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 10)
	vbox.add_child(_title_label)

	_text_label = Label.new()
	_text_label.add_theme_font_size_override("font_size", 8)
	_text_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.95))
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	vbox.add_child(_text_label)

	# Кнопка «Пропустить»
	_skip_btn = Button.new()
	_skip_btn.text = "Пропустить [Esc]"
	_skip_btn.position = Vector2(360, 6)
	_skip_btn.size = Vector2(110, 18)
	_skip_btn.add_theme_font_size_override("font_size", 8)
	_skip_btn.pressed.connect(_finish_intro)
	add_child(_skip_btn)

	# Подсказка снизу
	var hint := Label.new()
	hint.text = "Пробел / Enter / ЛКМ — далее"
	hint.position = Vector2(40, 262)
	hint.add_theme_font_size_override("font_size", 7)
	hint.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
	add_child(hint)

	# Экран перехода между кадрами
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)

	_display_frame(0)


func _process(delta: float) -> void:
	if _animating:
		return

	_auto_timer += delta
	if _auto_timer >= FRAME_DURATION:
		_next_frame()
		return

	if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("shoot"):
		_next_frame()
	elif Input.is_action_just_pressed("menu"):
		_finish_intro()


func _next_frame() -> void:
	if _current_frame + 1 < FRAMES_DATA.size():
		_switch_to_frame(_current_frame + 1)
	else:
		_finish_intro()


func _switch_to_frame(idx: int) -> void:
	_animating = true
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, FADE_TIME)
	tw.tween_callback(_display_frame.bind(idx))
	tw.tween_property(_fade_rect, "color:a", 0.0, FADE_TIME)
	tw.tween_callback(func(): _animating = false)


func _display_frame(idx: int) -> void:
	_current_frame = idx
	_auto_timer = 0.0
	var data: Dictionary = FRAMES_DATA[idx]
	_title_label.text = data["title"]
	_title_label.add_theme_color_override("font_color", data["color"])
	_text_label.text = data["text"]

	var path: String = INTRO_PATH % (idx + 1)
	if ResourceLoader.exists(path):
		_texture_rect.texture = load(path) as Texture2D
		_texture_rect.visible = true
		_stub_panel.visible = false
	else:
		_texture_rect.visible = false
		_stub_panel.visible = true
		(_stub_panel as StubPanel).setup(data["title"], data["color"], idx + 1)


func _finish_intro() -> void:
	if _animating:
		return
	_animating = true
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, FADE_TIME)
	tw.tween_callback(func():
		intro_finished.emit()
		queue_free()
	)


class StubPanel extends Node2D:
	var title_text := ""
	var theme_color := Color.CYAN
	var frame_num := 1

	func setup(t: String, c: Color, num: int) -> void:
		title_text = t
		theme_color = c
		frame_num = num
		queue_redraw()

	func _draw() -> void:
		# Рендер стильной неоновой комикс-панели заглушки
		var w := 400.0
		var h := 175.0
		draw_rect(Rect2(0, 0, w, h), Color(0.08, 0.09, 0.16))
		draw_rect(Rect2(0, 0, w, h), theme_color, false, 2.0)
		# Неоновая сетка фона
		for x in range(0, int(w), 40):
			draw_line(Vector2(x, 0), Vector2(x, h), Color(theme_color, 0.08), 1.0)
		for y in range(0, int(h), 35):
			draw_line(Vector2(0, y), Vector2(w, y), Color(theme_color, 0.08), 1.0)
		# Римский номер кадра на фоне
		draw_string(ThemeDB.fallback_font, Vector2(w / 2.0 - 20, h / 2.0 + 15), "0%d" % frame_num, HORIZONTAL_ALIGNMENT_CENTER, -1, 48, Color(theme_color, 0.15))
		draw_string(ThemeDB.fallback_font, Vector2(w / 2.0 - 150, h / 2.0 - 10), title_text, HORIZONTAL_ALIGNMENT_CENTER, 300, 14, theme_color)
		draw_string(ThemeDB.fallback_font, Vector2(w / 2.0 - 180, h / 2.0 + 35), "[Положите PNG-файл intro_frame_%d.png в assets/sprites/intro/]" % frame_num, HORIZONTAL_ALIGNMENT_CENTER, 360, 9, Color(0.7, 0.7, 0.8))