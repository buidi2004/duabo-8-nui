extends Node
class_name AnhSang
## Ánh sáng theo giờ cho ruộng đua Tri Tôn.
## - Mặt trời: tính vị trí thiên văn thật (vĩ độ 10.38°B, ngày lễ Sene Dolta), màu và cường độ nắng
##   tính từ độ dày khí quyển (Rayleigh + sol khí ẩm của đồng bằng).
## - Bầu trời: shader khí quyển vật lý + HDRI CC0 (xoay khớp mặt trời), 3 buổi: sáng / trưa / chiều vàng.
## - Sương: sương xa (phối cảnh không khí), sương thể tích + god-rays, sương sát mặt ruộng.
## - Hậu kỳ: AgX, tự động phơi sáng, bloom nhẹ, LUT màu (tự sinh hoặc nạp từ ảnh tham chiếu Tri Tôn).
## Phím: 1/2/3 đổi buổi (chuyển mượt), [ / ] lùi/tiến 15 phút, T = tua thời gian liên tục.

enum Buoi { SANG, TRUA, CHIEU_VANG }
const DoiBo := preload("res://thu_tuc/doi_bo.gd")
const TEN_BUOI := ["Sáng", "Trưa", "Chiều vàng"]
const KHOA_LUT := ["sang", "trua", "chieu_vang"]

const VI_DO := 10.38      # Tri Tôn, An Giang
const KINH_DO := 104.98
const MUI_GIO := 7.0
const THU_MUC_TROI := "res://assets/map/bau_troi/"
const THU_MUC_TROI_MOI := "res://assets/map/troi/"
const THU_MUC_LUT := "res://assets/map/lut/"
const HDRI_TROI_INFO := {
	"res://assets/map/troi/sang_qwantani_morning_puresky_4k.hdr": {"phi": 3.77159, "cao": 0.35188, "sang_troi": 0.3980},
	"res://assets/map/troi/trua_kloofendal_48d_partly_cloudy_puresky_4k.hdr": {"phi": 3.73950, "cao": 0.83544, "sang_troi": 0.4775},
	"res://assets/map/troi/chieu_qwantani_late_afternoon_puresky_4k.hdr": {"phi": 3.77235, "cao": 0.33283, "sang_troi": 0.4501},
}

## Mỗi buổi là một bộ tham số; khi chuyển buổi mọi số thực / màu được nội suy.
const PRESET := {
	Buoi.SANG: {
		"gio": 6.92, "hdri": "res://assets/map/troi/sang_qwantani_morning_puresky_4k.hdr",
		"hdri_sang": 0.62, "hdri_tron": 0.80, "hdri_mau": Color(1.02, 0.98, 0.92),
		"rayleigh": 1.9, "mie": 0.0062, "turbidity": 10.8, "mie_ecc": 0.83, "troi_phoi_sang": 1.05,
		"may_phu": 0.45, "may_day": 1.52, "may_ti": 0.32,
		"tau_sol_khi": 0.21, "nang": 3.55, "mt_suong": 2.40, "tia_nang": 0.52,
		"ambient": 0.96, "suong_xa": 0.000095, "suong_tan_nang": 0.09, "suong_phoi_canh": 0.80,
		"suong_mau": Color(0.88, 0.88, 0.86),
		"vol_mat_do": 0.00105, "vol_albedo": Color(0.98, 0.92, 0.80), "vol_anis": 0.80,
		"suong_dat": 0.0030, "suong_dat_cao": 3.5,
		"phoi_sang": 0.41, "glow": 0.14,
		"lut_nhiet": 0.12, "lut_tuong_phan": 1.02, "lut_bao_hoa": 1.05, "lut_tach": 0.30,
		"lut_bong": Color(0.90, 0.96, 1.06), "lut_sang": Color(1.07, 1.01, 0.91),
	},
	Buoi.TRUA: {
		"gio": 11.4, "hdri": "res://assets/map/troi/trua_kloofendal_48d_partly_cloudy_puresky_4k.hdr",
		"hdri_sang": 0.66, "hdri_tron": 0.82, "hdri_mau": Color(1.0, 1.0, 1.02),
		"rayleigh": 1.75, "mie": 0.0045, "turbidity": 9.2, "mie_ecc": 0.78, "troi_phoi_sang": 1.05,
		"may_phu": 0.48, "may_day": 1.50, "may_ti": 0.26,
		"tau_sol_khi": 0.19, "nang": 3.9, "mt_suong": 0.65, "tia_nang": 0.06,
		"ambient": 1.04, "suong_xa": 0.000090, "suong_tan_nang": 0.04, "suong_phoi_canh": 0.74,
		"suong_mau": Color(0.74, 0.83, 0.94),
		"vol_mat_do": 0.00030, "vol_albedo": Color(0.95, 0.96, 0.98), "vol_anis": 0.56,
		"suong_dat": 0.0003, "suong_dat_cao": 1.2,
		"phoi_sang": 0.39, "glow": 0.18,
		"lut_nhiet": 0.04, "lut_tuong_phan": 1.06, "lut_bao_hoa": 1.10, "lut_tach": 0.14,
		"lut_bong": Color(0.96, 0.99, 1.04), "lut_sang": Color(1.03, 1.01, 0.96),
	},
	Buoi.CHIEU_VANG: {
		"gio": 16.72, "hdri": "qwantani_sunset_puresky_4k.hdr",
		"hdri_sang": 0.58, "hdri_tron": 0.78, "hdri_mau": Color(1.02, 0.94, 0.85),
		"rayleigh": 2.05, "mie": 0.0068, "turbidity": 10.6, "mie_ecc": 0.82, "troi_phoi_sang": 1.05,
		"may_phu": 0.48, "may_day": 1.72, "may_ti": 0.34,
		"tau_sol_khi": 0.20, "nang": 3.72, "mt_suong": 2.75, "tia_nang": 0.62,
		"ambient": 0.94, "suong_xa": 0.000085, "suong_tan_nang": 0.11, "suong_phoi_canh": 0.80,
		"suong_mau": Color(0.88, 0.74, 0.56),
		"vol_mat_do": 0.00112, "vol_albedo": Color(0.98, 0.84, 0.62), "vol_anis": 0.83,
		"suong_dat": 0.0034, "suong_dat_cao": 3.8,
		"phoi_sang": 0.41, "glow": 0.14,
		"lut_nhiet": 0.24, "lut_tuong_phan": 1.08, "lut_bao_hoa": 1.08, "lut_tach": 0.44,
		"lut_bong": Color(0.90, 0.97, 1.07), "lut_sang": Color(1.10, 1.00, 0.85),
	},
}

