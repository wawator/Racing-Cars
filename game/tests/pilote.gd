extends SceneTree
## Pilote automatique. Vérifie le circuit et la conduite :
##   godot --headless --path game -s tests/pilote.gd
## Avec un écran, --shots=DOSSIER enregistre des captures.

var main
var t := 0.0
var shots := ""
var drift_on := true
var laps: Array[float] = []
var last_lap := 1
var last_time := 0.0
var boosts := {1: 0, 2: 0, 3: 0}
var bumps := 0
var respawns := 0
var frame := 0
var max_slip := 0.0
var ok := true
var low := 0.0
var high := 1.0

class Bot extends Pads:
	var s := 0.0
	var d := false
	func steer() -> float: return s
	func drift() -> bool: return d

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): shots = a.substr(8)
		if a == "--no-drift": drift_on = false
	_geometry()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_go.call_deferred()

func _go() -> void:
	if shots != "":
		for i in 8: await process_frame
		_shot("menu")
	main.cfg = main.DEFAULTS.duplicate()
	main._apply_cfg()
	main.best = 0.0
	var bot := Bot.new()
	bot.car = main.car
	main.pads.get_parent().add_child(bot)
	main.pads.queue_free()
	main.pads = bot
	main.car.boosted.connect(func(l): boosts[l] += 1)
	main.car.bumped.connect(func(_s): bumps += 1)
	main.start_race()
	physics_frame.connect(_tick)

func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(shots + "/" + n + ".png")

func _geometry() -> void:
	var tr := Track.new()
	var n := tr.size()
	var mind := INF
	var maxc := 0.0
	for i in n:
		maxc = maxf(maxc, absf(tr.curv[i]))
		for j in range(i + 60, n):
			if n - j + i > 60:
				mind = minf(mind, tr.pts[i].distance_to(tr.pts[j]))
	print("circuit : %.0f unités, rayon mini %.1f, écart mini entre deux portions %.1f" % [n * Track.STEP, 1.0 / maxc, mind])
	if mind < 2.0 * Track.WALL + 1.5: ok = false; print("ECHEC : portions trop proches")
	if 1.0 / maxc < Track.WALL + 1.5: ok = false; print("ECHEC : virage trop serré")
	tr.free()

func _tick() -> void:
	var c: Car = main.car
	var tr: Track = main.track
	var dt := 1.0 / Engine.physics_ticks_per_second
	t += dt
	if main.state != 2: return
	var n := tr.size()
	var ahead := tr.pts[(c.idx + int(clampf(c.speed * 0.42, 5, 12) / Track.STEP)) % n]
	var want := atan2(ahead.x - c.pos.x, ahead.y - c.pos.y)
	var ref := c.vel_angle if c.drifting else lerp_angle(c.vel_angle, c.heading, 0.5)
	var err := -wrapf(want - ref, -PI, PI)
	main.pads.s = clampf(err * 3.2, -1, 1)
	var cv := 0.0
	for k in range(4, 26, 3):
		cv += absf(tr.curv[(c.idx + k) % n])
	cv /= 8.0
	main.pads.d = drift_on and (cv > 0.045 if not c.drifting else cv > 0.025)
	max_slip = maxf(max_slip, absf(c.slip()) if c.drifting else 0.0)
	var y: float = main.cam.unproject_position(c.global_position).y / root.get_visible_rect().size.y
	low = maxf(low, y)
	high = minf(high, y)
	if c.wrong_time > 1.59: respawns += 1
	if absf(c.lateral) > Track.WALL: ok = false; print("ECHEC : hors barrières")
	if main.lap != last_lap:
		laps.append(last_time)
		last_lap = main.lap
	last_time = main.lap_time
	frame += 1
	if shots != "" and frame % 170 == 0:
		_shot("jeu%02d" % (frame / 170))
		if frame / 170 == 10: quit()
	if laps.size() >= 3 or t > 120.0:
		print("drift %s : tours %s" % [drift_on, laps.map(func(x): return "%.2f" % x)])
		print("turbos par palier %s, chocs %d, remises en piste %d, glisse max %d°" % [boosts, bumps, respawns, rad_to_deg(max_slip)])
		print("voiture à l'écran entre %d%% et %d%% de la hauteur" % [high * 100, low * 100])
		if low > 0.88: ok = false; print("ECHEC : voiture trop près du bord bas")
		if laps.size() < 3: ok = false; print("ECHEC : 3 tours non bouclés en 120 s")
		print("RESULTAT : " + ("OK" if ok else "ECHEC"))
		quit(0 if ok else 1)
