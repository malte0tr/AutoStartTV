extends Node3D
## U6 Stadtbahnsimulator: Hauptmenue, Spielablauf, Eingabe, Kameras.

var route: Dictionary
var sim: Sim
var world: World
var sound: Sound
var hud: Hud
var layer: CanvasLayer
var menu: Control
var game: Node3D
var cam: Camera3D
var consist: Array[DT8Car] = []     # eigener Zug, Wagen 0 vorn
var npcs := []
var auto := false
var paused := false
var lights := true
var cam_mode := 0
var look := Vector2.ZERO
var fov := 62.0
var orbit := 22.0
var running := false
var opt := {"dir": 0, "units": 1, "tod": 0, "weather": 0, "vol": 0.8, "gfx": 0, "help": true}
var args := {}
var out_n := 0
var _shake := 0.0

const TOD := ["tag", "abend", "nacht"]
const WEATHER := ["klar", "regen", "nebel"]
const START := [14 * 3600 + 180.0, 20 * 3600 + 1080.0, 22 * 3600 + 780.0]
const CFG := "user://einstellungen.cfg"

func _ready() -> void:
	route = JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json"))
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("version"):
		print("U6 Stadtbahnsimulator ", ProjectSettings.get_setting("application/config/version"))
		get_tree().quit()
		return
	if args.has("selftest"):
		get_tree().quit(SelfTest.run(route))
		return
	_load_cfg()
	layer = CanvasLayer.new()
	add_child(layer)
	_volume()
	if args.has("shot"): _shots()
	elif args.has("auto"):       # Demofahrt: --auto [--dir=0|1] [--exit]
		opt.dir = int(args.get("dir", str(opt.dir)))
		start()
	else: _menu()

func _load_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		for k in opt: opt[k] = c.get_value("spiel", k, opt[k])

func _save_cfg() -> void:
	var c := ConfigFile.new()
	for k in opt: c.set_value("spiel", k, opt[k])
	c.save(CFG)

func _volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(opt.vol, 0.0001)))

# ---------------------------------------------------------------- Menue
func _font(w := 400) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Noto Sans", "Cantarell", "Adwaita Sans", "DejaVu Sans", "Liberation Sans", "sans-serif"])
	f.font_weight = w
	return f

