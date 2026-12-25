class_name WeaponData
extends RefCounted
# Каталог оружия и ОБЩИЕ ПРАВИЛА патронов (задал автор):
#  - при подъёме ствола патронов в магазине случайно от min_ammo (3) до mag_size;
#  - с шансом chamber_chance (50/50) ещё +1 патрон уже в стволе;
#  - счётчик «17/5»: патроны / запасные магазины; появляется, когда ствол поднят;
#  - магазины калибра lying around: предмет mag_<калибр>, подбирается и копится в инвентаре;
#  - задержка между выстрелами fire_delay, перезарядка reload (секунды, случайно в диапазоне);
#  - special — особая механика ствола. У GK-17 это «Жало»: каждая 5-я пуля самонаводящаяся.
#    У других стволов НЕТ самонаведения — для каждого придумывается своя механика.
# Новый ствол = новая запись в DATA (калибр и характеристики задаёт автор).

# 8 долей колеса оружия (weapon_wheel.gd), по часовой стрелке от верха.
# kind = поле "kind" у ствола. Новый ствол с таким kind сам попадёт в свою долю.
static var CATEGORIES: Array = [
	{"kind": "Пистолет", "title": "ПИСТОЛЕТЫ"},
	{"kind": "Пистолет-пулемёт", "title": "ПИСТОЛЕТЫ-\nПУЛЕМЁТЫ"},
	{"kind": "Штурмовая винтовка", "title": "ШТУРМОВЫЕ\nВИНТОВКИ"},
	{"kind": "Дробовик", "title": "ДРОБОВИКИ"},
	{"kind": "Снайперская винтовка", "title": "СНАЙПЕРСКИЕ\nВИНТОВКИ"},
	{"kind": "Тяжёлое оружие", "title": "ТЯЖЁЛОЕ\nОРУЖИЕ"},
	{"kind": "Энергетическое оружие", "title": "ЭНЕРГЕТИ-\nЧЕСКОЕ"},
	{"kind": "Холодное оружие", "title": "ХОЛОДНОЕ\nОРУЖИЕ"},
]

static var DATA := {
	"cyber_pistol": {
		"name": "GK-17 Ember Stinger", "kind": "Пистолет", "caliber": "9mm",
		"mag_size": 17, "min_ammo": 3, "chamber_chance": 0.5,
		"fire_delay": [0.18, 0.22], "reload": [1.1, 1.2], "damage": [13, 17],
		"special": {"type": "homing", "every": 5, "damage": [19, 25]},
		"desc": "Модифицированный GK-17 с термо-ядром. Базовая скорострельность компенсируется системой *Жало*: каждая пятая пуля в магазине корректирует траекторию в полёте, поражая укрывшихся врагов.",
	},
}


static func get_data(id: String) -> Dictionary:
	return DATA.get(id, {})


# Категории для колеса: перечисленные в CATEGORIES + типы из DATA, которых там ещё нет (дадут лишнюю долю)
static func categories() -> Array:
	var result: Array = CATEGORIES.duplicate()
	var known: Array = result.map(func(c): return c.kind)
	for d in DATA.values():
		if not known.has(d.kind):
			known.append(d.kind)
			result.append({"kind": d.kind, "title": String(d.kind).to_upper()})
	return result


static func mag_id(caliber: String) -> String:
	return "mag_" + caliber


static func mag_name(caliber: String) -> String:
	return "Магазин " + caliber


static func rand_range_arr(a: Array) -> float:
	return randf_range(float(a[0]), float(a[1]))


# Сколько патронов окажется в стволе при подъёме
static func roll_ammo(d: Dictionary) -> Dictionary:
	return {"ammo": randi_range(int(d.min_ammo), int(d.mag_size)), "chambered": randf() < float(d.chamber_chance)}


# Красивая подсказка (BBCode) для инвентаря: описание + урон + скорострельность + перезарядка
static func tooltip(id: String, ammo_line: String = "") -> String:
	var d := get_data(id)
	if d.is_empty():
		return ""
	var desc := String(d.desc).replace("*Жало*", "[b][color=#ffb347]Жало[/color][/b]")
	var t := "[b][color=#ffd27a]%s[/color][/b]\n[color=#8fa8c0]%s · %s[/color]\n\n%s\n\n" % [d.name, d.kind, d.caliber, desc]
	t += "[color=#9fd8ff]Урон:[/color] обычная %d–%d" % [d.damage[0], d.damage[1]]
	var sp: Dictionary = d.get("special", {})
	if sp.get("type", "") == "homing":
		t += ", [color=#ff9bd6]самонаводящаяся %d–%d[/color]" % [sp.damage[0], sp.damage[1]]
	var avg := (float(d.fire_delay[0]) + float(d.fire_delay[1])) * 0.5
	t += "\n[color=#9fd8ff]Скорострельность:[/color] ~%d выстр./с (пауза %.2f–%.2f с)" % [roundi(1.0 / avg), d.fire_delay[0], d.fire_delay[1]]
	t += "\n[color=#9fd8ff]Перезарядка:[/color] %.1f–%.1f с" % [d.reload[0], d.reload[1]]
	t += "\n[color=#9fd8ff]Магазин:[/color] %d × %s" % [d.mag_size, d.caliber]
	if ammo_line != "":
		t += "\n\n" + ammo_line
	return t
