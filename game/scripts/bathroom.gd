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
	_bottle(Vector3(5, 0, -26), 3.3, 11.0, Color("1fb7a6"), Color("0f7f86"), "SHAMPOING")
	_bottle(Vector3(4.6, 0, -15), 2.9, 9.0, Color("f06fa8"), Color.WHITE, "BAIN MOUSSANT")
	_soap(Vector3(34, 0, 28), 0.25, Color("f79ab8"))
	_soap(Vector3(5, 0, 3), 1.2, Color("8fd3f0"))
	_towels(Vector3(66, 0, -6))
	_sponge(Vector3(67, 0, 16), 0.3)
	_cup(Vector3(66, 0, -31))
	_paste(Vector3(33.5, 0, -20), 0.05)
	_jar(Vector3(34, 0, -40), Color("f4efe6"), Color("c9a24b"))
	_jar(Vector3(33, 0, -1), Color("bfe6dd"), Color("f7f9fb"))
	_paper(Vector3(102, 0, -8))
	_paper(Vector3(103, 0, 14))
	_bottle(Vector3(101, 0, -34), 3.4, 12.0, Color("ffc928"), Color("e5372f"), "GEL DOUCHE")
	_sponge(Vector3(58, 0, 58), -0.2)
	_soap(Vector3(12, 0, 58), -0.3, Color("c9a3f0"))
	_towels(Vector3(-24, 0, 60))
	_bottle(Vector3(-62, 0, 42), 3.0, 10.0, Color("2f86e0"), Color.WHITE, "SHAMPOING")
	_paper(Vector3(-82, 0, 44))
	_bottle(Vector3(32, 0, -66), 3.4, 12.0, Color("8a4fd0"), Color("ffd35a"), "GEL DOUCHE")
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
	# robinet, au bord extérieur
	var steel := _mat(Color("dfe7ec"), 0.12, 0.35)
	var tap := _group(Vector3(-55, 0.6, e.y + 5.0), PI)
	_shade(Vector3(-55, 0, e.y + 5.0), Vector2(18, 9))
	_add(lathe([Vector2(1.9, 0), Vector2(1.7, 0.6), Vector2(1.1, 1.0), Vector2(1.0, 6.0), Vector2(0, 6.4)], 24), steel, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, tap)
	Models.bar(tap, steel, Vector3(0, 5.6, 0), Vector3(0, 7.0, 4.4), 0.85)
	Models.bar(tap, steel, Vector3(0, 7.1, 4.2), Vector3(0, 5.2, 6.4), 0.75)
	for x: float in [-5.2, 5.2]:
		_add(lathe([Vector2(1.5, 0), Vector2(1.3, 0.5), Vector2(0.7, 1.0), Vector2(0.7, 2.4), Vector2(0, 2.6)], 20), steel, Vector3(x, 0, 0), Vector3.ZERO, Vector3.ONE, tap)
		for r: float in [0.4, 0.4 + PI / 2]:
			_add(Models.rounded(), steel, Vector3(x, 2.7, 0), Vector3(0, r, 0), Vector3(3.8, 0.7, 0.8), tap)
		_add(Models.cyl(), _mat(Color("e5372f") if x > 0 else Color("2f7fe0"), 0.3), Vector3(x, 3.1, 0), Vector3.ZERO, Vector3(1.0, 0.2, 1.0), tap)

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
	var y := _mat(Color("ffc81a"), 0.22)
	var o := _mat(Color("ff7a1c"), 0.3)
	_add(Models.ball(), y, Vector3(0, 1.9, -0.3), Vector3.ZERO, Vector3(8.6, 6.8, 11.5), n)
	_add(Models.ball(), y, Vector3(0, 4.1, -5.1), Vector3(0.7, 0, 0), Vector3(3.6, 1.8, 4.4), n)
	_add(Models.ball(), y, Vector3(0, 7.2, 2.7), Vector3.ZERO, Vector3(6.4, 6.0, 6.2), n)
	for x: float in [-1.0, 1.0]:
		_add(Models.ball(), _mat(Color("f7b80e"), 0.25), Vector3(x * 4.0, 2.7, -0.9), Vector3(0.25, x * -0.12, 0), Vector3(1.5, 3.6, 6.4), n)
		_add(Models.ball(), _mat(Color.WHITE, 0.15), Vector3(x * 1.6, 8.1, 5.05), Vector3(0, x * 0.4, 0), Vector3(1.6, 1.9, 0.9), n)
		_add(Models.ball(), _mat(Color("15161b"), 0.08), Vector3(x * 1.65, 8.1, 5.4), Vector3(0, x * 0.4, 0), Vector3(0.95, 1.25, 0.6), n)
		_add(Models.ball(), _mat(Color.WHITE, 0.1), Vector3(x * 1.45, 8.45, 5.68), Vector3.ZERO, Vector3.ONE * 0.36, n)
	_add(Models.ball(), o, Vector3(0, 6.9, 6.2), Vector3(-0.12, 0, 0), Vector3(3.3, 0.95, 3.0), n)
	_add(Models.ball(), o, Vector3(0, 6.4, 5.9), Vector3(0.14, 0, 0), Vector3(2.5, 0.7, 2.3), n)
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
	var red := _mat(Color("e5372f"), 0.3)
	var white := _mat(Color("f7f9fb"), 0.3)
	_add(Models.ball(), red, Vector3(0, 1.0, 0), Vector3.ZERO, Vector3(6.4, 4.0, 12.5), n)
	_add(Models.ball(), white, Vector3(0, 1.75, 0), Vector3.ZERO, Vector3(6.7, 1.7, 12.8), n)
	_add(Models.rounded(), _mat(Color("ffc21f"), 0.35), Vector3(0, 3.6, -1.0), Vector3.ZERO, Vector3(3.6, 2.8, 4.4), n)
	_add(Models.cyl(), red, Vector3(0, 6.0, -1.6), Vector3.ZERO, Vector3(1.8, 2.8, 1.8), n)
	_add(Models.cyl(), white, Vector3(0, 6.6, -1.6), Vector3.ZERO, Vector3(1.86, 0.7, 1.86), n)
	for x: float in [-1.0, 1.0]:
		_add(Models.cyl(), _mat(Color("2f7fe0"), 0.2), Vector3(x * 1.75, 3.8, -0.9), Vector3(0, 0, PI / 2), Vector3(1.3, 0.3, 1.3), n)
	_floating.append([n, p, 1.0])

