class_name GirlMeshRig
extends Node2D
# Девушка на МЯГКОЙ скинутой сетке (Polygon2D + Skeleton2D), не на жёстких кусках.
# Сгибы (локоть/колено) тянут и деформируют один общий меш — без «разъехавшихся
# прямоугольников» при сильных поворотах (в отличие от girl_bone_rig.gd).
# Все данные (вершины, UV, веса костей, рест-позиции) просчитаны один раз в Python
# по фото в боевой стойке и лежат в mesh.json — сам скрипт только строит сцену.

const DATA_PATH := "res://assets/sprites/characters/female_mesh/mesh.json"
const GAME_HEIGHT := 64.0
const HAND := Vector2(4.0, 1.0)

var hero := "girl"
var outfit := ""  # костюмов для меш-версии пока нет

var _skeleton: Skeleton2D
var _polygon: Polygon2D
var _bones := {}
var _bone_rest := {}
var _parent := {}
var _facing := 1.0
var _t := 0.0
var _anim: StringName = &"idle"
var _weapon_sprite: Sprite2D
var _ready_ok := false


func _ready() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("GirlMeshRig: нет " + DATA_PATH)
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	_parent = data["parent"]
	for name in data["bone_rest"]:
		var p: Array = data["bone_rest"][name]
		_bone_rest[name] = Vector2(p[0], p[1])

	_skeleton = Skeleton2D.new()
	add_child(_skeleton)
	# строим в порядке родитель -> потомки (Hips первым)
	var build_order := ["Hips", "Torso", "Head", "HairBack",
		"UpperArmFront", "ForearmFront", "HandFront",
		"UpperArmBack", "ForearmBack", "HandBack",
		"ThighFront", "ShinFront", "FootFront",
		"ThighBack", "ShinBack", "FootBack"]
	for name: String in build_order:
		var bone := Bone2D.new()
		bone.name = name
		var parent_part: String = _parent.get(name, "")
		var parent_node: Node = _skeleton if parent_part == "" else _bones[parent_part]
		parent_node.add_child(bone)
		bone.position = _bone_rest[name]
		bone.rest = Transform2D(0.0, bone.position)
		_bones[name] = bone

	_polygon = Polygon2D.new()
	var poly := PackedVector2Array()
	for v in data["polygon"]:
		poly.append(Vector2(v[0], v[1]))
	_polygon.polygon = poly
	var uv := PackedVector2Array()
	for v in data["uv"]:
		uv.append(Vector2(v[0], v[1]))
	_polygon.uv = uv
	_polygon.internal_vertex_count = poly.size() - int(data["n_outline"])
	_polygon.texture = load(data["texture"]) as Texture2D
	_polygon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	add_child(_polygon)
	_polygon.skeleton = _polygon.get_path_to(_skeleton)
	var bones_array: Array = []
	for name in data["weights"]:
		var w: Array = data["weights"][name]
		var packed := PackedFloat32Array()
		for x in w:
			packed.append(x)
		bones_array.append({"path": _polygon.get_path_to(_bones[name]), "weights": packed})
	_polygon.bones = bones_array

	var s: float = GAME_HEIGHT / float(data["height"])
	_skeleton.scale = Vector2(s, s)
	_polygon.scale = Vector2(s, s)

	_weapon_sprite = Sprite2D.new()
	_weapon_sprite.z_index = 50
	_weapon_sprite.position = HAND
	_bones["HandFront"].add_child(_weapon_sprite)
	_ready_ok = true


func _process(delta: float) -> void:
	if not _ready_ok:
		return
	_t += delta
	_animate()


func show_state(dir: float, anim: StringName) -> void:
	if dir != 0.0 and dir != _facing:
		_facing = dir
		_skeleton.scale.x = absf(_skeleton.scale.x) * signf(_facing)
		_polygon.scale.x = absf(_polygon.scale.x) * signf(_facing)
	_anim = anim


func play(anim: StringName) -> void:
	_anim = anim


func toggle_outfit() -> void:
	pass  # костюмов для меш-версии пока нет


func equip_weapon(id: String) -> void:
	if _weapon_sprite == null:
		return
	var path := "res://assets/sprites/weapons/" + id + ".png"
	_weapon_sprite.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_weapon_sprite.scale = Vector2.ONE * 0.026
	_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


# Та же черновая процедурная анимация, что и в girl_bone_rig.gd — углы можно
# смело подбирать тут же (сетка тянется плавно, швов не будет).
func _animate() -> void:
	if not _bones.has("ThighFront"):
		return
	var swing := sin(_t * 9.0)
	match _anim:
		&"run":
			_bones["ThighFront"].rotation = swing * 0.55
			_bones["ThighBack"].rotation = -swing * 0.55
			_bones["ShinFront"].rotation = maxf(0.0, -swing) * 0.8
			_bones["ShinBack"].rotation = maxf(0.0, swing) * 0.8
			_bones["UpperArmFront"].rotation = -swing * 0.45
			_bones["UpperArmBack"].rotation = swing * 0.45
			_bones["ForearmFront"].rotation = maxf(0.0, swing) * 0.3
			_bones["ForearmBack"].rotation = maxf(0.0, -swing) * 0.3
			_bones["Torso"].position.y = _bone_rest["Torso"].y + absf(sin(_t * 18.0)) * -3.0
		&"jump":
			_bones["ThighFront"].rotation = 0.35
			_bones["ThighBack"].rotation = -0.25
			_bones["ShinFront"].rotation = 0.2
			_bones["ShinBack"].rotation = 0.1
			_bones["UpperArmFront"].rotation = -0.6
			_bones["UpperArmBack"].rotation = 0.5
		_:  # idle
			var breathe := sin(_t * 2.0) * 0.03
			_bones["Torso"].rotation = breathe
			_bones["Torso"].position.y = _bone_rest["Torso"].y
			for n in ["ThighFront", "ThighBack", "ShinFront", "ShinBack",
					"UpperArmFront", "UpperArmBack", "ForearmFront", "ForearmBack"]:
				_bones[n].rotation = 0.0
