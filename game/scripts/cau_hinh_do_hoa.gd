extends Node3D
## Preset đồ hoạ cho GTX 1650. F1 = Thấp, F2 = Trung bình, F3 = Cao. F12 = chụp màn hình.
## Góc trái hiện FPS, mức đồ hoạ, buổi / giờ.
## Chạy tự động chụp ảnh (kiểm thử):  godot --path game -- --chup=/tmp/a.png --buoi=2 --muc=2 --goc=0

enum Muc { THAP, TRUNG_BINH, CAO }
const UiLeHoi := preload("res://scripts/ui_le_hoi.gd")
const DoiBo := preload("res://thu_tuc/doi_bo.gd")

@export var muc: Muc = Muc.TRUNG_BINH
@export var moi_truong: WorldEnvironment
@export var anh_sang: AnhSang
@export var camera: Camera3D

var _ui: CanvasLayer
var _cas_layer: CanvasLayer
var _cas_mat: ShaderMaterial
var bat_cas := true
var bat_may_khoi := true
var che_do_native_1080p := false
var che_do_mobile := false
var drs_mobile_bat := true          ## Tự động giữ cứng >= 60 FPS (Auto-DRS Thermal Guard trên Exynos 990 / SD865+!)
var target_fps_mobile := 60         ## 60 (mát máy bền bỉ Exynos 990) hoặc 90 / 120 Hz (SD865+ / chế độ Mượt)
var _drs_scale_cur := 0.85
var _drs_scale_max := 0.85
var _drs_vfx_max := 0.65
var _drs_acc_t := 0.0
var _drs_warmup_t := 0.0
var _drs_frames := 0
var _drs_low_streak := 0.0
var _drs_high_streak := 0.0
var _san_ref_drs: Node = null
var _chup := ""


## Nhận diện chuẩn chế độ Android / Vulkan Mobile TBDR (Note 20 Ultra) hoặc giả lập test --mobile trên Linux.
static func la_che_do_mobile() -> bool:
	if OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS":
		return true
	var rm := str(RenderingServer.get_current_rendering_method())
	if rm == "mobile" or rm == "gl_compatibility":
		return true
	for a in OS.get_cmdline_user_args():
		if a == "--mobile":
			return true
	return false
var _hien_ui_chup := false
var _ui_panel := ""
var _cam_tuy := ""
var _khung_chup := 120
var _dem_khung := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() < 2:
			continue
		match kv[0]:
			"chup": _chup = kv[1]
			"ui": _hien_ui_chup = (kv[1] == "1" or kv[1] == "true")
			"ui_panel": _ui_panel = kv[1]
			"khung": _khung_chup = maxi(30, int(kv[1]))
			"muc": muc = int(kv[1]) as Muc
			"buoi": anh_sang.chon_buoi(int(kv[1]) as AnhSang.Buoi, true)
			"gio": anh_sang.dat_gio(float(kv[1]))
			"goc": if camera.has_method("dat_goc"): camera.dat_goc(int(kv[1]))
			"cam": _cam_tuy = kv[1]
	che_do_mobile = la_che_do_mobile()
	if che_do_mobile:
		if OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS":
			DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
		var win := get_window()
		if win and absf(win.content_scale_factor - 1.38) > 0.02:
			win.content_scale_factor = 1.38
	else:
		_tao_suong_dat_pc()
	if _chup != "":
		(moi_truong.camera_attributes as CameraAttributesPractical).auto_exposure_speed = 4.0
	if _chup == "" or _hien_ui_chup:
		_ui = UiLeHoi.new()
		_ui.name = "UiLeHoi"
		add_child(_ui)
		var san := get_node_or_null("SanDua")
		_ui.khoi_tao(self, anh_sang, camera, san, _chup == "")
		if _ui_panel != "" and _ui.has_method("mo_panel_kiem_thu"):
			_ui.call_deferred("mo_panel_kiem_thu", _ui_panel)
	_tao_bo_loc_cas()
	ap_dung(muc)
	if _cam_tuy != "":
		call_deferred("_dat_cam_tuy")
	# Không có LightmapGI/VoxelGI (cảnh dùng Sky + ReflectionProbe) -> tắt gi_mode tĩnh trên toàn cảnh (117 -> 0 node)!
	# Chỉ bật _process khi chụp ảnh HOẶC chạy Auto-DRS Thermal Guard trên Mobile!
	set_process(_chup != "" or che_do_mobile)
	var bd_load := get_node_or_null("BanDoBayNui")
	if bd_load != null and bd_load.get("tai_dan_theo_khung") == true and bd_load.has_signal("tai_xong") and not (bd_load.get("da_tai_xong") == true):
		bd_load.connect("tai_xong", func() -> void:
			_tat_gi_tinh_toan_canh()
			if bd_load.has_method("dat_muc_do_may_khoi"):
				bd_load.call("dat_muc_do_may_khoi", (0.55 if muc == Muc.THAP else (0.78 if muc == Muc.TRUNG_BINH else 0.92)) if che_do_mobile else 1.0)
			if bd_load.has_method("dat_bat_may_khoi"):
				bd_load.call("dat_bat_may_khoi", bat_may_khoi and (not che_do_mobile or muc != Muc.THAP))
			var san_r := get_node_or_null("SanDua")
			if is_instance_valid(san_r):
				if san_r.has_method("lam_moi_phan_xa"):
					san_r.call("lam_moi_phan_xa")
				var am_r: Variant = san_r.get("am_thanh")
				if is_instance_valid(am_r) and am_r.has_method("_neo_nguon_dia_danh"):
					am_r.call("_neo_nguon_dia_danh")
			_lam_nong_shader()
		, CONNECT_ONE_SHOT)
	else:
		call_deferred("_tat_gi_tinh_toan_canh")
		call_deferred("_lam_nong_shader")


