extends Node3D
## Course en 3 tours (robots ou amis en Wi-Fi), contre-la-montre, menu de réglages.

enum { MENU, COUNT, RACE, PAUSE, FINISH, LOBBY, GARAGE, SETTINGS, PODIUM, CUP }
const LAPS := 3
const LEVELS := ["FACILE", "NORMAL", "DIFFICILE"]
const PACE := [0.86, 0.94, 0.965]      # vitesse des adversaires / vitesse du joueur
const SAVE := "user://reglages.cfg"
const DEFAULTS := {"vitesse": 20.0, "direction": 2.0, "glisse": 1.5, "zoom": 1.2, "recul": 1.0, "derriere": true, "boutons": false,
	"commandes_y": 0.7, "course_pouce": 100.0, "son": true, "musique": true, "niveau": 1,
	"carte": "cuisine", "surprises": true, "armes": true}

var cfg := DEFAULTS.duplicate()
var best := 0.0                   # record de la carte en cours
var bests := {}
var surprises: Surprises
var coins: Coins
var weapons: Weapons
var podium: Podium
var cup := Cup.new()              # championnat
var _finale := false              # podium du championnat, et non d'une course
var _cup_ui: CupUi
var purse := 0                    # pièces en poche
var owned := {}                   # articles débloqués, voir shop.gd
var _paid := true                 # bonus d'arrivée déjà donné
var _won := 0
var _bonus := 0
var _over := 0.0                  # temps écoulé depuis l'arrivée du joueur
var _purse: HBoxContainer
var _gain: Label
var _last_honk := 0
var _worlds := {}                 # cartes déjà construites
var _scene: Scenery
var garage := {}                  # apparence enregistrée de chaque voiture
var chosen := "citadine"
var base_speed := 20.0
var state := MENU
var track: Track
var car: Car
var pads: Pads
var sfx: Sfx
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var cars: Array[Car] = []         # cars[0] est le joueur
var ais: Array[Ai] = []
var field: Array[Car] = []        # voitures engagées dans la course
var net: Net
var solo := false                 # contre-la-montre
var race_time := 0.0
var rank := 1
var count := 0.0
var lap_time := 0.0
var lap := 1
var _net_tick := 0
var _yaw := 0.0
var _focus := Vector3.ZERO
var _shake := 0.0

var _time: Label
var _info: Label
var _big: Label
var _rank: Label
var _map: Minimap
var _results: PanelContainer
var _rows: Array[Label] = []
var _title: Label
var _again: Button
var _wait: Label
var _garage: GarageUi
var _home: Home
var _home_t := 0.0
var _hop: Tween
var _restart: Button
var _leave: Button
var _panel_title: Label
var _orbit := 0.6
var _touching := 0.0
var _lobby: PanelContainer
var _lobby_title: Label
var _lobby_note: Label
var _lobby_list: VBoxContainer
var _lobby_create: Button
var _lobby_start: Button
var _lobby_robots: Button
var _lobby_map: Button
var _lobby_back: Button
var _lobby_manual: HBoxContainer
var _panel: PanelContainer
var _resume: Button
var _level: Button
var _pause: Button
var _sliders := {}

func _ready() -> void:
	Deco.install_font()
	_load()
	_world()
	_use_map(cfg.carte)
	car = Car.new()
	car.track = track
	add_child(car)
	cars.append(car)
	ais.append(Ai.new(car))
	for i in 3:
		var c := Car.new()
		c.track = track
		add_child(c)
		cars.append(c)
		ais.append(Ai.new(c, [1.4, -1.4, 0.0][i]))
	sfx = Sfx.new()
	add_child(sfx)
	net = Net.new()
	net.name = "Net"
	add_child(net)
	net.lobby_changed.connect(func(): _fill_lobby())
	net.found_changed.connect(func(): _fill_lobby())
	net.started.connect(_net_race)
	net.event.connect(func(s, w, d):
		if w in ["tir", "touche"]:
			weapons.heard(s, w, d)
		elif w != "klaxon":
			surprises.heard(s, w, d)
		elif s < net.cars_by_slot.size() and (state == PODIUM or net.cars_by_slot[s].pos.distance_to(car.pos) < 40.0):
			sfx.honk(net.cars_by_slot[s].look))
	net.taken_over.connect(_net_takeover)
	net.closed.connect(func(why):
		_lobby_note.text = why
		_open_lobby(false))
	car.boosted.connect(func(_l): sfx.shot("boost"); _buzz(45))
	car.level_up.connect(func(l): sfx.shot("level%d" % l); _buzz(14))
	car.bumped.connect(func(s): sfx.shot("bump", randf_range(0.92, 1.12)); _buzz(25); _shake = minf(s * 0.04, 0.4))
	car.landed.connect(func(_v): sfx.shot("bump", 0.75); _buzz(30); _shake = 0.25)
	car.spun.connect(func(): sfx.shot("slip"); _buzz(80))
	surprises = Surprises.new()
	surprises.main = self
	add_child(surprises)
	weapons = Weapons.new()
	weapons.main = self
	add_child(weapons)
	coins = Coins.new()
	coins.main = self
	add_child(coins)
	podium = Podium.new()
	podium.main = self
	add_child(podium)
	_ui()
	_apply_cfg()
	_grid(true)
	if Ordi.here():
		add_child(Ordi.new(self))

func _buzz(ms: int) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

func _world() -> void:
	var e := Environment.new()
	env = e
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("9cc4bd")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("cfdcf5")
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_color = Color("ffe7c2")
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 95.0
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 38
	cam.far = 600
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)

