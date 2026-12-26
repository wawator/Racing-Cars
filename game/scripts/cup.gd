class_name Cup
extends RefCounted
## Championnat : quatre cartes, les mêmes adversaires, des points selon la place.
## Les voitures sont repérées par leur numéro dans main.cars (0 : le joueur).

const POINTS := [10, 7, 5, 3]
const PRIZE := [150, 80, 50, 25]          # pièces selon la place finale, multipliées selon les robots
const METALS := ["bronze", "argent", "or"]   # coupe selon la force des robots
const TINTS := ["d98a4e", "ccd6e4", "ffc42e"]

var on := false            # la course en cours compte pour le championnat
var live := false          # un championnat est commencé
var level := 1
var step := 0              # courses terminées
var points := [0, 0, 0, 0]
var gained := [0, 0, 0, 0] # points de la dernière course
var places := []           # places du joueur, course après course
var looks := []            # apparence des trois adversaires
var trophies := [false, false, false]

static func maps() -> Array:
	return Track.MAPS.keys()

func begin(l: int, mine: String) -> void:
	live = true
	level = l
	step = 0
	points = [0, 0, 0, 0]
	gained = [0, 0, 0, 0]
	places = []
	var rivals := Models.KINDS.duplicate()
	rivals.erase(mine)
	rivals.shuffle()
	looks = rivals.slice(0, 3).map(func(k): return Models.robot(k))

func done() -> bool:
	return step >= maps().size()

func map() -> String:
	return maps()[mini(step, maps().size() - 1)]

## Numéros des voitures, du premier au dernier. À égalité, la dernière course départage.
func order() -> Array:
	var l := [0, 1, 2, 3]
	l.sort_custom(func(a, b):
		if points[a] != points[b]: return points[a] > points[b]
		if gained[a] != gained[b]: return gained[a] > gained[b]
		return a < b)
	return l

func rank() -> int:
	return 1 + order().find(0)

func prize() -> int:
	return roundi(PRIZE[rank() - 1] * Shop.LEVEL[level])

## Résultat d'une course : numéros des voitures dans l'ordre d'arrivée.
func record(arrival: Array) -> void:
	for i in arrival.size():
		gained[arrival[i]] = POINTS[i]
		points[arrival[i]] += POINTS[i]
	places.append(1 + arrival.find(0))
	step += 1
	if done() and rank() == 1:
		trophies[level] = true

func pack() -> Dictionary:
	return {"live": live, "level": level, "step": step, "points": points, "gained": gained, "places": places, "looks": looks, "trophies": trophies}

## Relit une sauvegarde ; au moindre doute, on repart sans championnat commencé.
func unpack(d) -> void:
	if not d is Dictionary:
		return
	var t = d.get("trophies")
	if t is Array and t.size() == 3:
		for i in 3: trophies[i] = t[i] == true
	var numbers := func(a, n: int) -> bool:
		return a is Array and a.size() == n and a.all(func(x): return x is int and x >= 0)
	if d.get("live") != true or not d.get("step") is int or d.step < 0 or d.step > maps().size() or not d.get("level") is int \
			or not numbers.call(d.get("points"), 4) or not numbers.call(d.get("gained"), 4) or not numbers.call(d.get("places"), d.step) \
			or not d.get("looks") is Array or d.looks.size() != 3:
		return
	live = true
	level = clampi(d.level, 0, 2)
	step = d.step
	points = d.points.duplicate()
	gained = d.gained.duplicate()
	places = d.places.map(func(p): return clampi(p, 1, 4))
	looks = d.looks.map(func(l): return Models.clean(l))
