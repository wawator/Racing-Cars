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
const RIMS := ["Origine", "Étoile", "Pleine", "Or", "Néon", "Fleur"]
const HATS := ["Aucun", "Casquette", "Couronne", "Haut-de-forme", "Viking", "Hélice", "Fête"]
const HORNS := ["Origine", "Pouêt", "Canard", "Vache", "Pin-pon", "Fanfare"]
const CLOSED := ["glaces", "police"]     # vitres fermées : on ne voit pas le pilote
const WINGS := ["Origine", "Sport", "Géant"]
const LOOK := {"kind": "citadine", "paint": 0, "rim": 0, "wing": 0, "helmet": 0, "open": false, "hat": 0, "horn": 0}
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
		"helmet": PAINTS.size(), "hat": HATS.size(), "horn": HORNS.size()}
	for k: String in sizes:
		if l.get(k) is int:
			o[k] = clampi(l[k], 0, sizes[k] - 1)
	o.open = l.get("open") is bool and l.open
	return o

## Voiture d'un robot : parfois avec un chapeau, pour donner envie.
static func robot(k: String) -> Dictionary:
	var hat := randi_range(1, HATS.size() - 1) if randf() < 0.5 and not k in CLOSED else 0
	return clean({"kind": k, "hat": hat, "open": hat > 0})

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

## Petit pilote : combinaison blanche, gros casque, visière noire.
static func pilot(body: Node3D, p: Vector3, helmet: Color, s := 1.0, wear := 0) -> void:
	var white := mat(Color("f4f4f0"), 0.6)
	part(body, ball(), white, p, Vector3(0.46, 0.5, 0.4) * s)
	part(body, ball(), mat(helmet, 0.2), p + Vector3(0, 0.42, 0) * s, Vector3.ONE * 0.56 * s)
	part(body, ball(), mat(Color("0c0d12"), 0.08), p + Vector3(0, 0.42, 0.07) * s, Vector3(0.5, 0.26, 0.5) * s)
	if wear > 0:
		_hat(body, p + Vector3(0, 0.58, 0) * s, wear, s * 1.2)
	else:
		part(body, rounded(), white, p + Vector3(0, 0.66, -0.02) * s, Vector3(0.1, 0.1, 0.42) * s)
	for x: float in [-1.0, 1.0]:
		part(body, ball(), white, p + Vector3(x * 0.24, 0.05, 0.2) * s, Vector3(0.16, 0.16, 0.42) * s)

