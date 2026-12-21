class_name GirlBoneRig
extends Node2D
# Девушка на КЛАССИЧЕСКОЙ костной системе: тело порезано на 16 кусков
# (tools/slice_character.py), кости (Bone2D) их двигают. Для сравнения с
# парнем (hero_girl.gd — запечённые кадры). Как править — см. инструкцию в чате.

const CHAR_DIR := "res://assets/sprites/characters/female/"
const GAME_HEIGHT := 64.0
const HAND := Vector2(4.0, 1.0)  # хват оружия в кисти (до масштаба кости)

# порядок отрисовки (сзади -> вперёд), как в slice_character.py
const DRAW_ORDER := ["UpperArmBack", "ForearmBack", "HandBack", "ThighBack", "ShinBack", "FootBack",
	"HairBack", "Hips", "Torso", "ThighFront", "ShinFront", "FootFront", "Head",
	"UpperArmFront", "ForearmFront", "HandFront"]
# порядок СОЗДАНИЯ костей — РОДИТЕЛЬ ВСЕГДА раньше своих детей (иначе add_child на ещё несуществующую кость)
const BUILD_ORDER := ["Hips", "Torso", "Head", "HairBack",
	"UpperArmBack", "ForearmBack", "HandBack", "UpperArmFront", "ForearmFront", "HandFront",
	"ThighBack", "ShinBack", "FootBack", "ThighFront", "ShinFront", "FootFront"]
const PARENT := {
	"Torso": "Hips", "Head": "Torso", "HairBack": "Head",
	"UpperArmBack": "Torso", "ForearmBack": "UpperArmBack", "HandBack": "ForearmBack",
	"UpperArmFront": "Torso", "ForearmFront": "UpperArmFront", "HandFront": "ForearmFront",
	"ThighBack": "Hips", "ShinBack": "ThighBack", "FootBack": "ShinBack",
	"ThighFront": "Hips", "ShinFront": "ThighFront", "FootFront": "ShinFront",
}

const JOINT_R := 5.0  # радиус заплатки в суставе (px текстуры)
const WHITE_CUT := 0.82  # пиксели светлее этого считаются белым фоном; если вырезает светлую кожу — увеличить

var hero := "girl"
var outfit := ""  # костюмов для костной версии пока нет (toggle_outfit ничего не делает)

var _pivots := {}  # суставы относительно ступней (0,0 = ноги на полу)
var _neutral := {}  # поворот кости, приводящий нарисованную позу (удар) к висячей руке/ноге
var _cpiv := {}  # суставы в координатах холста текстур (для смещения спрайтов)
var _height := 128.0
var _bones := {}  # имя кости -> Bone2D
var _skeleton: Skeleton2D
var _facing := 1.0
var _t := 0.0
var _anim: StringName = &"idle"
var _weapon_sprite: Sprite2D
var _ready_ok := false


func _ready() -> void:
	var rig_path := CHAR_DIR + "rig.json"
	if not FileAccess.file_exists(rig_path):
		push_warning("GirlBoneRig: нет " + rig_path + " — запусти slice_character.py (см. инструкцию)")
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(rig_path))
	_height = float(data.get("height", 128))
	var feet := Vector2(float(data.get("feet", [0, 0])[0]), float(data.get("feet", [0, 0])[1]))
	for part in data["pivots"]:
		var p: Array = data["pivots"][part]
		_cpiv[part] = Vector2(p[0], p[1])
		_pivots[part] = Vector2(p[0], p[1]) - feet  # без этой поправки ноги были на ~76 px ниже пола

	_skeleton = Skeleton2D.new()
	add_child(_skeleton)
	# убирает белую кайму по контуру (остаток белого фона после нарезки JPG): почти белые пиксели делаются прозрачными
	var fringe_mat := ShaderMaterial.new()
	fringe_mat.shader = Shader.new()
	fringe_mat.shader.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV);\n\tif (min(c.r, min(c.g, c.b)) > WHITE_CUT) { c.a = 0.0; }\n\tCOLOR = c;\n}\n".replace("WHITE_CUT", str(WHITE_CUT))
	for part: String in BUILD_ORDER:
		var bone := Bone2D.new()
		bone.name = part
		var parent_part: String = PARENT.get(part, "")
		var parent_node: Node = _skeleton if parent_part == "" else _bones[parent_part]
		parent_node.add_child(bone)
		var parent_pivot: Vector2 = _pivots.get(parent_part, Vector2.ZERO)
		bone.position = _pivots[part] - parent_pivot
		bone.rest = Transform2D(0.0, bone.position)
		var tex_path := CHAR_DIR + part + ".png"
		var spr := Sprite2D.new()
		spr.texture = load(tex_path) as Texture2D if ResourceLoader.exists(tex_path) else null
		spr.centered = false
		spr.material = fringe_mat
		spr.offset = -_cpiv[part]
		spr.z_index = DRAW_ORDER.find(part)
		bone.add_child(spr)
		_bones[part] = bone

	_setup_neutral_and_joints()
	var s: float = GAME_HEIGHT / _height
	_skeleton.scale = Vector2(s, s)

	_weapon_sprite = Sprite2D.new()
	_weapon_sprite.z_index = DRAW_ORDER.size() + 5
	_weapon_sprite.position = HAND
	_bones["HandFront"].add_child(_weapon_sprite)
	_ready_ok = true