## Change de carte ; chacune n'est construite qu'une fois.
func _use_map(m: String) -> void:
	if not Track.MAPS.has(m):
		m = "cuisine"
	if track and track.map == m:
		return
	if not _worlds.has(m):
		var t := Track.new(m)
		var s: Scenery
		match m:
			"jardin": s = Garden.new()
			"bain": s = Bathroom.new()
			"chambre": s = Bedroom.new()
			_: s = Scenery.new()
		s.main = self
		add_child(t)
		add_child(s)
		_worlds[m] = [t, s]
	for k in _worlds:
		for n: Node3D in _worlds[k]:
			n.visible = k == m
			n.process_mode = Node.PROCESS_MODE_INHERIT if k == m else Node.PROCESS_MODE_DISABLED
	track = _worlds[m][0]
	_scene = _worlds[m][1]
	env.background_color = _scene.sky()
	light()
	best = bests.get(m, 0.0)
	for c in cars:
		c.track = track
		c.idx = 0
		c.wipe_skids()
	if _map:
		_map.set_track(track)

## Le décor laisse la place au podium, puis revient.
func show_world(yes: bool) -> void:
	for n: Node3D in [track, _scene, surprises, weapons]:
		n.visible = yes
	coins.visible = yes and coins.on
	for c in cars:
		c.wipe_skids()
	if yes:
		env.background_color = _scene.sky()
		light()

## Ambiance de la carte : plein jour, ou chambre éclairée par la veilleuse.
var power := [0.95, 0.42]
func light() -> void:
	var m := _scene.mood()
	sun.light_color = m[0]
	sun.light_energy = power[0] * m[1]
	env.ambient_light_color = m[2]
	env.ambient_light_energy = power[1] * m[3]

## Choix de la carte à l'accueil.
func next_map() -> void:
	var l := Track.MAPS.keys()
	cfg.carte = l[(l.find(cfg.carte) + 1) % l.size()]
	_grid(state == MENU)
	_save()
	sfx.shot("beep")

# ---------------------------------------------------------------- course

## Grille de départ : le joueur part dernier, à lui de remonter.
func _grid(front := false) -> void:
	_use_map(cup.map() if cup.on else cfg.carte)
	var order: Array[Car] = [car]
	if front:
		order = [car, cars[1], cars[2], cars[3]]   # à l'accueil, le joueur est en vedette
	elif not solo:
		order = [cars[1], cars[2], cars[3], car]
		if cup.on and cup.step > 0:
			# au championnat, le mieux classé part derrière
			order.assign(cup.order().map(func(i): return cars[i]))
			order.reverse()
	# trois adversaires différents à chaque course
	var rivals := Models.KINDS.duplicate()
	rivals.erase(chosen)
	if not front:
		rivals.shuffle()
	for i in 4:
		cars[i].remote = false
		cars[i].set_look(garage[chosen] if i == 0 else cup.looks[i - 1] if cup.on else Models.clean({"kind": rivals[i - 1]}) if front else Models.robot(rivals[i - 1]))
		cars[i].set_label("toi" if i == 0 else Models.NAMES[cars[i].kind], false)
	_fun = cfg.surprises and not front
	_armed = cfg.armes and not front
	_apply_cfg()
	_line_up(order)

var _fun := true
var _armed := true
func _line_up(order: Array[Car]) -> void:
	field = order
	for c in cars:
		c.visible = c in order
	_finale = false
	for slot in order.size():
		var c := order[slot]
		c.place(track.size() - 8 - slot * 6, 0.0 if order.size() == 1 else (2.0 if slot % 2 == 0 else -2.0))
		c.progress = c.idx - track.size()
		c.finish_time = -1.0
	rank = 1 + order.find(car)
	lap = 1
	lap_time = 0.0
	race_time = 0.0
	surprises.reset(_fun and not solo)
	weapons.reset(_armed and not solo)
	coins.reset(_racing_next)
	_paid = not coins.on
	_over = 0.0
	_snap_camera()

## Klaxon du joueur, entendu aussi par les amis proches.
func honk_race() -> void:
	if Time.get_ticks_msec() - _last_honk < 450:
		return
	_last_honk = Time.get_ticks_msec()
	sfx.honk(car.look)
	if net.active:
		net.tell(net.cars_by_slot.find(car), "klaxon")

var _loot: HBoxContainer             # pièces de la course, en haut à gauche
var _racing_next := false         # vrai : on prépare une vraie course, avec des pièces
func start_race(alone := false, league := false) -> void:
	net.leave()
	cup.on = league
	solo = alone
	_racing_next = not alone
	_grid()
	_racing_next = false
	_countdown()

# ---------------------------------------------------------------- championnat

func open_cup() -> void:
	if cup.live and cup.done():
		_cup_final()
		return
	net.leave()
	solo = false
	cup.on = cup.live
	_grid(true)
	# on présente déjà le décor de la prochaine course
	if not cup.live:
		_use_map(Cup.maps()[0])
		_line_up(field)
	_set_state(CUP)
	_cup_ui.refresh()

func cup_race() -> void:
	if not cup.live:
		cup.begin(cfg.niveau, chosen)
	start_race(false, true)

## Après la quatrième course : podium du classement général.
func _cup_final() -> void:
	podium.close()
	cup.on = true
	_grid(true)
	var l: Array[Car] = []
	l.assign(cup.order().map(func(i): return cars[i]))
	rank = cup.rank()
	_finale = true
	cup.live = false
	podium.open(l, cup.level)
	_set_state(PODIUM)
	_fill_results()
	_cheer()

func level() -> int:
	return cup.level if cup.on else int(cfg.niveau)

func _countdown() -> void:
	pads.release_all()
	count = 3.0
	sfx.shot("beep")
	_set_state(COUNT)

# ---------------------------------------------------------------- Wi-Fi

