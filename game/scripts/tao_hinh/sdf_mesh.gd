class_name SdfMesh
extends RefCounted
## Dựng mesh hữu cơ (bò, người) từ các khối SDF hoà trộn mềm (smooth-min), lưới hoá bằng Surface Nets.
## Mỗi khối mang: màu, mã vật liệu (id), xương. Kết quả:
##   COLOR  = màu pha trộn giữa các khối
##   UV     = (mã vật liệu, cao độ ở dáng nghỉ)  -> shader dùng để vẽ bùn theo chiều cao
##   UV2    = (x, z ở dáng nghỉ)  hoặc (mã bộ phận, 0) nếu truyền bo_phan (dùng cho khán giả VAT)
##   BONES/WEIGHTS = 4 xương gần nhất (nếu co_xuong)

const ELIP := 0
const NON := 1

var khoi: Array[Dictionary] = []


func elip(c: Vector3, r: Vector3, mau: Color, xuong: int, id: int, k: float = 0.04, quay: Basis = Basis.IDENTITY, tru: bool = false) -> void:
	var bk: float = maxf(r.x, maxf(r.y, r.z))
	khoi.append({"t": ELIP, "c": c, "r": r, "rr2": r * r, "q": quay.inverse(), "mau": mau, "x": xuong, "id": id,
		"k": maxf(k, 0.002), "tru": tru, "lo": c - Vector3.ONE * bk, "hi": c + Vector3.ONE * bk,
		"rmin": minf(r.x, minf(r.y, r.z))})


func non(a: Vector3, b: Vector3, r1: float, r2: float, mau: Color, xuong: int, id: int, k: float = 0.04, tru: bool = false) -> void:
	var ba := b - a
	var l2 := ba.dot(ba)
	var rr := r1 - r2
	var rm := maxf(r1, r2)
	khoi.append({"t": NON, "a": a, "ba": ba, "l2": l2, "rr": rr, "a2": l2 - rr * rr, "il2": 1.0 / l2,
		"r1": r1, "r2": r2, "mau": mau, "x": xuong, "id": id, "k": maxf(k, 0.002), "tru": tru,
		"lo": a.min(b) - Vector3.ONE * rm, "hi": a.max(b) + Vector3.ONE * rm})


## Cặp đối xứng qua mặt x = 0. Toạ độ truyền vào là bên x>0 (gán xuong_a), bản gương gán xuong_b.
func elip2(c: Vector3, r: Vector3, mau: Color, xuong_a: int, xuong_b: int, id: int, k: float = 0.04, quay: Basis = Basis.IDENTITY) -> void:
	elip(c, r, mau, xuong_a, id, k, quay)
	elip(Vector3(-c.x, c.y, c.z), r, mau, xuong_b, id, k, _guong(quay))


func non2(a: Vector3, b: Vector3, r1: float, r2: float, mau: Color, xuong_a: int, xuong_b: int, id: int, k: float = 0.04, tru: bool = false) -> void:
	non(a, b, r1, r2, mau, xuong_a, id, k, tru)
	non(Vector3(-a.x, a.y, a.z), Vector3(-b.x, b.y, b.z), r1, r2, mau, xuong_b, id, k, tru)


static func _guong(q: Basis) -> Basis:
	var m := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
	return m * q * m


static func kc(kh: Dictionary, p: Vector3) -> float:
	if kh["t"] == ELIP:
		var q: Vector3 = kh["q"] * (p - kh["c"])
		var k0: float = (q / kh["r"]).length()
		var k1: float = (q / kh["rr2"]).length()
		if k1 < 1e-8:
			return -float(kh["rmin"])
		return k0 * (k0 - 1.0) / k1
	var pa: Vector3 = p - kh["a"]
	var ba: Vector3 = kh["ba"]
	var l2: float = kh["l2"]
	var rr: float = kh["rr"]
	var a2: float = kh["a2"]
	var il2: float = kh["il2"]
	var y := pa.dot(ba)
	var z := y - l2
	var xv := pa * l2 - ba * y
	var x2 := xv.dot(xv)
	var y2 := y * y * l2
	var z2 := z * z * l2
	var kk := signf(rr) * rr * rr * x2
	if signf(z) * a2 * z2 > kk:
		return sqrt(x2 + z2) * il2 - float(kh["r2"])
	if signf(y) * a2 * y2 < kk:
		return sqrt(x2 + y2) * il2 - float(kh["r1"])
	return (sqrt(x2 * a2 * il2) + y * rr) * il2 - float(kh["r1"])


