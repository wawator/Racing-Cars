class_name Track
extends Node3D
## Circuit fermé : polygone aux coins arrondis, échantillonné à pas régulier.

const HALF := 4.0          # demi-largeur de la route
const WALL := 5.6          # distance du centre aux barrières
const STEP := 0.5
## Les cartes. corners : x, z, rayon du virage. patches : centre, rayon, matière.
## ramps : indice, décalage latéral, demi-largeur, longueur, hauteur. boxes : indices des rangées de surprises.
const MAPS := {
	"cuisine": {
		"name": "La cuisine", "grip": 1.0,
		"corners": [
			[70.7, 40.8, 14.3], [70.7, 10.9, 14.3], [10.9, 10.9, 13.0], [10.9, -16.3, 13.0],
			[70.7, -16.3, 13.0], [70.7, -43.5, 13.0], [-16.3, -43.5, 18.2],
			[-32.6, 10.9, 13.0], [-70.7, 10.9, 14.3], [-70.7, 40.8, 14.3]],
		"patches": [[Vector2(41, 10.9), 5.2, "farine"], [Vector2(-24.9, -14.9), 5.6, "farine"]],
		"ramps": [], "boxes": [95, 440, 640, 890], "snail": -1},
	"jardin": {
		"name": "Le jardin", "grip": 0.8,
		"corners": [
			[73.4, 40.8, 16.2], [72.1, -44.9, 15.5], [36.7, -42.2, 16.2], [39.4, 10.9, 15.0], [1.4, 12.2, 15.0],
			[4.1, -44.9, 16.2], [-73.4, -40.8, 16.2], [-72.1, -4.1, 15.0], [-32.6, -8.2, 15.0], [-32.6, 40.8, 16.2]],
		"patches": [[Vector2(39.6, -12.3), 5.0, "boue"], [Vector2(-31.2, 15), 4.4, "boue"], [Vector2(-53, -6), 8.0, "sable"]],
		"ramps": [[208, 0.0, 2.3, 9.0, 1.7]], "boxes": [940, 310, 570, 790], "snail": 40},
	"bain": {
		"name": "La salle de bain", "grip": 0.95,
		"corners": [
			[84.0, 42.0, 18.0], [82.0, -50.0, 17.0], [48.0, -48.0, 16.5], [50.0, 12.0, 14.5], [20.0, 14.0, 14.0],
			[18.0, -48.0, 16.0], [-28.0, -50.0, 17.0], [-24.0, -14.0, 13.0], [-56.0, -16.0, 14.0], [-58.0, -50.0, 13.0],
			[-88.0, -48.0, 14.0], [-84.0, 12.0, 16.0], [-46.0, 8.0, 13.0], [-42.0, 42.0, 14.0]],
		"patches": [[Vector2(82.4, 19), 4.6, "savon"], [Vector2(19.6, -20), 4.2, "savon"], [Vector2(-26.2, -31), 4.4, "savon"]],
		"ramps": [[262, 0.0, 2.6, 9.0, 1.8], [985, 0.0, 2.6, 8.0, 1.5]], "boxes": [60, 320, 690, 900, 1085], "snail": -1},
	"chambre": {
		"name": "La chambre, la nuit", "grip": 0.95, "night": true,
		"corners": [
			[88.0, 40.0, 20.0], [86.0, -18.0, 16.0], [52.0, -14.0, 14.0], [54.0, -54.0, 17.0], [-2.0, -52.0, 18.0],
			[4.0, -12.0, 14.0], [30.0, 15.0, 11.5], [-27.0, 11.0, 14.0], [-33.0, -52.0, 15.0], [-65.0, -52.0, 14.5],
			[-62.0, -12.0, 13.0], [-92.0, -8.0, 14.0], [-88.0, 40.0, 18.0]],
		"patches": [],
		"ramps": [[393, 0.0, 2.6, 8.0, 1.5], [1075, 0.0, 2.6, 9.0, 1.8]], "boxes": [60, 340, 640, 860], "snail": -1,
		"train": Vector2(-30.0, -21.0), "gaps": [Vector2(-28.8, -14.5), Vector2(-30.2, -27.5)]},
}
## Baignoire encastrée de la salle de bain : la piste y passe sur l'eau.
const TUB := Rect2(-106, -68, 102, 95)
## matière -> adhérence, vitesse
const SURFACES := {"farine": [0.55, 1.0], "boue": [0.5, 0.74], "sable": [0.88, 0.85], "savon": [0.42, 1.0]}

