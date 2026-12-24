class_name GarageUi
extends PanelContainer
## Le garage : choisir une voiture et la personnaliser. La voiture tourne à
## gauche de l'écran, on peut la faire pivoter du doigt.

var main
var _cars := {}
var _desc: Label
var _dots: Label
var _rows := {}              # clé -> boutons de choix
var _lines := {}

func _ready() -> void:
	add_theme_stylebox_override("panel", main._style(Color(0.12, 0.11, 0.17, 0.93), 30))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_right = -50
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size.x = 720
	add_child(v)
	var h := GridContainer.new()
	h.columns = 3
	h.add_theme_constant_override("h_separation", 10)
	h.add_theme_constant_override("v_separation", 8)
	v.add_child(h)
	for k: String in Models.KINDS:
		var b: Button = main._button(Models.NAMES[k], Color(0.22, 0.21, 0.3), func(): _pick_car(k))
		b.add_theme_font_size_override("font_size", 25)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
		_cars[k] = b
	_dots = _text(v, 25)
	_desc = _text(v, 22)
	_desc.add_theme_color_override("font_color", Color("ffd35a"))
	_line(v, "paint", "Peinture", Models.PAINTS)
	_line(v, "rim", "Jantes", Models.RIMS)
	_line(v, "wing", "Aileron", Models.WINGS)
	_line(v, "open", "Toit", ["Fermé", "Ouvert"])
	_line(v, "helmet", "Casque", Models.PAINTS)
	var end := HBoxContainer.new()
	end.add_theme_constant_override("separation", 10)
	v.add_child(end)
	var back: Button = main._button("Accueil", Color(0.3, 0.3, 0.38), func(): main._to_menu())
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end.add_child(back)
	var go: Button = main._button("Faire la course", Color("f57c1f"), func(): main.start_race(false))
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end.add_child(go)

func _text(p: Node, sz: int) -> Label:
	var l: Label = main._label(sz, p)
	l.add_theme_constant_override("outline_size", 0)
	return l

func _line(p: Node, key: String, title: String, opts: Array) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7 if opts[0] is Color else 10)
	p.add_child(h)
	_lines[key] = h
	var l := _text(h, 24)
	l.text = title
	l.custom_minimum_size.x = 112
	var btns: Array[Button] = []
	for i in opts.size():
		var b: Button = main._button("" if opts[i] is Color else opts[i], Color(0.22, 0.21, 0.3), func(): _choose(key, i))
		b.add_theme_font_size_override("font_size", 24)
		if opts[i] is Color:
			b.custom_minimum_size = Vector2(48, 58)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
		btns.append(b)
	_rows[key] = btns

func _pick_car(k: String) -> void:
	main.set_look(main.garage[k])
	main.sfx.shot("beep")
	refresh()

func _choose(key: String, i: int) -> void:
	var l: Dictionary = main.garage[main.chosen].duplicate()
	l[key] = i == 1 if key == "open" else i
	# changer le casque ouvre le toit, sinon on ne le verrait pas
	if key == "helmet":
		l.open = true
	main.set_look(l)
	main.sfx.shot("beep")
	refresh()

func _paint(b: Button, c: Color, on: bool) -> void:
	var s: StyleBoxFlat = main._style(c, 16)
	s.set_content_margin_all(10)
	if on:
		s.set_border_width_all(5)
		s.border_color = Color.WHITE
	for n in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(n, s)

func refresh() -> void:
	var l: Dictionary = main.garage[main.chosen]
	for k in _cars:
		_paint(_cars[k], Models.paint_of(main.garage[k]).darkened(0.3), k == l.kind)
	var st: Dictionary = Models.STATS[l.kind]
	var t := []
	for i in 3:
		t.append(["Vitesse ", "Adhérence ", "Drift "][i] + "●".repeat(st.dots[i]) + "○".repeat(3 - st.dots[i]))
	_dots.text = "     ".join(t)
	_desc.text = st.txt
	for key in _rows:
		var cur := int(l[key])
		for i in _rows[key].size():
			var c := Color("8a4fd0") if i == cur else Color(0.22, 0.21, 0.3)
			if key == "paint":
				c = Models.COLORS[l.kind] if i == 0 else Models.PAINTS[i]
			elif key == "helmet":
				c = Models.HELMETS[l.kind] if i == 0 else Models.PAINTS[i]
			_paint(_rows[key][i], c, i == cur)
	# le buggy et le kart sont toujours ouverts
	_lines["open"].visible = l.kind in ["citadine", "muscle"]
	# vitres fermées : pas de pilote à habiller
	_lines["helmet"].visible = not l.kind in ["glaces", "police"]
