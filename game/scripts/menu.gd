class_name MainMenu extends Control
## Hauptmenue mit Fahrt-, Tastatur- und Ton/Grafik-Seite.

signal start
signal changed
signal view(i: int)

var route: Dictionary
var opt: Dictionary
var result: Array = []
var _page: VBoxContainer
var _tabs: Array[Button] = []
var _wait := ""                # Aktion, die gerade umbelegt wird
var _note: Label
var _map: MapView

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_map = MapView.new()
	_map.route = route
	_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_map)
	var v := VBoxContainer.new()
	v.position = Vector2(64, 44)
	v.custom_minimum_size.x = 540
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	v.add_child(h)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UI.box(UI.LINE, 10, 16))
	h.add_child(badge)
	UI.text(badge, "U6", 44, Color.WHITE, 800)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	h.add_child(hv)
	UI.text(hv, "Stadtbahnsimulator", 34, Color.WHITE, 800)
	UI.text(hv, "Gerlingen – Feuerbach Bahnhof  ·  DT 8.4", 18, UI.DIM)
	if result.size() > 0:
		var p := PanelContainer.new()
		v.add_child(p)
		var pv := VBoxContainer.new()
		p.add_child(pv)
		UI.text(pv, "Fahrt beendet", 22, UI.LIGHT, 700)
		for r in result: UI.text(pv, r, 17)
	var tb := HBoxContainer.new()
	v.add_child(tb)
	_tabs.resize(4)
	for i in [0, 3, 1, 2]:
		_tabs[i] = UI.button(tb, ["Fahrt", "Tastatur", "Ton und Bild", "Haltestellen ansehen"][i], show_page.bind(i), 204 if i == 3 else 128, 40)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 9)
	v.add_child(_page)
	var cr := UI.text(self, "Kartendaten © OpenStreetMap-Mitwirkende (ODbL), Overture Maps Foundation  ·  Höhen: Terrain Tiles (AWS Open Data)  ·  Stimme: Piper „Kerstin“ (CC0), „LJSpeech“ (gemeinfrei)  ·  Kein offizielles Produkt der SSB AG", 13, Color(0.52, 0.5, 0.57))
	cr.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	cr.offset_left = 64
	cr.offset_top = -38
	cr.offset_bottom = -14
	show_page(0)

func show_page(i: int) -> void:
	_wait = ""
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	for k in 4:
		if k == i: UI.primary(_tabs[k])
		else:
			_tabs[k].remove_theme_stylebox_override("normal")
			_tabs[k].remove_theme_stylebox_override("hover")
			_tabs[k].remove_theme_font_override("font")
	_map.visible = i == 0
	[_ride, _keys, _av, _stops][i].call()

func _choice(par: Node, title: String, key: String, items: Array) -> void:
	var h := HBoxContainer.new()
	par.add_child(h)
	UI.text(h, title).custom_minimum_size.x = 176
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(364, 42)
	for t in items: o.add_item(t)
	o.selected = clampi(opt[key], 0, items.size() - 1)
	o.item_selected.connect(func(i: int) -> void:
		opt[key] = i
		changed.emit())
	h.add_child(o)

func _slider(par: Node, title: String, key: String) -> void:
	var h := HBoxContainer.new()
	par.add_child(h)
	UI.text(h, title).custom_minimum_size.x = 176
	var s := HSlider.new()
	s.custom_minimum_size = Vector2(300, 34)
	s.max_value = 1.0
	s.step = 0.05
	s.value = opt[key]
	var n := UI.text(h, "%d %%" % int(round(opt[key] * 100)), 16, UI.DIM)
	s.value_changed.connect(func(x: float) -> void:
		opt[key] = x
		n.text = "%d %%" % int(round(x * 100))
		changed.emit())
	h.add_child(s)
	h.move_child(s, 1)

