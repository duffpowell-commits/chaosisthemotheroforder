extends Control
## A sheet of cut paper: shapes drawn in flat ink, in the order they were asked for. The district pages are built
## from these (district_looks.gd). It never takes a touch.

var ops: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func poly(pts: PackedVector2Array, fill: Color, line := Color.TRANSPARENT, w := 4.0) -> void:
	ops.append([0, pts, fill, line, w])


func box(r: Rect2, fill: Color, line := Color.TRANSPARENT, w := 4.0, lean := 0.0) -> void:
	poly([r.position + Vector2(lean, 0), Vector2(r.end.x + lean, r.position.y), r.end, Vector2(r.position.x, r.end.y)], fill, line, w)


func seg(a: Vector2, b: Vector2, c: Color, w := 3.0) -> void:
	ops.append([1, PackedVector2Array([a, b]), c, w])


func path(pts: PackedVector2Array, c: Color, w := 3.0) -> void:
	ops.append([1, pts, c, w])


func disc(at: Vector2, r: float, fill: Color, line := Color.TRANSPARENT, w := 4.0, sy := 1.0) -> void:
	var p := PackedVector2Array()
	for i in 28:
		p.append(at + Vector2(cos(TAU * i / 28), sin(TAU * i / 28) * sy) * r)
	poly(p, fill, line, w)


## A pointed church window, `r` its box.
func lancet(r: Rect2, fill: Color, line := Color.TRANSPARENT, w := 4.0, spring := 0.34) -> void:
	var p := PackedVector2Array([Vector2(r.position.x, r.end.y)])
	var hw := r.size.x / 2
	var h := r.size.y * spring
	for i in 10:
		var t := i / 9.0
		p.append(Vector2(r.position.x + hw * (1.0 - cos(t * PI / 2.7)) / (1.0 - cos(PI / 2.7)), r.position.y + h * (1.0 - sin(t * PI / 2.7) / sin(PI / 2.7))))
	for i in range(8, -1, -1):
		var q := p[i + 1]
		p.append(Vector2(r.end.x - (q.x - r.position.x), q.y))
	p.append(r.end)
	poly(p, fill, line, w)


func _draw() -> void:
	for o in ops:
		if o[0] == 0:
			if o[2].a > 0:
				draw_colored_polygon(o[1], o[2])
			if o[3].a > 0:
				var c: PackedVector2Array = o[1].duplicate()
				c.append(c[0])
				c.append(c[1])   # past the start, so the corner is closed
				draw_polyline(c, o[3], o[4], true)
			elif o[2].a > 0:
				var c: PackedVector2Array = o[1].duplicate()
				c.append(c[0])
				draw_polyline(c, o[2], 1.0, true)   # a soft edge
		else:
			draw_polyline(o[1], o[2], o[3], true)
