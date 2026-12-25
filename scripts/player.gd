class_name Player
extends CharacterBody2D
# Герой. Ноги = точка (0,0). Узел закреплён за героем (boy ИЛИ girl).
# Герои рисуются костной системой (BaseCharacter): boy -> appearance "male", girl -> "female".
# Переключение между героями (в РАЗНЫХ местах мира) — hero_switch.gd (Tab).
# Способности героев добавлять сюда.

const SPEED := 120.0
const JUMP_VELOCITY := -350.0
const CLIMB_SPEED := 70.0
const GRAVITY := 900.0
const HERO_APPEARANCE := {"boy": "male", "girl": "female"}
const RIG_SCENE := "res://scenes/BaseCharacter.tscn"

# Здоровье и сила — у каждого героя свои (показывается StatusPanel для активного). Сила восстанавливается сама.
# Тратить: spend_power(число) -> bool (false = не хватило). Урон: take_damage(число). Правила трат автор ещё не решил.
const MAX_HP := 100.0
const MAX_POWER := 100.0
const POWER_REGEN := 15.0
const POWER_REGEN_DELAY := 0.8
var hp := MAX_HP
var power := MAX_POWER
var _power_wait := 0.0

const COL_BOY := Color(0.45, 0.7, 1.0)   # имя и реплики парня — голубые
const COL_GIRL := Color(1.0, 0.55, 0.75)  # имя и реплики девушки — розовые

# ---------- РЕПЛИКИ ПРИ ПОПАДАНИИ (ОТРЕДАКТИРОВАНЫ И УТВЕРЖДЕНО АВТОРОМ) ----------
# Жёстко и вульгарно (авторская редакция). Форматы: A = возмущение → ответ;
# B = возмущение → ответ → ответ; C = просто возмущение.
# Первая реплика — возмущение попавшего, дальше — ответы второго героя (по очереди).
const BARKS_ON_BOY := [
	["Блять, ты куда стреляешь?! :angry:", "Нехер жопой перед дулом вертеть, герой! :smirk:"],
	["Ну капец, следи за огнём! :huff:", "Слежу — ты просто часто попадаешься! :wink:"],
	["Чёрт возьми, аккуратнее! :angry:", "А ты не прыгай перед стволом! :eyeroll:"],
	["Ты охренела, а?! :shocked:", "Остынь — с тобой всё в порядке! :calm:"],
	["Ё-моё, ты что, слепая?! :enraged:", "Не дёргайся, а то следующая точно в башку прилетит! :devil:"],
	["Какого хера ты мне в бочину палишь?! :enraged:", "Промахнулась — бывает, не ной! :unamused:"],
	["Бля, ты меня за мишень держишь?! :angry:", "Держу — и пока промахиваюсь! :smirk:", 'Так и запишем: "пока"! :suspicious:'],
	["Пиздец, осторожнее! :scared:", "Не ссы, царапина! :laugh:", "Себе так поцарапай, снайперша хрено́ва! :enraged:"],
	["Блядь, глаза разуй, куда целишься?! :enraged:", "Туда, куда надо! :calm:", "Так это не в меня, а! :huff:"],
	["Зараза, чуть не задела! :shocked:", "Чуть — не считается! :smirk:", "Считается, когда в меня! :angry:"],
	["Капец, ты с ума сошла?! :scared:", "Спокойно, я всё контролирую! :cool:", "Вот это и пугает! :worried:"],
	["Чёрт, ты стреляешь как в пьяном тире! :laugh:", "Зато весело! :party:", "Тебе — может! :eyeroll:"],
	["Ну бля, следи куда стреляешь! :huff:"],
	["Чёрт побери, осторожнее! :angry:"],
	["Ё-моё, ты чего?! :shocked:"],
	["Капец, аккуратнее, а! :huff:"],
]
const BARKS_ON_GIRL := [
	["Эй, поосторожнее, а?! :angry:", "Нехер перед дулом крутиться! :smirk:"],
	["Блять, ты куда шмаляешь, урод?! :enraged:", "Зацепил чутка — не развалишься! :grin:"],
	["Ну пиздец, глаза разуй! :enraged:", "Разул — просто твоя задница везде! :tongue:"],
	["Ты ослеп, мудила?! :angry:", "Не ослеп — нехер дёргаться как припадочная! :eyeroll:"],
	["Осторожнее, сука, больно же! :hurt:", "Терпи, боец, до свадьбы заживёт! :laugh:"],
	["Чёрт, ты меня чуть не угробил! :scared:", "Чуть — не считается! :smirk:"],
	["Ты охренел совсем?! :enraged:", "Остынь, красотка! :cool:", "Сам ты красотка! :unamused:"],
	["Пиздец, следи за стволом! :angry:", "За каким таким стволом?! А-а, ты про пушку... :smirk:", "Про пушку, тупой ты извращенец! :eyeroll:"],
	["Ну бля, аккуратнее! :huff:", "Расслабься, чисто по касательной! :calm:", "Себе по яйцам по касательной шмальни! :devil:"],
	["Капец, ты шмаляешь как слепой крот! :laugh:", "Зато кучно! :grin:", "Я тебе щас приклад кучно в задницу засуну! :enraged:"],
	["Блять, да я же тут стою! :shocked:", "Сорян, палец дёрнулся от твоей рожи! :awkward:", "Щас у меня палец на курке дёрнется, урод! :devil:"],
	["Чёрт возьми, осторожнее! :angry:", "Да не целился я в тебя! :angel:", "А вышло — в меня! :huff:"],
	["Эй, поосторожнее, а! :angry:"],
	["Ну капец, следи куда стреляешь! :huff:"],
	["Бля, аккуратнее! :hurt:"],
	["Чёрт, ты чего?! :shocked:"],
]