## Dựng khung xương từ bảng [[tên, cha, vị trí toàn cục], ...]; trả về Skin khớp với mesh dáng nghỉ.
static func dung_xuong(skel: Skeleton3D, bang: Array) -> Skin:
	for i in bang.size():
		skel.add_bone(bang[i][0])
	var skin := Skin.new()
	for i in bang.size():
		var cha: int = bang[i][1]
		var p: Vector3 = bang[i][2]
		var pc: Vector3 = bang[cha][2] if cha >= 0 else Vector3.ZERO
		if cha >= 0:
			skel.set_bone_parent(i, cha)
		skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, p - pc))
		skin.add_bind(i, Transform3D(Basis.IDENTITY, -p))
	skel.reset_bone_poses()
	return skin


# ---------------------------------------------------------------------------------------------
func _ve_khoi(kh: Dictionary, g: PackedFloat32Array, o: Vector3, vx: float, nx: int, ny: int, nz: int) -> void:
	var k: float = kh["k"]
	var ik := 1.0 / k
	var tru: bool = kh["tru"]
	var m := k + vx * 2.0
	var a: Vector3 = kh["lo"] - Vector3.ONE * m
	var b: Vector3 = kh["hi"] + Vector3.ONE * m
	var x0 := clampi(int(floor((a.x - o.x) / vx)), 0, nx - 1)
	var x1 := clampi(int(ceil((b.x - o.x) / vx)), 0, nx - 1)
	var y0 := clampi(int(floor((a.y - o.y) / vx)), 0, ny - 1)
	var y1 := clampi(int(ceil((b.y - o.y) / vx)), 0, ny - 1)
	var z0 := clampi(int(floor((a.z - o.z) / vx)), 0, nz - 1)
	var z1 := clampi(int(ceil((b.z - o.z) / vx)), 0, nz - 1)
	var nxy := nx * ny
	var la_elip: bool = kh["t"] == ELIP
	# tham số elip
	var c := Vector3.ZERO
	var ir := Vector3.ONE
	var ir2 := Vector3.ONE
	var q := Basis.IDENTITY
	var rmin := 0.0
	var co_quay := false
	# tham số nón bo tròn
	var pa0 := Vector3.ZERO
	var ba := Vector3.ZERO
	var l2 := 1.0
	var rr := 0.0
	var a2 := 0.0
	var il2 := 1.0
	var r1 := 0.0
	var r2 := 0.0
	if la_elip:
		c = kh["c"]
		var r: Vector3 = kh["r"]
		ir = Vector3(1.0 / r.x, 1.0 / r.y, 1.0 / r.z)
		ir2 = ir * ir
		q = kh["q"]
		rmin = kh["rmin"]
		co_quay = not q.is_equal_approx(Basis.IDENTITY)
	else:
		pa0 = kh["a"]
		ba = kh["ba"]
		l2 = kh["l2"]
		rr = kh["rr"]
		a2 = kh["a2"]
		il2 = kh["il2"]
		r1 = kh["r1"]
		r2 = kh["r2"]
	var srr := signf(rr) * rr * rr
	for z in range(z0, z1 + 1):
		var pz := o.z + z * vx
		for y in range(y0, y1 + 1):
			var py := o.y + y * vx
			var hang := y * nx + z * nxy
			for x in range(x0, x1 + 1):
				var p := Vector3(o.x + x * vx, py, pz)
				var d := 0.0
				if la_elip:
					var lp := p - c
					if co_quay:
						lp = q * lp
					var k0 := (lp * ir).length()
					var k1 := (lp * ir2).length()
					d = k0 * (k0 - 1.0) / k1 if k1 > 1e-8 else -rmin
				else:
					var pa := p - pa0
					var yy := pa.dot(ba)
					var zz := yy - l2
					var xv := pa * l2 - ba * yy
					var x2 := xv.dot(xv)
					var kk := srr * x2
					if signf(zz) * a2 * zz * zz * l2 > kk:
						d = sqrt(x2 + zz * zz * l2) * il2 - r2
					elif signf(yy) * a2 * yy * yy * l2 < kk:
						d = sqrt(x2 + yy * yy * l2) * il2 - r1
					else:
						d = (sqrt(x2 * a2 * il2) + yy * rr) * il2 - r1
				var i := hang + x
				var gv := g[i]
				if tru:
					var h := clampf(0.5 - 0.5 * (gv + d) * ik, 0.0, 1.0)
					g[i] = lerpf(gv, -d, h) + k * h * (1.0 - h)
				else:
					var h := clampf(0.5 + 0.5 * (d - gv) * ik, 0.0, 1.0)
					g[i] = lerpf(d, gv, h) - k * h * (1.0 - h)


