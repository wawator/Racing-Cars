class_name Bedroom
extends Scenery
## Chambre d'enfant la nuit : tapis étoilé, petit train, château de cubes, ours et veilleuse.
## Images Higgsfield préparées par tools/cartes.py.

var _train: Array[Node3D] = []
var _signals: Array = []       # [lampe gauche, lampe droite, passage à niveau]
var _top: Node3D
var _t := 0.0

func zoom() -> float:
	return 1.0

func sky() -> Color:
	return Color("1b2148")

func mood() -> Array:
	return [Color("b9c4ff"), 0.62, Color("989fe6"), 1.12]

func _map_name() -> String:
	return "chambre"

func build() -> void:
	_floor()
	_horizon("chambre", Color("2b2c52"))
	for r in Track.MAPS.chambre.ramps:
		_wedge(r, _mat(Color("efe3c4"), 0.9), "livre")
	_railway()
	_castle(350)
	_teddy(Vector3(61, 0, 13), -0.35, 1.0)
	_nightlight(Vector3(-58, 0, 12))
	_spinning_top(Vector3(-38, 0, 24.5))
	_slipper(Vector3(-76, 0, 14), 0.5)
	_slipper(Vector3(-68, 0, 23.5), 0.9)
	_books(Vector3(28, 0, -29), 0.3, 5)
	_cubes(Vector3(24, 0, -6), ["A", "B", "C"])
	_cubes(Vector3(14, 0, 27), ["1", "2", "3"])
	_cubes(Vector3(34, 0, 27.5), ["V", "R", "O"])
	_crayon(Vector3(40, 0.7, -14), 0.5, Color("e5372f"))
	_crayon(Vector3(17, 0.7, -38), -0.7, Color("43a94a"))
	_crayon(Vector3(-8, 0.7, 26.5), 1.45, Color("ffc21f"))
	for m in [[Vector3(42, 0, -26), "2f7fe0"], [Vector3(38, 0, -21.5), "e5372f"], [Vector3(16, 0, -18), "43a94a"], [Vector3(-52, 0, -44), "f58220"], [Vector3(-14, 0, -44), "8a4fd0"], [Vector3(-14, 0, 2), "2f7fe0"], [Vector3(-17, 0, -3), "ffc21f"]]:
		_marble(m[0], 1.7, Color(m[1]))
	# tout autour
	_books(Vector3(103, 0, -30), -0.2, 6)
	_books(Vector3(-30, 0, -74), 0.1, 4)
	_teddy(Vector3(24, 0, -76), 0.1, 1.15)
	_cubes(Vector3(-84, 0, -52), ["D", "O", "D"])
	_cubes(Vector3(104, 0, 20), ["Z", "Z", "Z"])
	_crayon(Vector3(-20, 0.7, 57), 1.6, Color("2f7fe0"))
	_crayon(Vector3(30, 0.7, 58), 1.35, Color("f58220"))
	_slipper(Vector3(68, 0, 60), 2.2)
	_marble(Vector3(-48, 0, 56), 2.2, Color("e5372f"))
	_garland()

func _process(dt: float) -> void:
	super(dt)
	_t += dt
	var time: float = main.race_time
	for k in _train.size():
		var at: Array = main.track.rail(time * Track.TRAIN_SPEED - k * 3.7)
		_train[k].position = Vector3(at[0].x, 0.12, at[0].y)
		_train[k].rotation.y = at[1]
	for s in _signals:
		var near := false
		for n in _train:
			near = near or Vector2(n.position.x, n.position.z).distance_to(s[2]) < 15.0
		var on := fmod(_t, 0.8) < 0.4
		s[0].visible = near and on
		s[1].visible = near and not on
	_top.rotation = Vector3(0.12 * sin(_t * 1.7), _t * 6.0, 0.12 * cos(_t * 1.7))

# ---------------------------------------------------------------- pièce

