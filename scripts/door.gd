class_name Door
extends Area2D
# Дверь. Позиция узла = левый нижний угол двери (низ на полу).
# ВСЕ двери открываются клавишей W (вверх), когда герой стоит рядом.
# Три вида (создавать через Door.plain / Door.keycard / Door.terminal):
#   plain    — обычная (row 0): открывается по W; закрывается, когда герой отходит.
#   keycard  — со считывателем (row 2): по W, если у героя есть нужная ключ-карта; потом остаётся открытой.
#   terminal — красная (row 1): ТОЛЬКО через назначенный ей терминал с тем же id; потом остаётся открытой.
# Анимация 4 кадра из doors.png. Дверь не тёрдая: герой проходит мимо/сквозь неё и закрытой.

const DOORS_PATH := "res://assets/sprites/doors.png"
const W := 64
const H := 76
const CELL_H := 80
const OPEN_FPS := 8.0
const SHOW_IDS := true     # показывать id над дверями (для проверки связи с терминалом)

var row := 0
var door_id := ""          # для дверей с терминалом: Terminal.target_id должен совпадать
var key_id := ""           # для дверей с ключ-картой
var closes_behind := false # обычная дверь закрывается, когда герой отошёл
var locked_text := "Заперто"
var has_destination := false   # ведёт ли дверь в комнату
var dest_pos := Vector2.ZERO   # куда попадёт герой (ноги, мировые координаты)
var dest_limits := Rect2()     # границы камеры в той комнате

var _pending_enter := false    # после открытия сразу войти
var _permanent := false    # разблокирована навсегда
var _target_open := false
var _frame := 0.0
var _inside := 0
var _atlas: AtlasTexture


static func plain(bottom_left: Vector2) -> Door:
	var d := Door.new()
	d.position = bottom_left
	d.row = 0
	d.closes_behind = true
	return d


static func keycard(bottom_left: Vector2, key: String = "keycard") -> Door:
	var d := Door.new()
	d.position = bottom_left
	d.row = 2
	d.key_id = key
	d.locked_text = "Нужна ключ-карта"
	return d


static func terminal(bottom_left: Vector2, id: String) -> Door:
	var d := Door.new()
	d.position = bottom_left
	d.row = 1
	d.door_id = id
	d.locked_text = "Заперто. Открывается через терминал"
	return d


# Дверь ведёт в комнату: W на открытой (или сразу после открытия) двери переносит героя в dest_pos
# с затемнением и меняет границы камеры на limits. Комнаты лежат в том же мире в другом месте (без загрузки сцен).
func leads_to(pos: Vector2, limits: Rect2) -> Door:
	has_destination = true
	dest_pos = pos
	dest_limits = limits
	return self


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR  # гладкая графика объектов (без «пикселей»)
	add_to_group("smooth")
	collision_layer = 8   # видна датчику взаимодействия героя
	collision_mask = 2    # видит героя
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

	# Дверь НЕ твёрдая (решение автора): герой ходит мимо/сквозь неё, даже закрытой.
	# Состояние «открыта/закрыта» нужно для анимации и будущих входов в комнаты.

	if ResourceLoader.exists(DOORS_PATH):
		_atlas = AtlasTexture.new()
		_atlas.atlas = load(DOORS_PATH) as Texture2D
		_atlas.region = Rect2(0, row * CELL_H, W, CELL_H)
		var s := Sprite2D.new()
		s.texture = _atlas
		s.centered = false
		s.position = Vector2(0, -CELL_H)
		add_child(s)


func _is_open_or_opening() -> bool:
	return _target_open


# Вызывается терминалом (Terminal) или при успешной попытке открыть
func unlock_and_open() -> void:
	if _permanent:
		return
	_permanent = true
	_target_open = true
	get_tree().call_group("hud", "show_message", "Дверь открыта")


func _try_open(player: Player) -> void:
	if not player.active:  # клавишей W двери открывает только активный герой
		return
	if _target_open:
		if has_destination and _frame >= 3.0:
			_enter(player)
		return
	if row == 0:
		_target_open = true
		_pending_enter = has_destination
	elif key_id != "" and player.has_item(key_id):
		unlock_and_open()
		_pending_enter = has_destination
	else:
		get_tree().call_group("hud", "show_message", locked_text)


func get_prompt(player: Player) -> String:
	if _target_open:
		return "W — войти" if has_destination else ""
	if key_id != "" and player.has_item(key_id):
		return "W — приложить карту"
	if row == 0:
		return "W — открыть"
	return "W — осмотреть дверь"


func interact(player: Player) -> void:  # вызывается по F из датчика взаимодействия
	_try_open(player)


func _on_body_entered(_body: Node2D) -> void:
	_inside += 1


func _on_body_exited(_body: Node2D) -> void:
	_inside -= 1
	if _inside <= 0:
		_pending_enter = false
		if closes_behind and not _permanent:
			_target_open = false


func _find_active_player() -> Player:
	# только АКТИВНЫЙ герой открывает/заходит по W (иначе экран мерцает от переходов)
	for b in get_overlapping_bodies():
		if b is Player and b.active:
			return b
	return null


func _find_inactive_player() -> Player:
	for b in get_overlapping_bodies():
		if b is Player and not b.active:
			return b
	return null


func _process(delta: float) -> void:
	var p := _find_active_player()
	if p != null and Input.is_action_just_pressed("move_up"):
		_try_open(p)

	if _pending_enter and _frame >= 3.0 and p != null:
		_enter(p)

	# неактивный герой сам ходит в двери (молча, без мерцания экрана)
	if has_destination:
		var np := _find_inactive_player()
		if np != null and np.teleport_cooldown <= 0.0:
			if not _target_open:
				_target_open = true  # открывает, идя сквозь
			elif _frame >= 3.0:
				_enter(np)

	var target := 3.0 if _target_open else 0.0
	if is_equal_approx(_frame, target):
		return
	_frame = move_toward(_frame, target, delta * OPEN_FPS)
	if _atlas != null:
		_atlas.region = Rect2(clampi(int(_frame), 0, 3) * W, row * CELL_H, W, CELL_H)
	else:
		queue_redraw()


func _enter(player: Player) -> void:
	if player.teleport_cooldown > 0.0:
		return
	_pending_enter = false
	if player.active:
		get_tree().call_group("hud", "transition", _teleport.bind(player))
	else:
		_teleport(player)  # неактивный ходит в двери МОЛЧА — без мерцания экрана


func _teleport(player: Player) -> void:
	player.global_position = dest_pos
	player.velocity = Vector2.ZERO
	player.zone_limits = dest_limits  # чтобы переключение героев знало зону
	player.teleport_cooldown = 2.5    # защита от «пинг-понга» между дверями
	player.set_home(dest_pos)         # ИИ живёт у нового места
	if not player.active:
		return  # неактивного переносим молча: камеру не трогаем
	var cam := player.camera
	cam.limit_left = int(dest_limits.position.x)
	cam.limit_top = int(dest_limits.position.y)
	cam.limit_right = int(dest_limits.end.x)
	cam.limit_bottom = int(dest_limits.end.y)
	cam.reset_smoothing()


func _draw() -> void:
	if _atlas == null and _frame < 2.0:
		draw_rect(Rect2(0, -H, W, H), Color(0.3, 0.35, 0.5))
	if SHOW_IDS and door_id != "":
		draw_string(ThemeDB.fallback_font, Vector2(20, -H - 3), door_id, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 0.9, 0.3))