func _menu(result := []) -> void:
	if menu: menu.queue_free()
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	var th := Theme.new()
	th.default_font = _font()
	th.default_font_size = 19
	menu.theme = th
	layer.add_child(menu)
	var bg := ColorRect.new()
	bg.color = Color("14171c")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(bg)
	var map := MapView.new()
	map.route = route
	map.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(map)
	var v := VBoxContainer.new()
	v.position = Vector2(70, 56)
	v.custom_minimum_size = Vector2(500, 0)
	v.add_theme_constant_override("separation", 10)
	menu.add_child(v)
	var lab := func(t: String, s: int, c: Color, w := 400) -> Label:
		var l := Label.new()
		l.text = t
		l.add_theme_font_size_override("font_size", s)
		l.add_theme_font_override("font", _font(w))
		l.add_theme_color_override("font_color", c)
		v.add_child(l)
		return l
	lab.call("U6 Stadtbahnsimulator", 44, Color("f5b800"), 800)
	lab.call("Gerlingen – Feuerbach Bahnhof  ·  DT 8.4", 21, Color(0.8, 0.83, 0.87))
	if result.size() > 0:
		lab.call("Fahrt beendet", 26, Color.WHITE, 700)
		for r in result: lab.call(r, 18, Color(0.8, 0.83, 0.87))
	var sp := Control.new()
	sp.custom_minimum_size.y = 12
	v.add_child(sp)
	for o in [["Fahrtrichtung", "dir", ["Gerlingen → Feuerbach Bahnhof", "Feuerbach Bahnhof → Gerlingen"]], ["Zugbildung", "units", ["Einzelzug (38 m)", "Doppeltraktion (77 m)"]], ["Tageszeit", "tod", ["Tag, 14:03", "Abend, 20:18", "Nacht, 22:13"]], ["Wetter", "weather", ["Klar", "Regen", "Nebel"]], ["Grafik", "gfx", ["Hoch", "Niedrig (ohne Schatten)"]]]:
		var h := HBoxContainer.new()
		v.add_child(h)
		var l := Label.new()
		l.text = o[0]
		l.custom_minimum_size.x = 170
		h.add_child(l)
		var ob := OptionButton.new()
		ob.custom_minimum_size = Vector2(330, 42)
		for t in o[2]: ob.add_item(t)
		ob.selected = clampi(opt[o[1]], 0, o[2].size() - 1)
		ob.item_selected.connect(func(i: int) -> void: opt[o[1]] = i)
		h.add_child(ob)
	var h2 := HBoxContainer.new()
	v.add_child(h2)
	var l2 := Label.new()
	l2.text = "Lautstärke"
	l2.custom_minimum_size.x = 170
	h2.add_child(l2)
	var sl := HSlider.new()
	sl.custom_minimum_size = Vector2(330, 34)
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = opt.vol
	sl.value_changed.connect(func(x: float) -> void:
		opt.vol = x
		_volume())
	h2.add_child(sl)
	var b := Button.new()
	b.text = "Fahrt beginnen"
	b.custom_minimum_size = Vector2(500, 58)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(_start_clicked)
	v.add_child(b)
	b.grab_focus()
	var h3 := HBoxContainer.new()
	h3.add_theme_constant_override("separation", 10)
	v.add_child(h3)
	for e in [["Vollbild", _fullscreen], ["Beenden", func() -> void: get_tree().quit()]]:
		var q := Button.new()
		q.text = e[0]
		q.custom_minimum_size = Vector2(245, 42)
		q.pressed.connect(e[1])
		h3.add_child(q)
	var cr := Label.new()
	cr.text = "Kartendaten © OpenStreetMap-Mitwirkende (ODbL), Overture Maps Foundation · Höhen: Terrain Tiles (AWS Open Data) · Kein offizielles Produkt der SSB AG"
	cr.add_theme_font_size_override("font_size", 13)
	cr.add_theme_color_override("font_color", Color(0.55, 0.58, 0.62))
	cr.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	cr.offset_left = 70
	cr.offset_top = -40
	cr.offset_bottom = -16
	menu.add_child(cr)

func _fullscreen() -> void:
	var w := get_window()
	w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func _start_clicked() -> void:
	_save_cfg()
	var l := Label.new()
	l.text = "Strecke wird geladen …"
	l.add_theme_font_size_override("font_size", 34)
	var bg := ColorRect.new()
	bg.color = Color("14171c")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(bg)
	l.set_anchors_preset(Control.PRESET_CENTER)
	bg.add_child(l)
	await get_tree().process_frame
	await get_tree().process_frame
	start()

# ---------------------------------------------------------------- Spielstart
func start() -> void:
	if menu:
		menu.queue_free()
		menu = null
	game = Node3D.new()
	add_child(game)
	sim = Sim.new()
	sim.setup(route, opt.dir == 0, opt.units + 1, START[opt.tod])
	sim.event.connect(_on_event)
	world = World.new()
	game.add_child(world)
	world.detail = 1.0 if opt.gfx == 0 else 0.6
	get_viewport().msaa_3d = Viewport.MSAA_4X if opt.gfx == 0 else Viewport.MSAA_DISABLED
	world.build(route, sim, TOD[opt.tod], WEATHER[opt.weather])
	sound = Sound.new()
	game.add_child(sound)
	consist = _train(sim.units, "U6 Flughafen/Messe" if sim.east else "U6 Gerlingen", 3007, true)
	npcs = []
	for i in 3: npcs.append({"cars": _train(1, "U6 Gerlingen" if sim.east else "U13 Hedelfingen" if i == 1 else "U6 Flughafen/Messe", 3021 + i * 14, false), "s": 1500.0 + i * 2700.0, "v": 0.0, "wait": 0.0, "k": 0})
	cam = Camera3D.new()
	cam.near = 0.06
	cam.far = 3000.0
	cam.current = true
	game.add_child(cam)
	hud = Hud.new()
	hud.sim = sim
	hud.show_help = opt.help
	layer.add_child(hud)
	sound.speaking.connect(func(k: String) -> void: hud.subtitle = Sound.text(k))
	auto = args.has("auto")
	lights = true
	paused = false
	running = true
	cam_mode = 0
	look = Vector2.ZERO
	for i in npcs.size(): _npc_station(npcs[i])
	sound.announce(["line_east" if sim.east else "line_west"])

