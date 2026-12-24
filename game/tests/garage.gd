extends SceneTree
## Essaie toutes les options du garage, puis vérifie l'enregistrement.
##   godot --headless --path game -s tests/garage.gd [-- --shots=DOSSIER]
func _initialize() -> void:
	var shots := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): shots = a.substr(8)
	var ok := true
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await create_timer(0.3).timeout
	if shots != "": root.get_texture().get_image().save_png(shots + "/menu.png")
	m.open_garage()
	var n := 0
	for k in Models.KINDS:
		m._garage._cars[k].pressed.emit()
		for key in m._garage._rows:
			for b in m._garage._rows[key]:
				b.pressed.emit()
				n += 1
				if m.car.look != m.garage[k] or m.car._wheels.size() != 4: ok = false
	var want := {"citadine": [6, 1, 1, 8], "buggy": [2, 3, 2, 1], "muscle": [1, 2, 0, 3], "glaces": [8, 1, 2, 0], "police": [0, 2, 1, 0], "kart": [5, 1, 1, 9]}
	for k in want:
		m._garage._cars[k].pressed.emit()
		for i in 4: m._garage._rows[["paint", "rim", "wing", "helmet"][i]][want[k][i]].pressed.emit()
		m._orbit = m._yaw + 2.5
		if shots != "":
			await create_timer(0.3).timeout
			root.get_texture().get_image().save_png(shots + "/g-" + k + ".png")
	var saved: Dictionary = m.garage.duplicate(true)
	m._load()
	if m.garage != saved or m.chosen != "kart": ok = false; print("ECHEC : enregistrement")
	if Models.clean({"kind": "x", "paint": 99, "rim": "a"}) != Models.clean({"paint": 10}): ok = false; print("ECHEC : nettoyage")
	m.start_race(false)
	var kinds: Array = m.cars.map(func(c): return c.kind)
	if kinds[0] != "kart" or "kart" in kinds.slice(1): ok = false; print("ECHEC : adversaires ", kinds)
	print("%d options essayées, RESULTAT : %s" % [n, "OK" if ok else "ECHEC"])
	quit(0 if ok else 1)
