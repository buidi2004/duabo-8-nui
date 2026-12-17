extends CanvasLayer
## Sảnh Vào Game Chuẩn 3D AAA — "ĐUA BÒ BÁT SƠN · TỈNH MÈO (8 Núi — Vùng Đất Thần Tiên)" (Godot 4.8):
## - Trình chiếu 4 bộ tranh banner sắc nét chuẩn AAA + chế độ Kính Mờ 3D trực tiếp (5 nền chuyển mượt).
## - Shader GPU riêng: Kính mờ thực tế (ui_kinh_mo.gdshader: 9-tap mipmap Kawase blur + viền phản quang + dải ánh sáng xiên)
##   và Trình chiếu banner sắc nét có dải trong suốt gradient (ui_banner_gradient.gdshader: CAS sharpen + Ken Burns + alpha fade).
## - Bố cục 2 tầng hài hòa: Cột điều hướng kính mờ bên trái (5 chế độ + chỉnh nhanh đồ họa/ánh sáng/nền),
##   thẻ thông tin vùng đất thần tiên & thanh chọn 5 banner kính mờ góc dưới phải. Mở/đóng mọi lúc bằng [F5] / [Esc].

signal chon_vao_dua()
signal chon_mua_giai()
signal chon_che_do_mo_rong(tab_idx: int)
signal chon_2_nguoi()
signal chon_kham_pha()
signal chon_chuong_bo()
signal chon_dat_bo_ra_san()
signal chon_cutscene()
signal chon_phim_tat()
signal dong_sanh()

const SH_GLASS := preload("res://shaders/ui_kinh_mo.gdshader")
const SH_GLASS_MOBILE := preload("res://shaders/ui_kinh_mo_mobile.gdshader")

static func _sh_glass_hien_tai() -> Shader:
	if OS.has_feature("mobile") or OS.get_name() == "Android" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]:
		return SH_GLASS_MOBILE
	return SH_GLASS
const SH_BANNER := preload("res://shaders/ui_banner_gradient.gdshader")
const SH_MAY_KHOI := preload("res://shaders/ui_may_khoi_bay.gdshader")
const TEX_MAY_KHOI := preload("res://assets/map/bau_troi/may_cumulus.png")
const FONT_INK := preload("res://assets/ui/fonts/Charm-Bold.ttf")
const FONT_SERIF_INK := preload("res://assets/ui/fonts/Srisakdi-Bold.ttf")
const FONT_UI := preload("res://assets/ui/fonts/BeVietnamPro-Medium.ttf")
const FONT_UI_BOLD := preload("res://assets/ui/fonts/BeVietnamPro-SemiBold.ttf")

const COL_TEXT      := Color(0.96, 0.96, 0.94, 0.98)
const COL_TEXT_SUB  := Color(0.78, 0.81, 0.84, 0.94)
const COL_TEXT_MUTE := Color(0.60, 0.64, 0.69, 0.92)
const COL_ACCENT    := Color(0.92, 0.79, 0.46, 1.00)
const COL_JADE      := Color(0.54, 0.86, 0.72, 0.96)

const DS_BANNER := [
	{
		"id": "binh_minh",
		"ten_ngan": "Bình Minh 8 Núi",
		"tieu_de": "Kim Miêu Sơn · Bình Minh 8 Núi",
		"tag": "ĐỈNH 1/8 · TỈNH MÈO · 1.280M",
		"mo_ta": "Tám ngọn linh sơn vươn trên biển mây ngọc, nắng sớm chiếu xuyên thung lũng đua bò thần tiên Xứ Mèo.",
		"path": "res://assets/ui/banners/banner_bat_son_binh_minh.png",
		"la_3d": false,
		"tint_ribbon": Color(0.98, 0.86, 0.56, 0.16),
		"col_mist": Color(0.98, 0.94, 0.84, 1.0),
		"col_smoke": Color(0.70, 0.90, 0.82, 1.0),
		"col_rim": Color(1.00, 0.88, 0.56, 1.0),
		"mist_a": 0.36,
		"smoke_a": 0.28,
	},
	{
		"id": "mieu_tien",
		"ten_ngan": "Chùa Miêu Tiên",
		"tieu_de": "Hoàng Hôn Chùa Miêu Tiên",
		"tag": "ĐỈNH 3/8 · CỔ TỰ TRÊN MÂY",
		"mo_ta": "Mái ngói vàng cong vút soi bóng hồ sen bậc thang giữa tám tầng núi mờ sương và ngàn đèn lồng chiều tà.",
		"path": "res://assets/ui/banners/banner_hoang_hon_mieu_tien.png",
		"la_3d": false,
		"tint_ribbon": Color(1.00, 0.76, 0.44, 0.15),
		"col_mist": Color(0.98, 0.82, 0.64, 1.0),
		"col_smoke": Color(0.96, 0.78, 0.58, 1.0),
		"col_rim": Color(1.00, 0.72, 0.38, 1.0),
		"mist_a": 0.32,
		"smoke_a": 0.28,
	},
	{
		"id": "suong_tien",
		"ten_ngan": "Đua Sương Tiên",
		"tieu_de": "Thung Lũng Sương Tiên · Bứt Tốc",
		"tag": "TRƯỜNG ĐUA BÙN NGỌC · BÁT SƠN",
		"mo_ta": "Hai đôi bò thần tung bọt nước pha lê giữa lòng chảo tám núi — một vòng hô giữ nhịp, một vòng thả chạm bừa.",
		"path": "res://assets/ui/banners/banner_thung_lung_suong_tien.png",
		"la_3d": false,
		"tint_ribbon": Color(0.68, 0.92, 0.84, 0.15),
		"col_mist": Color(0.86, 0.96, 0.92, 1.0),
		"col_smoke": Color(0.68, 0.92, 0.86, 1.0),
		"col_rim": Color(0.92, 0.98, 0.86, 1.0),
		"mist_a": 0.36,
		"smoke_a": 0.26,
	},
	{
		"id": "hoa_dang",
		"ten_ngan": "Đêm Hoa Đăng",
		"tieu_de": "Đêm Hoa Đăng · Xóm Mèo Trắng",
		"tag": "ĐỈNH 8/8 · THUNG LŨNG ĐÈN TRỜI",
		"mo_ta": "Nghìn hoa đăng vàng bay qua đỉnh núi hình mèo huyền thoại, phản chiếu lung linh trên mặt ruộng lễ hội.",
		"path": "res://assets/ui/banners/banner_dem_hoa_dang_bat_son.png",
		"la_3d": false,
		"khong_hoa_3d": true,
		"tint_ribbon": Color(0.58, 0.84, 0.96, 0.16),
		"col_mist": Color(0.42, 0.58, 0.80, 1.0),
		"col_smoke": Color(0.96, 0.80, 0.48, 1.0),
		"col_rim": Color(1.00, 0.84, 0.52, 1.0),
		"mist_a": 0.28,
		"smoke_a": 0.24,
	},
	{
		"id": "live_3d",
		"ten_ngan": "Sân 3D Kính Mờ",
		"tieu_de": "Trực Tiếp 3D · Vùng Đất 8 Núi",
		"tag": "THỜI GIAN THỰC · KÍNH MỜ VULKAN",
		"mo_ta": "Ngắm trực tiếp sân đua 3D đang vận hành phía sau các lớp kính mờ và dải ánh sáng trong suốt gradient.",
		"path": "",
		"la_3d": true,
		"tint_ribbon": Color(0.92, 0.82, 0.56, 0.12),
		"col_mist": Color(0.92, 0.92, 0.88, 1.0),
		"col_smoke": Color(0.76, 0.90, 0.86, 1.0),
		"col_rim": Color(1.00, 0.88, 0.62, 1.0),
		"mist_a": 0.16,
		"smoke_a": 0.14,
	},
]


