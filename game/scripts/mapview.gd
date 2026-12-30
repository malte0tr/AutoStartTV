class_name MapView extends Control
## Lagegetreue Streckenkarte im Hauptmenue.
var route: Dictionary

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var p := TrackPath.new(route.east)
	var x0 := 715.0
	var sc := (size.x - x0 - 130.0) / (p.pts[-1].x - p.pts[0].x)
	var y0 := size.y * 0.5
	var mp := func(v: Vector3) -> Vector2: return Vector2(x0 + (v.x - p.pts[0].x) * sc, y0 + (v.z + 380.0) * sc)
	for w in route.ways:
		var l := PackedVector2Array()
		for i in range(0, w.p.size(), 3): l.append(mp.call(Vector3(w.p[i], 0, w.p[i + 2])))
		if l.size() > 1: draw_polyline(l, Color(0.24, 0.215, 0.29), 1.0 + (1.0 if w.c in ["primary", "secondary"] else 0.0), true)
	var tr := PackedVector2Array()
	for i in range(0, p.pts.size(), 4): tr.append(mp.call(p.pts[i]))
	draw_polyline(tr, UI.LINE.lightened(0.25), 6.0, true)
	var f := get_theme_default_font()
	var n := 0
	for s in route.east.stations:
		var c: Vector2 = mp.call(p.pos(s.stop - 40.0))
		draw_circle(c, 8.0, UI.LINE.lightened(0.25))
		draw_circle(c, 4.0, Color.WHITE)
		draw_set_transform(c, -PI / 4 if n % 2 == 0 and s.name != "Wolfbusch" else PI / 4)
		draw_string(f, Vector2(14, 5), s.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.88, 0.9, 0.93))
		draw_set_transform(Vector2.ZERO)
		n += 1
