class_name Shop
extends RefCounted
## Ce qui se débloque avec les pièces. Tout ce qui n'a pas de prix est offert.

const PRICES := {
	"paint": {11: 250, 12: 350, 13: 450},
	"rim": {4: 200, 5: 150, 6: 180},
	"hat": {1: 60, 2: 400, 3: 180, 4: 220, 5: 280, 6: 100},
	"horn": {1: 50, 2: 90, 3: 120, 4: 160, 5: 240},
}
## Bonus d'arrivée selon la place, multiplié selon les robots.
const BONUS := [40, 25, 15, 8]
const LEVEL := [0.75, 1.0, 1.5]

static func price(key: String, i: int) -> int:
	return PRICES.get(key, {}).get(i, 0)

static func id(key: String, i: int) -> String:
	return "%s:%d" % [key, i]

static func bonus(rank: int, level: int) -> int:
	return roundi(BONUS[clampi(rank - 1, 0, 3)] * LEVEL[level])
