class_name Sfx
extends Node
## Sons du jeu, préparés par tools/sons.py dans assets/sons.

const DIR := "res://assets/sons/"
## nom dans le jeu : [fichier, volume en dB]
const SHOTS := {
	"beep": ["clic", -7], "count": ["bip", -6], "go": ["depart", -6], "best": ["record", -6],
	"level1": ["cran1", -9], "level2": ["cran2", -8], "level3": ["cran3", -7],
	"boost": ["turbo", -5], "bump": ["choc", -5], "slip": ["banane", -7], "splat": ["ketchup", -3],
	"pop": ["popcorn", -4], "bubble": ["bulle", -7], "box": ["boite", -7], "coin": ["piece", -13], "buy": ["achat", -4],
	"horn": ["klaxon", -7], "horn1": ["pouet", -6], "horn2": ["canard", -4], "horn3": ["vache", -5], "horn4": ["pinpon", -7], "horn5": ["fanfare", -6],
	"canon": ["canon", -6], "bazooka": ["bazooka", -5], "explosion": ["explosion", -2], "impact": ["impact", -6],
	"win": ["victoire", -4], "end": ["arrivee", -7], "crowd": ["public", -6],
}
var _engine: AudioStreamPlayer
var _tyre: AudioStreamPlayer
var _music: AudioStreamPlayer
var _fade: Tween
var _shots := {}

func _player(file: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load(DIR + file)
	p.volume_db = db
	add_child(p)
	return p

func _ready() -> void:
	_engine = _player("moteur.wav", -80)
	_tyre = _player("pneus.wav", -80)
	for p in [_engine, _tyre]:
		var w: AudioStreamWAV = p.stream
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = int(w.get_length() * w.mix_rate)
	_music = _player("musique.ogg", -80)
	(_music.stream as AudioStreamOggVorbis).loop = true
	for n in SHOTS:
		_shots[n] = _player(SHOTS[n][0] + ".wav", SHOTS[n][1])
		# deux pièces ou deux chocs rapprochés ne se coupent plus la parole
		_shots[n].max_polyphony = 1 if n.begins_with("horn") else 3

## Le volume glisse doucement d'un écran à l'autre.
func sing(on: bool, db: float, pitch: float) -> void:
	if not is_node_ready():
		return
	if on and not _music.playing:
		_music.volume_db = -40.0
		_music.play()
	elif not on:
		_music.stop()
		return
	_music.pitch_scale = pitch
	if _fade: _fade.kill()
	_fade = create_tween()
	_fade.tween_property(_music, "volume_db", db, 0.5)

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
	_engine.volume_db = -19.0
	_tyre.volume_db = lerpf(_tyre.volume_db, -19.0 if drifting else -70.0, 0.25)