var map := "cuisine"
var info: Dictionary
var hazards: Array[Vector2] = []     # ce que les robots contournent
var pts: PackedVector2Array = []
var tan: PackedVector2Array = []
var curv: PackedFloat32Array = []

func _init(m := "cuisine") -> void:
	map = m
	info = MAPS[m]
	_sample()

func _sample() -> void:
	var raw: PackedVector2Array = [Vector2(0, info.corners[0][1])]
	var corners: Array = info.corners
	var n := corners.size()
	for i in n:
		var a := Vector2(corners[(i - 1 + n) % n][0], corners[(i - 1 + n) % n][1])
		var p := Vector2(corners[i][0], corners[i][1])
		var b := Vector2(corners[(i + 1) % n][0], corners[(i + 1) % n][1])
		var u := (a - p).normalized()
		var v := (b - p).normalized()
		var half_ang := acos(clampf(u.dot(v), -1, 1)) * 0.5
		var r: float = corners[i][2]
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

## Matière sous la voiture : [adhérence, vitesse].
func surface(p: Vector2) -> Array:
	for f in info.patches:
		if p.distance_to(f[0]) < f[1]:
			return SURFACES[f[2]]
	return [1.0, 1.0]

## Hauteur du sol : zéro, sauf sur un tremplin.
## Contre le flanc d'un tremplin, la voiture est repoussée à côté.
func ramp_side(p: Vector2, alt: float) -> Vector2:
	for r in info.ramps:
		if ground(p) - alt > 0.45:
			var l: float = (p - pts[r[0]]).dot(normal(r[0])) - r[1]
			if absf(l) <= r[2]:
				return normal(r[0]) * (signf(l) * (r[2] + 0.02) - l)
	return Vector2.ZERO

func ground(p: Vector2) -> float:
	for r in info.ramps:
		var d: Vector2 = p - pts[r[0]]
		var s: float = d.dot(tan[r[0]])
		if s >= 0.0 and s <= r[3] and absf(d.dot(normal(r[0])) - r[1]) <= r[2]:
			return r[4] * s / r[3]
	return 0.0

static func snail_wave(t: float) -> float:
	return sin(t * 0.45 + 1.4)

## L'escargot traverse sans fin, à la même place sur tous les téléphones.
func snail_at(t: float) -> Vector2:
	# au départ il attend dans l'herbe, le temps que tout le monde passe
	var side := lerpf(8.0, 4.3 * snail_wave(t), smoothstep(5.0, 10.0, t))
	return pts[info.snail] + normal(info.snail) * side

const RAIL := 17.0           # demi-longueur des lignes droites du petit train
const BEND := 6.5
const TRAIN_SPEED := 6.0
## Point de la voie ferrée, `s` mètres après le départ : [position, cap].
func rail(s: float) -> Array:
	var c: Vector2 = info.train
	s = fposmod(s, 4.0 * RAIL + TAU * BEND)
	if s < 2.0 * RAIL:
		return [c + Vector2(-RAIL + s, BEND), PI / 2]
	s -= 2.0 * RAIL
	if s < PI * BEND:
		var a := s / BEND
		return [c + Vector2(RAIL + sin(a) * BEND, cos(a) * BEND), PI / 2 + a]
	s -= PI * BEND
	if s < 2.0 * RAIL:
		return [c + Vector2(RAIL - s, -BEND), -PI / 2]
	var a := (s - 2.0 * RAIL) / BEND
	return [c + Vector2(-RAIL - sin(a) * BEND, -cos(a) * BEND), -PI / 2 + a]

## Ce qui bouge sur la piste : l'escargot, ou la locomotive et ses deux wagons.
func movers(t: float) -> Array[Vector2]:
	var l: Array[Vector2] = []
	if info.snail >= 0:
		l.append(snail_at(t))
	if info.has("train"):
		for k in 3:
			l.append(rail(t * TRAIN_SPEED - k * 3.7)[0])
	return l

