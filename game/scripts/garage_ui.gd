class_name GarageUi
extends PanelContainer
## Le garage : choisir une voiture, la personnaliser et dépenser ses pièces.
## Un article fermé s'essaie d'abord sur la voiture, puis se débloque.

const TABS := ["Couleurs", "Pièces", "Armes", "Rigolo"]
const DARK := Color(0.22, 0.21, 0.3)
var main
var _cars := {}
var _desc: Label
var _dots: Label
var _rows := {}              # clé -> boutons de choix
var _lines := {}
var _pages: Array[VBoxContainer] = []
var _tabs: Array[Button] = []
var _go: Button
var _buy: Button
var _trying := []            # [clé, indice] de l'article essayé sans l'avoir

func _ready() -> void:
	add_theme_stylebox_override("panel", main._style(Color(0.12, 0.11, 0.17, 0.93), 30))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_right = -50
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size.x = 720
	add_child(v)
	var h := _grid(v, 3)
	for k: String in Models.KINDS:
		var b: Button = main._button(Models.NAMES[k], DARK, func(): _pick_car(k))
		b.add_theme_font_size_override("font_size", 25)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
		_cars[k] = b
	_dots = _text(v, 24)
	_desc = _text(v, 21)
	_desc.add_theme_color_override("font_color", Color("ffd35a"))
	var t := HBoxContainer.new()
	t.add_theme_constant_override("separation", 10)
	v.add_child(t)
	for i in TABS.size():
		var b: Button = main._button(TABS[i], DARK, func():
			main.sfx.shot("beep")
			show_tab(i))
		b.add_theme_font_size_override("font_size", 25)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_child(b)
		_tabs.append(b)
		var p := VBoxContainer.new()
		p.add_theme_constant_override("separation", 10)
		p.custom_minimum_size.y = 276
		v.add_child(p)
		_pages.append(p)
	_line(_pages[0], "paint", "Peinture", Models.PAINTS + Models.SPECIALS, 7)
	_line(_pages[0], "helmet", "Casque", Models.PAINTS, 7)
	_line(_pages[1], "rim", "Jantes", Models.RIMS, 3)
	_line(_pages[1], "wing", "Aileron", Models.WINGS, 3)
	_line(_pages[1], "open", "Ouvrant", ["Fermé", "Ouvert"], 3)
	_line(_pages[2], "gun", "Toit", Models.GUNS, 2)
	_line(_pages[2], "armor", "Blindage", Models.ARMORS, 2)
	_line(_pages[3], "hat", "Chapeau", Models.HATS, 4)
	_line(_pages[3], "horn", "Klaxon", Models.HORNS, 3)
	var end := HBoxContainer.new()
	end.add_theme_constant_override("separation", 10)
	v.add_child(end)
	var back: Button = main._button("Accueil", Color(0.3, 0.3, 0.38), func(): main._to_menu())
	_go = main._button("Faire la course", Color("f57c1f"), func(): main.start_race(false))
	_buy = main._button("", Color("ffd35a"), _purchase)
	_buy.icon = Deco.icon("piece")
	_buy.add_theme_constant_override("icon_max_width", 40)
	for b: Button in [back, _go, _buy]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 1.0 if b == back else 1.7
		end.add_child(b)
	show_tab(0)

func show_tab(i: int) -> void:
	for k in TABS.size():
		_pages[k].visible = k == i
		_paint(_tabs[k], Color("8a4fd0") if k == i else DARK, k == i)

func _grid(p: Node, columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	p.add_child(g)
	return g

func _text(p: Node, sz: int) -> Label:
	var l: Label = main._label(sz, p)
	l.add_theme_constant_override("outline_size", 0)
	return l

func _line(p: Node, key: String, title: String, opts: Array, columns: int) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	_lines[key] = h
	var l := _text(h, 24)
	l.text = title
	l.custom_minimum_size.x = 112
	var g := _grid(h, columns)
	var btns: Array[Button] = []
	for i in opts.size():
		var b: Button = main._button("" if opts[i] is Color else opts[i], DARK, func(): _choose(key, i))
		b.add_theme_font_size_override("font_size", 23)
		b.custom_minimum_size.y = 58
		b.clip_contents = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(b)
		btns.append(b)
		if key == "hat" and i > 0:
			b.text = ""
			b.icon = Deco.icon("chapeau%d" % i)
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.custom_minimum_size.y = 78
		if key == "gun":
			b.icon = Deco.icon(Weapons.GUNS[i].icon)
			b.add_theme_constant_override("icon_max_width", 80)
			b.custom_minimum_size.y = 110
			b.text = ["Canon\n6 obus rapides", "Bazooka\n2 grosses roquettes"][i]
		if key == "paint" and i >= Models.PAINTS.size():
			_sheen(b, i - Models.PAINTS.size())
		if Shop.price(key, i) > 0:
			_tag(b, Shop.price(key, i))
			if b.text != "":
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_rows[key] = btns

## Aperçu des peintures spéciales : un dégradé dans le bouton.
func _sheen(b: Button, k: int) -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([[Color("c98a1a"), Color("ffe27a"), Color("d99a22")], [Color("ff5a5a"), Color("ffd84a"), Color("4ad07a"), Color("4a9bff"), Color("c06aff")], [Color("150a3a"), Color("5a2a9a"), Color("1a1040")]][k])
	g.offsets = PackedFloat32Array(range(g.colors.size()).map(func(i): return i / (g.colors.size() - 1.0)))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_to = Vector2(1, 0.6)
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)

