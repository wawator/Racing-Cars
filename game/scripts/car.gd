class_name Car
extends Node3D
## Voiture arcade : le cap et la direction de la vitesse sont séparés,
## et l'adhérence règle à quelle vitesse la seconde rattrape le premier.

signal boosted(level: int)
signal bumped(strength: float)
signal level_up(level: int)

const RADIUS := 1.2                          # pour les contacts entre voitures
const SIZE := 1.25                            # échelle visuelle
const LEVEL_TIMES := [0.4, 1.0, 1.7]        # secondes de drift par palier
const MAX_SLIP := 1.05                        # 60°
const BOOST_TIMES := [0.0, 0.5, 1.0, 1.7]
const COLORS := [Color(0.95, 0.95, 0.95, 0.55), Color(1, 1, 1, 0.8), Color(0.25, 0.6, 1.0, 0.85), Color(1.0, 0.5, 0.12, 0.9)]

const SPARKS := [Color.WHITE, Color(1.0, 0.95, 0.75), Color(0.3, 0.65, 1.0), Color(1.0, 0.5, 0.12)]

# réglages modifiables depuis le menu
var top_speed := 18.0
var turn_rate := 1.9
var slide := 1.0            # 1 = normal, plus haut = glisse davantage

var kind := "citadine"
var track: Track
var progress := 0.0        # avancée totale, en pas de circuit (tours compris)
var finish_time := -1.0
var remote := false         # conduite par un autre téléphone
var label := ""

const STATE_SIZE := 11
var _net_pos := Vector2.INF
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
var _tag: Label3D
var _sparks: Array[CPUParticles3D] = []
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

func place(i: int, lat := 0.0) -> void:
	idx = i
	lateral = lat
	pos = track.pts[i] + track.normal(i) * lat
	heading = atan2(track.tan[i].x, track.tan[i].y)
	vel_angle = heading
	speed = 0.0
	steer = 0.0
	boost = 0.0
	wrong_time = 0.0
	_net_pos = Vector2.INF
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

	var was := idx
	idx = track.nearest(pos, idx)
	progress += wrapi(idx - was, -track.size() / 2, track.size() / 2)
	_walls(dt)
	_apply(dt)

func pack() -> PackedFloat32Array:
	return PackedFloat32Array([pos.x, pos.y, heading, vel_angle, speed, steer, 1.0 if drifting else 0.0,
		level, boost, progress, finish_time])

func receive(s: PackedFloat32Array) -> void:
	if not remote:
		return
	var first := _net_pos == Vector2.INF
	_net_pos = Vector2(clampf(s[0], -80, 80), clampf(s[1], -60, 60))
	if first or pos.distance_to(_net_pos) > 7.0:
		pos = _net_pos
	heading = lerp_angle(heading, s[2], 0.6)
	vel_angle = lerp_angle(vel_angle, s[3], 0.8)
	speed = clampf(s[4], 0, 60)
	steer = clampf(s[5], -1, 1)
	drifting = s[6] > 0.5
	level = clampi(int(s[7]), 0, 3)
	boost = s[8]
	progress = s[9]
	finish_time = s[10]

## Voiture d'un autre téléphone : on prolonge sa trajectoire entre deux messages
## et on rattrape l'écart en douceur.
func net_step(dt: float) -> void:
	if _net_pos != Vector2.INF:
		var v := dir(vel_angle) * speed * dt
		_net_pos += v
		pos += v
		pos = pos.lerp(_net_pos, 1.0 - exp(-12.0 * dt))
	boost = maxf(boost - dt, 0.0)
	idx = track.nearest(pos, idx, 60)
	lateral = (pos - track.pts[idx]).dot(track.normal(idx))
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

## Contact entre deux voitures : on les sépare et on échange un peu d'élan,
## sans jamais envoyer personne en tête-à-queue.
static func collide(a: Car, b: Car) -> void:
	var d := b.pos - a.pos
	var l := d.length()
	if l >= RADIUS * 2.0 or l < 0.001:
		return
	var n := d / l
	var push := (RADIUS * 2.0 - l) * 0.5
	if not a.remote:
		a.pos -= n * push
	if not b.remote:
		b.pos += n * push
	var va := dir(a.vel_angle) * a.speed
	var vb := dir(b.vel_angle) * b.speed
	var rel := (va - vb).dot(n)
	if rel <= 0.0:
		return
	var j := n * rel * 0.6
	if not a.remote:
		a._set_velocity(va - j)
	if not b.remote:
		b._set_velocity(vb + j)
	if rel > 2.0:
		a.bumped.emit(rel)
		b.bumped.emit(rel)

