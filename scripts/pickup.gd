class_name Pickup
extends Area2D
# Предмет, который берётся клавишей E (например, ключ-карта).
# Позиция узла = низ по центру. Спрайт из assets/sprites/items.png
# (ячейки 32x32, 8 колонок x 2 строки). Если PNG нет, рисуется заглушка.

const ITEMS_PATH := "res://assets/sprites/items.png"
const CELL := 32
# id предмета -> номер ячейки в items.png (строка*8 + колонка)
const ICON_INDEX := {
	"keycard": 0, "keycard_blue": 1, "keycard_red": 2, "keycard_green": 3,
	"key": 4, "medkit": 5, "syringe": 6, "battery": 7,
	"chip": 8, "document": 9, "folder": 10, "flashlight": 11,
	"ammo": 12, "grenade": 13, "labcoat": 14, "sneakers": 15,
}

var item_id := ""
var item_name := ""
var _has_sprite := false


static func create(bottom_center: Vector2, id: String, display_name: String) -> Pickup:
	var p := Pickup.new()
	p.position = bottom_center
	p.item_id = id
	p.item_name = display_name
	return p


var _t := 0.0      # время для плавного покачивания
var _base := Vector2.ZERO
var _glow: GradientTexture2D  # мягкое размытое сияние (радиальный градиент)

# цвет сияния под каждый предмет
const GLOW_COLORS := {
	"keycard": Color(1.0, 0.85, 0.3),
	"medkit": Color(1.0, 0.35, 0.4),
}


func _ready() -> void:
	_base = position
	_t = randf_range(0.0, TAU)  # разная фаза — предметы качаются не синхронно
	_glow = _make_glow(GLOW_COLORS.get(item_id, Color(1.0, 0.85, 0.45)))
	texture_filter = TEXTURE_FILTER_LINEAR  # гладкая графика объектов (без «пикселей»)
	add_to_group("smooth")
	collision_layer = 8
	collision_mask = 0
	add_to_group("interactable")
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(28, 24)
	cs.shape = r
	cs.position = Vector2(0, -12)
	add_child(cs)

	if ICON_INDEX.has(item_id) and ResourceLoader.exists(ITEMS_PATH):
		var idx: int = ICON_INDEX[item_id]
		var at := AtlasTexture.new()
		at.atlas = load(ITEMS_PATH) as Texture2D
		at.region = Rect2((idx & 7) * CELL, (idx >> 3) * CELL, CELL, CELL)
		var s := Sprite2D.new()
		s.texture = at
		s.centered = false
		s.position = Vector2(-CELL / 2.0, -CELL)
		add_child(s)
		_has_sprite = true


func _make_glow(c: Color) -> GradientTexture2D:
	# радиальный градиент — сияние ровное и размытое, без круглых краёв
	var tex := GradientTexture2D.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(c.r, c.g, c.b, 0.32), Color(c.r, c.g, c.b, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 96
	tex.height = 96
	return tex


func _process(delta: float) -> void:
	# предмет ПАРИТ над землёй и плавно качается
	_t += delta
	position = _base + Vector2(sin(_t * 1.3) * 1.5, sin(_t * 2.0) * 2.0 - 3.0)
	queue_redraw()  # подсветка пульсирует


func get_prompt(_player: Player) -> String:
	return "F — взять: " + item_name


func interact(player: Player) -> void:
	player.add_item(item_id)
	get_tree().call_group("hud", "show_message", "Получено: " + item_name)
	queue_free()


func _draw() -> void:
	# мягкое сияние в цвет предмета — ТОЛЬКО на лёгкой сложности (настройка «Сложность»)
	if Settings.glow_items() and _glow != null:
		draw_texture_rect(_glow, Rect2(-20, -30, 40, 40), false, Color(1, 1, 1, 0.75 + 0.25 * sin(_t * 2.0)))
	if _has_sprite:
		return
	draw_rect(Rect2(-6, -10, 12, 8), Color(0.2, 0.2, 0.3))
	draw_rect(Rect2(-5, -9, 10, 6), Color(1.0, 0.8, 0.2))
	draw_rect(Rect2(-4, -8, 3, 2), Color(0.2, 0.2, 0.3))
