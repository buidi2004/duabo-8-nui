extends CanvasLayer
## Chế độ 2 Người Chơi Chung Màn Hình (Local 2-Player Split-Screen — Godot 4.8 Forward+):
## - Chia đôi màn hình Trái (P1: Đôi Sau · WASD + Space) / Phải (P2: Đôi Trước · Mũi Tên + Enter)
## - Dùng chung 1 World3D qua 2 SubViewport (FSR2 scale 0.67 mỗi nửa -> nhẹ mượt trên GTX 1650)
## - HUD tối giản đồng bộ phong cách Obsidian-Ink + Telemetry tốc độ, sức bền, trượt bừa & Δv rút ngắn.

signal thoat_2p()
signal dua_lai_2p()

const FONT_INK := preload("res://assets/ui/fonts/Charm-Bold.ttf")
const FONT_UI := preload("res://assets/ui/fonts/BeVietnamPro-Medium.ttf")
const FONT_UI_BOLD := preload("res://assets/ui/fonts/BeVietnamPro-SemiBold.ttf")

const COL_BG       := Color(0.048, 0.052, 0.058, 0.84)
const COL_BG_MID   := Color(0.044, 0.048, 0.054, 0.94)
const COL_BG_WELL  := Color(0.026, 0.029, 0.034, 0.88)
const COL_BORDER   := Color(1.00, 1.00, 1.00, 0.14)
const COL_TEXT     := Color(0.96, 0.96, 0.94, 0.98)
const COL_TEXT_SUB := Color(0.84, 0.87, 0.90, 0.96)
const COL_MUTE     := Color(0.76, 0.79, 0.84, 0.96)
const COL_ACCENT   := Color(0.88, 0.75, 0.44, 1.00)
const COL_P1       := Color(0.58, 0.78, 0.94, 0.96)
const COL_P2       := Color(0.90, 0.68, 0.46, 0.96)
const COL_GOOD     := Color(0.42, 0.78, 0.56, 0.96)
const COL_WARN     := Color(0.88, 0.65, 0.30, 0.96)
const COL_DANGER   := Color(0.88, 0.34, 0.28, 0.98)


