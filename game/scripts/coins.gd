class_name Coins
extends Node3D
## Pièces d'or sur la piste : des files de cinq, à un endroit différent de la largeur à chaque fois.
## Chaque téléphone a les siennes : personne ne vole celles d'un ami.

const BACK := 14.0            # secondes avant qu'une pièce revienne
var main
var won := 0                  # ramassées dans la course en cours
var on := false
var spots := []               # [position, hauteur, attente]
var _mm: MultiMesh
var _node: MultiMeshInstance3D

func _ready() -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = _coin()
	_node = MultiMeshInstance3D.new()
	_node.multimesh = _mm
	_node.custom_aabb = AABB(Vector3(-120, -1, -90), Vector3(240, 12, 180))
	_node.material_override = Scenery.shader("""
render_mode diffuse_lambert, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void vertex(){
	float a = TIME * 2.6 + MODEL_MATRIX[3].x * 0.35 + MODEL_MATRIX[3].z * 0.35;
	mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	VERTEX.xz = r * VERTEX.xz;
	NORMAL.xz = r * NORMAL.xz;
	VERTEX.y += sin(TIME * 3.0 + a) * 0.08;
}
void fragment(){
	vec3 c = texture(tex, UV).rgb;
	ALBEDO = c;
	EMISSION = c * c * 0.45;
	ROUGHNESS = 0.25;
}
""", {"tex": Scenery.tex("piece")})
	add_child(_node)

func reset(active: bool) -> void:
	on = active
	won = 0
	visible = on
	spots.clear()
	if on:
		_lay(main.track)
	_mm.instance_count = spots.size()
	for i in spots.size():
		_show(i, true)

func _lay(t: Track) -> void:
	var n := t.size()
	var lanes := [2.4, -2.4, 0.0, -1.2, 1.2]
	var g := 0
	var i := 40
	while i < n - 60:
		var free := true
		for b: int in t.info.boxes:
			free = free and (i + 24 < b - 10 or i > b + 10)
		for r: Array in t.info.ramps:
			free = free and (i + 24 < r[0] - 6 or i > r[0] + 52)
		if not free:
			i += 6
			continue
		# en virage : à la corde, là où passe la bonne trajectoire
		var bend := t.curv[i + 10]
		var lane: float = signf(bend) * 2.3 if absf(bend) > 0.02 else lanes[g % 5]
		for k in 5:
			spots.append([t.pts[i + k * 5] + t.normal(i + k * 5) * lane, 0.0, 0.0])
		g += 1
		i += 82
	# et un arc de pièces au-dessus de chaque saut
	for r: Array in t.info.ramps:
		var end: int = r[0] + int(r[3] / Track.STEP)
		for k in 4:
			var q := posmod(end + 4 + k * 6, n)
			spots.append([t.pts[q] + t.normal(q) * r[1], r[4] + 0.4 - k * k * 0.16, 0.0])

func _show(i: int, yes: bool) -> void:
	var s: Array = spots[i]
	_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (1.0 if yes else 0.0001)), Vector3(s[0].x, s[1] + 0.95, s[0].y)))

func step(dt: float) -> void:
	if not on:
		return
	var c: Car = main.car
	for i in spots.size():
		var s: Array = spots[i]
		if s[2] > 0.0:
			s[2] -= dt
			if s[2] <= 0.0:
				_show(i, true)
		elif main.state != main.FINISH and c.pos.distance_squared_to(s[0]) < 3.4 and absf(c.alt - s[1]) < 1.7:
			s[2] = BACK
			_show(i, false)
			won += 1
			main.purse += 1
			main.sfx.shot("coin", 1.0 + 0.06 * (won % 5))
			main._buzz(8)

## Pièce debout, les deux faces avec l'image entière.
static func _coin() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.78
	var n := 20
	for k in n:
		var a := Vector2.from_angle(TAU * k / n)
		var b := Vector2.from_angle(TAU * (k + 1) / n)
		for s: float in [-1.0, 1.0]:
			for v: Vector2 in [Vector2.ZERO, a, b]:
				st.set_normal(Vector3(0, 0, s))
				st.set_uv(Vector2(0.5 + v.x * 0.475 * s, 0.5 - v.y * 0.475))
				st.add_vertex(Vector3(v.x * r, v.y * r, 0.09 * s))
		for q: Array in [[a, -1.0], [b, -1.0], [b, 1.0], [a, -1.0], [b, 1.0], [a, 1.0]]:
			st.set_normal(Vector3(q[0].x, q[0].y, 0))
			st.set_uv(Vector2(0.02, 0.02))
			st.add_vertex(Vector3(q[0].x * r, q[0].y * r, 0.09 * q[1]))
	return st.commit()
