class_name Walk extends Control
## Haltestellen als Fahrgast ansehen: umhergehen, Bahnsteig wechseln, Blick von oben.
## Die Begehbarkeit steht in Zonen [u0, u1, q0, q1, Hoehe bei u0, Hoehe bei u1] in Gleiskoordinaten (Ost).

signal leave
signal go(i: int)

var world: World
var path: TrackPath          # Gleis Richtung Feuerbach
var i := 0
var u := 0.0
var q := 0.0
var y := 0.96
var yaw := 0.0
var pitch := -0.03
var fov := 68.0
var top := false
var zones := []
var a := 0.0
var b := 0.0
var _bob := 0.0
var _title: Label
var _sub: Label
var _bar: HBoxContainer
var _help: Label
var _say: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.theme()
	var p := PanelContainer.new()
	p.position = Vector2(16, 16)
	add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UI.box(UI.LINE, 8, 12))
	h.add_child(badge)
	UI.text(badge, "U6", 28, Color.WHITE, 800)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	_title = UI.text(v, "", 26, Color.WHITE, 700)
	_sub = UI.text(v, "", 16, UI.LIGHT)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 10)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.offset_top = -92
	_bar.offset_bottom = -50
	add_child(_bar)
	for e in [["◀  Vorige (B)", func() -> void: step(-1)], ["Nächste (N)  ▶", func() -> void: step(1)], ["Anderer Bahnsteig (Q)", swap], ["Blick von oben (V)", toggle_top], ["Hauptmenü (Esc)", func() -> void: leave.emit()]]:
		var x := UI.button(_bar, e[0], e[1], 190, 40)
		x.focus_mode = Control.FOCUS_NONE
		x.add_theme_font_size_override("font_size", 16)
	_say = UI.text(self, "", 20, Color.WHITE, 700)
	_say.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_say.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_say.offset_top = -140
	_say.offset_bottom = -108
	_say.add_theme_stylebox_override("normal", UI.box(UI.LINE, 6, 16))
	_say.visible = false
	_help = UI.text(self, "W A S D gehen  ·  Umschalt schneller  ·  Maustaste halten oder ← → umsehen  ·  Mausrad Zoom  ·  F2 Anzeigen aus", 15, Color(0.9, 0.9, 0.92))
	_help.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_help.offset_top = -40
	_help.offset_bottom = -14
	_help.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_help.add_theme_constant_override("outline_size", 6)

## Durchsage am Bahnsteig als Text einblenden
func say(t: String) -> void:
	_say.text = "♪  " + t
	_say.visible = t != ""

func step(d: int) -> void: go.emit(posmod(i + d, 15))

## Haltestelle setzen; Startplatz auf dem Bahnsteig Richtung Feuerbach
func set_station(k: int, route: Dictionary) -> void:
	i = k
	var e: Dictionary = route.east.stations[k]
	var n: Dictionary = route.west.stations[route.west.stations.size() - 1 - k]
	var wp := TrackPath.new(route.west)
	a = e.a
	b = e.b
	zones = world.halts.zones(e.name)
	if zones.is_empty():
		zones = [[e.a + 0.6, e.b - 0.6, 1.95, 1.42 + e.far - 0.45, 0.96, 0.96]]
		var c := world.halts.uq(path, wp.pos((n.a + n.b) / 2.0), (e.a + e.b) / 2.0, 160.0)
		var hw: float = (n.b - n.a) / 2.0 - 0.6
		zones.append([c.x - hw, c.x + hw, c.y - 1.42 - n.far + 0.45, c.y - 1.95, 0.96, 0.96])
	_title.text = e.name
	var ln := []
	for r in Stations.lines(e.name, true): ln.append(r[0])
	_sub.text = "Linien  " + "  ·  ".join(ln)
	top = false
	pitch = -0.03
	_stand(0)

func _stand(z: int) -> void:
	var r: Array = zones[z]
	q = lerpf(r[2], r[3], 0.55)
	var best := -1.0
	for d: float in [0.0, -3.0, 3.0, -6.0, 6.0, -9.0, 9.0]:      # nicht mitten in einer Gruppe Wartender beginnen
		var w := clampf((a + b) / 2.0 - 12.0 + d, r[0] + 1.0, r[1] - 1.0)
		var fr := world.gap(i, path.xf(w, q, 0.96).origin, 4.0)
		if fr > best + 0.01:
			best = fr
			u = w
	y = 0.96
	var f := path.dir(u) * (-1.0 if q > 0.0 else 1.0)      # dem einfahrenden Zug entgegen
	yaw = atan2(-f.x, -f.z) + (-0.28 if q > 0.0 else -0.28)

