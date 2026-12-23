class_name Car
extends Node3D
## Voiture arcade : le cap et la direction de la vitesse sont séparés,
## et l'adhérence règle à quelle vitesse la seconde rattrape le premier.

signal boosted(level: int)
signal bumped(strength: float)
signal level_up(level: int)

const SIZE := 1.25                            # échelle visuelle
const LEVEL_TIMES := [0.4, 1.0, 1.7]        # secondes de drift par palier
const MAX_SLIP := 1.05                        # 60°
const BOOST_TIMES := [0.0, 0.5, 1.0, 1.7]
const COLORS := [Color(0.95, 0.95, 0.95, 0.55), Color(1, 1, 1, 0.8), Color(0.25, 0.6, 1.0, 0.85), Color(1.0, 0.5, 0.12, 0.9)]

# réglages modifiables depuis le menu
var top_speed := 18.0
var turn_rate := 1.9
var slide := 1.0            # 1 = normal, plus haut = glisse davantage

var track: Track
var pos := Vector2.ZERO
var heading := 0.0
var vel_angle := 0.0
var speed := 0.0
var steer := 0.0
var drifting := false
var drift_dir := 0.0
var charge := 0.0
var level := 0
var boost := 0.0
var idx := 0
var lateral := 0.0
var wrong_time := 0.0

var _body: Node3D
var _wheels: Array[Node3D] = []
var _smoke: Array[CPUParticles3D] = []
var _flames: Array[CPUParticles3D] = []
var _skid: MultiMesh
var _skid_i := 0
var _skid_last := Vector2.INF
var _spin := 0.0

static func dir(a: float) -> Vector2:
	return Vector2(sin(a), cos(a))

func slip() -> float:
	return wrapf(heading - vel_angle, -PI, PI)

func place(i: int) -> void:
	idx = i
	pos = track.pts[i]
	heading = atan2(track.tan[i].x, track.tan[i].y)
	vel_angle = heading
	speed = 0.0
	steer = 0.0
	boost = 0.0
	wrong_time = 0.0
	_end_drift()
	_apply(0.0)
	reset_physics_interpolation()

func _end_drift() -> void:
	drifting = false
	charge = 0.0
	level = 0

## steer_in : -1 (gauche) à 1 (droite)
func step(dt: float, steer_in: float, drift_in: bool) -> void:
	steer = move_toward(steer, clampf(steer_in, -1, 1), dt * 9.0)
	var off := absf(lateral) > Track.HALF + 0.6
	var flour := track.in_flour(pos)

	if drift_in and not drifting and absf(steer) > 0.2 and speed > 7.0:
		drifting = true
		drift_dir = signf(steer)
		charge = 0.0
		level = 0
	if drifting:
		if speed < 5.0:
			_end_drift()
		elif not drift_in:
			var l := level
			_end_drift()
			if l > 0:
				boost = maxf(boost, BOOST_TIMES[l])
				boosted.emit(l)
		else:
			charge += dt * clampf(absf(slip()) / 0.45, 0.35, 1.25)
			var nl := 0
			for t in LEVEL_TIMES:
				if charge >= t:
					nl += 1
			if nl > level:
				level = nl
				level_up.emit(level)

	var yaw: float
	if drifting:
		yaw = drift_dir * (1.7 + 1.0 * steer * drift_dir) * (turn_rate / 1.9)
	else:
		yaw = steer * turn_rate * clampf(speed / 7.0, 0.0, 1.0)
	heading = wrapf(heading - yaw * dt, -PI, PI)

	var target := top_speed
	if boost > 0.0:
		boost -= dt
		target *= 1.38
	elif off:
		target *= 0.6
	if drifting:
		target *= 0.94
	var rate := 12.0
	if speed > target:
		rate = 14.0
	elif boost > 0.0:
		rate = 42.0
	speed = move_toward(speed, target, rate * dt)

	var grip := (2.6 if drifting else 8.5) / slide
	if flour:
		grip *= 0.55
	vel_angle += slip() * (1.0 - exp(-grip * dt))
	# jamais de tête-à-queue : la glisse est bornée
	heading = vel_angle + clampf(slip(), -MAX_SLIP, MAX_SLIP)
	pos += dir(vel_angle) * speed * dt

	idx = track.nearest(pos, idx)
	_walls(dt)
	_apply(dt)

