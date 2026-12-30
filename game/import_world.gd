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
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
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
