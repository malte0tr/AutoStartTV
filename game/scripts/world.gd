class_name World extends Node3D
## Statische Welt aus den Geodaten, Licht, Wetter, Signale, Fahrgaeste, Autos.

var route: Dictionary
var detail := 1.0             # Sichtweitenfaktor: Hoch 1, Mittel 0,6 (ohne Schatten), Niedrig 0,4
var far := 3000.0             # Sichtweite der Kamera; darunter blendet Dunst zum Horizont hin aus
var sim: Sim
var env: Environment
var sun: DirectionalLight3D
var wet := 0.0
var night := 0.0
var fog_on := false
var rain: CPUParticles3D
var day_ambient := 1.0
var day_sun := 1.0
var tun := 0.0
var bmat: ShaderMaterial
var sig_nodes := []
var people := {}           # Stationsindex -> {mm, list}
var ways := []
var cars: MultiMeshInstance3D
var carlist := []
var lampmat: StandardMaterial3D
var _opp: TrackPath
var _t := 0.0
var halts: Stations
var dyn: Node3D          # Signale, Tafeln und Fahrgaeste des befahrenen Fahrwegs

const HALLS := {"Wilhelm-Geiger-Platz": 28.0, "Gerlingen": 24.0, "Weilimdorf Löwen-Markt": 38.0, "Föhrich": 26.0}
const SKY := {"tag": [Color("3f77b8"), Color("b9cbd8"), 1.05, 0.5, Vector3(-46, 35, 0), Color(1, 0.96, 0.88), 0.0],
	"abend": [Color("3a4a78"), Color("e8a56c"), 0.85, 0.42, Vector3(-9, 62, 0), Color(1, 0.68, 0.42), 0.45],
	"nacht": [Color("05070f"), Color("1c2336"), 0.07, 0.34, Vector3(-50, -60, 0), Color(0.6, 0.7, 1), 1.0]}

func _notification(what: int) -> void:
	# Haltestellen und ihre Bauteile verweisen aufeinander: beim Beenden trennen, sonst bleibt beides im Speicher
	if what == NOTIFICATION_PREDELETE and halts: halts.close()

func build(p_route: Dictionary, p_sim: Sim, tod: String, weather: String) -> void:
	for t in steps(p_route, p_sim, tod, weather): t.call()

## Aufbau in einzelnen Schritten fuer den Ladebalken
func steps(p_route: Dictionary, p_sim: Sim, tod: String, weather: String) -> Array[Callable]:
	route = p_route
	sim = p_sim
	return [_environment.bind(tod, weather), _static, _trees, _instances, _halts.bind("east"), _halts.bind("west"), _cars, set_sim.bind(p_sim)]

## Nach dem Wenden: neuer Fahrweg
func set_sim(p_sim: Sim) -> void:
	sim = p_sim
	if dyn: dyn.queue_free()
	dyn = Node3D.new()
	add_child(dyn)
	people = {}
	_opp = TrackPath.new(route["west" if sim.east else "east"])
	_signals()
	_signs()
	_people()

# ---------------------------------------------------------------- Licht und Wetter
func _environment(tod: String, weather: String) -> void:
	var c: Array = SKY[tod]
	night = c[6]
	var gray := 0.0 if weather == "klar" else 0.75
	env = Environment.new()
	wet = 1.0 if weather == "regen" else 0.0
	var g := (c[1] as Color).lerp(Color.from_hsv(0.58, 0.06, (c[1] as Color).v * 0.85), gray)
	var lit := Color(1, 0.98, 0.95) if tod == "tag" else Color(1, 0.72, 0.55) if tod == "abend" else Color(0.10, 0.11, 0.16)
	var top_c := (c[0] as Color).lerp(g.darkened(0.12), gray)
	var s := Sky.new()
	s.sky_material = _shader("sky", {"top": top_c, "horizon": g, "cloud_lit": lit.lerp(g, gray), "cloud_dark": (c[0] as Color).lerp(g, 0.6).darkened(0.12 + gray * 0.2), "cover": 0.38 + gray * 0.75, "stars": 1.0 if tod == "nacht" else 0.0})
	s.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = g.lerp(Color(0.75, 0.82, 0.95) * maxf(g.v, 0.3), 0.6)
	day_ambient = c[3] * (1.25 if gray > 0.0 and tod != "nacht" else 1.0)
	if tod == "nacht": day_ambient *= 3.0
	env.ambient_light_energy = day_ambient
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.2
	env.tonemap_exposure = 1.0
	env.glow_enabled = night > 0.2
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = g
	env.fog_sky_affect = 0.0 if weather != "nebel" else 1.0
	env.fog_density = {"klar": 0.00035, "regen": 0.0016, "nebel": 0.009}[weather]
	fog_on = weather == "nebel"
	if far < 2900.0: haze(far)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = c[4]
	sun.light_color = c[5]
	day_sun = c[2] * (1.0 - gray * 0.8)
	sun.light_energy = day_sun
	sun.shadow_enabled = detail >= 1.0
	sun.directional_shadow_max_distance = 160.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_bias = 0.05
	sun.shadow_opacity = 1.0 - gray * 0.6
	add_child(sun)
	if weather == "regen":
		rain = CPUParticles3D.new()
		rain.amount = 1400
		rain.lifetime = 0.7
		rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		rain.emission_box_extents = Vector3(16, 1, 16)
		rain.direction = Vector3.DOWN
		rain.spread = 2.0
		rain.initial_velocity_min = 17.0
		rain.initial_velocity_max = 20.0
		rain.local_coords = false
		var q := BoxMesh.new()
		q.size = Vector3(0.008, 0.45, 0.008)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.75, 0.8, 0.88, 0.28) if night < 0.9 else Color(0.5, 0.55, 0.6, 0.18)
		q.material = m
		rain.mesh = q
		add_child(rain)

