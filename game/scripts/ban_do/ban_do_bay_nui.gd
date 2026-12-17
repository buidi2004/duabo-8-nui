extends Node3D
## Dựng toàn bộ bản đồ 3D thật của vùng "Đua Bò Bảy Núi - Tri Tôn, An Giang" tối ưu cho GTX 1650 (60 FPS @ 1080p FSR2):
## - Terrain3D vùng gần 3x3 km @1 m (SRTM + OSM thật, 7 lớp texture PBR 2K Poly Haven)
## - Địa hình nền xa 31x40 km (SRTM thật: Núi Cấm 689 m, Núi Cô Tô 592 m, đồng lúa Tri Tôn)
## - Mặt nước ruộng ngập, kênh rạch, ao + MultiMesh lúa xanh/vàng dập dờn theo gió (the_lua.png)
## - Cỏ/dương xỉ/bụi cây/cây cổ thụ PBR scan thật (Poly Haven glTF) dọc bờ bao & sân chùa
## - Thốt nốt 2 tầng LOD thật: tầng gần (<240m) full 3D đổ bóng tạo god-rays, tầng xa dùng thẻ lá 2K la_thot_not.png (140 tri/cây!)
## - Cây làng 2 tầng LOD + hàng cây xa + nhà sàn + Chùa Khmer + Tháp vàng + Khán đài + Rạp lễ + Cổng + Hàng rào + Cờ ngũ sắc
## - ~720 khán giả hoạt hoạ VAT chia 4 góc phần tư để frustum-cull & chọn LOD tối ưu

const NapMesh := preload("res://thu_tuc/nap_mesh.gd")
const KT := preload("res://thu_tuc/kien_truc.gd")
const ChuongBoMienTay := preload("res://thu_tuc/chuong_bo_mien_tay.gd")
const CHUONG_BO_UV := Vector2(84.0, 48.0)

## Hệ số lối dắt bò thoai thoải qua bờ đê Đông-Nam (từ Chuồng Bò (84,48) thẳng xuống góc sân đua (69,26)): 0..1.
static func he_so_doc_dat_bo(u: float, v: float) -> float:
	if u < 58.0 or u > 80.5 or v < 23.0 or v > 39.5:
		return 0.0
	var ku := smoothstep(58.0, 64.0, u) * (1.0 - smoothstep(75.5, 80.5, u))
	var kv := smoothstep(23.0, 27.0, v) * (1.0 - smoothstep(34.5, 39.5, v))
	return ku * kv

static func _kc_doan_2d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-6:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)

const DIR_DH := "res://assets/map/dia_hinh/"
const DIR_CAY := "res://assets/map/cay/"
const DIR_PROPS := "res://assets/map/props_cc0/"

@export var san_dua: Node3D
@export var camera: Camera3D
@export var terrain: Node3D
@export var hat_giong := 1977

var goc_san := 0.0
var chuong_bo: Node3D
var _meta: Dictionary
var _rng := RandomNumberGenerator.new()
var _nhieu: NoiseTexture2D
var _nhieu_n: NoiseTexture2D
var _may_khoi_root: Node3D
var _mat_may_nui: ShaderMaterial
var _mat_suong_thung: ShaderMaterial
var _mat_khoi_bay: ShaderMaterial
var _bat_may_khoi := true
var _cuong_do_dh_mk := 1.0
var _cuong_do_buoi_mk := 1.0
var _cuong_do_khoi_buoi := 1.0


signal tien_do_tai(pct: float, nhan: String)
signal tai_xong()

var _la_mobile := false
var tai_dan_theo_khung := false
var da_tai_xong := false
var _t0_tai := 0

func _ready() -> void:
	_la_mobile = OS.has_feature("mobile") or OS.get_name() == "Android" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]
	_t0_tai = Time.get_ticks_msec()
	_rng.seed = hat_giong
	_tao_nhieu()
	_doc_meta()
	if san_dua:
		san_dua.rotation.y = -goc_san
	_tao_terrain3d()
	if tai_dan_theo_khung:
		call_deferred("_dung_ban_do_theo_khung")
	else:
		_tao_bo_dat_trong()
		_tao_dia_hinh_xa()
		_tao_nuoc_va_lua()
		_tao_thot_not()
		_tao_co_va_cay_gltf()
		_tao_cay_lang_va_hang_cay_xa()
		_tao_kien_truc_va_le_hoi()
		_tao_dao_cu_cc0()
		_tao_khan_gia()
		_tao_may_khoi_bay()
		da_tai_xong = true
		var freed_b := NapMesh.giai_phong_bo_dem_tho()
		print("[BanDoBayNui] Dựng xong toàn bộ bản đồ sau %d ms (đã giải phóng %.1f MB RAM .bin thô)" % [Time.get_ticks_msec() - _t0_tai, float(freed_b) / 1048576.0])
		tai_xong.emit()


## Dựng bản đồ theo từng giai đoạn mỗi khung hình khi có Màn Hình Tải Game -> 60 FPS mượt, 0 đứng máy / 0 ANR Android!
func _dung_ban_do_theo_khung() -> void:
	var buoc: Array = [
		[0.56, "Đang tạo bờ ruộng & dãy núi Bát Sơn xa...", func() -> void: _tao_bo_dat_trong(); _tao_dia_hinh_xa()],
		[0.64, "Đang trải mặt nước & cánh đồng lúa chín...", func() -> void: _tao_nuoc_va_lua()],
		[0.72, "Đang trồng rừng thốt nốt 8 Núi...", func() -> void: _tao_thot_not()],
		[0.80, "Đang trải thảm cỏ & cây nhiệt đới...", func() -> void: _tao_co_va_cay_gltf()],
		[0.86, "Đang dựng lũy tre & hàng cây Xóm Mèo...", func() -> void: _tao_cay_lang_va_hang_cay_xa()],
		[0.92, "Đang dựng Chùa Miêu Tiên, Khán đài & Chuồng Bò...", func() -> void: _tao_kien_truc_va_le_hoi()],
		[0.96, "Đang bày đạo cụ lễ hội & 566 khán giả...", func() -> void: _tao_dao_cu_cc0(); _tao_khan_gia()],
		[0.99, "Đang thổi sương mây Bát Sơn...", func() -> void: _tao_may_khoi_bay()],
	]
	for b in buoc:
		tien_do_tai.emit(float(b[0]), str(b[1]))
		await get_tree().process_frame
		(b[2] as Callable).call()
	da_tai_xong = true
	var freed_b := NapMesh.giai_phong_bo_dem_tho()
	print("[BanDoBayNui] Dựng xong toàn bộ bản đồ (progressive) sau %d ms (đã giải phóng %.1f MB RAM .bin thô)" % [Time.get_ticks_msec() - _t0_tai, float(freed_b) / 1048576.0])
	tien_do_tai.emit(1.0, "Sẵn sàng khai hội!")
	tai_xong.emit()


func _tao_nhieu() -> void:
	var n_sz := 256 if _la_mobile else 512
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.014
	fn.fractal_octaves = 4 if _la_mobile else 5
	fn.seed = 7
	_nhieu = NoiseTexture2D.new()
	_nhieu.width = n_sz
	_nhieu.height = n_sz
	_nhieu.seamless = true
	_nhieu.generate_mipmaps = true
	_nhieu.noise = fn

	var fn2 := FastNoiseLite.new()
	fn2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn2.frequency = 0.032
	fn2.fractal_octaves = 3 if _la_mobile else 4
	fn2.seed = 19
	_nhieu_n = NoiseTexture2D.new()
	_nhieu_n.width = n_sz
	_nhieu_n.height = n_sz
	_nhieu_n.seamless = true
	_nhieu_n.as_normal_map = true
	_nhieu_n.bump_strength = 8.0
	_nhieu_n.generate_mipmaps = true
	_nhieu_n.noise = fn2


func _doc_meta() -> void:
	var txt := FileAccess.get_file_as_string(DIR_DH + "ban_do.json")
	_meta = JSON.parse_string(txt)
	goc_san = float(_meta.san_dua.goc)


func san_sang_the_gioi(u: float, v: float) -> Vector2:
	var ct := cos(goc_san)
	var st := sin(goc_san)
	return Vector2(u * ct - v * st, u * st + v * ct)


func the_gioi_sang_san(x: float, z: float) -> Vector2:
	var ct := cos(goc_san)
	var st := sin(goc_san)
	return Vector2(x * ct + z * st, -x * st + z * ct)


func cao_dat(x: float, z: float, mac_dinh := 0.0) -> float:
	if terrain and terrain.data:
		var fx := floorf(x)
		var fz := floorf(z)
		var tx := x - fx
		var tz := z - fz
		var h00: float = terrain.data.get_height(Vector3(fx, 0.0, fz))
		if is_nan(h00):
			return mac_dinh
		var h10: float = terrain.data.get_height(Vector3(fx + 1.0, 0.0, fz))
		var h01: float = terrain.data.get_height(Vector3(fx, 0.0, fz + 1.0))
		var h11: float = terrain.data.get_height(Vector3(fx + 1.0, 0.0, fz + 1.0))
		if is_nan(h10):
			h10 = h00
		if is_nan(h01):
			h01 = h00
		if is_nan(h11):
			h11 = h00
		return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)
	return mac_dinh


## Pháp tuyến mặt đất thực tế tại (x, z) để đá rêu, mô đất, băng ghế, gốc cây nghiêng ôm sát sườn dốc gồ ghề!
func _phap_tuyen_dat(x: float, z: float, buoc := 0.75) -> Vector3:
	var hx0 := cao_dat(x - buoc, z, 0.0)
	var hx1 := cao_dat(x + buoc, z, 0.0)
	var hz0 := cao_dat(x, z - buoc, 0.0)
	var hz1 := cao_dat(x, z + buoc, 0.0)
	return Vector3(hx0 - hx1, 2.0 * buoc, hz0 - hz1).normalized()


## Tạo Basis xoay yaw và nghiêng mượt theo pháp tuyến đất (do_bam = 0..1) để không đạo cụ nào bị hở chân trên dốc.
func _basis_bam_doc(yaw: float, nor: Vector3, do_bam := 0.55) -> Basis:
	var up := Vector3.UP.lerp(nor, do_bam).normalized()
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var right := up.cross(fwd)
	if right.length_squared() < 1e-4:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	fwd = right.cross(up).normalized()
	return Basis(right, up, fwd)


## Mô đất cục gồ ghề 3D siêu nhẹ (~96 tri) phá mặt lưới 1m Terrain3D dọc vai đê, miệng mương, chân gò nhà & gốc thốt nốt!
func _tao_mesh_mo_dat() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 4
	var segs := 10
	var pts: Array = []
	for r in rings + 1:
		var t := float(r) / float(rings)
		var rad := sin(t * PI * 0.52)
		var yh := cos(t * PI * 0.52) * 0.42 - 0.12
		var row: Array[Vector3] = []
		for s in segs:
			var a := float(s) / float(segs) * TAU
			var wob_r := 1.0 + sin(a * 2.0 + 0.7) * 0.22 + cos(a * 3.0 - 0.4) * 0.15 + sin(a * 5.0 + float(r)) * 0.08
			var wob_y := (sin(a * 3.0 + float(r) * 1.4) * 0.07 + cos(a * 2.0 - 0.8) * 0.05) * (1.0 - t * 0.5)
			row.append(Vector3(cos(a) * rad * wob_r, yh + wob_y, sin(a) * rad * wob_r))
		pts.append(row)
	for r in rings:
		for s in segs:
			var sn := (s + 1) % segs
			var p00: Vector3 = pts[r][s]
			var p01: Vector3 = pts[r][sn]
			var p10: Vector3 = pts[r + 1][s]
			var p11: Vector3 = pts[r + 1][sn]
			var u00 := Vector2(p00.x * 0.65 + 0.5, p00.z * 0.65 + 0.5)
			var u01 := Vector2(p01.x * 0.65 + 0.5, p01.z * 0.65 + 0.5)
			var u10 := Vector2(p10.x * 0.65 + 0.5, p10.z * 0.65 + 0.5)
			var u11 := Vector2(p11.x * 0.65 + 0.5, p11.z * 0.65 + 0.5)
			st.set_uv(u00); st.add_vertex(p00)
			st.set_uv(u01); st.add_vertex(p01)
			st.set_uv(u11); st.add_vertex(p11)
			st.set_uv(u00); st.add_vertex(p00)
			st.set_uv(u11); st.add_vertex(p11)
			st.set_uv(u10); st.add_vertex(p10)
	st.generate_normals()
	st.index()
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(DIR_DH + "tex/1_dat_bo_albedo_height.png")
	mat.albedo_color = Color(0.50, 0.52, 0.45)
	mat.normal_enabled = true
	mat.normal_texture = load(DIR_DH + "tex/1_dat_bo_normal_rough.png")
	mat.normal_scale = 1.55
	mat.roughness = 0.94
	m.surface_set_material(0, mat)
	return m


## Cụm cọc tre chống sạt lở đặc trưng bờ đê & bờ mương miền Tây An Giang (4 cọc cắm nghiêng xiêu vẹo + 2 thanh giằng kè đất!).
func _tao_mesh_coc_tre_lo() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coc := [
		[Vector3(-0.62, -0.55, 0.04), Vector3(-0.56, 0.96, -0.09), 0.072],
		[Vector3(-0.20, -0.58, -0.03), Vector3(-0.15, 1.14, 0.07), 0.078],
		[Vector3(0.22, -0.55, 0.03), Vector3(0.17, 1.02, -0.06), 0.074],
		[Vector3(0.64, -0.52, -0.02), Vector3(0.58, 0.88, 0.06), 0.068],
	]
	for c in coc:
		KT.dam(st, c[0], c[1], float(c[2]), Color(0.56, 0.48, 0.36))
	# 2 thanh tre giằng ngang mục nối 4 cọc kè đất chống xói lở
	KT.dam(st, Vector3(-0.74, 0.58, 0.05), Vector3(0.74, 0.52, 0.05), 0.044, Color(0.48, 0.41, 0.31))
	KT.dam(st, Vector3(-0.72, 0.24, 0.04), Vector3(0.72, 0.22, 0.04), 0.042, Color(0.44, 0.38, 0.28))
	st.index()
	var m := st.commit()
	m.surface_set_material(0, KT.vat_lieu_tre())
	return m


# ------------------------------------------------------------------ 1. TERRAIN3D (3x3 km @1 m)

func _tao_terrain3d() -> void:
	if terrain == null:
		terrain = ClassDB.instantiate("Terrain3D")
		terrain.name = "Terrain3D"
		terrain.set("region_size", 512)
		terrain.vertex_spacing = 1.0
		terrain.mesh_lods = 7
		terrain.mesh_size = 16 if _la_mobile else 48
		terrain.collision_mode = 0
		terrain.cast_shadows = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		terrain.free_editor_textures = true
		terrain.data_directory = DIR_DH + "terrain3d_data"
		terrain.material = load(DIR_DH + "terrain3d_material.tres")
		terrain.assets = load(DIR_DH + "terrain3d_assets.tres")
		add_child(terrain)
	elif _la_mobile:
		terrain.mesh_lods = 7
		terrain.mesh_size = 16
	if _la_mobile and terrain != null and terrain.material != null:
		var sh_t3d_m := load("res://shaders/terrain3d_lightweight_mobile.gdshader") as Shader
		if sh_t3d_m != null:
			terrain.material.set("shader_override_enabled", true)
			terrain.material.set("shader_override", sh_t3d_m)
	if camera:
		terrain.call_deferred("set_camera", camera)
		terrain.call_deferred("set_clipmap_target", camera)


## Bờ đê đất điêu khắc gồ ghề lồi lõm tự nhiên ôm quanh lòng sân đua (lưới dày hơn, mép bờ uốn lượn & bám khít cao độ Terrain3D!).
func _tao_bo_dat_trong() -> void:
	var cha := san_dua if san_dua else self
	var ring_def := [
		[71.6, 27.0, -0.26, 0.0],   # chân bờ chìm êm dưới lớp bùn ướt
		[72.8, 28.1, 0.18, 0.15],   # mép bùn lở & mô đất sát nước
		[73.9, 29.2, 0.72, 0.35],   # sườn dốc bờ bao lồi lõm xói mưa
		[74.7, 30.0, 1.04, 0.65],   # vai bờ đê uốn lượn
		[75.4, 30.7, 1.15, 1.0],    # đỉnh mép trong cắm sát mép Terrain3D (không bắc cầu qua hõm!)
		[76.2, 31.5, 0.92, 2.0],    # chân ngoài ăn chìm sâu dưới Terrain3D ngay tại mép đê
	]
	var steps_u := 84
	var steps_v := 36
	var perim: Array[Vector2] = []
	for i in steps_u:
		perim.append(Vector2(lerpf(-1.0, 1.0, float(i) / steps_u), -1.0))
	for i in steps_v:
		perim.append(Vector2(1.0, lerpf(-1.0, 1.0, float(i) / steps_v)))
	for i in steps_u:
		perim.append(Vector2(lerpf(1.0, -1.0, float(i) / steps_u), 1.0))
	for i in steps_v:
		perim.append(Vector2(-1.0, lerpf(1.0, -1.0, float(i) / steps_v)))

	var n_pts := perim.size()
	var n_rings := ring_def.size()
	var grid: Array = []
	for r in n_rings:
		var ru: float = ring_def[r][0]
		var rv: float = ring_def[r][1]
		var ry: float = ring_def[r][2]
		var mode: float = ring_def[r][3]
		var row: Array[Vector3] = []
		for i in n_pts:
			var pv: Vector2 = perim[i]
			var u := pv.x * ru
			var v := pv.y * rv
			# Làm mép bờ nước & vai đê hơi lượn sóng tự nhiên (phá dáng hình chữ nhật kẻ thước!)
			var ramp_k := he_so_doc_dat_bo(u, v)
			var edge_wob := (sin(u * 0.085 + v * 0.11) * 0.42 + cos(u * 0.21 - v * 0.17) * 0.24) * (1.0 if (r >= 1 and r <= 3) else 0.0) * (1.0 - 0.65 * ramp_k)
			if absf(pv.y) > 0.99:
				v += edge_wob * signf(pv.y)
			elif absf(pv.x) > 0.99:
				u += edge_wob * signf(pv.x)
			# Gồ ghề đa tần dọc thân & mặt bờ đê (mịn dần trên dốc lối dắt bò để móng bò & bừa gỗ lăn êm!)
			var wob := (sin(u * 0.16 + v * 0.21) * 0.14 + cos(u * 0.41 - v * 0.33) * 0.09 + sin(u * 0.95 + v * 0.87) * 0.05) * (1.0 - 0.72 * ramp_k)
			var w := san_sang_the_gioi(u, v)
			var ht := cao_dat(w.x, w.y, 1.15)
			var y: float
			if mode > 1.5:
				# Luôn neo chân ngoài chìm êm dưới Terrain3D -> 0% gờ hở/bóng đen lơ lửng ở mọi góc bờ đê!
				y = ht - 0.28
			elif mode >= 0.95:
				y = ht - 0.03 + wob * 0.05
			elif mode > 0.1:
				var y_base := lerpf(ry, ht, mode * 0.72)
				var y_norm := y_base + wob * (0.85 if r == 2 or r == 3 else 0.45)
				var y_ramp := lerpf(0.08, maxf(ht, 0.74), smoothstep(0.0, 1.0, mode * 1.12)) + wob * 0.12
				y = lerpf(y_norm, y_ramp, ramp_k)
			else:
				y = ry + wob * 0.25
			row.append(Vector3(u, y, v))
		grid.append(row)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in n_rings - 1:
		for i in n_pts:
			var j := (i + 1) % n_pts
			var p00: Vector3 = grid[r][i]
			var p01: Vector3 = grid[r][j]
			var p10: Vector3 = grid[r + 1][i]
			var p11: Vector3 = grid[r + 1][j]
			st.add_vertex(p00); st.add_vertex(p10); st.add_vertex(p11)
			st.add_vertex(p00); st.add_vertex(p11); st.add_vertex(p01)
	st.generate_normals()
	st.index()
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/bo_dat_trong_mobile.gdshader" if _la_mobile else "res://shaders/bo_dat_trong.gdshader")
	mat.set_shader_parameter("tex_bun_ah", load(DIR_DH + "tex/0_bun_uot_albedo_height.png"))
	mat.set_shader_parameter("tex_bun_nr", load(DIR_DH + "tex/0_bun_uot_normal_rough.png"))
	mat.set_shader_parameter("tex_dat_ah", load(DIR_DH + "tex/1_dat_bo_albedo_height.png"))
	mat.set_shader_parameter("tex_dat_nr", load(DIR_DH + "tex/1_dat_bo_normal_rough.png"))
	mat.set_shader_parameter("tex_co_ah", load(DIR_DH + "tex/2_co_albedo_height.png"))
	mat.set_shader_parameter("tex_co_nr", load(DIR_DH + "tex/2_co_normal_rough.png"))
	mat.set_shader_parameter("nhieu", _nhieu)
	mesh.surface_set_material(0, mat)

	var mi := MeshInstance3D.new()
	mi.name = "BoDatTrong"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cha.add_child(mi)


# ------------------------------------------------------------------ 2. NÚI XA BẢY NÚI (31x40 km SRTM)

func _tao_dia_hinh_xa() -> void:
	var xa: Dictionary = _meta.xa
	var dw := int(xa.w)
	var dh := int(xa.h)
	var m_px := float(xa.m_px)
	var ox := float(xa.ox)
	var oz := float(xa.oz)

	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/dia_hinh_xa_mobile.gdshader" if _la_mobile else "res://shaders/dia_hinh_xa.gdshader")
	mat.set_shader_parameter("albedo_xa", load(DIR_DH + "xa_albedo.png"))
	mat.set_shader_parameter("normal_xa", load(DIR_DH + "xa_normal.png"))
	mat.set_shader_parameter("nhieu", _nhieu)
	mat.set_shader_parameter("goc_xa", Vector2(ox, oz))
	mat.set_shader_parameter("kich_thuoc_xa", Vector2(dw * m_px, dh * m_px))
	mat.set_shader_parameter("pixel_xa", Vector2(1.0 / dw, 1.0 / dh))

	# Ưu tiên nạp 16 mảnh đã nướng sẵn (cắt góc nhìn frustum culling -> tiết kiệm ~65% tam giác xa!)
	var luoi_dir := DIR_DH + "luoi_xa/"
	if ResourceLoader.exists(luoi_dir + "xa_0_0.res"):
		var goc := Node3D.new()
		goc.name = "DiaHinhXa"
		add_child(goc)
		for cy in 4:
			for cx in 4:
				var p := luoi_dir + "xa_%d_%d.res" % [cx, cy]
				if not ResourceLoader.exists(p):
					continue
				var mi := MeshInstance3D.new()
				mi.name = "Xa_%d_%d" % [cx, cy]
				mi.mesh = load(p)
				mi.material_override = mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.lod_bias = 0.24 if _la_mobile else 0.45
				goc.add_child(mi)
		return

	var half := float(_meta.gan.half)
	var f := FileAccess.open(DIR_DH + "xa_height.r32", FileAccess.READ)
	if not f:
		push_warning("Không mở được xa_height.r32")
		return
	var hbuf := f.get_buffer(dw * dh * 4).to_float32_array()

	var step := 6
	var gw := (dw - 1) / step + 1
	var gh := (dh - 1) / step + 1
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	pos.resize(gw * gh)
	nor.resize(gw * gh)
	for gy in gh:
		var py := mini(gy * step, dh - 1)
		var wz := oz + py * m_px
		var row_off := py * dw
		var g_off := gy * gw
		for gx in gw:
			var px := mini(gx * step, dw - 1)
			var wx := ox + px * m_px
			pos[g_off + gx] = Vector3(wx, hbuf[row_off + px], wz)
			nor[g_off + gx] = Vector3.UP

	var max_idx := (gw - 1) * (gh - 1) * 6
	var indices := PackedInt32Array()
	indices.resize(max_idx)
	var k := 0
	var skip_lim := half - 75.0
	for gy in gh - 1:
		var g_off := gy * gw
		for gx in gw - 1:
			var i0 := g_off + gx
			var p0 := pos[i0]
			var p3 := pos[i0 + gw + 1]
			if absf(p0.x) < skip_lim and absf(p0.z) < skip_lim and absf(p3.x) < skip_lim and absf(p3.z) < skip_lim:
				continue
			var i1 := i0 + 1
			var i2 := i0 + gw
			var i3 := i2 + 1
			indices[k] = i0; indices[k + 1] = i1; indices[k + 2] = i2
			indices[k + 3] = i1; indices[k + 4] = i3; indices[k + 5] = i2
			k += 6
	indices.resize(k)

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, mat)

	var mi := MeshInstance3D.new()
	mi.name = "DiaHinhXa"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ------------------------------------------------------------------ 3. NƯỚC RUỘNG, KÊNH & LÚA 3D

func _tao_nuoc_va_lua() -> void:
	var ct := cos(goc_san)
	var st_sin := sin(goc_san)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var lua_gan_tf: Array[Transform3D] = []
	var lua_gan_cu: Array[Color] = []
	var lua_xa_tf: Array[Transform3D] = []
	var lua_xa_cu: Array[Color] = []

	# Lọc danh sách gốc thốt nốt quanh sân để chừa khoảng trống đất/cỏ quanh gốc cây (không để thân thốt nốt đâm xuyên bụi lúa!)
	var goc_thot_not: Array[Vector2] = []
	for tn in _meta.thot_not:
		var tx := float(tn[0])
		var tz := float(tn[2])
		if absf(tx) < 220.0 and absf(tz) < 220.0:
			goc_thot_not.append(Vector2(tx, tz))

	# 1) Vành đai 11 ô ruộng lúa bậc màu Tà Pạ - Tri Tôn sát quanh sân đua (lúa non xanh cốm / đòng xanh ngọc / chín vàng mật ong)
	#    Định dạng: [u0, u1, v0, v1, do_chin, ngap_nuoc] trong hệ tọa độ cục bộ sân đua (tránh 100% sân, chùa, nhà xóm & ô ruộng OSM).
	var o_ruong_gan := [
		[-84.0, -61.0, 54.0, 82.0, 0.16, true],
		[-44.0, -6.0, 54.0, 84.0, 0.88, false],
		[-3.0, 32.0, 54.0, 74.0, 0.42, true],
		[35.0, 62.0, 54.0, 72.0, 0.12, true],
		[-42.0, 6.0, 87.0, 118.0, 0.74, false],
		[24.0, 68.0, 78.0, 114.0, 0.90, false],
		[90.0, 116.0, -24.0, 26.0, 0.86, false],
		[118.0, 140.0, -24.0, 5.0, 0.18, true],
		[-62.0, -37.0, -78.0, -52.5, 0.80, false],
		[-34.0, 28.0, -88.0, -52.5, 0.36, true],
		[-24.0, 32.0, -124.0, -91.0, 0.88, false],
	]
	var st_bo := SurfaceTool.new()
	st_bo.begin(Mesh.PRIMITIVE_TRIANGLES)
	var co_bo_ruong := false

	for cfg in o_ruong_gan:
		var u0: float = float(cfg[0])
		var u1: float = float(cfg[1])
		var v0: float = float(cfg[2])
		var v1: float = float(cfg[3])
		var chin_o: float = float(cfg[4])
		var ngap: bool = bool(cfg[5])

		# Mặt nước nông phản chiếu trời cho các ô lúa non / đang trổ đòng (chỉ vẽ khi cả 4 góc thật sự phẳng <= 0.22 m -> 0% tấm nước cắt dốc!)
		if ngap:
			var nx := 4
			var ny := 4
			for iy in ny:
				var va := lerpf(v0 + 0.9, v1 - 0.9, float(iy) / float(ny))
				var vb := lerpf(v0 + 0.9, v1 - 0.9, float(iy + 1) / float(ny))
				for ix in nx:
					var ua := lerpf(u0 + 0.9, u1 - 0.9, float(ix) / float(nx))
					var ub := lerpf(u0 + 0.9, u1 - 0.9, float(ix + 1) / float(nx))
					var w00 := san_sang_the_gioi(ua, va)
					var w10 := san_sang_the_gioi(ub, va)
					var w11 := san_sang_the_gioi(ub, vb)
					var w01 := san_sang_the_gioi(ua, vb)
					var h00 := cao_dat(w00.x, w00.y, 0.5)
					var h10 := cao_dat(w10.x, w10.y, 0.5)
					var h11 := cao_dat(w11.x, w11.y, 0.5)
					var h01 := cao_dat(w01.x, w01.y, 0.5)
					var h_min_q := minf(minf(h00, h10), minf(h11, h01))
					var h_max_q := maxf(maxf(h00, h10), maxf(h11, h01))
					if h_max_q - h_min_q <= 0.22 and h_max_q <= 1.25:
						var wy_c := h_min_q + 0.04
						_them_quad_len(st,
							Vector3(w00.x, wy_c, w00.y),
							Vector3(w10.x, wy_c, w10.y),
							Vector3(w11.x, wy_c, w11.y),
							Vector3(w01.x, wy_c, w01.y))

		# Đắp bờ thửa đất phủ cỏ xanh mảnh ôm khít địa hình quanh ô ruộng (gộp toàn bộ 11 ô vào 1 MeshInstance3D duy nhất!)
		var canh := [
			[Vector2(u0, v0), Vector2(u1, v0)],
			[Vector2(u1, v0), Vector2(u1, v1)],
			[Vector2(u1, v1), Vector2(u0, v1)],
			[Vector2(u0, v1), Vector2(u0, v0)],
		]
		for e in canh:
			if _them_doan_bo_ruong(st_bo, e[0] as Vector2, e[1] as Vector2):
				co_bo_ruong = true

		# Cấy lúa dày phủ kín thảm liền mạch (trên Mobile giãn bước + tăng bề ngang khóm 1.24x -> giữ nguyên mật độ thảm lúa, giảm 60% tam giác!)
		var buoc_u := 1.84 if _la_mobile else 1.26
		var buoc_v := 1.92 if _la_mobile else 1.32
		var u := u0 + 1.05
		while u < u1 - 0.95:
			var v := v0 + 1.05
			while v < v1 - 0.95:
				var tu := u + _rng.randf_range(-0.36, 0.36)
				var tv := v + _rng.randf_range(-0.36, 0.36)
				if not _trong_nen_nha(tu, tv) and not (absf(tu) < 81.0 and absf(tv) < 42.0):
					var wp := san_sang_the_gioi(tu, tv)
					var gan_cay := false
					for tp in goc_thot_not:
						if wp.distance_squared_to(tp) < 6.76: # chừa bán kính 2.6 m quanh gốc thốt nốt
							gan_cay = true
							break
					if not gan_cay:
						var y_dat := cao_dat(wp.x, wp.y, 0.55)
						if y_dat <= 2.8:
							var y_goc := y_dat - 0.06
							var edge_d := minf(minf(tu - u0, u1 - tu), minf(tv - v0, v1 - tv))
							var edge_k := clampf(0.76 + 0.24 * clampf(edge_d / 2.2, 0.0, 1.0), 0.76, 1.0)
							var sc_base := lerpf(0.92, 1.16, chin_o) * edge_k
							var sc_xz := sc_base * _rng.randf_range(0.96, 1.22) * (1.24 if _la_mobile else 1.0)
							var sc_y := sc_base * _rng.randf_range(0.84, 1.12)
							var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc_xz, sc_y, sc_xz))
							lua_gan_tf.append(Transform3D(b, Vector3(wp.x, y_goc, wp.y)))
							var chin := clampf(chin_o + _rng.randf_range(-0.08, 0.08), 0.0, 1.0)
							lua_gan_cu.append(Color(chin, _rng.randf(), _rng.randf(), 1.0))
				v += buoc_v
			u += buoc_u

	# 2) Các ô ruộng thật OSM/SRTM xung quanh (124..375 m) bám đúng cao độ Terrain3D + chia 2 tầng LOD
	var ds_ruong: Array = _meta.o_ruong.duplicate()
	ds_ruong.sort_custom(func(a, b): return (float(a[0]) * float(a[0]) + float(a[1]) * float(a[1])) < (float(b[0]) * float(b[0]) + float(b[1]) * float(b[1])))

	for pl in ds_ruong:
		var cx := float(pl[0])
		var cz := float(pl[1])
		var hu := float(pl[2])
		var hv := float(pl[3])
		var wy := float(pl[4])
		var state := int(pl[5])
		var hv_seed := float(pl[6])

		var du := Vector3(ct * hu, 0.0, st_sin * hu)
		var dv := Vector3(-st_sin * hv, 0.0, ct * hv)
		var c := Vector3(cx, wy, cz)
		_them_quad_len(st, c - du - dv, c + du - dv, c + du + dv, c - du + dv)

		var kc := Vector2(cx, cz).length()
		var max_lua_gan := 4200 if _la_mobile else 12500
		var max_lua_xa := 1600 if _la_mobile else 6800
		var kc_max_lua := 265.0 if _la_mobile else 375.0
		if state <= 1 and kc < kc_max_lua:
			var la_gan := kc < (140.0 if _la_mobile else 175.0)
			if (la_gan and lua_gan_tf.size() >= max_lua_gan) or ((not la_gan) and lua_xa_tf.size() >= max_lua_xa):
				continue
			var buoc := (2.55 if la_gan else 4.50) if _la_mobile else (1.75 if la_gan else 3.10)
			var u := -hu + 0.9
			while u < hu - 0.9:
				var v := -hv + 0.9
				while v < hv - 0.9:
					if (la_gan and lua_gan_tf.size() >= max_lua_gan) or ((not la_gan) and lua_xa_tf.size() >= max_lua_xa):
						break
					var jx := _rng.randf_range(-0.55, 0.55)
					var jz := _rng.randf_range(-0.55, 0.55)
					var px := cx + ct * (u + jx) - st_sin * (v + jz)
					var pz := cz + st_sin * (u + jx) + ct * (v + jz)
					var uv_s := the_gioi_sang_san(px, pz)
					if not _trong_nen_nha(uv_s.x, uv_s.y) and not (absf(uv_s.x) < 81.0 and absf(uv_s.y) < 42.0):
						var y_dat := cao_dat(px, pz, wy)
						if y_dat <= 3.5:
							var y_goc := y_dat - 0.05
							var p := Vector3(px, y_goc, pz)
							var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.95, 1.36))
							var chin := clampf((hv_seed - 0.35) * 1.6 + _rng.randf_range(-0.12, 0.12), 0.0, 1.0)
							var cu := Color(chin, _rng.randf(), _rng.randf(), 1.0)
							if la_gan:
								lua_gan_tf.append(Transform3D(b, p))
								lua_gan_cu.append(cu)
							else:
								lua_xa_tf.append(Transform3D(b, p))
								lua_xa_cu.append(cu)
					v += buoc
				u += buoc

	for kn in _meta.kenh:
		var hw := float(kn.w) * 0.5
		var pts: Array = kn.p
		for i in pts.size() - 1:
			var a := Vector3(pts[i][0], pts[i][2], pts[i][1])
			var b := Vector3(pts[i + 1][0], pts[i + 1][2], pts[i + 1][1])
			var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
			if d.length_squared() < 0.1:
				continue
			var perp := Vector3(-d.z, 0.0, d.x).normalized() * hw
			_them_quad_len(st, a - perp, a + perp, b + perp, b - perp)

	for ao in _meta.ao:
		var ay := float(ao.y)
		var pts: Array = ao.p
		if pts.size() >= 3:
			var p0 := Vector3(pts[0][0], ay, pts[0][1])
			for i in range(1, pts.size() - 1):
				var p1 := Vector3(pts[i][0], ay, pts[i][1])
				var p2 := Vector3(pts[i + 1][0], ay, pts[i + 1][1])
				st.set_normal(Vector3.UP)
				if (p1 - p0).cross(p2 - p0).y > 0.0:
					st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p1)
				else:
					st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(p2)

	var mat_nuoc := ShaderMaterial.new()
	mat_nuoc.shader = load("res://shaders/nuoc_ruong.gdshader")
	mat_nuoc.set_shader_parameter("nhieu", _nhieu)
	mat_nuoc.set_shader_parameter("nhieu_n", _nhieu_n)
	st.set_material(mat_nuoc)
	var mi := MeshInstance3D.new()
	mi.name = "MatNuocRuong"
	st.index()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	if co_bo_ruong:
		st_bo.generate_normals()
		var mat_bo := StandardMaterial3D.new()
		mat_bo.albedo_texture = load(DIR_DH + "tex/2_co_albedo_height.png")
		mat_bo.vertex_color_use_as_albedo = true
		mat_bo.roughness = 0.90
		if _la_mobile:
			mat_bo.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mat_bo.uv1_triplanar = true
		mat_bo.uv1_world_triplanar = true
		mat_bo.uv1_scale = Vector3(0.36, 0.36, 0.36)
		st_bo.index()
		var m_bo := st_bo.commit()
		m_bo.surface_set_material(0, mat_bo)
		var mi_bo := MeshInstance3D.new()
		mi_bo.name = "BoThuaRuongLua"
		mi_bo.mesh = m_bo
		mi_bo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi_bo.visibility_range_end = 260.0
		mi_bo.visibility_range_end_margin = 30.0
		add_child(mi_bo)

	var m_lua := _tao_mesh_the_lua()
	if not lua_gan_tf.is_empty():
		_tao_multimesh_4_goc(self, "Lua3D_Gan", m_lua, lua_gan_tf, false, lua_gan_cu, 1.0, 165.0 if _la_mobile else 215.0, 20.0 if _la_mobile else 25.0)
	if not lua_xa_tf.is_empty():
		var m_lua_xa := _tao_mesh_the_lua(true)
		_tao_multimesh_4_goc(self, "Lua3D_Xa", m_lua_xa, lua_xa_tf, false, lua_xa_cu, 1.0, 240.0 if _la_mobile else 385.0, 26.0 if _la_mobile else 40.0)

	# 3) Cụm gốc rạ cắt thấp ven mép sân đua (ruộng gặt xong đổ nước cày bừa làm sân đua chuẩn Tri Tôn - An Giang!)
	_tao_goc_ra_ven_san(m_lua)