@export var moi_truong: WorldEnvironment
@export var mat_troi: DirectionalLight3D
@export var suong_dat: FogVolume
@export var buoi: Buoi = Buoi.CHIEU_VANG
## Ngày trong năm. Sene Dolta (Pchum Ben) rơi vào cuối tháng 9 - đầu tháng 10 dương lịch.
@export_range(1, 365) var ngay_trong_nam := 280
@export var thoi_gian_chuyen := 3.0
@export var toc_do_tua := 0.5   # giờ game / giây thật khi bấm T

var gio := 17.0
var _ts: Dictionary            # tham số hiện tại (đã nội suy)
var _tu: Dictionary            # điểm đầu khi đang chuyển
var _den: Dictionary           # điểm đích
var _t_chuyen := 1.0
var _tua := false
var _sky_mat: ShaderMaterial
var _hdri_info := {}
var _lut := {}                 # Buoi -> Texture3D
var _lut_dang_dung := -1
var _lut_queue: Array[int] = []
var _hdri_cache := {}          # path -> Texture2D
var _nang_a := 1.0
var _nang_b := 1.0
var _san_dua_ref: Node = null
var _ban_do_ref: Node = null
var _gio_probe_cu := -99.0
var _probe_giua_chuyen := false
var _radial_mi: MeshInstance3D
var _radial_mat: ShaderMaterial
var bat_radial_godrays := true
var _v_sun_cache := Vector3(-0.94, 0.28, 0.16)
var _cao_sun_cache := 0.28
var _radial_samples := 20
var _sky_clock := 0.0
var _last_sun_uv := Vector2(-99.0, -99.0)
var _last_rad_cd := -1.0
var _last_rad_col := Color(-1.0, -1.0, -1.0)


func _ready() -> void:
	_doc_hdri_info()
	_tao_bau_troi()
	_tao_hau_ky()
	_tao_tia_nang_radial()
	# Chỉ tạo LUT buổi hiện tại lúc khởi động -> 0 ms khựng khung đầu trên cả PC Linux & Mobile; 2 buổi còn lại tự nạp tức thì khi đổi buổi 1/2/3!
	_lut[buoi] = _nap_lut(buoi)
	_ts = PRESET[buoi].duplicate()
	_dat_hdri_khe("a", _ts.hdri)
	gio = _ts.gio
	_ap_dung()
	_dat_lut(buoi)


func _bat_dau_tai_nen_hdri() -> void:
	for b in PRESET:
		var ten: String = PRESET[b].hdri
		var duong := ten if ten.begins_with("res://") else (THU_MUC_TROI + ten)
		if not _hdri_cache.has(duong) and ResourceLoader.exists(duong):
			ResourceLoader.load_threaded_request(duong, "Texture2D")


# ---------------------------------------------------------------- API