## Même course sur tous les téléphones : l'hôte envoie la grille et la vitesse.
func _net_race(roster: Array, speed: float, _n: int, map: String, fun: bool, guns: bool) -> void:
	solo = false
	cup.on = false
	_fun = fun
	_armed = guns
	_use_map(map)
	var me := multiplayer.get_unique_id()
	var order: Array[Car] = []
	var next := 1
	for e in roster:
		var c := car
		if e.peer != me or e.robot:
			c = cars[next]
			next += 1
		c.set_look(Models.clean(e.look))
		c.remote = e.peer != me
		c.set_label("toi" if c == car else str(e.name), c != car and not e.robot)
		order.append(c)
	base_speed = speed
	_apply_cfg()
	net.cars_by_slot = order
	_racing_next = true
	_line_up(order)
	_racing_next = false
	_countdown()

## Un joueur est parti : l'hôte confie sa voiture à un robot.
func _net_takeover(slot: int) -> void:
	var c := net.cars_by_slot[slot]
	c.set_label(c.label + " (robot)", false)
	c.remote = not net.hosting

func _net_send() -> void:
	var me := multiplayer.get_unique_id()
	for slot in net.roster.size():
		if net.roster[slot].peer == me:
			net.send(slot, net.cars_by_slot[slot].pack())

func _open_lobby(clear := true) -> void:
	if clear:
		_lobby_note.text = "Tous les téléphones doivent être sur le même Wi-Fi."
	cup.on = false
	net.my_look = garage[chosen]
	net.search(not net.active)
	if state != MENU:
		solo = false
		_grid()
	_set_state(LOBBY)
	_fill_lobby()

func _join(ip: String) -> void:
	_lobby_note.text = "Connexion…"
	if not net.join(ip.strip_edges()):
		_lobby_note.text = "Adresse invalide"
		net.search(true)
	_fill_lobby()

func _fill_lobby() -> void:
	if _lobby == null:
		return
	for c in _lobby_list.get_children():
		_lobby_list.remove_child(c)
		c.queue_free()
	_lobby_create.visible = not net.active
	_lobby_manual.visible = not net.active
	_lobby_start.visible = net.hosting
	_lobby_robots.visible = net.hosting
	_lobby_map.visible = net.hosting
	_lobby_map.text = "Carte  :  " + Track.MAPS[cfg.carte].name
	_lobby_back.text = "Quitter la partie" if net.active else "Retour"
	_again.visible = not net.active or net.hosting
	_again.text = "Rejouer" if not net.active else "Relancer pour tout le monde"
	if net.active:
		_lobby_title.text = "Salon : %d / 4 joueurs" % net.players.size()
		for id in net.players:
			var l := _label(30, _lobby_list)
			l.add_theme_constant_override("outline_size", 0)
			l.text = "•  " + str(net.players[id]) + ("   (hôte)" if id == 1 else "") + ("   ← toi" if id == multiplayer.get_unique_id() else "")
		if net.hosting:
			var ips := Net.local_ips()
			_lobby_note.text = "Adresse de cette partie : " + ips[0] if not ips.is_empty() else "Adresse introuvable : vérifie que le Wi-Fi est bien activé."
		elif net.players.size() > 0:
			_lobby_note.text = "Connecté ! L'hôte va lancer la course."
	else:
		_lobby_title.text = "Jouer en Wi-Fi"
		if net.found.is_empty():
			var l := _label(26, _lobby_list)
			l.add_theme_constant_override("outline_size", 0)
			l.text = "Recherche de parties…"
		for ip in net.found:
			var f: Dictionary = net.found[ip]
			var b := _button("Rejoindre  %s   (%d/4)" % [f.name, f.players], Color("2f9e5b") if f.open else Color("4d4d61"), _join.bind(ip))
			b.disabled = not f.open
			_lobby_list.add_child(b)

func _set_state(s: int) -> void:
	if s != PODIUM:
		podium.close()
	state = s
	var hud := s == COUNT or s == RACE
	_home.visible = s == MENU
	_panel.visible = s == PAUSE or s == SETTINGS
	_panel_title.text = "PAUSE" if s == PAUSE else "RÉGLAGES"
	_leave.text = "Accueil" if s == PAUSE else "Retour"
	_restart.visible = s == PAUSE and not net.active
	# contre les robots, on file au podium ; à plusieurs, on attend les amis devant le classement
	_results.visible = s == PODIUM or s == FINISH and net.active
	_cup_ui.visible = s == CUP
	_purse.visible = s in [MENU, GARAGE, PODIUM, CUP]
	_purse.position.x = 60 if not s in [MENU, CUP] else get_viewport().get_visible_rect().size.x - 250
	_lobby.visible = s == LOBBY
	_garage.visible = s == GARAGE
	_again.visible = not net.active or net.hosting
	_again.text = "Rejouer" if not net.active else "Relancer pour tout le monde"
	if cup.on:
		_again.text = "Nouveau championnat" if _finale else "Voir le podium final" if cup.done() else "Continuer"
	_level.disabled = cup.on
	_level.text = "Adversaires  :  " + LEVELS[level()]
	_wait.visible = net.active and not net.hosting
	net.racing = net.active and (hud or s == PAUSE)
	_resume.visible = s == PAUSE
	for n: CanvasItem in [_pause, _time, _info, _map]:
		n.visible = hud
	_rank.visible = hud and not solo
	_loot.visible = hud and coins.on
	pads.active = hud
	_sing()
	if not hud:
		_save()
		pads.release_all()
		_big.text = ""

