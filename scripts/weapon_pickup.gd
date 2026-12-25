class_name WeaponPickup
extends Area2D
# Оружие на земле. Берётся по F, встаёт в руку героя (BaseCharacter.equip_weapon).
# Спрайт ищется в assets/sprites/weapons/<weapon_id>.png, если нет — рисуется заглушка.

var weapon_id := ""
var display_name := ""
var _has_sprite := false


static func create(bottom_center: Vector2, id: String, name_: String) -> WeaponPickup:
	var w := WeaponPickup.new()
	w.position = bottom_center
	w.weapon_id = id
	w.display_name = name_
	return w


var _t := 0.0      # время для плавного покачивания
var _base := Vector2.ZERO
var _glow: GradientTexture2D  # мягкое размытое сияние (радиальный градиент)


func _ready() -> void:
	_base = position
	_t = randf_range(0.0, TAU)  # разная фаза — предметы качаются не синхронно
	var wd := WeaponData.get_data(weapon_id)
	if not wd.is_empty():
		display_name = wd.name  # единое имя из каталога (GK-17 Ember Stinger)
	_glow = _make_glow(Color(0.3, 0.85, 1.0))  # сияние под цвет оружия — неоновый голубой
	texture_filter = TEXTURE_FILTER_LINEAR  # гладкая графика объектов (без «пикселей»)
	add_to_group("smooth")
	collision_layer = 8
	collision_mask = 0
	add_to_group("interactable")
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(28, 24)
	cs.shape = r
	cs.position = Vector2(0, -12)
	add_child(cs)

	var path := "res://assets/sprites/weapons/" + weapon_id + ".png"
	if ResourceLoader.exists(path):
		var s := Sprite2D.new()
		s.texture = load(path) as Texture2D
		s.centered = true
		s.position = Vector2(0, -14)
		s.scale = Vector2.ONE * 0.02  # исходник огромный (~1500px) — без этого иконка уходит за экран и не видна (НЕ СТИРАТЬ при слиянии/обновлении)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(s)
		_has_sprite = true


func _make_glow(c: Color) -> GradientTexture2D:
	# радиальный градиент — сияние ровное и размытое, без круглых краёв
	var tex := GradientTexture2D.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(c.r, c.g, c.b, 0.32), Color(c.r, c.g, c.b, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 96
	tex.height = 96
	return tex


func _process(delta: float) -> void:
	# предмет ПАРИТ над землёй и плавно качается
	_t += delta
	position = _base + Vector2(sin(_t * 1.3) * 1.5, sin(_t * 2.0) * 2.0 - 3.0)
	queue_redraw()  # подсветка пульсирует


func get_prompt(_player: Player) -> String:
	return "F — поднять: " + display_name


func interact(player: Player) -> void:
	var old: Dictionary = player.weapon_ammo(weapon_id)  # патроны именно этого ствола, а не того, что в руках
	var before: int = int(old.ammo) + (1 if old.chambered else 0)
	player.equip_weapon(weapon_id, display_name)
	var msg := "Поднято: " + display_name
	if not WeaponData.get_data(weapon_id).is_empty():
		var after: int = player.ammo + (1 if player.chambered else 0)
		msg += "  (+%d патронов, всего %d)" % [after - before if before > 0 else after, after]
	get_tree().call_group("hud", "show_message", msg)
	queue_free()


func _draw() -> void:
	# мягкое сияние в цвет оружия — ТОЛЬКО на лёгкой сложности (настройка «Сложность»)
	if Settings.glow_items() and _glow != null:
		draw_texture_rect(_glow, Rect2(-20, -30, 40, 40), false, Color(1, 1, 1, 0.75 + 0.25 * sin(_t * 2.0)))
	if _has_sprite:
		return
	draw_rect(Rect2(-10, -14, 18, 5), Color(0.15, 0.15, 0.2))
	draw_rect(Rect2(-10, -9, 6, 8), Color(0.15, 0.15, 0.2))
	draw_rect(Rect2(4, -13, 3, 3), Color(0.2, 0.9, 1.0))