# ---------------------------------------------------------------- dessin

func _ready() -> void:
	if map == "jardin":
		_dirt()
		_hoses()
		return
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
			_quad(st, Vector3(x, 0.08, z), Vector3(x + 1, 0.08, z), Vector3(x + 1, 0.08, z + 1), Vector3(x, 0.08, z + 1), c, Vector4.ZERO)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := Scenery.shader("""
render_mode diffuse_lambert;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 w;
varying vec3 c;
uniform float lift = 1.0;
void vertex(){
	w = VERTEX;
	c = pow(COLOR.rgb, vec3(2.2 * lift));
}
void fragment(){
	vec3 g = texture(tex, w.xz / 9.0).rgb / 0.216;
	// gomme laissée par les voitures, plus sombre au milieu de chaque voie
	float lane = abs(abs(UV.y) - 1.7 - 0.3 * sin(UV.x * 0.11));
	float rubber = (1.0 - smoothstep(0.1, 1.2, lane)) * (0.6 + 0.4 * sin(UV.x * 0.23 + 1.0));
	ALBEDO = c * mix(vec3(1.0), g, 0.8) * (1.0 - 0.28 * rubber);
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
""", {"tex": Scenery.tex("route"), "lift": 0.72 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0})
	mi.material_override = m
	add_child(mi)
	match map:
		"bain":
			_deck()
			_noodles()
		"chambre":
			_toy_fence()
		_:
			_barriers()

## Tronçons de barrière, une matière différente à chaque fois. Rien au passage du train.
func _parts(length: int, cb: Callable) -> void:
	for s: float in [-1.0, 1.0]:
		var i := 0
		var part := 0 if s < 0 else 1
		while i < pts.size():
			var stop := mini(i + length, pts.size())
			if pts.size() - stop < length / 2:
				stop = pts.size()
			cb.call(s, i, stop, part)
			i = stop
			part += 1

func _clear(i: int, s: float) -> bool:
	for g: Vector2 in info.get("gaps", []):
		var e := _edge(i, s, 0).origin
		if Vector2(e.x, e.z).distance_to(g) < 9.0 and absf(e.z - g.y) < 2.6:
			return false
	return true

## Le bord du plateau qui porte la piste au-dessus de l'eau du bain.
func _deck() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size():
		var j := (i + 1) % pts.size()
		if not TUB.has_point(pts[i]):
			continue
		for s: float in [-1.0, 1.0]:
			var p := pts[i] + normal(i) * s * (WALL + 0.9)
			var q := pts[j] + normal(j) * s * (WALL + 0.9)
			var n := Vector3(normal(i).x, 0, normal(i).y) * s
			var v := [Vector3(p.x, 0.02, p.y), Vector3(q.x, 0.02, q.y), Vector3(q.x, -2.4, q.y), Vector3(p.x, -2.4, p.y)]
			var u := [Vector2(i * 0.05, 0), Vector2((i + 1) * 0.05, 0), Vector2((i + 1) * 0.05, 0.3), Vector2(i * 0.05, 0.3)]
			for k: int in ([0, 1, 2, 0, 2, 3] if s < 0 else [0, 2, 1, 0, 3, 2]):
				st.set_normal(n)
				st.set_color(Color.WHITE)
				st.set_uv(u[k])
				st.add_vertex(v[k])
	_strip(st, -WALL - 0.9, WALL + 0.9, 0.012, func(_i): return Color.WHITE, func(i): return TUB.has_point(pts[i]))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := Scenery.skin("eponge", 0.9, Vector3(1.6, 1.6, 1.6))
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)