func _physics_process(dt: float) -> void:
	match state:
		COUNT, PAUSE when state == COUNT or net.active and count > 0.0:
			var before := ceili(count)
			count -= dt
			if count <= 0.0:
				if state == COUNT:
					_set_state(RACE)
				sfx.shot("go")
				_flash("GO !", 0.7)
			else:
				_big.text = str(ceili(count))
				if ceili(count) != before:
					sfx.shot("count")
		RACE:
			_race(dt)
		FINISH:
			_over += dt
			# seul contre les robots, la fin de leur course défile en accéléré
			for k in 1 if net.active or _over < 1.5 else 5:
				_race(dt)
			_finish_line()
		PODIUM:
			# un ami attend peut-être encore notre temps d'arrivée
			_net_tick += 1
			if net.active and _net_tick % 12 == 0:
				_net_send()
		PAUSE:
			# à plusieurs, la course continue pour les autres
			if net.active:
				_race(dt)
	sfx.drive(car.speed, car.drifting, bool(cfg.son) and (state == RACE or state == COUNT))

func _race(dt: float) -> void:
	race_time += dt
	lap_time += dt
	var movers := track.movers(race_time)
	track.hazards.assign(movers)
	for k in surprises.peels:
		track.hazards.append(surprises.peels[k].pos)
	var lead := car.progress
	if net.active:
		for i in net.roster.size():
			if not net.roster[i].robot:
				lead = maxf(lead, net.cars_by_slot[i].progress)
	for i in 4:
		var c := cars[i]
		if not c in field:
			continue
		if c.remote:
			c.net_step(dt)
			continue
		if i == 0 and state != FINISH:
			c.step(dt, pads.steer(), pads.drift())
		else:
			# un peu d'élastique : la course reste serrée devant comme derrière
			if i > 0:
				var gap := (lead - c.progress) * Track.STEP
				var spread: float = [0.0, 0.015, 0.0, -0.015][i]
				c.top_speed = base_speed * (PACE[level()] + spread + clampf(gap / 45.0, -1, 1) * 0.05)
			ais[i].think(race_time, field)
			c.step(dt, ais[i].steer, ais[i].drift)
		for m in movers:
			c.bonk(m, 2.3)
		if c.wrong_time > 1.6:
			c.place(c.idx)
	for i in field.size():
		for j in range(i + 1, field.size()):
			Car.collide(field[i], field[j])
	surprises.step(dt)
	weapons.step(dt)
	coins.step(dt)
	for c in field:
		if not solo and not c.remote and c.finish_time < 0.0 and c.progress >= LAPS * track.size():
			c.finish_time = race_time
	rank = 1 + standings().find(car)
	if state == FINISH:
		_fill_results()
	else:
		_laps()
	if net.active:
		_net_tick += 1
		if _net_tick % 4 == 0:
			_net_send()

## Voitures classées : d'abord celles arrivées, puis les plus avancées.
func standings() -> Array[Car]:
	var l := field.duplicate()
	l.sort_custom(func(a: Car, b: Car):
		if a.finish_time >= 0.0 and b.finish_time >= 0.0:
			return a.finish_time < b.finish_time
		if a.finish_time >= 0.0 or b.finish_time >= 0.0:
			return a.finish_time >= 0.0
		return a.progress > b.progress)
	return l

func _laps() -> void:
	if car.progress < lap * track.size():
		return
	var txt := "Tour %d   %s" % [lap, fmt(lap_time)]
	# avec les surprises, le chrono ne compte pas
	if (solo or not surprises.on and not weapons.on) and (best <= 0.0 or lap_time < best):
		best = lap_time
		_save()
		txt = "MEILLEUR TOUR   " + fmt(lap_time)
		sfx.shot("best")
	if not solo and lap == LAPS:
		sfx.shot("best")
		_buzz(120)
		_set_state(FINISH)
		_fill_results()
		_big.text = "VICTOIRE !" if rank == 1 else "%s à l'arrivée !" % place_name(rank)
		return
	lap += 1
	lap_time = 0.0
	if not solo and lap == LAPS:
		_sing()
		txt = "DERNIER TOUR !"
	_flash(txt, 2.0)

## Tout le monde est arrivé : place à la fête.
func _finish_line() -> void:
	if _over < 1.8 or not podium:
		return
	if not net.active and _over > 6.0:
		# trop loin derrière : on estime son temps au lieu de faire attendre
		_estimate()
	for c in field:
		if c.finish_time < 0.0:
			return
	rank = 1 + standings().find(car)
	_reward()
	podium.open(standings())
	_set_state(PODIUM)
	_fill_results()
	_cheer()

## Temps probable des voitures encore en piste.
func _estimate() -> void:
	for c in standings():
		if c.finish_time < 0.0:
			c.finish_time = race_time + maxf(LAPS * track.size() - c.progress, 1.0) * Track.STEP / (c.top_speed * 0.9)

func _cheer() -> void:
	sfx.shot("win" if rank == 1 else "end")
	sfx.shot("crowd")
	if rank == 1:
		get_tree().create_timer(1.6).timeout.connect(func():
			if state == PODIUM: sfx.honk(car.look))

## La musique : discrète dans les menus, plus vive au dernier tour, muette pendant la fanfare.
func _sing() -> void:
	var on: bool = cfg.son and cfg.musique
	var last: bool = state in [RACE, PAUSE] and not solo and lap == LAPS
	sfx.sing(on and state != PODIUM, -13.0 if state in [RACE, COUNT, FINISH] else -20.0, 1.06 if last else 1.0)

func _reward() -> void:
	if _paid:
		return
	_paid = true
	_won = coins.won
	_bonus = Shop.bonus(rank, level())
	purse += _bonus
	if cup.on:
		cup.record(standings().map(func(c): return cars.find(c)))
		if cup.done():
			purse += cup.prize()
	_save()

static func place_name(r: int) -> String:
	return "1er" if r == 1 else "%de" % r