func _train(units: int, d: String, num: int, fancy: bool) -> Array[DT8Car]:
	var r: Array[DT8Car] = []
	for i in units * 2:
		var c := DT8Car.new(str(num + i), fancy)
		game.add_child(c)
		c.set_dest(d)
		r.append(c)
	return r

func _place(cars: Array[DT8Car], p: TrackPath, s: float) -> void:
	for i in cars.size():
		var mid := s - DT8Car.HALF - i * Sim.CAR_PITCH
		var a := p.pos(mid + 5.9)
		var b := p.pos(mid - 5.9)
		var f := (a - b).normalized()
		if i % 2 == 1: f = -f
		var r := f.cross(Vector3.UP).normalized()
		cars[i].transform = Transform3D(Basis(r, r.cross(f), -f), (a + b) * 0.5)

func stop_game(result := []) -> void:
	running = false
	hud.queue_free()
	game.queue_free()
	hud = null
	_menu(result)

# ---------------------------------------------------------------- Ablauf
func _process(dt: float) -> void:
	if not running: return
	dt = minf(dt, 0.1)
	hud.paused = paused
	hud.auto = auto
	AudioServer.set_bus_mute(0, paused)
	if paused: return
	if auto: sim.autopilot(dt)
	else: _handle(dt)
	var s0 := sim.s
	for i in 4: sim.step(dt / 4.0)
	if sim.finished and not _ending: _end()
	if not running: return
	for c in consist: c.roll((sim.s - s0) * (1.0 if consist.find(c) % 2 == 0 else -1.0))
	_npc(dt)
	refresh(dt)

func refresh(dt: float) -> void:
	_place(consist, sim.path, sim.s)
	var tunnel := sim.in_tunnel(sim.s - 3.0)
	for i in consist.size():
		var even := i % 2 == 0
		consist[i].set_door(1.0 if even else -1.0, sim.door.r)
		consist[i].set_door(-1.0 if even else 1.0, sim.door.l)
		var e := 0.0
		if i == 0: e = 6.0 if world.night > 0.2 or tunnel or world.fog_on else 0.0
		consist[i].set_inner(world.night > 0.2 or tunnel)
		consist[i].set_lights(i == 0 and lights, e, i == consist.size() - 1)
	consist[0].set_cab(sim.v * 3.6, sim.handle, "U6  %s\n%s\nTÜREN %s" % [Hud.clock(sim.time), sim.stations[sim.idx].name.left(20), "ZU" if sim.doors_closed() else "OFFEN"])
	var doors := []
	for i in consist.size():
		for z in DT8Car.DOORS: doors.append(sim.s - DT8Car.HALF - i * Sim.CAR_PITCH - z * (1.0 if i % 2 == 0 else -1.0))
	if sim.at_station or sim.door.l + sim.door.r > 0.0: world.board(dt, sim.idx, doors, sim.door.l + sim.door.r > 0.9, out_n)
	_camera(dt)
	var cs := cam.global_position
	world.update(dt, cs, tunnel)
	var k := absf(sim.path.dir(sim.s - 5.0).signed_angle_to(sim.path.dir(sim.s + 5.0), Vector3.UP)) / 10.0
	sound.update(dt, sim, 1.0 if cam_mode in [1, 3] else 0.0, world.tun, world.rain != null, k)

func _handle(dt: float) -> void:
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): _lever(dt * 0.7)
	elif Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): _lever(-dt * 0.7)
	else: _zero = false