## Tiêu đề thư pháp mực tàu thuần Việt: vệt cọ mực tàu hữu cơ + chữ thư pháp Charm-Bold + triện son thuần Việt (0 chữ Hán).
class MucTauTitleCtrl extends Control:
	var _stroke_pts: PackedVector2Array
	var _halo_pts: PackedVector2Array
	var _cached_w := -1.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(378, 92)

	func _rebuild_brush(w: float) -> void:
		_cached_w = w
		var x_end := maxf(w - 78.0, 204.0)
		var cy := 43.0
		var n := 22
		var top_p := PackedVector2Array()
		var bot_p := PackedVector2Array()
		var h_top := PackedVector2Array()
		var h_bot := PackedVector2Array()
		for i in n + 1:
			var t := float(i) / float(n)
			var x := lerpf(0.0, x_end, t)
			# Hình dáng vệt cọ mực tàu: đầu bút đầy mực bên trái, bụng nét lượn nhẹ, vuốt nhọn đuôi cọ khô bên phải
			var entry := clampf(t / 0.08, 0.0, 1.0)
			var exit_t := 1.0 - pow(clampf((t - 0.68) / 0.32, 0.0, 1.0), 1.65)
			var wave := sin(t * PI * 1.45) * 2.2 + cos(t * PI * 3.1) * 0.9
			var half_h := (15.5 + 3.2 * sin(t * PI)) * (0.45 + 0.55 * entry) * maxf(exit_t, 0.06)
			var yc := cy + wave
			top_p.append(Vector2(x, yc - half_h))
			bot_p.append(Vector2(x, yc + half_h))
			h_top.append(Vector2(x, yc - half_h - 4.0))
			h_bot.append(Vector2(x, yc + half_h + 4.0))
		bot_p.reverse()
		h_bot.reverse()
		_stroke_pts = top_p
		_stroke_pts.append_array(bot_p)
		_halo_pts = h_top
		_halo_pts.append_array(h_bot)

	func _draw() -> void:
		var w := size.x
		if absf(w - _cached_w) > 1.0 or _stroke_pts.is_empty():
			_rebuild_brush(w)

		# 1) Dòng phụ lục ngọc phía trên kèm chấm kim cương vàng
		draw_colored_polygon(PackedVector2Array([
			Vector2(4.0, 4.5), Vector2(7.5, 8.0), Vector2(4.0, 11.5), Vector2(0.5, 8.0)
		]), COL_ACCENT)
		var tag_txt := "VÙNG ĐẤT THẦN TIÊN · BÁT SƠN HUYỀN ẢO"
		draw_string(FONT_UI_BOLD, Vector2(14.0, 12.0), tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.0, 0.0, 0.0, 0.72))
		draw_string(FONT_UI_BOLD, Vector2(13.0, 11.0), tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_JADE)

		# 2) Vệt cọ mực tàu hữu cơ + 3 đuôi cọ xước khô + nhũ vàng nhẹ
		draw_colored_polygon(_halo_pts, Color(0.014, 0.018, 0.026, 0.34))
		draw_colored_polygon(_stroke_pts, Color(0.012, 0.015, 0.022, 0.80))
		var x_tail := maxf(w - 84.0, 198.0)
		draw_line(Vector2(x_tail - 16.0, 38.0), Vector2(x_tail + 12.0, 36.0), Color(0.012, 0.015, 0.022, 0.62), 2.2, true)
		draw_line(Vector2(x_tail - 10.0, 44.0), Vector2(x_tail + 18.0, 43.0), Color(0.012, 0.015, 0.022, 0.54), 1.6, true)
		draw_line(Vector2(x_tail - 14.0, 50.0), Vector2(x_tail + 9.0, 51.0), Color(0.012, 0.015, 0.022, 0.48), 1.3, true)
		draw_circle(Vector2(x_tail + 6.0, 31.0), 1.5, Color(0.96, 0.84, 0.52, 0.50))
		draw_circle(Vector2(x_tail + 14.0, 48.0), 1.1, Color(0.56, 0.88, 0.76, 0.45))

		# 3) Đại tự thư pháp mực tàu: "Đua Bò 8 Núi" (Charm-Bold, viền mực tàu đen đậm + lõi ngà sáng)
		var hero_txt := "Đua Bò 8 Núi"
		var hero_pos := Vector2(8.0, 56.0)
		draw_string(FONT_INK, hero_pos + Vector2(2.0, 2.5), hero_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(0.0, 0.0, 0.0, 0.68))
		draw_string_outline(FONT_INK, hero_pos, hero_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 6, Color(0.015, 0.018, 0.025, 0.96))
		draw_string(FONT_INK, hero_pos, hero_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(0.99, 0.96, 0.88, 1.0))

		# 4) Dòng thư pháp phụ: "Tỉnh Mèo · Lễ Hội Sương Tiên" (Srisakdi-Bold ánh vàng, bóng nét rõ trên nền kính)
		var sub_txt := "Tỉnh Mèo  ·  Lễ Hội Sương Tiên"
		var sub_pos := Vector2(6.0, 84.0)
		draw_string(FONT_SERIF_INK, sub_pos + Vector2(1.5, 1.5), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.0, 0.0, 0.0, 0.65))
		draw_string_outline(FONT_SERIF_INK, sub_pos, sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 3, Color(0.02, 0.022, 0.032, 0.94))
		draw_string(FONT_SERIF_INK, sub_pos, sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_ACCENT)

		# 5) Triện Son Thuần Việt góc phải (100% tiếng Việt: 8 NÚI / XỨ MÈO + bóng đỉnh núi tai mèo, 0 chữ Hán!)
		var sw := 56.0
		var sh := 60.0
		var sx := w - sw - 2.0
		var sy := 15.0
		var seal_r := Rect2(sx, sy, sw, sh)
		draw_rect(Rect2(sx + 2.0, sy + 2.0, sw, sh), Color(0.0, 0.0, 0.0, 0.45), true)
		draw_rect(seal_r, Color(0.68, 0.14, 0.11, 0.93), true)
		draw_rect(seal_r, Color(0.96, 0.85, 0.56, 0.86), false, 1.5)
		draw_rect(seal_r.grow(-3.5), Color(0.99, 0.92, 0.76, 0.74), false, 1.0)

		# Họa tiết 2 tai mèo / đỉnh núi nhỏ đầu triện
		var cx := sx + sw * 0.5
		draw_polyline(PackedVector2Array([
			Vector2(cx - 11.0, sy + 12.0),
			Vector2(cx - 6.5, sy + 6.5),
			Vector2(cx - 2.5, sy + 10.5),
			Vector2(cx + 2.5, sy + 10.5),
			Vector2(cx + 6.5, sy + 6.5),
			Vector2(cx + 11.0, sy + 12.0),
		]), Color(0.99, 0.92, 0.76, 0.90), 1.3, true)

		var l1 := "8 NÚI"
		var w1 := FONT_UI_BOLD.get_string_size(l1, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(FONT_UI_BOLD, Vector2(cx - w1 * 0.5, sy + 30.0), l1, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.99, 0.95, 0.84, 0.98))

		draw_line(Vector2(sx + 9.0, sy + 36.0), Vector2(sx + sw - 9.0, sy + 36.0), Color(0.99, 0.90, 0.72, 0.58), 1.0)

		var l2 := "XỨ MÈO"
		var w2 := FONT_UI_BOLD.get_string_size(l2, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		draw_string(FONT_UI_BOLD, Vector2(cx - w2 * 0.5, sy + 50.0), l2, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.99, 0.93, 0.78, 0.96))


## Lớp dải trong suốt gradient tĩnh (3 TextureRect không vẽ lại mỗi khung) + hạt hoa đăng trôi 30Hz (0 cấp phát!).
class EtherealOverlayCtrl extends Control:
	var motes: Array = []
	var accent_col := Color(0.96, 0.84, 0.54, 0.45)
	var time_s := 0.0
	var _redraw_acc := 0.0
	var _grad_rects: Array[TextureRect] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 8088
		for i in 28:
			motes.append({
				"x": rng.randf(),
				"y": rng.randf(),
				"r": rng.randf_range(1.2, 3.0),
				"vy": rng.randf_range(0.008, 0.024),
				"vx": rng.randf_range(-0.006, 0.008),
				"ph": rng.randf_range(0.0, TAU),
				"jade": rng.randf() < 0.32,
			})
		# 3 dải trong suốt gradient biên tĩnh (TextureRect tách riêng -> 0 chi phí vẽ lại khi hạt chuyển động!)
		_add_grad_rect(0.0, 0.0, 1.0, 0.16, _make_grad(Vector2(0.5, 0.0), Vector2(0.5, 1.0), Color(0.025, 0.030, 0.042, 0.58), Color(0.025, 0.030, 0.042, 0.0)))
		_add_grad_rect(0.0, 0.68, 1.0, 1.0, _make_grad(Vector2(0.5, 1.0), Vector2(0.5, 0.0), Color(0.022, 0.026, 0.036, 0.72), Color(0.022, 0.026, 0.036, 0.0)))
		_add_grad_rect(0.0, 0.0, 0.38, 1.0, _make_grad(Vector2(0.0, 0.5), Vector2(1.0, 0.5), Color(0.025, 0.030, 0.042, 0.62), Color(0.025, 0.030, 0.042, 0.0)))

	func set_backdrop_dim(k: float) -> void:
		var a := clampf(k, 0.0, 1.0)
		for tr in _grad_rects:
			if is_instance_valid(tr):
				tr.modulate.a = a

	func _add_grad_rect(al: float, at: float, ar: float, ab: float, tex: GradientTexture2D) -> void:
		var tr := TextureRect.new()
		tr.anchor_left = al
		tr.anchor_top = at
		tr.anchor_right = ar
		tr.anchor_bottom = ab
		tr.offset_left = 0.0
		tr.offset_top = 0.0
		tr.offset_right = 0.0
		tr.offset_bottom = 0.0
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tr)
		_grad_rects.append(tr)

	func _make_grad(p0: Vector2, p1: Vector2, c0: Color, c1: Color) -> GradientTexture2D:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		g.colors = PackedColorArray([c0, Color(c0.r, c0.g, c0.b, c0.a * 0.38), c1])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.width = 64
		tex.height = 64
		tex.fill_from = p0
		tex.fill_to = p1
		return tex

	func step(dt: float) -> void:
		time_s += dt
		_redraw_acc += dt
		if _redraw_acc < 0.033:
			return
		var sdt := _redraw_acc
		_redraw_acc = 0.0
		for m in motes:
			m["y"] = fposmod(float(m["y"]) - float(m["vy"]) * sdt, 1.0)
			m["x"] = fposmod(float(m["x"]) + (float(m["vx"]) + sin(time_s * 0.8 + float(m["ph"])) * 0.004) * sdt, 1.0)
		queue_redraw()

	func _draw() -> void:
		var sz := size
		# Chỉ vẽ 28 hạt sương tiên / hoa đăng lơ lửng ở 30Hz (3 dải gradient tĩnh đã tách thành TextureRect!)
		for m in motes:
			var px := float(m["x"]) * sz.x
			var py := float(m["y"]) * sz.y
			var r := float(m["r"])
			var pulse := 0.55 + 0.45 * sin(time_s * 1.9 + float(m["ph"]))
			var base_c := Color(0.56, 0.90, 0.78) if bool(m["jade"]) else Color(0.98, 0.86, 0.54)
			draw_circle(Vector2(px, py), r * 2.4, Color(base_c.r, base_c.g, base_c.b, 0.12 * pulse))
			draw_circle(Vector2(px, py), r, Color(base_c.r, base_c.g, base_c.b, 0.52 * pulse))


var cau_hinh: Node3D
var anh_sang: AnhSang
var san_dua: Node3D

var dang_mo := false
var _root: Control
var _tex_cache: Array[Texture2D] = []
var _banner_a: TextureRect
var _banner_b: TextureRect
var _mat_a: ShaderMaterial
var _mat_b: ShaderMaterial
var _may_khoi_bg: ColorRect
var _may_khoi_fg: ColorRect
var _mat_may_bg: ShaderMaterial
var _mat_may_fg: ShaderMaterial
var _bat_may_khoi := true
var _saved_3d_scale := -1.0
var _ethereal: EtherealOverlayCtrl

var _cur_idx := 0
var _blend_mode := 1            # 0: Banner Sắc Nét (100%), 1: Hòa Cảnh 3D + Dải Gradient (88%), 2: 3D Thuần
var _last_banner_blend := 1
var _nav_idx := 0
var _auto_cycle := true
var _cycle_t := 0.0
const CYCLE_DUR := 9.0
var _xfade_t := 1.0
var _kb_t := 0.0