func _set_velocity(v: Vector2) -> void:
	var s := v.length()
	# la direction change peu, pour que le joueur garde la main
	if s > 1.0:
		vel_angle += clampf(wrapf(atan2(v.x, v.y) - vel_angle, -PI, PI), -0.12, 0.12)
	speed = clampf(s, speed * 0.8, speed * 1.15 + 1.0)

# ---------------------------------------------------------------- visuel

func _apply(dt: float) -> void:
	position = Vector3(pos.x, 0.08, pos.y)
	basis = Basis(Vector3.UP, heading).scaled(Vector3.ONE * SIZE)
	if _body == null:
		return
	var lean := clampf(slip() * 0.22, -0.16, 0.16)
	_body.rotation.z = lerpf(_body.rotation.z, lean, 1.0 - exp(-10.0 * dt))
	_body.rotation.x = lerpf(_body.rotation.x, -0.07 if boost > 0.0 else 0.0, 1.0 - exp(-8.0 * dt))
	_spin = _spin + speed * dt / SIZE
	for i in 4:
		# en drift, les roues avant contre-braquent
		var a := (slip() * -0.9 if drifting else -steer * 0.45) if i < 2 else 0.0
		_wheels[i].rotation = Vector3(0, clampf(a, -0.7, 0.7), 0)
		_wheels[i].get_child(0).rotation.x = _spin / float(_wheels[i].get_meta("r"))
	var smoking := drifting or (absf(slip()) > 0.33 and speed > 8.0)
	for p in _smoke:
		p.emitting = smoking
		# à peine teintée : la fumée reste de la fumée
		p.color = Color.WHITE.lerp(Color(COLORS[level], 1.0), 0.0 if level < 2 else 0.28)
	for p in _sparks:
		p.emitting = drifting and level > 0
		p.color = SPARKS[level]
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

func set_kind(k: String) -> void:
	if k == kind:
		return
	kind = k
	_body.free()
	for w in _wheels:
		w.free()
	_wheels.clear()
	_build()

func _ready() -> void:
	_build()
	_effects()
	_make_skid()
	_tag = Label3D.new()
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.font_size = 64
	_tag.outline_size = 20
	_tag.pixel_size = 0.012
	_tag.position.y = 2.6
	add_child(_tag)
	_apply(0.0)

func set_label(t: String, shown: bool) -> void:
	label = t
	_tag.text = t if shown else ""

func _build() -> void:
	_body = Node3D.new()
	add_child(_body)
	var dark := Models.mat(Color("23252c"), 0.8)
	var rim := Models.mat(Color("f3e6c8") if kind == "citadine" else Color("c3c8d0"), 0.4)
	for w in Models.build(kind, _body):
		var piv := Node3D.new()
		piv.position = w[0]
		piv.set_meta("r", w[1])
		add_child(piv)
		var hub := Node3D.new()
		piv.add_child(hub)
		var d: float = w[1] * 2.0
		Models.part(hub, Models.cyl(), dark, Vector3.ZERO, Vector3(d, w[2], d), Vector3(0, 0, PI / 2))
		Models.part(hub, Models.cyl(), rim, Vector3.ZERO, Vector3(d * 0.6, w[2] * 1.06, d * 0.6), Vector3(0, 0, PI / 2))
		Models.part(hub, Models.rounded(), dark, Vector3.ZERO, Vector3(w[2] * 1.12, d * 0.13, d * 0.42))
		_wheels.append(piv)

# ---------------------------------------------------------------- fumée

static var _puff_tex: ImageTexture
static var _dot_tex: GradientTexture2D

## Bouffée aux bords irréguliers : un dégradé rond grignoté par du bruit.
static func _puff() -> ImageTexture:
	if _puff_tex == null:
		var n := FastNoiseLite.new()
		n.seed = 4
		n.frequency = 0.022
		n.fractal_octaves = 4
		var sz := 128
		var im := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
		for y in sz:
			for x in sz:
				var p := Vector2(x + 0.5, y + 0.5) / sz * 2.0 - Vector2.ONE
				var d := p.length()
				var v := n.get_noise_2d(x, y)
				var a := clampf(1.0 - d * (1.05 - v * 0.75), 0, 1)
				a = smoothstep(0.0, 0.75, a) * clampf(0.72 + v * 0.9, 0.0, 1.0) * smoothstep(1.0, 0.75, d)
				# volume : le haut prend la lumière, le bas reste gris
				var g := clampf(0.86 - p.y * 0.14 + v * 0.22, 0.55, 1.0)
				im.set_pixel(x, y, Color(g, g, g * 1.01, a))
		im.generate_mipmaps()
		_puff_tex = ImageTexture.create_from_image(im)
	return _puff_tex

