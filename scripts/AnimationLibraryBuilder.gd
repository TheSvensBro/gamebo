class_name AnimationLibraryBuilder
extends RefCounted
# Строит анимации для 16 костей. Углы в градусах, персонаж смотрит вправо:
# минус = конечность идёт вперёд; для голени плюс = сгиб колена; для предплечья минус = сгиб локтя.
# Новая анимация = новая функция + строка в build().

const SKELETON := "Skeleton2D/"
const BONE_PATHS := {
	"Hips": "Hips",
	"Torso": "Hips/Torso",
	"Head": "Hips/Torso/Head",
	"HairBack": "Hips/Torso/Head/HairBack",
	"UpperArmFront": "Hips/Torso/UpperArmFront",
	"ForearmFront": "Hips/Torso/UpperArmFront/ForearmFront",
	"HandFront": "Hips/Torso/UpperArmFront/ForearmFront/HandFront",
	"UpperArmBack": "Hips/Torso/UpperArmBack",
	"ForearmBack": "Hips/Torso/UpperArmBack/ForearmBack",
	"HandBack": "Hips/Torso/UpperArmBack/ForearmBack/HandBack",
	"ThighFront": "Hips/ThighFront",
	"ShinFront": "Hips/ThighFront/ShinFront",
	"FootFront": "Hips/ThighFront/ShinFront/FootFront",
	"ThighBack": "Hips/ThighBack",
	"ShinBack": "Hips/ThighBack/ShinBack",
	"FootBack": "Hips/ThighBack/ShinBack/FootBack",
}
# Захлёст: эти кости запаздывают (секунды)
const LAG := {"HairBack": 0.08, "HandFront": 0.05, "HandBack": 0.05, "FootFront": 0.06, "FootBack": 0.06}


# hips_rest: позиция кости Hips в покое; unit: пикселей спрайта на 1 игровой пиксель
static func build(hips_rest: Vector2, unit: float) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	lib.add_animation(&"RESET", _make(0.1, false, {}, [[0.0, 0.0]], hips_rest, unit))
	lib.add_animation(&"idle", _idle(hips_rest, unit))
	lib.add_animation(&"run", _run(hips_rest, unit))
	lib.add_animation(&"jump", _jump(hips_rest, unit))
	lib.add_animation(&"pickup", _pickup(hips_rest, unit))
	lib.add_animation(&"attack_punch", _punch(hips_rest, unit))
	return lib


static func _idle(rest: Vector2, unit: float) -> Animation:
	var rot := {
		"Torso": [[0, 0], [1.0, 1.5]],
		"Head": [[0, 0], [1.0, -1.0]],
		"HairBack": [[0, 0], [1.0, 4]],
		"UpperArmFront": [[0, 2], [1.0, -1]],
		"UpperArmBack": [[0, -2], [1.0, 1]],
		"ForearmFront": [[0, -6], [1.0, -9]],
		"ForearmBack": [[0, -6], [1.0, -9]],
		"HandFront": [[0, 0], [1.0, -4]],
		"HandBack": [[0, 0], [1.0, -4]],
	}
	return _make(2.0, true, rot, [[0.0, 0.0], [1.0, 0.6]], rest, unit)


static func _run(rest: Vector2, unit: float) -> Animation:
	var thigh := [[0.0, -35], [0.15, -5], [0.3, 35], [0.45, -5]]
	var shin := [[0.0, 15], [0.15, 25], [0.3, 40], [0.45, 90]]
	var foot := [[0.0, -12], [0.15, 0], [0.3, 25], [0.45, 10]]
	var arm := [[0.0, 35], [0.3, -40]]
	var forearm := [[0.0, -55], [0.3, -85]]
	var hand := [[0.0, 8], [0.3, -18]]
	var rot := {
		"Torso": [[0.0, 12], [0.15, 10], [0.3, 12], [0.45, 10]],
		"Head": [[0.0, -6], [0.3, -6]],
		"HairBack": [[0.0, 30], [0.15, 45], [0.3, 30], [0.45, 45]],
		"ThighFront": thigh, "ThighBack": _shift(thigh, 0.3, 0.6),
		"ShinFront": shin, "ShinBack": _shift(shin, 0.3, 0.6),
		"FootFront": foot, "FootBack": _shift(foot, 0.3, 0.6),
		"UpperArmFront": arm, "UpperArmBack": _shift(arm, 0.3, 0.6),
		"ForearmFront": forearm, "ForearmBack": _shift(forearm, 0.3, 0.6),
		"HandFront": hand, "HandBack": _shift(hand, 0.3, 0.6),
	}
	var bob := [[0.0, 1.0], [0.15, -2.0], [0.3, 1.0], [0.45, -2.0]]
	return _make(0.6, true, rot, bob, rest, unit)


