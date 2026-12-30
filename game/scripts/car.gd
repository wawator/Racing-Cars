class_name Car
extends Node3D
## Voiture arcade : le cap et la direction de la vitesse sont séparés,
## et l'adhérence règle à quelle vitesse la seconde rattrape le premier.

signal boosted(level: int)
signal bumped(strength: float)
signal level_up(level: int)
signal landed(strength: float)
signal spun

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

var gain := 1.0             # vitesse de charge du turbo en drift
var dirt := 0.6             # part de vitesse gardée au bord de la piste

var kind := "citadine"
var look := Models.LOOK.duplicate()
var track: Track
var progress := 0.0        # avancée totale, en pas de circuit (tours compris)
var finish_time := -1.0
var remote := false         # conduite par un autre téléphone
var label := ""

const SPIN := 1.1             # durée d'un tête-à-queue sur une peau de banane
const KO := 2.1               # durée d'un tonneau
const STATE_SIZE := 16
var alt := 0.0              # hauteur au-dessus de la piste
var vz := 0.0
var spin := 0.0
var shield := 0.0           # bulle de mousse
var popcorn := 0.0
var sauce := 0.0            # robot aveuglé par le ketchup
var item := ""
var life := 1.0             # blindage restant
var ko := 0.0               # en plein tonneau
var safe := 0.0             # intouchable juste après
var shells := 0             # coups prêts à partir
var load := 0.0
var cool := 0.0
var trigger := 1.0          # patience des robots avant de tirer
var aim := 0.0              # angle du canon par rapport à la voiture
var kick := 0.0             # recul après un tir
var _calm := 0.0            # temps depuis le dernier choc reçu
var item_age := 0.0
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
var _bubble: MeshInstance3D
var _corn: CPUParticles3D
var _ache: CPUParticles3D    # fumée d'une voiture abîmée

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
	alt = 0.0
	vz = 0.0
	spin = 0.0
	_net_pos = Vector2.INF
	_end_drift()
	_apply(0.0)
	reset_physics_interpolation()

## Nouvelle course : plus d'objet ni d'effet en cours.
func clear_items() -> void:
	item = ""
	item_age = 0.0
	shield = 0.0
	popcorn = 0.0
	sauce = 0.0
	life = 1.0
	ko = 0.0
	safe = 0.0
	aim = 0.0

func arm(n: int) -> void:
	shells = n
	load = 0.0
	cool = 0.0
	trigger = randf_range(2.0, 5.0)

## Coup reçu ; vrai si la voiture part en tonneau.
func hurt(x: float) -> bool:
	life -= x
	_calm = 0.0
	if life > 0.001:
		speed *= 0.88
		return false
	life = 0.0
	ko = KO
	spin = 0.0
	boost = 0.0
	popcorn = 0.0
	_end_drift()
	alt += 0.05
	vz = 8.5
	return true

func _tumble(dt: float) -> void:
	ko -= dt
	speed = move_toward(speed, 0.0, 13.0 * dt)
	pos += dir(vel_angle) * speed * dt
	wrong_time = 0.0
	if ko <= 0.0:
		ko = 0.0
		life = 1.0
		safe = 3.0
		heading = atan2(track.tan[idx].x, track.tan[idx].y)
		vel_angle = heading
		speed = 7.0

## Peau de banane ! La bulle de mousse protège une fois.
func slip_up() -> void:
	if shield > 0.0:
		shield = 0.0
		return
	if spin > 0.0 or ko > 0.0:
		return
	spin = SPIN
	boost = 0.0
	popcorn = 0.0
	speed *= 0.6
	_end_drift()
	spun.emit()

## Choc contre un objet rond posé sur la piste.
func bonk(c: Vector2, r: float) -> void:
	var d := pos - c
	if d.length() >= r or alt > 1.0:
		return
	pos = c + (d.normalized() if d.length() > 0.01 else dir(heading) * -1.0) * r
	# on glisse sur le côté de l'obstacle au lieu d'y rester collé
	var n := (pos - c).normalized()
	var v := dir(vel_angle) * speed
	if v.dot(n) < 0.0:
		var hit := -v.dot(n)
		var side := n.orthogonal() * (1.0 if v.dot(n.orthogonal()) >= 0.0 else -1.0)
		vel_angle = atan2(side.x, side.y)
		heading = vel_angle
		if hit > 3.0:
			bumped.emit(hit)
			_end_drift()
			speed *= 0.9 if shield > 0.0 else 0.6

