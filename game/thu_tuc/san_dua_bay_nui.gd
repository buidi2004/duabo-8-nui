extends Node3D
## Cảnh hoàn chỉnh 3D "ĐUA BÒ BẢY NÚI – AN GIANG" (tối ưu chân thật cho GTX 1650 4GB).
## Phím:
##   1 / 2 / 3   : Chiều vàng (God rays) / Sáng sương sớm / Trưa nắng
##   C           : Đổi góc máy (Sát đường đua / Toàn cảnh / Khán đài / Bay tự do)
##   WASD + Q/E  : Bay tự do (giữ chuột phải xoay góc nhìn)
##   F1 / F2 / F3: Mức đồ hoạ GTX 1650 (Thấp / Trung bình / Cao)

const NapMesh := preload("res://thu_tuc/nap_mesh.gd")
const KT := preload("res://thu_tuc/kien_truc.gd")
const XomAG := preload("res://thu_tuc/xom_an_giang.gd")
const DoiBo := preload("res://thu_tuc/doi_bo.gd")
const VetLunDong := preload("res://thu_tuc/vet_lun_dong.gd")
const LuatDuaBo := preload("res://thu_tuc/luat_dua_bo.gd")
const CutsceneDienAnh := preload("res://thu_tuc/cutscene_dien_anh.gd")
const ChuongBoMienTay := preload("res://thu_tuc/chuong_bo_mien_tay.gd")

enum Buoi { CHIEU_VANG, SANG_SOM, TRUA_NANG }
enum Muc { THAP, TRUNG_BINH, CAO, ULTRA }
enum GocCam { THEO_DOI_BO, POV_NAI, CHUONG_BO, TOAN_CANH, KHAN_DAI, BAY_TU_DO }

const BUOI_CFG := {
	Buoi.CHIEU_VANG: {
		"ten": "Chiều vàng 8 Núi",
		"hdri": "res://assets/map/troi/chieu_qwantani_late_afternoon_puresky_4k.hdr",
		"hdri_u": 0.6004,
		"sun_elev": 16.5,
		"sun_azim": -128.0, # chiếu xiên qua hàng thốt nốt phía tây về phía sân đua
		"sun_color": Color(1.0, 0.78, 0.50),
		"sun_energy": 2.95,
		"sky_energy": 1.05,
		"ambient_energy": 0.68,
		"fog_color": Color(0.82, 0.74, 0.60), # sương nắng chiều vàng ấm (FOG_MODE_DEPTH: fog_density là độ mờ tối đa 0..1!)
		"fog_density": 0.78,
		"fog_scatter": 0.55,
		"vol_density": 0.0010,
		"vol_albedo": Color(0.96, 0.84, 0.66),
		"vol_anis": 0.82,
		"vol_sun_energy": 1.05,
		"vol_field": 0.0024,
		"exposure": 0.94,
		"may": 0.57,
		"may_sang": Color(1.0, 0.90, 0.72),
		"may_toi": Color(0.28, 0.35, 0.48),
		"may_vien": Color(1.0, 0.66, 0.28),
		"tia_cuong_do": 0.24,
		"tia_mau": Color(1.0, 0.78, 0.40),
	},
	Buoi.SANG_SOM: {
		"ten": "Sáng sớm sương mù",
		"hdri": "res://assets/map/troi/sang_qwantani_morning_puresky_4k.hdr",
		"hdri_u": 0.6003,
		"sun_elev": 18.0,
		"sun_azim": 62.0,
		"sun_color": Color(1.0, 0.86, 0.66),
		"sun_energy": 2.65,
		"sky_energy": 1.00,
		"ambient_energy": 0.75,
		"fog_color": Color(0.72, 0.79, 0.86),
		"fog_density": 0.85,
		"fog_scatter": 0.35,
		"vol_density": 0.0036,
		"vol_albedo": Color(0.92, 0.95, 0.98),
		"vol_anis": 0.78,
		"vol_sun_energy": 1.65,
		"vol_field": 0.0086,
		"exposure": 1.02,
		"may": 0.48,
		"may_sang": Color(0.98, 0.94, 0.88),
		"may_toi": Color(0.42, 0.48, 0.58),
		"may_vien": Color(1.0, 0.82, 0.56),
		"tia_cuong_do": 0.16,
		"tia_mau": Color(1.0, 0.88, 0.68),
	},
	Buoi.TRUA_NANG: {
		"ten": "Trưa nắng Tỉnh Mèo",
		"hdri": "res://assets/map/troi/trua_kloofendal_48d_partly_cloudy_puresky_4k.hdr",
		"hdri_u": 0.5952,
		"sun_elev": 48.0,
		"sun_azim": -150.0,
		"sun_color": Color(1.0, 0.98, 0.92),
		"sun_energy": 3.2,
		"sky_energy": 1.15,
		"ambient_energy": 0.80,
		"fog_color": Color(0.68, 0.78, 0.90),
		"fog_density": 0.58,
		"fog_scatter": 0.25,
		"vol_density": 0.0006,
		"vol_albedo": Color(0.94, 0.96, 1.0),
		"vol_anis": 0.50,
		"vol_sun_energy": 0.65,
		"vol_field": 0.0014,
		"exposure": 0.94,
		"may": 0.44,
		"may_sang": Color(1.0, 1.0, 0.98),
		"may_toi": Color(0.48, 0.56, 0.68),
		"may_vien": Color(1.0, 0.98, 0.90),
		"tia_cuong_do": 0.04,
		"tia_mau": Color(1.0, 0.96, 0.88),
	},
}

var buoi: Buoi = Buoi.CHIEU_VANG
var muc: Muc = Muc.CAO
var goc_cam: GocCam = GocCam.THEO_DOI_BO

var _env: Environment
var _sky_mat: ShaderMaterial
var _sun: DirectionalLight3D
var _fog_vol: FogVolume
var _fog_mat: FogMaterial
var _mat_tia: ShaderMaterial
var _cac_tia: Array = []
var _cam: Camera3D
var _vet_lun: VetLunDong
var _mat_nuoc: ShaderMaterial
var _doi_bo: Array = []
var _luat: LuatDuaBo
var _cutscene: CutsceneDienAnh
var _chuong_bo: ChuongBoMienTay
var _goc_chuong_idx := 0
var _pha_chuong_khoa := -1 # -1 = Tự động tuần hoàn 3 pha; 0/1/2 = Khóa pha Chăm bò / Đeo ách / Dắt bò để ngắm kỹ!
const GOC_CHUONG_TEN := ["Toàn Cảnh Chuồng", "Cận Cảnh Đeo Ách & Bừa", "Theo Chân Dắt Bò", "Bàn Trà, Ông Hai & Bếp Củi", "Bê Con, Xe Bò & Gà Vườn"]
const PHA_CHUONG_TEN := ["Chăm Bò & Khiêng Ách", "Đeo Ách & Móc Bừa", "Dắt Bò Ra Sân"]
# Bộ giải camera lò xo giảm chấn bậc 2 (critically-damped spring cam -> chuyển góc mượt như cần trục phim, không giật cục!)
var _cam_pos_v := Vector3.ZERO
var _cam_look_cur := Vector3.ZERO
var _cam_look_v := Vector3.ZERO
var _cam_roll_cur := 0.0
var _cam_spring_init := false
var _hud: Label
var _hud_panel: PanelContainer
var _t := 0.0
var _yaw := 0.0
var _pitch := -0.15
var _giu_chuot := false
var _bo_tri: Dictionary = {}
var _grid_n := 0
var _grid_x := PackedFloat32Array()
var _grid_h := PackedFloat32Array()
var _nha_pos: Array[Vector2] = []
var _nhieu_img: Image
var _nhieu_w := 0
var _nhieu_h := 0
var _cam_attr: CameraAttributesPractical

# Hỗ trợ chụp ảnh tự động qua tham số --chup=<thư_mục> (--choi, --cutscene, hoặc --chuongbo!)
var _thu_muc_chup := ""
var _chup_gameplay := false
var _chup_cutscene := false
var _chup_chuong_bo := false
var _dem_khung := 0
var _da_chup := {}
var _khoa_cam := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--chup="):
			_thu_muc_chup = a.substr(7)
		elif a == "--choi":
			_chup_gameplay = true
		elif a == "--cutscene":
			_chup_cutscene = true
		elif a == "--chuongbo":
			_chup_chuong_bo = true
	for a in OS.get_cmdline_args():
		if a.begins_with("--chup="):
			_thu_muc_chup = a.substr(7)
		elif a == "--choi":
			_chup_gameplay = true
		elif a == "--cutscene":
			_chup_cutscene = true
		elif a == "--chuongbo":
			_chup_chuong_bo = true

	get_viewport().use_occlusion_culling = true
	_bo_tri = JSON.parse_string(FileAccess.get_file_as_string("res://thu_tuc/gen/bo_tri.json"))
	_tao_anh_sang_va_bau_troi()
	_tao_dia_hinh_va_nuoc()
	_tao_kien_truc_va_le_hoi()
	_tao_thuc_vat()
	_tao_doi_bo()
	_tao_vach_xuat_phat_dich()
	_tao_camera_va_hud()
	_luat = LuatDuaBo.new()
	add_child(_luat)
	_luat.khoi_tao(_doi_bo[0], _doi_bo[1], _thu_muc_chup != "", _chup_gameplay)
	_cutscene = CutsceneDienAnh.new()
	add_child(_cutscene)
	_cutscene.khoi_tao(_cam, _cam_attr, _doi_bo[0], _doi_bo[1], _luat.am_thanh, _chuong_bo)
	_luat.gan_cutscene(_cutscene)
	ap_dung_buoi(Buoi.CHIEU_VANG)
	ap_dung_do_hoa(Muc.TRUNG_BINH)
	if _chup_cutscene:
		_luat.bat_dau_tran_moi(false)
		_luat.an_tat_ca_ui_cutscene()
		_cutscene.khoa_thoi_gian_chup = true
		_cutscene.bat_dau(CutsceneDienAnh.Kieu.INTRO_TRAN_DAU, _luat.lay_doi_nguoi_choi(), _luat.lay_doi_ai(), 2, true, true)
		_cutscene.nhay_den_moc(10.75)
	elif _chup_chuong_bo:
		_luat.bat_dau_tran_moi(false)
		_luat.an_tat_ca_ui_cutscene()
		_cutscene.khoa_thoi_gian_chup = true
		_cutscene.bat_dau(CutsceneDienAnh.Kieu.INTRO_TRAN_DAU, _luat.lay_doi_nguoi_choi(), _luat.lay_doi_ai(), 2, true, true)
		_cutscene.nhay_den_moc(1.35)


func _tao_anh_sang_va_bau_troi() -> void:
	_sky_mat = NapMesh.shader_mat("res://thu_tuc/shaders/bau_troi_an_giang.gdshader", {
		"tex_nhieu": load("res://thu_tuc/pbr/nhieu_bake.png"),
	})
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_agx_contrast = 1.24
	_env.tonemap_agx_white = 16.0
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.05
	_env.adjustment_saturation = 1.08
	var lut3d := _tao_lut_3d("res://thu_tuc/pbr/lut_chieu_vang.png")
	if lut3d != null:
		_env.adjustment_color_correction = lut3d
	_env.ssao_enabled = true
	_env.ssao_radius = 1.65
	_env.ssao_intensity = 1.95
	_env.ssil_enabled = true
	_env.ssil_intensity = 0.75
	_env.ssr_enabled = true
	_env.ssr_max_steps = 48
	_env.ssr_fade_in = 0.12
	_env.ssr_fade_out = 1.5
	_env.glow_enabled = true
	_env.glow_intensity = 0.16
	_env.glow_bloom = 0.012
	_env.glow_hdr_threshold = 2.45
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_begin = 140.0
	_env.fog_depth_end = 1550.0
	_env.fog_depth_curve = 1.15
	_env.fog_aerial_perspective = 0.85
	_env.fog_sky_affect = 0.18
	_env.volumetric_fog_enabled = true
	_env.volumetric_fog_length = 128.0
	_env.volumetric_fog_detail_spread = 2.0
	_env.volumetric_fog_gi_inject = 0.50
	_env.volumetric_fog_sky_affect = 0.04
	_env.volumetric_fog_temporal_reprojection_enabled = true
	_env.volumetric_fog_temporal_reprojection_amount = 0.90

	_env.sdfgi_enabled = false
	_env.sdfgi_use_occlusion = true
	_env.sdfgi_cascades = 3
	_env.sdfgi_max_distance = 160.0

	_cam_attr = CameraAttributesPractical.new()
	_cam_attr.exposure_multiplier = 0.94
	_cam_attr.auto_exposure_enabled = false

	var we := WorldEnvironment.new()
	we.environment = _env
	we.camera_attributes = _cam_attr
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 138.0
	_sun.directional_shadow_split_1 = 0.28
	_sun.directional_shadow_blend_splits = true
	_sun.shadow_bias = 0.035
	_sun.shadow_normal_bias = 1.25
	_sun.shadow_blur = 1.35
	_sun.light_angular_distance = 0.65
	add_child(_sun)

	# Lớp sương mỏng sát mặt ruộng + 22 luồng tia nắng xiên xuyên hàng thốt nốt (God Rays)
	_fog_vol = FogVolume.new()
	_fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	_fog_vol.size = Vector3(230.0, 11.5, 145.0)
	_fog_vol.position = Vector3(0.0, 5.2, 0.0)
	_fog_mat = FogMaterial.new()
	_fog_mat.density = 0.0056
	_fog_mat.albedo = Color(0.98, 0.85, 0.66)
	_fog_mat.edge_fade = 0.62
	_fog_vol.material = _fog_mat
	add_child(_fog_vol)
	_tao_luong_tia_nang()

	# ReflectionProbe phủ khu vực sân đua để mặt nước phản chiếu cây thốt nốt & chùa
	var rp := ReflectionProbe.new()
	rp.size = Vector3(240.0, 48.0, 160.0)
	rp.position = Vector3(0.0, 16.0, 0.0)
	rp.max_distance = 400.0
	rp.intensity = 0.85
	rp.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(rp)


## Cắt ảnh dải 256x16 thành đúng ImageTexture3D (16x16x16) chuẩn Godot 4 ColorCorrection!
func _tao_lut_3d(path: String) -> ImageTexture3D:
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	if tex == null:
		return null
	var src: Image = tex.get_image()
	if src == null or src.get_width() < 256 or src.get_height() < 16:
		return null
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGB8)
	var slices: Array[Image] = []
	for b in 16:
		var sl := Image.create(16, 16, false, Image.FORMAT_RGB8)
		sl.blit_rect(src, Rect2i(b * 16, 0, 16, 16), Vector2i.ZERO)
		slices.append(sl)
	var t3 := ImageTexture3D.new()
	t3.create(Image.FORMAT_RGB8, 16, 16, 16, false, slices)
	return t3


## Đường tâm con đường đất uốn lượn S từ sân đua lên Chùa Khmer (khớp 100% sinh_tai_nguyen.py).
func _road_cx(z: float) -> float:
	var t := clampf((-z - 46.0) / 100.0, 0.0, 1.0)
	var env := sin(t * PI)
	return (4.2 * sin((z + 46.0) * 0.042) + 1.3 * sin((z + 18.0) * 0.095)) * (0.25 + 0.75 * env)


func _road_dx(z: float) -> float:
	return (_road_cx(z - 0.5) - _road_cx(z + 0.5))


## Lấy độ cao chính xác của mặt đất dia_hinh tại mọi tọa độ (x, z) bằng tìm kiếm nhị phân + nội suy song tuyến.
func _nap_luoi_do_cao() -> void:
	var meta := NapMesh.doc("dia_hinh")
	var verts: PackedVector3Array = NapMesh.mang(meta, 0)[Mesh.ARRAY_VERTEX]
	var n := int(round(sqrt(float(verts.size()))))
	if n * n != verts.size() or n < 4:
		return
	_grid_n = n
	_grid_x.resize(n)
	_grid_h.resize(verts.size())
	for ix in n:
		_grid_x[ix] = verts[ix].x
	for i in verts.size():
		_grid_h[i] = verts[i].y


func _tim_chi_so(v: float) -> Vector2:
	if v <= _grid_x[0]:
		return Vector2(0.0, 0.0)
	if v >= _grid_x[_grid_n - 1]:
		return Vector2(float(_grid_n - 2), 1.0)
	var lo := 0
	var hi := _grid_n - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if _grid_x[mid] <= v:
			lo = mid
		else:
			hi = mid
	var span := maxf(_grid_x[hi] - _grid_x[lo], 1e-5)
	return Vector2(float(lo), clampf((v - _grid_x[lo]) / span, 0.0, 1.0))