## Thẻ Telemetry gọn vẽ vector cho từng người chơi (Tốc độ + Sức bền + Trượt bừa & Thăng bằng).
class PlayerTele2P extends Control:
	var tag := "P1 · ĐÔI SAU"
	var hint := "WASD · Space thúc · S ghìm"
	var accent := COL_P1
	var kmh := 0.0
	var suc_ben := 1.0
	var can_bang := 1.0
	var slip_deg := 0.0
	var cadence_u := 1.0
	var cadence_gold_min := 0.68
	var nhip_vang_mo := false
	var combo_nhip := 0
	var truot_t := 0.0
	var align_right := false

	func _draw() -> void:
		var w := size.x
		var font: Font = FONT_UI_BOLD

		# Dải màu nhận diện mảnh 2px ở mép ngoài
		var bar_x := w - 2.0 if align_right else 0.0
		draw_rect(Rect2(bar_x, 0.0, 2.0, size.y), accent, true)
		var x0 := 0.0 if align_right else 9.0
		var cw := w - 9.0

		# Dòng 1: Nhãn P1/P2 + Combo + tốc độ km/h
		var tag_s := "%s%s" % [tag, (" · ×%d" % combo_nhip) if combo_nhip > 0 else ""]
		draw_string(font, Vector2(x0, 11.0), tag_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_ACCENT if combo_nhip >= 2 else accent)
		var spd := "%.1f km/h" % kmh
		var tw_s := font.get_string_size(spd, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(font, Vector2(x0 + cw - tw_s, 12.0), spd, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_TEXT)

		# Dòng 2: Thanh sức bền 4px
		var y1 := 20.0
		draw_rect(Rect2(x0, y1, cw, 4.0), COL_BG_WELL, true)
		var sb_col := accent if suc_ben > 0.35 else (COL_WARN if suc_ben > 0.22 else COL_DANGER)
		draw_rect(Rect2(x0, y1, cw * clampf(suc_ben, 0.0, 1.0), 4.0), sb_col, true)

		# Dòng 3: Thanh Nhịp Vàng Xà-lul (vùng vàng nổi rõ!)
		var y_nh := 28.0
		draw_rect(Rect2(x0, y_nh, cw, 4.0), COL_BG_WELL, true)
		var gx := x0 + cw * clampf(cadence_gold_min, 0.4, 0.85)
		draw_rect(Rect2(gx, y_nh, x0 + cw - gx, 4.0), Color(0.92, 0.78, 0.32, 0.30), true)
		var nf_col := COL_DANGER if truot_t > 0.0 else (COL_ACCENT if nhip_vang_mo else Color(0.56, 0.60, 0.66, 0.78))
		draw_rect(Rect2(x0, y_nh, cw * clampf(cadence_u, 0.0, 1.0), 4.0), nf_col, true)

		# Dòng 4: Phím gọn / cảnh báo Trượt Bừa + góc trượt & thăng bằng
		var y2 := 44.0
		var st_txt := "⚠ TRƯỢT BỪA · GHÌM!" if truot_t > 0.0 else ("★ NHỊP VÀNG!" if nhip_vang_mo else hint)
		var st_col := COL_DANGER if truot_t > 0.0 else (COL_ACCENT if nhip_vang_mo else COL_MUTE)
		draw_string(font, Vector2(x0, y2), st_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, st_col)
		var slip_txt := "%+.0f° · %d%%" % [slip_deg, int(round(can_bang * 100.0))]
		var tw_sl := font.get_string_size(slip_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var sl_col := COL_DANGER if (can_bang < 0.42 or absf(slip_deg) > 10.0) else COL_TEXT_SUB
		draw_string(font, Vector2(x0 + cw - tw_sl, y2), slip_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, sl_col)


var san_dua: Node3D
var dang_bat := false

var _root: Control
var _vp1: SubViewport
var _vp2: SubViewport
var _cam1: Camera3D
var _cam2: Camera3D
var _tele_p1: PlayerTele2P
var _tele_p2: PlayerTele2P
var _lbl_giua: Label
var _lbl_dem_nguoc: Label
var _t_rung := 0.0
var _t_hud := 0.0
var _prev_gap := -1.0
var _dv_smooth := 0.0
var _last_giua_txt := ""
var _last_giua_col := Color(-1, -1, -1)
var _last_dn_txt := ""
var _last_dn_col := Color(-1, -1, -1)


func _ready() -> void:
	layer = 9
	visible = false
	set_process(false)


func _exit_tree() -> void:
	if dang_bat:
		var vp := get_viewport()
		if vp != null:
			vp.disable_3d = false


func _sfx_ui(loai := "click") -> void:
	if san_dua == null:
		return
	var am: Variant = san_dua.get("am_thanh")
	if is_instance_valid(am) and am.has_method("phat_ui"):
		am.call("phat_ui", loai)


func _tao_box(bg: Color, border: Color, bw := 1, rad := 5, px := 10, py := 7) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = px
	s.content_margin_right = px
	s.content_margin_top = py
	s.content_margin_bottom = py
	return s


func _tao_lbl(txt: String, fsz := 11, col := COL_TEXT) -> Label:
	var l := Label.new()
	l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", FONT_UI)
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


func _tao_nut(txt: String, cb: Callable, chinh := false) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", FONT_UI_BOLD)
	b.add_theme_font_size_override("font_size", 10)
	b.add_theme_color_override("font_color", COL_TEXT if chinh else COL_TEXT_SUB)
	b.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	var bg := Color(0.24, 0.195, 0.11, 0.92) if chinh else Color(0.11, 0.12, 0.135, 0.80)
	var bd := COL_ACCENT if chinh else COL_BORDER
	b.add_theme_stylebox_override("normal", _tao_box(bg, bd, 1, 4, 8, 3))
	b.add_theme_stylebox_override("hover", _tao_box(bg.lightened(0.12), COL_ACCENT, 1, 4, 8, 3))
	b.pressed.connect(func() -> void:
		_sfx_ui("chon" if chinh else "click")
		cb.call()
	)
	return b


func cap_nhat_do_hoa(scale_val: float) -> void:
	var sc := clampf(scale_val, 0.50, 1.0)
	if is_instance_valid(_vp1):
		_vp1.scaling_3d_scale = sc
	if is_instance_valid(_vp2):
		_vp2.scaling_3d_scale = sc


func bat(san: Node3D) -> void:
	if dang_bat:
		return
	san_dua = san
	dang_bat = true
	visible = true
	_prev_gap = -1.0
	_dv_smooth = 0.0
	set_process(true)
	_dung_split_view()
	get_viewport().disable_3d = true


func tat() -> void:
	if not dang_bat:
		return
	dang_bat = false
	visible = false
	set_process(false)
	get_viewport().disable_3d = false
	if is_instance_valid(_root):
		_root.queue_free()
		_root = null
	_vp1 = null
	_vp2 = null
	_cam1 = null
	_cam2 = null


func _dung_split_view() -> void:
	if is_instance_valid(_root):
		_root.queue_free()
	_root = Control.new()
	_root.name = "RootSplit2P"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 0)
	_root.add_child(hbox)

	var w3d: World3D = get_viewport().world_3d

	# Nửa TRÁI: P1 (Đôi Sau · WASD + Space)
	var c1 := SubViewportContainer.new()
	c1.stretch = true
	c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c1.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_child(c1)

	var la_mob_2p := OS.has_feature("mobile") or OS.get_name() == "Android" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]
	_vp1 = SubViewport.new()
	_vp1.world_3d = w3d
	_vp1.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if la_mob_2p else Viewport.SCALING_3D_MODE_FSR
	_vp1.scaling_3d_scale = 0.68 if la_mob_2p else 0.77
	if not la_mob_2p:
		_vp1.fsr_sharpness = 0.55
	_vp1.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if la_mob_2p else Viewport.SCREEN_SPACE_AA_FXAA
	_vp1.msaa_3d = Viewport.MSAA_2X if la_mob_2p else Viewport.MSAA_DISABLED
	_vp1.handle_input_locally = false
	c1.add_child(_vp1)

	_cam1 = Camera3D.new()
	_cam1.fov = 60.0
	_cam1.near = 0.12
	_cam1.far = 35000.0
	_cam1.current = true
	_vp1.add_child(_cam1)

	# Đường chia mảnh tối trầm 2px
	var sep := ColorRect.new()
	sep.color = Color(0.06, 0.065, 0.072, 0.96)
	sep.custom_minimum_size = Vector2(2, 0)
	hbox.add_child(sep)

	# Nửa PHẢI: P2 (Đôi Trước · Mũi Tên + Enter)
	var c2 := SubViewportContainer.new()
	c2.stretch = true
	c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_child(c2)

	_vp2 = SubViewport.new()
	_vp2.world_3d = w3d
	_vp2.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if la_mob_2p else Viewport.SCALING_3D_MODE_FSR
	_vp2.scaling_3d_scale = 0.68 if la_mob_2p else 0.77
	if not la_mob_2p:
		_vp2.fsr_sharpness = 0.55
	_vp2.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if la_mob_2p else Viewport.SCREEN_SPACE_AA_FXAA
	_vp2.msaa_3d = Viewport.MSAA_2X if la_mob_2p else Viewport.MSAA_DISABLED
	_vp2.handle_input_locally = false
	c2.add_child(_vp2)

	_cam2 = Camera3D.new()
	_cam2.fov = 60.0
	_cam2.near = 0.12
	_cam2.far = 35000.0
	_cam2.current = true
	_vp2.add_child(_cam2)

	# HUD P1 (Góc trên trái — nhỏ gọn)
	var p1_box := PanelContainer.new()
	p1_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	p1_box.offset_left = 14
	p1_box.offset_top = 12
	p1_box.offset_right = 266
	p1_box.add_theme_stylebox_override("panel", _tao_box(COL_BG, COL_BORDER, 1, 5, 10, 8))
	_root.add_child(p1_box)
	_tele_p1 = PlayerTele2P.new()
	_tele_p1.tag = "P1 · ĐÔI SAU (ĐUỔI)"
	_tele_p1.hint = "WASD · Space thúc · S ghìm"
	_tele_p1.accent = COL_P1
	_tele_p1.align_right = false
	_tele_p1.custom_minimum_size = Vector2(240, 50)
	p1_box.add_child(_tele_p1)

	# HUD P2 (Góc trên phải — nhỏ gọn)
	var p2_box := PanelContainer.new()
	p2_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	p2_box.offset_right = -14
	p2_box.offset_top = 12
	p2_box.offset_left = -274
	p2_box.add_theme_stylebox_override("panel", _tao_box(COL_BG, COL_BORDER, 1, 5, 10, 8))
	_root.add_child(p2_box)
	_tele_p2 = PlayerTele2P.new()
	_tele_p2.tag = "P2 · ĐÔI TRƯỚC (DẪN)"
	_tele_p2.hint = "Mũi tên · Enter/↑ thúc · ↓ ghìm"
	_tele_p2.accent = COL_P2
	_tele_p2.align_right = true
	_tele_p2.custom_minimum_size = Vector2(240, 50)
	p2_box.add_child(_tele_p2)

	# Thanh trung tâm trên siêu gọn: Tỉ số Bo3 + Vòng Hô/Thả + Khoảng cách + nút R / Đổi sân / F8
	var mid_p := PanelContainer.new()
	mid_p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	mid_p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	mid_p.offset_left = -188
	mid_p.offset_right = 188
	mid_p.offset_top = 12
	mid_p.add_theme_stylebox_override("panel", _tao_box(COL_BG_MID, COL_BORDER, 1, 5, 10, 6))
	_root.add_child(mid_p)
	var vm := VBoxContainer.new()
	vm.add_theme_constant_override("separation", 5)
	mid_p.add_child(vm)
	_lbl_giua = _tao_lbl("Bo3 · P1 0—0 P2 · Ván 1/3", 11, COL_TEXT)
	_lbl_giua.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vm.add_child(_lbl_giua)
	var hm := HBoxContainer.new()
	hm.alignment = BoxContainer.ALIGNMENT_CENTER
	hm.add_theme_constant_override("separation", 6)
	vm.add_child(hm)
	hm.add_child(_tao_nut("Ván kế [R]", func() -> void: dua_lai_2p.emit(), true))
	hm.add_child(_tao_nut("Đổi Sân", func() -> void:
		if san_dua and san_dua.has_method("dat_mat_san"):
			san_dua.call("dat_mat_san", int(san_dua.get("mat_san_idx")) + 1)
	, false))
	hm.add_child(_tao_nut("Thoát [F8/Esc]", func() -> void: thoat_2p.emit(), false))

	# Đếm ngược sắc nét (thư pháp mực tàu)
	_lbl_dem_nguoc = _tao_lbl("", 78, COL_TEXT)
	_lbl_dem_nguoc.add_theme_font_override("font", FONT_INK)
	_lbl_dem_nguoc.set_anchors_preset(Control.PRESET_CENTER)
	_lbl_dem_nguoc.offset_left = -200
	_lbl_dem_nguoc.offset_right = 200
	_lbl_dem_nguoc.offset_top = -100
	_lbl_dem_nguoc.offset_bottom = 20
	_lbl_dem_nguoc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_dem_nguoc.add_theme_constant_override("outline_size", 7)
	_lbl_dem_nguoc.add_theme_color_override("font_outline_color", Color(0.02, 0.022, 0.03, 0.94))
	_lbl_dem_nguoc.visible = false
	_root.add_child(_lbl_dem_nguoc)

	_cap_nhat_cam(1.0)


