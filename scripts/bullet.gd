class_name Bullet
extends Area2D
# Пуля. Слой 16; маска: мир (1), герои (2) и тестовые враги (32).
# Каждая 5-я пуля самонаводящаяся: ищет ближайшего живого объекта в группе "enemy".

const SPEED := 420.0
const HOMING_SPEED := 360.0
const HOMING_TURN := 10.0  # скорость доворота
const DAMAGE := 20.0
const LIFETIME := 1.5

var velocity: Vector2 = Vector2.ZERO
var damage := DAMAGE  # урон этой пули (задаётся оружием, см. weapon_data.gd)
var homing := false
var shooter: Node = null  # кто выстрелил (для реплик при попадании в другого героя)
var _target: Node2D
var _life := 0.0
var _sprite: Sprite2D


static func create(pos: Vector2, dir: Vector2, is_homing: bool, who: Node = null, dmg: float = DAMAGE) -> Bullet:
	var b := Bullet.new()
	b.damage = dmg
	b.position = pos
	b.homing = is_homing
	b.shooter = who
	b.velocity = dir.normalized() * SPEED
	return b


func _ready() -> void:
	collision_layer = 16
	collision_mask = 1 | 2 | 32  # мир + герои + тестовый враг
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 3.0
	cs.shape = shape
	add_child(cs)
	body_entered.connect(_on_body_entered)
	if homing:
		_find_target()
	# картинки пуль приходят большими (~500x160); не стирать при слиянии/обновлении проекта
	var path := "res://assets/sprites/fx/" + ("bullet_homing.png" if homing else "bullet.png")
	if ResourceLoader.exists(path):
		_sprite = Sprite2D.new()
		_sprite.texture = load(path) as Texture2D
		_sprite.scale = Vector2.ONE * 0.032
		add_child(_sprite)
	rotation = velocity.angle()


func _physics_process(delta: float) -> void:
	_life += delta
	if _life > LIFETIME:
		queue_free()
		return
	if homing:
		if not is_instance_valid(_target) or _target.is_queued_for_deletion():
			_find_target()  # если цель уничтожена, ищем следующую
		if is_instance_valid(_target):
			var desired: Vector2 = (_target.global_position - global_position).normalized() * HOMING_SPEED
			velocity = velocity.move_toward(desired, HOMING_TURN * HOMING_SPEED * delta)
	position += velocity * delta
	rotation = velocity.angle()
	queue_redraw()


func _find_target() -> void:
	var best := INF
	_target = null
	for candidate in get_tree().get_nodes_in_group("enemy"):
		if not (candidate is Node2D) or candidate.is_queued_for_deletion():
			continue
		if candidate.has_method("is_alive") and not candidate.call("is_alive"):
			continue
		var enemy := candidate as Node2D
		var distance := global_position.distance_to(enemy.global_position)
		if distance < best:
			best = distance
			_target = enemy
	if _target == null:
		homing = false  # нет врагов — летит прямо


func _on_body_entered(body: Node) -> void:
	var spark := ImpactSpark.new()
	spark.position = global_position
	get_parent().add_child(spark)
	if body is Player and body != shooter:
		body.friendly_fire_hit(shooter)  # герои ругаются при попадании (текст автора)
	elif body.is_in_group("enemy") and body.has_method("take_damage"):
		body.call("take_damage", damage, shooter)
	queue_free()


func _draw() -> void:
	if _sprite != null:
		return
	var col := Color(1.0, 0.2, 0.9) if homing else Color(1.0, 0.85, 0.2)
	draw_circle(Vector2.ZERO, 3.0, col)