func _ride() -> void:
	_choice(_page, "Fahrtrichtung", "dir", ["Gerlingen → Feuerbach Bahnhof", "Feuerbach Bahnhof → Gerlingen"])
	_choice(_page, "Zugbildung", "units", ["Einzelzug (38 m)", "Doppeltraktion (77 m)"])
	_choice(_page, "Tageszeit", "tod", ["Tag, 14:03", "Abend, 20:18", "Nacht, 22:13"])
	_choice(_page, "Wetter", "weather", ["Klar", "Regen", "Nebel"])
	var b := UI.button(_page, "Fahrt beginnen", func() -> void: start.emit(), 540, 58)
	UI.primary(b)
	b.add_theme_font_size_override("font_size", 23)
	b.grab_focus()
	UI.button(_page, "Beenden", func() -> void: get_tree().quit(), 540, 42)

## Rundgang als Fahrgast: Haltestelle waehlen
func _stops() -> void:
	UI.text(_page, "Haltestelle als Fahrgast erkunden – zu Fuß auf dem Bahnsteig, mit fahrenden Zügen.", 16, UI.DIM)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	_page.add_child(g)
	for i in route.east.stations.size():
		var b := UI.button(g, route.east.stations[i].name, func() -> void: view.emit(i), 236, 42)
		b.add_theme_font_size_override("font_size", 16)
		if i == 0: b.grab_focus()
	_choice(_page, "Tageszeit", "tod", ["Tag, 14:03", "Abend, 20:18", "Nacht, 22:13"])
	_choice(_page, "Wetter", "weather", ["Klar", "Regen", "Nebel"])

func _keys() -> void:
	_note = UI.text(_page, "Taste anklicken, dann neue Taste drücken.", 16, UI.DIM)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 8)
	_page.add_child(g)
	for a in Keys.LIST:
		UI.text(g, a[1], 16).custom_minimum_size.x = 290
		var b := UI.button(g, Keys.name_of(a[0]), func() -> void: pass, 150, 36)
		b.set_meta("a", a[0])
		b.pressed.connect(func() -> void:
			_wait = a[0]
			_note.text = "Neue Taste für „%s“ drücken – Esc bricht ab." % a[1]
			_note.add_theme_color_override("font_color", UI.LIGHT)
			b.text = "…")
	var fx := []
	for k in Keys.FIXED: fx.append("%s %s" % [Keys.label(k), Keys.FIXED[k]])
	UI.text(_page, "Fest belegt:  " + "  ·  ".join(fx.slice(0, 5)), 14, UI.DIM)
	UI.text(_page, "Kameras:  1 Führerstand  ·  2 Außen  ·  3 Fahrgastraum  ·  4 Strecke      ↑ / ↓ bewegen ebenfalls den Hebel", 14, UI.DIM)
	UI.button(_page, "Voreinstellung wiederherstellen", func() -> void:
		Keys.reset()
		changed.emit()
		show_page(1), 320, 42)

func _av() -> void:
	_slider(_page, "Gesamtlautstärke", "vol")
	_slider(_page, "Ansagen", "vol_voice")
	_slider(_page, "Fahrgeräusche", "vol_train")
	_slider(_page, "Umgebung", "vol_env")
	_choice(_page, "Grafik", "gfx", ["Hoch", "Niedrig (ohne Schatten)", "Sehr niedrig (kurze Sicht)"])
	UI.button(_page, "Vollbild ein / aus  (F11)", MainMenu.fullscreen.bind(self), 320, 42)

static func fullscreen(n: Node) -> void:
	var w := n.get_window()
	w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func _input(e: InputEvent) -> void:
	if _wait == "" or not (e is InputEventKey) or not e.pressed or e.echo: return
	get_viewport().set_input_as_handled()
	var err := ""
	if e.physical_keycode != KEY_ESCAPE:
		err = Keys.assign(_wait, e.physical_keycode)
		if err == "": changed.emit()
	show_page(1)
	if err != "":
		_note.text = err
		_note.add_theme_color_override("font_color", Color("ff9a86"))
