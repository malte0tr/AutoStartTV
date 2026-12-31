extends SceneTree
## Bauzeit: build/world/world.bin -> res://world/*.scn (nicht Teil des Spiels)
func _init() -> void:
	var src := OS.get_environment("U6_WORLD")
	var hdr: Array = JSON.parse_string(FileAccess.get_file_as_string(src + "/world.json"))
	var f := FileAccess.open(src + "/world.bin", FileAccess.READ)
	var root := Node3D.new()
	root.name = "Static"
	for r in hdr:
		f.seek(int(r.off))
		var nv := int(r.nv)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(nv * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(nv * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(nv * 8).to_vector2_array()
		a[Mesh.ARRAY_COLOR] = f.get_buffer(nv * 16).to_color_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(r.ni) * 4).to_int32_array()
		var tol: float = {"ground": 0.012, "rail": 0.003, "ballast": 0.003}.get(String(r.mat).get_slice("_", 0), 0.0)
		var m := _thin(a, tol) if tol > 0.0 else ArrayMesh.new()
		if tol == 0.0: m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.position = Vector3(r.o[0], r.o[1], r.o[2])
		mi.set_meta("mat", r.mat)
		root.add_child(mi)
		mi.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	print("save ", ResourceSaver.save(ps, "res://world/static.scn", ResourceSaver.FLAG_COMPRESS), " ", hdr.size())
	var inst: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/inst.json"))
	var o := FileAccess.open("res://world/inst.dat", FileAccess.WRITE)
	var out := {}
	for k in inst: out[k] = PackedFloat32Array(inst[k])
	o.store_var(out)
	o.close()
	root.free()
	quit()

## Netz ausduennen: Grundnetz mit hoechstens tol Metern Abweichung, dazu groebere Fassungen fuer die Ferne
func _thin(a: Array, tol: float) -> ArrayMesh:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(25.0, 60.0, [])
	var base: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var lods := []
	for i in im.get_surface_lod_count(0):
		if im.get_surface_lod_size(0, i) <= tol: base = im.get_surface_lod_indices(0, i)
		else: lods.append([im.get_surface_lod_size(0, i), im.get_surface_lod_indices(0, i)])
	var q := im.get_surface_arrays(0)
	var id := {}                         # nur benutzte Punkte behalten
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]: out[k] = q[k].slice(0, 0)
	var remap := func(ix: PackedInt32Array) -> PackedInt32Array:
		var r := PackedInt32Array()
		r.resize(ix.size())
		for i in ix.size():
			var v := ix[i]
			if not id.has(v):
				id[v] = id.size()
				for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]: out[k].append(q[k][v])
			r[i] = id[v]
		return r
	out[Mesh.ARRAY_INDEX] = remap.call(base)
	var d := {}
	for l in lods: d[l[0]] = remap.call(l[1])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], d)
	return m
