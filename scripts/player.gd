class_name Player
extends CharacterBody2D
# Герой-заглушка (прямоугольник). Ноги = точка (0,0).
# Tab переключает героя: boy / girl. Способности героев добавлять сюда.

const SPEED := 110.0
const JUMP_VELOCITY := -280.0
const CLIMB_SPEED := 70.0
const GRAVITY := 900.0
const HERO_COLORS := {"boy": Color(0.3, 0.55, 1.0), "girl": Color(1.0, 0.45, 0.6)}

var hero: String = "boy"
var facing: float = 1.0
var on_ladder := false
var camera: Camera2D
var _sensor: Area2D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1

	var body_shape := CollisionShape2D.new()
	var body_rect := RectangleShape2D.new()
	body_rect.size = Vector2(12, 30)
	body_shape.shape = body_rect
	body_shape.position = Vector2(0, -15)
	add_child(body_shape)

	# Датчик лестниц (слой 4)
	_sensor = Area2D.new()
	_sensor.collision_layer = 0
	_sensor.collision_mask = 4
	var sensor_shape := CollisionShape2D.new()
	var sensor_rect := RectangleShape2D.new()
	sensor_rect.size = Vector2(8, 20)
	sensor_shape.shape = sensor_rect
	sensor_shape.position = Vector2(0, -15)
	_sensor.add_child(sensor_shape)
	add_child(_sensor)

	camera = Camera2D.new()
	camera.position = Vector2(0, -16)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	add_child(camera)


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("switch_character"):
		hero = "girl" if hero == "boy" else "boy"
		queue_redraw()

	var dir := Input.get_axis("move_left", "move_right")
	var up := Input.get_axis("move_down", "move_up")

	var near_ladder := false
	for a in _sensor.get_overlapping_areas():
		if a.is_in_group("ladder"):
			near_ladder = true
	if near_ladder and up != 0.0:
		on_ladder = true
	if not near_ladder:
		on_ladder = false

	if on_ladder:
		velocity.x = dir * SPEED * 0.5
		velocity.y = -up * CLIMB_SPEED
		if Input.is_action_just_pressed("jump"):
			on_ladder = false
			velocity.y = JUMP_VELOCITY
			velocity.x = dir * SPEED
	else:
		if not is_on_floor():
			velocity.y += GRAVITY * delta
		elif Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
		velocity.x = dir * SPEED

	move_and_slide()

	if dir != 0.0 and signf(dir) != facing:
		facing = signf(dir)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-6, -30, 12, 30), HERO_COLORS[hero])
	draw_rect(Rect2(facing * 3.0 - 1.0, -26, 3, 3), Color.WHITE)