# Các widget cập nhật động
var _lbl_status_top: Label
var _lbl_lore_tag: Label
var _lbl_lore_title: Label
var _lbl_lore_desc: Label
var _gal_card: PanelContainer
var _mode_cards: Array[Button] = []
var _mode_cbs: Array[Callable] = []
var _btn_vao_san: Button
var _btn_nhac: Button
var _btn_an_tro: Button
var _card_borders: Array[PanelContainer] = []
var _card_prog_bars: Array[ColorRect] = []
var _btns_dh: Array[Button] = []
var _btns_buoi: Array[Button] = []
var _btns_blend: Array[Button] = []
var _btn_am: Button
var _btn_auto: Button
var _btn_may_khoi: Button
var _btn_cutscene: Button
var _btn_native: Button
var _btn_cas: Button
var _glass_rects: Array[Dictionary] = []
var _la_mobile := false
var _safe_ui: Control
var _thumb_trs: Array[TextureRect] = []
var _lazy_tex_idx := 1
var _lazy_tex_t := 0.0
var _last_safe_area := Rect2i()

var _st_btn: StyleBoxFlat
var _st_btn_h: StyleBoxFlat
var _st_btn_act: StyleBoxFlat
var _st_btn_pri: StyleBoxFlat
var _st_btn_pri_h: StyleBoxFlat
var _st_mode_card: StyleBoxFlat
var _st_mode_card_h: StyleBoxFlat
var _st_mode_sel: StyleBoxFlat
var _st_mode_pri: StyleBoxFlat
var _st_mode_pri_h: StyleBoxFlat
var _st_thumb: StyleBoxFlat
var _st_thumb_act: StyleBoxFlat


func khoi_tao(cfg: Node3D, as_ref: AnhSang, san_ref: Node3D) -> void:
	cau_hinh = cfg
	anh_sang = as_ref
	san_dua = san_ref
	_la_mobile = (_sh_glass_hien_tai() == SH_GLASS_MOBILE)
	layer = 20
	_nap_banner_textures()
	_tao_styles()
	_dung_giao_dien()
	_chon_banner(0, true)
	_dat_nav_focus(0, false)
	var vp := get_viewport()
	if vp:
		vp.size_changed.connect(_dong_bo_kich_thuoc_kinh)
		vp.size_changed.connect(_ap_dung_safe_area_sanh)
	_ap_dung_safe_area_sanh()
	visible = false
	set_process(false)


func _exit_tree() -> void:
	if dang_mo:
		var vp := get_viewport()
		if vp != null:
			vp.disable_3d = false
			if _saved_3d_scale > 0.0:
				vp.scaling_3d_scale = _saved_3d_scale
				_saved_3d_scale = -1.0


func _sfx_ui(loai := "click") -> void:
	if san_dua == null:
		return
	var am: Variant = san_dua.get("am_thanh")
	if is_instance_valid(am) and am.has_method("phat_ui"):
		am.call("phat_ui", loai)


func _doi_nhac_le_hoi() -> void:
	if san_dua == null:
		return
	var am: Variant = san_dua.get("am_thanh")
	if is_instance_valid(am) and am.has_method("doi_bai_nhac_ke_tiep"):
		var ten: String = str(am.call("doi_bai_nhac_ke_tiep"))
		if _btn_nhac:
			_btn_nhac.tooltip_text = "Đổi nhạc lễ hội [L] · Đang phát: %s" % ten
		_cap_nhat_nut_he_thong()


func _tai_1_banner(idx: int) -> Texture2D:
	if idx < 0 or idx >= DS_BANNER.size():
		return null
	if idx < _tex_cache.size() and _tex_cache[idx] != null:
		return _tex_cache[idx]
	var p: String = str(DS_BANNER[idx]["path"])
	if p == "":
		return null
	var tex: Texture2D = null
	if ResourceLoader.exists(p):
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			tex = ResourceLoader.load_threaded_get(p) as Texture2D
		if tex == null:
			tex = load(p) as Texture2D
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	if idx < _tex_cache.size():
		_tex_cache[idx] = tex
	if idx < _thumb_trs.size() and is_instance_valid(_thumb_trs[idx]) and tex != null:
		_thumb_trs[idx].texture = tex
	return tex


func _nap_banner_textures() -> void:
	_tex_cache.clear()
	_tex_cache.resize(DS_BANNER.size())
	_lazy_tex_idx = 1
	# Chỉ nạp ngay Banner 0 lúc khởi động (đã cache sẵn từ màn hình tải -> 0ms!); 3 banner còn lại nạp đa luồng nền (xóa 3 cú khựng 85ms trên luồng chính!)
	_tai_1_banner(0)
	for i in range(1, DS_BANNER.size()):
		if not bool(DS_BANNER[i]["la_3d"]):
			var p: String = str(DS_BANNER[i]["path"])
			if p != "" and ResourceLoader.exists(p):
				ResourceLoader.load_threaded_request(p, "Texture2D")


func _tao_box(bg: Color, bd: Color, bw := 1, rad := 6, px := 10, py := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = px
	s.content_margin_right = px
	s.content_margin_top = py
	s.content_margin_bottom = py
	return s


func _tao_styles() -> void:
	_st_btn = _tao_box(Color(0.10, 0.115, 0.14, 0.62), Color(1.0, 1.0, 1.0, 0.14), 1, 4, 8, 4)
	_st_btn_h = _tao_box(Color(0.18, 0.20, 0.24, 0.80), Color(1.0, 1.0, 1.0, 0.30), 1, 4, 8, 4)
	_st_btn_act = _tao_box(Color(0.24, 0.20, 0.12, 0.86), Color(0.92, 0.79, 0.46, 0.76), 1, 4, 8, 4)
	_st_btn_pri = _tao_box(Color(0.38, 0.29, 0.13, 0.94), COL_ACCENT, 1, 5, 12, 7)
	_st_btn_pri_h = _tao_box(Color(0.48, 0.36, 0.16, 0.98), Color(1.0, 0.90, 0.60), 1, 5, 12, 7)

	_st_mode_card = _tao_box(Color(0.08, 0.095, 0.12, 0.42), Color(1.0, 1.0, 1.0, 0.12), 1, 6, 12, 9)
	_st_mode_card_h = _tao_box(Color(0.14, 0.16, 0.20, 0.68), Color(0.92, 0.79, 0.46, 0.55), 1, 6, 12, 9)
	_st_mode_sel = _tao_box(Color(0.15, 0.165, 0.20, 0.72), Color(0.96, 0.84, 0.52, 0.88), 2, 6, 12, 9)
	_st_mode_pri = _tao_box(Color(0.32, 0.24, 0.11, 0.76), Color(0.92, 0.79, 0.46, 0.88), 1, 6, 12, 10)
	_st_mode_pri_h = _tao_box(Color(0.44, 0.33, 0.15, 0.90), Color(1.0, 0.90, 0.62, 1.0), 2, 6, 12, 10)
	_st_thumb = _tao_box(Color(0.06, 0.07, 0.09, 0.90), Color(1.0, 1.0, 1.0, 0.16), 1, 6, 0, 0)
	_st_thumb_act = _tao_box(Color(0.06, 0.07, 0.09, 0.92), COL_ACCENT, 2, 6, 0, 0)


## Tạo thẻ kính mờ chuẩn Godot 4: PanelContainer 0-margin để shader kính phủ trọn 100% khung ngoài,
## còn nội dung đặt trong MarginContainer con để luôn có lề đều 4 phía cách viền kính sắc nét!
func _tao_glass_card(parent: Node, rad := 8.0, blur := 2.5, px := 16, py := 14, tint_t := Color(0.055, 0.066, 0.086, 0.68), tint_b := Color(0.036, 0.042, 0.056, 0.80)) -> Array:
	var pc := PanelContainer.new()
	var empty := StyleBoxEmpty.new()
	pc.add_theme_stylebox_override("panel", empty)
	parent.add_child(pc)

	var bg := ColorRect.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _sh_glass_hien_tai()
	mat.set_shader_parameter("blur_lod", blur)
	mat.set_shader_parameter("blur_radius", 2.8)
	mat.set_shader_parameter("corner_radius", rad)
	mat.set_shader_parameter("tint_top", tint_t)
	mat.set_shader_parameter("tint_bottom", tint_b)
	mat.set_shader_parameter("rim_color", Color(0.96, 0.90, 0.74, 0.26))
	mat.set_shader_parameter("sheen_color", Color(0.96, 0.88, 0.70, 0.09))
	bg.material = mat
	pc.add_child(bg)
	_glass_rects.append({"host": pc, "mat": mat, "last_sz": Vector2.ZERO})

	var mc := MarginContainer.new()
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_theme_constant_override("margin_left", px)
	mc.add_theme_constant_override("margin_right", px)
	mc.add_theme_constant_override("margin_top", py)
	mc.add_theme_constant_override("margin_bottom", py)
	pc.add_child(mc)
	return [pc, mc]


func _tao_lbl(txt: String, fsz := 12, col := COL_TEXT, dam := false) -> Label:
	var l := Label.new()
	l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", FONT_UI_BOLD if dam else FONT_UI)
	var eff_fsz := maxi(fsz, 11) if _la_mobile else fsz
	l.add_theme_font_size_override("font_size", eff_fsz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.70))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


func _tao_nut_nho(txt: String, cb: Callable, act := false, fsz := 10) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", FONT_UI_BOLD)
	b.add_theme_font_size_override("font_size", maxi(fsz, 12) if _la_mobile else fsz)
	if _la_mobile:
		b.custom_minimum_size = Vector2(0, 34)
	_dat_style_nut_nho(b, act)
	if cb.is_valid():
		b.pressed.connect(func() -> void:
			_sfx_ui("click")
			cb.call()
		)
	return b


func _dat_style_nut_nho(b: Button, act: bool) -> void:
	if b == null:
		return
	b.add_theme_color_override("font_color", COL_ACCENT if act else COL_TEXT_SUB)
	b.add_theme_color_override("font_hover_color", COL_TEXT)
	b.add_theme_stylebox_override("normal", _st_btn_act if act else _st_btn)
	b.add_theme_stylebox_override("hover", _st_btn_h)
	b.add_theme_stylebox_override("pressed", _st_btn_act)


