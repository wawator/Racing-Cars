class_name Pads
extends Control
## Commandes tactiles : volant au pouce gauche, drift au pouce droit.
## Le clavier (flèches + espace) marche aussi, pour les essais sur ordinateur.

var buttons := false        # vrai : deux flèches à la place du volant
var height := 0.7           # hauteur du centre du volant (0 = haut de l'écran)
var reach := 100.0          # distance du pouce pour braquer à fond
var active := false
var car: Car
var item := ""               # surprise en réserve
var has_items := false

var armed := false            # canon ou bazooka en service
signal used
signal honked
var _touch := not Ordi.here()   # sur ordinateur, le volant n'apparaît qu'au premier toucher
var _left := -1
var _right := -1
var _fire := -1
var _now := Vector2.ZERO
var _origin := 0.0          # x du pouce quand le volant est droit
var _steer := 0.0

const RADIUS := 112.0
const TURN := 1.5            # rotation dessinée à fond, en radians

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func wheel_center() -> Vector2:
	return Vector2(maxf(size.x * 0.16, RADIUS + 50.0), size.y * height)

func item_center() -> Vector2:
	return Vector2(size.x - 165, minf(size.y * height + 20, size.y - 130) - 205)

func fire_center() -> Vector2:
	return Vector2(size.x - 165, minf(size.y * height + 20, size.y - 130)) + Vector2(-196, 22)

func horn_center() -> Vector2:
	return item_center() + Vector2(-190, 6)

func _unhandled_key_input(e: InputEvent) -> void:
	if active and e.is_pressed() and not e.is_echo() and e.is_action("ui_up"):
		used.emit()

func release_all() -> void:
	_left = -1
	_right = -1
	_fire = -1
	_steer = 0.0

## _unhandled_input : les boutons de l'interface passent avant les pouces.
func _unhandled_input(e: InputEvent) -> void:
	if not active:
		return
	if e is InputEventScreenTouch:
		_touch = true
		if e.pressed and has_items and e.position.distance_to(item_center()) < 92.0:
			used.emit()
		elif e.pressed and armed and _fire == -1 and e.position.distance_to(fire_center()) < 92.0:
			_fire = e.index
		elif e.pressed and e.position.distance_to(horn_center()) < 56.0:
			honked.emit()
		elif e.pressed:
			if e.position.x < size.x * 0.5:
				if _left == -1:
					_left = e.index
					_now = e.position
					_origin = e.position.x - _steer * reach
			elif _right == -1:
				_right = e.index
		else:
			if e.index == _left:
				_left = -1
			if e.index == _right:
				_right = -1
			if e.index == _fire:
				_fire = -1
	elif e is InputEventScreenDrag and e.index == _left:
		_now = e.position
		_push()

## Pousser le pouce vers la gauche ou la droite fait tourner le volant,
## où que le pouce soit posé. L'origine suit : inverser reste immédiat.
func _push() -> void:
	var d := (_now.x - _origin) / reach
	if absf(d) > 1.0:
		_origin = _now.x - signf(d) * reach
		d = signf(d)
	_steer = d

func steer() -> float:
	var k := Input.get_axis("ui_left", "ui_right")
	if buttons:
		if _left != -1:
			k = -1.0 if _now.x < size.x * 0.17 else 1.0
	elif k == 0.0:
		k = signf(_steer) * pow(absf(_steer), 1.15)
	return clampf(k, -1, 1)

func drift() -> bool:
	return _right != -1 or Input.is_action_pressed("ui_accept")

## Tir : le doigt peut rester posé.
func fire() -> bool:
	return _fire != -1 or Input.is_physical_key_pressed(KEY_F) or Input.is_physical_key_pressed(KEY_CTRL)

func _process(dt: float) -> void:
	# pouce levé : le volant revient tout seul au centre
	if _left == -1:
		_steer = move_toward(_steer, 0.0, dt * 7.0)
	queue_redraw()