static func _jump(rest: Vector2, unit: float) -> Animation:
	# присед -> толчок -> пик; в конце поза полёта держится до приземления
	var t := [0.0, 0.1, 0.22, 0.5]
	var rot := {
		"Torso": _keys(t, [0, 18, -4, 6]),
		"HairBack": _keys(t, [0, -10, -20, 35]),
		"ThighFront": _keys(t, [0, -45, 5, -40]), "ThighBack": _keys(t, [0, -35, 15, 10]),
		"ShinFront": _keys(t, [0, 80, 5, 65]), "ShinBack": _keys(t, [0, 70, 15, 45]),
		"FootFront": _keys(t, [0, -30, 25, 15]), "FootBack": _keys(t, [0, -30, 30, 20]),
		"UpperArmFront": _keys(t, [0, 35, -100, -60]), "UpperArmBack": _keys(t, [0, 40, -70, 30]),
		"ForearmFront": _keys(t, [0, -30, -20, -45]), "ForearmBack": _keys(t, [0, -30, -30, -40]),
		"HandFront": _keys(t, [0, 10, -15, -5]), "HandBack": _keys(t, [0, 10, -15, -5]),
	}
	return _make(0.6, false, rot, _keys(t, [0.0, 7.0, -2.0, 0.0]), rest, unit)


static func _pickup(rest: Vector2, unit: float) -> Animation:
	var t := [0.0, 0.3, 0.45, 0.8]
	var rot := {
		"Torso": _keys(t, [0, 50, 52, 0]), "Head": _keys(t, [0, -20, -20, 0]),
		"HairBack": _keys(t, [0, -30, -35, 0]),
		"ThighFront": _keys(t, [0, -75, -78, 0]), "ShinFront": _keys(t, [0, 105, 108, 0]),
		"FootFront": _keys(t, [0, -30, -30, 0]),
		"ThighBack": _keys(t, [0, -20, -22, 0]), "ShinBack": _keys(t, [0, 100, 104, 0]),
		"FootBack": _keys(t, [0, 10, 10, 0]),
		"UpperArmFront": _keys(t, [0, -75, -80, 0]), "ForearmFront": _keys(t, [0, -20, -10, 0]),
		"HandFront": _keys(t, [0, -20, 15, 0]), "UpperArmBack": _keys(t, [0, 20, 25, 0]),
		"HandBack": _keys(t, [0, 10, 10, 0]),
	}
	return _make(0.8, false, rot, _keys(t, [0.0, 16.0, 16.5, 0.0]), rest, unit)


static func _punch(rest: Vector2, unit: float) -> Animation:
	var t := [0.0, 0.1, 0.18, 0.26, 0.45]
	var rot := {
		"Torso": _keys(t, [0, -10, 16, 14, 0]), "Head": _keys(t, [0, 6, -8, -6, 0]),
		"HairBack": _keys(t, [0, -12, 30, 20, 0]),
		"UpperArmFront": _keys(t, [0, 40, -88, -84, 0]),
		"ForearmFront": _keys(t, [0, -110, -4, -8, 0]),
		"HandFront": _keys(t, [0, -15, 8, 0, 0]),
		"UpperArmBack": _keys(t, [0, -35, 25, 20, 0]),
		"ForearmBack": _keys(t, [0, -80, -90, -85, 0]),
		"HandBack": _keys(t, [0, -10, 10, 5, 0]),
		"ThighFront": _keys(t, [0, -10, -25, -22, 0]), "ShinFront": _keys(t, [0, 12, 25, 22, 0]),
		"ThighBack": _keys(t, [0, 8, 20, 18, 0]),
		"FootFront": _keys(t, [0, -4, 6, 4, 0]), "FootBack": _keys(t, [0, -5, -10, -8, 0]),
	}
	return _make(0.45, false, rot, _keys(t, [0.0, 2.0, 1.0, 1.0, 0.0]), rest, unit)


static func _keys(times: Array, values: Array) -> Array:
	var out := []
	for i in times.size():
		out.append([times[i], values[i]])
	return out


static func _shift(keys: Array, offset: float, length: float) -> Array:
	var out := []
	for k in keys:
		out.append([fposmod(k[0] + offset, length), k[1]])
	return out


static func _make(length: float, loop: bool, rot: Dictionary, bob: Array, rest: Vector2, unit: float) -> Animation:
	var a := Animation.new()
	# у разовых анимаций хвост, чтобы запаздывающие кости успели догнать
	a.length = length if loop else length + 0.08
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for bone in BONE_PATHS:
		var track := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(track, SKELETON + BONE_PATHS[bone] + ":rotation")
		a.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
		var keys: Array = rot.get(bone, [[0.0, 0.0]])
		var lag: float = LAG.get(bone, 0.0)
		if lag > 0.0 and not loop:
			a.track_insert_key(track, 0.0, deg_to_rad(keys[0][1]))
		for k in keys:
			var time: float = k[0] + lag
			if loop:
				time = fposmod(time, length)
			a.track_insert_key(track, time, deg_to_rad(k[1]))
	var hips := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(hips, SKELETON + "Hips:position")
	a.track_set_interpolation_type(hips, Animation.INTERPOLATION_CUBIC)
	for k in bob:
		a.track_insert_key(hips, k[0], rest + Vector2(0.0, k[1] * unit))
	return a