func _tao_the_che_do(tieu_de: String, mo_ta: String, phim: String, cb: Callable, chinh := false) -> Button:
	var card_idx := _mode_cards.size()
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("chinh", chinh)
	b.custom_minimum_size = Vector2(0, (54 if chinh else 48) if _la_mobile else (52 if chinh else 46))
	b.add_theme_stylebox_override("normal", _st_mode_pri if chinh else _st_mode_card)
	b.add_theme_stylebox_override("hover", _st_mode_pri_h if chinh else _st_mode_card_h)
	b.add_theme_stylebox_override("pressed", _st_mode_pri_h if chinh else _st_mode_card_h)
	var wrapped_cb := func() -> void:
		_sfx_ui("chon")
		cb.call()
	b.pressed.connect(wrapped_cb)
	b.mouse_entered.connect(func() -> void:
		if _nav_idx != card_idx:
			_dat_nav_focus(card_idx, false)
	)
	_mode_cards.append(b)
	_mode_cbs.append(wrapped_cb)

	var mg := MarginContainer.new()
	mg.set_anchors_preset(Control.PRESET_FULL_RECT)
	mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mg.add_theme_constant_override("margin_left", 12)
	mg.add_theme_constant_override("margin_right", 12)
	mg.add_theme_constant_override("margin_top", 7)
	mg.add_theme_constant_override("margin_bottom", 7)
	b.add_child(mg)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 8)
	mg.add_child(hb)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	hb.add_child(vb)

	var l1 := _tao_lbl(tieu_de, (15 if chinh else 14) if _la_mobile else (13 if chinh else 12), Color(1.0, 0.96, 0.86) if chinh else COL_TEXT, true)
	var l2 := _tao_lbl(mo_ta, 11 if _la_mobile else 10, Color(0.92, 0.86, 0.74, 0.90) if chinh else COL_TEXT_MUTE)
	vb.add_child(l1)
	vb.add_child(l2)

	if not _la_mobile:
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pill.add_theme_stylebox_override("panel", _tao_box(
			Color(0.05, 0.055, 0.065, 0.78),
			Color(0.92, 0.79, 0.46, 0.60) if chinh else Color(1.0, 1.0, 1.0, 0.22),
			1, 4, 7, 3
		))
		var lk := _tao_lbl(phim, 9, COL_ACCENT if chinh else COL_TEXT_SUB, true)
		pill.add_child(lk)
		hb.add_child(pill)
	return b


func _dat_nav_focus(idx: int, phat_am := false) -> void:
	if _mode_cards.is_empty():
		return
	_nav_idx = posmod(idx, _mode_cards.size())
	for i in _mode_cards.size():
		var b := _mode_cards[i]
		var chinh := bool(b.get_meta("chinh", false))
		var sel := (i == _nav_idx)
		if chinh:
			b.add_theme_stylebox_override("normal", _st_mode_pri_h if sel else _st_mode_pri)
		else:
			b.add_theme_stylebox_override("normal", _st_mode_sel if sel else _st_mode_card)
	if phat_am:
		_sfx_ui("click")


