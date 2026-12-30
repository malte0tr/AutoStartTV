class_name TrackPath extends RefCounted
## Gleisverlauf einer Fahrtrichtung, abgetastet alle ~2,5 m.

var pts := PackedVector3Array()
var s := PackedFloat32Array()
var length := 0.0

func _init(d: Dictionary) -> void:
	var p: Array = d.p
	pts.resize(p.size() / 3)
	for i in pts.size():
		pts[i] = Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2])
	s = PackedFloat32Array(d.s)
	length = d.length

func _idx(u: float) -> int:
	return clampi(s.bsearch(u) - 1, 0, s.size() - 2)

func pos(u: float) -> Vector3:
	var i := _idx(u)
	var t := (u - s[i]) / (s[i + 1] - s[i])   # ausserhalb: lineare Verlaengerung
	return pts[i].lerp(pts[i + 1], t)

func dir(u: float) -> Vector3:
	return (pos(u + 1.5) - pos(u - 1.5)).normalized()

func grade(u: float) -> float:
	return dir(u).y

## Transform auf dem Gleis, Blick (-Z) in Fahrtrichtung
func xf(u: float, side := 0.0, up := 0.0) -> Transform3D:
	var f := dir(u)
	var r := f.cross(Vector3.UP).normalized()
	return Transform3D(Basis(r, r.cross(f), -f), pos(u) + r * side + Vector3.UP * up)