func _them_doan_bo_ruong(st: SurfaceTool, a_uv: Vector2, b_uv: Vector2) -> bool:
	var dist := a_uv.distance_to(b_uv)
	if dist < 1.0:
		return false
	var segs := maxi(2, int(ceilf(dist / 3.8)))
	var dir_uv := (b_uv - a_uv).normalized()
	var n_uv := Vector2(-dir_uv.y, dir_uv.x)
	var rows: Array = []
	var col_chan := Color(0.42, 0.39, 0.31)
	var col_mat := Color(0.48, 0.66, 0.28)
	var offsets := [-0.76, -0.26, 0.26, 0.76]
	for i in segs + 1:
		var t := float(i) / float(segs)
		var p_uv := a_uv.lerp(b_uv, t)
		var wob_lat := sin(p_uv.x * 0.24 + p_uv.y * 0.19) * 0.18
		p_uv += n_uv * wob_lat
		var wc := san_sang_the_gioi(p_uv.x, p_uv.y)
		var yc := cao_dat(wc.x, wc.y, 0.55)
		var y_top := yc + 0.19 + sin(p_uv.x * 0.37 - p_uv.y * 0.29) * 0.04
		var row: Array[Vector3] = []
		for k in 4:
			var q_uv := p_uv + n_uv * float(offsets[k])
			var wq := san_sang_the_gioi(q_uv.x, q_uv.y)
			var yq := cao_dat(wq.x, wq.y, yc)
			var yv := y_top if (k == 1 or k == 2) else (yq - 0.36)
			row.append(Vector3(wq.x, yv, wq.y))
		rows.append(row)
	var added := false
	for i in segs:
		var mid_uv := a_uv.lerp(b_uv, (float(i) + 0.5) / float(segs))
		if _trong_nen_nha(mid_uv.x, mid_uv.y) or (absf(mid_uv.x) < 81.0 and absf(mid_uv.y) < 42.0):
			continue
		var r0: Array = rows[i]
		var r1: Array = rows[i + 1]
		for k in 3:
			var c0 := col_chan if k == 0 else col_mat
			var c1 := col_chan if k == 2 else col_mat
			var p00: Vector3 = r0[k]
			var p01: Vector3 = r0[k + 1]
			var p10: Vector3 = r1[k]
			var p11: Vector3 = r1[k + 1]
			st.set_color(c0); st.add_vertex(p00)
			st.set_color(c1); st.add_vertex(p01)
			st.set_color(c1); st.add_vertex(p11)
			st.set_color(c0); st.add_vertex(p00)
			st.set_color(c1); st.add_vertex(p11)
			st.set_color(c0); st.add_vertex(p10)
		added = true
	return added


func _tao_goc_ra_ven_san(m_lua: ArrayMesh) -> void:
	var cha := san_dua if san_dua else self
	var tf_ra: Array[Transform3D] = []
	var cu_ra: Array[Color] = []
	var co_lay_bun := san_dua != null and san_dua.has_method("lay_mat_bun")

	# Dải gốc rạ cắt thấp bám sát chân bùn ẩm ven bờ Bắc & Nam (chỉ mọc trên bùn nổi khỏi mặt nước: mb.y <= -0.008!)
	for side in [-1.0, 1.0]:
		var u := -70.0
		while u <= 70.0:
			if _rng.randf() < 0.78:
				var tu := u + _rng.randf_range(-0.45, 0.45)
				var tv: float = side * _rng.randf_range(26.8, 27.8)
				var yb := 0.0
				var ok := true
				if co_lay_bun:
					var mb: Vector4 = san_dua.call("lay_mat_bun", Vector2(tu, tv))
					yb = clampf(mb.x, -0.04, 0.18)
					ok = mb.y <= -0.008
				if ok:
					var sc_xz := _rng.randf_range(0.36, 0.56)
					var sc_y := _rng.randf_range(0.22, 0.34)
					var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc_xz, sc_y, sc_xz))
					tf_ra.append(Transform3D(b, Vector3(tu, yb - 0.05, tv)))
					cu_ra.append(Color(0.92, _rng.randf(), _rng.randf(), 0.0))
			u += 1.55

	# Dải gốc rạ sát chân bờ Đông & bờ Tây (chỉ mọc trên gờ bùn khô/ẩm nhô khỏi nước -> 0 cụm rạ trôi trên mặt nước!)
	for side in [-1.0, 1.0]:
		var v := -25.2
		while v <= 25.2:
			if _rng.randf() < 0.80:
				var tu: float = side * _rng.randf_range(70.4, 72.1)
				var tv := v + _rng.randf_range(-0.45, 0.45)
				var yb := 0.0
				var ok := true
				if co_lay_bun:
					var mb: Vector4 = san_dua.call("lay_mat_bun", Vector2(tu, tv))
					yb = clampf(mb.x, -0.04, 0.18)
					ok = mb.y <= -0.008
				if ok:
					var sc_xz := _rng.randf_range(0.36, 0.54)
					var sc_y := _rng.randf_range(0.20, 0.32)
					var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc_xz, sc_y, sc_xz))
					tf_ra.append(Transform3D(b, Vector3(tu, yb - 0.05, tv)))
					cu_ra.append(Color(0.92, _rng.randf(), _rng.randf(), 0.0))
			v += 1.55

	# Cụm gốc rạ chỉ mọc trên các gò bùn nhô cao nổi hẳn khỏi mặt nước ở lõi oval trung tâm (mb.y <= -0.012!)
	for _k in 32:
		var cu0 := _rng.randf_range(-30.0, 30.0)
		var cv0 := _rng.randf_range(-5.8, 5.8)
		for _j in _rng.randi_range(2, 3):
			var tu := cu0 + _rng.randf_range(-1.1, 1.1)
			var tv := cv0 + _rng.randf_range(-0.9, 0.9)
			var yb := 0.0
			var ok := true
			if co_lay_bun:
				var mb: Vector4 = san_dua.call("lay_mat_bun", Vector2(tu, tv))
				yb = clampf(mb.x, -0.03, 0.16)
				ok = mb.y <= -0.012
			if ok:
				var sc_xz := _rng.randf_range(0.32, 0.50)
				var sc_y := _rng.randf_range(0.18, 0.30)
				var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc_xz, sc_y, sc_xz))
				tf_ra.append(Transform3D(b, Vector3(tu, yb - 0.05, tv)))
				cu_ra.append(Color(0.94, _rng.randf(), _rng.randf(), 0.0))

	if not tf_ra.is_empty():
		_tao_multimesh_4_goc(cha, "GocRaVenRuong", m_lua, tf_ra, false, cu_ra, 0.48, 125.0, 15.0)


func _them_quad_len(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.set_normal(Vector3.UP)
	if (b - a).cross(c - a).y > 0.0:
		st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
		st.add_vertex(a); st.add_vertex(d); st.add_vertex(c)
	else:
		st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
		st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)


func _tao_mesh_the_lua(tam_xa := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 2.58
	var h := 0.98
	for k in 3:
		var ang := k * PI / 3.0
		var dx := cos(ang) * w * 0.5
		var dz := sin(ang) * w * 0.5
		var n := Vector3(-sin(ang), 0.35, cos(ang)).normalized()
		var p0 := Vector3(-dx, 0.0, -dz)
		var p1 := Vector3(dx, 0.0, dz)
		var p2 := Vector3(dx, h, dz)
		var p3 := Vector3(-dx, h, -dz)
		for v in [[p0, Vector2(0, 1)], [p1, Vector2(1, 1)], [p2, Vector2(1, 0)],
				[p0, Vector2(0, 1)], [p2, Vector2(1, 0)], [p3, Vector2(0, 0)]]:
			st.set_normal(n)
			st.set_uv(v[1])
			st.add_vertex(v[0])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/the_lua_xa.gdshader" if tam_xa else "res://shaders/the_lua.gdshader")
	mat.set_shader_parameter("tex_lua", load(DIR_CAY + "thu_tuc/the_lua.png"))
	mat.set_shader_parameter("tex_lua_nor", load(DIR_CAY + "thu_tuc/the_lua_nor.png"))
	st.set_material(mat)
	st.index()
	return st.commit()


# ------------------------------------------------------------------ 4. THỐT NỐT BẢY NÚI (2 TẦNG LOD SIÊU NHẸ)

## Mesh thốt nốt tầm xa uốn cong tự nhiên & phình gốc cổ thụ (5 đốt thân cong chữ S + 10 tàu lá quạt to 3 tầng).
func _tao_mesh_thot_not_xa() -> ArrayMesh:
	var im := ImporterMesh.new()
	var st0 := SurfaceTool.new()
	st0.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 5
	var rings := 5
	for i in rings + 1:
		var t := float(i) / rings
		var y := t * 15.0 - 0.45 * (1.0 - t)
		var flare := pow(maxf(0.0, 1.0 - t * 3.2), 2.0) * 0.28
		var r := lerpf(0.50, 0.24, t) + flare + (0.09 if i == rings else 0.0)
		var bend_x := 1.48 * t * t - 0.34 * sin(t * PI)
		var bend_z := 0.42 * sin(t * PI * 1.15)
		for j in seg + 1:
			var a := TAU * float(j) / seg
			var d := Vector3(cos(a), 0.0, sin(a))
			var burl := 1.0 + 0.12 * sin(t * 9.0 + a * 2.0)
			st0.set_normal(d)
			st0.set_uv(Vector2(float(j) / seg, y * 0.42))
			st0.add_vertex(Vector3(bend_x + d.x * r * burl, y, bend_z + d.z * r * burl))
	for i in rings:
		for j in seg:
			var a := i * (seg + 1) + j
			var b := a + seg + 1
			st0.add_index(a); st0.add_index(b); st0.add_index(a + 1)
			st0.add_index(a + 1); st0.add_index(b); st0.add_index(b + 1)
	var mat0 := StandardMaterial3D.new()
	mat0.albedo_color = Color(0.56, 0.50, 0.42)
	mat0.albedo_texture = load(DIR_CAY + "thu_tuc/vo_thot_not.png")
	mat0.roughness = 0.97
	st0.index()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st0.commit_to_arrays(), [], {}, mat0)

	# Surface 1: 10 thẻ lá quạt 3 tầng bản rộng gắn đúng đỉnh thân cong (1.48, 15.0, 0.0)
	var st1 := SurfaceTool.new()
	st1.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(1.48, 15.0, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for k in 10:
		var kho := k >= 7
		var dinh := k < 3
		var az := float(k) * 2.39996 + rng.randf_range(-0.14, 0.14)
		var el: float
		if dinh:
			el = deg_to_rad(rng.randf_range(34.0, 72.0))
		elif kho:
			el = deg_to_rad(rng.randf_range(-68.0, -28.0))
		else:
			el = deg_to_rad(rng.randf_range(-8.0, 30.0))
		var d := Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az)).normalized()
		var side := d.cross(Vector3.UP)
		if side.length_squared() < 0.01:
			side = Vector3.RIGHT
		side = side.normalized()
		var up := side.cross(d).normalized().lerp(Vector3.UP, 0.45).normalized()
		var w := 2.20 if dinh else (2.48 if not kho else 1.75)
		var l := 2.65 if dinh else (3.05 if not kho else 2.25)
		var base := top + d * 0.15 + Vector3(0.0, 0.15 if dinh else (-0.28 if kho else 0.0), 0.0)
		var tip := base + d * l - Vector3(0, 0.34 * l * (1.30 if kho else (0.45 if dinh else 0.72)), 0)
		var u0 := 0.5 if kho else 0.0
		var u1 := 1.0 if kho else 0.5
		var p0 := base - side * (w * 0.55)
		var p1 := base + side * (w * 0.55)
		var p2 := tip + side * (w * 1.04)
		var p3 := tip - side * (w * 1.04)
		for v in [[p0, Vector2(u0, 1.0)], [p1, Vector2(u1, 1.0)], [p2, Vector2(u1, 0.0)],
				[p0, Vector2(u0, 1.0)], [p2, Vector2(u1, 0.0)], [p3, Vector2(u0, 0.0)]]:
			st1.set_normal(up)
			st1.set_uv(v[1])
			st1.add_vertex(v[0])
	var mat1 := StandardMaterial3D.new()
	mat1.albedo_color = Color(0.80, 0.84, 0.65)
	mat1.albedo_texture = load(DIR_CAY + "thu_tuc/la_thot_not.png")
	mat1.normal_enabled = true
	mat1.normal_texture = load(DIR_CAY + "thu_tuc/la_thot_not_nor.png")
	mat1.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat1.alpha_scissor_threshold = 0.40
	mat1.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat1.roughness = 0.74
	if _la_mobile:
		mat1.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat1.backlight_enabled = true
	mat1.backlight = Color(0.22, 0.27, 0.09)
	st1.index()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st1.commit_to_arrays(), [], {}, mat1)
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()


## Phụ kiện thốt nốt đặc trưng Tri Tôn - An Giang (~260 tri): ĐỌC TRỰC TIẾP TRỤC CONG THỰC (center(y), rad(y)) TỪ CHÍNH MESH THỐT NỐT
## -> thang tre leo lấy nước, 15 bậc thang, váy bẹ khô & buồng trái TỰ ĐỘNG ÔM SÁT 100% THÂN CONG CỦA CẢ 3 BIẾN THỂ thot_not_0/1/2!
func _tao_mesh_phu_kien_thot_not(palm_mesh: ArrayMesh, h_mesh: float, mat_pk: ShaderMaterial) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var TRE_CU := Color(0.56, 0.46, 0.26, 0.0)
	var BE_KHO := Color(0.28, 0.20, 0.12, 0.0)
	var TRAI_TN := Color(0.14, 0.09, 0.08, 0.0)

	# Trích xuất tâm trục cong & bán kính thực tế của thân thốt nốt theo 12 lát chiều cao
	const N_SLICE := 12
	var sum_xz: Array[Vector2] = []
	var cnt_sl: Array[int] = []
	var max_r: Array[float] = []
	for _s in N_SLICE:
		sum_xz.append(Vector2.ZERO)
		cnt_sl.append(0)
		max_r.append(0.28)
	var arr0 := palm_mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr0[Mesh.ARRAY_VERTEX]
	for v in verts:
		var idx := clampi(int(floorf((v.y / maxf(h_mesh, 1.0)) * float(N_SLICE))), 0, N_SLICE - 1)
		sum_xz[idx] += Vector2(v.x, v.z)
		cnt_sl[idx] += 1
	var centers: Array[Vector2] = []
	for s in N_SLICE:
		if cnt_sl[s] > 0:
			centers.append(sum_xz[s] / float(cnt_sl[s]))
		else:
			centers.append(centers[s - 1] if s > 0 else Vector2.ZERO)
	for v in verts:
		var idx := clampi(int(floorf((v.y / maxf(h_mesh, 1.0)) * float(N_SLICE))), 0, N_SLICE - 1)
		var d_r := Vector2(v.x, v.z).distance_to(centers[idx])
		if d_r > max_r[idx]:
			max_r[idx] = d_r

	var sample_c := func(t_norm: float) -> Vector3:
		var f := clampf(t_norm, 0.0, 0.999) * float(N_SLICE - 1)
		var i0 := int(floorf(f))
		var i1 := mini(i0 + 1, N_SLICE - 1)
		var fr := f - float(i0)
		var c := centers[i0].lerp(centers[i1], fr)
		var r := lerpf(max_r[i0], max_r[i1], fr)
		return Vector3(c.x, c.y, r)

	# 1) Thang tre 1 thân truyền thống Tri Tôn buộc ôm sát mặt +X dọc theo đúng đường cong thực của thân!
	var segs_th := 11
	var c_prev: Vector3 = sample_c.call(0.0)
	var prev_p := Vector3(c_prev.x + c_prev.z * 1.48 + 0.04, -0.35, c_prev.y)
	for i in range(1, segs_th + 1):
		var t := float(i) / float(segs_th) * 0.90
		var ci: Vector3 = sample_c.call(t)
		var flare_extra := lerpf(1.46, 1.08, clampf(t * 5.0, 0.0, 1.0))
		var cur_p := Vector3(ci.x + ci.z * flare_extra + 0.05, t * h_mesh, ci.y)
		st.set_color(TRE_CU)
		_them_doan_canh(st, prev_p, cur_p, 0.044, 0.036, 4)
		prev_p = cur_p
	for b in 15:
		var t := 0.06 + float(b) / 15.0 * 0.80
		var ci: Vector3 = sample_c.call(t)
		var flare_extra := lerpf(1.46, 1.08, clampf(t * 5.0, 0.0, 1.0))
		var px := ci.x + ci.z * flare_extra + 0.05
		var py := t * h_mesh
		var pz := ci.y
		var sgn := 1.0 if (b % 2 == 0) else -1.0
		st.set_color(TRE_CU)
		_them_doan_canh(st, Vector3(px - 0.02, py, pz - 0.05 * sgn), Vector3(px + 0.04, py + 0.03, pz + 0.25 * sgn), 0.026, 0.020, 4)

	# 2) Váy bẹ lá khô rủ quanh ĐÚNG cổ tán (t=0.92) của thân cong
	var c_top: Vector3 = sample_c.call(0.92)
	var y_co := h_mesh * 0.92
	for k in 8:
		var ang := TAU * float(k) / 8.0 + 0.22 * float(k % 2)
		var rd := Vector3(cos(ang), 0.0, sin(ang))
		var p_in := Vector3(c_top.x + rd.x * 0.16, y_co + 0.12, c_top.y + rd.z * 0.16)
		var p_out := Vector3(c_top.x + rd.x * 0.56, y_co - 0.65 - 0.18 * float(k % 3), c_top.y + rd.z * 0.56)
		st.set_color(BE_KHO)
		_them_doan_canh(st, p_in, p_out, 0.078, 0.028, 4)

	# 3) 3 buồng trái thốt nốt tím nâu treo sát dưới ĐÚNG cổ tán thân cong
	for c in 3:
		var ang := 0.95 + TAU * float(c) / 3.0
		var rd := Vector3(cos(ang), 0.0, sin(ang))
		var p_cuong := Vector3(c_top.x + rd.x * 0.20, y_co + 0.06, c_top.y + rd.z * 0.20)
		var p_buong := Vector3(c_top.x + rd.x * 0.44, y_co - 0.48, c_top.y + rd.z * 0.44)
		st.set_color(BE_KHO)
		_them_doan_canh(st, p_cuong, p_buong, 0.030, 0.024, 4)
		st.set_color(TRAI_TN)
		for f in 2:
			var fp := p_buong + Vector3(rd.x * 0.08 * float(f), -0.14 * float(f), rd.z * 0.08 * float(f))
			_them_doan_canh(st, fp + Vector3(0.0, 0.16, 0.0), fp - Vector3(0.0, 0.16, 0.0), 0.14, 0.13, 5)

	st.generate_tangents()
	st.set_material(mat_pk)
	st.index()
	return st.commit()