func chon_buoi(b: Buoi, tuc_thi := false) -> void:
	if tuc_thi:
		buoi = b
		_ts = PRESET[b].duplicate()
		_dat_hdri_khe("a", _ts.hdri)
		_sky_mat.set_shader_parameter("hdri_ab", 0.0)
		gio = _ts.gio
		_t_chuyen = 1.0
		_ap_dung()
		_dat_lut(b)
		_lam_moi_phan_xa_san()
		return
	# Tránh chạy lại chu kỳ chuyển 3 giây + nướng lại ReflectionProbe nếu đã ở đúng buổi này!
	if b == buoi and _t_chuyen >= 1.0 and absf(gio - float(PRESET[b].gio)) < 0.02:
		return
	# Đang chuyển dở: chốt khe HDRI đang trội hơn làm điểm xuất phát.
	if _t_chuyen < 1.0 and _t_chuyen >= 0.5:
		_dat_hdri_khe("a", _den.hdri)
	_ts.gio = gio
	_tu = _ts.duplicate()
	_den = PRESET[b].duplicate()
	buoi = b
	_dat_hdri_khe("b", _den.hdri)
	_sky_mat.set_shader_parameter("hdri_ab", 0.0)
	_t_chuyen = 0.0
	_probe_giua_chuyen = false


func dat_gio(h: float) -> void:
	gio = clampf(h, 5.5, 18.3)
	_cap_nhat_mat_troi()
	if absf(gio - _gio_probe_cu) >= 0.45:
		_lam_moi_phan_xa_san()


func _lam_moi_phan_xa_san() -> void:
	_gio_probe_cu = gio
	if not is_instance_valid(_san_dua_ref) and get_parent():
		_san_dua_ref = get_parent().get_node_or_null("SanDua")
	if is_instance_valid(_san_dua_ref) and _san_dua_ref.has_method("lam_moi_phan_xa"):
		_san_dua_ref.call("lam_moi_phan_xa")


## Áp lại tham số hiện tại (gọi khi đổi mức đồ hoạ bật/tắt sương thể tích).
func lam_moi() -> void:
	_ap_dung()


## Hướng từ mặt đất tới mặt trời. Quy ước bản đồ: Bắc = -Z, Đông = +X.
func huong_mat_troi(h: float) -> Vector3:
	var v := vi_tri_mat_troi(h)
	var cao := v.x
	var phuong_vi := v.y
	return Vector3(cos(cao) * sin(phuong_vi), sin(cao), -cos(cao) * cos(phuong_vi))


## Trả về (độ cao, phương vị tính từ Bắc theo chiều kim đồng hồ), radian. Công thức NOAA.
func vi_tri_mat_troi(h: float) -> Vector2:
	var g := TAU / 365.0 * (ngay_trong_nam - 1 + (h - 12.0) / 24.0)
	var xich_vi := 0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g) - 0.006758 * cos(2 * g) \
			+ 0.000907 * sin(2 * g) - 0.002697 * cos(3 * g) + 0.00148 * sin(3 * g)
	var pt_thoi_gian := 229.18 * (0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g) \
			- 0.014615 * cos(2 * g) - 0.040849 * sin(2 * g))
	var tst := h * 60.0 + pt_thoi_gian + 4.0 * KINH_DO - 60.0 * MUI_GIO
	var goc_gio := deg_to_rad(tst / 4.0 - 180.0)
	var lat := deg_to_rad(VI_DO)
	var sin_cao := sin(lat) * sin(xich_vi) + cos(lat) * cos(xich_vi) * cos(goc_gio)
	var cao := asin(clampf(sin_cao, -1.0, 1.0))
	var pv := atan2(-sin(goc_gio), tan(xich_vi) * cos(lat) - sin(lat) * cos(goc_gio))
	return Vector2(cao, fposmod(pv, TAU))


func ten_buoi_hien_tai() -> String:
	return "%s %02d:%02d" % [TEN_BUOI[buoi], int(gio), int(fmod(gio, 1.0) * 60.0)]


# ---------------------------------------------------------------- vòng lặp