## Salle de bain : frites en mousse, brosses à dents et cotons-tiges.
func _noodles() -> void:
	var tube := SurfaceTool.new()
	tube.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foam := [Color("ffc928"), Color("2f86e0"), Color("ff7fb0"), Color("37c0a8")]
	var ends: Array[Transform3D] = []
	var ecol: Array[Color] = []
	var brush: Array[Transform3D] = []
	var bcol: Array[Color] = []
	var swab: Array[Transform3D] = []
	var scol: Array[Color] = []
	_parts(27, func(s: float, i: int, stop: int, part: int):
		if part % 4 == 3:
			for k in range(i + 5, stop - 2, 9):
				brush.append(_edge(k, s, 0.42).rotated_local(Vector3.UP, 0.05 if k % 2 else -0.05))
				bcol.append(foam[(k / 9) % 4])
		elif part % 8 == 5:
			for k in range(i + 2, stop, 4):
				swab.append(_edge(k, s, 0.9))
				scol.append(foam[(k / 4) % 3])
				if k + 4 < stop:
					swab.append(_edge(k + 2, s, 1.25).rotated_local(Vector3.RIGHT, PI / 2))
					scol.append(foam[(k / 4) % 3])
		else:
			var c: Color = foam[(part * 5 + (0 if s < 0 else 2)) % 4]
			_tube(tube, s, i, stop, 0.55, 0.55, c)
			for e: int in [i, stop]:
				ends.append(_edge(e, s, 0.55).rotated_local(Vector3.RIGHT, PI / 2))
				ecol.append(c))
	var mi := MeshInstance3D.new()
	mi.mesh = tube.commit()
	var fm := Models.mat(Color.WHITE, 0.95)
	fm.vertex_color_use_as_albedo = true
	fm.vertex_color_is_srgb = true
	mi.material_override = fm
	add_child(mi)
	_multi(Scenery.lathe([Vector2(0, -0.02), Vector2(0.54, -0.02), Vector2(0.54, 0.02), Vector2(0, 0.02)], 14), ends, ecol, null)
	var hole: Array[Transform3D] = []
	hole.assign(ends)
	_multi(Scenery.lathe([Vector2(0, -0.03), Vector2(0.2, -0.03), Vector2(0.2, 0.03), Vector2(0, 0.03)], 10), hole, [], Models.mat(Color("4a4a55"), 1.0))
	var parts := Track.toothbrush()
	_multi(parts[0], brush, bcol, null)
	_multi(parts[1], brush, [], Models.mat(Color("f7f9fb"), 0.8))
	_multi(Scenery.lathe([Vector2(0.075, -0.8), Vector2(0.075, 0.8)], 7), swab, scol, null)
	_multi(Scenery.lathe([Vector2(0, -1.12), Vector2(0.12, -1.06), Vector2(0.17, -0.9), Vector2(0.09, -0.68), Vector2(0.0, -0.66), Vector2(0.0, 0.66), Vector2(0.09, 0.68), Vector2(0.17, 0.9), Vector2(0.12, 1.06), Vector2(0, 1.12)], 9), swab, [], Models.mat(Color("fbfbf8"), 1.0))

## Brosse à dents le long de Z, longueur 4,4 : [manche, poils].
static var _brush: Array = []
static func toothbrush() -> Array:
	if _brush.is_empty():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var along := Basis(Vector3.RIGHT, PI / 2)
		st.append_from(Scenery.lathe([Vector2(0, -2.2), Vector2(0.2, -2.12), Vector2(0.3, -1.7), Vector2(0.24, -0.4), Vector2(0.14, 0.6), Vector2(0.13, 1.1), Vector2(0, 1.15)], 10), 0, Transform3D(along.scaled(Vector3(1.0, 0.75, 1.0)), Vector3.ZERO))
		st.append_from(_block(Vector3(0.5, 0.2, 1.3)), 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.62)))
		var hair := SurfaceTool.new()
		hair.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 5:
			for x: float in [-0.13, 0.13]:
				var b := BoxMesh.new()
				b.size = Vector3(0.2, 0.42, 0.17)
				hair.append_from(b, 0, Transform3D(Basis.IDENTITY, Vector3(x, 0.3, 1.16 + k * 0.23)))
		_brush = [st.commit(), hair.commit()]
	return _brush

const TOYS := [Color("e5372f"), Color("ffc21f"), Color("2f7fe0"), Color("43a94a"), Color("f58220")]