func _tao_thot_not() -> void:
	var mat_than := NapMesh.shader_mat("res://thu_tuc/shaders/vo_cay_tinh.gdshader", {
		"vong_thot_not": 1.0,
		"la_phu_kien": 0.0,
		"tex_vo_alb": load("res://thu_tuc/pbr/bark_brown_02/diff.jpg"),
		"tex_vo_nor": load("res://thu_tuc/pbr/bark_brown_02/nor.jpg"),
		"tex_vo_rgh": load("res://thu_tuc/pbr/bark_brown_02/rough.jpg"),
		"tex_nhieu": load("res://thu_tuc/pbr/nhieu_bake.png"),
	})
	var mat_pk := NapMesh.shader_mat("res://thu_tuc/shaders/vo_cay_tinh.gdshader", {
		"vong_thot_not": 1.0,
		"la_phu_kien": 1.0,
		"tex_vo_alb": load("res://thu_tuc/pbr/bark_brown_02/diff.jpg"),
		"tex_vo_nor": load("res://thu_tuc/pbr/bark_brown_02/nor.jpg"),
		"tex_vo_rgh": load("res://thu_tuc/pbr/bark_brown_02/rough.jpg"),
		"tex_nhieu": load("res://thu_tuc/pbr/nhieu_bake.png"),
	})
	var mat_la := NapMesh.shader_mat("res://thu_tuc/shaders/la_cay.gdshader", {"cat_thuy": 1.0, "gio": 1.0})
	var meshes: Array[ArrayMesh] = []
	var meshes_pk: Array[ArrayMesh] = []
	var heights: Array[float] = []
	for i in 3:
		var m_tn := NapMesh.tao("thot_not_%d" % i, [mat_than, mat_la], true)
		var h_tn := float(NapMesh.doc("thot_not_%d" % i).height)
		meshes.append(m_tn)
		heights.append(h_tn)
		meshes_pk.append(_tao_mesh_phu_kien_thot_not(m_tn, h_tn, mat_pk))
	var mesh_xa := _tao_mesh_thot_not_xa()
	var tf_pk: Array = [[], [], []]
	var gan: Array = [[], [], []]
	var xa: Array[Transform3D] = []

	for t in _meta.thot_not:
		var x := float(t[0])
		var y := float(t[1])
		var z := float(t[2])
		var cao := float(t[3])
		var seed_i := int(t[4])
		var uv_s := the_gioi_sang_san(x, z)
		if absf(uv_s.x) < 84.0 and absf(uv_s.y) < 42.0:
			continue
		var kc := Vector2(x, z).length()
		if kc < 650.0:
			y = cao_dat(x, z, y)
		var b := Basis(Vector3.UP, float(seed_i % 360) * PI / 180.0)
		b = b.rotated(Vector3(cos(seed_i), 0.0, sin(seed_i)).normalized(), 0.025 + (float(seed_i % 100) / 100.0) * 0.095)
		if kc < 96.0:
			var v_idx := seed_i % 3
			var sc := cao / heights[v_idx]
			var thick := 1.12 + float(seed_i % 25) * 0.010
			gan[v_idx].append(Transform3D(b.scaled(Vector3(sc * thick, sc, sc * thick)), Vector3(x, y - 0.62, z)))
		elif kc < 1460.0:
			var sc_xa := cao / 15.0
			var thick_xa := 1.08 + float(seed_i % 20) * 0.010
			xa.append(Transform3D(b.scaled(Vector3(sc_xa * thick_xa, sc_xa, sc_xa * thick_xa)), Vector3(x, y - 0.50, z)))

	# Hàng thốt nốt đặc trưng quanh sân đua (đón nắng chiều & sáng tạo god-rays xuyên tán!)
	var hero_uv := [
		Vector2(-74, -44), Vector2(-58, -47), Vector2(-43, -45), Vector2(-28, -48),
		Vector2(-14, -49), Vector2(18, -48), Vector2(34, -46), Vector2(50, -45),
		Vector2(66, -47), Vector2(82, -44),
		# Cụm đầu Tây đón nắng chiều 17h tạo tia sáng dài xiên qua ruộng bùn
		Vector2(-89, -26), Vector2(-94, -14), Vector2(-87, -4), Vector2(-95, 8),
		Vector2(-90, 20), Vector2(-86, 32), Vector2(-104, -9), Vector2(-106, 13),
		# Cụm đầu Đông đón nắng sáng 6h50
		Vector2(88, -25), Vector2(93, -11), Vector2(89, 3), Vector2(94, 17),
		Vector2(87, 29), Vector2(105, -6),
		# Vài cây rải rác bờ Nam
		Vector2(-52, 46), Vector2(-24, 48), Vector2(28, 47), Vector2(58, 45),
	]
	for idx in hero_uv.size():
		var hv: Vector2 = hero_uv[idx]
		var w := san_sang_the_gioi(hv.x + _rng.randf_range(-2.0, 2.0), hv.y + _rng.randf_range(-1.8, 1.8))
		var yc_t := cao_dat(w.x, w.y, 0.7)
		var y_min_t := minf(yc_t, minf(minf(cao_dat(w.x - 0.65, w.y, yc_t), cao_dat(w.x + 0.65, w.y, yc_t)), minf(cao_dat(w.x, w.y - 0.65, yc_t), cao_dat(w.x, w.y + 0.65, yc_t))))
		var v_idx := idx % 3
		var cao := _rng.randf_range(13.2, 21.2)
		var sc := cao / heights[v_idx]
		var thick := _rng.randf_range(1.12, 1.38)
		var is_twin := idx in [1, 6, 11, 16, 21, 26]
		var sep_ang := _rng.randf() * TAU
		var sep_dir := Vector2(cos(sep_ang), sin(sep_ang))
		var tilt_ax := Vector3(-sep_dir.y, 0.0, sep_dir.x).normalized()
		var b := Basis(Vector3.UP, _rng.randf() * TAU)
		if is_twin:
			# Quy tắc bàn tay phải: Basis(tilt_ax, +a) * UP nghiêng theo tilt_ax x UP = -sep_dir (hướng RA NGOÀI khỏi cây 2!)
			b = Basis(tilt_ax, _rng.randf_range(0.07, 0.11)) * b
		else:
			b = b.rotated(Vector3(_rng.randf_range(-1, 1), 0.0, _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(0.025, 0.105))
		var tf_h := Transform3D(b.scaled(Vector3(sc * thick, sc, sc * thick)), Vector3(w.x, y_min_t - 0.55, w.y))
		gan[v_idx].append(tf_h)
		# Gắn thang tre + váy bẹ khô + buồng trái ĐÚNG BIẾN THỂ v_idx & CÙNG Transform3D -> ôm sát thân cong 100%!
		if idx % 2 == 0:
			tf_pk[v_idx].append(tf_h)
		# Cụm thốt nốt đôi mọc chụm dáng chữ V xòe rộng (cây 2 đặt cách 1.6..2.2 m theo +sep_dir & xoay góc âm -> nghiêng RA NGOÀI theo +sep_dir!)
		if is_twin:
			var sep_d := _rng.randf_range(1.6, 2.2)
			var w2 := Vector2(w.x + sep_dir.x * sep_d, w.y + sep_dir.y * sep_d)
			var y2 := cao_dat(w2.x, w2.y, y_min_t)
			var v2 := (idx + 1) % 3
			var cao2 := _rng.randf_range(11.8, 16.5)
			var sc2 := cao2 / heights[v2]
			var th2 := _rng.randf_range(1.06, 1.26)
			var b2 := Basis(tilt_ax, -_rng.randf_range(0.13, 0.19)) * Basis(Vector3.UP, _rng.randf() * TAU)
			gan[v2].append(Transform3D(b2.scaled(Vector3(sc2 * th2, sc2, sc2 * th2)), Vector3(w2.x, y2 - 0.60, w2.y)))

	for i in 3:
		if not gan[i].is_empty():
			var ds_g: Array[Transform3D] = []
			ds_g.assign(gan[i])
			# Trên Mobile: tắt đổ bóng động cho tán lá thốt nốt alpha-cutout (giữ 100% tán cây & bóng bò/nài động sắc nét ở 38m)!
			var bong_tn := not _la_mobile
			_tao_multimesh_4_goc(self, "ThotNotGan_%d" % i, meshes[i], ds_g, bong_tn, [], 0.14 if _la_mobile else 0.36, 152.0 if _la_mobile else 225.0, 22.0)
		if not tf_pk[i].is_empty():
			var ds_pk: Array[Transform3D] = []
			ds_pk.assign(tf_pk[i])
			var mmi_pk := _tao_multimesh("ThangVaTraiThotNot_%d" % i, meshes_pk[i], ds_pk, false)
			mmi_pk.visibility_range_end = 82.0 if _la_mobile else 155.0
			mmi_pk.visibility_range_end_margin = 12.0 if _la_mobile else 18.0
	if not xa.is_empty():
		# Tách 4 góc phần tư giúp frustum-cull ~75% cây thốt nốt xa sau lưng camera -> tiết kiệm ~105k tri/frame!
		_tao_multimesh_4_goc(self, "ThotNotXa", mesh_xa, xa, false, [], 0.80, 1280.0, 110.0)


# ------------------------------------------------------------------ 5. CỎ, DƯƠNG XỈ, BỤI CÂY & CÂY CỔ THỤ POLY HAVEN

func _trich_mesh_gltf(duong: String, index := 0, la_thuc_vat := true) -> ArrayMesh:
	var ps := load(duong) as PackedScene
	if ps == null:
		return null
	var root_n := ps.instantiate()
	var ds: Array[MeshInstance3D] = []
	_tim_mi(root_n, ds)
	var out: ArrayMesh = null
	if not ds.is_empty():
		var mi := ds[mini(index, ds.size() - 1)]
		out = mi.mesh.duplicate() as ArrayMesh
		var la_do_kin := not (duong.contains("ceramic_pot") or duong.contains("wooden_bucket") or duong.contains("wicker_basket"))
		for si in out.get_surface_count():
			var m := out.surface_get_material(si)
			if m is StandardMaterial3D:
				if la_thuc_vat:
					var sm := m.duplicate() as StandardMaterial3D
					var r_low := sm.resource_name.to_lower()
					var la_than_go := (sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED) and (r_low.contains("bark") or r_low.contains("trunk") or r_low.contains("wood") or r_low.contains("branch"))
					sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if _la_mobile else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					if la_than_go:
						sm.cull_mode = BaseMaterial3D.CULL_BACK
					else:
						sm.cull_mode = BaseMaterial3D.CULL_DISABLED
						if sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
							sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
							sm.alpha_scissor_threshold = 0.48
						sm.roughness = maxf(sm.roughness, 0.80)
						sm.metallic_specular = 0.16
						sm.backlight_enabled = true
						sm.backlight = Color(0.24, 0.29, 0.10)
						sm.albedo_color = sm.albedo_color * Color(0.82, 0.86, 0.66)
					out.surface_set_material(si, sm)
				elif la_do_kin and (m as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and ((m as StandardMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED or _la_mobile):
					var sm_p := m.duplicate() as StandardMaterial3D
					sm_p.cull_mode = BaseMaterial3D.CULL_BACK
					if _la_mobile:
						sm_p.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					out.surface_set_material(si, sm_p)
	root_n.free()
	return out


## Trích mesh cỏ glTF thật và áp shader co_chet.gdshader (rơm vàng héo & cỏ chết nâu xám tự nhiên, không ám xanh!).
func _trich_mesh_co_chet(duong: String, index: int, mau_rom: Color, mau_toi := Color(0.28, 0.20, 0.11)) -> ArrayMesh:
	var out := _trich_mesh_gltf(duong, index, false)
	if out == null:
		return null
	var sh: Shader = load("res://shaders/co_chet.gdshader")
	var tex_n: Texture2D = load("res://thu_tuc/pbr/nhieu_bake.png")
	for si in out.get_surface_count():
		var m := out.surface_get_material(si)
		if m is StandardMaterial3D:
			var orig := m as StandardMaterial3D
			var sm := ShaderMaterial.new()
			sm.shader = sh
			sm.set_shader_parameter("tex_alb", orig.albedo_texture)
			if orig.normal_texture:
				sm.set_shader_parameter("tex_nor", orig.normal_texture)
			sm.set_shader_parameter("tex_nhieu", tex_n)
			sm.set_shader_parameter("mau_rom_sang", mau_rom)
			sm.set_shader_parameter("mau_chet_toi", mau_toi)
			out.surface_set_material(si, sm)
	return out


## Cành cây khô mục uốn cong u cục rẽ nhánh nằm rải rác trên bờ đê, gốc thốt nốt & sân nhà cũ (dùng shader vỏ mục sâu!).
func _tao_mesh_canh_kho() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var VO_MUC := Color(0.24, 0.19, 0.14, 0.0)
	var pts := _ve_nhanh_u_cuc(st, Vector3(-0.85, 0.06, -0.10), Vector3(0.98, 0.06, 0.12), 1.75, 0.082, 0.020, 5, Vector3(0.0, -0.12, -0.55), 5, null, VO_MUC, 0.26, 0.0)
	_ve_nhanh_u_cuc(st, pts[2], Vector3(0.55, 0.22, 0.80), 0.72, 0.042, 0.012, 3, Vector3(0.15, -0.15, 0.35), 4, null, VO_MUC, 0.18, 0.0)
	_ve_nhanh_u_cuc(st, pts[3], Vector3(0.65, 0.18, -0.68), 0.54, 0.032, 0.010, 3, Vector3(0.10, -0.10, -0.30), 4, null, VO_MUC, 0.16, 0.0)
	st.generate_tangents()
	st.set_material(_vat_lieu_vo_co_thu())
	st.index()
	return st.commit()


## Gốc cây cổ thụ mục rỗng rêu mốc thủ tục (~380 tri — nhẹ gấp 110 lần tree_stump_01 41k tri -> tiết kiệm ~406k tri mà đậm chất mục sâu!).
func _tao_mesh_goc_cay_muc() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var VO_MUC := Color(0.24, 0.18, 0.13, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7331
	# 6 rễ bạnh to ôm gốc cắm sâu -0.95 m
	for ri in 6:
		var ra := TAU * float(ri) / 6.0 + rng.randf_range(-0.20, 0.20)
		var rd := Vector3(cos(ra), 0.0, sin(ra))
		_ve_nhanh_u_cuc(st, Vector3(rd.x * 0.22, 0.38, rd.z * 0.22), Vector3(rd.x * 0.42, -0.90, rd.z * 0.42).normalized(), 1.35, 0.22, 0.09, 3, Vector3(-rd.x * 0.30, -0.80, -rd.z * 0.30), 5, null, VO_MUC, 0.22, 0.0)
	# Thân gốc cụt gồ ghề u cục rỗng hốc mục đen (cao ~0.95 m, r=0.62..0.46 m) + khoét hốc rỗng tối sâu ngay mặt cắt đỉnh!
	var t_pts := _ve_nhanh_u_cuc(st, Vector3(0.0, -0.65, 0.0), Vector3(0.06, 0.99, -0.05), 1.55, 0.64, 0.48, 4, Vector3(0.16, 0.0, -0.10), 7, rng, VO_MUC, 0.34, 0.30, 0.62, 0.8)
	var top_p: Vector3 = t_pts[t_pts.size() - 1]
	# Vành vỏ gãy lởm chởm bao quanh miệng hốc mục sâu đen (che hoàn toàn nắp phẳng bát giác!)
	for k in 5:
		var a := TAU * float(k) / 5.0 + 0.4
		var d := Vector3(cos(a), 0.0, sin(a))
		_ve_nhanh_u_cuc(st, top_p + Vector3(d.x * 0.30, -0.18, d.z * 0.30), Vector3(d.x * 0.12, 0.98, d.z * 0.12).normalized(), 0.34 + 0.14 * float(k % 2), 0.15, 0.06, 2, Vector3(0, 0, 0), 5, null, VO_MUC, 0.18, 0.0)
	# Lòng hốc mục đen sâu bên trong miệng gốc + 2 cụm nấm gỗ mục
	_ve_nhanh_u_cuc(st, top_p - Vector3(0, 0.14, 0), Vector3(0.05, 0.99, 0.04), 0.18, 0.34, 0.28, 2, Vector3(0, 0, 0), 6, null, Color(0.03, 0.02, 0.015, 0.0), 0.14, 0.0)
	_them_nam_go_muc(st, Vector3(0.44, 0.42, 0.22), Vector3(0.88, 0.0, 0.45), 0.24)
	_them_nam_go_muc(st, Vector3(-0.38, 0.28, -0.32), Vector3(-0.78, 0.0, -0.62), 0.20)
	st.generate_tangents()
	st.set_material(_vat_lieu_vo_co_thu())
	st.index()
	return st.commit()


## Bụi chuối sứ / chuối xiêm Nam Bộ đặc trưng vườn nhà Khmer An Giang (~165 tri/bụi: 3 thân giả cong + 12 tàu lá rách tơi gió + 3 lá khô rủ nâu!).
func _tao_mesh_bui_chuoi() -> ArrayMesh:
	var m := ArrayMesh.new()
	var st_th := SurfaceTool.new()
	st_th.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_la := SurfaceTool.new()
	st_la.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5188
	var stems := [
		[Vector3(0.0, -0.50, 0.0), Vector3(0.08, 0.99, 0.06), 2.75, 0.18],
		[Vector3(0.46, -0.50, -0.28), Vector3(0.24, 0.96, -0.14), 2.25, 0.15],
		[Vector3(-0.38, -0.50, 0.32), Vector3(-0.22, 0.96, 0.18), 1.85, 0.13],
	]
	for si in stems.size():
		var sp: Array = stems[si]
		var pts := _ve_nhanh_u_cuc(st_th, sp[0] as Vector3, sp[1] as Vector3, float(sp[2]), float(sp[3]), float(sp[3]) * 0.62, 4, Vector3((sp[1] as Vector3).x * 0.4, 0.0, (sp[1] as Vector3).z * 0.4), 5, null, Color(0.32, 0.36, 0.18, 0.0), 0.08, 0.0)
		var top_s: Vector3 = pts[pts.size() - 1]
		var n_fr := 5 if si == 0 else (4 if si == 1 else 3)
		for fi in n_fr:
			var az := TAU * float(fi) / float(n_fr) + float(si) * 1.1 + rng.randf_range(-0.22, 0.22)
			var la_kho := (fi == n_fr - 1 and si == 0)
			var el := deg_to_rad(-55.0) if la_kho else deg_to_rad(rng.randf_range(16.0, 50.0))
			var dir := Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az)).normalized()
			var side := Vector3(-sin(az), 0.0, cos(az))
			var up_n := side.cross(dir).normalized()
			var L := (0.95 if la_kho else rng.randf_range(1.65, 2.25)) * (0.85 if si == 2 else 1.0)
			var W := (0.28 if la_kho else rng.randf_range(0.42, 0.56))
			var col_f := Color(0.24, 0.17, 0.09) if la_kho else Color(0.32, 0.45, 0.16).lerp(Color(0.40, 0.48, 0.18), rng.randf())
			var base_p := top_s - Vector3(0.0, 0.32 if la_kho else 0.05, 0.0)
			var seg_f := 3
			for k in seg_f:
				var t0 := float(k) / float(seg_f)
				var t1 := float(k + 1) / float(seg_f)
				var droop0 := t0 * t0 * (0.95 if la_kho else 0.58)
				var droop1 := t1 * t1 * (0.95 if la_kho else 0.58)
				var c0 := base_p + dir * (L * t0) - Vector3(0.0, droop0, 0.0)
				var c1 := base_p + dir * (L * t1) - Vector3(0.0, droop1, 0.0)
				var w0 := W * sin(clampf(t0 * 0.85 + 0.12, 0.05, 0.95) * PI)
				var w1 := W * sin(clampf(t1 * 0.85 + 0.12, 0.05, 0.95) * PI)
				var p00 := c0 - side * w0; var p10 := c0 + side * w0
				var p01 := c1 - side * w1; var p11 := c1 + side * w1
				for v in [[p00, Vector2(0.0, t0), t0], [p11, Vector2(1.0, t1), t1], [p01, Vector2(0.0, t1), t1],
						[p00, Vector2(0.0, t0), t0], [p10, Vector2(1.0, t0), t0], [p11, Vector2(1.0, t1), t1]]:
					st_la.set_color(col_f)
					st_la.set_normal(up_n)
					st_la.set_uv(v[1])
					st_la.set_uv2(Vector2(float(v[2]), 0.0))
					st_la.add_vertex(v[0])
	st_th.generate_tangents()
	st_th.set_material(_vat_lieu_vo_co_thu())
	st_th.index()
	st_th.commit(m)

	st_la.generate_tangents()
	var mat_chuoi := NapMesh.shader_mat("res://thu_tuc/shaders/la_chuoi.gdshader", {"gio": 1.0})
	st_la.set_material(mat_chuoi)
	st_la.index()
	st_la.commit(m)
	return m


## Khúc gỗ cổ thụ đổ mục rỗng ruột to (dài ~3.3 m, u cục to, hốc mục sâu đen & nấm gỗ mục) nằm ven mương, sườn đê & gò nhà!
func _tao_mesh_khuc_go_muc() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var VO_MUC := Color(0.22, 0.17, 0.12, 0.0)
	var pts := _ve_nhanh_u_cuc(st, Vector3(-1.55, 0.14, -0.10), Vector3(0.98, 0.03, 0.10), 3.10, 0.34, 0.24, 6, Vector3(0.0, -0.14, -0.35), 7, null, VO_MUC, 0.24, 0.0, 0.48, 0.65)
	# Mấu cành gãy mục cụt chĩa xéo lên trời + lõi gỗ rỗng tối màu hai đầu
	_ve_nhanh_u_cuc(st, pts[2], Vector3(0.28, 0.72, 0.62), 0.88, 0.16, 0.08, 3, Vector3(0.15, 0.18, 0.30), 5, null, VO_MUC, 0.25, 0.0)
	_ve_nhanh_u_cuc(st, pts[4], Vector3(-0.18, 0.65, -0.70), 0.62, 0.12, 0.06, 3, Vector3(-0.10, 0.10, -0.25), 5, null, VO_MUC, 0.20, 0.0)
	# 2 cụm nấm gỗ mục mọc trên thân khúc gỗ đổ mục
	_them_nam_go_muc(st, pts[1] + Vector3(0.0, 0.16, 0.28), Vector3(0.0, 0.1, 1.0), 0.24)
	_them_nam_go_muc(st, pts[3] + Vector3(0.0, 0.18, -0.26), Vector3(0.0, 0.1, -1.0), 0.20)
	st.generate_tangents()
	st.set_material(_vat_lieu_vo_co_thu())
	st.index()
	return st.commit()


## Tàu lá thốt nốt khô nâu cong rụng đầy dưới gốc cây, dọc bờ đê và quanh sân nhà cũ (~16 tam giác siêu nhẹ!).
func _tao_mesh_tau_la_kho() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Cuống lá khô mảnh + bản lá quạt khô cong vồng nhẹ ôm mặt đất (dùng nửa phải khô nâu của la_thot_not.png)
	_them_doan_canh(st, Vector3(0.0, 0.03, -0.85), Vector3(0.0, 0.09, 0.05), 0.024, 0.018, 4)
	var p0 := Vector3(-0.34, 0.06, 0.0)
	var p1 := Vector3(0.34, 0.06, 0.0)
	var m0 := Vector3(-0.62, 0.14, 0.55)
	var m1 := Vector3(0.62, 0.14, 0.55)
	var t0 := Vector3(-0.52, 0.04, 1.15)
	var t1 := Vector3(0.52, 0.04, 1.15)
	for v in [[p0, Vector2(0.5, 1.0)], [p1, Vector2(1.0, 1.0)], [m1, Vector2(1.0, 0.5)],
			[p0, Vector2(0.5, 1.0)], [m1, Vector2(1.0, 0.5)], [m0, Vector2(0.5, 0.5)],
			[m0, Vector2(0.5, 0.5)], [m1, Vector2(1.0, 0.5)], [t1, Vector2(1.0, 0.0)],
			[m0, Vector2(0.5, 0.5)], [t1, Vector2(1.0, 0.0)], [t0, Vector2(0.5, 0.0)]]:
		st.set_normal(Vector3(0.0, 1.0, 0.0))
		st.set_uv(v[1])
		st.add_vertex(v[0])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.38, 0.29, 0.17)
	mat.albedo_texture = load(DIR_CAY + "thu_tuc/la_thot_not.png")
	mat.normal_enabled = true
	mat.normal_texture = load(DIR_CAY + "thu_tuc/la_thot_not_nor.png")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.40
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.95
	mat.backlight_enabled = true
	mat.backlight = Color(0.18, 0.14, 0.06)
	st.set_material(mat)
	st.index()
	return st.commit()


func _tim_mi(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D and n.mesh:
		out.append(n)
	for ch in n.get_children():
		_tim_mi(ch, out)


## Gộp nhiều MeshInstance3D con trong 1 glTF (giữ nguyên transform con & vật liệu từng surface, tuỳ chọn căn tâm đáy về 0).
func _trich_hop_gltf(duong: String, indices: Array = [], la_thuc_vat := false, can_tam := false, phat_sang_am := false) -> ArrayMesh:
	var ps := load(duong) as PackedScene
	if ps == null:
		return null
	var root_n := ps.instantiate()
	var ds: Array[MeshInstance3D] = []
	_tim_mi(root_n, ds)
	if ds.is_empty():
		root_n.free()
		return null
	var chon: Array[MeshInstance3D] = []
	if indices.is_empty():
		chon = ds
	else:
		for idx in indices:
			if int(idx) >= 0 and int(idx) < ds.size():
				chon.append(ds[int(idx)])
	var off := Vector3.ZERO
	if can_tam and not chon.is_empty():
		off = Vector3(chon[0].position.x, 0.0, chon[0].position.z)
	var im := ImporterMesh.new()
	for mi in chon:
		var tf := Transform3D(mi.basis, mi.position - off)
		for si in mi.mesh.get_surface_count():
			var st := SurfaceTool.new()
			st.create_from(mi.mesh, si)
			var arr := st.commit_to_arrays()
			if tf != Transform3D.IDENTITY:
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				for vi in vs.size():
					vs[vi] = tf * vs[vi]
				if ns.size() == vs.size():
					var nb := tf.basis.inverse().transposed()
					for vi in ns.size():
						ns[vi] = (nb * ns[vi]).normalized()
				arr[Mesh.ARRAY_VERTEX] = vs
				if ns.size() == vs.size():
					arr[Mesh.ARRAY_NORMAL] = ns
			var m := mi.mesh.surface_get_material(si)
			var mat_out: Material = m
			if m is StandardMaterial3D:
				var sm := m.duplicate() as StandardMaterial3D
				var r_low := sm.resource_name.to_lower()
				if la_thuc_vat:
					var la_than_go := (sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED) and (r_low.contains("bark") or r_low.contains("trunk") or r_low.contains("wood") or r_low.contains("branch"))
					sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					if la_than_go:
						sm.cull_mode = BaseMaterial3D.CULL_BACK
					else:
						sm.cull_mode = BaseMaterial3D.CULL_DISABLED
						if sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
							sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
							sm.alpha_scissor_threshold = 0.42
						sm.backlight_enabled = true
						sm.backlight = Color(0.21, 0.26, 0.09)
						sm.albedo_color = sm.albedo_color * Color(0.84, 0.87, 0.68)
				elif phat_sang_am and (sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or r_low.contains("glass")):
					sm.emission_enabled = true
					sm.emission = Color(1.0, 0.68, 0.28)
					sm.emission_energy_multiplier = 2.6
				elif sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
					sm.cull_mode = BaseMaterial3D.CULL_BACK
					if _la_mobile:
						sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				mat_out = sm
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mat_out)
	im.generate_lods(25.0, 60.0, [])
	root_n.free()
	return im.get_mesh()


const _NEN_NHA_XOM: Array[Vector2] = [
	Vector2(41.0, -56.0), Vector2(-94.0, -45.0), Vector2(-114.0, -48.0), Vector2(-128.0, -34.0),
	Vector2(-112.0, 48.0), Vector2(-94.0, 62.0), Vector2(62.0, -58.0), Vector2(76.0, -60.0),
	Vector2(92.0, -54.0), Vector2(112.0, -34.0), Vector2(110.0, 38.0), Vector2(72.0, 62.0),
	Vector2(44.0, 66.0), Vector2(16.0, 70.0), Vector2(-52.0, 62.0), Vector2(-68.0, -84.0),
]

func _trong_nen_nha(u: float, v: float) -> bool:
	if absf(u + 86.0) < 10.5 and absf(v + 68.0) < 9.5:
		return true
	# Vùng sân thoáng Khu Chuồng Bò 8 Núi · Tỉnh Mèo + hành lang dắt bò thẳng xuống góc Đông-Nam sân đua!
	if absf(u - 81.0) < 12.5 and absf(v - 44.0) < 12.5:
		return true
	if _kc_doan_2d(Vector2(u, v), Vector2(83.0, 46.5), Vector2(69.5, 27.5)) < 6.4:
		return true
	for p in _NEN_NHA_XOM:
		if absf(u - p.x) < 5.9 and absf(v - p.y) < 5.9:
			return true
	return false


func _tao_co_va_cay_gltf() -> void:
	# 1) Cỏ bờ đê xanh xòe rậm Poly Haven (grass_medium_01 [6] = 653 tri, gọn nhẹ một nửa tam giác mà xòe rậm hơn!)
	var m_co1 := _trich_mesh_gltf(DIR_CAY + "grass_medium_01/grass_medium_01_1k.gltf", 6, true)
	if m_co1:
		var tfs: Array[Transform3D] = []
		for side in [-1.0, 1.0]:
			var u := -76.0
			while u <= 76.0:
				for lop in 3:
					var vv: float = side * _rng.randf_range(30.5 + lop * 2.5, 32.5 + lop * 3.1)
					if side > 0.0 and he_so_doc_dat_bo(u, vv) > 0.28:
						continue
					var w := san_sang_the_gioi(u + _rng.randf_range(-0.8, 0.8), vv)
					var y := cao_dat(w.x, w.y, 0.9)
					var sc := _rng.randf_range(4.2, 6.2)
					tfs.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * _rng.randf_range(0.62, 0.92), sc)), Vector3(w.x, y - 0.04, w.y)))
				u += 3.15
			var v := -29.0
			while v <= 29.0:
				var uu: float = side * _rng.randf_range(75.5, 78.6)
				if side > 0.0 and v > 21.5:
					v += 2.9
					continue
				var w := san_sang_the_gioi(uu, v + _rng.randf_range(-0.7, 0.7))
				var y := cao_dat(w.x, w.y, 0.9)
				var sc := _rng.randf_range(3.6, 5.4)
				tfs.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * 0.75, sc)), Vector3(w.x, y - 0.04, w.y)))
				v += 2.9
		# Cỏ bờ thửa xanh tự nhiên dọc các bờ ruộng lúa gần sân (tái dùng CoBoBao = 0 draw call thêm, phá đường viền thẳng!)
		var bo_lua_lines := [
			[Vector2(90.0, -24.0), Vector2(90.0, 26.0)],
			[Vector2(117.0, -24.0), Vector2(117.0, 26.0)],
			[Vector2(90.0, -24.0), Vector2(138.0, -24.0)],
			[Vector2(-44.0, 54.0), Vector2(62.0, 54.0)],
			[Vector2(-62.0, -52.5), Vector2(28.0, -52.5)],
		]
		for ln in bo_lua_lines:
			var a_uv: Vector2 = ln[0]
			var b_uv: Vector2 = ln[1]
			var steps := maxi(4, int(a_uv.distance_to(b_uv) / 3.4))
			for si in steps:
				var pt := a_uv.lerp(b_uv, (float(si) + _rng.randf_range(0.15, 0.85)) / float(steps))
				pt += Vector2(_rng.randf_range(-0.55, 0.55), _rng.randf_range(-0.55, 0.55))
				if _trong_nen_nha(pt.x, pt.y):
					continue
				var w := san_sang_the_gioi(pt.x, pt.y)
				var y := cao_dat(w.x, w.y, 0.6)
				if y <= 2.6:
					var sc := _rng.randf_range(2.8, 4.4)
					tfs.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * _rng.randf_range(0.50, 0.76), sc)), Vector3(w.x, y + 0.08, w.y)))
		_tao_multimesh_4_goc(self, "CoBoBao", m_co1, tfs, false, [], 0.36, 110.0, 14.0)

	# 2) Cỏ dại lá rộng bò sát sườn đê & chân hàng rào (Poly Haven weed_plant_02 index 2 = 1.7k tri)
	var m_weed := _trich_mesh_gltf(DIR_PROPS + "weed_plant_02/weed_plant_02_1k.gltf", 2, true)
	if m_weed:
		var tfs_w: Array[Transform3D] = []
		for side in [-1.0, 1.0]:
			var u := -75.0
			while u <= 75.0:
				var vv: float = side * _rng.randf_range(29.8, 33.4)
				var w := san_sang_the_gioi(u + _rng.randf_range(-0.9, 0.9), vv)
				var y := cao_dat(w.x, w.y, 0.8)
				var sc := _rng.randf_range(3.2, 5.4)
				tfs_w.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * 1.15, sc)), Vector3(w.x, y - 0.03, w.y)))
				u += 2.85
		_tao_multimesh_4_goc(self, "CoDaiBoDe", m_weed, tfs_w, false, [], 0.34, 90.0, 12.0)

	# 3) Cỏ bụi cao xanh rậm siêu nhẹ (grass_medium_01 [5] = 340 tri — giảm 400k+ tam giác so với mesh 1.66k!) dọc lưng bờ đê & bãi cỏ ngoài sân
	var m_co2 := _trich_mesh_gltf(DIR_CAY + "grass_medium_01/grass_medium_01_1k.gltf", 5, true)
	if m_co2:
		var tfs2: Array[Transform3D] = []
		for i in 150:
			var u := _rng.randf_range(-94.0, 94.0)
			var v := _rng.randf_range(-54.0, 54.0)
			if (absf(u) < 76.5 and absf(v) < 32.0) or _trong_nen_nha(u, v):
				continue
			var w := san_sang_the_gioi(u, v)
			var y := cao_dat(w.x, w.y, 0.7)
			if y < 0.25:
				continue
			var sc := _rng.randf_range(2.6, 4.2)
			tfs2.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * _rng.randf_range(0.85, 1.15), sc)), Vector3(w.x, y - 0.04, w.y)))
		for i in 145:
			var u := _rng.randf_range(-88.0, 92.0)
			var v := _rng.randf_range(32.5, 56.0)
			var w := san_sang_the_gioi(u, v)
			var y := cao_dat(w.x, w.y, 0.8)
			if y < 0.25:
				continue
			var sc := _rng.randf_range(3.0, 4.8)
			tfs2.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * _rng.randf_range(0.85, 1.15), sc)), Vector3(w.x, y - 0.04, w.y)))
		_tao_multimesh_4_goc(self, "CoCaoVenBo", m_co2, tfs2, false, [], 0.40, 125.0, 16.0)

	# 3b) Thảm cỏ bờ đê & bãi cỏ rộng xanh rậm (grass_medium_01 [6] = 653 tri, xòe ~1.1m) phủ kín bờ Nam, sân chùa & sân xóm làng
	var m_tham := _trich_mesh_gltf(DIR_CAY + "grass_medium_01/grass_medium_01_1k.gltf", 6, true)
	if m_tham:
		var tfs_t: Array[Transform3D] = []
		# Phủ thảm cỏ dầy dọc bờ Nam khán giả & tiền cảnh góc rộng (u: -88..88, v: 32..52)
		for i in 165:
			var u := _rng.randf_range(-88.0, 88.0)
			var v := _rng.randf_range(31.8, 52.0)
			var w := san_sang_the_gioi(u, v)
			var y := cao_dat(w.x, w.y, 0.8)
			if y < 0.30:
				continue
			var sx := _rng.randf_range(5.2, 7.6)
			var sy := _rng.randf_range(3.0, 4.8)
			tfs_t.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sx, sy, sx)), Vector3(w.x, y - 0.03, w.y)))
		# Phủ cỏ vườn quanh bờ Bắc, lối vào chùa & xóm làng ven sân
		var cum_co := [
			Vector2(-86.0, -56.0), Vector2(-68.0, -64.0), Vector2(-104.0, -64.0),
			Vector2(-118.0, -50.0), Vector2(-128.0, -34.0), Vector2(-116.0, 48.0),
			Vector2(-98.0, 66.0), Vector2(62.0, -64.0), Vector2(92.0, -58.0),
			Vector2(-52.0, -45.0), Vector2(54.0, -45.0), Vector2(-84.0, -20.0), Vector2(-84.0, 20.0),
		]
		for p_uv in cum_co:
			for k in 11:
				var ang := _rng.randf() * TAU
				var rr := _rng.randf_range(3.5, 16.5)
				var tu: float = (p_uv as Vector2).x + cos(ang) * rr
				var tv: float = (p_uv as Vector2).y + sin(ang) * rr
				if _trong_nen_nha(tu, tv):
					continue
				var w := san_sang_the_gioi(tu, tv)
				var y := cao_dat(w.x, w.y, 0.7)
				if y < 0.25:
					continue
				var sx := _rng.randf_range(4.8, 7.2)
				var sy := _rng.randf_range(2.8, 4.6)
				tfs_t.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sx, sy, sx)), Vector3(w.x, y - 0.03, w.y)))
		_tao_multimesh_4_goc(self, "ThamCoVenSan", m_tham, tfs_t, false, [], 0.36, 110.0, 14.0)

	# 3c) Cỏ bụi cao mảnh tự nhiên (grass_medium_01 [3] = 310 tri) mọc sát chân hàng rào, gốc tre & vườn nhà
	var m_co3 := _trich_mesh_gltf(DIR_CAY + "grass_medium_01/grass_medium_01_1k.gltf", 3, true)
	if m_co3:
		var tfs_c3: Array[Transform3D] = []
		for i in 140:
			var u := _rng.randf_range(-132.0, 120.0)
			var v := _rng.randf_range(-74.0, 72.0)
			if (absf(u) < 77.0 and absf(v) < 31.8) or _trong_nen_nha(u, v):
				continue
			var w := san_sang_the_gioi(u, v)
			var y := cao_dat(w.x, w.y, 0.7)
			if y < 0.30:
				continue
			var sc := _rng.randf_range(2.6, 4.4)
			tfs_c3.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * _rng.randf_range(0.85, 1.25), sc)), Vector3(w.x, y - 0.04, w.y)))
		_tao_multimesh_4_goc(self, "CoDaiXomLang", m_co3, tfs_c3, false, [], 0.35, 125.0, 14.0)

	# 3d) CỎ CHẾT / CỎ ÚA KHÔ RẠP NẮNG (grass_medium_01 [4] = 290 tri, cao 32cm -> siêu nhẹ GTX 1650 mà rơm vàng sắc nét!)
	var m_co_chet := _trich_mesh_co_chet(DIR_CAY + "grass_medium_01/grass_medium_01_1k.gltf", 4, Color(0.84, 0.74, 0.44), Color(0.48, 0.42, 0.24))
	if m_co_chet:
		var tfs_cc: Array[Transform3D] = []
		# Dọc hai bờ đê Bắc/Nam, dưới chân hàng rào tre, khu rạp lễ và lối đi bị dẫm nát úa khô
		for side in [-1.0, 1.0]:
			var u := -78.0
			while u <= 78.0:
				var vv: float = side * _rng.randf_range(29.8, 38.5)
				if side > 0.0 and he_so_doc_dat_bo(u, vv) > 0.20:
					u += _rng.randf_range(2.3, 3.4)
					continue
				var w := san_sang_the_gioi(u + _rng.randf_range(-1.2, 1.2), vv)
				var y := cao_dat(w.x, w.y, 0.9)
				var sx := _rng.randf_range(3.2, 5.2)
				var sy := _rng.randf_range(2.0, 3.5)
				var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.26, 0.26))
				tfs_cc.append(Transform3D(b.scaled(Vector3(sx, sy, sx)), Vector3(w.x, y - 0.03, w.y)))
				u += _rng.randf_range(2.3, 3.4)
		# Mảng cỏ chết rải dày dọc bờ Nam, tiền cảnh quanh rạp, sân chùa, gốc thốt nốt và sân nhà mái ngói cũ
		for i in 175:
			var u := _rng.randf_range(-124.0, 112.0)
			var v := _rng.randf_range(-68.0, 68.0)
			if (absf(u) < 76.0 and absf(v) < 30.2) or _trong_nen_nha(u, v):
				continue
			var w := san_sang_the_gioi(u, v)
			var y := cao_dat(w.x, w.y, 0.7)
			if y < 0.28:
				continue
			var sx := _rng.randf_range(3.0, 5.0)
			var sy := _rng.randf_range(1.9, 3.4)
			var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.26, 0.26))
			tfs_cc.append(Transform3D(b.scaled(Vector3(sx, sy, sx)), Vector3(w.x, y - 0.03, w.y)))
		_tao_multimesh_4_goc(self, "CoChetBoDe", m_co_chet, tfs_cc, false, [], 0.42, 120.0, 14.0)

	# 3e) BỤI CỎ LÁC ÚA CHẾT CAO KHÔ (grass_medium_01 [3] = 310 tri, cao 28cm -> bụi cỏ chết vàng rơm sắc nét quanh cột & sân nhà!)
	var m_co_ua := _trich_mesh_co_chet(DIR_CAY + "grass_medium_01/grass_medium_01_1k.gltf", 3, Color(0.88, 0.78, 0.48), Color(0.50, 0.44, 0.26))
	if m_co_ua:
		var tfs_ua: Array[Transform3D] = []
		for i in 220:
			var u := _rng.randf_range(-130.0, 120.0)
			var v := _rng.randf_range(-72.0, 72.0)
			if (absf(u) < 75.2 and absf(v) < 30.0) or _trong_nen_nha(u, v):
				continue
			var w := san_sang_the_gioi(u, v)
			var y := cao_dat(w.x, w.y, 0.7)
			if y < 0.25:
				continue
			var sc := _rng.randf_range(2.6, 4.4)
			var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.22, 0.22))
			tfs_ua.append(Transform3D(b.scaled(Vector3(sc, sc * _rng.randf_range(0.80, 1.22), sc)), Vector3(w.x, y - 0.04, w.y)))
		# Cụm cỏ úa mọc sát chân móng ngoài sân nhà mái ngói (tránh đâm xuyên thềm hiên!) và bờ đê tiền cảnh
		for anchor in [Vector2(41.0, -56.0), Vector2(-94.0, -45.0), Vector2(44.0, 38.0), Vector2(36.0, 42.0), Vector2(28.0, 38.0)]:
			var la_nha := (anchor as Vector2).y < 0.0
			for j in 10:
				var ang := _rng.randf() * TAU
				var rr := _rng.randf_range(6.4, 11.2) if la_nha else _rng.randf_range(3.6, 8.2)
				var tu: float = (anchor as Vector2).x + cos(ang) * rr
				var tv: float = (anchor as Vector2).y + sin(ang) * rr
				if _trong_nen_nha(tu, tv):
					continue
				var w := san_sang_the_gioi(tu, tv)
				var y := cao_dat(w.x, w.y, 0.8)
				var sc := _rng.randf_range(2.8, 4.5)
				var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.20, 0.20))
				tfs_ua.append(Transform3D(b.scaled(Vector3(sc, sc * _rng.randf_range(0.85, 1.25), sc)), Vector3(w.x, y - 0.04, w.y)))
		_tao_multimesh_4_goc(self, "CoUaCaoKho", m_co_ua, tfs_ua, false, [], 0.42, 120.0, 14.0)

	# 3f) CÀNH CÂY KHÔ MỤC & TÀU LÁ THỐT NỐT KHÔ RỤNG DƯỚI GỐC CÂY, BỜ ĐÊ & SÂN NHÀ CŨ
	var m_canh := _tao_mesh_canh_kho()
	var tfs_ck: Array[Transform3D] = []
	for i in 105:
		var u := _rng.randf_range(-124.0, 114.0)
		var v := _rng.randf_range(-68.0, 68.0)
		if (absf(u) < 75.5 and absf(v) < 31.2) or _trong_nen_nha(u, v):
			continue
		var w := san_sang_the_gioi(u, v)
		var y := cao_dat(w.x, w.y, 0.8)
		if y < 0.30:
			continue
		var sc := _rng.randf_range(0.90, 2.05)
		var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.14, 0.14))
		tfs_ck.append(Transform3D(b.scaled(Vector3(sc, sc * _rng.randf_range(0.8, 1.2), sc)), Vector3(w.x, y - 0.02, w.y)))
	_tao_multimesh_4_goc(self, "CanhKhoMuc", m_canh, tfs_ck, false, [], 0.45, 115.0, 12.0)

	var m_tau_kho := _tao_mesh_tau_la_kho()
	var tfs_tk: Array[Transform3D] = []
	for i in 115:
		var u := _rng.randf_range(-120.0, 110.0)
		var v := _rng.randf_range(-66.0, 66.0)
		if (absf(u) < 76.0 and absf(v) < 31.0) or _trong_nen_nha(u, v):
			continue
		var w := san_sang_the_gioi(u, v)
		var y := cao_dat(w.x, w.y, 0.8)
		if y < 0.30:
			continue
		var sc := _rng.randf_range(0.85, 1.45)
		var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.12, 0.12))
		tfs_tk.append(Transform3D(b.scaled(Vector3(sc, sc, sc)), Vector3(w.x, y + 0.01, w.y)))
	_tao_multimesh_4_goc(self, "TauLaKhoRung", m_tau_kho, tfs_tk, false, [], 0.45, 115.0, 14.0)

	# 4) Cây lá rộng nhiệt đới giống môn/lá dong (Poly Haven calathea_orbifolia_01 index 4 = 2k tri) quanh chùa & gốc thốt nốt
	var m_cal := _trich_mesh_gltf(DIR_PROPS + "calathea_orbifolia_01/calathea_orbifolia_01_1k.gltf", 4, true)
	if m_cal:
		var tfs_cal: Array[Transform3D] = []
		var neo_cal := [
			Vector2(-74, -52), Vector2(-68, -56), Vector2(-95, -56), Vector2(-78, -50),
			Vector2(-46, -42), Vector2(-30, -42), Vector2(30, -42), Vector2(46, -42),
			Vector2(-84, -18), Vector2(-84, 18), Vector2(84, -18), Vector2(84, 18),
		]
		for p_uv in neo_cal:
			for k in 3:
				var w := san_sang_the_gioi((p_uv as Vector2).x + _rng.randf_range(-3.2, 3.2), (p_uv as Vector2).y + _rng.randf_range(-3.2, 3.2))
				var y := cao_dat(w.x, w.y, 0.7)
				if y < 0.2:
					continue
				var sc := _rng.randf_range(2.6, 4.2)
				tfs_cal.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(w.x, y - 0.04, w.y)))
		_tao_multimesh_4_goc(self, "CayLaRongNhietDoi", m_cal, tfs_cal, false, [], 0.35, 115.0, 12.0)

	# 5) Đá granite phủ rêu chân núi Bảy Núi (Poly Haven rock_moss_set_01 index 2) ôm sát sườn dốc quanh chùa, 4 mặt bờ đê, mương nước & gò nền nhà
	var m_da := _trich_mesh_gltf("res://thu_tuc/pbr/models/rock_moss_set_01/rock_moss_set_01_1k.gltf", 2, false)
	if m_da:
		var tfs_da: Array[Transform3D] = []
		var neo_da := [
			Vector2(-66, -54), Vector2(-72, -62), Vector2(-102, -62), Vector2(-98, -76),
			Vector2(-62, -76), Vector2(-86, -45), Vector2(-50, -48), Vector2(56, -48),
			Vector2(88, -32), Vector2(90, 26), Vector2(-90, -28), Vector2(-89, 28),
			Vector2(-40, 44), Vector2(42, 44), Vector2(-16, -49), Vector2(20, -49),
			# Đá tảng rêu cắm sâu dọc mương thoát nước, sườn gò nhà 3 gian, lối cổng Tây, sau khán đài & đê Đông
			Vector2(34, -50), Vector2(48, -51), Vector2(36, -61), Vector2(52, -60),
			Vector2(18, 43), Vector2(31, 46), Vector2(47, 45), Vector2(12, 47),
			Vector2(-18, 45), Vector2(-54, 46), Vector2(-84, -40), Vector2(-96, -52),
			Vector2(66, -47), Vector2(78, -44), Vector2(-28, 39), Vector2(26, 39),
			Vector2(-86, -12), Vector2(-87, 12), Vector2(-98, -14), Vector2(-102, 14),
			Vector2(-112, -16), Vector2(-108, 22), Vector2(-118, -38), Vector2(-104, 42),
			Vector2(82, -18), Vector2(85, -4), Vector2(84, 14), Vector2(92, 4),
			Vector2(-8, -44), Vector2(6, -45), Vector2(-24, -45), Vector2(28, -44),
			Vector2(-68, 46), Vector2(-82, 48), Vector2(60, 46), Vector2(74, 48),
			Vector2(-74, -84), Vector2(-108, -74),
		]
		for p_uv in neo_da:
			var w := san_sang_the_gioi((p_uv as Vector2).x, (p_uv as Vector2).y)
			var y := cao_dat(w.x, w.y, 0.7)
			var nor := _phap_tuyen_dat(w.x, w.y)
			var sc := _rng.randf_range(0.46, 1.04)
			var b := _basis_bam_doc(_rng.randf() * TAU, nor, 0.65)
			b = b.scaled(Vector3(sc, sc * _rng.randf_range(0.55, 0.92), sc))
			tfs_da.append(Transform3D(b, Vector3(w.x, y - 0.11, w.y)))
		_tao_multimesh_4_goc(self, "DaGraniteReu", m_da, tfs_da, false, [], 0.18 if _la_mobile else 0.36, 105.0 if _la_mobile else 145.0, 14.0 if _la_mobile else 16.0)

	# 5b) Mô đất gồ ghề 3D (MoDatGoGhe ~96 tri) rải cắm nửa thân dọc vai đê, miệng mương, sườn gò nhà & lối vào cổng -> tránh xa hiên nhà (>8.2m)!
	var m_mo := _tao_mesh_mo_dat()
	var tfs_mo: Array[Transform3D] = []
	for i in 165:
		var u := _rng.randf_range(-118.0, 104.0)
		var v := _rng.randf_range(-68.0, 64.0)
		if (absf(u) < 75.5 and absf(v) < 31.2) or _trong_nen_nha(u, v):
			continue
		var gan_nha := false
		for p_nha in _NEN_NHA_XOM:
			if Vector2(u - p_nha.x, v - p_nha.y).length() < 8.6:
				gan_nha = true
				break
		if gan_nha:
			continue
		if absf(u) < 19.5 and v > -38.5 and v < -32.2:
			continue
		var w := san_sang_the_gioi(u, v)
		var y := cao_dat(w.x, w.y, 0.6)
		if y < 0.08:
			continue
		var nor := _phap_tuyen_dat(w.x, w.y)
		var sx := _rng.randf_range(0.85, 2.25)
		var sy := _rng.randf_range(0.45, 1.10)
		var sz := _rng.randf_range(0.85, 2.15)
		var b := _basis_bam_doc(_rng.randf() * TAU, nor, 0.72).scaled(Vector3(sx, sy, sz))
		tfs_mo.append(Transform3D(b, Vector3(w.x, y - 0.06, w.y)))
	_tao_multimesh_4_goc(self, "MoDatGoGhe", m_mo, tfs_mo, false, [], 0.45, 130.0, 16.0)

	# 5c) Cọc tre kè chống sạt lở đặc trưng bờ đê ruộng & bờ mương Tri Tôn (đặt đúng cao độ sườn bùn nổi & vách mương -> đọc rõ khối!)
	var m_coc := _tao_mesh_coc_tre_lo()
	var tfs_coc: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		var u := -70.0
		while u <= 70.0:
			if _rng.randf() < 0.46 and not (side > 0.0 and u > 56.0):
				var vv: float = side * _rng.randf_range(28.3, 29.0)
				var w := san_sang_the_gioi(u + _rng.randf_range(-0.8, 0.8), vv)
				# Sườn bùn BoDatTrong tại |v|=28.5 nổi ở y~0.35m (cao hơn Terrain3D -0.05m) -> cắm cọc nhô cao 0.9-1.2m dọc mép nước!
				var y_slope := _rng.randf_range(0.24, 0.42)
				var yaw := (-goc_san if side > 0.0 else PI - goc_san) + _rng.randf_range(-0.16, 0.16)
				var sc := _rng.randf_range(0.90, 1.22)
				tfs_coc.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(w.x, y_slope, w.y)))
			# Cụm cọc kè đất chống sạt bám sát vách mương thoát nước ngoài đê Nam/Bắc (chừa sạch hành lang dắt bò Đông-Nam!)
			if _rng.randf() < 0.30 and not (side > 0.0 and u > 56.0):
				var vm: float = side * _rng.randf_range(40.8, 42.4)
				var wm := san_sang_the_gioi(u + _rng.randf_range(-1.0, 1.0), vm)
				var ym := cao_dat(wm.x, wm.y, 0.55)
				if ym > 0.18:
					var yawm := -goc_san + _rng.randf_range(-0.20, 0.20)
					var scm := _rng.randf_range(0.92, 1.22)
					tfs_coc.append(Transform3D(Basis(Vector3.UP, yawm).scaled(Vector3.ONE * scm), Vector3(wm.x, ym - 0.10, wm.y)))
			u += 4.2
	for side_u in [-1.0, 1.0]:
		var v := -25.0
		while v <= 25.0:
			if _rng.randf() < 0.44 and not (side_u < 0.0 and absf(v) < 7.0) and not (side_u > 0.0 and v > 17.5):
				var uu: float = side_u * _rng.randf_range(73.0, 73.7)
				var w := san_sang_the_gioi(uu, v + _rng.randf_range(-0.8, 0.8))
				var y_slope := _rng.randf_range(0.24, 0.42)
				var yaw := (PI * 0.5 - goc_san) + _rng.randf_range(-0.16, 0.16)
				var sc := _rng.randf_range(0.90, 1.20)
				tfs_coc.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(w.x, y_slope, w.y)))
			v += 4.4
	_tao_multimesh_4_goc(self, "CocTreChongLo", m_coc, tfs_coc, false, [], 1.0, 130.0, 16.0)

	# 6) Dương xỉ (mesh 2 = 784 tri) & bụi cây nhiệt đới (mesh 3 = 5.1k tri)
	var m_fern := _trich_mesh_gltf(DIR_CAY + "fern_02/fern_02_1k.gltf", 2, true)
	if m_fern:
		var tfs3: Array[Transform3D] = []
		for i in 60:
			var u := _rng.randf_range(-100.0, 100.0)
			var v := _rng.randf_range(-58.0, 58.0)
			if absf(u) < 81.0 and absf(v) < 38.0:
				continue
			var w := san_sang_the_gioi(u, v)
			var y := cao_dat(w.x, w.y, 0.7)
			if y < 0.35:
				continue
			var sc := _rng.randf_range(1.0, 1.75)
			tfs3.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(w.x, y - 0.05, w.y)))
		_tao_multimesh_4_goc(self, "DuongXi", m_fern, tfs3, false, [], 0.35, 125.0, 14.0)

	var m_shrub := _trich_mesh_gltf(DIR_CAY + "shrub_02/shrub_02_1k.gltf", 3, true)
	if m_shrub:
		var tfs4: Array[Transform3D] = []
		for i in 16:
			var u := _rng.randf_range(-108.0, 108.0)
			var v := _rng.randf_range(-64.0, 64.0)
			if absf(u) < 83.0 and absf(v) < 40.0:
				continue
			var w := san_sang_the_gioi(u, v)
			var y := cao_dat(w.x, w.y, 0.7)
			if y < 0.35:
				continue
			var sc := _rng.randf_range(1.0, 1.65)
			tfs4.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(w.x, y - 0.08, w.y)))
		_tao_multimesh_4_goc(self, "BuiCayNhietDoi", m_shrub, tfs4, false, [], 0.32, 150.0, 16.0)

	# 7) Cây nhiệt đới scan photogrammetry thật từ Poly Haven: pachira_aquatica_01 (5k tri/cây) + anthurium_botany_01 + shrub_03 (1.8k tri/bụi)
	var m_pachira_b := _trich_hop_gltf(DIR_CAY + "pachira_aquatica_01/pachira_aquatica_01_1k.gltf", [1, 5], true, true)
	if m_pachira_b:
		var pts_pac := [
			Vector2(-63, -52), Vector2(-98, -56), Vector2(-78, -82), Vector2(-96, -78),
			Vector2(-52, -46), Vector2(56, -46), Vector2(72, -48), Vector2(-84, -36),
			Vector2(-84, 34), Vector2(84, -32), Vector2(84, 32), Vector2(-46, 46),
			Vector2(48, 46), Vector2(-20, -48),
			# Bổ sung cây vườn scan thật ngay bên các nhà sàn/nhà vườn xóm làng ven sân
			Vector2(-112, -44), Vector2(-124, -42), Vector2(-110, 44),
			Vector2(-92, 62), Vector2(58, -58), Vector2(88, -54),
		]
		var tf_pac: Array[Transform3D] = []
		for p_uv in pts_pac:
			var w := san_sang_the_gioi((p_uv as Vector2).x, (p_uv as Vector2).y)
			var y := cao_dat(w.x, w.y, 0.7)
			var sc := _rng.randf_range(3.8, 5.8)
			tf_pac.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(w.x, y - 0.12, w.y)))
		_tao_multimesh_4_goc(self, "CayNhietDoiPachiraCC0", m_pachira_b, tf_pac, false, [], 0.38, 175.0, 20.0)

	var m_anth := _trich_mesh_gltf(DIR_PROPS + "anthurium_botany_01/anthurium_botany_01_1k.gltf", 4, true)
	if m_anth:
		var tf_an: Array[Transform3D] = []
		var pts_an := [
			Vector2(-75, -10), Vector2(-75, 10), Vector2(-72, -48), Vector2(-60, -46),
			Vector2(-38, -42), Vector2(38, -42), Vector2(62, -46), Vector2(75, -12),
			Vector2(75, 12), Vector2(-42, 40), Vector2(42, 40), Vector2(-82, -58),
			Vector2(-94, -62), Vector2(-68, -64), Vector2(24, 38), Vector2(-24, 38),
		]
		for p_uv in pts_an:
			var w := san_sang_the_gioi((p_uv as Vector2).x + _rng.randf_range(-1.5, 1.5), (p_uv as Vector2).y + _rng.randf_range(-1.5, 1.5))
			var y := cao_dat(w.x, w.y, 0.7)
			var sc := _rng.randf_range(1.6, 2.5)
			tf_an.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(w.x, y - 0.05, w.y)))
		_tao_multimesh_4_goc(self, "BuiLaRayNhietDoiCC0", m_anth, tf_an, false, [], 0.32, 120.0, 12.0)

	var m_sh3 := _trich_mesh_gltf(DIR_PROPS + "shrub_03/shrub_03_1k.gltf", 2, true)
	if m_sh3:
		var tf_s3: Array[Transform3D] = []
		for i in 48:
			var u := _rng.randf_range(-96.0, 96.0)
			var v := _rng.randf_range(-56.0, 56.0)
			if absf(u) < 77.5 and absf(v) < 33.0:
				continue
			var w := san_sang_the_gioi(u, v)
			var y := cao_dat(w.x, w.y, 0.7)
			if y < 0.30:
				continue
			var sc := _rng.randf_range(1.3, 2.3)
			tf_s3.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(w.x, y - 0.06, w.y)))
		_tao_multimesh_4_goc(self, "BuiCayVenDeCC0", m_sh3, tf_s3, false, [], 0.38, 125.0, 14.0)

	# 8) Cây cổ thụ scan photogrammetry thật (Poly Haven pachira_aquatica_01 biến thể lớn [2, 6] = 20.5k tri) quanh khuôn viên Chùa Khmer!
	var m_ct := _trich_hop_gltf(DIR_CAY + "pachira_aquatica_01/pachira_aquatica_01_1k.gltf", [2, 6], true, true)
	if m_ct == null:
		m_ct = _tao_mesh_cay_nhiet_doi_la(0)
	var vi_tri_cay := [
		Vector2(-60, -64), Vector2(-108, -58), Vector2(-86, -88),
		Vector2(-112, -78), Vector2(-64, -82), Vector2(74, -52),
	]
	var tf_ct: Array[Transform3D] = []
	for idx in vi_tri_cay.size():
		var p_uv: Vector2 = vi_tri_cay[idx]
		var w := san_sang_the_gioi(p_uv.x, p_uv.y)
		var y := cao_dat(w.x, w.y, 0.7)
		var sc := _rng.randf_range(6.4, 8.2)
		tf_ct.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * _rng.randf_range(0.95, 1.15), sc)), Vector3(w.x, y - 0.18, w.y)))
	_tao_multimesh_4_goc(self, "CayCoThuChua", m_ct, tf_ct, not _la_mobile, [], 0.14 if _la_mobile else 0.30, 145.0 if _la_mobile else 210.0, 20.0)