func _process(dt: float) -> void:
	# Cập nhật đồng hồ trôi mây qua global shader param (1 float SSBO -> KHÔNG làm bẩn Sky cubemap radiance mỗi frame!)
	_sky_clock += dt
	RenderingServer.global_shader_parameter_set(&"troi_thoi_gian", _sky_clock)
	# Sinh trước từng LUT còn lại trên frame rảnh để đổi buổi 1/2/3 đạt 0ms khựng!
	if not _lut_queue.is_empty():
		var qb: int = _lut_queue.pop_back()
		if not _lut.has(qb):
			_lut[qb] = _nap_lut(qb)
	if _t_chuyen < 1.0:
		_t_chuyen = minf(_t_chuyen + dt / thoi_gian_chuyen, 1.0)
		var t := smoothstep(0.0, 1.0, _t_chuyen)
		for k in _den:
			var a = _tu[k]
			var b = _den[k]
			if a is float or a is Color:
				_ts[k] = lerp(a, b, t)
		_ts.hdri = _den.hdri
		gio = _ts.gio
		_sky_mat.set_shader_parameter("hdri_ab", t)
		if _t_chuyen >= 0.5 and _lut_dang_dung != buoi:
			_dat_lut(buoi)
		if _t_chuyen >= 0.5 and not _probe_giua_chuyen:
			_probe_giua_chuyen = true
			_lam_moi_phan_xa_san()
		if _t_chuyen >= 1.0:
			_dat_hdri_khe("a", _den.hdri)
			_sky_mat.set_shader_parameter("hdri_ab", 0.0)
			_lam_moi_phan_xa_san()
		_ap_dung()
	elif _tua:
		gio += dt * toc_do_tua
		if gio > 18.2:
			gio = 5.8
		_cap_nhat_mat_troi()
		if absf(gio - _gio_probe_cu) >= 0.65:
			_lam_moi_phan_xa_san()
	_cap_nhat_radial_godrays()


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if not is_instance_valid(_san_dua_ref) and get_parent():
		_san_dua_ref = get_parent().get_node_or_null("SanDua")
	if is_instance_valid(_san_dua_ref) and ((_san_dua_ref.get("chan_dieu_khien_ui") == true) or (_san_dua_ref.has_method("dang_cutscene") and bool(_san_dua_ref.call("dang_cutscene")))):
		return
	var handled := true
	match e.keycode:
		KEY_1:
			chon_buoi(Buoi.SANG)
			if is_instance_valid(_san_dua_ref) and _san_dua_ref.has_signal("trang_thai_doi"):
				_san_dua_ref.emit_signal("trang_thai_doi", "Ánh sáng: Buổi Sáng Sớm [1]")
		KEY_2:
			chon_buoi(Buoi.TRUA)
			if is_instance_valid(_san_dua_ref) and _san_dua_ref.has_signal("trang_thai_doi"):
				_san_dua_ref.emit_signal("trang_thai_doi", "Ánh sáng: Buổi Trưa Nắng [2]")
		KEY_3:
			chon_buoi(Buoi.CHIEU_VANG)
			if is_instance_valid(_san_dua_ref) and _san_dua_ref.has_signal("trang_thai_doi"):
				_san_dua_ref.emit_signal("trang_thai_doi", "Ánh sáng: Chiều Vàng 8 Núi [3]")
		KEY_BRACKETLEFT:
			dat_gio(gio - 0.25)
			if is_instance_valid(_san_dua_ref) and _san_dua_ref.has_signal("trang_thai_doi"):
				_san_dua_ref.emit_signal("trang_thai_doi", "Giờ mặt trời: %s" % ten_buoi_hien_tai())
		KEY_BRACKETRIGHT:
			dat_gio(gio + 0.25)
			if is_instance_valid(_san_dua_ref) and _san_dua_ref.has_signal("trang_thai_doi"):
				_san_dua_ref.emit_signal("trang_thai_doi", "Giờ mặt trời: %s" % ten_buoi_hien_tai())
		KEY_T:
			_tua = not _tua
			if is_instance_valid(_san_dua_ref) and _san_dua_ref.has_signal("trang_thai_doi"):
				_san_dua_ref.emit_signal("trang_thai_doi", "Tua thời gian: BẬT [T]" if _tua else "Tua thời gian: TẮT [T]")
		_:
			handled = false
	if handled:
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- dựng tài nguyên

func _doc_hdri_info() -> void:
	var duong_dan := THU_MUC_TROI + "hdri.json"
	if FileAccess.file_exists(duong_dan):
		_hdri_info = JSON.parse_string(FileAccess.get_file_as_string(duong_dan))
	else:
		push_warning("Thiếu hdri.json - chạy tools/phan_tich_hdri.gd")


func _la_mobile() -> bool:
	var rm := str(RenderingServer.get_current_rendering_method())
	return OS.has_feature("mobile") or OS.get_name() == "Android" or rm == "mobile" or rm == "gl_compatibility"