var _zero := false
func _lever(d: float) -> void:
	if _zero: return
	var o := sim.handle
	sim.handle = clampf(o + d, -1.0, 1.0)
	if o * sim.handle < 0.0:       # Raste in Nullstellung
		sim.handle = 0.0
		_zero = true

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F11: _fullscreen()
	if not running: return
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		look.x = wrapf(look.x - e.relative.x * 0.004, -PI, PI)
		look.y = clampf(look.y - e.relative.y * 0.004, -1.2, 1.2)
	if e is InputEventMouseButton and e.pressed:
		var z := -1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else 0.0
		if cam_mode in [1, 3]: orbit = clampf(orbit + z * 2.0, 6.0, 90.0)
		else: fov = clampf(fov + z * 3.0, 25.0, 85.0)
	if not (e is InputEventKey) or not e.pressed or e.echo: return
	match e.physical_keycode:
		KEY_X:
			sim.handle = 0.0
			sound.one("click", -10)
		KEY_SPACE: sim.set_emergency()
		KEY_Q: sim.toggle_door("l")
		KEY_E: sim.toggle_door("r")
		KEY_K: sound.one("bell")
		KEY_H: sound.one("horn", -3)
		KEY_N: if sim.idx > 0: sound.announce(sim.announcement(sim.idx))
		KEY_M: sound.announce(["verzoegerung"])
		KEY_L:
			lights = not lights
			sound.one("click", -8)
		KEY_C:
			cam_mode = (cam_mode + 1) % 4
			look = Vector2.ZERO
		KEY_F1:
			hud.show_help = not hud.show_help
			opt.help = hud.show_help
			_save_cfg()
		KEY_F2: hud.visible = not hud.visible
		KEY_F5: auto = not auto
		KEY_P: paused = not paused
		KEY_ESCAPE:
			if paused:
				paused = false
				AudioServer.set_bus_mute(0, false)
				stop_game()
			else: paused = true

func _on_event(k: String, d: Variant) -> void:
	match k:
		"announce": sound.announce(d)
		"closing":
			sound.announce(["zurueck"])
			sound.one("door_beep", -12)
		"opening", "door_move": sound.one("door_move", -5)
		"signal": world.signal_changed(d)
		"msg":
			hud.say(d)
			sound.one("warn", -10)
		"points": hud.pts.append([d, 5.0])
		"exchange": out_n = d[1]
		"emergency": sound.one("bell", -4)
		"released": sound.one("brake_rel", -8)

var _ending := false
func _end() -> void:
	_ending = true
	hud.say("Fahrt beendet")
	await get_tree().create_timer(4.0).timeout
	_ending = false
	if not running: return
	var st := sim.stats
	if args.has("exit"):
		print("FAHRT BEENDET  Punkte %d  Halte %d  Ansagen %d  Fahrgaeste %d" % [sim.score, st.stops, sound.last_played.size(), sim.pax_total])
		get_tree().quit()
		return
	stop_game(["Punkte: %d" % sim.score, "Halte: %d  ·  mittlere Abweichung %.1f m" % [st.stops, st.dev / maxf(st.stops, 1)],
		"Ankunft: %s" % ("pünktlich" if st.late < 40 else "+%d min" % int(ceil(st.late / 60.0))), "Fahrgäste: %d  ·  Zu schnell: %d s" % [sim.pax_total, int(st.speeding)]])

# ---------------------------------------------------------------- Gegenzuege
func _npc_station(n: Dictionary) -> void:
	n.k = 0
	var sts: Array = route["west" if sim.east else "east"].stations
	while n.k < sts.size() and sts[n.k].stop < n.s: n.k += 1

func _npc(dt: float) -> void:
	var sts: Array = route["west" if sim.east else "east"].stations
	world.others = []
	for n in npcs:
		var p := world._opp
		if n.wait > 0.0: n.wait -= dt
		else:
			var t := 14.0
			if n.k < sts.size(): t = minf(t, sqrt(2.0 * 0.8 * maxf(0.0, sts[n.k].stop - n.s)))
			n.v = move_toward(n.v, t, dt * 1.0)
			n.s += n.v * dt
			if n.k < sts.size() and sts[n.k].stop - n.s < 0.2:
				n.wait = 18.0
				n.v = 0.0
				n.s = sts[n.k].stop + 0.3
				n.k += 1
				if n.k >= sts.size():       # am Linienende neu einsetzen
					n.s = 45.0
					n.k = 0
					n.wait = 5.0
		_place(n.cars, p, n.s)
		n.cars[0].set_lights(true, 0.0, false)
		n.cars[1].set_lights(false, 0.0, true)
		var side: float = 1.0 if n.k > 0 and sts[n.k - 1].side == "r" else -1.0
		var o := clampf(minf(18.0 - n.wait, n.wait - 1.0) / 1.5, 0.0, 1.0) if n.wait > 0.0 else 0.0
		n.cars[0].set_door(side, o)
		n.cars[1].set_door(-side, o)
		world.others.append(p.length - n.s if sim.east else n.s)

