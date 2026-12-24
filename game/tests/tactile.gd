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
	finger(0, center(start), true); await ticks(3)
	finger(0, center(start), false); await ticks(3)
	check("« Chrono » lance le décompte", main.state == 1)
	main.count = 0.01
	await ticks(60)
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
	main._sliders.suivre.button_pressed = true
	main.car.place(120); main.car.speed = 15.0
	await ticks(60)
	await shot("camera-derriere")
	main._sliders.suivre.button_pressed = false
	main._sliders.son.button_pressed = true
	print("RESULTAT : " + ("OK" if ok else "ECHEC"))
	quit(0 if ok else 1)
