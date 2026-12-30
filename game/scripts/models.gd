class_name Models
extends RefCounted
## Les voitures (avant = +Z). Chaque fonction remplit
## `body` et renvoie les roues : [position, rayon, largeur].

const NAMES := {"citadine": "Citadine", "buggy": "Buggy", "muscle": "Muscle car", "kart": "Kart", "glaces": "Glacier", "police": "Police"}
const COLORS := {"citadine": Color("f57c1f"), "buggy": Color("7cc62f"), "muscle": Color("7b3fc4"), "kart": Color("e5322d"), "glaces": Color("7fd1b9"), "police": Color("1f5fc4")}

## Garage. L'indice 0 est toujours « d'origine ».
const KINDS := ["citadine", "buggy", "muscle", "kart", "glaces", "police"]
const PAINTS := [Color.WHITE, Color("e5322d"), Color("f57c1f"), Color("ffc21f"), Color("5fbf3a"), Color("22b8a6"),
	Color("2f86e0"), Color("7b3fc4"), Color("f06fa8"), Color("f4f2ec"), Color("2b2d36")]
const HELMETS := {"citadine": Color("f4f2ec"), "buggy": Color("55b82e"), "muscle": Color("f4f2ec"), "kart": Color("ffc21f"), "glaces": Color("f06fa8"), "police": Color("2f86e0")}
## Peintures de la boutique, à la suite des autres : or, arc-en-ciel, galaxie.
const SPECIALS := [Color("f0b429"), Color("ff6fa5"), Color("3b1d6e")]
const RIMS := ["Origine", "Étoile", "Pleine", "Or", "Néon", "Fleur", "Pointes"]
const HATS := ["Aucun", "Casquette", "Couronne", "Haut-de-forme", "Viking", "Hélice", "Fête"]
const HORNS := ["Origine", "Pouêt", "Canard", "Vache", "Pin-pon", "Fanfare"]
const CLOSED := ["glaces", "police"]     # vitres fermées : on ne voit pas le pilote
const WINGS := ["Origine", "Sport", "Géant"]
const GUNS := ["Canon", "Bazooka"]
const ARMORS := ["Tôle et pointes", "Sans"]
const LOOK := {"gun": 0, "armor": 0, "kind": "citadine", "paint": 0, "rim": 0, "wing": 0, "helmet": 0, "open": false, "hat": 0, "horn": 0}
## Caractère de chaque voiture, en multiples des réglages du joueur.
const STATS := {
	"citadine": {"speed": 1.0, "turn": 1.0, "slide": 1.0, "gain": 1.0, "dirt": 0.6, "dots": [2, 3, 1], "txt": "Facile et stable, idéale pour débuter"},
	"buggy": {"speed": 1.0, "turn": 1.03, "slide": 1.08, "gain": 1.15, "dirt": 0.85, "dots": [2, 2, 2], "txt": "Ralentit à peine quand il mord le bord de la piste"},
	"muscle": {"speed": 1.05, "turn": 0.98, "slide": 1.18, "gain": 1.4, "dirt": 0.55, "dots": [3, 1, 3], "txt": "Grosse glisse, turbo très rapide à charger"},
	"kart": {"speed": 1.035, "turn": 1.05, "slide": 1.04, "gain": 1.1, "dirt": 0.45, "dots": [3, 2, 2], "txt": "Vif et rapide, mais ne pardonne pas les écarts"},
	"glaces": {"speed": 0.99, "turn": 0.99, "slide": 0.9, "gain": 1.3, "dirt": 0.75, "dots": [1, 3, 2], "txt": "Lourd et collé à la piste, attention à la glace !"},
	"police": {"speed": 1.04, "turn": 1.02, "slide": 1.1, "gain": 1.2, "dirt": 0.55, "dots": [3, 2, 2], "txt": "Nerveuse et rapide, gyrophare allumé"},
}

