class_name Home
extends Control
## Écran de démarrage, puis accueil : logo et gros boutons à gauche, la voiture du joueur à droite.
## Toucher la voiture la fait sauter et klaxonner.

var main
var _splash: TextureRect
var _level: Button
var _map: Button
var _record: Label
var _logo: TextureRect
var _t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	# voile sombre à gauche, pour bien lire les boutons
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.1, 0.07, 0.16, 0.72), Color(0.1, 0.07, 0.16, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	var veil := _pic(self, gt)
	veil.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	veil.offset_right = 760

	_logo = _pic(self, load(Deco.DIR + "logo.png"))
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.position = Vector2(115, 8)
	_logo.size = Vector2(380, 302)
	_logo.pivot_offset = _logo.size / 2

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	v.position = Vector2(70, 318)
	v.size.x = 470
	v.add_child(_btn("JOUER", "f57c1f", "course", 48, 96, main.start_race.bind(false)))
	v.add_child(_btn("Championnat", "ffd35a", "coupe", 36, 80, main.open_cup))
	var a := _row(v)
	a.add_child(_btn("Garage", "8a4fd0", "garage", 30, 76, main.open_garage))
	a.add_child(_btn("Wi-Fi", "2f9e5b", "wifi", 30, 76, func(): main._open_lobby()))
	var b := _row(v)
	b.add_child(_btn("Chrono", "2f7fb8", "chrono", 30, 76, main.start_race.bind(true)))
	b.add_child(_btn("Réglages", "4d4d61", "reglages", 30, 76, func(): main._set_state(main.SETTINGS)))

	var r := VBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_END
	r.add_theme_constant_override("separation", 6)
	add_child(r)
	r.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	r.grow_horizontal = GROW_DIRECTION_BEGIN
	r.grow_vertical = GROW_DIRECTION_BEGIN
	r.offset_right = -60
	r.offset_bottom = -30
	_record = main._label(26, r)
	_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_map = _btn("", "2f9e5b", "course", 28, 76, func():
		main.next_map()
		refresh())
	_map.custom_minimum_size.x = 340
	r.add_child(_map)
	_level = _btn("", "2f7fb8", "volant", 28, 76, func():
		main.cfg.niveau = (int(main.cfg.niveau) + 1) % 3
		main._apply_cfg())
	_level.custom_minimum_size.x = 340
	r.add_child(_level)

	_splash = _pic(self, load(Deco.DIR + "demarrage.png"))
	_splash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_splash.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_splash.mouse_filter = MOUSE_FILTER_STOP
	_splash.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			leave_splash())
	get_tree().create_timer(2.6).timeout.connect(leave_splash)

func _pic(p: Node, t: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(r)
	return r

func _row(p: Node) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	return h

func _btn(t: String, c: String, ic: String, sz: int, high: float, cb: Callable) -> Button:
	var b: Button = main._button(t, Color(c), cb)
	b.add_theme_font_size_override("font_size", sz)
	b.icon = Deco.icon(ic)
	b.add_theme_constant_override("icon_max_width", int(high * 0.72))
	b.add_theme_constant_override("h_separation", 12)
	b.custom_minimum_size = Vector2(229, high)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	return b

func leave_splash() -> void:
	if _splash == null:
		return
	var s := _splash
	_splash = null
	s.mouse_filter = MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(s, "modulate:a", 0.0, 0.35)
	tw.tween_callback(s.queue_free)

func refresh() -> void:
	_map.text = "Carte : " + Track.MAPS[main.cfg.carte].name
	_level.text = "Robots : " + ["faciles", "normaux", "costauds"][main.cfg.niveau]
	_record.text = "Record du tour : " + main.fmt(main.best) if main.best > 0.0 else "Touche ta voiture !"

func _process(dt: float) -> void:
	_t += dt
	_logo.rotation = sin(_t * 1.6) * 0.018
	_logo.scale = Vector2.ONE * (1.0 + sin(_t * 2.3) * 0.012)
