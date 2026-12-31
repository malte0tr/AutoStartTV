extends SceneTree
# Bedienung mit dem Finger pruefen: echte Beruehrungsereignisse gegen das laufende Spiel (auch zwei Finger zugleich).
# godot --headless --fixed-fps 60 --path game -s ../tools/touchtest.gd -- --touch --dpi=280
var m; var bad := 0
func wait(n: int) -> void:
	for i in n: await process_frame
func chk(n: String, ok: bool) -> void:
	print("  ", n, ": ", "OK" if ok else "FEHLER"); bad += 0 if ok else 1
func px(p: Vector2) -> Vector2: return root.get_final_transform() * p
func down(i: int, p: Vector2) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = px(p); e.pressed = true; Input.parse_input_event(e); await wait(2)
func up(i: int, p: Vector2) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = px(p); e.pressed = false; Input.parse_input_event(e); await wait(2)
func drag(i: int, a: Vector2, b: Vector2, n := 6) -> void:
	for k in n:
		var e := InputEventScreenDrag.new(); e.index = i; e.position = px(a.lerp(b, (k + 1.0) / n)); e.relative = px(b) / n - px(a) / n; Input.parse_input_event(e); await wait(1)
func tap(p: Vector2, i := 0) -> void:
	await down(i, p); await up(i, p); await wait(2)
func mid(id: String) -> Vector2: return m.hud.pad.item(id).r.get_center()
func gui(t: String, par: Node = null) -> bool:      # sichtbaren Knopf mit dieser Aufschrift antippen
	for b in (par if par else m.layer).find_children("*", "Button", true, false):
		if b.text == t and b.is_visible_in_tree():
			await tap(b.get_global_rect().get_center()); return true
	print("  Knopf fehlt: ", t); bad += 1; return false
## Liegen alle Tasten im Bild, gross genug und ohne Ueberlappung?
func layout(pad: Pad, sz: Vector2) -> String:
	var v := []
	for it in pad.items:
		if not it.show or it.kind == "stick": continue
		var r: Rect2 = it.r
		if r.position.x < 0 or r.position.y < 0 or r.end.x > sz.x + 0.1 or r.end.y > sz.y + 0.1: return it.id + " ausserhalb"
		if minf(r.size.x, r.size.y) < 50.0: return it.id + " zu klein"
		for q in v:
			var over: bool = r.intersects(q.r)
			var sheet: bool = pad.sheet.has_area() and (pad.sheet.has_point(r.get_center()) != pad.sheet.has_point(q.r.get_center()))
			if over and not sheet: return it.id + " ueber " + q.id
		v.append(it)
	return ""
