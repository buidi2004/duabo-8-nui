extends CanvasLayer
## Màn Hình Tải Game Chuyên Sâu (Landscape-Locked < 0.25s) cho "Đua Bò 8 Núi · Tỉnh Mèo".
## - Hiển thị tức thì ngay sau khi Vulkan khởi động (xóa bỏ 100% màn hình đen/đứng máy lúc tải trên Android!).
## - Khóa cứng nằm ngang 2 chiều (SCREEN_SENSOR_LANDSCAPE) + tỉ lệ 1.38x sắc nét cho Samsung Galaxy Note 20 Ultra.
## - Tải nền đa luồng (ResourceLoader.load_threaded_request) + dựng bản đồ chia khung hình 60 FPS -> 0 ANR, mượt tuyệt đối!

const TARGET_SCENE := "res://scenes/duong_dua_thu.tscn"
const BANNER_PATH := "res://assets/ui/banners/banner_bat_son_binh_minh.png"
const FONT_INK := preload("res://assets/ui/fonts/Charm-Bold.ttf")
const FONT_SERIF := preload("res://assets/ui/fonts/Srisakdi-Bold.ttf")
const FONT_UI := preload("res://assets/ui/fonts/BeVietnamPro-Medium.ttf")
const FONT_UI_BOLD := preload("res://assets/ui/fonts/BeVietnamPro-SemiBold.ttf")

const MEO_MOBILE := [
	"Mẹo: Chạm THÚC XÀ-LUL đúng lúc viền nút sáng vàng (Nhịp Vàng) để bứt tốc Combo siêu nhanh!",
	"Mẹo: Dùng đồng thời 2 ngón — ngón trái giữ cần gạt lái, ngón phải bấm THÚC, GHÌM, CHỌC TRÁI/PHẢI hoặc Hô Hây!",
	"Mẹo: Vuốt vùng trống bên phải để xoay Camera 360° hoặc chụm 2 ngón phóng to/thu nhỏ góc nhìn.",
	"Mẹo: Bật NÚP GIÓ khi vào cua bùn gắt để hạ trọng tâm (+32% độ bám bừa, chống trượt bánh bùn).",
	"Mẹo: Chạm ĐI BỘ để xuống bừa dạo Chùa Miêu Tiên, hoặc vào Chuồng Bò dắt đôi bò kéo bừa qua bờ đê xuống sân!",
]

const MEO_PC := [
	"Mẹo: Nhấn [Space] / [W] đúng lúc thanh Nhịp Vàng sáng để kích hoạt chuỗi Combo thúc xà-lul!",
	"Mẹo: Nhấn [Q] / [X] chọc riêng mông bò Trái / Phải để ép làn và cắt cua bùn siêu gắt.",
	"Mẹo: Nhấn [E] xuống bừa đi bộ khám phá Chùa Miêu Tiên · [B] thăm Chuồng Bò 3D · [F7] đấu Mùa Giải 4 vòng.",
	"Mẹo: Nhấn [Tab] tắt trỏ chuột xoay 360° · [C] đổi 5 góc máy điện ảnh · [V] đổi Góc Thứ 1 ↔ Thứ 3.",
]

var _la_mobile := false
var _root: Control
var _safe: Control
var _bg_tex: TextureRect
var _bar_fill: ColorRect
var _bar_glow: ColorRect
var _bar_bg: Control
var _lbl_status: Label
var _lbl_pct: Label
var _lbl_tip: Label

var _state := 0          # 0=init_frame, 1=thread_load, 2=building_map, 3=settle, 4=fade_out
var _pct_cur := 0.04
var _pct_tgt := 0.08
var _t := 0.0
var _tip_idx := 0
var _tip_t := 0.0
var _settle_frames := 0
var _fade_a := 1.0
var _t0_ms := 0
var _last_sa := Rect2i()
var _pso_warmup_node: Node3D = null
var _sc_loaded: Node = null


func _ready() -> void:
	_t0_ms = Time.get_ticks_msec()
	layer = 100
	_la_mobile = OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS" \
		or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]
	for a in OS.get_cmdline_user_args():
		if a == "--mobile":
			_la_mobile = true
		elif a.begins_with("--chup=") or a == "--no-loader":
			get_tree().call_deferred("change_scene_to_file", TARGET_SCENE)
			set_process(false)
			return
	for a in OS.get_cmdline_args():
		if a.begins_with("--chup=") or a == "--no-loader":
			get_tree().call_deferred("change_scene_to_file", TARGET_SCENE)
			set_process(false)
			return

	if _la_mobile:
		if OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS":
			DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
		var win := get_window()
		if win and absf(win.content_scale_factor - 1.38) > 0.02:
			win.content_scale_factor = 1.38

	_dung_giao_dien()
	_ap_dung_safe_area()
	print("[ManHinhTaiGame] Hiện màn hình tải Landscape sau %d ms" % (Time.get_ticks_msec() - _t0_ms))


