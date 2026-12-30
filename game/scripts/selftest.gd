class_name SelfTest extends RefCounted
## Faehrt die Strecke in beiden Richtungen ohne Grafik ab und prueft Halte, Ansagen, Limits.

static func run(route: Dictionary) -> int:
	var err := 0
	for east in [true, false]:
		for units in [1, 2]:
			var sim := Sim.new()
			sim.setup(route, east, units, 50000.0)
			var said := []
			var bad := []
			sim.event.connect(func(k: String, d: Variant) -> void:
				if k == "announce": said.append_array(d)
				if k == "points" and d[0] < 0: bad.append("%s @%.0f" % [d[1], sim.s]))
			var t := 0.0
			var vmax := 0.0
			while not sim.finished and t < 3000.0:
				sim.autopilot(0.05)
				sim.step(0.05)
				t += 0.05
				vmax = maxf(vmax, sim.v * 3.6)
			var miss := []
			for i in range(1, sim.stations.size()):
				var k: String = Sim.KEYS[sim.stations[i].name]
				for q in ["next_" + k, "stop_" + k]:
					if said.count(q) != 1: miss.append(q)
			for q in said:
				if not ResourceLoader.exists("res://audio/%s.wav" % q): miss.append("DATEI " + q)
				if Sound.text(q) == "": miss.append("TEXT " + q)
			var ok: bool = sim.finished and miss.is_empty() and bad.is_empty() and sim.stats.stops == 14
			print("%s %d Einheit(en): %s  Zeit %d:%02d  Halte %d  Abw. %.2f m  vmax %d  Punkte %d  spaet %d s  Fehler %s %s" % ["Ost " if east else "West", units, "OK" if ok else "FEHLER", int(t) / 60, int(t) % 60, sim.stats.stops, sim.stats.dev / 14.0, int(vmax), sim.score, int(sim.stats.late), miss, bad])
			if not ok:
				err = 1
				print("   steht bei s=%.1f idx=%d v=%.2f" % [sim.s, sim.idx, sim.v])
	# Schutzfunktionen
	var s := Sim.new()
	s.setup(route, true, 1, 50000.0)
	var chk := func(n: String, c: bool) -> int:
		print("  %s: %s" % [n, "OK" if c else "FEHLER"])
		return 0 if c else 1
	s.toggle_door("r")
	err |= chk.call("Falsche Tuerseite gesperrt", s.doors_closed() and s.score < 1000)
	s.toggle_door("l")
	s.handle = 1.0
	for i in 100: s.step(0.05)
	err |= chk.call("Anfahrsperre bei offenen Tueren", s.v == 0.0 and s.door.l > 0.99)
	s.toggle_door("l")
	for i in 90: s.step(0.05)
	s.handle = 1.0
	var g := s.next_signal()
	g.timer = 1e9
	g.go = false
	for i in 1200:
		s.step(0.05)
		if s.forced and s.v == 0.0: break
	err |= chk.call("Zwangsbremsung am Haltsignal", s.forced and s.v == 0.0 and s.s - g.s < 40.0)
	print("SELBSTTEST ", "BESTANDEN" if err == 0 else "FEHLGESCHLAGEN")
	return err
