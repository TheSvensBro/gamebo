class_name Crosshair
extends CanvasLayer
# Прицел: рисуется поверх всего, следует за курсором мыши. Системный курсор скрыт.

class Reticle extends Node2D:
	func _draw() -> void:
		var col := Color(1.0, 0.25, 0.3)
		draw_line(Vector2(-8, 0), Vector2(-3, 0), col, 1.5)
		draw_line(Vector2(3, 0), Vector2(8, 0), col, 1.5)
		draw_line(Vector2(0, -8), Vector2(0, -3), col, 1.5)
		draw_line(Vector2(0, 3), Vector2(0, 8), col, 1.5)
		draw_circle(Vector2.ZERO, 1.5, col)

var _dot: Reticle


func _ready() -> void:
	layer = 50
	visible = false
	add_to_group("crosshair")
	_dot = Reticle.new()
	add_child(_dot)


func show_crosshair() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func hide_crosshair() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(_delta: float) -> void:
	_dot.position = get_viewport().get_mouse_position()
	_dot.queue_redraw()