## Tiện ích dựng 1 đoạn thân/cành gỗ thuôn tròn có UV vỏ cây liên tục.
static func _them_doan_canh(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, seg := 6) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.01:
		return
	var y := d / l
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.92 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	var z := x.cross(y)
	for s in seg:
		var a0 := TAU * float(s) / seg
		var a1 := TAU * float(s + 1) / seg
		var n0 := x * cos(a0) + z * sin(a0)
		var n1 := x * cos(a1) + z * sin(a1)
		var p00 := a + n0 * r0; var p10 := a + n1 * r0
		var p01 := b + n0 * r1; var p11 := b + n1 * r1
		var u0 := float(s) / seg; var u1 := float(s + 1) / seg
		st.set_normal(n0); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_normal(n1); st.set_uv(Vector2(u1, l * 0.45)); st.add_vertex(p11)
		st.set_normal(n0); st.set_uv(Vector2(u0, l * 0.45)); st.add_vertex(p01)
		st.set_normal(n0); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_normal(n1); st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p10)
		st.set_normal(n1); st.set_uv(Vector2(u1, l * 0.45)); st.add_vertex(p11)


## Vật liệu vỏ cổ thụ rêu mốc & mục sâu dùng chung cho toàn bộ cây làng, cây khô, khúc gỗ đổ & cành mục.
var _mat_vo_co_thu_cache: ShaderMaterial = null

func _vat_lieu_vo_co_thu() -> ShaderMaterial:
	if _mat_vo_co_thu_cache == null:
		_mat_vo_co_thu_cache = NapMesh.shader_mat("res://thu_tuc/shaders/vo_cay_tinh.gdshader", {
			"vong_thot_not": 0.0,
			"tex_vo_alb": load("res://thu_tuc/pbr/bark_brown_02/diff.jpg"),
			"tex_vo_nor": load("res://thu_tuc/pbr/bark_brown_02/nor.jpg"),
			"tex_vo_rgh": load("res://thu_tuc/pbr/bark_brown_02/rough.jpg"),
			"tex_nhieu": load("res://thu_tuc/pbr/nhieu_bake.png"),
		})
	return _mat_vo_co_thu_cache


## Nấm gỗ mục 3 tầng (bracket/shelf fungi) mọc ngang trên thân cổ thụ mục sâu & khúc gỗ đổ (~36 tri/cụm).
static func _them_nam_go_muc(st: SurfaceTool, pos: Vector3, dir_out: Vector3, r_w := 0.24) -> void:
	var fwd := Vector3(dir_out.x, 0.0, dir_out.z)
	if fwd.length_squared() < 1e-4:
		fwd = Vector3.RIGHT
	fwd = fwd.normalized()
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	var tiers := [
		[Vector3(0.0, 0.0, 0.0), 1.0],
		[Vector3(0.0, 0.11, 0.0) + side * (r_w * 0.45), 0.72],
		[Vector3(0.0, -0.09, 0.0) - side * (r_w * 0.40), 0.65],
	]
	st.set_color(Color(0.46, 0.32, 0.17, 0.0))
	for tr in tiers:
		var o: Vector3 = pos + (tr[0] as Vector3)
		var sc: float = float(tr[1]) * r_w
		var p_in := o - fwd * (sc * 0.25)
		var p_l := o + fwd * (sc * 0.35) - side * sc
		var p_m := o + fwd * (sc * 0.95) + Vector3(0.0, -sc * 0.08, 0.0)
		var p_r := o + fwd * (sc * 0.35) + side * sc
		var top_o := o + fwd * (sc * 0.32) + Vector3(0.0, sc * 0.22, 0.0)
		var bot_o := o + fwd * (sc * 0.28) - Vector3(0.0, sc * 0.14, 0.0)
		for tri in [[top_o, p_m, p_l], [top_o, p_r, p_m], [top_o, p_in, p_r], [top_o, p_l, p_in],
				[bot_o, p_l, p_m], [bot_o, p_m, p_r]]:
			var n := ((tri[2] - tri[0]) as Vector3).cross((tri[1] - tri[0]) as Vector3).normalized()
			for vv in tri:
				st.set_normal(n); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(vv)


## Dựng ống thân/cành/rễ cổ thụ CONG VẶN, KHỐI U CỤC TO, KHÍA GỐC RỄ & HỐC MỤC SÂU 3D (parallel-transport mượt, không khấc gãy!).
static func _ve_nhanh_u_cuc(st: SurfaceTool, start: Vector3, dir: Vector3, dai: float, r0: float, r1: float, segs: int, bend: Vector3, sides := 7, rng_l: RandomNumberGenerator = null, col := Color(0.26, 0.20, 0.15, 0.0), burl_amp := 0.28, flute_amp := 0.20, rot_t := -1.0, rot_ang := 0.0) -> Array[Vector3]:
	var pts: Array[Vector3] = [start]
	var cur := start
	var cur_d := dir.normalized()
	var buoc := dai / float(segs)
	for i in segs:
		var jitter := Vector3.ZERO
		if rng_l:
			jitter = Vector3(rng_l.randf_range(-0.14, 0.14), rng_l.randf_range(-0.07, 0.10), rng_l.randf_range(-0.14, 0.14))
		cur_d = (cur_d + bend * (0.34 / float(segs)) + jitter).normalized()
		cur = cur + cur_d * buoc
		pts.append(cur)

	var ph1 := rng_l.randf_range(0.0, TAU) if rng_l else 1.2
	var ph2 := rng_l.randf_range(0.0, TAU) if rng_l else 2.7
	var rings_p: Array = []
	var rings_c: Array = []
	var ring_v: Array[float] = []
	var prev_t := (pts[1] - pts[0]).normalized()
	var ref := Vector3.FORWARD if absf(prev_t.dot(Vector3.FORWARD)) < 0.90 else Vector3.RIGHT
	var fx := prev_t.cross(ref).normalized()
	var fz := fx.cross(prev_t).normalized()
	var acc_v := 0.0
	for i in pts.size():
		var t_f := float(i) / float(segs)
		var t_vec: Vector3
		if i == 0:
			t_vec = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			t_vec = (pts[i] - pts[i - 1]).normalized()
		else:
			t_vec = (pts[i + 1] - pts[i - 1]).normalized()
		if i > 0:
			acc_v += pts[i].distance_to(pts[i - 1]) * 0.50
			fx = fx - t_vec * fx.dot(t_vec)
			if fx.length_squared() < 1e-4:
				var rf := Vector3.FORWARD if absf(t_vec.dot(Vector3.FORWARD)) < 0.90 else Vector3.RIGHT
				fx = t_vec.cross(rf)
			fx = fx.normalized()
			fz = fx.cross(t_vec).normalized()
		# Phình gốc cổ thụ & gờ u cục tại các đốt phân nhánh
		var base_swell := pow(maxf(0.0, 1.0 - t_f * 2.6), 2.0) * (0.34 if flute_amp > 0.05 else 0.0)
		var rad_base := lerpf(r0, r1, t_f) * (1.0 + base_swell)
		var rp: Array[Vector3] = []
		var rc: Array[Color] = []
		for s in sides:
			var ang := TAU * float(s) / float(sides)
			var nrm := fx * cos(ang) + fz * sin(ang)
			# Khía múi rễ xoắn cổ thụ gần gốc + khối u cục bướu gỗ bất đối xứng to dọc thân!
			var twist := ang + t_f * 1.45
			var flute := cos(twist * 5.0 + ph1) * flute_amp * maxf(0.0, 1.0 - t_f * 1.8)
			var burl1 := maxf(0.0, sin(t_f * PI * 2.3 + ph1) * cos(ang * 2.0 + ph2)) * burl_amp
			var burl2 := maxf(0.0, sin(t_f * PI * 3.8 - ph2) * sin(ang * 3.0 - ph1)) * (burl_amp * 0.65)
			var r_mod := 1.0 + flute + burl1 + burl2
			var c_v := col
			# Hốc mục sâu 3D khoét lõm sâu vào lõi thân tối đen!
			if rot_t > 0.0:
				var dt_r := (t_f - rot_t) / 0.19
				var da_r := atan2(sin(ang - rot_ang), cos(ang - rot_ang)) / 0.78
				var d2 := dt_r * dt_r + da_r * da_r
				if d2 < 1.35:
					var cav := clampf(1.0 - d2 / 1.35, 0.0, 1.0)
					cav = cav * cav
					r_mod = lerpf(r_mod, 0.34, cav)
					c_v = col.lerp(Color(0.04, 0.028, 0.020, 0.0), clampf(cav * 1.45, 0.0, 1.0))
			rp.append(pts[i] + nrm * (rad_base * maxf(r_mod, 0.25)))
			rc.append(c_v)
		rings_p.append(rp)
		rings_c.append(rc)
		ring_v.append(acc_v)

	# Tính pháp tuyến thực tế HƯỚNG RA NGOÀI từ đỉnh đã điêu khắc u cục/hốc mục để nắng bắt sáng rõ khối 3D!
	var rings_n: Array = []
	for i in pts.size():
		var rn: Array[Vector3] = []
		var rp_cur: Array = rings_p[i]
		var rp_prev: Array = rings_p[maxi(0, i - 1)]
		var rp_next: Array = rings_p[mini(pts.size() - 1, i + 1)]
		for s in sides:
			var sp := (s - 1 + sides) % sides
			var sn := (s + 1) % sides
			var tu: Vector3 = (rp_cur[sn] as Vector3) - (rp_cur[sp] as Vector3)
			var tv: Vector3 = (rp_next[s] as Vector3) - (rp_prev[s] as Vector3)
			var rad_out: Vector3 = ((rp_cur[s] as Vector3) - pts[i]).normalized()
			var nm := tv.cross(tu)
			if nm.length_squared() < 1e-6:
				nm = rad_out
			else:
				nm = nm.normalized()
				if nm.dot(rad_out) < 0.0:
					nm = -nm
			rn.append(nm)
		rings_n.append(rn)

	# Chiều tam giác CW nhìn từ ngoài vào (chuẩn mặt trước Godot 4 -> KHÔNG bị lộn trong / backface-cull!)
	for i in segs:
		var rp0: Array = rings_p[i]; var rp1: Array = rings_p[i + 1]
		var rn0: Array = rings_n[i]; var rn1: Array = rings_n[i + 1]
		var rc0: Array = rings_c[i]; var rc1: Array = rings_c[i + 1]
		var v0 := ring_v[i]; var v1 := ring_v[i + 1]
		for s in sides:
			var sn := (s + 1) % sides
			var u0 := float(s) / float(sides); var u1 := float(s + 1) / float(sides)
			st.set_color(rc0[s]); st.set_normal(rn0[s]); st.set_uv(Vector2(u0, v0)); st.add_vertex(rp0[s])
			st.set_color(rc1[sn]); st.set_normal(rn1[sn]); st.set_uv(Vector2(u1, v1)); st.add_vertex(rp1[sn])
			st.set_color(rc1[s]); st.set_normal(rn1[s]); st.set_uv(Vector2(u0, v1)); st.add_vertex(rp1[s])
			st.set_color(rc0[s]); st.set_normal(rn0[s]); st.set_uv(Vector2(u0, v0)); st.add_vertex(rp0[s])
			st.set_color(rc0[sn]); st.set_normal(rn0[sn]); st.set_uv(Vector2(u1, v0)); st.add_vertex(rp0[sn])
			st.set_color(rc1[sn]); st.set_normal(rn1[sn]); st.set_uv(Vector2(u1, v1)); st.add_vertex(rp1[sn])
	# Đậy kín nắp đỉnh ống (tránh đầu thân/cành/khúc gỗ bị rỗng lỗ tròn hở xuyên sáng!)
	var tip_c: Vector3 = pts[segs]
	var tip_n: Vector3 = (pts[segs] - pts[segs - 1]).normalized()
	var top_rp: Array = rings_p[segs]
	var top_rc: Array = rings_c[segs]
	for s in sides:
		var sn := (s + 1) % sides
		st.set_color(top_rc[s]); st.set_normal(tip_n); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(tip_c)
		st.set_color(top_rc[s]); st.set_normal(tip_n); st.set_uv(Vector2(0.2, 0.5)); st.add_vertex(top_rp[s])
		st.set_color(top_rc[sn]); st.set_normal(tip_n); st.set_uv(Vector2(0.8, 0.5)); st.add_vertex(top_rp[sn])
	return pts