var hero: String = "boy"
var facing: float = 1.0
var on_ladder := false
var camera: Camera2D
var zone_limits := Rect2(0, 0, 1600, 288)  # лимиты камеры зоны героя (ставят door.gd и hero_switch.gd)
var _sensor: Area2D
var inventory: Array[String] = []
var _interact_sensor: Area2D
var _rig  # BaseCharacter или hero_girl.gd (запечённые кадры)  # костный персонаж (общий для boy/girl, меняется appearance)
var weapon: String = ""  # "" = без оружия
var weapon_name: String = ""
var _shot_count := 0
# --- патроны (правила оружия — scripts/weapon_data.gd) ---
var ammo := 0            # патроны в магазине
var chambered := false   # +1 патрон уже в стволе
var mags := {}           # калибр -> запасные магазины (вторая цифра счётчика «17/5»)
var weapon_counts := {}  # id ствола -> сколько штук поднято (в рюкзаке «ствол ×2»)
var partial_mags := {}   # калибр -> [патронов в каждом НЕПОЛНОМ запасном магазине] (остатки поднятых стволов, старые магазины)
# Патроны УБРАННЫХ стволов: id -> {"ammo", "chambered", "shots"}. У ствола в руках они лежат в ammo/chambered.
var weapon_states := {}
var _wait_shoot_release := false  # ЛКМ, нажатая в меню, не должна стрелять после его закрытия
var _fire_cd := 0.0
var _reload_left := 0.0
var _reload_total := 0.0
var active := true  # активен ли герой (им управляет игрок); переключает hero_switch.gd
var actions_enabled := true  # кнопки действий (выстрел/удар/F/R): выкл., пока открыто «колесо»
var teleport_cooldown := 0.0  # пауза между проходами в двери (защита от «пинг-понга»)
var _bark_cooldown := 0.0  # пауза между репликами при попадании в героя
var _home := Vector2.ZERO  # «дом» для ИИ неактивного героя (отсюда не уходит далеко)
var _ai_timer := 0.0
var _ai_dir := 0.0
var _ai_speed := 0.5
var _ai_jump := false
const MUZZLE_OFFSET := Vector2(14.0, -40.0)

static var kills: int = 0
var steps: int = 0
var _step_accum := 0.0