func _do_cao_dat(x: float, z: float) -> float:
	if _grid_n < 4:
		return 0.2
	var rx := _tim_chi_so(x)
	var rz := _tim_chi_so(z)
	var ix := int(rx.x)
	var iz := int(rz.x)
	var fx := rx.y
	var fz := rz.y
	var i00 := iz * _grid_n + ix
	var h00 := _grid_h[i00]
	var h10 := _grid_h[i00 + 1]
	var h01 := _grid_h[i00 + _grid_n]
	var h11 := _grid_h[i00 + _grid_n + 1]
	return lerpf(lerpf(h00, h10, fx), lerpf(h01, h11, fx), fz)


## Lấy điểm [pos: Vector3, normal_out: Vector3] chạy dọc chu vi hình oval bo góc (FX=75, FZ=35, R=21) theo tham số u in [0, 1).
func _diem_bo_oval(u: float, offset_r := 0.0) -> Array:
	var hx := 54.0 # FX - R_AR = 75 - 21
	var hz := 14.0 # FZ - R_AR = 35 - 21
	var r := 21.0
	var lh := 2.0 * hx
	var lv := 2.0 * hz
	var lc := 0.5 * PI * r
	var perim := 2.0 * lh + 2.0 * lv + 4.0 * lc
	var s := fposmod(u, 1.0) * perim
	var bx := 0.0
	var bz := 0.0
	var nx := 0.0
	var nz := 0.0
	if s < lh:
		# Bờ Bắc (từ Tây sang Đông)
		bx = -hx + s
		bz = -(hz + r)
		nx = 0.0
		nz = -1.0
	elif s < lh + lc:
		var a := -PI * 0.5 + (s - lh) / r
		bx = hx + r * cos(a)
		bz = -hz + r * sin(a)
		nx = cos(a)
		nz = sin(a)
	elif s < lh + lc + lv:
		bx = hx + r
		bz = -hz + (s - lh - lc)
		nx = 1.0
		nz = 0.0
	elif s < lh + 2.0 * lc + lv:
		var a := (s - lh - lc - lv) / r
		bx = hx + r * cos(a)
		bz = hz + r * sin(a)
		nx = cos(a)
		nz = sin(a)
	elif s < 2.0 * lh + 2.0 * lc + lv:
		bx = hx - (s - lh - 2.0 * lc - lv)
		bz = hz + r
		nx = 0.0
		nz = 1.0
	elif s < 2.0 * lh + 3.0 * lc + lv:
		var a := PI * 0.5 + (s - 2.0 * lh - 2.0 * lc - lv) / r
		bx = -hx + r * cos(a)
		bz = hz + r * sin(a)
		nx = cos(a)
		nz = sin(a)
	elif s < 2.0 * lh + 3.0 * lc + 2.0 * lv:
		bx = -(hx + r)
		bz = hz - (s - 2.0 * lh - 3.0 * lc - lv)
		nx = -1.0
		nz = 0.0
	else:
		var a := PI + (s - 2.0 * lh - 3.0 * lc - 2.0 * lv) / r
		bx = -hx + r * cos(a)
		bz = -hz + r * sin(a)
		nx = cos(a)
		nz = sin(a)
	var px := bx + nx * offset_r
	var pz := bz + nz * offset_r
	return [Vector3(px, _do_cao_dat(px, pz), pz), Vector3(nx, 0.0, nz)]


## Dò chính xác vị trí mép nước hữu cơ (h >= -0.05) hoặc đỉnh bờ đê lượn sóng tại tham số u quanh oval.
func _tim_bo_huu_co(u: float, tim_dinh := true, lech_ngoai := 0.0) -> Array:
	var base := _diem_bo_oval(u, 0.0)
	var p0: Vector3 = base[0]
	var n: Vector3 = base[1]
	if not tim_dinh:
		for step in range(-6, 18):
			var d := float(step) * 0.45
			var px := p0.x + n.x * d
			var pz := p0.z + n.z * d
			var h := _do_cao_dat(px, pz)
			if h >= -0.05:
				var fx := px + n.x * lech_ngoai
				var fz := pz + n.z * lech_ngoai
				return [Vector3(fx, _do_cao_dat(fx, fz), fz), n]
		return [Vector3(p0.x, _do_cao_dat(p0.x, p0.z), p0.z), n]
	var best_h := -9.0
	var best_d := 5.0
	for step in range(2, 22):
		var d := float(step) * 0.45
		var h := _do_cao_dat(p0.x + n.x * d, p0.z + n.z * d)
		if h > best_h:
			best_h = h
			best_d = d
	var td := best_d + lech_ngoai
	var tx := p0.x + n.x * td
	var tz := p0.z + n.z * td
	return [Vector3(tx, _do_cao_dat(tx, tz), tz), n]


func _tao_dia_hinh_va_nuoc() -> void:
	_nap_luoi_do_cao()
	var t_co_a := load("res://assets/map/dia_hinh/tex/2_co_albedo_height.png")
	var t_co_nr := load("res://assets/map/dia_hinh/tex/2_co_normal_rough.png")
	var t_dat_a := load("res://assets/map/dia_hinh/tex/1_dat_bo_albedo_height.png")
	var t_dat_nr := load("res://assets/map/dia_hinh/tex/1_dat_bo_normal_rough.png")
	var t_da_a := load("res://assets/map/dia_hinh/tex/3_da_granite_albedo_height.png")
	var t_da_nr := load("res://assets/map/dia_hinh/tex/3_da_granite_normal_rough.png")
	var t_rung_a := load("res://assets/map/dia_hinh/tex/4_dat_rung_albedo_height.png")
	var t_rung_nr := load("res://assets/map/dia_hinh/tex/4_dat_rung_normal_rough.png")

	var t_nhieu := load("res://thu_tuc/pbr/nhieu_bake.png")
	if t_nhieu is Texture2D:
		var im: Image = (t_nhieu as Texture2D).get_image()
		if im != null:
			if im.is_compressed():
				im.decompress()
			_nhieu_img = im
			_nhieu_w = im.get_width()
			_nhieu_h = im.get_height()
	var common_ter := {
		"tex_nhieu": t_nhieu,
		"tex_co_alb": t_co_a, "tex_co_nr": t_co_nr,
		"tex_dat_alb": t_dat_a, "tex_dat_nr": t_dat_nr,
		"tex_da_alb": t_da_a, "tex_da_nr": t_da_nr,
		"tex_rung_alb": t_rung_a, "tex_rung_nr": t_rung_nr,
	}
	var mat_dat := NapMesh.shader_mat("res://thu_tuc/shaders/dia_hinh.gdshader", common_ter.merged({"la_nui": 0.0}))
	var mat_nui := NapMesh.shader_mat("res://thu_tuc/shaders/dia_hinh.gdshader", common_ter.merged({"la_nui": 1.0}))

	for item in [["dia_hinh", mat_dat, false], ["dong_xa", mat_dat, false], ["nui", mat_nui, false]]:
		var mi := MeshInstance3D.new()
		mi.mesh = NapMesh.tao(item[0], [item[1]], false)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if item[2] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	# SubViewport vết lún động + mặt sân đua bùn 150x70m tessellate mịn
	_vet_lun = VetLunDong.new()
	add_child(_vet_lun)
	# Chỉ render SubViewport 512x512 khi thực sự có dấu móng/răng bừa mới (tiết kiệm 1 GPU pass mỗi khung ở Menu/Cutscene!)
	_vet_lun.render_target_update_mode = SubViewport.UPDATE_ONCE

	var mat_bun := NapMesh.shader_mat("res://thu_tuc/shaders/bun_san_dua.gdshader", {
		"tex_nhieu": t_nhieu,
		"tex_bun_uot_alb": load("res://assets/map/dia_hinh/tex/0_bun_uot_albedo_height.png"),
		"tex_bun_uot_nr": load("res://assets/map/dia_hinh/tex/0_bun_uot_normal_rough.png"),
		"tex_bun_kho_alb": load("res://assets/map/dia_hinh/tex/6_bun_kho_albedo_height.png"),
		"tex_bun_kho_nr": load("res://assets/map/dia_hinh/tex/6_bun_kho_normal_rough.png"),
		"tex_vet_xe_alb": t_dat_a,
		"tex_vet_xe_nr": t_dat_nr,
		"vet_lun": _vet_lun.get_texture(),
		"vet_lun_rect": VetLunDong.RECT,
		"duong_nua": Vector2(56.0, 20.0),
	})
	var san := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(162.0, 82.0)
	pm.subdivide_width = 192
	pm.subdivide_depth = 96
	pm.material = mat_bun
	san.mesh = pm
	san.position = Vector3(0.0, -0.180, 0.0)
	san.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(san)

	# Mặt nước phù sa sân đua (164x84m chạy shader sóng Kelvin + Beer-Lambert thấy rãnh lún bùn & gờ bùn ngay dưới nước, giữ 100% SSR!)
	_mat_nuoc = NapMesh.shader_mat("res://thu_tuc/shaders/nuoc.gdshader", {
		"tex_nhieu": t_nhieu,
		"vet_lun": _vet_lun.get_texture(),
		"vet_lun_rect": VetLunDong.RECT,
	})
	var nuoc := MeshInstance3D.new()
	var nm := PlaneMesh.new()
	nm.size = Vector2(164.0, 84.0)
	nm.subdivide_width = 4
	nm.subdivide_depth = 4
	nm.material = _mat_nuoc
	nuoc.mesh = nm
	nuoc.position = Vector3(0.0, -0.14, 0.0)
	nuoc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(nuoc)
	var nuoc_ngoai := MeshInstance3D.new()
	var nm2 := PlaneMesh.new()
	nm2.size = Vector2(2400.0, 2400.0)
	nm2.subdivide_width = 2
	nm2.subdivide_depth = 2
	var mat_nuoc_xa := StandardMaterial3D.new()
	mat_nuoc_xa.albedo_color = Color(0.068, 0.056, 0.036)
	mat_nuoc_xa.roughness = 0.055
	mat_nuoc_xa.metallic_specular = 0.72
	nm2.material = mat_nuoc_xa
	nuoc_ngoai.mesh = nm2
	nuoc_ngoai.position = Vector3(0.0, -0.23, 0.0)
	nuoc_ngoai.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(nuoc_ngoai)


## Đồng bộ 100% trường bùn/nước/rãnh cày CPU <-> GPU bun_san_dua.gdshader cho DoiBo (hooves, hydroplaning, kéo rãnh)!
## Trả về Vector4(y_bo_local, do_sau_nuoc_m, do_nhao_bun [0..1], do_lun_ranh [0..1]).
func lay_mat_bun(p_xz: Vector2) -> Vector4:
	var ns := Color(0.5, 0.5, 0.5, 1.0)
	if _nhieu_img != null and _nhieu_w > 0 and _nhieu_h > 0:
		var ux := fposmod(p_xz.x * 0.016, 1.0)
		var uy := fposmod(p_xz.y * 0.016, 1.0)
		ns = _nhieu_img.get_pixel(mini(int(ux * float(_nhieu_w)), _nhieu_w - 1), mini(int(uy * float(_nhieu_h)), _nhieu_h - 1))
	var qx := absf(p_xz.x) - (56.0 - 13.0)
	var qy := absf(p_xz.y) - (20.0 - 13.0)
	var sd := Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length() + minf(maxf(qx, qy), 0.0) - 13.0
	var lane := 1.0 - smoothstep(1.4, 4.2, absf(sd))
	var h_tinh := (ns.r - 0.5) * 0.084 + (ns.g - 0.5) * 0.045 - lane * 0.115 + sin(sd * 22.0) * 0.015 * lane + (ns.b - 0.5) * 0.04 * lane - smoothstep(-2.0, -7.5, sd) * 0.040
	var lv := _vet_lun.lay_lun_va_go(p_xz) if _vet_lun != null else Vector2.ZERO
	var rut := lv.x
	var berm := lv.y
	var y_world := -0.180 + h_tinh - rut * 0.20 + berm * 0.135
	var water_depth := -0.14 - y_world # >0 = ngập nước phù sa, <=0 = gò/gờ bùn nổi lên trên mặt nước!
	var y_bo_local := clampf(y_world - (-0.145), -0.215, 0.085)
	var nhao := clampf(0.40 + maxf(water_depth, 0.0) * 4.4 + rut * 0.36 - berm * 0.12, 0.20, 1.0)
	return Vector4(y_bo_local, water_depth, nhao, rut)


func lay_grad_ranh(p_xz: Vector2) -> Vector2:
	return _vet_lun.lay_grad_ranh(p_xz) if _vet_lun != null else Vector2.ZERO


