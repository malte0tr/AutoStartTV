class_name MapView extends Control
## Lagegetreue Streckenkarte im Hauptmenue.
var route: Dictionary
var compact := false       # Handymenue: Karte fuellt ihr Feld, Namen nur bei genug Hoehe

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var p := TrackPath.new(route.east)
	var x0 := 715.0
	var sc := (size.x - x0 - 130.0) / (p.pts[-1].x - p.pts[0].x)
	var y0 := size.y * 0.5
	var names := true
	if compact:
		var lo := Vector2(INF, INF); var hi := -lo
		for v in p.pts:
			lo = lo.min(Vector2(v.x, v.z)); hi = hi.max(Vector2(v.x, v.z))
		names = size.y > 330.0
		var room := size - (Vector2(170, 210) if names else Vector2(40, 30))
		sc = minf(room.x / (hi.x - lo.x), room.y / (hi.y - lo.y))
		x0 = (size.x - (hi.x + lo.x - 2.0 * p.pts[0].x) * sc) / 2.0
		y0 = size.y / 2.0 - ((hi.y + lo.y) / 2.0 + 380.0) * sc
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
		if not names: continue
		draw_set_transform(c, -PI / 4 if n % 2 == 0 and s.name != "Wolfbusch" else PI / 4)
		draw_string(f, Vector2(14, 5), s.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.88, 0.9, 0.93))
		draw_set_transform(Vector2.ZERO)
		n += 1
