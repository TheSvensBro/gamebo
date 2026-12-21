class_name Terminal
extends Area2D
# Терминал открывает красную дверь с таким же id (Door.terminal(pos, id)).
# Для каждой двери с терминалом используй собственный id, совпадающий с door_id двери.
# Позиция узла = низ по центру.
# Спрайты: assets/sprites/terminals.png, ячейка 64x64, 4 колонки: 0 и 1 = синий экран (мигают,
# это анимация ожидания), 2 = красный (взлом не удался), 3 = зелёный (доступ разрешён).
# Строки (style): 0 = большой терминал, 1 = настольный терминал, 2 = панель-читалка на стене.
# БУДУЩЕЕ (решение автора, пока не сделано): без нужного ключа можно пробовать взлом (угадать пароль);
# неудача = красный экран (deny()) и прибегают враги.

const SHEET_PATH := "res://assets/sprites/terminals.png"
const SHOW_IDS := true
const CELL := 64

enum State { IDLE, GRANTED, DENIED }

var target_id := ""
var style := 0
var state: State = State.IDLE
var used := false

var _atlas: AtlasTexture
var _t := 0.0


static func create(bottom_center: Vector2, id: String, terminal_style: int = 0) -> Terminal:
	var t := Terminal.new()
	t.position = bottom_center
	t.target_id = id
	t.style = terminal_style
	return t


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR  # гладкая графика объектов (без «пикселей»)
	add_to_group("smooth")
	collision_layer = 8
	collision_mask = 0
	add_to_group("interactable")
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(40, 56)
	cs.shape = r
	cs.position = Vector2(0, -28)
	add_child(cs)

	if ResourceLoader.exists(SHEET_PATH):
		_atlas = AtlasTexture.new()
		_atlas.atlas = load(SHEET_PATH) as Texture2D
		_set_frame(0)
		var s := Sprite2D.new()
		s.texture = _atlas
		s.centered = false
		s.position = Vector2(-CELL / 2.0, -CELL)
		add_child(s)


func _set_frame(col: int) -> void:
	if _atlas != null:
		_atlas.region = Rect2(col * CELL, style * CELL, CELL, CELL)


func _process(delta: float) -> void:
	if _atlas == null or state != State.IDLE:
		return
	_t += delta
	_set_frame(int(_t / 0.7) % 2)   # мигание синего экрана


func get_prompt(_player: Player) -> String:
	if used:
		return ""
	return "F — использовать терминал"


func interact(_player: Player) -> void:
	if used:
		return
	var found := false
	for n in get_tree().get_nodes_in_group("doors"):
		var door := n as Door
		if door != null and door.door_id == target_id:
			door.unlock_and_open()
			found = true
	if found:
		used = true
		_grant()
	else:
		get_tree().call_group("hud", "show_message", "Ошибка: дверь не найдена")


func _grant() -> void:
	state = State.GRANTED
	_set_frame(3)
	get_tree().call_group("hud", "show_message", "Доступ разрешён")
	queue_redraw()


# Для будущего взлома: красный экран (потом здесь же вызвать появление врагов)
func deny() -> void:
	state = State.DENIED
	_set_frame(2)
	queue_redraw()


func _draw() -> void:
	if _atlas == null:
		draw_rect(Rect2(-14, -12, 28, 12), Color(0.18, 0.2, 0.32))
		draw_rect(Rect2(-11, -32, 22, 20), Color(0.1, 0.12, 0.2))
		var screen := Color(0.2, 1.0, 0.5) if used else Color(0.2, 0.8, 1.0)
		draw_rect(Rect2(-9, -30, 18, 16), screen)
	if SHOW_IDS:
		draw_string(ThemeDB.fallback_font, Vector2(-12, -CELL - 3), target_id, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 0.9, 0.3))
