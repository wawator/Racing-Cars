extends SceneTree
## Un robot joue à la place du joueur. Vérifie circuit, course et classement :
##   godot --headless --path game --fixed-fps 120 -s tests/pilote.gd -- --niveau=1
## Options : --solo (contre-la-montre), --shots=DOSSIER (captures, avec écran).

var main
var solo := false
var start_purse := 0
var ride := "citadine"
var level := 1
var shots := ""
var card := "cuisine"
var league := -1       # numéro de la course du championnat
var items := true
var jumps := 0
var spins := 0
var used := 0
var blind := 0
var ok := true
var guns := true
var kos := [0, 0, 0, 0]
var was := [0.0, 0.0, 0.0, 0.0]
var fired := 0
var wrecks := 0
var near := INF
var far := 0.0
var t := 0.0
var frame := 0
var bumps := 0
var overlap := 0.0
var low := 0.0
var laps: Array[float] = []
var last_lap := 1
var last_time := 0.0
var after := 0.0
var ranks: Array[int] = []
var respawns := 0
var above := {}      # paires dont une voiture saute (ou vient de sauter) par-dessus l'autre

class Bot extends Pads:
	var ai: Ai
	func steer() -> float: return ai.steer
	func drift() -> bool: return ai.drift
	func fire() -> bool: return get_meta("vise").call()

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): shots = a.substr(8)
		if a.begins_with("--niveau="): level = int(a.substr(9))
		if a == "--solo": solo = true
		if a == "--sans": items = false
		if a == "--paix": guns = false
		if a.begins_with("--carte="): card = a.substr(8)
		if a.begins_with("--championnat="):
			league = int(a.substr(14))
			card = Cup.maps()[league]
		if a.begins_with("--voiture="): ride = a.substr(10)
	seed(7)
	_geometry()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_go.call_deferred()

func fail(s: String) -> void:
	ok = false
	print("ECHEC : " + s)

func _geometry() -> void:
	var tr := Track.new(card)
	var n := tr.size()
	var mind := INF
	var maxc := 0.0
	for i in n:
		maxc = maxf(maxc, absf(tr.curv[i]))
		for j in range(i + 60, n):
			if n - j + i > 60: mind = minf(mind, tr.pts[i].distance_to(tr.pts[j]))
	if mind < 2.0 * Track.WALL + 1.5: fail("portions trop proches")
	if 1.0 / maxc < Track.WALL + 1.5: fail("virage trop serré")
	tr.free()

func shot(n: String) -> void:
	if shots != "": root.get_texture().get_image().save_png(shots + "/" + n + ".png")

func _go() -> void:
	main.cfg = main.DEFAULTS.duplicate()
	main.cfg.niveau = level
	main.cfg.carte = card
	main.cfg.surprises = items
	main.cfg.armes = guns
	main.chosen = ride
	main._apply_cfg()
	main.best = 0.0
	if shots != "":
		for i in 6: await process_frame
		shot("menu")
	var bot := Bot.new()
	bot.car = main.car
	bot.set_meta("vise", func(): return main.weapons.lock != null and main.weapons.lock.pos.distance_to(main.car.pos) < 24.0)
	bot.ai = main.ais[0]
	bot.reach = 100.0
	bot.height = main.pads.height
	main.pads.get_parent().add_child(bot)
	main.pads.queue_free()
	main.pads = bot
	main.car.bumped.connect(func(_s): bumps += 1)
	for c in main.cars:
		c.landed.connect(func(_v): jumps += 1)
		c.spun.connect(func(): spins += 1)
	start_purse = main.purse
	if league >= 0:
		main.cup.begin(level, ride)
		main.cup.step = league
		main.cup.points = [league, 0, 0, 0]
	main.start_race(solo, league >= 0)
	if main.track.map != card: fail("mauvaise carte")
	if main.surprises.on == solo and items: fail("surprises au mauvais moment")
	if main.weapons.on != (guns and not solo): fail("armes au mauvais moment")
	physics_frame.connect(_tick)

