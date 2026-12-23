class_name Models
extends RefCounted
## Les 4 voitures, en formes simples (avant = +Z). Chaque fonction remplit
## `body` et renvoie les roues : [position, rayon, largeur].

const NAMES := {"citadine": "Citadine", "buggy": "Buggy", "muscle": "Muscle car", "kart": "Kart"}
const COLORS := {"citadine": Color("f57c1f"), "buggy": Color("7cc62f"), "muscle": Color("7b3fc4"), "kart": Color("e5322d")}

## Garage. L'indice 0 est toujours « d'origine ».
const KINDS := ["citadine", "buggy", "muscle", "kart"]
const PAINTS := [Color.WHITE, Color("e5322d"), Color("f57c1f"), Color("ffc21f"), Color("5fbf3a"), Color("22b8a6"),
	Color("2f86e0"), Color("7b3fc4"), Color("f06fa8"), Color("f4f2ec"), Color("2b2d36")]
const HELMETS := {"citadine": Color("f4f2ec"), "buggy": Color("55b82e"), "muscle": Color("f4f2ec"), "kart": Color("ffc21f")}
const RIMS := ["Origine", "Étoile", "Pleine", "Or"]
const WINGS := ["Origine", "Sport", "Géant"]
const LOOK := {"kind": "citadine", "paint": 0, "rim": 0, "wing": 0, "helmet": 0, "open": false}
## Caractère de chaque voiture, en multiples des réglages du joueur.
const STATS := {
	"citadine": {"speed": 1.0, "turn": 1.0, "slide": 1.0, "gain": 1.0, "dirt": 0.6, "dots": [2, 3, 1], "txt": "Facile et stable, idéale pour débuter"},
	"buggy": {"speed": 1.0, "turn": 1.03, "slide": 1.08, "gain": 1.15, "dirt": 0.85, "dots": [2, 2, 2], "txt": "Ralentit à peine quand il mord le bord de la piste"},
	"muscle": {"speed": 1.05, "turn": 0.98, "slide": 1.18, "gain": 1.4, "dirt": 0.55, "dots": [3, 1, 3], "txt": "Grosse glisse, turbo très rapide à charger"},
	"kart": {"speed": 1.035, "turn": 1.05, "slide": 1.04, "gain": 1.1, "dirt": 0.45, "dots": [3, 2, 2], "txt": "Vif et rapide, mais ne pardonne pas les écarts"},
}

## Nettoie une apparence lue dans un fichier ou reçue d'un autre téléphone.
static func clean(l) -> Dictionary:
	var o := LOOK.duplicate()
	if not l is Dictionary:
		return o
	if l.get("kind") in KINDS:
		o.kind = l.kind
	for k: String in {"paint": PAINTS, "rim": RIMS, "wing": WINGS, "helmet": PAINTS}:
		var n: int = {"paint": PAINTS, "rim": RIMS, "wing": WINGS, "helmet": PAINTS}[k].size()
		if l.get(k) is int:
			o[k] = clampi(l[k], 0, n - 1)
	o.open = l.get("open") is bool and l.open
	return o

static func paint_of(l: Dictionary) -> Color:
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
static func pilot(body: Node3D, p: Vector3, helmet: Color, s := 1.0) -> void:
	var white := mat(Color("f4f4f0"), 0.6)
	part(body, ball(), white, p, Vector3(0.46, 0.5, 0.4) * s)
	part(body, ball(), mat(helmet, 0.2), p + Vector3(0, 0.42, 0) * s, Vector3.ONE * 0.56 * s)
	part(body, ball(), mat(Color("0c0d12"), 0.08), p + Vector3(0, 0.42, 0.07) * s, Vector3(0.5, 0.26, 0.5) * s)
	part(body, rounded(), white, p + Vector3(0, 0.66, -0.02) * s, Vector3(0.1, 0.1, 0.42) * s)
	for x: float in [-1.0, 1.0]:
		part(body, ball(), white, p + Vector3(x * 0.24, 0.05, 0.2) * s, Vector3(0.16, 0.16, 0.42) * s)