func _ready() -> void:
	add_to_group("players")
	collision_layer = 2
	collision_mask = 1 | 32  # мир + враги

	var body_shape := CollisionShape2D.new()
	var body_rect := RectangleShape2D.new()
	body_rect.size = Vector2(14, 60)
	body_shape.shape = body_rect
	body_shape.position = Vector2(0, -30)
	add_child(body_shape)

	# Датчик лестниц (слой 4)
	_sensor = Area2D.new()
	_sensor.collision_layer = 0
	_sensor.collision_mask = 4
	var sensor_shape := CollisionShape2D.new()
	var sensor_rect := RectangleShape2D.new()
	sensor_rect.size = Vector2(10, 40)
	sensor_shape.shape = sensor_rect
	sensor_shape.position = Vector2(0, -30)
	_sensor.add_child(sensor_shape)
	add_child(_sensor)

	# Датчик предметов и дверей (слой 8)
	_interact_sensor = Area2D.new()
	_interact_sensor.collision_layer = 0
	_interact_sensor.collision_mask = 8
	var interact_shape := CollisionShape2D.new()
	var interact_rect := RectangleShape2D.new()
	interact_rect.size = Vector2(30, 40)
	interact_shape.shape = interact_rect
	interact_shape.position = Vector2(0, -30)
	_interact_sensor.add_child(interact_shape)
	add_child(_interact_sensor)

	if ResourceLoader.exists("res://assets/sprites/%s_base.png" % hero):
		_rig = load("res://scripts/hero_girl.gd").new()  # запечённые кадры (boy_base / girl_base + костюм tactical): idle/run/jump/attack_punch/pickup
		_rig.hero = hero
	else:  # запасной вариант: костной BaseCharacter
		_rig = (load(RIG_SCENE) as PackedScene).instantiate()
		_rig.is_player = false
		_rig.visual_only = true
		_rig.appearance = HERO_APPEARANCE[hero]
	add_child(_rig)

	# камера общая для обоих героев: создаётся в hero_switch.gd и вешается сюда снаружи

func set_active(v: bool) -> void:
	active = v
	if not v:
		velocity.x = 0.0
		_home = global_position
		_ai_timer = randf_range(1.0, 2.5)
		_ai_dir = 0.0
		if _rig != null:
			_rig.show_state(facing, &"idle")


func set_actions_enabled(v: bool) -> void:
	actions_enabled = v
	if v and Input.is_action_pressed("shoot"):
		_wait_shoot_release = true


func set_home(pos: Vector2) -> void:
	_home = pos  # ИИ гуляет вокруг нового места (после телепорта в двери)


func _ai_act(delta: float) -> float:
	# Неактивный герой живёт своей жизнью: гуляет, бегает, осматривается,
	# тренируется, приседает, иногда прыгает. Далеко не уходит (±140 px от «дома»).
	_ai_timer -= delta
	if _ai_timer <= 0.0:
		_ai_timer = randf_range(1.5, 4.0)
		var roll := randf()
		if roll < 0.22:
			_ai_dir = 0.0
			_rig.play(&"attack_punch")  # тренируется
		elif roll < 0.47:
			_ai_dir = 1.0 if randf() < 0.5 else -1.0
			_ai_speed = 0.5  # гуляет
		elif roll < 0.65:
			_ai_dir = 1.0 if randf() < 0.5 else -1.0
			_ai_speed = 0.9  # бежит
		elif roll < 0.8:
			_ai_dir = 0.0
			facing = -facing  # осматривается
		elif roll < 0.9:
			_ai_dir = 0.0
			_rig.play(&"pickup")  # присел рассмотреть
		else:
			_ai_dir = 0.0
			_ai_jump = true  # прыгает на месте
	if global_position.x - _home.x > 140.0:
		_ai_dir = -1.0
	elif _home.x - global_position.x > 140.0:
		_ai_dir = 1.0
	if _ai_dir != 0.0:
		facing = signf(_ai_dir)
	return _ai_dir * _ai_speed