func _walls(dt: float) -> void:
	var n := track.normal(idx)
	lateral = (pos - track.pts[idx]).dot(n)
	var limit := Track.WALL - 0.95
	var tang := track.tan[idx]
	if absf(lateral) > limit:
		var s := signf(lateral)
		pos -= n * (lateral - s * limit)
		lateral = s * limit
		var v := dir(vel_angle) * speed
		var out := v.dot(n) * s
		if out > 0.0:
			# on glisse le long de la barrière au lieu de s'y planter
			v -= n * s * out * 1.25
			if out > 3.0:
				bumped.emit(out)
			if out > 9.0:
				_end_drift()
			speed = maxf(v.length() * (1.0 - clampf(out * 0.012, 0.0, 0.25)), 3.0)
			vel_angle = atan2(v.x, v.y)
		var goal := atan2(tang.x, tang.y)
		if dir(heading).dot(tang) > -0.5:
			heading += wrapf(goal - heading, -PI, PI) * (1.0 - exp(-4.0 * dt))
	if dir(heading).dot(tang) < -0.2:
		wrong_time += dt
	else:
		wrong_time = 0.0

# ---------------------------------------------------------------- visuel

func _apply(dt: float) -> void:
	position = Vector3(pos.x, 0.08, pos.y)
	basis = Basis(Vector3.UP, heading).scaled(Vector3.ONE * SIZE)
	if _body == null:
		return
	var lean := clampf(slip() * 0.22, -0.16, 0.16)
	_body.rotation.z = lerpf(_body.rotation.z, lean, 1.0 - exp(-10.0 * dt))
	_body.rotation.x = lerpf(_body.rotation.x, -0.07 if boost > 0.0 else 0.0, 1.0 - exp(-8.0 * dt))
	_spin = wrapf(_spin + speed * dt / (0.36 * SIZE), 0.0, TAU)
	for i in 4:
		# en drift, les roues avant contre-braquent
		var a := (slip() * -0.9 if drifting else -steer * 0.45) if i < 2 else 0.0
		_wheels[i].rotation = Vector3(0, clampf(a, -0.7, 0.7), 0)
		_wheels[i].get_child(0).rotation.x = _spin
	var smoking := drifting or (absf(slip()) > 0.33 and speed > 8.0)
	for p in _smoke:
		p.emitting = smoking
		p.color = COLORS[level]
	for p in _flames:
		p.emitting = boost > 0.0
	if smoking and (_skid_last == Vector2.INF or pos.distance_to(_skid_last) > 0.4):
		_skid_last = pos
		var r := Vector2(dir(heading).y, -dir(heading).x)
		for s: float in [-0.85, 0.85]:
			var q: Vector2 = pos - dir(heading) * 0.9 + r * s
			var t := Transform3D(Basis(Vector3.UP, vel_angle), Vector3(q.x, 0.095, q.y))
			_skid.set_instance_transform(_skid_i, t)
			_skid_i = (_skid_i + 1) % _skid.instance_count