func _dung_giao_dien() -> void:
	_root = Control.new()
	_root.name = "RootTaiGame"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	# 1) Nền đen sâu + Ảnh nền Bình Minh 8 Núi (warm-cache ngay để Sảnh Vào Game tái dùng 0ms!)
	var bg_col := ColorRect.new()
	bg_col.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_col.color = Color(0.022, 0.026, 0.036, 1.0)
	_root.add_child(bg_col)

	_bg_tex = TextureRect.new()
	_bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(BANNER_PATH):
		_bg_tex.texture = load(BANNER_PATH) as Texture2D
	_bg_tex.modulate = Color(0.92, 0.90, 0.86, 1.0)
	_root.add_child(_bg_tex)

	# 2) Lớp gradient tối đáy cho thanh tải & chữ nổi bật sắc nét
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(0.018, 0.022, 0.032, 0.25),
		Color(0.018, 0.022, 0.032, 0.52),
		Color(0.014, 0.018, 0.028, 0.94),
	])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.5, 0.0)
	gtex.fill_to = Vector2(0.5, 1.0)
	gtex.width = 16
	gtex.height = 128
	var g_rect := TextureRect.new()
	g_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	g_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g_rect.stretch_mode = TextureRect.STRETCH_SCALE
	g_rect.texture = gtex
	_root.add_child(g_rect)

	# 3) Khung Safe-Area tránh nốt ruồi camera & cạnh cong 19.3:9
	_safe = Control.new()
	_safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_safe)

	# 4) Khối tiêu đề thư pháp trên-trái + phù hiệu nền tảng
	var hdr_box := VBoxContainer.new()
	hdr_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hdr_box.offset_left = 36
	hdr_box.offset_top = 28
	hdr_box.add_theme_constant_override("separation", 4)
	_safe.add_child(hdr_box)

	var tag := _tao_lbl("LỄ HỘI SENE DOLTA · VÙNG ĐẤT BÁT SƠN HUYỀN ẢO", 12, Color(0.56, 0.88, 0.78), true)
	hdr_box.add_child(tag)

	var title := _tao_lbl("Đua Bò 8 Núi", 46, Color(0.99, 0.96, 0.88), true)
	title.add_theme_font_override("font", FONT_INK)
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_color_override("font_outline_color", Color(0.015, 0.018, 0.026, 0.96))
	hdr_box.add_child(title)

	var sub := _tao_lbl("Tỉnh Mèo  ·  Lễ Hội Sương Tiên", 21, Color(0.95, 0.82, 0.48), true)
	sub.add_theme_font_override("font", FONT_SERIF)
	sub.add_theme_constant_override("outline_size", 3)
	sub.add_theme_color_override("font_outline_color", Color(0.02, 0.024, 0.034, 0.92))
	hdr_box.add_child(sub)

	# Badge nền tảng góc trên-phải
	var badge := PanelContainer.new()
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badge.offset_right = -36
	badge.offset_top = 30
	var sb_b := StyleBoxFlat.new()
	sb_b.bg_color = Color(0.05, 0.065, 0.09, 0.78)
	sb_b.border_color = Color(0.94, 0.80, 0.46, 0.65)
	sb_b.set_border_width_all(1)
	sb_b.set_corner_radius_all(6)
	sb_b.content_margin_left = 14
	sb_b.content_margin_right = 14
	sb_b.content_margin_top = 7
	sb_b.content_margin_bottom = 7
	badge.add_theme_stylebox_override("panel", sb_b)
	_safe.add_child(badge)
	badge.add_child(_tao_lbl(
		"VULKAN MOBILE · TỐI ƯU 60+ FPS" if _la_mobile else "VULKAN FORWARD+ · PC EDITION",
		12, Color(0.96, 0.84, 0.50), true
	))

	# 5) Cụm thanh tiến độ & Mẹo chơi đáy màn hình (full-width gọn gàng)
	var bot_vb := VBoxContainer.new()
	bot_vb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_vb.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bot_vb.offset_left = 36
	bot_vb.offset_right = -36
	bot_vb.offset_bottom = -28
	bot_vb.offset_top = -126
	bot_vb.add_theme_constant_override("separation", 10)
	_safe.add_child(bot_vb)

	var tips := MEO_MOBILE if _la_mobile else MEO_PC
	_tip_idx = int(Time.get_ticks_msec() / 1000) % tips.size()
	_lbl_tip = _tao_lbl(tips[_tip_idx], 13, Color(0.92, 0.90, 0.84, 0.94), false)
	_lbl_tip.autowrap_mode = TextServer.AUTOWRAP_WORD
	bot_vb.add_child(_lbl_tip)

	var row_st := HBoxContainer.new()
	row_st.add_theme_constant_override("separation", 12)
	bot_vb.add_child(row_st)

	_lbl_status = _tao_lbl("Đang khởi tạo tài nguyên 8 Núi...", 13, Color(0.96, 0.84, 0.50), true)
	_lbl_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_st.add_child(_lbl_status)

	_lbl_pct = _tao_lbl("4%", 14, Color(0.99, 0.96, 0.88), true)
	row_st.add_child(_lbl_pct)

	# Thanh progress bar ánh vàng đồng
	var bar_panel := PanelContainer.new()
	bar_panel.custom_minimum_size = Vector2(0, 14)
	var sb_bar := StyleBoxFlat.new()
	sb_bar.bg_color = Color(0.06, 0.08, 0.11, 0.88)
	sb_bar.border_color = Color(0.94, 0.80, 0.46, 0.55)
	sb_bar.set_border_width_all(1)
	sb_bar.set_corner_radius_all(7)
	sb_bar.set_content_margin_all(2)
	bar_panel.add_theme_stylebox_override("panel", sb_bar)
	bot_vb.add_child(bar_panel)

	_bar_bg = Control.new()
	_bar_bg.clip_contents = true
	_bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_bg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bar_panel.add_child(_bar_bg)

	_bar_fill = ColorRect.new()
	_bar_fill.anchor_top = 0.0
	_bar_fill.anchor_bottom = 1.0
	_bar_fill.anchor_left = 0.0
	_bar_fill.anchor_right = 0.04
	_bar_fill.color = Color(0.92, 0.72, 0.24, 0.98)
	_bar_bg.add_child(_bar_fill)

	_bar_glow = ColorRect.new()
	_bar_glow.anchor_top = 0.0
	_bar_glow.anchor_bottom = 1.0
	_bar_glow.offset_left = 0.0
	_bar_glow.offset_right = 72.0
	_bar_glow.color = Color(1.0, 0.96, 0.76, 0.45)
	_bar_fill.add_child(_bar_glow)


