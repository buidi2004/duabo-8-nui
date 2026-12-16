extends Node3D
## Cảnh nền tạm (placeholder) cho ruộng đua, sinh thủ tục lúc chạy:
## - Hàng thốt nốt (thân + tán lá quạt) bằng MultiMesh: tạo bóng đổ và tia nắng xuyên tán.
## - Núi Cô Tô và núi Cấm ở xa (mesh heightfield), đồng lúa 12 km, bờ đất quanh ruộng.
## Sau này thay bằng asset thật (Wings 3D / Terrain3D) mà không phải đổi hệ ánh sáng.

@export var hat_giong := 7

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = hat_giong
	_tao_dong_xa()
	_tao_bo_ruong()
	_tao_thot_not()
	_tao_nui("NuiCoTo", Vector3(-2600, -8, -3900), 1700.0, 560.0, 11)
	_tao_nui("NuiCam", Vector3(3600, -8, -6600), 2400.0, 710.0, 23)
	_tao_nui("NuiDai", Vector3(-600, -8, -7200), 1500.0, 320.0, 5)
	_tao_nui("NuiPhiaNam", Vector3(4500, -8, 3600), 1600.0, 260.0, 31)


func _tao_dong_xa() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "DongXa"
	var pm := PlaneMesh.new()
	pm.size = Vector2(20000, 20000)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/dong_xa.gdshader")
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.noise = FastNoiseLite.new()
	nt.noise.frequency = 0.02
	mat.set_shader_parameter("nhieu", nt)
	pm.material = mat
	mi.mesh = pm
	mi.position.y = -0.45
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _tao_bo_ruong() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.21, 0.16)
	mat.roughness = 0.8
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.as_normal_map = true
	nt.bump_strength = 4.0
	nt.noise = FastNoiseLite.new()
	nt.noise.frequency = 0.08
	mat.normal_enabled = true
	mat.normal_texture = nt
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.25
	# Bờ đất: dài theo trục X (bắc / nam), ngắn ở hai đầu.
	var bo := [
		[Vector3(0, 0.1, -33.5), Vector3(172, 1.1, 7)],
		[Vector3(0, 0.1, 33.5), Vector3(172, 1.1, 7)],
		[Vector3(-79, 0.1, 0), Vector3(8, 1.1, 60)],
		[Vector3(79, 0.1, 0), Vector3(8, 1.1, 60)],
	]
	for b in bo:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = b[1]
		bm.material = mat
		mi.mesh = bm
		mi.position = b[0]
		add_child(mi)


# ------------------------------------------------------------------ thốt nốt

func _tao_thot_not() -> void:
	var gan: Array[Transform3D] = []   # có đổ bóng
	var xa: Array[Transform3D] = []    # không đổ bóng
	# Hàng bờ bắc, sát khán đài.
	var x := -115.0
	while x < 115.0:
		gan.append(_cay(Vector3(x, 0, -41.0 + _rng.randf_range(-3, 3))))
		x += _rng.randf_range(6.0, 11.0)
	# Hai cụm ở hai đầu ruộng (nắng sáng / chiều xiên qua đây).
	for dau in [-1.0, 1.0]:
		for i in 9:
			gan.append(_cay(Vector3(dau * _rng.randf_range(88, 120), 0, _rng.randf_range(-35, 35))))
	# Bờ nam (sau lưng camera).
	for i in 14:
		gan.append(_cay(Vector3(_rng.randf_range(-110, 110), 0, _rng.randf_range(42, 60))))
	# Rải xa trên đồng.
	for i in 90:
		var p := Vector3(_rng.randf_range(-700, 700), 0, _rng.randf_range(-900, 500))
		if absf(p.x) < 130 and absf(p.z) < 70:
			continue
		xa.append(_cay(p))
	_multimesh_cay("ThotNotGan", gan, true)
	_multimesh_cay("ThotNotXa", xa, false)


func _cay(goc: Vector3) -> Transform3D:
	var cao := _rng.randf_range(13.0, 21.0)
	var b := Basis(Vector3.UP, _rng.randf() * TAU)
	b = b.rotated(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(0.0, 0.06))
	var t := Transform3D(b, goc)
	t = t.scaled_local(Vector3.ONE * cao / 17.0)
	return t