func _fly(dt: float) -> void:
	var g := track.ground(pos)
	if alt > g + 0.001:
		vz -= 24.0 * dt
		alt += vz * dt
		if alt <= g:
			if vz < -4.0:
				landed.emit(-vz)
				if ko <= 0.0: boost = maxf(boost, 0.6)     # bien reçu : petit turbo
			alt = g
			vz = 0.0
	else:
		vz = clampf((g - alt) / dt, 0.0, 5.0) if dt > 0.0 else 0.0
		alt = g

func _end_drift() -> void:
	drifting = false
	charge = 0.0
	level = 0

## steer_in : -1 (gauche) à 1 (droite)
func step(dt: float, steer_in: float, drift_in: bool) -> void:
	safe = maxf(safe - dt, 0.0)
	_calm += dt
	if _calm > 4.0 and ko <= 0.0:
		life = minf(life + dt * 0.12, 1.0)
	if ko > 0.0:
		_tumble(dt)
		_follow(dt)
		return
	steer = move_toward(steer, clampf(steer_in, -1, 1), dt * 9.0)
	var off := absf(lateral) > Track.HALF + 0.6
	var ground: Array = track.surface(pos) if alt < 0.3 else [1.0, 1.0]
	var air := alt > 0.3 and vz != 0.0 and track.ground(pos) == 0.0
	shield = maxf(shield - dt, 0.0)
	popcorn = maxf(popcorn - dt, 0.0)
	sauce = maxf(sauce - dt, 0.0)
	if spin > 0.0 or air:
		spin = maxf(spin - dt, 0.0)
		steer_in = 0.0
		drift_in = drift_in and air and drifting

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
			charge += dt * gain * clampf(absf(slip()) / 0.45, 0.35, 1.25)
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
		target *= dirt
	else:
		target *= ground[1]
	if spin > 0.0:
		target = 6.0
	elif sauce > 0.0:
		target *= 0.72
	if drifting:
		target *= 0.94
	var rate := 12.0
	if speed > target:
		rate = 14.0
	elif boost > 0.0:
		rate = 42.0
	speed = move_toward(speed, target, rate * dt)

	var grip := (2.6 if drifting else 8.5) / slide
	grip *= ground[0] * track.info.grip
	if air:
		grip = 0.0
	vel_angle += slip() * (1.0 - exp(-grip * dt))
	# jamais de tête-à-queue : la glisse est bornée
	heading = vel_angle + clampf(slip(), -MAX_SLIP, MAX_SLIP)
	pos += dir(vel_angle) * speed * dt
	_follow(dt)

## Place sur le circuit, bords et sol.
func _follow(dt: float) -> void:
	var was := idx
	idx = track.nearest(pos, idx)
	progress += wrapi(idx - was, -track.size() / 2, track.size() / 2)
	if alt < 1.5:
		pos += track.ramp_side(pos, alt)
	_walls(dt)
	_fly(dt)
	_apply(dt)

func pack() -> PackedFloat32Array:
	return PackedFloat32Array([pos.x, pos.y, heading, vel_angle, speed, steer, 1.0 if drifting else 0.0,
		level, boost, progress, finish_time, alt, spin, (1 if shield > 0.0 else 0) + (2 if popcorn > 0.0 else 0), life, ko])

func receive(s: PackedFloat32Array) -> void:
	if not remote:
		return
	var first := _net_pos == Vector2.INF
	_net_pos = Vector2(clampf(s[0], -120, 120), clampf(s[1], -90, 90))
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
	alt = clampf(s[11], 0, 8)
	spin = clampf(s[12], 0, SPIN)
	shield = 0.4 if int(s[13]) & 1 else 0.0
	popcorn = 0.4 if int(s[13]) & 2 else 0.0
	life = clampf(s[14], 0, 1)
	if ko > 0.0 and s[15] <= 0.0:
		safe = 2.0
	ko = clampf(s[15], 0, KO)