func _physics_process(delta: float) -> void:
	_power_wait -= delta
	if _power_wait <= 0.0:
		power = minf(MAX_POWER, power + POWER_REGEN * delta)
	# тестовые клавиши (только у активного): T урон 10, Y потратить 25 силы, U вылечить 10
	if active:
		if Input.is_action_just_pressed("debug_hurt"):
			take_damage(10.0)
		if Input.is_action_just_pressed("debug_power"):
			spend_power(25.0)
		if Input.is_action_just_pressed("debug_heal"):
			heal(10.0)
	teleport_cooldown = maxf(teleport_cooldown - delta, 0.0)
	_bark_cooldown = maxf(_bark_cooldown - delta, 0.0)
	_weapon_tick(delta)
	if active and actions_enabled and Input.is_action_just_pressed("costume"):
		_rig.toggle_outfit()
	if active and actions_enabled and Input.is_action_just_pressed("costume_cycle"):
		if _rig.has_method("cycle_outfit"):
			_rig.cycle_outfit()
		else:
			_rig.toggle_outfit()
	if active and actions_enabled and Input.is_action_just_pressed("attack") and is_on_floor():
		_rig.play(&"attack_punch")
	if _wait_shoot_release and not Input.is_action_pressed("shoot"):
		_wait_shoot_release = false
	if active and actions_enabled and not _wait_shoot_release and weapon != "" and Input.is_action_pressed("shoot"):  # зажатая кнопка = очередь, темп задаёт пауза оружия
		_shoot()

	var dir := 0.0
	var up := 0.0
	if active:
		var target: Node = null
		for a in _interact_sensor.get_overlapping_areas():
			if a.is_in_group("interactable") and a.call("get_prompt", self) != "":
				target = a
				break
		var prompt := ""
		if target != null:
			prompt = target.call("get_prompt", self)
			if actions_enabled and Input.is_action_just_pressed("interact"):
				target.call("interact", self)  # анимацию подбора убрал — мигала персонаж
		get_tree().call_group("hud", "set_prompt", prompt)
		dir = Input.get_axis("move_left", "move_right")
		up = Input.get_axis("move_down", "move_up")
	else:
		dir = _ai_act(delta)

	var near_ladder := false
	for a in _sensor.get_overlapping_areas():
		if a.is_in_group("ladder"):
			near_ladder = true
	if near_ladder and up != 0.0:
		on_ladder = true
	if not near_ladder:
		on_ladder = false

	if on_ladder:
		velocity.x = dir * SPEED * 0.5
		velocity.y = -up * CLIMB_SPEED
		if active and Input.is_action_just_pressed("jump"):
			on_ladder = false
			velocity.y = JUMP_VELOCITY
			velocity.x = dir * SPEED
	else:
		if not is_on_floor():
			velocity.y += GRAVITY * delta
		elif active and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
		elif not active and _ai_jump:
			_ai_jump = false
			velocity.y = JUMP_VELOCITY * 0.8  # ИИ иногда прыгает
		velocity.x = dir * SPEED

	move_and_slide()

	if is_on_floor() and absf(velocity.x) > 5.0:
		_step_accum += absf(velocity.x) * delta
		if _step_accum >= 16.0:
			steps += 1
			_step_accum -= 16.0

	if dir != 0.0 and signf(dir) != facing:
		facing = signf(dir)
	_update_anim()
	_snap_visual()


func _snap_visual() -> void:
	# спрайты прижимаем к пиксельной сетке рендера — без микро-размытия при беге.
	# С оружием отключаем: на тонком маленьком стволе прилипание дёргалось (мерцание).
	if _rig == null:
		return
	if weapon != "":
		_rig.position = Vector2.ZERO
		return
	var s := maxf(get_canvas_transform().get_scale().x, 1.0)
	_rig.position = (global_position * s).round() / s - global_position


func _update_anim() -> void:
	var rig_anim: StringName = &"idle"
	if not on_ladder and not is_on_floor():
		rig_anim = &"jump"
	elif not on_ladder and absf(velocity.x) > 5.0:
		rig_anim = &"run"
	_rig.show_state(facing, rig_anim)


func friendly_fire_hit(shooter: Node) -> void:
	# Герои ругаются при попадании (ТЕКСТЫ АВТОРА: жёстко/вульгарно, но не обидно).
	# Случайная реплика из 16: облачко над говорящим + субтитр внизу с именем.
	if _bark_cooldown > 0.0:
		return
	_bark_cooldown = 10.0  # диалог должен прозвучать целиком — не прерываем новым
	var other := shooter as Player
	if other == null or other == self:
		other = _other_hero()
	var pool: Array = BARKS_ON_GIRL if hero == "girl" else BARKS_ON_BOY
	_play_line(0, pool[randi() % pool.size()], other)


func _play_line(i: int, lines: Array, other: Player) -> void:
	# чётные реплики — возмущение попавшего, нечётные — ответ второго героя
	if i >= lines.size():
		return
	var speaker: Player = self if i % 2 == 0 else other
	var text: String = lines[i]
	var is_girl := true
	if speaker != null and is_instance_valid(speaker):
		is_girl = speaker.hero == "girl"
	var color := COL_GIRL if is_girl else COL_BOY
	var prefix := "Девушка: " if is_girl else "Парень: "
	if speaker != null and is_instance_valid(speaker):
		speaker._speak(text, prefix + text, color)
	else:
		get_tree().call_group("hud", "show_speech", prefix + text, color)
	if i + 1 < lines.size():
		# следующая реплика — только когда эту успеют прочитать (раньше текст «убегал»)
		var wait := maxf(2.2, text.length() / 22.0 + 1.8)
		get_tree().create_timer(wait, false).timeout.connect(_play_line.bind(i + 1, lines, other))  # false = таймер вместе с паузой


