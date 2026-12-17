extends Node
## Bộ Đạo Diễn In-Engine Real-time Cutscene kiểu Black Myth: Wukong cho "ĐUA BÒ BẢY NÚI – AN GIANG".
## - Dựng hình thời gian thực 100% bằng chính model 3D, trang phục, bùn bám & ánh sáng đang chơi (0 video MP4!).
## - Khóa góc máy đạo diễn (85mm portrait close-up + dolly thấp sát mặt nước + quỹ đạo chiến thắng) kèm DoF xoá phông
##   và đèn portrait catchlight tạo đốm sáng trong mắt (tự tắt ngay khi hết cutscene để giữ >=60 FPS GTX 1650!).
## - Diễn hoạt cận mặt Nài Bò trên 8 GPU FACS Blend Shapes (mắt chớp bất đối xứng, đảo tròng mắt nhìn ống kính,
##   nhíu mày, nhếch mép, gầm thét + lip-sync thủ tục theo âm tiết phụ đề thoại!).
## - Diễn hoạt Đôi Bò Bos indicus 35 xương: dậm móng sục bùn, cúi sừng hất đầu thị uy, ép tai, quất đuôi & phì hơi mũi!

const DoiBo := preload("res://thu_tuc/doi_bo.gd")
const AmThanh := preload("res://thu_tuc/am_thanh_le_hoi.gd")
const ChuongBo := preload("res://thu_tuc/chuong_bo_mien_tay.gd")

signal cutscene_ket_thuc(kieu: int)

enum Kieu { KHONG, INTRO_TRAN_DAU, VONG_THA_MINI, OUTRO_CHIEN_THANG }

# Danh hiệu & lời thách đấu kiểu "Boss Intro" Black Myth: Wukong theo 3 vòng Mùa Giải Sene Dolta
const BOSS_INFO := [
	{
		"ten": "ÚT TÈO XÓM MÈO",
		"danh_hieu": "Nài Bò Trẻ Xóm Mèo Trắng · Tứ Kết Hội Làng",
		"thoai_boss": "“Ruộng sình hôm nay sâu lắm đó anh bạn — coi chừng trật bừa ngay khúc cua đầu!”",
		"thoai_hero": "“Cứ giữ chắc dây cương đi! Chưa qua Vòng Thả chưa biết đôi nào chạm bừa đâu!”",
	},
	{
		"ten": "CHÚ SÁU MIÊU TIÊN",
		"danh_hieu": "Lão Nài Sình Lầy 8 Núi · Bán Kết Sương Tiên",
		"thoai_boss": "“Mười mùa Lễ Hội 8 Núi rồi, chưa đôi bò nào qua nổi vũng nước Chùa Miêu Tiên của tui!”",
		"thoai_hero": "“Hôm nay đôi bò của tôi sẽ viết lại truyền thuyết ngay trên sân bùn Tỉnh Mèo này!”",
	},
	{
		"ten": "ÔNG TƯ BÁT SƠN",
		"danh_hieu": "Đương Kim Vô Địch 8 Núi · Chung Kết Tranh Cúp",
		"thoai_boss": "“Nghe tiếng trống Hội 8 Núi chưa? Chạm nổi bừa đôi bò này rồi hẵng mơ Cúp Bát Sơn!”",
		"thoai_hero": "“Nổ trống đi! Hết Vòng Hô sang Vòng Thả — tôi quyết chạm bừa ngay trước mặt khán đài!”",
	},
]

var dang_chay := false
var khoa_thoi_gian_chup := false
var kieu_hien_tai: Kieu = Kieu.KHONG
var _t := 0.0
var _thoi_luong := 7.6
var _vong_idx := 0
var _nguoi_choi_thang := true
var _do_cham_bua := false
var _shot_cu := -1

var _cam: Camera3D
var _cam_attr: CameraAttributesPractical
var _d_dan: DoiBo
var _d_duoi: DoiBo
var _pl: DoiBo
var _ai: DoiBo
var _am_thanh: Node
var _chuong: ChuongBo

# Ánh sáng portrait catchlight (chỉ bật ở góc cận mặt, KHÔNG đổ bóng -> 0.1ms GPU!)
var _portrait_light: OmniLight3D
# Hơi thở phì mũi bò (2 emitter nhỏ gắn tại mũi đôi bò trong cảnh dậm móng!)
var _steam_vfx: Array[GPUParticles3D] = []
var _steam_cd := 0.0

# Giao diện điện ảnh Letterbox 2.39:1 + Thẻ Boss Intro + Phụ đề thoại
var _cl: CanvasLayer
var _bar_top: ColorRect
var _bar_bot: ColorRect
var _panel_boss: PanelContainer
var _lbl_boss_ten: Label
var _lbl_boss_sub: Label
var _panel_sub: PanelContainer
var _lbl_speaker: Label
var _lbl_sub: Label
var _btn_skip: Button
var _bar_progress: ColorRect
var _fade_rect: ColorRect

# Lưu trữ chỉ số blend shape & bone đã cache để 0 allocation trong _process
var _bs_cache := {}
var _blink_t := -1.0
var _blink_next := 1.4
var _da_vung_gay_boss := false
var _da_vung_gay_hero := false


func khoi_tao(cam: Camera3D, cam_attr: CameraAttributesPractical, d_dan: DoiBo, d_duoi: DoiBo, am_thanh: Node, chuong: ChuongBo = null) -> void:
	_cam = cam
	_cam_attr = cam_attr
	_d_dan = d_dan
	_d_duoi = d_duoi
	_am_thanh = am_thanh
	_chuong = chuong

	_tao_den_va_hoi_mui()
	_tao_giao_dien_dien_anh()


## Cập nhật tham chiếu Chuồng Bò sau khi BanDoBayNui dựng xong theo khung hình (progressive load trên APK/PC!).
func dat_chuong(chuong: ChuongBo) -> void:
	_chuong = chuong


