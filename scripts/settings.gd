extends Node
# Глобальные настройки игры (меню — settings_menu.gd, открывается по ESC).
# Сохраняются в user://settings.cfg, чтобы выбор запоминался между запусками.
# ВСЕ настройки рабочие: экран, разрешение, сглаживание, эффекты.

const GFX_SIZES := [
	Vector2i(640, 480), Vector2i(800, 600), Vector2i(1024, 768), Vector2i(1152, 864),
	Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1280, 1024), Vector2i(1366, 768),
	Vector2i(1440, 900), Vector2i(1600, 900), Vector2i(1680, 1050), Vector2i(1920, 1080),
	Vector2i(1920, 1200), Vector2i(2048, 1152), Vector2i(2560, 1080), Vector2i(2560, 1440),
	Vector2i(3440, 1440), Vector2i(3840, 2160),
]
const GFX_NAMES := [
	"640x480", "800x600", "1024x768", "1152x864",
	"1280x720", "1280x800", "1280x1024", "1366x768",
	"1440x900", "1600x900", "1680x1050", "1920x1080",
	"1920x1200", "2048x1152", "2560x1080", "2560x1440",
	"3440x1440", "3840x2160",
]

var speech_bubbles := false  # false = субтитр внизу, true = облачко над героем
var fullscreen := false      # окно / полный экран
var graphics_level := 11     # разрешение: индекс в GFX_SIZES (по умолчанию 1920x1080)
var smooth := true           # сглаживание спрайтов: true = гладко, false = пиксельно
var fx_high := true          # эффекты переключения: true = все, false = упрощённые
var difficulty := 0          # 0 = лёгкая (предметы подсвечены), 1 = сложная (без подсветки)


func glow_items() -> bool:
	# подсветка предметов — только на лёгкой сложности
	return difficulty == 0


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		speech_bubbles = bool(cfg.get_value("game", "speech_bubbles", false))
		fullscreen = bool(cfg.get_value("game", "fullscreen", false))
		graphics_level = int(cfg.get_value("game", "resolution_index", 11))
		smooth = bool(cfg.get_value("game", "smooth", true))
		fx_high = bool(cfg.get_value("game", "fx_high", true))
		difficulty = int(cfg.get_value("game", "difficulty", 0))
	call_deferred("apply_all")


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "speech_bubbles", speech_bubbles)
	cfg.set_value("game", "fullscreen", fullscreen)
	cfg.set_value("game", "resolution_index", graphics_level)
	cfg.set_value("game", "smooth", smooth)
	cfg.set_value("game", "fx_high", fx_high)
	cfg.set_value("game", "difficulty", difficulty)
	cfg.save("user://settings.cfg")


func apply_all() -> void:
	apply_window()
	apply_smooth()


func apply_window() -> void:
	var w := get_window()
	if w == null:
		return
	if fullscreen:
		w.mode = Window.MODE_FULLSCREEN
		get_tree().call_group("hud", "show_message", "Экран: полный режим")
	else:
		w.mode = Window.MODE_WINDOWED
		var s: Vector2i = GFX_SIZES[clampi(graphics_level, 0, GFX_SIZES.size() - 1)]
		var screen := DisplayServer.screen_get_size()
		s = Vector2i(mini(s.x, screen.x), mini(s.y, screen.y))
		# окно меняется только когда игра НЕ вшита в редактор
		w.size = s
		w.position = Vector2i((screen - s) / 2)
		w.grab_focus()
		if w.size == s:
			get_tree().call_group("hud", "show_message", "Разрешение: %dx%d" % [s.x, s.y])
		else:
			# окно вшито в редактор (встроенная Игра) — размер не меняется
			get_tree().call_group("hud", "show_message",
				"Разрешение: %dx%d — запустите ИГРОЙ отдельным окном, чтобы увидеть" % [s.x, s.y])


func apply_smooth() -> void:
	# сглаживание всех спрайтов: гладко (HD) или чётко-пиксельно
	for n in get_tree().get_nodes_in_group("smooth"):
		if n is CanvasItem:
			n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if smooth else CanvasItem.TEXTURE_FILTER_NEAREST
