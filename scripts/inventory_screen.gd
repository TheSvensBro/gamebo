class_name InventoryScreen
extends CanvasLayer
# Экран инвентаря (клавиша I). НЕ ставит игру на паузу (полупрозрачный оверлей).
# Вкладка «ПРЕДМЕТЫ»: слева — ЖИВОЙ персонаж (настоящий BaseCharacter-риг в SubViewport,
# та же внешность/костюм/оружие, что надето на активном герое ПРЯМО СЕЙЧАС — видно
# оружие в руке по-настоящему, не иконкой); справа — сетка ТОЛЬКО тех предметов, что
# реально найдены (рюкзак общий на обоих героев) — ничего лишнего, чтобы не спойлерить,
# что ещё искать. Клик по предмету — выбрасывает его рядом с активным героем.
# Вкладка «СТАТИСТИКА»: шаги + убийства врагов (Player.kills — статик-счётчик,
# инкрементировать из кода врагов, когда они появятся).

const ITEMS_PATH := "res://assets/sprites/items.png"
const CELL := 32
const RIG_SCENE := "res://scenes/BaseCharacter.tscn"
# id предмета -> отображаемое имя (та же карта, что и в Pickup.ICON_INDEX)
const ITEM_NAMES := {
	"keycard": "Ключ-карта", "keycard_blue": "Ключ-карта (синяя)",
	"keycard_red": "Ключ-карта (красная)", "keycard_green": "Ключ-карта (зелёная)",
	"key": "Ключ", "medkit": "Аптечка", "syringe": "Шприц", "battery": "Батарея",
	"chip": "Чип", "document": "Документ", "folder": "Папка", "flashlight": "Фонарик",
	"ammo": "Патроны", "grenade": "Граната", "labcoat": "Халат", "sneakers": "Кроссовки",
}
const THEME := {"boy": Color(0.45, 0.7, 1.0), "girl": Color(1.0, 0.55, 0.75)}
const LABELS := {"boy": "ПАРЕНЬ", "girl": "ДЕВУШКА"}

var _opened := false
var _tab := 0  # 0 = предметы, 1 = статистика
var _tab_items_btn: Button
var _tab_stats_btn: Button
var _items_root: Control
var _stats_root: Control

var _preview: BaseCharacter  # живой персонаж в SubViewport (та же внешность/костюм/оружие)
var _last_appearance := ""
var _last_outfit := ""
var _last_weapon := ""
var _tip: PanelContainer      # стилизованная подсказка при наведении (оружие, магазины)
var _tip_label: RichTextLabel
var _name_label: Label
var _grid: GridContainer
var _empty_label: Label
var _last_owned: Array = []  # для детекта изменений рюкзака (не пересобирать сетку зря)
var _steps_label: Label
var _kills_label: Label


