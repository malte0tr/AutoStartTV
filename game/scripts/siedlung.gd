class_name Siedlung extends Bau
## Gerlingen Siedlung: suedlich hohe Betonwand mit farbigen Wellblechtafeln und Vordach, noerdlich
## schmaler Bahnsteig an der Feuerbacher Straße mit Wartehalle.

const WT := 4.15        # Oberkante Wand

func _init(halts: Stations, path: TrackPath, st: Dictionary) -> void:
	super(halts, path, 699.0, -3.72)
	var b := MB.new()
	var a: float = st.a; var e: float = st.b
	var gy := func(u: float) -> float: return lerpf(1.4, 0.1, clampf((u - 675.0) / 70.0, 0.0, 1.0))
	floor_(b, pave, a - 0.8, e + 0.8, func(_u: float) -> Array: return [2.57, 5.0])
	floor_(b, pave, a - 0.8, e + 0.8, func(_u: float) -> Array: return [gap - 5.0, gap - 2.57])
	# Suedwand mit Deckstein
	var wall := tiles(Color("a9a8a2"), 2.6, 1.1, 0.03)
	var u := 641.0
	while u < 742.0:
		var v := u + 3.0
		qd(b, wall, [u, 5.02, -0.6], [v, 5.02, -0.6], [v, 5.02, WT], [u, 5.02, WT], [u, 9, 1])
		qd(b, wall, [u, 5.32, 0.0], [v, 5.32, 0.0], [v, 5.32, WT], [u, 5.32, WT], [u, 0, 1])
		qd(b, conc, [u, 4.98, WT], [v, 4.98, WT], [v, 5.36, WT], [u, 5.36, WT], [u, 5, 0])
		u = v
	qd(b, wall, [743.0, 5.02, -0.6], [743.0, 5.32, -0.6], [743.0, 5.32, WT], [743.0, 5.02, WT], [700, 5, 1])
	var cols := [["3f9a3c", "7a4a9c"], ["dd4f2a", "f0906a"], ["ee8a26", "f4ab58"], ["f0b42e", "f6cb66"], ["3f9f36", "62b852"], ["4a98d0", "78b8e4"], ["3fa04a", "ef9a30"]]
	for i in cols.size():      # Wellblechtafeln
		var u0: float = [645.0, 654.0, 663.5, 672.0, 680.0, 687.5, 733.0][i]; var ln_ := 4.4 if i < 3 or i == 6 else 3.2
		var n := 16
		for k in n:
			var c0 := u0 + ln_ * k / n; var c1 := u0 + ln_ * (k + 1) / n
			var d0 := 4.95 if k % 2 == 0 else 4.89; var d1 := 4.89 if k % 2 == 0 else 4.95
			qd(b, w._std(Color(cols[i][k / 2 % 2]), 0.6), [c0, d0, 2.45], [c1, d1, 2.45], [c1, d1, 3.75], [c0, d0, 3.75], [c0, 9, 3])
	for i in 34: bush(b, rg.randf_range(641.0, 741.0), rg.randf_range(5.3, 6.4), WT - 0.35, rg.randf_range(0.45, 1.0))
	for i in 26:      # Efeu haengt ueber die Mauer
		var c := rg.randf_range(642.0, 700.0); var hgt := rg.randf_range(0.4, 1.3)
		qd(b, w._std(Color("46602e") if i % 2 else Color("557036"), 1.0), [c, 4.96 - i * 0.0008, WT + 0.05], [c + rg.randf_range(0.8, 2.0), 4.96 - i * 0.0008, WT + 0.05], [c + rg.randf_range(0.8, 1.4), 4.96 - i * 0.0008, WT - hgt], [c + 0.3, 4.96 - i * 0.0008, WT - hgt * 0.7], [c, 9, 3])
	# dunkles Vordach, Plan- und Namenstafeln
	qd(b, h.m.dark, [694.0, 5.0, 3.72], [725.0, 5.0, 3.72], [725.0, 2.75, 3.95], [694.0, 2.75, 3.95], [700, 4, 0])
	qd(b, h.m.dark, [694.0, 5.0, 3.62], [725.0, 5.0, 3.62], [725.0, 2.75, 3.87], [694.0, 2.75, 3.87], [700, 4, 9])
	bx(b, h.m.dark, 694.0, 725.0, 2.7, 2.78, 3.84, 3.98)
	for i in 7: ln(b, h.m.dark, [694.5 + i * 5.0, 4.95, 3.1], [694.5 + i * 5.0, 3.2, 3.86], 0.03)
	bx(b, lit, 696.0, 723.0, 3.5, 3.6, 3.72, 3.78)
	bx(b, h.m.yellow, 706.0, 709.6, 4.82, 5.0, 1.45, 3.05)
	bx(b, h.m.orange, 709.0, 709.65, 4.8, 5.0, 1.45, 3.05)
	for i in 3: bx(b, h.m.board, 706.15 + i * 0.95, 707.0 + i * 0.95, 4.79, 4.83, 1.65, 2.85)
	plate(b, 701.5, 4.98, 2.75, 3.0, false, st.name)
	plate(b, 729.0, 4.98, 2.75, 3.0, false, st.name)
	for c in [697.0, 713.0, 719.0]: bench(b, c, 4.45, 1.0)
	sos(b, 704.0, 4.6)
	# Nordbahnsteig: Bruestung und Gelaender zur Straße
	u = a - 1.0
	while u < e:
		var v := minf(u + 4.0, e + 1.0)
		bx(b, conc, u, v, gap - 5.25, gap - 5.0, -0.6, Y0 + 0.12)
		u = v
	rail2(b, [[a - 0.8, gap - 5.12, Y0 + 0.1], [e + 0.8, gap - 5.12, Y0 + 0.1]])
	for i in 60: ln(b, h.m.post, [a + i * 1.33, gap - 5.12, Y0 + 0.65], [a + 1.33 + i * 1.33, gap - 5.12, Y0 + 0.65], 0.006)
	var gd := w._std(Color("6d7478"), 0.5)
	hall(b, 713.0, 723.5, gap - 4.7, gap - 2.2, st.name, gd, 0.32)
	ticket(b, 711.8, gap - 4.3)
	for c in [676.0, 698.0]:      # Namenstafeln auf Pfosten, zum Gleis und zur Straße
		for k in [-1.35, 1.35]: rd(b, h.m.post, [c + k, gap - 4.75, Y0], [c + k, gap - 4.75, 3.2], 0.035, 8)
		bx(b, h.m.board, c - 1.4, c + 1.4, gap - 4.78, gap - 4.72, 2.7, 3.25)
		lab(c, gap - 4.71, 2.97, "s", st.name, 0.32, 2.6, Color(0.05, 0.05, 0.06))
		lab(c, gap - 4.79, 2.97, "n", st.name, 0.32, 2.6, Color(0.05, 0.05, 0.06))
	bench(b, 703.0, gap - 4.3, -1.0)
	sos(b, 726.0, gap - 4.4)
	for q in [4.55, gap - 4.5]: bx(b, h.m.bin, 728.0, 728.4, q - 0.18, q + 0.18, 1.25, 1.9)
	for i in 5:       # hohe schlanke Mastleuchten
		led(b, 665.0 + i * 17.0, gap - 4.85, Y0, 5.6, [1.0])
		led(b, 662.0 + i * 17.0, 4.8, Y0, 5.0, [-1.0]) if i not in [2, 3] else null
	display(b, 731.0, gap - 3.3, 3.45, 3.8, true, "U6  Gerlingen")
	rd(b, h.m.dark, [731.0, gap - 4.4, Y0], [731.0, gap - 4.4, 3.7], 0.05, 8)
	display(b, 692.0, 3.5, 3.4, 3.75, true, "U6  Feuerbach Bf")
	rd(b, h.m.dark, [692.0, 4.6, Y0], [692.0, 4.6, 3.7], 0.05, 8)
	# Rampen zum Ueberweg Benzstraße, Uhrensaeule, Ampeln
	ramp(b, 749.0, e + 0.8, 1.75, 4.3, 0.05, Y0)
	ramp(b, 749.0, e + 0.8, gap - 4.6, gap - 1.75, 0.0, Y0)
	stele(b, 758.0, gap - 5.6, -0.2, "Siedlung", Color("e8942c"))
	ampel(b, 748.2, gap - 5.2, -0.1, 1.0)
	ampel(b, 753.0, 5.0, 0.1, -1.0)
	boxes(b, [744.0, 756.0, 763.0], gap / 2.0)
	_put(b, 560.0)
	if w.night > 0.2:
		for i in 5: lamp(667.0 + i * 16.0, gap - 3.4, 4.6); lamp(667.0 + i * 16.0, 3.3, 3.5)

func zones() -> Array:
	return [[659.6, 739.4, 1.95, 4.75, Y0, Y0], [659.6, 739.4, gap - 4.75, gap - 1.95, Y0, Y0], [739.0, 749.0, 2.0, 4.1, Y0, 0.1], [739.0, 749.0, gap - 4.4, gap - 2.0, Y0, 0.05], [748.6, 752.0, gap - 4.4, 4.1, 0.05, 0.05]]
