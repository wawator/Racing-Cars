class_name Minimap
extends Control
## Petit plan du circuit, avec un point par voiture.

var track: Track
var cars: Array[Car] = []
var _line: PackedVector2Array = []

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_track(track)

func set_track(t: Track) -> void:
	track = t
	_line.clear()
	for i in range(0, track.size(), 6):
		_line.append(_at(track.pts[i]))
	_line.append(_line[0])

func _at(p: Vector2) -> Vector2:
	return (p + Vector2(56, 36)) * 1.75

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	draw_polyline(_line, Color(0.1, 0.1, 0.15, 0.45), 11, true)
	draw_polyline(_line, Color(1, 1, 1, 0.55), 6, true)
	for i in range(cars.size() - 1, -1, -1):
		if cars[i].visible:
			var p := _at(cars[i].pos)
			draw_circle(p, 9 if i == 0 else 7, Color.WHITE)
			draw_circle(p, 7 if i == 0 else 5, Models.paint_of(cars[i].look))
