class_name Podium
extends Node3D
## La fête d'après course : les trois premiers sur les marches, confettis, coupe et petite danse.
## Le quatrième boude sous son nuage.

const STEPS := [Vector3(0, 2.4, 0), Vector3(-4.3, 1.6, 0), Vector3(4.3, 1.0, 0)]
const LOSER := Vector3(-7.0, 0.12, 4.3)
var main
var on := false
var _list: Array[Car] = []
var _back: MeshInstance3D
var _cup: Node3D
var _cloud: Node3D
var _shine := Models.mat(Color("ffc42e"), 0.18, 0.25)
var _paper: CPUParticles3D
var _t := 0.0

func _ready() -> void:
	visible = false
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_back = Models.part(self, q, Scenery.shader("""
render_mode unshaded;
uniform sampler2D tex : source_color, filter_linear;
void fragment(){ ALBEDO = texture(tex, UV).rgb; }
""", {"tex": Scenery.tex("podium")}), Vector3.ZERO)
	_back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gold := Models.mat(Color("f2b52c"), 0.25)
	var cream := Models.mat(Color("fbf3e2"), 0.5)
	var red := Models.mat(Color("c81f26"), 0.9)
	# scène ronde
	Models.part(self, Scenery.lathe([Vector2(11.6, -0.6), Vector2(11.9, -0.1), Vector2(11.6, 0.06), Vector2(0, 0.06)], 64), Models.mat(Color("c98a55"), 0.5), Vector3(0, 0, 1.0))
	Models.part(self, Scenery.lathe([Vector2(11.95, -0.35), Vector2(12.1, -0.2), Vector2(11.95, -0.05)], 64), gold, Vector3(0, 0, 1.0))
	for i in 3:
		var s: Vector3 = STEPS[i]
		var b := BoxMesh.new()
		b.size = Vector3(4.2, s.y - 0.12, 4.8)
		Models.part(self, b, cream, Vector3(s.x, (s.y - 0.12) / 2, 0))
		b = BoxMesh.new()
		b.size = Vector3(4.28, 0.16, 4.9)
		Models.part(self, b, gold, Vector3(s.x, s.y - 0.16, 0))
		b = BoxMesh.new()
		b.size = Vector3(4.0, 0.12, 4.7)
		Models.part(self, b, red, Vector3(s.x, s.y - 0.05, 0))
		var l := Label3D.new()
		l.text = str(i + 1)
		l.font_size = 200
		l.outline_size = 40
		l.outline_modulate = Color("4a2c00")
		l.modulate = [Color("ffc933"), Color("d5dbe4"), Color("dd9257")][i]
		l.pixel_size = [0.0094, 0.0066, 0.0044][i]
		l.position = Vector3(s.x, (s.y - 0.24) / 2, 2.46)
		add_child(l)
	# coupe du vainqueur
	_cup = Node3D.new()
	add_child(_cup)
	Models.part(_cup, Scenery.lathe([Vector2(0.55, 0), Vector2(0.55, 0.14), Vector2(0.16, 0.3), Vector2(0.13, 0.62), Vector2(0.42, 0.85), Vector2(0.66, 1.3), Vector2(0.72, 1.75), Vector2(0.78, 1.8), Vector2(0.68, 1.78), Vector2(0.4, 1.1), Vector2(0, 0.95)], 28), _shine, Vector3.ZERO)
	for x: float in [-1.0, 1.0]:
		var tor := TorusMesh.new()
		tor.inner_radius = 0.24
		tor.outer_radius = 0.36
		Models.part(_cup, tor, _shine, Vector3(x * 0.74, 1.36, 0), Vector3.ONE, Vector3(PI / 2, 0, 0))
	# nuage du dernier
	_cloud = Node3D.new()
	add_child(_cloud)
	var grey := Models.mat(Color("8e95a8"), 1.0)
	for c: Array in [[-0.7, 0.0, 1.1], [0.0, 0.25, 1.5], [0.75, 0.0, 1.15], [0.1, -0.1, 1.3]]:
		Models.part(_cloud, Models.ball(), grey, Vector3(c[0], c[1], 0), Vector3.ONE * c[2])
	var rain := CPUParticles3D.new()
	var drop := SphereMesh.new()
	drop.radius = 0.04
	drop.height = 0.3
	drop.radial_segments = 5
	drop.rings = 2
	drop.material = Models.mat(Color("7fc4ff"), 0.2, 0.4)
	rain.mesh = drop
	rain.amount = 24
	rain.lifetime = 0.45
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(0.9, 0.05, 0.4)
	rain.direction = Vector3.DOWN
	rain.spread = 0
	rain.initial_velocity_min = 5
	rain.initial_velocity_max = 6
	_cloud.add_child(rain)
	# confettis
	_paper = CPUParticles3D.new()
	var f := QuadMesh.new()
	f.size = Vector2(0.24, 0.15)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.vertex_color_use_as_albedo = true
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	f.material = fm
	_paper.mesh = f
	_paper.amount = 170
	_paper.lifetime = 5.0
	_paper.preprocess = 1.2
	_paper.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_paper.emission_box_extents = Vector3(13, 0.5, 4)
	_paper.position = Vector3(2, 11, 1)
	_paper.direction = Vector3.DOWN
	_paper.spread = 30
	_paper.initial_velocity_min = 0.6
	_paper.initial_velocity_max = 2.0
	_paper.gravity = Vector3(0, -0.7, 0)
	_paper.particle_flag_rotate_y = true
	_paper.angle_min = -180
	_paper.angle_max = 180
	_paper.angular_velocity_min = -260
	_paper.angular_velocity_max = 260
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
	g.colors = PackedColorArray([Color("ff4b4b"), Color("ffc933"), Color("48c96a"), Color("3f9bff"), Color("ff7fc0")])
	_paper.color_initial_ramp = g
	_paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paper.emitting = false
	add_child(_paper)

