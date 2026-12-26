class_name CupUi
extends PanelContainer
## Tableau du championnat : les quatre cartes, le classement général et les coupes gagnées.

var main
var cup: Cup
var _title: Label
var _cups: Array[TextureRect] = []
var _cards: Array[PanelContainer] = []
var _rules: VBoxContainer
var _table: VBoxContainer
var _rows: Array[Label] = []
var _totals: Array[Label] = []
var _level: Button
var _go: Button
var _again: Button
var _sure := false

func _ready() -> void:
	cup = main.cup
	add_theme_stylebox_override("panel", main._style(Color(0.12, 0.11, 0.17, 0.93), 30))
	set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
	grow_vertical = GROW_DIRECTION_BOTH
	offset_left = 50
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.custom_minimum_size.x = 740
	add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	_title = main._label(46, top)
	_title.text = "CHAMPIONNAT"
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	for m in Cup.METALS:
		_cups.append(main._image(top, "coupe-" + m, 64))

	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	v.add_child(cards)
	for m in Cup.maps():
		var p := PanelContainer.new()
		p.size_flags_horizontal = SIZE_EXPAND_FILL
		cards.add_child(p)
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 4)
		p.add_child(c)
		var pic := TextureRect.new()
		pic.texture = load(Deco.DIR + "carte-" + m + ".jpg")
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.custom_minimum_size = Vector2(158, 92)
		c.add_child(pic)
		var medal: TextureRect = main._image(pic, "or", 54)
		medal.position = Vector2(100, 36)
		medal.size = Vector2(54, 54)
		medal.name = "Medaille"
		for t: Array in [[21, Color.WHITE, Track.MAPS[m].name], [20, Color("ffd35a"), ""]]:
			var l: Label = main._label(t[0], c)
			l.add_theme_constant_override("outline_size", 0)
			l.add_theme_color_override("font_color", t[1])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.text = t[2]
		_cards.append(p)

	_rules = VBoxContainer.new()
	_rules.add_theme_constant_override("separation", 12)
	v.add_child(_rules)
	var r: Label = main._label(25, _rules)
	r.add_theme_constant_override("outline_size", 0)
	r.text = "4 courses contre les mêmes adversaires.\nPoints à l'arrivée : 10, 7, 5 et 3.\nLe champion gagne la coupe et un gros bonus de pièces !"
	_level = main._button("", Color("2f7fb8"), func():
		main.cfg.niveau = (int(main.cfg.niveau) + 1) % 3
		main._apply_cfg()
		main.sfx.shot("beep")
		refresh())
	_rules.add_child(_level)

	_table = VBoxContainer.new()
	_table.add_theme_constant_override("separation", 4)
	v.add_child(_table)
	for i in 4:
		var h := HBoxContainer.new()
		_table.add_child(h)
		for wide: bool in [true, false]:
			var l: Label = main._label(27, h)
			l.add_theme_constant_override("outline_size", 0)
			if wide: l.size_flags_horizontal = SIZE_EXPAND_FILL
			(_rows if wide else _totals).append(l)

	_go = main._button("", Color("f57c1f"), func(): main.cup_race())
	_go.add_theme_font_size_override("font_size", 36)
	v.add_child(_go)
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 12)
	v.add_child(low)
	low.add_child(main._button("Accueil", Color("4d4d61"), func(): main._to_menu()))
	# deux appuis pour abandonner : un championnat ne se perd pas par erreur
	_again = main._button("", Color("a33a3a"), func():
		if not _sure:
			_sure = true
			_again.text = "Sûr ? Tout sera remis à zéro"
			return
		cup.live = false
		main.open_cup())
	low.add_child(_again)
	for b: Button in low.get_children():
		b.size_flags_horizontal = SIZE_EXPAND_FILL

func refresh() -> void:
	_sure = false
	_again.text = "Recommencer à zéro"
	_again.visible = cup.live
	_rules.visible = not cup.live
	_table.visible = cup.live
	var at := cup.step if cup.live else 0
	for i in 3:
		_cups[i].modulate = Color.WHITE if cup.trophies[i] else Color(0.5, 0.5, 0.62, 0.4)
	for i in _cards.size():
		var box: StyleBoxFlat = main._style(Color("5b3f8f") if i == at else Color(0.22, 0.21, 0.3), 16)
		box.set_content_margin_all(8)
		if i == at:
			box.set_border_width_all(4)
			box.border_color = Color("ffd35a")
		_cards[i].add_theme_stylebox_override("panel", box)
		var ran := cup.live and i < cup.step
		var medal: TextureRect = _cards[i].find_child("Medaille", true, false)
		medal.visible = ran and cup.places[i] <= 3
		if medal.visible:
			medal.texture = Deco.icon(["or", "argent", "bronze"][cup.places[i] - 1])
		(_cards[i].get_child(0).get_child(2) as Label).text = "%s  +%d" % [main.place_name(cup.places[i]), Cup.POINTS[cup.places[i] - 1]] if ran else "Course %d" % (i + 1)
	var force: String = ["faciles", "normaux", "costauds"][main.cfg.niveau]
	_level.text = "Robots %s  :  coupe %s" % [force, ["de bronze", "d'argent", "d'or"][main.cfg.niveau]]
	var l := cup.order()
	for i in 4:
		var c: int = l[i]
		var kind: String = main.chosen if c == 0 else cup.looks[c - 1].kind if cup.live else ""
		_rows[i].text = "%s   %s%s" % [main.place_name(i + 1), Models.NAMES.get(kind, ""), "  (toi)" if c == 0 else ""]
		_totals[i].text = "%d points" % cup.points[c]
		for t in [_rows[i], _totals[i]]:
			t.add_theme_color_override("font_color", Color("ffb066") if c == 0 else Color.WHITE)
	_go.text = "Course %d sur 4  :  %s" % [at + 1, Track.MAPS[Cup.maps()[mini(at, 3)]].name] if cup.live else "C'est parti !"
