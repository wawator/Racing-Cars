extends Node3D
## Contre-la-montre : décompte, tours, meilleur temps, menu de réglages.

enum { MENU, COUNT, RACE, PAUSE }
const SAVE := "user://reglages.cfg"
const DEFAULTS := {"vitesse": 20.0, "direction": 2.0, "glisse": 1.5, "zoom": 1.2, "suivre": true, "boutons": false,
	"commandes_y": 0.7, "course_pouce": 100.0, "son": true}

var cfg := DEFAULTS.duplicate()
var best := 0.0
var state := MENU
var track: Track
var car: Car
var pads: Pads
var sfx: Sfx
var cam: Camera3D
var count := 0.0
var lap_time := 0.0
var lap := 1
var gate := 0
var _yaw := 0.0
var _focus := Vector3.ZERO
var _shake := 0.0

var _time: Label
var _info: Label
var _big: Label
var _panel: PanelContainer
var _resume: Button
var _pause: Button
var _sliders := {}

func _ready() -> void:
	_load()
	_world()
	track = Track.new()
	add_child(track)
	add_child(Scenery.new())
	car = Car.new()
	car.track = track
	add_child(car)
	sfx = Sfx.new()
	add_child(sfx)
	car.boosted.connect(func(_l): sfx.shot("boost"); _buzz(45))
	car.level_up.connect(func(l): sfx.shot("level%d" % l); _buzz(14))
	car.bumped.connect(func(s): sfx.shot("bump"); _buzz(25); _shake = minf(s * 0.04, 0.4))
	_ui()
	_apply_cfg()
	car.place(track.size() - 8)
	_snap_camera()

func _buzz(ms: int) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

func _world() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("9cc4bd")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("cfdcf5")
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_color = Color("ffe7c2")
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 95.0
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 38
	cam.far = 400
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)

# ---------------------------------------------------------------- course

func start_race() -> void:
	car.place(track.size() - 8)
	_snap_camera()
	pads.release_all()
	lap = 1
	lap_time = 0.0
	gate = 0
	count = 3.0
	sfx.shot("beep")
	_set_state(COUNT)

func _set_state(s: int) -> void:
	state = s
	var menu := s == MENU or s == PAUSE
	_panel.visible = menu
	_resume.visible = s == PAUSE
	_pause.visible = not menu
	_time.visible = not menu
	_info.visible = not menu
	pads.active = not menu
	if menu:
		pads.release_all()
		_big.text = ""

func _physics_process(dt: float) -> void:
	match state:
		COUNT:
			var before := ceili(count)
			count -= dt
			if count <= 0.0:
				_set_state(RACE)
				sfx.shot("go")
				_flash("GO !", 0.7)
			else:
				_big.text = str(ceili(count))
				if ceili(count) != before:
					sfx.shot("beep")
		RACE:
			car.step(dt, pads.steer(), pads.drift())
			lap_time += dt
			_laps()
			if car.wrong_time > 1.6:
				car.place(car.idx)
	sfx.drive(car.speed, car.drifting, bool(cfg.son) and (state == RACE or state == COUNT))

## Trois portes à passer dans l'ordre : impossible de tricher sur la ligne.
func _laps() -> void:
	var f := float(car.idx) / track.size()
	if gate < 3 and f > (gate + 1) * 0.25 and f < (gate + 1) * 0.25 + 0.2:
		gate += 1
	elif gate == 3 and f < 0.2:
		gate = 0
		var txt := "Tour %d   %s" % [lap, fmt(lap_time)]
		if best <= 0.0 or lap_time < best:
			best = lap_time
			_save()
			txt = "MEILLEUR TOUR   " + fmt(lap_time)
			sfx.shot("best")
		_flash(txt, 2.0)
		lap += 1
		lap_time = 0.0

static func fmt(t: float) -> String:
	return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]

func _flash(t: String, sec: float) -> void:
	_big.text = t
	get_tree().create_timer(sec).timeout.connect(func():
		if _big.text == t:
			_big.text = "")

# ---------------------------------------------------------------- caméra

func _snap_camera() -> void:
	_focus = Vector3(car.pos.x, 0, car.pos.y)
	_yaw = car.vel_angle + PI if cfg.suivre else 0.0

func _process(dt: float) -> void:
	var p := car.get_global_transform_interpolated().origin
	p.y = 0
	# à l'arrêt en pause, la caméra se recentre au lieu d'anticiper
	var v := Car.dir(car.vel_angle) * (0.0 if state == PAUSE else car.speed)
	var want := p + Vector3(v.x, 0, v.y) * 0.22
	_focus = _focus.lerp(want, 1.0 - exp(-7.0 * dt))
	_yaw = lerp_angle(_yaw, car.vel_angle + PI if cfg.suivre else 0.0, 1.0 - exp(-3.5 * dt))
	_shake = move_toward(_shake, 0.0, dt * 1.5)
	var off := (Vector3(0, 18, 13) if cfg.suivre else Vector3(0, 23, 15)) * float(cfg.zoom)
	cam.position = _focus + off.rotated(Vector3.UP, _yaw) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * _shake
	cam.look_at(_focus - Vector3(0, 0, 1).rotated(Vector3.UP, _yaw) * 1.5)
	cam.fov = lerpf(cam.fov, 42.0 if car.boost > 0.0 else 38.0, 1.0 - exp(-6.0 * dt))
	_time.text = fmt(lap_time)
	_info.text = "Tour %d    Record %s" % [lap, fmt(best) if best > 0.0 else "--"]

# ---------------------------------------------------------------- interface

func _label(sz: int, parent: Node) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.1, 0.16))
	l.add_theme_constant_override("outline_size", int(sz * 0.3))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _style(c: Color, r := 22) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_content_margin_all(14)
	return s