## « metal » : coupe du championnat (0 bronze, 1 argent, 2 or) ; -1 après une simple course.
func open(l: Array[Car], metal := -1) -> void:
	_cup.scale = Vector3.ONE * (1.0 if metal < 0 else 1.55)
	_shine.albedo_color = Color(Cup.TINTS[2 if metal < 0 else metal])
	_shine.emission = _shine.albedo_color
	on = true
	visible = true
	_t = 0.0
	_list = l.duplicate()
	main.show_world(false)
	main.env.background_color = Color("4a2b52")
	main.sun.light_color = Color("fff0d8")
	main.sun.light_energy = 0.85
	main.env.ambient_light_color = Color("ddd2f0")
	main.env.ambient_light_energy = 0.55
	_paper.emitting = true
	_paper.restart()
	_cloud.visible = _list.size() == 4
	for c in _list:
		c.rest()
	_dance()
	for c in _list:
		c.reset_physics_interpolation()

func close() -> void:
	if not on:
		return
	on = false
	visible = false
	_paper.emitting = false
	for c in _list:
		c._body.position = Vector3.ZERO
		c._body.rotation = Vector3.ZERO
	main.show_world(true)

func _physics_process(dt: float) -> void:
	if on:
		_t += dt
		_dance()

func _dance() -> void:
	for i in _list.size():
		var c := _list[i]
		var at: Vector3 = STEPS[i] if i < 3 else LOSER
		var yaw: float = [0.0, 0.42, -0.42, 0.55][i]
		var tilt := Vector3.ZERO
		match i:
			0:
				# trois sauts, puis un tour sur elle-même
				var k := fmod(_t, 4.0)
				if k < 2.4:
					at.y += absf(sin(k / 2.4 * PI * 3.0)) * 0.75
					tilt.z = sin(k / 2.4 * PI * 3.0) * 0.14
					yaw += sin(k / 2.4 * TAU) * 0.35
				else:
					yaw += smoothstep(2.4, 3.8, k) * TAU
					at.y += sin(clampf((k - 2.4) / 1.4, 0, 1) * PI) * 0.35
			1:
				yaw += sin(_t * 2.2) * 0.16
				tilt.x = -absf(sin(_t * 4.4)) * 0.12
			2:
				tilt.z = sin(_t * 5.0) * 0.1
			3:
				yaw += sin(_t * 0.9) * 0.1
				tilt.x = 0.05
		c.pose(at, yaw, tilt, _t)
	_cup.position = STEPS[0] + Vector3(0, 4.2 + sin(_t * 2.0) * 0.12, 0)
	_cup.rotation.y = _t * 1.6
	_cloud.position = LOSER + Vector3(sin(_t * 0.8) * 0.25, 3.7, 0)

## Le podium à gauche, le classement à droite.
func view(cam: Camera3D) -> void:
	var a := sin(_t * 0.45) * 0.09
	cam.fov = 34.0
	cam.h_offset = 5.0
	cam.position = Vector3(0, 3.5, 0) + Vector3(0, 2.8, 25.0).rotated(Vector3.UP, a)
	cam.look_at(Vector3(0, 3.5, 0))
	var vp := get_viewport().get_visible_rect().size
	var far := 60.0
	var h := 2.0 * far * tan(deg_to_rad(17.0)) * 1.06
	var w := h * vp.x / vp.y
	var ratio := 1920.0 / 823.0
	if w / h > ratio: h = w / ratio
	else: w = h * ratio
	_back.global_transform = Transform3D(cam.global_basis.scaled_local(Vector3(w, h, 1)), cam.global_position + cam.global_basis * Vector3(cam.h_offset - a * 12.0, 0, -far))
	_back.reset_physics_interpolation()