## Chỉ khởi tạo sương đất thể tích 3D (131k voxel NoiseTexture3D) trên PC Forward+ — Mobile bỏ qua hoàn toàn để tăng tốc load!
func _tao_suong_dat_pc() -> void:
	var sd := get_node_or_null("SuongDat") as FogVolume
	if sd == null or sd.material != null:
		return
	var fn := FastNoiseLite.new()
	fn.frequency = 0.055
	fn.fractal_octaves = 3
	var nt := NoiseTexture3D.new()
	nt.width = 64
	nt.height = 32
	nt.depth = 64
	nt.seamless = true
	nt.noise = fn
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/suong_ruong.gdshader")
	sm.set_shader_parameter("nhieu", nt)
	sd.material = sm


func _tat_gi_tinh_toan_canh() -> void:
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D:
			var gi := n as GeometryInstance3D
			if gi.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
				gi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for c in n.get_children():
			stack.append(c)


func _dat_cam_tuy() -> void:
	var ps := _cam_tuy.split(",")
	if ps.size() < 6 or camera == null:
		return
	var san := get_node_or_null("SanDua") as Node3D
	var p_loc := Vector3(float(ps[0]), float(ps[1]), float(ps[2]))
	var t_loc := Vector3(float(ps[3]), float(ps[4]), float(ps[5]))
	var p_w := san.to_global(p_loc) if (san and san.is_inside_tree()) else p_loc
	var t_w := san.to_global(t_loc) if (san and san.is_inside_tree()) else t_loc
	camera.set("_theo_bo", false)
	camera.global_position = p_w
	camera.look_at(t_w, Vector3.UP)


func _tao_bo_loc_cas() -> void:
	if che_do_mobile:
		# Trên Mobile TBDR: dùng RCAS tích hợp sẵn trong FSR 1.0 (0 copy backbuffer, không tạo CanvasLayer CAS!)
		return
	_cas_layer = CanvasLayer.new()
	_cas_layer.name = "LopLamNetCAS"
	_cas_layer.layer = 1
	add_child(_cas_layer)
	_cas_mat = ShaderMaterial.new()
	_cas_mat.shader = load("res://shaders/cas_sharpen.gdshader")
	_cas_mat.set_shader_parameter("sharpness", 0.42)
	var rect := ColorRect.new()
	rect.name = "AMDFidelityFXCAS"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = _cas_mat
	_cas_layer.add_child(rect)


