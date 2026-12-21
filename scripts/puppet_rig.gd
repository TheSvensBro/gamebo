extends Node2D
# Кукла-марионетка (составной герой): отдельные части тела (голова, торс, руки и ноги в 2 сегмента)
# двигаются кодом. Части лежат в assets/sprites/puppet/<hero>/*.png, нарезаны tools/build_puppet.py.
# Те же методы, что у hero_girl.gd: show_state, play, toggle_outfit, equip_weapon.
# Включается сама: если есть assets/sprites/puppet/<hero>/torso.png (см. player.gd). Убрать папку = старый метод.

const S := 1.0  # части рисуются во вьюпорте в натуральную величину (рост ~192 px)
const VS := 0.35  # вьюпорт -> мир: рост ~67 игровых px (как у запечённого парня). Менять это число, если нужен другой рост (0.333 = 64, 0.375 = 72)
const VP := 256  # размер вьюпорта
const FEET := Vector2(128, 240)  # где в вьюпорте стоят ноги
const GUN_SCALE := 0.013
const ONE_SHOT := {&"attack_punch": 0.45, &"pickup": 0.7}
# имя части: [позиция сустава в родителе, опорная точка внутри картинки части]
const PARTS := {
	"torso": [Vector2(-1.7, -83.8), Vector2(20.9, 66.1)],
	"head": [Vector2(-0.2, -59.8), Vector2(24.2, 47.3)],
	"arm_a_u": [Vector2(-14.8, -49.6), Vector2(17.4, 8.5)],
	"arm_a_l": [Vector2(-10.5, 24.8), Vector2(15.1, 0.0)],
	"arm_b_u": [Vector2(14.5, -49.6), Vector2(7.0, 8.5)],
	"arm_b_l": [Vector2(6.3, 18.8), Vector2(5.6, 0.0)],
	"leg_a_u": [Vector2(-3.5, -87.2), Vector2(17.5, 8.0)],
	"leg_a_l": [Vector2(-8.0, 36.2), Vector2(16.7, 0.0)],
	"leg_b_u": [Vector2(16.5, -86.6), Vector2(14.2, 8.0)],
	"leg_b_l": [Vector2(1.7, 33.6), Vector2(8.5, 0.0)],
}
const HAND := Vector2(18.1, 27.9)  # кисть относительно локтя ближней руки (сюда крепится оружие)
# Углы, которые превращают позу на картинке (руки в стороны, ноги розведены) в «висячую»; все позы считаются от неё.
const NEUTRAL := {
	"au_n": 18.4, "al_n": 14.5, "au_f": -23.0, "al_f": 6.6,
	"lu_n": 0.0, "ll_n": 0.0, "lu_f": 0.0, "ll_f": 0.0,  # ноги не поворачиваем (как нарисовано)
}

var hero := "boy"
var outfit := "base"
var _dir := 1.0
var _anim: StringName = &"idle"
var _action: StringName = &""
var _action_t := 0.0
var _t := 0.0
var _body := Node2D.new()
var _gun := Sprite2D.new()
var _hand := Node2D.new()
var _n := {}
var _cur := {}  # сглаженные углы: позы перетекают одна в другую, без рывков