func _process(delta: float) -> void:
	if not _ready_ok:
		return
	_t += delta
	for b: Bone2D in _bones.values():
		b.rotation = 0.0
	_animate()
	for n: String in _neutral:
		_bones[n].rotation += _neutral[n]
	# оружие всегда смотрит вперёд: компенсируем поворот руки (иначе пистолет крутится вместе с кистью)
	if _weapon_sprite != null:
		_weapon_sprite.rotation = -(_bones["UpperArmFront"].rotation + _bones["ForearmFront"].rotation + _bones["HandFront"].rotation)


# Нарисованная поза (удар) -> нейтральная: руки и ноги висят вертикально, анимация идёт от неё.
# Плюс круги-заплатки цвета кожи в суставах: закрывают зазоры между кусками при сгибе.
func _setup_neutral_and_joints() -> void:
	for chain in [["UpperArmFront", "ForearmFront", "HandFront"], ["UpperArmBack", "ForearmBack", "HandBack"],
			["ThighFront", "ShinFront", "FootFront"], ["ThighBack", "ShinBack", "FootBack"]]:
		var a: Vector2 = _pivots[chain[0]]
		var b: Vector2 = _pivots[chain[1]]
		var c: Vector2 = _pivots[chain[2]]
		var t0 := atan2(-(b.x - a.x), b.y - a.y)
		var t1 := atan2(-(c.x - b.x), c.y - b.y)
		_neutral[chain[0]] = -t0
		_neutral[chain[1]] = -(t1 - t0)
		_neutral[chain[2]] = 0.0
	for part: String in ["UpperArmFront", "ForearmFront", "HandFront", "UpperArmBack", "ForearmBack", "HandBack",
			"ThighFront", "ShinFront", "FootFront", "ThighBack", "ShinBack", "FootBack"]:
		var path := CHAR_DIR + part + ".png"
		if not ResourceLoader.exists(path):
			continue
		var img: Image = (load(path) as Texture2D).get_image()
		var px := Vector2i(_cpiv[part])
		if img == null or px.x < 0 or px.y < 0 or px.x >= img.get_width() or px.y >= img.get_height():
			continue
		var col := img.get_pixelv(px)
		if col.a < 0.5:
			continue
		var pts := PackedVector2Array()
		for i in 14:
			pts.append(Vector2.from_angle(TAU * i / 14.0) * JOINT_R)
		var dot := Polygon2D.new()
		dot.polygon = pts
		dot.color = col
		dot.z_index = DRAW_ORDER.find(part)
		var bone: Bone2D = _bones[part]
		bone.add_child(dot)
		bone.move_child(dot, 0)


func show_state(dir: float, anim: StringName) -> void:
	if dir != 0.0 and dir != _facing:
		_facing = dir
		if _skeleton != null:
			_skeleton.scale.x = absf(_skeleton.scale.x) * signf(_facing)
	_anim = anim


func play(anim: StringName) -> void:
	_anim = anim


func toggle_outfit() -> void:
	pass  # костюмов для костной девушки пока нет


func equip_weapon(id: String) -> void:
	if _weapon_sprite == null:
		return
	var path := "res://assets/sprites/weapons/" + id + ".png"
	_weapon_sprite.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	# исходник оружия огромный (~1500px); 0.026 — тот же множитель, что и у парня,
	# с поправкой на масштаб скелета (GAME_HEIGHT/_height)
	_weapon_sprite.scale = Vector2.ONE * 0.026
	_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


# Простая ПРОЦЕДУРНАЯ анимация (без запечённых кадров) — черновая, для первого сравнения.
# Цифры — в радианах, правь прямо тут и смотри в игре (F5), без перезапуска Godot.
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
			_bones["Torso"].position.y = _pivots["Torso"].y - _pivots["Hips"].y + absf(sin(_t * 18.0)) * -3.0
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
			_bones["Torso"].position.y = _pivots["Torso"].y - _pivots["Hips"].y
			for n in ["ThighFront", "ThighBack", "ShinFront", "ShinBack",
					"UpperArmFront", "UpperArmBack", "ForearmFront", "ForearmBack"]:
				_bones[n].rotation = 0.0