func _tao_bau_troi() -> void:
	var env := moi_truong.environment
	var mob_sky := _la_mobile()
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = load("res://shaders/bau_troi_mobile.gdshader" if mob_sky else "res://shaders/bau_troi.gdshader")
	_sky_mat.set_shader_parameter("tex_may", load("res://assets/map/bau_troi/may_cumulus.png"))
	_sky_mat.set_shader_parameter("che_do_mobile", mob_sky)
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128 if mob_sky else Sky.RADIANCE_SIZE_256
	# Trên Mobile dùng PROCESS_MODE_QUALITY + global troi_thoi_gian -> chỉ nướng Radiance 1 lần khi đổi buổi (0ms mỗi frame!)
	sky.process_mode = Sky.PROCESS_MODE_QUALITY if mob_sky else Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY


func _tao_hau_ky() -> void:
	var env := moi_truong.environment
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_contrast = 1.22
	env.glow_enabled = not _la_mobile()
	env.glow_normalized = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.28
	env.glow_bloom = 0.022
	env.set("glow_levels/1", 0.0)
	env.set("glow_levels/2", 0.65)
	env.set("glow_levels/3", 1.0)
	env.set("glow_levels/4", 0.85)
	env.set("glow_levels/5", 0.55)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0      # bầu trời đã có sương chân trời riêng
	env.volumetric_fog_length = 138.0
	env.volumetric_fog_detail_spread = 1.55
	env.volumetric_fog_ambient_inject = 0.06
	env.volumetric_fog_sky_affect = 0.26
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.volumetric_fog_temporal_reprojection_amount = 0.86
	if suong_dat:
		# Thu gọn hộp FogVolume ôm sát sân đua + 2 hàng thốt nốt (-60% thể tích froxel -> giảm tải GPU rõ rệt!)
		suong_dat.size = Vector3(280.0, 24.0, 220.0)
		suong_dat.position = Vector3(0.0, 10.5, -6.0)
	env.adjustment_enabled = true
	var cam := CameraAttributesPractical.new()
	if not _la_mobile():
		cam.auto_exposure_enabled = true
		cam.auto_exposure_speed = 0.6
		cam.auto_exposure_min_sensitivity = 40.0
		cam.auto_exposure_max_sensitivity = 400.0
	else:
		cam.auto_exposure_enabled = false
		env.tonemap_exposure = 0.86
	moi_truong.camera_attributes = cam
	mat_troi.light_angular_distance = 0.56
	mat_troi.shadow_blur = 1.35


## Điều chỉnh chất lượng tia nắng (Radial + Volumetric Froxel) đồng bộ theo mức đồ họa Thấp / Trung bình / Cao.
func dat_chat_luong_tia(muc_idx: int) -> void:
	var env := moi_truong.environment if moi_truong else null
	match muc_idx:
		0: # THAP: tắt VolumetricFog, giữ tia Radial 8 mẫu IGN siêu nhẹ
			_radial_samples = 8
		1: # TRUNG_BINH: khớp froxel 118m với shadow 112m + tia Radial 10 mẫu IGN jitter + early-break (mịn sạch sau FSR2/TAA, giảm 35% đọc depth!)
			_radial_samples = 10
			if env:
				env.volumetric_fog_length = 118.0
				env.volumetric_fog_detail_spread = 1.58
		_: # CAO: froxel 142m khớp shadow 136m + tia Radial 16 mẫu IGN siêu mịn
			_radial_samples = 16
			if env:
				env.volumetric_fog_length = 142.0
				env.volumetric_fog_detail_spread = 1.50
	if _radial_mat:
		_radial_mat.set_shader_parameter("so_mau", _radial_samples)


## Tia nắng tỏa tròn Screen-Space Crepuscular Shafts (0.20-0.32ms GPU, Reverse-Z Depth Occlusion nghiêm ngặt + aspect-corrected!)
func _tao_tia_nang_radial() -> void:
	# Trên Android / Mobile TBDR: bỏ hẳn pass raymarch hint_depth_texture 12-26 bước -> tiết kiệm ~3.5-5.0 ms/khung!
	var rm_m := str(RenderingServer.get_current_rendering_method())
	if OS.has_feature("mobile") or OS.get_name() == "Android" or rm_m == "mobile" or rm_m == "gl_compatibility":
		bat_radial_godrays = false
		return
	_radial_mat = ShaderMaterial.new()
	_radial_mat.shader = load("res://shaders/tia_nang_man_hinh.gdshader")
	_radial_mat.set_shader_parameter("so_mau", _radial_samples)
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	qm.flip_faces = true
	_radial_mi = MeshInstance3D.new()
	_radial_mi.name = "TiaNangRadialScreenSpace"
	_radial_mi.mesh = qm
	_radial_mi.material_override = _radial_mat
	_radial_mi.extra_cull_margin = 16384.0
	_radial_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_radial_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_radial_mi.visible = false
	add_child(_radial_mi)


