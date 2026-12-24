class_name Sfx
extends Node
## Sons synthétisés au lancement : aucun fichier audio dans l'APK.

const RATE := 22050
var _engine: AudioStreamPlayer
var _tyre: AudioStreamPlayer
var _shots := {}

func _wav(sec: float, f: Callable, loop := false) -> AudioStreamWAV:
	var n := int(sec * RATE)
	var b := PackedByteArray()
	b.resize(n * 2)
	for i in n:
		b.encode_s16(i * 2, int(clampf(f.call(float(i) / RATE, float(i) / n), -1, 1) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w

func _player(s: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	add_child(p)
	return p

func _ready() -> void:
	# 0,5 s à 60 Hz : nombre entier de périodes, donc boucle sans clic
	_engine = _player(_wav(0.5, func(t, _k):
		var p: float = t * 60.0 * TAU
		return 0.42 * sin(p) + 0.26 * sin(2 * p) + 0.16 * sin(3 * p + 0.4) + 0.1 * sin(5 * p), true), -80)
	var st := {"y": 0.0, "z": 0.0}
	_tyre = _player(_wav(1.0, func(t, _k):
		var w := randf_range(-1, 1)
		st.y += (w - st.y) * 0.35
		st.z += (st.y - st.z) * 0.08
		return (st.y - st.z) * 0.55 + 0.1 * sin(t * 620.0 * TAU), true), -80)
	for l: int in [1, 2, 3]:
		var f0 := 420.0 + 180.0 * l
		_shots["level%d" % l] = _player(_wav(0.13, func(t, k): return sin(t * f0 * TAU) * (1.0 - k) * 0.5), -8)
	var sb := {"y": 0.0}
	_shots["boost"] = _player(_wav(0.6, func(t, k):
		sb.y += (randf_range(-1, 1) - sb.y) * lerpf(0.5, 0.06, k)
		return (sb.y * 0.9 + 0.25 * sin(t * lerpf(180, 90, k) * TAU)) * (1.0 - k)), -5)
	_shots["bump"] = _player(_wav(0.16, func(t, k): return (sin(t * 95 * TAU) * 0.7 + randf_range(-0.3, 0.3)) * pow(1.0 - k, 2)), -6)
	_shots["beep"] = _player(_wav(0.18, func(t, k): return signf(sin(t * 440 * TAU)) * 0.25 * (1.0 - k)), -6)
	_shots["go"] = _player(_wav(0.5, func(t, k): return signf(sin(t * 880 * TAU)) * 0.25 * (1.0 - k)), -6)
	_shots["best"] = _player(_wav(0.6, func(t, k):
		var f: float = [523.0, 659.0, 784.0, 1047.0][mini(int(k * 4), 3)]
		return sin(t * f * TAU) * 0.4 * (1.0 - fmod(k * 4, 1.0) * 0.6)), -5)

	_shots["horn"] = _player(_wav(0.42, func(t, k):
		if k > 0.38 and k < 0.5:
			return 0.0
		return (signf(sin(t * 392 * TAU)) + signf(sin(t * 494 * TAU))) * 0.13), -4)

	_shots["box"] = _player(_wav(0.35, func(t, k): return sin(t * [784.0, 988.0, 1319.0][mini(int(k * 3), 2)] * TAU) * 0.35 * (1.0 - k)), -6)
	_shots["slip"] = _player(_wav(0.8, func(t, k): return sin(TAU * (1300.0 * t - 620.0 * t * t)) * 0.3 * (1.0 - k)), -6)
	var sp := {"y": 0.0}
	_shots["splat"] = _player(_wav(0.45, func(t, k):
		sp.y += (randf_range(-1, 1) - sp.y) * lerpf(0.45, 0.05, k)
		return (sp.y * 1.4 + 0.3 * sin(t * lerpf(240, 70, k) * TAU)) * pow(1.0 - k, 1.5)), -3)
	_shots["pop"] = _player(_wav(0.7, func(t, _k): return randf_range(-1, 1) * pow(1.0 - fmod(t * 14.0, 1.0), 9.0) * 0.6), -5)
	_shots["bubble"] = _player(_wav(0.4, func(t, k): return sin(TAU * (300.0 * t + 700.0 * t * t)) * 0.35 * (1.0 - k)), -6)

	_shots["coin"] = _player(_wav(0.22, func(t, k): return (sin(t * (1568.0 if k < 0.3 else 2093.0) * TAU)) * 0.28 * pow(1.0 - k, 1.4)), -9)
	_shots["buy"] = _player(_wav(0.5, func(t, k): return sin(t * [1047.0, 1319.0, 1568.0, 2093.0][mini(int(k * 5), 3)] * TAU) * 0.32 * (1.0 - k)), -5)
	# klaxons de la boutique
	_shots["horn1"] = _player(_wav(0.5, func(t, k):
		var f := 185.0 * (1.0 + 0.5 * smoothstep(0.42, 0.5, k))
		return (fmod(t * f, 1.0) - 0.5) * 0.7 * smoothstep(0.0, 0.06, k) * smoothstep(1.0, 0.8, k) * (0.0 if absf(k - 0.44) < 0.04 else 1.0)), -4)
	_shots["horn2"] = _player(_wav(0.62, func(t, k):
		var u := fmod(k * 2.0, 1.0)
		var f := lerpf(330.0, 240.0, u)
		return (fmod(t * f, 1.0) - 0.5) * sin(t * 1150.0 * TAU) * 1.3 * sin(PI * minf(u * 1.35, 1.0))), -3)
	var mo := {"p": 0.0}
	_shots["horn3"] = _player(_wav(1.25, func(_t2, k):
		mo.p += lerpf(150.0, 215.0, sin(PI * minf(k * 1.3, 1.0))) * (1.0 + 0.02 * sin(k * 60.0)) / RATE
		var p: float = mo.p * TAU
		return (sin(p) * 0.4 + sin(2 * p) * 0.3 * smoothstep(0.1, 0.4, k) + sin(3 * p) * 0.22 + sin(5 * p) * 0.1) * 0.75 * smoothstep(0.0, 0.12, k) * smoothstep(1.0, 0.75, k)), -3)
	_shots["horn4"] = _player(_wav(1.2, func(t, k):
		var f := 440.0 if fmod(k * 2.0, 1.0) < 0.5 else 587.0
		return (sin(t * f * TAU) + 0.35 * sin(t * f * 3.0 * TAU)) * 0.32 * smoothstep(1.0, 0.95, k)), -4)
	_shots["horn5"] = _player(_tune([[523, 1], [523, 1], [659, 1], [784, 2], [659, 1], [1047, 3]], 0.11), -4)
	_shots["win"] = _player(_tune([[523, 1], [523, 1], [523, 1], [698, 3], [784, 2], [698, 1], [880, 2], [1047, 5]], 0.13), -3)
	_shots["end"] = _player(_tune([[392, 2], [494, 2], [587, 2], [784, 4]], 0.12), -5)
	var cr := {"y": 0.0}
	_shots["crowd"] = _player(_wav(2.6, func(t, k):
		cr.y += (randf_range(-1, 1) - cr.y) * 0.3
		return cr.y * 0.6 * smoothstep(0.0, 0.15, k) * pow(1.0 - k, 0.8) * (0.7 + 0.3 * sin(t * 23.0) * sin(t * 7.0))), -8)

## Petite fanfare : [note en Hz, durée en temps].
func _tune(notes: Array, beat: float) -> AudioStreamWAV:
	var total := 0.0
	for n in notes: total += n[1]
	return _wav(total * beat, func(t, _k):
		var at := 0.0
		for n in notes:
			var l: float = n[1] * beat
			if t < at + l:
				var u: float = (t - at) / l
				var p: float = t * n[0] * TAU
				return (sin(p) + 0.5 * sin(2 * p) + 0.33 * sin(3 * p) + 0.2 * sin(4 * p)) * 0.26 * minf(u * 14.0, 1.0) * (1.0 - u * 0.75)
			at += l
		return 0.0)

## Klaxon d'une voiture : celui d'origine a une hauteur propre à chaque modèle.
func honk(l: Dictionary) -> void:
	if l.horn > 0:
		shot("horn%d" % l.horn)
	else:
		shot("horn", {"citadine": 1.25, "buggy": 0.95, "muscle": 0.75, "kart": 1.6, "glaces": 1.45, "police": 1.1}[l.kind])

func shot(n: String, pitch := 1.0) -> void:
	if _shots.has(n):
		_shots[n].pitch_scale = pitch
		_shots[n].play()

func drive(speed: float, drifting: bool, on: bool) -> void:
	if on and not _engine.playing:
		_engine.play()
		_tyre.play()
	elif not on and _engine.playing:
		_engine.stop()
		_tyre.stop()
	_engine.pitch_scale = 0.7 + speed * 0.085
	_engine.volume_db = -15.0
	_tyre.volume_db = lerpf(_tyre.volume_db, -14.0 if drifting else -70.0, 0.25)
