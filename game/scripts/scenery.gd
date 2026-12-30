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

## Objet Higgsfield : `size` est sa plus grande dimension (ou une échelle par axe).
func _prop(name: String, p: Vector3, size: Variant, yaw := 0.0, parent: Node3D = null, m: Material = null) -> MeshInstance3D:
	return _add(Models.thing(name), m if m else Models.look(name), p, Vector3(0, yaw, 0), size if size is Vector3 else Vector3.ONE * size, parent)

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
		g[0].set_shader_parameter("fade", move_toward(g[0].get_shader_parameter("fade"), 0.8 if d < 13.0 and not main.cfg.derriere else 0.0, dt * 3.0))

func build() -> void:
	_counter()
	_kitchen()
	# entre les deux longues lignes droites
	_mug(Vector3(41, 0, 19), Color("2a86a8"), 3.6, 0.5)
	_mug(Vector3(-41, 0, 19), Color("e2574c"), 3.6, 2.4)
	_choco(Vector3(22, 0, 19), 0.12)
	_shaker(Vector3(4, 0, 18.5), 7.6, 0.3)
	_shaker(Vector3(-2, 0, 17.6), 6.8, -0.5)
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
	_flour_bag(Vector3(-20, 0, -42.5), 0.25)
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
	_prop("tasse", p, r * 2.7, yaw, null, Models.paintable("tasse", c, 1, Color("2a78bc")))

func _toaster(p: Vector3, yaw: float) -> void:
	_shade(p, Vector2(30, 19), yaw)
	_prop("grillepain", p, 21.5, yaw + PI / 2)

func _shaker(p: Vector3, size: float, yaw: float) -> void:
	_shade(p, Vector2(6.6, 6.6))
	_prop("saliere", p, size, yaw)

func _fruit_bowl(p: Vector3) -> void:
	_shade(p, Vector2(17, 17))
	var n := _group(p)
	_prop("fruits", Vector3.ZERO, 13.4, 0.0, n)
	for f in [["orange", Vector3(-2.7, 3.2, 1.7), 4.9, 0.4], ["fruitpomme", Vector3(1.9, 3.3, 2.6), 5.0, 1.2], ["poire", Vector3(2.7, 3.2, -1.7), 6.2, 2.0], ["orange", Vector3(-1.9, 3.3, -2.7), 4.7, 2.6], ["fruitpomme", Vector3(-0.1, 5.9, 0.2), 4.9, 0.0]]:
		_prop(f[0], f[1], f[2], f[3], n).rotation.z = 0.14 * signf(-f[1].x)

func _board(p: Vector3) -> void:
	_shade(p, Vector2(33, 10))
	var n := _group(p)
	var wood := skin("hetre", 0.7, Vector3(3, 3, 3), Color("f3d3a4"))
	wood.uv1_triplanar = true
	wood.uv1_scale = Vector3.ONE * 0.09
	_add(Models.rounded(), wood, Vector3(-1.5, 0.55, 0), Vector3.ZERO, Vector3(23, 1.1, 6.4), n)
	_add(Models.rounded(), wood, Vector3(11.6, 0.55, 0), Vector3.ZERO, Vector3(6, 1.0, 2.4), n)
	_add(Models.cyl(), _mat(Color("4a2c17"), 0.9), Vector3(13.2, 0.57, 0), Vector3.ZERO, Vector3(1.0, 1.02, 1.0), n)
	_prop("pain", Vector3(-8, 1.0, 0), 7.2, 1.35, n)
	_prop("citron", Vector3(-1.6, 1.05, 0.8), 3.4, 0.5, n)
	_prop("citron", Vector3(1.8, 1.05, -0.8), 3.2, -0.7, n)
	_prop("fruitpomme", Vector3(6, 1.0, 0.2), 4.2, 0.7, n)

func _spoon(p: Vector3, yaw: float) -> void:
	_shade(p, Vector2(5, 17), yaw)
	_prop("cuillere", Vector3(p.x, 0.02, p.z), 11.5, yaw + PI / 2)

func _eggs(p: Vector3) -> void:
	_shade(p, Vector2(14, 14))
	var n := _group(p)
	_prop("oeufs", Vector3.ZERO, 10.0, 0.0, n)
	for x: float in [-1.0, 0.0, 1.0]:
		_prop("oeuf", Vector3(x * 2.75, 0.8, 3.3), 3.1, x * 2.0, n)
	_prop("oeuf", Vector3(-2.75, 0.8, 0.7), 3.1, 1.0, n)
	_prop("oeuf", Vector3(7.2, 0.9, 1.0), 3.0, 0.5, n).rotation = Vector3(PI / 2, 0.6, 0)

func _can(p: Vector3, r: float, yaw: float) -> void:
	if p.y < 0.1:
		_shade(p, Vector2.ONE * r * 3.1)
	_prop("conserve", p, r * 2.4, yaw)

func _cereals(p: Vector3, yaw: float) -> void:
	_shade(p, Vector2(18, 10), yaw)
	var n := _group(p, yaw)
	_prop("cereales", Vector3.ZERO, Vector3(16.5, 17.5, 13.5), 0.0, n)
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
	_shade(p, Vector2(16, 12), yaw)
	var n := _group(p, yaw)
	_prop("chocolat", Vector3.ZERO, 12.5, PI / 2, n)
	for b in [[Vector3(8.6, 0, 1.8), 0.0], [Vector3(9.5, 0.75, 1.0), 0.5], [Vector3(8.7, 0, -2.4), 1.4], [Vector3(-8.7, 0, 1.2), 2.0]]:
		_shade(p + b[0].rotated(Vector3.UP, yaw), Vector2(5, 5))
		_prop("biscuit", b[0], Vector3(3.8, 2.2, 3.8), b[1], n)

func _towel(p: Vector3, yaw: float) -> void:
	_shade(p, Vector2(20, 17), yaw)
	_prop("torchon", p, 13.0, yaw)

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
	// grains ronds, de près ; fondus au loin
	vec2 g = p * 55.0, cell = floor(g);
	float r = length(g - cell - 0.5 - 0.25 * (vec2(h(cell + 7.0), h(cell + 3.0)) - 0.5));
	float w = fwidth(g.x) + fwidth(g.y);
	float grain = step(0.72, h(cell)) * smoothstep(0.3 + w * 0.5, 0.18, r) * smoothstep(0.02, 0.3, d) * clamp(1.4 - w, 0.0, 1.0);
	ALBEDO = vec3(1.0, 0.98, 0.94) * (0.86 + 0.16 * v);
	ROUGHNESS = 1.0;
	ALPHA = clamp(a * (0.55 + 0.45 * v) + grain * 0.5, 0.0, 0.92) * smoothstep(0.0, 0.06, d);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("seed", c.x)
	_flat(m, c, r * 2.6, 0.085)

func _flour_bag(p: Vector3, yaw: float) -> void:
	_shade(p, Vector2(16, 14), yaw)
	_prop("farine", p, 14.0, yaw)