## Cadenas et prix, dans le coin d'un article à débloquer.
func _tag(b: Button, price: int) -> void:
	var p := PanelContainer.new()
	p.name = "prix"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s: StyleBoxFlat = main._style(Color(0.08, 0.07, 0.12, 0.82), 9)
	s.set_content_margin_all(1)
	s.content_margin_right = 6
	p.add_theme_stylebox_override("panel", s)
	b.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -3
	p.offset_bottom = -3
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 1)
	p.add_child(h)
	main._image(h, "cadenas", 22)
	var l := _text(h, 17)
	l.text = str(price)
	l.add_theme_color_override("font_color", Color("ffd35a"))

func _pick_car(k: String) -> void:
	_trying = []
	main.set_look(main.garage[k])
	main.sfx.shot("beep")
	refresh()

func _choose(key: String, i: int) -> void:
	var l: Dictionary = main.garage[main.chosen].duplicate()
	l[key] = i == 1 if key == "open" else i
	# casque ou chapeau : on ouvre le toit, sinon on ne le verrait pas
	if key == "helmet" or key == "hat" and i > 0:
		l.open = true
	if key == "horn":
		main.sfx.honk(l)
	else:
		main.sfx.shot("beep")
	if main.has(key, i):
		_trying = []
		main.set_look(l)
	else:
		_trying = [key, i]
		main.car.set_look(l)
	refresh()

func _purchase() -> void:
	if _trying.is_empty():
		return
	var key: String = _trying[0]
	if main.buy(key, _trying[1]):
		_choose(key, _trying[1])
		main.sfx.shot("buy")
		main._buzz(40)

func _paint(b: Button, c: Color, on: bool) -> void:
	var s: StyleBoxFlat = main._style(c, 16)
	s.set_content_margin_all(8)
	if on:
		s.set_border_width_all(5)
		s.border_color = Color.WHITE
	for n in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(n, s)

## Le garage s'ouvre ou change de voiture : on oublie l'essai en cours.
func open() -> void:
	_trying = []
	refresh()

func refresh() -> void:
	# ce que l'on voit sur la voiture, essai compris
	var l: Dictionary = main.garage[main.chosen].duplicate()
	if not _trying.is_empty():
		l[_trying[0]] = _trying[1]
		var price := Shop.price(_trying[0], _trying[1])
		var short: int = price - main.purse
		_buy.text = "Débloquer : %d" % price if short <= 0 else "Il manque %d pièce%s" % [short, "s" if short > 1 else ""]
		_buy.disabled = short > 0
		_buy.add_theme_font_size_override("font_size", 30 if short <= 0 else 25)
	_buy.visible = not _trying.is_empty()
	_go.visible = _trying.is_empty()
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
			var c := Color("8a4fd0") if i == cur else DARK
			if key == "paint":
				c = Models.COLORS[l.kind] if i == 0 else (Models.PAINTS + Models.SPECIALS)[i]
			elif key == "helmet":
				c = Models.HELMETS[l.kind] if i == 0 else Models.PAINTS[i]
			_paint(_rows[key][i], c, i == cur)
			if _rows[key][i].has_node("prix"):
				_rows[key][i].get_node("prix").visible = not main.has(key, i)
	# le buggy et le kart sont toujours ouverts
	_lines["open"].visible = l.kind in ["citadine", "muscle"]
	# vitres fermées : pas de pilote à habiller
	for key in ["helmet", "hat"]:
		_lines[key].visible = not l.kind in Models.CLOSED