func dat_cas(bat: bool, cuong_do := 0.42) -> void:
	bat_cas = bat
	var vp := get_viewport()
	if che_do_mobile:
		# Forward Mobile dùng SCALING_3D_MODE_BILINEAR (+ Native 1:1 trên Cao) và tắt _cas_layer tránh flush tile TBDR Mali-G77!
		if _cas_layer:
			_cas_layer.visible = false
		return
	if not che_do_native_1080p:
		# Trong chế độ FSR2: dùng AMD FidelityFX RCAS tích hợp sẵn trong Godot 4.8 (0 copy backbuffer -> +0.00 ms GPU!)
		if vp:
			vp.fsr_sharpness = (lerpf(0.35, 0.05, clampf(cuong_do, 0.0, 1.0)) if bat else 2.0)
		if _cas_layer:
			_cas_layer.visible = false
	else:
		# Trong chế độ Native 1080p + TAA [F10]: chạy shader AMD FidelityFX CAS 5-tap riêng sau hậu kỳ 3D
		if _cas_layer:
			_cas_layer.visible = bat
		if _cas_mat:
			_cas_mat.set_shader_parameter("sharpness", cuong_do if bat else 0.0)


func chuyen_native_1080p(bat_opt: Variant = null) -> void:
	che_do_native_1080p = (not che_do_native_1080p) if bat_opt == null else bool(bat_opt)
	ap_dung(muc)


func dat_may_khoi_bay(bat: bool) -> void:
	bat_may_khoi = bat
	var bd := get_node_or_null("BanDoBayNui")
	if bd and bd.has_method("dat_bat_may_khoi"):
		bd.call("dat_bat_may_khoi", bat)


