class_name Capsule
extends Area2D
# Капсула анабиоза (пробирка со стеклом и светящейся жидкостью).
# В ней герои просыпаются в начале игры.
# Состояния: INTACT (целая, герой внутри в жидкости) -> SHATTERED (разбита, жидкость вытекла, герой свободен).
# Спрайты: assets/sprites/objects/capsule_intact.png и capsule_broken.png.
# Без PNG — рисуется анимированная колба с неоновой жидкостью и пузырьками в коде.

enum State { INTACT, CRACKED, SHATTERED }

const INTACT_PATH := "res://assets/sprites/objects/capsule_intact.png"
const BROKEN_PATH := "res://assets/sprites/objects/capsule_broken.png"
const CELL_W := 48.0
const CELL_H := 80.0

@export var contained_hero: String = "boy"  # "boy", "girl" или ""
@export var is_start_capsule: bool = true

var state: State = State.INTACT
var _t := 0.0
var _sprite: Sprite2D
var _intact_tex: Texture2D
var _broken_tex: Texture2D
var _bubbles: Array = []


static func create(bottom_center: Vector2, hero_id: String = "boy") -> Capsule:
	var c := Capsule.new()
	c.position = bottom_center
	c.contained_hero = hero_id
	return c


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	add_to_group("interactable")
	add_to_group("capsules")

	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(CELL_W, CELL_H)
	cs.shape = rect
	cs.position = Vector2(0, -CELL_H / 2.0)
	add_child(cs)

	if ResourceLoader.exists(INTACT_PATH):
		_intact_tex = load(INTACT_PATH) as Texture2D
	if ResourceLoader.exists(BROKEN_PATH):
		_broken_tex = load(BROKEN_PATH) as Texture2D

	if _intact_tex != null:
		_sprite = Sprite2D.new()
		_sprite.texture = _intact_tex
		_sprite.centered = false
		_sprite.position = Vector2(-CELL_W / 2.0, -CELL_H)
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(_sprite)

	# Инициализация пузырьков жидкости для анимации
	for i in 8:
		_bubbles.append({
			"x": randf_range(-14.0, 14.0),
			"y": randf_range(-60.0, -15.0),
			"speed": randf_range(15.0, 35.0),
			"r": randf_range(1.0, 2.5)
		})


func _process(delta: float) -> void:
	_t += delta
	if state == State.INTACT:
		for b in _bubbles:
			b["y"] -= b["speed"] * delta
			if b["y"] < -68.0:
				b["y"] = -15.0
				b["x"] = randf_range(-14.0, 14.0)
	queue_redraw()


func awaken_and_shatter(released_player: Node2D = null) -> void:
	if state == State.SHATTERED:
		return
	state = State.SHATTERED
	if _sprite != null and _broken_tex != null:
		_sprite.texture = _broken_tex

	# Эффект разлетающихся осколков и био-жидкости
	for i in 14:
		var spark := ImpactSpark.new()
		spark.position = global_position + Vector2(randf_range(-20.0, 20.0), randf_range(-70.0, -10.0))
		get_parent().add_child(spark)

	get_tree().call_group("hud", "show_message", "Капсула повреждена! Герой пробуждается!")

	if released_player != null:
		released_player.global_position = global_position + Vector2(0, 0)
		if released_player.has_method("set_active"):
			released_player.call("set_active", true)


func get_prompt(player: Node2D) -> String:
	if state == State.SHATTERED:
		return ""
	if contained_hero != "" and player != null and player.get("hero") != contained_hero:
		return "F — освободить героя из капсулы"
	return "F — осмотреть капсулу анабиоза"


func interact(player: Node2D) -> void:
	if state == State.SHATTERED:
		return
	if contained_hero != "" and player != null and player.get("hero") != contained_hero:
		# Освобождение второго героя
		awaken_and_shatter()
		get_tree().call_group("hud", "show_message", "Герой освобождён из капсулы!")
	else:
		get_tree().call_group("hud", "show_message", "Капсула анабиоза. Герой находился в жидкости.")


func _draw() -> void:
	if _sprite != null and _sprite.texture != null:
		return

	# Отрисовка стильной 2D капсулы в коде (заглушка)
	var w := CELL_W
	var h := CELL_H
	var rect := Rect2(-w / 2.0, -h, w, h)

	if state == State.SHATTERED:
		# Разбитое основание капсулы и лужа жидкости
		draw_ellipse(Vector2(0, -2), 26.0, 6.0, Color(0.1, 0.85, 0.95, 0.45))
		draw_rect(Rect2(-w / 2.0 + 4, -14, w - 8, 14), Color(0.25, 0.28, 0.38))
		draw_rect(Rect2(-w / 2.0 + 4, -14, w - 8, 14), Color(0.4, 0.45, 0.6), false, 1.5)
		# Осколки стекла
		draw_line(Vector2(-16, -14), Vector2(-20, -32), Color(0.7, 0.95, 1.0, 0.8), 2.0)
		draw_line(Vector2(16, -14), Vector2(22, -28), Color(0.7, 0.95, 1.0, 0.8), 2.0)
		return

	# Целая капсула
	# Металлическое основание и верхушка
	draw_rect(Rect2(-w / 2.0, -12, w, 12), Color(0.2, 0.22, 0.32))
	draw_rect(Rect2(-w / 2.0, -h, w, 14), Color(0.2, 0.22, 0.32))
	draw_rect(Rect2(-w / 2.0, -12, w, 12), Color(0.5, 0.6, 0.8), false, 1.5)
	draw_rect(Rect2(-w / 2.0, -h, w, 14), Color(0.5, 0.6, 0.8), false, 1.5)

	# Стеклянный цилиндр с неоновой бирюзовой жидкостью
	var liquid_rect := Rect2(-w / 2.0 + 4, -h + 14, w - 8, h - 26)
	var glow_a := 0.45 + 0.15 * sin(_t * 3.0)
	draw_rect(liquid_rect, Color(0.1, 0.85, 0.95, glow_a))

	# Пузырьки жидкости
	for b in _bubbles:
		draw_circle(Vector2(b["x"], b["y"]), b["r"], Color(0.8, 1.0, 1.0, 0.7))

	# Стекло капсулы с бликами
	draw_rect(liquid_rect, Color(0.7, 0.95, 1.0, 0.6), false, 1.5)
	draw_line(Vector2(-w / 2.0 + 8, -h + 18), Vector2(-w / 2.0 + 8, -16), Color(1.0, 1.0, 1.0, 0.4), 1.5)

	if state == State.CRACKED:
		# Трещины на стекле
		draw_line(Vector2(-6, -50), Vector2(8, -30), Color(1, 1, 1, 0.9), 2.0)
		draw_line(Vector2(8, -30), Vector2(-2, -20), Color(1, 1, 1, 0.9), 1.5)