func _speak(bubble_text: String, sub_text: String, color: Color) -> void:
	# режим задаёт настройка «Реплики героев» (ESC): субтитр внизу или облачко над героем.
	# если говорящий за краем экрана — всегда субтитр (иначе ответа не видно)
	if Settings.speech_bubbles and _on_screen():
		SpeechBubble.say(self, bubble_text, color)
	else:
		get_tree().call_group("hud", "show_speech", sub_text, color)


func _on_screen() -> bool:
	var cam := camera
	if cam == null:
		return true
	var d: Vector2 = global_position - cam.get_screen_center_position()
	return absf(d.x) < 260.0 and absf(d.y) < 160.0


func _other_hero() -> Player:
	for p in get_tree().get_nodes_in_group("players"):
		if p != self:
			return p
	return null


func hp_ratio() -> float:
	return hp / MAX_HP


func power_ratio() -> float:
	return power / MAX_POWER


func take_damage(amount: float) -> void:
	hp = maxf(0.0, hp - amount)


func heal(amount: float) -> void:
	hp = minf(MAX_HP, hp + amount)


func spend_power(amount: float) -> bool:
	if power < amount:
		return false
	power -= amount
	_power_wait = POWER_REGEN_DELAY
	return true


func has_item(id: String) -> bool:
	return inventory.has(id)


func appearance_for_preview() -> String:
	return HERO_APPEARANCE[hero]


func equip_weapon(id: String, name_: String) -> void:
	var had_before: bool = weapon_counts.has(id)  # такой ствол уже есть (в руках или убран) — патроны складываются
	if weapon != id:
		_stash_weapon()
		_restore_weapon(id)
	weapon = id
	weapon_name = name_
	weapon_counts[id] = int(weapon_counts.get(id, 0)) + 1
	var wd := WeaponData.get_data(id)
	if not wd.is_empty():  # каждый подъём: случайные патроны (от 3 до полного) и 50/50 патрон в стволе
		var roll := WeaponData.roll_ammo(wd)
		if had_before:  # добавляется до полного магазина, остаток уходит в новый (неполный) магазин
			var extra: int = int(roll.ammo) + (1 if roll.chambered else 0)
			var fill: int = mini(extra, int(wd.mag_size) - ammo)
			ammo += fill
			_store_mag(String(wd.caliber), extra - fill)
		else:
			ammo = roll.ammo
			chambered = roll.chambered
			_shot_count = 0
		_reload_left = 0.0
		_fire_cd = 0.0
	_rig.equip_weapon(id)
	get_tree().call_group("crosshair", "show_crosshair")


# Взять в руки УЖЕ поднятый ствол (колесо оружия). Патроны каждого ствола сохраняются.
func select_weapon(id: String) -> bool:
	if not weapon_counts.has(id):
		return false
	if weapon == id:
		return true
	_stash_weapon()
	_restore_weapon(id)
	weapon = id
	weapon_name = String(WeaponData.get_data(id).get("name", id))
	_reload_left = 0.0  # перезарядка убранного ствола прерывается, магазины не тратятся
	_fire_cd = maxf(_fire_cd, 0.25)  # время достать оружие
	_rig.equip_weapon(id)
	get_tree().call_group("crosshair", "show_crosshair")
	return true


# Патроны любого своего ствола (в руках или убранного)
func weapon_ammo(id: String) -> Dictionary:
	if id == weapon:
		return {"ammo": ammo, "chambered": chambered}
	return weapon_states.get(id, {"ammo": 0, "chambered": false})


func _stash_weapon() -> void:
	if weapon != "":
		weapon_states[weapon] = {"ammo": ammo, "chambered": chambered, "shots": _shot_count}


func _restore_weapon(id: String) -> void:
	var state: Dictionary = weapon_states.get(id, {})
	ammo = int(state.get("ammo", 0))
	chambered = bool(state.get("chambered", false))
	_shot_count = int(state.get("shots", 0))
	weapon_states.erase(id)


