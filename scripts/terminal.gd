class_name Terminal
extends Area2D
# Компьютер-терминал. Открывает дверь с таким же id (Door.computer(pos, id)).
# Одна дверь = свой компьютер: просто задай одинаковый id у двери и терминала.
# Позиция узла = низ по центру. Пока рисуется заглушкой (нет спрайта терминала).

var target_id := ""
var used := false


static func create(bottom_center: Vector2, id: String) -> Terminal:
	var t := Terminal.new()
	t.position = bottom_center
	t.target_id = id
	return t


func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	add_to_group("interactable")
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(32, 36)
	cs.shape = r
	cs.position = Vector2(0, -18)
	add_child(cs)


func get_prompt(_player: Player) -> String:
	if used:
		return ""
	return "E — использовать компьютер"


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
		get_tree().call_group("hud", "show_message", "Доступ разрешён")
		queue_redraw()
	else:
		get_tree().call_group("hud", "show_message", "Ошибка: дверь не найдена")


func _draw() -> void:
	# заглушка: тумба и монитор
	draw_rect(Rect2(-14, -12, 28, 12), Color(0.18, 0.2, 0.32))
	draw_rect(Rect2(-11, -32, 22, 20), Color(0.1, 0.12, 0.2))
	var screen := Color(0.2, 1.0, 0.5) if used else Color(0.2, 0.8, 1.0)
	draw_rect(Rect2(-9, -30, 18, 16), screen)
