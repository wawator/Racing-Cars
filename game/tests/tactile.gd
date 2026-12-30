extends SceneTree
## Simule de vrais doigts : direction, drift en même temps, flèches, pause.
##   xvfb-run godot --path game -s tests/tactile.gd [-- --shots=DOSSIER]

var main
var ok := true
var shots := ""

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): shots = a.substr(8)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_go.call_deferred()

func check(n: String, c: bool) -> void:
	print(("ok     " if c else "ECHEC  ") + n)
	ok = ok and c

## position en fraction d'écran
func at(x: float, y: float) -> Vector2:
	return Vector2(root.size) * Vector2(x, y)

func finger(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	Input.parse_input_event(e)

## pouce posé hors du centre du volant, décalé de dx
func thumb(dx: float) -> Vector2:
	return root.get_final_transform() * (main.pads.wheel_center() + Vector2(40 + dx, 60))

func drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	Input.parse_input_event(e)

func ticks(n: int) -> void:
	for i in n: await physics_frame
	await process_frame

func center(b: Control) -> Vector2:
	return root.get_final_transform() * b.get_global_rect().get_center()

func shot(n: String) -> void:
	if shots == "": return
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(shots + "/" + n + ".png")

func _go() -> void:
	await ticks(5)
	main.cfg = main.DEFAULTS.duplicate()
	main.cfg.son = false
	main._apply_cfg()
	var start: Button
	main._home.leave_splash()
	await ticks(60)
	finger(0, at(.72, .5), true); await ticks(6)
	check("toucher la voiture à l'accueil : elle saute", main.car._body.position.y > 0.05)
	finger(0, at(.72, .5), false); await ticks(3)
	await shot("accueil")
	for b in main._home.find_children("*", "Button", true, false):
		if b.text == "Chrono": start = b
	var pick: Button = main._home._map
	finger(0, center(pick), true); await ticks(3)
	finger(0, center(pick), false); await ticks(3)
	check("bouton Carte : on passe au jardin", main.track.map == "jardin" and pick.text.contains("jardin"))
	await shot("accueil-jardin")
	for m in ["bain", "chambre", "cuisine"]:
		finger(0, center(pick), true); await ticks(3)
		finger(0, center(pick), false); await ticks(3)
		check("carte suivante : " + m, main.track.map == m)
	finger(0, center(start), true); await ticks(3)
	finger(0, center(start), false); await ticks(3)
	check("« Chrono » lance le décompte", main.state == 1)
	main.count = 0.01
	await ticks(60)
	check("chrono sans armes", not main.pads.armed and not main.weapons.on)
	check("la course démarre et la voiture avance seule", main.state == 2 and main.car.speed > 3)
	check("volant entièrement visible", main.pads.wheel_center().y + Pads.RADIUS < main.pads.size.y - 40)
	var h0: float = main.car.heading
	finger(0, thumb(0), true); await ticks(2)
	check("poser le pouce ne braque pas", main.pads.steer() == 0.0)
	drag(0, thumb(-130))
	await ticks(15)
	check("pouce poussé à gauche : la voiture tourne à gauche", main.pads.steer() < -.95 and wrapf(main.car.heading - h0, -PI, PI) > 0.02)
	main.car.place(10); main.car.speed = 17.0
	finger(1, at(.9, .7), true); await ticks(50)
	check("les deux pouces ensemble : drift", main.car.drifting)
	check("la charge monte", main.car.charge > 0.2)
	await shot("tactile-drift")
	main.car.level = 2
	finger(1, at(.9, .7), false); await ticks(3)
	check("lâcher DRIFT déclenche le turbo", main.car.boost > 0.0 and not main.car.drifting)
	drag(0, thumb(20))
	await ticks(3)
	check("braquage partiel à droite, précis", main.pads.steer() > .3 and main.pads.steer() < .6)
	await shot("volant-droite")
	finger(0, thumb(20), false); await ticks(40)
	check("pouce levé : le volant revient au centre", main.pads.steer() == 0.0)
	main._sliders.boutons.button_pressed = true
	finger(0, at(.1, .8), true); await ticks(3)
	check("flèche gauche", main.pads.steer() == -1.0)
	drag(0, at(.25, .8)); await ticks(3)
	check("flèche droite", main.pads.steer() == 1.0)
	await shot("tactile-fleches")
	finger(0, at(.25, .8), false); await ticks(2)
	main._sliders.boutons.button_pressed = false
	finger(0, center(main._pause), true); await ticks(3)
	finger(0, center(main._pause), false); await ticks(3)
	check("bouton pause", main.state == 3 and not main.pads.drift())
	await shot("pause")
	finger(0, center(main._resume), true); await ticks(3)
	finger(0, center(main._resume), false); await ticks(3)
	check("reprendre", main.state == 2)
	main.car.place(120); main.car.speed = 15.0
	await ticks(60)
	await shot("camera-derriere")
	check("caméra derrière la voiture, tout près", main.cam.position.distance_to(main.car.position) < 13.0 and main.cam.position.y < 6.0)
	main._sliders.derriere.button_pressed = false
	await ticks(60)
	check("vue du dessus au choix", main.cam.position.y > 20.0)
	await shot("camera-dessus")
	main._sliders.derriere.button_pressed = true
	main.cfg.son = true; main.cfg.musique = true; main._apply_cfg()
	main._sliders.musique.set_pressed_no_signal(true)
	main.start_race(false); main.count = 0.01
	await ticks(40)
	check("rond des surprises présent en course", main.pads.has_items and main.surprises.boxes.size() == main.track.info.boxes.size() * 3)
	main.car.item = "popcorn"; main.pads.item = "popcorn"
	var where: Vector2 = root.get_final_transform() * main.pads.item_center()
	finger(1, at(.9, .7), true); await ticks(3)
	finger(2, where, true); await ticks(3)
	check("un doigt lance la surprise, l'autre garde DRIFT", main.car.popcorn > 2.0 and main.car.item == "" and main.pads.drift())
	finger(2, where, false); await ticks(2)
	check("pas de bouton de tir en chrono, bouton présent en course", main.pads.armed)
	var gun: Vector2 = root.get_final_transform() * main.pads.fire_center()
	var full: int = main.car.shells
	main.car.place(200); main.car.speed = 12.0
	main.cars[1].place(214); main.cars[1].speed = 12.0; main.cars[1].safe = 0.0
	await ticks(3)
	check("la visée accroche la voiture de devant", main.weapons.lock == main.cars[1])
	finger(2, gun, true); await ticks(110)
	check("doigt posé sur le canon : plusieurs tirs, DRIFT gardé", main.car.shells <= full - 2 and main.pads.drift())
	finger(2, gun, false); await ticks(40)
	check("voiture touchée : son blindage baisse", main.cars[1].life < 0.8 or main.cars[1].ko > 0.0)
	await shot("tir")
	main.cars[1].safe = 0.0; main.cars[1].ko = 0.0; main.cars[1].life = 0.2
	check("dernier coup : tonneau", main.cars[1].hurt(0.25) and main.cars[1].ko > 2.0)
	await ticks(280)
	check("elle repart, réparée et protégée", main.cars[1].ko == 0.0 and main.cars[1].life == 1.0 and main.cars[1].safe > 0.0)
	var horn: Vector2 = root.get_final_transform() * main.pads.horn_center()
	main._last_honk = -9999
	main.car.look.horn = 0
	finger(2, horn, true); await ticks(3)
	for n in Sfx.SHOTS: check("son " + n, main.sfx._shots[n].stream != null and main.sfx._shots[n].stream.get_length() > 0.1)
	check("musique en marche", main.sfx._music.playing and main.sfx._music.stream.loop)
	main._sliders.musique.button_pressed = false
	check("musique coupée, sons gardés", not main.sfx._music.playing and not AudioServer.is_bus_mute(0))
	main._sliders.musique.button_pressed = true
	check("musique relancée", main.sfx._music.playing)
	check("klaxon au doigt", main._last_honk > 0 and main.sfx._shots.horn.playing)
	finger(2, horn, false); finger(1, at(.9, .7), false); await ticks(2)
	main.car.shield = 0.0; main.car.slip_up()
	check("peau de banane : tête-à-queue", main.car.spin > 1.0)
	main.car.spin = 0.0; main.car.shield = 5.0; main.car.slip_up()
	check("la bulle de mousse protège une fois", main.car.spin == 0.0 and main.car.shield == 0.0)
	main.cup.live = false
	main._to_menu(); await ticks(6)
	var cupb: Button
	for b in main._home.find_children("*", "Button", true, false):
		if b.text == "Championnat": cupb = b
	finger(0, center(cupb), true); await ticks(3)
	finger(0, center(cupb), false); await ticks(6)
	check("bouton Championnat", main.state == main.CUP)
	finger(0, center(main._cup_ui._go), true); await ticks(3)
	finger(0, center(main._cup_ui._go), false); await ticks(6)
	check("le championnat démarre au doigt", main.state == main.COUNT and main.cup.on)
	main._to_menu(); main.cup.live = false; main._save()
	print("RESULTAT : " + ("OK" if ok else "ECHEC"))
	quit(0 if ok else 1)
