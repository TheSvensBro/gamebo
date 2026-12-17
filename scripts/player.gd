class_name Player
extends CharacterBody2D
# Герой. Ноги = точка (0,0). Tab переключает героя: boy / girl.
# Оба героя рисуются костной системой (BaseCharacter): boy -> appearance "male", girl -> "female".
# Способности героев добавлять сюда.

const SPEED := 120.0
const JUMP_VELOCITY := -350.0
const CLIMB_SPEED := 70.0
const GRAVITY := 900.0
const HERO_APPEARANCE := {"boy": "male", "girl": "female"}
const RIG_SCENE := "res://scenes/BaseCharacter.tscn"

var hero: String = "boy"
var facing: float = 1.0
var on_ladder := false
var camera: Camera2D
var _sensor: Area2D
var inventory: Array[String] = []
var _interact_sensor: Area2D
var _rig: BaseCharacter  # костный персонаж (общий для boy/girl, меняется appearance)
var weapon: String = ""  # "" = без оружия
var weapon_name: String = ""
var _shot_count := 0
var _outfits := {}  # костюм каждого героя, чтобы при Tab не терять
const MUZZLE_OFFSET := Vector2(14.0, -40.0)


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

	_rig = (load(RIG_SCENE) as PackedScene).instantiate()
	_rig.is_player = false
	_rig.visual_only = true
	_rig.appearance = HERO_APPEARANCE[hero]
	add_child(_rig)

	camera = Camera2D.new()
	camera.position = Vector2(0, -36)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	add_child(camera)


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("switch_character"):
		_outfits[hero] = _rig.outfit
		hero = "girl" if hero == "boy" else "boy"
		_rig.set_appearance(HERO_APPEARANCE[hero])
		_rig.set_outfit(_outfits.get(hero, ""))

	if Input.is_action_just_pressed("costume"):
		_rig.toggle_outfit()
	if Input.is_action_just_pressed("attack") and is_on_floor():
		_rig.play(&"attack_punch")
	if weapon != "" and Input.is_action_just_pressed("shoot"):
		_shoot()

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
			_rig.play(&"pickup")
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
	_update_anim()


func _update_anim() -> void:
	var rig_anim: StringName = &"idle"
	if not on_ladder and not is_on_floor():
		rig_anim = &"jump"
	elif not on_ladder and absf(velocity.x) > 5.0:
		rig_anim = &"run"
	_rig.show_state(facing, rig_anim)


func has_item(id: String) -> bool:
	return inventory.has(id)


func equip_weapon(id: String, name_: String) -> void:
	weapon = id
	weapon_name = name_
	_rig.equip_weapon(id)
	get_tree().call_group("crosshair", "show_crosshair")


func _shoot() -> void:
	_shot_count += 1
	var is_homing: bool = _shot_count % 5 == 0
	var muzzle := global_position + Vector2(facing * MUZZLE_OFFSET.x, MUZZLE_OFFSET.y)
	var aim := get_global_mouse_position() - muzzle
	if aim.length() < 1.0:
		aim = Vector2(facing, 0.0)
	var b := Bullet.create(muzzle, aim.normalized(), is_homing)
	get_parent().add_child(b)


func add_item(id: String) -> void:
	if not inventory.has(id):
		inventory.append(id)
