extends Node
# Сквозная проверка колеса оружия на настоящей сцене main.tscn с настоящими событиями ввода.
# Запуск:  godot --headless --path . res://tests/weapon_wheel_test.tscn
# Тестовые стволы добавляются в каталог только на время прогона — в игре их нет.

var fails := 0
var total := 0
var boy: Player
var girl: Player
var wheel: WeaponWheel
var settings: SettingsMenu
var switcher: HeroSwitch
var fired: Array = []  # урон каждой созданной пули (пуля может сразу врезаться и исчезнуть)


func check(ok: bool, what: String) -> void:
	total += 1
	if not ok:
		fails += 1
	print(("  ok   " if ok else "  FAIL ") + what)


func frames(n: int = 3) -> void:
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame


func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
	await get_tree().process_frame  # таймер срабатывает после _process — выравниваемся на начало кадра


func _send(ev: InputEvent) -> void:
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	_send(e)


func tap(code: Key) -> void:
	key(code, true)
	await frames(2)
	key(code, false)
	await frames(2)


func hold_e() -> void:
	key(KEY_E, true)
	await frames(2)


func release_e() -> void:
	key(KEY_E, false)
	await frames(2)


func mouse(button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	_send(e)


func click(button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	mouse(button, true)
	await frames(2)
	mouse(button, false)
	await frames(2)


func steer(relative: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = relative
	get_viewport().push_input(e, true)
	await frames(1)


# повести «стик» движениями мыши в сторону доли i
func aim_category(i: int) -> void:
	var target := Vector2.from_angle(-PI / 2.0 + TAU / 8.0 * i) * 36.0
	await steer(target - wheel._aim)


func _find(n: Node, type: Variant) -> Node:
	if is_instance_of(n, type):
		return n
	for c in n.get_children():
		var r := _find(c, type)
		if r != null:
			return r
	return null


func go_to_pickup(hero: Player) -> WeaponPickup:
	var best: WeaponPickup = null
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is WeaponPickup and (best == null or n.global_position.distance_to(hero.global_position) < best.global_position.distance_to(hero.global_position)):
			best = n
	hero.global_position = Vector2(best.global_position.x, 256)
	hero.velocity = Vector2.ZERO
	await frames(8)
	return best


func _ready() -> void:
	seed(12345)
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is Bullet:
			fired.append(n.damage))
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await frames(10)
	for p in get_tree().get_nodes_in_group("players"):
		if p.hero == "boy":
			boy = p
		else:
			girl = p
	wheel = _find(main, WeaponWheel)
	settings = _find(main, SettingsMenu)
	switcher = _find(main, HeroSwitch)
	# убираем тестового врага, чтобы он не мешал
	for e in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()

	print("— открытие и пустые ячейки")
	await hold_e()
	await frames(5)
	check(wheel.is_open(), "пока E зажата, колесо открыто")
	check(wheel._cats.size() == 8 and wheel._cats[0].kind == "Пистолет", "8 равных долей, первая — пистолеты")
	check(range(8).all(func(i): return wheel.owned_in(i).is_empty()), "все 8 ячеек пустые")
	check(wheel.selected_weapon() == "", "пустые ячейки не выбираются")
	check(not boy.actions_enabled and Engine.time_scale < 1.0, "действия выключены, время замедлено")
	await click(MOUSE_BUTTON_WHEEL_DOWN)
	check(wheel.selected_weapon() == "", "колёсико по пустой категории ничего не выбирает")
	await release_e()
	check(not wheel.is_open() and boy.actions_enabled and Engine.time_scale == 1.0, "отпустили E — закрылось")
	await tap(KEY_E)
	check(not wheel.is_open() and Engine.time_scale == 1.0, "быстрое нажатие не оставляет колесо открытым")

	print("— настоящий подбор по F")
	await go_to_pickup(boy)
	await tap(KEY_F)
	check(boy.weapon == "cyber_pistol", "ствол поднят и в руках")
	boy.add_item("mag_9mm")
	boy.add_item("mag_9mm")
	await hold_e()
	check(wheel.owned_in(0) == ["cyber_pistol"], "ствол появился в ячейке")
	var info := wheel.info_lines("cyber_pistol")
	check(info[0] == "В магазине: %d / 17" % boy.ammo, "патроны настоящие: " + str(info[0]))
	check(info.has("Запасные магазины: %d" % boy.mag_count("9mm")), "запасные магазины настоящие: %d" % boy.mag_count("9mm"))
	check(wheel.icon_for("cyber_pistol") != null, "картинка пистолета загружена")
	boy.add_item("mag_9mm")
	check(wheel.info_lines("cyber_pistol").has("Запасные магазины: %d" % boy.mag_count("9mm")), "счётчик обновляется при открытом меню")

	print("— ЛКМ и Esc не нужны")
	var before := boy.ammo + int(boy.chambered)
	mouse(MOUSE_BUTTON_LEFT, true)
	await frames(4)
	check(wheel.is_open() and fired.is_empty(), "ЛКМ при зажатой E ничего не делает и не стреляет")
	await release_e()
	await wait(0.4)
	check(not wheel.is_open() and boy.ammo + int(boy.chambered) == before, "удержанная ЛКМ не стреляет после закрытия")
	mouse(MOUSE_BUTTON_LEFT, false)
	await frames(3)
	mouse(MOUSE_BUTTON_LEFT, true)
	await frames(4)
	mouse(MOUSE_BUTTON_LEFT, false)
	await frames(2)
	check(boy.ammo + int(boy.chambered) < before, "обычная стрельба после закрытия работает")
	await hold_e()
	await tap(KEY_ESCAPE)
	check(wheel.is_open() and not settings.visible and not get_tree().paused, "Esc при зажатой E игнорируется")
	await release_e()
	await tap(KEY_ESCAPE)
	check(settings.visible, "Esc без колеса открывает настройки как раньше")
	await hold_e()
	check(not wheel.is_open(), "в настройках колесо не открывается")
	await release_e()
	await tap(KEY_ESCAPE)
	check(not settings.visible, "настройки закрыты")

	print("— другие меню")
	await tap(KEY_I)
	await hold_e()
	check(not wheel.is_open(), "поверх инвентаря колесо не открывается")
	await release_e()
	await tap(KEY_I)
	await hold_e()
	await tap(KEY_I)
	check(wheel.is_open() and not _find(main, InventoryScreen).visible, "I не открывает инвентарь поверх колеса")
	await tap(KEY_TAB)
	check(wheel.is_open() and not switcher.is_busy(), "Tab при открытом колесе игнорируется")
	await release_e()
	key(KEY_TAB, true)
	await frames(2)
	await hold_e()
	check(not wheel.is_open(), "пока открыт выбор героя, E игнорируется")
	await release_e()
	key(KEY_TAB, false)
	await wait(1.8)
	check(girl.active, "переключение героев работает")
	await hold_e()
	check(wheel.owned_in(0).is_empty(), "у девушки свой арсенал (пусто)")
	await release_e()
	await tap(KEY_TAB)
	await wait(1.8)
	check(boy.active and boy.weapon == "cyber_pistol", "вернулись к парню, ствол на месте")

	print("— несколько стволов и категорий (тестовый каталог)")
	var base: Dictionary = WeaponData.DATA["cyber_pistol"]
	var t2 := base.duplicate(true)
	t2.merge({"name": "TEST Второй пистолет", "mag_size": 12, "min_ammo": 12, "chamber_chance": 0.0, "damage": [40, 40], "special": {}}, true)
	var t3 := t2.duplicate(true)
	t3.merge({"name": "TEST Дробовик без PNG", "kind": "Дробовик", "caliber": "12g", "mag_size": 6, "min_ammo": 6}, true)
	WeaponData.DATA["test_p2"] = t2
	WeaponData.DATA["test_sg"] = t3
	var old_ammo := boy.ammo
	var old_chambered := boy.chambered
	boy.equip_weapon("test_p2", t2.name)
	check(boy.ammo == 12, "новый ствол получил свои патроны")
	check(int(boy.weapon_ammo("cyber_pistol").ammo) == old_ammo and boy.weapon_ammo("cyber_pistol").chambered == old_chambered, "патроны прежнего ствола сохранены")
	boy.equip_weapon("test_sg", t3.name)
	await hold_e()
	check(wheel._cats.size() == 8 and wheel.owned_in(3) == ["test_sg"], "дробовик лёг в свою долю")
	check(wheel.selected_category() == 3, "открывается на категории оружия в руках")
	check(wheel.icon_for("test_sg") == null, "нет PNG — запасной значок, без ошибки")
	# полный оборот мышью мелкими движениями, начиная с верха
	await aim_category(0)
	var seen: Array = [wheel.selected_category()]
	var prev := Vector2.UP * 36.0
	for j in range(1, 65):
		var next := Vector2.UP.rotated(TAU * j / 64.0) * 36.0
		await steer(next - prev)
		prev = next
		if seen[-1] != wheel.selected_category():
			seen.append(wheel.selected_category())
	check(seen == [0, 1, 2, 3, 4, 5, 6, 7, 0], "ведём мышью по кругу — доли переключаются по очереди: " + str(seen))
	await aim_category(3)
	await wait(0.3)
	check(wheel._zoom[3] == 1.0 and wheel._zoom[0] == 0.0, "выбранный ствол увеличен, остальные нет")
	await aim_category(0)
	await steer(-wheel._aim + Vector2(2, 2))
	check(wheel.selected_category() == 0, "мёртвая зона в центре не меняет долю")
	var first := wheel.selected_weapon()
	await click(MOUSE_BUTTON_WHEEL_DOWN)
	var second := wheel.selected_weapon()
	check(first != second and wheel.selected_category() == 0, "колёсико вниз меняет ствол, не категорию")
	await click(MOUSE_BUTTON_WHEEL_DOWN)
	check(wheel.selected_weapon() == first, "по кругу только имеющиеся (пустые ячейки пропускаются)")
	await click(MOUSE_BUTTON_WHEEL_UP)
	check(wheel.selected_weapon() == second, "колёсико вверх — в обратную сторону")
	check(boy.weapon == "test_sg", "пока E зажата, оружие в руках не меняется")
	await aim_category(5)
	await release_e()
	check(boy.weapon == "test_sg", "отпустили E на пустой доле — оружие не меняется")

	await hold_e()
	await aim_category(0)
	while wheel.selected_weapon() != "cyber_pistol":
		await click(MOUSE_BUTTON_WHEEL_DOWN)
	await release_e()
	check(not wheel.is_open() and boy.weapon == "cyber_pistol" and boy.ammo == old_ammo and boy.chambered == old_chambered, "отпустили E — выбранный ствол в руках, с его патронами")
	await wait(0.4)
	boy.select_weapon("test_p2")
	await wait(0.4)
	fired.clear()
	mouse(MOUSE_BUTTON_LEFT, true)
	await frames(2)
	mouse(MOUSE_BUTTON_LEFT, false)
	check(boy.ammo == 11 and fired == [40.0], "стреляет именно выбранный ствол (урон 40)")
	check(int(boy.weapon_ammo("test_sg").ammo) == 6, "патроны убранного дробовика не тронуты")

	print("— перезарядка и повторный подбор")
	var mags := boy.mag_count("9mm")
	await wait(0.3)
	await tap(KEY_Q)
	check(boy.is_reloading(), "Q запускает перезарядку")
	boy.select_weapon("test_sg")
	check(not boy.is_reloading() and boy.mag_count("9mm") == mags, "смена ствола прерывает перезарядку без траты магазина")
	boy.select_weapon("test_p2")
	await tap(KEY_Q)
	await wait(1.6)
	check(boy.ammo == 17 or boy.ammo == 12, "перезарядка завершилась: %d" % boy.ammo)
	boy.select_weapon("test_sg")
	var total_before := int(boy.weapon_ammo("cyber_pistol").ammo)
	var mags_before := boy.mag_count("9mm")
	boy.equip_weapon("cyber_pistol", "GK-17")
	check(boy.ammo >= total_before and boy.mag_count("9mm") >= mags_before, "подбор уже имеющегося (убранного) ствола не теряет патроны")
	check(int(boy.weapon_counts["cyber_pistol"]) == 2 and boy.weapon_counts.size() == 3, "дубликат — счётчик ×2, не новая ячейка")

	WeaponData.DATA.erase("test_p2")
	WeaponData.DATA.erase("test_sg")
	print("\nИТОГ: %d проверок, ошибок: %d" % [total, fails])
	Engine.time_scale = 1.0
	get_tree().quit(1 if fails > 0 else 0)
