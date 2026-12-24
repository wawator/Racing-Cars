class_name Garden
extends Scenery
## Jardin géant : pelouse, pot de fleurs renversé, bac à sable, arrosoir, nain et petites bêtes.
## Images Higgsfield préparées par tools/jardin.py.

var _pot: ShaderMaterial
var _pot_at := Vector2.ZERO
var _snail: Node3D
var _bugs: Array = []
var _t := 0.0

func sky() -> Color:
	return Color("5aa9e6")

func build() -> void:
	_lawn()
	for p in Track.MAPS.jardin.patches:
		if p[2] == "boue":
			_mud(p[0], p[1])
		else:
			_sand(p[0], p[1])
	_tunnel(496)
	_ramp(Track.MAPS.jardin.ramps[0])
	_sandbox(Vector3(-39, 0, -6))
	_watering_can(Vector3(43, 0, -7))
	_gnome(Vector3(15, 0, -9))
	_snail = _make_snail()
	_flowerpot(Vector3(-9.5, 0, -14), 3.4, 0)
	_flowerpot(Vector3(-13.5, 0, -6), 2.5, 2)
	_flowerpot(Vector3(39, 0, 19.5), 2.7, 1)
	_trowel(Vector3(4, 0.35, 19.6), 1.45)
	for b in [[Vector3(24, 0, 19.5), 2.2, Color("d9271f")], [Vector3(-11, 0, 12), 2.6, Color("d9271f")], [Vector3(14.5, 0, -22), 2.0, Color("f0a51e")], [Vector3(-40, 0, 16), 2.6, Color("d9271f")]]:
		_ladybug(b[0], b[1], b[2])
	_berry(Vector3(17.5, 0.95, 18.6), 1.5, 0.4)
	_berry(Vector3(15.2, 0.8, 20.4), 1.25, 2.6)
	_berry(Vector3(-13, 0.95, 20), 1.45, 1.2)
	_berry(Vector3(43, 0.95, -22), 1.5, 2.0)
	_cones()
	_stones()
	_plants()

func _process(dt: float) -> void:
	_t += dt
	var p: Vector2 = main.track.snail_at(main.race_time)
	if p != Vector2.INF:
		var i: int = main.track.info.snail
		var way: Vector2 = main.track.normal(i) * signf(cos(main.race_time * 0.45 + 1.4))
		_snail.position = Vector3(p.x, 0.05, p.y)
		_snail.rotation.y = lerp_angle(_snail.rotation.y, atan2(way.x, way.y), 1.0 - exp(-3.0 * dt))
		_snail.scale = Vector3(1, 1, 1.0 + 0.07 * sin(_t * 5.0))
	# le pot s'efface quand la voiture du joueur passe dessous
	var d: float = main.car.pos.distance_to(_pot_at)
	var f: float = _pot.get_shader_parameter("fade")
	_pot.set_shader_parameter("fade", move_toward(f, 0.8 if d < 13.0 else 0.0, dt * 3.0))
	for b in _bugs:
		var a: float = _t * b[2] + b[3]
		b[0].position = b[1] + Vector3(sin(a), 0, cos(a)) * 1.3
		b[0].rotation.y = a + PI / 2

# ---------------------------------------------------------------- sol et horizon