## 3 dáng CÂY CỔ THỤ LÀNG KHỔNG LỒ BẢY NÚI (cong vặn, khối u cục to, rễ bạnh sâu, hốc mục đen & nấm gỗ mục!):
## bien_the 0 = Cổ thụ Đa / Xoài già thân to u cục + hốc mục sâu
## bien_the 1 = Cổ thụ Me / Tràm già nghiêng cong chữ S mạnh + cành gãy mục
## bien_the 2 = Cổ thụ Bồ đề / Đa 2 thân khổng lồ xòe rộng u cục rêu mục!
func _tao_mesh_cay_nhiet_doi_la(bien_the := 0) -> ArrayMesh:
	var m := ArrayMesh.new()
	var st0 := SurfaceTool.new()
	st0.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6101 + bien_the * 337
	var VO_GIA := Color(0.28, 0.22, 0.16, 0.0) if bien_the != 1 else Color(0.25, 0.20, 0.15, 0.0)

	# 6-8 rễ bạnh cổ thụ to cắm sâu -1.55 m xuống lòng đất (không bao giờ hở chân trên dốc gồ ghề!)
	var n_roots := 7 if bien_the == 0 else (6 if bien_the == 1 else 8)
	var root_r0 := 0.28 if bien_the != 2 else 0.34
	for ri in n_roots:
		var ra := TAU * float(ri) / float(n_roots) + rng.randf_range(-0.18, 0.18)
		var rd := Vector3(cos(ra), 0.0, sin(ra))
		var r_start := Vector3(rd.x * 0.34, 0.72 + rng.randf_range(-0.10, 0.16), rd.z * 0.34)
		var r_dir := Vector3(rd.x * 0.36, -0.93, rd.z * 0.36).normalized()
		_ve_nhanh_u_cuc(st0, r_start, r_dir, 2.35, root_r0, 0.11, 4, Vector3(-rd.x * 0.45, -1.25, -rd.z * 0.45), 6, null, VO_GIA, 0.22, 0.0)

	var fork_pts: Array[Vector3] = []
	var canopy_center := Vector3(0.0, 6.4, 0.0)
	if bien_the == 0:
		# Dáng 0: Cổ thụ Đa/Xoài thân to u cục mạnh, cong mềm & hốc mục sâu ở thân dưới + nấm gỗ mục
		var t_pts := _ve_nhanh_u_cuc(st0, Vector3(0.0, -1.45, 0.0), Vector3(0.16, 0.98, 0.08), 5.65, 0.96, 0.50, 7, Vector3(-1.05, 0.08, 0.65), 8, rng, VO_GIA, 0.38, 0.30, 0.46, 0.55)
		var mid_t: Vector3 = t_pts[4]
		var top_t: Vector3 = t_pts[t_pts.size() - 1]
		_them_nam_go_muc(st0, t_pts[3] + Vector3(0.45, -0.10, 0.35), Vector3(0.8, 0.0, 0.6), 0.28)
		_them_nam_go_muc(st0, t_pts[2] + Vector3(-0.55, 0.08, -0.25), Vector3(-0.9, 0.0, -0.4), 0.24)
		var b_specs := [
			[mid_t, Vector3(0.75, 0.55, 0.38), 4.2, 0.30, 0.09, Vector3(0.45, 0.40, -0.35)],
			[mid_t + Vector3(0, 0.25, 0), Vector3(-0.78, 0.52, -0.32), 4.0, 0.28, 0.08, Vector3(-0.35, 0.45, 0.40)],
			[top_t, Vector3(0.45, 0.72, -0.58), 4.4, 0.28, 0.08, Vector3(0.30, 0.25, -0.45)],
			[top_t, Vector3(-0.52, 0.70, 0.52), 4.3, 0.26, 0.08, Vector3(-0.45, 0.30, 0.35)],
			[top_t, Vector3(0.08, 0.95, 0.18), 3.6, 0.24, 0.07, Vector3(-0.25, 0.20, -0.25)],
		]
		for sp in b_specs:
			var bp := _ve_nhanh_u_cuc(st0, sp[0] as Vector3, sp[1] as Vector3, float(sp[2]), float(sp[3]), float(sp[4]), 5, sp[5] as Vector3, 6, rng, VO_GIA, 0.26, 0.0)
			fork_pts.append(bp[bp.size() - 1])
			fork_pts.append(bp[3])
		# 2 cành gãy khô mục cụt chìa ra khỏi thân già
		_ve_nhanh_u_cuc(st0, t_pts[3], Vector3(0.86, 0.38, -0.44), 2.15, 0.16, 0.055, 3, Vector3(0.25, -0.25, -0.15), 5, rng, VO_GIA, 0.28, 0.0)
		_ve_nhanh_u_cuc(st0, mid_t, Vector3(-0.72, 0.28, 0.65), 1.85, 0.14, 0.045, 3, Vector3(-0.20, -0.30, 0.25), 5, rng, VO_GIA, 0.24, 0.0)
		canopy_center = top_t + Vector3(0.0, 2.4, 0.0)
	elif bien_the == 1:
		# Dáng 1: Cổ thụ Me/Tràm nghiêng cong chữ S mạnh uốn lượn + hốc mục dọc thân
		var t_pts := _ve_nhanh_u_cuc(st0, Vector3(0.0, -1.45, 0.0), Vector3(0.32, 0.94, -0.14), 6.50, 0.82, 0.42, 7, Vector3(-1.55, 0.15, 0.85), 8, rng, VO_GIA, 0.34, 0.26, 0.40, 2.2)
		var mid_t: Vector3 = t_pts[4]
		var top_t: Vector3 = t_pts[t_pts.size() - 1]
		_them_nam_go_muc(st0, t_pts[3] + Vector3(-0.35, 0.10, 0.35), Vector3(-0.7, 0.0, 0.7), 0.26)
		var b_specs := [
			[mid_t, Vector3(-0.72, 0.60, 0.42), 4.0, 0.26, 0.08, Vector3(-0.45, 0.45, 0.30)],
			[top_t, Vector3(0.70, 0.64, 0.34), 4.3, 0.25, 0.07, Vector3(0.40, 0.35, -0.35)],
			[top_t, Vector3(-0.48, 0.75, -0.52), 4.1, 0.24, 0.07, Vector3(-0.30, 0.30, -0.40)],
			[top_t, Vector3(0.25, 0.86, -0.45), 3.8, 0.22, 0.06, Vector3(0.20, 0.25, -0.30)],
			[top_t, Vector3(-0.12, 0.92, 0.36), 3.5, 0.20, 0.06, Vector3(-0.25, 0.25, 0.35)],
		]
		for sp in b_specs:
			var bp := _ve_nhanh_u_cuc(st0, sp[0] as Vector3, sp[1] as Vector3, float(sp[2]), float(sp[3]), float(sp[4]), 5, sp[5] as Vector3, 6, rng, VO_GIA, 0.24, 0.0)
			fork_pts.append(bp[bp.size() - 1])
			fork_pts.append(bp[3])
		# Cành khô trơ lá gãy mục vươn khỏi tán
		_ve_nhanh_u_cuc(st0, mid_t, Vector3(0.84, 0.44, -0.40), 2.55, 0.15, 0.032, 4, Vector3(0.35, -0.20, -0.25), 5, rng, VO_GIA, 0.22, 0.0)
		canopy_center = top_t + Vector3(0.0, 2.3, 0.0)
	else:
		# Dáng 2: Cổ thụ khổng lồ 2 thân chẻ cong xoắn u cục to + hốc mục sâu đen + 3 cụm nấm gỗ mục!
		var base_pts := _ve_nhanh_u_cuc(st0, Vector3(0.0, -1.45, 0.0), Vector3(0.06, 0.99, -0.05), 3.45, 1.14, 0.76, 5, Vector3(0.35, 0.0, -0.25), 8, rng, VO_GIA, 0.42, 0.34, 0.56, 1.1)
		var split_p: Vector3 = base_pts[base_pts.size() - 1]
		_them_nam_go_muc(st0, base_pts[3] + Vector3(0.58, 0.0, 0.38), Vector3(0.85, 0.0, 0.52), 0.30)
		_them_nam_go_muc(st0, base_pts[2] + Vector3(-0.62, 0.12, -0.35), Vector3(-0.85, 0.0, -0.52), 0.26)
		var tr_a := _ve_nhanh_u_cuc(st0, split_p, Vector3(0.52, 0.82, 0.24), 4.10, 0.56, 0.24, 5, Vector3(0.55, 0.25, -0.45), 7, rng, VO_GIA, 0.34, 0.12)
		var tr_b := _ve_nhanh_u_cuc(st0, split_p, Vector3(-0.56, 0.78, -0.28), 3.85, 0.52, 0.22, 5, Vector3(-0.50, 0.30, 0.45), 7, rng, VO_GIA, 0.32, 0.12)
		var top_a: Vector3 = tr_a[tr_a.size() - 1]
		var top_b: Vector3 = tr_b[tr_b.size() - 1]
		var b_specs := [
			[top_a, Vector3(0.75, 0.55, -0.35), 3.8, 0.24, 0.07, Vector3(0.45, 0.20, -0.30)],
			[top_a, Vector3(0.28, 0.76, 0.62), 3.6, 0.22, 0.07, Vector3(0.20, 0.30, 0.40)],
			[top_b, Vector3(-0.78, 0.54, 0.38), 3.8, 0.24, 0.07, Vector3(-0.45, 0.20, 0.35)],
			[top_b, Vector3(-0.32, 0.75, -0.60), 3.5, 0.22, 0.06, Vector3(-0.20, 0.30, -0.35)],
			[split_p, Vector3(0.05, 0.92, -0.36), 4.2, 0.26, 0.07, Vector3(-0.15, 0.25, -0.30)],
		]
		for sp in b_specs:
			var bp := _ve_nhanh_u_cuc(st0, sp[0] as Vector3, sp[1] as Vector3, float(sp[2]), float(sp[3]), float(sp[4]), 4, sp[5] as Vector3, 6, rng, VO_GIA, 0.26, 0.0)
			fork_pts.append(bp[bp.size() - 1])
			fork_pts.append(bp[2])
		# Cành khô mục cụt trên thân lớn + 5 rễ khí sinh rủ dài đặc trưng cổ thụ Đa / Bồ đề chùa Khmer An Giang!
		_ve_nhanh_u_cuc(st0, tr_b[2], Vector3(-0.85, 0.35, -0.42), 2.1, 0.16, 0.048, 3, Vector3(-0.30, -0.25, -0.20), 5, rng, VO_GIA, 0.25, 0.0)
		var ar_anchors := [
			tr_a[3] + Vector3(0.45, -0.1, 0.25), tr_a[4] + Vector3(0.75, -0.1, -0.35),
			tr_b[3] + Vector3(-0.55, -0.1, 0.22), tr_b[4] + Vector3(-0.65, -0.1, -0.40),
			split_p + Vector3(0.15, 0.2, -0.35),
		]
		for ar_p in ar_anchors:
			var ar_len := rng.randf_range(2.6, 4.1)
			_ve_nhanh_u_cuc(st0, ar_p as Vector3, Vector3(rng.randf_range(-0.08, 0.08), -0.99, rng.randf_range(-0.08, 0.08)).normalized(), ar_len, 0.055, 0.020, 4, Vector3(rng.randf_range(-0.22, 0.22), -0.2, rng.randf_range(-0.22, 0.22)), 4, null, Color(0.24, 0.18, 0.13, 0.0), 0.0, 0.0)
		canopy_center = (top_a + top_b) * 0.5 + Vector3(0.0, 2.0, 0.0)

	st0.generate_tangents()
	st0.set_material(_vat_lieu_vo_co_thu())
	st0.index()
	st0.commit(m)

	# Tán lá cổ thụ xé nhành sắc nét dùng la_cay_nhiet_doi.png (3 lớp thẻ mảnh giao chéo tại mỗi chạc cành -> rìa tán thoáng nhẹ, hết khối tròn bệt!)
	var st1 := SurfaceTool.new()
	st1.begin(Mesh.PRIMITIVE_TRIANGLES)
	for fi in fork_pts.size():
		var cp: Vector3 = fork_pts[fi] + Vector3(0.0, rng.randf_range(0.10, 0.65), 0.0)
		var rw := rng.randf_range(1.75, 2.55) * (1.10 if bien_the == 2 else 1.0)
		var rh := rng.randf_range(1.65, 2.35)
		var yaw0 := float(fi) * 1.37 + rng.randf_range(-0.35, 0.35)
		for cr in 3:
			var b := Basis(Vector3.UP, yaw0 + float(cr) * 1.05) * Basis(Vector3.RIGHT, rng.randf_range(-0.42, 0.45))
			var rx := b.x * rw
			var ry := b.y * (rh * 0.5)
			var p0 := cp - rx - ry; var p1 := cp + rx - ry
			var p2 := cp - rx + ry; var p3 := cp + rx + ry
			for v in [[p0, Vector2(0, 1)], [p2, Vector2(0, 0)], [p3, Vector2(1, 0)],
					[p0, Vector2(0, 1)], [p3, Vector2(1, 0)], [p1, Vector2(1, 1)]]:
				var vp: Vector3 = v[0]
				var n_sph := (vp - canopy_center).normalized().lerp(Vector3.UP, 0.45).normalized()
				st1.set_normal(n_sph)
				st1.set_uv(v[1])
				st1.add_vertex(vp)
	st1.generate_tangents()
	var mau_c := Vector3(0.56, 0.64, 0.40) if bien_the == 0 else (Vector3(0.68, 0.64, 0.34) if bien_the == 1 else Vector3(0.52, 0.58, 0.35))
	var mat1 := NapMesh.shader_mat("res://thu_tuc/shaders/tan_la_card.gdshader", {
		"tex_la": load(DIR_CAY + "thu_tuc/la_cay_nhiet_doi.png"),
		"tex_nor": load(DIR_CAY + "thu_tuc/tan_cay_xa_nor.png"),
		"mau_tan": mau_c,
		"nguong_cat": 0.48,
		"gio": 1.0,
	})
	st1.set_material(mat1)
	st1.index()
	st1.commit(m)
	return m


## Tiện ích dựng nhánh cây uốn cong tự nhiên nhiều khúc (hết dáng thanh thẳng thô cứng!), trả về danh sách điểm dọc nhánh.
## Dựng ống thân/cành/rễ cong LIỀN MẠCH (khung vòng đỉnh chia sẻ liên tục & UV chạy liền -> KHÔNG khấc gãy hay đường cắt ngang!).
static func _ve_nhanh_cong(st: SurfaceTool, start: Vector3, dir: Vector3, dai: float, r0: float, r1: float, segs: int, bend: Vector3, sides := 6, rng_l: RandomNumberGenerator = null, col := Color(0.28, 0.22, 0.17, 0.0)) -> Array[Vector3]:
	var pts: Array[Vector3] = [start]
	var cur := start
	var cur_d := dir.normalized()
	var buoc := dai / float(segs)
	for i in segs:
		var jitter := Vector3.ZERO
		if rng_l:
			jitter = Vector3(rng_l.randf_range(-0.12, 0.12), rng_l.randf_range(-0.07, 0.10), rng_l.randf_range(-0.12, 0.12))
		cur_d = (cur_d + bend * (0.28 / float(segs)) + jitter).normalized()
		cur = cur + cur_d * buoc
		pts.append(cur)

	# Tính khung pháp tuyến trượt song song (parallel transport) cho từng vòng đỉnh để ống cong mượt tuyệt đối
	var rings_p: Array = []
	var rings_n: Array = []
	var ring_v: Array[float] = []
	var prev_t := (pts[1] - pts[0]).normalized()
	var ref := Vector3.FORWARD if absf(prev_t.dot(Vector3.FORWARD)) < 0.90 else Vector3.RIGHT
	var fx := prev_t.cross(ref).normalized()
	var fz := fx.cross(prev_t).normalized()
	var acc_v := 0.0
	for i in pts.size():
		var t_vec: Vector3
		if i == 0:
			t_vec = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			t_vec = (pts[i] - pts[i - 1]).normalized()
		else:
			t_vec = (pts[i + 1] - pts[i - 1]).normalized()
		if i > 0:
			acc_v += pts[i].distance_to(pts[i - 1]) * 0.48
			fx = (fx - t_vec * fx.dot(t_vec))
			if fx.length_squared() < 1e-4:
				var rf := Vector3.FORWARD if absf(t_vec.dot(Vector3.FORWARD)) < 0.90 else Vector3.RIGHT
				fx = t_vec.cross(rf)
			fx = fx.normalized()
			fz = fx.cross(t_vec).normalized()
		var rad := lerpf(r0, r1, float(i) / float(segs))
		var rp: Array[Vector3] = []
		var rn: Array[Vector3] = []
		for s in sides:
			var ang := TAU * float(s) / float(sides)
			var nrm := fx * cos(ang) + fz * sin(ang)
			rp.append(pts[i] + nrm * rad)
			rn.append(nrm)
		rings_p.append(rp)
		rings_n.append(rn)
		ring_v.append(acc_v)

	st.set_color(col)
	for i in segs:
		var rp0: Array = rings_p[i]
		var rp1: Array = rings_p[i + 1]
		var rn0: Array = rings_n[i]
		var rn1: Array = rings_n[i + 1]
		var v0 := ring_v[i]
		var v1 := ring_v[i + 1]
		for s in sides:
			var sn := (s + 1) % sides
			var u0 := float(s) / float(sides)
			var u1 := float(s + 1) / float(sides)
			st.set_normal(rn0[s]); st.set_uv(Vector2(u0, v0)); st.add_vertex(rp0[s])
			st.set_normal(rn1[s]); st.set_uv(Vector2(u0, v1)); st.add_vertex(rp1[s])
			st.set_normal(rn1[sn]); st.set_uv(Vector2(u1, v1)); st.add_vertex(rp1[sn])
			st.set_normal(rn0[s]); st.set_uv(Vector2(u0, v0)); st.add_vertex(rp0[s])
			st.set_normal(rn1[sn]); st.set_uv(Vector2(u1, v1)); st.add_vertex(rp1[sn])
			st.set_normal(rn0[sn]); st.set_uv(Vector2(u1, v0)); st.add_vertex(rp0[sn])
	return pts


## 2 dáng CÂY CỔ THỤ KHÔ MỤC SÂU KHỔNG LỒ (cong vặn, khối u cục to, hốc mục đen 3D, nấm gỗ mục, rễ cắm sâu -1.50 m!):
## bien_the 0 = Cổ thụ khô mục rỗng thân (thân to u cục, 6 cành chính cong vặn khẳng khiu)
## bien_the 1 = Cổ thụ gãy mục nghiêng vặn (ngọn gãy rỗng đen kịt, nghiêng mạnh đón gió, cành gãy mục)
func _tao_mesh_cay_kho_gia(bien_the := 0) -> ArrayMesh:
	var m := ArrayMesh.new()
	var st0 := SurfaceTool.new()
	st0.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4077 + bien_the * 521
	var VO_GIA := Color(0.25, 0.19, 0.14, 0.0) if bien_the == 0 else Color(0.22, 0.17, 0.12, 0.0)

	# 6 rễ bạnh to ôm chắc gốc thân (y=+0.62) cắm thẳng sâu xuống đất (-1.50 m, bán kính <= 0.62 m -> 0 đầu rễ hở!)
	for ri in 6:
		var ra := TAU * float(ri) / 6.0 + rng.randf_range(-0.18, 0.18)
		var rd := Vector3(cos(ra), 0.0, sin(ra))
		var r_start := Vector3(rd.x * 0.22, 0.64, rd.z * 0.22)
		var r_dir := Vector3(rd.x * 0.28, -0.96, rd.z * 0.28).normalized()
		_ve_nhanh_u_cuc(st0, r_start, r_dir, 2.05, 0.26, 0.10, 4, Vector3(-rd.x * 0.45, -1.25, -rd.z * 0.45), 6, null, VO_GIA, 0.22, 0.0)

	var leaf_anchors: Array[Vector3] = []
	if bien_the == 0:
		# Dáng 0: Cổ thụ khô mục thân to u cục (r0=0.82 -> 0.36 m) + hốc rỗng mục sâu + 2 cụm nấm gỗ
		var trunk_pts := _ve_nhanh_u_cuc(st0, Vector3(0.0, -1.45, 0.0), Vector3(0.18, 0.98, 0.06), 5.85, 0.82, 0.36, 7, Vector3(-1.35, 0.05, 0.72), 8, rng, VO_GIA, 0.42, 0.32, 0.46, 0.85)
		var mid_t: Vector3 = trunk_pts[4]
		var top_t: Vector3 = trunk_pts[trunk_pts.size() - 1]
		_them_nam_go_muc(st0, trunk_pts[3] + Vector3(0.36, 0.0, 0.28), Vector3(0.8, 0.0, 0.6), 0.26)
		_them_nam_go_muc(st0, trunk_pts[2] + Vector3(-0.42, 0.12, -0.22), Vector3(-0.85, 0.0, -0.45), 0.22)
		var bough_specs := [
			[mid_t, Vector3(0.76, 0.56, 0.34), 3.6, 0.22, Vector3(0.40, 0.55, -0.35)],
			[mid_t + Vector3(0, 0.35, 0), Vector3(-0.74, 0.55, -0.38), 3.3, 0.20, Vector3(-0.35, 0.45, 0.35)],
			[top_t, Vector3(-0.66, 0.66, 0.44), 3.8, 0.20, Vector3(-0.45, 0.50, 0.25)],
			[top_t, Vector3(0.62, 0.70, -0.46), 3.6, 0.19, Vector3(0.38, 0.45, -0.30)],
			[top_t, Vector3(-0.22, 0.78, -0.64), 3.2, 0.17, Vector3(0.28, 0.35, -0.35)],
			[top_t, Vector3(0.18, 0.92, 0.34), 3.4, 0.17, Vector3(-0.25, 0.25, 0.38)],
		]
		for bi in bough_specs.size():
			var sp: Array = bough_specs[bi]
			var b_dir0 := (sp[1] as Vector3).normalized()
			# Cắm gốc cành lồng sâu -0.22 m vào lõi thân để chạc cành liền khối, không bị rời hay dính mép!
			var b_pts := _ve_nhanh_u_cuc(st0, (sp[0] as Vector3) - b_dir0 * 0.22, b_dir0, float(sp[2]), float(sp[3]), 0.048, 5, (sp[4] as Vector3) * 1.45, 6, rng, VO_GIA, 0.26, 0.0)
			var b_dir := ((b_pts[b_pts.size() - 1] - b_pts[0]) as Vector3).normalized()
			var side := b_dir.cross(Vector3.UP)
			if side.length_squared() < 0.02:
				side = Vector3.RIGHT
			side = side.normalized()
			for sub in 2:
				var anchor: Vector3 = b_pts[mini(sub + 2, b_pts.size() - 1)]
				var sgn := 1.0 if (sub % 2 == 0) else -1.0
				var sub_dir := (b_dir * 0.65 + side * (0.62 * sgn) + Vector3(0.0, 0.42, 0.0)).normalized()
				var s_pts := _ve_nhanh_u_cuc(st0, anchor, sub_dir, rng.randf_range(1.35, 2.05), 0.072, 0.014, 3, Vector3(0.0, 0.40, 0.0), 4, rng, VO_GIA, 0.18, 0.0)
				var twig_a: Vector3 = s_pts[1]
				var twig_d := (sub_dir * 0.5 - side * (0.65 * sgn) + Vector3(0.0, 0.55, 0.0)).normalized()
				_ve_nhanh_u_cuc(st0, twig_a, twig_d, rng.randf_range(0.68, 1.10), 0.032, 0.008, 2, Vector3(0.0, 0.35, 0.0), 3, rng, VO_GIA, 0.0, 0.0)
				if bi >= 2 and sub == 1:
					leaf_anchors.append(s_pts[s_pts.size() - 1])
	else:
		# Dáng 1: Cổ thụ nghiêng cong vặn gãy mục ngọn rỗng (r0=0.88 -> 0.42 m, uốn cong mạnh + 3 cụm nấm gỗ mục!)
		var trunk_pts := _ve_nhanh_u_cuc(st0, Vector3(0.0, -1.45, 0.0), Vector3(0.34, 0.93, 0.14), 5.10, 0.88, 0.42, 7, Vector3(1.85, -0.35, 0.95), 8, rng, VO_GIA, 0.46, 0.34, 0.54, 2.4)
		var mid_t: Vector3 = trunk_pts[4]
		var top_t: Vector3 = trunk_pts[trunk_pts.size() - 1]
		# Đầu thân gãy rỗng đen kịt
		_ve_nhanh_u_cuc(st0, top_t - Vector3(0.0, 0.25, 0.0), Vector3(0.45, 0.85, 0.25), 0.72, 0.34, 0.18, 2, Vector3(0.1, 0.0, 0.1), 6, null, Color(0.05, 0.035, 0.025, 0.0), 0.25, 0.0)
		_them_nam_go_muc(st0, trunk_pts[2] + Vector3(0.48, 0.05, -0.28), Vector3(0.85, 0.0, -0.50), 0.28)
		_them_nam_go_muc(st0, trunk_pts[4] + Vector3(-0.36, 0.0, 0.36), Vector3(-0.70, 0.0, 0.70), 0.24)
		_them_nam_go_muc(st0, trunk_pts[5] + Vector3(0.32, -0.05, 0.28), Vector3(0.75, 0.0, 0.65), 0.22)
		var bough_specs := [
			[mid_t, Vector3(-0.78, 0.58, 0.36), 3.7, 0.23, Vector3(-0.45, 0.40, 0.35)],
			[trunk_pts[5], Vector3(0.74, 0.48, -0.44), 3.9, 0.22, Vector3(0.50, 0.25, -0.35)],
			[top_t, Vector3(0.45, 0.62, 0.65), 3.2, 0.18, Vector3(0.35, 0.20, 0.40)],
			[top_t, Vector3(-0.38, 0.74, -0.55), 3.0, 0.16, Vector3(-0.25, 0.30, -0.35)],
		]
		for bi in bough_specs.size():
			var sp: Array = bough_specs[bi]
			var b_dir0 := (sp[1] as Vector3).normalized()
			var b_pts := _ve_nhanh_u_cuc(st0, (sp[0] as Vector3) - b_dir0 * 0.22, b_dir0, float(sp[2]), float(sp[3]), 0.046, 5, (sp[4] as Vector3) * 1.45, 6, rng, VO_GIA, 0.28, 0.0)
			var b_dir := ((b_pts[b_pts.size() - 1] - b_pts[0]) as Vector3).normalized()
			var side := b_dir.cross(Vector3.UP)
			if side.length_squared() < 0.02:
				side = Vector3.RIGHT
			side = side.normalized()
			for sub in 2:
				var anchor: Vector3 = b_pts[mini(sub + 2, b_pts.size() - 1)]
				var sgn := 1.0 if (sub % 2 == 0) else -1.0
				var sub_dir := (b_dir * 0.60 + side * (0.65 * sgn) + Vector3(0.0, 0.38, 0.0)).normalized()
				var s_pts := _ve_nhanh_u_cuc(st0, anchor, sub_dir, rng.randf_range(1.25, 1.85), 0.068, 0.015, 3, Vector3(0.0, 0.30, 0.0), 4, rng, VO_GIA, 0.20, 0.0)
				if bi == 0 and sub == 1:
					leaf_anchors.append(s_pts[s_pts.size() - 1])

	st0.generate_tangents()
	st0.set_material(_vat_lieu_vo_co_thu())
	st0.index()
	st0.commit(m)

	# Vài chùm lá úa vàng khô lưa thưa còn sót trên đầu cành cao
	var st1 := SurfaceTool.new()
	st1.begin(Mesh.PRIMITIVE_TRIANGLES)
	for li in leaf_anchors.size():
		var c_pos: Vector3 = leaf_anchors[li]
		var r_w := rng.randf_range(1.15, 1.55)
		var h_c := rng.randf_range(1.10, 1.45)
		var yaw_c := float(li) * 1.45
		for cr in 2:
			var b := Basis(Vector3.UP, yaw_c + float(cr) * 1.35) * Basis(Vector3.RIGHT, 0.20)
			var rx := b.x * r_w
			var ry := b.y * (h_c * 0.5)
			var q0 := c_pos - rx - ry; var q1 := c_pos + rx - ry
			var q2 := c_pos - rx + ry; var q3 := c_pos + rx + ry
			for v in [[q0, Vector2(0, 1)], [q2, Vector2(0, 0)], [q3, Vector2(1, 0)],
					[q0, Vector2(0, 1)], [q3, Vector2(1, 0)], [q1, Vector2(1, 1)]]:
				st1.set_normal(Vector3.UP)
				st1.set_uv(v[1])
				st1.add_vertex(v[0])
	st1.generate_tangents()
	var mat1 := StandardMaterial3D.new()
	mat1.albedo_color = Color(0.62, 0.50, 0.24)
	mat1.albedo_texture = load(DIR_CAY + "thu_tuc/la_cay_nhiet_doi.png")
	mat1.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat1.alpha_scissor_threshold = 0.44
	mat1.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat1.roughness = 0.92
	mat1.backlight_enabled = true
	mat1.backlight = Color(0.22, 0.17, 0.06)
	st1.set_material(mat1)
	st1.index()
	st1.commit(m)
	return m


## Lũy tre làng Nam Bộ già cỗi (12 thân tre uốn cong vòng cung rủ mạnh liền mạch + 2 thân gãy mục vàng + chùm lá tre rủ già).
func _tao_mesh_luy_tre() -> ArrayMesh:
	var m := ArrayMesh.new()
	var st_th := SurfaceTool.new()
	st_th.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_la := SurfaceTool.new()
	st_la.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var canopy_c := Vector3(0.0, 5.4, 0.0)
	var n_culms := 8 if _la_mobile else 12
	var n_sub_la := 3 if _la_mobile else 4
	for i in n_culms:
		var ang := TAU * float(i) / float(n_culms) + rng.randf_range(-0.22, 0.22)
		var rad_goc := rng.randf_range(0.18, 0.95)
		var cao := rng.randf_range(7.2, 10.6)
		var d2 := Vector3(cos(ang), 0.0, sin(ang))
		var la_gay := (i == 3 or i == 9)
		var p_start := d2 * rad_goc + Vector3(0, -0.75, 0)
		var dir0 := (Vector3(0.0, 1.0, 0.0) + d2 * rng.randf_range(0.08, 0.20)).normalized()
		# Thân tre uốn cong vòng cung vươn lên mềm mại (không gãy ngang cứng như que ngang!)
		var bend_v := d2 * rng.randf_range(1.45, 2.35) + Vector3(0.0, -0.25, 0.0)
		var col_t := Color(0.54, 0.44, 0.24) if (la_gay or i % 3 == 0) else Color(0.46, 0.46, 0.27)
		var pts := _ve_nhanh_u_cuc(st_th, p_start, dir0, cao * (0.45 if la_gay else 1.0), 0.068, 0.036 if la_gay else 0.016, 5 if _la_mobile else 6, bend_v, 4 if _la_mobile else 5, null, col_t, 0.0, 0.0)
		if la_gay:
			continue
		for sub in n_sub_la:
			var idx_p := mini(2 + sub, pts.size() - 1)
			var c: Vector3 = pts[idx_p] + d2 * 0.22 + Vector3(0.0, -0.22, 0.0)
			var ksc := rng.randf_range(0.75, 1.08)
			var w := (1.12 + 0.14 * float(sub)) * ksc
			var h := (1.28 + 0.16 * float(sub)) * ksc
			for cr in 2:
				var b := Basis(Vector3.UP, ang + cr * 1.45 + rng.randf_range(-0.42, 0.42)) \
					* Basis(Vector3.RIGHT, rng.randf_range(0.38, 0.78)) \
					* Basis(Vector3.FORWARD, rng.randf_range(-0.35, 0.35))
				var rx := b.x * (w * 0.5)
				var ry := b.y * (h * 0.5)
				var q0 := c - rx - ry; var q1 := c + rx - ry
				var q2 := c - rx + ry; var q3 := c + rx + ry
				for v in [[q0, Vector2(0, 1)], [q2, Vector2(0, 0)], [q3, Vector2(1, 0)],
						[q0, Vector2(0, 1)], [q3, Vector2(1, 0)], [q1, Vector2(1, 1)]]:
					var vp: Vector3 = v[0]
					st_la.set_normal((vp - canopy_c).normalized().lerp(Vector3.UP, 0.55).normalized())
					st_la.set_uv(v[1])
					st_la.add_vertex(vp)
	st_th.generate_tangents()
	var mat_th := StandardMaterial3D.new()
	mat_th.vertex_color_use_as_albedo = true
	mat_th.albedo_color = Color(0.85, 0.80, 0.62)
	mat_th.albedo_texture = load("res://assets/map/pbr_acg/tre_acg/color.jpg")
	mat_th.normal_enabled = true
	mat_th.normal_texture = load("res://assets/map/pbr_acg/tre_acg/nor_gl.jpg")
	mat_th.roughness_texture = load("res://assets/map/pbr_acg/tre_acg/rough.jpg")
	mat_th.roughness = 0.92
	st_th.set_material(mat_th)
	st_th.index()
	st_th.commit(m)

	st_la.generate_tangents()
	var mat_la := NapMesh.shader_mat("res://thu_tuc/shaders/tan_la_card.gdshader", {
		"tex_la": load(DIR_CAY + "thu_tuc/la_tre.png"),
		"tex_nor": load(DIR_CAY + "thu_tuc/la_tre_nor.png"),
		"mau_tan": Vector3(0.62, 0.66, 0.42),
		"nguong_cat": 0.44,
		"gio": 1.15,
	})
	st_la.set_material(mat_la)
	st_la.index()
	st_la.commit(m)
	return m


# ------------------------------------------------------------------ 6. CÂY LÀNG (TÁN LÁ CẮT ALPHA), HÀNG CÂY XA & NHÀ SÀN

func _tao_mesh_cay_xa() -> ArrayMesh:
	return _tao_mesh_cay_nhiet_doi_la()


func _them_cau_thap(st: SurfaceTool, c: Vector3, r: float, col: Color) -> void:
	var rings := 3
	var seg := 6
	for i in rings:
		var a0 := PI * float(i) / rings - PI * 0.5
		var a1 := PI * float(i + 1) / rings - PI * 0.5
		for j in seg:
			var b0 := TAU * float(j) / seg
			var b1 := TAU * float(j + 1) / seg
			var d00 := Vector3(cos(a0) * cos(b0), sin(a0) * 0.82, cos(a0) * sin(b0))
			var d10 := Vector3(cos(a1) * cos(b0), sin(a1) * 0.82, cos(a1) * sin(b0))
			var d11 := Vector3(cos(a1) * cos(b1), sin(a1) * 0.82, cos(a1) * sin(b1))
			var d01 := Vector3(cos(a0) * cos(b1), sin(a0) * 0.82, cos(a0) * sin(b1))
			var p00 := c + d00 * r; var p10 := c + d10 * r; var p11 := c + d11 * r; var p01 := c + d01 * r
			st.set_color(col)
			for v in [[p00, d00], [p11, d11], [p10, d10], [p00, d00], [p01, d01], [p11, d11]]:
				st.set_normal((v[1] as Vector3).normalized())
				st.add_vertex(v[0])