func _draw() -> void:
	if not active or car == null:
		return
	var w := Color(1, 1, 1, 0.16)
	var h := Color(1, 1, 1, 0.42)
	if not _touch:
		pass
	elif buttons:
		for s: int in [-1, 1]:
			var c := Vector2(size.x * (0.1 if s < 0 else 0.24), size.y * height + 40)
			var on := signf(steer()) == s
			draw_circle(c, 74, h if on else w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 34, 0), c + Vector2(-s * 20, -34), c + Vector2(-s * 20, 34)]), Color(0.1, 0.1, 0.14, 0.7))
	else:
		_draw_wheel()
	# bouton de drift, avec la charge du turbo autour
	var d := Vector2(size.x - 165, minf(size.y * height + 20, size.y - 130))
	draw_circle(d, 84, h if drift() else w)
	draw_arc(d, 84, 0, TAU, 64, Color(1, 1, 1, 0.45), 3, true)
	var f := get_theme_default_font()
	draw_string(f, d + Vector2(-80, 12), "DRIFT" if _touch else "ESPACE", HORIZONTAL_ALIGNMENT_CENTER, 160, 30, Color(1, 1, 1, 0.85))
	if _touch:
		var o := horn_center()
		draw_circle(o, 44, w)
		draw_arc(o, 44, 0, TAU, 40, Color(1, 1, 1, 0.3), 3, true)
		draw_texture_rect(Deco.icon("klaxon"), Rect2(o - Vector2.ONE * 33, Vector2.ONE * 66), false, Color(1, 1, 1, 0.85))
	if armed:
		var g: Dictionary = Weapons.GUNS[car.look.gun]
		var b := fire_center()
		var ready := car.shells > 0 and car.ko <= 0.0
		draw_circle(b, 78, Color(1.0, 0.36, 0.2, 0.62 if _fire != -1 else 0.4) if ready else Color(0.2, 0.2, 0.24, 0.35))
		draw_arc(b, 78, 0, TAU, 56, Color(1, 1, 1, 0.45), 3, true)
		draw_texture_rect(Deco.icon(g.icon), Rect2(b - Vector2.ONE * 54, Vector2.ONE * 108), false, Color(1, 1, 1, 1.0 if ready else 0.4))
		if not _touch:
			draw_string(f, b + Vector2(-80, 104), "F", HORIZONTAL_ALIGNMENT_CENTER, 160, 22, Color(1, 1, 1, 0.85))
		# munitions autour du bouton, la suivante se remplit
		var part: float = TAU / g.shells
		for i in g.shells:
			var from: float = -PI / 2 + part * i + 0.07
			var full := 1.0 if i < car.shells else car.load if i == car.shells else 0.0
			draw_arc(b, 91, from, from + part - 0.14, 16, Color(0, 0, 0, 0.35), 10, true)
			if full > 0.02:
				draw_arc(b, 91, from, from + (part - 0.14) * full, 16, Color("ffc42e") if full == 1.0 else Color(1, 1, 1, 0.6), 7, true)
	if has_items:
		var p := item_center()
		draw_circle(p, 70, Color(1, 1, 1, 0.34) if item != "" else Color(1, 1, 1, 0.08))
		draw_arc(p, 70, 0, TAU, 48, Color(1, 0.82, 0.3, 0.95) if item != "" else Color(1, 1, 1, 0.25), 5 if item != "" else 3, true)
		if item != "":
			var k := 118.0 + 7.0 * sin(Time.get_ticks_msec() * 0.007)
			draw_texture_rect(Deco.icon(item), Rect2(p - Vector2.ONE * k / 2, Vector2.ONE * k), false)
			if not _touch:
				draw_string(f, p + Vector2(-80, 98), "FLÈCHE HAUT", HORIZONTAL_ALIGNMENT_CENTER, 160, 20, Color(1, 1, 1, 0.85))
	if car.drifting:
		var full: float = Car.LEVEL_TIMES[2]
		var c: Color = Car.COLORS[car.level]
		c.a = 1.0
		draw_arc(d, 100, -PI / 2, -PI / 2 + TAU * clampf(car.charge / full, 0.01, 1), 48, c, 12, true)
		for t: float in Car.LEVEL_TIMES:
			var v := Vector2.from_angle(-PI / 2 + TAU * t / full)
			draw_line(d + v * 91, d + v * 109, Color(1, 1, 1, 0.9), 3, true)

## Volant (image Higgsfield), un peu transparent pour laisser voir la piste derrière.
func _draw_wheel() -> void:
	draw_set_transform(wheel_center(), steer() * TURN)
	draw_texture_rect(Deco.icon("volant"), Rect2(-Vector2.ONE * RADIUS, Vector2.ONE * RADIUS * 2.0), false, Color(1, 1, 1, 0.92 if _left != -1 else 0.72))
	draw_set_transform(Vector2.ZERO)