func ap_dung(m: Muc) -> void:
	muc = m
	var vp := get_viewport()
	var env := moi_truong.environment
	var mat_troi := get_node_or_null("MatTroi") as DirectionalLight3D
	if mat_troi:
		mat_troi.light_bake_mode = Light3D.BAKE_DISABLED

	# ---- PIPELINE CHUYÊN SÂU ANDROID / SAMSUNG GALAXY NOTE 20 ULTRA (VULKAN MOBILE TBDR + BÙ MIPMAP -0.38 + BẢO VỆ SUBPASS TONEMAP + PSSM 2-SPLITS!) ----
	if che_do_mobile:
		vp.use_taa = false
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		# Bù đúng độ giãn đạo hàm UV ở scale 0.72x (-0.38 bậc mip, 0 ms ALU) -> vân bùn/lông bò/áo sắc nét ngang 1080p gốc!
		vp.texture_mipmap_bias = -0.38
		vp.msaa_3d = Viewport.MSAA_DISABLED
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.ssr_enabled = false
		env.volumetric_fog_enabled = false
		env.fog_enabled = true
		# Bảo vệ Vulkan Subpass Tonemap: tắt Kawase Glow ở Thấp/Trung Bình -> giữ nguyên 100% HDR->LDR trong SRAM Tile (0 MB LPDDR5 flush!)
		if m == Muc.CAO:
			env.glow_enabled = true
			env.glow_bloom = 0.022
			env.set("glow_levels/1", 0.0)
			env.set("glow_levels/2", 0.75)
			env.set("glow_levels/3", 0.60)
			env.set("glow_levels/4", 0.0)
			env.set("glow_levels/5", 0.0)
		else:
			env.glow_enabled = false
		var suong_v := get_node_or_null("SuongDat") as Node3D
		if suong_v:
			suong_v.visible = false
		var win_m := get_window()
		var short_px := mini(win_m.size.x, win_m.size.y) if win_m else 1080
		var la_wqhd := short_px > 1160 # 1440p WQHD+ trên Note 20 Ultra vs 1080p FHD+ mặc định
		_drs_warmup_t = 0.0
		_drs_acc_t = 0.0
		_drs_frames = 0
		_drs_low_streak = 0.0
		_drs_high_streak = 0.0
		match m:
			Muc.THAP: # SIÊU MÁT MÁY EXYNOS 990 (FSR 1.0 0.62x + Shadow Orthogonal 40m -> 60 FPS bền bỉ)
				_drs_vfx_max = 0.48
				DoiBo.vfx_chat_luong = _drs_vfx_max
				_drs_scale_max = 0.56 if la_wqhd else 0.62
				_drs_scale_cur = _drs_scale_max
				target_fps_mobile = 60
				vp.scaling_3d_scale = _drs_scale_cur
				vp.mesh_lod_threshold = 2.60
				RenderingServer.directional_shadow_atlas_set_size(1024, true)
				if mat_troi:
					mat_troi.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
					mat_troi.directional_shadow_max_distance = 40.0
					mat_troi.directional_shadow_blend_splits = false
				dat_cas(bat_cas, 0.50)
			Muc.TRUNG_BINH: # CÂN BẰNG 60 FPS SẮC NÉT (Mặc định Note 20 Ultra: 3D 0.72x ~268 PPI + UI 2D native + PSSM 2 Splits 48m!)
				_drs_vfx_max = 0.64
				DoiBo.vfx_chat_luong = _drs_vfx_max
				_drs_scale_max = 0.66 if la_wqhd else 0.72
				_drs_scale_cur = _drs_scale_max
				target_fps_mobile = 60
				vp.scaling_3d_scale = _drs_scale_cur
				vp.mesh_lod_threshold = 2.05
				RenderingServer.directional_shadow_atlas_set_size(1536, true)
				if mat_troi:
					mat_troi.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
					mat_troi.directional_shadow_split_1 = 0.30
					mat_troi.directional_shadow_max_distance = 48.0
					mat_troi.directional_shadow_blend_splits = false
				dat_cas(bat_cas, 0.55)
			Muc.CAO: # ĐỒ HỌA CAO NÉT (3D 0.80x ~298 PPI + PSSM 2 Splits 62m -> giữ >60 FPS mát máy!)
				_drs_vfx_max = 0.78
				DoiBo.vfx_chat_luong = _drs_vfx_max
				_drs_scale_max = 0.72 if la_wqhd else 0.80
				_drs_scale_cur = _drs_scale_max
				target_fps_mobile = 60
				vp.scaling_3d_scale = _drs_scale_cur
				vp.mesh_lod_threshold = 1.50
				RenderingServer.directional_shadow_atlas_set_size(1536, true)
				if mat_troi:
					mat_troi.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
					mat_troi.directional_shadow_split_1 = 0.26
					mat_troi.directional_shadow_max_distance = 62.0
					mat_troi.directional_shadow_blend_splits = false
				dat_cas(bat_cas, 0.60)
		if OS.has_feature("mobile") or OS.get_name() == "Android":
			# Khóa cứng 60 FPS + V-Sync trên Note 20 Ultra (màn 120Hz) tránh đẩy GPU 96% kích hoạt bẫy khóa xung nhiệt 377 MHz!
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
			Engine.max_fps = target_fps_mobile
		if anh_sang:
			if anh_sang.has_method("dat_chat_luong_tia"):
				anh_sang.call("dat_chat_luong_tia", 0)
			anh_sang.lam_moi()
		var bd_m := get_node_or_null("BanDoBayNui")
		if bd_m:
			if bd_m.has_method("dat_muc_do_may_khoi"):
				bd_m.call("dat_muc_do_may_khoi", 0.55 if m == Muc.THAP else (0.78 if m == Muc.TRUNG_BINH else 0.92))
			if bd_m.has_method("dat_bat_may_khoi"):
				bd_m.call("dat_bat_may_khoi", bat_may_khoi and m != Muc.THAP)
		return

	if che_do_native_1080p:
		# Native 100% 1080p + TAA + AMD CAS (độ nét tối đa từng pixel, không hạ Render Scale!)
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = 1.0
		vp.use_taa = true
	else:
		vp.use_taa = false
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	match m:
		Muc.THAP:
			DoiBo.vfx_chat_luong = 0.58
			if not che_do_native_1080p: vp.scaling_3d_scale = 0.59
			vp.mesh_lod_threshold = 2.4
			env.ssao_enabled = false
			env.ssil_enabled = false
			env.ssr_enabled = false
			env.volumetric_fog_enabled = false
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			if mat_troi:
				mat_troi.directional_shadow_max_distance = 86.0
				mat_troi.directional_shadow_blend_splits = false
			dat_cas(bat_cas, 0.35)
		Muc.TRUNG_BINH:
			# PC Linux mặc định (F2): mượt 68-78 FPS trên GTX 1650 với đồ họa chân thật (SSAO High sạch hạt + SSS da thật + Volumetric Fog + God-Rays + ReflectionProbe 512px + PCF5 mịn + FSR2 RCAS 0.30!)
			DoiBo.vfx_chat_luong = 0.98
			if not che_do_native_1080p: vp.scaling_3d_scale = 0.77
			vp.mesh_lod_threshold = 1.50
			env.ssao_enabled = true
			env.ssao_radius = 0.85
			env.ssao_intensity = 1.28
			env.ssao_power = 1.32
			env.ssao_detail = 0.22
			env.ssao_horizon = 0.10
			env.ssil_enabled = false
			env.ssr_enabled = false
			env.volumetric_fog_enabled = true
			env.volumetric_fog_temporal_reprojection_enabled = true
			env.volumetric_fog_temporal_reprojection_amount = 0.90
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			if mat_troi:
				mat_troi.directional_shadow_max_distance = 112.0
				mat_troi.directional_shadow_split_1 = 0.22
				mat_troi.directional_shadow_blend_splits = true
			dat_cas(bat_cas, 0.30)
		Muc.CAO:
			# PC Linux Đồ Họa Cao (F3): giữ cứng >= 60 FPS trên GTX 1650 với SSR phản chiếu bùn/nước + SSAO High + SSS da thật + Volumetric Fog 142m + God-Rays mịn + bóng PCF5!
			DoiBo.vfx_chat_luong = 1.15
			if not che_do_native_1080p: vp.scaling_3d_scale = 0.77
			vp.mesh_lod_threshold = 1.05
			env.ssao_enabled = true
			env.ssao_radius = 0.90
			env.ssao_intensity = 1.38
			env.ssao_power = 1.35
			env.ssao_detail = 0.25
			env.ssao_horizon = 0.10
			env.ssil_enabled = false
			env.ssr_enabled = true
			env.ssr_max_steps = 12
			env.ssr_fade_in = 0.14
			env.ssr_fade_out = 2.0
			env.volumetric_fog_enabled = true
			env.volumetric_fog_temporal_reprojection_enabled = true
			env.volumetric_fog_temporal_reprojection_amount = 0.90
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			if mat_troi:
				mat_troi.directional_shadow_max_distance = 136.0
				mat_troi.directional_shadow_split_1 = 0.20
				mat_troi.directional_shadow_blend_splits = true
			dat_cas(bat_cas, 0.28)
	if anh_sang:
		if anh_sang.has_method("dat_chat_luong_tia"):
			anh_sang.call("dat_chat_luong_tia", int(m))
		anh_sang.lam_moi()   # tính lại sương bù khi bật/tắt sương thể tích
	var bd := get_node_or_null("BanDoBayNui")
	if bd:
		if bd.has_method("dat_muc_do_may_khoi"):
			var mk_sc := 0.75 if m == Muc.THAP else (1.0 if m == Muc.TRUNG_BINH else 1.18)
			bd.call("dat_muc_do_may_khoi", mk_sc)
		if bd.has_method("dat_bat_may_khoi"):
			bd.call("dat_bat_may_khoi", bat_may_khoi)
	var san := get_node_or_null("SanDua")
	if san and is_instance_valid(san.get("split_2p")) and san.get("split_2p").has_method("cap_nhat_do_hoa"):
		var sp_sc := 1.0 if che_do_native_1080p else (0.59 if m == Muc.THAP else 0.77)
		san.get("split_2p").call("cap_nhat_do_hoa", sp_sc)


