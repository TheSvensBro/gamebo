class_name AnimationLibraryBuilder
extends RefCounted

const SKELETON := "Skeleton2D/"
const BONE_PATHS := {
	"Hip": "Hip",
	"Chest": "Hip/Chest",
	"Head": "Hip/Chest/Head",
	"HairBack": "Hip/Chest/Head/HairBack",
	"UpperArmFront": "Hip/Chest/UpperArmFront",
	"ForearmFront": "Hip/Chest/UpperArmFront/ForearmFront",
	"HandFront": "Hip/Chest/UpperArmFront/ForearmFront/HandFront",
	"UpperArmBack": "Hip/Chest/UpperArmBack",
	"ForearmBack": "Hip/Chest/UpperArmBack/ForearmBack",
	"HandBack": "Hip/Chest/UpperArmBack/ForearmBack/HandBack",
	"ThighFront": "Hip/ThighFront",
	"ShinFront": "Hip/ThighFront/ShinFront",
	"FootFront": "Hip/ThighFront/ShinFront/FootFront",
	"ThighBack": "Hip/ThighBack",
	"ShinBack": "Hip/ThighBack/ShinBack",
	"FootBack": "Hip/ThighBack/ShinBack/FootBack",
}
const LAG := {"HairBack": 0.05, "HandFront": 0.05, "HandBack": 0.05, "FootFront": 0.05, "FootBack": 0.05}


static func build(hip_rest: Vector2, unit: float) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	lib.add_animation(&"RESET", _make(0.1, false, {}, [[0.0, 0.0]], hip_rest, unit))
	lib.add_animation(&"idle", _idle(hip_rest, unit))
	lib.add_animation(&"walk", _walk(hip_rest, unit))
	lib.add_animation(&"run", _run(hip_rest, unit))
	lib.add_animation(&"crouch_walk", _crouch_walk(hip_rest, unit))
	lib.add_animation(&"jump", _jump(hip_rest, unit))
	lib.add_animation(&"flip_360", _flip_360(hip_rest, unit))
	lib.add_animation(&"climb", _climb(hip_rest, unit))
	lib.add_animation(&"attack_saber", _attack_saber(hip_rest, unit))
	lib.add_animation(&"pickup", _crouch_walk(hip_rest, unit))
	lib.add_animation(&"attack_punch", _attack_saber(hip_rest, unit))
	return lib


static func _idle(r: Vector2, u: float) -> Animation:
	return _make(1.8, true, {
		"Chest": [[0, 0], [0.9, 1.5]], "Head": [[0, 0], [0.9, -1.0]], "HairBack": [[0, 0], [0.9, 4.0]],
		"UpperArmFront": [[0, 2], [0.9, -1]], "UpperArmBack": [[0, -2], [0.9, 1]],
		"ForearmFront": [[0, -6], [0.9, -9]], "HandFront": [[0, 0], [0.9, -3]],
	}, [[0.0, 0.0], [0.9, 0.8]], r, u)


static func _walk(r: Vector2, u: float) -> Animation:
	var t := [[0.0, -20], [0.25, 0], [0.5, 20], [0.75, 0]]
	var s := [[0.0, 10], [0.25, 18], [0.5, 24], [0.75, 45]]
	var a := [[0.0, 18], [0.5, -18]]
	return _make(1.0, true, {
		"Chest": [[0.0, 4], [0.5, 4]], "HairBack": [[0.0, 8], [0.25, 14], [0.5, 8], [0.75, 14]],
		"ThighFront": t, "ThighBack": _shift(t, 0.5, 1.0),
		"ShinFront": s, "ShinBack": _shift(s, 0.5, 1.0),
		"UpperArmFront": a, "UpperArmBack": _shift(a, 0.5, 1.0),
		"ForearmFront": [[0.0, -25], [0.5, -35]], "ForearmBack": [[0.0, -35], [0.5, -25]],
	}, [[0.0, 0.5], [0.25, -1.0], [0.5, 0.5], [0.75, -1.0]], r, u)


static func _run(r: Vector2, u: float) -> Animation:
	var t := [[0.0, -22], [0.15, -4], [0.3, 22], [0.45, -4]]
	var s := [[0.0, 8], [0.15, 16], [0.3, 26], [0.45, 42]]
	var a := [[0.0, 22], [0.3, -24]]
	return _make(0.6, true, {
		"Chest": [[0.0, 6], [0.15, 4], [0.3, 6], [0.45, 4]], "Head": [[0.0, -4], [0.3, -4]],
		"HairBack": [[0.0, 12], [0.15, 22], [0.3, 12], [0.45, 22]],
		"ThighFront": t, "ThighBack": _shift(t, 0.3, 0.6),
		"ShinFront": s, "ShinBack": _shift(s, 0.3, 0.6),
		"FootFront": [[0.0, -6], [0.3, 10]], "FootBack": [[0.0, 10], [0.3, -6]],
		"UpperArmFront": a, "UpperArmBack": _shift(a, 0.3, 0.6),
		"ForearmFront": [[0.0, -28], [0.3, -48]], "ForearmBack": [[0.0, -48], [0.3, -28]],
	}, [[0.0, 0.6], [0.15, -1.6], [0.3, 0.6], [0.45, -1.6]], r, u)


