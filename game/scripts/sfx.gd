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
