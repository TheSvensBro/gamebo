class_name BaseCharacter
extends CharacterBody2D
# Персонаж из 16 костей: герой, NPC или враг. Ноги = точка (0,0), смотрит вправо.
# NPC: is_player = false, управлять через move_dir и play().

const SPEED := 120.0
const JUMP_VELOCITY := -330.0
const GRAVITY := 900.0
const GAME_HEIGHT := 64.0
const CHARACTERS := "res://assets/sprites/characters/"
const OUTFITS := "res://assets/sprites/outfits/"
# Какой костюм подходит какой внешности (у парня костюма пока нет)
const OUTFIT_BY_APPEARANCE := {"female": "tactical"}
const ONE_SHOT := [&"pickup", &"attack_punch"]
# Порядок отрисовки: чем больше, тем ближе к камере
const Z := {
	"UpperArmBack": -8, "ForearmBack": -7, "HandBack": -6, "ThighBack": -5, "ShinBack": -4, "FootBack": -3,
	"HairBack": -2, "Hips": 0, "Torso": 1, "ThighFront": 2, "ShinFront": 3, "FootFront": 4, "Head": 5,
	"UpperArmFront": 6, "ForearmFront": 7, "HandFront": 8,
}
# Суставы по умолчанию, пока нет rig.json (высота 128, ноги в (0,0))
const DEFAULT_PIVOTS := {
	"Hips": Vector2(0, -68), "Torso": Vector2(0, -73), "Head": Vector2(1, -101), "HairBack": Vector2(-4, -115),
	"UpperArmFront": Vector2(0, -96), "ForearmFront": Vector2(0, -79), "HandFront": Vector2(0, -64),
	"UpperArmBack": Vector2(0, -96), "ForearmBack": Vector2(0, -79), "HandBack": Vector2(0, -64),
	"ThighFront": Vector2(0, -63), "ShinFront": Vector2(0, -37), "FootFront": Vector2(-1, -12),
	"ThighBack": Vector2(0, -63), "ShinBack": Vector2(0, -37), "FootBack": Vector2(-1, -12),
}

@export var is_player: bool = true
@export var appearance: String = "female"
@export var outfit: String = ""  # "" = без костюма, иначе имя папки в outfits/

@export var visual_only: bool = false  # только внешний вид, движением управляет родитель

# Хват оружия на кости HandFront: у каждой внешности своё смещение/угол 0 (не подогнано, править по скриншоту)
const WEAPON_GRIP := {
	"male": {"offset": Vector2(5, -3), "rotation_deg": -6.0},
	"female": {"offset": Vector2(4, 1), "rotation_deg": 10.0},
}
var weapon: String = ""  # "" = без оружия, иначе id из assets/sprites/weapons/<id>.png
var _weapon_sprite: Sprite2D
var _weapon_placeholder: Line2D

var facing := 1.0
var move_dir := 0.0  # для NPC: -1 / 0 / 1

var _bones := {}
var _pivots := {}
var _height := 128.0
var _feet := Vector2.ZERO  # точка ног на холсте слоёв
var _action: StringName = &""