func _ready() -> void:
	layer = 46
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS

	var back := ColorRect.new()
	back.color = Color(0.03, 0.03, 0.07, 0.4)  # полупрозрачно — игра за окном видна (пауза нет)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)

	var title := Label.new()
	title.text = "ИНВЕНТАРЬ"
	title.position = Vector2(8, 4)
	title.add_theme_font_size_override("font_size", 13)
	add_child(title)

	_tab_items_btn = Button.new()
	_tab_items_btn.text = "Предметы"
	_tab_items_btn.position = Vector2(300, 2)
	_tab_items_btn.custom_minimum_size = Vector2(80, 18)
	_tab_items_btn.add_theme_font_size_override("font_size", 9)
	_tab_items_btn.pressed.connect(_set_tab.bind(0))
	add_child(_tab_items_btn)

	_tab_stats_btn = Button.new()
	_tab_stats_btn.text = "Статистика"
	_tab_stats_btn.position = Vector2(386, 2)
	_tab_stats_btn.custom_minimum_size = Vector2(86, 18)
	_tab_stats_btn.add_theme_font_size_override("font_size", 9)
	_tab_stats_btn.pressed.connect(_set_tab.bind(1))
	add_child(_tab_stats_btn)

	_items_root = Control.new()
	_items_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_items_root)
	_build_left_panel()
	_build_right_panel()

	_stats_root = Control.new()
	_stats_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_stats_root)
	_build_stats_panel()

	var hint := Label.new()
	hint.text = "I / Esc — закрыть · клик по предмету — выбросить"
	hint.position = Vector2(8, 206)
	hint.add_theme_font_size_override("font_size", 8)
	hint.add_theme_color_override("font_color", Color(0.65, 0.65, 0.75))
	add_child(hint)

	_set_tab(0)


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.07, 0.13, 0.72)
	sb.border_color = Color(0.4, 0.7, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


func _build_left_panel() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.position = Vector2(8, 24)
	panel.custom_minimum_size = Vector2(108, 178)
	_items_root.add_child(panel)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(v)

	# живой персонаж: SubViewport рендерит настоящий риг с его костюмом/оружием
	var vp_container := SubViewportContainer.new()
	vp_container.custom_minimum_size = Vector2(88, 120)
	vp_container.stretch = true
	v.add_child(vp_container)

	var vp := SubViewport.new()
	vp.size = Vector2i(88, 120)
	vp.transparent_bg = true
	vp.world_2d = World2D.new()
	vp.disable_3d = true
	vp_container.add_child(vp)

	_preview = (load(RIG_SCENE) as PackedScene).instantiate()
	_preview.is_player = false
	_preview.visual_only = true
	_preview.position = Vector2(44, 112)  # ноги у низа вьюпорта, по центру
	vp.add_child(_preview)

	_name_label = Label.new()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 11)
	v.add_child(_name_label)


func _build_right_panel() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.position = Vector2(122, 24)
	panel.custom_minimum_size = Vector2(232, 178)
	_items_root.add_child(panel)

	var v := VBoxContainer.new()
	panel.add_child(v)

	_empty_label = Label.new()
	_empty_label.text = "Пока ничего не найдено"
	_empty_label.add_theme_font_size_override("font_size", 10)
	_empty_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
	v.add_child(_empty_label)

	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 4)
	v.add_child(_grid)


func _build_stats_panel() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.position = Vector2(8, 24)
	panel.custom_minimum_size = Vector2(346, 178)
	_stats_root.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	_steps_label = Label.new()
	_steps_label.add_theme_font_size_override("font_size", 13)
	_steps_label.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	v.add_child(_steps_label)

	_kills_label = Label.new()
	_kills_label.add_theme_font_size_override("font_size", 13)
	_kills_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.55))
	v.add_child(_kills_label)


func _item_icon(id: String) -> Texture2D:
	if not Pickup.ICON_INDEX.has(id) or not ResourceLoader.exists(ITEMS_PATH):
		return null
	var idx: int = Pickup.ICON_INDEX[id]
	var at := AtlasTexture.new()
	at.atlas = load(ITEMS_PATH) as Texture2D
	at.region = Rect2((idx & 7) * CELL, (idx >> 3) * CELL, CELL, CELL)
	return at


func _set_tab(i: int) -> void:
	_tab = i
	_items_root.visible = i == 0
	_stats_root.visible = i == 1
	_tab_items_btn.disabled = i == 0
	_tab_stats_btn.disabled = i == 1


func _process(_delta: float) -> void:
	if WeaponWheel.blocks_menu():
		return  # пока открыто колесо оружия (держат E), I и Esc не действуют
	if Input.is_action_just_pressed("inventory"):
		_set_open(not _opened)
	elif _opened and Input.is_action_just_pressed("menu"):
		_set_open(false)
	if _opened:
		_refresh()  # игра не на паузе — рюкзак/оружие могут поменяться прямо сейчас


func _set_open(v: bool) -> void:
	_opened = v
	visible = v
	_hide_tip()
	if v:
		_refresh()


func _active_hero() -> Player:
	for p in get_tree().get_nodes_in_group("players"):
		if p.active:
			return p
	return null