func _tao_mm(mesh: Mesh, transforms: Array, customs: Array = [], bong := true, xa := 0.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = customs.size() > 0
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if customs.size() > 0:
			mm.set_instance_custom_data(i, customs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bong else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if xa > 0.0:
		mmi.visibility_range_end = xa
		mmi.visibility_range_end_margin = minf(25.0, xa * 0.2)
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mmi)
	return mmi


## Chia MultiMesh theo lưới không gian (o_size x o_size m) để frustum culling và visibility_range cắt 70-85% tam giác ngoài tầm nhìn!
func _tao_mm_theo_o(mesh: Mesh, transforms: Array, customs: Array = [], o_size := 60.0, bong := false, xa := 0.0) -> void:
	var cells := {}
	var has_c := customs.size() > 0
	for i in transforms.size():
		var xf: Transform3D = transforms[i]
		var key := Vector2i(int(floor(xf.origin.x / o_size)), int(floor(xf.origin.z / o_size)))
		if not cells.has(key):
			cells[key] = [[], []]
		cells[key][0].append(xf)
		if has_c:
			cells[key][1].append(customs[i])
	for k in cells:
		_tao_mm(mesh, cells[k][0], cells[k][1], bong, xa)


func _them_occluder_hop(pos: Vector3, kich: Vector3, yaw := 0.0) -> void:
	var occ := OccluderInstance3D.new()
	var bx := BoxOccluder3D.new()
	bx.size = kich
	occ.occluder = bx
	occ.position = pos
	occ.rotation.y = yaw
	add_child(occ)


func _gan_nha(x: float, z: float, min_r := 7.0) -> bool:
	var r2 := min_r * min_r
	for hp: Vector2 in _nha_pos:
		var dx := x - hp.x
		var dz := z - hp.y
		if dx * dx + dz * dz < r2:
			return true
	return false


func _trong_san_nuoc(x: float, z: float, margin := 4.0) -> bool:
	var dx := absf(x) - 54.0
	var dz := absf(z) - 14.0
	var sd := Vector2(maxf(dx, 0.0), maxf(dz, 0.0)).length() + minf(maxf(dx, dz), 0.0) - 21.0
	return sd < margin


func _tao_thuc_vat() -> void:
	var t_nhieu := load("res://thu_tuc/pbr/nhieu_bake.png")
	var vo_params := {
		"tex_vo_alb": load("res://thu_tuc/pbr/bark_brown_02/diff.jpg"),
		"tex_vo_nor": load("res://thu_tuc/pbr/bark_brown_02/nor.jpg"),
		"tex_vo_rgh": load("res://thu_tuc/pbr/bark_brown_02/rough.jpg"),
		"tex_nhieu": t_nhieu,
	}
	var mat_than := NapMesh.shader_mat("res://thu_tuc/shaders/vo_cay.gdshader", vo_params.merged({"tan_la": 0.0}))
	var mat_la := NapMesh.shader_mat("res://thu_tuc/shaders/la_cay.gdshader", {"cat_thuy": 1.0, "gio": 1.0})
	var mat_tan_card := NapMesh.shader_mat("res://thu_tuc/shaders/tan_la_card.gdshader", {
		"tex_la": load("res://assets/map/cay/thu_tuc/la_cay_nhiet_doi.png"),
		"gio": 1.0,
	})
	var mat_lua := NapMesh.shader_mat("res://thu_tuc/shaders/lua.gdshader")

	# Cây thốt nốt 3 tầng LOD không gian:
	# - Gần (<108m): mesh chi tiết 3D + đổ bóng tạo tia nắng (god rays)
	# - Trung (108-190m): mesh chi tiết 3D không bóng, chia ô 95m
	# - Xa (>190m): proxy siêu nhẹ ~56 tam giác/cây chia ô 180m (giảm >2 triệu tam giác!)
	var palm_near := [[], [], []]
	var palm_mid := [[], [], []]
	var palm_far := []
	for p in _bo_tri.palms:
		var pos := Vector3(p[0], p[1] - 0.15, p[2])
		if _trong_san_nuoc(pos.x, pos.z, 3.0) or _gan_nha(pos.x, pos.z, 7.2):
			continue
		var sc := float(p[4])
		var xf := Transform3D(Basis.from_euler(Vector3(0, float(p[3]), 0)).scaled(Vector3.ONE * sc), pos)
		var vi := int(p[5]) % 3
		var d := Vector2(pos.x, pos.z).length()
		if d < 68.0:
			palm_near[vi].append(xf)
		elif d < 190.0:
			palm_mid[vi].append(xf)
		else:
			palm_far.append(xf)
	# Bổ sung cụm thốt nốt tụ nhóm tự nhiên (nghiêng nhẹ, cao thấp so le) dọc cung bờ Tây để cắt tia nắng chiều
	var rng_tn := RandomNumberGenerator.new()
	rng_tn.seed = 77
	for i in 16:
		var u_w := lerpf(0.68, 0.96, (float(i) + rng_tn.randf_range(-0.35, 0.35)) / 16.0)
		var pt_w := _tim_bo_huu_co(u_w, true, rng_tn.randf_range(5.5, 24.0))
		var p_w: Vector3 = pt_w[0]
		var sc := rng_tn.randf_range(0.76, 1.30)
		var lean := Vector3(rng_tn.randf_range(-0.09, 0.09), rng_tn.randf_range(0, TAU), rng_tn.randf_range(-0.09, 0.09))
		palm_near[i % 3].append(Transform3D(Basis.from_euler(lean).scaled(Vector3.ONE * sc), Vector3(p_w.x, p_w.y - 0.15, p_w.z)))
	# Thêm 2 cây thốt nốt hero gắn cọc tre ngoéo lấy mật xoay rõ về phía góc đường làng (03), tránh mọi mái nhà!
	for tp_h: Array in [[Vector2(-12.5, -78.0), -0.45, 1.02], [Vector2(13.2, -98.0), 2.55, 1.08]]:
		var hp_t: Vector2 = tp_h[0]
		if not _gan_nha(hp_t.x, hp_t.y, 6.4):
			palm_near[0].append(Transform3D(Basis.from_euler(Vector3(0.03, float(tp_h[1]), 0.02)).scaled(Vector3.ONE * float(tp_h[2])), Vector3(hp_t.x, _do_cao_dat(hp_t.x, hp_t.y) - 0.15, hp_t.y)))
	for vi in 3:
		var mesh := NapMesh.tao("thot_not_%d" % vi, [mat_than, mat_la], true)
		if palm_near[vi].size() > 0:
			_tao_mm_theo_o(mesh, palm_near[vi], [], 75.0, true, 0.0)
		if palm_mid[vi].size() > 0:
			_tao_mm_theo_o(mesh, palm_mid[vi], [], 95.0, false, 450.0)
	if palm_far.size() > 0:
		_tao_mm_theo_o(KT.thot_not_xa(), palm_far, [], 180.0, false, 1550.0)

	# Cây xoài/me tây (cay_0) & bụi tre Bảy Núi (cay_1) 2-surface: thân cành gỗ/tre + thẻ cành lá alpha-cutout thật (nhẹ 4 lần & rìa lá cực thật!)
	var tree_xf := [[], []]
	for t in _bo_tri.trees:
		var tx := float(t[0])
		var tz := float(t[2])
		if _trong_san_nuoc(tx, tz, 8.0) or _gan_nha(tx, tz, 8.0):
			continue
		var xf := Transform3D(Basis.from_euler(Vector3(0, float(t[3]), 0)).scaled(Vector3.ONE * float(t[4])), Vector3(tx, float(t[1]) - 0.1, tz))
		tree_xf[int(t[5]) % 2].append(xf)
	# Bổ sung vài khóm tre Bảy Núi & cây xoài rìa xóm ven bờ ngoài (tăng chất làng quê Tri Tôn ở góc 02 & 03!)
	var rng_tr := RandomNumberGenerator.new()
	rng_tr.seed = 404
	for i in 12:
		var u_t := (float(i) + rng_tr.randf_range(-0.25, 0.25)) / 12.0
		var pt_t := _tim_bo_huu_co(u_t, true, rng_tr.randf_range(16.0, 32.0))
		var p_t: Vector3 = pt_t[0]
		if _trong_san_nuoc(p_t.x, p_t.z, 10.0) or _gan_nha(p_t.x, p_t.z, 8.5):
			continue
		if absf(p_t.x - _road_cx(p_t.z)) < 16.0 and p_t.z < -36.0:
			continue
		tree_xf[i % 2].append(Transform3D(Basis.from_euler(Vector3(0, rng_tr.randf_range(0, TAU), 0)).scaled(Vector3.ONE * rng_tr.randf_range(0.88, 1.25)), Vector3(p_t.x, p_t.y - 0.12, p_t.z)))
	for vi in 2:
		if tree_xf[vi].size() > 0:
			_tao_mm_theo_o(NapMesh.tao("cay_%d" % vi, [mat_than, mat_tan_card], true), tree_xf[vi], [], 160.0, false, 1350.0)

	# Lúa xanh & lúa chín: rung lệch mạnh XZ (±2.5m) & mở tán ngang 1.65x để hòa thành biển lúa mượt liền mạch (0 còn hàng corduroy!)
	var rice_xf := []
	var rice_cu := []
	var rng_rc := RandomNumberGenerator.new()
	rng_rc.seed = 9091
	for r in _bo_tri.rice:
		var sc := float(r[4]) * rng_rc.randf_range(1.05, 1.45)
		var jx := rng_rc.randf_range(-2.45, 2.45)
		var jz := rng_rc.randf_range(-2.45, 2.45)
		rice_xf.append(Transform3D(Basis.from_euler(Vector3(0, rng_rc.randf_range(0.0, TAU), 0)).scaled(Vector3(sc * 1.55, sc * 0.95, sc * 1.55)), Vector3(float(r[0]) + jx, float(r[1]), float(r[2]) + jz)))
		rice_cu.append(Color(float(r[5]), 0, 0, 1))
	if rice_xf.size() > 0:
		_tao_mm_theo_o(NapMesh.tao("lua", [mat_lua], false), rice_xf, rice_cu, 48.0, false, 95.0)

	# 160 khóm cỏ năng / lác cao vươn mềm bám sát mép nước vũng bùn quanh bờ oval sân đua
	var cn_xf := []
	var cn_cu := []
	for i in 160:
		var u_cn := (float(i) + rng_tr.randf_range(-0.4, 0.4)) / 160.0
		var pt_cn := _tim_bo_huu_co(u_cn, false, rng_tr.randf_range(-0.85, 0.75))
		var pcn: Vector3 = pt_cn[0]
		var sc_cn := rng_tr.randf_range(0.85, 1.45)
		cn_xf.append(Transform3D(Basis.from_euler(Vector3(0, rng_tr.randf_range(0, TAU), 0)).scaled(Vector3(sc_cn, sc_cn, sc_cn)), Vector3(pcn.x, maxf(pcn.y, -0.22), pcn.z)))
		cn_cu.append(Color(rng_tr.randf_range(0.0, 0.32), 0, 0, 1))
	_tao_mm_theo_o(NapMesh.tao("co_nang", [mat_lua], false), cn_xf, cn_cu, 48.0, false, 68.0)

	# Bụi chuối miền Tây (3 thân bẹ xơ nâu-xanh + tàu lá chuối rách gió lì không lóa + tàu lá khô + bắp chuối đỏ)
	var mat_than_chuoi := StandardMaterial3D.new()
	mat_than_chuoi.vertex_color_use_as_albedo = true
	mat_than_chuoi.albedo_texture = load("res://thu_tuc/pbr/bark_brown_02/diff.jpg")
	mat_than_chuoi.normal_enabled = true
	mat_than_chuoi.normal_texture = load("res://thu_tuc/pbr/bark_brown_02/nor.jpg")
	mat_than_chuoi.normal_scale = 0.85
	mat_than_chuoi.roughness_texture = load("res://thu_tuc/pbr/bark_brown_02/rough.jpg")
	mat_than_chuoi.roughness = 0.86
	mat_than_chuoi.metallic_specular = 0.18
	mat_than_chuoi.uv1_triplanar = true
	mat_than_chuoi.uv1_scale = Vector3(1.1, 0.7, 1.1)
	var mat_la_chuoi := NapMesh.shader_mat("res://thu_tuc/shaders/la_chuoi.gdshader", {"gio": 1.0})
	var chuoi_mesh := NapMesh.tao("chuoi", [mat_than_chuoi, mat_la_chuoi], true)
	var rng_ch := RandomNumberGenerator.new()
	rng_ch.seed = 2027
	var chuoi_xf := []
	# Vườn chuối sau hàng rào tre & khoảng trống giữa các nhà dọc đường đất cong (kiểm tra _gan_nha >= 7.6m -> CẤM xuyên tường!)
	for i in 22:
		var zz := -62.0 - float(i) * 3.8 + rng_ch.randf_range(-1.2, 1.2)
		var sx := -1.0 if i % 2 == 0 else 1.0
		var xx := _road_cx(zz) + sx * rng_ch.randf_range(9.6, 23.0)
		if _gan_nha(xx, zz, 7.6) or _trong_san_nuoc(xx, zz, 5.0):
			continue
		var sc := rng_ch.randf_range(0.84, 1.20)
		chuoi_xf.append(Transform3D(Basis.from_euler(Vector3(0, rng_ch.randf_range(0, TAU), 0)).scaled(Vector3.ONE * sc), Vector3(xx, _do_cao_dat(xx, zz) - 0.06, zz)))
	# Cụm chuối quanh 4 góc bờ ngoài sân đua & cạnh các lán bò
	for i in 18:
		var u_b := (float(i) + rng_ch.randf_range(-0.35, 0.35)) / 18.0
		var pt_b := _tim_bo_huu_co(u_b, true, rng_ch.randf_range(10.0, 22.0))
		var pb: Vector3 = pt_b[0]
		if (absf(pb.x - _road_cx(pb.z)) < 11.0 and pb.z < -36.0) or _gan_nha(pb.x, pb.z, 7.6) or _trong_san_nuoc(pb.x, pb.z, 5.0):
			continue
		var sc := rng_ch.randf_range(0.85, 1.25)
		chuoi_xf.append(Transform3D(Basis.from_euler(Vector3(0, rng_ch.randf_range(0, TAU), 0)).scaled(Vector3.ONE * sc), Vector3(pb.x, pb.y - 0.06, pb.z)))
	_tao_mm_theo_o(chuoi_mesh, chuoi_xf, [], 75.0, false, 220.0)

	# Cỏ, dương xỉ, bụi cây & cây nhiệt đới 3D quét ảnh thật (Poly Haven CC0) dọc mép bờ ruộng, xóm nhà & sân chùa
	_rai_co_bo_ruong()


func _lay_mesh_tu_gltf(path: String, idx_mesh := 0) -> Mesh:
	if not ResourceLoader.exists(path):
		return null
	var sc: Resource = load(path)
	if sc == null or not (sc is PackedScene):
		return null
	var root: Node = (sc as PackedScene).instantiate()
	var meshes: Array[Mesh] = []
	var q: Array = [root]
	while q.size() > 0:
		var n: Node = q.pop_front()
		if n is MeshInstance3D and n.mesh != null:
			meshes.append(n.mesh)
		for ch in n.get_children():
			q.append(ch)
	root.queue_free()
	if meshes.is_empty():
		return null
	return meshes[clampi(idx_mesh, 0, meshes.size() - 1)]


func _rai_co_bo_ruong() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	# 1) Cỏ bờ nước đa loài: kết hợp grass_medium_02 (mesh 4 cao 0.4m, chỉ 1.6k tris!) + grass_medium_01 + bermuda
	var grass2 := _lay_mesh_tu_gltf("res://assets/map/cay/grass_medium_02/grass_medium_02_1k.gltf", 4)
	if grass2 != null:
		var gx2 := []
		for i in 180:
			var u := (float(i) + rng.randf_range(-0.45, 0.45)) / 180.0
			var pt := _tim_bo_huu_co(u, false, rng.randf_range(-0.15, 4.6))
			var p: Vector3 = pt[0]
			var sc := rng.randf_range(1.05, 1.85)
			gx2.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0, TAU), rng.randf_range(-0.08, 0.08))).scaled(Vector3.ONE * sc), Vector3(p.x, p.y - 0.04, p.z)))
		_tao_mm_theo_o(grass2, gx2, [], 45.0, false, 56.0)

	var grass_mesh := _lay_mesh_tu_gltf("res://assets/map/cay/grass_medium_01/grass_medium_01_1k.gltf", 0)
	if grass_mesh != null:
		var xfs := []
		for i in 120:
			var u := (float(i) + rng.randf_range(-0.45, 0.45)) / 120.0
			var pt := _tim_bo_huu_co(u, false, rng.randf_range(0.2, 5.2))
			var p: Vector3 = pt[0]
			var sc := rng.randf_range(0.95, 1.60)
			xfs.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0, TAU), rng.randf_range(-0.08, 0.08))).scaled(Vector3.ONE * sc), Vector3(p.x, p.y - 0.04, p.z)))
		_tao_mm_theo_o(grass_mesh, xfs, [], 45.0, false, 46.0)

	var bermuda := _lay_mesh_tu_gltf("res://assets/map/cay/grass_bermuda_01/grass_bermuda_01_1k.gltf", 0)
	if bermuda != null:
		var bxfs := []
		for i in 120:
			var u := (float(i) + rng.randf_range(-0.45, 0.45)) / 120.0
			var pt := _tim_bo_huu_co(u, false, rng.randf_range(0.25, 5.2))
			var p: Vector3 = pt[0]
			bxfs.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * rng.randf_range(0.95, 1.65)), Vector3(p.x, p.y - 0.03, p.z)))
		_tao_mm_theo_o(bermuda, bxfs, [], 45.0, false, 42.0)

	# 2) Dương xỉ nhiệt đới bám sườn bờ đất, ven rào tre & chân nền nhà dân
	var fern_mesh := _lay_mesh_tu_gltf("res://assets/map/cay/fern_02/fern_02_1k.gltf", 0)
	if fern_mesh != null:
		var fxfs := []
		for i in 62:
			var u := rng.randf()
			var pt := _tim_bo_huu_co(u, true, rng.randf_range(1.6, 8.5))
			var p: Vector3 = pt[0]
			if absf(p.x - _road_cx(p.z)) < 7.5 and p.z < -36.0:
				continue
			fxfs.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * rng.randf_range(0.95, 1.55)), Vector3(p.x, p.y - 0.04, p.z)))
		for i in 28:
			var zz := rng.randf_range(-140.0, -52.0)
			var sx := -1.0 if i % 2 == 0 else 1.0
			var xx := _road_cx(zz) + sx * rng.randf_range(6.4, 14.0)
			fxfs.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * rng.randf_range(1.0, 1.65)), Vector3(xx, _do_cao_dat(xx, zz) - 0.04, zz)))
		_tao_mm_theo_o(fern_mesh, fxfs, [], 55.0, false, 52.0)

	# 3) Bụi cây tán dày shrub_02 (mesh 2 rộng 2.18m!) ôm ngoài góc nền nhà, chân hàng rào & rìa bờ (tránh hoàn toàn lòng sân nước & lõi nhà!)
	var shrub_mesh := _lay_mesh_tu_gltf("res://assets/map/cay/shrub_02/shrub_02_1k.gltf", 2)
	if shrub_mesh != null:
		var sxfs := []
		for i in 30:
			var u := rng.randf()
			var pt := _tim_bo_huu_co(u, true, rng.randf_range(7.0, 19.0))
			var p: Vector3 = pt[0]
			if (absf(p.x - _road_cx(p.z)) < 10.0 and p.z < -36.0) or _trong_san_nuoc(p.x, p.z, 5.0) or _gan_nha(p.x, p.z, 5.5):
				continue
			sxfs.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * rng.randf_range(0.90, 1.45)), Vector3(p.x, p.y - 0.08, p.z)))
		for i in 24:
			var zz := -58.0 - float(i) * 3.6 + rng.randf_range(-1.1, 1.1)
			var sx := -1.0 if i % 2 == 0 else 1.0
			var xx := _road_cx(zz) + sx * rng.randf_range(8.5, 14.5)
			if _gan_nha(xx, zz, 5.6):
				continue
			sxfs.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * rng.randf_range(0.88, 1.35)), Vector3(xx, _do_cao_dat(xx, zz) - 0.08, zz)))
		_tao_mm_theo_o(shrub_mesh, sxfs, [], 65.0, false, 108.0)

	# 4) 12 cây đại thụ nhiệt đới quét ảnh thật (island_tree_01 / island_tree_02) ĐẶT CHẮC CHẮN NGOÀI BỜ OVAL (>= 18m khỏi mép nước -> KHÔNG BAO GIỜ mọc trong sân nước!)
	for idx_t in 2:
		var tpath := "res://thu_tuc/pbr/models/island_tree_0%d/island_tree_0%d_1k.gltf" % [idx_t + 1, idx_t + 1]
		var tmesh := _lay_mesh_tu_gltf(tpath, 0)
		if tmesh != null:
			var txfs := []
			var us_t := [0.06, 0.24, 0.42, 0.60, 0.82] if idx_t == 0 else [0.15, 0.33, 0.51, 0.72, 0.91]
			for ut: float in us_t:
				var pt_t := _tim_bo_huu_co(ut, true, rng.randf_range(20.0, 44.0))
				var p_t: Vector3 = pt_t[0]
				if _trong_san_nuoc(p_t.x, p_t.z, 12.0) or _gan_nha(p_t.x, p_t.z, 9.5):
					continue
				if absf(p_t.x - _road_cx(p_t.z)) < 18.0 and p_t.z < -30.0 and p_t.z > -155.0:
					continue
				if _do_cao_dat(p_t.x, p_t.z) < 0.08:
					continue
				txfs.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * rng.randf_range(1.05, 1.45)), Vector3(p_t.x, p_t.y - 0.12, p_t.z)))
			# 1 cặp cây đại thụ nhiệt đới khung 2 bên sau Cổng Tam Quan (đẹp khung hình 03 mà vẫn giữ >=60 FPS!)
			var hp: Vector2 = Vector2(-26.0, -158.0) if idx_t == 0 else Vector2(28.0, -158.0)
			txfs.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * 1.45), Vector3(hp.x, _do_cao_dat(hp.x, hp.y) - 0.12, hp.y)))
			_tao_mm_theo_o(tmesh, txfs, [], 95.0, false, 230.0)

	# 6) 36 cụm đá granite rêu nhiệt đới Bảy Núi thật (mesh 2 chỉ 5k tris — giảm 50% tam giác!) dọc mép bờ & chân cổng chùa
	var rock_mesh := _lay_mesh_tu_gltf("res://thu_tuc/pbr/models/rock_moss_set_01/rock_moss_set_01_1k.gltf", 2)
	if rock_mesh != null:
		var rxfs := []
		for i in 36:
			var u := (float(i) + rng.randf_range(-0.4, 0.4)) / 36.0
			var pt := _tim_bo_huu_co(u, false, rng.randf_range(-0.1, 1.8))
			var p: Vector3 = pt[0]
			rxfs.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * rng.randf_range(0.55, 1.15)), Vector3(p.x, p.y - 0.12, p.z)))
		_tao_mm_theo_o(rock_mesh, rxfs, [], 55.0, false, 68.0)