func _dung_giao_dien() -> void:
	_root = Control.new()
	_root.name = "RootLaunchHub"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	# 1) Tầng nền trình chiếu 2 lớp Banner Sắc Nét + Dải Trong Suốt Gradient (chuyển cảnh mượt Ken Burns)
	_mat_a = ShaderMaterial.new()
	_mat_a.shader = SH_BANNER
	_mat_a.set_shader_parameter("sharpen_amt", 0.30)
	_mat_a.set_shader_parameter("vignette_amt", 0.20)
	_banner_a = TextureRect.new()
	_banner_a.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner_a.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner_a.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_banner_a.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_banner_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_a.material = _mat_a
	_root.add_child(_banner_a)

	_mat_b = ShaderMaterial.new()
	_mat_b.shader = SH_BANNER
	_mat_b.set_shader_parameter("sharpen_amt", 0.30)
	_mat_b.set_shader_parameter("vignette_amt", 0.20)
	_mat_b.set_shader_parameter("base_alpha", 0.0)
	_banner_b = TextureRect.new()
	_banner_b.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner_b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner_b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_banner_b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_banner_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_b.material = _mat_b
	_root.add_child(_banner_b)

	# 1B) Tầng Mây Khói Bay Thần Tiên (GPU Perlin-Worley trôi mượt phía sau kính mờ để kính khúc xạ thật!)
	_mat_may_bg = ShaderMaterial.new()
	_mat_may_bg.shader = SH_MAY_KHOI
	_mat_may_bg.set_shader_parameter("tex_may", TEX_MAY_KHOI)
	_mat_may_bg.set_shader_parameter("foreground_mode", 0.0)
	_mat_may_bg.set_shader_parameter("drift_speed", 0.022)
	_mat_may_bg.set_shader_parameter("curling_amt", 0.58)
	_mat_may_bg.set_shader_parameter("time_offset", 1.7)
	_may_khoi_bg = ColorRect.new()
	_may_khoi_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_may_khoi_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_may_khoi_bg.material = _mat_may_bg
	_root.add_child(_may_khoi_bg)

	# 2) Lớp dải trong suốt gradient & hạt hoa đăng sương tiên
	_ethereal = EtherealOverlayCtrl.new()
	_ethereal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_ethereal)

	# 3) BackBufferCopy duy nhất để TẤT CẢ các tấm kính mờ phía trên làm mờ đúng ảnh banner + cảnh 3D thật!
	var bbc := BackBufferCopy.new()
	bbc.copy_mode = BackBufferCopy.COPY_MODE_DISABLED if (_sh_glass_hien_tai() == SH_GLASS_MOBILE) else BackBufferCopy.COPY_MODE_VIEWPORT
	_root.add_child(bbc)

	# 3B) Khung Safe-Area cho toàn bộ thẻ UI sảnh (nền banner vẫn phủ full 100% 19.3:9 không viền đen, còn thẻ UI né nốt ruồi camera!)
	_safe_ui = Control.new()
	_safe_ui.name = "SafeAreaSanh"
	_safe_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_safe_ui)

	# 4A) Thẻ kính mờ ĐIỀU HƯỚNG CHÍNH góc trên trái (tách riêng khỏi thẻ cài đặt dưới để khoe trọn tranh/3D ở khoảng giữa!)
	var nav_pair := _tao_glass_card(
		_safe_ui, 10.0, 2.7, 16, 15,
		Color(0.052, 0.062, 0.082, 0.66),
		Color(0.032, 0.038, 0.052, 0.82)
	)
	var rail: PanelContainer = nav_pair[0]
	var rail_mc: MarginContainer = nav_pair[1]
	var rail_w := 456 if _la_mobile else 410
	var pad_x := 18 if _la_mobile else 26
	var pad_y := 14 if _la_mobile else 24
	rail.set_anchors_preset(Control.PRESET_TOP_LEFT)
	rail.offset_left = pad_x
	rail.offset_top = pad_y
	rail.offset_right = pad_x + rail_w
	rail.custom_minimum_size = Vector2(rail_w, 0)
	rail.mouse_filter = Control.MOUSE_FILTER_STOP

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 7 if _la_mobile else 10)
	rail_mc.add_child(rv)

	# Khối tiêu đề thư pháp mực tàu + Triện Son thuần Việt "Đua Bò 8 Núi · Tỉnh Mèo"
	var muc_tau_hdr := MucTauTitleCtrl.new()
	rv.add_child(muc_tau_hdr)

	var div1 := ColorRect.new()
	div1.custom_minimum_size = Vector2(0, 1)
	div1.color = Color(0.92, 0.79, 0.46, 0.28)
	rv.add_child(div1)

	# 5 thẻ chế độ chơi sắc nét trên nền kính mờ (hỗ trợ chuột + phím ↑/↓ + tay cầm!)
	_mode_cards.clear()
	_mode_cbs.clear()
	var modes_v := VBoxContainer.new()
	modes_v.add_theme_constant_override("separation", 7)
	rv.add_child(modes_v)

	modes_v.add_child(_tao_the_che_do(
		"VÀO ĐUA 2 VÒNG NGAY",
		"Vòng Hô giữ nhịp & Vòng Thả chạm bừa chuẩn luật Lễ Hội 8 Núi",
		"ENTER",
		func() -> void:
			tat()
			chon_vao_dua.emit()
	, true))

	modes_v.add_child(_tao_the_che_do(
		"MÙA GIẢI 8 NÚI · 4 VÒNG",
		"Đấu loại 8 đội · 3 Giống bò · Chăm bò Chuồng Bò & nâng cấp",
		"F7",
		func() -> void:
			tat()
			chon_mua_giai.emit()
	))

	modes_v.add_child(_tao_the_che_do(
		"BẤM GIỜ GHOST · LÔI ĐÀI · THỬ THÁCH",
		"Đua Bóng Ma kỷ lục · Chuỗi thắng Phúc Lợi · 4 bài luyện nài bò",
		"F4",
		func() -> void:
			tat()
			chon_che_do_mo_rong.emit(0)
	))

	modes_v.add_child(_tao_the_che_do(
		"ĐỐI KHÁNG 2 NGƯỜI · Bo3 ĐỔI VAI",
		"Chia đôi màn hình 2 tay cầm Bluetooth · 3 ván đảo vai công bằng" if _la_mobile else "P1 (WASD+Space) vs P2 (Mũi tên+Enter) · 3 ván đảo vai công bằng",
		"F8",
		func() -> void:
			tat()
			chon_2_nguoi.emit()
	))

	modes_v.add_child(_tao_the_che_do(
		"KHÁM PHÁ XỨ MÈO THẦN TIÊN",
		"Xuống bừa đi bộ dạo Chùa Miêu Tiên, Xóm Mèo Trắng & Lũy Tre",
		"E",
		func() -> void:
			tat()
			chon_kham_pha.emit()
	))

	# Nút trải nghiệm chủ đạo: Người chơi tự tay cầm dây mũi dắt đôi bò từ Chuồng Bò ra sân đấu!
	var b_dat_bo_sanh := _tao_nut_nho("DẮT ĐÔI BÒ TỪ CHUỒNG RA SÂN ĐẤU" if _la_mobile else "DẮT ĐÔI BÒ TỪ CHUỒNG RA SÂN ĐẤU  [F]", func() -> void:
		tat()
		chon_dat_bo_ra_san.emit()
	, true, 12 if _la_mobile else 10)
	b_dat_bo_sanh.custom_minimum_size = Vector2(0, 38 if _la_mobile else 32)
	b_dat_bo_sanh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modes_v.add_child(b_dat_bo_sanh)

	# Hàng nút trải nghiệm nhanh: Khu Chuồng Bò 3D · Cutscene · Vào Sân
	var extra_r := HBoxContainer.new()
	extra_r.add_theme_constant_override("separation", 6)
	modes_v.add_child(extra_r)
	var b_cb := _tao_nut_nho("Chuồng Bò" if _la_mobile else "Chuồng Bò [B]", func() -> void:
		tat()
		chon_chuong_bo.emit()
	, false, 12 if _la_mobile else 10)
	b_cb.custom_minimum_size = Vector2(0, 38 if _la_mobile else 32)
	b_cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extra_r.add_child(b_cb)
	var b_cs := _tao_nut_nho("Cutscene" if _la_mobile else "Cutscene [K]", func() -> void:
		tat()
		chon_cutscene.emit()
	, false, 12 if _la_mobile else 10)
	b_cs.custom_minimum_size = Vector2(0, 38 if _la_mobile else 32)
	b_cs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extra_r.add_child(b_cs)
	_btn_vao_san = _tao_nut_nho("Vào Sân" if _la_mobile else "Vào Sân [ESC]", func() -> void:
		tat()
		dong_sanh.emit()
	, false, 12 if _la_mobile else 10)
	_btn_vao_san.custom_minimum_size = Vector2(0, 38 if _la_mobile else 32)
	_btn_vao_san.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extra_r.add_child(_btn_vao_san)

	# 4B) Thẻ kính mờ CÀI ĐẶT NHANH góc dưới trái (gọn nổi riêng, mở thoáng phần giữa bức tranh!)
	var cfg_pair := _tao_glass_card(
		_safe_ui, 10.0, 2.6, 14 if _la_mobile else 15, 10 if _la_mobile else 12,
		Color(0.050, 0.060, 0.080, 0.66),
		Color(0.030, 0.036, 0.050, 0.82)
	)
	var cfg_card: PanelContainer = cfg_pair[0]
	var cfg_mc: MarginContainer = cfg_pair[1]
	cfg_card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	cfg_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cfg_card.offset_left = pad_x
	cfg_card.offset_bottom = -pad_y
	cfg_card.offset_right = pad_x + rail_w
	cfg_card.offset_top = -pad_y
	cfg_card.custom_minimum_size = Vector2(rail_w, 0)
	cfg_card.mouse_filter = Control.MOUSE_FILTER_STOP

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6 if _la_mobile else 7)
	cfg_mc.add_child(cv)

	cv.add_child(_tao_lbl("CHẾ ĐỘ NỀN BANNER & KÍNH MỜ", 11 if _la_mobile else 9, COL_TEXT_MUTE, _la_mobile))
	var r_bl := HBoxContainer.new()
	r_bl.add_theme_constant_override("separation", 5)
	cv.add_child(r_bl)
	_btns_blend.clear()
	var ten_bl := ["Banner Sắc Nét", "Hòa Cảnh 3D", "3D Kính Mờ"]
	for i in 3:
		var idx := i
		var bb := _tao_nut_nho(ten_bl[i], func() -> void:
			_blend_mode = idx
			if idx < 2:
				_last_banner_blend = idx
			if idx == 2:
				_chon_banner(4, false)
			elif _cur_idx == 4:
				_chon_banner(0, false)
			else:
				_ap_dung_shader_blend()
			_cap_nhat_nut_he_thong()
		, i == _blend_mode, 10)
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_blend.append(bb)
		r_bl.add_child(bb)

	cv.add_child(_tao_lbl("ĐỒ HỌA & ÁNH SÁNG 3D", 11 if _la_mobile else 9, COL_TEXT_MUTE, _la_mobile))
	var r_sys := HBoxContainer.new()
	r_sys.add_theme_constant_override("separation", 5)
	cv.add_child(r_sys)
	_btns_dh.clear()
	for i in 3:
		var idx := i
		var bd := _tao_nut_nho(["Thấp", "Vừa", "Cao"][i], func() -> void:
			if cau_hinh and cau_hinh.has_method("ap_dung"):
				cau_hinh.call("ap_dung", idx)
				_saved_3d_scale = -1.0
				_ap_dung_shader_blend()
				_cap_nhat_nut_he_thong()
		, false, 10)
		bd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_dh.append(bd)
		r_sys.add_child(bd)

	var s_v := VSeparator.new()
	s_v.modulate = Color(1, 1, 1, 0.20)
	r_sys.add_child(s_v)

	_btns_buoi.clear()
	for i in 3:
		var idx := i
		var bu := _tao_nut_nho(["Sáng", "Trưa", "Chiều"][i], func() -> void:
			if anh_sang:
				anh_sang.chon_buoi(idx as AnhSang.Buoi)
				_cap_nhat_nut_he_thong()
		, false, 10)
		bu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_btns_buoi.append(bu)
		r_sys.add_child(bu)

	var r_foot := HBoxContainer.new()
	r_foot.add_theme_constant_override("separation", 5)
	cv.add_child(r_foot)
	_btn_am = _tao_nut_nho("Âm: Bật" if _la_mobile else "Âm: Bật [N]", func() -> void:
		if san_dua and san_dua.has_method("chuyen_am_thanh"):
			san_dua.call("chuyen_am_thanh")
			_cap_nhat_nut_he_thong()
	, true, 10)
	_btn_am.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_foot.add_child(_btn_am)

	_btn_may_khoi = _tao_nut_nho("Mây khói: Bật", func() -> void:
		_bat_may_khoi = not _bat_may_khoi
		if cau_hinh and cau_hinh.has_method("dat_may_khoi_bay"):
			cau_hinh.call("dat_may_khoi_bay", _bat_may_khoi)
		_ap_dung_may_khoi()
		_cap_nhat_nut_he_thong()
	, true, 10)
	_btn_may_khoi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_foot.add_child(_btn_may_khoi)

	_btn_auto = _tao_nut_nho("Tự đổi: Bật", func() -> void:
		_auto_cycle = not _auto_cycle
		_cap_nhat_nut_he_thong()
	, true, 10)
	_btn_auto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_foot.add_child(_btn_auto)

	var r_foot2 := HBoxContainer.new()
	r_foot2.add_theme_constant_override("separation", 5)
	cv.add_child(r_foot2)
	_btn_cutscene = _tao_nut_nho("Cutscene: Bật", func() -> void:
		if san_dua and san_dua.has_method("chuyen_bat_cutscene"):
			san_dua.call("chuyen_bat_cutscene")
			_cap_nhat_nut_he_thong()
	, true, 10)
	_btn_cutscene.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_foot2.add_child(_btn_cutscene)

	_btn_native = _tao_nut_nho("Auto-DRS" if _la_mobile else "1080p [F10]", func() -> void:
		if _la_mobile and cau_hinh:
			cau_hinh.set("drs_mobile_bat", not (cau_hinh.get("drs_mobile_bat") == true))
			_cap_nhat_nut_he_thong()
		elif cau_hinh and cau_hinh.has_method("chuyen_native_1080p"):
			cau_hinh.call("chuyen_native_1080p")
			_saved_3d_scale = -1.0
			_ap_dung_shader_blend()
			_cap_nhat_nut_he_thong()
	, _la_mobile, 10)
	_btn_native.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_foot2.add_child(_btn_native)

	_btn_cas = _tao_nut_nho("60 FPS" if _la_mobile else "CAS [F11]", func() -> void:
		if _la_mobile and cau_hinh:
			var cur_fps := int(cau_hinh.get("target_fps_mobile"))
			var nxt_fps := 90 if cur_fps <= 65 else 60
			cau_hinh.set("target_fps_mobile", nxt_fps)
			if OS.has_feature("mobile") or OS.get_name() == "Android":
				Engine.max_fps = nxt_fps
			_cap_nhat_nut_he_thong()
		elif cau_hinh and cau_hinh.has_method("dat_cas"):
			cau_hinh.call("dat_cas", not (cau_hinh.get("bat_cas") == true), 0.42)
			_cap_nhat_nut_he_thong()
	, true, 10)
	_btn_cas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_foot2.add_child(_btn_cas)

	# 5) Thẻ kính mờ GÓC TRÊN PHẢI ôm khít nội dung (không dư khoảng trống phải!)
	var top_pair := _tao_glass_card(
		_safe_ui, 7.0, 2.2, 13, 8,
		Color(0.052, 0.062, 0.082, 0.68),
		Color(0.036, 0.044, 0.060, 0.80)
	)
	var top_card: PanelContainer = top_pair[0]
	var top_mc: MarginContainer = top_pair[1]
	top_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_card.offset_right = -pad_x
	top_card.offset_left = -pad_x
	top_card.offset_top = pad_y
	top_card.mouse_filter = Control.MOUSE_FILTER_STOP

	var thb := HBoxContainer.new()
	thb.add_theme_constant_override("separation", 8)
	top_mc.add_child(thb)
	_lbl_status_top = _tao_lbl("Cúp Bát Sơn: 0  ·  280 đ  ·  Vòng 1/4", 12 if _la_mobile else 11, COL_TEXT_SUB, _la_mobile)
	thb.add_child(_lbl_status_top)
	_btn_nhac = _tao_nut_nho("Nhạc" if _la_mobile else "Nhạc [L]", _doi_nhac_le_hoi, false, 12 if _la_mobile else 10)
	_btn_nhac.tooltip_text = "Đổi qua 12 bài nhạc Việt & Ngũ Âm Khmer [L]"
	thb.add_child(_btn_nhac)
	if not _la_mobile:
		_btn_an_tro = _tao_nut_nho("Ẩn trỏ: Bật", func() -> void:
			var cam_n: Node = san_dua.get("camera") if san_dua else null
			if cam_n != null:
				cam_n.set("tu_dong_an_tro", not (cam_n.get("tu_dong_an_tro") == true))
				_cap_nhat_nut_he_thong()
		, true, 10)
		_btn_an_tro.tooltip_text = "Tự động ẩn trỏ chuột khi vào đua/đi bộ (bấm [Tab] trong game để bật/tắt nhanh)"
		thb.add_child(_btn_an_tro)
	thb.add_child(_tao_nut_nho("Hướng dẫn" if _la_mobile else "Phím [H]", func() -> void:
		tat()
		chon_phim_tat.emit()
	, false, 12 if _la_mobile else 10))

	# 6) Cụm GÓC DƯỚI PHẢI: Thẻ Lore kính mờ + Dải 5 Banner Kính Mờ Sắc Nét
	var br_box := VBoxContainer.new()
	br_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	br_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	br_box.offset_right = -pad_x
	br_box.offset_bottom = -pad_y
	br_box.offset_left = -700 if _la_mobile else -820
	br_box.offset_top = -248
	br_box.add_theme_constant_override("separation", 8 if _la_mobile else 10)
	br_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_ui.add_child(br_box)

	var lore_pair := _tao_glass_card(
		br_box, 8.0, 2.5, 16, 12,
		Color(0.052, 0.064, 0.086, 0.66),
		Color(0.032, 0.040, 0.054, 0.80)
	)
	var lore_card: PanelContainer = lore_pair[0]
	var lore_mc: MarginContainer = lore_pair[1]
	lore_card.size_flags_horizontal = Control.SIZE_SHRINK_END
	lore_card.custom_minimum_size = Vector2(460, 0)
	lore_card.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lore_mc.add_child(lv)

	_lbl_lore_tag = _tao_lbl("ĐỈNH 1/8 · TỈNH MÈO · 1.280M", 11 if _la_mobile else 9, COL_JADE, true)
	_lbl_lore_title = _tao_lbl("Kim Miêu Sơn · Bình Minh 8 Núi", 24 if _la_mobile else 22, COL_ACCENT)
	_lbl_lore_title.add_theme_font_override("font", FONT_INK)
	_lbl_lore_title.add_theme_constant_override("outline_size", 4)
	_lbl_lore_title.add_theme_color_override("font_outline_color", Color(0.02, 0.024, 0.035, 0.94))
	_lbl_lore_desc = _tao_lbl("", 13 if _la_mobile else 11, COL_TEXT_SUB)
	_lbl_lore_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	lv.add_child(_lbl_lore_tag)
	lv.add_child(_lbl_lore_title)
	lv.add_child(_lbl_lore_desc)

	var gal_pair := _tao_glass_card(
		br_box, 8.0, 2.4, 12, 10,
		Color(0.046, 0.056, 0.074, 0.62),
		Color(0.028, 0.034, 0.048, 0.78)
	)
	var gal_card: PanelContainer = gal_pair[0]
	var gal_mc: MarginContainer = gal_pair[1]
	_gal_card = gal_card
	gal_card.size_flags_horizontal = Control.SIZE_SHRINK_END
	gal_card.mouse_filter = Control.MOUSE_FILTER_STOP

	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 6)
	gal_mc.add_child(gv)

	var ghdr := HBoxContainer.new()
	gv.add_child(ghdr)
	var glbl := _tao_lbl("BỘ SƯU TẬP BANNER · 8 NÚI TỈNH MÈO", 11 if _la_mobile else 9, COL_TEXT_MUTE, _la_mobile)
	glbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ghdr.add_child(glbl)
	ghdr.add_child(_tao_lbl("Chạm để đổi nền" if _la_mobile else "[← / →] Đổi nền", 11 if _la_mobile else 9, COL_TEXT_MUTE))

	var thumb_row := HBoxContainer.new()
	thumb_row.add_theme_constant_override("separation", 6 if _la_mobile else 7)
	gv.add_child(thumb_row)

	var th_sz := Vector2(126.0, 74.0) if _la_mobile else Vector2(146.0, 82.0)
	_card_borders.clear()
	_card_prog_bars.clear()
	_thumb_trs.clear()
	_thumb_trs.resize(DS_BANNER.size())
	for i in DS_BANNER.size():
		var idx := i
		var info: Dictionary = DS_BANNER[i]
		var wrap := PanelContainer.new()
		wrap.custom_minimum_size = th_sz
		wrap.add_theme_stylebox_override("panel", _tao_box(Color(0.05, 0.06, 0.08, 0.82), Color(1.0, 1.0, 1.0, 0.16), 1, 6, 0, 0))
		wrap.mouse_filter = Control.MOUSE_FILTER_STOP
		thumb_row.add_child(wrap)
		_card_borders.append(wrap)

		var inner := Control.new()
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(inner)

		if not bool(info["la_3d"]):
			var tr := TextureRect.new()
			tr.set_anchors_preset(Control.PRESET_FULL_RECT)
			tr.texture = _tex_cache[i]
			_thumb_trs[i] = tr
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var tm := ShaderMaterial.new()
			tm.shader = SH_BANNER
			# Thumbnail dùng sẵn mipmap anisotropic sắc nét -> tắt 5-tap CAS & sóng động để tiết kiệm 20 texture taps!
			tm.set_shader_parameter("sharpen_amt", 0.0)
			tm.set_shader_parameter("zoom", 1.02)
			tm.set_shader_parameter("grad_left_col", Color(0.03, 0.04, 0.05, 0.08))
			tm.set_shader_parameter("grad_right_col", Color(0.03, 0.04, 0.05, 0.08))
			tm.set_shader_parameter("grad_bottom_col", Color(0.02, 0.025, 0.035, 0.88))
			tm.set_shader_parameter("grad_bottom_h", 0.48)
			tm.set_shader_parameter("ribbon_col", Color(0.95, 0.85, 0.56, 0.0))
			tm.set_shader_parameter("corner_radius", 5.0)
			tm.set_shader_parameter("rect_size", th_sz)
			tr.material = tm
			inner.add_child(tr)
		else:
			# Thẻ 5: 3D Trực Tiếp (nền kính mờ thuần)
			var live_bg := ColorRect.new()
			live_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
			live_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var lm := ShaderMaterial.new()
			lm.shader = _sh_glass_hien_tai()
			lm.set_shader_parameter("blur_lod", 1.6)
			lm.set_shader_parameter("corner_radius", 5.0)
			lm.set_shader_parameter("rect_size", th_sz)
			lm.set_shader_parameter("tint_top", Color(0.06, 0.11, 0.12, 0.44))
			lm.set_shader_parameter("tint_bottom", Color(0.03, 0.04, 0.06, 0.80))
			live_bg.material = lm
			inner.add_child(live_bg)
			var l3d := _tao_lbl("3D LIVE", 13 if _la_mobile else 12, COL_JADE, true)
			l3d.set_anchors_preset(Control.PRESET_CENTER)
			l3d.offset_left = -38
			l3d.offset_right = 38
			l3d.offset_top = -14
			l3d.offset_bottom = 4
			l3d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			inner.add_child(l3d)

		# Thanh chữ nền kính mờ đáy thẻ
		var lbl_b := _tao_lbl(str(info["ten_ngan"]), 11 if _la_mobile else 10, COL_TEXT, _la_mobile)
		lbl_b.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		lbl_b.offset_left = 7
		lbl_b.offset_right = -7
		lbl_b.offset_top = -22
		lbl_b.offset_bottom = -5
		inner.add_child(lbl_b)

		# Thanh tiến độ đồng mảnh 2px đáy thẻ đang chọn
		var prog := ColorRect.new()
		prog.color = COL_ACCENT
		prog.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		prog.offset_left = 2
		prog.offset_top = -3
		prog.offset_bottom = -1
		prog.offset_right = 2
		prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(prog)
		_card_prog_bars.append(prog)

		# Nút click trong suốt phủ toàn thẻ
		var click := Button.new()
		click.set_anchors_preset(Control.PRESET_FULL_RECT)
		click.flat = true
		click.focus_mode = Control.FOCUS_NONE
		click.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		click.pressed.connect(func() -> void:
			_sfx_ui("chon")
			_chon_banner(idx, false)
			_cycle_t = 0.0
		)
		wrap.add_child(click)

	# 7) Lớp khói sương tiền cảnh siêu mảnh CHỈ PHỦ 38% ĐÁY (tiết kiệm 62% fillrate GPU GTX 1650!)
	_mat_may_fg = ShaderMaterial.new()
	_mat_may_fg.shader = SH_MAY_KHOI
	_mat_may_fg.set_shader_parameter("tex_may", TEX_MAY_KHOI)
	_mat_may_fg.set_shader_parameter("foreground_mode", 1.0)
	_mat_may_fg.set_shader_parameter("drift_speed", 0.032)
	_mat_may_fg.set_shader_parameter("curling_amt", 0.72)
	_mat_may_fg.set_shader_parameter("time_offset", 14.3)
	_may_khoi_fg = ColorRect.new()
	_may_khoi_fg.anchor_left = 0.0
	_may_khoi_fg.anchor_right = 1.0
	_may_khoi_fg.anchor_top = 0.62
	_may_khoi_fg.anchor_bottom = 1.0
	_may_khoi_fg.offset_left = 0.0
	_may_khoi_fg.offset_right = 0.0
	_may_khoi_fg.offset_top = 0.0
	_may_khoi_fg.offset_bottom = 0.0
	_may_khoi_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_may_khoi_fg.material = _mat_may_fg
	_root.add_child(_may_khoi_fg)


