class_name Player
extends CharacterBody2D
# Герой. Ноги = точка (0,0). Tab переключает героя: boy / girl.
# Спрайты: листы 80x80 на кадр. Строки: 0 idle(4), 1 walk(8), 2 прыжок(5), 3 лазание(4).
# Если PNG-файла нет, рисуется цветной прямоугольник-заглушка.
# Способности героев добавлять сюда.

const SPEED := 120.0
const JUMP_VELOCITY := -330.0
const CLIMB_SPEED := 70.0
const GRAVITY := 900.0
const CELL := 80
const HERO_COLORS := {"boy": Color(0.3, 0.55, 1.0), "girl": Color(1.0, 0.45, 0.6)}
const SHEETS := {
	"boy": "res://assets/sprites/hero_boy.png",
	"girl": "res://assets/sprites/hero_girl.png",
}

var hero: String = "boy"
var facing: float = 1.0
var on_ladder := false
var camera: Camera2D
var sprite: AnimatedSprite2D
var _sensor: Area2D
var _frames := {}
var inventory: Array[String] = []
var _interact_sensor: Area2D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1

	var body_shape := CollisionShape2D.new()
	var body_rect := RectangleShape2D.new()
	body_rect.size = Vector2(14, 60)
	body_shape.shape = body_rect
	body_shape.position = Vector2(0, -30)
	add_child(body_shape)

	# Датчик лестниц (слой 4)
	_sensor = Area2D.new()
	_sensor.collision_layer = 0
	_sensor.collision_mask = 4
	var sensor_shape := CollisionShape2D.new()
	var sensor_rect := RectangleShape2D.new()
	sensor_rect.size = Vector2(10, 40)
	sensor_shape.shape = sensor_rect
	sensor_shape.position = Vector2(0, -30)
	_sensor.add_child(sensor_shape)
	add_child(_sensor)

	# Датчик предметов и дверей (слой 8)
	_interact_sensor = Area2D.new()
	_interact_sensor.collision_layer = 0
	_interact_sensor.collision_mask = 8
	var interact_shape := CollisionShape2D.new()
	var interact_rect := RectangleShape2D.new()
	interact_rect.size = Vector2(30, 40)
	interact_shape.shape = interact_rect
	interact_shape.position = Vector2(0, -30)
	_interact_sensor.add_child(interact_shape)
	add_child(_interact_sensor)

	for h in SHEETS:
		var path: String = SHEETS[h]
		if ResourceLoader.exists(path):
			_frames[h] = _make_frames(load(path) as Texture2D)
	if _frames.has(hero):
		sprite = AnimatedSprite2D.new()
		sprite.position = Vector2(0, -38)  # низ ячейки 80x80 (ноги на y=78) = точка (0,0)
		sprite.sprite_frames = _frames[hero]
		add_child(sprite)
		sprite.play(&"idle")

	camera = Camera2D.new()
	camera.position = Vector2(0, -36)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	add_child(camera)


func _make_frames(tex: Texture2D) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	_add_anim(sf, tex, &"idle", 0, 0, 4, 5.0, true)
	_add_anim(sf, tex, &"walk", 1, 0, 8, 12.0, true)
	_add_anim(sf, tex, &"jump_up", 2, 1, 1, 1.0, false)
	_add_anim(sf, tex, &"jump_peak", 2, 2, 1, 1.0, false)
	_add_anim(sf, tex, &"fall", 2, 3, 1, 1.0, false)
	_add_anim(sf, tex, &"climb", 3, 0, 4, 8.0, true)
	return sf


func _add_anim(sf: SpriteFrames, tex: Texture2D, anim: StringName, row: int, col0: int, count: int, fps: float, loop: bool) -> void:
	sf.add_animation(anim)
	sf.set_animation_speed(anim, fps)
	sf.set_animation_loop(anim, loop)
	for i in count:
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2((col0 + i) * CELL, row * CELL, CELL, CELL)
		sf.add_frame(anim, at)


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("switch_character"):
		hero = "girl" if hero == "boy" else "boy"
		if sprite != null and _frames.has(hero):
			sprite.sprite_frames = _frames[hero]
			sprite.play(&"idle")
		queue_redraw()

	var target: Node = null
	for a in _interact_sensor.get_overlapping_areas():
		if a.is_in_group("interactable") and a.call("get_prompt", self) != "":
			target = a
			break
	var prompt := ""
	if target != null:
		prompt = target.call("get_prompt", self)
		if Input.is_action_just_pressed("interact"):
			target.call("interact", self)
	get_tree().call_group("hud", "set_prompt", prompt)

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
	_update_anim()


func _update_anim() -> void:
	if sprite == null:
		return
	var anim: StringName = &"idle"
	if on_ladder:
		anim = &"climb"
	elif not is_on_floor():
		if velocity.y < -60.0:
			anim = &"jump_up"
		elif velocity.y > 60.0:
			anim = &"fall"
		else:
			anim = &"jump_peak"
	elif absf(velocity.x) > 5.0:
		anim = &"walk"
	if sprite.animation != anim:
		sprite.play(anim)
	if anim == &"climb":
		if absf(velocity.x) + absf(velocity.y) < 1.0:
			sprite.pause()
		elif not sprite.is_playing():
			sprite.play(anim)
		sprite.flip_h = false
	else:
		sprite.flip_h = facing < 0.0


func _draw() -> void:
	if sprite != null:
		return
	draw_rect(Rect2(-7, -60, 14, 60), HERO_COLORS[hero])
	draw_rect(Rect2(facing * 4.0 - 1.0, -54, 3, 3), Color.WHITE)


func has_item(id: String) -> bool:
	return inventory.has(id)


func add_item(id: String) -> void:
	if not inventory.has(id):
		inventory.append(id)
