class_name Gerlingen extends Bau
## Endhaltestelle Gerlingen: Mittelbahnsteig im Einschnitt, haengendes Glasdach, Glasbaustein-Aufzug, Treppe zum Platz.

const M := -5.15        # Bahnsteigmitte
var G := 7.15           # Platzhoehe

func _init(halts: Stations, path: TrackPath, st: Dictionary) -> void:
	super(halts, path, 15.0, -10.3)
	var b := MB.new()
	var gy := w._std(Color("5b6166"), 0.45)
	var strip := w._std(Color("4d5052"), 0.9)
	# Boden: um die Gleisenden herum und auf dem Mittelbahnsteig
	floor_(b, pave, -10.2, 0.4, func(_u: float) -> Array: return [-9.1, 5.45], Y0)
	floor_(b, pave, -8.0, 0.4, func(_u: float) -> Array: return [-12.7, -9.1], Y0)
	floor_(b, pave, 0.4, 4.0, func(_u: float) -> Array: return [-9.1, -1.42], Y0)
	floor_(b, pave, 0.4, 8.6, func(_u: float) -> Array: return [-12.7, -8.88], Y0)
	floor_(b, pave, 2.7, 84.0, func(_u: float) -> Array: return [gap + 2.57, -2.57])
	for q in [gap + 2.45, -2.6]: floor_(b, strip, -9.0, 84.0, func(_u: float) -> Array: return [q, q + 0.15], Y0 + 0.012)
	qd(b, conc, [0.4, -1.42, -0.8], [0.4, 2.6, -0.8], [0.4, 2.6, Y0], [0.4, -1.42, Y0], [-5, 0, 0])
	qd(b, conc, [0.4, -1.42, -0.8], [4.0, -1.42, -0.8], [4.0, -1.42, Y0], [0.4, -1.42, Y0], [2, -5, 0])
	qd(b, conc, [8.6, -12.8, -0.8], [8.6, -8.88, -0.8], [8.6, -8.88, Y0], [8.6, -12.8, Y0], [0, -10, 0])
	qd(b, conc, [-1.4, -12.9, 0], [-1.4, -9.2, 0], [-1.4, -9.2, 7.0], [-1.4, -12.9, 7.0], [-5, -11, 3])
	qd(b, conc, [-1.5, -12.75, -0.8], [1.5, -12.75, -0.8], [1.5, -12.75, 5.8], [-1.5, -12.75, 5.8], [0, -20, 2])
	qd(b, conc, [-1.5, -12.9, DECK - 0.01], [1.0, -12.9, DECK - 0.01], [1.0, -9.2, DECK - 0.01], [-1.5, -9.2, DECK - 0.01], [0, -11, 9])
	# Auskragende Decke ueber dem Gleis Richtung Nord: schraege Betonkante
	for i in 13:
		var u := -1.5 + i * 3.0; var v := minf(u + 3.0, 37.4)
		qd(b, conc, [u, -9.2, DECK - 0.02], [v, -9.2, DECK - 0.02], [v, -9.75, G + 0.9], [u, -9.75, G + 0.9], [u, -14, 6])
		qd(b, conc, [u, -9.75, G + 0.9], [v, -9.75, G + 0.9], [v, -10.1, G + 0.9], [u, -10.1, G + 0.9], [u, -10, 0])
		qd(b, conc, [u, -10.1, G + 0.9], [v, -10.1, G + 0.9], [v, -10.1, G], [u, -10.1, G], [u, -9.9, G])
	# Suedseite: niedrige Mauer, bewachsene Boeschung
	var gr := w._std(Color("5b6b38"), 1.0)
	for i in 12:
		var u := 0.4 + i * 3.09; var v := u + 3.09
		var q1 := 5.45 if u < 6.4 else 8.95
		bx(b, conc, u, v, 2.6, 2.85, -0.8, 2.4)
		qd(b, gr, [u, 2.85, 2.35], [v, 2.85, 2.35], [v, q1, G - 0.5], [u, q1, G - 0.5], [u, q1, 0])
		if u > 3.0:
			for k in 3: bush(b, rg.randf_range(u, v), rg.randf_range(3.6, q1 - 0.8), lerpf(2.4, G - 0.6, 0.45) + rg.randf_range(-1.0, 0.3), rg.randf_range(0.5, 1.1))
	# Glasfliesenwaende am Treppenabgang
	var tile := tiles(Color("8fa399"), 1.05, 1.05, 0.10)
	tile.roughness = 0.15
	tile.metallic = 0.25
	var wall := func(u0: float, q0: float, u1: float, q1: float, top0: float, top1: float, iu: float, iq: float) -> void:
		qd(b, tile, [u0, q0, Y0], [u1, q1, Y0], [u1, q1, top1], [u0, q0, top0], [iu, iq, 3])
		var n := maxi(1, int(round(Vector2(u1 - u0, q1 - q0).length() / 1.05)))
		for i in n + 1: ln(b, gy, [lerpf(u0, u1, float(i) / n), lerpf(q0, q1, float(i) / n), Y0], [lerpf(u0, u1, float(i) / n), lerpf(q0, q1, float(i) / n), lerpf(top0, top1, float(i) / n)], 0.02)
		for i in 7: ln(b, gy, [u0, q0, lerpf(Y0, top0, i / 6.0)], [u1, q1, lerpf(Y0, top1, i / 6.0)], 0.02)
	wall.call(-10.1, -3.2, -10.1, 5.45, 7.55, 7.55, -14.0, 0.0)
	wall.call(-27.2, -3.28, -10.1, -3.28, 7.75, 7.55, -15.0, 0.0)
	bx(b, h.m.dark, -10.1, -10.0, -0.6, 0.5, Y0, Y0 + 1.0)
	# Treppe und Rolltreppe
	stairs(b, pave, -11.2, -27.2, -8.6, -5.5, Y0, 7.62)
	escalator(b, -11.2, -27.2, -4.95, -3.75, Y0, 7.62)
	qd(b, conc, [-11.2, -5.45, Y0], [-27.2, -5.45, 7.6], [-27.2, -4.95, 7.6], [-11.2, -4.95, Y0], [-20, -5, 0])
	# Aufzug aus Glasbausteinen, uebereck
	var c := [[-2.8, -11.0], [-4.7, -12.6], [-6.3, -10.6], [-4.5, -9.1]]
	var gb := tiles(Color("3f5650"), 0.09, 0.09, 0.22)
	gb.roughness = 0.12
	gb.metallic = 0.3
	for i in 4:
		var a: Array = c[i]; var d: Array = c[(i + 1) % 4]
		qd(b, gb, [a[0], a[1], Y0], [d[0], d[1], Y0], [d[0], d[1], G + 3.4], [a[0], a[1], G + 3.4], [-4.6, -10.8, 3])
		ln(b, h.m.dark, [a[0], a[1], Y0], [a[0], a[1], G + 3.5], 0.09)
		for y in [Y0 + 0.1, 3.6, G - 0.1, G + 2.4, G + 3.45]: ln(b, h.m.dark, [a[0], a[1], y], [d[0], d[1], y], 0.07)
	qd(b, h.m.dark, [-2.8, -11.0, G + 3.5], [-4.7, -12.6, G + 3.5], [-6.3, -10.6, G + 3.5], [-4.5, -9.1, G + 3.5], [-4.6, -10.8, 0])
	qd(b, steel, [-3.0, -10.75, Y0], [-4.2, -9.4, Y0], [-4.2, -9.4, Y0 + 2.15], [-3.0, -10.75, Y0 + 2.15], [-4.6, -10.9, 2])
	# U-Stele, Ausgangsschild
	bx(b, h.m.board, -9.3, -9.0, -8.6, -7.6, 1.6, 6.2)
	bx(b, h.m.blue, -9.32, -8.98, -8.45, -7.75, 5.3, 6.0)
	lab(-8.96, -8.1, 5.65, "o", "U", 0.55, 0.6, Color.WHITE)
	lab(-8.96, -8.1, 4.95, "o", "U6", 0.34, 0.7, Stations.COL.U6)
	bx(b, h.m.board, 2.0, 2.1, -7.2, -3.4, 3.35, 3.95)
	for q in [-6.6, -4.0]: ln(b, gy, [2.05, q, 3.9], [2.05, q, 4.6], 0.03)
	lab(2.12, M, 3.8, "o", "Ausgang  /  exit", 0.2, 3.4, Color(0.05, 0.05, 0.06))
	lab(2.12, M, 3.51, "o", "Kirchstraße", 0.2, 3.4, Color(0.05, 0.05, 0.06))
	lab(1.98, M, 3.65, "w", "U6  Flughafen/Messe", 0.28, 3.4, Color(0.05, 0.05, 0.06))
	# Portalrahmen mit Leuchten und Richtungsschildern
	for i in 9:
		var u := 8.0 + i * 9.0
		bx(b, gy, u - 0.1, u + 0.1, M - 0.1, M + 0.1, Y0, 4.95)
		bx(b, gy, u - 0.07, u + 0.07, M - 3.4, M + 3.4, 4.85, 4.98)
		for e in [-1.0, 1.0]:
			bx(b, lit, u - 0.09, u + 0.09, M + minf(e * 1.9, e * 3.3), M + maxf(e * 1.9, e * 3.3), 4.73, 4.83)
			bx(b, gy, u - 0.05, u + 0.05, M + minf(0, e * 2.2), M + maxf(0, e * 2.2), 3.86, 3.95)
			if i % 2 == 0:
				bx(b, h.m.board, u - 0.07, u + 0.07, M + minf(e * 0.25, e * 1.95), M + maxf(e * 0.25, e * 1.95), 3.28, 3.78)
				for f in ["w", "o"]:
					var fu: float = u + (0.085 if f == "o" else -0.085)
					lab(fu, M + e * 1.1, 3.6, f, "U6  Flughafen/Messe" if f == "w" else "Ausgang  Kirchstraße", 0.19, 1.55, Color(0.06, 0.06, 0.08))
		bench(b, u + 1.2, M + 0.1, 1.0, gy)
		bench(b, u + 1.2, M - 0.1, -1.0, gy)
		if w.night > 0.2 or u > 37.0: lamp(u, M, 4.4, 1.2)
	ticket(b, 13.0, M)
	for u in [30.5, 60.0]: ticket(b, u, M)
	sos(b, 21.5, M)
	for u in [22.5, 58.0]:
		for q in [gap + 2.95, -2.95]: display(b, u, q, 3.6, 4.9 if u < 37 else DECK, true, "U6  Flughafen/Messe")
	# Tafeln an den Tunnelwaenden
	for u in [12.0, 30.0, 52.0, 74.0]: plate(b, u, -12.72, 2.6, 2.2, true, st.name)
	for u in [52.0, 74.0]: plate(b, u, 2.42, 2.6, 2.2, false, st.name)
	plate(b, 16.0, 2.6, 1.9, 2.2, false, st.name)
	_put(b, 420.0)
	_roof(gy)
	h.rim("Gerlingen", self, steel, false, func(u: float, q: float) -> bool: return u < -26.9 and q > -9 and q < -3 or q < -9.0 and u < -1.0 or q < -9.15)

