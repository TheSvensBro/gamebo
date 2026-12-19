class_name BaseCharacter
extends CharacterBody2D

const SPEED := 120.0
const JUMP_VELOCITY := -330.0
const GRAVITY := 900.0
const GAME_HEIGHT := 64.0
const OUTFITS_DIR := "res://assets/outfits/"
const ONE_SHOT := [&"jump_flip", &"attack_saber"]
const WEAPON_SOCKET_POS := Vector2(16, -54)

@export var is_player: bool = true
@export var appearance: String = "female"
@export var outfit: String = "tactical_gif"
@export var visual_only: bool = false

var weapon: String = ""
var facing := 1.0
var move_dir := 0.0
var _action: StringName = &""
var _outfit_list: PackedStringArray = []
var _outfit_idx := -1
var _weapon_sprite: Sprite2D

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var weapon_socket: Marker2D = $AnimatedSprite2D/WeaponSocket


func _ready() -> void:
	collision_layer = 2 if is_player else 0
	collision_mask = 1
	_sprite.texture_filter = TEXTURE_FILTER_NEAREST
	_sprite.animation_finished.connect(func(): _action = &"")
	_weapon_sprite = Sprite2D.new()
	_weapon_sprite.texture_filter = TEXTURE_FILTER_NEAREST
	weapon_socket.add_child(_weapon_sprite)
	_refresh_outfits()
	if outfit != "":
		equip_outfit(outfit)
	if visual_only:
		set_physics_process(false)
		collision_layer = 0
		collision_mask = 0
		$CollisionShape2D.disabled = true
	if get_tree().current_scene == self:
		position = Vector2(240, 200)
		var cam := Camera2D.new()
		cam.position = Vector2(0, -32)
		cam.zoom = Vector2(2, 2)
		add_child(cam)


func equip_outfit(outfit_name: String) -> bool:
	var dir := OUTFITS_DIR + outfit_name
	var meta_path := dir + "/meta.json"
	if outfit_name == "" or not FileAccess.file_exists(meta_path):
		return false
	var meta = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	if not meta is Dictionary or not meta.has("animations"):
		return false
	var cw: int = int(meta.get("cell_size", [128, 128])[0])
	var ch: int = int(meta.get("cell_size", [128, 128])[1])
	var fm: int = int(meta.get("foot_margin", 4))
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	for anim_name in meta["animations"]:
		var info: Dictionary = meta["animations"][anim_name]
		var tp := dir + "/" + String(info.get("file", anim_name + ".png"))
		if not ResourceLoader.exists(tp):
			continue
		var tex := load(tp) as Texture2D
		if tex == null:
			continue
		var an := StringName(anim_name)
		sf.add_animation(an)
		sf.set_animation_speed(an, float(info.get("fps", 10.0)))
		sf.set_animation_loop(an, bool(info.get("loop", true)))
		var cnt: int = max(1, int(info.get("frames", tex.get_width() / max(1, cw))))
		for i in range(cnt):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * cw, 0, cw, ch)
			sf.add_frame(an, at)
	if sf.get_animation_names().is_empty():
		return false
	outfit = outfit_name
	_outfit_idx = _outfit_list.find(outfit_name)
	_sprite.sprite_frames = sf
	var s := GAME_HEIGHT / float(max(1, ch - fm))
	_sprite.scale = Vector2(s, s)
	_sprite.offset = Vector2(0, -(ch * 0.5 - fm))
	_apply_facing()
	_sprite.play(&"idle" if sf.has_animation(&"idle") else sf.get_animation_names()[0])
	return true


func set_appearance(folder: String) -> void:
	appearance = folder


func set_outfit(folder: String) -> void:
	equip_outfit(folder)


func toggle_outfit() -> void:
	cycle_outfit()


func cycle_outfit() -> void:
	_refresh_outfits()
	if _outfit_list.is_empty():
		return
	_outfit_idx = (_outfit_idx + 1) % _outfit_list.size()
	equip_outfit(_outfit_list[_outfit_idx])


func equip_weapon(id: String) -> void:
	weapon = id
	if id == "":
		_weapon_sprite.texture = null
		return
	var p := "res://assets/sprites/weapons/" + id + ".png"
	_weapon_sprite.texture = load(p) as Texture2D if ResourceLoader.exists(p) else null
	_weapon_sprite.scale = Vector2.ONE * 0.09


func show_state(dir: float, anim: StringName) -> void:
	if dir != facing:
		facing = dir
		_apply_facing()
	if _action == &"" and _sprite.sprite_frames != null:
		var a := _map(anim)
		if _sprite.animation != a:
			_sprite.play(a)


func play(anim: StringName) -> void:
	if anim in ONE_SHOT:
		_action = anim
	if _sprite.sprite_frames != null:
		_sprite.play(_map(anim))


func _map(anim: StringName) -> StringName:
	var sf := _sprite.sprite_frames
	if sf.has_animation(anim):
		return anim
	if anim == &"jump" and sf.has_animation(&"jump_flip"):
		return &"jump_flip"
	if anim == &"attack_punch" and sf.has_animation(&"attack_saber"):
		return &"attack_saber"
	return &"idle" if sf.has_animation(&"idle") else sf.get_animation_names()[0]


func _refresh_outfits() -> void:
	_outfit_list.clear()
	var da := DirAccess.open(OUTFITS_DIR)
	if da == null:
		return
	da.list_dir_begin()
	var e := da.get_next()
	while e != "":
		if da.current_is_dir() and not e.begins_with(".") and FileAccess.file_exists(OUTFITS_DIR + e + "/meta.json"):
			_outfit_list.append(e)
		e = da.get_next()
	da.list_dir_end()
	_outfit_list.sort()


func _apply_facing() -> void:
	_sprite.flip_h = facing < 0.0
	weapon_socket.position = Vector2(WEAPON_SOCKET_POS.x * facing, WEAPON_SOCKET_POS.y)


func _physics_process(delta: float) -> void:
	var preview := get_tree().current_scene == self
	var grounded := preview or is_on_floor()
	var dir := move_dir
	if is_player:
		dir = Input.get_axis("move_left", "move_right")
		if Input.is_action_just_pressed("costume_cycle"):
			cycle_outfit()
		if grounded and _action == &"":
			if Input.is_action_just_pressed("attack"):
				play(&"attack_saber")
			elif Input.is_action_just_pressed("jump"):
				velocity.y = JUMP_VELOCITY
				play(&"jump_flip")
				grounded = false
	if dir != 0.0 and _action == &"":
		facing = signf(dir)
		_apply_facing()
	velocity.x = 0.0 if _action != &"" else dir * SPEED
	if preview:
		velocity = Vector2.ZERO
	else:
		if not is_on_floor():
			velocity.y += GRAVITY * delta
		move_and_slide()
	if _action == &"":
		if not grounded:
			show_state(facing, &"jump_flip")
		elif Input.is_action_pressed("move_down") and dir != 0.0:
			show_state(facing, &"crouch_walk")
		else:
			show_state(facing, &"run" if dir != 0.0 else &"idle")