func _bam_camera_doi(cam: Camera3D, doi: Node3D, he_so: float) -> void:
	if not is_instance_valid(cam) or not is_instance_valid(doi):
		return
	var bua_n: Node3D = doi.get("cum_bua")
	var bo_n: Node3D = doi.get("cum_bo")
	if not is_instance_valid(bua_n) or not is_instance_valid(bo_n) or not bua_n.is_inside_tree():
		return
	var fwd := -bua_n.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 1e-4 else Vector3.FORWARD
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var spd: float = float(doi.get("v"))
	var rung := Vector3(sin(_t_rung * 17.0), cos(_t_rung * 23.0), 0.0) * (0.014 * clampf(spd / 10.0, 0.0, 1.3))
	var desired := bua_n.global_position - fwd * 5.2 + right * 0.35 + Vector3(0.0, 2.75, 0.0) + rung
	var target := bo_n.global_position + fwd * 3.2 + Vector3(0.0, 0.95, 0.0)
	cam.global_position = desired if he_so >= 0.99 else cam.global_position.lerp(desired, he_so)
	cam.look_at(target, Vector3.UP)
	cam.fov = lerpf(cam.fov, 58.0 + clampf((spd - 7.0) * 1.6, 0.0, 9.0), he_so)


func _cap_nhat_cam(he_so: float) -> void:
	if san_dua == null:
		return
	var p1_sau := bool(san_dua.get("p1_la_doi_sau"))
	var d_p1: Node3D = san_dua.get("doi_sau") if p1_sau else san_dua.get("doi_truoc")
	var d_p2: Node3D = san_dua.get("doi_truoc") if p1_sau else san_dua.get("doi_sau")
	_bam_camera_doi(_cam1, d_p1, he_so)
	_bam_camera_doi(_cam2, d_p2, he_so)