func _tao_kien_truc_va_le_hoi() -> void:
	# Chùa Khmer + 4 tháp vàng phía bắc sân đua
	var pg: Array = _bo_tri.pagoda
	var ppos := Vector3(pg[0], pg[1], pg[2])
	var chua := MeshInstance3D.new()
	chua.mesh = KT.chua()
	chua.position = ppos
	add_child(chua)
	_them_occluder_hop(ppos + Vector3(0, 4.0, 0), Vector3(12.5, 5.5, 24.0))
	# Cổng Tam Quan 3 mái cong & tường rào trụ chóp vàng bao quanh khuôn viên chùa Khmer
	var tam_quan := MeshInstance3D.new()
	tam_quan.mesh = XomAG.tam_quan_va_tuong_chua()
	tam_quan.position = ppos
	add_child(tam_quan)
	var thap_m := KT.thap()
	for o in [Vector3(-19, 0, -14), Vector3(19, 0, -14), Vector3(-19, 0, 14), Vector3(19, 0, 14)]:
		var th := MeshInstance3D.new()
		th.mesh = thap_m
		th.position = ppos + o
		add_child(th)

	var rng := RandomNumberGenerator.new()
	rng.seed = 99

	# Cổng chào lễ hội đặt đúng đầu đường đất uốn lượn phía Bắc sân đua
	var cong_z := -48.5
	var cong_x := _road_cx(cong_z)
	var cong := MeshInstance3D.new()
	cong.mesh = KT.cong()
	cong.position = Vector3(cong_x, _do_cao_dat(cong_x, cong_z) - 0.05, cong_z)
	cong.rotation.y = PI * 0.5 + atan2(_road_dx(cong_z), -1.0) * 0.5
	add_child(cong)

	# 2 khán đài gỗ mộc miền Tây (trụ tròn thoáng gầm, băng-rôn vải lượn sóng, xoay ĐÚNG hướng nhìn vào sân đua!)
	var kd_data := XomAG.khan_dai_an_giang(38.0)
	var kd_mesh: ArrayMesh = kd_data[0]
	var ghe_local: Array = kd_data[1]
	var vi_tri_khan_gia := [] # [Transform3D]

	# Bắc (z=-44.2): rot_y = -PI/2 -> mặt ghế (+X local) quay vào sân (+Z), khán giả nhìn +Z (yaw = 0)!
	# Nam (z=+44.2): rot_y = +PI/2 -> mặt ghế (+X local) quay vào sân (-Z), khán giả nhìn -Z (yaw = PI)!
	for cfg in [[Vector3(0.0, _do_cao_dat(0.0, -44.2), -44.2), -PI * 0.5], [Vector3(0.0, _do_cao_dat(0.0, 44.2), 44.2), PI * 0.5]]:
		var kd := MeshInstance3D.new()
		kd.mesh = kd_mesh
		kd.position = cfg[0]
		kd.rotation.y = cfg[1]
		add_child(kd)
		_them_occluder_hop(cfg[0] + Vector3(0, 1.4, 0), Vector3(37.0, 2.2, 4.2))
		var bx := Transform3D(Basis.from_euler(Vector3(0, cfg[1], 0)), cfg[0])
		for gp in ghe_local:
			if rng.randf() < 0.14:
				continue
			var jitter := Vector3(rng.randf_range(-0.08, 0.08), 0.0, rng.randf_range(-0.16, 0.16))
			var w: Vector3 = bx * (gp + jitter)
			var yaw: float = cfg[1] + PI * 0.5 + rng.randf_range(-0.22, 0.22)
			vi_tri_khan_gia.append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), w))

	# Rạp bạt vải võng catenary (có dây chằng + bàn ghế nhựa bên dưới) đặt uốn tự nhiên theo rìa bờ oval
	var mau_rap := [Color(0.14, 0.36, 0.68), Color(0.72, 0.16, 0.11), Color(0.16, 0.48, 0.26), Color(0.80, 0.54, 0.12)]
	var rap_meshes := []
	for mr in mau_rap:
		rap_meshes.append(XomAG.rap_bat_vong(mr))
	var rap_us := [0.05, 0.19, 0.30, 0.44, 0.55, 0.69, 0.80, 0.94]
	for idx_r in rap_us.size():
		var pt_r := _tim_bo_huu_co(rap_us[idx_r], true, rng.randf_range(7.2, 10.5))
		var p_r: Vector3 = pt_r[0]
		var n_r: Vector3 = pt_r[1]
		if absf(p_r.x - _road_cx(p_r.z)) < 13.0 and p_r.z < -36.0:
			continue
		var r := MeshInstance3D.new()
		r.mesh = rap_meshes[idx_r % rap_meshes.size()]
		r.position = Vector3(p_r.x, p_r.y - 0.05, p_r.z)
		r.rotation.y = atan2(-n_r.x, -n_r.z) + PI * 0.5 + rng.randf_range(-0.14, 0.14)
		add_child(r)

	# Xóm nhà dân An Giang chân thật (4 kiểu) bám theo đường đất uốn lượn & địa hình thực tế (ghi nhận tâm nhà vào _nha_pos để cây/chuối tránh tuyệt đối!)
	_nha_pos.clear()
	var nha_xf := [[], [], [], []]
	# 1) 55 nhà làng xa
	for h in _bo_tri.houses:
		nha_xf[int(h[4]) % 4].append(Transform3D(Basis.from_euler(Vector3(0, float(h[3]), 0)), Vector3(h[0], float(h[1]) - 0.12, h[2])))
		_nha_pos.append(Vector2(float(h[0]), float(h[2])))
	# 2) Xóm nhà so le tự nhiên hai bên con đường đất uốn cong lên Chùa Khmer (2 nhà đầu hơi hướng mặt hiên ra cửa đường lễ hội!)
	for i in 6:
		var zz := -63.0 - i * 13.5 + rng.randf_range(-2.0, 2.0)
		var rcx := _road_cx(zz)
		var r_ang := atan2(_road_dx(zz), -1.0) * 0.55
		for sx: float in [-1.0, 1.0]:
			var xx := rcx + sx * (16.8 + rng.randf_range(0.0, 5.5))
			var front_turn := (-0.42 * sx) if i == 0 else rng.randf_range(-0.15, 0.15)
			var yaw := (PI * 0.5 if sx < 0.0 else -PI * 0.5) + r_ang + front_turn
			var kieu := (i + (1 if sx > 0 else 0)) % 4
			nha_xf[kieu].append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), Vector3(xx, _do_cao_dat(xx, zz) - 0.08, zz)))
			_nha_pos.append(Vector2(xx, zz))
	# 3) Cụm xóm phum sóc gần sân đua (chân đế chôn êm vào cao độ mặt đất thật!)
	var xom_gan := [
		[Vector3(-62, 0, -68), 0.18, 1], [Vector3(-46, 0, -72), -0.14, 0], [Vector3(-32, 0, -66), 0.22, 2],
		[Vector3(34, 0, -66), -0.18, 1], [Vector3(50, 0, -70), 0.14, 2], [Vector3(68, 0, -65), -0.22, 0],
		[Vector3(96, 0, -32), -PI * 0.5 + 0.08, 1], [Vector3(101, 0, -12), -PI * 0.52, 2], [Vector3(98, 0, 12), -PI * 0.46, 0],
		[Vector3(95, 0, 34), -PI * 0.58, 3], [Vector3(-95, 0, -58), PI * 0.35, 0], [Vector3(-96, 0, 56), PI * 0.65, 2],
		[Vector3(-56, 0, 66), PI + 0.12, 1], [Vector3(-24, 0, 68), PI - 0.14, 2], [Vector3(28, 0, 68), PI + 0.15, 0], [Vector3(62, 0, 66), PI - 0.10, 3],
	]
	for item in xom_gan:
		var xp: Vector3 = item[0]
		var pos_h := Vector3(xp.x, _do_cao_dat(xp.x, xp.z) - 0.08, xp.z)
		nha_xf[int(item[2]) % 4].append(Transform3D(Basis.from_euler(Vector3(0, float(item[1]), 0)), pos_h))
		_nha_pos.append(Vector2(xp.x, xp.z))
	for k in 4:
		if nha_xf[k].size() > 0:
			_tao_mm_theo_o(XomAG.nha_an_giang(k), nha_xf[k], [], 140.0, false, 950.0)

	# Khu Chuồng Bò Đua Chuẩn Miền Tây (3 gian mái lá, bò ăn cỏ, đeo ách gỗ, móc bừa & dắt bò ra sân!)
	# Đặt trên bãi đất khô thoáng Bắc-Đông nhìn thẳng ra sân đua & nắng chiều núi Cấm; đăng ký vùng trống vào _nha_pos để cây tránh 100%!
	_chuong_bo = ChuongBoMienTay.new()
	var cb_pos := Vector3(38.5, _do_cao_dat(38.5, -53.5) - 0.05, -53.5)
	_chuong_bo.position = cb_pos
	_chuong_bo.rotation.y = -0.32
	_chuong_bo.lay_cao_dat = Callable(self, "_do_cao_dat")
	add_child(_chuong_bo)
	for pt_cl: Vector2 in [Vector2(38.5, -53.5), Vector2(32.0, -53.5), Vector2(44.5, -53.0), Vector2(36.0, -46.5), Vector2(33.0, -41.5)]:
		_nha_pos.append(pt_cl)

	# Quán nước giải khát ven đường cong, lán nghỉ bò lễ hội, ụ rơm vàng, hàng rào tre thật, cột điện bê tông, dù che nắng & đạo cụ CC0
	_tao_chi_tiet_lang_que_an_giang(rng)
	_rai_dao_cu_lang_que_cc0(rng)

	# Khán giả tụ nhóm tự nhiên dọc đỉnh bờ đất oval bo cong (~820 người — KHÔNG xếp hàng thẳng như lính!)
	var n_cum := 150
	for ic in n_cum:
		var u_c := (float(ic) + rng.randf_range(-0.35, 0.35)) / float(n_cum)
		var pt_c := _tim_bo_huu_co(u_c, true, rng.randf_range(-1.4, 2.6))
		var p_c: Vector3 = pt_c[0]
		var n_c: Vector3 = pt_c[1]
		# Chừa khoảng thoáng nhỏ ngay lối đi từ cổng chào xuống bờ Bắc
		if absf(p_c.x - _road_cx(p_c.z)) < 3.6 and p_c.z < -30.0:
			continue
		var tang := Vector3(-n_c.z, 0.0, n_c.x)
		var so_nguoi := rng.randi_range(2, 6)
		for k in so_nguoi:
			var px := p_c.x + tang.x * rng.randf_range(-1.6, 1.6) + n_c.x * rng.randf_range(-1.1, 1.7)
			var pz := p_c.z + tang.z * rng.randf_range(-1.6, 1.6) + n_c.z * rng.randf_range(-1.1, 1.7)
			var py := _do_cao_dat(px, pz)
			if py < 0.15:
				continue
			# Chừa sạch toàn bộ sân chuồng bò & hành lang dắt bò kéo bừa ra sân (KHÔNG để khán giả đứng chắn ống kính!)
			if _chuong_bo != null:
				var lcb := _chuong_bo.to_local(Vector3(px, py, pz))
				if absf(lcb.x) < 12.5 and lcb.z > -9.0 and lcb.z < 22.0:
					continue
			var yaw := atan2(-n_c.x, -n_c.z) + rng.randf_range(-0.46, 0.46)
			vi_tri_khan_gia.append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), Vector3(px, py - 0.02, pz)))

	var mat_dd := NapMesh.shader_mat("res://thu_tuc/shaders/dam_dong.gdshader")
	var m_nam := NapMesh.tao("nguoi_nam", [mat_dd], true)
	var m_nu := NapMesh.tao("nguoi_nu", [mat_dd], true)
	var nam_xf := []
	var nam_cu := []
	var nu_xf := []
	var nu_cu := []
	for xf in vi_tri_khan_gia:
		var sc := rng.randf_range(0.92, 1.08)
		var t: Transform3D = xf * Transform3D(Basis.from_scale(Vector3.ONE * sc), Vector3.ZERO)
		var cu := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf_range(0.25, 1.0))
		if rng.randf() < 0.52:
			nam_xf.append(t)
			nam_cu.append(cu)
		else:
			nu_xf.append(t)
			nu_cu.append(cu)
	if nam_xf.size() > 0:
		_tao_mm_theo_o(m_nam, nam_xf, nam_cu, 42.0, false, 185.0)
	if nu_xf.size() > 0:
		_tao_mm_theo_o(m_nu, nu_xf, nu_cu, 42.0, false, 185.0)

	# Cọc cờ + cờ Phật giáo ngũ sắc + dây cờ đuôi nheo phất phới quanh sân đua
	_tao_co_le_hoi(rng)


func _trong_san_chuong_bo(w: Vector3) -> bool:
	if _chuong_bo == null:
		return false
	var l := _chuong_bo.to_local(w)
	return absf(l.x) < 14.5 and l.z > -9.0 and l.z < 23.5