func _floor() -> void:
	var p := PlaneMesh.new()
	p.size = Vector2(620, 620)
	_add(p, shader("""
render_mode diffuse_lambert;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 w;
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){ ALBEDO = texture(tex, w.xz / 48.0).rgb * 0.85; ROUGHNESS = 0.6; }
""", {"tex": tex("parquet")}), Vector3(0, -0.5, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := PlaneMesh.new()
	c.size = Vector2(232, 156)
	_add(c, shader("""
render_mode diffuse_lambert;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 w;
varying vec2 l;
void vertex(){ l = VERTEX.xz; w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 q = abs(l) - vec2(116.0, 78.0) + 16.0;
	float d = 16.0 - length(max(q, 0.0)) - min(max(q.x, q.y), 0.0);
	if (d < 0.0 || (d < 1.8 && fract((abs(l.x) > 114.0 ? l.y : l.x) * 0.9) < 0.35)) discard;
	vec3 a = texture(tex, w.xz / 34.0).rgb;
	// une rosace plus claire casse la répétition
	a = mix(a, texture(tex, w.zx / 91.0).rgb, 0.25);
	a = mix(a, vec3(0.62, 0.70, 0.90), (1.0 - smoothstep(1.7, 1.9, d)) + smoothstep(4.0, 4.3, d) * (1.0 - smoothstep(6.0, 6.3, d)) * 0.8);
	ALBEDO = a * 1.15;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
""", {"tex": tex("moquette")}), Vector3(-2, 0, -7)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Halos de lumière posés au sol : [position, taille, couleur].
func _glows(l: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _quad(Vector2.ONE)
	mm.instance_count = l.size()
	for i in l.size():
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, -PI / 2).scaled_local(Vector3.ONE * l[i][1]), l[i][0]))
		mm.set_instance_color(i, l[i][2])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.material_override = shader("""
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
void fragment(){
	float d = 1.0 - clamp(length(UV * 2.0 - 1.0), 0.0, 1.0);
	ALBEDO = COLOR.rgb * d * d;
}
""")
	add_child(n)

## Guirlande lumineuse le long du bord extérieur.
func _garland() -> void:
	var t := Track.new("chambre")
	var bulbs: Array[Transform3D] = []
	var glows := []
	var wire := SurfaceTool.new()
	wire.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev := Vector3.INF
	for i in range(0, t.size(), 3):
		var d := Track.WALL + 2.0 + sin(i * 0.11) * 0.5
		var p := t.pts[i] + t.normal(i) * d
		var q := Vector3(p.x, 0.1, p.y)
		var c: Vector2 = t.info.train
		if absf(p.x - c.x) < 26.0 and absf(p.y - c.y) < 10.0:
			prev = Vector3.INF
			continue
		if prev != Vector3.INF:
			wire.append_from(_box(Vector3(0.12, 0.12, prev.distance_to(q))), 0, Transform3D(Basis(Vector3.UP, atan2(q.x - prev.x, q.z - prev.z)), (prev + q) / 2))
		prev = q
		if i % 9 == 0:
			bulbs.append(Transform3D(Basis.from_scale(Vector3(0.5, 0.62, 0.5)), q + Vector3(0, 0.35, 0)))
			glows.append([q + Vector3(0, 0.02, 0), 6.5, Color(1.0, 0.62, 0.24) * 0.42])
	_add(wire.commit(), _mat(Color("1f3a2a"), 0.8), Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := _mat(Color("ffd98a"), 0.3)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	t._multi(Models.ball(), bulbs, [], m)
	var n: Node3D = t.get_child(0)
	t.remove_child(n)
	add_child(n)
	t.free()
	glows.append([Vector3(-58, 0.03, 12), 62.0, Color(0.45, 0.55, 1.0) * 0.42])
	glows.append([Vector3(-58, 0.04, 12), 26.0, Color(1.0, 0.8, 0.45) * 0.55])
	glows.append([Vector3(72, 0.03, -78), 95.0, Color(1.0, 0.66, 0.30) * 0.42])
	_glows(glows)

# ---------------------------------------------------------------- petit train

func _railway() -> void:
	var t := Track.new("chambre")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var total := 4.0 * Track.RAIL + TAU * Track.BEND
	var n := 150
	for i in n:
		var v := []
		for k in 2:
			var s: float = total * (i + k) / n
			var r := t.rail(s)
			var side := Vector2(cos(r[1]), -sin(r[1])) * 1.35
			for e: float in [-1.0, 1.0]:
				v.append([Vector3(r[0].x + side.x * e, 0.115, r[0].y + side.y * e), Vector2(e, s)])
		for j: int in [0, 1, 2, 2, 1, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(v[j][1])
			st.add_vertex(v[j][0])
	_add(st.commit(), shader("""
render_mode diffuse_lambert, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
void fragment(){
	vec3 c = texture(tex, UV.yx * vec2(0.12, 0.3)).rgb * vec3(1.02, 0.92, 0.78);
	float g = smoothstep(0.13, 0.09, abs(abs(UV.x) - 0.55));
	float joint = smoothstep(0.05, 0.02, abs(fract(UV.y / 7.26) - 0.5) * 7.26);
	c *= 1.0 - 0.62 * max(g, joint) - 0.25 * smoothstep(0.86, 1.0, abs(UV.x));
	ALBEDO = c;
	ROUGHNESS = 0.7;
}
""", {"tex": tex("hetre")}), Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# feux rouges avant chaque passage à niveau
	for g: Vector2 in t.info.gaps:
		var i := t.nearest(g, 720, 60)
		for s: float in [-1.0, 1.0]:
			for w: int in [-9, 9]:
				var e := t._edge(i + w, s, 0.0).origin
				var p := _group(Vector3(e.x, 0, e.z), t._edge(i + w, s, 0).basis.get_euler().y + PI)
				var white := _mat(Color("f4f4f0"), 0.4)
				_add(Models.cyl(), white, Vector3(0, 1.9, 0), Vector3.ZERO, Vector3(0.3, 3.8, 0.3), p)
				_add(Models.cyl(), _mat(Color("e5372f"), 0.4), Vector3(0, 1.6, 0), Vector3.ZERO, Vector3(0.33, 0.6, 0.33), p)
				for a: float in [0.7, -0.7]:
					_add(_box(Vector3(2.0, 0.34, 0.12)), white, Vector3(0, 4.4, 0), Vector3(0, 0, a), Vector3.ONE, p)
				_add(Models.rounded(), _mat(Color("1b1c22"), 0.5), Vector3(0, 3.3, 0), Vector3.ZERO, Vector3(1.6, 0.75, 0.35), p)
				var l := []
				for x: float in [-0.4, 0.4]:
					l.append(_add(Models.ball(), Models.mat(Color("ff2a1c"), 0.2, 2.0), Vector3(x, 3.3, 0), Vector3.ZERO, Vector3(0.55, 0.55, 0.6), p))
				_signals.append([l[0], l[1], g])
	t.free()
	_train = [_engine(), _wagon(Color("ffc21f"), Color("e5372f")), _wagon(Color("43a94a"), Color("2f7fe0"))]

func _wheels(n: Node3D, c: Color) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_add(Models.cyl(), _mat(c, 0.4), Vector3(x * 0.95, 0.45, z), Vector3(0, 0, PI / 2), Vector3(0.95, 0.24, 0.95), n)
			_add(Models.cyl(), _mat(Color("f4e3b8"), 0.5), Vector3(x * 1.05, 0.45, z), Vector3(0, 0, PI / 2), Vector3(0.45, 0.14, 0.45), n)

func _engine() -> Node3D:
	var n := _group(Vector3.ZERO)
	var red := _mat(Color("e5372f"), 0.3)
	var blue := _mat(Color("2f6fd0"), 0.3)
	var gold := _mat(Color("ffc21f"), 0.3)
	_wheels(n, Color("e5372f"))
	_add(Models.rounded(), _mat(Color("2a2c36"), 0.5), Vector3(0, 0.72, 0), Vector3.ZERO, Vector3(1.7, 0.5, 3.4), n)
	_add(Models.cyl(), Models.mat(Color("37a34a"), 0.25), Vector3(0, 1.55, 0.55), Vector3(PI / 2, 0, 0), Vector3(1.6, 2.2, 1.6), n)
	_add(Models.cyl(), gold, Vector3(0, 1.55, 1.68), Vector3(PI / 2, 0, 0), Vector3(1.3, 0.16, 1.3), n)
	_add(Models.rounded(), blue, Vector3(0, 1.95, -1.05), Vector3.ZERO, Vector3(1.9, 2.1, 1.4), n)
	_add(Models.rounded(), red, Vector3(0, 3.1, -1.05), Vector3.ZERO, Vector3(2.3, 0.35, 1.9), n)
	_add(lathe([Vector2(0.24, 0), Vector2(0.24, 0.7), Vector2(0.46, 1.05), Vector2(0.4, 1.1), Vector2(0, 1.0)], 16), red, Vector3(0, 2.25, 1.1), Vector3.ZERO, Vector3.ONE, n)
	_add(Models.ball(), gold, Vector3(0, 2.35, 0.2), Vector3.ZERO, Vector3.ONE * 0.6, n)
	_add(Models.ball(), Models.mat(Color("fff0b8"), 0.2, 1.6), Vector3(0, 1.75, 1.82), Vector3.ZERO, Vector3(0.6, 0.6, 0.35), n)
	return n

func _wagon(c: Color, roof: Color) -> Node3D:
	var n := _group(Vector3.ZERO)
	_wheels(n, roof)
	_add(Models.rounded(), _mat(c, 0.35), Vector3(0, 1.55, 0), Vector3.ZERO, Vector3(1.9, 1.8, 3.2), n)
	_add(Models.rounded(), _mat(roof, 0.35), Vector3(0, 2.6, 0), Vector3.ZERO, Vector3(2.2, 0.4, 3.5), n)
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.8, 0.8]:
			_add(Models.rounded(), Models.mat(Color("ffe29a"), 0.3, 0.9), Vector3(x * 0.93, 1.8, z), Vector3.ZERO, Vector3(0.12, 0.7, 0.9), n)
	Models.bar(n, _mat(Color("2a2c36"), 0.5), Vector3(0, 0.7, 1.5), Vector3(0, 0.7, 2.2), 0.12)
	return n

# ---------------------------------------------------------------- jouets

## Château de cubes à cheval sur la piste.
func _castle(i: int) -> void:
	var t := Track.new("chambre")
	var p := t.pts[i]
	var yaw := atan2(t.tan[i].x, t.tan[i].y)
	t.free()
	var n := _placed(Vector3(p.x, 0, p.y), yaw)
	var mats := {}
	for c in ["e5372f", "ffc21f", "2f7fe0", "43a94a", "f58220"]:
		mats[c] = ghost(p, Color(c).lightened(0.06), "hetre", Vector2(1.5, 1.0), Color(c).darkened(0.3))
		mats[c].set_shader_parameter("c", Color(c) * 1.35)
	var b := func(at: Vector3, s: Vector3, c: String): _add(_box(s), mats[c], at, Vector3.ZERO, Vector3.ONE, n)
	for x: float in [-1.0, 1.0]:
		var l := x < 0
		for z: float in [-3.0, 3.0]:
			b.call(Vector3(x * 8.1, 1.5, z), Vector3(3, 3, 3), "ffc21f" if l == (z > 0) else "2f7fe0")
			b.call(Vector3(x * 8.1, 4.5, z), Vector3(3, 3, 3), "e5372f" if l == (z > 0) else "43a94a")
			_add(lathe([Vector2(2.2, 0), Vector2(0, 3.2)], 4), mats["e5372f" if l else "2f7fe0"], Vector3(x * 8.1, 9.4, z), Vector3(0, PI / 4, 0), Vector3.ONE, n)
		b.call(Vector3(x * 8.1, 3.0, 0), Vector3(3, 6, 3), "f58220")
		_shade(Vector3(p.x, 0, p.y) + Vector3(x * 8.1, 0, 0).rotated(Vector3.UP, yaw), Vector2(7, 14), yaw)
	b.call(Vector3(0, 7.7, 3.0), Vector3(19.4, 3.4, 3.2), "43a94a")
	b.call(Vector3(0, 7.7, -3.0), Vector3(19.4, 3.4, 3.2), "f58220")
	b.call(Vector3(0, 8.6, 0), Vector3(12, 1.4, 2.8), "ffc21f")
	for x: float in [-3.6, 0.0, 3.6]:
		for z: float in [-3.0, 3.0]:
			b.call(Vector3(x, 10.2, z), Vector3(1.9, 1.6, 1.9), ["e5372f", "ffc21f", "2f7fe0"][int(x / 3.6) + 1])

func _fur(tint := Color.WHITE) -> StandardMaterial3D:
	var m := skin("peluche", 1.0, Vector3.ONE, tint)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.75
	m.metallic_specular = 0.0
	return m

func _teddy(p: Vector3, yaw: float, s: float) -> void:
	_shade(p, Vector2(19, 19) * s)
	var n := _group(p, yaw)
	n.scale = Vector3.ONE * s
	var f := _fur(Color(1.0, 0.86, 0.72))
	var light := _fur(Color(1.35, 1.25, 1.1))
	var dark := _mat(Color("2a1a14"), 0.2)
	_add(Models.ball(), f, Vector3(0, 4.4, 0), Vector3.ZERO, Vector3(8.6, 9.0, 7.6), n)
	_add(Models.ball(), light, Vector3(0, 4.3, 1.4), Vector3.ZERO, Vector3(5.8, 6.2, 5.6), n)
	_add(Models.ball(), f, Vector3(0, 10.4, 0.5), Vector3.ZERO, Vector3(7.4, 6.8, 6.8), n)
	_add(Models.ball(), light, Vector3(0, 9.5, 3.3), Vector3.ZERO, Vector3(3.4, 2.7, 2.8), n)
	_add(Models.ball(), dark, Vector3(0, 10.2, 4.6), Vector3.ZERO, Vector3(1.2, 0.8, 0.7), n)
	for x: float in [-1.0, 1.0]:
		_add(Models.ball(), f, Vector3(x * 2.9, 13.2, 0.1), Vector3.ZERO, Vector3(2.9, 2.9, 1.6), n)
		_add(Models.ball(), light, Vector3(x * 2.9, 13.2, 0.55), Vector3.ZERO, Vector3(1.8, 1.8, 1.0), n)
		_add(Models.ball(), dark, Vector3(x * 1.45, 11.1, 3.45), Vector3.ZERO, Vector3(0.75, 0.9, 0.5), n)
		_add(Models.ball(), _mat(Color.WHITE, 0.1), Vector3(x * 1.35, 11.35, 3.72), Vector3.ZERO, Vector3.ONE * 0.24, n)
		_add(Models.ball(), f, Vector3(x * 4.4, 5.6, 1.4), Vector3(-0.5, 0, x * 0.75), Vector3(2.7, 6.2, 2.9), n)
		_add(Models.ball(), f, Vector3(x * 3.2, 1.7, 4.0), Vector3(0, x * 0.35, 0), Vector3(3.5, 3.4, 7.2), n)
		_add(Models.ball(), light, Vector3(x * 4.3, 1.9, 7.1), Vector3(0, x * 0.35, 0), Vector3(2.7, 2.9, 1.2), n)
		# nœud papillon
		_add(Models.ball(), _mat(Color("e5372f"), 0.7), Vector3(x * 1.3, 7.6, 3.3), Vector3(0, 0, x * 0.3), Vector3(2.5, 1.6, 1.0), n)
	_add(Models.ball(), _mat(Color("b8221c"), 0.7), Vector3(0, 7.6, 3.6), Vector3.ZERO, Vector3.ONE * 1.0, n)

func _nightlight(p: Vector3) -> void:
	_shade(p, Vector2(13, 13))
	_add(lathe([Vector2(4.0, 0), Vector2(4.3, 0.4), Vector2(3.9, 2.4), Vector2(3.6, 2.8)], 36), _mat(Color("f4f2ec"), 0.35), p)
	_add(lathe([Vector2(3.6, 0), Vector2(3.55, 0.7), Vector2(3.1, 1.9), Vector2(2.2, 2.9), Vector2(1.1, 3.45), Vector2(0, 3.6)], 36), shader("""
render_mode unshaded;
void fragment(){
	vec2 g = vec2(UV.x * 11.0, UV.y * 5.0);
	g.x += 0.5 * mod(floor(g.y), 2.0);
	vec2 q = fract(g) - 0.5;
	q.x *= max(UV.y, 0.25) * 1.3;
	float a = atan(q.y, q.x);
	float star = smoothstep(0.03, 0.0, length(q) - 0.17 - 0.07 * cos(a * 5.0 + 1.5));
	vec3 c = mix(vec3(0.05, 0.12, 0.42), vec3(0.16, 0.30, 0.78), UV.y);
	ALBEDO = mix(c, vec3(1.0, 0.92, 0.62), star * (0.85 + 0.15 * sin(TIME * 2.0 + floor(g.x) * 1.7)));
}
"""), p + Vector3(0, 2.7, 0))

func _spinning_top(p: Vector3) -> void:
	_shade(p, Vector2(11, 11))
	_top = _group(p)
	var body := lathe([Vector2(0, 0), Vector2(0.3, 0.3), Vector2(1.0, 1.6), Vector2(3.6, 3.2), Vector2(3.9, 3.8), Vector2(3.4, 4.4), Vector2(1.2, 5.4), Vector2(0.45, 5.7), Vector2(0.4, 7.6), Vector2(0.7, 7.9), Vector2(0.5, 8.4), Vector2(0, 8.5)], 36)
	_add(body, shader("""
render_mode diffuse_lambert;
varying vec3 v;
void vertex(){ v = VERTEX; }
void fragment(){
	float k = floor(v.y * 1.6), a = step(0.5, fract(UV.x * 6.0));
	vec3 c = mod(k, 3.0) < 0.5 ? vec3(0.80, 0.04, 0.03) : (mod(k, 3.0) < 1.5 ? vec3(0.95, 0.55, 0.02) : vec3(0.05, 0.38, 0.40));
	ALBEDO = mix(c, vec3(0.92, 0.85, 0.65), a * step(3.3, v.y) * step(v.y, 4.3) * 0.8);
	ROUGHNESS = 0.2;
}
"""), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, _top)

func _slipper(p: Vector3, yaw: float) -> void:
	_shade(p, Vector2(10, 17), yaw)
	var n := _group(p, yaw)
	var f := _fur(Color(1.25, 1.12, 1.0))
	_add(Models.rounded(), _mat(Color("8a5a48"), 0.9), Vector3(0, 0.45, 0), Vector3.ZERO, Vector3(5.8, 0.9, 13.0), n)
	_add(Models.rounded(), f, Vector3(0, 1.0, 0), Vector3.ZERO, Vector3(5.5, 0.8, 12.6), n)
	_add(Models.ball(), f, Vector3(0, 1.5, 3.0), Vector3.ZERO, Vector3(6.8, 5.6, 8.4), n)
	_add(Models.ball(), _mat(Color("3a241c"), 1.0), Vector3(0, 1.7, -0.7), Vector3.ZERO, Vector3(4.6, 3.4, 2.4), n)
	for x: float in [-1.0, 1.0]:
		_add(Models.ball(), f, Vector3(x * 1.8, 4.3, 2.6), Vector3.ZERO, Vector3(2.0, 2.0, 1.3), n)
		_add(Models.ball(), _mat(Color("1b1512"), 0.2), Vector3(x * 1.1, 3.5, 5.6), Vector3.ZERO, Vector3.ONE * 0.5, n)
	_add(Models.ball(), _mat(Color("f06fa8"), 0.5), Vector3(0, 2.9, 6.9), Vector3.ZERO, Vector3(0.9, 0.7, 0.6), n)

func _books(p: Vector3, yaw: float, count: int) -> void:
	_shade(p, Vector2(20, 24), yaw)
	var n := _group(p, yaw)
	var cols := [Color("d8433a"), Color("2f7fe0"), Color("f2b01e"), Color("3f9e57"), Color("7b4fc4"), Color("e8762c")]
	var y := 0.0
	for i in count:
		var last := i == count - 1
		var h := 1.5 + 0.35 * sin(i * 2.3)
		var s := Vector3(12.0 - i * 0.35, h, 15.5 - i * 0.5)
		var g := Node3D.new()
		g.position = Vector3(sin(i * 1.9) * 0.6, y, cos(i * 2.7) * 0.6)
		g.rotation.y = sin(i * 4.1) * 0.22
		n.add_child(g)
		var c := _mat(Color("1f9aa8") if last else cols[(i + int(absf(p.x))) % 6], 0.6)
		_add(_box(Vector3(s.x - 0.6, h - 0.3, s.z - 0.6)), _mat(Color("efe6cd"), 1.0), Vector3(0.15, h / 2, 0), Vector3.ZERO, Vector3.ONE, g)
		for e: float in [0.08, h - 0.08]:
			_add(_box(Vector3(s.x, 0.17, s.z)), c, Vector3(0, e, 0), Vector3.ZERO, Vector3.ONE, g)
		_add(_box(Vector3(0.3, h, s.z)), c, Vector3(-s.x / 2, h / 2, 0), Vector3.ZERO, Vector3.ONE, g)
		y += h
		if last:
			_add(_quad(Vector2(s.x, s.z)), skin("livre", 0.6), Vector3(0, h + 0.02, 0), FLAT, Vector3.ONE, g).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _cubes(p: Vector3, letters: Array) -> void:
	_shade(p, Vector2(16, 11))
	var n := _group(p, 0.12)
	var cols := [Color("e5372f"), Color("2f7fe0"), Color("ffc21f"), Color("43a94a")]
	for i in letters.size():
		var c: Color = cols[(i + int(absf(p.x + p.z))) % 4]
		var g := Node3D.new()
		g.position = [Vector3(-2.7, 2.1, 0.3), Vector3(2.6, 2.1, -0.4), Vector3(0.1, 6.3, 0)][i]
		g.rotation.y = [0.2, -0.25, 0.1][i]
		n.add_child(g)
		var wood := skin("hetre", 0.7, Vector3(1.2, 1.2, 1), Color("f3d3a4"))
		_add(_box(Vector3.ONE * 4.2), wood, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, g)
		for r: Vector3 in [Vector3.ZERO, Vector3(0, PI / 2, 0), Vector3(0, -PI / 2, 0), Vector3(0, PI, 0), Vector3(-PI / 2, 0, 0)]:
			var b := Basis.from_euler(r)
			_add(_box(Vector3(3.5, 3.5, 0.1)), _mat(c, 0.5), b * Vector3(0, 0, 2.08), r, Vector3.ONE, g)
			var l := Label3D.new()
			l.text = letters[i]
			l.font_size = 160
			l.pixel_size = 0.019
			l.outline_size = 0
			l.modulate = Color("fff6e0") * Color(0.75, 0.75, 0.88)
			l.shaded = false
			l.transform = Transform3D(b, b * Vector3(0, 0, 2.15))
			g.add_child(l)

func _crayon(p: Vector3, yaw: float, c: Color) -> void:
	_shade(p, Vector2(4, 24), yaw)
	var n := _group(p, yaw)
	var along := Vector3(PI / 2, 0, 0)
	_add(lathe([Vector2(0, -9), Vector2(0.8, -8.9), Vector2(0.8, 6)], 6), _mat(c, 0.4), Vector3.ZERO, along, Vector3.ONE, n)
	_add(lathe([Vector2(0.8, 6), Vector2(0.25, 8.2)], 6), _mat(Color("e9c79a"), 0.9), Vector3.ZERO, along, Vector3.ONE, n)
	_add(lathe([Vector2(0.27, 8.15), Vector2(0, 9.1)], 6), _mat(c, 0.4), Vector3.ZERO, along, Vector3.ONE, n)

func _marble(p: Vector3, r: float, c: Color) -> void:
	_shade(p, Vector2.ONE * r * 3.0)
	_add(Models.ball(), shader("""
render_mode diffuse_lambert;
uniform vec4 c : source_color;
varying vec3 v;
void vertex(){ v = VERTEX * 2.0; }
void fragment(){
	float s = sin(atan(v.x, v.z) * 2.0 + v.y * 5.0);
	float f = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 2.0);
	vec3 a = mix(c.rgb * 0.35, c.rgb * 1.2, smoothstep(0.1, 0.5, s));
	a = mix(a, vec3(0.95), smoothstep(0.75, 0.9, s) * 0.8);
	ALBEDO = a;
	EMISSION = c.rgb * f * 0.35 + smoothstep(0.93, 0.97, dot(NORMAL, normalize(vec3(-0.4, 0.6, 0.7)))) * 0.8;
	ROUGHNESS = 0.05;
}
""", {"c": c}), p + Vector3(0, r, 0), Vector3(0.4, p.x, 0.3), Vector3.ONE * r * 2.0)