func _tao_den_va_hoi_mui() -> void:
	# Đèn fill portrait trung tính dịu nhẹ tạo catchlight trong mắt (không ám cam đỏ lên da mặt!)
	_portrait_light = OmniLight3D.new()
	_portrait_light.light_color = Color(1.0, 0.97, 0.92)
	_portrait_light.light_energy = 0.22
	_portrait_light.omni_range = 4.2
	_portrait_light.omni_attenuation = 1.6
	_portrait_light.shadow_enabled = false
	_portrait_light.visible = false
	add_child(_portrait_light)

	# Hệ hạt hơi thở phì mũi bò (siêu nhẹ: 16 hạt/emitter, nổi rõ ngược nắng chiều!)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.98, 0.92, 0.65),
		Color(0.98, 0.93, 0.84, 0.34),
		Color(0.95, 0.88, 0.78, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 48
	tex.height = 48

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = tex
	mat.albedo_color = Color(1.0, 0.95, 0.88, 0.85)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 0.42)
	qm.material = mat

	for i in 2:
		var gp := GPUParticles3D.new()
		gp.amount = 16
		gp.lifetime = 0.72
		gp.emitting = false
		gp.one_shot = false
		gp.local_coords = false
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0.0, -0.25, -1.0)
		pm.spread = 28.0
		pm.initial_velocity_min = 0.85
		pm.initial_velocity_max = 1.65
		pm.gravity = Vector3(0.0, 0.45, 0.0)
		pm.damping_min = 1.6
		pm.damping_max = 2.4
		pm.scale_min = 0.55
		pm.scale_max = 1.45
		gp.process_material = pm
		gp.draw_pass_1 = qm
		add_child(gp)
		_steam_vfx.append(gp)


func _tao_giao_dien_dien_anh() -> void:
	_cl = CanvasLayer.new()
	_cl.layer = 18
	_cl.visible = false
	add_child(_cl)

	# 2 thanh đen điện ảnh Letterbox 2.39:1
	_bar_top = ColorRect.new()
	_bar_top.color = Color(0.02, 0.015, 0.012, 0.96)
	_bar_top.anchor_left = 0.0; _bar_top.anchor_right = 1.0
	_bar_top.anchor_top = 0.0; _bar_top.anchor_bottom = 0.0
	_bar_top.offset_bottom = 78.0
	_cl.add_child(_bar_top)

	_bar_bot = ColorRect.new()
	_bar_bot.color = Color(0.02, 0.015, 0.012, 0.96)
	_bar_bot.anchor_left = 0.0; _bar_bot.anchor_right = 1.0
	_bar_bot.anchor_top = 1.0; _bar_bot.anchor_bottom = 1.0
	_bar_bot.offset_top = -98.0
	_cl.add_child(_bar_bot)

	# Thẻ Danh Hiệu Đối Thủ kiểu "Boss Intro" (góc trái trên dải điện ảnh)
	_panel_boss = PanelContainer.new()
	_panel_boss.anchor_left = 0.0; _panel_boss.anchor_right = 0.0
	_panel_boss.anchor_top = 0.0; _panel_boss.anchor_bottom = 0.0
	_panel_boss.offset_left = 44.0; _panel_boss.offset_top = 112.0
	_panel_boss.offset_right = 540.0; _panel_boss.offset_bottom = 196.0
	var sb_b := StyleBoxFlat.new()
	sb_b.bg_color = Color(0.08, 0.035, 0.02, 0.84)
	sb_b.border_color = Color(0.96, 0.78, 0.26, 0.95)
	sb_b.border_width_left = 5
	sb_b.border_width_top = 1
	sb_b.border_width_bottom = 1
	sb_b.border_width_right = 1
	sb_b.set_corner_radius_all(6)
	sb_b.set_content_margin_all(14)
	_panel_boss.add_theme_stylebox_override("panel", sb_b)
	var vb_b := VBoxContainer.new()
	vb_b.add_theme_constant_override("separation", 3)
	_lbl_boss_ten = Label.new()
	_lbl_boss_ten.add_theme_font_size_override("font_size", 28)
	_lbl_boss_ten.add_theme_color_override("font_color", Color(1.0, 0.88, 0.32))
	_lbl_boss_sub = Label.new()
	_lbl_boss_sub.add_theme_font_size_override("font_size", 14)
	_lbl_boss_sub.add_theme_color_override("font_color", Color(0.95, 0.88, 0.74))
	vb_b.add_child(_lbl_boss_ten)
	vb_b.add_child(_lbl_boss_sub)
	_panel_boss.add_child(vb_b)
	_panel_boss.visible = false
	_cl.add_child(_panel_boss)

	# Hộp phụ đề thoại nằm gọn trên dải Letterbox dưới (chừa khoảng thoáng bên phải cho nút Bỏ Qua!)
	_panel_sub = PanelContainer.new()
	_panel_sub.anchor_left = 0.5; _panel_sub.anchor_right = 0.5
	_panel_sub.anchor_top = 1.0; _panel_sub.anchor_bottom = 1.0
	_panel_sub.offset_left = -520.0; _panel_sub.offset_right = 340.0
	_panel_sub.offset_top = -86.0; _panel_sub.offset_bottom = -12.0
	var sb_s := StyleBoxFlat.new()
	sb_s.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sb_s.set_content_margin_all(4)
	_panel_sub.add_theme_stylebox_override("panel", sb_s)
	var vb_s := VBoxContainer.new()
	vb_s.add_theme_constant_override("separation", 2)
	_lbl_speaker = Label.new()
	_lbl_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_speaker.add_theme_font_size_override("font_size", 14)
	_lbl_speaker.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28))
	_lbl_sub = Label.new()
	_lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_sub.add_theme_font_size_override("font_size", 18)
	_lbl_sub.add_theme_color_override("font_color", Color(0.98, 0.96, 0.92))
	_lbl_sub.add_theme_constant_override("outline_size", 4)
	_lbl_sub.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
	vb_s.add_child(_lbl_speaker)
	vb_s.add_child(_lbl_sub)
	_panel_sub.add_child(vb_s)
	_cl.add_child(_panel_sub)

	# Thanh tiến độ cắt cảnh mảnh 3px ánh vàng chạy dọc mép trên Letterbox dưới
	_bar_progress = ColorRect.new()
	_bar_progress.color = Color(0.98, 0.80, 0.24, 0.88)
	_bar_progress.anchor_left = 0.0; _bar_progress.anchor_right = 0.0
	_bar_progress.anchor_top = 1.0; _bar_progress.anchor_bottom = 1.0
	_bar_progress.offset_top = -98.0; _bar_progress.offset_bottom = -95.0
	_bar_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cl.add_child(_bar_progress)

	# Nút BỎ QUA bấm được bằng chuột HOẶC phím [SPACE / ESC] (trên Mobile to dễ chạm & né cạnh cong AMOLED!)
	var mob_cs := OS.has_feature("mobile") or OS.get_name() == "Android" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]
	_btn_skip = Button.new()
	_btn_skip.focus_mode = Control.FOCUS_NONE
	_btn_skip.anchor_left = 1.0; _btn_skip.anchor_right = 1.0
	_btn_skip.anchor_top = 1.0; _btn_skip.anchor_bottom = 1.0
	if mob_cs:
		_btn_skip.offset_left = -224.0; _btn_skip.offset_right = -44.0
		_btn_skip.offset_top = -76.0; _btn_skip.offset_bottom = -20.0
		_btn_skip.text = "BỎ QUA  ⏭"
	else:
		_btn_skip.offset_left = -268.0; _btn_skip.offset_right = -24.0
		_btn_skip.offset_top = -68.0; _btn_skip.offset_bottom = -26.0
		_btn_skip.text = "BỎ QUA  [SPACE / ESC]  ⏭"
	_btn_skip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn_skip.add_theme_font_size_override("font_size", 14)
	_btn_skip.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
	var sb_sk_n := StyleBoxFlat.new()
	sb_sk_n.bg_color = Color(0.28, 0.09, 0.06, 0.92)
	sb_sk_n.border_color = Color(0.96, 0.78, 0.26, 0.95)
	sb_sk_n.set_border_width_all(2)
	sb_sk_n.set_corner_radius_all(7)
	sb_sk_n.set_content_margin_all(8)
	var sb_sk_h := StyleBoxFlat.new()
	sb_sk_h.bg_color = Color(0.72, 0.16, 0.10, 0.98)
	sb_sk_h.border_color = Color(1.0, 0.92, 0.45, 1.0)
	sb_sk_h.set_border_width_all(2)
	sb_sk_h.set_corner_radius_all(7)
	sb_sk_h.set_content_margin_all(8)
	_btn_skip.add_theme_stylebox_override("normal", sb_sk_n)
	_btn_skip.add_theme_stylebox_override("hover", sb_sk_h)
	_btn_skip.add_theme_stylebox_override("pressed", sb_sk_h)
	_btn_skip.add_theme_stylebox_override("focus", sb_sk_n)
	_btn_skip.pressed.connect(bo_qua)
	_cl.add_child(_btn_skip)

	# Lớp chớp chuyển cảnh mượt (cross-fade cực nhẹ 0.14s ở đầu)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.02, 0.01, 0.01, 0.0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cl.add_child(_fade_rect)


