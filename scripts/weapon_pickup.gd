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


func _ready() -> void:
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
		s.centered = false
		s.position = Vector2(-16, -22)
		add_child(s)
		_has_sprite = true


func get_prompt(_player: Player) -> String:
	return "F — поднять: " + display_name


func interact(player: Player) -> void:
	player.equip_weapon(weapon_id, display_name)
	get_tree().call_group("hud", "show_message", "Поднято: " + display_name)
	queue_free()


func _draw() -> void:
	if _has_sprite:
		return
	draw_rect(Rect2(-10, -14, 18, 5), Color(0.15, 0.15, 0.2))
	draw_rect(Rect2(-10, -9, 6, 8), Color(0.15, 0.15, 0.2))
	draw_rect(Rect2(4, -13, 3, 3), Color(0.2, 0.9, 1.0))
