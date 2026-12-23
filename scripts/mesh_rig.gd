extends Node2D
# 2D-МЕШ (деформация): герой из Polygon2D + Skeleton2D + Bone2D. Каждая часть тела (торс, голова, руки, ноги)
# одна картинка, натянутая на сетку; ноги и руки гнутся в коленях и локтях ПЛАВНО (веса костей), без швов.
# Данные: assets/sprites/mesh/<hero>/mesh.json + png частей (делает tools/build_mesh.py).
# Те же методы, что у puppet_rig.gd / hero_girl.gd: show_state, play, toggle_outfit, equip_weapon.
# Включается сама: если есть assets/sprites/mesh/<hero>/mesh.json (см. player.gd). Убрать папку = следующий метод.

const VS := 0.35  # вьюпорт -> мир: рост ~67 игровых px
const VP := 256
const FEET := Vector2(128, 240)  # где в вьюпорте стоят ноги (начало координат скелета)
const GUN_SCALE := 0.013
const ONE_SHOT := {&"attack_punch": 0.45, &"pickup": 0.7}
# Углы, приводящие позу на картинке (руки слегка в стороны) к «руки вниз»; все позы считаются от неё.
const NEUTRAL := {"au_n": 18.4, "al_n": 14.5, "au_f": -23.0, "al_f": 6.6}

var hero := "boy"
var outfit := "base"
var _dir := 1.0
var _anim: StringName = &"idle"
var _action: StringName = &""
var _action_t := 0.0
var _t := 0.0
var _cur := {}  # сглаженные углы
var _body := Node2D.new()
var _gun := Sprite2D.new()
var _hand := Node2D.new()
var _bones := {}  # имя -> Bone2D
var _rest := {}   # имя -> положение покоя относительно родителя


func _ready() -> void:
	var dir := "res://assets/sprites/mesh/%s/" % hero
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + "mesh.json"))
	if data == null:
		push_error("mesh_rig: нет данных " + dir + "mesh.json")
		return
	# Рисуем во вьюпорт гладко, в игру выводим чёткой пиксельной картинкой (как запечённые кадры).
	var vp := SubViewport.new()
	vp.size = Vector2i(VP, VP)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	add_child(vp)
	_body.position = FEET
	vp.add_child(_body)
	var view := Sprite2D.new()
	view.texture = vp.get_texture()
	view.scale = Vector2(VS, VS)
	view.offset = Vector2(0.0, -(FEET.y - VP / 2.0))
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(view)

	var skel := Skeleton2D.new()
	skel.name = "Skeleton"
	_body.add_child(skel)
	# Кости: родители в файле идут раньше детей. Положения в файле глобальные (px скелета).
	var gpos := {}
	for b in data["bones"]:
		var g := Vector2(b["pos"][0], b["pos"][1])
		gpos[b["name"]] = g
		var parent_name: Variant = b["parent"]
		var local := g
		var parent_node: Node = skel
		if parent_name != null:
			local = g - gpos[parent_name]
			parent_node = _bones[parent_name]
		var bone := Bone2D.new()
		bone.name = b["name"]
		bone.position = local
		bone.rest = Transform2D(0.0, local)
		bone.set_autocalculate_length_and_angle(false)
		parent_node.add_child(bone)
		_bones[b["name"]] = bone
		_rest[b["name"]] = local
	# Части (порядок = порядок рисования)
	for p in data["parts"]:
		var pg := Polygon2D.new()
		pg.name = p["name"]
		pg.texture = load(dir + p["tex"]) as Texture2D
		var verts := PackedVector2Array()
		for v in p["verts"]:
			verts.append(Vector2(v[0], v[1]))
		var uvs := PackedVector2Array()
		for u in p["uvs"]:
			uvs.append(Vector2(u[0], u[1]))
		var polys: Array = []
		for t in p["tris"]:
			polys.append(PackedInt32Array([int(t[0]), int(t[1]), int(t[2])]))
		pg.polygon = verts
		pg.uv = uvs
		pg.polygons = polys
		skel.add_child(pg)
		pg.skeleton = NodePath("..")
		for path in p["weights"]:
			var w := PackedFloat32Array()
			for x in p["weights"][path]:
				w.append(float(x))
			pg.add_bone(NodePath(path), w)
	_hand.position = Vector2(data["hand"][0], data["hand"][1])
	_bones["ElbowB"].add_child(_hand)
	_gun.top_level = true
	_gun.scale = Vector2.ONE * GUN_SCALE
	_gun.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_gun.visible = false
	add_child(_gun)


func toggle_outfit() -> void:
	pass  # костюмов у меша пока нет


func equip_weapon(id: String) -> void:
	var path := "res://assets/sprites/weapons/" + id + ".png"
	_gun.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_gun.visible = _gun.texture != null


func play(anim: StringName) -> void:
	if ONE_SHOT.has(anim):
		_action = anim
		_action_t = 0.0


func show_state(dir: float, anim: StringName) -> void:
	if dir != 0.0:
		_dir = signf(dir)
	_body.scale = Vector2(_dir, 1.0)
	_gun.flip_h = _dir < 0.0
	_anim = anim


