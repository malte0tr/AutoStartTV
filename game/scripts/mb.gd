class_name MB extends RefCounted
## Kleiner Netzbauer: sammelt Quader/Vierecke je Material, liefert ein ArrayMesh.

var surf := {}

func st(mat: Material) -> SurfaceTool:
	if not surf.has(mat):
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		surf[mat] = t
	return surf[mat]

## Viereck; Reihenfolge egal, die Normale zeigt von "inside" weg
func quad(mat: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3) -> void:
	var n := (b - a).cross(d - a)
	if n.length_squared() < 1e-12: n = (c - b).cross(d - b)
	n = n.normalized()
	if n.dot((a + c) * 0.5 - inside) < 0.0:
		n = -n
		var t := b; b = d; d = t
	var s := st(mat)
	for p in [a, c, b, a, d, c]:
		s.set_normal(n)
		s.set_uv(Vector2(p.x + p.z, p.y))
		s.add_vertex(p)

func box(mat: Material, lo: Vector3, hi: Vector3) -> void:
	var m := (lo + hi) * 0.5
	var p := func(x: int, y: int, z: int) -> Vector3: return Vector3(hi.x if x else lo.x, hi.y if y else lo.y, hi.z if z else lo.z)
	quad(mat, p.call(0,0,0), p.call(1,0,0), p.call(1,1,0), p.call(0,1,0), m)
	quad(mat, p.call(0,0,1), p.call(1,0,1), p.call(1,1,1), p.call(0,1,1), m)
	quad(mat, p.call(0,0,0), p.call(0,0,1), p.call(0,1,1), p.call(0,1,0), m)
	quad(mat, p.call(1,0,0), p.call(1,0,1), p.call(1,1,1), p.call(1,1,0), m)
	quad(mat, p.call(0,1,0), p.call(1,1,0), p.call(1,1,1), p.call(0,1,1), m)
	quad(mat, p.call(0,0,0), p.call(1,0,0), p.call(1,0,1), p.call(0,0,1), m)

## Stab zwischen zwei Punkten
func bar(mat: Material, a: Vector3, b: Vector3, r := 0.02) -> void:
	var f := (b - a).normalized()
	var u := (Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT).cross(f).normalized() * r
	var w := f.cross(u).normalized() * r
	var m := (a + b) * 0.5
	var c := [u + w, u - w, -u - w, -u + w]
	for i in 4: quad(mat, a + c[i], b + c[i], b + c[(i + 1) % 4], a + c[(i + 1) % 4], m)

func cyl(mat: Material, a: Vector3, b: Vector3, r: float, n := 14, caps := true) -> void:
	var f := (b - a).normalized()
	var u := (Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT).cross(f).normalized()
	var w := f.cross(u)
	var m := (a + b) * 0.5
	for i in n:
		var p := (u * cos(TAU * i / n) + w * sin(TAU * i / n)) * r
		var q := (u * cos(TAU * (i + 1) / n) + w * sin(TAU * (i + 1) / n)) * r
		quad(mat, a + p, b + p, b + q, a + q, m)
		if caps:
			quad(mat, a, a + p, a + q, a, m)
			quad(mat, b, b + p, b + q, b, m)

func mesh() -> ArrayMesh:
	var r := ArrayMesh.new()
	for m in surf:
		surf[m].commit(r)
		r.surface_set_material(r.get_surface_count() - 1, m)
	return r

func node() -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh()
	return n