@onready var _skeleton: Skeleton2D = $Skeleton2D
@onready var _anim: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR  # сглаживание — без «зерна» на спрайтах героя
	add_to_group("smooth")  # управляется настройкой «Сглаживание» (ESC)
	collision_layer = 2 if is_player else 0
	collision_mask = 1
	for part in AnimationLibraryBuilder.BONE_PATHS:
		var bone: Bone2D = _skeleton.get_node(AnimationLibraryBuilder.BONE_PATHS[part])
		bone.set_autocalculate_length_and_angle(false)
		bone.set_length(8.0)
		for layer in ["Body", "Outfit"]:
			var s := Sprite2D.new()
			s.name = layer
			s.centered = false
			s.z_index = (Z[part] + 8) * 2 + (1 if layer == "Outfit" else 0)  # >= 0, иначе уйдёт за фон
			bone.add_child(s)
		_bones[part] = bone
	_weapon_sprite = Sprite2D.new()
	_weapon_sprite.centered = false
	_weapon_sprite.z_index = (Z["HandFront"] + 8) * 2 + 2
	_bones["HandFront"].add_child(_weapon_sprite)
	_weapon_placeholder = Line2D.new()
	_weapon_placeholder.width = 3.0
	_weapon_placeholder.default_color = Color(0.2, 0.2, 0.2)
	_weapon_placeholder.points = PackedVector2Array([Vector2.ZERO, Vector2(14, 0)])
	_weapon_placeholder.z_index = (Z["HandFront"] + 8) * 2 + 2
	_bones["HandFront"].add_child(_weapon_placeholder)
	_anim.animation_finished.connect(_on_animation_finished)
	set_appearance(appearance)
	if visual_only:
		set_physics_process(false)
		collision_layer = 0
		collision_mask = 0
		$CollisionShape2D.disabled = true
	# F6 на этой сцене = просмотр: без гравитации, с камерой
	if get_tree().current_scene == self:
		position = Vector2(240, 200)
		var cam := Camera2D.new()
		cam.position = Vector2(0, -36)
		cam.zoom = Vector2(2, 2)
		add_child(cam)


func set_appearance(folder: String) -> void:
	appearance = folder
	_load_rig(CHARACTERS + folder + "/rig.json")
	for part in _bones:
		var bone: Bone2D = _bones[part]
		var parent: Node = bone.get_parent()
		var parent_pos: Vector2 = _pivots.get(String(parent.name), Vector2.ZERO)
		bone.position = _pivots[part] - parent_pos
		bone.rest = Transform2D(0.0, bone.position)
		_set_texture(part, "Body", CHARACTERS + folder + "/" + part + ".png")
	_apply_facing()
	set_outfit(outfit if OUTFIT_BY_APPEARANCE.get(appearance, "") == outfit else "")
	_update_weapon()
	_rebuild_animations()


func equip_weapon(id: String) -> void:
	weapon = id
	_update_weapon()


func _update_weapon() -> void:
	var grip: Dictionary = WEAPON_GRIP.get(appearance, WEAPON_GRIP["male"])
	_weapon_sprite.position = grip["offset"]
	_weapon_sprite.rotation_degrees = grip["rotation_deg"]
	if weapon == "":
		_weapon_sprite.texture = null
		_weapon_placeholder.visible = false
		return
	var path := "res://assets/sprites/weapons/" + weapon + ".png"
	_weapon_sprite.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	# картинки оружия приходят большими (~1500px), масштаб под рост персонажа — подобран под cyber_pistol.png, не стирать при слиянии/обновлении проекта
	_weapon_sprite.scale = Vector2.ONE * 0.022
	_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # без мипмапов при таком уменьшении картинка рябит
	_weapon_placeholder.position = grip["offset"]
	_weapon_placeholder.rotation_degrees = grip["rotation_deg"]
	_weapon_placeholder.visible = _weapon_sprite.texture == null


func set_outfit(folder: String) -> void:
	outfit = folder
	for part in _bones:
		var path: String = "" if folder == "" else OUTFITS + folder + "/" + part + ".png"
		_set_texture(part, "Outfit", path)
		var worn: Sprite2D = _bones[part].get_node("Outfit")
		_bones[part].get_node("Body").visible = worn.texture == null


func toggle_outfit() -> void:
	set_outfit("" if outfit != "" else OUTFIT_BY_APPEARANCE.get(appearance, ""))


# Для visual_only: родитель сообщает направление и базовую анимацию
func show_state(dir: float, anim: StringName) -> void:
	if dir != facing:
		facing = dir
		_apply_facing()
	if _action == &"" and _anim.assigned_animation != anim:
		_anim.play(anim, 0.12)


func play(anim: StringName) -> void:
	if anim in ONE_SHOT:
		_action = anim
	_anim.play(anim, 0.12)