## Bildschirm nachstellen: ohne Fenster laesst sich nur die Zeichenflaeche festlegen
func screen(w: int, h: int, dpi: float) -> void:
	var b := Touch.height(Vector2i(w, h), dpi)
	var k := minf(w / 960.0, h / float(b))
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(roundi(w / k), roundi(h / k))
	await wait(2)
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await wait(3)
	await screen(1600, 720, 280)
	print("Oberflaeche ", root.get_visible_rect().size, " bei ", root.size)
	chk("Touch-Menue", m.menu is MenuTouch)
	# --- Menue
	await gui("Einstellungen"); chk("Seite Einstellungen", m.menu.page == 2)
	await gui("links"); chk("Hebel links gewaehlt", m.opt.side == 1)
	await gui("rechts"); await gui("Mittel"); chk("Grafik Mittel", m.opt.side == 0 and m.opt.gfx == 1)
	await gui("Info"); chk("Seite Info", m.menu.page == 3 and m.menu._page.get_child_count() >= 3)
	var sc: ScrollContainer = m.menu._scroll; var c := sc.get_global_rect().get_center()
	await down(0, c); await drag(0, c, c - Vector2(0, 180), 12); await up(0, c - Vector2(0, 180)); await wait(5)
	chk("Wischen blaettert", sc.scroll_vertical > 60)
	m.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST); await wait(2); chk("Zurueck zur Startseite", m.menu.page == 0)
	await gui("nach Gerlingen"); chk("Richtung Gerlingen", m.opt.dir == 1)
	await gui("nach Feuerbach"); await gui("Einzelzug, 38 m"); chk("Auswahl gemerkt", m.opt.dir == 0 and m.opt.units == 0)
	m.opt.help = true
	await gui("Fahrt beginnen")
	for k in 200:
		await wait(1)
		if m.running and not m._loading: break
	chk("Fahrt geladen", m.running and m.hud is HudTouch)
	m.auto = false; await wait(3)
	# --- Kurzanleitung
	chk("Anleitung offen", m.hud._card.visible)
	var h0: float = m.sim.handle; var t0: float = m.sim.time; await wait(5); chk("Uhr steht, solange die Anleitung offen ist", m.sim.time == t0)
	await tap(mid("doors")); chk("Tasten darunter gesperrt", m.sim.doors_closed() and m.sim.handle == h0)
	await gui("Verstanden", m.hud); chk("Anleitung zu", not m.hud._card.visible and not m.opt.help)
	# --- Tueren
	await wait(4); chk("Tuertaste ist an der Reihe", m.hud.pad.item("doors").hot)
	await tap(mid("doors")); await wait(10); chk("Tueren oeffnen", not m.sim.doors_closed())
	m.sim.exchange = 0.0; m.sim.time = m.sim.stations[0].dep; await wait(8)
	chk("Tuertaste wieder an der Reihe", m.hud.pad.item("doors").hot)
	await tap(mid("doors"))
	for k in 700:
		await wait(1)
		if m.sim.doors_closed(): break
	chk("Tueren schliessen", m.sim.doors_closed())
	# --- Hebel: ziehen, Nullraste, antippen, zweiter Finger
	var L: Rect2 = m.hud._lv; var hh: float = m.hud._half(); var z := L.get_center()
	await down(0, z); await drag(0, z, z - Vector2(0, hh * 0.5)); chk("Hebel 50 %% fahren (%.2f)" % m.sim.handle, absf(m.sim.handle - 0.5) < 0.01)
	await down(1, mid("bell")); chk("Glocke mit zweitem Finger", m.hud.pad.item("bell").down and m.hud.pad.item("lever").down)
	await up(1, mid("bell")); await drag(0, z - Vector2(0, hh * 0.5), z - Vector2(0, hh * 2.0)); chk("Hebel Anschlag 100 %", m.sim.handle == 1.0)
	await up(0, z - Vector2(0, hh * 2.0)); await wait(30); chk("Hebel bleibt stehen, Zug faehrt", m.sim.handle == 1.0 and (m.sim.v > 0.1 or not m.sim.next_signal().get("go", true)))
	await down(0, z - Vector2(0, hh)); await drag(0, z - Vector2(0, hh), z - Vector2(0, hh * 0.04)); chk("Nullraste", m.sim.handle == 0.0); await up(0, z)
	await tap(z - Vector2(0, hh * 0.6)); chk("Antippen oben: +10 %", absf(m.sim.handle - 0.1) < 0.001)
	await tap(z + Vector2(0, hh * 0.6)); await tap(z + Vector2(0, hh * 0.6)); chk("Antippen unten: -10 %", absf(m.sim.handle + 0.1) < 0.001)
	await down(0, z); await drag(0, z, z + Vector2(0, hh * 2.0)); await up(0, z); chk("Vollbremsung", m.sim.handle == -1.0)
	# --- Umsehen, Zoom, Zuruecksetzen
	var a := Vector2(root.get_visible_rect().size.x * 0.45, 210)
	await down(0, a); await drag(0, a, a + Vector2(120, 30)); await up(0, a + Vector2(120, 30)); chk("Wischen dreht den Blick", m.look.x < -0.2 and m.look.y < -0.02)
	var fov: float = m.fov
	await down(0, a); await down(1, a + Vector2(80, 0)); await drag(1, a + Vector2(80, 0), a + Vector2(200, 0)); await up(1, a); await up(0, a); chk("Zwei Finger zoomen", m.fov < fov - 5.0)
	await tap(a); await tap(a); chk("Doppeltippen setzt zurueck", m.look == Vector2.ZERO and m.fov == 62.0)
	# --- Zusatztasten
	await tap(mid("more")); chk("Zusatztasten offen", m.hud.more and m.hud.pad.item("announce").show)
	await tap(mid("announce")); chk("Ansage", not m.hud.more and (m.sound.voice.playing or not m.sound.queue.is_empty() or m.sound.last_played.size() > 0))
	await tap(mid("more")); await tap(mid("light")); chk("Licht aus", not m.lights and not m.hud.lit and m.hud.more)
	await tap(a); chk("Tippen daneben schliesst", not m.hud.more)
	for d in [true, false]:       # Maus am Tablet: ein Klick wirkt genau einmal
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; e.position = px(mid("more")); e.global_position = e.position; Input.parse_input_event(e); await wait(2)
	chk("Mausklick zaehlt einmal", m.hud.more); await tap(a)
	await tap(mid("more")); await tap(mid("auto")); chk("Autopilot an", m.auto)
	await tap(mid("doors")); chk("Tueren gehoeren dem Autopiloten", m.hud._note_t > 0.0)
	await down(0, z); await drag(0, z, z + Vector2(0, hh * 0.3)); await up(0, z); chk("Hebel uebernimmt vom Autopiloten", not m.auto)
	var cm: int = m.cam_mode
	for k in 4: await tap(mid("camera")); chk("Kamera %d" % k, m.cam_mode == (cm + k + 1) % 4)
	await tap(mid("more")); await tap(mid("bare")); chk("Anzeigen aus", m.hud.bare and not m.hud.pad.item("camera").show)
	await tap(mid("bare")); chk("Anzeigen an", not m.hud.bare and m.hud.pad.item("camera").show)
	m.sim.v = 12.0; await tap(mid("horn")); await tap(mid("emergency")); chk("Gefahrenbremsung", m.sim.emergency)
	# --- unhoerbare Geraeusche ruhen, hoerbare laufen
	var lp: Dictionary = m.sound.loops
	for k in 90: m.sim.v = 14.0; m.sound.update(1.0 / 30.0, m.sim, 0.0, 0.0, false, 0.0)
	chk("Rollgeraeusch laeuft, Regen und Tunnel ruhen", not lp.roll.stream_paused and lp.roll.playing and lp.rain.stream_paused and lp.tunnel.stream_paused)
	for k in 90: m.sim.v = 14.0; m.sound.update(1.0 / 30.0, m.sim, 0.0, 1.0, true, 0.0)
	chk("im Tunnel mit Hall", not lp.tunnel.stream_paused and AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index("Fahrzeug"), 1))
	# --- Selbstregelung der Bildqualitaet
	m.opt.fps = 1; m._quality(0)
	for k in 700: m._regulate(1.0 / 60.0)
	chk("60 Bilder/s: volle Qualitaet", m._q == 0 and Engine.max_fps == 60)
	for k in 700: m._regulate(0.05)
	chk("20 Bilder/s: sparsamste Stufe, 30 Bilder/s", m._q == 4 and Engine.max_fps == 30 and root.scaling_3d_scale < 0.7 and m.cam.far < 1000.0)
	m._quality(0); chk("zurueck auf Stufe 0", m._q == 0 and Engine.max_fps == 60)
	# --- Pause
	await down(2, z); await tap(mid("pause")); await wait(3); chk("Pause", m.paused and Engine.max_fps == 20 and m.hud._pause.visible and m.hud.pad.fingers.is_empty())
	await up(2, z); await gui("Weiter", m.hud); await wait(2); chk("Weiter", not m.paused and Engine.max_fps == 60)
	m.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST); await wait(2); chk("Zurueck-Geste haelt an", m.paused)
	m.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST); await wait(2); chk("Zurueck-Geste laeuft weiter", not m.paused)
	m.notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED); await wait(3); chk("App im Hintergrund haelt an", m.paused)
	await gui("Bedienung", m.hud); await gui("Verstanden", m.hud); await wait(2); chk("Anleitung aus der Pause", m.paused and m.hud._pause.visible)
	# --- Anordnung auf vielen Bildschirmen, beide Hebelseiten
	m._set_pause(false)
	for q in [[1280, 720, 294], [1600, 720, 270], [2400, 1080, 420], [3120, 1440, 560], [2160, 1080, 440], [1280, 800, 160], [2000, 1200, 240], [2048, 1536, 264], [2208, 1768, 370]]:
		await screen(q[0], q[1], q[2])
		for s in [false, true]:
			for mo in [false, true]:
				m.hud.left = s; m.hud.more = mo; m.hud._key = []; await wait(6)
				var e := layout(m.hud.pad, m.hud.size)
				if m.hud._in.position.x < 170.0 or m.hud._in.size.x < 380.0: e += " Instrumente"
				chk("%dx%d (%d x %d) %s%s %s" % [q[0], q[1], m.hud.size.x, m.hud.size.y, "links" if s else "rechts", " mehr" if mo else "", e], e == "")
	await screen(2400, 1080, 420); m.hud.left = false; m.hud.more = false; m.hud._key = []; await wait(4)
	await tap(mid("pause")); await wait(2); await gui("Hauptmenü", m.hud); await wait(3); chk("Zurueck im Menue", m.menu is MenuTouch and not m.running)
	# --- Rundgang
	await gui("Haltestellen"); await gui("Giebel")
	for k in 200:
		await wait(1)
		if m.walk and not m._loading: break
	chk("Rundgang", m.walk is WalkTouch and m.walk.i == 3)
	var w: WalkTouch = m.walk; await wait(3); chk("Tasten Rundgang " + layout(w.pad, w.size), layout(w.pad, w.size) == "")
	var sp := Vector2(150, w.size.y - 140); var u0 := Vector2(w.u, w.q); var yaw: float = w.yaw; var r := Vector2(w.size.x * 0.75, 300)
	await down(0, sp); await drag(0, sp, sp - Vector2(0, 40)); await down(1, r); await drag(1, r, r + Vector2(90, 0)); await wait(40)
	chk("Joystick geht, zweiter Finger dreht", u0.distance_to(Vector2(w.u, w.q)) > 0.3 and absf(w.yaw - yaw) > 0.2)
	await up(0, sp); await up(1, r); u0 = Vector2(w.u, w.q); await wait(20); chk("Loslassen haelt an", u0.is_equal_approx(Vector2(w.u, w.q)))
	await tap(w.pad.item("top").r.get_center()); chk("Von oben", w.top)
	await tap(w.pad.item("swap").r.get_center()); chk("Anderer Bahnsteig", not w.top)
	await tap(w.pad.item("next").r.get_center()); chk("Naechste Haltestelle", w.i == 4)
	await tap(w.pad.item("prev").r.get_center()); chk("Vorige Haltestelle", w.i == 3)
	w.say("Naechster Halt"); await wait(3); chk("Ansagetext", w._say.visible)
	await tap(w.pad.item("close").r.get_center()); await wait(3); chk("Rundgang beendet", m.menu is MenuTouch and m.walk == null)
	print("TOUCHTEST ", "BESTANDEN" if bad == 0 else "FEHLER: %d" % bad); quit(bad)
