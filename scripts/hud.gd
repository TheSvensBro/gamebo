class_name Hud
extends CanvasLayer
# Подсказки и сообщения. Другие скрипты вызывают через группу "hud":
#   get_tree().call_group("hud", "show_message", "текст")
#   get_tree().call_group("hud", "set_prompt", "текст")

var _prompt: Label
var _msg: Label
var _msg_time := 0.0
var _fade: ColorRect
var _busy := false


func _ready() -> void:
	add_to_group("hud")
	_prompt = _make_label(244.0)
	_msg = _make_label(24.0)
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


func show_message(text: String) -> void:
	_msg.text = text
	_msg_time = 2.5


func _process(delta: float) -> void:
	if _msg_time > 0.0:
		_msg_time -= delta
		if _msg_time <= 0.0:
			_msg.text = ""
