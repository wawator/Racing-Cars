class_name Pads
extends Control
## Commandes tactiles : volant au pouce gauche, drift au pouce droit.
## Le clavier (flèches + espace) marche aussi, pour les essais sur ordinateur.

var buttons := false        # vrai : deux flèches à la place du volant
var height := 0.56          # hauteur du centre du volant (0 = haut de l'écran)
var lock := 75.0            # degrés à tourner pour braquer à fond
var active := false
var car: Car
var _left := -1
var _right := -1
var _now := Vector2.ZERO
var _angle := 0.0           # rotation du volant, en radians

const RADIUS := 142.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func wheel_center() -> Vector2:
	return Vector2(maxf(size.x * 0.16, RADIUS + 50.0), size.y * height)

func release_all() -> void:
	_left = -1
	_right = -1
	_angle = 0.0

## _unhandled_input : les boutons de l'interface passent avant les pouces.
func _unhandled_input(e: InputEvent) -> void:
	if not active:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.position.x < size.x * 0.5:
				if _left == -1:
					_left = e.index
					_now = e.position
			elif _right == -1:
				_right = e.index
		else:
			if e.index == _left:
				_left = -1
			if e.index == _right:
				_right = -1
	elif e is InputEventScreenDrag and e.index == _left:
		_turn(e.position)
		_now = e.position

## Le volant suit le pouce : on ajoute l'angle parcouru autour du centre.
func _turn(to: Vector2) -> void:
	var a := _now - wheel_center()
	var b := to - wheel_center()
	# tout près du moyeu l'angle n'a plus de sens
	if a.length() < 28.0 or b.length() < 28.0:
		return
	var m := deg_to_rad(lock)
	_angle = clampf(_angle + a.angle_to(b), -m, m)

func steer() -> float:
	var k := Input.get_axis("ui_left", "ui_right")
	if buttons:
		if _left != -1:
			k = -1.0 if _now.x < size.x * 0.17 else 1.0
	elif k == 0.0:
		k = _angle / deg_to_rad(lock)
	return clampf(k, -1, 1)

func drift() -> bool:
	return _right != -1 or Input.is_action_pressed("ui_accept")

func _process(dt: float) -> void:
	# pouce levé : le volant revient tout seul au centre
	if _left == -1:
		_angle = move_toward(_angle, 0.0, deg_to_rad(lock) * dt * 7.0)
	queue_redraw()

func _draw() -> void:
	if not active or car == null:
		return
	var w := Color(1, 1, 1, 0.22)
	var h := Color(1, 1, 1, 0.6)
	if buttons:
		for s: int in [-1, 1]:
			var c := Vector2(size.x * (0.1 if s < 0 else 0.24), size.y * height + 40)
			var on := signf(steer()) == s
			draw_circle(c, 74, h if on else w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 34, 0), c + Vector2(-s * 20, -34), c + Vector2(-s * 20, 34)]), Color(0.1, 0.1, 0.14, 0.7))
	else:
		_draw_wheel()
	# bouton de drift, avec la charge du turbo autour
	var d := Vector2(size.x - 175, size.y * height + 60)
	draw_circle(d, 92, h if drift() else w)
	var f := get_theme_default_font()
	draw_string(f, d + Vector2(-80, 12), "DRIFT", HORIZONTAL_ALIGNMENT_CENTER, 160, 34, Color(0.1, 0.1, 0.14, 0.85))
	if car.drifting:
		var full: float = Car.LEVEL_TIMES[2]
		var c: Color = Car.COLORS[car.level]
		c.a = 1.0
		draw_arc(d, 110, -PI / 2, -PI / 2 + TAU * clampf(car.charge / full, 0.01, 1), 48, c, 16, true)
		for t: float in Car.LEVEL_TIMES:
			var v := Vector2.from_angle(-PI / 2 + TAU * t / full)
			draw_line(d + v * 100, d + v * 120, Color(1, 1, 1, 0.9), 3, true)

func _draw_wheel() -> void:
	var held := _left != -1
	var al := 0.85 if held else 0.5
	var rim := Color(0.13, 0.13, 0.18, al)
	var grip := Color(0.96, 0.49, 0.12, al)
	var a := _angle if absf(steer()) == absf(_angle / deg_to_rad(lock)) else steer() * deg_to_rad(lock)
	draw_set_transform(wheel_center(), a)
	draw_circle(Vector2.ZERO, RADIUS + 14, Color(1, 1, 1, 0.12))
	for v: Vector2 in [Vector2(-1, 0.08), Vector2(1, 0.08), Vector2(0, 1)]:
		draw_line(v * 30, v * (RADIUS - 8), rim, 24)
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 72, rim, 32, true)
	# poignées orange et repère blanc en haut : on voit d'un coup d'œil le braquage
	draw_arc(Vector2.ZERO, RADIUS, PI - 0.45, PI + 0.45, 18, grip, 32, true)
	draw_arc(Vector2.ZERO, RADIUS, -0.45, 0.45, 18, grip, 32, true)
	draw_arc(Vector2.ZERO, RADIUS, -PI / 2 - 0.09, -PI / 2 + 0.09, 8, Color(1, 1, 1, al), 32, true)
	draw_circle(Vector2.ZERO, 40, grip)
	draw_set_transform(Vector2.ZERO)