## Cây làng tầm xa siêu nhẹ (~16 tam giác/cây: thân 4 cạnh + 4 thẻ tán cắt chéo) -> tiết kiệm ~105k tam giác!
func _tao_mesh_cay_lang_xa_nhe() -> ArrayMesh:
	var m := ArrayMesh.new()
	var st0 := SurfaceTool.new()
	st0.begin(Mesh.PRIMITIVE_TRIANGLES)
	_them_doan_canh(st0, Vector3(0, -0.2, 0), Vector3(0.08, 3.6, 0.0), 0.42, 0.24, 4)
	var mat0 := StandardMaterial3D.new()
	mat0.albedo_color = Color(0.42, 0.36, 0.29)
	mat0.roughness = 0.96
	st0.set_material(mat0)
	st0.index()
	st0.commit(m)

	var st1 := SurfaceTool.new()
	st1.begin(Mesh.PRIMITIVE_TRIANGLES)
	var canopy_center := Vector3(0.0, 5.8, 0.0)
	for i in 4:
		var b := Basis(Vector3.UP, float(i) * PI * 0.25) * Basis(Vector3.RIGHT, 0.10 if i % 2 == 0 else -0.10)
		var rx := b.x * 4.5
		var ry := b.y * 2.85
		var c := canopy_center + Vector3(0.0, 0.25 if i % 2 == 0 else -0.15, 0.0)
		var p0 := c - rx - ry; var p1 := c + rx - ry
		var p2 := c - rx + ry; var p3 := c + rx + ry
		for v in [[p0, Vector2(0, 1)], [p2, Vector2(0, 0)], [p3, Vector2(1, 0)],
				[p0, Vector2(0, 1)], [p3, Vector2(1, 0)], [p1, Vector2(1, 1)]]:
			var vp: Vector3 = v[0]
			st1.set_normal((vp - canopy_center).normalized().lerp(Vector3.UP, 0.5).normalized())
			st1.set_uv(v[1])
			st1.add_vertex(vp)
	var mat1 := StandardMaterial3D.new()
	mat1.albedo_color = Color(0.70, 0.76, 0.56)
	mat1.albedo_texture = load(DIR_CAY + "thu_tuc/tan_cay_xa.png")
	mat1.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat1.alpha_scissor_threshold = 0.38
	mat1.roughness = 0.88
	mat1.cull_mode = BaseMaterial3D.CULL_DISABLED
	if _la_mobile:
		mat1.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	st1.set_material(mat1)
	st1.index()
	st1.commit(m)
	return m


func _tao_cay_lang_va_hang_cay_xa() -> void:
	var m_gan := [_tao_mesh_cay_nhiet_doi_la(0), _tao_mesh_cay_nhiet_doi_la(1), _tao_mesh_cay_nhiet_doi_la(2)]
	var m_xa: ArrayMesh = _tao_mesh_cay_lang_xa_nhe()

	var tfs_gan := [[], [], []]
	var tfs_xa: Array[Transform3D] = []
	var ds_cay: Array = _meta.cay
	var buoc := maxi(1, ds_cay.size() / (680 if _la_mobile else 1600))
	for i in range(0, ds_cay.size(), buoc):
		var c: Array = ds_cay[i]
		var x := float(c[0])
		var y := float(c[1])
		var z := float(c[2])
		var sc := float(c[3])
		var k := int(c[4]) % 3
		var uv_s := the_gioi_sang_san(x, z)
		if absf(uv_s.x) < 92.0 and absf(uv_s.y) < 50.0:
			continue
		var kc := Vector2(x, z).length()
		if kc > 1420.0:
			continue
		if kc < 650.0:
			var yc := cao_dat(x, z, y)
			y = minf(yc, minf(cao_dat(x - 0.9, z, yc), cao_dat(x + 0.9, z, yc)))
		var b := Basis(Vector3.UP, float(i) * 1.618).scaled(Vector3.ONE * (sc * 1.24))
		var tf := Transform3D(b, Vector3(x, y - 0.18, z))
		if kc < (95.0 if _la_mobile else 220.0):
			tfs_gan[k].append(tf)
		else:
			tfs_xa.append(tf)

	# 12 cây cổ thụ điểm nhấn khổng lồ cong u cục to quanh gò chùa, xóm nhà mái ngói & ven đê xa (né mặt tiền Chùa Bắc & nền nhà!)
	var hero_co_thu := [
		[Vector2(-54.0, -54.0), 0, 1.28], [Vector2(-108.0, -60.0), 2, 1.38],
		[Vector2(-68.0, -94.0), 1, 1.32], [Vector2(-102.0, -88.0), 2, 1.42],
		[Vector2(26.0, -64.0), 0, 1.24], [Vector2(54.0, -68.0), 2, 1.30],
		[Vector2(86.0, -66.0), 1, 1.26], [Vector2(-110.0, -20.0), 2, 1.35],
		[Vector2(-110.0, 28.0), 1, 1.28], [Vector2(98.0, -40.0), 0, 1.25],
		[Vector2(86.0, 52.0), 2, 1.32], [Vector2(-74.0, 54.0), 0, 1.28],
	]
	for hc_it in hero_co_thu:
		var uv_h: Vector2 = hc_it[0]
		var kh: int = int(hc_it[1]) % 3
		var sch: float = float(hc_it[2])
		var w := san_sang_the_gioi(uv_h.x, uv_h.y)
		var yc := cao_dat(w.x, w.y, 0.7)
		var y_min_h := minf(yc, minf(minf(cao_dat(w.x - 1.0, w.y, yc), cao_dat(w.x + 1.0, w.y, yc)), minf(cao_dat(w.x, w.y - 1.0, yc), cao_dat(w.x, w.y + 1.0, yc))))
		var bh := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sch)
		tfs_gan[kh].append(Transform3D(bh, Vector3(w.x, y_min_h - 0.16, w.y)))

	for k in 3:
		if not tfs_gan[k].is_empty():
			var arr: Array[Transform3D] = []
			arr.assign(tfs_gan[k])
			_tao_multimesh_4_goc(self, "CayLangGan_%d" % k, m_gan[k], arr, false, [], 0.36 if _la_mobile else 0.72, 195.0 if _la_mobile else 310.0, 24.0 if _la_mobile else 28.0)
	if not tfs_xa.is_empty():
		_tao_multimesh_4_goc(self, "CayLangXa", m_xa, tfs_xa, false, [], 1.0, 1150.0, 120.0)

	# Lũy tre làng Nam Bộ (30 cụm uốn cong vồng già cỗi quanh xóm nhà, góc sân chùa & ven bờ kênh)
	var m_tre := _tao_mesh_luy_tre()
	var pts_tre := [
		Vector2(-114, -48), Vector2(-106, -86), Vector2(-60, -90), Vector2(-46, -54),
		Vector2(54, -56), Vector2(88, -52), Vector2(106, -34), Vector2(108, 12),
		Vector2(98, 44), Vector2(68, 56), Vector2(36, 62), Vector2(-28, 60),
		Vector2(-68, 56), Vector2(-102, 42), Vector2(-118, 22), Vector2(-118, -22),
		Vector2(-128, -68), Vector2(-126, 64), Vector2(124, -62), Vector2(122, 62),
		Vector2(-152, -32), Vector2(-156, 36), Vector2(150, -28), Vector2(148, 38),
		Vector2(-78, 86), Vector2(22, 88), Vector2(78, 82), Vector2(-42, -88),
		Vector2(38, -86), Vector2(82, -82),
	]
	var tf_tre: Array[Transform3D] = []
	for p_uv in pts_tre:
		var w := san_sang_the_gioi((p_uv as Vector2).x + _rng.randf_range(-2.5, 2.5), (p_uv as Vector2).y + _rng.randf_range(-2.5, 2.5))
		var yc := cao_dat(w.x, w.y, 0.7)
		var y_min_t := minf(yc, minf(cao_dat(w.x - 0.8, w.y, yc), cao_dat(w.x + 0.8, w.y, yc)))
		var sc := _rng.randf_range(0.95, 1.42)
		tf_tre.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(w.x, y_min_t - 0.14, w.y)))
	_tao_multimesh_4_goc(self, "LuyTreLang", m_tre, tf_tre, false, [], 0.50 if _la_mobile else 1.0, 215.0 if _la_mobile else 340.0, 24.0 if _la_mobile else 30.0)

	# 26 bụi chuối Nam Bộ lá rách gió quanh hiên nhà 3 gian, sau chùa Khmer & ven mương vườn An Giang (~4.2k tri, 1 draw call!)
	var m_chuoi := _tao_mesh_bui_chuoi()
	var pts_chuoi := [
		Vector2(33, -58), Vector2(51, -55), Vector2(58, -62), Vector2(70, -56), Vector2(84, -58),
		Vector2(-86, -44), Vector2(-102, -46), Vector2(-120, -44), Vector2(-126, -26),
		Vector2(-104, 46), Vector2(-88, 56), Vector2(-60, 58), Vector2(-34, 54),
		Vector2(14, 58), Vector2(40, 56), Vector2(66, 56), Vector2(96, 42),
		Vector2(102, -32), Vector2(-68, -76), Vector2(-98, -78), Vector2(-58, -56),
		Vector2(-44, -48), Vector2(22, -52), Vector2(-22, -52), Vector2(48, 48), Vector2(-78, 48),
	]
	var tf_chuoi: Array[Transform3D] = []
	for p_uv in pts_chuoi:
		var tu: float = (p_uv as Vector2).x
		var tv: float = (p_uv as Vector2).y
		if _trong_nen_nha(tu, tv):
			continue
		var w := san_sang_the_gioi(tu, tv)
		var yc := cao_dat(w.x, w.y, 0.7)
		if yc < 0.14:
			continue
		var y_min_c := minf(yc, minf(cao_dat(w.x - 0.6, w.y, yc), cao_dat(w.x + 0.6, w.y, yc)))
		var sc := _rng.randf_range(0.92, 1.38)
		tf_chuoi.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(w.x, y_min_c - 0.08, w.y)))
	_tao_multimesh_4_goc(self, "ChuoiLang", m_chuoi, tf_chuoi, false, [], 0.42, 165.0, 18.0)

	# 18 cây cổ thụ khô mục sâu (2 dáng khác biệt: thân to rỗng hốc mục & thân cong gãy ngọn mục!) quanh đê, chùa & nhà cổ
	var m_cay_kho := [_tao_mesh_cay_kho_gia(0), _tao_mesh_cay_kho_gia(1)]
	var pts_kho := [
		Vector2(-70, -45), Vector2(-42, -46), Vector2(31, -53), Vector2(54, -58), Vector2(78, -45),
		Vector2(-94, -32), Vector2(-92, 34), Vector2(92, -28), Vector2(90, 32),
		Vector2(-58, 45), Vector2(22, 44.5), Vector2(-108, -68), Vector2(-74, -84),
		Vector2(66, -68), Vector2(-120, 42), Vector2(-36, 46), Vector2(8, 47), Vector2(-100, -16),
	]
	var tf_kho := [[], []]
	for idx_k in pts_kho.size():
		var p_uv: Vector2 = pts_kho[idx_k]
		var w := san_sang_the_gioi(p_uv.x + _rng.randf_range(-1.6, 1.6), p_uv.y + _rng.randf_range(-1.6, 1.6))
		var yc := cao_dat(w.x, w.y, 0.7)
		var y_min_k := minf(yc, minf(minf(cao_dat(w.x - 1.0, w.y, yc), cao_dat(w.x + 1.0, w.y, yc)), minf(cao_dat(w.x, w.y - 1.0, yc), cao_dat(w.x, w.y + 1.0, yc))))
		var sc := _rng.randf_range(0.95, 1.36)
		var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.07, 0.07))
		tf_kho[idx_k % 2].append(Transform3D(b.scaled(Vector3.ONE * sc), Vector3(w.x, y_min_k - 0.28, w.y)))
	for vk in 2:
		var arr_k: Array[Transform3D] = []
		arr_k.assign(tf_kho[vk])
		_tao_multimesh_4_goc(self, "CayKhoGia_%d" % vk, m_cay_kho[vk], arr_k, false, [], 0.55 if _la_mobile else 1.0, 175.0 if _la_mobile else 240.0, 20.0 if _la_mobile else 26.0)

	# 24 khúc gỗ cổ thụ đổ mục rỗng ruột to kèm nấm gỗ mục nằm ven mương thoát nước, sườn đê, gò chùa & sân nhà cũ!
	var m_log := _tao_mesh_khuc_go_muc()
	var pts_log := [
		Vector2(22, 44), Vector2(36, 46), Vector2(6, 45), Vector2(-24, 46), Vector2(-52, 45), Vector2(-72, 44),
		Vector2(52, 45), Vector2(32, -48), Vector2(52, -49), Vector2(68, -46), Vector2(-38, -47), Vector2(-62, -48),
		Vector2(-84, -42), Vector2(-98, -56), Vector2(-106, -34), Vector2(-94, 18), Vector2(-96, -16),
		Vector2(86, -24), Vector2(88, 22), Vector2(-16, -46), Vector2(18, -46), Vector2(46, -64),
		Vector2(-74, -76), Vector2(74, 48),
	]
	var tf_log: Array[Transform3D] = []
	for p_uv in pts_log:
		var w := san_sang_the_gioi((p_uv as Vector2).x, (p_uv as Vector2).y)
		var yc := cao_dat(w.x, w.y, 0.6)
		if yc < 0.14:
			continue
		var yaw_l := _rng.randf() * TAU
		var dx_l := cos(yaw_l) * 1.4
		var dz_l := sin(yaw_l) * 1.4
		var y_min_l := minf(yc, minf(cao_dat(w.x - dx_l, w.y - dz_l, yc), cao_dat(w.x + dx_l, w.y + dz_l, yc)))
		var nor := _phap_tuyen_dat(w.x, w.y)
		var sc := _rng.randf_range(0.88, 1.32)
		var b := _basis_bam_doc(yaw_l, nor, 0.90).scaled(Vector3.ONE * sc)
		tf_log.append(Transform3D(b, Vector3(w.x, lerpf(yc, y_min_l, 0.60) - 0.08, w.y)))
	_tao_multimesh_4_goc(self, "KhucGoMuc", m_log, tf_log, false, [], 0.45, 135.0, 16.0)

	# Hàng cây xa dọc đường/kênh dùng lá cắt alpha tan_cay_xa.png (trên Mobile tách 4 cụm không gian để frustum-cull ~70% + tắt specular!)
	var sts_hc: Array[SurfaceTool] = []
	var cnts_hc: Array[int] = []
	var n_hc_chunks := 4 if _la_mobile else 1
	for _ci in n_hc_chunks:
		var st_c := SurfaceTool.new()
		st_c.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts_hc.append(st_c)
		cnts_hc.append(0)
	var step_hc := 3 if _la_mobile else 2
	var max_hc_r := 4200.0 if _la_mobile else 11000.0
	for hc in _meta.hang_cay:
		var pts: Array = hc.p
		var hw := float(hc.w) * 0.35
		var cao_hc := 9.2 if hw > 6.5 else 6.4
		for i in range(0, pts.size() - 1, step_hc):
			var j := mini(i + step_hc, pts.size() - 1)
			var a := Vector3(pts[i][0], pts[i][1] - 0.3, pts[i][2])
			var b := Vector3(pts[j][0], pts[j][1] - 0.3, pts[j][2])
			if Vector2(a.x, a.z).length() > max_hc_r:
				continue
			var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
			var seg_l := d.length()
			if seg_l < 1.0:
				continue
			var perp := Vector3(-d.z, 0.0, d.x).normalized() * hw
			var u_rep := maxf(1.0, seg_l / 9.5)
			var h_a := cao_hc * (0.82 + 0.36 * absf(sin(a.x * 0.05 + a.z * 0.04)))
			var h_b := cao_hc * (0.82 + 0.36 * absf(sin(b.x * 0.05 + b.z * 0.04)))
			var top_a := a + Vector3(0, h_a, 0)
			var top_b := b + Vector3(0, h_b, 0)
			var n1 := Vector3(-perp.x, 0.85, -perp.z).normalized()
			var n2 := Vector3(perp.x, 0.85, perp.z).normalized()
			var qi := 0 if n_hc_chunks == 1 else ((1 if (a.x + b.x) >= 0.0 else 0) + (2 if (a.z + b.z) >= 0.0 else 0))
			var base_hc := cnts_hc[qi] * 8
			_quad_hc(sts_hc[qi], a - perp, b - perp, top_b, top_a, u_rep, n1, base_hc)
			_quad_hc(sts_hc[qi], b + perp, a + perp, top_a, top_b, u_rep, n2, base_hc + 4)
			cnts_hc[qi] += 1
	var mat_hc := StandardMaterial3D.new()
	mat_hc.albedo_color = Color(0.66, 0.73, 0.54)
	mat_hc.albedo_texture = load(DIR_CAY + "thu_tuc/tan_cay_xa.png")
	mat_hc.normal_enabled = not _la_mobile
	if not _la_mobile:
		mat_hc.normal_texture = load(DIR_CAY + "thu_tuc/tan_cay_xa_nor.png")
	mat_hc.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat_hc.alpha_scissor_threshold = 0.36
	mat_hc.roughness = 0.88
	mat_hc.cull_mode = BaseMaterial3D.CULL_DISABLED
	if _la_mobile:
		mat_hc.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	else:
		mat_hc.backlight_enabled = true
		mat_hc.backlight = Color(0.16, 0.21, 0.07)
	for qi in n_hc_chunks:
		if cnts_hc[qi] <= 0:
			continue
		sts_hc[qi].set_material(mat_hc)
		var mi_hc := MeshInstance3D.new()
		mi_hc.name = "HangCayXa" if n_hc_chunks == 1 else ("HangCayXa_Q%d" % qi)
		mi_hc.mesh = sts_hc[qi].commit()
		mi_hc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _la_mobile:
			mi_hc.visibility_range_end = 1150.0
			mi_hc.visibility_range_end_margin = 90.0
		add_child(mi_hc)

	# 4 mẫu nhà cũ kỹ miền Tây & Khmer (2 tầng LOD thực thụ: gần <290m full chi tiết, xa dùng proxy KT.nha_xa ~36 tri/nhà tiết kiệm ~950k tri!).
	var m_nha_gan: Array[ArrayMesh] = [KT.nha(0, true), KT.nha(1, true), KT.nha(2, true), KT.nha(3, true)]
	var m_nha_xa: Array[ArrayMesh] = [KT.nha_xa(0), KT.nha_xa(1), KT.nha_xa(2), KT.nha_xa(3)]
	var tf_nha_san: Array = [[], [], [], []]
	var tf_nha_gan: Array = [[], [], [], []]
	var tf_nha_xa: Array = [[], [], [], []]

	# 16 ngôi nhà xóm làng Tri Tôn bố trí tự nhiên dọc bờ đê/đường làng quanh sân đấu — nhấn mạnh nhà mái ngói miền Nam cũ rêu phong!
	var xom_ven_san := [
		[Vector2(41.0, -56.0), PI * 0.06, 1.06, 0],     # nhà 3 gian mái ngói miền Nam cận cảnh Đông-Bắc (thoáng sạch, không vướng gốc thốt nốt!)
		[Vector2(-94.0, -45.0), PI * 0.34, 1.04, 0],    # nhà 3 gian mái ngói miền Nam gần cổng Tây-Bắc
		[Vector2(-114.0, -48.0), PI * 0.42, 1.04, 0],   # nhà 3 gian mái ngói miền Nam gần chùa Tây-Bắc
		[Vector2(-128.0, -34.0), PI * 0.48, 0.96, 2],   # nhà vườn vách ván mái ngói + chái tôn rỉ
		[Vector2(-112.0, 48.0), -PI * 0.35, 1.04, 0],   # nhà 3 gian mái ngói miền Nam Tây-Nam
		[Vector2(-94.0, 62.0), -PI * 0.15, 0.98, 1],    # nhà sàn gỗ cũ bờ Nam
		[Vector2(62.0, -58.0), PI * 0.08, 1.05, 0],     # nhà 3 gian mái ngói miền Nam Đông-Bắc nhìn rõ từ sân đua!
		[Vector2(76.0, -60.0), PI * 0.12, 0.98, 2],     # nhà vườn mái ngói + chái bếp tôn rỉ Đông-Bắc
		[Vector2(92.0, -54.0), PI * 0.18, 0.96, 1],     # nhà sàn mái lá cũ Đông-Bắc
		[Vector2(112.0, -34.0), -PI * 0.45, 1.02, 0],   # nhà 3 gian mái ngói ven kênh Đông
		[Vector2(110.0, 38.0), -PI * 0.58, 1.04, 3],    # nhà cấp 4 mái tôn xanh cũ rỉ Đông-Nam
		[Vector2(72.0, 62.0), PI * 0.92, 1.04, 0],      # nhà 3 gian mái ngói bờ Nam
		[Vector2(44.0, 66.0), PI * 0.96, 0.98, 2],      # nhà vườn cũ sau bờ Nam
		[Vector2(16.0, 70.0), PI * 0.98, 1.00, 1],      # nhà sàn mái lá sau bờ Nam
		[Vector2(-52.0, 62.0), -PI * 0.88, 1.02, 0],    # nhà mái ngói miền Nam sau bờ Nam-Tây
		[Vector2(-68.0, -84.0), PI * 0.04, 1.02, 3],    # nhà cấp 4 cũ sau chùa Bắc
	]
	for xn in xom_ven_san:
		var uv_p: Vector2 = xn[0]
		var w := san_sang_the_gioi(uv_p.x, uv_p.y)
		var yc := cao_dat(w.x, w.y, 0.8)
		# Gò nền nhà đã phẳng gọn trong lõi 5.2 m và móng sâu -0.88 m bám xuống sườn gò gồ ghề -> đặt đúng đỉnh gò yc - 0.08 không bao giờ chôn hiên hay hở góc!
		var k: int = int(xn[3]) % 4
		var sc: float = float(xn[2])
		var b := Basis(Vector3.UP, float(xn[1]) - goc_san).scaled(Vector3(sc, sc, sc))
		tf_nha_san[k].append(Transform3D(b, Vector3(w.x, yc - 0.08, w.y)))

	var map_nha_k: Array[int] = [0, 0, 2, 1, 3]
	for n in _meta.nha:
		var x := float(n[0])
		var y := float(n[1])
		var z := float(n[2])
		var yaw := float(n[3])
		var sx := clampf(float(n[4]) / 6.2, 0.84, 1.32)
		var sz := clampf(float(n[5]) / 8.0, 0.84, 1.32)
		var k: int = map_nha_k[int(n[6]) % map_nha_k.size()]
		var dist := Vector2(x, z).length()
		if dist > 1300.0:
			continue
		var uv_s := the_gioi_sang_san(x, z)
		if absf(uv_s.x) < 102.0 and absf(uv_s.y) < 62.0:
			continue
		if dist < 650.0:
			y = cao_dat(x, z, y)
		var b := Basis(Vector3.UP, yaw).scaled(Vector3(sx, 1.0, sz))
		var tf := Transform3D(b, Vector3(x, y - 0.16, z))
		if dist < 290.0:
			tf_nha_gan[k].append(tf)
		else:
			tf_nha_xa[k].append(tf)

	for k in 4:
		if not tf_nha_san[k].is_empty():
			var arr_s: Array[Transform3D] = []
			arr_s.assign(tf_nha_san[k])
			_tao_multimesh_4_goc(self, "NhaVenSan_%d" % k, m_nha_gan[k], arr_s, not _la_mobile, [], 0.45 if _la_mobile else 1.0, 220.0 if _la_mobile else 360.0, 20.0 if _la_mobile else 24.0)
		if not tf_nha_gan[k].is_empty():
			var arr_g: Array[Transform3D] = []
			arr_g.assign(tf_nha_gan[k])
			_tao_multimesh_4_goc(self, "NhaLangGan_%d" % k, m_nha_gan[k], arr_g, false, [], 0.38 if _la_mobile else 1.0, 185.0 if _la_mobile else 340.0, 18.0 if _la_mobile else 24.0)
		if not tf_nha_xa[k].is_empty():
			var arr_x: Array[Transform3D] = []
			arr_x.assign(tf_nha_xa[k])
			_tao_multimesh_4_goc(self, "NhaLangXa_%d" % k, m_nha_xa[k], arr_x, false, [], 0.65 if _la_mobile else 1.0, 680.0 if _la_mobile else 1280.0, 50.0 if _la_mobile else 80.0)


