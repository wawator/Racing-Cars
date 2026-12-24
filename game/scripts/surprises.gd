class_name Surprises
extends Node3D
## Boîtes surprises : une rangée de trois à plusieurs endroits du circuit.
## Banane (posée derrière soi), ketchup (sur l'écran des autres), mousse (bouclier), popcorn (turbo).
## Chaque téléphone décide pour ses propres voitures et prévient les autres.

const KINDS := ["banane", "ketchup", "mousse", "popcorn"]
const FRONT := [0.45, 0.12, 0.33, 0.10]     # chances quand on est en tête…
const BACK := [0.12, 0.33, 0.15, 0.40]      # … et quand on est dernier

var main
var on := false
var boxes := []
var peels := {}                  # nom -> {pos, node, age, car}
var splat: Control
var _serial := 0
var _clock := 0.0
var _hidden := 0.0               # temps de ketchup restant sur l'écran
static var _box_mesh: ArrayMesh
static var _peel_mesh: ArrayMesh

func _ready() -> void:
	splat = Control.new()
	splat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	splat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	splat.visible = false

## Nouvelle course sur la carte en cours.
func reset(active: bool) -> void:
	on = active
	for b in boxes:
		b.node.queue_free()
	boxes.clear()
	for k in peels.keys():
		_drop(k)
	for c: Car in main.cars:
		c.clear_items()
	_hidden = 0.0
	splat.visible = false
	main.pads.item = ""
	main.pads.has_items = on
	if not on:
		return
	for i in main.track.info.boxes:
		for l: float in [-2.6, 0.0, 2.6]:
			var p: Vector2 = main.track.pts[i] + main.track.normal(i) * l
			var n := Models.part(self, _box(), _box_mat(), Vector3(p.x, 1.35, p.y), Vector3.ONE)
			boxes.append({"pos": p, "node": n, "wait": 0.0})

func _slot(c: Car) -> int:
	return main.net.cars_by_slot.find(c) if main.net.active else -1

func step(dt: float) -> void:
	if not on:
		return
	for b in boxes:
		b.wait = maxf(b.wait - dt, 0.0)
	for k in peels:
		peels[k].age += dt
	var order: Array[Car] = main.standings()
	for c: Car in main.field:
		if c.remote or c.alt > 1.2:
			continue
		for k in boxes.size():
			if boxes[k].wait <= 0.0 and c.pos.distance_to(boxes[k].pos) < 1.9:
				_open(k)
				main.net.tell(_slot(c), "boite", [k])
				if c.item == "":
					_give(c, float(order.find(c)) / maxf(order.size() - 1, 1))
		for k in peels.keys():
			var p: Dictionary = peels[k]
			if c.pos.distance_to(p.pos) < 1.5 and (p.car != c or p.age > 1.0):
				_drop(k)
				main.net.tell(_slot(c), "ecrase", [k])
				c.slip_up()
		if c.item != "" and (c != main.car or main.state == main.FINISH):
			_robot(c, dt, order)

func _give(c: Car, last: float) -> void:
	var r := randf()
	for i in KINDS.size():
		r -= lerpf(FRONT[i], BACK[i], last)
		if r <= 0.0 or i == KINDS.size() - 1:
			c.item = KINDS[i]
			break
	c.item_age = randf_range(-2.5, 0.0)
	if c == main.car:
		main.sfx.shot("box")
		main._buzz(20)
		main.pads.item = c.item

## Les robots gardent leur surprise un moment, puis s'en servent à propos.
func _robot(c: Car, dt: float, order: Array[Car]) -> void:
	c.item_age += dt
	if c.item_age < 1.5 or c.spin > 0.0:
		return
	var good := true
	if c.item == "banane":
		good = false
		for o in order:
			var d := c.pos - o.pos
			good = good or (o != c and d.length() < 14.0 and d.dot(Car.dir(c.heading)) > 1.5)
	elif c.item == "popcorn":
		good = not c.drifting and absf(main.track.curv[(c.idx + 20) % main.track.size()]) < 0.03
	elif c.item == "ketchup":
		good = order[0] != c
	if good or c.item_age > 8.0:
		use(c)

func use(c: Car) -> void:
	if not on or c.item == "" or c.spin > 0.0 or c.finish_time >= 0.0:
		return
	var it := c.item
	c.item = ""
	if c == main.car:
		main.pads.item = ""
		main._buzz(30)
	match it:
		"banane":
			var p := c.pos - Car.dir(c.heading) * 3.2
			_serial += 1
			var k := "%d-%d-%d" % [main.multiplayer.get_unique_id(), main.cars.find(c), _serial]
			_lay(k, p, c)
			main.net.tell(_slot(c), "peau", [k, p])
			_sound(c, "bubble")
		"ketchup":
			_squirt(c)
			main.net.tell(_slot(c), "ketchup")
		"mousse":
			c.shield = 8.0
			_sound(c, "bubble")
		"popcorn":
			c.popcorn = 2.4
			c.boost = maxf(c.boost, 2.4)
			_sound(c, "pop")