func _ap_dung_may_khoi() -> void:
	var on := _bat_may_khoi
	if cau_hinh and cau_hinh.get("bat_may_khoi") != null:
		on = (cau_hinh.get("bat_may_khoi") == true)
		_bat_may_khoi = on
	if _may_khoi_bg:
		_may_khoi_bg.visible = on
	if _may_khoi_fg:
		_may_khoi_fg.visible = on
	if not on or _mat_may_bg == null or _mat_may_fg == null:
		return
	var info: Dictionary = DS_BANNER[_cur_idx]
	var cm: Color = info.get("col_mist", Color(0.96, 0.92, 0.82, 1.0))
	var cs: Color = info.get("col_smoke", Color(0.72, 0.90, 0.84, 1.0))
	var cr: Color = info.get("col_rim", Color(1.0, 0.88, 0.58, 1.0))
	var ma: float = float(info.get("mist_a", 0.32))
	var sa: float = float(info.get("smoke_a", 0.24))
	_mat_may_bg.set_shader_parameter("col_mist", cm)
	_mat_may_bg.set_shader_parameter("col_smoke", cs)
	_mat_may_bg.set_shader_parameter("col_rim", cr)
	_mat_may_bg.set_shader_parameter("mist_alpha", ma)
	_mat_may_bg.set_shader_parameter("smoke_alpha", sa)
	_mat_may_fg.set_shader_parameter("col_mist", cm)
	_mat_may_fg.set_shader_parameter("col_smoke", cs)
	_mat_may_fg.set_shader_parameter("col_rim", cr)
	_mat_may_fg.set_shader_parameter("mist_alpha", ma * 0.42)
	_mat_may_fg.set_shader_parameter("smoke_alpha", sa * 0.46)