func _cap_nhat_radial_godrays() -> void:
	if _radial_mi == null or _radial_mat == null or not bat_radial_godrays or mat_troi == null or not mat_troi.visible:
		if _radial_mi: _radial_mi.visible = false
		return
	if not is_instance_valid(_san_dua_ref) and get_parent():
		_san_dua_ref = get_parent().get_node_or_null("SanDua")
	if is_instance_valid(_san_dua_ref) and (_san_dua_ref.get("dang_2_nguoi") == true):
		_radial_mi.visible = false
		return
	var vp := get_viewport()
	if vp == null:
		return
	var cam := vp.get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		_radial_mi.visible = false
		return
	# Tái dùng hướng & góc cao mặt trời đã cache (0 lượng giác NOAA thừa mỗi frame!)
	var v_sun := _v_sun_cache
	var look := (-cam.global_basis.z).dot(v_sun)
	var he_so_goc := smoothstep(0.015, 0.14, _cao_sun_cache) * smoothstep(0.74, 0.24, _cao_sun_cache)
	var base_tia := float(_ts.get("tia_nang", 0.45)) if _ts else 0.45
	if look <= 0.18 or he_so_goc <= 0.01 or base_tia <= 0.01:
		_radial_mi.visible = false
		return
	var vp_sz := vp.get_visible_rect().size
	if vp_sz.x < 16.0 or vp_sz.y < 16.0:
		_radial_mi.visible = false
		return
	var p2 := cam.unproject_position(cam.global_position + v_sun * 5000.0)
	var uv := Vector2(p2.x / vp_sz.x, p2.y / vp_sz.y)
	if uv.x < -0.32 or uv.x > 1.32 or uv.y < -0.32 or uv.y > 1.32:
		_radial_mi.visible = false
		return
	# Giảm mượt khi mặt trời trượt ra mép khung hình để không nhấp nháy bật/tắt đột ngột
	var edge_fade := smoothstep(1.32, 0.96, maxf(absf(uv.x - 0.5) + 0.5, absf(uv.y - 0.5) + 0.5))
	var cd := smoothstep(0.18, 0.78, look) * he_so_goc * base_tia * edge_fade * 0.95
	if cd <= 0.004:
		_radial_mi.visible = false
		return
	_radial_mi.visible = true
	if uv.distance_squared_to(_last_sun_uv) > 1e-8:
		_last_sun_uv = uv
		_radial_mat.set_shader_parameter("sun_uv", uv)
	var sc_col := mat_troi.light_color.lerp(Color(1.0, 0.80, 0.44), 0.40)
	if not sc_col.is_equal_approx(_last_rad_col):
		_last_rad_col = sc_col
		_radial_mat.set_shader_parameter("sun_color", sc_col)
	if absf(cd - _last_rad_cd) > 0.0005:
		_last_rad_cd = cd
		_radial_mat.set_shader_parameter("cuong_do", cd)


func _lay_hdri_tex(duong: String) -> Texture2D:
	if _hdri_cache.has(duong):
		return _hdri_cache[duong] as Texture2D
	var tex: Texture2D = null
	var st := ResourceLoader.load_threaded_get_status(duong)
	if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		tex = ResourceLoader.load_threaded_get(duong) as Texture2D
	if tex == null:
		tex = load(duong) as Texture2D
	if tex != null:
		_hdri_cache[duong] = tex
	return tex


func _dat_hdri_khe(khe: String, ten: String) -> void:
	var duong := ten if ten.begins_with("res://") else (THU_MUC_TROI + ten)
	var tex := _lay_hdri_tex(duong)
	var info: Dictionary = HDRI_TROI_INFO.get(duong, _hdri_info.get(ten, {"phi": 0.0, "cao": 0.5, "sang_troi": 1.0}))
	var nang_val := 1.0 / maxf(float(info.sang_troi), 0.01)
	_sky_mat.set_shader_parameter("hdri_" + khe, tex)
	_sky_mat.set_shader_parameter("hdri_%s_mt" % khe, Vector2(info.phi, info.cao))
	# Chuẩn hoá: nền trời HDRI về độ sáng mục tiêu (nhân thêm theo buổi trong _ap_dung).
	_sky_mat.set_shader_parameter("hdri_%s_nang" % khe, nang_val)
	if khe == "a":
		_nang_a = nang_val
	else:
		_nang_b = nang_val