func _shoot() -> void:
	var wd := WeaponData.get_data(weapon)
	if _fire_cd > 0.0 or _reload_left > 0.0:
		return
	var dmg: float = Bullet.DAMAGE
	var is_homing := false
	_shot_count += 1
	if wd.is_empty():  # оружие без данных: старое поведение
		is_homing = _shot_count % 5 == 0
	else:
		if ammo + (1 if chambered else 0) <= 0:
			_fire_cd = 0.3
			if mag_count(wd.caliber) > 0:
				_start_reload(wd)
			else:
				get_tree().call_group("hud", "show_message", "Нет патронов! Найди магазин " + String(wd.caliber), Color(1.0, 0.5, 0.4))
			_shot_count -= 1
			return
		if chambered:
			chambered = false
		else:
			ammo -= 1
		_fire_cd = WeaponData.rand_range_arr(wd.fire_delay)
		var sp: Dictionary = wd.get("special", {})
		is_homing = sp.get("type", "") == "homing" and _shot_count % int(sp.every) == 0
		var rng: Array = sp.damage if is_homing else wd.damage
		dmg = float(randi_range(int(rng[0]), int(rng[1])))
	var muzzle := global_position + Vector2(facing * MUZZLE_OFFSET.x, MUZZLE_OFFSET.y)
	var aim := get_global_mouse_position() - muzzle
	if aim.length() < 1.0:
		aim = Vector2(facing, 0.0)
	var b := Bullet.create(muzzle, aim.normalized(), is_homing, self, dmg)
	get_parent().add_child(b)
	if not wd.is_empty() and ammo + (1 if chambered else 0) <= 0 and mag_count(wd.caliber) > 0:
		_start_reload(wd)  # пустой магазин — автоперезарядка


# Таймеры оружия: пауза между выстрелами, перезарядка (Q)
func _weapon_tick(delta: float) -> void:
	_fire_cd = maxf(_fire_cd - delta, 0.0)
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_finish_reload()
		return
	var wd := WeaponData.get_data(weapon)
	if wd.is_empty() or not active or not actions_enabled:
		return
	if Input.is_action_just_pressed("reload") and ammo < int(wd.mag_size) and mag_count(wd.caliber) > 0:
		_start_reload(wd)


func _start_reload(wd: Dictionary) -> void:
	if _reload_left > 0.0 or mag_count(wd.caliber) <= 0:
		return
	_reload_total = WeaponData.rand_range_arr(wd.reload)
	_reload_left = _reload_total


func _finish_reload() -> void:
	var wd := WeaponData.get_data(weapon)
	if wd.is_empty():
		return
	var cal: String = wd.caliber
	if mag_count(cal) <= 0:
		return
	var rounds: int
	if int(mags.get(cal, 0)) > 0:  # сначала полные магазины, потом самый полный из неполных
		mags[cal] = int(mags[cal]) - 1
		rounds = int(wd.mag_size)
	else:
		var part: Array = partial_mags[cal]
		rounds = int(part.max())
		part.erase(rounds)
	var old := ammo  # тактическая перезарядка: старый магазин с остатком возвращается в запас
	ammo = rounds
	_store_mag(cal, old)
	if mag_count(cal) <= 0:
		inventory.erase(WeaponData.mag_id(cal))


# Всего запасных магазинов (полные + неполные) — вторая цифра счётчика
func mag_count(cal: String) -> int:
	var part: Array = partial_mags.get(cal, [])
	return int(mags.get(cal, 0)) + part.size()


# Кладёт патроны в запас: полный магазин или неполный (если патронов меньше размера)
func _store_mag(cal: String, rounds: int) -> void:
	if rounds <= 0:
		return
	var size: int = int(WeaponData.DATA.values().filter(func(d): return d.caliber == cal)[0].mag_size)
	if rounds >= size:
		mags[cal] = int(mags.get(cal, 0)) + 1
	else:
		var part: Array = partial_mags.get(cal, [])
		part.append(rounds)
		partial_mags[cal] = part
	var id := WeaponData.mag_id(cal)
	if not inventory.has(id):
		inventory.append(id)


func is_reloading() -> bool:
	return _reload_left > 0.0


func reload_progress() -> float:
	return 1.0 - _reload_left / maxf(_reload_total, 0.01)


func add_item(id: String) -> void:
	if id.begins_with("mag_"):  # магазины копятся: счётчик в инвентаре и вторая цифра «17/5»
		var cal := id.substr(4)
		mags[cal] = int(mags.get(cal, 0)) + 1
	if not inventory.has(id):
		inventory.append(id)