func _ap_dung_shader_blend() -> void:
	var info: Dictionary = DS_BANNER[_cur_idx]
	var is_3d := bool(info["la_3d"]) or (_blend_mode == 2)
	if _ethereal:
		_ethereal.set_backdrop_dim(0.95 if is_3d else 0.24)
	if is_3d:
		_banner_a.visible = false
		_banner_b.visible = false
		_mat_a.set_shader_parameter("base_alpha", 0.0)
		_mat_b.set_shader_parameter("base_alpha", 0.0)
		_cap_nhat_ngat_3d(false)
		return
	# Tránh ánh sáng 3D ban ngày lấn sang tranh đêm hoa đăng, đồng thời ngắt render 3D ẩn khi banner phủ kín 100%!
	var no_3d_bleed := (_blend_mode == 0) or bool(info.get("khong_hoa_3d", false))
	_cap_nhat_ngat_3d(no_3d_bleed)
	var alpha_t := 1.0 if no_3d_bleed else 0.88
	var fade_r := 0.0 if no_3d_bleed else 0.22
	var fade_b := 0.0 if no_3d_bleed else 0.12
	var rib: Color = info["tint_ribbon"]
	for m in [_mat_a, _mat_b]:
		m.set_shader_parameter("fade_right", fade_r)
		m.set_shader_parameter("fade_bottom", fade_b)
		m.set_shader_parameter("ribbon_col", rib)
		m.set_shader_parameter("grad_left_col", Color(0.032, 0.038, 0.052, 0.66))
		m.set_shader_parameter("grad_right_col", Color(0.032, 0.038, 0.052, 0.06))
		m.set_shader_parameter("grad_bottom_col", Color(0.025, 0.030, 0.042, 0.72))
	_banner_a.visible = (_banner_a.texture != null)
	_banner_b.visible = (_xfade_t < 0.999 and _banner_b.texture != null)
	_mat_a.set_shader_parameter("base_alpha", alpha_t * _xfade_t)
	_mat_b.set_shader_parameter("base_alpha", alpha_t * (1.0 - _xfade_t))


func _cap_nhat_ngat_3d(ngat: bool) -> void:
	var vp := get_viewport()
	if vp == null or not dang_mo:
		return
	vp.disable_3d = ngat
	# Khi đang hòa 12% cảnh 3D mờ phía sau banner (blend_mode == 1), hạ tạm render scale 3D về 0.50 (-58% pixel shader GTX 1650!)
	if not ngat:
		var is_full_3d := bool(DS_BANNER[_cur_idx]["la_3d"]) or (_blend_mode == 2)
		if not is_full_3d:
			if _saved_3d_scale < 0.0:
				_saved_3d_scale = float(cau_hinh.get("_drs_scale_cur")) if (_la_mobile and is_instance_valid(cau_hinh)) else vp.scaling_3d_scale
			vp.scaling_3d_scale = minf(_saved_3d_scale, 0.52)
		elif _saved_3d_scale > 0.0:
			vp.scaling_3d_scale = float(cau_hinh.get("_drs_scale_cur")) if (_la_mobile and is_instance_valid(cau_hinh)) else _saved_3d_scale
			_saved_3d_scale = -1.0


func _chon_banner(idx: int, tuc_thi := false) -> void:
	idx = posmod(idx, DS_BANNER.size())
	var prev_tex: Texture2D = _banner_a.texture
	_cur_idx = idx
	var info: Dictionary = DS_BANNER[idx]
	if bool(info["la_3d"]):
		_blend_mode = 2
	elif _blend_mode == 2:
		_blend_mode = _last_banner_blend

	var new_tex: Texture2D = _tai_1_banner(idx) if not bool(info["la_3d"]) else null
	if tuc_thi or prev_tex == null or new_tex == null:
		_banner_a.texture = new_tex
		_banner_b.texture = null
		_xfade_t = 1.0
	else:
		_banner_b.texture = prev_tex
		_banner_a.texture = new_tex
		_xfade_t = 0.0

	_cycle_t = 0.0
	_lbl_lore_tag.text = str(info["tag"])
	_lbl_lore_title.text = str(info["tieu_de"])
	_lbl_lore_desc.text = str(info["mo_ta"])
	_ethereal.accent_col = info["tint_ribbon"]
	_ap_dung_shader_blend()
	_ap_dung_may_khoi()

	for i in _card_borders.size():
		var active := (i == _cur_idx)
		_card_borders[i].add_theme_stylebox_override("panel", _st_thumb_act if active else _st_thumb)
		if not active:
			_card_prog_bars[i].offset_right = 2
	_cap_nhat_nut_he_thong()


func _cap_nhat_nut_he_thong() -> void:
	for i in _btns_blend.size():
		_dat_style_nut_nho(_btns_blend[i], i == _blend_mode)
	if cau_hinh:
		var m_cur := int(cau_hinh.get("muc"))
		for i in _btns_dh.size():
			_dat_style_nut_nho(_btns_dh[i], i == m_cur)
	if anh_sang:
		var b_cur := int(anh_sang.buoi)
		for i in _btns_buoi.size():
			_dat_style_nut_nho(_btns_buoi[i], i == b_cur)
	if san_dua:
		var am: Variant = san_dua.get("am_thanh")
		var am_on: bool = is_instance_valid(am) and (am.get("bat_am") == true)
		_btn_am.text = ("Âm: Bật" if _la_mobile else "Âm: Bật [N]") if am_on else ("Âm: Tắt" if _la_mobile else "Âm: Tắt [N]")
		_dat_style_nut_nho(_btn_am, am_on)
		if _btn_nhac and is_instance_valid(am):
			var ten_n := str(am.get("ten_nhac_hien_tai"))
			if ten_n != "":
				_btn_nhac.tooltip_text = "Đổi qua 12 bài nhạc Việt & Ngũ Âm Khmer [L] · Đang phát: %s" % ten_n
		var mg: Variant = san_dua.get("mua_giai")
		if is_instance_valid(mg):
			var cup := int(mg.get("so_cup_vo_dich"))
			var diem := int(mg.get("diem_thuong"))
			var ch := int(mg.get("chang_hien_tai")) + 1
			var ds_ch: Variant = mg.get("CHANG_DAU")
			var tong_v: int = (ds_ch as Array).size() if ds_ch is Array and not (ds_ch as Array).is_empty() else 4
			_lbl_status_top.text = "Cúp Bát Sơn: %d  ·  %d đ  ·  Vòng %d/%d" % [cup, diem, clampi(ch, 1, tong_v), tong_v]
		if _btn_vao_san:
			var tt_d := int(san_dua.get("trang_thai_dua"))
			_btn_vao_san.text = ("Tiếp Tục" if _la_mobile else "Tiếp Tục [ESC]") if (tt_d == 1 or tt_d == 2) else ("Vào Sân" if _la_mobile else "Vào Sân [ESC]")
	if _btn_may_khoi:
		var mk_on: bool = _bat_may_khoi
		if cau_hinh and cau_hinh.get("bat_may_khoi") != null:
			mk_on = (cau_hinh.get("bat_may_khoi") == true)
			_bat_may_khoi = mk_on
		_btn_may_khoi.text = "Mây khói: Bật" if mk_on else "Mây khói: Tắt"
		_dat_style_nut_nho(_btn_may_khoi, mk_on)
	_btn_auto.text = "Tự đổi: Bật" if _auto_cycle else "Tự đổi: Tắt"
	_dat_style_nut_nho(_btn_auto, _auto_cycle)
	if _btn_cutscene and san_dua:
		var cs_on: bool = (san_dua.get("bat_cutscene") == true)
		_btn_cutscene.text = "Cutscene: Bật" if cs_on else "Cutscene: Tắt"
		_dat_style_nut_nho(_btn_cutscene, cs_on)
	if _btn_an_tro and san_dua:
		var cam_n: Variant = san_dua.get("camera")
		var an_on: bool = (cam_n.get("tu_dong_an_tro") == true) if is_instance_valid(cam_n) else true
		_btn_an_tro.text = "Ẩn trỏ: Bật" if an_on else "Ẩn trỏ: Tắt"
		_dat_style_nut_nho(_btn_an_tro, an_on)
	if _btn_native and cau_hinh:
		if _la_mobile:
			var drs_on: bool = (cau_hinh.get("drs_mobile_bat") == true)
			_btn_native.text = "Auto-DRS: Bật" if drs_on else "Auto-DRS: Tắt"
			_dat_style_nut_nho(_btn_native, drs_on)
		else:
			var nat_on: bool = (cau_hinh.get("che_do_native_1080p") == true)
			_btn_native.text = "1080p [F10]" if nat_on else "FSR2 [F10]"
			_dat_style_nut_nho(_btn_native, nat_on)
	if _btn_cas and cau_hinh:
		if _la_mobile:
			var tfps := int(cau_hinh.get("target_fps_mobile"))
			_btn_cas.text = "Mục tiêu: %d FPS" % tfps
			_dat_style_nut_nho(_btn_cas, tfps >= 90)
		else:
			var cas_on: bool = (cau_hinh.get("bat_cas") == true)
			_btn_cas.text = "CAS: Bật [F11]" if cas_on else "CAS: Tắt [F11]"
			_dat_style_nut_nho(_btn_cas, cas_on)


func bat(banner_idx := -1) -> void:
	dang_mo = true
	visible = true
	set_process(true)
	_dat_nav_focus(0, false)
	if banner_idx >= 0:
		_chon_banner(banner_idx, true)
	else:
		_ap_dung_shader_blend()
		_ap_dung_may_khoi()
	_cap_nhat_nut_he_thong()
	_dong_bo_kich_thuoc_kinh()
	if san_dua:
		var am: Variant = san_dua.get("am_thanh")
		if is_instance_valid(am) and am.has_method("dat_sanh_mo"):
			am.call("dat_sanh_mo", true)