func _tao_chi_tiet_lang_que_an_giang(rng: RandomNumberGenerator) -> void:
	# 1) Quán nước giải khát ven lối vào đường cong & quanh bờ oval
	var q_xanh := []
	var q_do := []
	for cfg in [
		[Vector3(_road_cx(-54.0) - 10.5, 0, -54.0), PI * 0.5 + 0.1], [Vector3(_road_cx(-54.0) + 10.8, 0, -54.0), -PI * 0.5 - 0.12],
		[Vector3(-64.0, 0, -47.0), 0.18], [Vector3(64.0, 0, -47.0), -0.22],
		[Vector3(-62.0, 0, 49.0), PI - 0.18], [Vector3(62.0, 0, 49.0), PI + 0.22],
		[Vector3(87.0, 0, -16.0), -PI * 0.5 + 0.14], [Vector3(87.0, 0, 16.0), -PI * 0.5 - 0.14],
	]:
		var qp: Vector3 = cfg[0]
		var xf := Transform3D(Basis.from_euler(Vector3(0, float(cfg[1]), 0)), Vector3(qp.x, _do_cao_dat(qp.x, qp.z) - 0.04, qp.z))
		if q_xanh.size() <= q_do.size():
			q_xanh.append(xf)
		else:
			q_do.append(xf)
	_tao_mm_theo_o(XomAG.quan_nuoc(Color(0.10, 0.34, 0.66)), q_xanh, [], 80.0, false, 240.0)
	_tao_mm_theo_o(XomAG.quan_nuoc(Color(0.72, 0.16, 0.10)), q_do, [], 80.0, false, 240.0)

	# 2) 16 ụ rơm vàng nông thôn An Giang cạnh nhà dân & lán bò
	var rom_xf := []
	for p in [
		Vector3(-27, 0, -70), Vector3(-28, 0, -96), Vector3(26, 0, -82), Vector3(28, 0, -112),
		Vector3(-56, 0, -78), Vector3(58, 0, -78), Vector3(106, 0, -24), Vector3(108, 0, 22),
		Vector3(-88, 0, -48), Vector3(-92, 0, 48), Vector3(-42, 0, 74), Vector3(44, 0, 74),
		Vector3(78, 0, -56), Vector3(-78, 0, -56), Vector3(84, 0, 54), Vector3(-84, 0, 54),
	]:
		rom_xf.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * rng.randf_range(0.85, 1.2)), Vector3(p.x, _do_cao_dat(p.x, p.z) - 0.06, p.z)))
	_tao_mm_theo_o(XomAG.u_rom(), rom_xf, [], 100.0, false, 320.0)

	# 3) Hàng rào tre mộc uốn cong theo đúng đường đất S lên Chùa Khmer
	var rao_xf := []
	for i in 12:
		var zz := -56.0 - i * 7.2
		var rcx := _road_cx(zz)
		var tang_ang := atan2(_road_dx(zz), -1.0)
		for sx: float in [-7.1, 7.1]:
			var rx := rcx + sx + rng.randf_range(-0.28, 0.28)
			var rz := zz + rng.randf_range(-0.25, 0.25)
			rao_xf.append(Transform3D(Basis.from_euler(Vector3(0, PI * 0.5 + tang_ang + rng.randf_range(-0.05, 0.05), 0)), Vector3(rx, _do_cao_dat(rx, rz) - 0.04, rz)))
	_tao_mm_theo_o(XomAG.hang_rao_tre(), rao_xf, [], 70.0, false, 200.0)

	# 4) Hàng cột điện bê tông + dây điện võng 3 sợi đứng hẳn phía sau hàng rào tre (rộng +9.2m -> KHÔNG đụng mép đường hay xuyên rào!)
	var cot_duong := []
	var cot_pts := []
	for i in 7:
		var zz := -48.0 - i * 22.0
		var xx := _road_cx(zz) + 9.2
		var p := Vector3(xx, _do_cao_dat(xx, zz) - 0.05, zz)
		cot_pts.append(p)
		cot_duong.append(Transform3D(Basis.from_euler(Vector3(0, atan2(_road_dx(zz), -1.0) * 0.5, 0)), p))
	_tao_mm_theo_o(XomAG.cot_dien(false), cot_duong, [], 120.0, false, 360.0)
	var day := MeshInstance3D.new()
	day.mesh = XomAG.day_dien(cot_pts)
	day.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(day)
	# 4 cột loa phóng thanh quanh 4 góc bờ oval sân đua
	var loa_xf := []
	for u_l: float in [0.16, 0.34, 0.66, 0.84]:
		var pl: Vector3 = _tim_bo_huu_co(u_l, true, 1.4)[0]
		if _trong_san_chuong_bo(pl):
			continue
		loa_xf.append(Transform3D(Basis(), Vector3(pl.x, pl.y - 0.05, pl.z)))
	_tao_mm(XomAG.cot_dien(true), loa_xf, [], false, 240.0)

	# 5) 32 dù che nắng nhiều màu rải cụm tự nhiên dọc bờ oval khán giả (chừa sạch toàn bộ sân & hành lang trước Chuồng Bò!)
	var mau_du := [Color(0.84, 0.14, 0.10), Color(0.12, 0.42, 0.78), Color(0.92, 0.70, 0.10), Color(0.14, 0.58, 0.26)]
	var du_xf := [[], [], [], []]
	for i in 32:
		var u_d := rng.randf()
		var pt_d := _tim_bo_huu_co(u_d, true, rng.randf_range(0.4, 3.8))
		var pd: Vector3 = pt_d[0]
		if (absf(pd.x) < 20.0 and absf(pd.z) > 34.0) or _trong_san_chuong_bo(pd):
			continue
		var tilt := Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0, TAU), rng.randf_range(-0.08, 0.08))
		du_xf[i % 4].append(Transform3D(Basis.from_euler(tilt), Vector3(pd.x, pd.y - 0.04, pd.z)))
	for k in 4:
		if du_xf[k].size() > 0:
			_tao_mm_theo_o(XomAG.du_che_nang(mau_du[k]), du_xf[k], [], 60.0, false, 200.0)

	# 6) 4 lán nghỉ bò đua mái lá dừa khung tre Sene Dolta tại 4 góc tập kết ngoài bờ oval
	var lan_xf := []
	for u_lb: float in [0.12, 0.38, 0.62, 0.88]:
		var pt_lb := _tim_bo_huu_co(u_lb, true, rng.randf_range(14.0, 18.5))
		var plb: Vector3 = pt_lb[0]
		var nlb: Vector3 = pt_lb[1]
		var yaw_lb := atan2(-nlb.x, -nlb.z) + rng.randf_range(-0.2, 0.2)
		lan_xf.append(Transform3D(Basis.from_euler(Vector3(0, yaw_lb, 0)), Vector3(plb.x, plb.y - 0.04, plb.z)))
	_tao_mm_theo_o(XomAG.lan_bo_le_hoi(), lan_xf, [], 120.0, false, 340.0)


## Đạo cụ đời sống nông thôn quét ảnh thật (tối ưu gọn nhẹ VRAM cho GTX 1650: chỉ giữ 3 bộ siêu nhẹ ghép cụm cạnh hiên nhà!)
func _rai_dao_cu_lang_que_cc0(rng: RandomNumberGenerator) -> void:
	# Ghép thành từng cụm sinh hoạt tự nhiên (bàn + băng ghế + lu gốm) sát sân nhà dân dọc đường đất cong (KHÔNG đặt lẻ loi giữa cỏ!)
	var bench := _lay_mesh_tu_gltf("res://assets/map/props_cc0/painted_wooden_bench/painted_wooden_bench_1k.gltf", 0)
	var tbl := _lay_mesh_tu_gltf("res://assets/map/props_cc0/wooden_table_02/wooden_table_02_1k.gltf", 0)
	var pot := _lay_mesh_tu_gltf("res://assets/map/props_cc0/ceramic_pot/ceramic_pot_1k.gltf", 0)
	var bxfs := []
	var txfs := []
	var pxfs := []
	for i in 10:
		var zz := -64.0 - float(i) * 7.6 + rng.randf_range(-1.0, 1.0)
		var sx := -1.0 if i % 2 == 0 else 1.0
		var xx := _road_cx(zz) + sx * rng.randf_range(10.8, 12.6)
		var y0 := _do_cao_dat(xx, zz) - 0.03
		var yaw := (PI * 0.5 if sx < 0.0 else -PI * 0.5) + rng.randf_range(-0.14, 0.14)
		var b_dir := Basis.from_euler(Vector3(0, yaw, 0))
		bxfs.append(Transform3D(b_dir.scaled(Vector3.ONE * 1.08), Vector3(xx, y0, zz)))
		if i % 2 == 0:
			var pt_t := Vector3(xx, y0, zz) + b_dir * Vector3(0.0, 0.0, 1.05)
			txfs.append(Transform3D(b_dir, Vector3(pt_t.x, _do_cao_dat(pt_t.x, pt_t.z) - 0.03, pt_t.z)))
		var pt_p := Vector3(xx, y0, zz) + b_dir * Vector3(1.15, 0.0, -0.25)
		var sc := rng.randf_range(1.2, 1.65)
		pxfs.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3(sc, sc * 1.45, sc)), Vector3(pt_p.x, _do_cao_dat(pt_p.x, pt_p.z) - 0.03, pt_p.z)))
	# 4 chậu gốm lớn đối xứng 2 bên Cổng Tam Quan chùa Khmer
	for cp: Vector2 in [Vector2(-6.4, -145.0), Vector2(6.4, -145.0), Vector2(-3.4, -145.5), Vector2(3.4, -145.5)]:
		pxfs.append(Transform3D(Basis.from_scale(Vector3(1.55, 2.15, 1.55)), Vector3(cp.x, _do_cao_dat(cp.x, cp.y) - 0.02, cp.y)))
	if bench != null and bxfs.size() > 0:
		_tao_mm_theo_o(bench, bxfs, [], 55.0, false, 88.0)
	if tbl != null and txfs.size() > 0:
		_tao_mm_theo_o(tbl, txfs, [], 55.0, false, 88.0)
	if pot != null and pxfs.size() > 0:
		_tao_mm_theo_o(pot, pxfs, [], 55.0, false, 88.0)

	# 4 Bàn thờ Ông Thiên rải tự nhiên trước ~50% sân nhà An Giang (tránh cột điện & không lặp đều như nhân bản!)
	var bt_xf := []
	for cfg_bt: Array in [[-68.0, -1.0, 10.2], [-83.0, 1.0, 11.4], [-102.0, -1.0, 10.6], [-118.0, 1.0, 10.8]]:
		var zz: float = float(cfg_bt[0])
		var sx: float = float(cfg_bt[1])
		var xx := _road_cx(zz) + sx * float(cfg_bt[2])
		var yaw := (PI * 0.5 if sx < 0.0 else -PI * 0.5) + rng.randf_range(-0.22, 0.22)
		bt_xf.append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), Vector3(xx, _do_cao_dat(xx, zz) - 0.02, zz)))
	_tao_mm_theo_o(XomAG.ban_tho_ong_thien(), bt_xf, [], 60.0, false, 95.0)

	# 3 xe máy nông thôn miền Tây (chống nghiêng 11° tự nhiên đậu sát hiên nhà & bóng râm — không lặp đều!)
	var xe_do := []
	var xe_xanh := []
	for cfg_x: Array in [[-72.5, -1.0, 11.6, 0.85, 0], [-88.0, 1.0, 12.2, -1.20, 1], [-108.5, -1.0, 11.4, 1.95, 0]]:
		var zz: float = float(cfg_x[0])
		var sx: float = float(cfg_x[1])
		var xx := _road_cx(zz) + sx * float(cfg_x[2])
		var xf_x := Transform3D(Basis.from_euler(Vector3(0.0, float(cfg_x[3]), 0.19)), Vector3(xx, _do_cao_dat(xx, zz) - 0.02, zz))
		if int(cfg_x[4]) == 0:
			xe_do.append(xf_x)
		else:
			xe_xanh.append(xf_x)
	_tao_mm_theo_o(XomAG.xe_may_mien_tay(Color(0.58, 0.09, 0.08)), xe_do, [], 65.0, false, 95.0)
	_tao_mm_theo_o(XomAG.xe_may_mien_tay(Color(0.10, 0.22, 0.50)), xe_xanh, [], 65.0, false, 95.0)

	# Quần thể Chùa Vạn Linh & Tượng Phật Di Lặc trắng trên sườn cao ngọn núi hướng nhìn chính (nhận diện Bảy Núi – Núi Cấm!)
	var nui_meta := NapMesh.doc("nui")
	var nui_verts: PackedVector3Array = NapMesh.mang(nui_meta, 0)[Mesh.ARRAY_VERTEX]
	var best_pk := Vector3.ZERO
	var best_y := -1.0
	for v in nui_verts:
		# Chọn đỉnh cao nổi bật trong khung nhìn Tây Bắc / Bắc của góc toàn cảnh 02 (z < -1200, x trong [-3800, 600])
		if v.z < -1200.0 and v.x > -3800.0 and v.x < 600.0 and v.y > best_y:
			best_y = v.y
			best_pk = v
	if best_y > 120.0:
		var cnc := MeshInstance3D.new()
		cnc.mesh = XomAG.chua_nui_cam()
		cnc.position = best_pk + Vector3(0.0, -3.5, 0.0)
		cnc.rotation.y = 0.45
		cnc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cnc)


func _tao_luong_tia_nang() -> void:
	_mat_tia = NapMesh.shader_mat("res://thu_tuc/shaders/tia_nang.gdshader", {
		"tex_nhieu": load("res://thu_tuc/pbr/nhieu_bake.png"),
	})
	var qm := QuadMesh.new()
	qm.size = Vector2(5.4, 58.0)
	qm.material = _mat_tia
	# Đặt 14 luồng tia sáng mảnh tách rõ từng khe xuyên qua hàng thốt nốt phía Tây & khuôn viên chùa
	var vi_tri := [
		Vector3(-74, 9.5, -30), Vector3(-70, 9.5, -14), Vector3(-72, 9.5, 4), Vector3(-68, 9.5, 20),
		Vector3(-54, 10.0, -24), Vector3(-42, 10.0, -4), Vector3(-38, 9.8, 16), Vector3(-22, 10.0, -14),
		Vector3(-12, 9.8, 18), Vector3(10, 10.2, -22), Vector3(-26, 11.5, -92), Vector3(12, 11.5, -112),
		Vector3(-38, 11.5, -146), Vector3(16, 12.5, -160),
	]
	for p in vi_tri:
		var pivot := Node3D.new()
		pivot.position = p
		add_child(pivot)
		for rot_y: float in [0.0, PI * 0.5]:
			var mi := MeshInstance3D.new()
			mi.mesh = qm
			mi.rotation.y = rot_y
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(mi)
		_cac_tia.append(pivot)