## Chambre : cubes de bois, crayons debout et dominos.
func _toy_fence() -> void:
	var cubes: Array[Transform3D] = []
	var ccol: Array[Color] = []
	var pens: Array[Transform3D] = []
	var pcol: Array[Color] = []
	var doms: Array[Transform3D] = []
	_parts(30, func(s: float, i: int, stop: int, part: int):
		if part % 4 == 1:
			for k in range(i + 1, stop, 2):
				if _clear(k, s):
					pens.append(_edge(k, s, 0.0).rotated_local(Vector3.BACK, sin(k * 2.3) * 0.05).translated_local(Vector3(0, 0.12 * sin(k * 1.7), 0)))
					pcol.append((TOYS + [Color("8a4fd0"), Color("ff7fb0")])[k / 2 % 7])
		elif part % 4 == 3:
			for k in range(i + 1, stop, 4):
				if _clear(k, s):
					doms.append(_edge(k, s, 0.95))
		else:
			for k in range(i + 2, stop, 5):
				if _clear(k, s):
					cubes.append(_edge(k, s, 0.5))
					ccol.append(TOYS[(k / 5 + part) % 5]))
	_multi(_block(Vector3(0.95, 1.0, 2.25)), cubes, ccol, wood_paint())
	_multi(Scenery.lathe([Vector2(0.42, -0.1), Vector2(0.42, 1.75)], 6), pens, pcol, null)
	_multi(Scenery.lathe([Vector2(0.42, 1.75), Vector2(0.14, 2.3)], 6), pens, [], Models.mat(Color("e9c79a"), 0.9))
	_multi(Scenery.lathe([Vector2(0.15, 2.28), Vector2(0, 2.55)], 6), pens, pcol, null)
	var dots := Scenery.shader("""
render_mode diffuse_lambert;
varying vec3 v;
varying vec3 k;
varying flat float id;
void vertex(){ v = VERTEX; k = NORMAL; id = float(INSTANCE_ID); }
float dot_at(vec2 p, vec2 c){ return 1.0 - smoothstep(0.085, 0.105, length(p - c)); }
float face(vec2 p, float n){
	float d = 0.0;
	if (mod(n, 2.0) > 0.5) d = max(d, dot_at(p, vec2(0.0)));
	if (n > 1.5) d = max(d, max(dot_at(p, vec2(0.24, 0.24)), dot_at(p, vec2(-0.24, -0.24))));
	if (n > 3.5) d = max(d, max(dot_at(p, vec2(-0.24, 0.24)), dot_at(p, vec2(0.24, -0.24))));
	return d;
}
void fragment(){
	float d = 0.0;
	if (abs(k.z) > 0.5){
		d = max(face(v.xy - vec2(0.0, 0.47), 1.0 + mod(id * 3.0, 5.0)), face(v.xy + vec2(0.0, 0.47), 1.0 + mod(id * 7.0 + 2.0, 5.0)));
		d = max(d, (1.0 - smoothstep(0.015, 0.03, abs(v.y))) * step(abs(v.x), 0.38));
	}
	ALBEDO = mix(vec3(0.90, 0.88, 0.80), vec3(0.03), d);
	ROUGHNESS = 0.25;
}
""")
	_multi(_block(Vector3(1.0, 1.9, 0.34)), doms, [], dots)