## Voiture d'un autre téléphone : on prolonge sa trajectoire entre deux messages
## et on rattrape l'écart en douceur.
func net_step(dt: float) -> void:
	if _net_pos != Vector2.INF:
		var v := dir(vel_angle) * speed * dt
		_net_pos += v
		pos += v
		pos = pos.lerp(_net_pos, 1.0 - exp(-12.0 * dt))
	boost = maxf(boost - dt, 0.0)
	spin = maxf(spin - dt, 0.0)
	safe = maxf(safe - dt, 0.0)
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
	if l >= RADIUS * 2.0 or l < 0.001 or absf(a.alt - b.alt) > 0.8:
		return
	var n := d / l
	# plafonné : une voiture qui retombe sur une autre l'écarte sans à-coup
	var push := minf((RADIUS * 2.0 - l) * 0.5, 0.2)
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
	position = Vector3(pos.x, 0.08 + alt, pos.y)
	var turn := (1.0 - spin / SPIN) * TAU * 2.0 if spin > 0.0 else 0.0
	var nose := clampf(-vz * 0.045, -0.3, 0.3) if alt > 0.02 else 0.0
	basis = (Basis(Vector3.UP, heading + turn) * Basis(Vector3.RIGHT, nose)).scaled(Vector3.ONE * SIZE)
	if ko > 0.0:
		# deux tours en l'air, un moment sur le toit, puis on se remet d'aplomb
		var p := 1.0 - ko / KO
		var roll := 3.0 * PI * sin(minf(p / 0.42, 1.0) * PI / 2) + PI * smoothstep(0.85, 1.0, p)
		var r := Basis(Vector3.BACK, roll)
		var up := basis * (Vector3.UP - r * Vector3.UP) * 0.75
		basis = basis * r
		position += up
	if _body == null:
		return
	var seen := safe <= 0.0 or Time.get_ticks_msec() % 200 < 130
	_body.visible = seen
	for w in _wheels:
		w.visible = seen
	_ache.emitting = life < 0.55 or ko > 0.0
	_ache.color = Color(0.2, 0.19, 0.2) if life < 0.3 else Color(0.5, 0.48, 0.48)
	if _body.has_meta("arme"):
		var g: Node3D = _body.get_meta("arme")
		kick = move_toward(kick, 0.0, dt * 5.0)
		g.rotation.y = lerp_angle(g.rotation.y, clampf(aim, -0.6, 0.6), 1.0 - exp(-12.0 * dt))
		(g.get_child(0) as Node3D).position.z = -0.22 * kick
	if _bubble:
		_bubble.visible = shield > 0.0
		_corn.emitting = popcorn > 0.0
	var lean := clampf(slip() * 0.22, -0.16, 0.16)
	_body.rotation.z = lerpf(_body.rotation.z, lean, 1.0 - exp(-10.0 * dt))
	_body.rotation.x = lerpf(_body.rotation.x, -0.07 if boost > 0.0 else 0.0, 1.0 - exp(-8.0 * dt))
	_trinkets(dt)
	_spin = _spin + speed * dt / SIZE
	for i in 4:
		# en drift, les roues avant contre-braquent
		var a := (slip() * -0.9 if drifting else -steer * 0.45) if i < 2 else 0.0
		_wheels[i].rotation = Vector3(0, clampf(a, -0.7, 0.7), 0)
		_wheels[i].get_child(0).rotation.x = _spin / float(_wheels[i].get_meta("r"))
	var smoking := alt < 0.1 and ko <= 0.0 and (drifting or spin > 0.0 or (absf(slip()) > 0.33 and speed > 8.0))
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

var _wob := Vector2.ZERO      # balancement du cornet de glace, et sa vitesse
var _wobv := Vector2.ZERO
var _last_speed := 0.0
var _beam: MeshInstance3D
## Cornet qui se balance, gyrophare qui clignote, phares la nuit.
func _trinkets(dt: float) -> void:
	if _body.has_meta("cornet") and dt > 0.0:
		var push := Vector2(clampf((speed - _last_speed) / dt, -30, 30) * -0.05, slip() * speed * 0.16 + vz * 0.1)
		_wobv += (push - _wob * 60.0 - _wobv * 4.5) * dt
		_wob = (_wob + _wobv * dt).clampf(-0.35, 0.35)
		_body.get_meta("cornet").rotation = Vector3(_wob.x, 0, _wob.y)
	_last_speed = speed
	_whirl(dt)
	if _body.has_meta("gyro"):
		var on := Time.get_ticks_msec() % 500 < 250
		var l: Array = _body.get_meta("gyro")
		l[0].visible = on
		l[1].visible = not on
	var night: bool = track != null and track.info.get("night", false)
	if night and _beam == null:
		var q := QuadMesh.new()
		q.size = Vector2(6.0, 9.0)
		_beam = Models.part(self, q, Scenery.shader("""
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
void fragment(){
	float far = 1.0 - UV.y;
	float a = 0.0;
	for (int i = 0; i < 2; i++){
		float x = (UV.x - 0.5) * 6.0 - (float(i) - 0.5) * 1.1;
		float w = 0.35 + far * 1.5;
		a += exp(-x * x / (w * w)) * (0.4 + 0.6 * exp(-far * 1.5));
	}
	ALBEDO = vec3(1.0, 0.83, 0.52) * a * 0.3 * smoothstep(0.0, 0.05, far) * (1.0 - smoothstep(0.35, 1.0, far));
}
"""), Vector3(0, 0.12, 5.6), Vector3.ONE, Vector3(-PI / 2, PI, 0))
		_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _beam:
		_beam.visible = night

func set_look(l: Dictionary) -> void:
	if l == look:
		return
	look = l.duplicate()
	kind = look.kind
	_body.free()
	for w in _wheels:
		w.free()
	_wheels.clear()
	_build()
	_apply(0.0)