static func build(l: Dictionary, body: Node3D) -> Array:
	var paint := mat(paint_of(l), 0.28)
	match l.kind:
		"buggy":
			_wing(body, paint, l.wing, 1.05, -1.0, 1.55)
			return _buggy(body, paint, l)
		"muscle":
			_wing(body, paint, l.wing, 1.0, -1.2, 1.6)
			return _muscle(body, paint, l)
		"kart":
			_wing(body, paint, l.wing, 0.7, -1.22, 1.35)
			return _kart(body, paint, l)
	_wing(body, paint, l.wing, 0.95, -1.12, 1.45)
	return _citadine(body, paint, l)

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
	var d := r * 2.0
	var flat := Vector3(0, 0, PI / 2)
	var dark := mat(Color("23252c"), 0.8)
	part(hub, tyre(), dark, Vector3.ZERO, Vector3(w, d, d))
	if l.rim == 0 and l.kind == "citadine":
		part(hub, cyl(), dark, Vector3.ZERO, Vector3(d * 0.62, w * 0.9, d * 0.62), flat)
		var face := mat(Color.WHITE, 0.45)
		face.albedo_texture = preload("res://assets/cars/jante-citadine.png")
		face.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		var q := QuadMesh.new()
		for s: float in [-1.0, 1.0]:
			part(hub, q, face, Vector3(s * w * 0.47, 0, 0), Vector3(d * 0.68, d * 0.68, 1), Vector3(0, s * PI / 2, 0))
		return
	if l.rim == 0:
		var rim := mat(Color("c3c8d0"), 0.4)
		part(hub, cyl(), rim, Vector3.ZERO, Vector3(d * 0.6, w * 1.06, d * 0.6), flat)
		part(hub, rounded(), dark, Vector3.ZERO, Vector3(w * 1.12, d * 0.13, d * 0.42))
		return
	var c := mat(Color("eab02c"), 0.25, 0.0, 0.35) if l.rim == 3 else mat(Color("e4e8ee"), 0.25, 0.0, 0.3)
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
	pilot(b, p - Vector3(0, 0.08, 0), helmet_of(l), 0.92)

## Carrosserie sculptée d'après la fiche (voir tools/sculpter.py).
static func sculpted(b: Node3D, id: String, l: Dictionary, origin: Color) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/repeinte.gdshader")
	m.set_shader_parameter("tex", load("res://assets/cars/%s.png" % id))
	m.set_shader_parameter("origin", origin)
	m.set_shader_parameter("repaint", l.paint != 0)
	m.set_shader_parameter("paint", paint_of(l))
	part(b, load("res://assets/cars/%s.obj" % id), m, Vector3.ZERO)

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
				for j: int in [q, q + 1, q + n + 1, q + 1, q + n + 2, q + n + 1]:
					st.add_index(j)
		st.generate_normals()
		_tyre = st.commit()
	return _tyre

static func _citadine(b: Node3D, orange: Material, l: Dictionary) -> Array:
	var wood := mat(Color("b98249"), 0.7)
	var dark := mat(Color("23252c"), 0.4)
	sculpted(b, "citadine", l, Color(0.875, 0.475, 0.149))
	for s: float in [-1.0, 1.0]:
		bar(b, orange, Vector3(s * 0.66, 0.98, 0.42), Vector3(s * 0.84, 1.08, 0.44), 0.035)
		part(b, ball(), orange, Vector3(s * 0.88, 1.12, 0.45), Vector3(0.2, 0.18, 0.16))
		part(b, ball(), dark, Vector3(s * 0.88, 1.12, 0.41), Vector3(0.15, 0.13, 0.12))
		if not l.open:
			var x := s * 0.4
			var c := [Vector3(x, 1.6, 0.32), Vector3(x, 1.8, 0.24), Vector3(x, 1.84, -0.12), Vector3(x, 1.8, -0.5), Vector3(x, 1.58, -0.6)]
			for i in 4:
				bar(b, wood, c[i], c[i + 1], 0.045)
				part(b, ball(), wood, c[i], Vector3.ONE * 0.09)
	if l.open:
		_sunroof(b, l, Vector3(0, 1.68, -0.12))
	for k in (0 if l.open else 6):
		part(b, rounded(), wood, Vector3(0, 1.76, -0.45 + k * 0.13), Vector3(0.84, 0.045, 0.085))
	return [[Vector3(0.7, 0.31, 0.552), 0.31, 0.3], [Vector3(-0.7, 0.31, 0.552), 0.31, 0.3],
		[Vector3(0.7, 0.31, -0.642), 0.31, 0.3], [Vector3(-0.7, 0.31, -0.642), 0.31, 0.3]]

