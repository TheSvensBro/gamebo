class_name WeaponWheel
extends CanvasLayer
# Колесо выбора оружия (E) — ОДИН круг из 8 равных долей: доля = ячейка категории.
# ОДНА клавиша: держишь E — колесо открыто, водишь мышью по кругу, отпустил E — выбранное взято.
#   колёсико мыши (пока E зажата) — ствол внутри доли. Пустая доля = оружие не меняется.
# Курсор на время выбора спрятан и захвачен: важно НАПРАВЛЕНИЕ движения мыши, а не место курсора.
# Своего инвентаря здесь НЕТ: всё читается из активного Player каждый кадр
# (weapon_counts, weapon_ammo(), mag_count()), выбор — через Player.select_weapon().
# Пока колесо открыто: выстрел/удар/R/F выключены (set_actions_enabled), время замедлено.

const SLOWMO := 0.22          # как у колеса героев (1.0 = без замедления)
const OUTER := 102.0          # радиусы кольца (экран 480x270)
const INNER := 54.0
const GROW := 6.0             # насколько выбранная доля выдвигается наружу
const AIM_RADIUS := 36.0      # «виртуальный стик»: меньше = чувствительнее
const AIM_DEADZONE := 12.0
const OPEN_SPEED := 8.0       # 1/сек (открытие/закрытие ~0.12 с)
const BLUR := 1.0             # сила размытия фона (0 = нет)

const BG := Color(0.02, 0.04, 0.09, 0.55)
const SECTOR := Color(0.05, 0.08, 0.15, 0.30)
const SECTOR_SEL := Color(0.12, 0.40, 0.58, 0.50)
const LINE := Color(0.55, 0.80, 1.0, 0.30)
const ACCENT := Color(0.30, 0.85, 1.0)
const GOLD := Color(1.0, 0.85, 0.35)
const TEXT := Color(0.92, 0.96, 1.0)
const MUTED := Color(0.62, 0.74, 0.86)

