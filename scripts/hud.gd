class_name Hud
extends CanvasLayer
# Подсказки и сообщения. Другие скрипты вызывают через группу "hud":
#   get_tree().call_group("hud", "show_message", "текст")
#   get_tree().call_group("hud", "set_prompt", "текст")
#   get_tree().call_group("hud", "show_speech", "текст", цвет) — субтитр реплики (печатается)

const TYPE_SPEED := 24.0  # символов в секунду — «живая речь»
const SMILES_DIR := "res://assets/sprites/smiles/"  # картинки-смайлы (сгенерировал автор)

var _prompt: Label
var _msg: Label
var _sub: RichTextLabel  # субтитры диалогов (печатается как речь, со смайлами-картинками)
var _sub_bg: ColorRect   # тёмная плашка под субтитром
var _msg_time := 0.0
var _sub_time := 0.0
var _sub_full := ""    # полный текст реплики
var _sub_chars := 0.0  # сколько символов уже «сказано»
var _sub_total := 0    # всего видимых символов
var _fade: ColorRect
var _busy := false


func _ready() -> void:
	add_to_group("hud")
	_prompt = _make_label(214.0)
	_msg = _make_label(24.0)
	add_child(StatusPanel.new())
	add_child(InventoryScreen.new())
	add_child(WeaponWheel.new())  # колесо выбора оружия (E)
	add_child(AmmoCounter.new())  # счётчик патронов «17+1 | магазины» (виден, пока у героя есть ствол)
	_sub_bg = ColorRect.new()
	_sub_bg.color = Color(0, 0, 0, 0.4)
	_sub_bg.position = Vector2(0, 236)
	_sub_bg.size = Vector2(480, 34)
	_sub_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_bg.visible = false
	add_child(_sub_bg)
	_sub = RichTextLabel.new()
	_sub.bbcode_enabled = true
	_sub.position = Vector2(4, 239)
	_sub.size = Vector2(472, 28)
	_sub.texture_filter = Control.TEXTURE_FILTER_LINEAR  # смайлы гладкие, без «пикселей»
	_sub.add_to_group("smooth")  # управляется настройкой «Сглаживание» (ESC)
	_sub.add_theme_font_size_override("normal_font_size", 13)  # крупно — читается сразу
	_sub.add_theme_color_override("default_color", Color.WHITE)
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sub)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.size = Vector2(480, 270)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)


# Затемнение → выполнить action (например, телепорт в комнату) → плавное появление.
# Вызывать: get_tree().call_group("hud", "transition", callable)
func transition(action: Callable) -> void:
	if _busy:
		return
	_busy = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.18)
	tw.tween_callback(action)
	tw.tween_property(_fade, "color:a", 0.0, 0.18)
	tw.tween_callback(func() -> void: _busy = false)


func _make_label(y: float) -> Label:
	var l := Label.new()
	l.position = Vector2(0, y)
	l.size = Vector2(480, 16)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	add_child(l)
	return l


func set_prompt(text: String) -> void:
	_prompt.text = text


func show_message(text: String, color: Color = Color.WHITE) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", color)
	_msg_time = 2.5


func show_speech(text: String, color: Color) -> void:
	# субтитр реплики: ПЕЧАТАЕТСЯ по буквам — будто персонаж говорит;
	# :имя: в тексте превращается в картинку-смайл (см. assets/sprites/smiles/)
	_sub_full = _to_bbcode(text)
	# имя говорящего («Парень:» / «Девушка:») видно СРАЗУ — печатается только речь после него
	var sep := text.find(": ")
	_sub_chars = float(sep + 2) if (sep >= 0 and (text.begins_with("Парень") or text.begins_with("Девушка"))) else 0.0
	_sub.text = _sub_full
	_sub.visible_characters = int(_sub_chars)
	_sub_total = _sub.get_total_character_count()
	_sub.add_theme_color_override("default_color", color)
	_sub_bg.visible = true
	_sub_time = maxf(3.0, text.length() / TYPE_SPEED + 1.8)


func _to_bbcode(text: String) -> String:
	# :angry: -> [img=20]res://assets/sprites/smiles/angry.png[/img]
	var re := RegEx.new()
	re.compile(":([a-z_]+):")
	return re.sub(text, "[img=22]" + SMILES_DIR + "$1.png[/img]", true)


func _process(delta: float) -> void:
	if _msg_time > 0.0:
		_msg_time -= delta
		if _msg_time <= 0.0:
			_msg.text = ""
	if _sub_time > 0.0:
		_sub_time -= delta
		if _sub_chars < _sub_total:
			# буквы появляются по одной — эффект живой речи
			_sub_chars = minf(_sub_chars + delta * TYPE_SPEED, float(_sub_total))
			_sub.visible_characters = int(_sub_chars)
		if _sub_time <= 0.0:
			_sub.text = ""
			_sub_full = ""
			_sub_bg.visible = false