func _multimesh_cay(ten: String, ds: Array[Transform3D], bong: bool) -> void:
	var mesh_than := _mesh_than()
	var mesh_tan := _mesh_tan()
	for phan in [[mesh_than, "Than"], [mesh_tan, "Tan"]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = phan[0]
		mm.instance_count = ds.size()
		for i in ds.size():
			mm.set_instance_transform(i, ds[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = ten + phan[1]
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bong else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


## Thân cây cao 17 m (chuẩn), gốc phình, sẫm màu, có vòng sẹo cuống lá.
func _mesh_than() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vong := 8
	var tang := 12
	for j in tang + 1:
		var t := float(j) / tang
		var y := t * 17.0
		var r := lerpf(0.42, 0.24, sqrt(t)) + (0.18 if t < 0.04 else 0.0) * (1.0 - t / 0.04)
		var sang := 0.85 + 0.15 * sin(y * 9.0)
		for i in vong + 1:
			var a := float(i) / vong * TAU
			st.set_color(Color(sang, sang, sang))
			st.set_uv(Vector2(float(i) / vong, y * 0.5))
			st.set_normal(Vector3(cos(a), 0.05, sin(a)).normalized())
			st.add_vertex(Vector3(cos(a) * r, y, sin(a) * r))
	for j in tang:
		for i in vong:
			var a := j * (vong + 1) + i
			var b := a + vong + 1
			st.add_index(a); st.add_index(a + 1); st.add_index(b)
			st.add_index(a + 1); st.add_index(b + 1); st.add_index(b)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.18, 0.16)
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	st.set_material(mat)
	return st.commit()


## Tán lá: ~30 lá quạt xếp nếp trên cuống dài, lá già rủ xuống và khô.
func _mesh_tan() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var dinh := Vector3(0, 17.0, 0)
	var so_la := 30
	for k in so_la:
		var pv := rng.randf() * TAU
		var heo := 1.0 if k < 6 else rng.randf_range(0.0, 0.25)
		var ngua := deg_to_rad(rng.randf_range(-75, -40)) if heo > 0.5 else deg_to_rad(rng.randf_range(-15, 80))
		var d := Vector3(cos(ngua) * cos(pv), sin(ngua), cos(ngua) * sin(pv)).normalized()
		var ben := d.cross(Vector3.UP).normalized()
		if ben.length() < 0.1:
			ben = Vector3.RIGHT
		var phap := ben.cross(d).normalized()
		var dai_cuong := rng.randf_range(0.9, 1.5)
		var goc_la := dinh + d * dai_cuong
		_cuong(st, dinh, goc_la, ben, heo)
		_la_quat(st, goc_la, d, ben, phap, rng.randf_range(0.95, 1.3), heo, rng.randf_range(-0.3, 0.3))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/la_thot_not.gdshader")
	st.set_material(mat)
	st.generate_tangents()
	return st.commit()


func _cuong(st: SurfaceTool, a: Vector3, b: Vector3, ben: Vector3, heo: float) -> void:
	var w := ben * 0.05
	var c := Color(heo, 0, 0)
	var n := (b - a).cross(ben).normalized()
	for v in [[a - w, 0.0], [a + w, 0.0], [b + w, 0.02], [a - w, 0.0], [b + w, 0.02], [b - w, 0.02]]:
		st.set_color(c)
		st.set_normal(n)
		st.set_uv(Vector2(0.5, v[1]))
		st.add_vertex(v[0])


func _la_quat(st: SurfaceTool, goc: Vector3, d: Vector3, ben: Vector3, phap: Vector3, r: float, heo: float, xoan: float) -> void:
	var doan := 18
	var vong := 3
	var mo := deg_to_rad(250.0)     # độ xoè quạt
	var c := Color(heo, 0, 0)
	var pts := []
	for j in vong + 1:
		var t := float(j) / vong
		for i in doan + 1:
			var u := float(i) / doan
			var a := (u - 0.5) * mo + xoan
			var huong := d * cos(a) + ben * sin(a)
			var nep := (0.06 if i % 2 == 0 else -0.06) * t * r
			var rui := -0.25 * t * t * r * (1.0 + heo)          # mép lá rủ xuống
			var p := goc + huong * t * r + phap * nep + Vector3.UP * rui
			pts.append([p, Vector2(u, t)])
	for j in vong:
		for i in doan:
			var a := j * (doan + 1) + i
			var b := a + doan + 1
			for idx in [a, a + 1, b, a + 1, b + 1, b]:
				st.set_color(c)
				st.set_normal(phap)
				st.set_uv(pts[idx][1])
				st.add_vertex(pts[idx][0])


# ------------------------------------------------------------------ núi xa

func _tao_nui(ten: String, tam: Vector3, ban_kinh: float, cao: float, hat: int) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = hat
	nz.frequency = 1.6 / ban_kinh
	nz.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	nz.fractal_octaves = 5
	var nz_da := FastNoiseLite.new()
	nz_da.seed = hat + 1
	nz_da.frequency = 6.0 / ban_kinh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 96
	var keo := Vector2(1.0, _rng.randf_range(0.6, 0.9))  # núi thuôn dài
	for j in n + 1:
		for i in n + 1:
			var p := Vector2(float(i) / n * 2.0 - 1.0, float(j) / n * 2.0 - 1.0) * ban_kinh
			var r := (p / keo).length() / ban_kinh
			var dang := exp(-pow(r * 1.7, 2.0)) - 0.03
			var go := 0.85 + 0.3 * nz.get_noise_2dv(p)
			var h := maxf(dang * go, -0.02) * cao
			var da := smoothstep(0.25, 0.6, nz_da.get_noise_2dv(p) + h / cao * 0.5)
			var rung := Color(0.1, 0.14, 0.07).lerp(Color(0.16, 0.19, 0.09), nz_da.get_noise_2dv(p * 3.0) * 0.5 + 0.5)
			st.set_color(rung.lerp(Color(0.36, 0.34, 0.31), da * 0.7))
			st.add_vertex(Vector3(p.x, h, p.y))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			var b := a + n + 1
			st.add_index(a); st.add_index(b); st.add_index(a + 1)
			st.add_index(a + 1); st.add_index(b); st.add_index(b + 1)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	st.set_material(mat)
	var mi := MeshInstance3D.new()
	mi.name = ten
	mi.mesh = st.commit()
	mi.position = tam
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