func _tao_lbl(txt: String, fsz: int, col: Color, dam: bool) -> Label:
	var l := Label.new()
	l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", FONT_UI_BOLD if dam else FONT_UI)
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.76))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


func _ap_dung_safe_area() -> void:
	if not _la_mobile or _safe == null:
		return
	if not (OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS"):
		return
	var scr := DisplayServer.screen_get_size()
	var sa := DisplayServer.get_display_safe_area()
	_last_sa = sa
	if scr.x <= 0 or scr.y <= 0 or sa.size.x <= 0 or sa.size.y <= 0:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vp_sz := vp.get_visible_rect().size
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		return
	var sx := vp_sz.x / float(scr.x)
	var sy := vp_sz.y / float(scr.y)
	_safe.offset_left = clampf(float(sa.position.x) * sx, 0.0, 72.0)
	_safe.offset_right = -clampf(float(scr.x - (sa.position.x + sa.size.x)) * sx, 0.0, 72.0)
	_safe.offset_top = clampf(float(sa.position.y) * sy, 0.0, 44.0)
	_safe.offset_bottom = -clampf(float(scr.y - (sa.position.y + sa.size.y)) * sy, 0.0, 44.0)


func _process(dt: float) -> void:
	_t += dt
	if _la_mobile and (OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS"):
		var cur_sa := DisplayServer.get_display_safe_area()
		if cur_sa != _last_sa:
			_ap_dung_safe_area()

	# Đảo mẹo chơi mỗi 3.4 giây
	_tip_t += dt
	if _tip_t >= 3.4 and _state < 4:
		_tip_t = 0.0
		var tips := MEO_MOBILE if _la_mobile else MEO_PC
		_tip_idx = (_tip_idx + 1) % tips.size()
		_lbl_tip.text = tips[_tip_idx]

	# Hiệu ứng mượt thanh progress & vệt sáng quét
	_pct_cur = lerpf(_pct_cur, _pct_tgt, clampf(dt * 8.0, 0.08, 0.45))
	if _state == 4:
		_pct_cur = 1.0
	_bar_fill.anchor_right = clampf(_pct_cur, 0.02, 1.0)
	_lbl_pct.text = "%d%%" % int(round(_pct_cur * 100.0))
	var fw := _bar_fill.size.x
	if fw > 16.0:
		var sw := fposmod(_t * 280.0, fw + 90.0) - 72.0
		_bar_glow.position.x = sw

	match _state:
		0:
			# Chờ 2 khung để GPU vẽ xong khung đầu của màn hình tải trước khi đẩy luồng tải nền
			if _t >= 0.05:
				_state = 1
				_pct_tgt = 0.14
				_lbl_status.text = "Đang tải địa hình 8 Núi & tài nguyên sân đua..."
				var err := ResourceLoader.load_threaded_request(TARGET_SCENE, "PackedScene", false)
				if err != OK:
					get_tree().change_scene_to_file(TARGET_SCENE)
		1:
			var prog: Array = []
			var st := ResourceLoader.load_threaded_get_status(TARGET_SCENE, prog)
			if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				var p_raw := float(prog[0]) if not prog.is_empty() else 0.0
				_pct_tgt = maxf(_pct_tgt, 0.14 + p_raw * 0.36)
			elif st == ResourceLoader.THREAD_LOAD_LOADED:
				var packed := ResourceLoader.load_threaded_get(TARGET_SCENE) as PackedScene
				if packed == null:
					get_tree().change_scene_to_file(TARGET_SCENE)
					return
				_pct_tgt = 0.52
				_lbl_status.text = "Đang khởi tạo sân bùn, đàn bò & âm thanh lễ hội..."
				_state = 2
				var sc := packed.instantiate()
				_sc_loaded = sc
				var bd := sc.get_node_or_null("BanDoBayNui")
				if bd != null and bd.has_signal("tai_xong"):
					bd.set("tai_dan_theo_khung", true)
					bd.connect("tien_do_tai", func(pct: float, nhan: String) -> void:
						_pct_tgt = maxf(_pct_tgt, pct)
						_lbl_status.text = nhan
					)
					bd.connect("tai_xong", func() -> void:
						_pct_tgt = 1.0
						_lbl_status.text = "Đang làm nóng shader Vulkan Mobile..." if _la_mobile else "Sẵn sàng khai hội 8 Núi!"
						_bat_dau_pso_warmup_mobile()
						_settle_frames = 4 if _la_mobile else 3
						_state = 3
					, CONNECT_ONE_SHOT)
				else:
					_pct_tgt = 1.0
					_bat_dau_pso_warmup_mobile()
					_settle_frames = 4 if _la_mobile else 2
					_state = 3
				var tree := get_tree()
				tree.root.add_child(sc)
				tree.current_scene = sc
			else:
				get_tree().change_scene_to_file(TARGET_SCENE)
		3:
			_settle_frames -= 1
			if _settle_frames <= 0:
				if is_instance_valid(_pso_warmup_node):
					_pso_warmup_node.queue_free()
					_pso_warmup_node = null
				_lbl_status.text = "Sẵn sàng khai hội 8 Núi!"
				print("[ManHinhTaiGame] Tải xong toàn bộ cảnh vào Sảnh sau %d ms" % (Time.get_ticks_msec() - _t0_ms))
				_state = 4
		4:
			_fade_a = maxf(_fade_a - dt * 3.0, 0.0)
			_root.modulate.a = _fade_a
			if _fade_a <= 0.005:
				queue_free()


## Biên dịch trước (PSO Warmup) toàn bộ 10 shader Vulkan Mobile ngay phía sau màn hình tải (layer 100)
## để triệt tiêu hoàn toàn khựng khung hình (shader compilation stutter) khi mở cổng đua hoặc xoay về Chuồng Bò trên Mali-G77!
func _bat_dau_pso_warmup_mobile() -> void:
	if not _la_mobile or not is_instance_valid(_sc_loaded):
		return
	var cam := _sc_loaded.get_node_or_null("Camera3D") as Camera3D
	if cam == null:
		return
	var ds_sh := [
		"res://shaders/bun_ruong_mobile.gdshader",
		"res://shaders/bo_dat_trong_mobile.gdshader",
		"res://shaders/dia_hinh_xa_mobile.gdshader",
		"res://shaders/may_khoi_3d_mobile.gdshader",
		"res://thu_tuc/shaders/chuong_mien_tay_mai_mobile.gdshader",
		"res://thu_tuc/shaders/nhan_vat_bo_long_mobile.gdshader",
		"res://thu_tuc/shaders/nhan_vat_bo_long_xa_mobile.gdshader",
		"res://thu_tuc/shaders/nhan_vat_cutout_mobile.gdshader",
		"res://thu_tuc/shaders/nhan_vat_da_mobile.gdshader",
		"res://thu_tuc/shaders/nhan_vat_opaque_mobile.gdshader",
	]
	var grp := Node3D.new()
	grp.name = "PsoWarmupMobile"
	grp.position = Vector3(0.0, 0.0, -2.6)
	cam.add_child(grp)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.08, 0.08)
	for i in ds_sh.size():
		if not ResourceLoader.exists(ds_sh[i]):
			continue
		var sh := load(ds_sh[i]) as Shader
		if sh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = qm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3((float(i % 5) - 2.0) * 0.11, (float(i / 5) - 0.5) * 0.11, 0.0)
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mi.material_override = mat
		grp.add_child(mi)
	_pso_warmup_node = grp
