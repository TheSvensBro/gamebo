extends Node2D
# Девушка из запечённых кадров (tools/render_girl.py). Кадр 300x300, ноги в (150, 288).
# Те же методы, что у BaseCharacter: show_state, play, toggle_outfit, equip_weapon.

const CELL := 300
const COLS := 8
const ANIMS := {  # имя: [первый кадр, кадров, fps, зациклена]
	"idle": [0, 16, 8.0, true], "run": [16, 25, 30.0, true], "jump": [41, 6, 12.0, false],
	"attack_punch": [47, 10, 24.0, false], "pickup": [57, 10, 16.0, false],
}
const ONE_SHOT := [&"attack_punch", &"pickup"]
const HAND := Vector2(9, -31)  # где держит оружие

var hero := "girl"  # префикс файлов assets/sprites/<hero>_<костюм>.png
var outfit := "tactical"
var _anchors: Array = []  # кисть по кадрам (игровые px от ног)
var _dir := 1.0
var _action: StringName = &""
var _sprite := AnimatedSprite2D.new()
var _gun := Sprite2D.new()


func _sheet_path(outfit_name: String) -> String:
	var primary := "res://assets/sprites/%s_%s.png" % [hero, outfit_name]
	if ResourceLoader.exists(primary):
		return primary
	var old_dir := "res://assets/sprites/_unused/old_girl/%s_%s.png" % [hero, outfit_name]
	if ResourceLoader.exists(old_dir):
		return old_dir
	return ""


func _ready() -> void:
	if _sheet_path(outfit) == "":
		outfit = "base"  # у героя нет этого костюма
	var sc := 0.25  # рост девушки уравнен с парнем (было 0.225/0.25 — девушка была ниже)
	_sprite.scale = Vector2(sc, sc)
	_sprite.offset = Vector2(0, -138)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.animation_finished.connect(func(): _action = &"")
	_sprite.frame_changed.connect(_place_gun)
	var ap := "res://assets/sprites/%s_anchors.json" % hero
	if FileAccess.file_exists(ap):
		_anchors = JSON.parse_string(FileAccess.get_file_as_string(ap))
	add_child(_sprite)
	_gun.scale = Vector2.ONE * 0.013  # исходник оружия огромный (~1500px) — без этого в руке огромный ствол (НЕ СТИРАТЬ при слиянии/обновлении)
	_gun.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_gun.position = HAND
	add_child(_gun)
	_load_frames()


func toggle_outfit() -> void:
	var next := "tactical" if outfit == "base" else "base"
	if _sheet_path(next) != "":
		outfit = next
		_load_frames()


func equip_weapon(id: String) -> void:
	var path := "res://assets/sprites/weapons/" + id + ".png"
	_gun.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_gun.visible = _gun.texture != null


func play(anim: StringName) -> void:
	if anim in ONE_SHOT:
		_action = anim
	_sprite.play(anim)


func show_state(dir: float, anim: StringName) -> void:
	_dir = signf(dir) if dir != 0.0 else _dir
	_sprite.flip_h = _dir < 0.0
	_gun.flip_h = _dir < 0.0
	_place_gun()
	if _action == &"" and _sprite.animation != anim:
		_sprite.play(anim)


# пистолет в кисти, координаты кисти запекаются вместе с кадрами
func _place_gun() -> void:
	if not ANIMS.has(String(_sprite.animation)):
		return
	var index: int = ANIMS[String(_sprite.animation)][0] + _sprite.frame
	if index < _anchors.size():
		var a: Array = _anchors[index]
		_gun.position = Vector2(a[0] * _dir, a[1] + 1.0)


func _load_frames() -> void:
	var sheet: Texture2D = load(_sheet_path(outfit))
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
