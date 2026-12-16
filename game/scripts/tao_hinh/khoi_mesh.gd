class_name KhoiMesh
extends RefCounted
## Bộ dựng mesh low-poly cho đạo cụ, công trình, cây cối: hộp, thanh, trụ/nón, cầu, tam giác, tứ giác.
## Mặc định: UV = (mã vật liệu, cao độ), UV2 = (x, z) -> shader vat_lieu vẽ triplanar theo vị trí.
## tf: phép biến đổi áp cho mọi hình thêm vào sau đó.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var tf := Transform3D.IDENTITY


func so_dinh() -> int:
	return v.size()


func _them(p: Vector3, nn: Vector3, mau: Color, t: Vector2, t2: Vector2) -> void:
	v.append(p)
	n.append(nn)
	c.append(mau)
	uv.append(t)
	uv2.append(t2)


## Tam giác đầy đủ thuộc tính (toạ độ cục bộ, áp tf). Tự đổi thứ tự đỉnh cho đúng mặt trước theo pháp tuyến gợi ý.
## uv_mac_dinh: nếu true, bỏ qua ta..t2d và dùng UV=(id, y), UV2=(x, z) sau biến đổi.
func tri_day_du(a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3, mau: Color,
		ta: Vector2, tb: Vector2, td: Vector2, t2a: Vector2, t2b: Vector2, t2d: Vector2,
		id: int = -1) -> void:
	var nbas := tf.basis.inverse().transposed()
	a = tf * a
	b = tf * b
	d = tf * d
	na = (nbas * na).normalized()
	nb = (nbas * nb).normalized()
	nd = (nbas * nd).normalized()
	if id >= 0:
		ta = Vector2(id, a.y)
		tb = Vector2(id, b.y)
		td = Vector2(id, d.y)
		t2a = Vector2(a.x, a.z)
		t2b = Vector2(b.x, b.z)
		t2d = Vector2(d.x, d.z)
	var f := (d - a).cross(b - a)
	if f.dot(na + nb + nd) < 0.0:
		_them(a, na, mau, ta, t2a)
		_them(d, nd, mau, td, t2d)
		_them(b, nb, mau, tb, t2b)
	else:
		_them(a, na, mau, ta, t2a)
		_them(b, nb, mau, tb, t2b)
		_them(d, nd, mau, td, t2d)


func tri(a: Vector3, b: Vector3, d: Vector3, nn: Vector3, mau: Color, id: int) -> void:
	tri_day_du(a, b, d, nn, nn, nn, mau, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, id)


## Tam giác pháp tuyến phẳng tự tính; huong: hướng mặt trước mong muốn.
func tri_phang(a: Vector3, b: Vector3, d: Vector3, huong: Vector3, mau: Color, id: int) -> void:
	var f := (d - a).cross(b - a)
	if f.length_squared() < 1e-14:
		return
	f = f.normalized()
	if f.dot(huong) < 0.0:
		f = -f
	tri(a, b, d, f, mau, id)


func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, huong: Vector3, mau: Color, id: int) -> void:
	tri_phang(a, b, cc, huong, mau, id)
	tri_phang(a, cc, d, huong, mau, id)


## Hộp kích thước kt, đặt theo biến đổi t (tâm hộp tại gốc của t).
func hop(t: Transform3D, kt: Vector3, mau: Color, id: int) -> void:
	var h := kt * 0.5
	var truc: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for i in 3:
		for s in [-1.0, 1.0]:
			var e: Vector3 = truc[i] * s
			var u: Vector3 = truc[(i + 1) % 3]
			var w: Vector3 = truc[(i + 2) % 3]
			var ct := e * h
			var uu := u * h
			var ww := w * h
			var nn := (t.basis * e).normalized()
			quad(t * (ct - uu - ww), t * (ct + uu - ww), t * (ct + uu + ww), t * (ct - uu + ww), nn, mau, id)


