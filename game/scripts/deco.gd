class_name Deco
extends RefCounted
## Habillage de l'interface : police, boutons et icônes (images Higgsfield, voir tools/accueil.py).

const DIR := "res://assets/accueil/"
## Couleur demandée dans le code -> image de bouton.
const PLATES := {"f57c1f": "orange", "8a4fd0": "violet", "2f7fb8": "bleu", "2f9e5b": "vert", "a33a3a": "rouge", "4d4d61": "gris", "ffd35a": "jaune"}

static var _cache := {}

static func install_font() -> void:
	var f: FontFile = load(DIR + "lilita-one.woff2")
	f.fallbacks = [ThemeDB.fallback_font]
	ThemeDB.get_default_theme().default_font = f

static func icon(n: String) -> Texture2D:
	# gardée en mémoire : une image chargée le temps d'un dessin s'afficherait en blanc
	var k := "icone-" + n
	if not _cache.has(k):
		_cache[k] = load(DIR + k + ".png")
	return _cache[k]

## Image de bouton affichée 2,2 fois plus petite que ses pixels : nette sur un écran fin.
static func _plate_tex(n: String) -> Texture2D:
	if not _cache.has(n):
		var im: Image = (load(DIR + "bouton-" + n + ".png") as Texture2D).get_image()
		im.generate_mipmaps()
		var t := ImageTexture.create_from_image(im)
		t.set_size_override(Vector2i(im.get_size() / 2.2))
		_cache[n] = t
	return _cache[n]

## Habille un bouton ; faux si cette couleur n'a pas d'image.
static func dress(b: Button, c: Color) -> bool:
	var n: String = PLATES.get(c.to_html(false), "")
	if n == "":
		return false
	for st in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxTexture.new()
		s.texture = _plate_tex(n)
		s.set_texture_margin_all(22)
		s.content_margin_left = 20
		s.content_margin_right = 20
		s.content_margin_top = 9
		s.content_margin_bottom = 15
		if st == "pressed":
			s.modulate_color = Color(0.82, 0.82, 0.82)
			s.content_margin_top = 13
			s.content_margin_bottom = 11
		elif st == "disabled":
			s.modulate_color = Color(1, 1, 1, 0.5)
		b.add_theme_stylebox_override(st, s)
	var ink := Color("4a2c00") if n == "jaune" else Color.WHITE
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, ink)
	if n != "jaune":
		b.add_theme_color_override("font_outline_color", Color(0.09, 0.09, 0.2, 0.75))
		b.add_theme_constant_override("outline_size", 8)
	return true