static func _block(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

## Peinture sur bois : un peu de grain, bords adoucis par une teinte plus claire.
static func wood_paint(c := Color.WHITE) -> ShaderMaterial:
	return Scenery.shader("""
render_mode diffuse_lambert;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 c : source_color;
varying vec3 tint;
void vertex(){ tint = pow(COLOR.rgb, vec3(2.2)); }
void fragment(){
	vec2 e = min(UV * vec2(3.0, 2.0) - floor(UV * vec2(3.0, 2.0)), 1.0 - fract(UV * vec2(3.0, 2.0)));
	float rim = 1.0 - smoothstep(0.02, 0.07, min(e.x, e.y));
	float g = dot(texture(tex, UV * 0.9).rgb, vec3(0.4));
	ALBEDO = c.rgb * tint * (0.72 + 0.4 * g) + rim * 0.07;
	ROUGHNESS = 0.45;
}
""", {"tex": Scenery.tex("hetre"), "c": c})

## Chemin de terre : ornières au milieu, bords mangés par l'herbe.
func _dirt() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_strip(st, -WALL - 1.0, WALL + 1.0, 0.04, func(_i): return Color.WHITE)
	var a := MeshInstance3D.new()
	a.mesh = st.commit()
	a.material_override = Scenery.shader("""
render_mode diffuse_lambert;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 w;
void vertex(){ w = VERTEX; }
void fragment(){
	vec3 d = texture(tex, w.xz / 11.0).rgb;
	vec3 g = texture(grass, w.xz / 15.0).rgb * vec3(0.86, 0.9, 0.8);
	float n = texture(tex, w.xz / 23.0).g * 5.0 + sin(UV.x * 1.3) * 0.12 + sin(UV.x * 0.37 + UV.y) * 0.2;
	float e = abs(UV.y) + (n - 2.5) * 0.8;
	float blade = texture(grass, w.xz / 6.0).g;
	float k = smoothstep(4.1, 5.0, e + (blade - 0.35) * 2.2);
	// ornières qui ondulent
	float rut = 0.0;
	for (int i = 0; i < 4; i++){
		float c = -2.7 + 1.8 * float(i) + 0.45 * sin(UV.x * 0.09 + float(i) * 1.7);
		rut += 1.0 - smoothstep(0.08, 0.5, abs(UV.y - c));
	}
	d *= mix(vec3(1.06, 1.0, 0.94), vec3(0.70, 0.62, 0.55), clamp(rut, 0.0, 1.0) * 0.55);
	d *= 1.0 - 0.25 * smoothstep(3.2, 4.6, e);
	ALBEDO = mix(d, g, k);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
""", {"tex": Scenery.tex("terre"), "grass": Scenery.tex("herbe")})
	add_child(a)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		_strip(st, s * (HALF + 0.3) - 0.3, s * (HALF + 0.3) + 0.3, 0.07,
			func(i): return (Color("d8483f") if (i / 4) % 2 == 0 else Color("f4efe2")),
			func(i): return absf(curv[i]) > 0.03 and signf(curv[i]) == s)
	for row in 2:
		for col in 8:
			var c := Color("f7f2e4") if (row + col) % 2 == 0 else Color("2a221c")
			var x := pts[0].x + row
			var z := pts[0].y - HALF + col
			_quad(st, Vector3(x, 0.08, z), Vector3(x + 1, 0.08, z), Vector3(x + 1, 0.08, z + 1), Vector3(x, 0.08, z + 1), c, Vector4.ZERO)
	var b := MeshInstance3D.new()
	b.mesh = st.commit()
	var m := Models.mat(Color.WHITE, 0.9)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	b.material_override = m
	add_child(b)

## Bordures du jardin : tronçons de tuyau d'arrosage et clôtures de branchettes.
func _hoses() -> void:
	const PART := 53          # longueur d'un tronçon, en pas
	var tube := SurfaceTool.new()
	tube.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ends: Array[Transform3D] = []
	var posts: Array[Transform3D] = []
	var twigs: Array[Transform3D] = []
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 5
	var n := pts.size()
	for s: float in [-1.0, 1.0]:
		var i := 0
		var part := 0 if s < 0 else 1
		while i < n:
			var stop := mini(i + PART, n)
			if n - stop < 20:
				stop = n
			if part % 3 != 2:
				for h: float in [0.36, 0.98]:
					var a := i + (2 if h > 0.5 else 0)
					var b := stop - (3 if h > 0.5 else 0)
					_tube(tube, s, a, b, h, 0.36)
					for e: int in [a, b]:
						ends.append(_edge(e, s, h) * Transform3D(Basis(Vector3.RIGHT, PI / 2)))
				for k in range(i + 6, stop - 3, 14):
					posts.append(_edge(k, s, 0.7).translated_local(Vector3(s * 0.42, 0, 0)))
			else:
				for k in range(i + 3, stop - 2, 4):
					for j in 4:
						var q := _edge(k, s, 0.28 + j * 0.27)
						twigs.append(q * Transform3D(Basis(Vector3.UP, rnd.randf_range(-0.14, 0.14)) * Basis(Vector3.RIGHT, PI / 2 + rnd.randf_range(-0.1, 0.1)) * Basis(Vector3.UP, rnd.randf() * TAU), Vector3(rnd.randf_range(-0.16, 0.16), 0, 0)))
				for k in range(i + 1, stop, 6):
					posts.append(_edge(k, s, 0.75).translated_local(Vector3((0.3 if k % 12 < 6 else -0.3), 0, 0)))
			i = stop
			part += 1
	var mi := MeshInstance3D.new()
	mi.mesh = tube.commit()
	mi.material_override = Scenery.shader("""
render_mode diffuse_lambert;
void fragment(){
	vec2 p = vec2(UV.x * 5.0 + UV.y * 8.0, UV.x * 5.0 - UV.y * 8.0);
	vec2 g = abs(fract(p) - 0.5);
	float l = smoothstep(0.38, 0.48, max(g.x, g.y));
	ALBEDO = mix(vec3(0.012, 0.23, 0.105), vec3(0.04, 0.40, 0.19), l);
	ROUGHNESS = 0.35;
	SPECULAR = 0.5;
}
""")
	add_child(mi)
	_multi(Scenery.lathe([Vector2(0, -0.5), Vector2(0.4, -0.5), Vector2(0.46, -0.44), Vector2(0.46, -0.2), Vector2(0.41, -0.15), Vector2(0.41, 0.15), Vector2(0.46, 0.2), Vector2(0.46, 0.44), Vector2(0.4, 0.5), Vector2(0, 0.5)], 14), ends, [], Models.mat(Color("d9a441"), 0.3))
	var bark := Scenery.skin("ecorce", 0.95, Vector3(1, 1, 1), Color(1.25, 1.2, 1.15))
	_multi(Scenery.lathe([Vector2(0.17, -0.75), Vector2(0.15, 0.7), Vector2(0.11, 0.76), Vector2(0, 0.78)], 8), posts, [], bark)
	_multi(Scenery.lathe([Vector2(0, -1.35), Vector2(0.08, -1.34), Vector2(0.13, 0.2), Vector2(0.09, 1.3), Vector2(0, 1.32)], 6), twigs, [], bark)

## Repère posé sur la barrière : Z le long de la piste.
func _edge(i: int, s: float, h: float) -> Transform3D:
	i = posmod(i, pts.size())
	var p := pts[i] + normal(i) * s * (WALL + 0.35)
	return Transform3D(Basis(Vector3.UP, atan2(tan[i].x, tan[i].y)), Vector3(p.x, h, p.y))

func _tube(st: SurfaceTool, s: float, a: int, b: int, h: float, r: float, c := Color.WHITE) -> void:
	var prev := _edge(a, s, h)
	var i := a
	while i < b:
		var j := mini(i + 2, b)
		var next := _edge(j, s, h)
		for k in 9:
			for e in 2:
				for v: Array in ([[prev, k, i], [next, k, j], [next, k + 1, j]] if e == 0 else [[prev, k, i], [next, k + 1, j], [prev, k + 1, i]]):
					var ang: float = TAU * v[1] / 9.0
					var d := Vector3(cos(ang), sin(ang), 0)
					st.set_normal(v[0].basis * d)
					st.set_color(c)
					st.set_uv(Vector2(v[2] * STEP, v[1] / 9.0))
					st.add_vertex(v[0] * (d * r))
		prev = next
		i = j

func _strip(st: SurfaceTool, a: float, b: float, y: float, col: Callable, cond := Callable()) -> void:
	for i in pts.size():
		if cond.is_valid() and not cond.call(i):
			continue
		var j := (i + 1) % pts.size()
		var p := pts[i] + normal(i) * a
		var q := pts[j] + normal(j) * a
		var r := pts[j] + normal(j) * b
		var s := pts[i] + normal(i) * b
		_quad(st, Vector3(p.x, y, p.y), Vector3(q.x, y, q.y), Vector3(r.x, y, r.y), Vector3(s.x, y, s.y), col.call(i), Vector4(i * STEP, (i + 1) * STEP, a, b))

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, uv: Vector4) -> void:
	var t := [Vector2(uv.x, uv.z), Vector2(uv.y, uv.z), Vector2(uv.y, uv.w), Vector2(uv.x, uv.w)]
	var v := [a, b, c, d]
	for k: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.UP)
		st.set_color(col)
		st.set_uv(t[k])
		st.add_vertex(v[k])

