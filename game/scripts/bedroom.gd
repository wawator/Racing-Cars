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
	_cubes(Vector3(24, 0, -6))
	_cubes(Vector3(14, 0, 27))
	_cubes(Vector3(34, 0, 27.5))
	_crayon(Vector3(40, 0.7, -14), 0.5, Color("e5372f"))
	_crayon(Vector3(17, 0.7, -38), -0.7, Color("43a94a"))
	_crayon(Vector3(-8, 0.7, 26.5), 1.45, Color("ffc21f"))
	for m in [[Vector3(42, 0, -26), "2f7fe0"], [Vector3(38, 0, -21.5), "e5372f"], [Vector3(16, 0, -18), "43a94a"], [Vector3(-52, 0, -44), "f58220"], [Vector3(-14, 0, -44), "8a4fd0"], [Vector3(-14, 0, 2), "2f7fe0"], [Vector3(-17, 0, -3), "ffc21f"]]:
		_marble(m[0], 1.7, Color(m[1]))
	# tout autour
	_books(Vector3(103, 0, -30), -0.2, 6)
	_books(Vector3(-30, 0, -74), 0.1, 4)
	_teddy(Vector3(24, 0, -76), 0.1, 1.15)
	_cubes(Vector3(-84, 0, -52))
	_cubes(Vector3(104, 0, 20))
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
				_prop("signal", Vector3.ZERO, 5.4, 0.0, p)
				var l := []
				for x: float in [-0.82, 0.82]:
					l.append(_add(Models.ball(), Models.mat(Color("ff2a1c"), 0.2, 2.0), Vector3(x, 2.27, 0.42), Vector3.ZERO, Vector3(0.85, 0.85, 0.5), p))
				_signals.append([l[0], l[1], g])
	t.free()
	_train = [_engine(), _wagon(), _wagon()]

func _engine() -> Node3D:
	var n := _group(Vector3.ZERO)
	_prop("locomotive", Vector3.ZERO, 3.9, 0.0, n)
	return n

func _wagon() -> Node3D:
	var n := _group(Vector3.ZERO)
	_prop("wagon", Vector3.ZERO, 3.6, PI / 2, n)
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

func _teddy(p: Vector3, yaw: float, s: float) -> void:
	_shade(p, Vector2(19, 19) * s)
	_prop("ours", p, 15.0 * s, yaw)

func _nightlight(p: Vector3) -> void:
	_shade(p, Vector2(13, 13))
	var m := Models.paintable("veilleuse", Color.WHITE, 0)
	m.set_shader_parameter("glow", 0.85)
	_prop("veilleuse", p, 9.5, 0.0, null, m)

func _spinning_top(p: Vector3) -> void:
	_shade(p, Vector2(11, 11))
	_top = _group(p)
	_prop("toupie", Vector3.ZERO, 9.5, 0.0, _top)

func _slipper(p: Vector3, yaw: float) -> void:
	_shade(p, Vector2(11, 17), yaw)
	_prop("chausson", p, 13.5, yaw)

func _books(p: Vector3, yaw: float, count: int) -> void:
	_shade(p, Vector2(22, 22), yaw)
	_prop("livres", p, 14.5, yaw)
	if count > 5:
		_prop("livres", p + Vector3(0, 10.0, 0), 11.0, yaw + 0.5)

func _cubes(p: Vector3) -> void:
	_shade(p, Vector2(16, 11))
	var n := _group(p, 0.12)
	for i in 3:
		_prop("lettres", [Vector3(-2.7, 0, 0.3), Vector3(2.6, 0, -0.4), Vector3(0.1, 4.25, 0)][i], 4.3, [0.2, -0.25 - PI / 2, 0.1 + PI / 2 * (int(absf(p.x)) % 2)][i], n)

func _crayon(p: Vector3, yaw: float, c: Color) -> void:
	_shade(p, Vector2(6, 22), yaw)
	var m := Models.paintable("crayon", c, 1, Color("e0c020"))
	m.set_shader_parameter("low", 0.52)
	var n := _group(Vector3(p.x, 1.25, p.z), yaw)
	_prop("crayon", Vector3(0, 0, -8), Vector3(6.4, 16, 6.8), 0.0, n, m).rotation = Vector3(PI / 2, 0, 0)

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
