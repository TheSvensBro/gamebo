class_name AmmoCounter
extends Control
# Счётчик патронов в правом нижнем углу: «17+1 | ▮5» (патроны + патрон в стволе | запасные магазины).
# Виден, только пока у активного героя есть ствол. Во время перезарядки показывает полоску.

const W := 94.0
const H := 28.0

var _style := StyleBoxFlat.new()
var _hero: Player = null


func _ready() -> void:
	position = Vector2(382.0, 198.0)
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style.bg_color = Color(0.04, 0.07, 0.12, 0.85)
	_style.border_color = Color(0.3, 0.85, 1.0, 0.75)
	_style.set_border_width_all(1)
	_style.set_corner_radius_all(4)
	visible = false


func _process(_delta: float) -> void:
	_hero = null
	for p in get_tree().get_nodes_in_group("players"):
		if p.active and p.weapon != "":
			_hero = p
			break
	visible = _hero != null
	if visible:
		queue_redraw()


func _draw() -> void:
	if _hero == null:
		return
	var d := WeaponData.get_data(_hero.weapon)
	if d.is_empty():
		return
	draw_style_box(_style, Rect2(0, 0, W, H))
	var font := ThemeDB.fallback_font
	var cal := String(d.caliber)
	var mags := int(_hero.mags.get(cal, 0))
	draw_string(font, Vector2(6, 9), String(d.name).get_slice(" ", 0) + "  " + cal, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(0.55, 0.7, 0.85))
	if _hero.is_reloading():
		draw_string(font, Vector2(6, 22), "ПЕРЕЗАРЯДКА", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.8, 0.3))
		draw_rect(Rect2(5, H - 4, (W - 10) * _hero.reload_progress(), 2), Color(1.0, 0.8, 0.3))
		return
	var low := _hero.ammo + (1 if _hero.chambered else 0) <= 3
	var col := Color(1.0, 0.35, 0.3) if low else Color(1.0, 0.85, 0.35)
	var txt := str(_hero.ammo)
	draw_string(font, Vector2(6, 23), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
	var x := 6.0 + font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 1.0
	if _hero.chambered:
		draw_string(font, Vector2(x, 23), "+1", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.5, 0.9, 1.0))
	draw_line(Vector2(58, 12), Vector2(58, 24), Color(0.3, 0.45, 0.6, 0.8))
	# значок магазина + число запасных
	draw_rect(Rect2(64, 13, 6, 10), Color(0.75, 0.8, 0.9))
	draw_rect(Rect2(65, 14, 4, 8), Color(0.2, 0.25, 0.35))
	draw_rect(Rect2(65, 18, 4, 4), Color(1.0, 0.85, 0.35) if mags > 0 else Color(0.4, 0.4, 0.45))
	draw_string(font, Vector2(74, 23), "×%d" % mags, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1) if mags > 0 else Color(1.0, 0.4, 0.35))