func _mat(c: Color, rough := 0.35, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.albedo_color = c
	m.roughness = rough
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emission
	return m

func _part(parent: Node3D, mesh: Mesh, mat: Material, p: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = p
	mi.scale = scl
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _ready() -> void:
	var orange := _mat(Color("f57c1f"))
	var cream := _mat(Color("f3e6c8"), 0.5)
	var dark := _mat(Color("23252c"), 0.8)
	var glass := _mat(Color("1f2d3a"), 0.08)
	var wood := _mat(Color("b98249"), 0.7)
	var ball := SphereMesh.new()
	ball.radial_segments = 28
	ball.rings = 14
	var box := BoxMesh.new()
	_body = Node3D.new()
	add_child(_body)
	# la citadine : une bulle posée sur un pare-chocs crème (avant = +Z)
	_part(_body, ball, orange, Vector3(0, 0.62, 0.02), Vector3(1.5, 0.95, 2.25))
	_part(_body, ball, orange, Vector3(0, 0.98, -0.12), Vector3(1.28, 1.05, 1.5))
	_part(_body, ball, glass, Vector3(0, 1.0, 0.0), Vector3(1.31, 0.8, 1.42))
	_part(_body, ball, orange, Vector3(0, 1.2, -0.14), Vector3(1.2, 0.72, 1.36))
	var cap := CapsuleMesh.new()
	cap.radius = 0.2
	cap.height = 1.5
	_part(_body, cap, cream, Vector3(0, 0.36, 0.98), Vector3.ONE, Vector3(0, 0, PI / 2))
	_part(_body, cap, cream, Vector3(0, 0.36, -0.98), Vector3.ONE, Vector3(0, 0, PI / 2))
	for s: float in [-1.0, 1.0]:
		_part(_body, box, cream, Vector3(s * 0.68, 0.34, 0), Vector3(0.16, 0.16, 1.1))
		_part(_body, ball, cream, Vector3(s * 0.42, 0.72, 0.94), Vector3(0.4, 0.46, 0.22))
		_part(_body, ball, _mat(Color("fff3c4"), 0.3, 0.8), Vector3(s * 0.42, 0.72, 0.99), Vector3(0.31, 0.37, 0.2))
		_part(_body, ball, dark, Vector3(s * 0.4, 0.72, 1.07), Vector3(0.12, 0.2, 0.08))
		_part(_body, box, wood, Vector3(s * 0.36, 1.64, -0.14), Vector3(0.08, 0.1, 1.0))
	for k in 4:
		_part(_body, box, wood, Vector3(0, 1.68, -0.52 + k * 0.25), Vector3(0.86, 0.05, 0.12))
	_part(_body, box, _mat(Color("ff3b30"), 0.4, 0.9), Vector3(0, 0.74, -1.04), Vector3(0.9, 0.12, 0.08))
	var tyre := CylinderMesh.new()
	tyre.top_radius = 0.36
	tyre.bottom_radius = 0.36
	tyre.height = 0.3
	tyre.radial_segments = 20
	for w in [Vector3(0.7, 0.36, 0.7), Vector3(-0.7, 0.36, 0.7), Vector3(0.7, 0.36, -0.7), Vector3(-0.7, 0.36, -0.7)]:
		var piv := Node3D.new()
		piv.position = w
		add_child(piv)
		var hub := Node3D.new()
		piv.add_child(hub)
		_part(hub, tyre, dark, Vector3.ZERO, Vector3.ONE, Vector3(0, 0, PI / 2))
		_part(hub, tyre, cream, Vector3.ZERO, Vector3(0.6, 1.08, 0.6), Vector3(0, 0, PI / 2))
		_part(hub, box, dark, Vector3.ZERO, Vector3(0.34, 0.09, 0.3))
		_wheels.append(piv)
	for s: float in [-1.0, 1.0]:
		_smoke.append(_particles(Vector3(s * 0.65, 0.25, -0.9), 26, 0.75, 1.7, 0.9, 0.6))
		var f := _particles(Vector3(s * 0.35, 0.4, -1.15), 22, 0.22, 0.8, 5.0, 0.15)
		f.color = Color(1.0, 0.55, 0.12, 0.95)
		_flames.append(f)
	_make_skid()
	_apply(0.0)

func _particles(p: Vector3, n: int, life: float, size: float, v: float, spread_y: float) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.position = p
	c.amount = n
	c.lifetime = life
	c.emitting = false
	c.direction = Vector3(0, spread_y, -1)
	c.spread = 18.0
	c.initial_velocity_min = v * 0.6
	c.initial_velocity_max = v
	c.gravity = Vector3(0, 1.2, 0)
	c.scale_amount_min = 0.7
	c.scale_amount_max = 1.2
	var cu := Curve.new()
	cu.add_point(Vector2(0, 0.35))
	cu.add_point(Vector2(0.5, 1.0))
	cu.add_point(Vector2(1, 0.75))
	c.scale_amount_curve = cu
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	c.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var tx := GradientTexture2D.new()
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5)
	tx.fill_to = Vector2(0.5, 0.02)
	var tg := Gradient.new()
	tg.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	tg.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	tx.gradient = tg
	m.albedo_texture = tx
	q.material = m
	c.mesh = q
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(c)
	return c

func _make_skid() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(0.26, 0.5)
	_skid = MultiMesh.new()
	_skid.transform_format = MultiMesh.TRANSFORM_3D
	_skid.mesh = q
	_skid.instance_count = 1200
	_skid.physics_interpolation_quality = MultiMesh.INTERP_QUALITY_FAST
	for i in _skid.instance_count:
		_skid.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -5, 0)))
	var n := MultiMeshInstance3D.new()
	n.multimesh = _skid
	n.top_level = true
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.custom_aabb = AABB(Vector3(-80, -10, -60), Vector3(160, 20, 120))
	var m := StandardMaterial3D.new()
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.05, 0.05, 0.06, 0.5)
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
