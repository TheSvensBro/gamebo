class_name SpeechBubble
extends Node2D
# Комикс-облачко реплики над героем. Понятно, кто говорит: облачко висит
# ровно над говорящим, рамка — цветом героя, хвостик смотрит на него.
# Вызов: SpeechBubble.say(герой, "текст", цвет). Исчезает само через ~2.6 с.

const WIDTH := 148
const LIFETIME := 2.6
const FS := 10       # размер шрифта — крупный, читается сразу
const LH := 12       # высота строки
const BG := Color(0.06, 0.07, 0.13, 0.92)


static func say(parent: Node2D, text: String, color: Color) -> SpeechBubble:
	var b := SpeechBubble.new()
	b._text = text
	b._color = color
	b.position = Vector2(0, -82)  # над головой героя (голова ~ -64)
	parent.add_child(b)
	return b


var _text := ""
var _color := Color.WHITE
var _lines := PackedStringArray()
var _icon: Texture2D  # смайл-картинка из токена :имя:
var _time := LIFETIME
var _h := 24.0  # высота облачка (для поджима в кадр)


func _ready() -> void:
	z_index = 20
	texture_filter = TEXTURE_FILTER_LINEAR  # смайл гладкий, без «пикселей»
	# токен :имя: -> картинка-смайл (res://assets/sprites/smiles/имя.png)
	var re := RegEx.new()
	re.compile(":([a-z_]+):")
	var m := re.search(_text)
	if m != null:
		var path := "res://assets/sprites/smiles/" + m.get_string(1) + ".png"
		if ResourceLoader.exists(path):
			_icon = load(path) as Texture2D
		_text = re.sub(_text, "", true)
	_lines = _wrap(_text, 18)
	_h = 12.0 + _lines.size() * LH
	queue_redraw()


func _process(delta: float) -> void:
	_time -= delta
	if _time < 0.5:
		modulate.a = maxf(_time / 0.5, 0.0)  # плавно гаснет
	if _time <= 0.0:
		queue_free()
		return
	# облачко ВСЕГДА в кадре: поджимаем к краям экрана (герой может стоять у стены/угла)
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		var half: Vector2 = Vector2(480, 270) / cam.zoom * 0.5
		var c: Vector2 = cam.get_screen_center_position()
		var g := global_position
		g.x = clampf(g.x, c.x - half.x + WIDTH / 2.0 + 4.0, c.x + half.x - WIDTH / 2.0 - 4.0)
		g.y = clampf(g.y, c.y - half.y + _h + 6.0, c.y + half.y - 14.0)
		global_position = g


func _wrap(text: String, max_chars: int) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in text.split(" "):
		if line != "" and line.length() + word.length() + 1 > max_chars:
			out.append(line)
			line = word
		else:
			line = word if line == "" else line + " " + word
	if line != "":
		out.append(line)
	return out


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var h := _h
	var rect := Rect2(-WIDTH / 2.0, -h, WIDTH, h)
	draw_rect(rect, BG)
	draw_rect(rect, _color, false, 2.0)  # рамка цветом говорящего
	# хвостик вниз, к герою
	draw_colored_polygon(
		PackedVector2Array([Vector2(-5, -1), Vector2(5, -1), Vector2(0, 8)]), BG)
	for i in _lines.size():
		var pos := Vector2(-WIDTH / 2.0 + 6.0, -h + 12.0 + i * LH)
		# контур + текст: крупно и чётко, не «мылится»
		draw_string_outline(font, pos, _lines[i], HORIZONTAL_ALIGNMENT_LEFT, WIDTH - 12.0, FS, 3, Color.BLACK)
		draw_string(font, pos, _lines[i], HORIZONTAL_ALIGNMENT_LEFT, WIDTH - 12.0, FS, Color.WHITE)
	# смайл в конце последней строки
	if _icon != null:
		var last: String = _lines[_lines.size() - 1] if not _lines.is_empty() else ""
		var tw := font.get_string_size(last, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x
		var by := -h + 12.0 + (_lines.size() - 1) * LH
		draw_texture_rect(_icon, Rect2(-WIDTH / 2.0 + 9.0 + tw, by - 14.0, 17, 17), false)