## Nettoie une apparence lue dans un fichier ou reçue d'un autre téléphone.
static func clean(l) -> Dictionary:
	var o := LOOK.duplicate()
	if not l is Dictionary:
		return o
	if l.get("kind") in KINDS:
		o.kind = l.kind
	var sizes := {"paint": PAINTS.size() + SPECIALS.size(), "rim": RIMS.size(), "wing": WINGS.size(),
		"helmet": PAINTS.size(), "hat": HATS.size(), "horn": HORNS.size(), "gun": GUNS.size(), "armor": ARMORS.size()}
	for k: String in sizes:
		if l.get(k) is int:
			o[k] = clampi(l[k], 0, sizes[k] - 1)
	o.open = l.get("open") is bool and l.open
	return o

## Voiture d'un robot : parfois avec un chapeau, pour donner envie.
static func robot(k: String) -> Dictionary:
	var hat := randi_range(1, HATS.size() - 1) if randf() < 0.5 and not k in CLOSED else 0
	return clean({"kind": k, "hat": hat, "open": hat > 0, "gun": 1 if randf() < 0.4 else 0, "rim": 6 if randf() < 0.4 else 0})

static func paint_of(l: Dictionary) -> Color:
	if l.paint >= PAINTS.size():
		return SPECIALS[l.paint - PAINTS.size()]
	return COLORS[l.kind] if l.paint == 0 else PAINTS[l.paint]

static func helmet_of(l: Dictionary) -> Color:
	return HELMETS[l.kind] if l.helmet == 0 else PAINTS[l.helmet]

static var _round: ArrayMesh
static var _ball: SphereMesh
static var _cyl: CylinderMesh

static func mat(c: Color, rough := 0.35, glow := 0.0, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

static func ball() -> SphereMesh:
	if _ball == null:
		_ball = SphereMesh.new()
		_ball.radial_segments = 24
		_ball.rings = 12
	return _ball

static func cyl() -> CylinderMesh:
	if _cyl == null:
		_cyl = CylinderMesh.new()
		_cyl.top_radius = 0.5
		_cyl.bottom_radius = 0.5
		_cyl.height = 1.0
		_cyl.radial_segments = 18
		_cyl.rings = 1
	return _cyl

## Cube aux arêtes arrondies : une sphère « gonflée » vers le cube.
static func rounded() -> ArrayMesh:
	if _round == null:
		var s := SphereMesh.new()
		s.radial_segments = 32
		s.rings = 16
		var arr := s.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var e := 5.0
		for i in v.size():
			var a := v[i].normalized().abs()
			var k := pow(pow(a.x, e) + pow(a.y, e) + pow(a.z, e), 1.0 / e)
			var p := v[i].normalized() / k
			v[i] = p * 0.5
			var q := p.abs()
			n[i] = (Vector3(pow(q.x, e - 1), pow(q.y, e - 1), pow(q.z, e - 1)) * p.sign()).normalized()
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TANGENT] = null
		_round = ArrayMesh.new()
		_round.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _round

static func part(parent: Node3D, mesh: Mesh, m: Material, p: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = p
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi

## Barre entre deux points (arceaux du buggy).
static func bar(parent: Node3D, m: Material, a: Vector3, b: Vector3, r := 0.05) -> void:
	var d := b - a
	var mi := part(parent, cyl(), m, (a + b) * 0.5)
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x * r * 2, d, x.cross(y) * r * 2)

# ---------------------------------------------------------------- objets Higgsfield

const DULL := {"torchon": 0.95, "serviettes": 0.95, "ours": 0.95, "chausson": 0.95, "eponge": 0.95, "papier": 0.95, "pain": 0.8, "cloture": 0.9,
	"cailloux": 0.9, "chateau": 0.95, "pates": 0.7, "cuillere": 0.7, "livres": 0.7, "pot": 0.8, "oeufs": 0.9, "biscuit": 0.85, "cereales": 0.6, "farine": 0.9}
static var _looks := {}

## Forme préparée par tools/objets.py : posée à y = 0, plus grande dimension 1.
static func thing(n: String) -> Mesh:
	return load("res://assets/objets/%s.obj" % n)

## Matière d'origine, partagée par tous les exemplaires.
static func look(n: String) -> ShaderMaterial:
	if not _looks.has(n):
		_looks[n] = paintable(n, Color.WHITE, 0, Color.WHITE)
	return _looks[n]

