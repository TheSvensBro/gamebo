class_name HeroSwitch
extends Node2D
# Переключение героев «как в GTA, но своё».
# Герои живут в РАЗНЫХ местах мира и переключаются по Tab:
#   - быстрое нажатие Tab — кино-перелёт камеры к другому герою: дуга, зум,
#     неоновая лента-след, скоростные линии, глитч-вспышка и комикс-панель
#     с портретом героя при прибытии;
#   - УДЕРЖАНИЕ Tab — «колесо» выбора героя в замедлении времени (как в GTA):
#     выбор мышью (левая/правая половина экрана) или клавишами A/D.
# Создаётся в main.gd:
#   var switch := HeroSwitch.new()
#   switch.setup([boy, girl])
#   add_child(switch)
# Камера общая для обоих героев: Player.camera указывает на неё (двери ставят лимиты).

const HOLD_MS := 220             # короткое нажатие Tab = быстрое переключение
const SLOWMO := 0.22             # замедление времени, пока открыто «колесо»
const FLY_TIME := 0.55           # половина перелёта, сек
const THEME := {"boy": Color(0.35, 0.65, 1.0), "girl": Color(1.0, 0.45, 0.7)}
const LABELS := {"boy": "ПАРЕНЬ", "girl": "ДЕВУШКА"}
const PORTRAITS := {
	"boy": "res://assets/sprites/characters/male/Head.png",
	"girl": "res://assets/sprites/characters/female/Head.png",
}

var heroes: Array = []
var camera: Camera2D
var _fx  # SwitchFx (CanvasLayer с эффектами)
var _trail: Line2D
var _index := 0
var _flying := false
var _wheel_open := false
var _wheel_pick := 0
var _hold_start := 0
var _pending_switch := false  # переключение, заказанное во время перелёта (не теряем!)
var _trail_tween: Tween  # прошлое затухание ленты (убиваем, иначе гасит НОВУЮ ленту)


func setup(list: Array) -> void:
	heroes = list


func is_busy() -> bool:
	return _wheel_open or _flying


func _ready() -> void:
	add_to_group("hero_switch")
	camera = Camera2D.new()
	camera.position_smoothing_enabled = false  # без сглаживания — мир чёткий (снап в _snap_camera)
	add_child(camera)

	# неоновая лента-след перелёта (в мире)
	_trail = Line2D.new()
	_trail.width = 3.0
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.35, 0.9, 1.0, 0.8), Color(1.0, 0.45, 0.8, 0.8)])
	_trail.gradient = g
	_trail.z_index = 5
	add_child(_trail)

	_fx = SwitchFx.new()
	add_child(_fx)

	for h in heroes:
		h.camera = camera
	if not heroes.is_empty():
		_adopt(heroes[_index])


func _process(_delta: float) -> void:
	if heroes.size() < 2:
		return
	if _flying:
		_trail.add_point(camera.global_position - global_position)  # лента КАК В САМОМ НАЧАЛЕ — след камеры
		# во время перелёта переключение Tab идёт в очередь (раньше терялось)
		if Input.is_action_just_pressed("switch_character"):
			_pending_switch = true
		return
	_snap_camera()
	if Input.is_action_just_pressed("switch_character") and not WeaponWheel.blocks_menu():
		_hold_start = Time.get_ticks_msec()
		_wheel_pick = (_index + 1) % heroes.size()
		_open_wheel()
	if _wheel_open:
		if Input.is_action_just_pressed("wheel_confirm"):
			# ЛКМ в «колесе» — тоже подтверждение выбора (по желанию автора)
			var pick := _wheel_pick
			_close_wheel()
			_fly_to(heroes[pick])
		elif Input.is_action_pressed("switch_character"):
			_update_wheel_pick()
		else:
			var quick := Time.get_ticks_msec() - _hold_start < HOLD_MS
			var pick2 := (_index + 1) % heroes.size() if quick else _wheel_pick
			_close_wheel()
			_fly_to(heroes[pick2])


# ---------- колесо выбора ----------

func _open_wheel() -> void:
	_wheel_open = true
	Engine.time_scale = SLOWMO
	get_tree().call_group("players", "set_actions_enabled", false)  # ЛКМ не стреляет в «колесе»
	get_tree().call_group("crosshair", "hide_crosshair")
	var infos: Array = []
	for h in heroes:
		infos.append(_card_info(h))
	_fx.show_wheel(infos, _wheel_pick)