func _tao_co_le_hoi(rng: RandomNumberGenerator) -> void:
	# Cột tre quanh bờ sân + cờ Phật giáo 5 màu
	var pole_m := CylinderMesh.new()
	pole_m.top_radius = 0.032
	pole_m.bottom_radius = 0.048
	pole_m.height = 5.4
	pole_m.radial_segments = 6
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.54, 0.44, 0.24)
	pm.roughness = 0.82
	pole_m.material = pm

	var flag_m := QuadMesh.new()
	flag_m.size = Vector2(1.45, 0.92)
	flag_m.subdivide_width = 10
	flag_m.subdivide_depth = 4
	flag_m.material = NapMesh.shader_mat("res://thu_tuc/shaders/co.gdshader", {"kieu": 1})

	var pen_m := QuadMesh.new()
	pen_m.size = Vector2(0.32, 0.48)
	pen_m.subdivide_width = 2
	pen_m.material = NapMesh.shader_mat("res://thu_tuc/shaders/co.gdshader", {"kieu": 0})

	var poles := []
	var flags := []
	var flag_cu := []
	var pens := []
	var pen_cu := []
	var colors := [Color(0.85, 0.1, 0.08), Color(0.95, 0.78, 0.08), Color(0.1, 0.35, 0.85), Color(0.12, 0.65, 0.22), Color(0.95, 0.45, 0.06)]
	# 34 cột tre hơi nghiêng + dây thừng đen nối liên tục + cờ đuôi nheo bám trên đỉnh bờ cỏ khô (KHÔNG bao giờ trôi lơ lửng ra mặt nước!)
	var pts := []
	var us_cot := []
	var n_cot := 34
	for ic in n_cot:
		var u_p := fposmod((float(ic) + rng.randf_range(-0.14, 0.14)) / float(n_cot), 1.0)
		us_cot.append(u_p)
		var pt_p := _tim_bo_huu_co(u_p, true, rng.randf_range(1.6, 2.4))
		pts.append(pt_p[0])

	var st_day := SurfaceTool.new()
	st_day.begin(Mesh.PRIMITIVE_TRIANGLES)
	var DAY_COL := Color(0.16, 0.14, 0.11, 0.0)

	for i in pts.size():
		var p: Vector3 = pts[i]
		if _trong_san_chuong_bo(p):
			continue
		var h_sc := rng.randf_range(0.92, 1.10)
		var lean := Basis.from_euler(Vector3(rng.randf_range(-0.06, 0.06), rng.randf_range(0, TAU), rng.randf_range(-0.06, 0.06)))
		poles.append(Transform3D(lean.scaled(Vector3(1.0, h_sc, 1.0)), p + Vector3(0, 2.65 * h_sc - 0.1, 0)))
		var top_p := p + lean * Vector3(0, 5.2 * h_sc - 0.1, 0)
		var wind_yaw := 0.38 + rng.randf_range(-0.28, 0.28)
		var fb := Basis.from_euler(Vector3(0, wind_yaw, 0))
		flags.append(Transform3D(fb, top_p + fb * Vector3(0.73, -0.45, 0)))
		flag_cu.append(Color(1, 1, 1, rng.randf()))
		# Dây cờ đuôi nheo + dây thừng võng mềm uốn theo ĐÚNG đường cong bờ cỏ (không cắt dây cung qua mặt nước!)
		var u0: float = us_cot[i]
		var u1: float = us_cot[(i + 1) % n_cot]
		var du := fposmod(u1 - u0, 1.0)
		var segs := 10
		var prev_rope := p + Vector3(0, 4.48, 0)
		for k in range(1, segs + 1):
			var frac := float(k) / float(segs)
			var sag := 4.0 * frac * (1.0 - frac) * 0.78
			var pt_arc: Vector3 = _tim_bo_huu_co(fposmod(u0 + du * frac, 1.0), true, 2.0)[0]
			var rope_pos := Vector3(pt_arc.x, maxf(pt_arc.y, 0.65) + 4.48 - sag, pt_arc.z)
			KT.dam(st_day, prev_rope, rope_pos, 0.022, DAY_COL)
			if k < segs:
				var tang_r := rope_pos - prev_rope
				var yaw := atan2(tang_r.x, tang_r.z)
				pens.append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), rope_pos - Vector3(0, 0.25, 0)))
				var col: Color = colors[(i * 3 + k) % colors.size()]
				pen_cu.append(Color(col.r, col.g, col.b, rng.randf()))
			prev_rope = rope_pos

	var day_co := MeshInstance3D.new()
	var day_m := st_day.commit()
	var day_mat := StandardMaterial3D.new()
	day_mat.albedo_color = Color(0.14, 0.12, 0.10)
	day_mat.roughness = 0.9
	day_m.surface_set_material(0, day_mat)
	day_co.mesh = day_m
	day_co.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(day_co)

	_tao_mm(pole_m, poles, [], false, 280.0)
	_tao_mm(flag_m, flags, flag_cu, false, 280.0)
	_tao_mm(pen_m, pens, pen_cu, false, 200.0)

	# 4 cọc cờ tiêu góc cua hơi nghiêng tự nhiên trong sân ruộng bùn + cờ đỏ chỉ góc cua
	var turn_flag_m := QuadMesh.new()
	turn_flag_m.size = Vector2(0.75, 0.50)
	turn_flag_m.subdivide_width = 6
	turn_flag_m.subdivide_depth = 3
	turn_flag_m.material = NapMesh.shader_mat("res://thu_tuc/shaders/co.gdshader", {"kieu": 0})
	var tf_xfs := []
	var tf_cu := []
	for c in [Vector3(-51, 0, -15), Vector3(51, 0, -15), Vector3(51, 0, 15), Vector3(-51, 0, 15)]:
		var coc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.045
		cm.bottom_radius = 0.06
		cm.height = 2.65
		cm.material = pm
		coc.mesh = cm
		coc.position = c + Vector3(0, 0.98, 0)
		coc.rotation = Vector3(rng.randf_range(-0.08, 0.08), 0.0, rng.randf_range(-0.08, 0.08))
		add_child(coc)
		var f_yaw := 0.35 + rng.randf_range(-0.2, 0.2)
		var fb := Basis.from_euler(Vector3(0, f_yaw, 0))
		tf_xfs.append(Transform3D(fb, c + Vector3(0, 2.08, 0) + fb * Vector3(0.38, 0, 0)))
		tf_cu.append(Color(0.88, 0.12, 0.08, rng.randf()))
	_tao_mm(turn_flag_m, tf_xfs, tf_cu, false, 220.0)


func _tao_doi_bo() -> void:
	# Đôi bò dẫn trước: giống bò vàng Bảy Núi, nài áo đỏ thẫm dệt mộc (không cháy cam-hồng dưới nắng!)
	var d1 := DoiBo.new()
	d1.mau_bo = [Color(0.60, 0.36, 0.16), Color(0.52, 0.31, 0.13)]
	d1.mau_ao = Color(0.60, 0.07, 0.05)
	d1.mau_khan_co = Color(0.76, 0.10, 0.06)
	d1.s0 = 44.0
	d1.toc_do_goc = 9.0
	d1.lech_lan = -0.6
	d1.position.y = -0.145
	add_child(d1)

	# Đôi bò đuổi theo sát nút: giống bò trắng/kem Khmer dịu nắng (lên khối cơ bắp rõ, không cháy trắng!), nài áo chàm miền Tây
	var d2 := DoiBo.new()
	d2.mau_bo = [Color(0.68, 0.62, 0.52), Color(0.60, 0.54, 0.45)]
	d2.mau_ao = Color(0.08, 0.24, 0.56)
	d2.mau_khan_co = Color(0.84, 0.62, 0.10)
	d2.s0 = 35.8
	d2.toc_do_goc = 9.15
	d2.lech_lan = 0.7
	d2.position.y = -0.145
	d2.la_doi_sau = true
	add_child(d2)

	# Kết nối 2 đôi bò chạy đúng luật rượt đuổi Bảy Núi & phản hồi rãnh cày thật!
	d1.doi_thu = d2
	d2.doi_thu = d1

	# Phủ vật liệu gỗ cứng nhiệt đới sẫm lì & dây mây mộc cho ách bò (xóa sạch vệt trắng loá gắt dưới nắng chiều!)
	var mat_ach_go := StandardMaterial3D.new()
	mat_ach_go.albedo_color = Color(0.46, 0.30, 0.16)
	mat_ach_go.albedo_texture = load("res://thu_tuc/pbr/bark_brown_02/diff.jpg")
	mat_ach_go.normal_enabled = true
	mat_ach_go.normal_texture = load("res://thu_tuc/pbr/bark_brown_02/nor.jpg")
	mat_ach_go.normal_scale = 0.70
	mat_ach_go.roughness_texture = load("res://thu_tuc/pbr/bark_brown_02/rough.jpg")
	mat_ach_go.roughness = 0.90
	mat_ach_go.metallic_specular = 0.16
	mat_ach_go.uv1_triplanar = true
	mat_ach_go.uv1_scale = Vector3(1.4, 1.4, 1.4)
	var mat_ach_day := StandardMaterial3D.new()
	mat_ach_day.albedo_color = Color(0.38, 0.28, 0.16)
	mat_ach_day.roughness = 0.94
	mat_ach_day.metallic_specular = 0.10
	for d: Node3D in [d1, d2]:
		var ach_n := d.get_node_or_null("AchGoDong")
		if ach_n != null:
			for ch in ach_n.get_children():
				if ch is MeshInstance3D:
					ch.set_surface_override_material(0, mat_ach_go)
					if ch.mesh != null and ch.mesh.get_surface_count() > 1:
						ch.set_surface_override_material(1, mat_ach_day)
					ch.position.y -= 0.045

	# Làm dịu & thu gọn sương nước bắn phía sau bừa (xóa hiệu ứng hạt tròn trắng dày che mất bừa & giữ ≥80 FPS ở góc Chase Cam!)
	var g_mist := Gradient.new()
	g_mist.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	g_mist.colors = PackedColorArray([
		Color(0.94, 0.88, 0.76, 0.24),
		Color(0.86, 0.80, 0.68, 0.14),
		Color(0.76, 0.70, 0.58, 0.04),
		Color(0.70, 0.64, 0.54, 0.0),
	])
	var tex_mist := GradientTexture2D.new()
	tex_mist.gradient = g_mist
	tex_mist.fill = GradientTexture2D.FILL_RADIAL
	tex_mist.fill_from = Vector2(0.5, 0.5)
	tex_mist.fill_to = Vector2(0.5, 0.0)
	tex_mist.width = 64
	tex_mist.height = 64
	for d: Node3D in [d1, d2]:
		var q_stk: Array = [d]
		while q_stk.size() > 0:
			var nd: Node = q_stk.pop_front()
			if nd is GPUParticles3D and nd.draw_pass_1 is QuadMesh and nd.draw_pass_1.material is StandardMaterial3D:
				var qm := (nd.draw_pass_1 as QuadMesh).duplicate() as QuadMesh
				qm.size *= 0.56
				var sm := (qm.material as StandardMaterial3D).duplicate() as StandardMaterial3D
				sm.albedo_texture = tex_mist
				sm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
				sm.distance_fade_min_distance = 1.6
				sm.distance_fade_max_distance = 3.6
				qm.material = sm
				nd.draw_pass_1 = qm
				nd.amount_ratio = 0.58
			for ch in nd.get_children():
				q_stk.append(ch)

	_doi_bo = [d1, d2]


## Cặp cọc tiêu & cờ vàng-đỏ đánh dấu Vạch Xuất Phát / Đích (Vòng Hô -> Vòng Thả -> Đích) ngay tại s = S_DAN!
func _tao_vach_xuat_phat_dich() -> void:
	if _doi_bo.is_empty():
		return
	var d1: DoiBo = _doi_bo[0]
	var info := d1.diem_tai_lan(LuatDuaBo.S_DAN, 0.0)
	var center: Vector3 = info[0]
	var fwd: Vector3 = info[1]
	var right := Vector3(-fwd.z, 0.0, fwd.x).normalized()
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.66, 0.10, 0.07)
	pm.roughness = 0.84
	pm.metallic_specular = 0.18
	var top_m := StandardMaterial3D.new()
	top_m.albedo_color = Color(0.82, 0.64, 0.12)
	top_m.roughness = 0.62
	top_m.metallic_specular = 0.28
	for side: float in [-4.5, 4.5]:
		var p := center + right * side
		var coc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.055
		cm.bottom_radius = 0.075
		cm.height = 3.8
		cm.material = pm
		coc.mesh = cm
		coc.position = Vector3(p.x, 1.55, p.z)
		add_child(coc)
		var chop := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.13
		sp.height = 0.26
		sp.material = top_m
		chop.mesh = sp
		chop.position = Vector3(p.x, 3.52, p.z)
		add_child(chop)


func _tao_camera_va_hud() -> void:
	_cam = Camera3D.new()
	_cam.fov = 52.0
	_cam.near = 0.12
	_cam.far = 16000.0
	_cam.current = true
	add_child(_cam)

	var cl := CanvasLayer.new()
	_hud_panel = PanelContainer.new()
	_hud_panel.position = Vector2(14, 10)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.050, 0.054, 0.060, 0.72)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.11)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	_hud_panel.add_theme_stylebox_override("panel", sb)
	_hud = Label.new()
	_hud.add_theme_font_size_override("font_size", 11)
	_hud.add_theme_color_override("font_color", Color(0.78, 0.80, 0.82))
	_hud_panel.add_child(_hud)
	cl.add_child(_hud_panel)
	add_child(cl)


