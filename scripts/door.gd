class_name Door
extends Area2D
# Дверь. Позиция узла = левый нижний угол двери (низ на полу).
# Три вида (создавать через Door.plain / Door.keycard / Door.computer):
#   plain    — обычная (row 0): сама открывается, когда герой подходит, и закрывается, когда он уходит.
#   keycard  — с читалкой (row 2): открывается по E, если у героя есть нужная ключ-карта; потом остаётся открытой.
#   computer — красная (row 1): открывается ТОЛЬКО компьютером (Terminal с тем же id); потом остаётся открытой.
# Анимация 4 кадра из doors.png. Пока дверь не полностью открыта, она твёрдая; с кадра 2 проход свободен.

const DOORS_PATH := "res://assets/sprites/doors.png"
const W := 64
const H := 76
const CELL_H := 80
const OPEN_FPS := 8.0

var row := 0
var door_id := ""          # для компьютерных дверей: Terminal.target_id должен совпадать
var key_id := ""           # для дверей с ключ-картой
var auto_open := false     # обычная дверь
var locked_text := "Заперто"

var _permanent := false    # разблокирована навсегда
var _target_open := false
var _frame := 0.0
var _inside := 0
var _atlas: AtlasTexture
var _block_shape: CollisionShape2D


static func plain(bottom_left: Vector2) -> Door:
	var d := Door.new()
	d.position = bottom_left
	d.row = 0
	d.auto_open = true
	return d


static func keycard(bottom_left: Vector2, key: String = "keycard") -> Door:
	var d := Door.new()
	d.position = bottom_left
	d.row = 2
	d.key_id = key
	d.locked_text = "Нужна ключ-карта"
	return d


static func computer(bottom_left: Vector2, id: String) -> Door:
	var d := Door.new()
	d.position = bottom_left
	d.row = 1
	d.door_id = id
	d.locked_text = "Заперто. Открывается с компьютера"
	return d


func _ready() -> void:
	collision_layer = 8   # видна датчику взаимодействия героя
	collision_mask = 2    # видит героя (для автооткрытия)
	add_to_group("interactable")
	add_to_group("doors")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	# зона рядом с дверью (шире двери)
	var zone := CollisionShape2D.new()
	var zr := RectangleShape2D.new()
	zr.size = Vector2(W + 32, H)
	zone.shape = zr
	zone.position = Vector2(W / 2.0, -H / 2.0)
	add_child(zone)

	# твёрдое тело (мешает пройти, пока дверь закрыта)
	var block := StaticBody2D.new()
	block.collision_layer = 1
	block.collision_mask = 0
	_block_shape = CollisionShape2D.new()
	var br := RectangleShape2D.new()
	br.size = Vector2(40, H)
	_block_shape.shape = br
	_block_shape.position = Vector2(W / 2.0, -H / 2.0)
	block.add_child(_block_shape)
	add_child(block)

	if ResourceLoader.exists(DOORS_PATH):
		_atlas = AtlasTexture.new()
		_atlas.atlas = load(DOORS_PATH) as Texture2D
		_atlas.region = Rect2(0, row * CELL_H, W, CELL_H)
		var s := Sprite2D.new()
		s.texture = _atlas
		s.centered = false
		s.position = Vector2(0, -CELL_H)
		add_child(s)


# Вызывается компьютером (Terminal) или картой
func unlock_and_open() -> void:
	if _permanent:
		return
	_permanent = true
	_target_open = true
	get_tree().call_group("hud", "show_message", "Дверь открыта")


func get_prompt(player: Player) -> String:
	if auto_open or _permanent:
		return ""
	if key_id != "" and player.has_item(key_id):
		return "E — приложить карту"
	return "E — осмотреть дверь"


func interact(player: Player) -> void:
	if auto_open or _permanent:
		return
	if key_id != "" and player.has_item(key_id):
		unlock_and_open()
	else:
		get_tree().call_group("hud", "show_message", locked_text)


func _on_body_entered(_body: Node2D) -> void:
	_inside += 1
	if auto_open:
		_target_open = true


func _on_body_exited(_body: Node2D) -> void:
	_inside -= 1
	if auto_open and _inside <= 0:
		_target_open = false


func _process(delta: float) -> void:
	var target := 3.0 if _target_open else 0.0
	if is_equal_approx(_frame, target):
		return
	_frame = move_toward(_frame, target, delta * OPEN_FPS)
	if _atlas != null:
		_atlas.region = Rect2(clampi(int(_frame), 0, 3) * W, row * CELL_H, W, CELL_H)
	else:
		queue_redraw()
	_block_shape.set_deferred("disabled", _frame >= 2.0)


func _draw() -> void:
	if _atlas == null and _frame < 2.0:
		draw_rect(Rect2(0, -H, W, H), Color(0.3, 0.35, 0.5))