func _process(dt: float) -> void:
	if not dang_bat or san_dua == null:
		return
	_t_rung += dt
	_cap_nhat_cam(1.0 - exp(-dt * 10.0))

	_t_hud += dt
	if _t_hud < 0.032:
		return
	var step_dt := _t_hud
	_t_hud = 0.0

	var d_sau: Node3D = san_dua.get("doi_sau")
	var d_truoc: Node3D = san_dua.get("doi_truoc")
	var p1_sau := bool(san_dua.get("p1_la_doi_sau"))
	var d1: Node3D = d_sau if p1_sau else d_truoc
	var d2: Node3D = d_truoc if p1_sau else d_sau
	if is_instance_valid(d1) and is_instance_valid(d2) and is_instance_valid(d_sau) and is_instance_valid(d_truoc):
		if _tele_p1:
			_tele_p1.tag = "P1 · ĐÔI SAU (ĐUỔI)" if p1_sau else "P1 · ĐÔI TRƯỚC (DẪN)"
			_tele_p1.kmh = float(d1.get("v")) * 3.6
			_tele_p1.suc_ben = float(d1.get("suc_ben"))
			_tele_p1.can_bang = float(d1.get("can_bang"))
			_tele_p1.slip_deg = rad_to_deg(float(d1.get("bua_slip_angle")))
			_tele_p1.cadence_u = float(d1.get("cadence_u"))
			_tele_p1.cadence_gold_min = float(d1.get("cadence_gold_min"))
			_tele_p1.nhip_vang_mo = bool(d1.get("nhip_vang_mo"))
			_tele_p1.combo_nhip = int(d1.get("combo_nhip"))
			_tele_p1.truot_t = float(d1.get("truot_bua_t"))
			_tele_p1.queue_redraw()
		if _tele_p2:
			_tele_p2.tag = "P2 · ĐÔI TRƯỚC (DẪN)" if p1_sau else "P2 · ĐÔI SAU (ĐUỔI)"
			_tele_p2.kmh = float(d2.get("v")) * 3.6
			_tele_p2.suc_ben = float(d2.get("suc_ben"))
			_tele_p2.can_bang = float(d2.get("can_bang"))
			_tele_p2.slip_deg = rad_to_deg(float(d2.get("bua_slip_angle")))
			_tele_p2.cadence_u = float(d2.get("cadence_u"))
			_tele_p2.cadence_gold_min = float(d2.get("cadence_gold_min"))
			_tele_p2.nhip_vang_mo = bool(d2.get("nhip_vang_mo"))
			_tele_p2.combo_nhip = int(d2.get("combo_nhip"))
			_tele_p2.truot_t = float(d2.get("truot_bua_t"))
			_tele_p2.queue_redraw()

		var gap: float = d_sau.vi_tri_bua().distance_to(d_truoc.vi_tri_bua())
		if _prev_gap >= 0.0 and step_dt > 0.005:
			_dv_smooth = lerpf(_dv_smooth, clampf((gap - _prev_gap) / step_dt, -12.0, 12.0), 1.0 - exp(-step_dt * 4.5))
		_prev_gap = gap

		var vong: int = int(san_dua.call("vong_hien_tai")) if san_dua.has_method("vong_hien_tai") else 1
		var ten_v := "VÒNG HÔ" if vong == 1 else "VÒNG THẢ"
		var p1s := int(san_dua.get("p1_thang_2p"))
		var p2s := int(san_dua.get("p2_thang_2p"))
		var van_i := int(san_dua.get("van_2p"))
		var ms_names := ["Chuẩn", "Bùn Đặc", "Mưa Sâu"]
		var ms_t: String = ms_names[clampi(int(san_dua.get("mat_san_idx")), 0, 2)]
		var canh_bao := " · SẮP CHẠM!" if (vong >= 2 and gap < 4.5) else ""
		var dv_clean := 0.0 if absf(_dv_smooth) < 0.05 else _dv_smooth
		var dv_str := "0.0" if dv_clean == 0.0 else ("%+.1f" % dv_clean)
		var new_g_txt := "P1 %d—%d P2 · Ván %d/3 · %s (%s) · %.1fm (%s)%s" % [p1s, p2s, van_i, ten_v, ms_t, gap, dv_str, canh_bao]
		if new_g_txt != _last_giua_txt:
			_last_giua_txt = new_g_txt
			_lbl_giua.text = new_g_txt
		var new_g_col := COL_DANGER if (vong >= 2 and gap < 4.5) else (COL_ACCENT if vong >= 2 else COL_TEXT)
		if not new_g_col.is_equal_approx(_last_giua_col):
			_last_giua_col = new_g_col
			_lbl_giua.add_theme_color_override("font_color", new_g_col)

	var tt := int(san_dua.get("trang_thai_dua"))
	if tt == 1:
		var dn := float(san_dua.get("dem_nguoc_t"))
		_lbl_dem_nguoc.visible = true
		var dn_t := "%d" % maxi(1, int(ceilf(dn))) if dn > 0.35 else "HÂY!"
		if dn_t != _last_dn_txt:
			_last_dn_txt = dn_t
			_lbl_dem_nguoc.text = dn_t
		var dn_c := COL_TEXT if dn > 0.35 else COL_ACCENT
		if not dn_c.is_equal_approx(_last_dn_col):
			_last_dn_col = dn_c
			_lbl_dem_nguoc.add_theme_color_override("font_color", dn_c)
	else:
		_lbl_dem_nguoc.visible = false