## Lưới hoá.
## vx: cạnh voxel (m). co_xuong: sinh trọng số skin. lan_toa: độ mềm chuyển trọng số giữa các xương (m).
## bo_phan: {xương: mã bộ phận} -> ghi UV2.x thay cho vị trí nghỉ. lod: sinh LOD bằng ImporterMesh.
func tao(vx: float, co_xuong: bool = false, lan_toa: float = 0.05, bo_phan: Dictionary = {}, lod: bool = false, lan_muot: int = 2) -> ArrayMesh:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for kh in khoi:
		if kh["tru"]:
			continue
		lo = lo.min(kh["lo"])
		hi = hi.max(kh["hi"])
	var pad := vx * 3.0 + 0.03
	lo -= Vector3.ONE * pad
	hi += Vector3.ONE * pad
	var nx := int(ceil((hi.x - lo.x) / vx)) + 1
	var ny := int(ceil((hi.y - lo.y) / vx)) + 1
	var nz := int(ceil((hi.z - lo.z) / vx)) + 1
	var nxy := nx * ny
	var g := PackedFloat32Array()
	g.resize(nxy * nz)
	g.fill(10.0)
	for kh in khoi:
		if not kh["tru"]:
			_ve_khoi(kh, g, lo, vx, nx, ny, nz)
	for kh in khoi:
		if kh["tru"]:
			_ve_khoi(kh, g, lo, vx, nx, ny, nz)

	# --- Surface Nets: 1 đỉnh / ô có đổi dấu ---
	var ncx := nx - 1
	var ncy := ny - 1
	var ncz := nz - 1
	var o_dinh := PackedInt32Array()
	o_dinh.resize(ncx * ncy * ncz)
	o_dinh.fill(-1)
	var pos := PackedVector3Array()
	var nguong := vx * 3.0
	var off := PackedInt32Array([0, 1, nx, nx + 1, nxy, nxy + 1, nxy + nx, nxy + nx + 1])
	var goc: Array[Vector3] = [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0),
		Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(0, 1, 1), Vector3(1, 1, 1)]
	var canh := PackedInt32Array([0, 1, 2, 3, 4, 5, 6, 7, 0, 2, 1, 3, 4, 6, 5, 7, 0, 4, 1, 5, 2, 6, 3, 7])
	var val := PackedFloat32Array()
	val.resize(8)
	for z in ncz:
		for y in ncy:
			for x in ncx:
				var i0 := x + nx * y + nxy * z
				if absf(g[i0]) > nguong:
					continue
				var am := 0
				for j in 8:
					var gv := g[i0 + off[j]]
					val[j] = gv
					if gv < 0.0:
						am += 1
				if am == 0 or am == 8:
					continue
				var tong := Vector3.ZERO
				var dem := 0
				for e in 12:
					var ea := canh[e * 2]
					var eb := canh[e * 2 + 1]
					var va := val[ea]
					var vb := val[eb]
					if (va < 0.0) != (vb < 0.0):
						tong += goc[ea].lerp(goc[eb], va / (va - vb))
						dem += 1
				o_dinh[x + ncx * (y + ncy * z)] = pos.size()
				pos.append(lo + (Vector3(x, y, z) + tong / float(dem)) * vx)

	# --- Tứ giác cho mỗi cạnh lưới đổi dấu ---
	var tu := PackedInt32Array()
	var huong := PackedVector3Array()
	for z in range(1, nz - 1):
		for y in range(1, ny - 1):
			for x in range(1, nx - 1):
				var i := x + nx * y + nxy * z
				var gi := g[i]
				if absf(gi) > nguong:
					continue
				var trong := gi < 0.0
				# cạnh x
				if trong != (g[i + 1] < 0.0):
					tu.append_array(PackedInt32Array([_o(o_dinh, x, y - 1, z - 1, ncx, ncy), _o(o_dinh, x, y, z - 1, ncx, ncy),
						_o(o_dinh, x, y, z, ncx, ncy), _o(o_dinh, x, y - 1, z, ncx, ncy)]))
					huong.append(Vector3.RIGHT if trong else Vector3.LEFT)
				# cạnh y
				if trong != (g[i + nx] < 0.0):
					tu.append_array(PackedInt32Array([_o(o_dinh, x - 1, y, z - 1, ncx, ncy), _o(o_dinh, x, y, z - 1, ncx, ncy),
						_o(o_dinh, x, y, z, ncx, ncy), _o(o_dinh, x - 1, y, z, ncx, ncy)]))
					huong.append(Vector3.UP if trong else Vector3.DOWN)
				# cạnh z
				if trong != (g[i + nxy] < 0.0):
					tu.append_array(PackedInt32Array([_o(o_dinh, x - 1, y - 1, z, ncx, ncy), _o(o_dinh, x, y - 1, z, ncx, ncy),
						_o(o_dinh, x, y, z, ncx, ncy), _o(o_dinh, x - 1, y, z, ncx, ncy)]))
					huong.append(Vector3.BACK if trong else Vector3.FORWARD)

	# --- Làm mượt Taubin (không co thể tích) ---
	var n := pos.size()
	var canh_ke := PackedInt32Array()
	for qi in range(0, tu.size(), 4):
		for j in 4:
			canh_ke.append(tu[qi + j])
			canh_ke.append(tu[qi + (j + 1) % 4])
	var tong_ke := PackedVector3Array()
	var dem_ke := PackedInt32Array()
	for _l in lan_muot:
		for he_so in [0.55, -0.58]:
			tong_ke.resize(n)
			tong_ke.fill(Vector3.ZERO)
			dem_ke.resize(n)
			dem_ke.fill(0)
			for e in range(0, canh_ke.size(), 2):
				var a := canh_ke[e]
				var b := canh_ke[e + 1]
				tong_ke[a] += pos[b]
				tong_ke[b] += pos[a]
				dem_ke[a] += 1
				dem_ke[b] += 1
			for vi in n:
				if dem_ke[vi] > 0:
					pos[vi] += (tong_ke[vi] / float(dem_ke[vi]) - pos[vi]) * float(he_so)

	# --- Tam giác hoá, đúng chiều mặt trước (Godot: thuận chiều kim đồng hồ) ---
	var chi_so := PackedInt32Array()
	var phap := PackedVector3Array()
	phap.resize(n)
	phap.fill(Vector3.ZERO)
	for qi in range(0, tu.size(), 4):
		var a := tu[qi]
		var b := tu[qi + 1]
		var c := tu[qi + 2]
		var d := tu[qi + 3]
		if a < 0 or b < 0 or c < 0 or d < 0:
			continue
		var hw: Vector3 = huong[qi / 4]
		var tris: Array
		if pos[a].distance_squared_to(pos[c]) <= pos[b].distance_squared_to(pos[d]):
			tris = [[a, b, c], [a, c, d]]
		else:
			tris = [[a, b, d], [b, c, d]]
		for t in tris:
			var t0: int = t[0]
			var t1: int = t[1]
			var t2: int = t[2]
			var f := (pos[t2] - pos[t0]).cross(pos[t1] - pos[t0])
			if f.dot(hw) < 0.0:
				var tmp := t1
				t1 = t2
				t2 = tmp
				f = -f
			chi_so.append_array(PackedInt32Array([t0, t1, t2]))
			phap[t0] += f
			phap[t1] += f
			phap[t2] += f
	for vi in n:
		phap[vi] = phap[vi].normalized() if phap[vi].length_squared() > 1e-20 else Vector3.UP

	# --- Thuộc tính đỉnh: màu, mã vật liệu, xương ---
	var nk := khoi.size()
	var mau := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var xg := PackedInt32Array()
	var tr := PackedFloat32Array()
	mau.resize(n)
	uv.resize(n)
	uv2.resize(n)
	if co_xuong:
		xg.resize(n * 4)
		tr.resize(n * 4)
	var bien := 0.15
	for vi in n:
		var p := pos[vi]
		var ds: Array[float] = []
		var js: Array[int] = []
		var dmin := INF
		var jmin := -1
		for lan in 2:
			for j in nk:
				var kh: Dictionary = khoi[j]
				if kh["tru"]:
					continue
				if lan == 0:
					var klo: Vector3 = kh["lo"]
					var khi: Vector3 = kh["hi"]
					if p.x < klo.x - bien or p.y < klo.y - bien or p.z < klo.z - bien or p.x > khi.x + bien or p.y > khi.y + bien or p.z > khi.z + bien:
						continue
				var d := kc(kh, p)
				ds.append(d)
				js.append(j)
				if d < dmin:
					dmin = d
					jmin = j
			if jmin >= 0:
				break
		var cs := Color(0, 0, 0, 0)
		var ws := 0.0
		var bw := {}
		for t in js.size():
			var kh2: Dictionary = khoi[js[t]]
			var kk: float = kh2["k"]
			var wc := exp(-(ds[t] - dmin) / (kk * 0.3 + 0.003))
			cs += (kh2["mau"] as Color) * wc
			ws += wc
			if co_xuong or not bo_phan.is_empty():
				var wb := exp(-(ds[t] - dmin) / lan_toa)
				var xi: int = kh2["x"]
				bw[xi] = float(bw.get(xi, 0.0)) + wb
		mau[vi] = cs / ws
		uv[vi] = Vector2(float(khoi[jmin]["id"]), p.y)
		var xs: Array = bw.keys()
		xs.sort_custom(func(u, w): return bw[u] > bw[w])
		if bo_phan.is_empty():
			uv2[vi] = Vector2(p.x, p.z)
		else:
			uv2[vi] = Vector2(float(bo_phan.get(xs[0], 0)), 0.0)
		if co_xuong:
			var tong_w := 0.0
			for t in mini(4, xs.size()):
				tong_w += float(bw[xs[t]])
			for t in 4:
				if t < xs.size():
					xg[vi * 4 + t] = xs[t]
					tr[vi * 4 + t] = float(bw[xs[t]]) / tong_w
				else:
					xg[vi * 4 + t] = 0
					tr[vi * 4 + t] = 0.0

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = phap
	arr[Mesh.ARRAY_COLOR] = mau
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = chi_so
	if co_xuong:
		arr[Mesh.ARRAY_BONES] = xg
		arr[Mesh.ARRAY_WEIGHTS] = tr
	if lod and not co_xuong:
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
		im.generate_lods(25.0, 60.0, [])
		return im.get_mesh()
	var am_mesh := ArrayMesh.new()
	am_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am_mesh


static func _o(o_dinh: PackedInt32Array, x: int, y: int, z: int, ncx: int, ncy: int) -> int:
	return o_dinh[x + ncx * (y + ncy * z)]