## Bắt đầu 1 phân cảnh Cutscene thời gian thực (khóa camera đạo diễn, bật Letterbox & diễn hoạt bò/nài).
func bat_dau(kieu: Kieu, doi_pl: DoiBo, doi_ai: DoiBo, vong_idx := 0, pl_thang := true, do_cham := false) -> void:
	if _cam == null or doi_pl == null or doi_ai == null:
		return
	kieu_hien_tai = kieu
	_pl = doi_pl
	_ai = doi_ai
	_vong_idx = clampi(vong_idx, 0, BOSS_INFO.size() - 1)
	_nguoi_choi_thang = pl_thang
	_do_cham_bua = do_cham
	_t = 0.0
	_shot_cu = -1
	_blink_t = -1.0
	_blink_next = 0.9
	_da_vung_gay_boss = false
	_da_vung_gay_hero = false
	dang_chay = true

	# Bảo đảm hiện đủ đầu nài bò ở mọi cảnh Cutscene
	if _d_dan and _d_dan.has_method("dat_an_dau_fp"):
		_d_dan.dat_an_dau_fp(false)
	if _d_duoi and _d_duoi.has_method("dat_an_dau_fp"):
		_d_duoi.dat_an_dau_fp(false)

	match kieu:
		Kieu.INTRO_TRAN_DAU:
			_thoi_luong = 16.8 if _chuong != null else 7.6
			_bar_top.offset_bottom = 76.0
			_bar_bot.offset_top = -96.0
			if _chuong != null:
				_chuong.dat_che_do_nhe(false)
				_chuong.che_do_cutscene = true
			if _am_thanh:
				_am_thanh.phat_trong(true)
		Kieu.VONG_THA_MINI:
			_thoi_luong = 1.65
			_bar_top.offset_bottom = 46.0
			_bar_bot.offset_top = -64.0
			Engine.time_scale = 0.45
		Kieu.OUTRO_CHIEN_THANG:
			_thoi_luong = 4.2
			_bar_top.offset_bottom = 68.0
			_bar_bot.offset_top = -92.0

	_panel_boss.visible = false
	_lbl_speaker.text = ""
	_lbl_sub.text = ""
	_cl.visible = true


## Nhảy thẳng tới 1 mốc thời gian cụ thể (phục vụ chụp kiểm định 1080p chuẩn từng khung hình!).
func nhay_den_moc(t_sec: float) -> void:
	if not dang_chay:
		return
	_t = clampf(t_sec, 0.0, _thoi_luong - 0.05)
	_cap_nhat_cutscene(0.016)


func bo_qua() -> void:
	if not dang_chay or khoa_thoi_gian_chup:
		return
	_ket_thuc()


func _ket_thuc() -> void:
	var k_xong := kieu_hien_tai
	dang_chay = false
	kieu_hien_tai = Kieu.KHONG
	_cl.visible = false
	_panel_boss.visible = false
	_portrait_light.visible = false
	for gp in _steam_vfx:
		gp.emitting = false
	# Tắt hoàn toàn DoF để 0% ảnh hưởng hiệu năng khi vào đua!
	if _cam_attr:
		_cam_attr.dof_blur_far_enabled = false
	if _chuong != null:
		_chuong.che_do_cutscene = false
	# Trả biểu cảm tự động cho cả 2 nài bò
	for d: DoiBo in [_d_dan, _d_duoi]:
		if d != null and is_instance_valid(d):
			d.bieu_cam_test = ""
	if k_xong == Kieu.VONG_THA_MINI:
		Engine.time_scale = 1.0
	cutscene_ket_thuc.emit(int(k_xong))


