class_name Ladder
extends Area2D
# Лестница. Позиция узла = низ по центру, лестница растёт вверх.

var size := Vector2(12, 96)


static func create(bottom_center: Vector2, height: float) -> Ladder:
	var l := Ladder.new()
	l.position = bottom_center
	l.size = Vector2(12, height)
	return l


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	add_to_group("ladder")
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = Vector2(0, -size.y / 2.0)
	add_child(shape)


func _draw() -> void:
	var c := Color(0.7, 0.55, 0.25)
	draw_line(Vector2(-4, 0), Vector2(-4, -size.y), c, 1.0)
	draw_line(Vector2(4, 0), Vector2(4, -size.y), c, 1.0)
	var y := -4.0
	while y > -size.y:
		draw_line(Vector2(-4, y), Vector2(4, y), c, 1.0)
		y -= 8.0