func _roof(gy: Material) -> void:
	var b := MB.new()
	var hy := func(q: float) -> float: return lerpf(9.9, 8.7, (q + 9.6) / 12.2)
	var top := 11.4
	for u in [3.0, 11.0, 19.0, 27.0]:
		rd(b, steel, [u, 2.95, 2.3], [u, 2.95, top], 0.10)
		rd(b, steel, [u, -9.95, G - 0.2], [u, -9.95, top], 0.10)
		if u in [3.0, 27.0]: bx(b, steel, u - 0.12, u + 0.12, -9.95, 2.95, top - 0.3, top)
	for q in [-9.95, 2.95]: bx(b, steel, 3.0, 27.0, q - 0.12, q + 0.12, top - 0.3, top)
	for i in 9:       # Rohre laengs
		var q := lerpf(-9.4, 2.4, i / 8.0)
		rd(b, gy, [3.6, q, hy.call(q) - 0.18], [26.4, q, hy.call(q) - 0.18], 0.045, 8)
	for i in 6:
		var u := lerpf(4.0, 26.0, i / 5.0)
		rd(b, gy, [u, -9.6, hy.call(-9.6) - 0.34], [u, 2.6, hy.call(2.6) - 0.34], 0.06, 8)
		for q in [-9.4, 2.4]: ln(b, steel, [u, q, hy.call(q) - 0.2], [u, q * 1.03, top - 0.2], 0.012)
	for i in 10:
		for j in 8:
			var u := lerpf(3.4, 26.6, i / 10.0); var v := lerpf(3.4, 26.6, (i + 1) / 10.0) - 0.05
			var q0 := lerpf(-9.6, 2.6, j / 8.0); var q1 := lerpf(-9.6, 2.6, (j + 1) / 8.0) - 0.04
			qd(b, glass, [u, q0, hy.call(q0)], [v, q0, hy.call(q0)], [v, q1, hy.call(q1)], [u, q1, hy.call(q1)], [u, q0, 0])
			bx(b, h.m.dark, u - 0.05, u + 0.05, q0 - 0.05, q0 + 0.05, hy.call(q0) - 0.2, hy.call(q0) + 0.02)
	_put(b, 700.0)

func zones() -> Array:
	return [[-10.0, 0.2, -8.7, 5.2, Y0, Y0], [-10.0, 84.0, -8.5, -1.8, Y0, Y0], [-27.4, -10.8, -8.4, -5.7, 7.62, Y0], [-36.0, -27.2, -9.5, 4.0, 7.75, 7.62], [-8.0, 0.2, -12.2, -8.7, Y0, Y0]]
