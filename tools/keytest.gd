extends SceneTree
# echte Tastenereignisse gegen das laufende Spiel
var m; var bad := 0
func key(k: int, down := true) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func tap(k: int) -> void:
	key(k); await wait(2); key(k, false); await wait(2)
func wait(n: int) -> void:
	for i in n: await process_frame
func click(b: Control) -> void:
	for d in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d
		e.position = b.get_global_transform_with_canvas() * (b.size / 2.0); e.global_position = e.position
		root.push_input(e, true); await wait(2)
func chk(n: String, ok: bool) -> void:
	print("  ", n, ": ", "OK" if ok else "FEHLER"); bad += 0 if ok else 1
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await wait(3)
	m.menu.show_page(1); await wait(2); m.menu.show_page(2); await wait(2); m.menu.show_page(0)
	m.start(); await wait(5); m.auto = false
	var s = m.sim
	await tap(KEY_T); chk("T oeffnet Bahnsteigtueren", s.door_cmd[s.stations[0].side]); await tap(KEY_T); chk("T schliesst nach Warnton", s.closing > 0.0); await wait(400); chk("Tueren zu", s.doors_closed())
	await tap(KEY_W); chk("eine Raste vor", absf(s.handle - 0.1) < 0.02)
	await tap(KEY_UP); chk("Pfeil hoch", absf(s.handle - 0.2) < 0.02)
	await tap(KEY_X); chk("Rollen", s.handle == 0.0)
	await tap(KEY_S); chk("eine Raste zurueck", absf(s.handle + 0.1) < 0.02)
	key(KEY_W); await wait(200); chk("rastet bei null ein", s.handle == 0.0); key(KEY_W, false); await wait(3)
	key(KEY_W); await wait(200); key(KEY_W, false); chk("halten = stufenlos", s.handle > 0.5); await wait(2)
	await tap(KEY_B); chk("volle Bremse", s.handle == -1.0)
	for c in [[KEY_2, 1], [KEY_3, 2], [KEY_4, 3], [KEY_1, 0], [KEY_C, 1]]: await tap(c[0]); chk("Kamera %d" % c[1], m.cam_mode == c[1])
	for k in [KEY_K, KEY_H, KEY_L, KEY_N, KEY_Z, KEY_M, KEY_F1, KEY_F2, KEY_F1, KEY_F2]: await tap(k)
	chk("Ansage in Wiedergabe", s.announcement(s.idx) in m.sound.last_played)
	await tap(KEY_P); chk("Pause", m.paused); var h: float = s.handle; await tap(KEY_W); chk("Pause sperrt Hebel", s.handle == h); await tap(KEY_P); chk("weiter", not m.paused)
	await tap(KEY_SPACE); chk("Gefahrenbremsung", s.emergency or s.v == 0.0)
	m.hud.show_help = false
	await click(m.hud._open); chk("Bedienschild per Mausklick auf", m.hud.show_help)
	await wait(2); await click(m.hud._close); chk("Bedienschild per Mausklick zu", not m.hud.show_help)
	await tap(KEY_F1); chk("Bedienschild per F1 auf", m.hud.show_help)
	await tap(KEY_ESCAPE); chk("Bedienschild per Esc zu, Fahrt laeuft weiter", not m.hud.show_help and not m.paused)
	await tap(KEY_ESCAPE); await tap(KEY_ESCAPE); await wait(5); chk("Hauptmenue", not m.running and m.menu != null)
	m.menu.show_page(3); await wait(2); chk("Menueseite Haltestellen", m.menu._page.get_child_count() >= 3)
	m.menu.view.emit(9)
	for i in 60:       # laedt in Schritten
		await wait(1)
		if m.walk and not m._loading: break
	var w = m.walk; chk("Rundgang gestartet", w != null and w.i == 9 and m.auto)
	var u0: float = w.u; var q0: float = w.q
	key(KEY_W); await wait(90); key(KEY_W, false); chk("Gehen", absf(w.u - u0) + absf(w.q - q0) > 1.0)
	key(KEY_A); key(KEY_SHIFT); await wait(300); key(KEY_SHIFT, false); key(KEY_A, false); chk("bleibt auf dem Bahnsteig", w._floor(w.u, w.q) > 0.9)
	await tap(KEY_Q); chk("anderer Bahnsteig", w.q < 0.0); await tap(KEY_V); chk("Blick von oben", w.top); await tap(KEY_V); chk("wieder unten", not w.top)
	await tap(KEY_N); chk("naechste Haltestelle", w.i == 10); await tap(KEY_B); await tap(KEY_B); chk("vorige Haltestelle", w.i == 8)
	await click(w._bar.get_child(1)); chk("Knopf naechste Haltestelle", w.i == 9)
	await tap(KEY_ESCAPE); await wait(5); chk("Rundgang beendet", m.walk == null and m.menu != null and not m.running)
	m.start(); await wait(5); chk("zweite Fahrt", m.running and not m.paused); m.stop_game(); await wait(5)
	print("TASTENTEST ", "BESTANDEN" if bad == 0 else "FEHLER %d" % bad); quit(bad)