func swap() -> void:
	top = false
	for k in zones.size():      # erste Zone auf der anderen Gleisseite, in Gerlingen andere Bahnsteigkante
		var m: float = (zones[k][2] + zones[k][3]) / 2.0
		if (q > -2.0) != (m > -2.0) and absf(zones[k][4] - 0.96) < 0.1 and zones[k][1] - zones[k][0] > 30.0:
			_stand(k)
			return
	var f := yaw + PI
	yaw = wrapf(f, -PI, PI)

func toggle_top() -> void:
	top = not top
	if top:
		u = a - 14.0 if i > 0 else -23.0
		q = 9.0 if i > 0 else -6.5
		y = {0: 13.5, 8: 13.0, 12: 13.0, 13: 19.0}.get(i, 11.0)
		if i == 8: u = 4196.0; q = -3.0
		if i == 12: u = 7098.0; q = -7.0
		if i == 13: u = 7866.0; q = 13.0
		var t := path.pos((7846.0 if i == 13 else 4236.0 if i == 8 else 7142.0 if i == 12 else 18.0 if i == 0 else (a + b) / 2.0)) + Vector3.UP * (3.0 if i != 13 else 7.0)
		var d := t - _pos()
		yaw = atan2(-d.x, -d.z)
		pitch = atan2(d.y, Vector2(d.x, d.z).length())
	else: _stand(0)

func _pos() -> Vector3: return path.xf(u, q, y + (0.0 if top else 1.66)).origin

func _floor(nu: float, nq: float) -> float:      # Bodenhoehe oder -99
	var best := -99.0
	for z in zones:
		if nu < z[0] or nu > z[1] or nq < z[2] or nq > z[3]: continue
		var h := lerpf(z[4], z[5], (nu - z[0]) / maxf(z[1] - z[0], 0.01))
		if absf(h - y) < 0.75 and absf(h - y) < absf(best - y): best = h
	return best

func move(d: Vector2, dt: float, fast: bool) -> void:
	if d == Vector2.ZERO: return
	var sp := (12.0 if top else 1.7) * (2.6 if fast else 1.0)
	var f := Vector3(-sin(yaw), 0, -cos(yaw)); var r := Vector3(cos(yaw), 0, -sin(yaw))
	var m := (f * d.y + r * d.x).normalized() * sp * dt
	var t := path.dir(u); var s := t.cross(Vector3.UP).normalized()
	var du := m.dot(t); var dq := m.dot(s)
	if top:
		u = clampf(u + du, a - 45.0, b + 45.0)
		q = clampf(q + dq, -30.0, 30.0)
		return
	for e in [[du, dq], [du, 0.0], [0.0, dq]]:      # an Kanten entlanggleiten
		var h := _floor(u + e[0], q + e[1])
		if h > -90.0:
			u += e[0]
			q += e[1]
			y = move_toward(y, h, dt * 4.0) if absf(h - y) > 0.02 else h
			_bob += sp * dt
			return

func turn(dx: float, dy: float) -> void:
	yaw = wrapf(yaw - dx, -PI, PI)
	pitch = clampf(pitch - dy, -1.35, 1.35)

func update(dt: float, cam: Camera3D) -> void:
	var d := Vector2.ZERO
	for k in [[KEY_W, 0, 1], [KEY_UP, 0, 1], [KEY_S, 0, -1], [KEY_DOWN, 0, -1], [KEY_D, 1, 0], [KEY_A, -1, 0]]:
		if Input.is_physical_key_pressed(k[0]): d += Vector2(k[1], k[2])
	move(d.limit_length(1.0), dt, Input.is_physical_key_pressed(KEY_SHIFT))
	var l := float(Input.is_physical_key_pressed(KEY_LEFT)) - float(Input.is_physical_key_pressed(KEY_RIGHT))
	if l != 0.0: turn(-l * dt * 1.5, 0.0)
	cam.fov = fov
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), _pos() + Vector3.UP * (0.0 if top else sin(_bob * 3.6) * 0.022))

func input(e: InputEvent) -> bool:
	if e is InputEventMouseMotion and e.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		turn(e.relative.x * 0.004, e.relative.y * 0.004)
		return true
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: fov = maxf(fov - 3.0, 25.0)
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: fov = minf(fov + 3.0, 85.0)
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE: leave.emit()
			KEY_Q: swap()
			KEY_V: toggle_top()
			KEY_N: step(1)
			KEY_B: step(-1)
			KEY_F2: visible = not visible
	return true