func ap_dung_buoi(b: Buoi) -> void:
	buoi = b
	var c: Dictionary = BUOI_CFG[b]
	var az: float = deg_to_rad(c.sun_azim)
	var el: float = deg_to_rad(c.sun_elev)
	# Hướng TỪ gốc TỚI mặt trời
	var to_sun := Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)).normalized()
	_sun.look_at_from_position(to_sun * 50.0, Vector3.ZERO, Vector3.UP)
	_sun.light_color = c.sun_color
	_sun.light_energy = c.sun_energy
	_sun.light_volumetric_fog_energy = c.vol_sun_energy
	# Bầu trời HDRI 4K + mây tích miền Tây viền nắng vàng
	var hdri_az: float = (float(c.hdri_u) - 0.5) * TAU
	_sky_mat.set_shader_parameter("tex_hdri", load(c.hdri))
	_sky_mat.set_shader_parameter("xoay_hdri", hdri_az - az)
	_sky_mat.set_shader_parameter("do_phu_may", float(c.may))
	_sky_mat.set_shader_parameter("cuong_do_troi", float(c.sky_energy))
	_sky_mat.set_shader_parameter("mau_may_sang", c.may_sang)
	_sky_mat.set_shader_parameter("mau_may_toi", c.may_toi)
	_sky_mat.set_shader_parameter("mau_vien_nang", c.may_vien)
	_env.background_energy_multiplier = 1.0
	_env.ambient_light_energy = c.ambient_energy
	_env.fog_light_color = c.fog_color
	_env.fog_density = c.fog_density
	_env.fog_sun_scatter = c.fog_scatter
	_env.volumetric_fog_density = c.vol_density
	_env.volumetric_fog_albedo = c.vol_albedo
	_env.volumetric_fog_anisotropy = c.vol_anis
	_env.tonemap_exposure = c.exposure
	_fog_mat.density = c.vol_field
	_fog_mat.albedo = c.vol_albedo
	# Xoay toàn bộ luồng tia nắng xiên song song đúng tia mặt trời
	if _mat_tia != null:
		_mat_tia.set_shader_parameter("mau_tia", c.tia_mau)
		_mat_tia.set_shader_parameter("cuong_do", float(c.tia_cuong_do))
		_mat_tia.set_shader_parameter("huong_mat_troi", to_sun)
		var y_axis := to_sun
		var ref := Vector3.FORWARD if absf(y_axis.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
		var x_axis := ref.cross(y_axis).normalized()
		var z_axis := x_axis.cross(y_axis).normalized()
		var b_tia := Basis(x_axis, y_axis, z_axis)
		for pivot: Node3D in _cac_tia:
			pivot.basis = b_tia


func ap_dung_do_hoa(m: Muc) -> void:
	muc = m
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	vp.fsr_sharpness = 0.25
	match m:
		Muc.THAP:
			vp.scaling_3d_scale = 0.59
			_env.ssao_enabled = false
			_env.ssil_enabled = false
			_env.ssr_enabled = false
			_env.volumetric_fog_enabled = false
			_env.sdfgi_enabled = false
			_sun.directional_shadow_max_distance = 54.0
			_sun.directional_shadow_blend_splits = false
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
			RenderingServer.sub_surface_scattering_set_quality(0 as RenderingServer.SubSurfaceScatteringQuality)
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
		Muc.TRUNG_BINH:
			# Cấu hình chuẩn GTX 1650 >60 FPS ổn định ở 1080p (cả Chuồng Bò lẫn Sân Đua!):
			# FSR2 0.62 sắc nét (1190x670 -> 1080p + sharpen 0.40), AO nướng sẵn theo đỉnh & gầm mái/chân tường (tắt SSAO toàn màn để giải phóng ~2.5ms GPU!),
			# Soft Shadow Low 4-tap PCF (1536 @ 46-60m cực nét), SSR thông minh trên mặt nước sân đua & tia nắng God-Ray!
			vp.scaling_3d_scale = 0.62
			vp.fsr_sharpness = 0.40
			_env.ssao_enabled = false
			_env.ssil_enabled = false
			_env.ssr_enabled = true
			_env.ssr_max_steps = 12
			_env.ssr_depth_tolerance = 0.30
			_env.volumetric_fog_enabled = false
			_env.sdfgi_enabled = false
			_sun.directional_shadow_max_distance = 60.0
			_sun.directional_shadow_blend_splits = false
			_sun.shadow_blur = 0.95
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
			RenderingServer.sub_surface_scattering_set_quality(0 as RenderingServer.SubSurfaceScatteringQuality)
			RenderingServer.directional_shadow_atlas_set_size(1536, true)
		Muc.CAO:
			vp.scaling_3d_scale = 0.77
			_env.ssao_enabled = true
			_env.ssao_radius = 1.65
			_env.ssao_intensity = 1.95
			_env.ssil_enabled = true
			_env.ssr_enabled = true
			_env.ssr_max_steps = 48
			_env.volumetric_fog_enabled = true
			_env.sdfgi_enabled = false
			_sun.directional_shadow_max_distance = 138.0
			_sun.directional_shadow_blend_splits = true
			_sun.shadow_blur = 1.35
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
			RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
			RenderingServer.sub_surface_scattering_set_quality(2 as RenderingServer.SubSurfaceScatteringQuality)
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
		Muc.ULTRA:
			vp.scaling_3d_scale = 0.77
			_env.ssao_enabled = true
			_env.ssil_enabled = true
			_env.ssr_enabled = true
			_env.ssr_max_steps = 48
			_env.volumetric_fog_enabled = true
			_env.sdfgi_enabled = true
			_sun.directional_shadow_max_distance = 138.0
			_sun.directional_shadow_blend_splits = true
			_sun.shadow_blur = 1.35
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
			RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
			RenderingServer.sub_surface_scattering_set_quality(2 as RenderingServer.SubSurfaceScatteringQuality)
			RenderingServer.directional_shadow_atlas_set_size(2048, true)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: ap_dung_buoi(Buoi.CHIEU_VANG)
			KEY_2: ap_dung_buoi(Buoi.SANG_SOM)
			KEY_3: ap_dung_buoi(Buoi.TRUA_NANG)
			KEY_F1: ap_dung_do_hoa(Muc.THAP)
			KEY_F2: ap_dung_do_hoa(Muc.TRUNG_BINH)
			KEY_F3: ap_dung_do_hoa(Muc.CAO)
			KEY_F4: ap_dung_do_hoa(Muc.ULTRA)
			KEY_K:
				if _cutscene != null and _luat != null:
					if _cutscene.dang_chay:
						_cutscene.bo_qua()
					else:
						_luat.phat_cutscene_intro_thu_cong()
			KEY_V:
				if _cutscene != null and _cutscene.dang_chay:
					return
				goc_cam = GocCam.THEO_DOI_BO if goc_cam == GocCam.CHUONG_BO else GocCam.CHUONG_BO
			KEY_Q:
				if goc_cam == GocCam.CHUONG_BO and (_cutscene == null or not _cutscene.dang_chay):
					_goc_chuong_idx = (_goc_chuong_idx + GOC_CHUONG_TEN.size() - 1) % GOC_CHUONG_TEN.size()
			KEY_E:
				if goc_cam == GocCam.CHUONG_BO and (_cutscene == null or not _cutscene.dang_chay):
					_goc_chuong_idx = (_goc_chuong_idx + 1) % GOC_CHUONG_TEN.size()
			KEY_SPACE:
				if goc_cam == GocCam.CHUONG_BO and (_cutscene == null or not _cutscene.dang_chay) and (_luat == null or not _luat.dang_o_che_do_choi()):
					_pha_chuong_khoa = -1 if _pha_chuong_khoa >= 2 else (_pha_chuong_khoa + 1)
					if _chuong_bo != null:
						_chuong_bo.che_do_cutscene = (_pha_chuong_khoa >= 0)
						if _pha_chuong_khoa >= 0:
							_chuong_bo.ap_dung_pha(float(_pha_chuong_khoa) + 0.55, 0.016)
					get_viewport().set_input_as_handled()
			KEY_C:
				if _cutscene != null and _cutscene.dang_chay:
					return
				goc_cam = ((int(goc_cam) + 1) % 6) as GocCam
				if goc_cam == GocCam.BAY_TU_DO:
					var eul := _cam.rotation
					_yaw = eul.y
					_pitch = eul.x
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		_giu_chuot = e.pressed
	elif e is InputEventMouseMotion and _giu_chuot and goc_cam == GocCam.BAY_TU_DO:
		_yaw -= e.relative.x * 0.004
		_pitch = clampf(_pitch - e.relative.y * 0.004, -1.4, 1.4)


func vao_tham_quan_chuong_bo() -> void:
	goc_cam = GocCam.CHUONG_BO
	_goc_chuong_idx = 0
	if _chuong_bo != null:
		_chuong_bo.dat_che_do_nhe(false)
		_chuong_bo.che_do_cutscene = false


func _physics_process(_dt: float) -> void:
	# Đóng dấu 8 móng thật + 10 răng bừa ở nhịp cố định 60 Hz & chỉ vẽ lại SubViewport khi đôi bò thực sự di chuyển!
	if _doi_bo.size() == 2 and _vet_lun:
		var dang_cs := _cutscene != null and _cutscene.dang_chay
		if not dang_cs and (_doi_bo[0].v > 0.08 or _doi_bo[1].v > 0.08):
			_vet_lun.dong_dau_doi_bo(_doi_bo[0])
			_vet_lun.dong_dau_doi_bo(_doi_bo[1])
			_vet_lun.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(dt: float) -> void:
	_t += dt
	# Truyền tọa độ + hướng chạy cho sóng chữ V mặt nước!
	if _doi_bo.size() == 2:
		var d1: DoiBo = _doi_bo[0]
		var d2: DoiBo = _doi_bo[1]
		var dang_choi := _luat != null and _luat.dang_o_che_do_choi()
		if not dang_choi and not d2.nguoi_choi_lai:
			var khoang := fposmod(d1.s - d2.s, d1.chu_vi)
			if khoang > 12.5:
				d2.toc_do_goc = 9.9
			elif khoang < 6.8:
				d2.toc_do_goc = 8.45
			else:
				d2.toc_do_goc = 9.05 + 0.55 * sin(_t * 0.65)
		var p0: Vector3 = d1.cum_bo.global_position
		var p1: Vector3 = d2.cum_bo.global_position
		var q0: Vector3 = d1.cum_bua.global_position
		var q1: Vector3 = d2.cum_bua.global_position
		var f0: Vector3 = -d1.cum_bo.global_transform.basis.z
		var f1: Vector3 = -d2.cum_bo.global_transform.basis.z
		var fb0: Vector3 = -d1.cum_bua.global_transform.basis.z
		var fb1: Vector3 = -d2.cum_bua.global_transform.basis.z
		_mat_nuoc.set_shader_parameter("bo_0", Vector4(p0.x, p0.z, d1.v, atan2(f0.z, f0.x)))
		_mat_nuoc.set_shader_parameter("bo_1", Vector4(p1.x, p1.z, d2.v, atan2(f1.z, f1.x)))
		_mat_nuoc.set_shader_parameter("bua_0", Vector4(q0.x, q0.z, d1.v, atan2(fb0.z, fb0.x)))
		_mat_nuoc.set_shader_parameter("bua_1", Vector4(q1.x, q1.z, d2.v, atan2(fb1.z, fb1.x)))

	var dang_cutscene := _cutscene != null and _cutscene.dang_chay
	if _chuong_bo != null:
		var xa_chuong := _cam.global_position.distance_to(_chuong_bo.global_position) > 52.0
		var dang_dua_tx := _luat != null and _luat.trang_thai == LuatDuaBo.TrangThai.DANG_DUA
		_chuong_bo.dat_che_do_nhe(dang_dua_tx and xa_chuong and not dang_cutscene)
		var o_chuong := (goc_cam == GocCam.CHUONG_BO) or (_luat != null and _luat.trang_thai == LuatDuaBo.TrangThai.MENU and not _chup_gameplay) or (dang_cutscene and not xa_chuong)
		# Tối ưu SSR & tầm bóng thông minh ở mức TRUNG_BINH: tại khu Chuồng Bò khô tắt SSR & co tầm bóng về 46m (33 texel/m sắc nét hơn, bỏ shadow ngoài sân đua!)
		if muc == Muc.TRUNG_BINH and _env != null:
			var want_ssr := not o_chuong
			if _env.ssr_enabled != want_ssr:
				_env.ssr_enabled = want_ssr
			var want_sd := 46.0 if o_chuong else 60.0
			if not is_equal_approx(_sun.directional_shadow_max_distance, want_sd):
				_sun.directional_shadow_max_distance = want_sd
		# Khi đang ngắm Chuồng Bò / Menu (ngoài tầm nhìn sân đua), giảm tải cập nhật đôi bò ngoài sân đua -> giảm 50% CPU khung hình Chuồng Bò!
		for d_far in _doi_bo:
			if is_instance_valid(d_far):
				var want_phys := not o_chuong
				if d_far.is_physics_processing() != want_phys:
					d_far.set_physics_process(want_phys)
					for b_far in d_far.bo:
						if is_instance_valid(b_far):
							b_far.set_physics_process(want_phys)
	if _hud_panel != null:
		_hud_panel.visible = not dang_cutscene
	if not _khoa_cam and not dang_cutscene:
		_cap_nhat_camera(dt)

	var vram_mb := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / (1024.0 * 1024.0)
	var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0
	var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	if _luat != null and _luat.dang_o_che_do_choi():
		_hud.text = "FPS %d | %d DC | %.0fk tris | VRAM %.0f MB | %s | %s | [C] Cam (%s)  [F1-4] Đồ hoạ  [M] Tiếng" % [
			Engine.get_frames_per_second(), dc, tris, vram_mb, BUOI_CFG[buoi].ten, Muc.keys()[muc], GocCam.keys()[goc_cam]
		]
	else:
		var pha_lbl: String = ("Tự động" if _pha_chuong_khoa < 0 else PHA_CHUONG_TEN[_pha_chuong_khoa])
		var cam_lbl: String = ("%s (%s · [Q/E] Góc · [SPACE] %s)" % [GocCam.keys()[goc_cam], GOC_CHUONG_TEN[_goc_chuong_idx], pha_lbl]) if goc_cam == GocCam.CHUONG_BO else str(GocCam.keys()[goc_cam])
		_hud.text = "ĐUA BÒ 8 NÚI · TỈNH MÈO | FPS %d | %d DC | %.0fk tris | VRAM %.0f MB | %s | %s | Cam: %s\n[ENTER/P] Vào Đua  [V] Chuồng Bò  [1/2/3] Buổi  [C] Đổi cam  [F1-F4] Đồ hoạ" % [
			Engine.get_frames_per_second(), dc, tris, vram_mb,
			BUOI_CFG[buoi].ten, Muc.keys()[muc], cam_lbl
		]

	if _thu_muc_chup != "":
		_xu_ly_chup_tu_dong()


## Bộ giải camera lò xo giảm chấn tới hạn (Critically-Damped 2nd-Order Spring) + chặn đụng địa hình (0 xuyên đất, 0 giật góc!).
func _cam_muot(tgt_pos: Vector3, tgt_look: Vector3, tgt_fov: float, tgt_roll: float, omega: float, dt: float, snap := false) -> void:
	var safe_pos := tgt_pos
	safe_pos.y = maxf(safe_pos.y, _do_cao_dat(safe_pos.x, safe_pos.z) + 0.55)
	if snap or not _cam_spring_init or _t < 0.08 or _cam.global_position.distance_to(safe_pos) > 38.0:
		_cam.global_position = safe_pos
		_cam_pos_v = Vector3.ZERO
		_cam_look_cur = tgt_look
		_cam_look_v = Vector3.ZERO
		_cam_roll_cur = tgt_roll
		_cam.fov = tgt_fov
		_cam_spring_init = true
	else:
		var h := clampf(dt, 0.004, 0.04)
		var damp := 2.0 * omega
		var acc_p := (safe_pos - _cam.global_position) * (omega * omega) - _cam_pos_v * damp
		_cam_pos_v += acc_p * h
		_cam.global_position += _cam_pos_v * h
		_cam.global_position.y = maxf(_cam.global_position.y, _do_cao_dat(_cam.global_position.x, _cam.global_position.z) + 0.52)
		var om_l := omega * 1.25
		var acc_l := (tgt_look - _cam_look_cur) * (om_l * om_l) - _cam_look_v * (2.0 * om_l)
		_cam_look_v += acc_l * h
		_cam_look_cur += _cam_look_v * h
		_cam.fov = lerpf(_cam.fov, tgt_fov, 1.0 - exp(-h * 6.5))
		_cam_roll_cur = lerpf(_cam_roll_cur, tgt_roll, 1.0 - exp(-h * 7.0))
	if _cam.global_position.distance_to(_cam_look_cur) > 0.05:
		_cam.look_at(_cam_look_cur, Vector3.UP)
		if absf(_cam_roll_cur) > 0.0005:
			_cam.rotate_object_local(Vector3.FORWARD, _cam_roll_cur)


func _cap_nhat_camera(dt: float) -> void:
	if _doi_bo.size() < 2:
		return
	var d1: DoiBo = _doi_bo[0]
	var d2: DoiBo = _doi_bo[1]
	# Luôn khôi phục đầu nài bò nếu không ở chế độ Góc Nhìn Thứ Nhất (POV_NAI)
	var la_pov := goc_cam == GocCam.POV_NAI and (_luat == null or _luat.trang_thai != LuatDuaBo.TrangThai.KET_THUC)
	var pl_pov: DoiBo = _luat.lay_doi_nguoi_choi() if (_luat != null and _luat.dang_o_che_do_choi()) else d2
	if d1.has_method("dat_an_dau_fp"):
		d1.dat_an_dau_fp(la_pov and pl_pov == d1)
	if d2.has_method("dat_an_dau_fp"):
		d2.dat_an_dau_fp(la_pov and pl_pov == d2)
	match goc_cam:
		GocCam.POV_NAI:
			var bua_n: Node3D = pl_pov.cum_bua
			var bo_n: Node3D = pl_pov.cum_bo
			var fwd_p: Vector3 = -bua_n.global_basis.z.normalized()
			var rt_p: Vector3 = bua_n.global_basis.x.normalized()
			var eye_p: Vector3 = pl_pov.vi_tri_mat_nai_global() if pl_pov.has_method("vi_tri_mat_nai_global") else (bua_n.global_position + Vector3(0.0, 1.55, 0.0))
			var shake_fp := (_luat.lay_rung_cam() if _luat != null else 0.0) + pl_pov.bua_tooth_pen * clampf(pl_pov.v / 12.0, 0.0, 0.6) * 0.25
			var jolt_fp := Vector3(sin(_t * 42.0), cos(_t * 49.0), 0.0) * (0.016 * shake_fp)
			var lead_fp := rt_p * clampf(pl_pov.gia_toc_ngang * 0.14, -1.2, 1.2)
			var fov_b := _luat.lay_fov_bonus() if _luat != null else 0.0
			# Gắn trực tiếp (0.00m trễ dọc -> TUYỆT ĐỐI không tụt sau lưng lộ cổ không đầu ở 38 km/h!) + giảm chấn hướng nhìn & góc nghiêng!
			var fp_pos := eye_p + fwd_p * 0.20 + Vector3(0.0, 0.02, 0.0) + jolt_fp
			fp_pos.y = maxf(fp_pos.y, _do_cao_dat(fp_pos.x, fp_pos.z) + 0.55)
			var fp_look := bo_n.global_position + fwd_p * 4.4 + lead_fp + Vector3(0.0, 0.42, 0.0)
			var fp_roll := clampf(-pl_pov.gia_toc_ngang * 0.010, -0.075, 0.075)
			var h_fp := clampf(dt, 0.004, 0.04)
			_cam.global_position = fp_pos
			_cam_pos_v = Vector3.ZERO
			if not _cam_spring_init or _cam_look_cur.distance_to(fp_look) > 25.0:
				_cam_look_cur = fp_look
				_cam_look_v = Vector3.ZERO
				_cam_roll_cur = fp_roll
				_cam.fov = 68.0 + fov_b * 0.85
				_cam_spring_init = true
			else:
				_cam_look_cur = _cam_look_cur.lerp(fp_look, 1.0 - exp(-h_fp * 14.0))
				_cam_roll_cur = lerpf(_cam_roll_cur, fp_roll, 1.0 - exp(-h_fp * 8.0))
				_cam.fov = lerpf(_cam.fov, 68.0 + fov_b * 0.85, 1.0 - exp(-h_fp * 6.5))
			if _cam.global_position.distance_to(_cam_look_cur) > 0.05:
				_cam.look_at(_cam_look_cur, Vector3.UP)
				if absf(_cam_roll_cur) > 0.0005:
					_cam.rotate_object_local(Vector3.FORWARD, _cam_roll_cur)
		GocCam.CHUONG_BO:
			if _chuong_bo != null:
				var p_cb: Vector3
				var look_cb: Vector3
				var fov_cb := 44.0
				match _goc_chuong_idx:
					1:
						# Cận cảnh đeo ách gỗ cong & móc cày bừa (đồng bộ OX_STAGE_Z = 5.95!)
						p_cb = _chuong_bo.to_global(Vector3(-4.6 + sin(_t * 0.30) * 0.45, 1.82, 7.6 + cos(_t * 0.30) * 0.70))
						look_cb = _chuong_bo.diem_ach_world().lerp(_chuong_bo.to_global(Vector3(0.2, 0.55, 3.9)), 0.36)
						fov_cb = 42.0
					2:
						# Theo chân nài bò kéo dây mũi dắt đôi bò đeo bừa ra sân đua
						var tam_cb := _chuong_bo.diem_tam_doi_bo_world()
						p_cb = _chuong_bo.to_global(Vector3(5.2, 1.65, _chuong_bo.to_local(tam_cb).z + 4.2))
						look_cb = tam_cb.lerp(_chuong_bo.diem_nai_dat_world(), 0.28)
						fov_cb = 40.0
					3:
						# Góc ấm cúng: bàn trà bo tròn, Ông Hai, trống Chhay-dăm, kệ trứng, cờ giải nhất, giàn mướp, lu bóng & bếp củi!
						p_cb = _chuong_bo.to_global(Vector3(7.6 + sin(_t * 0.24) * 0.50, 2.02, 8.4))
						look_cb = _chuong_bo.to_global(Vector3(5.3, 1.12, 3.1))
						fov_cb = 43.0
					4:
						# Góc hông trái chuồng: bê con thoáng rõ, bò vàng buộc dây thừng, xe bò nan hoa, cái cày cổ truyền, xe máy chở cỏ & gà vườn!
						p_cb = _chuong_bo.to_global(Vector3(-7.6 + sin(_t * 0.24) * 0.50, 2.28, 9.4))
						look_cb = _chuong_bo.to_global(Vector3(-4.5, 0.92, 2.8))
						fov_cb = 44.0
					_:
						var ang_c := 0.22 + sin(_t * 0.18) * 0.38
						p_cb = _chuong_bo.to_global(Vector3(sin(ang_c) * 11.8, 2.50, 4.4 + cos(ang_c) * 9.0))
						look_cb = _chuong_bo.to_global(Vector3(0.2, 1.32, 3.5))
				_cam_muot(p_cb, look_cb, fov_cb, 0.0, 5.2, dt)
		GocCam.THEO_DOI_BO:
			# Khi vừa vào game (màn hình MENU) -> nền 3D xoay nhẹ qua Khu Chuồng Bò Chuẩn Miền Tây, bảng tên nổi trọn phía trên khung Menu!
			if _luat != null and _luat.trang_thai == LuatDuaBo.TrangThai.MENU and _chuong_bo != null and not _chup_gameplay:
				var ang_m := 0.14 + sin(_t * 0.15) * 0.18
				var p_mn := _chuong_bo.to_global(Vector3(sin(ang_m) * 12.2, 2.55, 5.2 + cos(ang_m) * 10.4))
				_cam_muot(p_mn, _chuong_bo.to_global(Vector3(0.0, 0.20, 3.6)), 46.0, 0.0, 4.0, dt)
				return
			if _luat != null and _luat.dang_o_che_do_choi():
				var pl: DoiBo = _luat.lay_doi_nguoi_choi()
				var bua_n: Node3D = pl.cum_bua
				var bo_n: Node3D = pl.cum_bo
				var fwd_p: Vector3 = -bua_n.global_basis.z.normalized()
				var rt_p: Vector3 = bua_n.global_basis.x.normalized()
				# Khi kết thúc trận (KET_THUC): xoay mượt sang góc 3/4 phía trước-bên tôn vinh đôi bò chiến thắng!
				if _luat.trang_thai == LuatDuaBo.TrangThai.KET_THUC:
					var hero_p := bo_n.global_position + fwd_p * 5.2 + rt_p * 4.6 + Vector3(0.0, 1.95, 0.0)
					_cam_muot(hero_p, bo_n.global_position + Vector3(0.0, 0.95, 0.0), 50.0, 0.0, 5.0, dt)
					return
				# Chase Cam lò xo bậc 2 + góc lia đón cua + kéo lùi nhẹ theo tốc độ phi + rung xóc bùn thực!
				var shake := _luat.lay_rung_cam() + pl.do_lun_ranh_hien_tai * clampf(pl.v / 11.0, 0.0, 0.7) * 0.18
				var jolt := Vector3(sin(_t * 46.0), cos(_t * 53.0), 0.0) * (0.068 * shake)
				var speed_lag := clampf(pl.v * 0.075, 0.0, 0.85)
				var corner_lead := rt_p * clampf(pl.gia_toc_ngang * 0.22, -1.8, 1.8)
				var cam_p := bua_n.global_position - fwd_p * (5.55 + speed_lag) + rt_p * 0.90 + Vector3(0.0, 3.38, 0.0) + jolt
				_cam_muot(
					cam_p,
					bo_n.global_position + fwd_p * 5.4 + corner_lead + Vector3(0.0, 0.56, 0.0),
					52.0 + _luat.lay_fov_bonus(),
					clampf(-pl.gia_toc_ngang * 0.0085, -0.058, 0.058),
					10.5, dt
				)
				return
			# Góc Demo: thấp ngang mặt nước ruộng phía trước-lệch phải 2 đôi bò, thấy rõ phản chiếu & tia nắng
			var b1_pos: Vector3 = d1.cum_bo.global_position
			var b2_bua: Vector3 = d2.cum_bua.global_position
			var dir: Vector3 = -d1.cum_bo.global_transform.basis.z.normalized()
			var right: Vector3 = dir.cross(Vector3.UP).normalized()
			var center: Vector3 = b1_pos.lerp(b2_bua, 0.42)
			_cam_muot(b1_pos + dir * 5.8 + right * 5.2 + Vector3(0, 1.55, 0), center + Vector3(0, 1.02, 0), 52.0, 0.0, 5.5, dt)
		GocCam.TOAN_CANH:
			# Bay vòng toàn cảnh: sân đua, khán giả, hàng thốt nốt, chùa Khmer, Bảy Núi
			var ang := -0.65 + _t * 0.055
			_cam_muot(Vector3(cos(ang) * 98.0, 24.0, sin(ang) * 72.0), Vector3(0, 2.5, -18.0), 52.0, 0.0, 4.5, dt)
		GocCam.KHAN_DAI:
			_cam_muot(Vector3(12.0, 3.8, 41.0), d1.cum_bo.global_position.lerp(d2.cum_bo.global_position, 0.5) + Vector3(0, 1.1, 0), 48.0, 0.0, 6.0, dt)
		GocCam.BAY_TU_DO:
			_cam_spring_init = false
			_cam.rotation = Vector3(_pitch, _yaw, 0.0)
			var spd := 24.0 * (3.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
			var mv := Vector3.ZERO
			if Input.is_key_pressed(KEY_W): mv -= _cam.global_transform.basis.z
			if Input.is_key_pressed(KEY_S): mv += _cam.global_transform.basis.z
			if Input.is_key_pressed(KEY_A): mv -= _cam.global_transform.basis.x
			if Input.is_key_pressed(KEY_D): mv += _cam.global_transform.basis.x
			if Input.is_key_pressed(KEY_E): mv += Vector3.UP
			if Input.is_key_pressed(KEY_Q): mv -= Vector3.UP
			_cam.global_position += mv.normalized() * spd * dt
			_cam.global_position.y = maxf(_cam.global_position.y, _do_cao_dat(_cam.global_position.x, _cam.global_position.z) + 0.65)


func _xu_ly_chup_tu_dong() -> void:
	_dem_khung += 1
	if _chup_chuong_bo and _cutscene != null and _chuong_bo != null:
		# Chụp kiểm chứng 4 khung hình Chuồng Bò Miền Tây 1080p:
		# 1: Toàn cảnh chuồng bò + bảng tên + ăn cỏ | 2: Đeo ách gỗ & móc bừa | 3: Dắt bò kéo bừa ra sân | 4: Menu mở game trên nền Chuồng Bò!
		if _dem_khung < 230:
			_luat.an_tat_ca_ui_cutscene()
			if not _cutscene.dang_chay:
				_cutscene.khoa_thoi_gian_chup = true
				_cutscene.bat_dau(CutsceneDienAnh.Kieu.INTRO_TRAN_DAU, _luat.lay_doi_nguoi_choi(), _luat.lay_doi_ai(), 2, true, true)
				_cutscene.nhay_den_moc(1.35)
		if _dem_khung == 90 and not _da_chup.has(1):
			_da_chup[1] = true
			_luu_anh("01_chuong_bo_toan_canh.png")
			_cutscene.nhay_den_moc(4.75)
		elif _dem_khung == 160 and not _da_chup.has(2):
			_da_chup[2] = true
			_luu_anh("02_deo_ach_moc_bua.png")
			_cutscene.nhay_den_moc(7.85)
		elif _dem_khung == 230 and not _da_chup.has(3):
			_da_chup[3] = true
			_luu_anh("03_dat_bo_ra_san.png")
			_cutscene.khoa_thoi_gian_chup = false
			_cutscene.bo_qua()
			_luat.mo_menu()
			_chuong_bo.che_do_cutscene = true
			_chuong_bo.ap_dung_pha(0.62, 0.016)
			_cam.global_position = _chuong_bo.to_global(Vector3(3.2, 2.55, 15.6))
			_cam.fov = 46.0
			_cam.look_at(_chuong_bo.to_global(Vector3(0.0, 0.20, 3.6)), Vector3.UP)
		elif _dem_khung == 295 and not _da_chup.has(4):
			_da_chup[4] = true
			_luu_anh("04_menu_nen_chuong_bo.png")
			# Chụp thêm 2 góc tham quan Chuồng Bò chi tiết (Góc 4: Bê con, Xe bò nan hoa & Cày cổ | Góc 3: Bàn trà, Giàn mướp & Bếp cám!)
			_luat.vao_che_do_demo()
			_luat.an_tat_ca_ui_cutscene()
			_chuong_bo.che_do_cutscene = true
			_chuong_bo.ap_dung_pha(0.65, 0.016)
			_khoa_cam = true
			_cam.global_position = _chuong_bo.to_global(Vector3(-7.6, 2.28, 9.4))
			_cam.fov = 44.0
			_cam.look_at(_chuong_bo.to_global(Vector3(-4.5, 0.92, 2.8)), Vector3.UP)
		elif _dem_khung == 350 and not _da_chup.has(5):
			_da_chup[5] = true
			_luu_anh("05_goc_be_con_xe_bo.png")
			_cam.global_position = _chuong_bo.to_global(Vector3(7.6, 2.02, 8.4))
			_cam.fov = 43.0
			_cam.look_at(_chuong_bo.to_global(Vector3(5.3, 1.12, 3.1)), Vector3.UP)
		elif _dem_khung == 405 and not _da_chup.has(6):
			_da_chup[6] = true
			_luu_anh("06_goc_ban_tra_bep_cam.png")
			print("CHUP_CHUONGBO_XONG fps=%d dc=%d vram_mb=%.0f tris_k=%.0f" % [
				Engine.get_frames_per_second(),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / (1024.0 * 1024.0),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0
			])
			get_tree().quit()
		return
	if _chup_cutscene and _cutscene != null:
		# Luôn ẩn toàn bộ HUD gameplay khi đang chụp Cutscene (KHÔNG BAO GIỜ lọt HUD lên thanh Letterbox!)
		_luat.an_tat_ca_ui_cutscene()
		if not _cutscene.dang_chay:
			_cutscene.khoa_thoi_gian_chup = true
			_cutscene.bat_dau(CutsceneDienAnh.Kieu.INTRO_TRAN_DAU, _luat.lay_doi_nguoi_choi(), _luat.lay_doi_ai(), 2, true, true)
			_cutscene.nhay_den_moc(1.15)
		# Chế độ chụp kiểm chứng 4 khung hình Cutscene 1080p (khóa thời gian + chờ 70 khung GPU ổn định bokeh & phì hơi mũi trước mỗi ảnh!)
		if _dem_khung == 90 and not _da_chup.has(1):
			_da_chup[1] = true
			_luu_anh("01_cutscene_bo_dam_mong.png")
			_cutscene.nhay_den_moc(3.85)
		elif _dem_khung == 160 and not _da_chup.has(2):
			_da_chup[2] = true
			_luu_anh("02_cutscene_boss_closeup.png")
			_cutscene.nhay_den_moc(6.35)
		elif _dem_khung == 230 and not _da_chup.has(3):
			_da_chup[3] = true
			_luu_anh("03_cutscene_hero_closeup.png")
			_luat.an_tat_ca_ui_cutscene()
			_doi_bo[0].cho_xuat_phat = true
			_doi_bo[1].cho_xuat_phat = true
			_cutscene.bat_dau(CutsceneDienAnh.Kieu.OUTRO_CHIEN_THANG, _luat.lay_doi_nguoi_choi(), _luat.lay_doi_ai(), 2, true, true)
			_cutscene.nhay_den_moc(3.15)
		elif _dem_khung == 300 and not _da_chup.has(4):
			_da_chup[4] = true
			_luu_anh("04_cutscene_victory_closeup.png")
			print("CHUP_CUTSCENE_XONG fps=%d dc=%d vram_mb=%.0f tris_k=%.0f" % [
				Engine.get_frames_per_second(),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / (1024.0 * 1024.0),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0
			])
			get_tree().quit()
		return
	if _chup_gameplay:
		# Chế độ chụp kiểm chứng Gameplay 1080p (1: Chase Cam + HUD, 2: Menu Mùa giải & Đồ hoạ, 3: POV Nài Bò góc nhìn 1, 4: Bảng Chiến thắng)
		if _dem_khung == 110 and not _da_chup.has(1):
			_da_chup[1] = true
			_luu_anh("01_1080p_chase_hud.png")
			_luat.mo_menu()
		elif _dem_khung == 200 and not _da_chup.has(2):
			_da_chup[2] = true
			_luu_anh("02_1080p_menu_muagiai.png")
			_luat.vao_tran_chup_pov()
			goc_cam = GocCam.POV_NAI
		elif _dem_khung == 290 and not _da_chup.has(3):
			_da_chup[3] = true
			_luu_anh("03_1080p_pov_nai.png")
			goc_cam = GocCam.THEO_DOI_BO
			_luat._ket_thuc_tran(true, true)
			var pl_v: DoiBo = _luat.lay_doi_nguoi_choi()
			var fwd_v: Vector3 = -pl_v.cum_bua.global_basis.z.normalized()
			var rt_v: Vector3 = pl_v.cum_bua.global_basis.x.normalized()
			_cam.global_position = pl_v.cum_bo.global_position + fwd_v * 5.2 + rt_v * 4.6 + Vector3(0.0, 1.95, 0.0)
			_cam.look_at(pl_v.cum_bo.global_position + Vector3(0.0, 0.95, 0.0), Vector3.UP)
		elif _dem_khung == 380 and not _da_chup.has(4):
			_da_chup[4] = true
			_luu_anh("04_1080p_victory.png")
			print("CHUP_GAMEPLAY_XONG fps=%d dc=%d vram_mb=%.0f tris_k=%.0f" % [
				Engine.get_frames_per_second(),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / (1024.0 * 1024.0),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0
			])
			get_tree().quit()
		return
	# Đợi 130 khung (~2 giây ổn định hoàn toàn sau khởi động) để đo chính xác FPS thực ở mọi góc máy!
	if _dem_khung == 130 and not _da_chup.has(1):
		_da_chup[1] = true
		_luu_anh("01_can_canh_dua_bo.png")
		_khoa_cam = true
		goc_cam = GocCam.TOAN_CANH
		_cam.global_position = Vector3(62.0, 19.0, 68.0)
		_cam.look_at(Vector3(-8.0, 6.0, -45.0), Vector3.UP)
	elif _dem_khung == 165 and not _da_chup.has(2):
		_da_chup[2] = true
		_luu_anh("02_toan_canh_bay_nui.png")
		goc_cam = GocCam.BAY_TU_DO
		# Góc đường làng thoáng nhìn thẳng qua xóm nhà An Giang, cột điện & dây mảnh vào Cổng Tam Quan & Chùa Khmer (sạch viền khung!)
		_cam.global_position = Vector3(2.4, 6.2, -55.8)
		_cam.look_at(Vector3(-3.0, 5.2, -150.0), Vector3.UP)
	elif _dem_khung == 200 and not _da_chup.has(3):
		_da_chup[3] = true
		_luu_anh("03_xom_lang_chua_tia_nang.png")
		print("CHUP_XONG fps=%d vram_mb=%.0f tris_k=%.0f" % [
			Engine.get_frames_per_second(),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / (1024.0 * 1024.0),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0
		])
		get_tree().quit()


func _luu_anh(ten: String) -> void:
	DirAccess.make_dir_recursive_absolute(_thu_muc_chup)
	var img := get_viewport().get_texture().get_image()
	var path := _thu_muc_chup.path_join(ten)
	img.save_png(path)
	print("DA_LUU ", path, " fps=", Engine.get_frames_per_second(), " dc=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris_k=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0))