func _quad_hc(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u_rep: float, n: Vector3, base_v: int) -> void:
	st.set_normal(n)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(a)
	st.set_uv(Vector2(u_rep, 1.0)); st.add_vertex(b)
	st.set_uv(Vector2(u_rep, 0.0)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(d)
	st.add_index(base_v); st.add_index(base_v + 1); st.add_index(base_v + 2)
	st.add_index(base_v); st.add_index(base_v + 2); st.add_index(base_v + 3)


# ------------------------------------------------------------------ 7. CHÙA KHMER, KHÁN ĐÀI, RẠP LỄ, CỔNG, HÀNG RÀO, CỜ

func _tao_kien_truc_va_le_hoi() -> void:
	var m_chua := KT.chua()
	var m_thap := KT.thap()

	for ch in _meta.chua:
		var cx := float(ch[0])
		var cz := float(ch[2])
		var cy := cao_dat(cx, cz, float(ch[1]))
		_dat_cum_chua("ChuaKhmerNam", Vector3(cx, cy - 0.12, cz), PI * 0.5 - goc_san, m_chua, m_thap, 1.0)

	# Chùa Khmer cạnh sân đua phía Tây-Bắc (ngồi trên gò chùa đắp cao gồ ghề!)
	var w_chua := san_sang_the_gioi(-86.0, -68.0)
	var y_chua := cao_dat(w_chua.x, w_chua.y, 0.7)
	_dat_cum_chua("ChuaKhmerBac", Vector3(w_chua.x, y_chua - 0.15, w_chua.y), PI * 0.42 - goc_san, m_chua, m_thap, 0.92)

	var cha := san_dua if san_dua else self
	var le_hoi := Node3D.new()
	le_hoi.name = "CongTrinhLeHoi"
	cha.add_child(le_hoi)

	var w_kd := san_sang_the_gioi(0.0, -34.2)
	var y_kd := cao_dat(w_kd.x, w_kd.y, 1.15)
	var kd_res := KT.khan_dai(36.0)
	var mi_kd := MeshInstance3D.new()
	mi_kd.name = "KhanDaiChinh"
	mi_kd.mesh = kd_res[0]
	mi_kd.position = Vector3(0.0, y_kd - 0.04, -34.2)
	mi_kd.rotation.y = -PI * 0.5
	if _la_mobile:
		mi_kd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	le_hoi.add_child(mi_kd)
	# Khối occluder lùi gọn bên trong lõi bê tông bậc ngồi khán đài (0 cắt pixel nhìn thấy, loại sạch vật thể bị che phía sau!)
	_them_box_occluder(mi_kd, Vector3(-2.0, 0.0, 0.0), Vector3(4.5, 0.88, 35.2))
	_them_box_occluder(mi_kd, Vector3(-3.0, 0.45, 0.0), Vector3(2.5, 1.76, 35.2))
	_them_box_occluder(mi_kd, Vector3(-4.0, 0.88, 0.0), Vector3(0.68, 2.60, 35.2))
	le_hoi.set_meta("ghe_kd", kd_res[1])
	le_hoi.set_meta("kd_tf", mi_kd.transform)

	# Gộp 6 rạp lễ hội thành 3 cặp MultiMesh theo đúng 3 màu bạt -> giảm 50% mesh trùng + giảm 6 vis DC & 6 shadow DC (giống 100% hình ảnh!)
	var rap_nhom := [
		[Color(0.68, 0.14, 0.10, 0.0), [[Vector2(-34.0, -35.8), 0.0], [Vector2(48.0, -35.8), 0.0]]],
		[Color(0.14, 0.30, 0.62, 0.0), [[Vector2(-48.0, -35.8), 0.0], [Vector2(-38.0, 36.2), PI]]],
		[Color(0.76, 0.46, 0.10, 0.0), [[Vector2(34.0, -35.8), 0.0], [Vector2(38.0, 36.2), PI]]],
	]
	for g_idx in rap_nhom.size():
		var g_col: Color = rap_nhom[g_idx][0]
		var g_pts: Array = rap_nhom[g_idx][1]
		var tfs_r: Array[Transform3D] = []
		for rp in g_pts:
			var r_uv: Vector2 = rp[0]
			var wr := san_sang_the_gioi(r_uv.x, r_uv.y)
			var yr := cao_dat(wr.x, wr.y, 1.15)
			tfs_r.append(Transform3D(Basis(Vector3.UP, float(rp[1]) + PI * 0.5), Vector3(r_uv.x, yr - 0.06, r_uv.y)))
		_tao_multimesh_vao(le_hoi, "RapLe_%d" % g_idx, KT.rap(g_col), tfs_r, not _la_mobile)

	var w_cg := san_sang_the_gioi(-78.6, 0.0)
	var y_cg := cao_dat(w_cg.x, w_cg.y, 1.15)
	var mi_cong := MeshInstance3D.new()
	mi_cong.name = "CongChao"
	mi_cong.mesh = KT.cong()
	mi_cong.position = Vector3(-78.6, y_cg - 0.06, 0.0)
	if _la_mobile:
		mi_cong.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	le_hoi.add_child(mi_cong)

	_tao_hang_rao(le_hoi)
	_tao_co_le_hoi(le_hoi)
	_tao_coc_tieu_san_dua(le_hoi)

	# Khu Chuồng Bò 8 Núi · Tỉnh Mèo sống động 3D (3 gian mái lá, 6 bò & bê con, 3 người 36 xương, 5 gà ta, 3 pha chăm bò -> đeo ách -> dắt ra sân!)
	var w_cb := san_sang_the_gioi(CHUONG_BO_UV.x, CHUONG_BO_UV.y)
	var y_cb := cao_dat(w_cb.x, w_cb.y, 0.9)
	chuong_bo = ChuongBoMienTay.new()
	chuong_bo.name = "ChuongBoMienTay"
	chuong_bo.position = Vector3(w_cb.x, y_cb - 0.04, w_cb.y)
	chuong_bo.rotation.y = PI + 0.55 - goc_san
	chuong_bo.lay_cao_dat = Callable(self, "cao_dat")
	add_child(chuong_bo)


func _dat_cum_chua(ten: String, pos: Vector3, yaw: float, m_chua: ArrayMesh, m_thap: ArrayMesh, sc: float) -> void:
	var cum := Node3D.new()
	cum.name = ten
	cum.position = pos
	cum.rotation.y = yaw
	cum.scale = Vector3.ONE * sc
	add_child(cum)
	var mi_san := MeshInstance3D.new()
	mi_san.name = "SanChua"
	mi_san.mesh = KT.san_chua()
	if _la_mobile:
		mi_san.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cum.add_child(mi_san)
	var mi := MeshInstance3D.new()
	mi.mesh = m_chua
	if _la_mobile:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cum.add_child(mi)
	for s in [-1.0, 1.0]:
		var th := MeshInstance3D.new()
		th.mesh = m_thap
		th.position = Vector3(s * 14.8, 0.12, 16.5)
		if _la_mobile:
			th.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cum.add_child(th)
	# 5 hộp occluder lùi gọn bên trong nền tam cấp, khối chánh điện đặc & 3 tầng mái kín của chùa Khmer (0 cắt pixel!)
	_them_box_occluder(cum, Vector3(0.0, 0.65, 0.0), Vector3(20.0, 0.96, 34.0))
	_them_box_occluder(cum, Vector3(0.0, 4.10, 0.0), Vector3(12.2, 4.80, 24.2))
	_them_box_occluder(cum, Vector3(0.0, 7.65, 0.0), Vector3(9.4, 1.85, 31.2))
	_them_box_occluder(cum, Vector3(0.0, 9.60, 0.0), Vector3(6.0, 1.95, 23.4))
	_them_box_occluder(cum, Vector3(0.0, 11.70, 0.0), Vector3(3.2, 1.95, 15.6))


func _them_box_occluder(cha: Node3D, pos: Vector3, sz: Vector3) -> void:
	var oi := OccluderInstance3D.new()
	var bo := BoxOccluder3D.new()
	bo.size = sz
	oi.occluder = bo
	oi.position = pos
	cha.add_child(oi)


func _tao_hang_rao(cha: Node3D) -> void:
	var st_coc := SurfaceTool.new()
	st_coc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_day := SurfaceTool.new()
	st_day.begin(Mesh.PRIMITIVE_TRIANGLES)
	var du := 75.4
	var dv := 30.4
	var pts: Array[Vector3] = []
	var x := -du
	while x < du:
		var w := san_sang_the_gioi(x, -dv)
		pts.append(Vector3(x, cao_dat(w.x, w.y, 1.15), -dv))
		x += 3.6
	var z := -dv
	while z < dv:
		var w := san_sang_the_gioi(du, z)
		pts.append(Vector3(du, cao_dat(w.x, w.y, 1.15), z))
		z += 3.6
	x = du
	while x > -du:
		var w := san_sang_the_gioi(x, dv)
		pts.append(Vector3(x, cao_dat(w.x, w.y, 1.15), dv))
		x -= 3.6
	z = dv
	while z > -dv:
		var w := san_sang_the_gioi(-du, z)
		pts.append(Vector3(-du, cao_dat(w.x, w.y, 1.15), z))
		z -= 3.6
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var a_west := absf(a.x + du) < 0.5 and absf(a.z) < 5.0
		var b_west := absf(b.x + du) < 0.5 and absf(b.z) < 5.0
		# Mở rộng Cổng Dắt Bò Ra Sân ở góc Đông-Nam (u > 64.0 trên bờ Nam & v > 24.0 trên bờ Đông -> lối 9.5 m thẳng từ Chuồng Bò xuống sân!)
		var a_cb_gate := (a.z > dv - 0.5 and a.x > 64.0) or (a.x > du - 0.5 and a.z > 24.0)
		var b_cb_gate := (b.z > dv - 0.5 and b.x > 64.0) or (b.x > du - 0.5 and b.z > 24.0)
		if a_west or a_cb_gate:
			continue
		# Cọc tre cũ đóng tay hơi nghiêng lệch nhẹ tự nhiên, cắm sâu -0.45 m vào bờ đê gồ ghề!
		var lean := Vector3(sin(float(i) * 2.13) * 0.05, 0.0, cos(float(i) * 1.71) * 0.05)
		var h_coc := 1.28 + sin(float(i) * 3.17) * 0.09
		KT.dam(st_coc, a - Vector3(0, 0.45, 0), a + Vector3(0, h_coc, 0) + lean, 0.088, Color.WHITE)
		if a.distance_to(b) < 5.0 and not b_west and not b_cb_gate:
			var sag := Vector3(0.0, -0.04, 0.0)
			var mid := (a + b) * 0.5 + sag
			KT.dam(st_day, a + Vector3(0, 0.86, 0), mid + Vector3(0, 0.86, 0), 0.028, Color.WHITE)
			KT.dam(st_day, mid + Vector3(0, 0.86, 0), b + Vector3(0, 0.86, 0), 0.028, Color.WHITE)
			KT.dam(st_day, a + Vector3(0, 0.44, 0), b + Vector3(0, 0.44, 0), 0.024, Color.WHITE)
	# 2 trụ gỗ/tre lớn đánh dấu hai bên Cổng Lối Dắt Bò từ Chuồng Bò xuống lòng sân đua!
	for gp_uv: Vector2 in [Vector2(63.8, dv), Vector2(du, 23.6)]:
		var gw := san_sang_the_gioi(gp_uv.x, gp_uv.y)
		var gy := cao_dat(gw.x, gw.y, 1.15)
		var gp := Vector3(gp_uv.x, gy, gp_uv.y)
		KT.dam(st_coc, gp - Vector3(0, 0.55, 0), gp + Vector3(0, 2.25, 0), 0.145, Color.WHITE)
		KT.tru(st_day, gp + Vector3(0, 1.65, 0), 0.14, 0.088, Color.WHITE, 8)
		KT.tru(st_day, gp + Vector3(0, 0.92, 0), 0.11, 0.086, Color.WHITE, 8)
	var mesh := ArrayMesh.new()
	st_coc.index()
	st_coc.commit(mesh)
	mesh.surface_set_material(0, KT.vat_lieu_tre())
	st_day.index()
	st_day.commit(mesh)
	mesh.surface_set_material(1, KT.vat_lieu_day_rao())
	var mi := MeshInstance3D.new()
	mi.name = "HangRaoTre"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cha.add_child(mi)


func _tao_co_le_hoi(cha: Node3D) -> void:
	var st_cot := SurfaceTool.new()
	st_cot.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_day := SurfaceTool.new()
	st_day.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_co := SurfaceTool.new()
	st_co.begin(Mesh.PRIMITIVE_TRIANGLES)

	var mau_ngu_sac := [
		Color(0.08, 0.24, 0.68, 1.0),
		Color(0.95, 0.78, 0.12, 1.0),
		Color(0.82, 0.12, 0.10, 1.0),
		Color(0.95, 0.94, 0.90, 1.0),
		Color(0.92, 0.42, 0.08, 1.0),
	]
	var vi_tri_cot: Array[Vector3] = []
	for x in [-68.0, -54.0, -38.0, -24.0, -18.5, 18.5, 24.0, 38.0, 54.0, 68.0]:
		var w := san_sang_the_gioi(x, -31.8)
		vi_tri_cot.append(Vector3(x, cao_dat(w.x, w.y, 1.15), -31.8))
	for x in [-64.0, -38.0, -16.0, 0.0, 16.0, 38.0, 61.5]:
		var w := san_sang_the_gioi(x, 31.8)
		vi_tri_cot.append(Vector3(x, cao_dat(w.x, w.y, 1.15), 31.8))
	for z in [-12.0, -6.5, 6.5, 12.0]:
		var w := san_sang_the_gioi(-77.5, z)
		vi_tri_cot.append(Vector3(-77.5, cao_dat(w.x, w.y, 1.15), z))
	for z in [-12.0, 12.0]:
		var w := san_sang_the_gioi(77.5, z)
		vi_tri_cot.append(Vector3(77.5, cao_dat(w.x, w.y, 1.15), z))

	var wind_dir := Vector2(0.84, 0.54).normalized()
	for ci in vi_tri_cot.size():
		var p: Vector3 = vi_tri_cot[ci]
		# Hướng lá cờ xuôi đúng chiều gió mùa Tây-Nam (lệch nhẹ ±8° từng cột cho tự nhiên!)
		var ang_w := atan2(wind_dir.y, wind_dir.x) + sin(float(ci) * 2.13) * 0.14
		var fly_dir := Vector3(cos(ang_w), 0.0, sin(ang_w))
		var n_flag := Vector3(-fly_dir.z, 0.0, fly_dir.x)
		# Cột tre già uốn cong nhẹ xuôi gió, cắm sâu -0.45 m vào bờ đê gồ ghề, có đốt tre nổi & dây thừng buộc cờ
		var cao_cot := 6.0 + sin(float(ci) * 1.93) * 0.45
		var lean := fly_dir * (0.24 + 0.09 * sin(float(ci) * 2.71)) + n_flag * (0.08 * cos(float(ci) * 1.57))
		var bot := p - Vector3(0.0, 0.45, 0.0)
		var top_cot := p + Vector3(0.0, cao_cot, 0.0) + lean
		var mid_cot := bot.lerp(top_cot, 0.55) - lean * 0.12
		KT.dam(st_cot, bot, mid_cot, 0.096, Color.WHITE)
		KT.dam(st_cot, mid_cot, top_cot, 0.068, Color.WHITE)
		for ni in 4:
			var np := bot.lerp(top_cot, 0.22 + float(ni) * 0.19)
			KT.tru(st_cot, np, 0.055, 0.056 - float(ni) * 0.005, Color.WHITE, 6)
		# Vòng dây thừng buộc lá cờ ở đầu cột tre + đầu dây rủ
		KT.tru(st_day, top_cot - Vector3(0.0, 1.24, 0.0), 0.07, 0.046, Color.WHITE, 6)
		KT.tru(st_day, top_cot - Vector3(0.0, 0.14, 0.0), 0.07, 0.042, Color.WHITE, 6)
		# Lá cờ ngũ sắc chia lưới mịn 18 đoạn x 5 dải màu bay xuôi hướng gió mùa (UV 2D thật, COLOR.a = 1)
		var goc_co := top_cot - Vector3(0.0, 1.28, 0.0)
		var dai := 2.15
		var cao_la := 1.22
		var doan_x := 18
		for s in 5:
			var v0 := float(s) / 5.0
			var v1 := float(s + 1) / 5.0
			var y0 := cao_la * v0
			var y1 := cao_la * v1
			var col: Color = mau_ngu_sac[s]
			for ix in doan_x:
				var f0 := float(ix) / float(doan_x)
				var f1 := float(ix + 1) / float(doan_x)
				var a := goc_co + fly_dir * (f0 * dai) + Vector3(0.0, y0, 0.0)
				var b := goc_co + fly_dir * (f1 * dai) + Vector3(0.0, y0, 0.0)
				var c := goc_co + fly_dir * (f1 * dai) + Vector3(0.0, y1, 0.0)
				var d := goc_co + fly_dir * (f0 * dai) + Vector3(0.0, y1, 0.0)
				_quad_co(st_co, a, b, c, d, f0, f1, v0, v1, n_flag, col)

	# Dây cờ đuôi nheo treo võng dọc 2 bờ sân + hai bên cổng chào (bám đúng cao độ bờ đê gồ ghề từng đầu cột!)
	var cap_day_uv := [
		[Vector2(-68.0, -31.8), Vector2(-24.0, -31.8), 4.15],
		[Vector2(24.0, -31.8), Vector2(68.0, -31.8), 4.15],
		[Vector2(-64.0, 31.8), Vector2(0.0, 31.8), 4.05],
		[Vector2(0.0, 31.8), Vector2(64.0, 31.8), 4.05],
		[Vector2(-77.5, -12.0), Vector2(-68.0, -31.8), 4.05],
		[Vector2(-77.5, 12.0), Vector2(-64.0, 31.8), 4.05],
	]
	for cap in cap_day_uv:
		var a_uv: Vector2 = cap[0]
		var b_uv: Vector2 = cap[1]
		var h_treo: float = float(cap[2])
		var wa := san_sang_the_gioi(a_uv.x, a_uv.y)
		var wb := san_sang_the_gioi(b_uv.x, b_uv.y)
		var a := Vector3(a_uv.x, cao_dat(wa.x, wa.y, 1.15) + h_treo, a_uv.y)
		var b := Vector3(b_uv.x, cao_dat(wb.x, wb.y, 1.15) + h_treo, b_uv.y)
		var dist_ab := a.distance_to(b)
		var sag_h := clampf(dist_ab * 0.020, 0.35, 0.95)
		# Sợi dây thừng chùng nối 2 đầu cột (nhìn thật, không bị cờ bay lơ lửng!)
		var so_day := maxi(8, int(dist_ab / 2.2))
		var prev_pt := a
		for di in range(1, so_day + 1):
			var td := float(di) / float(so_day)
			var cur_pt := a.lerp(b, td) - Vector3(0.0, sin(td * PI) * sag_h, 0.0)
			KT.dam(st_day, prev_pt, cur_pt, 0.018, Color.WHITE)
			prev_pt = cur_pt
		# Pháp tuyến vuông góc mặt dây cờ để gió đẩy bay ngang tự nhiên
		var dir_ab := (b - a)
		dir_ab.y = 0.0
		var n_co := Vector3(-dir_ab.z, 0.0, dir_ab.x).normalized()
		if n_co.length_squared() < 0.01:
			n_co = Vector3(0.0, 0.0, 1.0)
		var so := maxi(6, int(dist_ab / 1.15))
		for i in so:
			var t0 := float(i) / float(so)
			var t1 := float(i + 0.72) / float(so)
			var tm := (t0 + t1) * 0.5
			var v0 := a.lerp(b, t0) - Vector3(0.0, sin(t0 * PI) * sag_h, 0.0)
			var v1 := a.lerp(b, t1) - Vector3(0.0, sin(t1 * PI) * sag_h, 0.0)
			var tip := a.lerp(b, tm) - Vector3(0.0, sin(tm * PI) * sag_h + 0.68, 0.0)
			var base_col: Color = mau_ngu_sac[i % 5]
			var col := Color(base_col.r, base_col.g, base_col.b, 0.0) # alpha = 0 -> cờ đuôi nheo treo dây
			_them_co_duoi_nheo(st_co, v0, v1, tip, n_co, col)

	var m_cot := ArrayMesh.new()
	st_cot.index()
	st_cot.commit(m_cot)
	m_cot.surface_set_material(0, KT.vat_lieu_tre())
	st_day.index()
	st_day.commit(m_cot)
	m_cot.surface_set_material(1, KT.vat_lieu_day_rao())
	var mi_cot := MeshInstance3D.new()
	mi_cot.name = "CotCo"
	mi_cot.mesh = m_cot
	mi_cot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cha.add_child(mi_cot)

	st_co.index()
	var m_co := st_co.commit()
	var mat_co := ShaderMaterial.new()
	mat_co.shader = load("res://shaders/co.gdshader")
	mat_co.set_shader_parameter("tex_vai_nor", load("res://thu_tuc/pbr/cotton_jersey/nor.jpg"))
	mat_co.set_shader_parameter("tex_nhieu", load("res://thu_tuc/pbr/nhieu_bake.png"))
	mat_co.set_shader_parameter("huong_gio", Vector2(0.84, 0.54))
	mat_co.set_shader_parameter("cuong_do_gio", 1.12)
	m_co.surface_set_material(0, mat_co)
	var mi_co := MeshInstance3D.new()
	mi_co.name = "CoNguSac"
	mi_co.mesh = m_co
	mi_co.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cha.add_child(mi_co)


## Cọc tiêu cua & cặp cột cờ xuất phát / đích Vòng Hô – Vòng Thả chuẩn luật Đua Bò Bảy Núi (Chùa Thơm Mít / Tà Pạ, Tri Tôn):
## - 4 cọc tiêu cua trong bằng tre cắm sâu lòng bùn (cách làn trong tối đa > 4.4 m, 0% vướng bò)
## - Cặp cột cờ xanh vạch xuất phát Đôi Sau (Vòng Hô, u = -19.5) & cặp cột cờ đỏ-vàng vạch xuất phát Đôi Trước / Đích (Vòng Thả, u = -10.0)
## - Cột cờ vàng-cam báo đoạn thẳng nước rút về đích ở góc cua Tây-Nam (u = -43.0, v = 26.8)
func _tao_coc_tieu_san_dua(cha: Node3D) -> void:
	var st_coc := SurfaceTool.new()
	st_coc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_day := SurfaceTool.new()
	st_day.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_co := SurfaceTool.new()
	st_co.begin(Mesh.PRIMITIVE_TRIANGLES)

	var co_lay_bun := san_dua != null and san_dua.has_method("lay_mat_bun")
	var wind_dir := Vector2(0.84, 0.54).normalized()

	# [Vector2(u, v), chieu_cao, dai_co, cao_co, [mau_dai_duoi, mau_dai_tren]]
	var ds_coc := [
		# 4 cọc tiêu 4 góc cua trong (đỏ - vàng lễ hội)
		[Vector2(45.6, 9.8), 2.55, 0.95, 0.58, [Color(0.84, 0.12, 0.10, 1.0), Color(0.96, 0.78, 0.12, 1.0)]],
		[Vector2(45.6, -9.8), 2.55, 0.95, 0.58, [Color(0.84, 0.12, 0.10, 1.0), Color(0.96, 0.78, 0.12, 1.0)]],
		[Vector2(-45.6, -9.8), 2.55, 0.95, 0.58, [Color(0.84, 0.12, 0.10, 1.0), Color(0.96, 0.78, 0.12, 1.0)]],
		[Vector2(-45.6, 9.8), 2.55, 0.95, 0.58, [Color(0.84, 0.12, 0.10, 1.0), Color(0.96, 0.78, 0.12, 1.0)]],
		# Cặp cột cờ xuất phát Đôi Sau - Vòng Hô (xanh lá, u = -19.5 khớp s0 = 23.5)
		[Vector2(-19.5, 26.6), 3.15, 1.18, 0.68, [Color(0.10, 0.58, 0.22, 1.0), Color(0.16, 0.70, 0.30, 1.0)]],
		[Vector2(-19.5, 13.0), 2.35, 0.88, 0.52, [Color(0.10, 0.58, 0.22, 1.0), Color(0.16, 0.70, 0.30, 1.0)]],
		# Cặp cột cờ xuất phát Đôi Trước & Vạch Đích - Vòng Thả (đỏ thẫm + vàng, u = -10.0 khớp s0 = 33.0)
		[Vector2(-10.0, 26.6), 3.55, 1.32, 0.76, [Color(0.86, 0.10, 0.08, 1.0), Color(0.96, 0.78, 0.12, 1.0)]],
		[Vector2(-10.0, 13.0), 2.55, 0.96, 0.56, [Color(0.86, 0.10, 0.08, 1.0), Color(0.96, 0.78, 0.12, 1.0)]],
		# Cột cờ báo vào đoạn thẳng nước rút Vòng Thả (vàng - cam, mép ngoài cua Tây-Nam)
		[Vector2(-43.0, 26.8), 3.05, 1.12, 0.64, [Color(0.94, 0.44, 0.08, 1.0), Color(0.96, 0.82, 0.16, 1.0)]],
	]

	for idx in ds_coc.size():
		var item: Array = ds_coc[idx]
		var uv: Vector2 = item[0]
		var h_cot: float = float(item[1])
		var dai_co: float = float(item[2])
		var cao_co: float = float(item[3])
		var mau_2: Array = item[4]

		var y_bun := -0.02
		if co_lay_bun:
			var mb: Vector4 = san_dua.call("lay_mat_bun", uv)
			y_bun = clampf(mb.x, -0.08, 0.14)

		var ang_w := atan2(wind_dir.y, wind_dir.x) + sin(float(idx) * 1.91) * 0.12
		var fly_dir := Vector3(cos(ang_w), 0.0, sin(ang_w))
		var n_flag := Vector3(-fly_dir.z, 0.0, fly_dir.x)

		var p_base := Vector3(uv.x, y_bun, uv.y)
		var lean := fly_dir * (0.09 + 0.03 * sin(float(idx) * 2.3))
		var bot := p_base - Vector3(0.0, 0.45, 0.0)
		var top := p_base + Vector3(0.0, h_cot, 0.0) + lean
		var mid := bot.lerp(top, 0.55)
		KT.dam(st_coc, bot, mid, 0.068, Color.WHITE)
		KT.dam(st_coc, mid, top, 0.048, Color.WHITE)
		for ni in 3:
			var np := bot.lerp(top, 0.28 + float(ni) * 0.24)
			KT.tru(st_coc, np, 0.045, 0.042 - float(ni) * 0.004, Color.WHITE, 6)
		KT.tru(st_day, top - Vector3(0.0, cao_co + 0.06, 0.0), 0.055, 0.034, Color.WHITE, 6)
		KT.tru(st_day, top - Vector3(0.0, 0.08, 0.0), 0.055, 0.032, Color.WHITE, 6)

		var goc_co := top - Vector3(0.0, cao_co + 0.06, 0.0)
		var doan_x := 10
		for band in 2:
			var v0 := float(band) * 0.5
			var v1 := float(band + 1) * 0.5
			var y0 := cao_co * v0
			var y1 := cao_co * v1
			var col: Color = mau_2[band]
			for ix in doan_x:
				var f0 := float(ix) / float(doan_x)
				var f1 := float(ix + 1) / float(doan_x)
				var a := goc_co + fly_dir * (f0 * dai_co) + Vector3(0.0, y0, 0.0)
				var b := goc_co + fly_dir * (f1 * dai_co) + Vector3(0.0, y0, 0.0)
				var c := goc_co + fly_dir * (f1 * dai_co) + Vector3(0.0, y1, 0.0)
				var d := goc_co + fly_dir * (f0 * dai_co) + Vector3(0.0, y1, 0.0)
				_quad_co(st_co, a, b, c, d, f0, f1, v0, v1, n_flag, col)

	var m_coc := ArrayMesh.new()
	st_coc.index()
	st_coc.commit(m_coc)
	m_coc.surface_set_material(0, KT.vat_lieu_tre())
	st_day.index()
	st_day.commit(m_coc)
	m_coc.surface_set_material(1, KT.vat_lieu_day_rao())
	var mi_coc := MeshInstance3D.new()
	mi_coc.name = "CocTieuSanDua"
	mi_coc.mesh = m_coc
	mi_coc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cha.add_child(mi_coc)

	st_co.index()
	var m_co := st_co.commit()
	var mat_co := ShaderMaterial.new()
	mat_co.shader = load("res://shaders/co.gdshader")
	mat_co.set_shader_parameter("tex_vai_nor", load("res://thu_tuc/pbr/cotton_jersey/nor.jpg"))
	mat_co.set_shader_parameter("tex_nhieu", load("res://thu_tuc/pbr/nhieu_bake.png"))
	mat_co.set_shader_parameter("huong_gio", Vector2(0.84, 0.54))
	mat_co.set_shader_parameter("cuong_do_gio", 1.12)
	m_co.surface_set_material(0, mat_co)
	var mi_co := MeshInstance3D.new()
	mi_co.name = "CoHieuSanDua"
	mi_co.mesh = m_co
	mi_co.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cha.add_child(mi_co)


func _quad_co(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, f0: float, f1: float, u0: float, u1: float, n_flag: Vector3, col: Color) -> void:
	st.set_normal(n_flag)
	for v in [[a, Vector2(u0, f0)], [b, Vector2(u0, f1)], [c, Vector2(u1, f1)],
			[a, Vector2(u0, f0)], [c, Vector2(u1, f1)], [d, Vector2(u1, f0)]]:
		st.set_color(col)
		st.set_uv(v[1])
		st.add_vertex(v[0])


## Cờ đuôi nheo chia 4 tầng lưới (7 tam giác/lá) để thổi phất phới uốn lượn mềm trong gió thay vì tam giác cứng!
func _them_co_duoi_nheo(st: SurfaceTool, v0: Vector3, v1: Vector3, tip: Vector3, n_co: Vector3, col: Color) -> void:
	st.set_normal(n_co)
	var tiers := 4
	for k in tiers:
		var f0 := float(k) / float(tiers)
		var f1 := float(k + 1) / float(tiers)
		var l0 := v0.lerp(tip, f0)
		var r0 := v1.lerp(tip, f0)
		var l1 := v0.lerp(tip, f1)
		var r1 := v1.lerp(tip, f1)
		if k < tiers - 1:
			for v in [[l0, Vector2(0.0, f0)], [r0, Vector2(1.0, f0)], [r1, Vector2(1.0, f1)],
					[l0, Vector2(0.0, f0)], [r1, Vector2(1.0, f1)], [l1, Vector2(0.0, f1)]]:
				st.set_color(col); st.set_uv(v[1]); st.add_vertex(v[0])
		else:
			for v in [[l0, Vector2(0.0, f0)], [r0, Vector2(1.0, f0)], [tip, Vector2(0.5, 1.0)]]:
				st.set_color(col); st.set_uv(v[1]); st.add_vertex(v[0])


# ------------------------------------------------------------------ 7b. ĐẠO CỤ DÂN GIAN & LỄ HỘI PHOTOGRAMMETRY CC0 (POLY HAVEN)

func _tao_dao_cu_cc0() -> void:
	var nhom := Node3D.new()
	nhom.name = "DaoCuLeHoiCC0"
	add_child(nhom)

	# 1) Lu / chậu gốm sành (ceramic_pot = 3.5k tri) quanh rạp lễ, cổng chào, khán đài & sân chùa
	var m_lu := _trich_mesh_gltf(DIR_PROPS + "ceramic_pot/ceramic_pot_1k.gltf", 0, false)
	if m_lu:
		var pts_lu := [
			Vector2(-29.5, -33.2), Vector2(-38.5, -33.6), Vector2(-52.2, -33.8),
			Vector2(29.5, -33.2), Vector2(38.5, -33.5), Vector2(52.4, -33.6),
			Vector2(-33.8, 33.8), Vector2(-42.5, 34.0), Vector2(33.8, 33.8), Vector2(42.5, 34.0),
			Vector2(-77.0, -6.5), Vector2(-77.0, 6.5), Vector2(-19.5, -33.0), Vector2(19.5, -33.0),
			Vector2(-76.0, -56.0), Vector2(-72.0, -58.5),
			# Lu đựng nước mưa dân dã ngay trước sân nhà 3 gian mái ngói & xóm làng ven đê
			Vector2(36.2, -52.4), Vector2(35.3, -53.2), Vector2(45.8, -53.0), Vector2(-90.5, -42.5),
			Vector2(-114.0, -47.5), Vector2(-113.2, -48.6), Vector2(-124.5, -32.0),
			Vector2(-113.0, 44.5), Vector2(-95.0, 62.5), Vector2(65.5, -60.5), Vector2(90.0, -54.5),
		]
		var tf_lu: Array[Transform3D] = []
		for p_uv in pts_lu:
			var w := san_sang_the_gioi((p_uv as Vector2).x, (p_uv as Vector2).y)
			var y := cao_dat(w.x, w.y, 1.15)
			var sc := _rng.randf_range(0.95, 1.35)
			tf_lu.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(w.x, y - 0.02, w.y)))
		_tao_multimesh_4_goc(nhom, "LuGomSanh", m_lu, tf_lu, false, [], 0.24 if _la_mobile else 0.32, 86.0 if _la_mobile else 130.0, 10.0 if _la_mobile else 16.0)

	# 2) Thùng gỗ múc nước tắm bò & khu vực chuẩn bị nài (wooden_bucket_01 = 4.4k tri)
	var m_xo := _trich_mesh_gltf(DIR_PROPS + "wooden_bucket_01/wooden_bucket_01_1k.gltf", 0, false)
	if m_xo:
		var pts_xo := [
			Vector2(-76.8, -8.0), Vector2(-76.5, -7.2), Vector2(-76.8, 7.8), Vector2(-75.2, 8.6),
			Vector2(-31.0, -32.6), Vector2(-46.0, -32.8), Vector2(31.5, -32.6), Vector2(46.2, -32.8),
			Vector2(-36.0, 32.8), Vector2(36.0, 32.8), Vector2(21.5, 31.4), Vector2(17.2, 31.6),
			Vector2(-15.0, 31.8), Vector2(76.4, -7.5),
		]
		var tf_xo: Array[Transform3D] = []
		for p_uv in pts_xo:
			var w := san_sang_the_gioi((p_uv as Vector2).x, (p_uv as Vector2).y)
			var y := cao_dat(w.x, w.y, 1.15)
			var sc := _rng.randf_range(1.05, 1.32)
			tf_xo.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(w.x, y - 0.01, w.y)))
		_tao_multimesh_4_goc(nhom, "ThungGoTamBo", m_xo, tf_xo, false, [], 0.24 if _la_mobile else 0.32, 82.0 if _la_mobile else 120.0, 10.0 if _la_mobile else 12.0)

	# 3) Ghế đẩu gỗ dân dã dưới rạp lễ & khu ban giám khảo (wooden_stool_01 = 10.9k tri)
	var m_ghe := _trich_mesh_gltf(DIR_PROPS + "wooden_stool_01/wooden_stool_01_1k.gltf", 0, false)
	if m_ghe:
		var pts_ghe := [
			Vector2(-32.5, -35.2), Vector2(-35.4, -35.5), Vector2(-46.8, -35.3), Vector2(-49.2, -35.6),
			Vector2(32.5, -35.2), Vector2(35.6, -35.4), Vector2(46.8, -35.3), Vector2(49.5, -35.5),
			Vector2(-36.5, 35.6), Vector2(-39.5, 35.8), Vector2(36.5, 35.6), Vector2(39.4, 35.8),
		]
		var tf_ghe: Array[Transform3D] = []
		for p_uv in pts_ghe:
			var w := san_sang_the_gioi((p_uv as Vector2).x, (p_uv as Vector2).y)
			var y := cao_dat(w.x, w.y, 1.15)
			var nor := _phap_tuyen_dat(w.x, w.y)
			var sc := _rng.randf_range(0.95, 1.10)
			tf_ghe.append(Transform3D(_basis_bam_doc(_rng.randf() * TAU, nor, 0.45).scaled(Vector3.ONE * sc), Vector3(w.x, y - 0.03, w.y)))
		_tao_multimesh_4_goc(nhom, "GheDauRapLe", m_ghe, tf_ghe, false, [], 0.18 if _la_mobile else 0.25, 76.0 if _la_mobile else 110.0, 8.0 if _la_mobile else 10.0)

	# 4) Thúng / rổ đan mây tre (wicker_basket_01 = 22.2k tri -> chọn 6 chiếc tiêu điểm gần tiền cảnh)
	var m_ro := _trich_mesh_gltf(DIR_PROPS + "wicker_basket_01/wicker_basket_01_1k.gltf", 0, false)
	if m_ro:
		var pts_ro := [
			Vector2(18.5, 31.8), Vector2(23.0, 32.2), Vector2(-33.5, -33.5),
			Vector2(33.5, -33.5), Vector2(-76.2, -5.8), Vector2(37.5, 33.6),
		]
		var tf_ro: Array[Transform3D] = []
		for p_uv in pts_ro:
			var w := san_sang_the_gioi((p_uv as Vector2).x, (p_uv as Vector2).y)
			var y := cao_dat(w.x, w.y, 1.15)
			var sc := _rng.randf_range(1.25, 1.55)
			tf_ro.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(w.x, y - 0.01, w.y)))
		_tao_multimesh_4_goc(nhom, "RoMayTre", m_ro, tf_ro, false, [], 0.16 if _la_mobile else 0.22, 74.0 if _la_mobile else 110.0, 8.0 if _la_mobile else 10.0)

	# 5) Gốc cây cổ thụ mục rỗng rêu mốc thủ tục (~380 tri/gốc -> tiết kiệm 406k tri so với tree_stump_01 41k tri!)
	var m_goc := _tao_mesh_goc_cay_muc()
	if m_goc:
		var pts_goc := [
			Vector2(28.0, 40.5), Vector2(-56.0, -43.0), Vector2(64.0, -42.5), Vector2(-46.0, 42.0),
			Vector2(48.0, -47.0), Vector2(14.0, 43.0), Vector2(-86.0, -34.0), Vector2(-94.0, 14.0),
			Vector2(84.0, -16.0), Vector2(-24.0, -45.0), Vector2(36.0, -48.0), Vector2(-72.0, 46.0),
		]
		var tf_goc: Array[Transform3D] = []
		for p_uv in pts_goc:
			var w := san_sang_the_gioi((p_uv as Vector2).x, (p_uv as Vector2).y)
			var y := cao_dat(w.x, w.y, 0.8)
			var nor := _phap_tuyen_dat(w.x, w.y)
			var sc := _rng.randf_range(0.95, 1.48)
			tf_goc.append(Transform3D(_basis_bam_doc(_rng.randf() * TAU, nor, 0.65).scaled(Vector3.ONE * sc), Vector3(w.x, y - 0.12, w.y)))
		_tao_multimesh_4_goc(nhom, "GocCayReu", m_goc, tf_goc, false, [], 1.0, 125.0, 14.0)

	# 6) Bàn gỗ nông thôn (wooden_table_02 = 196 tri!) dưới các rạp lễ & khu ban giám khảo
	var m_ban := _trich_mesh_gltf(DIR_PROPS + "wooden_table_02/wooden_table_02_1k.gltf", 0, false)
	if m_ban:
		var pts_ban := [
			Vector2(-34.0, -35.8), Vector2(-48.0, -35.8), Vector2(34.0, -35.8), Vector2(48.0, -35.8),
			Vector2(-38.0, 36.2), Vector2(38.0, 36.2), Vector2(-16.0, -32.8), Vector2(16.0, -32.8),
			Vector2(-77.5, -8.5), Vector2(-77.5, 8.5),
		]
		var tf_ban: Array[Transform3D] = []
		for p_uv in pts_ban:
			var w := san_sang_the_gioi((p_uv as Vector2).x, (p_uv as Vector2).y)
			var y := cao_dat(w.x, w.y, 1.15)
			var nor := _phap_tuyen_dat(w.x, w.y)
			tf_ban.append(Transform3D(_basis_bam_doc(-goc_san + _rng.randf_range(-0.12, 0.12), nor, 0.45).scaled(Vector3.ONE * 1.12), Vector3(w.x, y - 0.04, w.y)))
		_tao_multimesh_4_goc(nhom, "BanGoRapLeCC0", m_ban, tf_ban, false, [], 1.0, 115.0, 12.0)

	# 7) Băng ghế gỗ cũ (painted_wooden_bench = 630 tri!) dọc khu rạp lễ, khán đài & sân chùa
	var m_bang := _trich_mesh_gltf(DIR_PROPS + "painted_wooden_bench/painted_wooden_bench_1k.gltf", 0, false)
	if m_bang:
		var pts_bg := [
			[Vector2(-26.0, -34.2), 0.0], [Vector2(-41.0, -34.5), 0.0], [Vector2(26.0, -34.2), 0.0],
			[Vector2(41.0, -34.5), 0.0], [Vector2(-28.0, 34.4), PI], [Vector2(28.0, 34.4), PI],
			[Vector2(14.0, 34.2), PI], [Vector2(-14.0, 34.2), PI], [Vector2(-72.0, -50.5), 0.4],
			[Vector2(-63.5, -56.0), -0.3], [Vector2(-78.0, -11.0), PI * 0.5], [Vector2(-78.0, 11.0), PI * 0.5],
		]
		var tf_bg: Array[Transform3D] = []
		for it in pts_bg:
			var p_uv: Vector2 = it[0]
			var yaw: float = float(it[1]) - goc_san
			var w := san_sang_the_gioi(p_uv.x, p_uv.y)
			var yc := cao_dat(w.x, w.y, 1.15)
			var dx_b := cos(yaw) * 0.85
			var dz_b := -sin(yaw) * 0.85
			var y_min_b := minf(yc, minf(cao_dat(w.x - dx_b, w.y - dz_b, yc), cao_dat(w.x + dx_b, w.y + dz_b, yc)))
			var nor := _phap_tuyen_dat(w.x, w.y)
			tf_bg.append(Transform3D(_basis_bam_doc(yaw, nor, 0.78).scaled(Vector3.ONE * 1.15), Vector3(w.x, lerpf(yc, y_min_b, 0.55) - 0.06, w.y)))
		_tao_multimesh_4_goc(nhom, "BangGheGoCC0", m_bang, tf_bg, false, [], 1.0, 115.0, 12.0)

	# 8) Thùng gỗ nông sản (wooden_crate_01 = 6.5k tri) quanh khu chuẩn bị bò & rạp tiếp nước
	var m_thung := _trich_hop_gltf(DIR_PROPS + "wooden_crate_01/wooden_crate_01_1k.gltf", [], false, false)
	if m_thung:
		var pts_th := [
			Vector2(-77.2, -9.8), Vector2(-77.8, -10.4), Vector2(-77.4, 9.8), Vector2(-36.5, -36.5),
			Vector2(36.5, -36.5), Vector2(-40.5, 36.8), Vector2(40.5, 36.8), Vector2(20.5, 32.8),
		]
		var tf_th: Array[Transform3D] = []
		for p_uv in pts_th:
			var w := san_sang_the_gioi((p_uv as Vector2).x, (p_uv as Vector2).y)
			var y := cao_dat(w.x, w.y, 1.15)
			var nor := _phap_tuyen_dat(w.x, w.y)
			var sc := _rng.randf_range(1.0, 1.25)
			tf_th.append(Transform3D(_basis_bam_doc(_rng.randf() * TAU, nor, 0.50).scaled(Vector3.ONE * sc), Vector3(w.x, y - 0.04, w.y)))
		_tao_multimesh_4_goc(nhom, "ThungGoNongSanCC0", m_thung, tf_th, false, [], 0.30, 115.0, 12.0)

	# 9) Đèn lồng gỗ lễ hội phát sáng ấm (wooden_lantern_01 = 8.3k tri) treo dọc hiên Khán đài & Cổng chào
	var m_den := _trich_hop_gltf(DIR_PROPS + "wooden_lantern_01/wooden_lantern_01_1k.gltf", [], false, false, true)
	if m_den:
		var cha_san := san_dua if san_dua else self
		var le_hoi_n := cha_san.get_node_or_null("CongTrinhLeHoi")
		var kd_y := 1.11
		var cg_y := 1.09
		if le_hoi_n:
			var n_kd := le_hoi_n.get_node_or_null("KhanDaiChinh") as Node3D
			var n_cg := le_hoi_n.get_node_or_null("CongChao") as Node3D
			if n_kd: kd_y = n_kd.position.y
			if n_cg: cg_y = n_cg.position.y
		var y_den_kd := kd_y + 4.64
		var y_den_cg := cg_y + 5.16
		var pts_den := [
			# Dọc hiên Khán đài chính (hai đèn giữa đối xứng hai bên rìa băng-rôn ±4.61m, không che chữ!)
			Vector3(-15.5, y_den_kd, -32.8), Vector3(-10.5, y_den_kd, -32.8), Vector3(-5.6, y_den_kd, -32.8),
			Vector3(5.6, y_den_kd, -32.8), Vector3(10.5, y_den_kd, -32.8), Vector3(15.5, y_den_kd, -32.8),
			# Hai bên Cổng chào chính (tự bám theo cao độ thực của CongChao!)
			Vector3(-78.0, y_den_cg, -4.1), Vector3(-78.0, y_den_cg, 4.1),
		]
		var tf_den: Array[Transform3D] = []
		for p3 in pts_den:
			tf_den.append(Transform3D(Basis().scaled(Vector3.ONE * 1.15), p3))
		_tao_multimesh_4_goc(cha_san, "DenLongLeHoiCC0", m_den, tf_den, false, [], 0.16 if _la_mobile else 0.25, 92.0 if _la_mobile else 115.0, 12.0 if _la_mobile else 15.0)

	# 10) Hàng rào tre dân dã quanh sân nhà xóm làng gần sân đấu (siêu nhẹ ~700 tri, tăng đậm chất thôn quê An Giang!)
	var st_rx := SurfaceTool.new()
	st_rx.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ds_rao_xom := [
		[Vector2(-124.0, -57.0), Vector2(-111.0, -55.0)],
		[Vector2(-111.0, -55.0), Vector2(-111.0, -45.5)],
		[Vector2(-134.0, -40.5), Vector2(-122.0, -40.0)],
		[Vector2(-122.0, 41.5), Vector2(-110.0, 42.5)],
		[Vector2(-104.0, 59.5), Vector2(-92.0, 60.0)],
		[Vector2(56.0, -57.5), Vector2(69.0, -57.0)],
		[Vector2(86.0, -51.5), Vector2(98.5, -51.0)],
	]
	for cap in ds_rao_xom:
		var a_uv: Vector2 = cap[0]
		var b_uv: Vector2 = cap[1]
		var segs := maxi(3, int(a_uv.distance_to(b_uv) / 2.2))
		var prev_p := Vector3.ZERO
		for s in segs + 1:
			var t := float(s) / float(segs)
			var p_uv := a_uv.lerp(b_uv, t)
			var w := san_sang_the_gioi(p_uv.x, p_uv.y)
			var y := cao_dat(w.x, w.y, 0.7)
			var p3 := Vector3(w.x, y, w.y)
			var lean_r := Vector3(sin(float(s) * 2.3 + a_uv.x) * 0.06, 0.0, cos(float(s) * 1.9 + a_uv.y) * 0.06)
			KT.dam(st_rx, p3 - Vector3(0, 0.42, 0), p3 + Vector3(0, 1.08 + sin(float(s) * 3.1) * 0.08, 0) + lean_r, 0.076, Color.WHITE)
			if s > 0:
				KT.dam(st_rx, prev_p + Vector3(0, 0.78, 0), p3 + Vector3(0, 0.78, 0), 0.024, Color.WHITE)
				KT.dam(st_rx, prev_p + Vector3(0, 0.40, 0), p3 + Vector3(0, 0.40, 0), 0.022, Color.WHITE)
			prev_p = p3
	st_rx.index()
	var m_rx := st_rx.commit()
	m_rx.surface_set_material(0, KT.vat_lieu_tre())
	var mi_rx := MeshInstance3D.new()
	mi_rx.name = "HangRaoXomLang"
	mi_rx.mesh = m_rx
	mi_rx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi_rx.visibility_range_end = 160.0
	nhom.add_child(mi_rx)


