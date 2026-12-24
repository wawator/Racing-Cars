class_name Ordi
extends Node
## Version ordinateur : plein écran, Échap, et image allégée toute seule sur les petits PC.

## Finesse de l'image et taille des ombres (0 = sans ombres), du plus beau au plus rapide.
const LEVELS := [[1.0, 2048], [0.8, 2048], [0.65, 1024], [0.5, 0]]

var main: Node3D
var level := 1
var _t := 0.0
var _n := 0
var _blobs := []             # ombres simples sous les voitures
var _note: Label             # annonces du temps de jeu (jeu lancé depuis un autre, avec --temps=secondes)

static func here() -> bool:
	return not OS.has_feature("mobile")

func _init(m: Node3D) -> void:
	main = m

func _ready() -> void:
	if OS.has_feature("template"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		DisplayServer.window_move_to_foreground()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--temps="):
			_limit(float(a.get_slice("=", 1)))
	set_process(RenderingServer.get_current_rendering_method() == "gl_compatibility")
	if is_processing():
		var f := ConfigFile.new()
		if f.load("user://image.cfg") == OK:
			level = clampi(f.get_value("image", "niveau", 1), 0, LEVELS.size() - 1)
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		_apply()

## Temps de jeu limité : on prévient à 5 minutes, à 1 minute, puis le jeu se ferme.
func _limit(sec: float) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_note = main._label(44, layer)
	_note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_note.offset_top = 40
	_note.add_theme_stylebox_override("normal", main._style(Color("c2410c")))
	_note.hide()
	for m in [5, 1]:
		if sec > m * 60.0 + 20.0:
			_at(sec - m * 60.0, _say.bind("Encore 5 minutes de jeu !" if m == 5 else "Plus qu'une minute de jeu !"))
	_at(maxf(sec - 5.0, 0.0), _say.bind("C'est fini ! À bientôt !"))
	_at(sec, get_tree().quit)

func _at(sec: float, f: Callable) -> void:
	get_tree().create_timer(sec, true, false, true).timeout.connect(f)

func _say(t: String) -> void:
	_note.text = t
	_note.reset_size()
	_note.show()
	await get_tree().create_timer(6.0, true, false, true).timeout
	if _note.text == t:
		_note.hide()

func _apply() -> void:
	get_viewport().scaling_3d_scale = LEVELS[level][0]
	var shadow: int = LEVELS[level][1]
	if shadow > 0:
		RenderingServer.directional_shadow_atlas_set_size(shadow, true)
	main.sun.shadow_enabled = shadow > 0
	if shadow == 0 and _blobs.is_empty():
		for c: Car in main.cars:
			var q := QuadMesh.new()
			q.size = Vector2(2.7, 3.9)
			_blobs.append(Models.part(c, q, Scenery.shade_mat(), Vector3(0, 0.1, 0), Vector3.ONE, Vector3(-PI / 2, 0, 0)))
	# ce moteur d'image additionne la lumière autrement quand il y a des ombres
	main.sun.light_energy = 0.27 if shadow > 0 else 0.8
	main.env.ambient_light_energy = 0.42 if shadow > 0 else 0.5

## Trop saccadé pendant 3 secondes de course : on allège d'un cran, et on s'en souvient.
func _process(dt: float) -> void:
	if main.state != main.RACE or level == LEVELS.size() - 1:
		_t = 0.0
		_n = 0
		return
	_t += dt
	_n += 1
	if _t < 3.0:
		return
	if _n / _t < 40.0:
		level += 1
		_apply()
		var f := ConfigFile.new()
		f.set_value("image", "niveau", level)
		f.save("user://image.cfg")
	_t = 0.0
	_n = 0

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and e.is_action("ui_cancel"):
		main.back(false)
		get_viewport().set_input_as_handled()
