class_name Bathroom
extends Scenery
## Salle de bain géante : carrelage, baignoire pleine de mousse, canards et savon.
## Images Higgsfield préparées par tools/cartes.py.

const WATER := -1.5
var _floating: Array = []      # [objet, position, phase]
var _t := 0.0

func zoom() -> float:
	return 1.0

func sky() -> Color:
	return Color("a9dcd6")

func mood() -> Array:
	return [Color("fff1da"), 1.0, Color("d4e6f2"), 1.08]

func _map_name() -> String:
	return "bain"

func build() -> void:
	_floor()
	_tub()
	_horizon("bain", Color("a9d2cf"))
	for p in Track.MAPS.bain.patches:
		_soapy(p[0], p[1])
	for r in Track.MAPS.bain.ramps:
		_wedge(r, skin("eponge", 0.95, Vector3(1.2, 1.2, 1)), "tapis", Vector2(1.0, 1.7))
	_roll(441)
	# dans l'eau
	_duck(Vector3(-71, WATER, -16), 1.0, 0.7)
	_duck(Vector3(-14.5, WATER, -14), 0.5, 2.4)
	_duck(Vector3(-15.5, WATER, 6), 0.42, -0.9)
	_duck(Vector3(-98.5, WATER, 2), 0.45, 1.2)
	_boat(Vector3(-42, WATER, -42), 0.5)
	# sur le carrelage
	_bottle(Vector3(5, 0, -26), 11.0, Color("1fb7a6"), 0.0)
	_bottle(Vector3(4.6, 0, -15), 9.0, Color("f06fa8"), 0.0)
	_soap(Vector3(34, 0, 28), 0.25, Color("f79ab8"))
	_soap(Vector3(5, 0, 3), 1.2, Color("8fd3f0"))
	_towels(Vector3(66, 0, -6))
	_sponge(Vector3(67, 0, 16), 0.3)
	_cup(Vector3(66, 0, -31))
	_paste(Vector3(33.5, 0, -20), 0.05)
	_jar(Vector3(34, 0, -40), Color("f0a0b8"))
	_jar(Vector3(33, 0, -1), Color("8fd8cc"))
	_paper(Vector3(102, 0, -8))
	_paper(Vector3(103, 0, 14))
	_bottle(Vector3(101, 0, -34), 12.0, Color("ffc928"), 0.0)
	_sponge(Vector3(58, 0, 58), -0.2)
	_soap(Vector3(12, 0, 58), -0.3, Color("c9a3f0"))
	_towels(Vector3(-24, 0, 60))
	_bottle(Vector3(-73, 0, 46), 10.0, Color("2f86e0"), 0.0)
	_paper(Vector3(-84, 0, 40))
	_bottle(Vector3(32, 0, -66), 12.0, Color("8a4fd0"), 0.0)
	_bubbles()

func _process(dt: float) -> void:
	super(dt)
	_t += dt
	for f in _floating:
		f[0].position.y = f[1].y + sin(_t * 1.3 + f[2]) * 0.18
		f[0].rotation.z = sin(_t * 1.1 + f[2]) * 0.05
		f[0].rotation.x = cos(_t * 0.9 + f[2]) * 0.04

# ---------------------------------------------------------------- pièce

