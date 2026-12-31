class_name SelfTest extends RefCounted
## Faehrt die Strecke in beiden Richtungen ohne Grafik ab und prueft Halte, Ansagen, Limits.

static func run(route: Dictionary) -> int:
	var err := 0
	for leg: String in ["", "-", "E1", "E2", "W1", "W2"]:       # Stammstrecke und die vier Fahrwege mit Weichen
		var east: bool = leg == "" or leg.begins_with("E")
		for units in ([1, 2] if leg.length() < 2 else [2]):
			var sim := Sim.new()
			sim.setup(route, east, units, 50000.0, leg.trim_prefix("-"))
			var said := []
			var bad := []
			sim.event.connect(func(k: String, d: Variant) -> void:
				if k == "announce": said.append(d)
				if k == "points" and d[0] < 0: bad.append("%s @%.0f" % [d[1], sim.s]))
			var t := 0.0
			var vmax := 0.0
			while not sim.finished and t < 3000.0:
				sim.autopilot(0.05)
				sim.step(0.05)
				t += 0.05
				vmax = maxf(vmax, sim.v * 3.6)
			var miss := []
			var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ansagen.json"))
			for i in range(1, sim.stations.size()):
				if said.count(sim.announcement(i)) != 1: miss.append(sim.announcement(i))
			for q in said:
				if not ResourceLoader.exists("res://audio/%s.wav" % q): miss.append("DATEI " + q)
				if not texts.has(q): miss.append("TEXT " + q)
			for i in sim.stations.size():       # "links aussteigen" genau dort, wo der Bahnsteig links liegt
				if i == sim.stations.size() - 1 or i == 0 and leg.length() == 2: continue       # Endhalt hat eigenen Text
				if (sim.stations[i].side == "l") != (texts[sim.announcement(i)] as String).contains("links aussteigen"): miss.append("SEITE " + sim.stations[i].name)
			var ok: bool = sim.finished and miss.is_empty() and bad.is_empty() and sim.stats.stops == 14
			print("%s %d Einheit(en): %s  Zeit %d:%02d  Halte %d  Abw. %.2f m  vmax %d  Punkte %d  spaet %d s  Fehler %s %s" % ["%-4s" % (leg if leg.length() == 2 else "Ost" if east else "West"), units, "OK" if ok else "FEHLER", int(t) / 60, int(t) % 60, sim.stats.stops, sim.stats.dev / 14.0, int(vmax), sim.score, int(sim.stats.late), miss, bad])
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
	# Tastenbelegung
	Keys.reset()
	var w: int = Keys.map.power
	err |= chk.call("Feste Taste abgelehnt", Keys.assign("bell", KEY_F1) != "" and Keys.map.bell == KEY_K)
	err |= chk.call("Doppelbelegung wird getauscht", Keys.assign("bell", w) == "" and Keys.map.bell == w and Keys.map.power == KEY_K)
	var bad := ConfigFile.new()
	bad.set_value("tasten", "power", "kaputt")
	Keys.load_cfg(bad)
	err |= chk.call("Beschaedigte Belegung faellt auf Voreinstellung zurueck", Keys.map.power == KEY_W)
	err |= chk.call("Schriften werden geteilt (Grafikspeicher)", UI.font(700) == UI.font(700))
	err |= chk.call("Linien am Schild Feuerbach Bahnhof", Stations.lines("Feuerbach Bahnhof", true).size() == 3 and Stations.lines("Gerlingen", true).size() == 1)
	# Stadtbahn-Schilder: Standort (0 = Bahnsteiganfang, 1 = Ende in Fahrtrichtung, - = keins)
	var want := {"Gerlingen": "--", "Gerlingen Siedlung": "10", "Giebel": "01", "Weilimdorf Löwen-Markt": "--", "Föhrich": "--", "Wilhelm-Geiger-Platz": "--"}
	var pos_ok := true
	for d in ["east", "west"]:
		for q in route[d].stations:
			var x := Stations.sign_pos(q, d == "east")
			var got := "-" if x < 0.0 else "1" if x > (q.a + q.b) / 2.0 else "0"
			if got != (want.get(q.name, "11") as String)[0 if d == "east" else 1]: pos_ok = false
	err |= chk.call("Standorte der Stadtbahn-Schilder", pos_ok)
	var en: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ansagen.json"))
	err |= chk.call("Englische Ansagen Feuerbach Bahnhof", Sim.ENGLISH.values().all(func(k: String) -> bool: return en.has(k) and ResourceLoader.exists("res://audio/%s.wav" % k)))
	err |= chk.call("Zugbetrieb 25 min ohne Beruehrung, Gerlingen abwechselnd Gleis 1 und 2", _traffic(route))
	print("SELBSTTEST ", "BESTANDEN" if err == 0 else "FEHLGESCHLAGEN")
	return err

static func _traffic(route: Dictionary) -> bool:
	var T := Traffic.new(route)
	T.setup()
	var seq := []
	var st := {}
	for i in 15000:
		T.step(0.1)
		for x in T.trains:
			if x.st == "dwell" and st.get(x.id, "") != "dwell" and T.L(x).sts[x.k - 1].name == "Gerlingen": seq.append(x.leg)
			st[x.id] = x.st
		if i % 10: continue
		var pts := []
		for x in T.trains:
			if x.st != "gone":
				for c in [9.2, 28.4]: pts.append([x.id, T.L(x).path.pos(x.s - c)])
		for a in pts.size():
			for b in range(a + 1, pts.size()):
				if pts[a][0] != pts[b][0] and (pts[a][1] as Vector3).distance_to(pts[b][1]) < 2.8: return false
	for i in seq.size() - 1:
		if seq[i] == seq[i + 1]: return false
	return seq.size() >= 2
