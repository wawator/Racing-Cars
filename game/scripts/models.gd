class_name Models
extends RefCounted
## Les 4 voitures, en formes simples (avant = +Z). Chaque fonction remplit
## `body` et renvoie les roues : [position, rayon, largeur].

const NAMES := {"citadine": "Citadine", "buggy": "Buggy", "muscle": "Muscle car", "kart": "Kart"}
const COLORS := {"citadine": Color("f57c1f"), "buggy": Color("7cc62f"), "muscle": Color("7b3fc4"), "kart": Color("e5322d")}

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

static func build(kind: String, body: Node3D) -> Array:
	match kind:
		"buggy": return _buggy(body)
		"muscle": return _muscle(body)
		"kart": return _kart(body)
	return _citadine(body)

static func _citadine(b: Node3D) -> Array:
	var orange := mat(COLORS.citadine)
	var cream := mat(Color("f3e6c8"), 0.5)
	var dark := mat(Color("23252c"), 0.8)
	var wood := mat(Color("b98249"), 0.7)
	part(b, ball(), orange, Vector3(0, 0.62, 0.02), Vector3(1.5, 0.95, 2.25))
	part(b, ball(), orange, Vector3(0, 0.98, -0.12), Vector3(1.28, 1.05, 1.5))
	part(b, ball(), mat(Color("1f2d3a"), 0.08), Vector3(0, 1.0, 0), Vector3(1.31, 0.8, 1.42))
	part(b, ball(), orange, Vector3(0, 1.2, -0.14), Vector3(1.2, 0.72, 1.36))
	for z: float in [-0.98, 0.98]:
		part(b, rounded(), cream, Vector3(0, 0.36, z), Vector3(1.5, 0.38, 0.4))
	for s: float in [-1.0, 1.0]:
		part(b, rounded(), cream, Vector3(s * 0.68, 0.34, 0), Vector3(0.16, 0.18, 1.2))
		part(b, ball(), cream, Vector3(s * 0.42, 0.72, 0.94), Vector3(0.4, 0.46, 0.22))
		part(b, ball(), mat(Color("fff3c4"), 0.3, 0.8), Vector3(s * 0.42, 0.72, 0.99), Vector3(0.31, 0.37, 0.2))
		part(b, ball(), dark, Vector3(s * 0.4, 0.72, 1.07), Vector3(0.12, 0.2, 0.08))
		part(b, rounded(), wood, Vector3(s * 0.36, 1.64, -0.14), Vector3(0.08, 0.1, 1.0))
	for k in 4:
		part(b, rounded(), wood, Vector3(0, 1.68, -0.52 + k * 0.25), Vector3(0.86, 0.05, 0.12))
	part(b, rounded(), mat(Color("ff3b30"), 0.4, 0.9), Vector3(0, 0.74, -1.04), Vector3(0.9, 0.12, 0.1))
	return [[Vector3(0.7, 0.36, 0.7), 0.36, 0.3], [Vector3(-0.7, 0.36, 0.7), 0.36, 0.3],
		[Vector3(0.7, 0.36, -0.7), 0.36, 0.3], [Vector3(-0.7, 0.36, -0.7), 0.36, 0.3]]

static func _buggy(b: Node3D) -> Array:
	var green := mat(COLORS.buggy)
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
	pilot(b, Vector3(0, 0.95, -0.15), Color("55b82e"), 0.95)
	return [[Vector3(0.84, 0.5, 0.8), 0.5, 0.44], [Vector3(-0.84, 0.5, 0.8), 0.5, 0.44],
		[Vector3(0.84, 0.5, -0.8), 0.5, 0.44], [Vector3(-0.84, 0.5, -0.8), 0.5, 0.44]]

static func _muscle(b: Node3D) -> Array:
	var violet := mat(COLORS.muscle, 0.25)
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
		part(b, rounded(), dark, Vector3(s * 0.62, 1.2, -1.15), Vector3(0.08, 0.36, 0.16))
		for k in 3:
			part(b, cyl(), chrome, Vector3(s * 0.8, 0.36, 0.1 - k * 0.14), Vector3(0.12, 0.3, 0.12), Vector3(0, 0, s * 1.0))
	part(b, rounded(), violet, Vector3(0, 1.38, -1.18), Vector3(1.6, 0.08, 0.4))
	part(b, rounded(), chrome, Vector3(0, 0.4, 1.28), Vector3(1.5, 0.22, 0.26))
	part(b, rounded(), chrome, Vector3(0, 0.42, -1.26), Vector3(1.6, 0.2, 0.2))
	part(b, rounded(), mat(Color("c9f1ff"), 0.2, 1.2), Vector3(0, 0.74, 1.27), Vector3(1.24, 0.09, 0.1))
	part(b, rounded(), dark, Vector3(0, 1.0, 0.55), Vector3(0.5, 0.26, 0.56))
	part(b, rounded(), chrome, Vector3(0, 1.22, 0.58), Vector3(0.62, 0.24, 0.5))
	part(b, rounded(), dark, Vector3(0, 1.23, 0.82), Vector3(0.5, 0.13, 0.06))
	return [[Vector3(0.7, 0.36, 0.82), 0.36, 0.32], [Vector3(-0.7, 0.36, 0.82), 0.36, 0.32],
		[Vector3(0.8, 0.5, -0.76), 0.5, 0.5], [Vector3(-0.8, 0.5, -0.76), 0.5, 0.5]]

static func _kart(b: Node3D) -> Array:
	var red := mat(COLORS.kart, 0.25)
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
	pilot(b, Vector3(0, 0.62, -0.12), Color("ffc21f"), 1.05)
	return [[Vector3(0.68, 0.32, 0.72), 0.32, 0.34], [Vector3(-0.68, 0.32, 0.72), 0.32, 0.34],
		[Vector3(0.74, 0.38, -0.75), 0.38, 0.46], [Vector3(-0.74, 0.38, -0.75), 0.38, 0.46]]
