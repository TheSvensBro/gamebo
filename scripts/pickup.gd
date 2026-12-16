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


func _ready() -> void:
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


func get_prompt(_player: Player) -> String:
	return "E — взять: " + item_name


func interact(player: Player) -> void:
	player.add_item(item_id)
	get_tree().call_group("hud", "show_message", "Получено: " + item_name)
	queue_free()


func _draw() -> void:
	if _has_sprite:
		return
	draw_rect(Rect2(-6, -10, 12, 8), Color(0.2, 0.2, 0.3))
	draw_rect(Rect2(-5, -9, 10, 6), Color(1.0, 0.8, 0.2))
	draw_rect(Rect2(-4, -8, 3, 2), Color(0.2, 0.2, 0.3))