func _refresh() -> void:
	var hero := _active_hero()
	var owned := {}
	var total_steps := 0
	var total_kills := 0
	for p in get_tree().get_nodes_in_group("players"):
		total_steps += int(p.steps)
		var k = p.get("kills")
		if k != null:
			total_kills += int(k)
		for id in p.inventory:
			owned[id] = true
		for wid in p.weapon_counts:
			owned["w:" + str(wid)] = true  # все поднятые стволы видны в рюкзаке (со счётчиком ×N и подсказкой)

	_steps_label.text = "Шагов пройдено: %d" % total_steps
	_kills_label.text = "Убито врагов: %d" % total_kills

	if hero != null:
		_name_label.text = LABELS.get(hero.hero, "?")
		_name_label.add_theme_color_override("font_color", THEME.get(hero.hero, Color.WHITE))
		var outfit: String = hero._rig.outfit if hero._rig != null else ""
		if hero.appearance_for_preview() != _last_appearance:
			_last_appearance = hero.appearance_for_preview()
			_preview.set_appearance(_last_appearance)
		if outfit != _last_outfit:
			_last_outfit = outfit
			_preview.set_outfit(outfit)
		if hero.weapon != _last_weapon:
			_last_weapon = hero.weapon
			_preview.equip_weapon(hero.weapon)

	var owned_ids: Array = owned.keys()
	owned_ids.sort()
	var sig: Array = owned_ids.duplicate()
	for p in get_tree().get_nodes_in_group("players"):
		sig.append(str(p.mags) + str(p.partial_mags) + str(p.weapon_counts))  # сменилось число магазинов/стволов — пересборка сетки
	if sig == _last_owned:
		return  # рюкзак не менялся — сетку не трогаем (не дёргаем кнопки под курсором)
	_last_owned = sig
	_hide_tip()
	_empty_label.visible = owned_ids.is_empty()
	for c in _grid.get_children():
		c.queue_free()
	for id in owned_ids:
		var cell := VBoxContainer.new()
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		var btn := TextureButton.new()
		btn.custom_minimum_size = Vector2(26, 26)
		btn.ignore_texture_size = true
		btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		var is_weapon: bool = id.begins_with("w:")
		var display_name: String = ITEM_NAMES.get(id, id)
		if is_weapon:
			display_name = String(WeaponData.get_data(id.substr(2)).get("name", id.substr(2)))
			if _weapon_total(id.substr(2)) > 1:
				display_name += " ×%d" % _weapon_total(id.substr(2))
			btn.texture_normal = _weapon_icon(id.substr(2))
		else:
			btn.texture_normal = Pickup.magazine_icon() if id.begins_with("mag_") else _item_icon(id)
		if id.begins_with("mag_"):
			display_name = "%s ×%d" % [WeaponData.mag_name(id.substr(4)), _mag_total(id.substr(4))]
		if not is_weapon:
			btn.pressed.connect(_on_drop.bind(id, display_name))  # клик выбрасывает предмет (оружие не выбрасывается)
		btn.mouse_entered.connect(_show_tip.bind(btn, id))
		btn.mouse_exited.connect(_hide_tip)
		cell.add_child(btn)
		var lab := Label.new()
		lab.text = display_name
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.add_theme_font_size_override("font_size", 6)
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD
		lab.custom_minimum_size = Vector2(50, 0)
		cell.add_child(lab)
		_grid.add_child(cell)


func _weapon_icon(wid: String) -> Texture2D:
	var path := "res://assets/sprites/weapons/" + wid + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _weapon_total(wid: String) -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group("players"):
		n += int(p.weapon_counts.get(wid, 0))
	return n


func _mag_total(cal: String) -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group("players"):
		n += int(p.mag_count(cal))
	return n