# ------------------------------------------------------------------ 8. KHÁN GIẢ ĐỨNG KÍN BỜ RUỘNG & KHÁN ĐÀI

func _tao_khan_gia() -> void:
	var mat := NapMesh.shader_mat("res://thu_tuc/shaders/dam_dong.gdshader")
	var m_nam := NapMesh.tao("nguoi_nam", [mat], true)
	var m_nu := NapMesh.tao("nguoi_nu", [mat], true)

	# Chia khán giả thành 2 lớp bóng (hàng đầu đổ bóng, hàng sau & trong rạp không đổ bóng -> giảm 1.5M tam giác bóng!)
	# và 4 khu vực để frustum-cull + LOD tối ưu.
	var nhom_tf_nam := [[], [], [], []]
	var nhom_cu_nam := [[], [], [], []]
	var nhom_tf_nu := [[], [], [], []]
	var nhom_cu_nu := [[], [], [], []]
	var bong_tf_nam: Array[Transform3D] = []
	var bong_cu_nam: Array[Color] = []
	var bong_tf_nu: Array[Transform3D] = []
	var bong_cu_nu: Array[Color] = []

	var cha := san_dua if san_dua else self
	var le_hoi := cha.get_node_or_null("CongTrinhLeHoi")

	if le_hoi and le_hoi.has_meta("ghe_kd"):
		var ghe: Array = le_hoi.get_meta("ghe_kd")
		var kd_tf: Transform3D = le_hoi.get_meta("kd_tf")
		for g in ghe:
			if _rng.randf() < 0.25:
				continue
			var p: Vector3 = kd_tf * (g as Vector3)
			p.x += _rng.randf_range(-0.12, 0.12)
			p.z += _rng.randf_range(-0.08, 0.08)
			var q := 0 if p.x < 0.0 else 1
			_them_kg(p, PI + _rng.randf_range(-0.22, 0.22), nhom_tf_nam[q], nhom_cu_nam[q], nhom_tf_nu[q], nhom_cu_nu[q], 0.85)

	for hang in 3:
		var u := -73.0
		while u <= 73.0:
			if hang > 0 and absf(u) < 19.5:
				u += 1.1
				continue
			if _rng.randf() < 0.25 + hang * 0.12:
				u += _rng.randf_range(0.8, 1.2)
				continue
			var vv := -32.5 - hang * 1.25 + _rng.randf_range(-0.20, 0.20)
			var w := san_sang_the_gioi(u, vv)
			var y := cao_dat(w.x, w.y, 1.2)
			if y < 0.78:
				u += 1.0
				continue
			if hang == 0:
				_them_kg(Vector3(u, y, vv), PI + _rng.randf_range(-0.35, 0.35), bong_tf_nam, bong_cu_nam, bong_tf_nu, bong_cu_nu, 0.78)
			else:
				var q := 0 if u < 0.0 else 1
				_them_kg(Vector3(u, y, vv), PI + _rng.randf_range(-0.35, 0.35), nhom_tf_nam[q], nhom_cu_nam[q], nhom_tf_nu[q], nhom_cu_nu[q], 0.72)
			u += _rng.randf_range(0.95, 1.40)

	for hang in 2:
		var u := -72.0
		while u <= 72.0:
			if u > 62.0:
				u += 1.5
				continue
			if _rng.randf() < 0.35 + hang * 0.15:
				u += _rng.randf_range(1.0, 1.5)
				continue
			var vv := 32.5 + hang * 1.25 + _rng.randf_range(-0.20, 0.20)
			var w := san_sang_the_gioi(u, vv)
			var y := cao_dat(w.x, w.y, 1.2)
			if y < 0.78:
				u += 1.1
				continue
			if hang == 0:
				_them_kg(Vector3(u, y, vv), _rng.randf_range(-0.35, 0.35), bong_tf_nam, bong_cu_nam, bong_tf_nu, bong_cu_nu, 0.68)
			else:
				var q := 2 if u < 0.0 else 3
				_them_kg(Vector3(u, y, vv), _rng.randf_range(-0.35, 0.35), nhom_tf_nam[q], nhom_cu_nam[q], nhom_tf_nu[q], nhom_cu_nu[q], 0.65)
			u += _rng.randf_range(1.15, 1.75)

	for side in [-1.0, 1.0]:
		var v := -26.0
		while v <= 26.0:
			if (side < 0.0 and absf(v) < 7.6) or (side > 0.0 and v > 21.0):
				v += 1.3
				continue
			if _rng.randf() < 0.42:
				v += _rng.randf_range(0.9, 1.4)
				continue
			var uu: float = side * (78.4 + _rng.randf_range(0.0, 2.0))
			var w := san_sang_the_gioi(uu, v)
			var y := cao_dat(w.x, w.y, 1.2)
			if y < 0.78:
				v += 1.1
				continue
			var q := (0 if v < 0.0 else 2) + (0 if side < 0.0 else 1)
			var yaw := (PI * 0.5 if side > 0.0 else -PI * 0.5) + _rng.randf_range(-0.3, 0.3)
			_them_kg(Vector3(uu, y, v), yaw, nhom_tf_nam[q], nhom_cu_nam[q], nhom_tf_nu[q], nhom_cu_nu[q], 0.68)
			v += _rng.randf_range(1.1, 1.6)

	var nhom := Node3D.new()
	nhom.name = "KhanGia"
	cha.add_child(nhom)
	var tong := bong_tf_nam.size() + bong_tf_nu.size()
	# Chia 4 góc phần tư cho CẢ khán giả hàng đầu -> frustum-cull 50-70% người sau lưng camera & chọn đúng LOD theo khoảng cách (0% giảm chất lượng trước mặt!)
	if not bong_tf_nam.is_empty():
		_tao_multimesh_4_goc(nhom, "KhanGiaHangDauNam", m_nam, bong_tf_nam, false, bong_cu_nam, 0.26 if _la_mobile else 0.55, 112.0 if _la_mobile else 165.0, 14.0 if _la_mobile else 18.0)
	if not bong_tf_nu.is_empty():
		_tao_multimesh_4_goc(nhom, "KhanGiaHangDauNu", m_nu, bong_tf_nu, false, bong_cu_nu, 0.26 if _la_mobile else 0.55, 112.0 if _la_mobile else 165.0, 14.0 if _la_mobile else 18.0)
	if _la_mobile:
		var all_nam_tf: Array[Transform3D] = []
		var all_nam_cu: Array[Color] = []
		var all_nu_tf: Array[Transform3D] = []
		var all_nu_cu: Array[Color] = []
		for q in 4:
			for it in nhom_tf_nam[q]: all_nam_tf.append(it)
			for ic in nhom_cu_nam[q]: all_nam_cu.append(ic)
			for it in nhom_tf_nu[q]: all_nu_tf.append(it)
			for ic in nhom_cu_nu[q]: all_nu_cu.append(ic)
		if not all_nam_tf.is_empty():
			_tao_multimesh_4_goc(nhom, "KhanGiaNam", m_nam, all_nam_tf, false, all_nam_cu, 0.10, 118.0, 14.0)
		if not all_nu_tf.is_empty():
			_tao_multimesh_4_goc(nhom, "KhanGiaNu", m_nu, all_nu_tf, false, all_nu_cu, 0.10, 118.0, 14.0)
		tong += all_nam_tf.size() + all_nu_tf.size()
	else:
		for q in 4:
			var t_nam: Array[Transform3D] = []
			var c_nam: Array[Color] = []
			var t_nu: Array[Transform3D] = []
			var c_nu: Array[Color] = []
			t_nam.assign(nhom_tf_nam[q]); c_nam.assign(nhom_cu_nam[q])
			t_nu.assign(nhom_tf_nu[q]); c_nu.assign(nhom_cu_nu[q])
			if not t_nam.is_empty():
				var m1 := _tao_multimesh_vao(nhom, "KhanGiaNam_%d" % q, m_nam, t_nam, false, c_nam)
				m1.lod_bias = 0.20
				m1.visibility_range_end = 135.0
				m1.visibility_range_end_margin = 16.0
			if not t_nu.is_empty():
				var m2 := _tao_multimesh_vao(nhom, "KhanGiaNu_%d" % q, m_nu, t_nu, false, c_nu)
				m2.lod_bias = 0.20
				m2.visibility_range_end = 135.0
				m2.visibility_range_end_margin = 16.0
			tong += t_nam.size() + t_nu.size()
	print("[BanDoBayNui] Khán giả: %d người (tối ưu LOD + cull 135-155m, 0 shadow overhead)" % tong)


func _them_kg(pos: Vector3, yaw: float, tf_nam: Array, cu_nam: Array, tf_nu: Array, cu_nu: Array, reo_prob: float) -> void:
	var sc := _rng.randf_range(0.93, 1.07)
	var tf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), pos)
	var reo := _rng.randf_range(0.5, 1.0) if _rng.randf() < reo_prob else _rng.randf_range(0.0, 0.2)
	var cu := Color(_rng.randf(), _rng.randf(), _rng.randf(), reo)
	if _rng.randf() < 0.56:
		tf_nam.append(tf); cu_nam.append(cu)
	else:
		tf_nu.append(tf); cu_nu.append(cu)


# ------------------------------------------------------------------ tiện ích MultiMesh

func _tao_multimesh(ten: String, mesh: Mesh, ds: Array[Transform3D], bong: bool, cu: Array[Color] = []) -> MultiMeshInstance3D:
	return _tao_multimesh_vao(self, ten, mesh, ds, bong, cu)


func _tao_multimesh_vao(cha: Node3D, ten: String, mesh: Mesh, ds: Array[Transform3D], bong: bool, cu: Array[Color] = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	if not cu.is_empty():
		mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = ds.size()
	for i in ds.size():
		mm.set_instance_transform(i, ds[i])
		if not cu.is_empty():
			mm.set_instance_custom_data(i, cu[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = ten
	mmi.multimesh = mm
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bong else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cha.add_child(mmi)
	return mmi


## Tách MultiMesh bao quanh sân thành 4 góc phần tư (NW/NE/SW/SE) để GPU frustum-cull sạch phần sau lưng camera
## và kích hoạt đúng Mesh LOD theo cự ly từng cụm (thay vì 1 AABB khổng lồ luôn ở cự ly 0m -> giữ 100% LOD0 trước mặt!).
func _tao_multimesh_4_goc(cha: Node3D, ten: String, mesh: Mesh, ds: Array[Transform3D], bong: bool, cu: Array[Color] = [], lod_b := 1.0, vis_end := 0.0, vis_margin := 14.0) -> void:
	if _la_mobile:
		lod_b *= 0.76
		if vis_end > 0.0 and vis_end < 450.0:
			vis_end *= (0.68 if vis_end < 280.0 else 0.66)
			vis_margin = minf(vis_margin, vis_end * 0.18)
	# Tách 4 góc phần tư cho nhóm nhiều cá thể HOẶC mesh nặng (>=600 đỉnh/cá thể như RoMayTre 22k, GheDau 11k, CayCoThu 20k, BuiLaRay 7.6k) -> frustum-cull sau lưng camera + kích hoạt đúng LOD cự ly!
	var la_mesh_nang := (mesh is ArrayMesh) and (mesh as ArrayMesh).get_surface_count() > 0 and (mesh as ArrayMesh).surface_get_array_len(0) >= 600
	var min_split := 3 if la_mesh_nang else (8 if bong else 16)
	if ds.size() <= min_split:
		var mmi0 := _tao_multimesh_vao(cha, "%s_Q0" % ten, mesh, ds, bong, cu)
		mmi0.lod_bias = lod_b
		if vis_end > 0.0:
			mmi0.visibility_range_end = vis_end
			mmi0.visibility_range_end_margin = vis_margin
		return
	# Trên Mobile: nhóm trải rộng (>70m) tách 2 Vành đai đồng tâm x 6 cung 60° = 12 cụm gọn (khắc phục lỗi kẹt AABB LOD0 ở hình quạt xuyên tâm + giữ góc frustum hẹp 60°!); nhóm dải hẹp quanh bờ chia 8 cung 45°!
	var n_sec := 8 if (_la_mobile and ds.size() >= 64) else 4
	var dung_vanh_dai := false
	var r_split_sq := 95.0 * 95.0
	if n_sec == 8:
		var r_min := 1e9
		var r_max := 0.0
		for i in ds.size():
			var p0 := ds[i].origin
			var rr := sqrt(p0.x * p0.x + p0.z * p0.z)
			if rr < r_min:
				r_min = rr
			if rr > r_max:
				r_max = rr
		if (r_max - r_min) > 70.0:
			dung_vanh_dai = true
			n_sec = 12
			var r_sp := clampf(r_min + (r_max - r_min) * 0.34, 84.0, 260.0)
			r_split_sq = r_sp * r_sp
	var q_tf: Array = []
	var q_cu: Array = []
	for _si in n_sec:
		q_tf.append([])
		q_cu.append([])
	var co_cu := not cu.is_empty()
	for i in ds.size():
		var p := ds[i].origin
		var q: int
		if dung_vanh_dai:
			var ring := 1 if (p.x * p.x + p.z * p.z) >= r_split_sq else 0
			var ang6 := atan2(p.z, p.x) + PI
			var sec6 := clampi(int(floorf(ang6 / (TAU / 6.0))), 0, 5)
			q = ring * 6 + sec6
		elif n_sec == 8:
			var ang := atan2(p.z, p.x) + PI
			q = clampi(int(floorf(ang / (TAU / 8.0))), 0, 7)
		else:
			q = (1 if p.x >= 0.0 else 0) + (2 if p.z >= 0.0 else 0)
		q_tf[q].append(ds[i])
		if co_cu:
			q_cu[q].append(cu[i])
	for q in n_sec:
		if q_tf[q].is_empty():
			continue
		var t_arr: Array[Transform3D] = []
		t_arr.assign(q_tf[q])
		var c_arr: Array[Color] = []
		if co_cu:
			c_arr.assign(q_cu[q])
		var mmi := _tao_multimesh_vao(cha, "%s_Q%d" % [ten, q], mesh, t_arr, bong, c_arr)
		mmi.lod_bias = lod_b * (0.44 if (dung_vanh_dai and q >= 6) else 1.0)
		if vis_end > 0.0:
			mmi.visibility_range_end = vis_end
			mmi.visibility_range_end_margin = vis_margin


# ------------------------------------------------------------------ 10. MÂY VỜN 8 NÚI, SƯƠNG THUNG LŨNG & KHÓI BAY 3D

static func _tao_mesh_quad_may(chan_duoi := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y0 := 0.0 if chan_duoi else -0.5
	var y1 := 1.0 if chan_duoi else 0.5
	var p0 := Vector3(-0.5, y0, 0.0)
	var p1 := Vector3(0.5, y0, 0.0)
	var p2 := Vector3(0.5, y1, 0.0)
	var p3 := Vector3(-0.5, y1, 0.0)
	for v in [[p0, Vector2(0.0, 1.0)], [p1, Vector2(1.0, 1.0)], [p2, Vector2(1.0, 0.0)],
			[p0, Vector2(0.0, 1.0)], [p2, Vector2(1.0, 0.0)], [p3, Vector2(0.0, 0.0)]]:
		st.set_normal(Vector3(0.0, 0.0, 1.0))
		st.set_uv(v[1])
		st.add_vertex(v[0])
	st.index()
	return st.commit()


func _tao_may_khoi_bay() -> void:
	_may_khoi_root = Node3D.new()
	_may_khoi_root.name = "MayKhoiBay8Nui"
	add_child(_may_khoi_root)

	var sh_mk: Shader = load("res://shaders/may_khoi_3d_mobile.gdshader" if _la_mobile else "res://shaders/may_khoi_3d.gdshader")
	var tex_may: Texture2D = load("res://assets/map/bau_troi/may_cumulus.png")
	var mesh_mid := _tao_mesh_quad_may(false)
	var mesh_bot := _tao_mesh_quad_may(true)

	# 1) Tầng Mây Vờn 8 Núi (18 dải mây lụa trôi chậm ôm quanh vành đai núi xa)
	_mat_may_nui = ShaderMaterial.new()
	_mat_may_nui.shader = sh_mk
	_mat_may_nui.set_shader_parameter("tex_may", tex_may)
	_mat_may_nui.set_shader_parameter("do_mem_do_sau", 30.0)
	_mat_may_nui.set_shader_parameter("cam_gan_0", 65.0)
	_mat_may_nui.set_shader_parameter("cam_gan_1", 170.0)
	_mat_may_nui.set_shader_parameter("sway_amp", 6.5)

	var tf_nui: Array[Transform3D] = []
	var cu_nui: Array[Color] = []
	for i in 18:
		var ang := (float(i) / 18.0) * TAU + _rng.randf_range(-0.10, 0.10)
		var rad := _rng.randf_range(340.0, 1080.0) if (i % 2 == 0) else _rng.randf_range(520.0, 1280.0)
		var px := cos(ang) * rad
		var pz := sin(ang) * rad
		var h_dat := cao_dat(px, pz, 8.0) if rad < 640.0 else 18.0
		var py := maxf(h_dat + _rng.randf_range(26.0, 62.0), _rng.randf_range(42.0, 114.0))
		var w_m := _rng.randf_range(175.0, 330.0)
		var h_m := _rng.randf_range(42.0, 84.0)
		tf_nui.append(Transform3D(Basis().scaled(Vector3(w_m, h_m, 1.0)), Vector3(px, py, pz)))
		cu_nui.append(Color(_rng.randf(), 0.0, _rng.randf_range(0.55, 1.05), _rng.randf_range(0.38, 0.56)))
	var mmi_nui := _tao_multimesh_vao(_may_khoi_root, "MayVon8Nui", mesh_mid, tf_nui, false, cu_nui)
	mmi_nui.material_override = _mat_may_nui
	mmi_nui.extra_cull_margin = 180.0

	# 2) Tầng Sương Mây Thung Lũng (14 dải sương nhẹ trôi quanh rìa đồng lúa, chùa & sau khán đài — KHÔNG che sân đua!)
	_mat_suong_thung = ShaderMaterial.new()
	_mat_suong_thung.shader = sh_mk
	_mat_suong_thung.set_shader_parameter("tex_may", tex_may)
	_mat_suong_thung.set_shader_parameter("do_mem_do_sau", 8.0)
	_mat_suong_thung.set_shader_parameter("cam_gan_0", 12.0)
	_mat_suong_thung.set_shader_parameter("cam_gan_1", 34.0)
	_mat_suong_thung.set_shader_parameter("sway_amp", 2.6)

	var pts_suong := [
		[Vector2(-48.0, -76.0), 58.0, 13.5, 6.2],
		[Vector2(8.0, -82.0), 66.0, 14.5, 7.0],
		[Vector2(62.0, -78.0), 54.0, 13.0, 6.4],
		[Vector2(-98.0, -84.0), 62.0, 15.0, 7.6],
		[Vector2(-128.0, -56.0), 52.0, 12.5, 5.8],
		[Vector2(-132.0, -8.0), 56.0, 13.0, 6.0],
		[Vector2(-124.0, 48.0), 54.0, 12.5, 5.8],
		[Vector2(-74.0, 76.0), 62.0, 14.0, 6.6],
		[Vector2(-8.0, 82.0), 68.0, 14.5, 6.8],
		[Vector2(58.0, 78.0), 58.0, 13.5, 6.4],
		[Vector2(118.0, 48.0), 56.0, 13.0, 6.2],
		[Vector2(130.0, -4.0), 60.0, 13.5, 6.4],
		[Vector2(118.0, -52.0), 56.0, 13.0, 6.4],
		[Vector2(-24.0, -124.0), 86.0, 19.0, 10.5],
	]
	var tf_suong: Array[Transform3D] = []
	var cu_suong: Array[Color] = []
	for item in pts_suong:
		var uv_s: Vector2 = item[0]
		var w_p := san_sang_the_gioi(uv_s.x, uv_s.y)
		var y_d := cao_dat(w_p.x, w_p.y, 0.8)
		tf_suong.append(Transform3D(Basis().scaled(Vector3(float(item[1]), float(item[2]), 1.0)), Vector3(w_p.x, y_d + float(item[3]), w_p.y)))
		cu_suong.append(Color(_rng.randf(), 0.0, _rng.randf_range(0.65, 1.15), _rng.randf_range(0.28, 0.42)))
	var mmi_suong := _tao_multimesh_vao(_may_khoi_root, "SuongBayThungLung", mesh_mid, tf_suong, false, cu_suong)
	mmi_suong.material_override = _mat_suong_thung
	mmi_suong.extra_cull_margin = 48.0
	mmi_suong.visibility_range_end = 680.0
	mmi_suong.visibility_range_end_margin = 60.0

	# 3) Tầng Khói Hương Chùa Miêu Tiên & Khói Lam Chiều Xóm Mèo Trắng (12 cột khói uốn lượn bay lên)
	_mat_khoi_bay = ShaderMaterial.new()
	_mat_khoi_bay.shader = sh_mk
	_mat_khoi_bay.set_shader_parameter("tex_may", tex_may)
	_mat_khoi_bay.set_shader_parameter("do_mem_do_sau", 3.2)
	_mat_khoi_bay.set_shader_parameter("cam_gan_0", 4.5)
	_mat_khoi_bay.set_shader_parameter("cam_gan_1", 15.0)
	_mat_khoi_bay.set_shader_parameter("sway_amp", 0.0)

	var tf_khoi: Array[Transform3D] = []
	var cu_khoi: Array[Color] = []
	# 3A) Khói hương đặt ngay sân gạch trước bậc tam cấp Chùa Miêu Tiên Bắc (rõ chân khói trên sân, tách sạch mái ngói & thân thốt nốt!)
	var diem_huong := [
		[Vector2(-74.0, -55.5), 0.55, 7.6, 15.0, 0.58],
		[Vector2(-79.5, -50.5), 0.70, 7.2, 14.5, 0.52],
		[Vector2(-78.6, -5.8), 1.5, 6.2, 14.0, 0.42],
		[Vector2(-78.6, 5.8), 1.5, 6.2, 14.0, 0.42],
	]
	for dh in diem_huong:
		var uv_h: Vector2 = dh[0]
		var wh := san_sang_the_gioi(uv_h.x, uv_h.y)
		var yh := cao_dat(wh.x, wh.y, 0.8) + float(dh[1])
		tf_khoi.append(Transform3D(Basis().scaled(Vector3(float(dh[2]), float(dh[3]), 1.0)), Vector3(wh.x, yh, wh.y)))
		cu_khoi.append(Color(_rng.randf(), 1.0, _rng.randf_range(0.80, 1.15), float(dh[4])))

	# 3B) Khói hương Chùa Miêu Tiên Nam (theo tọa độ thực _meta.chua)
	for ch in _meta.chua:
		var cx := float(ch[0])
		var cz := float(ch[2])
		var cy := cao_dat(cx, cz, float(ch[1])) + 1.8
		tf_khoi.append(Transform3D(Basis().scaled(Vector3(9.2, 21.0, 1.0)), Vector3(cx + 5.5, cy, cz + 4.5)))
		cu_khoi.append(Color(_rng.randf(), 1.0, _rng.randf_range(0.80, 1.10), 0.50))

	# 3C) Khói lam chiều uốn lượn mảnh từ mái bếp Xóm Mèo Trắng quanh thung lũng
	var bep_xom := [
		Vector2(41.0, -56.0),
		Vector2(-94.0, -45.0),
		Vector2(-114.0, -48.0),
		Vector2(62.0, -58.0),
		Vector2(76.0, -60.0),
		Vector2(-52.0, 62.0),
		Vector2(72.0, 62.0),
	]
	for bp in bep_xom:
		var wb := san_sang_the_gioi(bp.x, bp.y)
		var yb := cao_dat(wb.x, wb.y, 0.8) + 4.1
		var wk := _rng.randf_range(8.2, 10.8)
		var hk := _rng.randf_range(16.5, 22.5)
		tf_khoi.append(Transform3D(Basis().scaled(Vector3(wk, hk, 1.0)), Vector3(wb.x, yb, wb.y)))
		cu_khoi.append(Color(_rng.randf(), 1.0, _rng.randf_range(0.85, 1.25), _rng.randf_range(0.48, 0.58)))

	var mmi_khoi := _tao_multimesh_vao(_may_khoi_root, "KhoiHuongVaBep", mesh_bot, tf_khoi, false, cu_khoi)
	mmi_khoi.material_override = _mat_khoi_bay
	mmi_khoi.extra_cull_margin = 24.0
	mmi_khoi.visibility_range_end = 440.0
	mmi_khoi.visibility_range_end_margin = 45.0

	# Đồng bộ ngay ánh sáng hiện tại nếu AnhSang đã khởi tạo xong trước đó
	var as_node := get_parent().get_node_or_null("AnhSang") if get_parent() else null
	if as_node and as_node.has_method("lam_moi"):
		as_node.call_deferred("lam_moi")


func dat_bat_may_khoi(bat: bool) -> void:
	_bat_may_khoi = bat
	if _may_khoi_root:
		_may_khoi_root.visible = bat


func dat_muc_do_may_khoi(he_so: float) -> void:
	_cuong_do_dh_mk = clampf(he_so, 0.0, 1.5)
	_ap_dung_cuong_do_may_khoi()


func _ap_dung_cuong_do_may_khoi() -> void:
	var c := _cuong_do_dh_mk * _cuong_do_buoi_mk
	if _mat_may_nui:
		_mat_may_nui.set_shader_parameter("cuong_do_chung", c)
	if _mat_suong_thung:
		_mat_suong_thung.set_shader_parameter("cuong_do_chung", c)
	if _mat_khoi_bay:
		_mat_khoi_bay.set_shader_parameter("cuong_do_chung", clampf(_cuong_do_dh_mk * _cuong_do_khoi_buoi, 0.45, 1.50))


func cap_nhat_anh_sang_may_khoi(v_sun: Vector3, mau_nang: Color, mau_suong: Color, buoi_idx: int) -> void:
	if _mat_may_nui == null:
		return
	# Điều chỉnh bảng màu & mật độ theo 3 buổi: Sáng (khói lam bạc thanh nhẹ), Trưa (mây trắng dịu), Chiều (mây viền vàng + khói ngược nắng rực ấm)
	var m_sang := Color(0.98, 0.96, 0.92)
	var m_bong := Color(0.56, 0.64, 0.74)
	var m_khoi := Color(0.78, 0.85, 0.91)
	match buoi_idx:
		0: # Sáng sớm
			_cuong_do_buoi_mk = 1.15
			_cuong_do_khoi_buoi = 0.66
			m_sang = mau_nang.lerp(Color(1.0, 0.97, 0.90), 0.52)
			m_bong = Color(0.58, 0.68, 0.74)
			m_khoi = Color(0.76, 0.84, 0.91)
		1: # Trưa nắng
			_cuong_do_buoi_mk = 0.82
			_cuong_do_khoi_buoi = 0.72
			m_sang = Color(0.98, 0.98, 1.00)
			m_bong = Color(0.60, 0.68, 0.80)
			m_khoi = Color(0.80, 0.86, 0.92)
		_: # Chiều vàng (lõi khói lam tím dịu tương phản nền trời vàng rực, viền bắt nắng ấm!)
			_cuong_do_buoi_mk = 1.10
			_cuong_do_khoi_buoi = 1.34
			m_sang = mau_nang.lerp(Color(1.0, 0.86, 0.62), 0.45)
			m_bong = Color(0.46, 0.44, 0.56)
			m_khoi = Color(0.56, 0.60, 0.70)
	for mat in [_mat_may_nui, _mat_suong_thung, _mat_khoi_bay]:
		if mat == null:
			continue
		mat.set_shader_parameter("huong_mat_troi", v_sun)
		mat.set_shader_parameter("mau_sang", m_sang)
		mat.set_shader_parameter("mau_bong", m_bong)
		mat.set_shader_parameter("mau_khoi", m_khoi)
		mat.set_shader_parameter("mau_suong_xa", mau_suong)
	_ap_dung_cuong_do_may_khoi()