func _process(delta: float) -> void:
	if _bones.is_empty():
		return
	_t += delta
	if _action != &"":
		_action_t += delta
		if _action_t >= ONE_SHOT[_action]:
			_action = &""
	var cur: StringName = _action if _action != &"" else _anim
	var p := _pose(cur)
	for k in NEUTRAL:
		if cur == &"attack_punch" and (k == "au_n" or k == "al_n"):
			continue  # в ударе ближняя рука задана абсолютно
		p[k] = p.get(k, 0.0) + NEUTRAL[k]
	# Сглаживание: углы догоняют цель плавно (переходы без рывков)
	if _cur.is_empty():
		_cur = p.duplicate()
	else:
		var sm := 1.0 - exp(-delta * 20.0)
		for key in ["lean", "head", "bob", "lu_n", "ll_n", "lu_f", "ll_f", "au_n", "al_n", "au_f", "al_f"]:
			_cur[key] = lerpf(_cur.get(key, 0.0), p.get(key, 0.0), sm)
	p = _cur
	_bones["Root"].position = _rest["Root"] + Vector2(0.0, p.get("bob", 0.0))
	_bones["Torso"].rotation_degrees = p.get("lean", 0.0)
	_bones["Head"].rotation_degrees = p.get("head", 0.0)
	_bones["HipA"].rotation_degrees = p.get("lu_f", 0.0)
	_bones["KneeA"].rotation_degrees = p.get("ll_f", 0.0)
	_bones["HipB"].rotation_degrees = p.get("lu_n", 0.0)
	_bones["KneeB"].rotation_degrees = p.get("ll_n", 0.0)
	_bones["ShoulderA"].rotation_degrees = p.get("au_f", 0.0)
	_bones["ElbowA"].rotation_degrees = p.get("al_f", 0.0)
	_bones["ShoulderB"].rotation_degrees = p.get("au_n", 0.0)
	_bones["ElbowB"].rotation_degrees = p.get("al_n", 0.0)
	_gun.global_position = global_position + (_hand.global_position - FEET) * VS


# Углы в градусах: + = назад (по часовой), − = вперёд. n = ближняя (b), f = дальняя (a); u = верх, l = низ.
func _pose(a: StringName) -> Dictionary:
	var p := {}
	match a:
		&"run":
			var ph := _t * TAU * 1.3  # ~0.77 с на полный цикл (как у запечённого бега)
			var s := sin(ph)
			var c := cos(ph)
			p = {
				"lu_n": -42.0 * s, "ll_n": 6.0 + 60.0 * maxf(0.0, c),
				"lu_f": 42.0 * s, "ll_f": 6.0 + 60.0 * maxf(0.0, -c),
				"au_n": 45.0 * s, "al_n": -(25.0 + 35.0 * maxf(0.0, -s)),
				"au_f": -45.0 * s, "al_f": -(25.0 + 35.0 * maxf(0.0, s)),
				"lean": 8.0, "head": -4.0, "bob": -absf(c) * 4.0,
			}
		&"jump":
			p = {"lu_n": -35.0, "ll_n": 55.0, "lu_f": 12.0, "ll_f": 40.0,
				"au_n": -55.0, "al_n": -30.0, "au_f": 35.0, "al_f": -20.0, "lean": 4.0}
		&"attack_punch":
			var u := _action_t / 0.45
			var arm := 0.0
			var lean := 0.0
			if u < 0.25:
				arm = lerpf(0.0, 40.0, u / 0.25)
				lean = lerpf(0.0, -6.0, u / 0.25)
			elif u < 0.5:
				arm = lerpf(40.0, -95.0, (u - 0.25) / 0.25)
				lean = lerpf(-6.0, 14.0, (u - 0.25) / 0.25)
			elif u < 0.75:
				arm = -95.0
				lean = 14.0
			else:
				arm = lerpf(-95.0, 0.0, (u - 0.75) / 0.25)
				lean = lerpf(14.0, 0.0, (u - 0.75) / 0.25)
			p = {"au_n": arm, "al_n": -5.0 if (u >= 0.25 and u < 0.75) else -25.0,
				"lu_n": -15.0, "ll_n": 10.0, "lu_f": 18.0, "ll_f": 10.0,
				"au_f": 20.0, "al_f": -60.0, "lean": lean, "head": -lean * 0.4}
		&"pickup":
			var s2 := sin(PI * clampf(_action_t / 0.7, 0.0, 1.0))
			p = {"lean": 35.0 * s2, "head": -12.0 * s2, "bob": 22.0 * s2,
				"lu_n": -25.0 * s2, "ll_n": 60.0 * s2, "lu_f": -10.0 * s2, "ll_f": 40.0 * s2,
				"au_n": -35.0 * s2, "al_n": -50.0 * s2, "au_f": -20.0 * s2, "al_f": -30.0 * s2}
		_:
			var b := sin(_t * 2.2)
			p = {"au_n": -4.0 - 1.5 * b, "au_f": 4.0 + 1.5 * b, "al_n": -6.0, "al_f": -6.0,
				"lean": 1.0 + 0.6 * b, "bob": 0.8 * b}
	if _gun.visible and a in [&"idle", &"run", &"jump"]:
		p["au_n"] = -98.0  # с оружием ближняя рука вытянута вперёд (с учётом NEUTRAL около -80)
		p["al_n"] = -20.0
	return p