## Verkuerzte Sichtweite im Dunst verschwinden lassen
func haze(end: float) -> void:
	if env.fog_density >= 0.0009 and env.fog_mode == Environment.FOG_MODE_EXPONENTIAL: env.fog_density = maxf(env.fog_density, 3.0 / end)
	else:
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_density = 1.0
		env.fog_depth_begin = end * 0.25
		env.fog_depth_end = end * 0.96
		env.fog_depth_curve = 1.3

func update(dt: float, cam: Vector3, tunnel: bool) -> void:
	_t += dt
	halts.tick(sim.time)
	tun = move_toward(tun, 1.0 if tunnel else 0.0, dt * 1.6)
	var dark := tun        # im Lichthof Wilhelm-Geiger-Platz faellt Tageslicht herein
	var hall := 0.0
	for k in HALLS:       # offene Hallen: halbe Laenge, in der noch Tageslicht herrscht
		if halts.built.has(k): hall = maxf(hall, 1.0 - smoothstep(HALLS[k], HALLS[k] + 32.0, cam.distance_to(halts.built[k].o)))
	dark *= 1.0 - (0.9 if sun.shadow_enabled else 0.3) * hall
	env.ambient_light_energy = lerpf(day_ambient, lerpf(0.42, 0.42 + 0.5 * (1.0 - night), hall), tun)
	sun.light_energy = day_sun * (1.0 - dark)
	sun.visible = dark < 0.99
	if rain:
		rain.global_position = cam + Vector3(0, 11, 0)
		rain.emitting = not tunnel
	_move_cars(dt, cam)

# ---------------------------------------------------------------- Netze
static var _lite := {}
## Auf dem Handy die sparsame Fassung (#ifdef LITE)
static func shader(n: String) -> Shader:
	var s: Shader = load("res://shaders/%s.gdshader" % n)
	if not Touch.on: return s
	if not _lite.has(n):
		var q := Shader.new()
		q.code = _with_lite(s.code)
		_lite[n] = q
	return _lite[n]

static func _with_lite(c: String) -> String:
	var i := c.find(";") + 1
	return c.left(i) + "\n#define LITE\n" + c.substr(i).replace("#include \"noise", "#include \"res://shaders/noise")

