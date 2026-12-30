class_name Weapons
extends Node3D
## Canon et bazooka sur le toit, et missile à tête chercheuse des boîtes surprises.
## Chaque téléphone tire pour ses voitures ; celui qui conduit la cible décide si elle est touchée.

enum { CANNON, BAZOOKA, MISSILE }
## coups en réserve, recharge d'un coup, délai entre deux tirs, vitesse, durée de vol, dégâts, virage (rad/s)
const GUNS := [
	{"icon": "canon", "shells": 6, "load": 1.25, "wait": 0.30, "speed": 40.0, "life": 0.85, "hurt": 0.25, "turn": 0.0},
	{"icon": "bazooka", "shells": 2, "load": 3.4, "wait": 0.75, "speed": 26.0, "life": 1.5, "hurt": 0.6, "turn": 1.5},
	{"icon": "missile", "shells": 1, "load": 9.0, "wait": 0.5, "speed": 22.0, "life": 4.0, "hurt": 1.0, "turn": 5.0},
]
const CONE := 0.26            # la visée aide dans ce cône
const REACH := [32.0, 36.0, 60.0]
const PATIENCE := [5.0, 3.2, 2.2]       # secondes entre deux envies de tirer des robots
const SHAKY := [0.12, 0.07, 0.04]       # et leur maladresse
const REWARD := 5             # pièces par voiture détruite

var main
var on := false
var shots := {}
var wrecks := 0               # voitures détruites par le joueur dans la course
var fallen := 0               # et fois où il a sauté
var lock: Car                 # cible du joueur
var hud: Control
var _serial := 0
var _booms: Array[Node3D] = []
var _next_boom := 0
static var _ball: SphereMesh

func _ready() -> void:
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_paint)
	for i in 7:
		_booms.append(_make_boom())

func reset(active: bool) -> void:
	on = active
	for k in shots.keys():
		_drop(k)
	wrecks = 0
	fallen = 0
	lock = null
	main.pads.armed = on
	for c: Car in main.cars:
		c.arm(GUNS[c.look.gun].shells)

func _slot(c: Car) -> int:
	return main.net.cars_by_slot.find(c) if main.net.active else -1

# ---------------------------------------------------------------- tir

func step(dt: float) -> void:
	if not on:
		return
	for c: Car in main.field:
		if c.remote:
			continue
		var g: Dictionary = GUNS[c.look.gun]
		c.cool = maxf(c.cool - dt, 0.0)
		if c.shells < g.shells:
			c.load += dt / g.load
			if c.load >= 1.0:
				c.load = 0.0
				c.shells += 1
		if c.finish_time >= 0.0 or c.ko > 0.0:
			c.aim = 0.0
			continue
		var a := _aim(c, c.look.gun)
		c.aim = wrapf(a[0] - c.heading, -PI, PI) if a[1] else 0.0
		if c == main.car and main.state != main.FINISH:
			lock = a[1]
			if main.pads.fire():
				fire(c, a[0], a[1])
		else:
			c.trigger -= dt
			if a[1] and c.trigger <= 0.0 and c.pos.distance_to(a[1].pos) < 26.0:
				var l: int = main.level()
				c.trigger = PATIENCE[l] * randf_range(0.6, 1.5)
				fire(c, a[0] + randf_range(-1, 1) * SHAKY[l], a[1])
	if main.car.finish_time >= 0.0 or main.car.ko > 0.0 or main.state == main.FINISH:
		lock = null
	for k in shots.keys():
		_fly(k, dt)

## Meilleure cible devant la voiture : [direction de tir, voiture ou rien].
func _aim(c: Car, kind: int) -> Array:
	var best: Car = null
	var ang := c.vel_angle
	var score := INF
	var v: float = GUNS[kind].speed + c.speed
	for o: Car in main.field:
		if o == c or o.ko > 0.0 or o.safe > 0.0 or o.finish_time >= 0.0:
			continue
		var d := o.pos - c.pos
		var far := d.length()
		if far > REACH[kind] or far < 1.0:
			continue
		# on tire là où elle sera
		d += Car.dir(o.vel_angle) * o.speed * far / v
		var a := atan2(d.x, d.y)
		var off := absf(wrapf(a - c.vel_angle, -PI, PI))
		if off < CONE and off * 60.0 + far < score:
			score = off * 60.0 + far
			best = o
			ang = a
	return [ang, best]