func _ready() -> void:
	# Куклу рисуем гладко во вьюпорт (повороты без «лестницы»), а в игру выводим как чёткую пиксельную картинку
	# (как запечённые кадры других героев: без размытия на фоне пиксель-арта).
	var vp := SubViewport.new()
	vp.size = Vector2i(VP, VP)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	add_child(vp)
	_body.position = FEET
	_body.scale = Vector2(S, S)
	vp.add_child(_body)
	var view := Sprite2D.new()
	view.texture = vp.get_texture()
	view.scale = Vector2(VS, VS)
	view.offset = Vector2(0.0, -(FEET.y - VP / 2.0))
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(view)
	# a = дальняя (слева на картинке), b = ближняя. Порядок рисования важен.
	# Порядок рисования (решение автора, вид как в мониторе): правая нога сзади, левая нога спереди,
	# торс, правая рука ПОД торсом, голова, левая рука НАД торсом. (правая = b, левая = a на картинке)
	# Правая рука (b) рисуется самой задней: под торсом и под ногами. Её следование за торсом считается в _process.
	_n["arm_b_u"] = _mk("arm_b_u", _body, false)
	_n["arm_b_l"] = _mk("arm_b_l", _n["arm_b_u"], true)
	_n["leg_b_u"] = _mk("leg_b_u", _body, false)
	_n["leg_b_l"] = _mk("leg_b_l", _n["leg_b_u"], true)
	_n["leg_a_u"] = _mk("leg_a_u", _body, false)
	_n["leg_a_l"] = _mk("leg_a_l", _n["leg_a_u"], true)
	_n["torso"] = _mk("torso", _body, false)
	_n["head"] = _mk("head", _n["torso"], false)
	_n["arm_a_u"] = _mk("arm_a_u", _n["torso"], false)  # левая рука над торсом
	_n["arm_a_l"] = _mk("arm_a_l", _n["arm_a_u"], true)
	_hand.position = HAND
	_n["arm_b_l"].add_child(_hand)
	_gun.top_level = true
	_gun.scale = Vector2.ONE * GUN_SCALE
	_gun.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_gun.visible = false
	add_child(_gun)


func _mk(part: String, parent: Node2D, behind: bool) -> Sprite2D:
	var spr := Sprite2D.new()
	var path := "res://assets/sprites/puppet/%s/%s.png" % [hero, part]
	if ResourceLoader.exists(path):
		spr.texture = load(path) as Texture2D
	spr.centered = false
	var d: Array = PARTS[part]
	spr.position = d[0]
	spr.offset = -d[1]
	spr.show_behind_parent = behind
	parent.add_child(spr)
	return spr


func toggle_outfit() -> void:
	pass  # костюмов у куклы пока нет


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
	_body.scale = Vector2(S * _dir, S)
	_gun.flip_h = _dir < 0.0
	_anim = anim


func _process(delta: float) -> void:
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
	# Сглаживание: углы догоняют целевые значения плавно (переходы idle/бег/прыжок/удар без резких скачков)
	if _cur.is_empty():
		_cur = p.duplicate()
	else:
		var sm := 1.0 - exp(-delta * 20.0)
		for key in ["lean", "head", "bob", "lu_n", "ll_n", "lu_f", "ll_f", "au_n", "al_n", "au_f", "al_f"]:
			_cur[key] = lerpf(_cur.get(key, 0.0), p.get(key, 0.0), sm)
	p = _cur
	var bob: float = p.get("bob", 0.0)
	var torso: Sprite2D = _n["torso"]
	torso.position = PARTS["torso"][0] + Vector2(0.0, bob)
	torso.rotation_degrees = p.get("lean", 0.0)
	_n["head"].rotation_degrees = p.get("head", 0.0)
	for k in ["leg_a_u", "leg_b_u"]:
		_n[k].position = PARTS[k][0] + Vector2(0.0, bob)
	_n["leg_a_u"].rotation_degrees = p.get("lu_f", 0.0)
	_n["leg_a_l"].rotation_degrees = p.get("ll_f", 0.0)
	_n["leg_b_u"].rotation_degrees = p.get("lu_n", 0.0)
	_n["leg_b_l"].rotation_degrees = p.get("ll_n", 0.0)
	_n["arm_a_u"].rotation_degrees = p.get("au_f", 0.0)
	_n["arm_a_l"].rotation_degrees = p.get("al_f", 0.0)
	var arm_b: Sprite2D = _n["arm_b_u"]  # её плечо двигается вместе с торсом (наклон, покачивание)
	arm_b.position = torso.position + (PARTS["arm_b_u"][0] as Vector2).rotated(torso.rotation)
	arm_b.rotation_degrees = torso.rotation_degrees + p.get("au_n", 0.0)
	_n["arm_b_l"].rotation_degrees = p.get("al_n", 0.0)
	_gun.global_position = global_position + (_hand.global_position - FEET) * VS


# Углы в градусах: + = назад (по часовой), − = вперёд. n = ближняя, f = дальняя; u = верх, l = низ.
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
		p["au_n"] = -98.0  # с оружием ближняя рука вытянута вперёд (итого около -80 с учётом NEUTRAL)
		p["al_n"] = -20.0
	return p