func _fill_final() -> void:
	_title.text = "CHAMPION !" if rank == 1 else "%s du championnat" % place_name(rank)
	var l := cup.order()
	for i in 4:
		var c: Car = cars[l[i]]
		_rows[i].get_parent().visible = true
		_rows[i].text = "%s%s    %d points" % [Models.NAMES[c.kind], "  (toi)" if c == car else "", cup.points[l[i]]]
		_rows[i].add_theme_color_override("font_color", Color("ffb066") if c == car else Color.WHITE)
	_gain.get_parent().visible = true
	_gain.text = "+%d de prime" % cup.prize()

func _fill_results() -> void:
	if _finale:
		_fill_final()
		return
	var l := standings()
	_title.text = "VICTOIRE !" if rank == 1 else ("%s, on remet ça ?" if rank == l.size() else "%s, bien joué !") % place_name(rank)
	if cup.on and state == PODIUM:
		_title.text = "Course %d sur 4  :  %s" % [cup.step, place_name(rank)]
	for i in 4:
		_rows[i].get_parent().visible = i < l.size()
		if i >= l.size():
			continue
		var c := l[i]
		_rows[i].text = "%s%s    %s" % [Models.NAMES[c.kind] if c == car else c.label, "  (toi)" if c == car else "",
			fmt(c.finish_time) if c.finish_time >= 0.0 else "en course…"]
		if cup.on and state == PODIUM:
			_rows[i].text += "    +%d" % Cup.POINTS[i]
		_rows[i].add_theme_color_override("font_color", Color("ffb066") if c == car else Color.WHITE)
	_gain.get_parent().visible = state == PODIUM
	_gain.text = "+%d ramassées   +%d d'arrivée" % [_won, _bonus]

static func fmt(t: float) -> String:
	return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]

func _flash(t: String, sec: float) -> void:
	_big.text = t
	get_tree().create_timer(sec).timeout.connect(func():
		if _big.text == t:
			_big.text = "")

# ---------------------------------------------------------------- caméra

func _to_menu() -> void:
	if state == FINISH:
		if not net.active: _estimate()
		rank = 1 + standings().find(car)
		_reward()
	net.leave()
	cup.on = false
	solo = false
	_grid(true)
	_set_state(MENU)

## Vue de l'accueil : la voiture du joueur de trois quarts, à droite des boutons.
func _home_view(dt: float) -> void:
	_home_t += dt
	var p := car.position + Vector3(0, 1.1, 0)
	cam.fov = 34.0
	cam.h_offset = -2.3
	cam.position = p + Vector3(0, 1.5, 9.0).rotated(Vector3.UP, car.vel_angle + 0.62 + sin(_home_t * 0.35) * 0.22)
	cam.look_at(p)