static func _dot() -> GradientTexture2D:
	if _dot_tex == null:
		_dot_tex = GradientTexture2D.new()
		_dot_tex.fill = GradientTexture2D.FILL_RADIAL
		_dot_tex.fill_from = Vector2(0.5, 0.5)
		_dot_tex.fill_to = Vector2(0.5, 0.02)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
		_dot_tex.gradient = g
	return _dot_tex

func _emitter(p: Vector3, n: int, life: float, size: float, tex: Texture2D, glow: bool) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.position = p
	c.amount = n
	c.lifetime = life
	c.emitting = false
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	if glow:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	c.mesh = q
	add_child(c)
	return c

static func _curve(a: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 4.0
	for p: Vector2 in a:
		c.add_point(p)
	return c

static func _ramp(o: Array, cols: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(o)
	g.colors = PackedColorArray(cols)
	return g

func _effects() -> void:
	for s: float in [-1.0, 1.0]:
		# fumée : part petite et dense sous le pneu, gonfle, tournoie, se dissipe
		var f := _emitter(Vector3(s * 0.7, 0.28, -0.85), 44, 1.25, 1.0, _puff(), false)
		f.direction = Vector3(0, 0.35, -1)
		f.spread = 28.0
		f.initial_velocity_min = 0.6
		f.initial_velocity_max = 2.2
		f.damping_min = 1.2
		f.damping_max = 2.4
		f.gravity = Vector3(0.5, 1.1, -0.3)
		f.angle_min = -180.0
		f.angle_max = 180.0
		f.angular_velocity_min = -50.0
		f.angular_velocity_max = 50.0
		f.scale_amount_min = 0.75
		f.scale_amount_max = 1.35
		f.scale_amount_curve = _curve([Vector2(0, 0.5), Vector2(0.25, 1.5), Vector2(1, 3.1)])
		f.color_ramp = _ramp([0.0, 0.08, 0.35, 1.0], [Color(1, 1, 1, 0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.24), Color(1, 1, 1, 0)])
		_smoke.append(f)
		# étincelles : ce sont elles qui portent la couleur du palier
		var k := _emitter(Vector3(s * 0.7, 0.12, -0.95), 16, 0.32, 0.34, _dot(), true)
		k.direction = Vector3(s * 0.4, 0.7, -1)
		k.spread = 32.0
		k.initial_velocity_min = 3.0
		k.initial_velocity_max = 7.0
		k.gravity = Vector3(0, -14, 0)
		k.scale_amount_min = 0.5
		k.scale_amount_max = 1.2
		k.color_ramp = _ramp([0.0, 0.5, 1.0], [Color.WHITE, Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
		_sparks.append(k)
		# flamme du turbo : bleue à la sortie, puis orange
		var t := _emitter(Vector3(s * 0.35, 0.42, -1.2), 26, 0.2, 0.62, _dot(), true)
		t.local_coords = true
		t.direction = Vector3(0, 0.05, -1)
		t.spread = 5.0
		t.initial_velocity_min = 5.0
		t.initial_velocity_max = 8.5
		t.gravity = Vector3.ZERO
		t.scale_amount_curve = _curve([Vector2(0, 0.9), Vector2(0.3, 1.0), Vector2(1, 0.15)])
		t.color_ramp = _ramp([0.0, 0.2, 0.55, 1.0], [Color(0.45, 0.7, 1.0, 0.9), Color(1.0, 0.75, 0.35, 0.9), Color(1.0, 0.4, 0.08, 0.7), Color(0.8, 0.1, 0.0, 0)])
		_flames.append(t)

func _make_skid() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(0.26, 0.5)
	_skid = MultiMesh.new()
	_skid.transform_format = MultiMesh.TRANSFORM_3D
	_skid.mesh = q
	_skid.instance_count = 1200 if kind == "citadine" else 400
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