## Chapeaux de la boutique ; `p` est le haut du casque.
static func _hat(body: Node3D, p: Vector3, i: int, s: float) -> void:
	var n := Node3D.new()
	n.position = p
	n.scale = Vector3.ONE * s
	n.rotation.x = -0.12
	body.add_child(n)
	var red := mat(Color("e02b2b"), 0.6)
	var gold := mat(Color("ffbe2b"), 0.2, 0.15)
	match i:
		1:
			part(n, ball(), red, Vector3(0, 0.0, -0.02), Vector3(0.58, 0.48, 0.6))
			part(n, ball(), red, Vector3(0, 0.03, 0.34), Vector3(0.5, 0.08, 0.5), Vector3(0.15, 0, 0))
			part(n, ball(), red, Vector3(0, 0.24, -0.02), Vector3.ONE * 0.07)
		2:
			part(n, Scenery.lathe([Vector2(0.25, 0), Vector2(0.28, 0.0), Vector2(0.3, 0.17), Vector2(0.27, 0.17)], 24), gold, Vector3(0, -0.02, 0))
			part(n, ball(), mat(Color("a3152a"), 0.9), Vector3(0, 0.08, 0), Vector3(0.52, 0.24, 0.52))
			var tip := Scenery.lathe([Vector2(0.085, 0), Vector2(0, 0.24)], 8)
			for k in 7:
				var q := Vector3(0, 0, 0.28).rotated(Vector3.UP, TAU * k / 7)
				part(n, tip, gold, q + Vector3(0, 0.12, 0))
				part(n, ball(), red if k % 2 else gold, q * 1.02 + Vector3(0, 0.37, 0), Vector3.ONE * 0.08)
		3:
			var black := mat(Color("1d1e26"), 0.35)
			part(n, cyl(), black, Vector3(0, 0.05, 0), Vector3(0.8, 0.05, 0.8))
			part(n, Scenery.lathe([Vector2(0.24, 0), Vector2(0.23, 0.2), Vector2(0.28, 0.48), Vector2(0, 0.49)], 24), black, Vector3(0, 0.06, 0))
			part(n, cyl(), mat(Color("8a3fd0"), 0.5), Vector3(0, 0.13, 0), Vector3(0.5, 0.11, 0.5))
		4:
			var steel := mat(Color("aeb7c4"), 0.25)
			part(n, ball(), steel, Vector3(0, -0.02, 0), Vector3(0.64, 0.56, 0.64))
			part(n, rounded(), mat(Color("6d7685"), 0.3), Vector3(0, 0.02, 0), Vector3(0.08, 0.52, 0.67))
			for x: float in [-1.0, 1.0]:
				bar(n, mat(Color("f3e3bd"), 0.4), Vector3(x * 0.28, 0.05, 0), Vector3(x * 0.46, 0.13, 0), 0.085)
				bar(n, mat(Color("f3e3bd"), 0.4), Vector3(x * 0.45, 0.11, 0), Vector3(x * 0.53, 0.3, 0), 0.066)
				bar(n, mat(Color("e2c98f"), 0.4), Vector3(x * 0.53, 0.28, 0), Vector3(x * 0.49, 0.46, 0), 0.036)
		5:
			for k in 3:
				# trois couleurs, en quartiers
				part(n, ball(), mat([Color("2f86e0"), Color("ffc21f"), Color("e02b2b")][k], 0.6), Vector3([-0.04, 0.0, 0.04][k], [0.0, 0.012, 0.0][k], 0), Vector3([0.54, 0.26, 0.54][k], 0.5, 0.61))
			bar(n, gold, Vector3(0, 0.22, 0), Vector3(0, 0.4, 0), 0.025)
			var h := Node3D.new()
			h.position.y = 0.4
			n.add_child(h)
			for x: float in [-1.0, 1.0]:
				part(h, ball(), red, Vector3(x * 0.22, 0, 0), Vector3(0.42, 0.035, 0.13), Vector3(x * 0.3, 0, 0))
			body.set_meta("helice", h)
		6:
			var pink := mat(Color("ff5fa8"), 0.5)
			var yellow := mat(Color("ffd23a"), 0.5)
			for k in 5:
				var a := 0.27 * (1.0 - k / 5.0)
				part(n, Scenery.lathe([Vector2(a, 0), Vector2(a - 0.054, 0.13)], 20), yellow if k % 2 else pink, Vector3(0, 0.04 + k * 0.13, 0))
			part(n, ball(), mat(Color.WHITE, 0.9), Vector3(0, 0.71, 0), Vector3.ONE * 0.18)

