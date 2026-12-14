extends Node2D
# Тестовая комната, собирается кодом. Заглушки вместо спрайтов.
# Мир: x 0..1600, пол на y=240.

const WORLD_W := 1600
const WORLD_H := 272


func _ready() -> void:
	_box(Rect2(0, 240, WORLD_W, 32))          # пол
	_box(Rect2(-16, 0, 16, WORLD_H))          # левая стена
	_box(Rect2(WORLD_W, 0, 16, WORLD_H))      # правая стена
	_box(Rect2(400, 170, 300, 12))            # платформа
	_box(Rect2(800, 208, 48, 32))             # ступень 1
	_box(Rect2(880, 176, 48, 64))             # ступень 2

	add_child(Ladder.create(Vector2(380, 240), 90))

	var player := Player.new()
	player.position = Vector2(60, 240)
	add_child(player)
	player.camera.limit_left = 0
	player.camera.limit_right = WORLD_W
	player.camera.limit_top = 0
	player.camera.limit_bottom = WORLD_H


func _box(r: Rect2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = r.position + r.size / 2.0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	body.add_child(shape)
	var vis := ColorRect.new()
	vis.color = Color(0.25, 0.25, 0.4)
	vis.size = r.size
	vis.position = -r.size / 2.0
	body.add_child(vis)
	add_child(body)
