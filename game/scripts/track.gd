class_name Track
extends Node3D
## Circuit fermé : polygone aux coins arrondis, échantillonné à pas régulier.

const HALF := 4.0          # demi-largeur de la route
const WALL := 5.6          # distance du centre aux barrières
const STEP := 0.5
## x, z, rayon du virage
const CORNERS := [
	[52.0, 30.0, 11.0], [52.0, 8.0, 11.0], [8.0, 8.0, 10.0], [8.0, -12.0, 10.0],
	[52.0, -12.0, 10.0], [52.0, -32.0, 10.0], [-12.0, -32.0, 14.0],
	[-24.0, 8.0, 10.0], [-52.0, 8.0, 11.0], [-52.0, 30.0, 11.0],
]
const FLOUR := [[Vector2(30, 8), 4.5], [Vector2(-18, -11), 5.0]]

var pts: PackedVector2Array = []
var tan: PackedVector2Array = []
var curv: PackedFloat32Array = []

func _init() -> void:
	_sample()

func _sample() -> void:
	var raw: PackedVector2Array = [Vector2(0, 30)]
	var n := CORNERS.size()
	for i in n:
		var a := Vector2(CORNERS[(i - 1 + n) % n][0], CORNERS[(i - 1 + n) % n][1])
		var p := Vector2(CORNERS[i][0], CORNERS[i][1])
		var b := Vector2(CORNERS[(i + 1) % n][0], CORNERS[(i + 1) % n][1])
		var u := (a - p).normalized()
		var v := (b - p).normalized()
		var half_ang := acos(clampf(u.dot(v), -1, 1)) * 0.5
		var r: float = CORNERS[i][2]
		var c := p + (u + v).normalized() * (r / sin(half_ang))
		var s := p + u * (r / tan(half_ang))
		var e := p + v * (r / tan(half_ang))
		var a0 := (s - c).angle()
		var da := wrapf((e - c).angle() - a0, -PI, PI)
		for k in 33:
			raw.append(c + Vector2.from_angle(a0 + da * k / 32.0) * r)
	raw.append(raw[0])
	var total := 0.0
	for i in raw.size() - 1:
		total += raw[i].distance_to(raw[i + 1])
	var count := int(total / STEP)
	var d := total / count
	var seg := 0
	var acc := 0.0
	for i in count:
		var target := i * d
		while acc + raw[seg].distance_to(raw[seg + 1]) < target:
			acc += raw[seg].distance_to(raw[seg + 1])
			seg += 1
		var l := raw[seg].distance_to(raw[seg + 1])
		pts.append(raw[seg].lerp(raw[seg + 1], (target - acc) / l if l > 0.0 else 0.0))
	for i in count:
		tan.append((pts[(i + 1) % count] - pts[(i - 1 + count) % count]).normalized())
	for i in count:
		curv.append(tan[(i - 3 + count) % count].angle_to(tan[(i + 3) % count]) / (6.0 * d))

func size() -> int:
	return pts.size()

func normal(i: int) -> Vector2:
	return Vector2(-tan[i].y, tan[i].x)

## Point le plus proche, cherché autour du dernier indice connu.
func nearest(p: Vector2, last: int, window := 24) -> int:
	var best := last
	var bd := INF
	for k in range(-window, window + 1):
		var i := posmod(last + k, pts.size())
		var d := p.distance_squared_to(pts[i])
		if d < bd:
			bd = d
			best = i
	return best

func in_flour(p: Vector2) -> bool:
	for f in FLOUR:
		if p.distance_to(f[0]) < f[1]:
			return true
	return false

# ---------------------------------------------------------------- dessin

func _ready() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_strip(st, -WALL - 0.5, WALL + 0.5, 0.02, func(_i): return Color("4b4f5a"))
	_strip(st, -HALF, HALF, 0.04, func(_i): return Color("3a3d47"))
	for s: float in [-1.0, 1.0]:
		_strip(st, s * HALF - 0.14, s * HALF + 0.14, 0.06, func(_i): return Color("f4f1e8"))
		_strip(st, s * (HALF + 0.5) - 0.35, s * (HALF + 0.5) + 0.35, 0.07,
			func(i): return (Color("e23b3b") if (i / 4) % 2 == 0 else Color("fafafa")),
			func(i): return absf(curv[i]) > 0.03)
	_strip(st, -0.12, 0.12, 0.06, func(_i): return Color("d9d6cc"), func(i): return (i / 6) % 2 == 0)
	# damier de départ
	for row in 2:
		for col in 8:
			var c := Color.WHITE if (row + col) % 2 == 0 else Color("16171c")
			var x := pts[0].x + row * 1.0
			var z := pts[0].y - HALF + col
			_quad(st, Vector3(x, 0.08, z), Vector3(x + 1, 0.08, z), Vector3(x + 1, 0.08, z + 1), Vector3(x, 0.08, z + 1), c, c)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.9
	mi.material_override = m
	add_child(mi)
	_barriers()

func _strip(st: SurfaceTool, a: float, b: float, y: float, col: Callable, cond := Callable()) -> void:
	for i in pts.size():
		if cond.is_valid() and not cond.call(i):
			continue
		var j := (i + 1) % pts.size()
		var p := pts[i] + normal(i) * a
		var q := pts[j] + normal(j) * a
		var r := pts[j] + normal(j) * b
		var s := pts[i] + normal(i) * b
		_quad(st, Vector3(p.x, y, p.y), Vector3(q.x, y, q.y), Vector3(r.x, y, r.y), Vector3(s.x, y, s.y), col.call(i), col.call(i))

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, c1: Color, _c2: Color) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_normal(Vector3.UP)
		st.set_color(c1)
		st.add_vertex(v)

## Fagots de spaghettis et cuillères en bois, en MultiMesh pour rester léger.
func _barriers() -> void:
	var stick := CylinderMesh.new()
	stick.top_radius = 0.42
	stick.bottom_radius = 0.42
	stick.height = 3.3
	stick.radial_segments = 7
	stick.rings = 1
	var band := CylinderMesh.new()
	band.top_radius = 0.5
	band.bottom_radius = 0.5
	band.height = 0.35
	band.radial_segments = 10
	band.rings = 1
	var sticks: Array[Transform3D] = []
	var scol: Array[Color] = []
	var bands: Array[Transform3D] = []
	var bcol: Array[Color] = []
	var pins := [Color("e5484d"), Color("2f8fd8"), Color("f3c02c"), Color("43a95a")]
	for s: float in [-1.0, 1.0]:
		var prev := Vector2.INF
		var k := 0
		for i in pts.size():
			var p: Vector2 = pts[i] + normal(i) * s * (WALL + 0.35)
			if prev != Vector2.INF and p.distance_to(prev) < 3.5:
				continue
			prev = p
			var yaw := atan2(tan[i].x, tan[i].y)
			var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI / 2)
			sticks.append(Transform3D(b, Vector3(p.x, 0.42, p.y)))
			scol.append(Color("f2cf5b") if k % 4 != 3 else Color("b97a43"))
			bands.append(Transform3D(b, Vector3(p.x, 0.42, p.y)))
			bcol.append(pins[k % 4])
			k += 1
	_multi(stick, sticks, scol)
	_multi(band, bands, bcol)

func _multi(mesh: Mesh, xf: Array[Transform3D], cols: Array[Color]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	var m := StandardMaterial3D.new()
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.6
	n.material_override = m
	add_child(n)