static func _buggy(b: Node3D, green: Material, l: Dictionary) -> Array:
	var cage := mat(Color("4a4d57"), 0.45)
	var spring := mat(Color("f08a24"), 0.5)
	part(b, rounded(), cage, Vector3(0, 0.55, 0), Vector3(0.8, 0.25, 1.9))
	part(b, rounded(), green, Vector3(0, 0.8, 0.62), Vector3(0.95, 0.38, 1.05), Vector3(0.18, 0, 0))
	part(b, rounded(), green, Vector3(0, 0.78, -0.55), Vector3(1.05, 0.42, 1.0))
	for s: float in [-1.0, 1.0]:
		part(b, rounded(), green, Vector3(s * 0.52, 0.78, 0), Vector3(0.18, 0.34, 1.1))
		for z: float in [-0.8, 0.8]:
			part(b, ball(), green, Vector3(s * 0.72, 1.04, z), Vector3(0.6, 0.24, 0.95))
			part(b, cyl(), spring, Vector3(s * 0.5, 0.75, z), Vector3(0.17, 0.5, 0.17))
		bar(b, cage, Vector3(s * 0.48, 0.95, 0.42), Vector3(s * 0.42, 1.7, 0.1))
		bar(b, cage, Vector3(s * 0.42, 1.7, 0.1), Vector3(s * 0.42, 1.66, -0.5))
		bar(b, cage, Vector3(s * 0.42, 1.66, -0.5), Vector3(s * 0.46, 0.95, -0.95))
		part(b, ball(), mat(Color("ff3b30"), 0.4, 0.8), Vector3(s * 0.42, 0.85, -1.05), Vector3(0.2, 0.14, 0.1))
	for z: float in [0.1, -0.5]:
		bar(b, cage, Vector3(-0.42, 1.68, z), Vector3(0.42, 1.68, z))
	for k in 4:
		part(b, ball(), mat(Color("fff6d8"), 0.2, 0.7), Vector3(-0.33 + k * 0.22, 1.82, 0.14), Vector3(0.19, 0.19, 0.14))
	bar(b, cage, Vector3(-0.5, 0.55, 1.2), Vector3(0.5, 0.55, 1.2), 0.07)
	bar(b, cage, Vector3(-0.42, 0.8, 1.2), Vector3(0.42, 0.8, 1.2), 0.05)
	pilot(b, Vector3(0, 0.95, -0.15), helmet_of(l), 0.95)
	return [[Vector3(0.84, 0.5, 0.8), 0.5, 0.44], [Vector3(-0.84, 0.5, 0.8), 0.5, 0.44],
		[Vector3(0.84, 0.5, -0.8), 0.5, 0.44], [Vector3(-0.84, 0.5, -0.8), 0.5, 0.44]]