func _floor() -> void:
	var m := shader("""
render_mode diffuse_lambert;
varying vec3 w;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 p = vec2(w.x + w.z, w.x - w.z) / 13.0;
	vec2 c = floor(p), f = fract(p) - 0.5;
	float r = h(c);
	vec3 teal = mix(vec3(0.10, 0.42, 0.42), vec3(0.17, 0.53, 0.52), r);
	vec3 cream = mix(vec3(0.74, 0.70, 0.60), vec3(0.84, 0.81, 0.72), r);
	vec3 col = mix(teal, cream, mod(c.x + c.y, 2.0));
	// reflet doux, différent sur chaque carreau
	col *= 0.93 + 0.14 * smoothstep(0.6, -0.3, length(f - vec2(r - 0.5, h(c + 3.0) - 0.5) * 0.6));
	vec2 e = 0.5 - abs(f);
	float aa = clamp(fwidth(p.x) * 1.5, 0.002, 0.2);
	float edge = min(e.x, e.y);
	float g = 1.0 - smoothstep(0.018, 0.018 + aa, edge);
	col += 0.10 * (smoothstep(0.018, 0.03, edge) - smoothstep(0.03, 0.06, edge));
	ALBEDO = mix(col, vec3(0.50, 0.49, 0.45), g * (1.0 - clamp(aa * 4.0, 0.0, 0.7)));
	ROUGHNESS = 0.18;
	SPECULAR = 0.5;
}
""")
	var t := Track.TUB
	for r: Rect2 in [Rect2(t.end.x, -300, 300, 600), Rect2(-300, -300, 300 + t.position.x, 600),
			Rect2(t.position.x, -300, t.size.x, 300 + t.position.y), Rect2(t.position.x, t.end.y, t.size.x, 300)]:
		var q := PlaneMesh.new()
		q.size = r.size
		var c := r.get_center()
		_add(q, m, Vector3(c.x, 0, c.y)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _tub() -> void:
	var t := Track.TUB
	var c := t.get_center()
	var water := PlaneMesh.new()
	water.size = t.size
	_add(water, shader("""
render_mode diffuse_lambert;
uniform sampler2D foam : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 w;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float n(vec2 p){
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 p = w.xz;
	float t = TIME * 0.12;
	float a = n(p * 0.35 + vec2(t, -t * 1.4)), b = n(p * 0.35 - vec2(t * 1.2, t) + 7.0);
	float line = pow(1.0 - abs(a - b), 14.0);
	vec3 c = mix(vec3(0.10, 0.42, 0.50), vec3(0.20, 0.58, 0.63), n(p * 0.08 + t * 0.3)) + line * 0.28;
	float k = n(p * 0.055 + 3.0) * 0.7 + n(p * 0.2 + t * 0.4) * 0.3;
	float m = smoothstep(0.50, 0.56, k);
	vec3 f = texture(foam, p / 16.0).rgb;
	ALBEDO = mix(c * (1.0 - 0.35 * smoothstep(0.44, 0.52, k)), f * 0.98, m);
	ROUGHNESS = mix(0.08, 0.9, m);
	SPECULAR = 0.5;
}
""", {"foam": tex("ecume")}), Vector3(c.x, WATER, c.y)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# le rebord en porcelaine, ouvert là où passe la piste
	var china := _mat(Color("f8faf9"), 0.12)
	var a := t.position
	var e := t.end
	for s: Array in [[Vector2(e.x, a.y), Vector2(e.x, -56.6)], [Vector2(e.x, -41.6), e], [a, Vector2(e.x, a.y)], [a, Vector2(a.x, e.y)],
			[Vector2(a.x, e.y), Vector2(-51.7, e.y)], [Vector2(-36.3, e.y), e]]:
		var p: Vector2 = s[0]
		var q: Vector2 = s[1]
		var l := p.distance_to(q)
		var n := _group(Vector3((p.x + q.x) / 2, 0, (p.y + q.y) / 2), atan2(q.x - p.x, q.y - p.y))
		_add(_box(Vector3(3.0, 3.2, l)), china, Vector3(0, -1.1, 0), Vector3.ZERO, Vector3.ONE, n)
		_add(Models.cyl(), china, Vector3(0, 0.42, 0), Vector3(PI / 2, 0, 0), Vector3(3.8, l + 0.6, 1.5), n)
		for f: float in [-0.5, 0.5]:
			_add(Models.ball(), china, Vector3(0, 0.42, f * (l + 0.6)), Vector3.ZERO, Vector3(3.8, 1.5, 3.0), n)
	# robinet, fixé à son muret, au bord extérieur
	var tap := _group(Vector3(-61, 0, e.y + 6.0), PI)
	_shade(Vector3(-61, 0, e.y + 7.0), Vector2(20, 11))
	var steel := _mat(Color("c3cad0"), 0.2, 0.25)
	for x: float in [-4.5, 4.5]:
		_add(lathe([Vector2(1.9, 0), Vector2(1.8, 0.4), Vector2(1.0, 0.8), Vector2(0.8, 1.3), Vector2(0.8, 7.1)], 20), steel, Vector3(x, 0, -3.6), Vector3.ZERO, Vector3.ONE, tap)
		_add(Models.ball(), steel, Vector3(x, 7.1, -3.6), Vector3.ZERO, Vector3.ONE * 2.1, tap)
		_add(Models.cyl(), steel, Vector3(x, 7.1, -2.4), Vector3(PI / 2, 0, 0), Vector3(1.7, 2.4, 1.7), tap)
	_prop("robinet", Vector3(0, 2.4, 2.0), 13.0, 0.0, tap)

func _soapy(c: Vector2, r: float) -> void:
	_flat(shader("""
render_mode diffuse_lambert;
uniform sampler2D foam : source_color, filter_linear_mipmap;
uniform float seed;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float n(vec2 p){
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	float d = 0.86 - length(p) + (n(p * 3.0 + seed) - 0.5) * 0.5;
	float wet = smoothstep(0.0, 0.06, d);
	float k = n(p * 4.0 + seed * 3.0) * 0.6 + n(p * 11.0) * 0.4;
	float f = smoothstep(0.50, 0.60, k + smoothstep(0.22, 0.0, d) * 0.22) * wet;
	vec3 water = mix(vec3(0.20, 0.50, 0.62), vec3(0.75, 0.90, 0.98), smoothstep(0.55, 0.75, n(p * vec2(2.0, 5.0) + seed)));
	ALBEDO = mix(water, texture(foam, UV * 1.6).rgb, f);
	ROUGHNESS = 0.1;
	SPECULAR = 0.7;
	ALPHA = max(wet * 0.55, f * 0.95);
}
""", {"foam": tex("ecume"), "seed": c.x}), c, r * 2.5, 0.09)

## Rouleau de papier toilette couché sur la piste : on roule dedans.
func _roll(i: int) -> void:
	var t := Track.new("bain")
	var p := t.pts[i]
	var yaw := atan2(t.tan[i].x, t.tan[i].y)
	t.free()
	var n := _placed(Vector3(p.x, 1.1, p.y), yaw)
	var turn := Vector3(PI / 2, 0, 0)
	_add(lathe([Vector2(7.5, -6.5), Vector2(8.9, -6.45), Vector2(9.0, -6.2), Vector2(9.0, 6.2), Vector2(8.9, 6.45), Vector2(7.5, 6.5)], 48), ghost(p, Color(1.02, 1.0, 0.97), "papier", Vector2(8, 5)), Vector3.ZERO, turn, Vector3.ONE, n)
	_add(lathe([Vector2(7.5, 6.55), Vector2(7.2, 6.55), Vector2(7.2, -6.55), Vector2(7.5, -6.55)], 48), ghost(p, Color("c09a6b")), Vector3.ZERO, turn, Vector3.ONE, n)

# ---------------------------------------------------------------- objets

func _duck(p: Vector3, s: float, yaw: float) -> void:
	var n := _group(p, yaw)
	n.scale = Vector3.ONE * s
	_prop("canard", Vector3(0, -1.5, 0), 12.5, 0.0, n)
	_floating.append([n, p, p.x])
	# collier de mousse autour du canard
	var ring := _add(_quad(Vector2(17, 19) * s), shader("""
render_mode diffuse_lambert;
uniform sampler2D foam : source_color, filter_linear_mipmap;
void fragment(){
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x), r = length(p);
	float w = 0.06 * sin(a * 7.0) + 0.04 * sin(a * 11.0 + 2.0);
	ALBEDO = texture(foam, UV).rgb;
	ROUGHNESS = 0.9;
	ALPHA = smoothstep(0.98, 0.86, r + w) * smoothstep(0.42, 0.55, r + w * 0.6);
}
""", {"foam": tex("ecume")}), Vector3(p.x, WATER + 0.06, p.z), Vector3(-PI / 2, yaw, 0))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _boat(p: Vector3, yaw: float) -> void:
	var n := _group(p, yaw)
	_prop("bateau", Vector3(0, -1.0, 0), 14.0, PI / 2, n)
	_floating.append([n, p, 1.0])

func _bottle(p: Vector3, h: float, c: Color, yaw := 0.0) -> void:
	_shade(p, Vector2(0.95, 0.75) * h, yaw)
	_prop("flacon", p, h * 1.2, yaw, null, Models.paintable("flacon", c, 1, Color("1f9c92")))

func _soap(p: Vector3, yaw: float, c: Color) -> void:
	_shade(p, Vector2(15, 11), yaw)
	var n := _group(p, yaw)
	_prop("savon", Vector3.ZERO, 10.0, PI / 2, n, Models.paintable("savon", c, 1, Color("f48fa0")))
	var b := _mat(Color(1, 1, 1, 0.75), 0.05)
	b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for k in 9:
		_add(Models.ball(), b, Vector3(sin(k * 2.1) * 4.7, 0.5 + 2.6 * (k % 3) / 2.0, cos(k * 1.7) * 2.7), Vector3.ZERO, Vector3.ONE * (0.6 + 0.5 * (k % 4) / 3.0), n)

func _towels(p: Vector3) -> void:
	_shade(p, Vector2(20, 19))
	_prop("serviettes", p, 14.0, 0.15)

func _sponge(p: Vector3, yaw: float) -> void:
	_shade(p, Vector2(19, 14), yaw)
	_prop("eponge", p, 13.0, yaw + PI / 2)

## Gobelet rayé et deux grandes brosses à dents.
func _cup(p: Vector3) -> void:
	_shade(p, Vector2(12, 12))
	var n := _group(p)
	_prop("gobelet", Vector3.ZERO, 8.6, 0.0, n)
	for b: Array in [[Vector3(1.2, 7.6, 0.4), Vector3(PI / 2 - 0.12, 0.4, -0.3), Color("ff7fb0")], [Vector3(-1.2, 7.8, -0.4), Vector3(PI / 2 - 0.1, 2.6, 0.28), Color("37c0a8")]]:
		_prop("brosse", b[0], 13.0, 0.0, n, Models.paintable("brosse", b[2], 1, Color("1c9ab8"))).rotation = b[1]

func _paste(p: Vector3, yaw: float) -> void:
	_shade(p, Vector2(10, 23), yaw)
	_prop("dentifrice", p, 16.0, yaw + PI)

func _jar(p: Vector3, c: Color) -> void:
	_shade(p, Vector2(13, 13))
	_prop("creme", p, 8.6, 0.0, null, Models.paintable("creme", c, 1, Color("e88fae")))

func _paper(p: Vector3) -> void:
	_shade(p, Vector2(17, 17))
	_prop("papier", p, 11.6, p.x)

## Bulles de savon qui montent doucement.
func _bubbles() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var s := SphereMesh.new()
	s.radial_segments = 18
	s.rings = 9
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = s
	mm.instance_count = 34
	for i in 34:
		var tub := i < 24
		var p := Vector3(r.randf_range(-100, -8) if tub else r.randf_range(0, 90), 0, r.randf_range(-62, 22) if tub else r.randf_range(-50, 40))
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * r.randf_range(0.8, 2.6)), p))
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf_range(0.5, 1.0), r.randf(), 0))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.custom_aabb = AABB(Vector3(-110, -2, -70), Vector3(210, 30, 120))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.material_override = shader("""
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
varying float life;
void vertex(){
	life = fract(TIME * 0.055 * INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.x);
	float s = length(MODEL_MATRIX[0].xyz);
	VERTEX.y += (life * 17.0 - 1.0) / s;
	VERTEX.x += sin(TIME * 0.9 + INSTANCE_CUSTOM.z * 6.28) * 0.7 / s;
}
void fragment(){
	float f = 1.0 - abs(dot(NORMAL, VIEW));
	vec3 c = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + NORMAL.y * 4.0 + NORMAL.x * 2.0);
	float spot = smoothstep(0.90, 0.95, dot(NORMAL, normalize(vec3(-0.45, 0.55, 0.75))));
	ALBEDO = mix(mix(vec3(1.0), c, 0.45), vec3(1.0), spot);
	ALPHA = clamp(pow(f, 2.2) * 0.75 + spot * 0.9 + 0.05, 0.0, 1.0) * smoothstep(0.0, 0.08, life) * smoothstep(1.0, 0.92, life);
}
""")
	add_child(n)