func _shader(n: String, p := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(n)
	for k in p: m.set_shader_parameter(k, p[k])
	return m

func _static() -> void:
	bmat = _shader("building", {"night": night})
	var ms := {"building": bmat, "tunnel": _shader("tunnel"), "vcol": _shader("roof"), "concrete": _shader("concrete"), "platform": _shader("surface", {"grain": 0.04, "scale": 9.0, "rough": 0.85, "wet": wet}),
		"ballast": _shader("surface", {"grain": 0.32, "scale": 14.0}), "rail": _shader("surface", {"grain": 0.0, "rough": 0.35, "metal": 0.5}), "metal": _shader("surface", {"grain": 0.0, "rough": 0.6}), "wire": _shader("surface", {"grain": 0.0})}
	var root: Node3D = load("res://world/static.scn").instantiate()
	add_child(root)
	for c: MeshInstance3D in root.get_children():
		var n: String = c.get_meta("mat")
		if n.begins_with("ground_"):
			if not ms.has(n):
				ms[n] = _shader("ground", {"map": load("res://ground/g_%s.png" % n.trim_prefix("ground_")), "night": night, "wet": wet})
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		c.material_override = ms[n]
		c.visibility_range_end = {"rail": 700.0 * minf(detail * 1.2, 1.0), "wire": 260.0, "metal": 350.0, "platform": 900.0}.get(n, 2600.0)
		if n in ["rail", "wire", "metal"]: c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if n == "tunnel": c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

func _std(c: Color, rough := 0.8, em := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if em > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = em
	return m

func _chunks(mesh: Mesh, xf: Array, end: float, shadow := false, begin := 0.0) -> void:
	var g := {}
	for i in xf.size():
		var o: Vector3 = xf[i].origin
		var k := Vector2i(floori(o.x / 160.0), floori(o.z / 160.0))
		if not g.has(k): g[k] = []
		g[k].append(i)
	for k in g:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = g[k].size()
		var c := Vector3((k.x + 0.5) * 160.0, xf[g[k][0]].origin.y, (k.y + 0.5) * 160.0)
		for j in g[k].size():
			var t: Transform3D = xf[g[k][j]]
			t.origin -= c
			mm.set_instance_transform(j, t)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = c
		mi.visibility_range_end = end * detail if begin > 0.0 or end > 400.0 else end
		mi.visibility_range_begin = begin
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

## Baum: Stamm mit Aesten, Krone aus Blattwerk-Karten (nah) bzw. einfacher Koerper (fern)
func _tree(conifer: bool, far := false) -> ArrayMesh:
	var b := MB.new()
	var bark := _std(Color("4a3d31"), 0.95)
	b.cyl(bark, Vector3(0, -0.4, 0), Vector3(0, 8.0 if conifer else 3.4, 0), 0.15, 5 if far else 7, false)
	var rg := RandomNumberGenerator.new()
	rg.seed = 5
	if not far and not conifer:
		for i in 6:
			var a := TAU * i / 6.0 + rg.randf()
			b.bar(bark, Vector3(0, 2.4 + i * 0.15, 0), Vector3(cos(a) * 1.5, 4.4 + rg.randf(), sin(a) * 1.5), 0.045)
	var r := b.mesh()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ctr := Vector3(0, 5.3, 0)
	if far:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 7
		s.rings = 4
		var arr := s.get_mesh_arrays()
		for i in arr[Mesh.ARRAY_INDEX]:
			var v: Vector3 = arr[Mesh.ARRAY_VERTEX][i]
			var p := v * Vector3(2.45, 2.35, 2.45) * (1.0 + 0.12 * sin(v.x * 7.0 + v.y * 5.0)) + ctr
			if conifer: p = Vector3(v.x * 1.7 * (0.5 - v.y * 0.5) * 1.35, 5.2 + v.y * 4.2, v.z * 1.7 * (0.5 - v.y * 0.5) * 1.35)
			st.set_normal((v + Vector3(0, 0.3, 0)).normalized())
			st.set_uv(Vector2(0.5 + v.x * 0.2, 0.5 + v.y * 0.2))
			var q := clampf(0.68 + 0.3 * v.y, 0.4, 1.0)
			st.set_color(Color(q, q, q))
			st.add_vertex(p)
	else:
		for i in 46 if not conifer else 40:
			var c: Vector3; var size: float; var n: Vector3; var up := Vector3.UP
			if conifer:
				var h := 1.1 + 7.6 * i / 40.0
				var a := i * 2.4
				var rad := 1.75 * (1.0 - (h - 1.1) / 8.2)
				n = Vector3(cos(a), 0.45, sin(a)).normalized()
				c = Vector3(cos(a) * rad * 0.55, h, sin(a) * rad * 0.55)
				size = 0.75 + rad * 0.62
			else:       # gleichmaessig ueber ein Ellipsoid verteilt
				var y := 1.0 - 2.0 * (i + 0.5) / 46.0
				var a := i * 2.39996
				var q := sqrt(1.0 - y * y)
				n = Vector3(cos(a) * q, y, sin(a) * q)
				c = ctr + n * Vector3(1.75, 1.65, 1.75) * rg.randf_range(0.62, 1.05)
				size = rg.randf_range(1.15, 1.55)
			var f := (n + Vector3(rg.randf_range(-0.5, 0.5), rg.randf_range(-0.4, 0.4), rg.randf_range(-0.5, 0.5))).normalized()
			var u := up.cross(f)
			u = (u if u.length() > 0.1 else Vector3.RIGHT).normalized()
			var w := f.cross(u)
			var sh := clampf(0.74 + 0.3 * n.y, 0.45, 1.05)
			for k in [[-1, -1], [1, 1], [1, -1], [-1, -1], [-1, 1], [1, 1]]:
				st.set_normal((n + Vector3(0, 0.25, 0)).normalized())
				st.set_uv(Vector2(k[0] * 0.5 + 0.5, 0.5 - k[1] * 0.5))
				st.set_color(Color(sh, sh, sh))
				st.add_vertex(c + (u * k[0] + w * k[1]) * size)
	st.commit(r)
	r.surface_set_material(1, _shader("leaf", {"tex": load("res://tex/%s.png" % ("needles" if conifer else "leaves")), "far": 1.0 if far else 0.0, "sway": 0.0 if far else 0.035}))
	return r

func _grass() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var u := Vector3(cos(i * PI / 3), 0, sin(i * PI / 3)) * 0.38
		for k in [[-1, 0], [1, 1], [1, 0], [-1, 0], [-1, 1], [1, 1]]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(1, 1, 1) if k[1] == 1 else Color(0.6, 0.6, 0.6))
			st.set_uv(Vector2(k[0] * 0.5 + 0.5, 1.0 - k[1]))
			st.add_vertex(u * k[0] + Vector3(0, 0.55 * k[1], 0))
	var r := st.commit()
	r.surface_set_material(0, _shader("leaf", {"tex": load("res://tex/grass.png"), "sway": 0.12}))
	return r

var _inst := {}
func _placed(k: String) -> Array:
	var a: PackedFloat32Array = _inst[k]
	var r := []
	for i in range(0, a.size(), 5): r.append(Transform3D(Basis(Vector3.UP, a[i + 4]).scaled(Vector3.ONE * a[i + 3]), Vector3(a[i], a[i + 1], a[i + 2])))
	return r

func _trees() -> void:
	_inst = FileAccess.open("res://world/inst.dat", FileAccess.READ).get_var()
	var near: float = 80.0 if detail < 0.5 else 130.0 if Touch.on and detail < 1.0 else 240.0       # ab hier die einfache Krone
	for k in [["tree_a", false], ["tree_b", true]]:
		var l := _placed(k[0])
		_chunks(_tree(k[1]), l, near, true)
		_chunks(_tree(k[1], true), l, 950.0, false, near)
	if detail >= 1.0: _chunks(_grass(), _placed("grass"), 95.0)

func _instances() -> void:
	var d := _inst
	var rd := _placed
	var sl := BoxMesh.new()
	sl.size = Vector3(2.4, 0.12, 0.25)
	sl.material = _std(Color(0.37, 0.315, 0.265), 0.95)
	_chunks(sl, rd.call("sleeper"), 160.0)
	# Strassenlaternen
	lampmat = _std(Color(1, 0.82, 0.55), 0.5, night * 3.5)
	if night < 0.1: lampmat.albedo_color = Color(0.8, 0.8, 0.78)
	var b := MB.new()
	var gm := _std(Color("6d7376"), 0.6)
	b.cyl(gm, Vector3.ZERO, Vector3(0, 6.2, 0), 0.06, 6, false)
	b.bar(gm, Vector3(0, 6.2, 0), Vector3(0, 6.4, -1.2), 0.035)
	b.box(lampmat, Vector3(-0.13, 6.3, -1.6), Vector3(0.13, 6.37, -1.0))
	_chunks(b.mesh(), rd.call("lamp"), 700.0)
	var tl := BoxMesh.new()
	tl.size = Vector3(0.1, 0.12, 1.4)
	tl.material = _std(Color(1, 0.95, 0.82), 0.5, 2.5)
	_chunks(tl, rd.call("tunnel_lamp"), 500.0)
	# Fahrleitungsmasten mit Auslegern ueber beide Gleise
	var a: PackedFloat32Array = d.mast
	var mast := _std(Color("949c9a"), 0.6)
	var tube := _std(Color("b9bfc0"), 0.4)
	var iso := _std(Color("6b2f22"), 0.5)
	for i in range(0, a.size(), 7):
		var mb := MB.new()
		var er := a[i + 3]; var gp := a[i + 5]
		# Mittelmast, wo der Gleisabstand es zulaesst, sonst Seitenmast
		var mx := gp * 0.5 - er if -gp >= 3.4 else 0.0
		mb.cyl(mast, Vector3(mx, -1.0, 0), Vector3(mx, 7.0, 0), 0.13, 8, true)
		for q in [-er, gp - er]:
			var dr := signf(q - mx); var x1 := mx + dr * 0.13; var x2: float = q + dr * 0.25
			mb.bar(iso, Vector3(x1, 6.55, 0), Vector3(x1 + dr * 0.32, 6.55, 0), 0.045)
			mb.bar(tube, Vector3(x1 + dr * 0.32, 6.55, 0), Vector3(x2, 6.55, 0), 0.028)      # Spitzenrohr
			mb.bar(iso, Vector3(x1, 5.25, 0), Vector3(x1 + dr * 0.25, 5.25 + 0.25 * 1.3 / maxf(absf(x2 - x1), 0.5), 0), 0.045)
			mb.bar(tube, Vector3(x1 + dr * 0.2, 5.4, 0), Vector3(x2, 6.55, 0), 0.035)          # Schraegrohr
			var x3 := lerpf(x1, x2, 0.45)
			mb.bar(tube, Vector3(x3, lerpf(5.3, 6.55, 0.45), 0), Vector3(q - dr * 0.1, 5.45, 0), 0.02)
			mb.bar(tube, Vector3(q - dr * 0.9, 5.4, 0), Vector3(q, 5.02, 0), 0.013)       # Seitenhalter
			mb.bar(iso, Vector3(q, 6.55, 0), Vector3(q, 6.35, 0), 0.02)
			mb.bar(iso, Vector3(q, 6.35, 0), Vector3(q, 5.02, 0), 0.006)
		var n := mb.node()
		n.transform = Transform3D(Basis(Vector3.UP, a[i + 6]), Vector3(a[i], a[i + 1], a[i + 2]))
		n.visibility_range_end = 420.0
		add_child(n)

# ---------------------------------------------------------------- Signale, Tafeln
func _signals() -> void:
	for g in sim.signals:
		var n := Node3D.new()
		n.transform = sim.path.xf(g.s, 2.25)
		dyn.add_child(n)
		var b := MB.new()
		var bk := _std(Color(0.04, 0.04, 0.045), 0.7)
		var lens := _std(Color(0.10, 0.10, 0.11), 0.2)
		b.cyl(_std(Color("8b9194")), Vector3(0, -0.7, -0.1), Vector3(0, 3.7, -0.1), 0.055, 8, false)
		b.box(bk, Vector3(-0.17, 2.45, -0.14), Vector3(0.17, 3.65, 0.0))
		for y in 4:
			b.cyl(lens, Vector3(0, 2.61 + y * 0.29, -0.01), Vector3(0, 2.61 + y * 0.29, 0.008), 0.105, 16)
			for k in 7:       # Schute
				var t0 := PI * k / 7; var t1 := PI * (k + 1) / 7
				var c0 := Vector3(cos(t0) * 0.125, 2.61 + y * 0.29 + sin(t0) * 0.125, 0); var c1 := Vector3(cos(t1) * 0.125, 2.61 + y * 0.29 + sin(t1) * 0.125, 0)
				b.quad(bk, c0, c1, c1 + Vector3(0, 0, 0.14), c0 + Vector3(0, 0, 0.14), Vector3(0, 2.61 + y * 0.29, 0.05))
				b.quad(bk, c0, c1, c1 + Vector3(0, 0, 0.14), c0 + Vector3(0, 0, 0.14), Vector3(0, 9, 0.05))
		for k in 8: b.box(bk if k % 2 else _std(Color(0.9, 0.9, 0.88)), Vector3(0.08, 1.75 + k * 0.085, -0.1), Vector3(0.19, 1.835 + k * 0.085, -0.08))
		b.box(_std(Color("b8bcbe")), Vector3(-0.17, 0.75, -0.2), Vector3(0.17, 1.3, 0.0))
		b.box(_std(Color("b02020")), Vector3(-0.1, 2.2, -0.05), Vector3(0.07, 2.4, -0.03))
		n.add_child(b.node())
		var mk := func(y: float, c: Color) -> MeshInstance3D:
			var q := MB.new()
			q.cyl(_std(c, 0.5, 3.2), Vector3(0, y, 0.0), Vector3(0, y, 0.014), 0.1, 16)
			var o := q.node()
			n.add_child(o)
			return o
		var stop: MeshInstance3D = mk.call(2.90, Color(1, 0.05, 0.03))
		var go: MeshInstance3D = mk.call(2.61, Color(0.08, 1, 0.35))
		go.visible = false
		g.node_stop = stop
		g.node_go = go

func signal_changed(g: Dictionary) -> void:
	g.node_stop.visible = not g.go
	g.node_go.visible = g.go

func _label(p: Transform3D, txt: String, size: int, px: float, col: Color, par: Node3D = self) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 0
	l.shaded = night < 0.5
	l.double_sided = false
	l.transform = p
	l.visibility_range_end = 220.0
	par.add_child(l)
	return l

func _signs() -> void:
	var post := _std(Color("70777a"))
	for l in sim.limits:
		if l[0] > 30.0:
			var n := Node3D.new()
			n.transform = sim.path.xf(l[0], 2.2)
			dyn.add_child(n)
			var b := MB.new()
			b.bar(post, Vector3(0, -0.7, -0.03), Vector3(0, 2.3, -0.03), 0.03)
			b.box(_std(Color(0.98, 0.8, 0.05), 0.7, 0.15), Vector3(-0.2, 1.75, -0.02), Vector3(0.2, 2.25, 0.0))
			n.add_child(b.node())
			_label(Transform3D(Basis.IDENTITY, Vector3(0, 2.0, 0.012)), str(int(l[1] / 10)), 96, 0.0042, Color(0.05, 0.05, 0.05), n)
	for st in sim.stations:       # Haltetafeln
		var n := Node3D.new()
		var sg := 1.0 if st.side == "r" else -1.0
		n.transform = sim.path.xf(st.stop + 0.6, sg * 1.95, 0.96) if not st.has("turn") else sim.path.xf(st.stop + 0.6, 2.3, 0.0)
		dyn.add_child(n)
		var m := MB.new()
		m.bar(post, Vector3(0, -0.6 if st.has("turn") else 0.0, -0.03), Vector3(0, 2.2, -0.03), 0.025)
		m.box(_std(Color(0.03, 0.03, 0.03)), Vector3(-0.17, 1.75, -0.02), Vector3(0.17, 2.2, 0.0))
		n.add_child(m.node())
		_label(Transform3D(Basis.IDENTITY, Vector3(0, 1.97, 0.012)), "H", 96, 0.004, Color.WHITE, n)

## Bahnsteigausstattung einer Richtung, einmal je Spielstart
func _halts(dn: String) -> void:
	if halts == null:
		halts = Stations.new(self)
		if route.has("landmark"): halts.bahnhof(route.landmark)
	var p := TrackPath.new(route[dn])
	halts.build(dn, p, route[dn].stations, route[dn].tunnel)
	for st in route[dn].stations:
		var sg := 1.0 if st.side == "r" else -1.0
		if night > 0.2 and st.roof:       # Bahnsteiglicht im Freien
			for k in 4:
				var o := OmniLight3D.new()
				o.omni_range = 15.0
				o.light_energy = 1.3 * night
				o.light_color = Color(1, 0.93, 0.8)
				o.distance_fade_enabled = true
				o.distance_fade_begin = 130.0
				o.transform = p.xf(lerpf(st.a + 6, st.b - 6, k / 3.0), sg * 2.8, 4.8)
				add_child(o)

# ---------------------------------------------------------------- Fahrgaeste
var _pmesh: ArrayMesh

## Figur, einmal erzeugt und von allen Gruppen geteilt
func person() -> ArrayMesh:
	if _pmesh: return _pmesh
	_pmesh = ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add := func(m: PrimitiveMesh, x: Transform3D, part: int) -> void:
		var a := m.get_mesh_arrays()
		for i in a[Mesh.ARRAY_INDEX]:
			st.set_normal((x.basis.inverse().transposed() * (a[Mesh.ARRAY_NORMAL][i] as Vector3)).normalized())
			st.set_uv(Vector2(part, 0))
			st.set_color(Color.WHITE)
			st.add_vertex(x * (a[Mesh.ARRAY_VERTEX][i] as Vector3))
	var ball := SphereMesh.new()
	ball.radius = 1.0; ball.height = 2.0; ball.radial_segments = 9; ball.rings = 5
	var tube := func(p: Vector3, q: Vector3, r0: float, r1: float, part: int, flat_ := 1.0) -> void:
		var c := CylinderMesh.new()
		c.bottom_radius = r0; c.top_radius = r1; c.height = p.distance_to(q); c.radial_segments = 7; c.rings = 1
		var y := (q - p).normalized()
		var xx := y.cross(Vector3.BACK).normalized()
		add.call(c, Transform3D(Basis(xx, y, xx.cross(y) * flat_), (p + q) / 2.0), part)
	tube.call(Vector3(0, 0.80, 0), Vector3(0, 1.12, 0), 0.185, 0.165, 0, 0.68)        # Rumpf
	tube.call(Vector3(0, 1.12, 0), Vector3(0, 1.38, 0), 0.165, 0.205, 0, 0.62)
	add.call(ball, Transform3D(Basis.from_scale(Vector3(0.205, 0.075, 0.127)), Vector3(0, 1.38, 0)), 0)
	tube.call(Vector3(0, 1.40, 0), Vector3(0, 1.52, 0), 0.055, 0.05, 2)
	add.call(ball, Transform3D(Basis.from_scale(Vector3(0.085, 0.12, 0.10)), Vector3(0, 1.61, -0.01)), 2)
	add.call(ball, Transform3D(Basis.from_scale(Vector3(0.095, 0.108, 0.105)), Vector3(0, 1.65, 0.018)), 3)
	for x: float in [-1.0, 1.0]:
		var st_ := 0.05 * x
		tube.call(Vector3(x * 0.10, 0.06, st_), Vector3(x * 0.095, 0.46, st_ * 0.6), 0.052, 0.066, 1)
		tube.call(Vector3(x * 0.095, 0.46, st_ * 0.6), Vector3(x * 0.09, 0.84, 0), 0.066, 0.092, 1)
		add.call(ball, Transform3D(Basis.from_scale(Vector3(0.05, 0.05, 0.13)), Vector3(x * 0.105, 0.05, st_ - 0.05)), 4)
		tube.call(Vector3(x * 0.215, 1.38, 0), Vector3(x * 0.255, 1.10, 0.03), 0.058, 0.046, 0)
		tube.call(Vector3(x * 0.255, 1.10, 0.03), Vector3(x * 0.235, 0.86, -0.07), 0.046, 0.036, 0)
		add.call(ball, Transform3D(Basis.from_scale(Vector3(0.036, 0.055, 0.04)), Vector3(x * 0.232, 0.82, -0.08)), 2)
	var bag := BoxMesh.new()
	bag.size = Vector3(0.27, 0.36, 0.14)
	add.call(bag, Transform3D(Basis(), Vector3(0, 1.2, 0.18)), 5)
	st.commit(_pmesh)
	_pmesh.surface_set_material(0, _shader("person"))
	return _pmesh

func _people() -> void:
	person()
	_crowds()

func _crowds() -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = 66
	for i in sim.n_real:
		var s: Dictionary = sim.stations[i]
		_crowd(i, s, sim.path, s.wait, rg)
	for s in route["west" if sim.east else "east"].stations: _crowd(-1, s, _opp, rg.randi_range(2, 14), rg)

func _crowd(i: int, s: Dictionary, p: TrackPath, n: int, rg: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _pmesh
	mm.instance_count = n + 14
	var o := p.pos((s.a + s.b) / 2.0)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = o
	mi.visibility_range_end = 350.0
	dyn.add_child(mi)
	var sg := 1.0 if s.side == "r" else -1.0
	var l := []
	for k in n + 14:
		var e := {"u": rg.randf_range(s.a + 6, s.b - 6), "q": sg * rg.randf_range(1.42 + 1.1, 1.42 + maxf(s.far - 0.5, 1.3)), "yaw": rg.randf_range(-1.2, 1.2) + sg * PI / 2, "h": rg.randf_range(0.88, 1.08), "on": k < n, "state": 0, "d": rg.randf_range(0.0, 5.0)}
		mm.set_instance_color(k, Color.from_hsv(rg.randf(), rg.randf_range(0.05, 0.55) if k % 3 else 0.7, rg.randf_range(0.15, 0.7)))
		l.append(e)
		_place(mm, k, e, p, o)
	if i >= 0: people[i] = {"mm": mm, "l": l, "o": o, "sg": sg, "n": n}

func _place(mm: MultiMesh, k: int, e: Dictionary, p: TrackPath, o: Vector3) -> void:
	if not e.on:
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
		return
	var t := p.xf(e.u, e.q, 0.96)
	t.basis = Basis(Vector3.UP, atan2(-p.dir(e.u).x, -p.dir(e.u).z) + e.yaw).scaled(Vector3.ONE * e.h)
	t.origin -= o
	mm.set_instance_transform(k, t)

## Ein- und Aussteigen, solange die Tueren offen sind. doors = Gleis-km der Tueren
func board(dt: float, i: int, doors: Array, open: bool, outn: int) -> void:
	if not people.has(i): return
	var c: Dictionary = people[i]
	if not c.has("t"): c.t = 0.0
	if open:
		c.t += dt
	if c.t <= 0.0: return
	for k in c.l.size():
		var e: Dictionary = c.l[k]
		if e.state == 3: continue
		if not e.has("door"):
			var best := 1e9
			for d in doors:
				if absf(d - e.u) < best:
					best = absf(d - e.u)
					e.door = d
			if k >= c.n:       # Aussteiger
				e.tu = e.u
				e.tq = e.q
				e.u = e.door
				e.q = c.sg * 1.5
		if k < c.n:
			if not open: continue
			if c.t < e.d * 0.5: continue
			var du: float = e.door - e.u
			var tq: float = c.sg * (2.6 if absf(du) > 0.6 else 1.2)
			e.u = move_toward(e.u, e.door, dt * 1.5)
			e.q = move_toward(e.q, tq, dt * 1.3)
			e.yaw = c.sg * PI / 2 if absf(du) < 0.6 else (0.0 if du > 0 else PI)
			if absf(e.q) < 1.25:
				e.on = false
				e.state = 3
		else:
			if k - c.n >= outn or (c.t < 0.8 + e.d * 0.5): continue
			if not e.on and not open: continue
			e.on = true
			e.q = move_toward(e.q, e.tq, dt * 1.2)
			if absf(e.q) > 2.4: e.u = move_toward(e.u, e.tu, dt * 1.3)
			e.yaw = -c.sg * PI / 2 if absf(e.q) < 2.4 else (0.0 if e.tu > e.u else PI)
			if absf(e.u - e.tu) < 0.05 and absf(e.q - e.tq) < 0.05: e.state = 3
		_place(c.mm, k, e, sim.path, c.o)

## Abstand zur naechsten wartenden Person, hoechstens cap
func gap(i: int, at: Vector3, cap: float) -> float:
	var r := cap
	if people.has(i):
		for e in people[i].l:
			if e.on: r = minf(r, at.distance_to(sim.path.xf(e.u, e.q, 0.96).origin))
	return r

## Neue Fahrgaeste, nachdem ein Zug abgefahren ist (Rundgang)
func refill(i: int) -> void:
	if not people.has(i): return
	var c: Dictionary = people[i]
	var s: Dictionary = sim.stations[i]
	c.t = 0.0
	for k in c.l.size():
		var e: Dictionary = c.l[k]
		e.erase("door")
		e.u = randf_range(s.a + 6, s.b - 6)
		e.q = c.sg * randf_range(2.6, 1.42 + maxf(s.far - 0.5, 1.3))
		e.on = k < c.n
		e.state = 0
		_place(c.mm, k, e, sim.path, c.o)

# ---------------------------------------------------------------- Strassenverkehr
func _cars() -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = 1983
	for w in route.ways:
		var pts := PackedVector3Array()
		for i in range(0, w.p.size(), 3): pts.append(Vector3(w.p[i], w.p[i + 1], w.p[i + 2]))
		var l := 0.0
		var ls := PackedFloat32Array([0.0])
		for i in range(1, pts.size()):
			l += pts[i].distance_to(pts[i - 1])
			ls.append(l)
		if l < 40.0: continue
		ways.append({"p": pts, "l": l, "s": ls, "w": w.w, "x": w.x})
		var n := int(l / {"primary": 70.0, "secondary": 80.0, "tertiary": 120.0, "residential": 220.0, "unclassified": 160.0}[w.c] + rg.randf())
		if night > 0.9: n = int(n * 0.5 + 0.3)
		for k in n: carlist.append({"w": ways.size() - 1, "u": rg.randf() * l, "d": 1.0 if rg.randf() < 0.5 else -1.0, "v": rg.randf_range(8.0, 12.5), "c": 0.0})
	var paint := _std(Color.WHITE, 0.3)
	paint.vertex_color_use_as_albedo = true
	var dk := _std(Color("14171a"), 0.15)
	var st := MB.new()
	st.box(paint, Vector3(-0.88, 0.3, -2.15), Vector3(0.88, 0.92, 2.15))
	st.quad(paint, Vector3(-0.72, 1.45, -0.5), Vector3(0.72, 1.45, -0.5), Vector3(0.72, 1.45, 1.35), Vector3(-0.72, 1.45, 1.35), Vector3.ZERO)
	for e in [[Vector3(-0.84, 0.92, -1.25), Vector3(0.84, 0.92, -1.25), Vector3(0.72, 1.45, -0.5), Vector3(-0.72, 1.45, -0.5)], [Vector3(-0.84, 0.92, 1.95), Vector3(0.84, 0.92, 1.95), Vector3(0.72, 1.45, 1.35), Vector3(-0.72, 1.45, 1.35)],
		[Vector3(-0.84, 0.92, -1.25), Vector3(-0.84, 0.92, 1.95), Vector3(-0.72, 1.45, 1.35), Vector3(-0.72, 1.45, -0.5)], [Vector3(0.84, 0.92, -1.25), Vector3(0.84, 0.92, 1.95), Vector3(0.72, 1.45, 1.35), Vector3(0.72, 1.45, -0.5)]]:
		st.quad(dk, e[0], e[1], e[2], e[3], Vector3(0, 1, 0.4))
	for x in [-0.8, 0.8]:
		for z in [-1.35, 1.35]: st.cyl(dk, Vector3(x - 0.1, 0.32, z), Vector3(x + 0.1, 0.32, z), 0.32, 10)
		st.box(_std(Color(1, 0.98, 0.9), 0.4, 0.4 + night * 5.0), Vector3(x * 0.75 - 0.14, 0.6, -2.18), Vector3(x * 0.75 + 0.14, 0.74, -2.14))
		st.box(_std(Color(0.8, 0.03, 0.02), 0.4, 0.2 + night * 2.0), Vector3(x * 0.8 - 0.12, 0.65, 2.14), Vector3(x * 0.8 + 0.12, 0.8, 2.18))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = st.mesh()
	mm.instance_count = carlist.size()
	mm.custom_aabb = AABB(Vector3(-6000, -100, -4000), Vector3(12000, 800, 8000))
	var pal := [Color("e8e8e6"), Color("1b1d20"), Color("8c9196"), Color("51585e"), Color("7d1a1a"), Color("22406e"), Color("c9ccce"), Color("3c4a3c")]
	for i in carlist.size(): _paint.append(pal[rg.randi() % pal.size()])
	mm.visible_instance_count = 0
	_slot.resize(carlist.size())
	_slot.fill(-1)
	cars = MultiMeshInstance3D.new()
	cars.multimesh = mm
	add_child(cars)

## Nahe Autos in jedem Bild, ferne reihum (je Bild ein Zehntel); gezeichnet werden nur Autos in Sichtweite
const SLICES := 10
var _slice := 0
var _acc := PackedFloat32Array()
var _near := {}
var _slot := PackedInt32Array()      # Auto -> Platz im MultiMesh, -1 = ausser Sicht
var _who := PackedInt32Array()       # Platz -> Auto
var _paint: Array[Color] = []

func _move_cars(dt: float, cam: Vector3) -> void:
	if _acc.is_empty():
		_acc.resize(SLICES)
		for i in carlist.size(): _car(i, dt, cam)
	for i in SLICES: _acc[i] += dt
	for i in _near.keys(): _car(i, dt, cam)
	_slice = (_slice + 1) % SLICES
	for i in range(_slice, carlist.size(), SLICES):
		if not _near.has(i): _car(i, _acc[_slice], cam)
	_acc[_slice] = 0.0

func _car(i: int, dt: float, cam: Vector3) -> void:
	var c: Dictionary = carlist[i]
	var w: Dictionary = ways[c.w]
	var target: float = c.v
	for x in w.x:       # Bahnuebergang: warten, solange ein Zug naht
		var dd: float = (x[0] - c.u) * c.d
		if dd > 4.0 and dd < 22.0:
			var block := false
			for o in others: block = block or (x[1] > o[0] and x[1] < o[1])
			if block: target = 0.0 if dd < 13.0 else 3.0
	c.c = move_toward(c.c, target, dt * (6.0 if target < c.c else 2.0))
	c.u += c.c * c.d * dt
	if c.u > w.l - 0.5: c.u = w.l - 0.5; c.d = -1.0
	elif c.u < 0.5: c.u = 0.5; c.d = 1.0
	var ls: PackedFloat32Array = w.s
	var k := clampi(ls.bsearch(c.u) - 1, 0, ls.size() - 2)
	var a: Vector3 = w.p[k]; var b: Vector3 = w.p[k + 1]
	var p := a.lerp(b, (c.u - ls[k]) / maxf(ls[k + 1] - ls[k], 0.01))
	var d := p.distance_squared_to(cam)
	if d < 160000.0: _near[i] = true
	elif d > 193600.0: _near.erase(i)
	var f: Vector3 = (b - a).normalized() * c.d
	var mm := cars.multimesh
	if d > 640000.0 * detail * detail or f.length_squared() < 0.5:
		if _slot[i] < 0: return
		var e := _who.size() - 1       # letzter Platz rueckt nach
		var j := _who[e]
		if j != i:
			mm.set_instance_transform(_slot[i], mm.get_instance_transform(e))
			mm.set_instance_color(_slot[i], _paint[j])
			_who[_slot[i]] = j
			_slot[j] = _slot[i]
		_who.resize(e)
		_slot[i] = -1
		mm.visible_instance_count = e
		return
	if _slot[i] < 0:
		_slot[i] = _who.size()
		_who.append(i)
		mm.visible_instance_count = _who.size()
		mm.set_instance_color(_slot[i], _paint[i])
	var r := f.cross(Vector3.UP).normalized()
	mm.set_instance_transform(_slot[i], Transform3D(Basis(r, r.cross(f), -f), p + r * (w.w * 0.25) + Vector3.UP * 0.03))

var others: Array = []       # belegte Abschnitte [von, bis] in Sued-km, fuer wartende Autos