func _update_wheel_pick() -> void:
	# выбор ТОЛЬКО курсором мыши — работает всегда, даже если зажаты клавиши движения
	var w := 480.0  # дизайн-размер экрана (не зависит от режима рендера)
	var pick := 0 if get_viewport().get_mouse_position().x < w / 2.0 else 1
	pick = clampi(pick, 0, heroes.size() - 1)
	if pick != _wheel_pick:
		_wheel_pick = pick
		_fx.set_wheel_pick(_wheel_pick)


func _close_wheel() -> void:
	_wheel_open = false
	Engine.time_scale = 1.0
	get_tree().call_group("players", "set_actions_enabled", true)
	_fx.hide_wheel()


# ---------- перелёт камеры ----------

func _fly_to(target) -> void:
	if _flying:
		return
	if target == heroes[_index]:
		if target.weapon != "":
			get_tree().call_group("crosshair", "show_crosshair")
		return
	_flying = true
	Engine.time_scale = 1.0
	get_tree().call_group("crosshair", "hide_crosshair")

	# герой в ДРУГОЙ зоне — скрытый переход (игрок НЕ должен видеть, где лежат комнаты!)
	if not target.zone_limits.is_equal_approx(heroes[_index].zone_limits):
		_jump_to(target)
		return

	# одна зона — летим дугой на виду
	# забираем камеру себе и летим дугой
	camera.reparent(self, true)
	camera.position_smoothing_enabled = false
	# на время перелёта снимаем лимиты — иначе камера не улетит в другую комнату
	camera.limit_left = -100000
	camera.limit_right = 100000
	camera.limit_top = -100000
	camera.limit_bottom = 100000
	var start := camera.global_position
	var finish: Vector2 = target.global_position + Vector2(0, -36)
	var mid := (start + finish) * 0.5 + Vector2(0, -110)  # дуга вверх
	_reset_trail()
	_fx.start_flight(_card_info(target))

	var z0 := camera.zoom
	var t := create_tween()
	t.tween_property(camera, "global_position", mid, FLY_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(camera, "zoom", z0 * 0.62, FLY_TIME * 0.75)
	t.tween_property(camera, "global_position", finish, FLY_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(camera, "zoom", z0, FLY_TIME)
	t.tween_callback(_arrive.bind(target))


func _jump_to(target) -> void:
	# Скрытый «прыжок» между зонами: экран уходит в темноту с неоновым туннелем,
	# камера прыгает в темноте — маршрут между комнатами не виден.
	_reset_trail()
	_fx.start_jump(_card_info(target))
	var t := create_tween()
	t.tween_interval(0.32)  # экран уже скрыт — прыжок в темноте
	t.tween_callback(_teleport_camera.bind(target))
	t.tween_interval(0.28)
	t.tween_callback(_arrive.bind(target))


func _teleport_camera(target) -> void:
	camera.reparent(self, true)
	camera.position_smoothing_enabled = false
	camera.global_position = target.global_position + Vector2(0, -36)
	_reset_trail()


func _reset_trail() -> void:
	_kill_trail_fade()
	_trail.clear_points()
	_trail.modulate = Color(1, 1, 1, 1)


func _kill_trail_fade() -> void:
	if _trail_tween != null and _trail_tween.is_valid():
		_trail_tween.kill()
	_trail_tween = null


func _arrive(target) -> void:
	_index = heroes.find(target)
	_adopt(target)
	camera.reset_smoothing()
	_flying = false
	_fx.arrive(_card_info(target))
	if target.weapon != "":
		get_tree().call_group("crosshair", "show_crosshair")
	# если во время перелёта заказали ещё переключение — выполняем
	if _pending_switch:
		_pending_switch = false
		call_deferred("_fly_to", heroes[(_index + 1) % heroes.size()])
	# лента-след гаснет (tween сохраняем: иначе при быстром переключении гасит НОВУЮ ленту)
	_kill_trail_fade()
	_trail_tween = create_tween()
	_trail_tween.tween_interval(0.35)
	_trail_tween.tween_property(_trail, "modulate:a", 0.0, 0.45)
	_trail_tween.tween_callback(_reset_trail)


func _snap_camera() -> void:
	# камера прижата к пиксельной сетке рендера — тайлы и спрайты не «мылятся» в движении
	if _flying or camera == null:
		return
	var hero = heroes[_index] if _index < heroes.size() else null
	if hero == null or not is_instance_valid(hero):
		return
	var s := maxf(get_canvas_transform().get_scale().x, 1.0)
	var target: Vector2 = hero.global_position + Vector2(0, -36)
	camera.position = (target * s).round() / s - hero.global_position


func _adopt(h) -> void:
	for x in heroes:
		x.set_active(x == h)
	camera.reparent(h, true)
	camera.position = Vector2(0, -36)
	_snap_camera()
	# лимиты камеры = зона, где стоит герой (комната или мир)
	var z: Rect2 = h.zone_limits
	camera.limit_left = int(z.position.x)
	camera.limit_top = int(z.position.y)
	camera.limit_right = int(z.end.x)
	camera.limit_bottom = int(z.end.y)
	camera.reset_smoothing()


func _card_info(h) -> Dictionary:
	var tex: Texture2D = null
	var path: String = PORTRAITS.get(h.hero, "")
	if path != "" and ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	return {"label": LABELS.get(h.hero, "?"), "color": THEME.get(h.hero, Color.WHITE), "tex": tex}


# ---------- эффекты (экран) ----------

class SwitchFx extends CanvasLayer:
	# Затемнение, скан-линии, скоростные линии, глитч, «колесо» и панель портрета.
	var _dim: ColorRect
	var _flash: ColorRect
	var _lines: FxLines
	var _wheel: Control
	var _cards: Array = []
	var _card_sbs: Array = []
	var _infos: Array = []
	var _portrait: PanelContainer
	var _portrait_sb: StyleBoxFlat
	var _portrait_tex: TextureRect
	var _portrait_label: Label

	func _ready() -> void:
		layer = 40
		_dim = ColorRect.new()
		_dim.color = Color(0.03, 0.03, 0.08, 0.0)
		_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_dim)
		_flash = ColorRect.new()
		_flash.color = Color(1, 1, 1, 0)
		_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_flash)
		_lines = FxLines.new()
		add_child(_lines)
		_wheel = Control.new()
		_wheel.set_anchors_preset(Control.PRESET_FULL_RECT)
		_wheel.visible = false
		add_child(_wheel)
		for i in 2:
			var card := _make_card()
			_cards.append(card)
			_wheel.add_child(card)
		_portrait = PanelContainer.new()
		_portrait.visible = false
		_portrait_sb = StyleBoxFlat.new()
		_portrait_sb.bg_color = Color(0.07, 0.07, 0.13, 0.92)
		_portrait_sb.border_color = Color(1, 1, 1)
		_portrait_sb.set_border_width_all(2)
		_portrait_sb.set_corner_radius_all(6)
		_portrait_sb.content_margin_left = 10.0
		_portrait_sb.content_margin_right = 10.0
		_portrait_sb.content_margin_top = 8.0
		_portrait_sb.content_margin_bottom = 8.0
		_portrait.add_theme_stylebox_override("panel", _portrait_sb)
		add_child(_portrait)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		_portrait.add_child(v)
		_portrait_tex = TextureRect.new()
		_portrait_tex.custom_minimum_size = Vector2(48, 48)
		_portrait_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_portrait_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		v.add_child(_portrait_tex)
		_portrait_label = Label.new()
		_portrait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_portrait_label.add_theme_font_size_override("font_size", 10)
		_portrait_label.add_theme_color_override("font_color", Color.WHITE)
		v.add_child(_portrait_label)

	func _make_card() -> PanelContainer:
		var p := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.07, 0.13, 0.92)
		sb.border_color = Color(0.5, 0.5, 0.6)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 8.0
		sb.content_margin_right = 8.0
		sb.content_margin_top = 6.0
		sb.content_margin_bottom = 6.0
		p.add_theme_stylebox_override("panel", sb)
		_card_sbs.append(sb)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		p.add_child(v)
		var tex := TextureRect.new()
		tex.custom_minimum_size = Vector2(44, 44)
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		v.add_child(tex)
		var lab := Label.new()
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.add_theme_font_size_override("font_size", 9)
		lab.add_theme_color_override("font_color", Color.WHITE)
		v.add_child(lab)
		return p

	func show_wheel(infos: Array, pick: int) -> void:
		_infos = infos
		var size := Vector2(480, 270)
		_wheel.visible = true
		for i in _cards.size():
			_fill_card(_cards[i], infos[i])
			_cards[i].position = Vector2(size.x / 2.0 - 52.0 + float(i * 2 - 1) * 74.0, size.y / 2.0 - 52.0)
		set_wheel_pick(pick)

	func set_wheel_pick(pick: int) -> void:
		for i in _card_sbs.size():
			var sb: StyleBoxFlat = _card_sbs[i]
			if i == pick and i < _infos.size():
				sb.border_color = _infos[i].get("color", Color.WHITE)
				sb.set_border_width_all(3)
			else:
				sb.border_color = Color(0.5, 0.5, 0.6)
				sb.set_border_width_all(2)

	func hide_wheel() -> void:
		_wheel.visible = false

	func _fill_card(card: PanelContainer, info: Dictionary) -> void:
		var v := card.get_child(0) as VBoxContainer
		(v.get_child(0) as TextureRect).texture = info.get("tex")
		(v.get_child(1) as Label).text = info.get("label", "")

	func start_jump(info: Dictionary) -> void:
		# скрытый переход между зонами: темнота + «туннель» из неоновых линий
		_wheel.visible = false
		_lines.start_tunnel(info.get("color", Color(0.35, 0.9, 1.0)))
		var tw := create_tween()
		tw.tween_property(_dim, "color:a", 0.98, 0.2)

	func start_flight(_info: Dictionary) -> void:
		_wheel.visible = false
		_lines.flying = true
		var tw := create_tween()
		tw.tween_property(_dim, "color:a", 0.5, 0.25)

	func arrive(info: Dictionary) -> void:
		_lines.flying = false
		_lines.tunnel = false
		_lines.start_glitch()
		var tw := create_tween()
		tw.tween_property(_dim, "color:a", 0.0, 0.35)
		# белая вспышка
		_flash.color.a = 0.55
		tw.parallel().tween_property(_flash, "color:a", 0.0, 0.16)
		# панель портрета выезжает справа, держится и уезжает
		_portrait_sb.border_color = info.get("color", Color.WHITE)
		_portrait_tex.texture = info.get("tex")
		_portrait_label.text = info.get("label", "")
		var size := Vector2(480, 270)
		_portrait.visible = true
		_portrait.position = Vector2(size.x + 20.0, 14.0)
		var tw2 := create_tween()
		tw2.tween_property(_portrait, "position:x", size.x - 118.0, 0.22) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw2.tween_interval(0.9)
		tw2.tween_property(_portrait, "position:x", size.x + 20.0, 0.25)
		tw2.tween_callback(_hide_portrait)

	func _hide_portrait() -> void:
		_portrait.visible = false