func _tip_text(id: String) -> String:
	if id.begins_with("w:"):
		var wid := id.substr(2)
		var line := ""
		var hero := _active_hero()
		if hero != null and hero.weapon == wid:
			line = "[color=#ffd27a]В стволе:[/color] %d%s   [color=#ffd27a]Магазинов:[/color] %d   [color=#ffd27a]Стволов:[/color] %d" % [hero.ammo, "+1" if hero.chambered else "", _mag_total(String(WeaponData.get_data(wid).caliber)), _weapon_total(wid)]
		return WeaponData.tooltip(wid, line)
	if id.begins_with("mag_"):
		var cal := id.substr(4)
		var full := 0
		var parts: Array = []
		for p in get_tree().get_nodes_in_group("players"):
			full += int(p.mags.get(cal, 0))
			parts.append_array(p.partial_mags.get(cal, []))
		var detail := "Полных: %d" % full
		if not parts.is_empty():
			parts.sort()
			parts.reverse()
			detail += "   Неполных: %d (%s патр.)" % [parts.size(), ", ".join(parts.map(func(r): return str(r)))]
		return "[b][color=#ffd27a]%s[/color][/b]\n[color=#8fa8c0]Боеприпасы · %s[/color]\n\nЗапасные магазины. Перезарядка — клавиша Q (сначала полные, старый магазин с остатком возвращается в запас).\n%s" % [WeaponData.mag_name(cal), cal, detail]
	return ""


func _show_tip(btn: Control, id: String) -> void:
	var text := _tip_text(id)
	if text == "":
		return
	if _tip == null:
		_tip = PanelContainer.new()
		_tip.add_theme_stylebox_override("panel", _panel_style())
		_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip_label = RichTextLabel.new()
		_tip_label.bbcode_enabled = true
		_tip_label.fit_content = true
		_tip_label.scroll_active = false
		_tip_label.custom_minimum_size = Vector2(170, 0)
		_tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip_label.add_theme_font_size_override("normal_font_size", 7)
		_tip_label.add_theme_font_size_override("bold_font_size", 8)
		_tip.add_child(_tip_label)
		add_child(_tip)
	_tip_label.text = text
	_tip.size = Vector2.ZERO
	_tip.modulate.a = 0.0  # размер считается на следующем кадре — пока невидима
	_tip.visible = true
	var r := btn.get_global_rect()
	await get_tree().process_frame
	if _tip == null or not _tip.visible:
		return
	var pos := Vector2(r.end.x + 4.0, r.position.y - 8.0)
	if pos.x + _tip.size.x > 476.0:
		pos.x = r.position.x - _tip.size.x - 4.0
	pos.y = clampf(pos.y, 4.0, 266.0 - _tip.size.y)
	_tip.position = pos
	_tip.modulate.a = 1.0


func _hide_tip() -> void:
	if _tip != null:
		_tip.visible = false


func _on_drop(id: String, display_name: String) -> void:
	var owner_p: Player = null
	for p in get_tree().get_nodes_in_group("players"):
		if p.inventory.has(id):
			owner_p = p
			break
	if owner_p == null:
		return
	if id.begins_with("mag_"):  # магазин: выбрасывается один ПОЛНЫЙ (неполные остаются в запасе)
		var cal := id.substr(4)
		if int(owner_p.mags.get(cal, 0)) <= 0:
			get_tree().call_group("hud", "show_message", "Неполный магазин выбросить нельзя", Color(1.0, 0.6, 0.4))
			return
		owner_p.mags[cal] = maxi(int(owner_p.mags.get(cal, 0)) - 1, 0)
		display_name = WeaponData.mag_name(cal)
		if owner_p.mag_count(cal) <= 0:
			owner_p.inventory.erase(id)
	else:
		owner_p.inventory.erase(id)
	var hero := _active_hero()
	var drop_pos: Vector2 = hero.global_position if hero != null else owner_p.global_position
	drop_pos += Vector2(14.0 * (hero.facing if hero != null else 1.0), 0.0)
	get_tree().current_scene.add_child(Pickup.create(drop_pos, id, display_name))
	get_tree().call_group("hud", "show_message", "Выброшено: " + display_name)
	_last_owned.clear()  # форсируем пересборку сетки на следующем _refresh
	_refresh()