## Cuillère en bois, longueur 3,3, le long de Z.
static var _spoon: ArrayMesh
static func spoon() -> ArrayMesh:
	if _spoon == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var along := Basis(Vector3.RIGHT, PI / 2)
		st.append_from(Scenery.lathe([Vector2(0, -0.95), Vector2(0.09, -0.92), Vector2(0.13, -0.6), Vector2(0.1, 0.9), Vector2(0.13, 1.55), Vector2(0.1, 1.64), Vector2(0, 1.66)], 10), 0, Transform3D(along, Vector3.ZERO))
		# la tête creuse : extérieur puis intérieur
		var head := Scenery.lathe([Vector2(0, -0.2), Vector2(0.25, -0.17), Vector2(0.43, -0.05), Vector2(0.5, 0.09), Vector2(0.47, 0.12), Vector2(0.42, 0.08), Vector2(0.26, -0.03), Vector2(0, -0.07)], 20)
		st.append_from(head, 0, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.4)), Vector3(0, 0.03, -1.0)))
		_spoon = st.commit()
	return _spoon

static func beech() -> StandardMaterial3D:
	var m := Scenery.skin("hetre", 0.7, Vector3(0.7, 0.35, 1), Color("f2cfa0"))
	return m

## Fagots de spaghettis, cuillères et pinces à linge, en MultiMesh pour rester léger.
func _barriers() -> void:
	var bundle := Scenery.lathe([Vector2(0, -1.66), Vector2(0.47, -1.64), Vector2(0.44, -0.9), Vector2(0.4, 0), Vector2(0.44, 0.9), Vector2(0.47, 1.64), Vector2(0, 1.66)], 12)
	var band := Scenery.lathe([Vector2(0.4, -0.16), Vector2(0.47, -0.12), Vector2(0.47, 0.12), Vector2(0.4, 0.16)], 14)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		var arm := BoxMesh.new()
		arm.size = Vector3(0.3, 1.5, 0.17)
		st.append_from(arm, 0, Transform3D(Basis(Vector3.RIGHT, s * 0.13), Vector3(0, 0.95, s * 0.17)))
	var pin := st.commit()
	var pasta: Array[Transform3D] = []
	var spoons: Array[Transform3D] = []
	var bands: Array[Transform3D] = []
	var bcol: Array[Color] = []
	var pegs: Array[Transform3D] = []
	var pcol: Array[Color] = []
	var pins := [Color("e5484d"), Color("2f8fd8"), Color("f3c02c"), Color("43a95a")]
	for s: float in [-1.0, 1.0]:
		var prev := Vector2.INF
		var k := 0
		for i in pts.size():
			var p: Vector2 = pts[i] + normal(i) * s * (WALL + 0.35)
			if prev != Vector2.INF and p.distance_to(prev) < 3.5:
				continue
			prev = p
			var yaw := Basis(Vector3.UP, atan2(tan[i].x, tan[i].y))
			var b := yaw * Basis(Vector3.RIGHT, PI / 2)
			if k % 5 == 4:
				spoons.append(Transform3D(yaw.scaled_local(Vector3(1.15, 1.5, 1.05)), Vector3(p.x, 0.3, p.y)))
			else:
				pasta.append(Transform3D(b * Basis(Vector3.UP, k * 1.3), Vector3(p.x, 0.43, p.y)))
				if k % 5 == 1:
					pegs.append(Transform3D(yaw * Basis(Vector3.UP, 0.25) * Basis(Vector3.BACK, 0.2 * s), Vector3(p.x, 0.25, p.y)))
					pcol.append(pins[(k / 5) % 4])
				else:
					bands.append(Transform3D(b, Vector3(p.x, 0.43, p.y)))
					bcol.append(pins[k % 4])
			k += 1
	_multi(bundle, pasta, [], Scenery.skin("pates", 0.55, Vector3(1.4, 1, 1), Color(1.35, 1.32, 1.2)))
	_multi(Track.spoon(), spoons, [], beech())
	_multi(band, bands, bcol, null)
	_multi(pin, pegs, pcol, null)

func _multi(mesh: Mesh, xf: Array[Transform3D], cols: Array, m: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		if mm.use_colors:
			mm.set_instance_color(i, cols[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	if m == null:
		var plain := Models.mat(Color.WHITE, 0.45)
		plain.vertex_color_use_as_albedo = true
		plain.vertex_color_is_srgb = true
		m = plain
	n.material_override = m
	add_child(n)