const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
uniform float radius = 1.0;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * radius * 3.0 * amount;
	vec3 sum = vec3(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			sum += textureLod(screen, SCREEN_UV + vec2(float(x), float(y)) * px, radius * amount).rgb;
		}
	}
	// лёгкое затемнение поверх размытия, чтобы колесо читалось
	COLOR = vec4(mix(sum / 9.0, vec3(0.01, 0.01, 0.04), 0.25 * amount), 1.0);
}
"""

# static: настройки/инвентарь должны знать, что открыто колесо (Esc и I не действуют)
static var _any_open := false
static var _closed_frame := -1

var _opened := false
var _hero: Player = null
var _cats: Array = []
var _cat := 0                 # выбранный сектор
var _picks := {}              # категория (kind) -> id ствола, выбранный колёсиком
var _anim := 0.0              # 0..1 прозрачность колеса
var _swap := 1.0              # 0..1 плавная смена ствола
var _swap_dir := 1.0
var _aim := Vector2.UP * AIM_RADIUS  # направление «стика», набирается из движений мыши
var _zoom: Array = []         # 0..1 на каждую долю: плавное увеличение выбранной
var _cursor := Vector2.ZERO   # куда вернуть курсор после закрытия
var _blur: ColorRect
var _last_ticks := 0
var _view: Control
var _icons := {}              # id -> Texture2D (обрезанная по содержимому) или null


static func blocks_menu() -> bool:
	return _any_open or Engine.get_process_frames() == _closed_frame


func _ready() -> void:
	layer = 42
	visible = false
	_blur = ColorRect.new()
	_blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = BLUR_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("radius", BLUR)
	_blur.material = mat
	add_child(_blur)
	_view = Control.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_view.draw.connect(_draw_wheel)
	add_child(_view)


func _exit_tree() -> void:
	if _opened:
		Engine.time_scale = 1.0
		_any_open = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func is_open() -> bool:
	return _opened


# ---------- открытие / закрытие ----------

func open() -> void:
	if _opened or _blocked():
		return
	_hero = _active_hero()
	if _hero == null:
		return
	_cats = WeaponData.categories()
	if _cats.is_empty():
		return
	_opened = true
	_any_open = true
	visible = true
	_swap = 1.0
	_last_ticks = Time.get_ticks_msec()
	_picks.clear()
	_cat = 0
	var held := WeaponData.get_data(_hero.weapon)
	for i in _cats.size():
		if not held.is_empty() and _cats[i].kind == held.kind:
			_cat = i
			_picks[held.kind] = _hero.weapon
	_aim = _sector_dir(_cat) * AIM_RADIUS
	_zoom.resize(_cats.size())
	_zoom.fill(0.0)
	_cursor = get_viewport().get_mouse_position()
	Engine.time_scale = SLOWMO
	get_tree().call_group("players", "set_actions_enabled", false)
	get_tree().call_group("crosshair", "hide_crosshair")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_view.queue_redraw()


func confirm() -> void:
	if not _opened:
		return
	var id := selected_weapon()
	if id != "" and is_instance_valid(_hero):
		_hero.select_weapon(id)
	close()  # пустая категория — ничего не меняем


func close() -> void:
	if not _opened:
		return
	_opened = false
	_any_open = false
	_closed_frame = Engine.get_process_frames()
	Engine.time_scale = 1.0
	get_tree().call_group("players", "set_actions_enabled", true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if DisplayServer.get_name() != "headless":
		get_viewport().warp_mouse(_cursor)  # прицел остаётся там же, где был
	var hero := _active_hero()
	if hero != null and hero.weapon != "":
		get_tree().call_group("crosshair", "show_crosshair")


func _blocked() -> bool:
	for sw in get_tree().get_nodes_in_group("hero_switch"):
		if sw.is_busy():
			return true
	for n in get_parent().get_children():
		if n is InventoryScreen and n.visible:
			return true
	return get_tree().paused


# ---------- ввод ----------

func _process(_delta: float) -> void:
	# свои часы: анимация не должна замедляться вместе с игрой
	var now := Time.get_ticks_msec()
	var dt := minf((now - _last_ticks) / 1000.0, 0.05)
	_last_ticks = now
	if Input.is_action_just_pressed("weapon_wheel"):
		open()
	elif _opened:
		if _active_hero() != _hero:
			close()
		elif not Input.is_action_pressed("weapon_wheel"):
			confirm()  # отпустили E — берём выбранное и закрываем
	_anim = move_toward(_anim, 1.0 if _opened else 0.0, dt * OPEN_SPEED)
	_swap = move_toward(_swap, 1.0, dt * 7.0)
	visible = _anim > 0.0
	for i in _zoom.size():
		_zoom[i] = move_toward(_zoom[i], 1.0 if i == _cat else 0.0, dt * 9.0)
	if visible:
		(_blur.material as ShaderMaterial).set_shader_parameter("amount", smoothstep(0.0, 1.0, _anim))
		_view.queue_redraw()


func _input(event: InputEvent) -> void:
	# колёсико и движение — по событиям: ни один «щелчок» колеса не теряется
	if not _opened:
		return
	if event.is_action_pressed("weapon_next"):
		scroll(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("weapon_prev"):
		scroll(-1)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		steer(event.relative)
		get_viewport().set_input_as_handled()


# Мышь двигают по кругу — доля переключается по направлению движения
func steer(relative: Vector2) -> void:
	_aim = (_aim + relative).limit_length(AIM_RADIUS)
	if _aim.length() < AIM_DEADZONE:
		return  # в мёртвой зоне выбор не скачет
	var step := TAU / _cats.size()
	var i := int(floor(fposmod(_aim.angle() + PI / 2.0 + step / 2.0, TAU) / step)) % _cats.size()
	if i != _cat:
		_cat = i
		_swap = 0.0
		_swap_dir = 1.0


# Следующий/предыдущий ИМЕЮЩИЙСЯ ствол категории. Категорию не меняет.
func scroll(step: int) -> void:
	_aim = _sector_dir(_cat) * AIM_RADIUS  # дрожание мыши при прокрутке не сменит долю
	var list := owned_in(_cat)
	if list.size() < 2:
		return
	var i := list.find(selected_weapon())
	_picks[_cats[_cat].kind] = list[wrapi(i + step, 0, list.size())]
	_swap = 0.0
	_swap_dir = float(step)


func _sector_dir(i: int) -> Vector2:
	return Vector2.from_angle(-PI / 2.0 + TAU / _cats.size() * i)


# ---------- данные (только чтение из Player) ----------

func owned_in(cat: int) -> Array:
	var list: Array = []
	if _hero == null or not is_instance_valid(_hero):
		return list
	for id in _hero.weapon_counts:  # порядок словаря = порядок подбора
		if WeaponData.get_data(id).get("kind", "") == _cats[cat].kind:
			list.append(id)
	return list


func selected_weapon(cat: int = -1) -> String:
	var c := _cat if cat < 0 else cat
	var list := owned_in(c)
	if list.is_empty():
		return ""
	var pick: String = _picks.get(_cats[c].kind, "")
	if list.has(pick):
		return pick
	return _hero.weapon if list.has(_hero.weapon) else list[0]


func selected_category() -> int:
	return _cat


# Строки для центра колеса (без названия)
func info_lines(id: String) -> Array:
	var d := WeaponData.get_data(id)
	if d.is_empty():
		return []
	if not d.has("mag_size"):
		return ["Боеприпасы не требуются"]
	var st: Dictionary = _hero.weapon_ammo(id)
	var lines: Array = ["В магазине: %d / %d" % [st.ammo, d.mag_size]]
	if st.chambered:
		lines.append("+1 в стволе")
	if d.has("caliber"):
		lines.append("Запасные магазины: %d" % _hero.mag_count(d.caliber))
		lines.append("Патроны: %s" % d.caliber)
	if id == _hero.weapon and _hero.is_reloading():
		lines.append("ПЕРЕЗАРЯДКА…")
	return lines


func _active_hero() -> Player:
	for p in get_tree().get_nodes_in_group("players"):
		if p.active:
			return p
	return null


# Картинка ствола из assets/sprites/weapons/<id>.png; null = рисуем запасной значок
func icon_for(id: String) -> Texture2D:
	if _icons.has(id):
		return _icons[id]
	var tex: Texture2D = null
	var path := "res://assets/sprites/weapons/" + id + ".png"
	if ResourceLoader.exists(path):
		var full := load(path) as Texture2D
		if full != null:
			tex = full
			# у исходника большие прозрачные поля — обрезаем, иначе значок крошечный
			var img := full.get_image()
			if img != null:
				if img.is_compressed():
					img.decompress()
				var used := img.get_used_rect()
				if used.has_area():
					img = img.get_region(used)
					img.generate_mipmaps()
					tex = ImageTexture.create_from_image(img)
	_icons[id] = tex
	return tex


# ---------- рисование ----------

func _center() -> Vector2:
	return (_view.get_viewport_rect().size / 2.0 + Vector2(0, -4)).round()


func _draw_wheel() -> void:
	if _hero == null or not is_instance_valid(_hero) or _cats.is_empty():
		return
	var a := smoothstep(0.0, 1.0, _anim)
	var screen := _view.get_viewport_rect().size
	var c := _center()
	var k := lerpf(0.9, 1.0, a)  # лёгкое «раскрытие»
	_view.draw_set_transform(c * (1.0 - k), 0.0, Vector2(k, k))

	var n := _cats.size()
	var step := TAU / n
	for i in n:
		_draw_sector(i, c, step, a, k)

	_view.draw_circle(c, INNER - 3.0, _fade(BG, a))
	_view.draw_arc(c, INNER - 3.0, 0.0, TAU, 64, _fade(LINE, a), 0.7, true)
	# указатель: куда сейчас «смотрит» мышь
	var ang := _aim.angle()
	_view.draw_arc(c, INNER - 1.0, ang - 0.14, ang + 0.14, 8, _fade(ACCENT, a), 2.0, true)
	_draw_info(c, a)
	_view.draw_set_transform(Vector2.ZERO)
	_text_block(Vector2(screen.x / 2.0, screen.y - 7.0), "Держи E и веди мышью по кругу · Колёсико — оружие в ячейке · Отпусти E — взять", 6, _fade(MUTED, a))


# Доля круга = ячейка категории; выбранная выдвигается, её ствол увеличивается
func _draw_sector(i: int, c: Vector2, step: float, a: float, k: float) -> void:
	var z: float = smoothstep(0.0, 1.0, _zoom[i])
	var sel := i == _cat
	var mid := -PI / 2.0 + step * i
	var gap := 0.012
	var from := mid - step / 2.0 + gap
	var to := mid + step / 2.0 - gap
	var outer := OUTER + GROW * z
	var id := selected_weapon(i)
	var points := 16
	_view.draw_arc(c, (outer + INNER) / 2.0, from, to, points, _fade(SECTOR.lerp(SECTOR_SEL, z), a), outer - INNER, true)
	_view.draw_arc(c, outer, from, to, points, _fade(LINE.lerp(ACCENT, z), a), lerpf(0.7, 2.0, z), true)
	_view.draw_arc(c, INNER, from, to, points, _fade(LINE, a), 0.7, true)
	for edge in [from, to]:
		var dir := Vector2.from_angle(edge)
		_view.draw_line(c + dir * INNER, c + dir * outer, _fade(LINE.lerp(ACCENT, z), a), 0.7, true)

	if id != "":
		var size := Vector2(30, 20).lerp(Vector2(48, 30), z)
		var pos := c + Vector2.from_angle(mid) * lerpf(INNER + 19.0, INNER + 23.0, z)
		_draw_icon(id, Rect2(pos - size / 2.0, size), a * lerpf(0.75, 1.0, z))
		if id == _hero.weapon:  # точка у внутреннего края = сейчас в руках
			_view.draw_circle(c + Vector2.from_angle(mid) * (INNER + 4.0), 1.6, _fade(GOLD, a))

	# подпись идёт по касательной к кругу; снизу не вверх ногами
	var rot := wrapf(mid + PI / 2.0, -PI, PI)
	if absf(rot) > PI / 2.0 + 0.01:
		rot -= PI * signf(rot)
	var tpos := c + Vector2.from_angle(mid) * (outer - 8.0)
	_view.draw_set_transform(c * (1.0 - k) + tpos * k, rot, Vector2(k, k))
	var color := TEXT if sel else (MUTED if id != "" else Color(MUTED, 0.65))
	_text_block(Vector2.ZERO, _cats[i].title, 5, _fade(color, a))
	_view.draw_set_transform(c * (1.0 - k), 0.0, Vector2(k, k))


func _draw_info(c: Vector2, a: float) -> void:
	var id := selected_weapon()
	var shift := Vector2((1.0 - _swap) * 8.0 * _swap_dir, 0)
	var fade := a * lerpf(0.2, 1.0, _swap)
	if id == "":
		_text_block(c + Vector2(0, -8), _cats[_cat].title, 7, _fade(TEXT, fade), 94.0)
		_text_block(c + Vector2(0, 12), "Пусто", 7, _fade(MUTED, fade))
		return
	_draw_icon(id, Rect2(c + shift + Vector2(-20, -44), Vector2(40, 23)), fade)
	var name_: String = WeaponData.get_data(id).get("name", id)
	_text_block(c + shift + Vector2(0, -15), name_.to_upper(), 6, _fade(TEXT, fade), 98.0)
	var y := -3.0
	var lines := info_lines(id)
	for i in lines.size():
		var col := MUTED if String(lines[i]).begins_with("Патроны") else (GOLD if i == 0 else TEXT)
		_text_block(c + shift + Vector2(0, y), lines[i], 7 if i == 0 else 5, _fade(col, fade))
		y += 9.0 if i == 0 else 7.0
	var list := owned_in(_cat)
	if list.size() > 1:
		_text_block(c + Vector2(0, INNER - 11.0), "‹ %d / %d ›" % [list.find(id) + 1, list.size()], 5, _fade(ACCENT, a))


func _draw_icon(id: String, box: Rect2, a: float) -> void:
	var tex := icon_for(id)
	if tex != null:
		var s := minf(box.size.x / tex.get_width(), box.size.y / tex.get_height())
		var size := tex.get_size() * s
		_view.draw_texture_rect(tex, Rect2(box.get_center() - size / 2.0, size), false, Color(1, 1, 1, a))
		return
	# запасной значок (нет PNG): силуэт ствола
	var u := minf(box.size.x / 18.0, box.size.y / 12.0)
	var o := box.get_center() - Vector2(9, 6) * u
	var col := _fade(MUTED, a)
	_view.draw_rect(Rect2(o + Vector2(1, 2) * u, Vector2(16, 4) * u), col)
	_view.draw_colored_polygon(PackedVector2Array([o + Vector2(3, 6) * u, o + Vector2(8, 6) * u, o + Vector2(6, 11) * u, o + Vector2(2, 11) * u]), col)
	_view.draw_rect(Rect2(o + Vector2(13, 3) * u, Vector2(3, 1) * u), _fade(ACCENT, a))


# Текст по центру точки; длинный переносится по словам
func _text_block(center: Vector2, text: String, fs: int, color: Color, width: float = 440.0) -> void:
	var font := ThemeDB.fallback_font
	var h := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, fs).y
	var pos := Vector2(center.x - width / 2.0, center.y - h / 2.0 + font.get_ascent(fs))
	_view.draw_multiline_string(font, pos.round(), text, HORIZONTAL_ALIGNMENT_CENTER, width, fs, -1, color)


func _fade(color: Color, a: float) -> Color:
	return Color(color, color.a * a)