## La voiture saute et klaxonne quand on la touche à l'accueil.
func honk() -> void:
	if _hop and _hop.is_running():
		return
	sfx.honk(car.look)
	_buzz(20)
	_hop = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var b := car._body
	for h: float in [0.9, 0.35]:
		_hop.tween_property(b, "position:y", h, 0.09 + h * 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_hop.tween_property(b, "position:y", 0.0, 0.09 + h * 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func _snap_camera() -> void:
	_focus = Vector3(car.pos.x, 0, car.pos.y)
	_yaw = car.vel_angle + PI if cfg.derriere else 0.0
	_spot = Vector2.INF
	_lift = 0.0
	if cfg.derriere:
		cam.fov = 58.0

func open_garage() -> void:
	solo = true
	_grid()
	_orbit = _yaw + 2.6
	_set_state(GARAGE)
	_garage.open()

func has(key: String, i: int) -> bool:
	return Shop.price(key, i) == 0 or owned.has(Shop.id(key, i))

## Achat au garage ; faux s'il manque des pièces.
func buy(key: String, i: int) -> bool:
	if has(key, i) or purse < Shop.price(key, i):
		return false
	purse -= Shop.price(key, i)
	owned[Shop.id(key, i)] = true
	_save()
	return true

## Appelé par le garage à chaque changement.
func set_look(l: Dictionary) -> void:
	chosen = l.kind
	garage[chosen] = Models.clean(l)
	car.set_look(garage[chosen])
	_apply_cfg()

func _unhandled_input(e: InputEvent) -> void:
	if state == MENU and e is InputEventMouseButton and e.pressed and e.position.x > get_viewport().get_visible_rect().size.x * 0.45:
		honk()
	if state == GARAGE and (e is InputEventScreenDrag or (e is InputEventMouseMotion and e.button_mask & 1 and not DisplayServer.is_touchscreen_available())):
		_orbit -= e.relative.x * 0.008
		_touching = 2.0

func _garage_view(dt: float) -> void:
	_touching = maxf(_touching - dt, 0.0)
	if _touching == 0.0:
		_orbit += dt * 0.35
	var p := car.position + Vector3(0, 1.0, 0)
	cam.fov = 34.0
	cam.h_offset = 2.1       # la voiture à gauche, les choix à droite
	cam.position = p + Vector3(0, 3.0, 9.5).rotated(Vector3.UP, _orbit)
	cam.look_at(p)

func _process(dt: float) -> void:
	(_purse.get_child(1) as Label).text = str(purse)
	if state in [MENU, SETTINGS, CUP]:
		_home_view(dt)
		return
	if state == GARAGE:
		_garage_view(dt)
		return
	if state == PODIUM:
		podium.view(cam)
		return
	cam.h_offset = 0.0
	var p := car.get_global_transform_interpolated().origin
	p.y = 0
	# à l'arrêt en pause, la caméra se recentre au lieu d'anticiper
	var v := Car.dir(car.vel_angle) * (0.0 if state == PAUSE and not net.active else car.speed)
	var want := p + Vector3(v.x, 0, v.y) * 0.22
	_focus = _focus.lerp(want, 1.0 - exp(-7.0 * dt))
	_yaw = lerp_angle(_yaw, car.vel_angle + PI if cfg.derriere else 0.0, 1.0 - exp(-(4.5 if cfg.derriere else 3.5) * dt))
	_shake = move_toward(_shake, 0.0, dt * 1.5)
	if cfg.derriere:
		_chase(dt)
		_hud()
		return
	var off := Vector3(0, 23, 15) * float(cfg.zoom) * float(cfg.recul)
	cam.position = _focus + off.rotated(Vector3.UP, _yaw) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * _shake
	cam.look_at(_focus - Vector3(0, 0, 1).rotated(Vector3.UP, _yaw) * 1.5)
	cam.fov = lerpf(cam.fov, 42.0 if car.boost > 0.0 else 38.0, 1.0 - exp(-6.0 * dt))
	_hud()

func _hud() -> void:
	_time.text = fmt(lap_time)
	_info.text = "Tour %s    Record %s" % [str(lap) if solo else "%d/%d" % [lap, LAPS], fmt(best) if best > 0.0 else "--"]
	_rank.text = "%s / %d" % [place_name(rank), field.size()]
	(_loot.get_child(1) as Label).text = str(coins.won)


## Caméra de poursuite, basse, derrière la voiture. Elle reste au-dessus de la piste,
## pour qu'aucun objet du décor ne passe devant.
var _lift := 0.0
var _spot := Vector2.INF
func _chase(dt: float) -> void:
	var t := car.get_global_transform_interpolated().origin
	var far := 7.6 * float(cfg.recul)
	_lift = lerpf(_lift, car.alt, 1.0 - exp(-5.0 * dt))
	var p := Vector2(t.x, t.z) if car.ko <= 0.0 else car.pos
	var back := Car.dir(_yaw)
	var want := p + back * far * (1.0 + 0.012 * car.speed)
	var i := track.nearest(want, car.idx, 40)
	var side := (want - track.pts[i]).dot(track.normal(i))
	want -= track.normal(i) * (side - clampf(side, -Track.WALL - 0.5, Track.WALL + 0.5))
	# dans une épingle, elle ne se colle pas à la voiture
	if want.distance_to(p) < far * 0.85:
		want = p + (want - p).normalized() * far * 0.85
	# seul l'écart à la voiture est lissé : elle ne s'éloigne pas en accélérant
	_spot = want - p if _spot == Vector2.INF else _spot.lerp(want - p, 1.0 - exp(-9.0 * dt))
	_spot = _spot.limit_length(far * 1.6) if _spot.length() > far * 0.85 else _spot.normalized() * far * 0.85
	var jolt := Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * _shake * 0.5
	cam.position = Vector3(p.x + _spot.x, 3.8 * float(cfg.recul) + _lift * 0.8, p.y + _spot.y) + jolt
	var see := p - back * 5.5
	cam.look_at(Vector3(see.x, 1.15 + _lift * 0.8, see.y))
	cam.fov = lerpf(cam.fov, 68.0 if car.boost > 0.0 else 58.0, 1.0 - exp(-6.0 * dt))

# ---------------------------------------------------------------- interface

func _label(sz: int, parent: Node) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.1, 0.16))
	l.add_theme_constant_override("outline_size", int(sz * 0.3))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _image(p: Node, icon: String, sz: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Deco.icon(icon)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.custom_minimum_size = Vector2.ONE * sz
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(r)
	return r

## Une pièce suivie d'un nombre.
func _coin_line(p: Node, sz: float) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	_image(h, "piece", sz)
	var l := _label(int(sz * 0.72), h)
	l.add_theme_color_override("font_color", Color("ffd35a"))
	return h

func _style(c: Color, r := 22) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_content_margin_all(14)
	return s

func _button(t: String, c: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 30)
	if not Deco.dress(b, c):
		b.add_theme_stylebox_override("normal", _style(c))
		b.add_theme_stylebox_override("hover", _style(c))
		b.add_theme_stylebox_override("pressed", _style(c.darkened(0.2)))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

func _ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(weapons.hud)
	ui.add_child(surprises.splat)
	pads = Pads.new()
	pads.car = car
	pads.used.connect(func(): surprises.use(car))
	pads.honked.connect(honk_race)
	ui.add_child(pads)
	_time = _label(52, ui)
	_time.position = Vector2(60, 18)
	_info = _label(26, ui)
	_info.position = Vector2(62, 84)
	_big = _label(84, ui)
	_big.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_big.offset_top = 130
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause = _button("II", Color(0.1, 0.1, 0.15, 0.55), func(): _set_state(PAUSE))
	_pause.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_pause.offset_left = -140
	_pause.offset_right = -60
	_pause.offset_top = 24
	_pause.offset_bottom = 98
	ui.add_child(_pause)

	_rank = _label(60, ui)
	_rank.position = Vector2(60, 120)
	_rank.add_theme_color_override("font_color", Color("ffd35a"))
	_loot = _coin_line(ui, 40)
	_loot.position = Vector2(60, 200)
	_map = Minimap.new()
	_map.track = track
	_map.cars = cars
	ui.add_child(_map)
	_map.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_map.offset_left = -360
	_map.offset_top = 22

	_results = PanelContainer.new()
	_results.add_theme_stylebox_override("panel", _style(Color(0.12, 0.11, 0.17, 0.93), 30))
	ui.add_child(_results)
	_results.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_results.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_results.offset_right = -50
	_results.grow_vertical = Control.GROW_DIRECTION_BOTH
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 14)
	rv.custom_minimum_size.x = 580
	_results.add_child(rv)
	_title = _label(56, rv)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in 4:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		rv.add_child(h)
		if i < 3:
			_image(h, ["or", "argent", "bronze"][i], 58)
		else:
			var four := _label(30, h)
			four.text = "4e"
			four.custom_minimum_size.x = 58
			four.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var l := _label(29, h)
		l.add_theme_constant_override("outline_size", 0)
		_rows.append(l)
	var gh := _coin_line(rv, 48)
	gh.alignment = BoxContainer.ALIGNMENT_CENTER
	_gain = gh.get_child(1)
	_gain.add_theme_font_size_override("font_size", 27)
	_again = _button("Rejouer", Color("f57c1f"), func():
		if net.active: net.start(cfg.vitesse, cfg.carte, cfg.surprises, cfg.armes)
		elif cup.on: open_cup()
		else: start_race(false))
	rv.add_child(_again)
	_wait = _label(26, rv)
	_wait.add_theme_constant_override("outline_size", 0)
	_wait.text = "L'hôte peut relancer une course."
	_wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(_button("Accueil", Color("4d4d61"), _to_menu))

	_lobby = PanelContainer.new()
	_lobby.add_theme_stylebox_override("panel", _style(Color(0.12, 0.11, 0.17, 0.95), 30))
	ui.add_child(_lobby)
	_lobby.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_lobby.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_lobby.grow_vertical = Control.GROW_DIRECTION_BOTH
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 12)
	lv.custom_minimum_size.x = 760
	_lobby.add_child(lv)
	_lobby_title = _label(44, lv)
	_lobby_note = _label(24, lv)
	_lobby_note.add_theme_constant_override("outline_size", 0)
	_lobby_note.add_theme_color_override("font_color", Color("ffd35a"))
	_lobby_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lobby_note.text = " "
	_lobby_list = VBoxContainer.new()
	_lobby_list.add_theme_constant_override("separation", 8)
	lv.add_child(_lobby_list)
	_lobby_create = _button("Créer une partie", Color("f57c1f"), func():
		if not net.host():
			_lobby_note.text = "Impossible de créer la partie"
			net.search(true))
	lv.add_child(_lobby_create)
	_lobby_start = _button("Lancer la course", Color("2f9e5b"), func(): net.start(cfg.vitesse, cfg.carte, cfg.surprises, cfg.armes))
	lv.add_child(_lobby_start)
	_lobby_map = _button("", Color("2f7fb8"), func():
		next_map()
		_fill_lobby())
	lv.add_child(_lobby_map)
	_lobby_robots = _button("Compléter avec des robots  :  OUI", Color("2f7d56"), func():
		net.robots = not net.robots
		_lobby_robots.text = "Compléter avec des robots  :  " + ("OUI" if net.robots else "NON"))
	lv.add_child(_lobby_robots)
	_lobby_manual = HBoxContainer.new()
	_lobby_manual.add_theme_constant_override("separation", 12)
	var edit := LineEdit.new()
	edit.placeholder_text = "Pas trouvée ? Adresse affichée chez l'hôte"
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.add_theme_font_size_override("font_size", 24)
	edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	_lobby_manual.add_child(edit)
	_lobby_manual.add_child(_button("Rejoindre", Color("2f7fb8"), func(): _join(edit.text)))
	lv.add_child(_lobby_manual)
	_lobby_back = _button("Retour", Color("4d4d61"), func():
		if net.active:
			net.leave()
			_open_lobby()
		else: _to_menu())
	lv.add_child(_lobby_back)

	_garage = GarageUi.new()
	_garage.main = self
	ui.add_child(_garage)

	_cup_ui = CupUi.new()
	_cup_ui.main = self
	ui.add_child(_cup_ui)

	_home = Home.new()
	_home.main = self
	ui.add_child(_home)
	_purse = _coin_line(ui, 60)
	_purse.position = Vector2(60, 22)
	ui.move_child(_purse, _home.get_index())

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _style(Color(0.12, 0.11, 0.17, 0.93), 30))
	ui.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 36)
	_panel.add_child(row)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.custom_minimum_size.x = 400
	row.add_child(left)
	_panel_title = _label(46, left)
	var help := _label(22, left)
	help.add_theme_constant_override("outline_size", 0)
	help.text = "Pouce gauche : pousse à gauche ou à droite.\nPouce droit : tiens DRIFT en tournant,\npuis lâche pour déclencher le turbo.\nBouton rouge : tire sur la voiture visée.\nSurprise : touche le rond au-dessus de DRIFT."
	if Ordi.here():
		help.text = "Flèches gauche et droite : tourner.\nEspace : tiens en tournant pour drifter,\npuis lâche pour déclencher le turbo.\nF ou Ctrl : tirer.  Flèche haut : ta surprise."
	_slider(left, "commandes_y", "Position volant", 0.4, 0.8, 0.01)
	_slider(left, "course_pouce", "Course du pouce", 50, 180, 5)
	_check(left, "surprises", "Boîtes surprises")
	_check(left, "armes", "Armes")
	_resume = _button("Reprendre", Color("2f9e5b"), func(): _set_state(RACE if count <= 0.0 else COUNT))
	left.add_child(_resume)
	_restart = _button("Recommencer", Color("f57c1f"), func(): start_race(solo, cup.on))
	left.add_child(_restart)
	_leave = _button("Accueil", Color("4d4d61"), _to_menu)
	left.add_child(_leave)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.custom_minimum_size.x = 520
	row.add_child(right)
	_level = _button("", Color("8a4fd0"), func():
		cfg.niveau = (int(cfg.niveau) + 1) % 3
		_apply_cfg())
	_level.add_theme_font_size_override("font_size", 26)
	right.add_child(_level)
	_slider(right, "vitesse", "Vitesse", 12, 26, 0.5)
	_slider(right, "direction", "Direction", 1.2, 3.0, 0.1)
	_slider(right, "glisse", "Glisse", 0.5, 2.0, 0.1)
	_slider(right, "recul", "Recul caméra", 0.7, 1.5, 0.1)
	_check(right, "derriere", "Caméra derrière la voiture")
	_check(right, "boutons", "Deux flèches au lieu du volant")
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 10)
	right.add_child(both)
	for k: String in ["son", "musique"]:
		_check(both, k, k.capitalize())
		_sliders[k].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(_button("Réglages d'origine", Color("4d4d61"), func():
		var here: String = cfg.carte
		cfg = DEFAULTS.duplicate()
		cfg.carte = here
		for k in _sliders:
			if _sliders[k] is HSlider:
				_sliders[k].value = cfg[k]
			else:
				_sliders[k].button_pressed = cfg[k]
		_apply_cfg()))
	if Ordi.here():
		right.add_child(_button("Quitter le jeu", Color("a33a3a"), func(): get_tree().quit()))
	_set_state(MENU)

