extends Node2D
# Девушка из запечённых кадров (tools/render_girl.py). Кадр 300x300, ноги в (150, 288).
# Те же методы, что у BaseCharacter: show_state, play, toggle_outfit, equip_weapon.

const CELL := 300
const COLS := 8
const ANIMS := {  # имя: [первый кадр, кадров, fps, зациклена]
	"idle": [0, 8, 6.0, true], "run": [8, 12, 18.0, true], "jump": [20, 2, 4.0, false],
	"attack_punch": [22, 6, 16.0, false], "pickup": [28, 6, 12.0, false],
}
const ONE_SHOT := [&"attack_punch", &"pickup"]
const HAND := Vector2(9, -31)  # где держит оружие

var outfit := "tactical"
var _action: StringName = &""
var _sprite := AnimatedSprite2D.new()
var _gun := Sprite2D.new()


func _ready() -> void:
	_sprite.scale = Vector2(0.25, 0.25)
	_sprite.offset = Vector2(0, -138)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite.animation_finished.connect(func(): _action = &"")
	add_child(_sprite)
	_gun.scale = Vector2.ONE * 0.0275
	_gun.position = HAND
	add_child(_gun)
	_load_frames()


func toggle_outfit() -> void:
	outfit = "tactical" if outfit == "base" else "base"
	_load_frames()


func equip_weapon(id: String) -> void:
	var path := "res://assets/sprites/weapons/" + id + ".png"
	_gun.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null


func play(anim: StringName) -> void:
	if anim in ONE_SHOT:
		_action = anim
	_sprite.play(anim)


func show_state(dir: float, anim: StringName) -> void:
	_sprite.flip_h = dir < 0.0
	_gun.flip_h = dir < 0.0
	_gun.position.x = HAND.x * signf(dir)
	if _action == &"" and _sprite.animation != anim:
		_sprite.play(anim)


func _load_frames() -> void:
	var sheet: Texture2D = load("res://assets/sprites/girl_%s.png" % outfit)
	var frames := SpriteFrames.new()
	for anim in ANIMS:
		var a: Array = ANIMS[anim]
		frames.add_animation(anim)
		frames.set_animation_speed(anim, a[2])
		frames.set_animation_loop(anim, a[3])
		for i in range(a[0], a[0] + a[1]):
			var tile := AtlasTexture.new()
			tile.atlas = sheet
			tile.region = Rect2((i % COLS) * CELL, int(i / float(COLS)) * CELL, CELL, CELL)
			tile.filter_clip = true
			frames.add_frame(anim, tile)
	var current := _sprite.animation
	_sprite.sprite_frames = frames
	_sprite.play(current if frames.has_animation(current) else &"idle")