# ---------------------------------------------------------------- Kameras
func _camera(dt: float) -> void:
	var c := consist[0]
	cam.fov = fov
	_shake += sim.v * dt
	var sh := Vector3(sin(_shake * 0.9) * 0.004, sin(_shake * 1.7) * 0.003, 0) * clampf(sim.v / 15.0, 0.0, 1.0)
	match cam_mode:
		0:
			cam.global_transform = c.global_transform * Transform3D(Basis.from_euler(Vector3(look.y - 0.045, look.x, 0)), Vector3(0.0, 2.38, -DT8Car.HALF + 1.62) + sh)
		1:
			var t := c.global_position + Vector3.UP * 2.0
			var yaw := c.global_rotation.y + 0.55 + look.x
			cam.global_position = t + Vector3(sin(yaw) * -1.0, 0.22 - look.y * 0.5, -cos(yaw)).normalized() * orbit if not world.tun > 0.5 else c.global_transform * Vector3(0.0, 3.2, -DT8Car.HALF - 9.0)
			cam.look_at(t)
		2:
			cam.global_transform = c.global_transform * Transform3D(Basis.from_euler(Vector3(look.y - 0.06, look.x + PI, 0)), Vector3(0.0, 2.62, -6.3) + sh)
		3:
			var u := sim.s + 38.0
			if _fix < 0.0 or _fix < sim.s - 55.0 or _fix > sim.s + 90.0: _fix = u
			var tn := sim.in_tunnel(_fix)
			var x := sim.path.xf(_fix, 2.1, 2.4 if tn else 2.8)
			cam.global_position = x.origin
			cam.look_at(sim.path.pos(clampf(_fix, sim.s - 30.0, sim.s - 3.0)) + Vector3.UP * 1.9)

var _fix := -1.0

# ---------------------------------------------------------------- Bildschirmfotos fuer Tests
func _shots() -> void:
	# --shot=km:kamera[:yaw],... --out=DIR
	opt.dir = int(args.get("dir", "0"))
	opt.tod = int(args.get("tod", "0"))
	opt.weather = int(args.get("weather", "0"))
	opt.units = int(args.get("units", "1"))
	opt.gfx = int(args.get("gfx", "0"))
	opt.help = false
	start()
	running = false
	var i := 0
	for q in String(args.shot).split(","):
		var a := q.split(":")
		sim.s = float(a[0])
		sim.v = 8.0 if a[0].to_float() > 90 else 0.0
		for k in sim.stations.size():
			if sim.stations[k].b + 5.0 >= sim.s:
				sim.idx = k
				break
		for g in sim.signals: g.passed = g.s < sim.s
		cam_mode = int(a[1]) if a.size() > 1 else 0
		look = Vector2(float(a[2]) if a.size() > 2 else 0.0, float(a[3]) if a.size() > 3 else 0.0)
		_fix = -1.0
		if a.size() > 4: sim.door[sim.stations[sim.idx].side] = 1.0
		hud.visible = not args.has("nohud")
		world.tun = 1.0 if sim.in_tunnel(sim.s - 3.0) else 0.0
		for k in 3:
			_npc(0.03)
			refresh(0.03)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		print("km ", a[0], "  Draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "  Prim ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		get_viewport().get_texture().get_image().save_png("%s/s%02d.png" % [args.get("out", "."), i])
		i += 1
	if args.has("menu"):
		stop_game()
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/menu.png" % args.get("out", "."))
	get_tree().quit()