static func _num(x: float, st: float) -> String:
	return ("%.2f" if st < 0.1 else ("%.1f" if st < 5 else "%.0f")) % x

func _slider(p: Node, key: String, title: String, lo: float, hi: float, st: float) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	var l := _label(24, h)
	l.add_theme_constant_override("outline_size", 0)
	l.text = title
	l.custom_minimum_size.x = 170
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = st
	s.value = cfg[key]
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(250, 48)
	var dot := GradientTexture2D.new()
	dot.width = 44
	dot.height = 44
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.9, 1.0])
	g.colors = PackedColorArray([Color("ff9a44"), Color("f57c1f"), Color(0.96, 0.49, 0.12, 0)])
	dot.gradient = g
	for n in ["grabber", "grabber_highlight"]:
		s.add_theme_icon_override(n, dot)
	h.add_child(s)
	var v := _label(24, h)
	v.add_theme_constant_override("outline_size", 0)
	v.text = _num(cfg[key], st)
	s.value_changed.connect(func(x):
		cfg[key] = x
		v.text = _num(x, st)
		_apply_cfg())
	_sliders[key] = s

## Interrupteur : un gros bouton OUI / NON, plus sûr au doigt.
func _check(p: Node, key: String, title: String) -> void:
	var c := _button("", Color(0.22, 0.21, 0.3), Callable())
	c.toggle_mode = true
	c.alignment = HORIZONTAL_ALIGNMENT_LEFT
	c.add_theme_font_size_override("font_size", 24)
	c.add_theme_stylebox_override("pressed", _style(Color("2f7d56")))
	c.add_theme_stylebox_override("hover_pressed", _style(Color("2f7d56")))
	c.toggled.connect(func(on):
		cfg[key] = on
		c.text = title + ("  :  OUI" if on else "  :  NON")
		_apply_cfg())
	c.set_pressed_no_signal(cfg[key])
	c.text = title + ("  :  OUI" if cfg[key] else "  :  NON")
	p.add_child(c)
	_sliders[key] = c