func _bottle(p: Vector3, r: float, h: float, c: Color, cap: Color, name: String) -> void:
	_shade(p, Vector2.ONE * r * 3.2)
	var n := _group(p, 0.0)
	_add(lathe([Vector2(0, 0), Vector2(0.9, 0), Vector2(1.0, 0.12), Vector2(1.0, h / r * 0.72), Vector2(0.92, h / r * 0.82), Vector2(0.62, h / r * 0.9), Vector2(0.42, h / r * 0.93)], 32), _mat(c, 0.15), Vector3.ZERO, Vector3.ZERO, Vector3.ONE * r, n)
	_add(lathe([Vector2(0.5, 0), Vector2(0.52, 0.05), Vector2(0.5, 0.72), Vector2(0.44, 0.8), Vector2(0, 0.82)], 26), _mat(cap, 0.25), Vector3(0, h * 0.92, 0), Vector3.ZERO, Vector3.ONE * r, n)
	# étiquette ronde, avec des bulles
	_add(lathe([Vector2(1.012, 0), Vector2(1.012, h / r * 0.45)], 32), shader("""
render_mode diffuse_lambert;
uniform vec4 c : source_color;
void fragment(){
	vec2 p = vec2(fract(UV.x * 2.0) - 0.5, UV.y - 0.5) * vec2(2.4, 1.0);
	vec3 col = mix(c.rgb, vec3(1.0), 0.12);
	float d = length(p);
	col = mix(col, vec3(0.97), 1.0 - smoothstep(0.42, 0.44, d));
	for (int i = 0; i < 6; i++){
		float f = float(i);
		vec2 q = vec2(sin(f * 2.4) * 0.20, cos(f * 1.7) * 0.22 + 0.06);
		float r = 0.045 + 0.03 * fract(f * 0.37), e = length(p - q);
		col = mix(col, c.rgb * 1.1, smoothstep(r + 0.012, r, e) * 0.75);
		col = mix(col, vec3(1.0), smoothstep(r * 0.4, r * 0.25, length(p - q + r * 0.35)));
	}
	ALBEDO = col;
	ROUGHNESS = 0.3;
}
""", {"c": c}), Vector3(0, h * 0.17, 0), Vector3.ZERO, Vector3.ONE * r, n)
	var l := Label3D.new()
	l.text = name
	l.font_size = 96
	l.pixel_size = r * 1.35 / 96.0 / maxf(name.length() * 0.62, 5.0)
	l.modulate = c.darkened(0.55)
	l.outline_size = 0
	l.shaded = false
	l.position = Vector3(0, h * 0.17 + h * 0.07, r * 1.04)
	n.add_child(l)