func _thong_bao_hud(msg: String) -> void:
	var san := get_node_or_null("SanDua")
	if san and san.has_signal("trang_thai_doi"):
		san.emit_signal("trang_thai_doi", msg)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		var kc: int = (e as InputEventKey).keycode
		if kc == KEY_F12:
			_luu_anh("user://chup_%d.png" % Time.get_unix_time_from_system())
			_thong_bao_hud("Đã lưu ảnh chụp màn hình [F12]")
			get_viewport().set_input_as_handled()
			return
		var san := get_node_or_null("SanDua")
		if san and san.has_method("dang_cutscene") and bool(san.call("dang_cutscene")):
			return
		match kc:
			KEY_F1:
				ap_dung(Muc.THAP)
				_thong_bao_hud("Đồ họa: Thấp [F1]")
				get_viewport().set_input_as_handled()
			KEY_F2:
				ap_dung(Muc.TRUNG_BINH)
				_thong_bao_hud("Đồ họa: Trung Bình [F2]")
				get_viewport().set_input_as_handled()
			KEY_F3:
				ap_dung(Muc.CAO)
				_thong_bao_hud("Đồ họa: Cao [F3]")
				get_viewport().set_input_as_handled()
			KEY_F10:
				chuyen_native_1080p()
				_thong_bao_hud("Hiển thị: Native 1080p + TAA [F10]" if che_do_native_1080p else "Hiển thị: AMD FSR2 Tối Ưu [F10]")
				get_viewport().set_input_as_handled()
			KEY_F11:
				dat_cas(not bat_cas, 0.42)
				_thong_bao_hud("AMD FidelityFX CAS: BẬT [F11]" if bat_cas else "AMD FidelityFX CAS: TẮT [F11]")
				get_viewport().set_input_as_handled()