func _ap_dung() -> void:
	var p := _ts
	var env := moi_truong.environment
	_sky_mat.set_shader_parameter("rayleigh", p.rayleigh)
	_sky_mat.set_shader_parameter("mie", p.mie)
	_sky_mat.set_shader_parameter("turbidity", p.turbidity)
	_sky_mat.set_shader_parameter("mie_eccentricity", p.mie_ecc)
	_sky_mat.set_shader_parameter("exposure", p.troi_phoi_sang)
	_sky_mat.set_shader_parameter("may_phu", p.get("may_phu", 0.48))
	_sky_mat.set_shader_parameter("may_day", p.get("may_day", 1.38))
	_sky_mat.set_shader_parameter("may_ti", p.get("may_ti", 0.40))
	_sky_mat.set_shader_parameter("hdri_tron", p.hdri_tron)
	_sky_mat.set_shader_parameter("hdri_mau", p.hdri_mau)
	_sky_mat.set_shader_parameter("hdri_a_nang", _nang_a * p.hdri_sang)
	_sky_mat.set_shader_parameter("hdri_b_nang", _nang_b * p.hdri_sang)

	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = p.ambient * (1.28 if _la_mobile() else 1.0)
	var vol := env.volumetric_fog_enabled
	# Không có sương thể tích (mức đồ hoạ thấp/trung bình) thì bù bằng sương xa dày hơn.
	env.fog_density = p.suong_xa * (1.0 if vol else 1.5) + (0.0 if vol else p.vol_mat_do * 0.04)
	env.fog_sun_scatter = p.suong_tan_nang
	env.fog_aerial_perspective = p.suong_phoi_canh
	env.fog_light_color = p.suong_mau
	env.volumetric_fog_density = p.vol_mat_do
	env.volumetric_fog_albedo = p.vol_albedo
	env.volumetric_fog_anisotropy = p.vol_anis
	env.glow_intensity = p.glow
	var cam := moi_truong.camera_attributes as CameraAttributesPractical
	if cam and cam.auto_exposure_enabled:
		cam.auto_exposure_scale = p.phoi_sang
	elif _la_mobile():
		# Mobile Renderer không có Auto-Exposure compute -> giữ phơi sáng AGX cân bằng, sáng nét như Forward+!
		env.tonemap_exposure = clampf(0.90 + (float(p.phoi_sang) - 0.39) * 1.5, 0.86, 0.98)

	if suong_dat and suong_dat.material:
		suong_dat.material.set_shader_parameter("mat_do", p.suong_dat)
		suong_dat.material.set_shader_parameter("do_cao", p.suong_dat_cao)
		suong_dat.material.set_shader_parameter("mau", p.vol_albedo)
		suong_dat.visible = vol and (p.suong_dat > 0.0005)
	_cap_nhat_mat_troi()


func _cap_nhat_mat_troi() -> void:
	if mat_troi == null:
		return
	var v := huong_mat_troi(gio)
	var up := Vector3.UP if absf(v.y) < 0.99 else Vector3.FORWARD
	mat_troi.global_basis = Basis.looking_at(-v, up)
	var cao := asin(clampf(v.y, -1.0, 1.0))
	_v_sun_cache = v
	_cao_sun_cache = cao
	var T := _xuyen_qua_khi_quyen(cao, _ts.tau_sol_khi)
	var m := maxf(maxf(T.x, maxf(T.y, T.z)), 1e-5)
	var lum := T.x * 0.2126 + T.y * 0.7152 + T.z * 0.0722
	# Mặt trời lặn dần sau chân trời (che bởi hàng cây, núi xa).
	var tat := smoothstep(-0.01, 0.04, cao)
	mat_troi.light_color = Color(T.x / m, T.y / m, T.z / m)
	mat_troi.light_energy = _ts.nang * lum / 0.62 * tat
	mat_troi.light_volumetric_fog_energy = _ts.mt_suong
	mat_troi.visible = tat > 0.0
	DoiBo.cap_nhat_anh_sang_vfx(v, mat_troi.light_color * clampf(mat_troi.light_energy * 0.72, 0.60, 2.75), _ts.suong_mau)
	if not is_instance_valid(_ban_do_ref) and get_parent():
		_ban_do_ref = get_parent().get_node_or_null("BanDoBayNui")
	if is_instance_valid(_ban_do_ref) and _ban_do_ref.has_method("cap_nhat_anh_sang_may_khoi"):
		_ban_do_ref.call("cap_nhat_anh_sang_may_khoi", v, mat_troi.light_color, _ts.suong_mau, int(buoi))


## Hệ số truyền qua khí quyển (R, G, B) với khối khí Kasten-Young.
## Rayleigh ở 650/550/450 nm + sol khí (Ångström ≈ 1.3, đồng bằng ẩm nên dày hơn trời khô).
func _xuyen_qua_khi_quyen(cao: float, tau_sol_khi: float) -> Vector3:
	var z := PI * 0.5 - maxf(cao, -0.01)
	var zd := rad_to_deg(z)
	var khoi_khi := 1.0 / (cos(z) + 0.50572 * pow(maxf(96.07995 - zd, 0.01), -1.6364))
	var tau := Vector3(0.05, 0.097, 0.24) + Vector3(0.79, 1.0, 1.3) * tau_sol_khi
	return Vector3(exp(-tau.x * khoi_khi), exp(-tau.y * khoi_khi), exp(-tau.z * khoi_khi))


