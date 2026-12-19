extends Node2D
# Тестовая комната, собирается кодом. Тайлы 32x32 из assets/sprites/lab_tiles.png
# (8 колонок x 4 строки, индекс = строка*8 + колонка). Если файла нет, рисуются цветные заглушки.
# Мир: x 0..1600, y 0..288, пол сверху на y=256.

const T := 32
const WORLD_W := 1600
const WORLD_H := 288
const FLOOR_Y := 256
const TILES_PATH := "res://assets/sprites/lab_tiles.png"
const SOLID_TILE := 5
const BG_TILES := [15, 16, 17]

# Комната за первой дверью (лежит в том же мире ниже карты, камера её не видит снаружи)
const WORLD_RECT := Rect2(0, 0, WORLD_W, WORLD_H)
const ROOM_RECT := Rect2(0, 400, 480, 288)
const ROOM_FLOOR_Y := 656
const ROOM_DOOR_X := 60

var _tiles: Texture2D
var _solids: Array[Rect2] = []
var _bg_rects: Array[Rect2] = []


func _ready() -> void:
	if ResourceLoader.exists(TILES_PATH):
		_tiles = load(TILES_PATH) as Texture2D

	_box(Rect2(0, FLOOR_Y, WORLD_W, T))        # пол
	_box(Rect2(-T, 0, T, WORLD_H))             # левая стена
	_box(Rect2(WORLD_W, 0, T, WORLD_H))        # правая стена
	_box(Rect2(448, 160, 320, T))              # платформа (на неё лезть по лестнице)
	_box(Rect2(896, 224, 64, T))               # ступень 1
	_box(Rect2(960, 192, 64, 64))              # ступень 2

	add_child(Ladder.create(Vector2(432, FLOOR_Y), 112))

	# Двери: обычная (сама открывается), с ключ-картой, две красные (каждая — своим компьютером)
	add_child(Door.plain(Vector2(1100, FLOOR_Y)).leads_to(Vector2(ROOM_DOOR_X + 32, ROOM_FLOOR_Y), ROOM_RECT))
	add_child(Door.keycard(Vector2(1250, FLOOR_Y)))
	add_child(Door.computer(Vector2(1400, FLOOR_Y), "red_1"))
	add_child(Door.computer(Vector2(1500, FLOOR_Y), "red_2"))

	# Компьютеры: id должен совпадать с id двери
	add_child(Terminal.create(Vector2(300, FLOOR_Y), "red_1"))
	add_child(Terminal.create(Vector2(1190, FLOOR_Y), "red_2"))

	# Ключ-карта на платформе
	add_child(Pickup.create(Vector2(720, 160), "keycard", "Ключ-карта"))

	# Ещё предметы по миру (чтобы было что показать в инвентаре)
	add_child(Pickup.create(Vector2(500, FLOOR_Y), "battery", "Батарея"))
	add_child(Pickup.create(Vector2(1000, FLOOR_Y), "ammo", "Патроны"))
	add_child(Pickup.create(Vector2(1300, FLOOR_Y), "grenade", "Граната"))
	add_child(Pickup.create(Vector2(1350, FLOOR_Y), "chip", "Чип"))
	add_child(Pickup.create(Vector2(1450, FLOOR_Y), "document", "Документ"))
	add_child(Pickup.create(Vector2(50, FLOOR_Y), "sneakers", "Кроссовки"))
	add_child(Pickup.create(Vector2(600, 160), "flashlight", "Фонарик"))

	# Оружие на полу (три пистолета: у старта, у девушки на платформе, в комнате)
	add_child(WeaponPickup.create(Vector2(300, FLOOR_Y), "cyber_pistol", "Нейробластер «Vector»"))
	add_child(WeaponPickup.create(Vector2(600, 160), "cyber_pistol", "Нейробластер «Vector»"))

	add_child(Hud.new())
	add_child(Crosshair.new())
	add_child(SettingsMenu.new())  # настройки по ESC (первая: субтитр / облачко)
	add_child(InventoryScreen.new())  # инвентарь по I
	_build_room()

	# Два героя в РАЗНЫХ местах мира (как в GTA): переключение по Tab — hero_switch.gd
	var boy := Player.new()
	boy.hero = "boy"
	boy.position = Vector2(96, FLOOR_Y)
	add_child(boy)
	var girl := Player.new()
	girl.hero = "girl"
	girl.position = Vector2(720, 160)  # на платформе
	add_child(girl)

	boy.zone_limits = WORLD_RECT
	girl.zone_limits = WORLD_RECT
	var switch := HeroSwitch.new()
	switch.setup([boy, girl])
	add_child(switch)
	get_tree().call_group("hud", "show_message", "Tab — переключить героя (удерживай — выбор) · ESC — настройки")


func _build_room() -> void:
	_bg_rects.append(WORLD_RECT)
	_bg_rects.append(ROOM_RECT)
	_box(Rect2(0, ROOM_FLOOR_Y, ROOM_RECT.size.x, T))                      # пол
	_box(Rect2(-T, ROOM_RECT.position.y, T, ROOM_RECT.size.y))             # левая стена
	_box(Rect2(ROOM_RECT.size.x, ROOM_RECT.position.y, T, ROOM_RECT.size.y))  # правая стена
	# Дверь обратно в мир (перед первой дверью: x 1100 + половина ширины)
	add_child(Door.plain(Vector2(ROOM_DOOR_X, ROOM_FLOOR_Y)).leads_to(Vector2(1132, FLOOR_Y), WORLD_RECT))
	# Что-то внутри комнаты
	add_child(Pickup.create(Vector2(300, ROOM_FLOOR_Y), "medkit", "Аптечка"))
	add_child(Pickup.create(Vector2(150, ROOM_FLOOR_Y), "labcoat", "Халат"))
	add_child(Pickup.create(Vector2(200, ROOM_FLOOR_Y), "folder", "Папка"))
	add_child(Pickup.create(Vector2(350, ROOM_FLOOR_Y), "syringe", "Шприц"))
	add_child(Pickup.create(Vector2(420, ROOM_FLOOR_Y), "key", "Ключ"))
	add_child(WeaponPickup.create(Vector2(400, ROOM_FLOOR_Y), "cyber_pistol", "Нейробластер «Vector»"))


func _box(r: Rect2) -> void:
	_solids.append(r)
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = r.position + r.size / 2.0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	body.add_child(shape)
	add_child(body)


func _draw() -> void:
	if _tiles == null:
		for br in _bg_rects:
			draw_rect(br, Color(0.1, 0.1, 0.18))
		for r in _solids:
			draw_rect(r, Color(0.25, 0.25, 0.4))
		return
	# фон
	for br in _bg_rects:
		for cy in range(int(br.size.y) / T):
			for cx in range(int(br.size.x) / T):
				var idx: int = BG_TILES[(cx * 7 + cy * 13) % BG_TILES.size()]
				_tile(idx, br.position + Vector2(cx * T, cy * T), Color(0.65, 0.65, 0.8))
	# твёрдые блоки
	for r in _solids:
		for ty in range(int(r.size.y) / T):
			for tx in range(int(r.size.x) / T):
				_tile(SOLID_TILE, r.position + Vector2(tx * T, ty * T), Color.WHITE)


func _tile(idx: int, pos: Vector2, tint: Color) -> void:
	var src := Rect2((idx & 7) * T, (idx >> 3) * T, T, T)
	draw_texture_rect_region(_tiles, Rect2(pos, Vector2(T, T)), src, tint)