func tat() -> void:
	if not dang_mo:
		return
	dang_mo = false
	visible = false
	set_process(false)
	var vp := get_viewport()
	if vp != null:
		vp.disable_3d = false
		if _la_mobile and is_instance_valid(cau_hinh):
			vp.scaling_3d_scale = clampf(float(cau_hinh.get("_drs_scale_cur")), 0.68, 1.0)
			_saved_3d_scale = -1.0
		elif _saved_3d_scale > 0.0:
			vp.scaling_3d_scale = _saved_3d_scale
			_saved_3d_scale = -1.0
	if san_dua:
		var am: Variant = san_dua.get("am_thanh")
		if is_instance_valid(am) and am.has_method("dat_sanh_mo"):
			am.call("dat_sanh_mo", false)


func _ap_dung_safe_area_sanh() -> void:
	if not _la_mobile or _safe_ui == null:
		return
	if not (OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS"):
		return
	var scr := DisplayServer.screen_get_size()
	var safe := DisplayServer.get_display_safe_area()
	_last_safe_area = safe
	if scr.x <= 0 or scr.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vp_sz := vp.get_visible_rect().size
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		return
	var sx := vp_sz.x / float(scr.x)
	var sy := vp_sz.y / float(scr.y)
	_safe_ui.offset_left = clampf(maxf(float(safe.position.x) * sx, 16.0), 0.0, 72.0)
	_safe_ui.offset_right = -clampf(maxf(float(scr.x - (safe.position.x + safe.size.x)) * sx, 16.0), 0.0, 72.0)
	_safe_ui.offset_top = clampf(float(safe.position.y) * sy, 0.0, 44.0)
	_safe_ui.offset_bottom = -clampf(maxf(float(scr.y - (safe.position.y + safe.size.y)) * sy, 10.0), 0.0, 44.0)


func _dong_bo_kich_thuoc_kinh() -> void:
	for item in _glass_rects:
		var host: Control = item["host"]
		var mat: ShaderMaterial = item["mat"]
		if is_instance_valid(host) and mat != null:
			var sz := host.size
			if sz.x > 2.0 and sz.y > 2.0 and sz != item["last_sz"]:
				item["last_sz"] = sz
				mat.set_shader_parameter(&"rect_size", sz)


func _unhandled_input(e: InputEvent) -> void:
	if not dang_mo:
		return
	# Chặn sạch thao tác kéo chuột / cuộn zoom xuyên xuống Camera3D khi Sảnh Vào Game đang mở!
	if e is InputEventMouseButton or e is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		return
	if e is InputEventJoypadButton and e.pressed:
		var jb: int = (e as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_A or jb == JOY_BUTTON_START:
			if _nav_idx >= 0 and _nav_idx < _mode_cbs.size():
				_mode_cbs[_nav_idx].call()
			else:
				_sfx_ui("chon")
				tat()
				chon_vao_dua.emit()
		elif jb == JOY_BUTTON_B:
			_sfx_ui("click")
			tat()
			dong_sanh.emit()
		elif jb == JOY_BUTTON_DPAD_UP:
			_dat_nav_focus(_nav_idx - 1, true)
		elif jb == JOY_BUTTON_DPAD_DOWN:
			_dat_nav_focus(_nav_idx + 1, true)
		elif jb == JOY_BUTTON_DPAD_LEFT or jb == JOY_BUTTON_LEFT_SHOULDER:
			_sfx_ui("chon")
			_chon_banner(_cur_idx - 1, false)
		elif jb == JOY_BUTTON_DPAD_RIGHT or jb == JOY_BUTTON_RIGHT_SHOULDER:
			_sfx_ui("chon")
			_chon_banner(_cur_idx + 1, false)
		get_viewport().set_input_as_handled()
		return
	if not (e is InputEventKey):
		return
	var ke := e as InputEventKey
	var kc: int = ke.keycode
	# Cho phép chụp ảnh F12 đi qua trực tiếp tới cau_hinh_do_hoa
	if kc == KEY_F12:
		return
	if not ke.pressed or ke.echo:
		get_viewport().set_input_as_handled()
		return
	if kc == KEY_UP or kc == KEY_W:
		_dat_nav_focus(_nav_idx - 1, true)
	elif kc == KEY_DOWN or kc == KEY_S:
		_dat_nav_focus(_nav_idx + 1, true)
	elif kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_SPACE:
		if _nav_idx >= 0 and _nav_idx < _mode_cbs.size():
			_mode_cbs[_nav_idx].call()
		else:
			_sfx_ui("chon")
			tat()
			chon_vao_dua.emit()
	elif kc == KEY_ESCAPE or kc == KEY_F5:
		_sfx_ui("click")
		tat()
		dong_sanh.emit()
	elif kc == KEY_H:
		_sfx_ui("click")
		tat()
		chon_phim_tat.emit()
	elif kc == KEY_L:
		_doi_nhac_le_hoi()
	elif kc == KEY_LEFT:
		_sfx_ui("chon")
		_chon_banner(_cur_idx - 1, false)
	elif kc == KEY_RIGHT:
		_sfx_ui("chon")
		_chon_banner(_cur_idx + 1, false)
	elif kc == KEY_F4:
		_sfx_ui("chon")
		tat()
		chon_che_do_mo_rong.emit(0)
	elif kc == KEY_F7:
		_sfx_ui("chon")
		tat()
		chon_mua_giai.emit()
	elif kc == KEY_F8:
		_sfx_ui("chon")
		tat()
		chon_2_nguoi.emit()
	elif kc == KEY_E:
		_sfx_ui("chon")
		tat()
		chon_kham_pha.emit()
	elif kc == KEY_B:
		_sfx_ui("chon")
		tat()
		chon_chuong_bo.emit()
	elif kc == KEY_F:
		_sfx_ui("chon")
		tat()
		chon_dat_bo_ra_san.emit()
	elif kc == KEY_K:
		_sfx_ui("chon")
		tat()
		chon_cutscene.emit()
	elif kc == KEY_N:
		if san_dua and san_dua.has_method("chuyen_am_thanh"):
			san_dua.call("chuyen_am_thanh")
			_cap_nhat_nut_he_thong()
	elif kc == KEY_1 or kc == KEY_2 or kc == KEY_3:
		if anh_sang:
			var bi := 0 if kc == KEY_1 else (1 if kc == KEY_2 else 2)
			anh_sang.chon_buoi(bi as AnhSang.Buoi)
			_cap_nhat_nut_he_thong()
	elif kc == KEY_F1 or kc == KEY_F2 or kc == KEY_F3:
		if cau_hinh and cau_hinh.has_method("ap_dung"):
			var mi := 0 if kc == KEY_F1 else (1 if kc == KEY_F2 else 2)
			cau_hinh.call("ap_dung", mi)
			_saved_3d_scale = -1.0
			_ap_dung_shader_blend()
			_cap_nhat_nut_he_thong()
	elif kc == KEY_F10:
		if cau_hinh and cau_hinh.has_method("chuyen_native_1080p"):
			cau_hinh.call("chuyen_native_1080p")
			_saved_3d_scale = -1.0
			_ap_dung_shader_blend()
			_cap_nhat_nut_he_thong()
	elif kc == KEY_F11:
		if cau_hinh and cau_hinh.has_method("dat_cas"):
			cau_hinh.call("dat_cas", not (cau_hinh.get("bat_cas") == true), 0.42)
			_cap_nhat_nut_he_thong()
	# Nuốt sạch mọi phím còn lại (G, P, R, C, V, F, Tab, Q, Z, WASD...) để không lọt sang gameplay phía sau!
	get_viewport().set_input_as_handled()


func _thu_hoach_banner_nen() -> void:
	if _lazy_tex_idx >= DS_BANNER.size():
		return
	if bool(DS_BANNER[_lazy_tex_idx]["la_3d"]) or _tex_cache[_lazy_tex_idx] != null:
		_lazy_tex_idx += 1
		return
	var p_bg: String = str(DS_BANNER[_lazy_tex_idx]["path"])
	var st_bg := ResourceLoader.load_threaded_get_status(p_bg)
	if st_bg == ResourceLoader.THREAD_LOAD_LOADED:
		var tex_bg := ResourceLoader.load_threaded_get(p_bg) as Texture2D
		_tex_cache[_lazy_tex_idx] = tex_bg
		if _lazy_tex_idx < _thumb_trs.size() and is_instance_valid(_thumb_trs[_lazy_tex_idx]) and tex_bg != null:
			_thumb_trs[_lazy_tex_idx].texture = tex_bg
		_lazy_tex_idx += 1
	elif st_bg == ResourceLoader.THREAD_LOAD_FAILED or st_bg == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_tai_1_banner(_lazy_tex_idx)
		_lazy_tex_idx += 1


func _process(dt: float) -> void:
	_thu_hoach_banner_nen()
	if not dang_mo:
		return
	var rdt := dt / maxf(Engine.time_scale, 0.05)
	_kb_t += rdt
	_dong_bo_kich_thuoc_kinh()
	if _la_mobile and (OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS"):
		var cur_sa := DisplayServer.get_display_safe_area()
		if cur_sa != _last_safe_area:
			_ap_dung_safe_area_sanh()

	# Chuyển động Ken Burns chỉ chạy khi đang hiển thị ảnh banner (bỏ qua ở chế độ 3D thuần)
	if _banner_a != null and _banner_a.visible:
		var z := 1.035 + 0.025 * sin(_kb_t * 0.22)
		var px := 0.012 * sin(_kb_t * 0.16)
		var py := 0.006 * cos(_kb_t * 0.19)
		_mat_a.set_shader_parameter(&"zoom", z)
		_mat_a.set_shader_parameter(&"pan", Vector2(px, py))

	if _xfade_t < 1.0:
		_xfade_t = minf(_xfade_t + rdt * 1.15, 1.0)
		_ap_dung_shader_blend()

	if _auto_cycle and _blend_mode != 2:
		var hover_gal := _gal_card != null and _gal_card.get_global_rect().has_point(get_viewport().get_mouse_position())
		if not hover_gal:
			_cycle_t += rdt
		var ratio := clampf(_cycle_t / CYCLE_DUR, 0.0, 1.0)
		if _cur_idx < _card_prog_bars.size():
			_card_prog_bars[_cur_idx].offset_right = 2.0 + 142.0 * ratio
		if _cycle_t >= CYCLE_DUR:
			_cycle_t = 0.0
			_chon_banner((_cur_idx + 1) % 4, false)

	_ethereal.step(rdt)
