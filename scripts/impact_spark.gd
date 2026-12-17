class_name ImpactSpark
extends Node2D
# Искры в месте попадания пули (в стену и т.п.), чтобы пуля не исчезала бесследно.
# Сам себя удаляет через LIFETIME секунд.

const LIFETIME := 0.18

var _life := 0.0
var color := Color(1.0, 0.85, 0.3)


func _process(delta: float) -> void:
	_life += delta
	if _life >= LIFETIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t: float = _life / LIFETIME
	var r: float = lerp(2.0, 9.0, t)
	var a: float = 1.0 - t
	for i in 6:
		var dir := Vector2.RIGHT.rotated(i * TAU / 6.0)
		draw_line(dir * 2.0, dir * r, Color(color.r, color.g, color.b, a), 2.0)