func fire(c: Car, ang: float, target: Car, kind := -1) -> bool:
	if kind < 0:
		if c.shells <= 0 or c.cool > 0.0 or c.spin > 0.0:
			return false
		kind = c.look.gun
		c.shells -= 1
		c.cool = GUNS[kind].wait
	_serial += 1
	var id := "%d-%d-%d" % [main.multiplayer.get_unique_id(), main.cars.find(c), _serial]
	_launch(id, c, kind, ang, target)
	main.net.tell(_slot(c), "tir", [id, kind, c.pos, ang, _slot(target) if target else -1])
	return true

## Missile des boîtes surprises : il suit la piste, puis fond sur la voiture de devant.
func missile(c: Car) -> void:
	var order: Array[Car] = main.standings()
	var i := order.find(c)
	fire(c, c.vel_angle, order[i - 1] if i > 0 and order[i - 1].finish_time < 0.0 else null, MISSILE)

func _launch(id: String, c: Car, kind: int, ang: float, target: Car, from := Vector2.INF) -> void:
	_drop(id)
	var p := (c.pos if from == Vector2.INF else from) + Car.dir(ang) * 1.9
	var n := Node3D.new()
	add_child(n)
	if kind == CANNON:
		Models.part(n, _shell(), _hot(), Vector3.ZERO, Vector3(0.5, 0.5, 1.5)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		Models.part(n, Models.thing("roquette"), Models.look("roquette"), Vector3(0, -0.4, 0), Vector3.ONE * (1.7 if kind == BAZOOKA else 2.1))
		var t := _puffs(26, 0.55, 0.85)
		t.position.z = -0.9
		n.add_child(t)
		t.emitting = true
		var f := _puffs(8, 0.12, 0.8)
		f.local_coords = true
		f.color = Color(1.0, 0.6, 0.2)
		f.position.z = -0.95
		n.add_child(f)
		f.emitting = true
	var s := {"kind": kind, "car": c, "pos": p, "alt": c.alt + 1.45, "ang": ang, "speed": GUNS[kind].speed + minf(c.speed, 26.0),
		"age": 0.0, "target": target, "node": n, "gone": 0.0, "idx": main.track.nearest(p, c.idx)}
	shots[id] = s
	_place(s)
	n.reset_physics_interpolation()
	c.kick = 1.0
	_sound(p, "canon" if kind == CANNON else "bazooka", randf_range(0.94, 1.08))
	_boom(Vector3(p.x, s.alt, p.y), 0.42 if kind == CANNON else 0.6, false)
	if c == main.car:
		main._buzz(18 if kind == CANNON else 45)
		main._shake = maxf(main._shake, 0.06 if kind == CANNON else 0.18)

func _place(s: Dictionary) -> void:
	s.node.position = Vector3(s.pos.x, s.alt, s.pos.y)
	s.node.rotation.y = s.ang

func _fly(k: String, dt: float) -> void:
	var s: Dictionary = shots[k]
	s.age += dt
	if s.gone > 0.0:
		# touchée chez un ami : son téléphone va le confirmer
		s.gone -= dt
		if s.gone <= 0.0:
			_drop(k)
		return
	var g: Dictionary = GUNS[s.kind]
	var tr: Track = main.track
	if g.turn > 0.0:
		var goal := Vector2.INF
		if s.target and s.target.ko <= 0.0:
			goal = s.target.pos
		if s.kind == MISSILE:
			s.idx = tr.nearest(s.pos, s.idx, 12)
			if goal == Vector2.INF or s.pos.distance_to(goal) > 15.0:
				goal = tr.pts[(s.idx + 14) % tr.size()]
		if goal != Vector2.INF:
			var d: Vector2 = goal - s.pos
			var w := wrapf(atan2(d.x, d.y) - s.ang, -PI, PI)
			# une cible dépassée n'est plus poursuivie
			if s.kind == MISSILE or absf(w) < 1.3:
				s.ang += clampf(w, -g.turn * dt, g.turn * dt)
	s.pos += Car.dir(s.ang) * s.speed * dt
	s.alt = lerpf(s.alt, tr.ground(s.pos) + 1.2, 1.0 - exp(-5.0 * dt))
	_place(s)
	for o: Car in main.field:
		if o == s.car or o.ko > 0.0 or o.safe > 0.0 or o.finish_time >= 0.0:
			continue
		if o.pos.distance_to(s.pos) < 1.75 and absf(o.alt + 1.0 - s.alt) < 1.8:
			if o.remote:
				s.node.visible = false
				s.gone = 0.6
			else:
				var r := 0
				if o.shield > 0.0:
					o.shield = 0.0
				else:
					r = 2 if o.hurt(g.hurt) else 1
				main.net.tell(_slot(o), "touche", [k, s.kind, r])
				_struck(o, s.car, s.kind, r)
				_drop(k)
			return
	for h in tr.movers(main.race_time):
		if h.distance_to(s.pos) < 2.2:
			_end(k)
			return
	if s.age > g.life:
		_end(k)

func _end(k: String) -> void:
	var s: Dictionary = shots[k]
	if s.kind != CANNON:
		_boom(s.node.position, 0.8, true)
		_sound(s.pos, "impact", 0.8)
	_drop(k)

func _drop(k: String) -> void:
	if shots.has(k):
		shots[k].node.queue_free()
		shots.erase(k)

## Une voiture est touchée ; r : 0 bulle, 1 abîmée, 2 détruite.
func _struck(o: Car, by: Car, kind: int, r: int) -> void:
	var p := Vector3(o.pos.x, o.alt + 1.0, o.pos.y)
	_boom(p, [0.5, 0.75 if kind == CANNON else 1.2, 1.9][r], r > 0)
	_sound(o.pos, ["bubble", "impact", "explosion"][r], 1.0)
	if o == main.car:
		main._buzz([20, 70, 250][r])
		main._shake = maxf(main._shake, [0.05, 0.22, 0.6][r])
		if r == 2:
			fallen += 1
			main._flash("TOUCHÉ !\n%s" % by.label, 1.5)
	elif by == main.car and r == 2:
		wrecks += 1
		main.coins.won += REWARD
		main.purse += REWARD
		main._flash("BOUM !  +%d pièces" % REWARD, 1.3)
		main.sfx.shot("coin")

func _sound(p: Vector2, n: String, pitch := 1.0) -> void:
	if p.distance_to(main.car.pos) < 38.0:
		main.sfx.shot(n, pitch)

## Message d'un autre téléphone.
func heard(slot: int, what: String, d: Array) -> void:
	if not on or slot >= main.net.cars_by_slot.size():
		return
	var c: Car = main.net.cars_by_slot[slot]
	if what == "tir" and d.size() == 5 and d[0] is String and d[1] is int and d[2] is Vector2 and d[3] is float and d[4] is int:
		if d[1] < 0 or d[1] >= GUNS.size() or not d[2].is_finite() or not is_finite(d[3]) or shots.size() > 60:
			return
		_launch(d[0], c, d[1], d[3], main.net.cars_by_slot[d[4]] if d[4] >= 0 and d[4] < main.net.cars_by_slot.size() else null, d[2])
	elif what == "touche" and d.size() == 3 and d[0] is String and d[1] is int and d[2] is int:
		if d[1] < 0 or d[1] >= GUNS.size() or d[2] < 0 or d[2] > 2:
			return
		var by: Car = shots[d[0]].car if shots.has(d[0]) else c
		_struck(c, by, d[1], d[2])
		_drop(d[0])

# ---------------------------------------------------------------- effets

static func _shell() -> SphereMesh:
	if _ball == null:
		_ball = SphereMesh.new()
		_ball.radius = 0.5
		_ball.height = 1.0
		_ball.radial_segments = 10
		_ball.rings = 5
	return _ball

static var _fire: StandardMaterial3D
static func _hot() -> StandardMaterial3D:
	if _fire == null:
		_fire = Models.mat(Color("ff9a2e"), 0.4, 2.2)
	return _fire

func _puffs(n: int, life: float, size: float) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = n
	c.lifetime = life
	c.emitting = false
	c.local_coords = false
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Car._puff()
	q.material = m
	c.mesh = q
	c.gravity = Vector3(0, 0.8, 0)
	c.spread = 180
	c.initial_velocity_min = 0.2
	c.initial_velocity_max = 0.8
	c.angle_min = -180
	c.angle_max = 180
	c.scale_amount_curve = Car._curve([Vector2(0, 0.5), Vector2(1, 1.8)])
	c.color_ramp = Car._ramp([0.0, 0.15, 1.0], [Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	return c

## Boule de feu dessinée, fumée noire et boulons qui volent.
func _make_boom() -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var s := Sprite3D.new()
	s.name = "feu"
	s.texture = Deco.icon("explosion")
	s.pixel_size = 0.018
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.visible = false
	s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.add_child(s)
	var f := _puffs(14, 1.1, 1.7)
	f.name = "fumee"
	f.one_shot = true
	f.explosiveness = 0.95
	f.initial_velocity_min = 1.5
	f.initial_velocity_max = 4.5
	f.damping_min = 3
	f.damping_max = 5
	f.gravity = Vector3(0, 2.4, 0)
	f.color = Color(0.26, 0.24, 0.25)
	n.add_child(f)
	var b := CPUParticles3D.new()
	b.name = "boulons"
	b.amount = 12
	b.lifetime = 0.9
	b.one_shot = true
	b.emitting = false
	b.explosiveness = 1.0
	b.local_coords = false
	var m := BoxMesh.new()
	m.size = Vector3(0.24, 0.1, 0.16)
	m.material = Models.mat(Color("5b4a42"), 0.6)
	b.mesh = m
	b.direction = Vector3.UP
	b.spread = 65
	b.initial_velocity_min = 5
	b.initial_velocity_max = 11
	b.gravity = Vector3(0, -22, 0)
	b.angle_max = 360
	b.angular_velocity_max = 500
	n.add_child(b)
	return n

func _boom(p: Vector3, size: float, dirty: bool) -> void:
	var n := _booms[_next_boom]
	_next_boom = (_next_boom + 1) % _booms.size()
	n.position = p
	n.reset_physics_interpolation()
	n.set_meta("t", 0.0)
	n.set_meta("size", size)
	(n.get_node("feu") as Sprite3D).visible = true
	if dirty:
		for k in ["fumee", "boulons"]:
			var c: CPUParticles3D = n.get_node(k)
			c.scale_amount_min = 0.6 * size
			c.scale_amount_max = 1.1 * size
			c.restart()

func _process(dt: float) -> void:
	for n in _booms:
		var s: Sprite3D = n.get_node("feu")
		if not s.visible:
			continue
		var size: float = n.get_meta("size")
		var t: float = n.get_meta("t") + dt / (0.16 + 0.2 * size)
		n.set_meta("t", t)
		s.visible = t < 1.0
		s.scale = Vector3.ONE * size * (0.35 + 0.85 * sqrt(minf(t, 1.0)))
		s.modulate.a = clampf((1.0 - t) * 2.2, 0.0, 1.0)
	hud.visible = on and main.state in [main.COUNT, main.RACE]
	if hud.visible:
		hud.queue_redraw()

# ---------------------------------------------------------------- à l'écran

func _paint() -> void:
	var cam: Camera3D = main.cam
	for o: Car in main.field:
		if o == main.car or o.ko > 0.0 or not (o.life < 0.99 or o == lock):
			continue
		var q := o.get_global_transform_interpolated().origin
		if cam.is_position_behind(q) or cam.global_position.distance_to(q) > 60.0:
			continue
		var p := cam.unproject_position(q + Vector3(0, 2.7, 0))
		_bar(Rect2(p - Vector2(38, 6), Vector2(76, 11)), o.life)
	if lock and not cam.is_position_behind(lock.position):
		var p := cam.unproject_position(lock.get_global_transform_interpolated().origin + Vector3(0, 0.8, 0))
		var k := 34.0 + 5.0 * sin(Time.get_ticks_msec() * 0.012)
		var c := Color("ff4a30")
		for i in 4:
			var a := PI / 4 + i * PI / 2
			hud.draw_arc(p, k, a - 0.45, a + 0.45, 10, Color(0, 0, 0, 0.45), 9, true)
			hud.draw_arc(p, k, a - 0.45, a + 0.45, 10, c, 5, true)
		hud.draw_circle(p, 4, c)
	# blindage du joueur, sous sa place
	hud.draw_texture_rect(Deco.icon("blindage"), Rect2(56, 250, 50, 50), false)
	_bar(Rect2(112, 264, 170, 22), main.car.life)

func _bar(r: Rect2, v: float) -> void:
	hud.draw_rect(r.grow(3), Color(0.08, 0.07, 0.12, 0.75))
	var c := Color("4fd06a") if v > 0.55 else Color("ffc42e") if v > 0.3 else Color("ff4a30")
	hud.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0.0, 1.0), r.size.y)), c)