class FxLines extends Node2D:
	# Скан-линии, скоростные линии (перелёт), туннель (скрытый переход), глитч-прямоугольники.
	var flying := false
	var tunnel := false
	var tunnel_color := Color(0.35, 0.9, 1.0)
	var _glitch_time := 0.0
	var _frame := 0
	var _rects: Array = []
	var _streaks: Array = []

	func start_tunnel(color: Color) -> void:
		tunnel = true
		tunnel_color = color
		_streaks.clear()
		for i in 18:
			# [y (0..1), скорость, длина]
			_streaks.append([randf_range(0.0, 1.0), randf_range(0.4, 1.4), randf_range(90.0, 240.0)])

	func _process(_delta: float) -> void:
		_frame += 1
		if _glitch_time > 0.0:
			_glitch_time -= _delta
			if _frame % 2 == 0:
				_make_glitch_rects()
		queue_redraw()

	func start_glitch() -> void:
		_glitch_time = 0.22
		_make_glitch_rects()

	func _make_glitch_rects() -> void:
		_rects.clear()
		var size := Vector2(480, 270)
		for i in 7:
			var w := randf_range(20.0, 140.0)
			var h := randf_range(3.0, 12.0)
			_rects.append(Rect2(randf_range(0, size.x - w), randf_range(0, size.y - h), w, h))

	func _draw() -> void:
		var size := Vector2(480, 270)
		# скан-линии — ТОЛЬКО во время эффектов (раньше были всегда и МЕРЦАЛИ на мониторах)
		if (flying or tunnel or _glitch_time > 0.0) and Settings.fx_high:
			var y := fmod(float(_frame) * 0.35, 3.0)
			while y < size.y:
				draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.6, 0.8, 1.0, 0.05), 1.0)
				y += 3.0
		# скоростные линии от центра во время перелёта
		if flying and Settings.fx_high:
			var c := size / 2.0
			for i in 16:
				var ang := randf_range(0.0, TAU)
				var r0 := randf_range(40.0, 90.0)
				var r1 := r0 + randf_range(30.0, 80.0)
				draw_line(c + Vector2.RIGHT.rotated(ang) * r0,
					c + Vector2.RIGHT.rotated(ang) * r1, Color(0.7, 0.9, 1.0, 0.18), 1.0)
		# «туннель»: неоновые линии мчатся мимо (скрытый переход между зонами)
		if tunnel and Settings.fx_high:
			for s in _streaks:
				var ly: float = s[0] * size.y
				var lx: float = fmod(float(_frame) * 18.0 * s[1] + s[0] * 700.0, size.x + 400.0) - 200.0
				draw_line(Vector2(lx, ly), Vector2(lx + s[2], ly), Color(tunnel_color, 0.55), 2.0 * s[1])
		# глитч-прямоугольники
		if _glitch_time > 0.0 and Settings.fx_high:
			for r in _rects:
				draw_rect(r, Color(0.4, 0.9, 1.0, randf_range(0.12, 0.3)))