func _tick() -> void:
	t += 1.0 / Engine.physics_ticks_per_second
	frame += 1
	if shots != "":
		if frame == 200: shot("depart")
		if frame % 200 == 160 and frame > 400 and frame < 2000: shot("course%d" % (frame / 200))
	if main.state == 2:
		main.ais[0].think(t, main.cars)
		# le joueur se sert de sa surprise après une seconde
		if main.car.item != "":
			main.car.item_age += 1.0 / 120
			if main.car.item_age > 1.0:
				main.pads.used.emit() if main.pads.used.get_connections().size() else main.surprises.use(main.car)
				if main.car.item == "": used += 1
				if main.car.item != "" and main.car.spin <= 0.0 and main.car.ko <= 0.0: fail("surprise non utilisée")
		wrecks = main.weapons.wrecks
		for i in main.cars.size():
			var c: Car = main.cars[i]
			if c.ko > was[i]: kos[i] += 1
			was[i] = c.ko
			if c.life < 0.0 or c.life > 1.0 or c.shells < 0: fail("blindage ou munitions hors limites")
		if main.race_time > 1.0 and main.car.ko <= 0.0:
			var d: float = main.cam.position.distance_to(main.car.position)
			near = minf(near, d)
			far = maxf(far, d)
		if main.surprises.splat.visible: blind += 1
		for c in main.cars:
			if not is_finite(c.pos.x) or c.alt > 6.0: fail("voiture envolée"); _end(); return
		if main.lap != last_lap:
			laps.append(last_time)
			last_lap = main.lap
			ranks.append(main.rank)
		last_time = main.lap_time
		var y: float = main.cam.unproject_position(main.car.global_position).y / root.get_visible_rect().size.y
		low = maxf(low, y)
		for c in main.cars:
			if absf(c.lateral) > Track.WALL: fail("hors barrières")
			if c.wrong_time > 1.59: respawns += 1
		if not solo:
			for i in 4:
				for j in range(i + 1, 4):
					if absf(main.cars[i].alt - main.cars[j].alt) > 0.8: above[i * 4 + j] = t
					if t - above.get(i * 4 + j, -9.0) < 0.15: continue
					overlap = maxf(overlap, 2 * Car.RADIUS - main.cars[i].pos.distance_to(main.cars[j].pos))
	if main.state == 4 or main.state == 8:
		if after == 0.0: laps.append(last_time)
		after += 1.0 / Engine.physics_ticks_per_second
		var all := true
		for c in main.cars: all = all and c.finish_time >= 0.0
		if after > 1.0 and shots != "": shot("arrivee"); quit(); return
		if all and main.state == 8:
			_end()
	elif solo and laps.size() == 3: _end()
	if t > 170.0: fail("course non terminée en 170 s"); _end()

## Podium : bon ordre, bonus donné une seule fois, puis retour au décor.
func _party() -> void:
	var p: Podium = main.podium
	if not p.on or main.track.visible or p._list[main.rank - 1] != main.car: fail("podium")
	if main.purse != start_purse + main.coins.won + Shop.bonus(main.rank, level) + (main.cup.prize() if league == 3 else 0): fail("compte des pièces")
	print("   pièces : %d ramassées sur %d par tour, bonus %d" % [main.coins.won, main.coins.spots.size(), Shop.bonus(main.rank, level)])
	if league >= 0:
		print("   championnat : points ", main.cup.points, ", place ", main.cup.rank())
		if main.cup.step != league + 1 or main.cup.points[0] != league + Cup.POINTS[main.rank - 1]: fail("points du championnat")
	var got: int = main.purse
	var order: Array = main.standings()
	main._to_menu()
	if p.on or not main.track.visible or main.purse != got: fail("sortie du podium")
	for c in order: if c.position.distance_to(Vector3(c.pos.x, 0.08, c.pos.y)) > 0.1: fail("voiture restée sur le podium")

func _end() -> void:
	physics_frame.disconnect(_tick)
	print(ride, " %s : tours du robot %s" % ["solo" if solo else main.LEVELS[level], laps.map(func(x): return "%.2f" % x)])
	if not solo:
		var prev := -1.0
		for c in main.standings():
			print("   %-9s %s" % [c.kind, main.fmt(c.finish_time)])
			if c.finish_time < prev: fail("classement faux")
			prev = c.finish_time
		if main.standings()[main.rank - 1] != main.car: fail("place affichée fausse")
		print("   chocs du robot %d, remises en piste %d, chevauchement max %.2f, places à chaque tour %s" % [bumps, respawns, overlap, ranks])
		if overlap > 0.8: fail("voitures l'une dans l'autre")
	if main.state == 8: _party()
	print("   carte %s : sauts %d, glissades sur banane %d, surprises du joueur %d, ketchup %.1f s" % [card, jumps, spins, used, blind / 120.0])
	print("   armes : tirs %d, tonneaux par voiture %s, détruites par le joueur %d ; caméra de %.1f à %.1f" % [main.weapons._serial, kos, wrecks, near, far])
	if guns and not solo and main.weapons._serial < 10: fail("presque personne ne tire")
	if near < 5.0 or far > 16.0: fail("caméra trop près ou trop loin")
	if low > 0.88: fail("voiture trop près du bord bas")
	print("RESULTAT : " + ("OK" if ok else "ECHEC"))
	quit(0 if ok else 1)