static func build(l: Dictionary, body: Node3D) -> Array:
	var paint := mat(paint_of(l), 0.28)
	var m := skin(l.kind, l)
	part(body, load("res://assets/cars/%s.obj" % l.kind), m, Vector3.ZERO)
	match l.kind:
		"buggy":
			_wing(body, paint, l.wing, 1.15, -1.1, 1.4)
			pilot(body, Vector3(0, 0.93, -0.1), helmet_of(l), 0.8, l.hat)
		"muscle":
			_wing(body, paint, l.wing, 1.15, -1.2, 1.5)
			if l.open:
				_sunroof(body, l, Vector3(0, 1.24, -0.42))
		"kart":
			_wing(body, paint, l.wing, 0.85, -1.15, 1.3)
			pilot(body, Vector3(0, 0.62, -0.12), helmet_of(l), 0.95, l.hat)
		"glaces":
			_wing(body, paint, l.wing, 1.78, -1.0, 1.35)
			var cone := part(body, load("res://assets/cars/glaces-cornet.obj"), m, Vector3.ZERO)
			cone.name = "cornet"
			# il penche depuis le toit
			cone.position = Vector3(0, 1.7, -0.1)
			(cone.get_parent() as Node3D).set_meta("cornet", cone)
		"police":
			_wing(body, paint, l.wing, 1.02, -1.12, 1.35)
			part(body, load("res://assets/cars/police-gyrophare.obj"), skin("police"), Vector3.ZERO)
			var lamps := []
			for s: float in [-1.0, 1.0]:
				lamps.append(part(body, rounded(), mat(Color("ff2a1c") if s > 0 else Color("2f8dff"), 0.2, 1.6), Vector3(s * 0.2, 1.47, -0.15), Vector3(0.27, 0.13, 0.2)))
			body.set_meta("gyro", lamps)
		_:
			_wing(body, paint, l.wing, 0.95, -1.12, 1.45)
			if l.open:
				_sunroof(body, l, Vector3(0, 1.6, -0.12))
			else:
				part(body, load("res://assets/cars/citadine-galerie.obj"), m, Vector3.ZERO)
	var w: Array = WHEELS[l.kind]
	var flip := Vector3(-1, 1, 1)
	return [[w[0], w[2], w[3]], [w[0] * flip, w[2], w[3]], [w[1], w[4], w[5]], [w[1] * flip, w[4], w[5]]]

## Aileron : `y` et `z` sont le point d'attache à l'arrière.
static func _wing(b: Node3D, paint: Material, w: int, y: float, z: float, width: float) -> void:
	if w == 0:
		return
	var dark := mat(Color("23252c"), 0.5)
	var h := 0.42 if w == 1 else 0.72
	var deep := 0.42 if w == 1 else 0.6
	width *= 1.0 if w == 1 else 1.2
	for s: float in [-1.0, 1.0]:
		bar(b, dark, Vector3(s * width * 0.28, y - 0.25, z + 0.12), Vector3(s * width * 0.28, y + h, z), 0.05)
		part(b, rounded(), dark if w == 2 else paint, Vector3(s * width * 0.5, y + h, z), Vector3(0.07, 0.34, deep * 1.15))
	part(b, rounded(), paint, Vector3(0, y + h, z), Vector3(width, 0.09, deep), Vector3(0.16, 0, 0))
	if w == 2:
		part(b, rounded(), dark, Vector3(0, y + h - 0.24, z + 0.05), Vector3(width * 0.95, 0.07, deep * 0.6), Vector3(0.16, 0, 0))