func _soap(p: Vector3, yaw: float, c: Color) -> void:
	_shade(p, Vector2(15, 11), yaw)
	var n := _group(p, yaw)
	_add(Models.rounded(), _mat(c, 0.12), Vector3(0, 1.6, 0), Vector3.ZERO, Vector3(9.4, 3.2, 6.0), n)
	_add(Models.rounded(), _mat(c.lightened(0.25), 0.12), Vector3(0, 3.05, 0), Vector3.ZERO, Vector3(6.4, 0.55, 3.4), n)
	_add(Models.rounded(), _mat(c.darkened(0.06), 0.12), Vector3(0, 3.12, 0), Vector3.ZERO, Vector3(5.6, 0.55, 2.7), n)
	var b := _mat(Color(1, 1, 1, 0.75), 0.05)
	b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for k in 9:
		_add(Models.ball(), b, Vector3(sin(k * 2.1) * 4.7, 0.5 + 2.6 * (k % 3) / 2.0, cos(k * 1.7) * 2.7), Vector3.ZERO, Vector3.ONE * (0.6 + 0.5 * (k % 4) / 3.0), n)

func _towels(p: Vector3) -> void:
	_shade(p, Vector2(20, 20))
	var n := _group(p)
	var roll := lathe([Vector2(0, -6.6), Vector2(3.0, -6.6), Vector2(3.4, -6.2), Vector2(3.4, 6.2), Vector2(3.0, 6.6), Vector2(0, 6.6)], 28)
	for r: Array in [[Vector3(-3.5, 3.3, 0), Color("f3f1ea")], [Vector3(3.5, 3.3, 0), Color("ff9fbf")], [Vector3(0, 9.0, 0), Color("6fc3d6")]]:
		_add(roll, shader("""
render_mode diffuse_lambert;
uniform vec4 c : source_color;
varying vec3 v;
void vertex(){ v = VERTEX; }
void fragment(){
	float r = length(v.xz), a = atan(v.x, v.z) / 6.2832;
	float cap = step(6.4, abs(v.y));
	float spiral = smoothstep(0.35, 0.5, abs(fract(r * 1.3 - a) - 0.5));
	float loops = 0.9 + 0.1 * sin(v.y * 22.0) * sin(a * 190.0);
	float band = step(4.2, abs(v.y)) * step(abs(v.y), 5.0) * (1.0 - cap);
	ALBEDO = c.rgb * loops * mix(1.0, 0.6, cap * spiral) * mix(1.0, 0.82, band);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
""", {"c": r[1]}), r[0], Vector3(PI / 2, 0, 0), Vector3.ONE, n)

func _sponge(p: Vector3, yaw: float) -> void:
	_shade(p, Vector2(19, 14), yaw)
	var n := _group(p, yaw)
	var m := skin("eponge", 1.0)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.7
	_add(Models.rounded(), m, Vector3(0, 1.9, 0), Vector3.ZERO, Vector3(12.5, 3.8, 8.0), n)
	_add(Models.rounded(), _mat(Color("2fae6e"), 1.0), Vector3(0, 4.1, 0), Vector3.ZERO, Vector3(12.4, 0.9, 7.9), n)

