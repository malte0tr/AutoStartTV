class_name Icons extends RefCounted
## Einfache gezeichnete Symbole fuer die Touch-Bedienung (keine Schriftzeichen, sehen ueberall gleich aus).

static func put(ci: CanvasItem, n: String, c: Vector2, r: float, col: Color) -> void:
	var w := maxf(r * 0.17, 2.0)
	var P := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * r
	var poly := func(pts: Array) -> void:
		var v := PackedVector2Array()
		for q in pts: v.append(P.call(q[0], q[1]))
		ci.draw_colored_polygon(v, col)
	var line := func(pts: Array) -> void:
		var v := PackedVector2Array()
		for q in pts: v.append(P.call(q[0], q[1]))
		ci.draw_polyline(v, col, w, true)
	match n:
		"doors", "doors_shut":
			var g := 0.30 if n == "doors" else 0.05
			for e in [-1.0, 1.0]:
				ci.draw_rect(Rect2(P.call(minf(e * g, e * (g + 0.52)), -1.0), Vector2(0.52, 2.0) * r), col, false, w)
				ci.draw_rect(Rect2(P.call(minf(e * (g + 0.14), e * (g + 0.38)), -0.68), Vector2(0.24, 0.85) * r), col)
				var x: float = e * (g + 0.52 + 0.24)
				var d: float = e if n == "doors" else -e
				poly.call([[x + d * 0.24, 0.0], [x - d * 0.12, -0.28], [x - d * 0.12, 0.28]])
		"bell":
			var v := PackedVector2Array()
			for i in 13:
				var a := PI + PI * i / 12.0
				v.append(P.call(cos(a) * 0.62, -0.12 + sin(a) * 0.72))
			v.append(P.call(0.74, 0.42)); v.append(P.call(0.98, 0.62)); v.append(P.call(-0.98, 0.62)); v.append(P.call(-0.74, 0.42))
			ci.draw_colored_polygon(v, col)
			ci.draw_circle(P.call(0, 0.80), r * 0.19, col)
			ci.draw_circle(P.call(0, -0.90), r * 0.13, col)
		"horn":
			poly.call([[-0.95, -0.26], [-0.45, -0.26], [0.25, -0.78], [0.25, 0.78], [-0.45, 0.26], [-0.95, 0.26]])
			for k in [0.42, 0.78]: ci.draw_arc(P.call(0.22, 0), r * k, -0.85, 0.85, 14, col, w, true)
		"cam":
			ci.draw_rect(Rect2(P.call(-1.0, -0.52), Vector2(2.0, 1.32) * r), col, false, w)
			poly.call([[-0.45, -0.52], [-0.25, -0.86], [0.25, -0.86], [0.45, -0.52]])
			ci.draw_arc(P.call(0, 0.13), r * 0.38, 0, TAU, 22, col, w, true)
		"more":
			for x in [-0.7, 0.0, 0.7]: ci.draw_circle(P.call(x, 0), r * 0.20, col)
		"pause":
			for x in [-0.62, 0.18]: ci.draw_rect(Rect2(P.call(x, -0.8), Vector2(0.44, 1.6) * r), col)
		"prev": poly.call([[0.55, -0.85], [0.55, 0.85], [-0.75, 0.0]])
		"next": poly.call([[-0.55, -0.85], [-0.55, 0.85], [0.75, 0.0]])
		"swap":
			for e in [-1.0, 1.0]:
				line.call([[-0.85 * e, 0.38 * e], [0.55 * e, 0.38 * e]])
				poly.call([[0.98 * e, 0.38 * e], [0.45 * e, 0.38 * e - 0.32], [0.45 * e, 0.38 * e + 0.32]])
		"up":
			line.call([[0, 0.85], [0, -0.45]])
			poly.call([[0, -0.95], [-0.45, -0.30], [0.45, -0.30]])
			line.call([[-0.8, 0.85], [0.8, 0.85]])
		"close":
			line.call([[-0.65, -0.65], [0.65, 0.65]])
			line.call([[-0.65, 0.65], [0.65, -0.65]])
		"light":
			var v := PackedVector2Array()
			for i in 13:
				var a := -PI / 2 + PI * i / 12.0
				v.append(P.call(0.05 + cos(a) * 0.55, sin(a) * 0.72))
			ci.draw_colored_polygon(v, col)
			for y in [-0.6, 0.0, 0.6]: line.call([[-0.25, y], [-0.95, y * 1.25]])
		"speak":
			poly.call([[-0.95, -0.72], [0.95, -0.72], [0.95, 0.38], [0.05, 0.38], [-0.40, 0.88], [-0.40, 0.38], [-0.95, 0.38]])
		"auto":
			ci.draw_arc(c, r * 0.86, 0, TAU, 28, col, w, true)
			line.call([[-0.38, 0.45], [0.0, -0.50], [0.38, 0.45]])
			line.call([[-0.24, 0.12], [0.24, 0.12]])
		"eye":
			ci.draw_arc(P.call(0, 0.62), r * 1.12, -PI + 0.62, -0.62, 18, col, w, true)
			ci.draw_arc(P.call(0, -0.62), r * 1.12, 0.62, PI - 0.62, 18, col, w, true)
			ci.draw_circle(c, r * 0.32, col)
		"help":
			ci.draw_arc(P.call(0, -0.38), r * 0.42, -PI, PI * 0.35, 16, col, w * 1.3, true)
			line.call([[0.2, -0.02], [0.0, 0.22], [0.0, 0.42]])
			ci.draw_circle(P.call(0, 0.78), r * 0.15, col)