## Jantes : deux faces identiques, visibles des deux côtés de la roue.
static func wheel(hub: Node3D, r: float, w: float, l: Dictionary) -> void:
	if l.rim == 0:
		var at: Vector3 = (hub.get_parent() as Node3D).position
		var q := part(hub, load("res://assets/cars/%s-roue%s.obj" % [l.kind, "" if at.z > 0.0 else "-ar"]), skin(l.kind), Vector3.ZERO)
		if at.x < 0.0:
			q.rotation.y = PI
		return
	var d := r * 2.0
	var flat := Vector3(0, 0, PI / 2)
	var dark := mat(Color("23252c"), 0.8)
	part(hub, tyre(), dark, Vector3.ZERO, Vector3(w, d, d))
	var c := mat(Color("eab02c"), 0.25, 0.0, 0.35) if l.rim == 3 else mat(Color("e4e8ee"), 0.25, 0.0, 0.3)
	if l.rim == 4:
		# néon : anneau et rayons lumineux
		var glow := mat(Color("25e0ff"), 0.3, 1.3)
		part(hub, cyl(), glow, Vector3.ZERO, Vector3(d * 0.76, w * 1.03, d * 0.76), flat)
		part(hub, cyl(), mat(Color("14151a"), 0.9), Vector3.ZERO, Vector3(d * 0.64, w * 1.06, d * 0.64), flat)
		for k in 3:
			part(hub, rounded(), glow, Vector3.ZERO, Vector3(w * 1.1, d * 0.6, d * 0.07), Vector3(PI * k / 3.0, 0, 0))
		return
	if l.rim == 5:
		part(hub, cyl(), mat(Color("49b84f"), 0.6), Vector3.ZERO, Vector3(d * 0.74, w * 1.02, d * 0.74), flat)
		for k in 5:
			var a := TAU * k / 5.0
			part(hub, ball(), mat(Color.WHITE, 0.6), Vector3(0, cos(a), sin(a)) * d * 0.2, Vector3(w * 1.14, d * 0.27, d * 0.27))
		part(hub, cyl(), mat(Color("ffc21f"), 0.5), Vector3.ZERO, Vector3(d * 0.22, w * 1.2, d * 0.22), flat)
		return
	if l.rim == 2:
		part(hub, cyl(), c, Vector3.ZERO, Vector3(d * 0.74, w * 1.08, d * 0.74), flat)
		part(hub, cyl(), dark, Vector3.ZERO, Vector3(d * 0.5, w * 1.1, d * 0.5), flat)
		part(hub, cyl(), c, Vector3.ZERO, Vector3(d * 0.42, w * 1.13, d * 0.42), flat)
		part(hub, rounded(), dark, Vector3(0, d * 0.13, 0), Vector3(w * 1.17, d * 0.07, d * 0.07))
		return
	part(hub, cyl(), c, Vector3.ZERO, Vector3(d * 0.74, w * 1.02, d * 0.74), flat)
	part(hub, cyl(), mat(Color("14151a"), 0.9), Vector3.ZERO, Vector3(d * 0.62, w * 1.05, d * 0.62), flat)
	for k in 5:
		var a := TAU * k / 5.0
		part(hub, rounded(), c, Vector3(0, cos(a), sin(a)) * d * 0.17, Vector3(w * 1.12, d * 0.34, d * 0.11), Vector3(a, 0, 0))
	part(hub, cyl(), c, Vector3.ZERO, Vector3(d * 0.2, w * 1.16, d * 0.2), flat)

## Toit ouvrant : le pilote dépasse, visible depuis la caméra de course.
static func _sunroof(b: Node3D, l: Dictionary, p: Vector3) -> void:
	part(b, cyl(), mat(Color("15161b"), 0.8), p, Vector3(0.74, 0.06, 0.74))
	pilot(b, p - Vector3(0, 0.08, 0), helmet_of(l), 0.92, l.hat)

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

## Pneu aux épaules arrondies, axe X, diamètre et largeur 1.
static var _tyre: ArrayMesh
static func tyre() -> ArrayMesh:
	if _tyre == null:
		var prof := [Vector2(-0.44, 0.3), Vector2(-0.5, 0.36), Vector2(-0.49, 0.43), Vector2(-0.4, 0.485), Vector2(-0.2, 0.5),
			Vector2(0.2, 0.5), Vector2(0.4, 0.485), Vector2(0.49, 0.43), Vector2(0.5, 0.36), Vector2(0.44, 0.3)]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 28
		for i in prof.size():
			for k in n + 1:
				var a := TAU * k / n
				st.add_vertex(Vector3(prof[i].x, cos(a) * prof[i].y, sin(a) * prof[i].y))
		for i in prof.size() - 1:
			for k in n:
				var q := i * (n + 1) + k
				for j: int in [q, q + n + 1, q + 1, q + 1, q + n + 1, q + n + 2]:
					st.add_index(j)
		st.generate_normals()
		_tyre = st.commit()
	return _tyre