## Gobelet rayé et deux grandes brosses à dents.
func _cup(p: Vector3) -> void:
	_shade(p, Vector2(12, 12))
	var n := _group(p)
	_add(lathe([Vector2(3.0, 0), Vector2(3.3, 0.3), Vector2(3.9, 7.6), Vector2(4.05, 7.7), Vector2(3.9, 7.8), Vector2(3.6, 7.6), Vector2(3.4, 5.0)], 36), shader("""
render_mode diffuse_lambert, cull_disabled;
void fragment(){
	float s = smoothstep(0.47, 0.5, abs(fract(UV.x * 9.0) - 0.5) + 0.22);
	ALBEDO = mix(vec3(0.95, 0.95, 0.93), vec3(0.10, 0.50, 0.62), s);
	ROUGHNESS = 0.15;
}
"""), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	var parts := Track.toothbrush()
	for b: Array in [[Vector3(1.4, 7.6, 0.4), Vector3(-PI / 2 + 0.1, 0.4, -0.35), Color("ff7fb0")], [Vector3(-1.3, 7.8, -0.4), Vector3(-PI / 2 - 0.12, 2.6, 0.3), Color("37c0a8")]]:
		_add(parts[0], _mat(b[2], 0.25), b[0], b[1], Vector3.ONE * 3.0, n)
		_add(parts[1], _mat(Color("f7f9fb"), 0.8), b[0], b[1], Vector3.ONE * 3.0, n)

func _paste(p: Vector3, yaw: float) -> void:
	_shade(p, Vector2(10, 23), yaw)
	var n := _group(p, yaw)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# du bouchon rond au bout plat
	var rings := [[-6.0, 1.5, 1.5], [-5.4, 2.3, 2.0], [-2.0, 2.7, 1.8], [3.0, 3.0, 1.1], [8.5, 3.2, 0.2]]
	for i in rings.size() - 1:
		for k in 24:
			for c: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]:
				var a: float = TAU * c[1] / 24.0
				var g: Array = rings[c[0]]
				st.set_uv(Vector2(c[1] / 24.0, c[0] / 4.0))
				st.add_vertex(Vector3(cos(a) * g[1], 2.0 + sin(a) * g[2] - (2.0 - g[2]) * 0.8, g[0]))
	st.index()
	st.generate_normals()
	_add(st.commit(), shader("""
render_mode diffuse_lambert, cull_disabled;
varying vec3 v;
void vertex(){ v = VERTEX; }
void fragment(){
	float w = sin(v.z * 0.7) * 0.7;
	vec3 c = vec3(0.94, 0.96, 0.98);
	c = mix(c, vec3(0.05, 0.42, 0.78), step(abs(v.x - w), 0.9));
	c = mix(c, vec3(0.88, 0.12, 0.12), step(abs(v.x - w - 1.25), 0.3));
	c = mix(c, vec3(0.75, 0.78, 0.82), step(7.6, v.z));
	ALBEDO = c;
	ROUGHNESS = 0.2;
}
"""), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, n)
	_add(lathe([Vector2(1.3, 0), Vector2(1.45, 0.1), Vector2(1.2, 2.4), Vector2(0, 2.5)], 14), _mat(Color("f7f9fb"), 0.3), Vector3(0, 1.62, -5.9), Vector3(-PI / 2, 0, 0), Vector3.ONE, n)

func _jar(p: Vector3, c: Color, lid: Color) -> void:
	_shade(p, Vector2(13, 13))
	_add(lathe([Vector2(3.6, 0), Vector2(3.9, 0.3), Vector2(3.9, 3.0), Vector2(3.6, 3.3)], 34), _mat(c, 0.12), p)
	_add(lathe([Vector2(4.0, 0), Vector2(4.05, 0.1), Vector2(4.05, 1.5), Vector2(3.8, 1.75), Vector2(0, 1.8)], 34), _mat(lid, 0.2), p + Vector3(0, 3.2, 0))

func _paper(p: Vector3) -> void:
	_shade(p, Vector2(17, 17))
	var card := _mat(Color("b98f5e"), 1.0)
	_add(lathe([Vector2(2.0, 0), Vector2(5.2, 0), Vector2(5.3, 0.15), Vector2(5.3, 9.6), Vector2(5.1, 9.8), Vector2(2.0, 9.8)], 40), skin("papier", 1.0, Vector3(6, 5, 1)), p)
	_add(lathe([Vector2(2.0, 9.9), Vector2(1.8, 9.9), Vector2(1.8, 1.0), Vector2(0, 1.0)], 24), card, p)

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
