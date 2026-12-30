extends SceneTree
## Deux ou trois instances du jeu jouent ensemble. Lancer par tests/reseau.sh.
##   --hote --joueurs=N   |   --client   ; --quitte : part au 1er tour

var main
var host := false
var want := 2
var quits := false
var t := 0.0
var id := ""
var done := false
var joined := false
var honked := false
var maxerr := 0.0
var heard := {}
var shots := ""

class Bot extends Pads:
	var ai: Ai
	func steer() -> float: return ai.steer
	func drift() -> bool: return ai.drift
	func fire() -> bool: return true

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--hote": host = true
		if a == "--quitte": quits = true
		if a.begins_with("--joueurs="): want = int(a.substr(10))
		if a.begins_with("--id="): id = a.substr(5)
		if a.begins_with("--shots="): shots = a.substr(8)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_go.call_deferred()

func _go() -> void:
	main.cfg = main.DEFAULTS.duplicate()
	# l'hôte choisit la chambre ; les autres sont restés sur la cuisine
	if host: main.cfg.carte = "chambre"
	main.net.event.connect(func(_s, w, _d): heard[w] = heard.get(w, 0) + 1)
	main._apply_cfg()
	main.garage.kart.paint = 3 if host else 6
	var bot := Bot.new()
	bot.car = main.car
	bot.ai = main.ais[0]
	main.pads.get_parent().add_child(bot)
	main.pads.queue_free()
	main.pads = bot
	main.chosen = {"hote": "kart", "ami1": "kart"}.get(id, "police")
	main._open_lobby()
	main.net.closed.connect(func(w): print(id, " fermé : ", w))
	if host:
		main._lobby_create.pressed.emit()
	else:
		main.net.found_changed.connect(func():
			if joined or main.net.found.is_empty(): return
			joined = true
			print(id, " partie trouvée : ", main.net.found)
			main._join(main.net.found.keys()[0]))
	physics_frame.connect(_tick)

func shot(n: String) -> void:
	if shots != "": root.get_texture().get_image().save_png(shots + "/" + id + "-" + n + ".png")

func _tick() -> void:
	t += 1.0 / Engine.physics_ticks_per_second
	if host and main.state == 5 and main.net.players.size() >= want and t > 2.0:
		shot("salon")
		main.net.start(main.cfg.vitesse, main.cfg.carte, main.cfg.surprises, main.cfg.armes)
	if main.state == 2 or main.state == 4:
		if main.state == 2: main.ais[0].think(main.race_time, main.field)
		if main.state == 2 and main.car.item != "": main.surprises.use(main.car)
		for c in main.field:
			if c.remote and c._net_pos != Vector2.INF and main.race_time > 1.0:
				maxerr = maxf(maxerr, c.pos.distance_to(c._net_pos))
		if shots != "" and absf(main.race_time - 6.0) < 0.005: shot("course")
	if quits and main.race_time > 12.0:
		print(id, " s'en va")
		quit(0)
	if main.state == 2 and host and not honked and main.race_time > 0.5:
		honked = true
		main.honk_race()
	var all: bool = main.state == 4 or main.state == 8
	for c in main.field: all = all and c.finish_time >= 0.0
	if all and not done:
		done = true
		await create_timer(2.5).timeout
		if main.state != 8 or main.podium._list != main.standings(): print(id, " ECHEC : podium, état ", main.state)
		print(id, " pièces %d, bonus %d" % [main._won, main._bonus])
		if not host and not heard.has("klaxon"): print(id, " ECHEC : klaxon")
		var s := ""
		for c in main.standings():
			s += " %s%s=%.1f" % [c.kind, c.look.paint, c.finish_time]
		print(id, " CLASSEMENT", s)
		print(id, " écart visuel max %.2f, robots %d" % [maxerr, main.net.roster.filter(func(e): return e.robot).size()])
		print(id, " carte %s, messages de surprises reçus : %s" % [main.track.map, heard])
		if main.track.map != "chambre" or not heard.has("boite") or not heard.has("tir"): print(id, " ECHEC : carte ou surprises")
		await create_timer(1.0).timeout
		quit(0)
	if t > 165.0:
		print(id, " ECHEC : délai dépassé, état ", main.state)
		quit(1)