## On n'entend que ce qui se passe tout près.
func _sound(c: Car, n: String) -> void:
	if c.pos.distance_to(main.car.pos) < 22.0:
		main.sfx.shot(n)

func _squirt(from: Car) -> void:
	for c: Car in main.field:
		if c == from or c.remote or c.finish_time >= 0.0:
			continue
		if c.shield > 0.0:
			c.shield = 0.0
			_sound(c, "bubble")
		elif c == main.car and main.state != main.FINISH:
			_blind(from)
		else:
			c.sauce = 2.2

## Du ketchup plein l'écran, qui coule puis s'efface.
func _blind(from: Car) -> void:
	_hidden = 3.6
	main.sfx.shot("splat")
	main._buzz(60)
	main._flash("KETCHUP !\n%s" % from.label, 1.4)
	for n in splat.get_children():
		n.queue_free()
	var sz := splat.size
	for q in [[0.29, 0.36, 380], [0.68, 0.27, 430], [0.50, 0.70, 300], [0.84, 0.72, 280]]:
		var r := TextureRect.new()
		r.texture = Deco.icon("tache")
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.size = Vector2.ONE * q[2] * randf_range(0.85, 1.1)
		r.pivot_offset = r.size / 2
		r.rotation = randf_range(-0.5, 0.5)
		r.position = sz * Vector2(q[0] + randf_range(-0.05, 0.05), q[1]) - r.size / 2
		splat.add_child(r)
	splat.visible = true

func _process(dt: float) -> void:
	_clock += dt
	for i in boxes.size():
		var n: Node3D = boxes[i].node
		var s := move_toward(n.scale.x, 1.0 if boxes[i].wait <= 0.0 else 0.001, dt * 6.0)
		n.visible = s > 0.01
		n.scale = Vector3.ONE * s
		n.rotation.y = _clock * 1.6 + i
		n.position.y = 1.35 + 0.18 * sin(_clock * 2.6 + i)
	if _hidden > 0.0:
		_hidden -= dt
		splat.modulate.a = clampf(_hidden / 1.1, 0.0, 1.0)
		for r: Control in splat.get_children():
			r.position.y += dt * 16.0
		if _hidden <= 0.0 or main.state != main.RACE and main.state != main.PAUSE:
			_hidden = 0.0
			splat.visible = false

## Message d'un autre téléphone.
func heard(slot: int, what: String, data: Array) -> void:
	if not on or slot >= main.net.cars_by_slot.size():
		return
	var c: Car = main.net.cars_by_slot[slot]
	match what:
		"boite":
			if data.size() == 1 and data[0] is int and data[0] >= 0 and data[0] < boxes.size():
				_open(data[0])
		"peau":
			if data.size() == 2 and data[0] is String and data[1] is Vector2 and data[1].is_finite() and peels.size() < 40:
				_lay(data[0], data[1], c)
		"ecrase":
			if data.size() == 1 and data[0] is String:
				_drop(data[0])
		"ketchup":
			_squirt(c)

func _open(k: int) -> void:
	boxes[k].wait = 1.6

func _lay(k: String, p: Vector2, c: Car) -> void:
	_drop(k)
	var n := Models.part(self, _peel(), Models.mat(Color("ffd21f"), 0.45), Vector3(p.x, 0.16, p.y), Vector3.ONE, Vector3(0, p.x, 0))
	peels[k] = {"pos": p, "node": n, "age": 0.0, "car": c}

func _drop(k: String) -> void:
	if peels.has(k):
		peels[k].node.queue_free()
		peels.erase(k)

# ---------------------------------------------------------------- formes

static func _box_mat() -> StandardMaterial3D:
	return Scenery.skin("surprise", 0.35)

## Cube dont chaque face montre l'image entière.
static func _box() -> ArrayMesh:
	if _box_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var q := QuadMesh.new()
		q.size = Vector2(1.7, 1.7)
		for k in 4:
			var b := Basis(Vector3.UP, k * PI / 2)
			st.append_from(q, 0, Transform3D(b, b.z * 0.85))
		for s: float in [-1.0, 1.0]:
			var b := Basis(Vector3.RIGHT, s * PI / 2)
			st.append_from(q, 0, Transform3D(b, b.z * 0.85))
		_box_mesh = st.commit()
	return _box_mesh

## Peau de banane : quatre pans retombants autour d'un bout dressé.
static func _peel() -> ArrayMesh:
	if _peel_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var leaf := SphereMesh.new()
		leaf.radius = 0.5
		leaf.height = 1.0
		leaf.radial_segments = 10
		leaf.rings = 5
		for k in 4:
			var b := Basis(Vector3.UP, k * TAU / 4 + 0.4) * Basis(Vector3.RIGHT, 0.28)
			st.append_from(leaf, 0, Transform3D(b.scaled_local(Vector3(0.55, 0.14, 1.35)), b * Vector3(0, 0.12, 0.62)))
		st.append_from(leaf, 0, Transform3D(Basis(Vector3.BACK, 0.25).scaled_local(Vector3(0.34, 1.1, 0.34)), Vector3(0, 0.55, 0)))
		_peel_mesh = st.commit()
	return _peel_mesh