func _unhandled_input(e: InputEvent) -> void:
	if not dang_chay or khoa_thoi_gian_chup:
		return
	if e is InputEventMouseButton or e is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		return
	if e is InputEventJoypadButton and e.pressed:
		var jb: int = (e as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_A or jb == JOY_BUTTON_B or jb == JOY_BUTTON_START or jb == JOY_BUTTON_BACK:
			bo_qua()
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey:
		var ke := e as InputEventKey
		if ke.keycode == KEY_F12:
			return
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_SPACE or ke.keycode == KEY_ESCAPE or ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER or ke.keycode == KEY_K:
				bo_qua()
		get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not dang_chay:
		return
	var real_dt := dt / maxf(Engine.time_scale, 0.05)
	if khoa_thoi_gian_chup:
		_cap_nhat_cutscene(0.016)
		return
	_t += real_dt
	if _t >= _thoi_luong:
		_ket_thuc()
		return
	_cap_nhat_cutscene(real_dt)


func _cap_nhat_cutscene(dt: float) -> void:
	# Chớp đen nhẹ 0.2s đầu cắt cảnh + cập nhật thanh tiến độ vàng
	var fade_a := clampf(1.0 - _t / 0.22, 0.0, 1.0) * 0.72
	_fade_rect.color.a = fade_a
	if _bar_progress != null and _thoi_luong > 0.01:
		_bar_progress.anchor_right = clampf(_t / _thoi_luong, 0.0, 1.0)
		_bar_progress.offset_top = _bar_bot.offset_top
		_bar_progress.offset_bottom = _bar_bot.offset_top + 3.0

	match kieu_hien_tai:
		Kieu.INTRO_TRAN_DAU:
			_chay_intro_tran_dau(dt)
		Kieu.VONG_THA_MINI:
			_chay_vong_tha_mini(dt)
		Kieu.OUTRO_CHIEN_THANG:
			_chay_outro_chien_thang(dt)


## CUTSCENE 1 — HÀNH TRÌNH KHAI MÀN TỪ CHUỒNG BÒ MIỀN TÂY RA SÂN ĐUA SENE DOLTA (6 CẢNH ĐIỆN ẢNH!)
func _chay_intro_tran_dau(dt: float) -> void:
	var info: Dictionary = BOSS_INFO[_vong_idx]
	var co_chuong := _chuong != null and is_instance_valid(_chuong)
	var t_san := _t - (9.6 if co_chuong else 0.0)

	if co_chuong and _t < 3.2:
		# ---- SHOT 1 (0.0–3.2s): TOÀN CẢNH CHUỒNG BÒ MIỀN TÂY — CHĂM BÒ, BÒ ĂN CỎ & KHIÊNG ÁCH GỖ ----
		if _shot_cu != 101:
			_shot_cu = 101
			_panel_boss.visible = false
			_portrait_light.visible = false
			_dat_dof(false, 4.0, 0.04)
			_lbl_speaker.text = "CHUỒNG BÒ 8 NÚI · TỈNH MÈO"
			_lbl_sub.text = "Trước giờ khai hội Sương Tiên — nài bò vỗ cổ đôi bò cưng, phụ tá khiêng ách gỗ chuẩn bị ra sân!"
		var u := _t / 3.2
		_chuong.ap_dung_pha(lerpf(0.15, 0.92, u), dt)
		var p_a := _chuong.to_global(Vector3(7.4, 2.55, 14.4))
		var p_b := _chuong.to_global(Vector3(4.6, 2.20, 12.8))
		_cam.global_position = p_a.lerp(p_b, _smooth(u))
		_cam.fov = lerpf(48.0, 44.0, _smooth(u))
		_cam.look_at(_chuong.to_global(Vector3(0.4, 1.32, 3.5)), Vector3.UP)
		return

	if co_chuong and _t < 6.4:
		# ---- SHOT 2 (3.2–6.4s): CẬN CẢNH ĐEO ÁCH GỖ CONG & MÓC CÀY BỪA LÊN ĐÔI BÒ ----
		var tl := _t - 3.2
		var u := tl / 3.2
		if _shot_cu != 102:
			_shot_cu = 102
			_panel_boss.visible = false
			_portrait_light.visible = false
			_dat_dof(false, 5.8, 0.035)
			_lbl_speaker.text = "ĐEO ÁCH GỖ & MÓC CÀY BỪA"
			_lbl_sub.text = "Ách gỗ cong chạm khắc đặt khớp u vai đôi bò trắng Bát Sơn — chốt cán bừa đã buộc chắc chắn!"
			if _am_thanh:
				_am_thanh.phat_trong(false)
		_chuong.ap_dung_pha(1.0 + u, dt)
		# Góc 3/4 bên trái-trước thoáng rộng 100%: thu trọn nài bò bên phải, đôi bò, ách gỗ cong, cán bừa vàng-nâu thẳng tắp & cái bừa gỗ ngoài sân!
		var p_a := _chuong.to_global(Vector3(-4.8, 1.92, 9.6))
		var p_b := _chuong.to_global(Vector3(-4.5, 1.72, 6.4))
		_cam.global_position = p_a.lerp(p_b, _smooth(u))
		_cam.fov = lerpf(44.0, 42.0, _smooth(u))
		_cam.look_at(_chuong.diem_ach_world().lerp(_chuong.to_global(Vector3(0.2, 0.55, 3.9)), 0.36), Vector3.UP)
		return

	if co_chuong and _t < 9.6:
		# ---- SHOT 3 (6.4–9.6s): NÀI BÒ KÉO DÂY MŨI DẮT ĐÔI BÒ ĐEO BỪA BƯỚC RA SÂN ĐUA ----
		var tl := _t - 6.4
		var u := tl / 3.2
		if _shot_cu != 103:
			_shot_cu = 103
			_panel_boss.visible = false
			_portrait_light.visible = false
			_dat_dof(false, 5.0, 0.04)
			_lbl_speaker.text = "DẮT BÒ RA SÂN ĐUA SƯƠNG TIÊN"
			_lbl_sub.text = "Nài bò vác cây xà-lul, kéo căng dây mũi dắt đôi bò đeo bừa gỗ tiến ra ruộng bùn giữa tiếng trống rền vang!"
			if _am_thanh:
				_am_thanh.phat_trong(true)
		_chuong.ap_dung_pha(2.0 + u, dt)
		var tam := _chuong.diem_tam_doi_bo_world()
		# Góc máy ngang-chếch phải lướt mượt theo đoàn dắt bò ra tận cửa bờ đê hướng vào sân đua!
		var p_a := _chuong.to_global(Vector3(5.6, 1.72, 9.6 + u * 6.8))
		var p_b := _chuong.to_global(Vector3(4.9, 1.58, 12.4 + u * 7.2))
		_cam.global_position = p_a.lerp(p_b, _smooth(u))
		_cam.fov = lerpf(43.0, 39.0, _smooth(u))
		_cam.look_at(tam.lerp(_chuong.diem_nai_dat_world(), 0.24) + Vector3(0.0, -0.10, 0.0), Vector3.UP)
		return

	if t_san < 2.3:
		# ---- SHOT 4: DOLLY THẤP SÁT MẶT NƯỚC — ĐÔI BÒ DẬM MÓNG & PHÌ HƠI MŨI ----
		if _shot_cu != 1:
			_shot_cu = 1
			_panel_boss.visible = false
			_portrait_light.visible = false
			_dat_dof(false, 4.0, 0.04)
			_lbl_speaker.text = "LỄ HỘI ĐUA BÒ 8 NÚI · TỈNH MÈO"
			_lbl_sub.text = "Hai đôi bò so le trước vạch xuất phát — bùn ngọc 8 Núi đã sẵn sàng!"
		var u := clampf(t_san / 2.3, 0.0, 1.0)
		var p_pl := _pl.vi_tri_bo()
		var p_ai := _ai.vi_tri_bo()
		var fwd := _pl.huong_chay().normalized()
		var rt := Vector3(-fwd.z, 0.0, fwd.x).normalized()
		# Khung hình thấp 3/4 thu trọn CẢ 2 đôi bò so le (đôi trắng cận cảnh dậm móng + hơi thở mũi, đôi vàng phía trước chờ lệnh!)
		var cam_from := p_pl + fwd * 5.1 + rt * 4.2 + Vector3(0.0, 0.92, 0.0)
		var cam_to := p_pl + fwd * 3.8 + rt * 2.8 + Vector3(0.0, 1.08, 0.0)
		_cam.global_position = cam_from.lerp(cam_to, _smooth(u))
		_cam.fov = lerpf(44.0, 38.0, _smooth(u))
		_cam.look_at(p_pl.lerp(p_ai, 0.34) + Vector3(0.0, 0.88, 0.0), Vector3.UP)

		# Diễn hoạt bò dậm móng trước, hất đầu sừng, ép tai & phì hơi mũi trắng!
		_dien_bo_thi_uy(_pl, t_san, true, 1.0)
		_dien_bo_thi_uy(_ai, t_san + 0.5, true, 0.85)
		_phat_hoi_mui(_pl, true)
		_dien_mat_nai(_pl, "focus", 0.0, 0.04, -0.02, 0.0, 0.0, dt)
		_dien_mat_nai(_ai, "focus", 0.0, -0.05, 0.0, 0.0, 0.0, dt)

	elif t_san < 5.1:
		# ---- SHOT 5: BOSS INTRO CẬN MẶT NÀI ĐỐI THỦ (85mm BOKEH + LIP-SYNC + VUNG XÀ-LUL!) ----
		var tl := t_san - 2.3
		var u := tl / 2.8
		if _shot_cu != 2:
			_shot_cu = 2
			_lbl_boss_ten.text = info["ten"]
			_lbl_boss_sub.text = info["danh_hieu"]
			_panel_boss.visible = true
			_lbl_speaker.text = info["ten"]
			_lbl_sub.text = info["thoai_boss"]
			_dat_dof(true, 2.35, 0.075)
			if _am_thanh:
				_am_thanh.phat_trong(false)
		if tl > 1.35 and not _da_vung_gay_boss:
			_da_vung_gay_boss = true
			if _ai.has_method("bat_dau_danh_bo"):
				_ai.bat_dau_danh_bo(0, true)
			if _am_thanh:
				_am_thanh.phat_thuc_bo(false)

		# Đặt máy 85mm chặt cận mặt (FOV 23°->21°) tôn mắt/miệng & giữ rìa cổ áo gọn dưới mép letterbox!
		var eye := _ai.vi_tri_mat_nai_global()
		var fwd := -_ai.cum_bua.global_basis.z.normalized()
		var rt := _ai.cum_bua.global_basis.x.normalized()
		var p_a := eye + fwd * 0.92 - rt * 0.24 + Vector3(0.0, 0.05, 0.0)
		var p_b := eye + fwd * 0.82 - rt * 0.18 + Vector3(0.0, 0.04, 0.0)
		_cam.global_position = p_a.lerp(p_b, _smooth(u))
		_cam.fov = lerpf(23.0, 21.0, _smooth(u))
		_cam.look_at(eye + Vector3(0.0, -0.015, 0.0), Vector3.UP)

		# Đèn portrait catchlight rất dịu ở 1.8m (tạo chấm sáng giác mạc, KHÔNG gây loá da hay bạc tóc!)
		_portrait_light.visible = true
		_portrait_light.global_position = eye + fwd * 1.55 - rt * 0.75 + Vector3(0.0, 0.42, 0.0)
		_portrait_light.light_energy = 0.22

		# Diễn hoạt khuôn mặt Boss: đầu ngẩng tự tin (pitch âm = ngẩng cằm!), mắt liếc thẳng ống kính, nhếch mép -> gầm thách thức + lip-sync!
		var mood := "grin" if tl < 1.25 else "shout"
		var talk := _song_noi_thoai(tl, 0.25, 2.55)
		var head_yaw := lerpf(-0.04, -0.14, _smooth(clampf(tl / 1.1, 0.0, 1.0)))
		var head_pitch := -0.055 + sin(tl * 4.5) * 0.032 * talk
		_dien_mat_nai(_ai, mood, talk, head_yaw, head_pitch, -0.06, -0.02, dt)
		_dien_bo_thi_uy(_ai, _t, false, 0.65)
		_phat_hoi_mui(_ai, false)

	else:
		# ---- SHOT 6: HERO CLOSE-UP NÀI NGƯỜI CHƠI ĐÁP LỜI & ĐÔI BÒ GẦM HẤT ĐẦU ----
		var tl := t_san - 5.1
		var u := clampf(tl / 2.5, 0.0, 1.0)
		if _shot_cu != 3:
			_shot_cu = 3
			_panel_boss.visible = false
			_lbl_speaker.text = "NÀI BÒ CỦA BẠN (%s)" % ("Đội Trắng Mèo Tiên" if _pl == _d_duoi else "Đội Vàng 8 Núi")
			_lbl_sub.text = info["thoai_hero"]
			_dat_dof(true, 2.25, 0.070)
			if _am_thanh:
				_am_thanh.phat_trong(false)
		if tl > 1.45 and not _da_vung_gay_hero:
			_da_vung_gay_hero = true
			if _pl.has_method("bat_dau_danh_bo"):
				_pl.bat_dau_danh_bo(1, true)
			if _am_thanh:
				_am_thanh.phat_thuc_bo(true)

		var eye := _pl.vi_tri_mat_nai_global()
		var fwd := -_pl.cum_bua.global_basis.z.normalized()
		var rt := _pl.cum_bua.global_basis.x.normalized()
		var p_a := eye + fwd * 0.90 + rt * 0.24 + Vector3(0.0, 0.05, 0.0)
		var p_b := eye + fwd * 0.80 + rt * 0.18 + Vector3(0.0, 0.04, 0.0)
		_cam.global_position = p_a.lerp(p_b, _smooth(u))
		_cam.fov = lerpf(23.0, 21.0, _smooth(u))
		_cam.look_at(eye + Vector3(0.0, -0.015, 0.0), Vector3.UP)

		_portrait_light.visible = true
		_portrait_light.global_position = eye + fwd * 1.55 + rt * 0.75 + Vector3(0.0, 0.42, 0.0)
		_portrait_light.light_energy = 0.22

		var mood := "focus" if tl < 1.30 else "shout"
		var talk := _song_noi_thoai(tl, 0.18, 2.25)
		var head_yaw := lerpf(0.04, 0.14, _smooth(clampf(tl / 0.95, 0.0, 1.0)))
		var head_pitch := -0.055 + sin(tl * 5.0) * 0.032 * talk
		_dien_mat_nai(_pl, mood, talk, head_yaw, head_pitch, 0.06, -0.02, dt)
		_dien_bo_thi_uy(_pl, _t, true, 1.15)
		_phat_hoi_mui(_pl, true)


## CUTSCENE 2 — CÚ LIA MÁY SLOW-MO CHUYỂN SANG VÒNG THẢ (~1.65s)
func _chay_vong_tha_mini(dt: float) -> void:
	if _shot_cu != 10:
		_shot_cu = 10
		_panel_boss.visible = false
		_portrait_light.visible = false
		_dat_dof(false, 4.0, 0.04)
		_lbl_speaker.text = "VÒNG 2 — VÒNG THẢ QUYẾT ĐỊNH!"
		_lbl_sub.text = "Nài bò hô lớn thúc xà-lul — bứt tốc tối đa để CHẠM BỪA!"
	var u := clampf(_t / _thoi_luong, 0.0, 1.0)
	var bo_p := _pl.vi_tri_bo()
	var fwd := _pl.huong_chay().normalized()
	var rt := Vector3(-fwd.z, 0.0, fwd.x).normalized()
	var cam_p := bo_p + fwd * lerpf(2.8, -0.8, _smooth(u)) + rt * lerpf(3.4, 2.7, u) + Vector3(0.0, lerpf(1.15, 1.65, u), 0.0)
	_cam.global_position = cam_p
	_cam.fov = lerpf(42.0, 48.0, u)
	_cam.look_at(_pl.vi_tri_bua().lerp(bo_p, 0.45) + Vector3(0.0, 1.05, 0.0), Vector3.UP)
	_dien_mat_nai(_pl, "shout", 0.85, 0.0, -0.04, 0.0, 0.0, dt)


## CUTSCENE 3 — ĐĂNG QUANG CHIẾN THẮNG (GÓC THẤP TÔN VINH -> CẬN MẶT NÀI MỈM CƯỜI ĂN MỪNG!)
func _chay_outro_chien_thang(dt: float) -> void:
	var win_d: DoiBo = _pl if _nguoi_choi_thang else _ai
	if _t < 2.0:
		if _shot_cu != 20:
			_shot_cu = 20
			_panel_boss.visible = false
			_portrait_light.visible = false
			_dat_dof(false, 4.0, 0.04)
			_lbl_speaker.text = "CHẠM BỪA CHIẾN THẮNG!" if _do_cham_bua else "CÁN ĐÍCH VÔ ĐỊCH!"
			_lbl_sub.text = "Khán đài 8 Núi vỡ òa trong tiếng trống lễ hội mừng đôi bò chiến thắng!"
		var u := _t / 2.0
		var bo_p := win_d.vi_tri_bo()
		var fwd := win_d.huong_chay().normalized()
		var rt := Vector3(-fwd.z, 0.0, fwd.x).normalized()
		var p_a := bo_p + fwd * 5.6 + rt * 5.0 + Vector3(0.0, 1.45, 0.0)
		var p_b := bo_p + fwd * 4.2 + rt * 3.2 + Vector3(0.0, 1.85, 0.0)
		_cam.global_position = p_a.lerp(p_b, _smooth(u))
		_cam.fov = lerpf(48.0, 40.0, _smooth(u))
		_cam.look_at(bo_p + Vector3(0.0, 1.0, 0.0), Vector3.UP)
		_dien_bo_thi_uy(win_d, _t, false, 1.0)
	else:
		var tl := _t - 2.0
		var u := clampf(tl / 2.2, 0.0, 1.0)
		if _shot_cu != 21:
			_shot_cu = 21
			_dat_dof(true, 2.35, 0.072)
			_lbl_speaker.text = "NHÀ VÔ ĐỊCH 8 NÚI · TỈNH MÈO" if _nguoi_choi_thang else BOSS_INFO[_vong_idx]["ten"]
			_lbl_sub.text = "“Tuyệt vời đôi bò 8 Núi! Hẹn gặp lại ở vòng tranh cúp kế tiếp!”" if _nguoi_choi_thang else "“Lần sau nhớ giữ chắc bừa khi qua vũng bùn sâu nghe chưa!”"
			if win_d.has_method("bat_dau_danh_bo"):
				win_d.bat_dau_danh_bo(0, true)
		var eye := win_d.vi_tri_mat_nai_global()
		var fwd := -win_d.cum_bua.global_basis.z.normalized()
		var rt := win_d.cum_bua.global_basis.x.normalized()
		# Căn chặt gương mặt (FOV 23°->21°) & ngẩng đầu kiêu hãnh giao tiếp thẳng ánh mắt vào ống kính!
		var p_a := eye + fwd * 0.90 + rt * 0.22 + Vector3(0.0, 0.05, 0.0)
		var p_b := eye + fwd * 0.80 + rt * 0.16 + Vector3(0.0, 0.04, 0.0)
		_cam.global_position = p_a.lerp(p_b, _smooth(u))
		_cam.fov = lerpf(23.0, 21.0, _smooth(u))
		_cam.look_at(eye + Vector3(0.0, -0.015, 0.0), Vector3.UP)
		_portrait_light.visible = true
		_portrait_light.global_position = eye + fwd * 1.55 + rt * 0.75 + Vector3(0.0, 0.42, 0.0)
		_portrait_light.light_energy = 0.22
		var talk := _song_noi_thoai(tl, 0.15, 1.85)
		_dien_mat_nai(win_d, "grin", talk, 0.10, -0.06 + sin(tl * 3.8) * 0.02, 0.05, -0.02, dt)


## Diễn hoạt CHUYÊN SÂU khuôn mặt Nài Bò (mắt chớp bất đối xứng, đảo tròng mắt nhìn ống kính,
## nhíu mày/nhếch mép/gầm thét + lip-sync nói thoại trên 8 GPU FACS Blend Shapes!).
func _dien_mat_nai(d: DoiBo, mood: String, talk_amp: float, head_yaw: float, head_pitch: float, gaze_yaw: float, gaze_pitch: float, dt: float) -> void:
	if d == null or not is_instance_valid(d) or d.nai == null or d.nai_skel == null:
		return
	# Cache blend shape index 1 lần cho mỗi MeshInstance3D
	var nid := d.nai.get_instance_id()
	if not _bs_cache.has(nid):
		var map := {}
		for nm in ["blink_L", "blink_R", "brow_fierce", "grit_strain", "shout_urge", "wind_squint", "smirk_charm", "breath_flare"]:
			map[nm] = d.nai.find_blend_shape_by_name(nm)
		_bs_cache[nid] = map
	var bs: Dictionary = _bs_cache[nid]

	# Chớp mắt bất đối xứng tự nhiên (mắt trái dẫn mắt phải 18ms -> sống động ở góc cận mặt!)
	var bl := 0.0
	var br := 0.0
	if _blink_t >= 0.0:
		_blink_t += dt
		bl = _ham_chop(_blink_t)
		br = _ham_chop(_blink_t - 0.018)
		if _blink_t >= 0.21:
			_blink_t = -1.0
			_blink_next = 1.6 + fposmod(sin(_t * 13.7) * 99.0, 1.4)
	else:
		_blink_next -= dt
		if _blink_next <= 0.0:
			_blink_t = 0.0

	var brow := 0.26
	var grit := 0.0
	var shout := 0.0
	var squint := 0.06
	var smirk := 0.0
	var breath := 0.22 + 0.14 * sin(_t * 3.8)
	var sac_mat := 0.0
	var cang := 0.28

	match mood:
		"focus":
			brow = 0.66; squint = 0.16; sac_mat = 0.02; cang = 0.42
		"grin":
			brow = 0.22; smirk = 0.88; squint = 0.14; sac_mat = 0.03; cang = 0.30
		"shout":
			brow = 0.62; shout = 0.68; grit = 0.24; sac_mat = 0.08; cang = 0.62
		"grimace":
			brow = 0.52; grit = 0.80; squint = 0.22; sac_mat = 0.06; cang = 0.58

	# Lip-sync thủ tục theo âm tiết lời thoại (mở hàm + phồng môi + co khóe miệng)
	if talk_amp > 0.01:
		var syl_open := clampf(0.5 + 0.5 * sin(_t * 15.5) * cos(_t * 6.3), 0.0, 1.0)
		var syl_cons := clampf(0.5 + 0.5 * sin(_t * 21.0 + 1.2), 0.0, 1.0)
		shout = clampf(maxf(shout, talk_amp * (0.28 + 0.62 * syl_open)), 0.0, 0.96)
		breath = clampf(breath + talk_amp * 0.42 * syl_open, 0.0, 0.92)
		grit = clampf(grit + talk_amp * 0.24 * syl_cons * (1.0 - syl_open * 0.6), 0.0, 0.75)
		smirk *= (1.0 - talk_amp * 0.45)

	# Khóa đối kháng không làm méo miệng/mí mắt
	squint *= (1.0 - maxf(bl, br) * 0.85)
	var vals := {
		"blink_L": bl, "blink_R": br, "brow_fierce": brow, "grit_strain": grit,
		"shout_urge": shout, "wind_squint": squint, "smirk_charm": smirk, "breath_flare": breath,
	}
	for k in vals:
		var idx: int = bs.get(k, -1)
		if idx >= 0:
			d.nai.set_blend_shape_value(idx, float(vals[k]))
	d.nai.set_instance_shader_parameter("sac_mat_do", sac_mat)
	d.nai.set_instance_shader_parameter("bieu_cam_cang", cang)

	# Xoay thân trên (thở & nhấn giọng khi nói), cổ, đầu & đảo tròng mắt có hồn hướng về ống kính đạo diễn
	var sk: Skeleton3D = d.nai_skel
	var id_ch := sk.find_bone("chest")
	var id_nk := sk.find_bone("neck")
	var id_hd := sk.find_bone("head")
	var id_el := sk.find_bone("eye_L")
	var id_er := sk.find_bone("eye_R")
	if id_ch >= 0:
		var talk_nod := sin(_t * 4.2) * 0.028 * talk_amp + sin(_t * 2.4) * 0.015
		sk.set_bone_pose_rotation(id_ch, Quaternion.from_euler(Vector3(0.03 + talk_nod, head_yaw * 0.22, sin(_t * 1.7) * 0.018)))
	if id_nk >= 0:
		sk.set_bone_pose_rotation(id_nk, Quaternion.from_euler(Vector3(head_pitch * 0.45, head_yaw * 0.45, 0.0)))
	if id_hd >= 0:
		sk.set_bone_pose_rotation(id_hd, Quaternion.from_euler(Vector3(head_pitch * 0.55, head_yaw * 0.55, sin(_t * 1.9) * 0.025)))
	var micro_x := sin(_t * 4.7) * 0.025
	var micro_y := cos(_t * 3.3) * 0.015
	var q_eye := Quaternion.from_euler(Vector3(gaze_pitch + micro_y, gaze_yaw + micro_x, 0.0))
	if id_el >= 0:
		sk.set_bone_pose_rotation(id_el, q_eye)
	if id_er >= 0:
		sk.set_bone_pose_rotation(id_er, q_eye)


## Diễn hoạt ĐÔI BÒ Bos indicus (41 xương): dậm móng trước sục bùn + bắn nước, cúi sừng hất đầu, mở hàm gầm, ép tai & quất đuôi!
func _dien_bo_thi_uy(d: DoiBo, t_now: float, dam_mong: bool, amp := 1.0) -> void:
	if d == null or not is_instance_valid(d):
		return
	for oi in d.bo.size():
		var b = d.bo[oi]
		if not is_instance_valid(b) or b.skel == null:
			continue
		var sk: Skeleton3D = b.skel
		var ph := t_now * 2.8 + float(oi) * 1.45
		# 1) Cúi sừng thấp rồi hất đầu mạnh & mở hàm gầm/khịt mũi đầy khí thế
		var snort_peak := pow(maxf(sin(ph * 1.5), 0.0), 3.0)
		var toss := sin(ph) * 0.16 * amp + snort_peak * 0.20 * amp
		var yaw_hd := sin(ph * 0.65) * 0.14 * amp
		var id_n1 := sk.find_bone("neck1")
		var id_n2 := sk.find_bone("neck2")
		var id_hd := sk.find_bone("head")
		var id_jw := sk.find_bone("jaw")
		var id_th := sk.find_bone("thorax")
		var id_el := sk.find_bone("ear_L")
		var id_er := sk.find_bone("ear_R")
		var id_t1 := sk.find_bone("tail1")
		var id_hp := sk.find_bone("hump")
		if id_n1 >= 0:
			sk.set_bone_pose_rotation(id_n1, Quaternion.from_euler(Vector3(-0.10 - toss * 0.55, yaw_hd * 0.5, 0.0)))
		if id_n2 >= 0:
			sk.set_bone_pose_rotation(id_n2, Quaternion.from_euler(Vector3(toss * 0.45, yaw_hd * 0.5, 0.0)))
		if id_hd >= 0:
			sk.set_bone_pose_rotation(id_hd, Quaternion.from_euler(Vector3(0.08 + toss * 0.72, yaw_hd * 0.45, sin(ph * 1.2) * 0.06)))
		if id_jw >= 0:
			# Mở hàm dưới (-0.14 rad) khi hất đầu gầm/khịt hơi
			sk.set_bone_pose_rotation(id_jw, Quaternion(Vector3.RIGHT, -clampf(0.03 + snort_peak * 0.12 * amp, 0.0, 0.15)))
		# 2) Tai ép/vểnh cảnh giác & u vai nhún mạnh
		var ear_pin := 0.25 + 0.28 * maxf(sin(ph * 1.5), 0.0)
		if id_el >= 0:
			sk.set_bone_pose_rotation(id_el, Quaternion.from_euler(Vector3(-0.12, -ear_pin, -0.10)))
		if id_er >= 0:
			sk.set_bone_pose_rotation(id_er, Quaternion.from_euler(Vector3(-0.12, ear_pin, 0.10)))
		if id_hp >= 0:
			sk.set_bone_pose_rotation(id_hp, Quaternion.from_euler(Vector3(sin(ph * 2.0) * 0.075 * amp, 0.0, 0.0)))
		if id_t1 >= 0:
			sk.set_bone_pose_rotation(id_t1, Quaternion.from_euler(Vector3(-0.12, sin(t_now * 6.5 + oi) * 0.38 * amp, sin(t_now * 5.2 + oi) * 0.30 * amp)))
		# 3) Dậm móng chân trước (FL/FR) quào nước bùn kèm dồn vai & bắn tia nước bùn thực tế!
		if dam_mong and b._tgt_arr.size() >= 2:
			var paw_leg := 0 if oi == 0 else 1
			var paw_cyc := fposmod(t_now * 1.25 + float(oi) * 0.45, 1.0)
			if paw_cyc < 0.55:
				var pu := paw_cyc / 0.55
				var lift := sin(pu * PI) * 0.26 * amp
				var fwd_scrape := sin(pu * TAU) * 0.18 * amp
				var hr: Vector3 = b._hr_arr[paw_leg]
				var fh: float = float(b._fetlock_h)
				b._tgt_arr[paw_leg].position = Vector3(hr.x, fh + lift, hr.z - fwd_scrape)
				if b._b0_ids[paw_leg] >= 0:
					sk.set_bone_pose_rotation(b._b0_ids[paw_leg], Quaternion(Vector3.RIGHT, fwd_scrape * 1.15))
				var fold_p := clampf(lift / 0.22, 0.0, 1.0)
				if b._b3_ids[paw_leg] >= 0:
					sk.set_bone_pose_rotation(b._b3_ids[paw_leg], Quaternion(Vector3.RIGHT, -fold_p * 0.44))
				if b._b4_ids[paw_leg] >= 0:
					sk.set_bone_pose_rotation(b._b4_ids[paw_leg], Quaternion(Vector3.RIGHT, -fold_p * 0.36))
				if id_th >= 0:
					var sh_roll := (0.055 if paw_leg == 0 else -0.055) * (lift / 0.26)
					sk.set_bone_pose_rotation(id_th, Quaternion.from_euler(Vector3(-0.04 * (lift / 0.26), 0.0, sh_roll)))
				if b._hoof_align != null:
					b._hoof_align.stance[paw_leg] = clampf(1.0 - lift / 0.05, 0.0, 1.0)
					b._hoof_align.hoof_swing[paw_leg] = -fold_p * 0.36
				# Bắn tia nước bùn ngay khoảnh khắc móng chân trước quào mạnh xuống nước (pu ~ 0.68..0.88)!
				if pu > 0.66 and pu < 0.90 and d._vfx_bo_nuoc != null and b.is_inside_tree():
					var wp_paw: Vector3 = b.to_global(Vector3(hr.x, 0.05, hr.z))
					var bwd_w := d.cum_bo.global_basis.z.normalized()
					var flags := GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY
					for _k in 2:
						var vel_p := bwd_w * randf_range(1.2, 2.6) + Vector3.UP * randf_range(1.4, 2.8) + Vector3(randf_range(-0.9, 0.9), 0.0, randf_range(-0.9, 0.9))
						d._vfx_bo_nuoc.emit_particle(Transform3D(Basis(), wp_paw), vel_p, Color.WHITE, Color.WHITE, flags)


func _phat_hoi_mui(d: DoiBo, bat: bool) -> void:
	if d == null or not is_instance_valid(d) or _steam_vfx.size() < 2:
		return
	for i in 2:
		var gp: GPUParticles3D = _steam_vfx[i]
		if not bat or i >= d.bo.size() or not is_instance_valid(d.bo[i]):
			gp.emitting = false
			continue
		var muzzle: Vector3 = d.bo[i].diem_day_cuong_global()
		gp.global_position = muzzle + Vector3(0.0, -0.02, 0.0)
		var fwd := d.huong_chay().normalized()
		gp.look_at(muzzle + fwd * 2.0 + Vector3(0.0, -0.35, 0.0), Vector3.UP)
		# Phì hơi theo nhịp thở/khịt mũi mạnh từng đợt (không phun liên tục giả tạo)
		gp.emitting = sin(_t * 3.4 + float(i) * 1.5) > -0.15


func _dat_dof(bat: bool, dist_m: float, amt: float) -> void:
	if _cam_attr == null:
		return
	_cam_attr.dof_blur_far_enabled = bat
	if bat:
		_cam_attr.dof_blur_far_distance = dist_m
		_cam_attr.dof_blur_far_transition = 3.2
		_cam_attr.dof_blur_amount = amt


static func _smooth(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


static func _ham_chop(tb: float) -> float:
	if tb <= 0.0 or tb >= 0.175:
		return 0.0
	return (tb / 0.060) if tb < 0.060 else (1.0 - (tb - 0.060) / 0.115)


static func _song_noi_thoai(t_local: float, t0: float, t1: float) -> float:
	if t_local < t0 or t_local > t1:
		return 0.0
	var env_in := clampf((t_local - t0) / 0.15, 0.0, 1.0)
	var env_out := clampf((t1 - t_local) / 0.22, 0.0, 1.0)
	# Khoảng ngắt hơi tự nhiên giữa các vế câu
	var pause := 0.18 if absf(t_local - (t0 + t1) * 0.52) < 0.14 else 1.0
	return env_in * env_out * pause