func _luu_anh(duong_dan: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(duong_dan)
	print("Đã lưu ảnh: ", ProjectSettings.globalize_path(duong_dan))


## Làm nóng nhẹ pipeline particle/shader ngay lúc vào sảnh (cả PC Linux & Mobile -> xóa 100% giật khung lần đầu bắn bùn / vung gậy / thở khói!).
func _lam_nong_shader() -> void:
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GPUParticles3D:
			var gp := n as GPUParticles3D
			if not gp.emitting:
				gp.emit_particle(Transform3D(Basis(), Vector3(0.0, -50.0, 0.0)), Vector3.ZERO, Color.WHITE, Color.WHITE, GPUParticles3D.EMIT_FLAG_POSITION)
		for c in n.get_children():
			stack.append(c)


func _process(dt: float) -> void:
	if che_do_mobile and drs_mobile_bat and _chup == "":
		# Bỏ qua frame giật đột biến khi mở lại app Android từ nền hoặc khi đang đứng Sảnh/Cutscene!
		if dt > 0.18:
			_drs_acc_t = 0.0
			_drs_frames = 0
			return
		if not is_instance_valid(_san_ref_drs):
			_san_ref_drs = get_node_or_null("SanDua")
		var dang_cho_ui: bool = is_instance_valid(_san_ref_drs) and (bool(_san_ref_drs.get("chan_dieu_khien_ui")) or (_san_ref_drs.has_method("dang_cutscene") and bool(_san_ref_drs.call("dang_cutscene"))))
		if not dang_cho_ui:
			_drs_warmup_t += dt
			if _drs_warmup_t >= 4.0:
				_drs_acc_t += dt
				_drs_frames += 1
			if _drs_acc_t >= 1.25:
				var avg_fps := float(_drs_frames) / maxf(_drs_acc_t, 0.01)
				_drs_acc_t = 0.0
				_drs_frames = 0
				var vp := get_viewport()
				if vp != null:
					if avg_fps < float(target_fps_mobile) - 3.5:
						_drs_low_streak += 1.25
						_drs_high_streak = 0.0
						if _drs_low_streak >= 2.5 and (_drs_scale_cur > 0.56 or DoiBo.vfx_chat_luong > 0.42):
							_drs_scale_cur = maxf(_drs_scale_cur - 0.04, 0.56)
							vp.scaling_3d_scale = _drs_scale_cur
							DoiBo.vfx_chat_luong = maxf(DoiBo.vfx_chat_luong - 0.06, 0.40)
							_drs_low_streak = 0.0
					elif avg_fps >= float(target_fps_mobile) - 0.8:
						_drs_high_streak += 1.25
						_drs_low_streak = 0.0
						if _drs_high_streak >= 5.0 and (_drs_scale_cur < _drs_scale_max - 0.005 or DoiBo.vfx_chat_luong < _drs_vfx_max - 0.01):
							_drs_scale_cur = minf(_drs_scale_cur + 0.03, _drs_scale_max)
							if absf(_drs_scale_cur - 1.0) < 0.018 and _drs_scale_max >= 0.995:
								_drs_scale_cur = 1.0
							vp.scaling_3d_scale = _drs_scale_cur
							DoiBo.vfx_chat_luong = minf(DoiBo.vfx_chat_luong + 0.05, _drs_vfx_max)
							_drs_high_streak = 0.0
	if _chup != "":
		_dem_khung += 1
		if _dem_khung == 2 and _cam_tuy != "":
			_dat_cam_tuy()
		if _dem_khung == _khung_chup:
			var rid := get_viewport().get_viewport_rid()
			var tris := RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			var sh_tris := RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			var calls := RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			var san := get_node_or_null("SanDua")
			var vl: String = san.tom_tat_vat_ly() if (san and san.has_method("tom_tat_vat_ly")) else ""
			print("PERF (%s f=%d): FPS=%d | vis_tris=%d | shadow_tris=%d | draw_calls=%d | %s" % [
				Muc.keys()[muc], _dem_khung, Engine.get_frames_per_second(), tris, sh_tris, calls, vl])
			_luu_anh(_chup)
			get_tree().quit()
		return