func _apply_cfg() -> void:
	if not net.active:
		base_speed = cfg.vitesse
	var st: Dictionary = Models.STATS[car.kind]
	car.top_speed = base_speed * st.speed
	car.turn_rate = cfg.direction * st.turn
	car.slide = cfg.glisse * st.slide
	car.gain = st.gain
	car.dirt = st.dirt
	for i in range(1, cars.size()):
		cars[i].turn_rate = 2.0
		cars[i].slide = 1.4
	_level.text = "Adversaires  :  " + LEVELS[level()]
	_home.refresh()
	AudioServer.set_bus_mute(0, not cfg.son)
	_sing()
	pads.buttons = cfg.boutons
	pads.height = cfg.commandes_y
	pads.reach = cfg.course_pouce
	_save()

func _load() -> void:
	for k in Models.KINDS:
		garage[k] = Models.clean({"kind": k})
	var f := ConfigFile.new()
	if f.load(SAVE) == OK:
		for k in Models.KINDS:
			garage[k] = Models.clean(f.get_value("garage", k, garage[k]))
			garage[k].kind = k
		cup.unpack(f.get_value("jeu", "championnat", {}))
		purse = maxi(int(f.get_value("jeu", "pieces", 0)), 0)
		for a in f.get_value("garage", "debloque", []):
			owned[str(a)] = true
		chosen = Models.clean({"kind": f.get_value("garage", "choix", "citadine")}).kind
		for m in Track.MAPS:
			bests[m] = f.get_value("jeu", "record2_" + m, 0.0)
		for k in DEFAULTS:
			cfg[k] = f.get_value("reglages", k, DEFAULTS[k])

func _save() -> void:
	var f := ConfigFile.new()
	bests[track.map] = best
	for m in bests:
		f.set_value("jeu", "record2_" + m, bests[m])
	f.set_value("garage", "choix", chosen)
	f.set_value("garage", "debloque", owned.keys())
	f.set_value("jeu", "pieces", purse)
	f.set_value("jeu", "championnat", cup.pack())
	for k in garage:
		f.set_value("garage", k, garage[k])
	for k in cfg:
		f.set_value("reglages", k, cfg[k])
	f.save(SAVE)

## Retour d'Android ou touche Échap.
func back(quit: bool) -> void:
	if state == RACE or state == COUNT:
		_set_state(PAUSE)
	elif state in [FINISH, PODIUM, LOBBY, GARAGE, SETTINGS, CUP]:
		_to_menu()
	elif quit:
		get_tree().quit()
	elif state == PAUSE:
		_resume.pressed.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back(true)
	elif what == NOTIFICATION_APPLICATION_PAUSED and (state == RACE or state == COUNT):
		_set_state(PAUSE)