func _ready() -> void:
	_build()
	_effects()
	_make_skid()
	_toys()
	_tag = Label3D.new()
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.font_size = 64
	_tag.outline_size = 20
	_tag.pixel_size = 0.012
	_tag.position.y = 2.6
	add_child(_tag)
	_apply(0.0)

## Bulle de mousse et popcorn, montrés seulement quand ils servent.
func _toys() -> void:
	_bubble = MeshInstance3D.new()
	var b := SphereMesh.new()
	b.radius = 1.75
	b.height = 3.1
	_bubble.mesh = b
	_bubble.position.y = 0.7
	_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble.material_override = Scenery.shader("""
render_mode unshaded, blend_mix, depth_draw_never;
void fragment(){
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	vec3 c = 0.75 + 0.25 * cos(vec3(0.0, 2.1, 4.2) + UV.y * 9.0 + UV.x * 12.0 + TIME * 1.5);
	ALBEDO = mix(c, vec3(1.0), 0.45);
	ALPHA = 0.1 + 0.75 * f;
}
""")
	_bubble.visible = false
	add_child(_bubble)
	_corn = CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = 0.16
	m.height = 0.26
	m.radial_segments = 6
	m.rings = 3
	m.material = Models.mat(Color("fff0b8"), 0.8)
	_corn.mesh = m
	_corn.amount = 26
	_corn.lifetime = 0.8
	_corn.local_coords = false
	_corn.direction = Vector3(0, 1, -0.8)
	_corn.spread = 38
	_corn.initial_velocity_min = 4
	_corn.initial_velocity_max = 8
	_corn.gravity = Vector3(0, -16, 0)
	_corn.scale_amount_min = 0.7
	_corn.scale_amount_max = 1.5
	_corn.position = Vector3(0, 0.6, -1.3)
	_corn.emitting = false
	add_child(_corn)

func set_label(t: String, shown: bool) -> void:
	label = t
	_tag.text = t if shown else ""

## Fin de course : plus de fumée, d'étincelles, de bulle ni de phares au sol.
func rest() -> void:
	clear_items()
	speed = 0.0
	boost = 0.0
	drifting = false
	for p in _smoke + _sparks + _flames + [_corn, _ache]:
		p.emitting = false
	_bubble.visible = false
	if _beam:
		_beam.visible = false
	_body.rotation = Vector3.ZERO
	_body.visible = true
	for w in _wheels:
		w.visible = true

## Placée à la main, sur le podium : la carrosserie danse, les roues tournent.
func pose(p: Vector3, yaw: float, tilt: Vector3, time: float) -> void:
	position = p
	basis = Basis(Vector3.UP, yaw).scaled(Vector3.ONE * SIZE)
	_body.rotation = tilt
	for i in 4:
		_wheels[i].rotation = Vector3(0, sin(time * 3.0) * 0.4 if i < 2 else 0.0, 0)
	_whirl(0.03)
	if _body.has_meta("gyro"):
		var l: Array = _body.get_meta("gyro")
		l[0].visible = fmod(time, 0.5) < 0.25
		l[1].visible = not l[0].visible

## Hélice du chapeau, plus rapide avec la voiture.
func _whirl(dt: float) -> void:
	if _body.has_meta("helice"):
		(_body.get_meta("helice") as Node3D).rotation.y += dt * (6.0 + speed * 1.2)

func _build() -> void:
	_body = Node3D.new()
	add_child(_body)
	look.kind = kind
	for w in Models.build(look, _body):
		var piv := Node3D.new()
		piv.position = w[0]
		piv.set_meta("r", w[1])
		add_child(piv)
		var hub := Node3D.new()
		piv.add_child(hub)
		Models.wheel(hub, w[1], w[2], look)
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
	_ache = _emitter(Vector3(0, 0.9, 0.5), 18, 0.9, 0.9, _puff(), false)
	_ache.direction = Vector3.UP
	_ache.spread = 25
	_ache.initial_velocity_min = 1.0
	_ache.initial_velocity_max = 2.2
	_ache.gravity = Vector3(0, 1.5, 0)
	_ache.angle_max = 360.0
	_ache.scale_amount_curve = _curve([Vector2(0, 0.4), Vector2(1, 1.9)])
	_ache.color_ramp = _ramp([0.0, 0.2, 1.0], [Color(1, 1, 1, 0), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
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
	n.custom_aabb = AABB(Vector3(-120, -10, -90), Vector3(240, 20, 180))
	var m := StandardMaterial3D.new()
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.05, 0.05, 0.06, 0.5)
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)

func wipe_skids() -> void:
	for i in _skid.instance_count:
		_skid.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