static func _muscle(b: Node3D, violet: Material, l: Dictionary) -> Array:
	var white := mat(Color("f7f5f0"), 0.35)
	var chrome := mat(Color("cfd4dc"), 0.25, 0.0, 0.5)
	var dark := mat(Color("20222a"), 0.5)
	part(b, rounded(), violet, Vector3(0, 0.62, 0.05), Vector3(1.42, 0.62, 2.5))
	part(b, rounded(), violet, Vector3(0, 0.72, -0.72), Vector3(1.72, 0.66, 1.1))
	part(b, rounded(), mat(Color("1b2430"), 0.08), Vector3(0, 1.08, -0.42), Vector3(1.16, 0.5, 1.15))
	part(b, rounded(), violet, Vector3(0, 1.29, -0.46), Vector3(1.1, 0.16, 0.86))
	for s: float in [-1.0, 1.0]:
		part(b, rounded(), white, Vector3(s * 0.2, 0.93, 0.62), Vector3(0.22, 0.05, 1.3))
		part(b, rounded(), white, Vector3(s * 0.2, 1.37, -0.46), Vector3(0.22, 0.05, 0.8))
		part(b, rounded(), mat(Color("ff4a26"), 0.4, 0.9), Vector3(s * 0.52, 0.8, -1.27), Vector3(0.34, 0.2, 0.1))
		if l.wing == 0:
			part(b, rounded(), dark, Vector3(s * 0.62, 1.2, -1.15), Vector3(0.08, 0.36, 0.16))
		for k in 3:
			part(b, cyl(), chrome, Vector3(s * 0.8, 0.36, 0.1 - k * 0.14), Vector3(0.12, 0.3, 0.12), Vector3(0, 0, s * 1.0))
	if l.wing == 0:
		part(b, rounded(), violet, Vector3(0, 1.38, -1.18), Vector3(1.6, 0.08, 0.4))
	if l.open:
		_sunroof(b, l, Vector3(0, 1.38, -0.42))
	part(b, rounded(), chrome, Vector3(0, 0.4, 1.28), Vector3(1.5, 0.22, 0.26))
	part(b, rounded(), chrome, Vector3(0, 0.42, -1.26), Vector3(1.6, 0.2, 0.2))
	part(b, rounded(), mat(Color("c9f1ff"), 0.2, 1.2), Vector3(0, 0.74, 1.27), Vector3(1.24, 0.09, 0.1))
	part(b, rounded(), dark, Vector3(0, 1.0, 0.55), Vector3(0.5, 0.26, 0.56))
	part(b, rounded(), chrome, Vector3(0, 1.22, 0.58), Vector3(0.62, 0.24, 0.5))
	part(b, rounded(), dark, Vector3(0, 1.23, 0.82), Vector3(0.5, 0.13, 0.06))
	return [[Vector3(0.7, 0.36, 0.82), 0.36, 0.32], [Vector3(-0.7, 0.36, 0.82), 0.36, 0.32],
		[Vector3(0.8, 0.5, -0.76), 0.5, 0.5], [Vector3(-0.8, 0.5, -0.76), 0.5, 0.5]]

static func _kart(b: Node3D, red: Material, l: Dictionary) -> Array:
	var white := mat(Color("f7f5f0"), 0.35)
	var dark := mat(Color("23252c"), 0.6)
	var chrome := mat(Color("cfd4dc"), 0.25, 0.0, 0.5)
	part(b, rounded(), dark, Vector3(0, 0.26, 0), Vector3(0.9, 0.14, 2.0))
	part(b, rounded(), red, Vector3(0, 0.3, 1.12), Vector3(1.6, 0.26, 0.5))
	part(b, rounded(), red, Vector3(0, 0.5, 0.72), Vector3(0.56, 0.3, 0.95), Vector3(0.32, 0, 0))
	part(b, rounded(), white, Vector3(0, 0.62, 0.74), Vector3(0.2, 0.14, 0.9), Vector3(0.32, 0, 0))
	for s: float in [-1.0, 1.0]:
		part(b, rounded(), red, Vector3(s * 0.62, 0.38, -0.02), Vector3(0.4, 0.32, 0.8))
		part(b, rounded(), white, Vector3(s * 0.62, 0.5, -0.02), Vector3(0.3, 0.12, 0.6))
		part(b, cyl(), chrome, Vector3(s * 0.3, 0.72, -1.05), Vector3(0.17, 0.6, 0.17), Vector3(-0.9, 0, 0))
	part(b, rounded(), dark, Vector3(0, 0.62, -0.42), Vector3(0.62, 0.72, 0.16), Vector3(-0.2, 0, 0))
	part(b, rounded(), chrome, Vector3(0, 0.62, -0.82), Vector3(0.62, 0.5, 0.5))
	part(b, rounded(), chrome, Vector3(0, 0.98, -0.8), Vector3(0.44, 0.24, 0.42))
	bar(b, dark, Vector3(0, 0.55, 0.5), Vector3(0, 0.82, 0.3), 0.03)
	part(b, cyl(), dark, Vector3(0, 0.83, 0.29), Vector3(0.4, 0.05, 0.4), Vector3(0.9, 0, 0))
	pilot(b, Vector3(0, 0.62, -0.12), helmet_of(l), 1.05)
	return [[Vector3(0.68, 0.32, 0.72), 0.32, 0.34], [Vector3(-0.68, 0.32, 0.72), 0.32, 0.34],
		[Vector3(0.74, 0.38, -0.75), 0.38, 0.46], [Vector3(-0.74, 0.38, -0.75), 0.38, 0.46]]