func _lawn() -> void:
	var p := PlaneMesh.new()
	p.size = Vector2(420, 420)
	var m := shader("""
render_mode diffuse_lambert;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 w;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float noise(vec2 p){
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec3 c = texture(tex, w.xz / 15.0).rgb;
	c = mix(c, texture(tex, w.zx / 41.0).rgb, 0.25);
	float n = noise(w.xz / 13.0) * 0.65 + noise(w.xz / 4.5) * 0.35;
	ALBEDO = c * mix(vec3(0.72, 0.80, 0.70), vec3(1.10, 1.06, 0.92), n);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
""", {"tex": tex("herbe")})
	_add(p, m, Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wall := shader("""
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 top : source_color;
void fragment(){
	float u = abs(mod(UV.x * 4.0 + 1.0, 2.0) - 1.0);
	vec3 c = texture(tex, vec2(mix(0.004, 0.996, u), UV.y)).rgb;
	ALBEDO = mix(top.rgb, c, smoothstep(0.0, 0.12, UV.y));
}
""", {"tex": tex("jardin"), "top": sky()})
	_add(lathe([Vector2(195, 0), Vector2(195, 74)], 48), wall, Vector3(0, -3.5, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

const SPLASH := """
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float n(vec2 p){
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
"""

func _mud(c: Vector2, r: float) -> void:
	var m := shader("render_mode diffuse_lambert;" + SPLASH + """
uniform float seed;
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	float v = n(p * 3.0 + seed) * 0.7 + n(p * 7.0 + seed) * 0.3;
	float d = 0.86 - length(p) + (v - 0.5) * 0.5;
	float l = length(p) * 14.0 - TIME * 3.0;
	float wave = sin(l) * 0.06 * smoothstep(0.0, 0.4, d);
	vec3 c = mix(vec3(0.17, 0.085, 0.04), vec3(0.075, 0.035, 0.017), smoothstep(0.05, 0.3, d));
	// reflets du ciel
	float sky = smoothstep(0.56, 0.72, n(p * vec2(2.5, 5.0) + seed * 2.0 + wave * 6.0)) * smoothstep(0.12, 0.35, d);
	ALBEDO = mix(c, vec3(0.42, 0.55, 0.68), sky * 0.32) + wave * 0.35;
	ROUGHNESS = 0.18;
	SPECULAR = 0.6;
	ALPHA = smoothstep(0.0, 0.09, d) * 0.96;
}
""", {"seed": c.x})
	_flat(m, c, r * 2.5, 0.08)

func _sand(c: Vector2, r: float) -> void:
	_flat(shader("render_mode diffuse_lambert, specular_disabled;" + SPLASH + """
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	float d = 0.92 - length(p) + (n(p * 5.0) - 0.5) * 0.55 + (n(p * 26.0) - 0.5) * 0.22;
	ALBEDO = texture(tex, UV * 1.9).rgb * (0.9 + 0.2 * n(p * 4.0));
	ROUGHNESS = 1.0;
	ALPHA = smoothstep(0.0, 0.16, d) * 0.95;
}
""", {"tex": tex("sable")}), c, r * 2.4, 0.075)

func _flat(m: Material, c: Vector2, s: float, y: float) -> void:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * s
	_add(q, m, Vector3(c.x, y, c.y)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ---------------------------------------------------------------- obstacles

## Pot de fleurs couché sur la piste, le fond cassé : on roule dedans.
func _tunnel(i: int) -> void:
	var t := Track.new("jardin")
	_pot_at = t.pts[i]
	var yaw := atan2(t.tan[i].x, t.tan[i].y)
	t.free()
	_pot = shader("""
render_mode diffuse_lambert, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float fade = 0.0;
void fragment(){
	ivec2 q = ivec2(FRAGCOORD.xy) % 4;
	int b = (q.x ^ q.y) & 1;
	int a = (q.y & 1) + 2 * b + 4 * ((q.y >> 1) & 1) + 8 * (((q.x ^ q.y) >> 1) & 1);
	int k = ((a & 1) << 3) | ((a & 2) << 1) | ((a & 4) >> 1) | ((a & 8) >> 3);
	if (float(k) / 16.0 < fade) discard;
	vec3 c = texture(tex, vec2(UV.x * 5.0, UV.y * 2.0)).rgb;
	ALBEDO = FRONT_FACING ? c * 1.05 : c * 0.55;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
""", {"tex": tex("pot"), "fade": 0.0})
	var n := _group(Vector3(_pot_at.x, 1.1, _pot_at.y), yaw)
	var out := _add(lathe([Vector2(7.5, 7), Vector2(7.2, 6.9), Vector2(7.8, -3.4), Vector2(8.05, -6.6), Vector2(8.2, -6.9), Vector2(8.6, -6.9), Vector2(8.85, -6.6), Vector2(8.7, -3.6), Vector2(8.15, -3.6), Vector2(7.9, 0.5), Vector2(7.5, 7)], 48), _pot, Vector3.ZERO, Vector3(PI / 2, 0, 0), Vector3.ONE, n)
	out.name = "pot"

## Règle d'écolier posée sur deux cubes de bois.
func _ramp(r: Array) -> void:
	var t := Track.new("jardin")
	var p: Vector2 = t.pts[r[0]] + t.normal(r[0]) * r[1]
	var yaw := atan2(t.tan[r[0]].x, t.tan[r[0]].y)
	t.free()
	var n := _group(Vector3(p.x, 0.0, p.y), yaw)
	var tilt := atan2(r[4], r[3])
	var l := Vector2(r[3], r[4]).length()
	var mid := Vector3(0, r[4] / 2 - 0.02, r[3] / 2)
	_add(_box(Vector3(r[2] * 2.0, 0.16, l)), _mat(Color("c99a62"), 0.7), mid, Vector3(-tilt, 0, 0), Vector3.ONE, n)
	var q := _add(_quad(Vector2(l, r[2] * 2.0)), skin("regle", 0.6), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	# l'image est couchée : son grand côté suit la montée
	var b := Basis(Vector3.RIGHT, -tilt)
	q.transform = Transform3D(Basis(b * Vector3(0, 0, 1), b * Vector3(1, 0, 0), b * Vector3(0, 1, 0)), mid + b * Vector3(0, 0.09, 0))
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wood := skin("hetre", 0.8, Vector3.ONE * 0.4, Color("e8c08c"))
	wood.uv1_triplanar = true
	_add(_box(Vector3(3.2, 1.2, 1.1)), wood, Vector3(0, 0.6, r[3] - 0.9), Vector3.ZERO, Vector3.ONE, n)
	_add(_box(Vector3(3.0, 0.55, 0.9)), wood, Vector3(0, 0.27, r[3] * 0.48), Vector3.ZERO, Vector3.ONE, n)

func _sandbox(p: Vector3) -> void:
	var n := _group(p)
	var sand := skin("sable", 1.0, Vector3(3, 3, 3))
	_add(_box(Vector3(18, 0.06, 21)), sand, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var y := _mat(Color("f2b81a"), 0.4)
	for s: float in [-1.0, 1.0]:
		_add(Models.rounded(), y, Vector3(0, 0.75, s * 10.6), Vector3.ZERO, Vector3(20, 2.1, 1.5), n)
	for x: float in [-1.0, 1.0]:
		_add(Models.rounded(), y, Vector3(x * 9.5, 0.75, -8.1), Vector3.ZERO, Vector3(1.5, 2.1, 5.4), n)
		_add(Models.rounded(), y, Vector3(x * 9.5, 0.75, 9.4), Vector3.ZERO, Vector3(1.5, 2.1, 3.0), n)
	# château
	var c := Node3D.new()
	c.position = Vector3(-4.4, 0, -7.4)
	n.add_child(c)
	_shade(p + c.position, Vector2(8, 8))
	_add(lathe([Vector2(2.3, 0), Vector2(1.75, 2.6), Vector2(1.95, 2.65), Vector2(1.95, 2.95), Vector2(1.5, 2.95), Vector2(0, 2.9)], 24), sand, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, c)
	for k in 7:
		var a := TAU * k / 7
		_add(_box(Vector3(0.75, 0.6, 0.5)), sand, Vector3(sin(a) * 1.7, 3.2, cos(a) * 1.7), Vector3(0, a, 0), Vector3.ONE, c)
	_add(_box(Vector3(0.9, 1.2, 0.3)), _mat(Color("8a6230"), 1.0), Vector3(0, 0.6, 2.05), Vector3(-0.2, 0, 0), Vector3.ONE, c)
	Models.bar(c, _mat(Color("8a5a2b"), 0.8), Vector3(0, 2.9, 0), Vector3(0, 5.0, 0), 0.07)
	_add(_box(Vector3(1.2, 0.75, 0.06)), _mat(Color("e23b3b"), 0.7), Vector3(0.65, 4.6, 0), Vector3(0, 0.2, 0.05), Vector3.ONE, c)
	# seau et pelle
	var b := Node3D.new()
	b.position = Vector3(3.6, 0, -7.3)
	n.add_child(b)
	_shade(p + b.position, Vector2(8, 8))
	var red := _mat(Color("d8231f"), 0.3)
	_add(lathe([Vector2(0, 0), Vector2(1.6, 0), Vector2(2.2, 3.7), Vector2(2.45, 3.7), Vector2(2.5, 4.1), Vector2(2.2, 4.15), Vector2(2.05, 3.7), Vector2(1.95, 3.2)], 32), red, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, b)
	_add(Models.ball(), sand, Vector3(0, 3.3, 0), Vector3.ZERO, Vector3(3.9, 1.7, 3.9), b)
	var ring := TorusMesh.new()
	ring.inner_radius = 2.28
	ring.outer_radius = 2.5
	ring.rings = 32
	ring.ring_segments = 8
	_add(ring, y, Vector3(0, 3.5, 0), Vector3(0.5, 0, 0), Vector3.ONE, b)
	var blue := _mat(Color("1f63c6"), 0.3)
	Models.bar(b, blue, Vector3(0.3, 3.4, 0), Vector3(1.3, 7.0, -0.6), 0.2)
	_add(Models.rounded(), blue, Vector3(1.42, 7.4, -0.67), Vector3(0, 0, -0.27), Vector3(1.6, 0.45, 0.45), b)

func _watering_can(p: Vector3) -> void:
	_shade(p, Vector2(13, 13))
	var n := _group(p)
	var g := _mat(Color("2f7d58"), 0.4)
	_add(lathe([Vector2(0, 0), Vector2(3.4, 0), Vector2(3.5, 0.3), Vector2(3.35, 0.5), Vector2(3.3, 2.4), Vector2(3.45, 2.55), Vector2(3.3, 2.7), Vector2(3.2, 5.6), Vector2(3.35, 5.8), Vector2(3.1, 5.9), Vector2(2.9, 5.6)], 36), g, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	_add(Models.cyl(), _mat(Color("8fc7dd"), 0.1), Vector3(0, 5.2, 0), Vector3.ZERO, Vector3(6, 0.1, 6), n)
	Models.bar(n, g, Vector3(-3.0, 1.4, -0.4), Vector3(-8.0, 6.6, -1.1), 0.55)
	Models.bar(n, g, Vector3(-3.1, 5.2, -0.4), Vector3(-6.4, 5.0, -0.9), 0.14)
	_add(lathe([Vector2(0.5, 0), Vector2(1.45, 1.2), Vector2(1.5, 1.4), Vector2(0, 1.6)], 22), g, Vector3(-7.8, 6.5, -1.1), Vector3(0, 0, 1.15), Vector3.ONE, n)
	var ring := TorusMesh.new()
	ring.inner_radius = 2.5
	ring.outer_radius = 2.95
	ring.rings = 30
	ring.ring_segments = 9
	_add(ring, g, Vector3(2.0, 5.2, 0), Vector3(PI / 2, 0, 0), Vector3(1, 1, 1.05), n)
	# gouttes qui tombent dans la flaque
	var w := CPUParticles3D.new()
	var drop := SphereMesh.new()
	drop.radius = 0.13
	drop.height = 0.42
	drop.radial_segments = 6
	drop.rings = 3
	var m := _mat(Color("bfe4f7"), 0.1)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = m
	w.mesh = drop
	w.amount = 26
	w.lifetime = 0.72
	w.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	w.emission_sphere_radius = 0.9
	w.direction = Vector3(-1, 0.1, 0)
	w.spread = 14
	w.initial_velocity_min = 4.0
	w.initial_velocity_max = 7.0
	w.gravity = Vector3(0, -24, 0)
	w.position = Vector3(-9.4, 6.0, -1.2)
	n.add_child(w)

func _gnome(p: Vector3) -> void:
	_shade(p, Vector2(9, 9))
	var n := _group(p, 0.2)
	var skin_c := _mat(Color("f0b48c"), 0.6)
	var blue := _mat(Color("2b6cb8"), 0.5)
	var white := _mat(Color("f7f5ee"), 0.7)
	var red := _mat(Color("d8231f"), 0.4)
	var boot := _mat(Color("4a2c1a"), 0.5)
	for s: float in [-1.0, 1.0]:
		_add(Models.ball(), boot, Vector3(s * 0.95, 0.55, 0.45), Vector3.ZERO, Vector3(1.5, 1.2, 2.5), n)
		_add(Models.ball(), _mat(Color.BLACK, 0.2), Vector3(s * 0.48, 5.05, 1.38), Vector3.ZERO, Vector3(0.24, 0.32, 0.16), n)
		_add(Models.ball(), skin_c, Vector3(s * 1.5, 4.7, 0), Vector3.ZERO, Vector3(0.5, 0.8, 0.5), n)
		_add(Models.ball(), white, Vector3(s * 0.5, 4.35, 1.45), Vector3(0, 0, s * 0.35), Vector3(1.0, 0.45, 0.5), n)
	_add(lathe([Vector2(1.5, 0.7), Vector2(2.05, 1.2), Vector2(2.0, 2.4), Vector2(1.5, 3.6), Vector2(1.0, 4.1), Vector2(0, 4.2)], 28), blue, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	_add(lathe([Vector2(2.08, 1.65), Vector2(2.12, 1.7), Vector2(2.1, 2.05), Vector2(2.04, 2.1)], 28), boot, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	_add(_box(Vector3(0.7, 0.55, 0.12)), _mat(Color("f2c12e"), 0.25), Vector3(0, 1.87, 2.12), Vector3.ZERO, Vector3.ONE, n)
	_add(Models.ball(), skin_c, Vector3(0, 4.7, 0), Vector3.ZERO, Vector3(3.0, 2.7, 2.9), n)
	_add(Models.ball(), white, Vector3(0, 3.75, 0.85), Vector3(0.25, 0, 0), Vector3(2.7, 2.9, 1.7), n)
	_add(Models.ball(), _mat(Color("e88b6c"), 0.5), Vector3(0, 4.65, 1.6), Vector3.ZERO, Vector3(0.6, 0.55, 0.6), n)
	_add(lathe([Vector2(1.35, -0.1), Vector2(1.62, 0.0), Vector2(1.6, 0.3), Vector2(1.2, 1.5), Vector2(0.7, 2.9), Vector2(0.25, 4.1), Vector2(0, 4.3)], 28), red, Vector3(0, 5.35, -0.1), Vector3(-0.08, 0, 0.08), Vector3.ONE, n)
	Models.bar(n, blue, Vector3(1.4, 3.2, 0.1), Vector3(3.0, 4.6, 0.3), 0.45)
	_add(Models.ball(), skin_c, Vector3(3.3, 5.0, 0.35), Vector3.ZERO, Vector3(1.0, 1.1, 0.7), n)
	Models.bar(n, blue, Vector3(-1.4, 3.2, 0.1), Vector3(-2.4, 1.9, 0.7), 0.45)
	_add(Models.ball(), skin_c, Vector3(-2.4, 1.6, 0.8), Vector3.ZERO, Vector3(0.9, 0.9, 0.8), n)

func _make_snail() -> Node3D:
	var n := _group(Vector3(0, -50, 0))
	n.scale = Vector3.ONE
	var skin_c := _mat(Color("cfa574"), 0.4)
	_add(Models.ball(), skin_c, Vector3(0, 0.35, 0.1), Vector3.ZERO, Vector3(1.7, 0.95, 5.0), n)
	_add(Models.ball(), skin_c, Vector3(0, 1.0, 1.9), Vector3(0.35, 0, 0), Vector3(1.15, 2.1, 1.2), n)
	_add(Models.ball(), skin_c, Vector3(0, 1.9, 2.2), Vector3.ZERO, Vector3(1.4, 1.25, 1.5), n)
	var white := _mat(Color.WHITE, 0.2)
	for s: float in [-1.0, 1.0]:
		Models.bar(n, skin_c, Vector3(s * 0.3, 2.2, 2.3), Vector3(s * 0.55, 3.25, 2.5), 0.1)
		_add(Models.ball(), white, Vector3(s * 0.56, 3.45, 2.52), Vector3.ZERO, Vector3.ONE * 0.62, n)
		_add(Models.ball(), _mat(Color.BLACK, 0.15), Vector3(s * 0.56, 3.5, 2.76), Vector3.ZERO, Vector3.ONE * 0.3, n)
	var shell := shader("""
render_mode diffuse_lambert;
varying vec3 v;
void vertex(){ v = VERTEX * 2.0; }
void fragment(){
	float r = length(v.yz), a = atan(v.y, v.z) / 6.2832;
	float s = fract(r * 2.6 - a * sign(v.x));
	vec3 c = mix(vec3(0.30, 0.10, 0.035), vec3(0.72, 0.36, 0.12), smoothstep(0.05, 0.45, s) * (1.0 - smoothstep(0.8, 1.0, s)));
	ALBEDO = c * (0.85 + 0.15 * sin(a * 90.0));
	ROUGHNESS = 0.3;
}
""")
	_add(Models.ball(), shell, Vector3(0, 1.75, -0.35), Vector3.ZERO, Vector3(2.0, 3.1, 3.2), n)
	return n

func _ladybug(p: Vector3, s: float, c: Color) -> void:
	var n := _group(p)
	var black := _mat(Color("17171b"), 0.3)
	_add(Models.ball(), _mat(c, 0.2), Vector3(0, 0.3, 0) * s, Vector3.ZERO, Vector3(0.95, 0.85, 1.15) * s, n)
	_add(Models.ball(), black, Vector3(0, 0.27, 0.52) * s, Vector3.ZERO, Vector3(0.6, 0.5, 0.45) * s, n)
	_add(_box(Vector3(0.03, 0.3, 1.0) * s), black, Vector3(0, 0.592, -0.03) * s, Vector3.ZERO, Vector3.ONE, n)
	for e: float in [-1.0, 1.0]:
		_add(Models.ball(), _mat(Color.WHITE, 0.2), Vector3(e * 0.18, 0.36, 0.66) * s, Vector3.ZERO, Vector3.ONE * 0.16 * s, n)
		for k in 3:
			var d := Vector3(e * (0.3 if k != 1 else 0.36), 0, 0.27 - k * 0.27)
			d.y = 0.3 + 0.425 * sqrt(maxf(1.0 - pow(d.x / 0.475, 2) - pow(d.z / 0.575, 2), 0.02))
			_add(Models.ball(), black, d * s, Vector3(0, 0, -e * 0.7), Vector3(0.2, 0.05, 0.2) * s, n)
	_bugs.append([n, p, 0.35 / s * 2.0, p.x])

func _flowerpot(p: Vector3, r: float, plant: int) -> void:
	_shade(p, Vector2.ONE * r * 3.2)
	_add(lathe([Vector2(0, 0), Vector2(0.68, 0), Vector2(0.9, 1.25), Vector2(1.02, 1.25), Vector2(1.06, 1.7), Vector2(1.0, 1.75), Vector2(0.92, 1.72), Vector2(0.88, 1.5)], 36), skin("pot", 0.9, Vector3(3, 1, 1)), p, Vector3.ZERO, Vector3.ONE * r)
	_add(Models.cyl(), _mat(Color("3a2415"), 1.0), p + Vector3(0, 1.55 * r, 0), Vector3.ZERO, Vector3(1.78 * r, 0.05, 1.78 * r))
	_potted.append([p + Vector3(0, 1.5 * r, 0), r * 2.2, plant])

func _trowel(p: Vector3, yaw: float) -> void:
	_shade(p, Vector2(5, 17), yaw)
	var n := _group(p, yaw)
	_add(lathe([Vector2(0, -3.2), Vector2(0.5, -3.1), Vector2(0.6, -2), Vector2(0.45, 0), Vector2(0.62, 1.6), Vector2(0.4, 1.9), Vector2(0, 1.9)], 18), skin("hetre", 0.6, Vector3(1, 1, 1), Color("e0793a")), Vector3(0, 0.25, -4), Vector3(PI / 2, 0, 0), Vector3.ONE, n)
	var steel := _mat(Color("9fb0bd"), 0.25)
	Models.bar(n, steel, Vector3(0, 0.3, -2.2), Vector3(0, 0.4, 1.0), 0.2)
	_add(Models.ball(), steel, Vector3(0, 0.2, 3.6), Vector3.ZERO, Vector3(3.2, 0.5, 6.4), n)

func _berry(p: Vector3, s: float, yaw: float) -> void:
	_shade(Vector3(p.x, 0, p.z), Vector2.ONE * s * 3.4)
	var n := _group(p, yaw)
	n.rotation.x = 1.25
	n.scale = Vector3.ONE * s
	var red := shader("""
render_mode diffuse_lambert;
void fragment(){
	vec2 g = vec2(UV.x * 14.0, UV.y * 9.0);
	g.x += 0.5 * mod(floor(g.y), 2.0);
	vec2 q = (fract(g) - 0.5) * vec2(1.6, 1.0);
	float seed = 1.0 - smoothstep(0.10, 0.17, length(q));
	ALBEDO = mix(vec3(0.72, 0.02, 0.02), vec3(0.95, 0.62, 0.16), seed);
	ROUGHNESS = 0.3;
}
""")
	_add(lathe([Vector2(0, -1.2), Vector2(0.3, -1.05), Vector2(0.65, -0.55), Vector2(0.92, 0.1), Vector2(0.95, 0.5), Vector2(0.7, 0.85), Vector2(0, 0.9)], 26), red, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	for k in 6:
		var a := TAU * k / 6
		_add(Models.ball(), _mat(Color("4f9a2f"), 0.6), Vector3(sin(a) * 0.45, 0.93, cos(a) * 0.45), Vector3(0.25, a, 0), Vector3(0.34, 0.09, 0.95), n)
	Models.bar(n, _mat(Color("5f9f3a"), 0.6), Vector3(0, 0.9, 0), Vector3(0.1, 1.6, 0.1), 0.07)

func _cones() -> void:
	var body := lathe([Vector2(0.52, 0.12), Vector2(0.14, 1.5), Vector2(0, 1.53)], 16)
	for c in [[Vector3(46.2, 0, 21.5), "f07a1c"], [Vector3(44.0, 0, 23.2), "2a70c9"], [Vector3(13.5, 0, 17.2), "f07a1c"], [Vector3(-17.2, 0, 22.4), "d8302a"], [Vector3(36.5, 0, 1.6), "2a70c9"], [Vector3(9.6, 0, 1.2), "f07a1c"], [Vector3(-44.5, 0, -22.5), "d8302a"], [Vector3(-31.0, 0, 4.2), "f07a1c"]]:
		_shade(c[0], Vector2(2.6, 2.6))
		_add(body, shader("""
render_mode diffuse_lambert;
uniform vec4 c : source_color;
varying float y;
void vertex(){ y = VERTEX.y; }
void fragment(){ ALBEDO = mix(c.rgb, vec3(0.93, 0.91, 0.85), step(0.5, y) * step(y, 0.8) + step(1.05, y) * step(y, 1.25)); ROUGHNESS = 0.5; }
""", {"c": Color(c[1])}), c[0], Vector3.ZERO, Vector3.ONE * 1.35)
		_add(Models.rounded(), _mat(Color(c[1]), 0.5), c[0] + Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1.7, 0.22, 1.7))

# ---------------------------------------------------------------- semis

var _potted: Array = []

## Distance d'un point au bord de la piste.
func _room(t: Track, p: Vector2) -> float:
	var d := INF
	for i in range(0, t.size(), 3):
		d = minf(d, p.distance_to(t.pts[i]))
	return d

const TAKEN := [[-39.0, -6.0, 13.5], [43.0, -7.0, 6.0], [15.0, -9.0, 3.4], [-9.5, -14.0, 4.5], [-13.5, -6.0, 3.6], [39.0, 19.5, 3.8],
	[4.0, 19.6, 6.5], [24.0, 19.5, 3.4], [-11.0, 12.0, 3.6], [14.5, -22.0, 3.2], [-40.0, 16.0, 3.6], [16.5, 19.5, 3.4], [-13.0, 20.0, 2.2], [43.0, -22.0, 2.4]]

func _free(p: Vector2, r: float) -> bool:
	for q in TAKEN:
		if p.distance_to(Vector2(q[0], q[1])) < q[2] + r:
			return false
	return true

func _stones() -> void:
	var t := Track.new("jardin")
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var xf: Array[Transform3D] = []
	var col: Array[Color] = []
	while xf.size() < 90:
		var p := Vector2(r.randf_range(-68, 68), r.randf_range(-46, 46))
		if _room(t, p) > 7.0 and _free(p, 0.0):
			var s := r.randf_range(0.35, 1.1)
			xf.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled_local(Vector3(1.3, 0.7, 1.0) * s), Vector3(p.x, s * 0.15, p.y)))
			col.append(Color("9c938a").lerp(Color("c9b79c"), r.randf()))
	var pebble := SphereMesh.new()
	pebble.radial_segments = 10
	pebble.rings = 5
	t._multi(pebble, xf, col, null)
	var n: Node = t.get_child(0)
	t.remove_child(n)
	add_child(n)
	t.free()

## Touffes, fraisiers, pissenlits… : des images dressées qui se tournent vers la caméra.
func _plants() -> void:
	var t := Track.new("jardin")
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var l := []
	for i in 2600:
		var out := i % 5 < 3
		var p := Vector2(r.randf_range(-78, 78), r.randf_range(-58, 54)) if out else Vector2(r.randf_range(-50, 50), r.randf_range(-28, 28))
		var room := _room(t, p) - Track.WALL - 0.8
		if room < 0.7:
			continue
		# plus il y a de place, plus la plante est grande ; jamais assez pour cacher la piste
		var h := minf(room * r.randf_range(0.9, 1.25), r.randf_range(3.0, 11.0))
		if h < 1.0 or not _free(p, h * 0.3):
			continue
		var ok := true
		for q in l:
			ok = ok and Vector2(q[0].x, q[0].z).distance_to(p) > (q[1] + h) * 0.27
		if ok:
			var k: int = [0, 0, 5, 5, 3, 4, 2, 1, 1][r.randi() % 9]
			if h < 2.0:
				k = [0, 3, 4][r.randi() % 3]
			l.append([Vector3(p.x, 0, p.y), h, k])
	t.free()
	for q in l:
		q.append(true)
	l.append_array(_potted)
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1, 1)
	mesh.center_offset = Vector3(0, 0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = l.size()
	var sh := MultiMesh.new()
	sh.transform_format = MultiMesh.TRANSFORM_3D
	sh.mesh = _quad(Vector2(1, 1))
	sh.instance_count = l.size()
	for i in l.size():
		var h: float = l[i][1]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * h), l[i][0]))
		mm.set_instance_custom_data(i, Color(l[i][2] % 3 / 3.0, l[i][2] / 3 / 2.0, r.randf(), r.randf_range(0.82, 1.08)))
		var flat := Basis(Vector3.RIGHT, -PI / 2).scaled_local(Vector3(h * 1.15, h * 0.9, 1)) if l[i].size() > 3 else Basis.from_scale(Vector3.ONE * 0.001)
		sh.set_instance_transform(i, Transform3D(flat, l[i][0] + Vector3(0, 0.015, 0)))
	var g := MultiMeshInstance3D.new()
	g.multimesh = sh
	g.material_override = shade_mat()
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.material_override = shader("""
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
varying vec2 cell;
varying float tone;
void vertex(){
	cell = INSTANCE_CUSTOM.xy;
	tone = INSTANCE_CUSTOM.w;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 back = INV_VIEW_MATRIX[2].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), back));
	// penchée vers la caméra, pour rester belle vue de haut
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, 0.55));
	float sway = sin(TIME * 1.4 + INSTANCE_CUSTOM.z * 6.28) * 0.035 * VERTEX.y;
	float flip = INSTANCE_CUSTOM.z > 0.5 ? 1.0 : -1.0;
	vec3 p = o + (side * (VERTEX.x * flip + sway) + up * VERTEX.y) * s;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}
void fragment(){
	vec4 c = texture(tex, cell + UV * vec2(0.3333, 0.5) * 0.99 + 0.001);
	if (c.a < 0.5) discard;
	ALBEDO = c.rgb * tone * mix(0.62, 1.0, smoothstep(1.0, 0.55, UV.y));
}
""", {"tex": load("res://assets/decor/plantes.png")})
	add_child(n)