## Matière recolorée : « key » est la couleur d'origine à remplacer.
static func paintable(n: String, c: Color, mode := 1, key := Color.WHITE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/objet.gdshader")
	m.set_shader_parameter("tex", load("res://assets/objets/%s.png" % n))
	m.set_shader_parameter("rough", DULL.get(n, 0.4))
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("key", key)
	return m

## Petit pilote : combinaison blanche, gros casque, visière noire.
static func pilot(body: Node3D, p: Vector3, helmet: Color, s := 1.0, wear := 0, cut := -1.0) -> void:
	var n := Node3D.new()
	n.position = p + Vector3(0, -0.32, 0) * s
	n.scale = Vector3.ONE * s * 1.16
	body.add_child(n)
	var m := paintable("pilote", helmet, 2, Color.WHITE)
	m.set_shader_parameter("above", 0.5)
	m.set_shader_parameter("cut", cut)
	part(n, thing("pilote"), m, Vector3.ZERO)
	if wear > 0:
		_hat(body, n, wear)

## Chapeaux de la boutique ; `p` est le haut du casque.
static func _hat(body: Node3D, pilot_n: Node3D, i: int) -> void:
	var name: String = ["", "casquette", "couronne", "haut", "viking", "helice", "fete"][i]
	# taille, hauteur du bord, recul, inclinaison
	var k: Array = [[], [0.94, 0.70, 0.05, -0.10], [0.62, 0.84, -0.09, -0.12], [0.80, 0.85, -0.09, -0.14], [0.86, 0.73, -0.10, -0.10], [0.70, 0.77, -0.09, -0.12], [0.62, 0.88, -0.09, -0.14]][i]
	var n := Node3D.new()
	n.position = Vector3(0, k[1], k[2])
	n.rotation.x = k[3]
	n.scale = Vector3.ONE * k[0]
	pilot_n.add_child(n)
	part(n, thing(name), look(name), Vector3.ZERO)
	if i == 5:
		# l'hélice tourne avec la vitesse
		var h := Node3D.new()
		h.position.y = 0.80
		n.add_child(h)
		for x: float in [-1.0, 1.0]:
			part(h, ball(), mat(Color("e02b2b"), 0.35), Vector3(x * 0.27, 0, 0), Vector3(0.52, 0.045, 0.17), Vector3(x * 0.35, 0, 0))
		part(h, ball(), mat(Color("ffc21f"), 0.3), Vector3.ZERO, Vector3.ONE * 0.12)
		body.set_meta("helice", h)

static func build(l: Dictionary, body: Node3D) -> Array:
	var m := skin(l.kind, l)
	part(body, load("res://assets/cars/%s.obj" % l.kind), m, Vector3.ZERO)
	match l.kind:
		"buggy":
			_wing(body, paint_of(l), l.wing, 1.15, -1.1, 1.4)
			pilot(body, Vector3(0, 0.93, -0.1), helmet_of(l), 0.8, l.hat)
		"muscle":
			_wing(body, paint_of(l), l.wing, 1.15, -1.2, 1.5)
			if l.open:
				_sunroof(body, l, Vector3(0, 1.24, -0.42))
		"kart":
			_wing(body, paint_of(l), l.wing, 0.85, -1.15, 1.3)
			pilot(body, Vector3(0, 0.62, -0.12), helmet_of(l), 0.95, l.hat)
		"glaces":
			_wing(body, paint_of(l), l.wing, 1.78, -1.0, 1.35)
			var cone := part(body, load("res://assets/cars/glaces-cornet.obj"), m, Vector3.ZERO)
			cone.name = "cornet"
			# il penche depuis le toit
			cone.position = Vector3(0, 1.7, -0.1)
			(cone.get_parent() as Node3D).set_meta("cornet", cone)
		"police":
			_wing(body, paint_of(l), l.wing, 1.02, -1.12, 1.35)
			part(body, load("res://assets/cars/police-gyrophare.obj"), skin("police"), Vector3.ZERO)
			var lamps := []
			for s: float in [-1.0, 1.0]:
				lamps.append(part(body, rounded(), mat(Color("ff2a1c") if s > 0 else Color("2f8dff"), 0.2, 1.6), Vector3(s * 0.2, 1.47, -0.15), Vector3(0.27, 0.13, 0.2)))
			body.set_meta("gyro", lamps)
		_:
			_wing(body, paint_of(l), l.wing, 0.95, -1.12, 1.45)
			if l.open:
				_sunroof(body, l, Vector3(0, 1.6, -0.12))
			else:
				part(body, load("res://assets/cars/citadine-galerie.obj"), m, Vector3.ZERO)
	_gun(body, l)
	if l.armor == 0:
		_armor(body, l.kind)
	var w: Array = WHEELS[l.kind]
	var flip := Vector3(-1, 1, 1)
	return [[w[0], w[2], w[3]], [w[0] * flip, w[2], w[3]], [w[1], w[4], w[5]], [w[1] * flip, w[4], w[5]]]

## Arme sur le toit : position du pied, puis position si le pilote dépasse du toit.
const MOUNTS := {
	"citadine": [Vector3(0, 1.6, -0.1), Vector3(0.46, 1.42, 0.0)], "buggy": [Vector3(0, 1.42, -0.55), Vector3(0, 1.42, -0.55)],
	"muscle": [Vector3(0, 1.24, -0.42), Vector3(0.5, 1.1, -0.42)], "kart": [Vector3(0.52, 0.72, -0.3), Vector3(0.52, 0.72, -0.3)],
	"glaces": [Vector3(0, 1.72, 0.55), Vector3(0, 1.72, 0.55)], "police": [Vector3(0, 1.4, -0.55), Vector3(0, 1.4, -0.55)]}

static func _gun(b: Node3D, l: Dictionary) -> void:
	var n := Node3D.new()
	n.position = MOUNTS[l.kind][1 if l.open else 0]
	b.add_child(n)
	var slide := Node3D.new()       # recule à chaque tir
	n.add_child(slide)
	var name: String = ["canon", "bazooka"][l.gun]
	var s: float = [0.95, 1.25][l.gun] * (0.8 if l.open or l.kind == "kart" else 1.0)
	part(slide, thing(name), look(name), Vector3.ZERO, Vector3.ONE * s)
	b.set_meta("arme", n)

## Pare-buffle et tôles à pointes. [avant z, hauteur, largeur], [côté x, hauteur, z, longueur]
const PLATES := {
	"citadine": [[1.36, 0.08, 1.3], [0.76, 0.36, -0.02, 0.6]], "buggy": [[1.2, 0.3, 1.2], [0.6, 0.5, 0.0, 0.7]],
	"muscle": [[1.25, 0.1, 1.3], [0.66, 0.34, -0.08, 0.66]], "kart": [[1.25, 0.05, 1.1], [0.66, 0.2, -0.05, 0.6]],
	"glaces": [[1.34, 0.08, 1.3], [0.68, 0.4, -0.02, 0.6]], "police": [[1.2, 0.12, 1.2], [0.56, 0.36, -0.02, 0.62]]}

static func _armor(b: Node3D, k: String) -> void:
	var f: Array = PLATES[k][0]
	part(b, thing("parebuffle"), look("parebuffle"), Vector3(0, f[1], f[0]), Vector3.ONE * f[2])
	var s: Array = PLATES[k][1]
	for x: float in [-1.0, 1.0]:
		part(b, thing("blindage"), look("blindage"), Vector3(x * s[0], s[1], s[2]), Vector3.ONE * s[3], Vector3(0, x * PI / 2, 0))

## Aileron : `y` et `z` sont le point d'attache à l'arrière.
static func _wing(b: Node3D, tint: Color, w: int, y: float, z: float, width: float) -> void:
	if w == 0:
		return
	var name := "aileron%d" % w
	var mesh := thing(name)
	width *= 1.0 if w == 1 else 1.2
	# la grande aile montre sa couleur à la caméra, derrière la voiture
	var tall := 0.72 if w == 1 else 1.05
	var k := Vector3(width, tall / mesh.get_aabb().size.y, width)
	part(b, mesh, paintable(name, tint, 1, Color("d3130f")), Vector3(0, y - 0.2, z + 0.2), k, Vector3(0, PI if w == 2 else 0.0, 0))

## Jantes : deux faces identiques, visibles des deux côtés de la roue.
static func wheel(hub: Node3D, r: float, w: float, l: Dictionary) -> void:
	if l.rim == 0:
		var at: Vector3 = (hub.get_parent() as Node3D).position
		var q := part(hub, load("res://assets/cars/%s-roue%s.obj" % [l.kind, "" if at.z > 0.0 else "-ar"]), skin(l.kind), Vector3.ZERO)
		if at.x < 0.0:
			q.rotation.y = PI
		return
	var name := "jante%d" % l.rim
	var m := look(name)
	if l.rim == 4:
		if not m.has_meta("neon"):
			m.set_meta("neon", true)
			m.set_shader_parameter("neon", 2.2)
	var mesh := thing(name)
	var box := mesh.get_aabb().size
	var k := Vector3(w * 1.06 / box.x, r * 2.0 / box.y, r * 2.0 / box.z)
	# la belle face est toujours tournée vers l'extérieur
	var side := Node3D.new()
	side.rotation.y = PI if (hub.get_parent() as Node3D).position.x < 0.0 else 0.0
	hub.add_child(side)
	part(side, mesh, m, Vector3(0, -r, 0), k)

## Toit ouvrant : le pilote dépasse, visible depuis la caméra de course.
static func _sunroof(b: Node3D, l: Dictionary, p: Vector3) -> void:
	part(b, cyl(), mat(Color("15161b"), 0.8), p + Vector3(0, 0.03, 0), Vector3(0.62, 0.06, 0.62))
	part(b, thing("toit"), look("toit"), p - Vector3(0, 0.03, 0), Vector3.ONE * 0.84)
	pilot(b, p - Vector3(0, 0.08, 0), helmet_of(l), 0.92, l.hat, 0.45)

## Voitures fabriquées avec Higgsfield, découpées par tools/decouper.py, et leur peinture d'origine.
const SCULPTED := {
	"citadine": Color(0.929, 0.478, 0.122), "buggy": Color(0.588, 0.788, 0.294),
	"muscle": Color(0.314, 0.118, 0.451), "kart": Color(0.878, 0.035, 0.035),
	"glaces": Color(0.498, 0.765, 0.678), "police": Color(0.039, 0.239, 0.502),
}
## Roues : position avant et arrière (côté droit), puis rayon et largeur de chacune.
const WHEELS := {
	"citadine": [Vector3(0.645, 0.31, 0.581), Vector3(0.645, 0.314, -0.61), 0.31, 0.34, 0.314, 0.34],
	"buggy": [Vector3(0.721, 0.402, 0.78), Vector3(0.777, 0.403, -0.779), 0.39, 0.43, 0.4, 0.4],
	"muscle": [Vector3(0.592, 0.297, 0.596), Vector3(0.624, 0.413, -0.784), 0.295, 0.35, 0.413, 0.44],
	"kart": [Vector3(0.636, 0.258, 0.58), Vector3(0.626, 0.297, -0.7), 0.256, 0.32, 0.3, 0.39],
	"glaces": [Vector3(0.604, 0.312, 0.556), Vector3(0.604, 0.312, -0.599), 0.312, 0.32, 0.312, 0.32],
	"police": [Vector3(0.522, 0.304, 0.597), Vector3(0.517, 0.302, -0.627), 0.3, 0.33, 0.3, 0.34],
}

static func skin(id: String, l := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/repeinte.gdshader")
	m.set_shader_parameter("tex", load("res://assets/cars/%s.png" % id))
	m.set_shader_parameter("origin", SCULPTED[id])
	if not l.is_empty() and (l.paint != 0 or id == "muscle"):
		m.set_shader_parameter("repaint", true)
		m.set_shader_parameter("paint", paint_of(l))
		m.set_shader_parameter("special", maxi(l.paint - PAINTS.size() + 1, 0))
	return m

