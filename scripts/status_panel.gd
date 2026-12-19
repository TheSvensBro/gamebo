class_name StatusPanel
extends Control
# Индикаторы в левом верхнем углу: портрет активного героя + красная (здоровье), синяя (сила)
# и зелёная (резерв, назначение не придумано) полосы.
# Портреты: assets/sprites/portraits/boy.png и girl.png — любого размера, масштабируются до 48x48.
# Нет файла = цветная заглушка.

const PORTRAITS := {
	"boy": "res://assets/sprites/portraits/boy.png",
	"girl": "res://assets/sprites/portraits/girl.png",
}
const COLORS := {"boy": Color(0.35, 0.6, 1.0), "girl": Color(1.0, 0.5, 0.7)}
const DARK := Color(0.04, 0.05, 0.1, 0.92)
const FRAME := Color(0.55, 0.65, 0.95)
const PORTRAIT := 48
const BAR_X := 58.0
const BAR_W := 120.0

var third_ratio := 1.0   # зелёная полоса: пока всегда полная (назначение не придумано)

var _player: Player
var _tex := {}


func _ready() -> void:
	position = Vector2(6, 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for h in PORTRAITS:
		var path: String = PORTRAITS[h]
		if ResourceLoader.exists(path):
			var img: Image = (load(path) as Texture2D).get_image()
			if img.is_compressed():
				img.decompress()
			img.resize(PORTRAIT, PORTRAIT, Image.INTERPOLATE_LANCZOS)
			_tex[h] = ImageTexture.create_from_image(img)


func _process(_delta: float) -> void:
	_player = null
	for p in get_tree().get_nodes_in_group("players"):
		var pl := p as Player
		if pl != null and pl.active:
			_player = pl
			break
	queue_redraw()


func _draw() -> void:
	if _player == null:
		return
	var h: String = _player.hero
	var accent: Color = COLORS[h]
	draw_rect(Rect2(-3, -3, 188, 58), Color(0.02, 0.03, 0.08, 0.55))   # общая плашка
	draw_rect(Rect2(0, 0, 52, 52), DARK)
	if _tex.has(h):
		draw_texture(_tex[h], Vector2(2, 2))
	else:
		draw_rect(Rect2(2, 2, PORTRAIT, PORTRAIT), accent.darkened(0.3))
	draw_rect(Rect2(0, 0, 52, 52), accent, false, 1.0)                 # рамка цветом героя
	draw_rect(Rect2(1, 1, 50, 50), accent.darkened(0.55), false, 1.0)
	_bar(Vector2(BAR_X, 3), Vector2(BAR_W, 14), _player.hp_ratio(), Color(0.92, 0.2, 0.25))
	_bar(Vector2(BAR_X, 21), Vector2(BAR_W, 12), _player.power_ratio(), Color(0.25, 0.6, 1.0))
	_bar(Vector2(BAR_X, 37), Vector2(BAR_W, 10), third_ratio, Color(0.3, 0.85, 0.4))


func _bar(pos: Vector2, sz: Vector2, ratio: float, col: Color) -> void:
	draw_rect(Rect2(pos, sz), DARK)
	var fw := (sz.x - 2.0) * clampf(ratio, 0.0, 1.0)
	var half := floorf((sz.y - 2.0) / 2.0)
	draw_rect(Rect2(pos + Vector2(1, 1), Vector2(fw, half)), col.lightened(0.25))
	draw_rect(Rect2(pos + Vector2(1, 1 + half), Vector2(fw, sz.y - 2.0 - half)), col.darkened(0.2))
	draw_rect(Rect2(pos + Vector2(1, 1), Vector2(fw, 1.0)), col.lightened(0.55))
	for i in [1, 2, 3]:   # деления на 25 / 50 / 75 %
		draw_rect(Rect2(pos.x + 1.0 + (sz.x - 2.0) * i / 4.0, pos.y + 1.0, 1.0, sz.y - 2.0), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(pos, sz), FRAME, false, 1.0)
