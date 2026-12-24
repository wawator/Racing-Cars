class_name Ai
extends RefCounted
## Conducteur automatique : vise un point plus loin sur la piste, drifte dans
## les virages et s'écarte des voitures devant lui.

var car: Car
var lane := 0.0             # place préférée sur la largeur de la piste
var steer := 0.0
var drift := false
var _phase := randf() * TAU
var _side := 0.0

func _init(c: Car, l := 0.0) -> void:
	car = c
	lane = l

func think(t: float, others: Array[Car]) -> void:
	var tr := car.track
	var n := tr.size()
	# doublement : on se décale du côté libre
	var want_side := 0.0
	var fwd := Car.dir(car.vel_angle)
	for o in others:
		if o == car:
			continue
		var d := o.pos - car.pos
		var front := d.dot(fwd)
		if front > 0.5 and front < 7.0 and absf(o.lateral - car.lateral) < 2.2 and o.speed < car.speed + 1.5:
			want_side = -2.6 if o.lateral > 0.0 else 2.6
	# escargot et peaux de banane : on les contourne, sauf quand on ne fait pas attention
	var right := Vector2(-fwd.y, fwd.x)
	for h in tr.hazards:
		var d := h - car.pos
		var front := d.dot(fwd)
		var side := d.dot(right)
		if front > 0.5 and front < 13.0 and absf(side) < 2.4 and (int(absf(h.x) * 10.0) + int(_phase * 10.0)) % 4 != 0:
			want_side = -2.8 if side > 0.0 else 2.8
	_side = move_toward(_side, want_side, 0.05)
	var look := int(clampf(car.speed * 0.42, 5, 12) / Track.STEP)
	var j := (car.idx + look) % n
	# le tremplin tente deux robots sur trois
	var place := lane
	for r in tr.info.ramps:
		if posmod(r[0] - car.idx, n) < 60 and int(_phase * 10.0) % 3 != 0 and want_side == 0.0:
			place = r[1]
	var off := clampf(place + sin(t * 0.7 + _phase) * 0.6 + _side, -2.8, 2.8)
	var ahead := tr.pts[j] + tr.normal(j) * off
	var want := atan2(ahead.x - car.pos.x, ahead.y - car.pos.y)
	var ref := car.vel_angle if car.drifting else lerp_angle(car.vel_angle, car.heading, 0.5)
	if car.sauce > 0.0:
		want += sin(t * 7.0 + _phase) * 0.35
	steer = clampf(-wrapf(want - ref, -PI, PI) * 3.2, -1, 1)
	var cv := 0.0
	for k in range(4, 26, 3):
		cv += absf(tr.curv[(car.idx + k) % n])
	cv /= 8.0
	drift = cv > (0.025 if car.drifting else 0.045)
