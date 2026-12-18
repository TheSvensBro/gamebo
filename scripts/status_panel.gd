class_name StatusPanel
extends Control
# Индикаторы в левом верхнем углу: портрет активного героя + красная полоса здоровья + синяя полоса силы
# (сила = и выносливость, и энергия для способностей/оружия; правила трат ещё не решены).
# Зелёная полоса зарезервирована (show_third), назначение пока не придумано.
# Портреты: assets/sprites/portraits/boy.png и girl.png, 48x48. Нет файла = цветная заглушка.

const PORTRAITS := {
	"boy": "res://assets/sprites/portraits/boy.png",
	"girl": "res://assets/sprites/portraits/girl.png",
}
const COLORS := {"boy": Color(0.3, 0.55, 1.0), "girl": Color(1.0, 0.45, 0.6)}
const FRAME := Color(0.5, 0.6, 0.9)
const DARK := Color(0.05, 0.06, 0.12, 0.9)
const BAR_X := 58.0
const BAR_W := 120.0

var show_third := false
var third_ratio := 0.0

var _player: Player
var _tex := {}


func _ready() -> void:
	position = Vector2(6, 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for h in PORTRAITS:
		if ResourceLoader.exists(PORTRAITS[h]):
			_tex[h] = load(PORTRAITS[h])


func _process(_delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Player
	queue_redraw()


func _draw() -> void:
	if _player == null:
		return
	var h: String = _player.hero
	draw_rect(Rect2(0, 0, 52, 52), DARK)
	if _tex.has(h):
		draw_texture(_tex[h], Vector2(2, 2))
	else:
		draw_rect(Rect2(2, 2, 48, 48), COLORS[h])
	draw_rect(Rect2(0, 0, 52, 52), FRAME, false, 1.0)
	_bar(Vector2(BAR_X, 4), Vector2(BAR_W, 11), _player.hp_ratio(), Color(0.9, 0.2, 0.25))
	_bar(Vector2(BAR_X, 18), Vector2(BAR_W, 9), _player.power_ratio(), Color(0.25, 0.6, 1.0))
	if show_third:
		_bar(Vector2(BAR_X, 30), Vector2(BAR_W, 7), third_ratio, Color(0.3, 0.85, 0.4))


func _bar(pos: Vector2, size: Vector2, ratio: float, col: Color) -> void:
	draw_rect(Rect2(pos, size), DARK)
	var fw := (size.x - 2.0) * clampf(ratio, 0.0, 1.0)
	draw_rect(Rect2(pos + Vector2(1, 1), Vector2(fw, size.y - 2.0)), col)
	draw_rect(Rect2(pos + Vector2(1, 1), Vector2(fw, 1.0)), col.lightened(0.4))
	draw_rect(Rect2(pos, size), FRAME, false, 1.0)
