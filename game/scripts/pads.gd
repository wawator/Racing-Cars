class_name Pads
extends Control
## Commandes tactiles : pouce gauche = direction, pouce droit = drift.
## Le clavier (flèches + espace) marche aussi, pour les essais sur ordinateur.

var buttons := false        # faux : glisser le pouce ; vrai : deux flèches
var active := false
var car: Car
var _left := -1
var _right := -1
var _origin := Vector2.ZERO
var _now := Vector2.ZERO

const REACH := 95.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func release_all() -> void:
	_left = -1
	_right = -1

## _unhandled_input : les boutons de l'interface passent avant les pouces.
func _unhandled_input(e: InputEvent) -> void:
	if not active:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.position.x < size.x * 0.5:
				if _left == -1:
					_left = e.index
					_origin = e.position
					_now = e.position
			elif _right == -1:
				_right = e.index
		else:
			if e.index == _left:
				_left = -1
			if e.index == _right:
				_right = -1
	elif e is InputEventScreenDrag and e.index == _left:
		_now = e.position
		# l'origine suit le pouce : inverser la direction reste immédiat
		if not buttons and absf(_now.x - _origin.x) > REACH:
			_origin.x = _now.x - signf(_now.x - _origin.x) * REACH

func steer() -> float:
	var k := Input.get_axis("ui_left", "ui_right")
	if _left != -1:
		if buttons:
			k = -1.0 if _now.x < size.x * 0.17 else 1.0
		else:
			var d := (_now.x - _origin.x) / REACH
			k = signf(d) * pow(clampf(absf(d), 0, 1), 1.2)
	return clampf(k, -1, 1)

func drift() -> bool:
	return _right != -1 or Input.is_action_pressed("ui_accept")

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	if not active or car == null:
		return
	var w := Color(1, 1, 1, 0.22)
	var h := Color(1, 1, 1, 0.6)
	if buttons:
		for s: int in [-1, 1]:
			var c := Vector2(size.x * (0.1 if s < 0 else 0.24), size.y - 125)
			var on := signf(steer()) == s
			draw_circle(c, 74, h if on else w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 34, 0), c + Vector2(-s * 20, -34), c + Vector2(-s * 20, 34)]), Color(0.1, 0.1, 0.14, 0.7))
	else:
		var o := _origin if _left != -1 else Vector2(size.x * 0.16, size.y - 125)
		draw_line(o - Vector2(REACH, 0), o + Vector2(REACH, 0), w, 16, true)
		draw_circle(o + Vector2(steer() * REACH, 0), 44, h if _left != -1 else w)
	# bouton de drift, avec la charge du turbo autour
	var d := Vector2(size.x - 165, size.y - 145)
	draw_circle(d, 86, h if drift() else w)
	var f := get_theme_default_font()
	draw_string(f, d + Vector2(-80, 12), "DRIFT", HORIZONTAL_ALIGNMENT_CENTER, 160, 34, Color(0.1, 0.1, 0.14, 0.85))
	if car.drifting:
		var full: float = Car.LEVEL_TIMES[2]
		var c: Color = Car.COLORS[car.level]
		c.a = 1.0
		draw_arc(d, 104, -PI / 2, -PI / 2 + TAU * clampf(car.charge / full, 0.01, 1), 48, c, 16, true)
		for t: float in Car.LEVEL_TIMES:
			var v := Vector2.from_angle(-PI / 2 + TAU * t / full)
			draw_line(d + v * 94, d + v * 114, Color(1, 1, 1, 0.9), 3, true)
