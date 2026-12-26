extends SceneTree
## Joue un championnat entier (arrivées simulées) : points, reprise après fermeture, prime, coupe.
##   godot --headless --path game --fixed-fps 120 -s tests/championnat.gd [-- --shots=DOSSIER]

var m
var ok := true
var shots := ""

func check(n: String, c: bool) -> void:
	print(("ok     " if c else "ECHEC  ") + n)
	ok = ok and c

func ticks(n: int) -> void:
	for i in n: await physics_frame

func shot(n: String) -> void:
	if shots == "": return
	for i in 4: await process_frame
	root.get_texture().get_image().save_png(shots + "/" + n + ".png")

func load_game() -> void:
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await ticks(3)
	m._home.leave_splash()

## Fait arriver les voitures dans l'ordre donné (numéros dans main.cars).
func finish(arrival: Array) -> void:
	m.count = 0.01
	await ticks(3)
	for i in 4:
		var c: Car = m.cars[arrival[i]]
		c.progress = 3 * m.track.size() + 1
		c.finish_time = 60.0 + i * 1.3
	m.lap = 3
	await ticks(2)

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): shots = a.substr(8)
	seed(3)
	await load_game()
	m.cfg = m.DEFAULTS.duplicate()
	m.cfg.niveau = 2
	m.cfg.carte = "bain"
	m.chosen = "kart"
	m.cup.live = false
	m.cup.trophies = [false, false, false]
	m._apply_cfg()
	if shots != "": await create_timer(0.6).timeout
	await shot("accueil")
	m.open_cup()
	check("tableau ouvert, rien de commencé", m.state == m.CUP and not m.cup.live and m._cup_ui.visible)
	await shot("depart")
	m.cup_race()
	check("première course : la cuisine, joueur dernier", m.state == m.COUNT and m.track.map == "cuisine" and m.field[3] == m.car)
	var rivals: Array = m.cup.looks.duplicate(true)
	check("trois adversaires différents", rivals.size() == 3 and not rivals.any(func(l): return l.kind == "kart"))
	m._set_state(m.PAUSE)
	check("robots bloqués pendant le championnat", m._level.disabled)
	m._to_menu()
	check("course abandonnée : elle ne compte pas", m.cup.live and m.cup.step == 0 and m.track.map == "bain")
	m.open_cup(); m.cup_race()
	m._restart.pressed.emit()
	check("recommencer reste dans le championnat", m.cup.on and m.track.map == "cuisine" and m.cars[1].look == rivals[0])
	await finish([0, 1, 2, 3])
	m._over = 9.0
	await ticks(3)
	check("podium de la course", m.state == m.PODIUM and m.cup.points == [10, 7, 5, 3])
	await shot("course1")
	m._again.pressed.emit()
	check("retour au tableau", m.state == m.CUP and m.track.map == "jardin")
	m.cup_race()
	check("le premier part derrière", m.field[3] == m.car and m.field[0] == m.cars[3])
	await finish([1, 2, 0, 3])
	m._to_menu()      # on part juste après la ligne : la course compte quand même
	check("course comptée en partant tôt", m.cup.points == [15, 17, 12, 6] and m.cup.step == 2)
	# fermeture de l'appli, puis reprise
	m.queue_free()
	await ticks(3)
	await load_game()
	check("reprise après fermeture", m.cup.live and m.cup.step == 2 and m.cup.points == [15, 17, 12, 6] and m.cup.looks == rivals and m.cup.places == [1, 3])
	m.open_cup()
	await ticks(30)
	await shot("milieu")
	m.cup_race()
	check("troisième carte, mêmes adversaires", m.track.map == "bain" and m.cars[2].look == rivals[1] and m.level() == 2)
	await finish([1, 0, 2, 3])
	m._over = 9.0
	await ticks(3)
	m._again.pressed.emit(); m.cup_race()
	await finish([0, 3, 2, 1])
	m._over = 9.0
	var before: int = m.purse
	await ticks(3)
	check("points finaux", m.cup.points == [32, 30, 22, 16] and m.cup.done())
	check("prime et bonus payés", m.purse == before + 60 + 225)
	check("coupe d'or gagnée", m.cup.trophies == [false, false, true])
	m._again.pressed.emit()
	check("podium final", m.state == m.PODIUM and m._finale and m.podium._list == [m.car, m.cars[1], m.cars[2], m.cars[3]] and not m.cup.live)
	check("prime payée une seule fois", m.purse == before + 285)
	await ticks(60)
	await shot("final")
	m._again.pressed.emit()
	check("nouveau championnat", m.state == m.CUP and not m.cup.live and not m.podium.on and m.track.visible)
	await shot("coupe")
	m._to_menu()
	m.start_race(false)
	check("course simple ensuite", not m.cup.on and m.track.map == "bain" and not m._finale)
	m._to_menu()
	m.cup.unpack({"live": true, "step": 2, "points": "abc"})
	check("sauvegarde abîmée ignorée", not m.cup.live)
	print("RESULTAT : " + ("OK" if ok else "ECHEC"))
	quit(0 if ok else 1)