## Hộp hình thanh nối a -> b, tiết diện rộng w (ngang) x cao h.
func thanh(a: Vector3, b: Vector3, w: float, h: float, mau: Color, id: int, len_tren: Vector3 = Vector3.UP) -> void:
	var z := (b - a)
	var dai := z.length()
	if dai < 1e-5:
		return
	z /= dai
	var x := len_tren.cross(z)
	if x.length_squared() < 1e-6:
		x = Vector3.RIGHT.cross(z)
	x = x.normalized()
	var y := z.cross(x).normalized()
	hop(Transform3D(Basis(x, y, z), (a + b) * 0.5), Vector3(w, h, dai), mau, id)


## Trụ/nón cụt từ a đến b, bán kính ra -> rb. uv_tru: UV2 = (góc/TAU, quãng dọc trục) cho vỏ cây.
func tru(a: Vector3, b: Vector3, ra: float, rb: float, seg: int, mau: Color, id: int, nap: bool = true, uv_tru: bool = false, uv_y0: float = 0.0, uv_y1: float = 1.0) -> void:
	var truc := b - a
	var dai := truc.length()
	if dai < 1e-5:
		return
	var ax := truc / dai
	var ref := Vector3.UP if absf(ax.y) < 0.95 else Vector3.RIGHT
	var u := ax.cross(ref).normalized()
	var w := ax.cross(u).normalized()
	var doc := (ra - rb) / dai
	for i in seg:
		var g0 := TAU * i / seg
		var g1 := TAU * (i + 1) / seg
		var d0 := u * cos(g0) + w * sin(g0)
		var d1 := u * cos(g1) + w * sin(g1)
		var n0 := (d0 + ax * doc).normalized()
		var n1 := (d1 + ax * doc).normalized()
		var p00 := a + d0 * ra
		var p01 := b + d0 * rb
		var p11 := b + d1 * rb
		var p10 := a + d1 * ra
		if uv_tru:
			var f0 := float(i) / seg
			var f1 := float(i + 1) / seg
			var t := Vector2(id, uv_y0)
			var tt := Vector2(id, uv_y1)
			tri_day_du(p00, p01, p11, n0, n0, n1, mau, t, tt, tt, Vector2(f0, uv_y0), Vector2(f0, uv_y1), Vector2(f1, uv_y1))
			tri_day_du(p00, p11, p10, n0, n1, n1, mau, t, tt, t, Vector2(f0, uv_y0), Vector2(f1, uv_y1), Vector2(f1, uv_y0))
		else:
			tri_day_du(p00, p01, p11, n0, n0, n1, mau, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, id)
			tri_day_du(p00, p11, p10, n0, n1, n1, mau, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, id)
		if nap:
			if ra > 0.0005:
				tri(a, p10, p00, -ax, mau, id)
			if rb > 0.0005:
				tri(b, p01, p11, ax, mau, id)


## Cầu UV thấp poly, có thể kéo giãn theo s.
func cau(tam: Vector3, r: float, mau: Color, id: int, vong: int = 6, seg: int = 10, s: Vector3 = Vector3.ONE) -> void:
	for i in vong:
		var a0 := PI * i / vong - PI * 0.5
		var a1 := PI * (i + 1) / vong - PI * 0.5
		for j in seg:
			var b0 := TAU * j / seg
			var b1 := TAU * (j + 1) / seg
			var p := [Vector3(cos(a0) * cos(b0), sin(a0), cos(a0) * sin(b0)), Vector3(cos(a1) * cos(b0), sin(a1), cos(a1) * sin(b0)),
				Vector3(cos(a1) * cos(b1), sin(a1), cos(a1) * sin(b1)), Vector3(cos(a0) * cos(b1), sin(a0), cos(a0) * sin(b1))]
			var q: Array[Vector3] = []
			var nq: Array[Vector3] = []
			for k in 4:
				var pk: Vector3 = p[k]
				q.append(tam + pk * s * r)
				nq.append((pk / s).normalized())
			var z := Vector2.ZERO
			tri_day_du(q[0], q[1], q[2], nq[0], nq[1], nq[2], mau, z, z, z, z, z, z, id)
			tri_day_du(q[0], q[2], q[3], nq[0], nq[2], nq[3], mau, z, z, z, z, z, z, id)


func xong() -> ArrayMesh:
	var m := ArrayMesh.new()
	if v.is_empty():
		return m
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