func _load_rig(path: String) -> void:
	_pivots = DEFAULT_PIVOTS.duplicate()
	_height = 128.0
	_feet = Vector2.ZERO
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_warning("Не читается " + path)
		return
	_height = data["height"]
	_feet = Vector2(data["feet"][0], data["feet"][1])
	for part in data["pivots"]:
		var p: Array = data["pivots"][part]
		_pivots[part] = Vector2(p[0], p[1]) - _feet


func _set_texture(part: String, layer: String, path: String) -> void:
	var sprite: Sprite2D = _bones[part].get_node(layer)
	sprite.texture = load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null
	# слой нарезан на общем холсте: сдвигаем так, чтобы сустав попал в кость
	sprite.offset = -(_feet + _pivots[part])
	if layer == "Body":
		_set_placeholder(part, sprite.texture == null)


# Пока PNG нет, кость рисуется цветной чертой, чтобы анимации было видно
func _set_placeholder(part: String, show_line: bool) -> void:
	var bone: Bone2D = _bones[part]
	var line: Line2D = bone.get_node_or_null("Placeholder")
	if line == null:
		line = Line2D.new()
		line.name = "Placeholder"
		line.width = 8.0
		line.z_index = (Z[part] + 8) * 2
		line.default_color = Color(0.45, 0.3, 0.5) if part.ends_with("Back") else Color(1.0, 0.55, 0.7)
		bone.add_child(line)
	var end := Vector2(0, 14)
	if part == "Torso":
		end = Vector2(0, -26)
	elif part == "Head":
		end = Vector2(0, -20)
	elif part == "HairBack":
		end = Vector2(-8, 22)
	elif part == "Hips":
		end = Vector2(0, 6)
	elif part.begins_with("Thigh") or part.begins_with("Shin"):
		end = Vector2(0, 25)
	elif part.begins_with("Foot"):
		end = Vector2(10, 9)
	line.points = PackedVector2Array([Vector2.ZERO, end])
	line.visible = show_line


func _rebuild_animations() -> void:
	_anim.stop()
	if _anim.has_animation_library(&""):
		_anim.remove_animation_library(&"")
	var hips_rest: Vector2 = _pivots["Hips"]
	_anim.add_animation_library(&"", AnimationLibraryBuilder.build(hips_rest, _height / GAME_HEIGHT))
	_action = &""
	_anim.play(&"idle")


func _apply_facing() -> void:
	var s := GAME_HEIGHT / _height
	_skeleton.transform = Transform2D(Vector2(s * facing, 0), Vector2(0, s), Vector2.ZERO)


func _physics_process(delta: float) -> void:
	var preview := get_tree().current_scene == self
	var grounded := preview or is_on_floor()
	var dir := move_dir
	if is_player:
		dir = Input.get_axis("move_left", "move_right")
		if Input.is_action_just_pressed("costume"):
			toggle_outfit()
		if grounded and _action == &"":
			if Input.is_action_just_pressed("attack"):
				play(&"attack_punch")
			elif Input.is_action_just_pressed("interact"):
				play(&"pickup")
			elif Input.is_action_just_pressed("jump"):
				velocity.y = JUMP_VELOCITY
				_anim.play(&"jump", 0.08)
				grounded = false

	if dir != 0.0 and _action == &"":
		facing = signf(dir)
		_apply_facing()
	velocity.x = 0.0 if _action != &"" else dir * SPEED
	if preview:
		velocity = Vector2.ZERO
		if _anim.current_animation == "jump" and _anim.is_playing():
			return
	else:
		if not is_on_floor():
			velocity.y += GRAVITY * delta
		move_and_slide()

	if _action == &"":
		if not grounded:
			if _anim.assigned_animation != "jump":
				_anim.play(&"jump", 0.08)
		else:
			var want: StringName = &"run" if dir != 0.0 else &"idle"
			if _anim.current_animation != want:
				_anim.play(want, 0.12)


func _on_animation_finished(anim: StringName) -> void:
	if anim == _action:
		_action = &""
