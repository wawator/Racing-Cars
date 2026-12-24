class_name Scenery
extends Node3D
## Cuisine géante : plan de travail et objets, habillés avec les images Higgsfield.

const COUNTER := Vector2(136, 90)
const FLAT := Vector3(-PI / 2, 0, 0)

static func tex(n: String) -> Texture2D:
	return load("res://assets/decor/%s.jpg" % n)

func _mat(c: Color, rough := 0.5, metal := 0.0) -> StandardMaterial3D:
	return Models.mat(c, rough, 0.0, metal)

## Matière habillée d'une image ; `scale` répète l'image.
static func skin(n: String, rough := 0.6, scale := Vector3.ONE, tint := Color.WHITE) -> StandardMaterial3D:
	var m := Models.mat(tint, rough)
	m.albedo_texture = tex(n)
	m.uv1_scale = scale
	return m

static var _shaders := {}      # un seul exemplaire de chaque, compilé une fois
static func shader(code: String, params := {}) -> ShaderMaterial:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = "shader_type spatial;\n" + code
		_shaders[code] = s
	var m := ShaderMaterial.new()
	m.shader = _shaders[code]
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func _add(mesh: Mesh, mat: Material, p: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	return Models.part(parent if parent else self, mesh, mat, p, scl, rot)

func _group(p: Vector3, yaw := 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = yaw
	add_child(n)
	return n

## Objet placé aux coordonnées de la piste, sans l'agrandissement du décor.
func _placed(p: Vector3, yaw := 0.0) -> Node3D:
	var n := Node3D.new()
	n.top_level = true
	add_child(n)
	n.position = p
	n.rotation.y = yaw
	return n

## Nappe posée à plat sur la piste.
func _flat(m: Material, c: Vector2, s: float, y: float) -> void:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * s
	_add(q, m, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, _placed(Vector3(c.x, y, c.y))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Horizon : une grande image autour de la carte, répétée en miroir.
func _horizon(n: String, top: Color, r := 265.0, h := 178.0, y := -6.0) -> void:
	_add(lathe([Vector2(r, 0), Vector2(r, h)], 48), shader("""
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 top : source_color;
void fragment(){
	float u = abs(mod(UV.x * 4.0 + 1.0, 2.0) - 1.0);
	ALBEDO = mix(top.rgb, texture(tex, vec2(mix(0.004, 0.996, u), UV.y)).rgb, smoothstep(0.0, 0.1, UV.y));
}
""", {"tex": tex(n), "top": top}), Vector3(0, y, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Tremplin plein : un coin, avec une image posée sur la pente.
func _wedge(r: Array, side: Material, picture: String, rep := Vector2.ONE) -> void:
	var t: Track = main.track if main.track and main.track.info.ramps.has(r) else Track.new(_map_name())
	var p: Vector2 = t.pts[r[0]] + t.normal(r[0]) * r[1]
	var n := _placed(Vector3(p.x, 0.0, p.y), atan2(t.tan[r[0]].x, t.tan[r[0]].y))
	if t != main.track:
		t.free()
	var w: float = r[2]
	var a := [Vector3(-w, 0.02, 0), Vector3(-w, 0.02, r[3]), Vector3(-w, r[4], r[3])]
	var b := [Vector3(w, 0.02, 0), Vector3(w, 0.02, r[3]), Vector3(w, r[4], r[3])]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in [[a[0], a[2], a[1]], [b[0], b[1], b[2]], [a[1], a[2], b[2]], [a[1], b[2], b[1]]]:
		for v: Vector3 in f:
			st.set_normal((f[2] - f[0]).cross(f[1] - f[0]).normalized())
			st.set_uv(Vector2(v.x + v.z, v.y) * 0.2)
			st.add_vertex(v)
	_add(st.commit(), side, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	var q := _add(_quad(Vector2(w * 2.0, Vector2(r[3], r[4]).length())), skin(picture, 0.7, Vector3(rep.x, rep.y, 1)), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	# l'image monte avec la pente
	var up := Vector3(0, r[4], r[3]).normalized()
	q.transform = Transform3D(Basis(Vector3.LEFT, up, Vector3.LEFT.cross(up)), Vector3(0, r[4] / 2 + 0.03, r[3] / 2))

func _map_name() -> String:
	return "cuisine"

func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

func _quad(s: Vector2) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = s
	return q

## Forme tournée comme une poterie : profil (rayon, hauteur) de bas en haut, arêtes vives gardées.
static func lathe(prof: Array, seg := 40) -> ArrayMesh:
	var nr: Array[Vector2] = []
	for i in prof.size() - 1:
		var d: Vector2 = (prof[i + 1] - prof[i]).normalized()
		nr.append(Vector2(d.y, -d.x))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nr.size():
		var na := nr[i]
		var nb := nr[i]
		if i > 0 and nr[i - 1].dot(na) > 0.7:
			na = (na + nr[i - 1]).normalized()
		if i < nr.size() - 1 and nr[i + 1].dot(nb) > 0.7:
			nb = (nb + nr[i + 1]).normalized()
		for k in seg + 1:
			var a := TAU * k / seg
			for e in 2:
				var p: Vector2 = prof[i + e]
				var n := na if e == 0 else nb
				st.set_normal(Vector3(sin(a) * n.x, n.y, cos(a) * n.x))
				st.set_uv(Vector2(float(k) / seg, 1.0 - float(i + e) / nr.size()))
				st.add_vertex(Vector3(sin(a) * p.x, p.y, cos(a) * p.x))
		for k in seg:
			var q := (i * (seg + 1) + k) * 2
			for j: int in [q, q + 1, q + 2, q + 2, q + 1, q + 3]:
				st.add_index(j)
	return st.commit()

## Ombre douce au pied des objets, pour bien les poser sur la table.
func _shade(p: Vector3, size: Vector2, yaw := 0.0) -> void:
	var q := _add(_quad(size), shade_mat(), Vector3(p.x, 0.012, p.z), Vector3(-PI / 2, yaw, 0))
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func shade_mat() -> ShaderMaterial:
	return shader("""
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never;
void fragment(){
	vec2 p = abs(UV * 2.0 - 1.0);
	float d = length(max(p - 0.35, 0.0)) / 0.65;
	ALBEDO = vec3(0.13, 0.05, 0.02);
	ALPHA = 0.5 * pow(clamp(1.0 - d, 0.0, 1.0), 1.6);
}
""")

var main

func sky() -> Color:
	return Color("9cc4bd")

## Le décor grandit avec son circuit.
func zoom() -> float:
	return 1.36

## Lumière de la carte : couleur et force du soleil, puis de l'ambiance.
func mood() -> Array:
	return [Color("ffe7c2"), 1.0, Color("cfdcf5"), 1.0]

func _ready() -> void:
	scale = Vector3.ONE * zoom()
	build()

# ---------------------------------------------------------------- tunnels qui s'effacent

var _ghosts: Array = []      # [matière, position] : transparents quand le joueur passe dessous

func ghost(at: Vector2, color: Color, picture := "", rep := Vector2.ONE, inside := Color(0, 0, 0, 0)) -> ShaderMaterial:
	var m := shader("""
render_mode diffuse_lambert, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 c : source_color;
uniform vec4 inner : source_color;
uniform vec2 rep = vec2(1.0);
uniform float fade = 0.0;
void fragment(){
	ivec2 q = ivec2(FRAGCOORD.xy) % 4;
	int b = (q.x ^ q.y) & 1;
	int a = (q.y & 1) + 2 * b + 4 * ((q.y >> 1) & 1) + 8 * (((q.x ^ q.y) >> 1) & 1);
	int k = ((a & 1) << 3) | ((a & 2) << 1) | ((a & 4) >> 1) | ((a & 8) >> 3);
	if (float(k) / 16.0 < fade) discard;
	vec3 t = texture(tex, UV * rep).rgb;
	ALBEDO = FRONT_FACING ? t * c.rgb : mix(t * c.rgb * 0.55, inner.rgb, inner.a);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
""", {"c": color, "inner": inside, "rep": rep, "fade": 0.0})
	if picture != "":
		m.set_shader_parameter("tex", tex(picture))
	_ghosts.append([m, at])
	return m

func _process(dt: float) -> void:
	for g in _ghosts:
		var d: float = main.car.pos.distance_to(g[1])
		g[0].set_shader_parameter("fade", move_toward(g[0].get_shader_parameter("fade"), 0.8 if d < 13.0 else 0.0, dt * 3.0))

func build() -> void:
	_counter()
	_kitchen()
	# entre les deux longues lignes droites
	_mug(Vector3(41, 0, 19), Color("2a86a8"), 3.6, 0.5)
	_mug(Vector3(-41, 0, 19), Color("e2574c"), 3.6, 2.4)
	_choco(Vector3(22, 0, 19), 0.12)
	_shaker(Vector3(4, 0, 18.5), Color("3a2c24"))
	_shaker(Vector3(-2, 0, 17.6), Color("fbfaf5"))
	_can(Vector3(-14, 0, 19), 2.7, 0.3)
	_spoon(Vector3(-26, 0.45, 19.3), 1.7)
	# au cœur du circuit
	_fruit_bowl(Vector3(-6.4, 0, -4))
	_can(Vector3(-3, 0, -18), 2.7, -0.4)
	_can(Vector3(2.4, 0, -20.5), 2.7, 0.5)
	_board(Vector3(33, 0, -2.0))
	_spoon(Vector3(38, 0.45, -22), 1.5)
	_eggs(Vector3(23, 0, -22))
	# autour
	_toaster(Vector3(-51, 0, -19), 0.35)
	_cereals(Vector3(-32, 0, -29), 0.3)
	_cereals(Vector3(38, 0, -43), -0.12)
	_can(Vector3(20, 0, -42), 2.7, 0.2)
	_can(Vector3(26, 0, -42.3), 2.7, -0.5)
	_can(Vector3(23, 6.4, -42.1), 2.7, 0.1)
	_towel(Vector3(-46, 0, -5), 0.08)
	_spoon(Vector3(14, 0.45, 40.6), 1.62)
	_spoon(Vector3(-30, 0.45, 40.4), -1.5)
	for f in Track.MAPS.cuisine.patches:
		_flour(f[0], f[1])

func _counter() -> void:
	var m := shader("""
render_mode diffuse_lambert;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 w;
varying vec3 n;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float noise(vec2 p){
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; n = NORMAL; }
void fragment(){
	vec2 uv = abs(n.y) > 0.5 ? w.xz : (abs(n.x) > 0.5 ? w.zy : w.xy);
	vec3 c = texture(tex, uv / 26.0).rgb;
	// grandes nuances : la répétition ne se voit plus
	c *= mix(0.80, 1.06, noise(w.xz / 17.0));
	c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.78);
	ALBEDO = c * vec3(1.2, 1.24, 1.22);
	ROUGHNESS = 0.5;
	SPECULAR = 0.3;
}
""", {"tex": tex("bois")})
	_add(_box(Vector3(COUNTER.x, 4, COUNTER.y)), m, Vector3(0, -2, -1))

## Le carrelage loin en dessous, et la pièce tout autour.
func _kitchen() -> void:
	var f := shader("""
render_mode unshaded;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 w;
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){ ALBEDO = texture(tex, w.xz / 130.0).rgb * mix(0.62, 0.8, smoothstep(40.0, 150.0, length(w.xz))); }
""", {"tex": tex("sol")})
	var p := PlaneMesh.new()
	p.size = Vector2(500, 500)
	_add(p, f, Vector3(0, -70, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wall := shader("""
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void fragment(){
	float u = UV.x * 4.0;
	u = abs(mod(u + 1.0, 2.0) - 1.0);
	ALBEDO = texture(tex, vec2(mix(0.004, 0.996, u), UV.y)).rgb;
}
""", {"tex": tex("cuisine")})
	_add(lathe([Vector2(200, 0), Vector2(200, 172)], 48), wall, Vector3(0, -72, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Chrome : reflète la photo de la cuisine sans sonde de réflexion.
func _chrome() -> ShaderMaterial:
	return shader("""
render_mode diffuse_lambert;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
void fragment(){
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	vec3 c = textureLod(tex, vec2(atan(r.x, r.z) / 3.1416, 0.55 - r.y * 0.45), 3.0).rgb;
	c = mix(vec3(dot(c, vec3(0.33))), c, 0.45);
	ALBEDO = vec3(0.27, 0.28, 0.30);
	EMISSION = c * c * 0.95;
	ROUGHNESS = 0.25;
}
""", {"tex": tex("cuisine")})

func _mug(p: Vector3, c: Color, r: float, yaw: float) -> void:
	_shade(p, Vector2.ONE * r * 3.1)
	var n := _group(p, yaw)
	var m := _mat(c, 0.22)
	_add(lathe([Vector2(0.72, 0), Vector2(0.84, 0.05), Vector2(0.92, 0.2), Vector2(0.98, 1.0), Vector2(1, 2.02), Vector2(0.99, 2.09),
		Vector2(0.95, 2.12), Vector2(0.91, 2.09), Vector2(0.89, 2.0), Vector2(0.88, 1.75)], 48), m, Vector3.ZERO, Vector3.ZERO, Vector3.ONE * r, n)
	_add(lathe([Vector2(0.9, 0), Vector2(0.8, 0.01), Vector2(0.78, 0.012), Vector2(0.0, 0.012)]), _mat(Color("3a1c0c"), 0.12), Vector3(0, 1.86 * r, 0), Vector3.ZERO, Vector3.ONE * r, n)
	var foam := TorusMesh.new()
	foam.inner_radius = 0.82
	foam.outer_radius = 0.9
	_add(foam, _mat(Color("b9814f"), 0.6), Vector3(0, 1.868 * r, 0), Vector3.ZERO, Vector3(r, r * 0.4, r), n)
	var t := TorusMesh.new()
	t.inner_radius = 0.4
	t.outer_radius = 0.66
	t.rings = 32
	t.ring_segments = 14
	_add(t, m, Vector3(r * 1.02, r * 1.08, 0), Vector3(PI / 2, 0, 0), Vector3(r * 0.95, r * 1.2, r * 1.15), n)

func _toaster(p: Vector3, yaw: float) -> void:
	_shade(p, Vector2(30, 19), yaw)
	var n := _group(p, yaw)
	var chrome := _chrome()
	var dark := _mat(Color("24262c"), 0.45)
	_add(Models.rounded(), chrome, Vector3(0, 7.4, 0), Vector3.ZERO, Vector3(21, 13.4, 10.6), n)
	_add(Models.rounded(), dark, Vector3(0, 1.5, 0), Vector3.ZERO, Vector3(21.8, 2.4, 11.4), n)
	for s: float in [-1.0, 1.0]:
		_add(Models.rounded(), dark, Vector3(0, 13.7, s * 2.3), Vector3.ZERO, Vector3(16, 1.1, 2.3), n)
		_add(Models.rounded(), _mat(Color("b5712f"), 0.9), Vector3(0, 13.6, s * 2.3), Vector3.ZERO, Vector3(10.6, 7.4, 1.3), n)
		for f: float in [-1.0, 1.0]:
			var q := _add(_quad(Vector2(9.4, 6.5)), skin("toast", 0.9), Vector3(0, 13.6, s * 2.3 + f * 0.67), Vector3(0, 0.0 if f > 0 else PI, 0), Vector3.ONE, n)
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(Models.cyl(), dark, Vector3(s * 7, 0.4, 0), Vector3.ZERO, Vector3(2.4, 0.8, 2.4), n)
	_add(Models.rounded(), dark, Vector3(10.9, 9, 0), Vector3.ZERO, Vector3(2.6, 1.1, 3.4), n)
	_add(Models.cyl(), dark, Vector3(10.5, 5, 0), Vector3(0, 0, PI / 2), Vector3(2.6, 1.6, 2.6), n)
	_add(Models.rounded(), _mat(Color("e23b3b"), 0.3), Vector3(11.4, 5.6, 0), Vector3.ZERO, Vector3(0.3, 1.1, 0.35), n)

func _shaker(p: Vector3, c: Color) -> void:
	_shade(p, Vector2(6.6, 6.6))
	var n := _group(p)
	_add(lathe([Vector2(1.6, 0), Vector2(1.95, 0.25), Vector2(1.72, 3.1), Vector2(0, 3.3)], 10), _mat(c, 0.9), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	var g := _mat(Color(0.8, 0.93, 0.95, 0.16), 0.05)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_add(lathe([Vector2(1.7, 0), Vector2(2.15, 0.2), Vector2(1.7, 5.0)], 10), g, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	_add(lathe([Vector2(1.8, 4.9), Vector2(1.86, 5.1), Vector2(1.8, 5.9), Vector2(1.6, 6.5), Vector2(1.1, 6.9), Vector2(0.5, 7.05), Vector2(0, 7.08)]), _chrome(), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	for k in 6:
		var a := TAU * k / 5.0
		var d := 0.75 if k < 5 else 0.0
		_add(Models.cyl(), _mat(Color("22242a"), 0.9), Vector3(sin(a) * d, 7.02, cos(a) * d), Vector3.ZERO, Vector3(0.26, 0.14, 0.26), n)

## Peau de fruit posée par le dessus, comme on la voit depuis la course.
func _peel(n: String, tint := Color.WHITE) -> ShaderMaterial:
	return shader("""
render_mode diffuse_lambert;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color;
varying vec3 n;
void vertex(){ n = NORMAL; }
void fragment(){
	vec3 k = normalize(n);
	ALBEDO = texture(tex, k.xz * (0.47 - 0.1 * k.y) + 0.5).rgb * tint.rgb * 1.08;
	ROUGHNESS = 0.38;
}
""", {"tex": tex(n), "tint": tint})

func _orange(p: Vector3, s: float, parent: Node3D = null, skin_name := "orange", tint := Color.WHITE, squash := Vector3.ONE) -> void:
	_add(Models.ball(), _peel(skin_name, tint), p, Vector3(0.3, p.x * 3.0, 0.2), squash * s, parent)

func _apple(p: Vector3, s: float, parent: Node3D = null) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation = Vector3(0.16, p.x, -0.12)
	n.scale = Vector3.ONE * s * 0.5
	(parent if parent else self).add_child(n)
	_add(lathe([Vector2(0, -0.78), Vector2(0.3, -0.88), Vector2(0.58, -0.72), Vector2(0.84, -0.32), Vector2(0.98, 0.15), Vector2(0.94, 0.5),
		Vector2(0.75, 0.78), Vector2(0.48, 0.86), Vector2(0.24, 0.76), Vector2(0.08, 0.58), Vector2(0, 0.55)], 32), _peel("pomme"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	_add(Models.cyl(), _mat(Color("5b3a1e"), 0.9), Vector3(0.05, 0.86, 0), Vector3(0, 0, -0.2), Vector3(0.09, 0.62, 0.09), n)
	_add(Models.ball(), _mat(Color("5d9b35"), 0.5), Vector3(0.36, 1.0, 0), Vector3(0, 0, 0.3), Vector3(0.62, 0.07, 0.3), n)

func _pear(p: Vector3, s: float, rot: Vector3, parent: Node3D) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation = rot
	n.scale = Vector3.ONE * s * 0.5
	parent.add_child(n)
	_add(lathe([Vector2(0, -0.85), Vector2(0.4, -0.86), Vector2(0.78, -0.6), Vector2(0.95, -0.15), Vector2(0.86, 0.3), Vector2(0.6, 0.72),
		Vector2(0.44, 1.1), Vector2(0.36, 1.4), Vector2(0.2, 1.55), Vector2(0, 1.56)], 32), _peel("poire"), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	_add(Models.cyl(), _mat(Color("5b3a1e"), 0.9), Vector3(0, 1.75, 0), Vector3(0, 0, 0.2), Vector3(0.09, 0.6, 0.09), n)

func _fruit_bowl(p: Vector3) -> void:
	_shade(p, Vector2(17, 17))
	var n := _group(p)
	_add(lathe([Vector2(2.9, 0), Vector2(3.1, 0.6), Vector2(4.6, 1.5), Vector2(5.9, 3.0), Vector2(6.6, 4.9), Vector2(6.55, 5.1), Vector2(6.3, 5.12),
		Vector2(6.15, 4.9), Vector2(5.4, 3.2), Vector2(3.0, 1.9), Vector2(0, 1.7)], 48), _mat(Color("49b0a6"), 0.22), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	_add(lathe([Vector2(6.33, 3.95), Vector2(6.5, 4.5)], 48), _mat(Color("fbf6e6"), 0.25), Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 1.004, n)
	_orange(Vector3(-2.7, 5.0, 1.5), 4.7, n)
	_apple(Vector3(1.6, 5.1, 2.7), 4.7, n)
	_pear(Vector3(2.6, 5.2, -1.6), 4.4, Vector3(-0.5, 0, -0.7), n)
	_orange(Vector3(-1.6, 5.0, -2.8), 4.5, n)
	_apple(Vector3(-0.2, 8.0, -0.1), 4.5, n)

func _board(p: Vector3) -> void:
	_shade(p, Vector2(33, 10))
	var n := _group(p)
	var wood := skin("hetre", 0.7, Vector3(3, 3, 3), Color("f3d3a4"))
	wood.uv1_triplanar = true
	wood.uv1_scale = Vector3.ONE * 0.09
	_add(Models.rounded(), wood, Vector3(-1.5, 0.55, 0), Vector3.ZERO, Vector3(23, 1.1, 6.4), n)
	_add(Models.rounded(), wood, Vector3(11.6, 0.55, 0), Vector3.ZERO, Vector3(6, 1.0, 2.4), n)
	_add(Models.cyl(), _mat(Color("4a2c17"), 0.9), Vector3(13.2, 0.57, 0), Vector3.ZERO, Vector3(1.0, 1.02, 1.0), n)
	_orange(Vector3(-8, 2.6, 0), 3.1, n, "orange", Color(1.0, 1.25, 0.6), Vector3(1.35, 1, 1))
	# rondelles de citron
	for k in 3:
		var q := _group(Vector3.ZERO)
		q.reparent(n, false)
		q.position = Vector3(-3.6 + k * 1.9, 1.32 + k * 0.12, 0.5 - k * 0.45)
		q.rotation = Vector3(0, k, 0.13)
		_add(Models.cyl(), _mat(Color("f7cf2c"), 0.4), Vector3.ZERO, Vector3.ZERO, Vector3(2.9, 0.34, 2.9), q)
		_add(Models.cyl(), _mat(Color("fdf6cf"), 0.5), Vector3.ZERO, Vector3.ZERO, Vector3(2.6, 0.37, 2.6), q)
		for j in 8:
			_add(Models.ball(), _mat(Color("f9dc55"), 0.25), Vector3(sin(j * TAU / 8), 0.4, cos(j * TAU / 8)) * Vector3(0.72, 0.4, 0.72), Vector3(0, j * TAU / 8, 0), Vector3(0.46, 0.12, 1.0), q)
	_apple(Vector3(6, 2.5, 0.2), 3.5, n)

func _spoon(p: Vector3, yaw: float) -> void:
	_shade(p, Vector2(5, 17), yaw)
	_add(Track.spoon(), Track.beech(), p, Vector3(0, yaw, 0), Vector3.ONE * 3.0)

func _eggs(p: Vector3) -> void:
	var egg := lathe([Vector2(0, -1.0), Vector2(0.5, -0.88), Vector2(0.86, -0.52), Vector2(1, -0.05), Vector2(0.92, 0.45), Vector2(0.7, 0.88), Vector2(0.38, 1.2), Vector2(0, 1.32)], 28)
	for e in [[Vector3(-3, 0, 0.4), Color("e9b98d"), 0.4], [Vector3(0.6, 0, -1.2), Color("f6e6d2"), 2.2], [Vector3(2.6, 0, 1.6), Color("dfa678"), 4.0]]:
		_shade(p + e[0], Vector2(5.4, 5.4))
		_add(egg, _mat(e[1], 0.55), p + e[0] + Vector3(0, 1.5, 0), Vector3(PI / 2 - 0.1, e[2], 0), Vector3.ONE * 1.55)

func _can(p: Vector3, r: float, yaw: float) -> void:
	if p.y < 0.1:
		_shade(p, Vector2.ONE * r * 3.1)
	var n := _group(p, yaw)
	var tin := _chrome()
	_add(lathe([Vector2(0.96, 0), Vector2(1.03, 0.04), Vector2(1.03, 0.1), Vector2(0.985, 0.14), Vector2(0.985, 2.22), Vector2(1.03, 2.26), Vector2(1.03, 2.33),
		Vector2(0.98, 2.36), Vector2(0.94, 2.33), Vector2(0.92, 2.25), Vector2(0.7, 2.25), Vector2(0.66, 2.28), Vector2(0, 2.28)], 40), tin, Vector3.ZERO, Vector3.ZERO, Vector3.ONE * r, n)
	_add(lathe([Vector2(1, 0.17), Vector2(1, 2.19)], 40), skin("tomate", 0.45), Vector3.ZERO, Vector3(0, PI * 0.72, 0), Vector3.ONE * r, n)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.17
	ring.outer_radius = 0.27
	_add(ring, tin, Vector3(0, 2.32, 0.28) * r, Vector3.ZERO, Vector3(1, 0.5, 1.3) * r, n)

func _cereals(p: Vector3, yaw: float) -> void:
	var s := Vector3(11.4, 17.1, 4.0)
	_shade(p, Vector2(18, 10), yaw)
	var n := _group(p, yaw)
	_add(_box(s), _mat(Color("d6242a"), 0.55), Vector3(0, s.y / 2, 0), Vector3.ZERO, Vector3.ONE, n)
	for f: float in [-1.0, 1.0]:
		_add(_quad(Vector2(s.x, s.y)), skin("cereales", 0.5), Vector3(0, s.y / 2, f * (s.z / 2 + 0.02)), Vector3(0, 0.0 if f > 0 else PI, 0), Vector3.ONE, n)
		_add(_box(Vector3(0.05, s.y * 0.8, s.z * 0.5)), _mat(Color("ffc928"), 0.55), Vector3(f * s.x / 2, s.y / 2, 0), Vector3.ZERO, Vector3.ONE, n)
		_add(_box(Vector3(s.x, 0.12, s.z * 0.62)), _mat(Color("c9a077"), 0.9), Vector3(0, s.y + 0.9, f * 1.9), Vector3(f * -0.7, 0, 0), Vector3.ONE, n)
	# quelques céréales tombées de la boîte
	var o := TorusMesh.new()
	o.inner_radius = 0.28
	o.outer_radius = 0.8
	o.rings = 20
	o.ring_segments = 10
	for q in [Vector3(-3, 0, 5.2), Vector3(-0.5, 0, 6.4), Vector3(2.6, 0, 4.6), Vector3(4.6, 0, 5.4)]:
		if absf(p.z) < 40.0:
			_add(o, _mat(Color("e0a040"), 0.6), q + Vector3(0, 0.27, 0), Vector3(0.05, 0, 0.05), Vector3.ONE, n)

func _choco(p: Vector3, yaw: float) -> void:
	var s := Vector3(10.8, 2.4, 7.2)
	_shade(p, Vector2(16, 12), yaw)
	var n := _group(p, yaw)
	_add(_box(s), _mat(Color("14285c"), 0.35), Vector3(0, s.y / 2, 0), Vector3.ZERO, Vector3.ONE, n)
	_add(_quad(Vector2(s.x, s.z)), skin("choco", 0.35), Vector3(0, s.y + 0.02, 0), FLAT, Vector3.ONE, n)
	for f: float in [-1.0, 1.0]:
		_add(_box(Vector3(0.9, 0.16, s.z)), _mat(Color("ffd012"), 0.35), Vector3(f * (s.x / 2 + 0.4), s.y / 2, 0), Vector3.ZERO, Vector3.ONE, n)
	var top := _peel("biscuit")
	var disc := lathe([Vector2(1.3, 0), Vector2(1.55, 0.12), Vector2(1.6, 0.35), Vector2(1.45, 0.56)], 28)
	var chip := _mat(Color("3b1d10"), 0.35)
	for b in [[Vector3(8.4, 0, 1.6), 0.0], [Vector3(9.2, 0.6, 1.0), 0.5], [Vector3(8.6, 0, -2.4), 1.4], [Vector3(-8.4, 0, 1.2), 2.0]]:
		var q := Node3D.new()
		q.position = b[0]
		q.rotation.y = b[1]
		n.add_child(q)
		_shade(p + b[0].rotated(Vector3.UP, yaw), Vector2(5, 5))
		_add(disc, _mat(Color("b9762f"), 0.8), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, q)
		var face := _quad(Vector2(2.92, 2.92))
		var fm := shader("""
render_mode diffuse_lambert;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void fragment(){
	if (length(UV - 0.5) > 0.5) discard;
	ALBEDO = texture(tex, (UV - 0.5) * 0.9 + 0.5).rgb;
	ROUGHNESS = 0.8;
}
""", {"tex": tex("biscuit")})
		_add(face, fm, Vector3(0, 0.57, 0), FLAT, Vector3.ONE, q).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in 5:
			_add(Models.ball(), chip, Vector3(sin(k * 2.5) * 0.28 * k, 0.6, cos(k * 2.5) * 0.28 * k), Vector3.ZERO, Vector3(0.36, 0.26, 0.36), q)

## Torchon rayé, légèrement froissé.
func _towel(p: Vector3, yaw: float) -> void:
	var m := shader("""
render_mode diffuse_lambert, cull_disabled;
float wave(vec2 p){ return 0.16 * sin(p.x * 0.55 + sin(p.y * 0.4) * 1.5) + 0.12 * sin(p.y * 0.9 + p.x * 0.35); }
void vertex(){
	vec2 p = VERTEX.xz;
	VERTEX.y += 0.34 + wave(p);
	VERTEX.z += 0.35 * sin(p.x * 0.6);
	NORMAL = normalize(vec3(wave(p - vec2(0.1, 0)) - wave(p + vec2(0.1, 0)), 0.2, wave(p - vec2(0, 0.1)) - wave(p + vec2(0, 0.1))));
}
void fragment(){
	vec2 q = UV * vec2(18.0, 10.0);
	float a = step(0.5, fract(q.x * 0.5)), b = step(0.5, fract(q.y * 0.5));
	vec3 c = mix(vec3(0.93, 0.90, 0.82), vec3(0.72, 0.13, 0.12), (a + b) * 0.5);
	float e = min(min(q.x, 18.0 - q.x), min(q.y, 10.0 - q.y));
	c = mix(vec3(0.93, 0.90, 0.82), c, step(0.35, e));
	c *= 0.94 + 0.06 * sin(UV.x * 900.0) * sin(UV.y * 500.0);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
""")
	var q := PlaneMesh.new()
	q.size = Vector2(18, 10)
	q.subdivide_width = 44
	q.subdivide_depth = 26
	_shade(p, Vector2(22, 13), yaw)
	_add(q, m, p, Vector3(0, yaw, 0))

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
	_flat(m, c, r * 2.6, 0.085)