static func _crouch_walk(r: Vector2, u: float) -> Animation:
	var t := [[0.0, -55], [0.2, -35], [0.4, -15], [0.6, -35]]
	var s := [[0.0, 75], [0.2, 65], [0.4, 80], [0.6, 95]]
	return _make(0.8, true, {
		"Chest": [[0.0, 26], [0.4, 24]], "Head": [[0.0, -18], [0.4, -16]],
		"HairBack": [[0.0, 18], [0.2, 26], [0.4, 18], [0.6, 26]],
		"ThighFront": t, "ThighBack": _shift(t, 0.4, 0.8),
		"ShinFront": s, "ShinBack": _shift(s, 0.4, 0.8),
		"UpperArmFront": [[0.0, -20], [0.4, 10]], "UpperArmBack": [[0.0, 10], [0.4, -20]],
		"ForearmFront": [[0.0, -50], [0.4, -60]],
	}, [[0.0, 12.0], [0.2, 10.5], [0.4, 12.0], [0.6, 10.5]], r, u)


static func _jump(r: Vector2, u: float) -> Animation:
	var ts := [0.0, 0.1, 0.25, 0.5]
	return _make(0.55, false, {
		"Chest": _keys(ts, [0, 16, -4, 6]), "HairBack": _keys(ts, [0, -12, -20, 32]),
		"ThighFront": _keys(ts, [0, -45, 5, -35]), "ThighBack": _keys(ts, [0, -35, 15, 10]),
		"ShinFront": _keys(ts, [0, 80, 5, 60]), "ShinBack": _keys(ts, [0, 70, 15, 45]),
		"UpperArmFront": _keys(ts, [0, 35, -95, -55]), "UpperArmBack": _keys(ts, [0, 40, -65, 25]),
		"ForearmFront": _keys(ts, [0, -30, -20, -45]),
	}, _keys(ts, [0.0, 6.0, -2.0, 0.0]), r, u)


static func _flip_360(r: Vector2, u: float) -> Animation:
	var ts := [0.0, 0.15, 0.3, 0.45, 0.6]
	return _make(0.6, false, {
		"Hip": _keys(ts, [0, 90, 180, 270, 360]),
		"Chest": _keys(ts, [0, 22, 24, 20, 0]),
		"ThighFront": _keys(ts, [0, -65, -70, -55, 0]), "ThighBack": _keys(ts, [0, -60, -65, -50, 0]),
		"ShinFront": _keys(ts, [0, 110, 115, 100, 0]), "ShinBack": _keys(ts, [0, 105, 110, 95, 0]),
		"HairBack": _keys(ts, [0, 35, 55, 30, 0]),
	}, _keys(ts, [0.0, -8.0, -14.0, -6.0, 0.0]), r, u)


static func _climb(r: Vector2, u: float) -> Animation:
	var arm := [[0.0, -25], [0.25, 10], [0.5, -25], [0.75, 10]]
	var leg := [[0.0, 14], [0.25, -18], [0.5, 14], [0.75, -18]]
	return _make(1.0, true, {
		"Hip": [[0.0, 0], [0.5, 0]], "HairBack": [[0.0, -6], [0.25, 6], [0.5, -6], [0.75, 6]],
		"UpperArmFront": arm, "UpperArmBack": _shift(arm, 0.5, 1.0),
		"ThighFront": leg, "ThighBack": _shift(leg, 0.5, 1.0),
	}, [[0.0, 0.0], [0.25, -2.5], [0.5, 0.0], [0.75, -2.5]], r, u)


static func _attack_saber(r: Vector2, u: float) -> Animation:
	var ts := [0.0, 0.1, 0.2, 0.34, 0.48]
	return _make(0.48, false, {
		"Chest": _keys(ts, [0, -18, 22, 16, 0]), "Head": _keys(ts, [0, 8, -10, -8, 0]),
		"HairBack": _keys(ts, [0, -16, 36, 22, 0]),
		"UpperArmFront": _keys(ts, [0, -125, -25, 10, 0]),
		"ForearmFront": _keys(ts, [0, -40, -12, -25, 0]),
		"HandFront": _keys(ts, [0, -35, 30, 12, 0]),
		"UpperArmBack": _keys(ts, [0, 28, -22, -12, 0]),
		"ThighFront": _keys(ts, [0, -12, -28, -22, 0]), "ShinFront": _keys(ts, [0, 14, 28, 22, 0]),
	}, _keys(ts, [0.0, 1.5, 2.0, 1.5, 0.0]), r, u)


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
	a.length = length if loop else length + 0.05
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for bone in BONE_PATHS:
		var tr := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(tr, SKELETON + BONE_PATHS[bone] + ":rotation")
		a.track_set_interpolation_type(tr, Animation.INTERPOLATION_CUBIC)
		var keys: Array = rot.get(bone, [[0.0, 0.0]])
		var lag: float = LAG.get(bone, 0.0)
		if lag > 0.0 and not loop:
			a.track_insert_key(tr, 0.0, deg_to_rad(keys[0][1]))
		for k in keys:
			var t: float = k[0] + lag
			a.track_insert_key(tr, fposmod(t, length) if loop else t, deg_to_rad(k[1]))
	var hip := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(hip, SKELETON + "Hip:position")
	a.track_set_interpolation_type(hip, Animation.INTERPOLATION_CUBIC)
	for k in bob:
		a.track_insert_key(hip, k[0], rest + Vector2(0.0, k[1] * unit))
	return a
