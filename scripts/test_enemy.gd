extends CharacterBody2D
# Временный тестовый противник для проверки попаданий и самонаведения.
# Это не утверждённый дизайн врагов: пока он только патрулирует и не атакует героя.

const MAX_HP := 100.0
const MOVE_SPEED := 32.0
const GRAVITY := 900.0

# Полуширина патруля от начальной позиции. Можно задать до add_child() из main.gd.
var patrol_range := 30.0
var hp := MAX_HP

var _home_x := 0.0
var _direction := -1.0
var _hit_flash := 0.0
var _dead := false


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 32  # отдельный слой врагов
	collision_mask = 1    # сталкивается с геометрией мира

	var body_shape := CollisionShape2D.new()
	var body_rect := RectangleShape2D.new()
	body_rect.size = Vector2(22.0, 48.0)
	body_shape.shape = body_rect
	body_shape.position = Vector2(0.0, -24.0)  # позиция узла — ноги, как у Player
	add_child(body_shape)

	_home_x = global_position.x
	patrol_range = maxf(patrol_range, 0.0)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _dead:
		return

	if _hit_flash > 0.0:
		_hit_flash = maxf(_hit_flash - delta, 0.0)
		queue_redraw()

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y += GRAVITY * delta

	if patrol_range > 0.0:
		if global_position.x <= _home_x - patrol_range:
			_direction = 1.0
		elif global_position.x >= _home_x + patrol_range:
			_direction = -1.0
		velocity.x = MOVE_SPEED * _direction
	else:
		velocity.x = 0.0

	move_and_slide()
	if is_on_wall():
		_direction *= -1.0
		queue_redraw()


func take_damage(amount: float, _source: Node = null) -> void:
	if _dead or amount <= 0.0:
		return

	hp = maxf(hp - amount, 0.0)
	_hit_flash = 0.12
	queue_redraw()

	if hp <= 0.0:
		_die()


func is_alive() -> bool:
	return not _dead


func _die() -> void:
	if _dead:
		return
	_dead = true
	Player.kills += 1
	get_tree().call_group("hud", "show_message", "Тестовый противник повержен")
	queue_free()


func _draw() -> void:
	var body_color := Color(0.95, 0.95, 1.0) if _hit_flash > 0.0 else Color(0.30, 0.34, 0.48)
	var armor_color := Color(0.22, 0.85, 0.95) if _hit_flash <= 0.0 else Color.WHITE

	# Временная контрастная заглушка охранника — финального спрайта пока нет.
	draw_rect(Rect2(-10.0, -43.0, 20.0, 35.0), body_color)
	draw_rect(Rect2(-8.0, -56.0, 16.0, 13.0), Color(0.12, 0.14, 0.22))
	draw_rect(Rect2(-11.0, -32.0, 22.0, 9.0), armor_color)
	draw_rect(Rect2(-9.0, -8.0, 7.0, 8.0), Color(0.13, 0.15, 0.23))
	draw_rect(Rect2(2.0, -8.0, 7.0, 8.0), Color(0.13, 0.15, 0.23))
	draw_circle(Vector2(_direction * 3.0, -50.0), 2.0, Color(1.0, 0.25, 0.35))

	# Полоска здоровья видна, пока цель жива, чтобы было понятно, засчитываются ли попадания.
	var hp_ratio := clampf(hp / MAX_HP, 0.0, 1.0)
	draw_rect(Rect2(-16.0, -64.0, 32.0, 5.0), Color(0.04, 0.04, 0.07))
	draw_rect(Rect2(-15.0, -63.0, 30.0 * hp_ratio, 3.0), Color(0.95, 0.25, 0.32))