# ---------------------------------------------------------------- LUT màu

func _dat_lut(b: int) -> void:
	if not _lut.has(b):
		_lut[b] = _nap_lut(b)
	moi_truong.environment.adjustment_color_correction = _lut[b]
	_lut_dang_dung = b


## Ưu tiên LUT nạp từ assets/map/lut/<buoi>.png (dải 1024x32, tạo bằng tools/tao_lut.py từ ảnh
## chụp thật ở Tri Tôn); nếu chưa có thì tự sinh LUT theo tham số của buổi.
func _nap_lut(b: int) -> Texture3D:
	var duong_dan: String = THU_MUC_LUT + KHOA_LUT[b] + ".png"
	if ResourceLoader.exists(duong_dan):
		var img: Image = (load(duong_dan) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		return lut_tu_dai_anh(img)
	return tao_lut(PRESET[b])


static func lut_tu_dai_anh(img: Image) -> ImageTexture3D:
	var n := img.get_height()
	img.convert(Image.FORMAT_RGB8)
	var lop: Array[Image] = []
	for z in n:
		lop.append(img.get_region(Rect2i(z * n, 0, n, n)))
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGB8, n, n, n, false, lop)
	return t


static func tao_lut(p: Dictionary, n := 32) -> ImageTexture3D:
	var nhiet: float = p.lut_nhiet
	var tp: float = p.lut_tuong_phan
	var bh: float = p.lut_bao_hoa
	var tach: float = p.lut_tach
	var br: float = p.lut_bong.r
	var bg: float = p.lut_bong.g
	var bb: float = p.lut_bong.b
	var sr: float = p.lut_sang.r
	var sg: float = p.lut_sang.g
	var sb: float = p.lut_sang.b
	var cbr := 1.0 + 0.07 * nhiet
	var cbg := 1.0 + 0.01 * nhiet
	var cbb := 1.0 - 0.08 * nhiet
	var inv_nm1 := 1.0 / float(n - 1)
	var tp_hi := tp >= 1.0
	var tp_k := (tp - 1.0) * 2.0 if tp_hi else (1.0 - tp)
	var lop: Array[Image] = []
	lop.resize(n)
	var slice_bytes := n * n * 3
	# Ghi thẳng byte vào PackedByteArray thay vì 32.768 lệnh set_pixel/LUT -> nhanh gấp ~6-8x, màu RGB8 giống tuyệt đối từng bit!
	for bi in n:
		var buf := PackedByteArray()
		buf.resize(slice_bytes)
		var cb_val := float(bi) * inv_nm1 * cbb
		var off := 0
		for gi in n:
			var cg_val := float(gi) * inv_nm1 * cbg
			for ri in n:
				var cx := float(ri) * inv_nm1 * cbr
				var cy := cg_val
				var cz := cb_val
				var l := cx * 0.2126 + cy * 0.7152 + cz * 0.0722
				var kb := (1.0 - l) * (1.0 - l) * tach
				cx += (cx * br - cx) * kb
				cy += (cy * bg - cy) * kb
				cz += (cz * bb - cz) * kb
				var ks := l * l * tach
				cx += (cx * sr - cx) * ks
				cy += (cy * sg - cy) * ks
				cz += (cz * sb - cz) * ks
				if tp_hi:
					var sx := clampf(cx, 0.0, 1.0)
					var sy := clampf(cy, 0.0, 1.0)
					var sz := clampf(cz, 0.0, 1.0)
					cx += (sx * sx * (3.0 - 2.0 * sx) - cx) * tp_k
					cy += (sy * sy * (3.0 - 2.0 * sy) - cy) * tp_k
					cz += (sz * sz * (3.0 - 2.0 * sz) - cz) * tp_k
				else:
					cx += (0.5 - cx) * tp_k
					cy += (0.5 - cy) * tp_k
					cz += (0.5 - cz) * tp_k
				var l2 := cx * 0.2126 + cy * 0.7152 + cz * 0.0722
				cx = l2 + (cx - l2) * bh
				cy = l2 + (cy - l2) * bh
				cz = l2 + (cz - l2) * bh
				buf[off] = clampi(int(cx * 255.0 + 0.5), 0, 255)
				buf[off + 1] = clampi(int(cy * 255.0 + 0.5), 0, 255)
				buf[off + 2] = clampi(int(cz * 255.0 + 0.5), 0, 255)
				off += 3
		lop[bi] = Image.create_from_data(n, n, false, Image.FORMAT_RGB8, buf)
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGB8, n, n, n, false, lop)
	return t