func _button(t: String, c: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_stylebox_override("normal", _style(c))
	b.add_theme_stylebox_override("hover", _style(c))
	b.add_theme_stylebox_override("pressed", _style(c.darkened(0.2)))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

func _ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	pads = Pads.new()
	pads.car = car
	ui.add_child(pads)
	_time = _label(52, ui)
	_time.position = Vector2(60, 18)
	_info = _label(26, ui)
	_info.position = Vector2(62, 84)
	_big = _label(84, ui)
	_big.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_big.offset_top = 130
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause = _button("II", Color(0.1, 0.1, 0.15, 0.55), func(): _set_state(PAUSE))
	_pause.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_pause.offset_left = -140
	_pause.offset_right = -60
	_pause.offset_top = 24
	_pause.offset_bottom = 98
	ui.add_child(_pause)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _style(Color(0.12, 0.11, 0.17, 0.93), 30))
	ui.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 36)
	_panel.add_child(row)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 14)
	left.custom_minimum_size.x = 400
	row.add_child(left)
	_label(46, left).text = "MINI DRIFT"
	var help := _label(22, left)
	help.add_theme_constant_override("outline_size", 0)
	help.text = "La voiture accélère toute seule.\nPouce gauche : pousse à gauche ou à droite.\nPouce droit : tiens DRIFT en tournant,\npuis lâche pour déclencher le turbo.\nPlus c'est long, plus il est puissant."
	_slider(left, "commandes_y", "Position volant", 0.4, 0.8, 0.01)
	_slider(left, "course_pouce", "Course du pouce", 50, 180, 5)
	_resume = _button("Reprendre", Color("2f9e5b"), func(): _set_state(RACE if count <= 0.0 else COUNT))
	left.add_child(_resume)
	left.add_child(_button("Nouvelle course", Color("f57c1f"), start_race))

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.custom_minimum_size.x = 520
	row.add_child(right)
	_slider(right, "vitesse", "Vitesse", 12, 26, 0.5)
	_slider(right, "direction", "Direction", 1.2, 3.0, 0.1)
	_slider(right, "glisse", "Glisse", 0.5, 2.0, 0.1)
	_slider(right, "zoom", "Recul caméra", 0.6, 1.6, 0.1)
	_check(right, "suivre", "Caméra derrière la voiture")
	_check(right, "boutons", "Deux flèches au lieu du volant")
	_check(right, "son", "Son")
	right.add_child(_button("Réglages d'origine", Color(0.3, 0.3, 0.38), func():
		cfg = DEFAULTS.duplicate()
		for k in _sliders:
			if _sliders[k] is HSlider:
				_sliders[k].value = cfg[k]
			else:
				_sliders[k].button_pressed = cfg[k]
		_apply_cfg()))
	_set_state(MENU)

static func _num(x: float, st: float) -> String:
	return ("%.2f" if st < 0.1 else ("%.1f" if st < 5 else "%.0f")) % x

func _slider(p: Node, key: String, title: String, lo: float, hi: float, st: float) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	var l := _label(24, h)
	l.add_theme_constant_override("outline_size", 0)
	l.text = title
	l.custom_minimum_size.x = 170
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = st
	s.value = cfg[key]
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(250, 48)
	var dot := GradientTexture2D.new()
	dot.width = 44
	dot.height = 44
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.9, 1.0])
	g.colors = PackedColorArray([Color("ff9a44"), Color("f57c1f"), Color(0.96, 0.49, 0.12, 0)])
	dot.gradient = g
	for n in ["grabber", "grabber_highlight"]:
		s.add_theme_icon_override(n, dot)
	h.add_child(s)
	var v := _label(24, h)
	v.add_theme_constant_override("outline_size", 0)
	v.text = _num(cfg[key], st)
	s.value_changed.connect(func(x):
		cfg[key] = x
		v.text = _num(x, st)
		_apply_cfg())
	_sliders[key] = s

## Interrupteur : un gros bouton OUI / NON, plus sûr au doigt.
func _check(p: Node, key: String, title: String) -> void:
	var c := _button("", Color(0.22, 0.21, 0.3), Callable())
	c.toggle_mode = true
	c.alignment = HORIZONTAL_ALIGNMENT_LEFT
	c.add_theme_font_size_override("font_size", 24)
	c.add_theme_stylebox_override("pressed", _style(Color("2f7d56")))
	c.add_theme_stylebox_override("hover_pressed", _style(Color("2f7d56")))
	c.toggled.connect(func(on):
		cfg[key] = on
		c.text = title + ("  :  OUI" if on else "  :  NON")
		_apply_cfg())
	c.set_pressed_no_signal(cfg[key])
	c.text = title + ("  :  OUI" if cfg[key] else "  :  NON")
	p.add_child(c)
	_sliders[key] = c

func _apply_cfg() -> void:
	car.top_speed = cfg.vitesse
	car.turn_rate = cfg.direction
	car.slide = cfg.glisse
	pads.buttons = cfg.boutons
	pads.height = cfg.commandes_y
	pads.reach = cfg.course_pouce
	_save()

func _load() -> void:
	var f := ConfigFile.new()
	if f.load(SAVE) == OK:
		best = f.get_value("jeu", "record", 0.0)
		for k in DEFAULTS:
			cfg[k] = f.get_value("reglages", k, DEFAULTS[k])

func _save() -> void:
	var f := ConfigFile.new()
	f.set_value("jeu", "record", best)
	for k in cfg:
		f.set_value("reglages", k, cfg[k])
	f.save(SAVE)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if state == RACE or state == COUNT:
			_set_state(PAUSE)
		else:
			get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED and (state == RACE or state == COUNT):
		_set_state(PAUSE)
