class_name Scenery
extends Node3D
## Plan de travail et objets géants, en formes simples.

const COUNTER := Vector2(136, 90)

func _mat(c: Color, rough := 0.5, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _add(mesh: Mesh, mat: Material, p: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = p
	mi.rotation = rot
	mi.scale = scl
	(parent if parent else self).add_child(mi)
	return mi

func _cyl(r1: float, r2: float, h: float, seg := 40) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r1
	c.top_radius = r2
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

func _ready() -> void:
	_counter()
	_mug(Vector3(41, 0, 19), Color("2a86a8"), 3.6)
	_mug(Vector3(-41, 0, 19), Color("e2574c"), 3.6)
	_toaster(Vector3(-46, 0, -20))
	_shaker(Vector3(-4, 0, 17.5), Color("f7f7f2"))
	_shaker(Vector3(4, 0, 18.5), Color("5b4a3f"))
	_fruit_bowl(Vector3(-4, 0, -2))
	_board(Vector3(33, 0, -1.8))
	_spoon(Vector3(20, 0.4, 19), 1.45)
	_spoon(Vector3(-22, 0.4, 19.5), 1.7)
	_spoon(Vector3(30, 0.4, -22), 1.5)
	for f in Track.FLOUR:
		_flour(f[0], f[1])

func _counter() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
varying vec3 w;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	float row = floor(w.z / 5.0);
	float off = h(vec2(row, 3.0)) * 26.0;
	float col = floor((w.x + off) / 26.0);
	float t = h(vec2(row, col));
	float grain = sin((w.z + sin(w.x * 0.13 + t * 9.0) * 0.7) * 7.0 + t * 30.0) * 0.5 + 0.5;
	vec3 c = mix(vec3(0.60, 0.31, 0.12), vec3(0.76, 0.45, 0.20), t);
	c *= 0.95 + 0.07 * grain;
	float seam = min(fract(w.z / 5.0), fract((w.x + off) / 26.0) * 5.2);
	c *= mix(0.72, 1.0, smoothstep(0.0, 0.03, seam));
	ALBEDO = c;
	ROUGHNESS = 0.55;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	var b := BoxMesh.new()
	b.size = Vector3(COUNTER.x, 4, COUNTER.y)
	_add(b, m, Vector3(0, -2, -1))
	# le sol de la cuisine, très loin en dessous
	var fl := Shader.new()
	fl.code = """
shader_type spatial;
render_mode unshaded;
varying vec3 w;
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 q = fract(w.xz / 44.0);
	float e = min(min(q.x, 1.0 - q.x), min(q.y, 1.0 - q.y));
	float k = mod(floor(w.x / 44.0) + floor(w.z / 44.0), 2.0);
	vec3 c = mix(vec3(0.32, 0.56, 0.55), vec3(0.62, 0.72, 0.66), k);
	ALBEDO = mix(c * 0.75, c, smoothstep(0.0, 0.06, e));
}
"""
	var fm := ShaderMaterial.new()
	fm.shader = fl
	var p := PlaneMesh.new()
	p.size = Vector2(900, 900)
	_add(p, fm, Vector3(0, -70, 0))

func _mug(p: Vector3, c: Color, r: float) -> void:
	var m := _mat(c, 0.25)
	_add(_cyl(r * 0.94, r, r * 2.1), m, p + Vector3(0, r * 1.05, 0))
	_add(_cyl(r * 0.88, r * 0.88, 0.05), _mat(Color("2b1509"), 0.15), p + Vector3(0, r * 2.11, 0))
	var rim := TorusMesh.new()
	rim.inner_radius = r * 0.88
	rim.outer_radius = r * 1.02
	_add(rim, m, p + Vector3(0, r * 2.1, 0))
	var t := TorusMesh.new()
	t.inner_radius = r * 0.42
	t.outer_radius = r * 0.68
	_add(t, m, p + Vector3(0, r * 1.1, -r * 0.62), Vector3(0, 0, PI / 2) , Vector3.ONE)

func _toaster(p: Vector3) -> void:
	var chrome := _mat(Color("c9ced6"), 0.28, 0.55)
	var dark := _mat(Color("24262c"), 0.6)
	var n := Node3D.new()
	n.position = p
	n.rotation.y = 0.35
	add_child(n)
	var b := BoxMesh.new()
	b.size = Vector3(20, 11, 10)
	_add(b, chrome, Vector3(0, 6.8, 0), Vector3.ZERO, Vector3.ONE, n)
	for s: float in [-1.0, 1.0]:
		_add(_cyl(1.6, 1.6, 20), chrome, Vector3(0, 12.2, s * 3.4), Vector3(0, 0, PI / 2), Vector3.ONE, n)
		var slot := BoxMesh.new()
		slot.size = Vector3(15, 0.4, 1.7)
		_add(slot, dark, Vector3(0, 13.7, s * 2.2), Vector3.ZERO, Vector3.ONE, n)
		var toast := BoxMesh.new()
		toast.size = Vector3(10, 7, 1.1)
		_add(toast, _mat(Color("c98a45"), 0.9), Vector3(0, 13.4, s * 2.2), Vector3.ZERO, Vector3.ONE, n)
	var top := BoxMesh.new()
	top.size = Vector3(20, 1.55, 6.8)
	_add(top, chrome, Vector3(0, 13.0, 0), Vector3.ZERO, Vector3.ONE, n)
	var foot := BoxMesh.new()
	foot.size = Vector3(20.8, 1.4, 10.8)
	_add(foot, dark, Vector3(0, 0.7, 0), Vector3.ZERO, Vector3.ONE, n)
	var lever := BoxMesh.new()
	lever.size = Vector3(1.6, 1.0, 3.0)
	_add(lever, dark, Vector3(10.8, 8.5, 0), Vector3.ZERO, Vector3.ONE, n)

func _shaker(p: Vector3, c: Color) -> void:
	_add(_cyl(2.1, 1.7, 5.0, 8), _mat(c, 0.3), p + Vector3(0, 2.5, 0))
	_add(_cyl(1.85, 1.5, 1.3), _mat(Color("b9bfc8"), 0.25, 0.6), p + Vector3(0, 5.6, 0))
	var s := SphereMesh.new()
	_add(s, _mat(Color("b9bfc8"), 0.25, 0.6), p + Vector3(0, 6.2, 0), Vector3.ZERO, Vector3(3.0, 1.2, 3.0))

func _fruit_bowl(p: Vector3) -> void:
	_add(_cyl(3.6, 6.6, 4.6), _mat(Color("5fb8ae"), 0.3), p + Vector3(0, 2.3, 0))
	var s := SphereMesh.new()
	for f in [[Vector3(-2.6, 5, 1.2), Color("f5921e")], [Vector3(1.4, 5.1, 2.4), Color("d7352f")],
			[Vector3(2.4, 5.0, -1.8), Color("8fbf3a")], [Vector3(-1.4, 5.2, -2.6), Color("f3c32c")], [Vector3(0, 7.0, 0), Color("f5921e")]]:
		_add(s, _mat(f[1], 0.45), p + f[0], Vector3.ZERO, Vector3.ONE * 4.6)

func _board(p: Vector3) -> void:
	var b := BoxMesh.new()
	b.size = Vector3(26, 1.0, 5.6)
	_add(b, _mat(Color("d3a062"), 0.7), p + Vector3(0, 0.5, 0))
	var lemon := SphereMesh.new()
	_add(lemon, _mat(Color("f6d330"), 0.4), p + Vector3(-7, 2.3, 0), Vector3.ZERO, Vector3(4.2, 2.9, 2.9))
	_add(lemon, _mat(Color("d93a30"), 0.25), p + Vector3(5, 2.6, 0.2), Vector3.ZERO, Vector3(3.8, 3.3, 3.8))

func _spoon(p: Vector3, yaw: float) -> void:
	var w := _mat(Color("b0713a"), 0.75)
	var n := Node3D.new()
	n.position = p
	n.rotation.y = yaw
	add_child(n)
	_add(_cyl(0.42, 0.3, 11, 10), w, Vector3(0, 0, 2.5), Vector3(PI / 2, 0, 0), Vector3.ONE, n)
	_add(SphereMesh.new(), w, Vector3(0, 0.1, -4.6), Vector3.ZERO, Vector3(3.2, 1.0, 4.4), n)

func _flour(c: Vector2, r: float) -> void:
	# farine saupoudrée : une nappe aux bords grignotés, avec des grains épars
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float seed;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float n(vec2 p){
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	vec2 q = p * 4.0 + seed;
	float v = n(q) * 0.5 + n(q * 2.3) * 0.3 + n(q * 6.0) * 0.2;
	float d = 1.0 - length(p);
	float a = smoothstep(0.12, 0.62, d + (v - 0.5) * 0.9);
	float grain = step(0.86, h(floor(p * 90.0))) * smoothstep(0.02, 0.3, d);
	ALBEDO = vec3(1.0, 0.98, 0.94) * (0.86 + 0.16 * v);
	ROUGHNESS = 1.0;
	ALPHA = clamp(a * (0.55 + 0.45 * v) + grain * 0.5, 0.0, 0.92) * smoothstep(0.0, 0.06, d);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("seed", c.x)
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * r * 2.6
	_add(q, m, Vector3(c.x, 0.085, c.y))
