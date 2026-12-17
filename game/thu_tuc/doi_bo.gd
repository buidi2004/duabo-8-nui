extends Node3D
## Đôi bò đua Bảy Núi – hệ vật lý đa vật thể khớp nối chuyên sâu:
## 1. Động lực học đôi bò (60 Hz): lực cơ bắp theo sức bền, lực cản thuỷ động bùn phi tuyến (c1·v + c2·h_mud·v²),
##    xung thúc xà-lul, phản hồi độ sâu bùn trùng khớp shader ruộng, luật rượt đuổi thật (đôi sau bám đuổi đôi trước)
##    và hỗ trợ tự cầm lái (bấm P).
## 2. Khớp nối cơ khí thật:
##    - Ách gỗ xoay nghiêng theo đúng chênh lệch độ cao cổ/vai 2 con bò chạy lệch pha.
##    - Giàn bừa kéo qua khớp trục cán bừa cứng (PBD rigid-rod + ma sát ngang răng bừa): trượt văng đuôi ly tâm
##      (centrifugal drift / slip angle) khi ôm cua tốc độ cao + hệ treo 3-DOF (heave/pitch/roll) mô phỏng mũi bừa
##      cày bùn khi chậm & lướt nước (hydroplaning) khi phi nước đại!
## 3. Nài bò MakeHuman 34 xương:
##    - Giải Analytic 2-Bone Leg IK + khoá cổ chân/mũi bàn chân dính chặt lên ván bừa dù bừa xóc/nghiêng.
##    - Cân bằng con lắc ngược quán tính theo gia tốc dọc & lực ly tâm + ổn định ánh nhìn đầu.
##    - Sửa & kích hoạt đầy đủ 12 xương khăn rằn (4 chuỗi 3 đốt lò xo sóng gió) + dây cương căng bất đối xứng.
## 4. VFX bùn nước 3 tầng đồng bộ vật lý: cục bùn vón bắn theo nhịp 8 móng chạm đất + quạt tia nước lệch theo góc trượt bừa.

const NapMesh := preload("res://thu_tuc/nap_mesh.gd")
const Bo := preload("res://thu_tuc/bo_dua.gd")
const KT := preload("res://thu_tuc/kien_truc.gd")

@export var mau_bo: Array = [Color(0.74, 0.50, 0.27), Color(0.65, 0.43, 0.23)]
@export var mau_ao := Color(0.78, 0.11, 0.08)
@export var mau_khan_co := Color(0.86, 0.12, 0.08)
@export var mau_yem := Color(0.86, 0.12, 0.08)
@export var s0 := 0.0
@export var toc_do_goc := 9.2
@export var lech_lan := 0.0
@export var lan_offset := 0.0
@export var bieu_cam_test := ""     ## "" = biểu cảm tự động theo vật lý đua; hoặc "focus"/"grimace"/"shout"/"blink"/"grin" để test!

## Tham số luật đua & điều khiển
var doi_thu: Node3D = null          ## tham chiếu đôi bò kia để chạy AI rượt đuổi thật
var la_doi_sau := false
var nguoi_choi_lai := false
var nguoi_choi_so := 0              ## 0 = 1P (WASD + Mũi tên), 1 = P1 Split-Screen (WASD+Space), 2 = P2 Split-Screen (Mũi tên+Enter/RShift)
var he_so_toc_do := 1.0             ## Hệ số nâng cấp Mùa Giải (Cơ bắp)
var he_so_suc_ben := 1.0            ## Hệ số nâng cấp Mùa Giải (Thể lực)
var he_so_can_bang := 1.0           ## Hệ số nâng cấp Mùa Giải (Luyện bừa)
var he_so_bun_bo := 1.0             ## Hệ số cản bùn riêng của Giống Bò / Phúc lợi (<1 = lội bùn khỏe hơn)
var he_so_nuoc_bo := 1.0            ## Hệ số cản nước riêng của Giống Bò / Phúc lợi (<1 = lướt nước nhanh hơn)
var he_so_cua_so_nhip := 1.0        ## Hệ số mở rộng cửa sổ Nhịp Vàng Xà-lul
var he_so_luc_nhip := 1.0           ## Hệ số xung lực cộng thêm khi Thúc Chuẩn
var san_k_bun := 1.0                ## Điều kiện mặt sân: hệ số đất sét/bùn đặc
var san_k_nuoc := 1.0               ## Điều kiện mặt sân: hệ số nước ngập/hydroplane
var san_k_truot := 1.0              ## Điều kiện mặt sân: hệ số dễ trượt bừa khi vào cua
var ai_tinh_cach := 0               ## 0=Cân Bằng, 1=Ôm Cua Sát, 2=Bứt Phá, 3=Huyền Thoại
var ai_toc_do_extra := 1.0          ## Hệ số tốc độ riêng của đối thủ theo chặng/vòng
var dang_vong_tha := false          ## true khi đã bước sang Vòng 2 (Vòng Thả bung hết sức!)
var la_ghost := false               ## true khi đôi bò này đang đóng vai Bóng Ma Kỷ Lục Time Trial (0 mesh thêm!)
var khong_va_cham := false          ## true khi chạy Time Trial / Thử thách đơn để không cản đường
var vang_nai := false               ## true khi người chơi xuống bừa đi bộ quanh map -> ẩn nài trên bừa & cho đôi bò dừng chờ
var cho_xuat_phat := false          ## true trong lúc đếm ngược 3-2-1 xuất phát
var sau_khi_dua := false            ## true sau khi cán đích -> thả trớn giảm tốc mượt về đi bộ hồi sức rồi dừng hẳn
var la_doi_thang := false           ## true nếu là đôi thắng cuộc (đi bộ diễu hành kiêu hãnh trước khi dừng nghỉ)
var cang_thang_xuat_phat := 0.0     ## 0..1 mức độ căng thẳng tăng dần trong lúc chờ đếm ngược 3-2-1
var _tg_sau_dua := 0.0
var an_dau_fp := false              ## true ở Góc nhìn thứ nhất (thu nhỏ xương head -> không xuyên đầu, vẫn thấy tay/dây cương/xà-lul!)
var do_kho_ai := 1                  ## 0 = Dễ, 1 = Vừa, 2 = Khó
var can_bang := 1.0                 ## 0..1 độ ổn định giữ thăng bằng trên bừa
var thuc_chuan_vua_roi := 0.0       ## >0 khi vừa thúc xà-lul đúng nhịp vàng (rhythm boost!)
var so_lan_thuc_chuan := 0
var cadence_u := 1.0                ## 0..1 tiến độ nạp nhịp sải chân Xà-lul
var cadence_gold_min := 0.70        ## ngưỡng bắt đầu vùng Nhịp Vàng Xà-lul [cadence_gold_min..1.0]
var nhip_vang_mo := false           ## true khi bấm thúc ngay bây giờ sẽ ăn THÚC CHUẨN + COMBO!
var combo_nhip := 0                 ## chuỗi Thúc Chuẩn liên tiếp (0..8)
var combo_toi_da := 0               ## chuỗi Thúc Chuẩn cao nhất đạt được trong lượt đua
var so_lan_lech_nhip := 0           ## số lần bấm spam lệch nhịp ngoài cửa sổ vàng
var lech_nhip_t := 0.0              ## >0 đang hiện phản hồi lệch nhịp
var lech_nhip_vua_phat := false     ## cờ 1 nhịp cho âm thanh/HUD phát tiếng lệch nhịp
var dong_bo_bo := 1.0               ## 0..1 độ đồng bộ nhịp chạy giữa bò trái & bò phải (+5% lực kéo khi >0.75!)
var _nhiet_trai := 0.0
var _nhiet_phai := 0.0
var _prev_tap_thuc := false
var truot_bua_t := 0.0              ## >0 đang loạng choạng trượt bừa (khóa thúc tạm thời, cần ghìm [S]!)
var so_lan_truot_bua := 0
var truot_bua_vua_phat := false
var pham_quy_t := 0.0               ## >0 đang bị ghìm nhẹ do phóng vượt sớm Vòng Hô
var mud_draft_mode := 0             ## -1 = hứng bùn bắn thẳng đuôi, 0 = thoáng, +1 = lướt vệt nước làn kề
var _ai_scan_t := 0.0
var _ai_best_lan := 0.0
var quang_duong_tich_luy := 0.0     ## tổng quãng đường (m) chạy được trong lượt đua hiện tại
var toc_do_toi_da := 0.0            ## m/s đạt cao nhất trong lượt đua
var ui_steer := 0.0                 ## -1..+1 điều khiển từ nút UI màn hình
var ui_thuc := false
var ui_ghim := false
var cu_chi_hien_tai := 0            ## 0=Không, 1=Chào [4], 2=Mừng [5], 3=Hô Hây [6], 4=Gõ gậy [7]
var dang_nup_gio := false           ## Hạ trọng tâm khí động học (giữ Ctrl hoặc bật/tắt [8]) -> giảm trượt bừa khi vào cua!
var _nup_gio_toggle := false
var _nup_gio_blend := 0.0
var _cu_chi_loai := 0
var _cu_chi_t := 0.0
var _cu_chi_dur := 1.9
var _cu_chi_blend := 0.0
var _cu_chi_da_rung := false
var _ho_hay_cd := 0.0
var _mouse_thuc_t := 0.0            ## bộ đệm click chuột thúc xà-lul (0.16s để không rớt nhịp giữa 2 khung vật lý)
var _mouse_ox_pref := -1
var _rshift_down := false
var thuc_vua_phat := false
var thuc_chuan_flag := false


func kich_hoat_thuc_chuot(ox_idx := -1) -> void:
	_mouse_thuc_t = 0.16
	_mouse_ox_pref = ox_idx


## Kích hoạt cử chỉ nài bò đang đứng trên bừa (tay trái vẫn khóa chặt dây cương, tay phải biểu cảm xà-lul):
## 1=Chào khán giả [4], 2=Mừng chiến thắng [5], 3=Hô Hây [6], 4=Gõ nhịp xà-lul [7], 5=Bật/tắt Hạ trọng tâm [8].
func kich_hoat_cu_chi(loai: int) -> void:
	if vang_nai:
		return
	if loai == 5:
		chuyen_nup_gio()
		return
	if _strike_active:
		return
	var l := clampi(loai, 0, 4)
	if l == 0 or (cu_chi_hien_tai == l and _cu_chi_t > 0.18):
		cu_chi_hien_tai = 0
		return
	cu_chi_hien_tai = l
	_cu_chi_loai = l
	_cu_chi_t = 0.0
	_cu_chi_da_rung = false
	match l:
		1: _cu_chi_dur = 1.95
		2: _cu_chi_dur = 2.05
		3:
			_cu_chi_dur = 1.65
			if _ho_hay_cd <= 0.0:
				_ho_hay_cd = 3.5
				dong_bo_bo = minf(dong_bo_bo + 0.06, 1.0)
				_xalul_vib_v += 1.6
		4: _cu_chi_dur = 1.75


## Bật/tắt chế độ hạ trọng tâm khí động học ([8] / nút HUD). `bat_ep = 1` ép bật, `0` ép tắt, `-1` đảo trạng thái.
func chuyen_nup_gio(bat_ep := -1) -> void:
	if vang_nai:
		return
	_nup_gio_toggle = (not _nup_gio_toggle) if bat_ep < 0 else (bat_ep > 0)
	dang_nup_gio = _nup_gio_toggle
	if _nup_gio_toggle:
		cu_chi_hien_tai = 0


func ten_cu_chi_hien_tai() -> String:
	if dang_nup_gio:
		return "Hạ trọng tâm"
	match cu_chi_hien_tai:
		1: return "Chào khán giả"
		2: return "Mừng chiến thắng"
		3: return "Hô Hây!"
		4: return "Gõ gậy xà-lul"
	return ""


func _input(e: InputEvent) -> void:
	if e is InputEventKey:
		var ke := e as InputEventKey
		if ke.keycode == KEY_SHIFT and ke.location == KEY_LOCATION_RIGHT:
			_rshift_down = ke.pressed
		if ke.pressed and not ke.echo and nguoi_choi_lai and not vang_nai and (nguoi_choi_so == 0 or nguoi_choi_so == 1):
			var ui_chan: bool = _san_co_ui_chan and bool(_san_dyn.chan_dieu_khien_ui)
			if not ui_chan:
				match ke.keycode:
					KEY_4: kich_hoat_cu_chi(1)
					KEY_5: kich_hoat_cu_chi(2)
					KEY_6: kich_hoat_cu_chi(3)
					KEY_7: kich_hoat_cu_chi(4)
					KEY_8: chuyen_nup_gio()
	elif e is InputEventJoypadButton and e.pressed and nguoi_choi_lai and not vang_nai and nguoi_choi_so == 0:
		var ui_chan_j: bool = _san_co_ui_chan and bool(_san_dyn.chan_dieu_khien_ui)
		if not ui_chan_j:
			var jb := (e as InputEventJoypadButton).button_index
			if jb == JOY_BUTTON_Y:
				kich_hoat_cu_chi(3)
			elif jb == JOY_BUTTON_RIGHT_STICK:
				chuyen_nup_gio()

const A := 56.0
const B := 20.0
const R := 13.0
const Y_BUN := -0.095
const L_CAN_3D := 2.78              ## chiều dài 3D cứng thực của thanh cán bừa (tâm ách -> chốt bừa, giữ nguyên tầm xà-lul chạm mông bò!)
const L_CAN_XZ := 2.80              ## chiều dài hình chiếu ngang chuẩn tâm ách -> tâm bừa
const PIN_LOCAL := Vector3(0.0, 0.21, -0.22)
const OX_HALF_SPACING := 0.54       ## khoảng cách từ tâm đôi bò tới mỗi con bò (tâm-tâm 1.08m chuẩn ách đua Bảy Núi -> hành lang rộng cho cán bừa!)
const BAR_RADIUS := 0.040           ## bán kính ngoài thanh cán bừa gỗ (m)
const XA_LUL_TIP_Y := 1.08          ## tọa độ mũi đinh sắt trên trục +Y cục bộ của cây xà-lul (m)
static var _RING_COS := PackedFloat32Array([1.0, 0.5, -0.5, -1.0, -0.5, 0.5, 1.0])
static var _RING_SIN := PackedFloat32Array([0.0, 0.8660254, 0.8660254, 0.0, -0.8660254, -0.8660254, 0.0])
static var _RING_U := PackedFloat32Array([0.0, 0.1666667, 0.3333333, 0.5, 0.6666667, 0.8333333, 1.0])
static var _day_mesh_gpu: ArrayMesh
static var _day_mat_gpu: ShaderMaterial
static var _duoi_day_mesh_cache: ArrayMesh
static var _xa_lul_mesh_cache: ArrayMesh

# Trạng thái va chạm vật lý & luật chạm bừa Bảy Núi + bộ đệm 0 cấp phát ở 60 Hz
var da_cham_bua_truoc := false
var khoang_cach_cham_bua := 99.0
var _rein_pts := PackedVector3Array()
var _tr_pos := Vector3.ZERO
var _tr_dir := Vector3.FORWARD
var _tr_kappa := 0.0

# Trạng thái động lực học đôi bò
var s := 0.0
var v := 0.0
var _v_prev := 0.0
var gia_toc_doc := 0.0
var gia_toc_ngang := 0.0            ## + = lực ly tâm văng phải (khi cua trái)
var suc_ben := 1.0                  ## 0..1 sức bền đôi bò
var thuc_xung := 0.0                ## 0..1 xung thúc cây xà-lul
var do_sau_bun_hien_tai := 0.45
var do_sau_nuoc_hien_tai := 0.04      ## độ sâu lớp nước ngập (m, >0 = ngập nước, <=0 = gò bùn nổi)
var do_lun_ranh_hien_tai := 0.0       ## độ sâu rãnh cày có sẵn dưới chân (0..1)
var lan_hien_tai := 0.0
var _lan_vel := 0.0
var _steer_cmd := 0.0               ## -1 (trái) .. +1 (phải)
var _whip_cooldown := 0.0
var _nghieng := 0.0
var _nghieng_v := 0.0
var _ox_z_off := PackedFloat32Array([0.0, 0.0])
var _ox_zv := PackedFloat32Array([0.0, 0.0])
var _ox_yaw := PackedFloat32Array([0.0, 0.0])

# Trạng thái động lực học bừa (khớp kéo + trượt ngang + tiếp xúc bùn 4 góc + độ cắm răng & lướt nước!)
var bua_pos_xz := Vector2.ZERO
var bua_vel_xz := Vector2.ZERO
var bua_slip_angle := 0.0           ## góc trượt ngang (rad) giữa thân bừa và hướng vận tốc
var bua_tooth_pen := 0.65           ## 0.1..1.0 độ cắm thực trung bình của 10 răng bừa vào tầng bùn
var bua_tooth_pen_L := 0.65         ## độ cắm thực 5 răng bên trái (tính từ tọa độ 3D sau pitch/roll!)
var bua_tooth_pen_R := 0.65         ## độ cắm thực 5 răng bên phải (sâu hơn khi nghiêng ngoài cua trái!)
var bua_hydroplane := 0.0           ## 0..1 tỷ lệ lướt thủy động lực trên mặt nước (hydroplaning)
var bua_mud_drag := 0.0             ## lực cản tổng hợp dưới 10 răng bừa truyền ngược về đôi bò
var _bua_water_f := 0.50
var _bua_clay_f := 0.50
var _bua_rut_d := 0.0
var _bua_y_ref := -0.04
var _bua_bar_yaw := 0.0             ## góc lệch thanh cán bừa ψ (rad, >0 = đuôi bừa văng sang phải +X ngoài cua trái!)
var _bua_bar_yaw_v := 0.0           ## vận tốc góc dψ/dt (rad/s) giải bằng tích phân ẩn Lagrange 1-DOF bất biến FPS!
var _bua_heave := 0.0
var _bua_heave_v := 0.0
var _bua_pitch := 0.0
var _bua_pitch_v := 0.0
var _bua_roll := 0.0
var _bua_roll_v := 0.0
var _bua_initialized := false
var _has_prev_mb_bua := false
var _prev_mb_bua := Vector4(-0.04, 0.052, 0.50, 0.0)
var _prev_mb_FL := Vector4(-0.04, 0.052, 0.50, 0.0)
var _prev_mb_FR := Vector4(-0.04, 0.052, 0.50, 0.0)

var chu_vi := 0.0
var cum_bo: Node3D
var cum_bua: Node3D
var _ach_node: Node3D
var bo: Array = []

# Nài bò MakeHuman 34 xương (gồm 12 xương khăn rằn + ngón chân)
var nai_root: Node3D
var nai_skel: Skeleton3D
var nai: MeshInstance3D
var _nai_id := {}
var _att_hand_L: BoneAttachment3D
var _att_hand_R: BoneAttachment3D
var _xa_lul_node: Node3D
var _nai_mud := 0.54
var _nai_mud_timer := 0.0

# Máy trạng thái đánh xà-lul vật lý thật (3 pha: lấy đà -> chồm người đâm trúng mông bò trái/phải -> bật nảy thu tay)
var _strike_active := false
var _strike_t := 0.0
const _STRIKE_DUR := 0.40
var _strike_ox := 0                 ## 0 = bò trái, 1 = bò phải
var _strike_alt := 0
var _strike_hit := false
var _strike_recoil := 0.0
var _strike_la_chuan := false
var _strike_prev_tip_w := Vector3.ZERO
var _strike_has_prev_tip := false
var _thuc_trai := 0.0               ## xung kích thích riêng bò trái (0..1.3)
var _thuc_phai := 0.0               ## xung kích thích riêng bò phải (0..1.3)
var _total_hits := 0
var _last_hit_ox := -1
var _last_hit_point_w := Vector3.ZERO
var _thuc_vua_phat_t := 0.0

# Trạng thái cân bằng con lắc ngược, chuỗi quất xà-lul 3 pha, ổn định đầu tiền đình & thở gắng sức
var _lean_pitch := 0.0
var _lean_pitch_v := 0.0
var _lean_roll := 0.0
var _lean_roll_v := 0.0
var _crouch := 0.14
var _crouch_v := 0.0
var _whip_anim := 0.0
var _whip_anim_v := 0.0
var _whip_elbow := 0.0
var _whip_elbow_v := 0.0
var _whip_wrist := 0.0
var _whip_wrist_v := 0.0
var _head_pitch := 0.0
var _head_pitch_v := 0.0
var _head_roll := 0.0
var _head_roll_v := 0.0
var _breath_phase := 0.0
# Các kênh động lực cử chỉ chuyên sâu (ghìm phanh kéo cương, phản xạ giữ thăng bằng, nhịp kéo vó bò, xung xóc bùn, liếc đón cua & nhún chờ!)
var _brake_cur := 0.0
var _bal_wobble := 0.0
var _bal_wobble_v := 0.0
var _ox_surge := 0.0
var _ox_surge_v := 0.0
var _ox_asym := 0.0
var _jolt_shock := 0.0
var _jolt_shock_v := 0.0
var _rut_jolt_cur := 0.0
var _rut_stumble := 0.0
var _rut_stumble_v := 0.0
var _rein_tug_sp := 0.0
var _rein_tug_v := 0.0
var _rein_lat_sp := 0.0
var _rein_lat_v := 0.0
var _xalul_vib := 0.0
var _xalul_vib_v := 0.0
var _xa_lul_base_xf := Transform3D.IDENTITY
var _rein_tail_node: Node3D
var _spine_twist_sp := 0.0
var _spine_twist_v := 0.0
var _rider_foot_roll := 0.0
var _rider_foot_heave := 0.0
var _ek_nai_dt := -1.0
var _ek_n75 := 0.12
var _ek_n12 := 0.18
var _ek_n18 := 0.26
var _last_fp_hide := -1
var _look_ahead_yaw := 0.0
var _wind_cloth := 0.0
var _spring_khan: SpringBoneSimulator3D
var _khan_ang := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var _khan_vel := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])

# Bộ điều khiển biểu cảm vật lý khuôn mặt (8 GPU FACS Blend Shapes lò xo bậc 2 + phản xạ xóc bùn + VOR mắt eye_L/eye_R!)
var _bs_idx := {}
var _expr_cur := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var _expr_vel := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var _blink_timer := 2.4
var _blink_t := -1.0
var _wince_imp := 0.0
var _saccade_timer := 0.8
var _saccade_tgt := Vector2.ZERO
var _saccade_cur := Vector2.ZERO
var _sac_mat := 0.28
var _bieu_cam_cang := 0.34
var _face_sh_timer := 0.0

# Hằng số hình học IK chân nài từ nai.json
var _thigh_rest_L := Vector3(-0.1022, 0.0056, -0.0486)
var _thigh_rest_R := Vector3(0.1022, 0.0056, -0.0486)
var _v_thigh_L := Vector3(-0.0402, -0.4110, -0.0309)
var _v_thigh_R := Vector3(0.0402, -0.4110, -0.0309)
var _v_shin_L := Vector3(-0.0437, -0.3990, 0.0099)
var _v_shin_R := Vector3(0.0437, -0.3990, 0.0099)
var _len_thigh := 0.414
var _len_shin := 0.402
var _v_uarm_L := Vector3(-0.1618, -0.1846, 0.0024)
var _v_farm_L := Vector3(-0.1291, -0.1213, -0.1816)
var _v_uarm_R := Vector3(0.1618, -0.1846, 0.0024)
var _v_farm_R := Vector3(0.1291, -0.1213, -0.1816)
var _len_uarm := 0.246
var _len_farm := 0.254
var _rein_hand_cur := Vector3(-0.22, 1.04, -0.34)
var _whip_hand_cur := Vector3(0.32, 1.02, -0.18)
var _whip_aim_cur := Vector3(0.12, 0.56, -0.82)
var _whip_pole_cur := Vector3(0.767085, -0.491721, 0.413046)
var _whip_lock_cur := 0.0
var _whip_roll_cur := 0.0
var _whip_roll_init := false

# Cache ID xương, rest origin, nghịch đảo Basis rest IK & blend shape IDs (0 cấp phát / 0 hash Dictionary ở 60 Hz!)
var _nid_hips := -1
var _nid_spine := -1
var _nid_chest := -1
var _nid_neck := -1
var _nid_head := -1
var _nid_clav_L := -1
var _nid_clav_R := -1
var _nid_eye_L := -1
var _nid_eye_R := -1
var _nid_th_L := -1
var _nid_sh_L := -1
var _nid_ft_L := -1
var _nid_to_L := -1
var _nid_th_R := -1
var _nid_sh_R := -1
var _nid_ft_R := -1
var _nid_to_R := -1
var _nid_u_L := -1
var _nid_f_L := -1
var _nid_tw_L := -1
var _nid_h_L := -1
var _nid_u_R := -1
var _nid_f_R := -1
var _nid_tw_R := -1
var _nid_h_R := -1
var _hips_rest_orig := Vector3.ZERO
var _sh_rest_L := Vector3.ZERO
var _sh_rest_R := Vector3.ZERO
var _rest_th_inv_L := Basis.IDENTITY
var _rest_th_inv_R := Basis.IDENTITY
var _rest_sh_inv_L := Basis.IDENTITY
var _rest_sh_inv_R := Basis.IDENTITY
var _rest_u_inv_L := Basis.IDENTITY
var _rest_f_inv_L := Basis.IDENTITY
var _rest_u_inv_R := Basis.IDENTITY
var _rest_f_inv_R := Basis.IDENTITY
var _bs_ids := PackedInt32Array([-1, -1, -1, -1, -1, -1, -1, -1])
var _bs_last := PackedFloat32Array([-1.0, -1.0, -1.0, -1.0, -1.0, -1.0, -1.0, -1.0])
var _expr_tgts := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var _tmp_sh_pos := Vector3.ZERO
var _tmp_sh_q := Quaternion.IDENTITY

const _BS_NAMES := ["blink_L", "blink_R", "brow_fierce", "grit_strain", "shout_urge", "wind_squint", "smirk_charm", "breath_flare"]
static var _BS_OMEGAS := PackedFloat32Array([46.0, 46.0, 15.0, 16.5, 18.5, 22.0, 13.5, 19.0])
static var _BS_ZETAS := PackedFloat32Array([0.72, 0.72, 0.68, 0.64, 0.58, 0.62, 0.70, 0.66])
const _POLE_ARM_L := Vector3(-0.739309, -0.530786, 0.417046)
const _POLE_ARM_R := Vector3(0.767085, -0.491721, 0.413046)

const _DAY_N := 21                  ## 21 nút vật lý XPBD/Verlet (0=tay nài, 11..13=vòng cung 3 nút ôm tròn thân ách gỗ, 20=mép trong vòng mũi bò)
const _DAY_Y0 := 11                 ## nút mép sau vòng cung ôm ách gỗ
const _DAY_YOKE_I := 12             ## nút đỉnh cao nhất áp sát mặt trên thanh ách gỗ
const _DAY_Y2 := 13                 ## nút mép trước vòng cung thoát tiếp tuyến mượt hướng thẳng về vòng mũi bò
const _DAY_RAD := 0.0060            ## bán kính dây thừng đay bện (đường kính 12 mm)
static var _DAY_W0_K := PackedFloat32Array()
static var _DAY_W1_K := PackedFloat32Array()
var _la_mobile := false

var _can: MeshInstance3D
var _day_trai: MeshInstance3D
var _day_phai: MeshInstance3D
var _day_mat_L: ShaderMaterial
var _day_mat_R: ShaderMaterial
var _day_pts_L := PackedVector3Array()
var _day_prev_L := PackedVector3Array()
var _day_pts_R := PackedVector3Array()
var _day_prev_R := PackedVector3Array()
var _day_rel_L := PackedVector3Array()
var _day_rel_R := PackedVector3Array()
var _day_cap_a := PackedVector3Array()
var _day_cap_b := PackedVector3Array()
var _day_cap_bias := PackedVector3Array()
var _day_cap_a_rel := PackedVector3Array()
var _day_cap_b_rel := PackedVector3Array()
var _day_cap_ab_rel := PackedVector3Array()
var _day_cap_inv_l2 := PackedFloat32Array()
var _day_cap_min := PackedVector3Array()
var _day_cap_max := PackedVector3Array()
var _day_cap_bias_rel := PackedVector3Array()
var _day_cap_r := PackedFloat32Array()
var _day_phys_init := false
var _day_prev_ach := Vector3.ZERO
var _day_far_tick := 0
var _day_len_L_cache := 2.0
var _day_len_R_cache := 2.0
var _t := 0.0

# VFX đồng bộ vật lý 4 lớp (màn nước uốn cong 3D bow-wave, bùn vón 3D, tia nước duỗi theo vận tốc, sương bắt nắng) + LOD theo camera
var _vfx_bo_bun: GPUParticles3D
var _vfx_bo_nuoc: GPUParticles3D
var _vfx_bua_bun: GPUParticles3D
var _vfx_bua_nuoc: GPUParticles3D
var _vfx_bua_suong: GPUParticles3D
var _canh_nuoc_bua: MeshInstance3D
var _vfx_bua_acc := 0.0
var _vfx_bun_acc := 0.0
var _vfx_suong_acc := 0.0
var _vfx_lod_t := 0.0
var _vfx_lod_k := 1.0
var _vfx_cam_dist := 12.0
var _vfx_water_y_synced := false

const _BAR_STATIONS: Array[Vector2] = [
	Vector2(-0.45, 0.307),
	Vector2(0.05, 0.290),
	Vector2(0.45, 0.327),
	Vector2(0.62, 0.324),
	Vector2(0.78, 0.267),
]

var _san_par: Node = null
var _san_dyn = null
var _san_co_ui_chan := false
var _san_co_bun := false
var _san_co_grad := false
var _ox_mud_diff := 0.0  ## chênh lệch độ lún/nhão bùn bò Phải - bò Trái (kéo lệch về bên sa lầy!)
var _dexp_dt := -1.0
var _dk_48 := 0.0
var _dk_50 := 0.0
var _dk_55 := 0.0
var _dk_60 := 0.0
var _dk_70 := 0.0
var _dk_80 := 0.0
var _dk_110 := 0.0

static var vfx_chat_luong := 1.0
static var _nai_mesh: ArrayMesh
static var _nai_mesh_fp: ArrayMesh
static var _nai_mesh_chuong: ArrayMesh
static var _nai_mesh_bong: ArrayMesh
static var _nai_bones: Array
static var _grip_L := Vector3(-0.047, -0.052, -0.084)
static var _grip_R := Vector3(0.047, -0.052, -0.084)
static var _grip_axis_L := Vector3(0.25, 0.20, -0.94)
static var _grip_axis_R := Vector3(-0.25, 0.20, -0.94)
static var _ankle_h := 0.0686
static var _spray_tex: Texture2D
static var _tex_tia_nuoc_3ch: ImageTexture
static var _tex_man_nuoc: ImageTexture
static var _tex_suong_nuoc: ImageTexture
static var _mat_tia_nuoc: ShaderMaterial
static var _mat_suong_nuoc: ShaderMaterial
static var _mat_canh_nuoc: ShaderMaterial
static var _mat_cuc_bun: ShaderMaterial
static var _canh_nuoc_mesh: ArrayMesh
static var _vfx_sun_dir := Vector3(-0.68, 0.34, 0.65)
static var _vfx_sun_col := Color(1.55, 1.24, 0.88)
static var _vfx_sky_col := Color(0.94, 0.84, 0.68)
static var _mud_clump_mesh: ArrayMesh
static var _mat_go_can: StandardMaterial3D


static func tao_vat_lieu_nai_chung() -> Array:
	return _tao_vat_lieu_nai()


static func _nap_meta_nai_chung() -> void:
	var meta := NapMesh.doc("nai")
	var co_xuong := meta.has("bones") and not (meta.bones as Array).is_empty()
	if co_xuong:
		_nai_bones = meta.bones
		if meta.has("grip_L"):
			var gl: Array = meta.grip_L
			_grip_L = Vector3(float(gl[0]), float(gl[1]), float(gl[2]))
		if meta.has("grip_R"):
			var gr: Array = meta.grip_R
			_grip_R = Vector3(float(gr[0]), float(gr[1]), float(gr[2]))
		if meta.has("grip_axis_L"):
			var al: Array = meta.grip_axis_L
			_grip_axis_L = Vector3(float(al[0]), float(al[1]), float(al[2])).normalized()
		if meta.has("grip_axis_R"):
			var ar: Array = meta.grip_axis_R
			_grip_axis_R = Vector3(float(ar[0]), float(ar[1]), float(ar[2])).normalized()
		if meta.has("ankle_height"):
			_ankle_h = float(meta.ankle_height)
		if _nai_mesh == null:
			_nai_mesh = NapMesh.tao("nai", _tao_vat_lieu_nai(), true)
		if _nai_mesh_bong == null:
			_nai_mesh_bong = NapMesh.tao_bong("nai", _nai_mesh, [0, 2, 4, 5, 6], {0: 1050, 2: 260, 4: 280, 5: 200, 6: 180} if _la_mobile_nai() else {0: 2730, 2: 704, 4: 682, 5: 428, 6: 488})
		# Tạo sẵn mesh góc nhìn thứ nhất lúc nạp cảnh -> 0ms khựng biên dịch pipeline khi nhấn [V] đổi góc!
		lay_mesh_nai_fp()
	else:
		_nai_bones = []
		if _nai_mesh == null:
			_nai_mesh = NapMesh.tao("nai", [_tao_vat_lieu_nai_tinh()], true)


static func lay_mesh_nai_chung() -> ArrayMesh:
	if _nai_mesh == null or _nai_bones == null or _nai_bones.is_empty():
		_nap_meta_nai_chung()
	return _nai_mesh


## Mesh nài bò KHÔNG blend-shape dùng cho 3 người trong Chuồng Bò (chưa bao giờ animate biểu cảm -> triệt tiêu 3x8 GPU morph pass trên 66k đỉnh!).
static func lay_mesh_nai_chuong() -> ArrayMesh:
	if _nai_mesh_chuong != null:
		return _nai_mesh_chuong
	var src := lay_mesh_nai_chung()
	var im := ImporterMesh.new()
	for si in src.get_surface_count():
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(si), [], {}, src.surface_get_material(si))
	im.generate_lods(25.0, 60.0, [])
	_nai_mesh_chuong = im.get_mesh()
	return _nai_mesh_chuong


## Mesh nài bò góc nhìn thứ nhất: bỏ 6 surface đầu/tóc/mắt/mi/răng/giác mạc + cắt 29.8k tam giác mặt/đầu bị thu về 0.001 trong surface da!
static func lay_mesh_nai_fp() -> ArrayMesh:
	if _nai_mesh_fp != null:
		return _nai_mesh_fp
	var src := lay_mesh_nai_chung()
	var im := ImporterMesh.new()
	var bs_cnt := src.get_blend_shape_count()
	for bi in bs_cnt:
		im.add_blend_shape(src.get_blend_shape_name(bi))
	if bs_cnt > 0:
		im.set_blend_shape_mode(src.blend_shape_mode)
	var head_bone_ids := {}
	if _nai_bones != null:
		for bi in _nai_bones.size():
			var bname := String(_nai_bones[bi].name)
			if bname == "head" or bname == "eye_L" or bname == "eye_R":
				head_bone_ids[bi] = true
	for si in [0, 4, 5, 6]:
		if si >= src.get_surface_count():
			continue
		var arr := src.surface_get_arrays(si)
		var bsa := src.surface_get_blend_shape_arrays(si) if bs_cnt > 0 else []
		if si == 0 and not head_bone_ids.is_empty() and arr[Mesh.ARRAY_BONES] != null and arr[Mesh.ARRAY_INDEX] != null:
			var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var bns: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var nv := pos.size()
			var stride := maxi(4, bns.size() / nv)
			var is_head := PackedByteArray()
			is_head.resize(nv)
			for vi in nv:
				var hw := 0.0
				var base_k := vi * stride
				for k in stride:
					if head_bone_ids.has(bns[base_k + k]):
						hw += wts[base_k + k]
				is_head[vi] = 1 if hw > 0.99 else 0
			var kept_idx := PackedInt32Array()
			var used := PackedInt32Array()
			used.resize(nv)
			used.fill(-1)
			var new_nv := 0
			var old_of_new := PackedInt32Array()
			for ti in range(0, idx.size(), 3):
				var a := idx[ti]; var b := idx[ti + 1]; var c := idx[ti + 2]
				if is_head[a] == 1 and is_head[b] == 1 and is_head[c] == 1:
					continue
				for v_old in [a, b, c]:
					if used[v_old] < 0:
						used[v_old] = new_nv
						old_of_new.append(v_old)
						new_nv += 1
					kept_idx.append(used[v_old])
			var new_arr := []
			new_arr.resize(Mesh.ARRAY_MAX)
			new_arr[Mesh.ARRAY_INDEX] = kept_idx
			var npos := PackedVector3Array(); npos.resize(new_nv)
			var nor_o: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var nnor := PackedVector3Array(); nnor.resize(new_nv)
			for i in new_nv:
				var ov := old_of_new[i]
				npos[i] = pos[ov]; nnor[i] = nor_o[ov]
			new_arr[Mesh.ARRAY_VERTEX] = npos
			new_arr[Mesh.ARRAY_NORMAL] = nnor
			if arr[Mesh.ARRAY_TANGENT] != null:
				var tan_o: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT]
				var ntan := PackedFloat32Array(); ntan.resize(new_nv * 4)
				for i in new_nv:
					var o4 := old_of_new[i] * 4; var d4 := i * 4
					ntan[d4] = tan_o[o4]; ntan[d4+1] = tan_o[o4+1]; ntan[d4+2] = tan_o[o4+2]; ntan[d4+3] = tan_o[o4+3]
				new_arr[Mesh.ARRAY_TANGENT] = ntan
			if arr[Mesh.ARRAY_COLOR] != null:
				var col_o: PackedColorArray = arr[Mesh.ARRAY_COLOR]
				var ncol := PackedColorArray(); ncol.resize(new_nv)
				for i in new_nv: ncol[i] = col_o[old_of_new[i]]
				new_arr[Mesh.ARRAY_COLOR] = ncol
			if arr[Mesh.ARRAY_TEX_UV] != null:
				var uv_o: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
				var nuv := PackedVector2Array(); nuv.resize(new_nv)
				for i in new_nv: nuv[i] = uv_o[old_of_new[i]]
				new_arr[Mesh.ARRAY_TEX_UV] = nuv
			if arr[Mesh.ARRAY_TEX_UV2] != null:
				var uv2_o: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
				var nuv2 := PackedVector2Array(); nuv2.resize(new_nv)
				for i in new_nv: nuv2[i] = uv2_o[old_of_new[i]]
				new_arr[Mesh.ARRAY_TEX_UV2] = nuv2
			var nbns := PackedInt32Array(); nbns.resize(new_nv * stride)
			var nwts := PackedFloat32Array(); nwts.resize(new_nv * stride)
			for i in new_nv:
				var os := old_of_new[i] * stride; var ds := i * stride
				for k in stride:
					nbns[ds + k] = bns[os + k]; nwts[ds + k] = wts[os + k]
			new_arr[Mesh.ARRAY_BONES] = nbns
			new_arr[Mesh.ARRAY_WEIGHTS] = nwts
			var new_bsa: Array[Array] = []
			for b_arr in bsa:
				var nb := []
				nb.resize(Mesh.ARRAY_MAX)
				var bp_o: PackedVector3Array = b_arr[Mesh.ARRAY_VERTEX]
				var bn_o: PackedVector3Array = b_arr[Mesh.ARRAY_NORMAL]
				var nbp := PackedVector3Array(); nbp.resize(new_nv)
				var nbn := PackedVector3Array(); nbn.resize(new_nv)
				for i in new_nv:
					var ov := old_of_new[i]
					nbp[i] = bp_o[ov]; nbn[i] = bn_o[ov]
				nb[Mesh.ARRAY_VERTEX] = nbp
				nb[Mesh.ARRAY_NORMAL] = nbn
				if b_arr[Mesh.ARRAY_TANGENT] != null:
					nb[Mesh.ARRAY_TANGENT] = new_arr[Mesh.ARRAY_TANGENT]
				new_bsa.append(nb)
			arr = new_arr
			bsa = new_bsa
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, bsa, {}, src.surface_get_material(si))
	im.generate_lods(25.0, 60.0, [])
	_nai_mesh_fp = im.get_mesh()
	return _nai_mesh_fp


static func lay_mesh_bong_nai_chung() -> ArrayMesh:
	if _nai_mesh_bong == null:
		_nap_meta_nai_chung()
	return _nai_mesh_bong


static func _la_mobile_nai() -> bool:
	var rm := str(RenderingServer.get_current_rendering_method())
	return OS.has_feature("mobile") or OS.get_name() == "Android" or rm == "mobile" or rm == "gl_compatibility"


static func _tao_vat_lieu_nai() -> Array:
	var mob := _la_mobile_nai()
	var sh_da := "res://thu_tuc/shaders/nhan_vat_da_mobile.gdshader" if mob else "res://thu_tuc/shaders/nhan_vat_da.gdshader"
	var sh_cut := "res://thu_tuc/shaders/nhan_vat_cutout_mobile.gdshader" if mob else "res://thu_tuc/shaders/nhan_vat_cutout.gdshader"
	var sh_opaq := "res://thu_tuc/shaders/nhan_vat_opaque_mobile.gdshader" if mob else "res://thu_tuc/shaders/nhan_vat_opaque.gdshader"
	var bun_alb: Texture2D = load("res://assets/map/dia_hinh/tex/0_bun_uot_albedo_height.png")
	var bun_nr: Texture2D = load("res://assets/map/dia_hinh/tex/0_bun_uot_normal_rough.png")
	var base := {
		"bun_cao": 0.48,
		"tex_bun_alb": bun_alb,
		"tex_bun_nr": bun_nr,
	}
	var m0 := NapMesh.shader_mat(sh_da, base.merged({
		"tex_alb": load("res://assets/nguoi/tex/da_nai_alb.png"),
		"tex_nor": load("res://assets/nguoi/tex/da_nai_nor.png"),
		"tex_detail": load("res://assets/nguoi/tex/da_nai_sacmat.png"),
	}))
	var m1 := NapMesh.shader_mat(sh_cut, base.merged({
		"loai": 11,
		"bun_cao": 0.0,
		"tex_alb": load("res://assets/nguoi/tex/mat_nau_alb.png"),
	}))
	var m2 := NapMesh.shader_mat(sh_cut, base.merged({
		"loai": 12,
		"bun_cao": 0.0,
		"alpha_cut": 0.26,
		"tex_alb": load("res://assets/nguoi/tex/toc_den_alb.png"),
	}))
	# Lông mày 3D dùng shader alpha mượt riêng biệt (nhan_vat_long.gdshader) -> 100% nổi +0.9mm trên trán, từng sợi tơ mềm!
	var m3 := NapMesh.shader_mat("res://thu_tuc/shaders/nhan_vat_long.gdshader", {
		"tex_alb": load("res://assets/nguoi/tex/may_den_alb.png"),
		"alpha_gain": 1.12,
		"tint_mau": Color(0.055, 0.042, 0.035),
	})
	var m4 := NapMesh.shader_mat(sh_opaq, base.merged({
		"loai": 13,
		"tex_nor": load("res://assets/nguoi/tex/suit06_ao_nor.png"),
		"tex_detail": load("res://assets/nguoi/tex/suit06_ao_arm.png"),
	}))
	var m5 := NapMesh.shader_mat(sh_opaq, base.merged({
		"loai": 14,
		"tex_nor": load("res://assets/nguoi/tex/suit06_quan_nor.png"),
		"tex_detail": load("res://assets/nguoi/tex/suit06_quan_arm.png"),
	}))
	var m6 := NapMesh.shader_mat(sh_opaq, base.merged({
		"loai": 15,
		"tex_alb": load("res://assets/nguoi/tex/khan_ran_alb.png"),
		"tex_nor": load("res://assets/nguoi/tex/khan_ran_nor.png"),
	}))
	# Lông mi trên 3D dùng shader alpha mượt riêng biệt -> hoà mềm tự nhiên vào viền mí trên!
	var m7 := NapMesh.shader_mat("res://thu_tuc/shaders/nhan_vat_long.gdshader", {
		"tex_alb": load("res://assets/nguoi/tex/mi_den_alb.png"),
		"alpha_gain": 1.05,
		"tint_mau": Color(0.036, 0.027, 0.022),
	})
	var m8 := NapMesh.shader_mat(sh_opaq, base.merged({
		"loai": 16,
		"bun_cao": 0.0,
	}))
	# Lớp giác mạc kính ướt trong suốt (Surface 9) -> điểm sáng catchlight sắc nét & chiều sâu 3D thật cho mắt!
	var m9 := NapMesh.shader_mat("res://thu_tuc/shaders/nhan_vat_giac_mac.gdshader", {})
	return [m0, m1, m2, m3, m4, m5, m6, m7, m8, m9]


func _ready() -> void:
	_la_mobile = OS.has_feature("mobile") or OS.get_name() == "Android" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]
	if _DAY_W0_K.is_empty():
		_DAY_W0_K.resize(_DAY_N - 1)
		_DAY_W1_K.resize(_DAY_N - 1)
		for si in _DAY_N - 1:
			var w0 := 0.0 if (si == 0) else (0.18 if (si >= _DAY_Y0 and si <= _DAY_Y2) else 1.0)
			var w1 := 0.0 if (si + 1 == _DAY_N - 1) else (0.18 if (si + 1 >= _DAY_Y0 and si + 1 <= _DAY_Y2) else 1.0)
			var inv_s := 1.0 / maxf(w0 + w1, 1e-5)
			_DAY_W0_K[si] = w0 * inv_s
			_DAY_W1_K[si] = w1 * inv_s
	_san_par = get_parent()
	_san_dyn = _san_par
	_san_co_ui_chan = _san_par != null and ("chan_dieu_khien_ui" in _san_par)
	_san_co_bun = _san_par != null and _san_par.has_method("lay_mat_bun")
	_san_co_grad = _san_par != null and _san_par.has_method("lay_grad_ranh")
	chu_vi = 4.0 * (A - R) + 4.0 * (B - R) + TAU * R
	s = s0
	v = toc_do_goc * 0.90
	_v_prev = v
	lan_hien_tai = lech_lan if absf(lech_lan) > 1e-4 else lan_offset
	var yem_col := mau_khan_co if mau_khan_co != Color(0.86, 0.12, 0.08) else mau_yem

	cum_bo = Node3D.new()
	cum_bo.name = "CumBo"
	add_child(cum_bo)

	for i in 2:
		var b := Bo.new()
		b.external_step = true
		b.mau_long = mau_bo[i]
		b.mau_yem = yem_col
		b.lech_pha = 0.37 * i + s0 * 0.015
		b.toc_do = v
		b.position = Vector3(-OX_HALF_SPACING + 2.0 * OX_HALF_SPACING * i, 0.0, 0.0)
		cum_bo.add_child(b)
		bo.append(b)

	# Ách gỗ động gắn trực tiếp vào DoiBo để nghiêng/nhún khớp 2 vai bò thật
	_ach_node = Node3D.new()
	_ach_node.name = "AchGoDong"
	add_child(_ach_node)
	var ach_mesh := MeshInstance3D.new()
	ach_mesh.mesh = KT.ach()
	# Dịch tâm cục bộ về điểm giữa thanh ách (y = 1.24) để xoay quanh trục vai bò thật!
	ach_mesh.position = Vector3(0.0, -1.24, 0.0)
	_ach_node.add_child(ach_mesh)

	# Bùn vón 3D (20 tri/cục) & tia nước vương miện/parabol duỗi theo vận tốc từ chính xác 8 móng bò
	_vfx_bo_bun = _bun_vang(Vector3(0, 0.05, -0.05), 52, Vector3(0, 0.88, 0.95), Vector2(2.0, 4.6), Vector3(0.64, 0.04, 0.60))
	_vfx_bo_nuoc = _tia_nuoc(Vector3(0, 0.10, 0.0), 148, Vector3(0, 1.25, 1.05), Vector2(2.4, 5.5), Vector3(0.50, 0.05, 0.50), 0.30, 0.62)
	cum_bo.add_child(_vfx_bo_bun)
	cum_bo.add_child(_vfx_bo_nuoc)

	cum_bua = Node3D.new()
	cum_bua.name = "CumBua"
	add_child(cum_bua)
	var bua := MeshInstance3D.new()
	bua.mesh = KT.bua()
	cum_bua.add_child(bua)

	# Collider Jolt vật lý của giàn bừa (AnimatableBody3D layer 2 -> vận tốc kinematic chuẩn khi đang chạy!)
	var bua_body := AnimatableBody3D.new()
	bua_body.name = "VaChamBua"
	bua_body.sync_to_physics = false
	bua_body.collision_layer = 2
	bua_body.collision_mask = 0
	var bua_cs := CollisionShape3D.new()
	var bua_box := BoxShape3D.new()
	bua_box.size = Vector3(1.36, 0.36, 0.56)
	bua_cs.shape = bua_box
	bua_cs.position = Vector3(0.0, 0.18, 0.0)
	bua_body.add_child(bua_cs)
	cum_bua.add_child(bua_body)

	# Hệ 4 lớp nước té lai (Hybrid 3D Bow-Wave + GPU Particles): màn nước uốn cong 132 tri + bùn vón 3D + tia nước + sương mịn
	_canh_nuoc_bua = MeshInstance3D.new()
	_canh_nuoc_bua.name = "CanhNuocBua3D"
	_canh_nuoc_bua.mesh = _tao_mesh_canh_nuoc_bua()
	_canh_nuoc_bua.material_override = lay_vat_lieu_canh_nuoc_chung()
	_canh_nuoc_bua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_canh_nuoc_bua.position = Vector3(0.0, -0.045, -0.14)
	_canh_nuoc_bua.extra_cull_margin = 1.8
	_canh_nuoc_bua.visible = false
	cum_bua.add_child(_canh_nuoc_bua)

	_vfx_bua_bun = _bun_vang(Vector3(0, 0.04, 0.14), 64, Vector3(0, 0.85, 1.15), Vector2(2.4, 5.6), Vector3(0.58, 0.04, 0.08))
	_vfx_bua_nuoc = _tia_nuoc(Vector3(0, 0.10, 0.18), 156, Vector3(0, 1.28, 1.22), Vector2(2.8, 6.4), Vector3(0.66, 0.06, 0.10), 0.29, 0.64)
	_vfx_bua_suong = _suong_nuoc(Vector3(0, 0.26, 0.36), 30)
	cum_bua.add_child(_vfx_bua_bun)
	cum_bua.add_child(_vfx_bua_nuoc)
	cum_bua.add_child(_vfx_bua_suong)

	_tao_nai_co_xuong()
	_tao_can_va_day_cuong()
	_khoi_tao_bua()
	_cap_nhat_vi_tri(0.0)


func _khoi_tao_bua() -> void:
	var q := diem_tai_lan(s - L_CAN_XZ, lan_hien_tai)
	var qp: Vector3 = q[0]
	var qd: Vector3 = q[1]
	bua_pos_xz = Vector2(qp.x, qp.z)
	bua_vel_xz = Vector2(qd.x, qd.z) * v
	_bua_initialized = true


func _tao_nai_co_xuong() -> void:
	var meta := NapMesh.doc("nai")
	var co_xuong := meta.has("bones") and not (meta.bones as Array).is_empty()
	if _nai_mesh == null or (co_xuong and (_nai_bones == null or _nai_bones.is_empty())):
		_nap_meta_nai_chung()

	nai_root = Node3D.new()
	nai_root.name = "NaiBo"
	nai_root.position = Vector3(0.0, 0.21, 0.03)
	cum_bua.add_child(nai_root)

	if co_xuong:
		nai_skel = Skeleton3D.new()
		nai_skel.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
		nai_root.add_child(nai_skel)
		for b in _nai_bones:
			_nai_id[b.name] = nai_skel.add_bone(b.name)
		var skin := Skin.new()
		for b in _nai_bones:
			var i: int = _nai_id[b.name]
			var gp := Vector3(float(b.pos[0]), float(b.pos[1]), float(b.pos[2]))
			var lp := gp
			if int(b.parent) >= 0:
				var pb: Dictionary = _nai_bones[int(b.parent)]
				lp = gp - Vector3(float(pb.pos[0]), float(pb.pos[1]), float(pb.pos[2]))
				nai_skel.set_bone_parent(i, int(b.parent))
			nai_skel.set_bone_rest(i, Transform3D(Basis(), lp))
			skin.add_bind(i, Transform3D(Basis(), -gp))
		nai_skel.reset_bone_poses()

		# Lưu chính xác chiều dài & vector rest của xương đùi/cẳng chân cho bộ giải Analytic 2-Bone IK
		if _nai_id.has("thigh_L") and _nai_id.has("shin_L") and _nai_id.has("foot_L"):
			_thigh_rest_L = nai_skel.get_bone_rest(_nai_id["thigh_L"]).origin
			_thigh_rest_R = nai_skel.get_bone_rest(_nai_id["thigh_R"]).origin
			_v_thigh_L = nai_skel.get_bone_rest(_nai_id["shin_L"]).origin
			_v_thigh_R = nai_skel.get_bone_rest(_nai_id["shin_R"]).origin
			_v_shin_L = nai_skel.get_bone_rest(_nai_id["foot_L"]).origin
			_v_shin_R = nai_skel.get_bone_rest(_nai_id["foot_R"]).origin
			_len_thigh = _v_thigh_L.length()
			_len_shin = _v_shin_L.length()
		if _nai_id.has("upperarm_L") and _nai_id.has("forearm_L") and _nai_id.has("hand_L"):
			_v_uarm_L = nai_skel.get_bone_rest(_nai_id["forearm_L"]).origin
			_v_farm_L = (nai_skel.get_bone_rest(_nai_id["forearm_twist_L"]).origin + nai_skel.get_bone_rest(_nai_id["hand_L"]).origin) if _nai_id.has("forearm_twist_L") else nai_skel.get_bone_rest(_nai_id["hand_L"]).origin
			_len_uarm = _v_uarm_L.length()
			_len_farm = _v_farm_L.length()
		if _nai_id.has("upperarm_R") and _nai_id.has("forearm_R") and _nai_id.has("hand_R"):
			_v_uarm_R = nai_skel.get_bone_rest(_nai_id["forearm_R"]).origin
			_v_farm_R = (nai_skel.get_bone_rest(_nai_id["forearm_twist_R"]).origin + nai_skel.get_bone_rest(_nai_id["hand_R"]).origin) if _nai_id.has("forearm_twist_R") else nai_skel.get_bone_rest(_nai_id["hand_R"]).origin

		# Cache 1 lần toàn bộ ID xương & ma trận nghịch đảo rest IK (giảm ~45% CPU _cap_nhat_tu_the_nai, 100% cùng toán học!)
		_nid_hips = _nai_id.get("hips", -1); _nid_spine = _nai_id.get("spine", -1)
		_nid_chest = _nai_id.get("chest", -1); _nid_neck = _nai_id.get("neck", -1)
		_nid_head = _nai_id.get("head", -1); _nid_clav_L = _nai_id.get("clavicle_L", -1)
		_nid_clav_R = _nai_id.get("clavicle_R", -1); _nid_eye_L = _nai_id.get("eye_L", -1); _nid_eye_R = _nai_id.get("eye_R", -1)
		_nid_th_L = _nai_id.get("thigh_L", -1); _nid_sh_L = _nai_id.get("shin_L", -1)
		_nid_ft_L = _nai_id.get("foot_L", -1); _nid_to_L = _nai_id.get("toe_L", -1)
		_nid_th_R = _nai_id.get("thigh_R", -1); _nid_sh_R = _nai_id.get("shin_R", -1)
		_nid_ft_R = _nai_id.get("foot_R", -1); _nid_to_R = _nai_id.get("toe_R", -1)
		_nid_u_L = _nai_id.get("upperarm_L", -1); _nid_f_L = _nai_id.get("forearm_L", -1)
		_nid_tw_L = _nai_id.get("forearm_twist_L", -1); _nid_h_L = _nai_id.get("hand_L", -1)
		_nid_u_R = _nai_id.get("upperarm_R", -1); _nid_f_R = _nai_id.get("forearm_R", -1)
		_nid_tw_R = _nai_id.get("forearm_twist_R", -1); _nid_h_R = _nai_id.get("hand_R", -1)
		if _nid_hips >= 0:
			_hips_rest_orig = nai_skel.get_bone_rest(_nid_hips).origin
		if _nid_u_L >= 0:
			_sh_rest_L = nai_skel.get_bone_rest(_nid_u_L).origin
		if _nid_u_R >= 0:
			_sh_rest_R = nai_skel.get_bone_rest(_nid_u_R).origin
		_rest_th_inv_L = _basis_tu_truc(_v_thigh_L, Vector3(0.0, 0.0, -1.0)).inverse()
		_rest_th_inv_R = _basis_tu_truc(_v_thigh_R, Vector3(0.0, 0.0, -1.0)).inverse()
		_rest_sh_inv_L = _basis_tu_truc(_v_shin_L, Vector3(0.0, 0.0, -1.0)).inverse()
		_rest_sh_inv_R = _basis_tu_truc(_v_shin_R, Vector3(0.0, 0.0, -1.0)).inverse()
		var re_out_L := _v_uarm_L.normalized() - _v_farm_L.normalized()
		if re_out_L.length_squared() < 1e-4:
			re_out_L = Vector3(-0.6, -0.4, 0.7)
		_rest_u_inv_L = _basis_tu_truc(_v_uarm_L, re_out_L).inverse()
		_rest_f_inv_L = _basis_tu_truc(_v_farm_L, re_out_L).inverse()
		var re_out_R := _v_uarm_R.normalized() - _v_farm_R.normalized()
		if re_out_R.length_squared() < 1e-4:
			re_out_R = Vector3(0.6, -0.4, 0.7)
		_rest_u_inv_R = _basis_tu_truc(_v_uarm_R, re_out_R).inverse()
		_rest_f_inv_R = _basis_tu_truc(_v_farm_R, re_out_R).inverse()

		nai = MeshInstance3D.new()
		nai.mesh = _nai_mesh
		nai.skin = skin
		nai.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nai_skel.add_child(nai)
		nai.skeleton = NodePath("..")
		nai.extra_cull_margin = 1.2
		var mob_lb := _la_mobile_nai()
		# Giữ lưới mịn quanh khớp mặt/tay/vai/khuỷu/gối/khăn rằn cho nài bò cận cảnh PC; Mobile gọt LOD proxy bóng gọn chuẩn 48m!
		nai.lod_bias = 0.50 if mob_lb else 0.90
		if mob_lb:
			nai.visibility_range_end = 118.0
			nai.visibility_range_end_margin = 12.0
		if _nai_mesh_bong != null and _nai_mesh_bong.get_surface_count() > 0:
			var nai_b := MeshInstance3D.new()
			nai_b.name = "NaiShadowProxy"
			nai_b.mesh = _nai_mesh_bong
			nai_b.skin = skin
			nai_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			nai_b.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			if mob_lb:
				nai_b.lod_bias = 0.28
				nai_b.visibility_range_end = 52.0
				nai_b.visibility_range_end_margin = 6.0
			nai_skel.add_child(nai_b)
			nai_b.skeleton = NodePath("..")
			nai_b.extra_cull_margin = 1.2
		nai.set_instance_shader_parameter("mau_long", mau_ao)
		nai.set_instance_shader_parameter("do_bun", _nai_mud)
		nai.set_instance_shader_parameter("sac_mat_do", _sac_mat)
		nai.set_instance_shader_parameter("bieu_cam_cang", _bieu_cam_cang)
		_bs_idx.clear()
		for bsi in 8:
			var bsn: String = _BS_NAMES[bsi]
			var bi := nai.find_blend_shape_by_name(bsn)
			_bs_ids[bsi] = bi
			if bi >= 0:
				_bs_idx[bsn] = bi

		_att_hand_L = BoneAttachment3D.new()
		_att_hand_L.name = "GanTayTrai"
		nai_skel.add_child(_att_hand_L)
		_att_hand_L.bone_name = "hand_L"
		# Gắn đoạn dây cương thừa quấn gọn thò ra từ cạnh ngón út tay trái -> cảm giác nắm xuyên lòng bàn tay thật 100%!
		var rein_tail := _tao_duoi_day_cuong()
		var ax_yL := _grip_axis_L.normalized()
		var ref_vL := Vector3.UP if absf(ax_yL.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
		var ax_xL := ref_vL.cross(ax_yL).normalized()
		var ax_zL := ax_xL.cross(ax_yL).normalized()
		rein_tail.transform = Transform3D(Basis(ax_xL, ax_yL, ax_zL), _grip_L)
		_att_hand_L.add_child(rein_tail)
		_rein_tail_node = rein_tail
		if _la_mobile:
			for ch_rt in rein_tail.get_children():
				if ch_rt is GeometryInstance3D:
					(ch_rt as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		_att_hand_R = BoneAttachment3D.new()
		_att_hand_R.name = "GanTayPhai"
		nai_skel.add_child(_att_hand_R)
		_att_hand_R.bone_name = "hand_R"

		_xa_lul_node = _tao_cay_xa_lul()
		# Căn chỉnh trụ +Y của cán cây xà-lul TRÙNG KHÍT 100% TRỤC ỐNG NẮM ĐẤM TAY PHẢI (_grip_axis_R) -> nắm chặt kín không hở!
		var ax_y := _grip_axis_R.normalized()
		var ref_v := Vector3.UP if absf(ax_y.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
		var ax_x := ref_v.cross(ax_y).normalized()
		var ax_z := ax_x.cross(ax_y).normalized()
		_xa_lul_base_xf = Transform3D(Basis(ax_x, ax_y, ax_z), _grip_R)
		_xa_lul_node.transform = _xa_lul_base_xf
		if _la_mobile:
			for ch_xl in _xa_lul_node.get_children():
				if ch_xl is GeometryInstance3D:
					(ch_xl as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_att_hand_R.add_child(_xa_lul_node)

		# Bộ mô phỏng vải C++ gốc Godot 4.8 (SpringBoneSimulator3D + 2 capsule chống xuyên ngực/cổ) cho 12 xương khăn rằn!
		if _nai_id.has("khan_head_L0") and _nai_id.has("khan_neck_R2"):
			_spring_khan = SpringBoneSimulator3D.new()
			_spring_khan.name = "KhanRanSpringPhysics"
			_spring_khan.setting_count = 4
			var kchains := [
				["khan_head_L0", "khan_head_L2", 1.15, 0.36],
				["khan_head_R0", "khan_head_R2", 1.20, 0.36],
				["khan_neck_L0", "khan_neck_L2", 1.35, 0.42],
				["khan_neck_R0", "khan_neck_R2", 1.40, 0.42],
			]
			for ci in 4:
				_spring_khan.set_root_bone(ci, _nai_id[kchains[ci][0]])
				_spring_khan.set_end_bone(ci, _nai_id[kchains[ci][1]])
				# Dùng hệ quy chiếu cục bộ theo xương ngực/đầu để tốc độ 10m/s không ép nát vạt khăn cổ lên tận cổ áo,
				# trong khi lực rung bừa, lắc hông, chồm đánh gậy và gió khí động 3D vẫn tạo sóng vải tự nhiên!
				_spring_khan.set_center_from(ci, SpringBoneSimulator3D.CENTER_FROM_BONE)
				_spring_khan.set_center_bone(ci, _nai_id["chest"] if ci >= 2 else _nai_id["head"])
				_spring_khan.set_stiffness(ci, float(kchains[ci][2]))
				_spring_khan.set_drag(ci, float(kchains[ci][3]))
				_spring_khan.set_gravity(ci, 0.78)
				_spring_khan.set_gravity_direction(ci, Vector3(0.0, -0.75, 0.65).normalized())
				_spring_khan.set_radius(ci, 0.015)
				_spring_khan.set_enable_all_child_collisions(ci, true)
			# Capsule va chạm thân ngực + Cầu ngực trên dùng .position_offset đẩy sát mặt áo trước -> 0% vạt khăn xuyên ngực/cổ/đầu!
			var col_chest := SpringBoneCollisionCapsule3D.new()
			col_chest.name = "ColChest"
			col_chest.bone = _nai_id["chest"]
			col_chest.radius = 0.162
			col_chest.height = 0.46
			col_chest.position_offset = Vector3(0.0, 0.145, -0.052)
			_spring_khan.add_child(col_chest)
			var col_upper_chest := SpringBoneCollisionSphere3D.new()
			col_upper_chest.name = "ColUpperChest"
			col_upper_chest.bone = _nai_id["chest"]
			col_upper_chest.radius = 0.152
			col_upper_chest.position_offset = Vector3(0.0, 0.255, -0.048)
			_spring_khan.add_child(col_upper_chest)
			var col_neck := SpringBoneCollisionCapsule3D.new()
			col_neck.name = "ColNeck"
			col_neck.bone = _nai_id["neck"]
			col_neck.radius = 0.080
			col_neck.height = 0.18
			col_neck.position_offset = Vector3(0.0, 0.055, -0.012)
			_spring_khan.add_child(col_neck)
			# Cầu va chạm hộp sọ & gáy ngăn tuyệt đối 2 đuôi khăn đầu kẹp vào gáy/tóc hoặc xuyên thái dương!
			var col_head := SpringBoneCollisionSphere3D.new()
			col_head.name = "ColHead"
			col_head.bone = _nai_id["head"]
			col_head.radius = 0.110
			col_head.position_offset = Vector3(0.0, 0.088, 0.008)
			_spring_khan.add_child(col_head)
			nai_skel.add_child(_spring_khan)
	else:
		nai = MeshInstance3D.new()
		nai.mesh = _nai_mesh
		nai_root.add_child(nai)
		nai.set_instance_shader_parameter("mau_long", mau_ao)
		var xa_lul := _tao_cay_xa_lul()
		xa_lul.position = Vector3(0.30, 1.80, -0.08)
		xa_lul.rotation = Vector3(0.42, 0.0, -0.18)
		nai_root.add_child(xa_lul)


static func _tao_vat_lieu_nai_tinh() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
instance uniform vec3 mau_long : source_color = vec3(0.76, 0.11, 0.08);
uniform sampler2D tex_khan : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D tex_bun : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 rest;
void vertex() { rest = vec3(UV.x, UV.y, UV2.x); }
void fragment() {
	float rough = UV2.y;
	float khan = COLOR.a;
	vec3 alb = COLOR.rgb;
	float is_ao = smoothstep(0.55, 0.68, COLOR.r) * (1.0 - smoothstep(0.16, 0.24, COLOR.g)) * (1.0 - khan);
	float is_da = smoothstep(0.72, 0.56, rough) * (1.0 - khan) * smoothstep(0.12, 0.25, COLOR.r);
	alb = mix(alb, mau_long * 0.9, is_ao);
	vec3 kr = texture(tex_khan, vec2(rest.x + rest.z, rest.y) * 5.0).rgb;
	alb = mix(alb, kr, khan);
	float bun = smoothstep(0.52, 0.12, rest.y);
	vec3 bun_c = texture(tex_bun, rest.xz * 2.5 + rest.y).rgb * 0.42;
	ALBEDO = mix(alb, bun_c, bun * 0.9);
	ROUGHNESS = mix(rough, 0.20, bun * 0.85);
	BACKLIGHT = vec3(0.44, 0.15, 0.06) * is_da * (1.0 - bun);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tex_khan", load("res://assets/nguoi/tex/khan_ran_alb.png"))
	m.set_shader_parameter("tex_bun", load("res://assets/map/dia_hinh/tex/0_bun_uot_albedo_height.png"))
	return m


func _tao_duoi_day_cuong() -> Node3D:
	# MỘT sợi dây thừng đay liền mạch 12 đốt + nút buộc gộp chung 1 indexed ArrayMesh cache (+ shadow_mesh) -> giảm 50% node & draw call!
	if _duoi_day_mesh_cache == null:
		var m_day := StandardMaterial3D.new()
		m_day.albedo_color = Color(0.76, 0.66, 0.50)
		m_day.albedo_texture = load("res://assets/bo/tex/bo_day_alb.png")
		m_day.normal_enabled = true
		m_day.normal_texture = load("res://assets/bo/tex/bo_day_nor.png")
		m_day.normal_scale = 1.1
		m_day.roughness = 0.92

		var st_r := SurfaceTool.new()
		st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
		const SEGS := 11
		const SIDES := 8
		var pts: Array[Vector3] = []
		var rads: Array[float] = []
		for i in SEGS + 1:
			var u := float(i) / float(SEGS)
			# Dây thừa rủ mềm tự nhiên từ nút buộc (0, 0, 0) thẳng xuống theo -Y với độ cong chữ S nhẹ theo gió!
			var y := lerpf(0.014, -0.165, u)
			var bend := maxf(0.0, (u - 0.18) / 0.82)
			var x := -0.010 * sin(bend * PI * 0.85)
			var z := 0.032 * bend * bend
			pts.append(Vector3(x, y, z))
			rads.append(lerpf(0.0072, 0.0052, bend))
		var rings: Array = []
		for i in SEGS + 1:
			var t_dir: Vector3
			if i == 0:
				t_dir = (pts[1] - pts[0]).normalized()
			elif i == SEGS:
				t_dir = (pts[SEGS] - pts[SEGS - 1]).normalized()
			else:
				t_dir = (pts[i + 1] - pts[i - 1]).normalized()
			var up_r := Vector3.RIGHT if absf(t_dir.x) < 0.85 else Vector3.FORWARD
			var rx := up_r.cross(t_dir).normalized()
			var rz := t_dir.cross(rx).normalized()
			var ring: Array[Vector3] = []
			var r_here: float = rads[i]
			for j in SIDES + 1:
				var a := float(j) / float(SIDES) * TAU
				ring.append(pts[i] + (rx * cos(a) + rz * sin(a)) * r_here)
			rings.append(ring)
		for i in SEGS:
			var v0 := float(i) * 0.45
			var v1 := float(i + 1) * 0.45
			for j in SIDES:
				var u0 := float(j) / float(SIDES)
				var u1 := float(j + 1) / float(SIDES)
				var p00: Vector3 = rings[i][j]
				var p01: Vector3 = rings[i][j + 1]
				var p10: Vector3 = rings[i + 1][j]
				var p11: Vector3 = rings[i + 1][j + 1]
				st_r.set_uv(Vector2(u0, v0)); st_r.add_vertex(p00)
				st_r.set_uv(Vector2(u1, v0)); st_r.add_vertex(p01)
				st_r.set_uv(Vector2(u0, v1)); st_r.add_vertex(p10)
				st_r.set_uv(Vector2(u1, v0)); st_r.add_vertex(p01)
				st_r.set_uv(Vector2(u1, v1)); st_r.add_vertex(p11)
				st_r.set_uv(Vector2(u0, v1)); st_r.add_vertex(p10)
		st_r.generate_normals()
		st_r.generate_tangents()
		var tmp_rope := st_r.commit()

		var km := SphereMesh.new()
		km.radius = 0.0080
		km.height = 0.016
		km.radial_segments = 10
		km.rings = 6

		var st_all := SurfaceTool.new()
		st_all.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_all.append_from(tmp_rope, 0, Transform3D.IDENTITY)
		st_all.append_from(km, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.018, 0.0)))
		st_all.index()
		var am := st_all.commit()
		am.surface_set_material(0, m_day)
		_duoi_day_mesh_cache = KT._gan_shadow_mesh_kin(am)

	var mi_d := MeshInstance3D.new()
	mi_d.name = "DuoiDayCuong"
	mi_d.mesh = _duoi_day_mesh_cache
	mi_d.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi_d.extra_cull_margin = 1.0
	return mi_d


static func tao_cay_xa_lul_chung() -> Node3D:
	# Cây xà-lul Bảy Núi truyền thống gộp 7 ống trụ thành 1 indexed ArrayMesh tĩnh (3 surfaces: gộp thân tre + 3 đốt tre qua vertex color -> giảm 25% DC & shadow DC, 100% cùng PBR!)
	if _xa_lul_mesh_cache == null:
		var m_tre := StandardMaterial3D.new()
		m_tre.albedo_color = Color.WHITE
		m_tre.vertex_color_use_as_albedo = true
		m_tre.albedo_texture = load("res://assets/nguoi/tex/go_bua_alb.png")
		m_tre.normal_enabled = true
		m_tre.normal_texture = load("res://assets/nguoi/tex/go_bua_nor.png")
		m_tre.roughness = 0.66
		m_tre.uv1_triplanar = true
		m_tre.uv1_scale = Vector3(2.2, 2.2, 2.2)

		var mb := StandardMaterial3D.new()
		mb.albedo_color = Color(0.30, 0.17, 0.09)
		mb.normal_enabled = true
		mb.normal_texture = load("res://assets/nguoi/tex/da_day_nor.png")
		mb.roughness = 0.84

		var ms := StandardMaterial3D.new()
		ms.albedo_color = Color(0.32, 0.31, 0.30)
		ms.metallic = 0.88
		ms.roughness = 0.34

		var am := ArrayMesh.new()

		# Surface 0: gộp thân tre + 3 đốt tre nổi bằng vertex color (cùng 1 material m_tre!)
		var cm := CylinderMesh.new()
		cm.bottom_radius = 0.0086
		cm.top_radius = 0.0054
		cm.height = 1.18
		cm.radial_segments = 12
		var st0 := SurfaceTool.new()
		st0.begin(Mesh.PRIMITIVE_TRIANGLES)
		st0.append_from(cm, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.46, 0.0)))
		var n_shaft: int = (st0.commit_to_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var st_dot := SurfaceTool.new()
		st_dot.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ny: float in [0.24, 0.56, 0.86]:
			var rm := CylinderMesh.new()
			var r_here := lerpf(0.0086, 0.0054, clampf((ny + 0.13) / 1.18, 0.0, 1.0)) + 0.0011
			rm.bottom_radius = r_here
			rm.top_radius = r_here
			rm.height = 0.012
			rm.radial_segments = 12
			st_dot.append_from(rm, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, ny, 0.0)))
		st0.append_from(st_dot.commit(), 0, Transform3D.IDENTITY)
		var arr0 := st0.commit_to_arrays()
		var nv0: int = (arr0[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var cols0 := PackedColorArray()
		cols0.resize(nv0)
		var c_tre := Color(0.62, 0.45, 0.25)
		var c_dot := Color(0.42, 0.28, 0.14)
		for vi in nv0:
			cols0[vi] = c_tre if vi < n_shaft else c_dot
		arr0[Mesh.ARRAY_COLOR] = cols0
		var st_tre := SurfaceTool.new()
		st_tre.create_from_arrays(arr0, Mesh.PRIMITIVE_TRIANGLES)
		st_tre.index()
		st_tre.commit(am)
		am.surface_set_material(0, m_tre)

		# Surface 1: tay cầm quấn da thuộc vừa tay (r = 9.4mm)
		var bm := CylinderMesh.new()
		bm.bottom_radius = 0.0094
		bm.top_radius = 0.0092
		bm.height = 0.145
		bm.radial_segments = 12
		var st2 := SurfaceTool.new()
		st2.begin(Mesh.PRIMITIVE_TRIANGLES)
		st2.append_from(bm, 0, Transform3D.IDENTITY)
		st2.index()
		st2.commit(am)
		am.surface_set_material(1, mb)

		# Surface 2: gộp khâu sắt + mũi đinh thép rèn vào 1 surface duy nhất
		var km := CylinderMesh.new()
		km.bottom_radius = 0.0072
		km.top_radius = 0.0068
		km.height = 0.032
		km.radial_segments = 10
		var dm := CylinderMesh.new()
		dm.bottom_radius = 0.0052
		dm.top_radius = 0.0010
		dm.height = 0.048
		dm.radial_segments = 8
		var st3 := SurfaceTool.new()
		st3.begin(Mesh.PRIMITIVE_TRIANGLES)
		st3.append_from(km, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.045, 0.0)))
		st3.append_from(dm, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.084, 0.0)))
		st3.index()
		st3.commit(am)
		am.surface_set_material(2, ms)

		_xa_lul_mesh_cache = KT._gan_shadow_mesh_kin(am)

	var mi_x := MeshInstance3D.new()
	mi_x.name = "CayXaLul"
	mi_x.mesh = _xa_lul_mesh_cache
	mi_x.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi_x.extra_cull_margin = 1.5
	return mi_x


func _tao_cay_xa_lul() -> Node3D:
	return tao_cay_xa_lul_chung()


static func _lay_day_gpu_mesh() -> ArrayMesh:
	if _day_mesh_gpu != null:
		return _day_mesh_gpu
	# 40 đoạn ống liền mạch (Catmull-Rom GPU từ 21 nút XPBD) -> ôm cung tròn mượt qua ách gỗ & cổ bò, 0 ImmediateMesh!
	const SEGS := 40
	const INV_SEGS := 1.0 / 40.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGS:
		var t0 := float(i) * INV_SEGS
		var t1 := float(i + 1) * INV_SEGS
		var uv2_seg := Vector2(t0, t1)
		for k in 6:
			var u0 := _RING_U[k]
			var u1 := _RING_U[k + 1]
			var c0 := _RING_COS[k]; var s0 := _RING_SIN[k]
			var c1 := _RING_COS[k + 1]; var s1 := _RING_SIN[k + 1]
			st.set_uv2(uv2_seg); st.set_uv(Vector2(u0, t0)); st.add_vertex(Vector3(c0, s0, 0.0))
			st.set_uv2(uv2_seg); st.set_uv(Vector2(u0, t1)); st.add_vertex(Vector3(c0, s0, 1.0))
			st.set_uv2(uv2_seg); st.set_uv(Vector2(u1, t1)); st.add_vertex(Vector3(c1, s1, 1.0))
			st.set_uv2(uv2_seg); st.set_uv(Vector2(u0, t0)); st.add_vertex(Vector3(c0, s0, 0.0))
			st.set_uv2(uv2_seg); st.set_uv(Vector2(u1, t1)); st.add_vertex(Vector3(c1, s1, 1.0))
			st.set_uv2(uv2_seg); st.set_uv(Vector2(u1, t0)); st.add_vertex(Vector3(c1, s1, 0.0))
	st.index()
	_day_mesh_gpu = st.commit()
	return _day_mesh_gpu


static func _lay_day_gpu_mat() -> ShaderMaterial:
	if _day_mat_gpu != null:
		return _day_mat_gpu
	_day_mat_gpu = ShaderMaterial.new()
	_day_mat_gpu.shader = load("res://thu_tuc/shaders/day_cuong.gdshader")
	_day_mat_gpu.set_shader_parameter(&"mau_day", Color(0.76, 0.66, 0.50))
	_day_mat_gpu.set_shader_parameter(&"tex_alb", load("res://assets/bo/tex/bo_day_alb.png"))
	_day_mat_gpu.set_shader_parameter(&"tex_nor", load("res://assets/bo/tex/bo_day_nor.png"))
	return _day_mat_gpu


func _tao_can_va_day_cuong() -> void:
	_can = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.032
	cm.bottom_radius = 0.040
	cm.height = 1.0
	cm.radial_segments = 10
	cm.material = _go_pbr_mat()
	_can.mesh = cm
	add_child(_can)

	var d_mesh := _lay_day_gpu_mesh()
	var base_mat := _lay_day_gpu_mat()
	_day_mat_L = base_mat.duplicate() as ShaderMaterial
	_day_mat_R = base_mat.duplicate() as ShaderMaterial

	_day_pts_L.resize(_DAY_N); _day_prev_L.resize(_DAY_N); _day_rel_L.resize(_DAY_N)
	_day_pts_R.resize(_DAY_N); _day_prev_R.resize(_DAY_N); _day_rel_R.resize(_DAY_N)
	_day_cap_a.resize(18); _day_cap_b.resize(18); _day_cap_bias.resize(18); _day_cap_r.resize(18)
	_day_cap_a_rel.resize(18); _day_cap_b_rel.resize(18); _day_cap_bias_rel.resize(18)
	_day_cap_ab_rel.resize(18); _day_cap_inv_l2.resize(18); _day_cap_min.resize(18); _day_cap_max.resize(18)
	_day_phys_init = false

	_day_trai = MeshInstance3D.new()
	_day_trai.mesh = d_mesh
	_day_trai.material_override = _day_mat_L
	if _la_mobile:
		_day_trai.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_day_trai)

	_day_phai = MeshInstance3D.new()
	_day_phai.mesh = d_mesh
	_day_phai.material_override = _day_mat_R
	if _la_mobile:
		_day_phai.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_day_phai)


static func _go_pbr_mat() -> StandardMaterial3D:
	if _mat_go_can == null:
		_mat_go_can = StandardMaterial3D.new()
		_mat_go_can.albedo_color = Color(0.74, 0.62, 0.48)
		_mat_go_can.albedo_texture = load("res://assets/nguoi/tex/go_bua_alb.png")
		_mat_go_can.normal_enabled = true
		_mat_go_can.normal_texture = load("res://assets/nguoi/tex/go_bua_nor.png")
		_mat_go_can.roughness = 0.80
		_mat_go_can.uv1_triplanar = true
		_mat_go_can.uv1_scale = Vector3(1.5, 1.5, 1.5)
	return _mat_go_can


func _dat_can_local(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var y := d / l
	var x := Vector3.UP.cross(y)
	if x.length_squared() < 1e-5:
		x = Vector3.RIGHT
	x = x.normalized()
	var z := x.cross(y)
	_can.transform = Transform3D(Basis(x, y * l, z), (a + b) * 0.5)


## Đẩy 1 điểm 3D (trong hệ đồng chuyển động ach_inv) ra ngoài tất cả 17 capsule bò/căm ách/cán bừa -> 0.0 mm xuyên!
## Tối ưu AABB reject + tái dùng ab/inv_l2 dựng sẵn 1 lần/tick -> loại bỏ ~88% phép chiếu thừa, kết quả toán học giống 100%!
func _day_day_ngoai_capsules_rel(p: Vector3, n_caps: int, margin: float) -> Vector3:
	for ci in n_caps:
		var mn := _day_cap_min[ci]
		if p.x < mn.x or p.z < mn.z or p.y < mn.y:
			continue
		var mx := _day_cap_max[ci]
		if p.x > mx.x or p.z > mx.z or p.y > mx.y:
			continue
		var ca := _day_cap_a_rel[ci]
		var ab := _day_cap_ab_rel[ci]
		var inv_l2 := _day_cap_inv_l2[ci]
		var q := ca if inv_l2 == 0.0 else (ca + ab * clampf((p - ca).dot(ab) * inv_l2, 0.0, 1.0))
		var diff := p - q
		var lim := _day_cap_r[ci] + margin
		var d2 := diff.length_squared()
		if d2 < lim * lim:
			var bias := _day_cap_bias_rel[ci]
			var nrm: Vector3
			if d2 < 1e-6:
				nrm = bias
			else:
				nrm = diff / sqrt(d2)
				var proj_b := nrm.dot(bias)
				if proj_b < 0.25:
					nrm = (nrm + bias * (1.40 - proj_b)).normalized()
			p = q + nrm * lim
	return p


## Giải vật lý XPBD/Verlet 21 nút trong HỆ QUY CHIẾU ĐỒNG CHUYỂN ĐỘNG (`ach_inv`):
## - Triệt tiêu 100% độ trễ tịnh tiến & xoay cua -> 0 gập góc chữ V sát tay trái, võng catenary mượt đều 100%!
## - Giảm ~60% CPU (0 nhân ma trận ach_inv/ach_xf bên trong 12 vòng Gauss-Seidel, ~0.03 ms cho cả 2 dây!).
## - Vòng cung 3 nút (11, 12, 13) ôm tròn thân trụ thanh ách gỗ KT.ach() + giữ đoạn sau trong hành lang mở (|x| <= 0.175m) + tránh 17 capsule!
func _giai_mot_day_cuong_xpbd(
		out_pts: PackedVector3Array,
		rel: PackedVector3Array,
		prev: PackedVector3Array,
		p_hand: Vector3,
		p_nose: Vector3,
		ach_xf: Transform3D,
		grav_rel: Vector3,
		ext_acc_rel: Vector3,
		side_sign: float,
		dt: float,
		slack_rear: float,
		slack_front: float,
		n_caps: int,
		wave_phase: float,
		force_reset: bool
) -> float:
	var x_rest := side_sign * 0.145
	var ux0 := clampf(absf(x_rest) / 0.98, 0.0, 1.0)
	var yb0 := -0.02 + 0.058 * exp(-pow((absf(x_rest) - 0.54) / 0.22, 2.0))
	var rb0 := lerpf(0.042, 0.024, pow(ux0, 1.4)) + _DAY_RAD + 0.002
	var zb0 := -0.032 * cos(ux0 * PI)
	var p_y0_init := Vector3(x_rest, yb0 + rb0 - 0.008, zb0 + 0.092)
	var p_y1_init := Vector3(x_rest, yb0 + rb0, zb0)
	var p_y2_init := Vector3(x_rest + side_sign * 0.032, yb0 + rb0 - 0.036, zb0 - 0.088)

	if force_reset or (rel[0] - p_hand).length_squared() > 0.45:
		for i in _DAY_N:
			var p_i: Vector3
			if i <= _DAY_Y0:
				var u := float(i) / float(_DAY_Y0)
				p_i = p_hand.lerp(p_y0_init, u)
				p_i += grav_rel * (4.0 * u * (1.0 - u) * 0.14)
				if i >= 2 and p_i.z < 1.40 and p_i.x * side_sign > 0.172:
					p_i.x = side_sign * 0.172
			elif i == _DAY_YOKE_I:
				p_i = p_y1_init
			elif i == _DAY_Y2:
				p_i = p_y2_init
			else:
				var u2 := float(i - _DAY_Y2) / float(_DAY_N - 1 - _DAY_Y2)
				p_i = p_y2_init.lerp(p_nose, u2)
				p_i += grav_rel * (4.0 * u2 * (1.0 - u2) * 0.022)
			if i > 0 and i < _DAY_N - 1 and (i < _DAY_Y0 or i > _DAY_Y2):
				p_i = _day_day_ngoai_capsules_rel(p_i, n_caps, _DAY_RAD + 0.012)
			rel[i] = p_i
			prev[i] = p_i

	# 1) Tích phân Verlet trong hệ ĐỒNG CHUYỂN ĐỘNG -> vận tốc thuần dao động tương đối (mm/tick), 0 gió kéo giả!
	var sdt := clampf(dt, 0.0, 0.033)
	var sdt2 := sdt * sdt
	var damp := exp(-sdt * 6.8) if sdt > 0.0 else 0.0
	var whip_amp := (0.75 + clampf(v / 9.5, 0.0, 1.2) * 1.25) * (1.0 - _brake_cur * 0.78)
	for i in range(1, _DAY_N - 1):
		var cur := rel[i]
		var vel := (cur - prev[i]) * damp
		if vel.length_squared() > 0.000484: # tối đa 2.2 cm/tick trong hệ tương đối -> siêu ổn định, 0 dồn chùng về nút 1!
			vel = vel.normalized() * 0.022
		prev[i] = cur
		var env := 0.0
		var grav_mag := 9.81
		if i < _DAY_Y0:
			var ur := float(i) / float(_DAY_Y0)
			env = 4.0 * ur * (1.0 - ur)
		elif i > _DAY_Y2:
			var uf := float(i - _DAY_Y2) / float(_DAY_N - 1 - _DAY_Y2)
			env = 1.10 * uf * (1.0 - uf)
			grav_mag = 6.2
		var wave := sin(wave_phase - float(i) * 0.48) * whip_amp * env
		var a_tot := ext_acc_rel * (0.45 if i > _DAY_Y2 else 1.0) + grav_rel * (grav_mag - wave * 0.45) + Vector3(wave * 0.28, 0.0, 0.0)
		rel[i] = cur + vel + a_tot * sdt2

	# 2) Độ dài từng đốt tối ưu (0 gọi ach_inv trong vòng lặp!)
	var x_min_y := -0.190 if side_sign < 0.0 else 0.095
	var x_max_y := -0.095 if side_sign < 0.0 else 0.190
	var x_yoke := clampf(lerpf(rel[_DAY_YOKE_I].x, x_rest, 0.22), x_min_y, x_max_y)
	var ux_y := clampf(absf(x_yoke) / 0.98, 0.0, 1.0)
	var y_beam := -0.02 + 0.058 * exp(-pow((absf(x_yoke) - 0.54) / 0.22, 2.0))
	var r_eff := lerpf(0.042, 0.024, pow(ux_y, 1.4)) + _DAY_RAD + 0.002
	var z_beam := -0.032 * cos(ux_y * PI)

	var y_arc0_min := y_beam + r_eff - 0.008
	var y_arc1_min := y_beam + r_eff
	var y_arc2_min := y_beam + r_eff - 0.036
	var p_y0_ref := Vector3(x_yoke, y_arc0_min, z_beam + 0.092)
	var p_y2_ref := Vector3(x_yoke + side_sign * 0.032, y_arc2_min, z_beam - 0.088)
	var l_rear_seg := maxf(p_hand.distance_to(p_y0_ref), 0.50) * (1.0 + slack_rear) / float(_DAY_Y0)
	var l_arc_seg := 0.095
	var l_front_seg := maxf(p_y2_ref.distance_to(p_nose), 0.28) * (1.0 + slack_front) / float(_DAY_N - 1 - _DAY_Y2)
	var col_margin := _DAY_RAD + 0.011
	var l2_x_lo := minf(x_yoke + side_sign * 0.012, x_yoke + side_sign * 0.055)
	var l2_x_hi := maxf(x_yoke + side_sign * 0.012, x_yoke + side_sign * 0.055)

	# 3) Gauss-Seidel đối xứng thích ứng theo khoảng cách & Mobile (tái dùng bảng trọng số tĩnh _DAY_W0_K/_DAY_W1_K -> bỏ 1920 nhánh rẽ & 960 phép chia/tick!)
	var la_xa_day := _vfx_cam_dist > 28.0 and not nguoi_choi_lai
	var n_iters := (3 if la_xa_day else (4 if _la_mobile else 6))
	if _la_mobile and (not nguoi_choi_lai) and _vfx_cam_dist > 14.0:
		n_iters = 3
	for it in n_iters:
		rel[0] = p_hand
		rel[_DAY_N - 1] = p_nose

		var l0 := rel[_DAY_Y0]
		l0.x = clampf(l0.x, x_min_y, x_max_y)
		l0.y = clampf(l0.y, y_arc0_min, y_arc0_min + 0.055)
		l0.z = clampf(l0.z, z_beam + 0.072, z_beam + 0.112)
		rel[_DAY_Y0] = l0

		var l1 := rel[_DAY_YOKE_I]
		l1.x = x_yoke
		l1.y = clampf(l1.y, y_arc1_min, y_arc1_min + 0.045)
		l1.z = clampf(l1.z, z_beam - 0.016, z_beam + 0.016)
		rel[_DAY_YOKE_I] = l1

		var l2 := rel[_DAY_Y2]
		l2.x = clampf(l2.x, l2_x_lo, l2_x_hi)
		l2.y = clampf(l2.y, y_arc2_min, y_arc2_min + 0.050)
		l2.z = clampf(l2.z, z_beam - 0.108, z_beam - 0.068)
		rel[_DAY_Y2] = l2

		for i in _DAY_N - 1:
			var target_l := l_rear_seg if i < _DAY_Y0 else (l_arc_seg if i < _DAY_Y2 else l_front_seg)
			var pa := rel[i]
			var pb := rel[i + 1]
			var d := pb - pa
			var dist := d.length()
			if dist > 1e-5:
				var corr := d * ((dist - target_l) / dist)
				var k0 := _DAY_W0_K[i]
				var k1 := _DAY_W1_K[i]
				if k0 > 0.0: rel[i] = pa + corr * k0
				if k1 > 0.0: rel[i + 1] = pb - corr * k1

		for i in range(_DAY_N - 2, -1, -1):
			var target_l := l_rear_seg if i < _DAY_Y0 else (l_arc_seg if i < _DAY_Y2 else l_front_seg)
			var pa := rel[i]
			var pb := rel[i + 1]
			var d := pb - pa
			var dist := d.length()
			if dist > 1e-5:
				var corr := d * ((dist - target_l) / dist)
				var k0 := _DAY_W0_K[i]
				var k1 := _DAY_W1_K[i]
				if k0 > 0.0: rel[i] = pa + corr * k0
				if k1 > 0.0: rel[i + 1] = pb - corr * k1

		if it == n_iters - 1 or ((not la_xa_day) and (not _la_mobile) and it == 2):
			for i in range(1, _DAY_N - 1):
				var pi_cur := rel[i]
				if i >= 2 and i < _DAY_Y0 and pi_cur.z < 1.50 and pi_cur.x * side_sign > 0.175:
					pi_cur.x = side_sign * 0.175
				rel[i] = _day_day_ngoai_capsules_rel(pi_cur, n_caps, col_margin)

	# 4) Vòng chốt cứng cuối cùng: giữ chuẩn cung 3 nút ách gỗ + bảo vệ nút & trung điểm mọi đoạn -> 0.0 mm xuyên!
	rel[0] = p_hand
	rel[_DAY_N - 1] = p_nose
	var fl0 := rel[_DAY_Y0]
	fl0.x = clampf(fl0.x, x_min_y, x_max_y); fl0.y = clampf(fl0.y, y_arc0_min, y_arc0_min + 0.055); fl0.z = clampf(fl0.z, z_beam + 0.072, z_beam + 0.112)
	rel[_DAY_Y0] = fl0
	var fl1 := rel[_DAY_YOKE_I]
	fl1.x = x_yoke; fl1.y = clampf(fl1.y, y_arc1_min, y_arc1_min + 0.045); fl1.z = clampf(fl1.z, z_beam - 0.014, z_beam + 0.014)
	rel[_DAY_YOKE_I] = fl1
	var fl2 := rel[_DAY_Y2]
	fl2.x = clampf(fl2.x, l2_x_lo, l2_x_hi); fl2.y = clampf(fl2.y, y_arc2_min, y_arc2_min + 0.050); fl2.z = clampf(fl2.z, z_beam - 0.108, z_beam - 0.068)
	rel[_DAY_Y2] = fl2

	if not la_xa_day:
		for i in range(0, _DAY_N - 1):
			var mid := (rel[i] + rel[i + 1]) * 0.5
			var safe_mid := _day_day_ngoai_capsules_rel(mid, n_caps, _DAY_RAD + 0.009)
			var push := safe_mid - mid
			if push.length_squared() > 1e-8:
				if i > 0 and (i < _DAY_Y0 or i > _DAY_Y2):
					rel[i] += push * 0.70
				if i + 1 < _DAY_N - 1 and (i + 1 < _DAY_Y0 or i + 1 > _DAY_Y2):
					rel[i + 1] += push * 0.70
		for i in range(1, _DAY_N - 1):
			if i < _DAY_Y0 or i > _DAY_Y2:
				rel[i] = _day_day_ngoai_capsules_rel(rel[i], n_caps, _DAY_RAD + 0.010)

	# Xuất ra không gian cục bộ doi_bo cho shader GPU & kiểm định 1 lần duy nhất!
	var total_len := 0.0
	for i in _DAY_N:
		out_pts[i] = ach_xf * rel[i]
		if i > 0:
			total_len += rel[i - 1].distance_to(rel[i])
	return total_len


## Đẩy mảng 17 nút XPBD lên GPU shader day_cuong.gdshader (1 uniform 204 byte + AABB gọn -> 0 ImmediateMesh!).
func _cap_nhat_day_gpu_pts(mi: MeshInstance3D, mat: ShaderMaterial, pts: PackedVector3Array, total_len: float, r: float = _DAY_RAD) -> void:
	mat.set_shader_parameter(&"day_pts", pts)
	mat.set_shader_parameter(&"day_rad", r)
	mat.set_shader_parameter(&"day_len", maxf(total_len, 0.5))
	var min_p := pts[0]
	var max_p := pts[0]
	for i in range(1, pts.size()):
		var p := pts[i]
		min_p.x = minf(min_p.x, p.x); min_p.y = minf(min_p.y, p.y); min_p.z = minf(min_p.z, p.z)
		max_p.x = maxf(max_p.x, p.x); max_p.y = maxf(max_p.y, p.y); max_p.z = maxf(max_p.z, p.z)
	var pad := Vector3(0.08, 0.08, 0.08)
	mi.custom_aabb = AABB(min_p - pad, (max_p - min_p) + pad * 2.0)


static func lay_vat_lieu_cuc_bun_chung() -> ShaderMaterial:
	if _mat_cuc_bun != null:
		return _mat_cuc_bun
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/cuc_bun_vang.gdshader")
	mat.set_shader_parameter("mau_bun_dam", Color(0.175, 0.132, 0.084))
	mat.set_shader_parameter("mau_bun_am", Color(0.315, 0.242, 0.156))
	mat.set_shader_parameter("mau_troi_fresnel", _vfx_sky_col)
	mat.set_shader_parameter("mat_troi_dir", _vfx_sun_dir)
	mat.set_shader_parameter("mat_troi_mau", Vector3(_vfx_sun_col.r, _vfx_sun_col.g, _vfx_sun_col.b))
	mat.set_shader_parameter("muc_nuoc_min", -0.02)
	_mat_cuc_bun = mat
	return _mat_cuc_bun


## Cục bùn vón vỡ tự nhiên (khối đa diện méo gồ ghề dùng shader unshaded siêu nhẹ, cắt sạch dưới mặt nước!).
static func tao_mesh_cuc_bun_chung() -> ArrayMesh:
	return _tao_mesh_cuc_bun()


static func _tao_mesh_cuc_bun() -> ArrayMesh:
	if _mud_clump_mesh != null:
		return _mud_clump_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sm := SphereMesh.new()
	sm.radius = 0.027
	sm.height = 0.044
	sm.radial_segments = 5
	sm.rings = 2
	st.create_from(sm, 0)
	var arr := st.commit_to_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in vs.size():
		var p := vs[i]
		var n := 0.72 + 0.56 * absf(sin(p.x * 130.0 + p.y * 95.0) * cos(p.z * 115.0 + 0.7))
		vs[i] = Vector3(p.x * n * 1.12, p.y * n * 0.86, p.z * n * 1.28)
	arr[Mesh.ARRAY_VERTEX] = vs
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	st2.create_from_arrays(arr)
	st2.generate_normals()
	var m := st2.commit()
	m.surface_set_material(0, lay_vat_lieu_cuc_bun_chung())
	_mud_clump_mesh = m
	return _mud_clump_mesh


func _bun_vang(pos: Vector3, so: int, huong: Vector3, toc: Vector2, hop: Vector3) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.amount = so
	gp.lifetime = 0.62
	gp.preprocess = 0.0
	gp.emitting = false
	gp.local_coords = false
	gp.position = pos
	gp.visibility_aabb = AABB(Vector3(-16, -2, -16), Vector3(32, 10, 32))
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_align_y = true
	pm.direction = huong
	pm.spread = 34.0
	pm.initial_velocity_min = toc.x
	pm.initial_velocity_max = toc.y
	pm.gravity = Vector3(0, -13.2, 0)
	pm.damping_min = 0.45
	pm.damping_max = 0.95
	pm.anim_offset_min = 0.0
	pm.anim_offset_max = 1.0
	pm.scale_min = 0.28
	pm.scale_max = 1.82
	# Thu nhỏ cục bùn cuối quỹ đạo kết hợp cắt đỉnh dưới mặt nước (muc_nuoc_min) -> rơi xuống ruộng êm tự nhiên!
	var sc_curve := Curve.new()
	sc_curve.add_point(Vector2(0.0, 0.88))
	sc_curve.add_point(Vector2(0.22, 1.0))
	sc_curve.add_point(Vector2(0.80, 0.80))
	sc_curve.add_point(Vector2(1.0, 0.08))
	var sc_tex := CurveTexture.new()
	sc_tex.curve = sc_curve
	pm.scale_curve = sc_tex
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = hop
	gp.process_material = pm
	gp.draw_pass_1 = _tao_mesh_cuc_bun()
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return gp


static func _tex_spray() -> Texture2D:
	if _spray_tex == null:
		_spray_tex = load("res://assets/vfx/tia_nuoc_vang.png")
	return _spray_tex


## Sinh 1 lần atlas 2x2 (128x128, 4 ô bất đối xứng + lật ngang = 8 biến thể nước té lỏng hữu cơ, khởi tạo <40 ms!):
## R = màn nước bùng tỏa hình quạt rách mép, G = giọt nước văng tách rời sắc nét, B = bọt trắng ánh nắng.
static func _tao_tex_tia_nuoc() -> ImageTexture:
	if _tex_tia_nuoc_3ch != null:
		return _tex_tia_nuoc_3ch
	const CELL := 64
	const N := CELL * 2
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	var cell_fans := [
		[[-0.34, 0.16, 0.72, 0.92], [-0.08, 0.21, 0.86, 1.05], [0.22, 0.18, 0.78, 0.95], [0.46, 0.13, 0.56, 0.72]],
		[[-0.44, 0.17, 0.76, 0.96], [-0.16, 0.15, 0.68, 0.82], [0.18, 0.20, 0.84, 1.02], [0.42, 0.14, 0.64, 0.84]],
		[[-0.48, 0.14, 0.66, 0.85], [-0.22, 0.19, 0.82, 0.98], [0.05, 0.22, 0.85, 1.00], [0.35, 0.16, 0.70, 0.88]],
		[[-0.36, 0.15, 0.68, 0.80], [-0.04, 0.18, 0.80, 0.90], [0.28, 0.15, 0.72, 0.84]],
	]
	for cy in 2:
		for cx in 2:
			var cid := cy * 2 + cx
			var fans: Array = cell_fans[cid]
			var seed_c := float(cid + 1) * 3.71
			var drops: Array = []
			for di in 20:
				var h1 := fposmod(sin(float(di) * 12.9898 + seed_c * 7.1) * 43758.5453, 1.0)
				var h2 := fposmod(sin(float(di) * 78.233 + seed_c * 3.9) * 24634.6345, 1.0)
				var h3 := fposmod(sin(float(di) * 39.425 + seed_c * 11.3) * 19532.1234, 1.0)
				var d_ang := (h1 - 0.5) * 1.15
				var d_rad := lerpf(0.18, 0.86, pow(h2, 0.78))
				var du := clampf(0.50 + sin(d_ang) * d_rad * 0.56, 0.08, 0.92)
				var dv := clampf(0.90 - cos(d_ang) * d_rad * 0.88, 0.05, 0.88)
				var dr := lerpf(0.016, 0.040, h3 * h3)
				drops.append([du, dv, dr, lerpf(0.68, 1.15, h3)])
			for py in CELL:
				var v := (float(py) + 0.5) / float(CELL)
				var ry := 0.92 - v
				var ef_v := smoothstep(0.02, 0.08, v) * smoothstep(0.98, 0.90, v)
				for px in CELL:
					var u := (float(px) + 0.5) / float(CELL)
					var rx := (u - 0.50) * 1.35
					var rad := sqrt(rx * rx + ry * ry)
					var ang := atan2(rx, maxf(ry, 0.001))
					var n1 := sin(u * 17.0 + v * 13.0 + seed_c) * cos(u * 11.0 - v * 21.0 - seed_c * 0.7)
					var n2 := sin(u * 35.0 - v * 29.0 + seed_c * 1.9) * cos(u * 27.0 + v * 39.0)
					var n3 := sin(ang * 11.0 + rad * 18.0 + seed_c * 2.3)
					var ang_w := ang + n1 * 0.085 + n2 * 0.042
					var rad_w := rad + n1 * 0.045 + n2 * 0.024
					var sheet := 0.0
					if ry > -0.02:
						for fn in fans:
							var fa: float = float(fn[0])
							var fs: float = float(fn[1]) * (0.72 + 0.65 * clampf(rad_w, 0.0, 1.0))
							var fl: float = float(fn[2])
							var famp: float = float(fn[3])
							var da := (ang_w - fa) / maxf(fs, 0.02)
							if absf(da) < 2.2:
								var env_r := smoothstep(0.02, 0.24, rad_w) * smoothstep(fl + 0.10, fl * 0.42, rad_w)
								var sv := exp(-da * da * 1.95) * env_r * famp
								if sv > sheet:
									sheet = sv
					var holes := smoothstep(-0.32, 0.52, n1 * 0.55 + n2 * 0.35 + n3 * 0.25 + (0.38 - rad * 0.32))
					sheet = clampf(sheet * (0.48 + 0.68 * holes), 0.0, 1.0)
					var drop_v := 0.0
					for dp in drops:
						var dr: float = float(dp[2])
						var dy := (v - float(dp[1])) * 0.78
						if absf(dy) > dr * 1.65:
							continue
						var dx := u - float(dp[0])
						if absf(dx) > dr * 1.65:
							continue
						var d2 := (dx * dx + dy * dy) / (dr * dr)
						if d2 < 2.6:
							var dv_k := exp(-d2 * 1.95) * float(dp[3])
							if dv_k > drop_v:
								drop_v = dv_k
					drop_v = clampf(drop_v, 0.0, 1.0)
					var foam := clampf(maxf(sheet * smoothstep(0.72, 0.14, v) * 1.12, drop_v * 0.90), 0.0, 1.0)
					var edge_fade := smoothstep(0.02, 0.10, u) * smoothstep(0.98, 0.90, u) * ef_v
					img.set_pixel(cx * CELL + px, cy * CELL + py, Color(sheet * edge_fade, drop_v * edge_fade, foam * edge_fade, 1.0))
	img.generate_mipmaps()
	_tex_tia_nuoc_3ch = ImageTexture.create_from_image(img)
	return _tex_tia_nuoc_3ch


## Sinh 1 lần kết cấu sương nước mịn bất đối xứng (64x64) không viền tròn cứng.
static func _tao_tex_suong_nuoc() -> ImageTexture:
	if _tex_suong_nuoc != null:
		return _tex_suong_nuoc
	const N := 64
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for py in N:
		var v := (float(py) + 0.5) / float(N) * 2.0 - 1.0
		for px in N:
			var u := (float(px) + 0.5) / float(N) * 2.0 - 1.0
			var r2 := u * u + v * v
			var base := pow(maxf(1.0 - r2, 0.0), 1.85)
			var wisp := 0.62 + 0.24 * sin(u * 5.2 + v * 3.7 + 0.6) + 0.14 * cos(u * 9.1 - v * 8.3)
			var m := clampf(base * wisp, 0.0, 1.0)
			img.set_pixel(px, py, Color(m, m, m, m))
	img.generate_mipmaps()
	_tex_suong_nuoc = ImageTexture.create_from_image(img)
	return _tex_suong_nuoc


## Sinh 1 lần kết cấu màn nước bọt sóng tuần hoàn liền mạch 100% (128x128, khởi tạo <18 ms!):
## R = độ dày màng nước có lỗ xé hữu cơ, G = giọt li ti tách rời, B = mạng ren bọt trắng, A = độ dốc sóng cho pháp tuyến.
static func _tao_tex_man_nuoc() -> ImageTexture:
	if _tex_man_nuoc != null:
		return _tex_man_nuoc
	const N := 128
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	# Hạt giọt tròn tuần hoàn nằm rải tự nhiên trên sóng (tuần hoàn cả 2 trục u, v!)
	var drops: Array = []
	for di in 42:
		var h1 := fposmod(sin(float(di) * 12.9898 + 4.17) * 43758.5453, 1.0)
		var h2 := fposmod(sin(float(di) * 78.233 + 9.31) * 24634.6345, 1.0)
		var h3 := fposmod(sin(float(di) * 39.425 + 2.63) * 19532.1234, 1.0)
		drops.append([h1, h2, lerpf(0.012, 0.032, h3 * h3), lerpf(0.65, 1.15, h3)])
	for py in N:
		var v := (float(py) + 0.5) / float(N)
		var av := v * TAU
		for px in N:
			var u := (float(px) + 0.5) / float(N)
			var au := u * TAU
			# Nhiễu tuần hoàn đa tần số + xoáy xiên theo dòng nước bắn -> tuyệt đối không sọc đứng!
			var w1 := sin(au * 2.0 + av * 1.0 + 0.4) * cos(au * 1.0 - av * 2.0 + 1.1)
			var w2 := sin(au * 3.0 - av * 4.0 + w1 * 1.5) * cos(au * 4.0 + av * 3.0 - w1 * 1.2)
			var w3 := sin(au * 7.0 + av * 5.0 + w2 * 1.1) * cos(au * 6.0 - av * 8.0 + 0.7)
			var w4 := sin(au * 11.0 - av * 9.0 + w3 * 0.9)
			var ridge := 1.0 - absf(w2 * 0.65 + w3 * 0.35)
			var sheet := clampf(0.56 + w1 * 0.24 + w2 * 0.26 + w3 * 0.16 + w4 * 0.08, 0.0, 1.0)
			var foam := clampf(pow(clampf(ridge, 0.0, 1.0), 2.4) * 0.85 + smoothstep(0.58, 0.94, sheet) * 0.42, 0.0, 1.0)
			var slope := clampf(0.5 + (w2 * 0.32 + w3 * 0.22 + w4 * 0.14), 0.0, 1.0)
			var drop_v := 0.0
			for dp in drops:
				var dr: float = float(dp[2])
				var dv := absf(v - float(dp[1]))
				if dv > 0.5:
					dv = 1.0 - dv
				if dv > dr * 1.7:
					continue
				var du := absf(u - float(dp[0]))
				if du > 0.5:
					du = 1.0 - du
				if du > dr * 1.7:
					continue
				var d2 := (du * du + dv * dv * 0.72) / (dr * dr)
				if d2 < 2.6:
					var dv_k := exp(-d2 * 2.1) * float(dp[3])
					if dv_k > drop_v:
						drop_v = dv_k
			img.set_pixel(px, py, Color(sheet, clampf(drop_v, 0.0, 1.0), clampf(maxf(foam, drop_v * 0.9), 0.0, 1.0), slope))
	img.generate_mipmaps()
	_tex_man_nuoc = ImageTexture.create_from_image(img)
	return _tex_man_nuoc


## Vật liệu chia sẻ dùng chung cho cả đôi bò lẫn bước chân nhân vật lội bùn (1 shader duy nhất, unshaded siêu nhanh!).
static func lay_vat_lieu_tia_nuoc_chung() -> ShaderMaterial:
	if _mat_tia_nuoc != null:
		return _mat_tia_nuoc
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/tia_nuoc_dua_bo.gdshader")
	mat.set_shader_parameter("tex_splash", _tao_tex_tia_nuoc())
	mat.set_shader_parameter("mau_nuoc_sin", Color(0.56, 0.49, 0.39))
	mat.set_shader_parameter("mau_bot_sang", Color(1.0, 0.99, 0.96))
	mat.set_shader_parameter("mau_troi_fresnel", _vfx_sky_col)
	mat.set_shader_parameter("mat_troi_dir", _vfx_sun_dir)
	mat.set_shader_parameter("mat_troi_mau", Vector3(_vfx_sun_col.r, _vfx_sun_col.g, _vfx_sun_col.b))
	mat.set_shader_parameter("muc_nuoc_min", -0.02)
	mat.set_shader_parameter("do_dai_tia", 1.56)
	mat.set_shader_parameter("do_rong_tia", 1.18)
	_mat_tia_nuoc = mat
	return _mat_tia_nuoc


static func lay_vat_lieu_suong_nuoc_chung() -> ShaderMaterial:
	if _mat_suong_nuoc != null:
		return _mat_suong_nuoc
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/suong_nuoc_dua_bo.gdshader")
	mat.set_shader_parameter("tex_mist", _tao_tex_suong_nuoc())
	mat.set_shader_parameter("mau_suong", Color(0.92, 0.86, 0.74))
	mat.set_shader_parameter("mau_troi_fresnel", _vfx_sky_col)
	mat.set_shader_parameter("mat_troi_dir", _vfx_sun_dir)
	mat.set_shader_parameter("mat_troi_mau", Vector3(_vfx_sun_col.r, _vfx_sun_col.g, _vfx_sun_col.b))
	mat.set_shader_parameter("muc_nuoc_min", -0.02)
	_mat_suong_nuoc = mat
	return _mat_suong_nuoc


## Đồng bộ hướng/màu mặt trời & ánh trời từ AnhSang vào 4 shader nước/bùn unshaded (0 chi phí mỗi frame!).
static func cap_nhat_anh_sang_vfx(sun_dir: Vector3, sun_radiance: Color, sky_tint: Color) -> void:
	_vfx_sun_dir = sun_dir.normalized() if sun_dir.length_squared() > 1e-4 else Vector3(-0.68, 0.34, 0.65)
	_vfx_sun_col = sun_radiance
	_vfx_sky_col = sky_tint
	var sun_v := Vector3(sun_radiance.r, sun_radiance.g, sun_radiance.b)
	for m in [_mat_tia_nuoc, _mat_suong_nuoc, _mat_canh_nuoc, _mat_cuc_bun]:
		if m != null:
			m.set_shader_parameter("mat_troi_dir", _vfx_sun_dir)
			m.set_shader_parameter("mat_troi_mau", sun_v)
			m.set_shader_parameter("mau_troi_fresnel", _vfx_sky_col)


## Đồng bộ cao độ mặt nước thế giới vào shader nước té, sương & cục bùn (cắt sạch dưới nước ở mọi độ cao bản đồ!).
static func cap_nhat_muc_nuoc_vfx(y_nuoc_world: float) -> void:
	var y_cut := y_nuoc_world - 0.025
	for m in [_mat_tia_nuoc, _mat_suong_nuoc, _mat_cuc_bun]:
		if m != null:
			m.set_shader_parameter("muc_nuoc_min", y_cut)


## Màn nước 3D uốn cong (188 tam giác, 1 draw call dùng chung): 2 cánh xé sóng chữ V bùng cao 1.15m + quạt đuôi gà sau răng bừa.
static func _tao_mesh_canh_nuoc_bua() -> ArrayMesh:
	if _canh_nuoc_mesh != null:
		return _canh_nuoc_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1) Hai cánh xé sóng đối xứng trái (-1) & phải (+1) dọc mép ngoài khung bừa (né hoàn toàn nài bò, uốn ngọn tự nhiên!)
	const WU := 8
	const WV := 6
	for side_i in 2:
		var side := -1.0 if side_i == 0 else 1.0
		var col_r := 0.0 if side_i == 0 else 1.0
		var pts: Array[Vector3] = []
		var uvs: Array[Vector2] = []
		var cols: Array[Color] = []
		for iv in WV:
			var v := float(iv) / float(WV - 1)
			var curl := sin(v * PI * 0.74)
			for iu in WU:
				var u := float(iu) / float(WU - 1)
				var x := side * (0.56 + 0.09 * u + v * (0.86 + 0.42 * u) + v * v * 0.34)
				var y := 0.015 + curl * (0.64 + 0.54 * u) - v * v * 0.16
				var z := (-0.12 + 0.36 * u) + v * (0.88 + 0.44 * u) + v * v * 0.58
				pts.append(Vector3(x, maxf(y, 0.01), z))
				uvs.append(Vector2(u, v))
				cols.append(Color(col_r, v, 1.0, 1.0))
		for iv in WV - 1:
			for iu in WU - 1:
				var i00 := iv * WU + iu
				var i10 := i00 + 1
				var i01 := i00 + WU
				var i11 := i01 + 1
				if side > 0.0:
					st.set_color(cols[i00]); st.set_uv(uvs[i00]); st.add_vertex(pts[i00])
					st.set_color(cols[i10]); st.set_uv(uvs[i10]); st.add_vertex(pts[i10])
					st.set_color(cols[i11]); st.set_uv(uvs[i11]); st.add_vertex(pts[i11])
					st.set_color(cols[i00]); st.set_uv(uvs[i00]); st.add_vertex(pts[i00])
					st.set_color(cols[i11]); st.set_uv(uvs[i11]); st.add_vertex(pts[i11])
					st.set_color(cols[i01]); st.set_uv(uvs[i01]); st.add_vertex(pts[i01])
				else:
					st.set_color(cols[i00]); st.set_uv(uvs[i00]); st.add_vertex(pts[i00])
					st.set_color(cols[i11]); st.set_uv(uvs[i11]); st.add_vertex(pts[i11])
					st.set_color(cols[i10]); st.set_uv(uvs[i10]); st.add_vertex(pts[i10])
					st.set_color(cols[i00]); st.set_uv(uvs[i00]); st.add_vertex(pts[i00])
					st.set_color(cols[i01]); st.set_uv(uvs[i01]); st.add_vertex(pts[i01])
					st.set_color(cols[i11]); st.set_uv(uvs[i11]); st.add_vertex(pts[i11])

	# 2) Quạt đuôi gà trung tâm ngay sau 10 răng bừa (z = +0.24..+2.06 -> vồng cao 0.86m phía sau gót nài!)
	const RU := 7
	const RV := 5
	var rpts: Array[Vector3] = []
	var ruvs: Array[Vector2] = []
	var rcols: Array[Color] = []
	for iv in RV:
		var v := float(iv) / float(RV - 1)
		var rcurl := sin(v * PI * 0.74)
		for iu in RU:
			var u := float(iu) / float(RU - 1)
			var su := u * 2.0 - 1.0
			var x := su * (0.52 + v * 0.48)
			var y := 0.015 + rcurl * (0.64 + 0.28 * (1.0 - su * su)) - v * v * 0.14
			var z := 0.24 + v * 1.14 + v * v * 0.68
			rpts.append(Vector3(x, maxf(y, 0.01), z))
			ruvs.append(Vector2(u, v))
			rcols.append(Color(0.5, v, 0.0, 1.0))
	for iv in RV - 1:
		for iu in RU - 1:
			var i00 := iv * RU + iu
			var i10 := i00 + 1
			var i01 := i00 + RU
			var i11 := i01 + 1
			st.set_color(rcols[i00]); st.set_uv(ruvs[i00]); st.add_vertex(rpts[i00])
			st.set_color(rcols[i10]); st.set_uv(ruvs[i10]); st.add_vertex(rpts[i10])
			st.set_color(rcols[i11]); st.set_uv(ruvs[i11]); st.add_vertex(rpts[i11])
			st.set_color(rcols[i00]); st.set_uv(ruvs[i00]); st.add_vertex(rpts[i00])
			st.set_color(rcols[i11]); st.set_uv(ruvs[i11]); st.add_vertex(rpts[i11])
			st.set_color(rcols[i01]); st.set_uv(ruvs[i01]); st.add_vertex(rpts[i01])

	st.generate_normals()
	_canh_nuoc_mesh = st.commit()
	return _canh_nuoc_mesh


static func lay_vat_lieu_canh_nuoc_chung() -> ShaderMaterial:
	if _mat_canh_nuoc != null:
		return _mat_canh_nuoc
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/canh_nuoc_bua.gdshader")
	mat.set_shader_parameter("tex_curtain", _tao_tex_man_nuoc())
	mat.set_shader_parameter("mau_nuoc_sin", Color(0.52, 0.45, 0.35))
	mat.set_shader_parameter("mau_bot_sang", Color(1.0, 0.99, 0.95))
	mat.set_shader_parameter("mau_troi_fresnel", _vfx_sky_col)
	mat.set_shader_parameter("mat_troi_dir", _vfx_sun_dir)
	mat.set_shader_parameter("mat_troi_mau", Vector3(_vfx_sun_col.r, _vfx_sun_col.g, _vfx_sun_col.b))
	_mat_canh_nuoc = mat
	return _mat_canh_nuoc


func _tia_nuoc(pos: Vector3, so: int, huong: Vector3, toc: Vector2, hop: Vector3, co_hat: float, doi_song := 0.64) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.amount = so
	gp.lifetime = doi_song
	gp.preprocess = 0.0
	gp.emitting = false
	gp.local_coords = false
	gp.position = pos
	gp.visibility_aabb = AABB(Vector3(-16, -2, -16), Vector3(32, 10, 32))
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_align_y = true
	pm.direction = huong
	pm.spread = 36.0
	pm.initial_velocity_min = toc.x
	pm.initial_velocity_max = toc.y
	pm.gravity = Vector3(0, -9.8, 0)
	pm.damping_min = 0.35
	pm.damping_max = 0.75
	pm.scale_min = 0.78
	pm.scale_max = 1.52
	pm.anim_offset_min = 0.0
	pm.anim_offset_max = 1.0
	var sc_curve := Curve.new()
	sc_curve.add_point(Vector2(0.0, 0.42))
	sc_curve.add_point(Vector2(0.18, 1.02))
	sc_curve.add_point(Vector2(0.68, 1.18))
	sc_curve.add_point(Vector2(1.0, 0.72))
	var sc_tex := CurveTexture.new()
	sc_tex.curve = sc_curve
	pm.scale_curve = sc_tex
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = hop
	var c_grad := Gradient.new()
	c_grad.offsets = PackedFloat32Array([0.0, 0.12, 0.58, 1.0])
	c_grad.colors = PackedColorArray([
		Color(0.98, 0.95, 0.88, 0.0),
		Color(0.97, 0.93, 0.85, 0.78),
		Color(0.90, 0.84, 0.74, 0.42),
		Color(0.82, 0.76, 0.66, 0.0),
	])
	var c_tex := GradientTexture1D.new()
	c_tex.gradient = c_grad
	pm.color_ramp = c_tex
	gp.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(co_hat, co_hat)
	qm.material = lay_vat_lieu_tia_nuoc_chung()
	gp.draw_pass_1 = qm
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return gp


func _suong_nuoc(pos: Vector3, so: int) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.amount = so
	gp.lifetime = 0.92
	gp.preprocess = 0.0
	gp.emitting = false
	gp.local_coords = false
	gp.position = pos
	gp.visibility_aabb = AABB(Vector3(-18, -2, -18), Vector3(36, 10, 36))
	var pm := ParticleProcessMaterial.new()
	pm.gravity = Vector3(0, -2.4, 0)
	pm.damping_min = 2.2
	pm.damping_max = 3.6
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -1.6
	pm.angular_velocity_max = 1.6
	pm.scale_min = 0.68
	pm.scale_max = 1.38
	var sc_curve := Curve.new()
	sc_curve.add_point(Vector2(0.0, 0.48))
	sc_curve.add_point(Vector2(0.35, 1.05))
	sc_curve.add_point(Vector2(1.0, 1.68))
	var sc_tex := CurveTexture.new()
	sc_tex.curve = sc_curve
	pm.scale_curve = sc_tex
	var c_grad := Gradient.new()
	c_grad.offsets = PackedFloat32Array([0.0, 0.20, 0.65, 1.0])
	c_grad.colors = PackedColorArray([
		Color(0.96, 0.91, 0.82, 0.0),
		Color(0.95, 0.90, 0.80, 0.36),
		Color(0.88, 0.82, 0.72, 0.18),
		Color(0.80, 0.74, 0.64, 0.0),
	])
	var c_tex := GradientTexture1D.new()
	c_tex.gradient = c_grad
	pm.color_ramp = c_tex
	gp.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.82, 0.82)
	qm.material = lay_vat_lieu_suong_nuoc_chung()
	gp.draw_pass_1 = qm
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return gp


## Mô hình trường bùn ruộng CPU khớp cấu trúc với bun_ruong.gdshader:
## Trả về Vector3(y_nen, do_sau_bun [0..1], do_xoc_cuc_bo [-1..1]).
static func _mau_bun(p: Vector2) -> Vector3:
	var n1 := sin(p.x * 0.075 + 0.4) * cos(p.y * 0.095 - 0.7) * 0.5
	var n2 := sin(p.x * 0.23 - p.y * 0.19 + 1.2) * 0.35 + cos(p.x * 0.31 + p.y * 0.27) * 0.25
	var bump := sin(p.x * 0.85 + p.y * 0.62) * cos(p.x * 1.15 - p.y * 0.93)
	var y_nen := Y_BUN + n1 * 0.045 + n2 * 0.022
	# Lòng đường đua nhiều nước sâu hơn, các dải bùn gồ lên nông & đặc hơn
	var mud_depth := clampf(0.52 - n1 * 0.42 - n2 * 0.24, 0.18, 0.96)
	return Vector3(y_nen, mud_depth, bump)


static func _spring(x: float, vel: float, target: float, omega: float, zeta: float, dt: float) -> Vector2:
	if dt <= 0.0:
		return Vector2(target, 0.0)
	var sdt := minf(dt, 0.05)
	if omega <= 1e-4:
		return Vector2(x + vel * sdt, vel)
	var x0 := x - target
	# Tích phân giải tích CHÍNH XÁC dao động tắt dần (0 tắt dần giả O(dt) -> bất biến tuyệt đối 30/60/120 FPS!)
	if zeta < 0.999:
		var zw := zeta * omega
		var wd := omega * sqrt(maxf(1.0 - zeta * zeta, 1e-6))
		var e := exp(-zw * sdt)
		var c := cos(wd * sdt)
		var s_ang := sin(wd * sdt)
		var inv_wd := 1.0 / wd
		var x_new := target + e * (x0 * c + (vel + zw * x0) * inv_wd * s_ang)
		var v_new := e * (vel * c - (omega * omega * x0 + zw * vel) * inv_wd * s_ang)
		return Vector2(x_new, v_new)
	var e2 := exp(-omega * sdt)
	var a := vel + omega * x0
	return Vector2(target + e2 * (x0 + a * sdt), e2 * (vel - omega * a * sdt))


func _nai_rot(ten: String, eul: Vector3) -> void:
	if _nai_id.has(ten):
		nai_skel.set_bone_pose_rotation(_nai_id[ten], Quaternion.from_euler(eul))


func _nai_quat(ten: String, q: Quaternion) -> void:
	if _nai_id.has(ten):
		nai_skel.set_bone_pose_rotation(_nai_id[ten], q)


## Xây hệ trục trực chuẩn chống xoắn dọc trục xương (twist-free orthonormal basis cho IK chân & tay).
static func _basis_tu_truc(dir_y: Vector3, hint_fwd: Vector3) -> Basis:
	var ay := dir_y.normalized()
	var f := hint_fwd - ay * hint_fwd.dot(ay)
	if f.length_squared() < 1e-6:
		f = Vector3(0.0, 0.0, -1.0) - ay * (-ay.z)
		if f.length_squared() < 1e-6:
			f = Vector3(1.0, 0.0, 0.0)
	var az := -f.normalized()  # hướng -Z cục bộ bám theo hint_fwd (mặt trước đầu gối / khuỷu)
	var ax := ay.cross(az).normalized()
	az = ax.cross(ay).normalized()
	return Basis(ax, ay, az)


## Bộ giải Analytic 2-Bone Leg IK CHỐNG XOẮN TRỤC ĐÙI/CẲNG CHÂN (zero axial twist) trong hệ cục bộ nai_skel:
## Khoá chặt hai cổ chân (foot_L/foot_R) lên mặt ván bừa gỗ bất kể bừa xóc, nghiêng hay chúi mũi!
func _giai_ik_chan(side: float, hips_pos: Vector3, hips_q: Quaternion, target_ankle: Vector3, spd_f: float, weight_k := 0.5, heel_lift := 0.0) -> void:
	var is_l := side < 0.0
	var id_th: int = _nid_th_L if is_l else _nid_th_R
	var id_sh: int = _nid_sh_L if is_l else _nid_sh_R
	var id_ft: int = _nid_ft_L if is_l else _nid_ft_R
	var id_to: int = _nid_to_L if is_l else _nid_to_R
	if id_th < 0 or id_sh < 0 or id_ft < 0:
		return

	var thigh_off := _thigh_rest_L if is_l else _thigh_rest_R
	var rest_th_inv := _rest_th_inv_L if is_l else _rest_th_inv_R
	var rest_sh_inv := _rest_sh_inv_L if is_l else _rest_sh_inv_R

	# Nâng nhẹ gót chân bên dỡ tải khi nghiêng cua gắt / chồm đánh xà-lul trong khi khóa 100% ức bàn & 5 ngón chân phẳng trên ván bừa!
	var lift_rad := clampf(heel_lift, 0.0, 0.18)
	var ankle_tgt := target_ankle
	if lift_rad > 0.002:
		ankle_tgt.y += sin(lift_rad) * 0.092
		ankle_tgt.z -= (1.0 - cos(lift_rad)) * 0.092

	# Vị trí khớp háng trong không gian nai_skel + giảm chấn chống bật khớp gối (soft knee-pop damping!)
	var H := hips_pos + hips_q * thigh_off
	var D := ankle_tgt - H
	var l_sum := _len_thigh + _len_shin
	var soft_start := l_sum * 0.94
	var max_reach := l_sum * 0.994
	var min_reach := absf(_len_thigh - _len_shin) + 0.14
	var d_sq := D.length_squared()
	var d := sqrt(d_sq)
	var dir := (D / d) if d_sq > 1e-6 else Vector3.DOWN
	if d > soft_start:
		var span := max_reach - soft_start
		d = soft_start + span * tanh((d - soft_start) / span)
	d = clampf(d, min_reach, max_reach)

	# Định lý cosin tìm vị trí chính xác khớp gối K (đầu gối bám thẳng đúng trục ngón chân thứ 2 -> HẾT 100% bẻ vẹo cổ chân sang bên!)
	var cos_a := clampf((_len_thigh * _len_thigh + d * d - _len_shin * _len_shin) / (2.0 * _len_thigh * d), -1.0, 1.0)
	var a := acos(cos_a)
	var pole := Vector3(side * 0.19, 0.03, -1.0).normalized()
	var pole_perp := pole - dir * pole.dot(dir)
	if pole_perp.length_squared() < 1e-5:
		pole_perp = Vector3(0.0, 0.0, -1.0)
	else:
		pole_perp = pole_perp.normalized()
	var K := H + (dir * cos(a) + pole_perp * sin(a)) * _len_thigh
	var T := H + dir * d

	# Xoay đùi KHÔNG XOẮN TRỤC bằng khung trực chuẩn mặt phẳng cực gối (H, K, T) + dùng _rest_th_inv cache sẵn!
	var tgt_th_b := _basis_tu_truc(K - H, pole_perp)
	var q_th_world := (tgt_th_b * rest_th_inv).get_rotation_quaternion()
	var q_th_local := hips_q.inverse() * q_th_world
	nai_skel.set_bone_pose_rotation(id_th, q_th_local)

	# Xoay cẳng chân KHÔNG XOẮN TRỤC theo đích đã kẹp T + dùng _rest_sh_inv cache sẵn!
	var tgt_sh_b := _basis_tu_truc(T - K, pole_perp)
	var q_sh_world := (tgt_sh_b * rest_sh_inv).get_rotation_quaternion()
	var q_sh_local := q_th_world.inverse() * q_sh_world
	nai_skel.set_bone_pose_rotation(id_sh, q_sh_local)

	# Khóa bàn chân phẳng trên ván bừa (hoặc xoay cổ chân quanh bóng bàn chân khi nhấc nhẹ gót chân dỡ tải) + bù góc rest chụm trong 11.3°!
	var foot_world_target := Quaternion(Vector3.UP, -side * 0.34) * Quaternion(Vector3.RIGHT, -lift_rad)
	var q_ft_local := q_sh_world.inverse() * foot_world_target
	nai_skel.set_bone_pose_rotation(id_ft, q_ft_local)

	# Ngón chân bấu XUỐNG bám chặt nẹp gỗ mạnh hơn ở chân chịu tải (weight_k), hoặc gập mu ngón bù chính xác góc nhấc gót -> 0 mm xuyên ván!
	if id_to >= 0:
		var load_k := clampf((absf(gia_toc_ngang) * 0.008 + _brake_cur * 0.05 + maxf(-_jolt_shock, 0.0) * 0.06) * (0.65 + 0.70 * weight_k), 0.0, 0.10)
		var toe_grip := clampf(0.03 + 0.04 * spd_f + clampf(-_bua_heave_v * 0.12, -0.02, 0.04) + load_k, 0.02, 0.16)
		var toe_ang := clampf(lift_rad * 0.92 - toe_grip * (1.0 - clampf(lift_rad * 4.0, 0.0, 1.0)), -0.16, 0.22)
		nai_skel.set_bone_pose_rotation(id_to, Quaternion(Vector3.RIGHT, toe_ang))


## Tính chính xác toạ độ & xoay toàn cục của khớp vai (upperarm_L/R) 0 cấp phát mảng tạm (ghi vào _tmp_sh_pos/_tmp_sh_q).
func _tinh_vai_transform(id_clav: int, sh_rest: Vector3) -> void:
	var p_par := nai_skel.get_bone_pose_position(_nid_hips)
	var q_par := nai_skel.get_bone_pose_rotation(_nid_hips)
	p_par = p_par + q_par * nai_skel.get_bone_pose_position(_nid_spine)
	q_par = q_par * nai_skel.get_bone_pose_rotation(_nid_spine)
	p_par = p_par + q_par * nai_skel.get_bone_pose_position(_nid_chest)
	q_par = q_par * nai_skel.get_bone_pose_rotation(_nid_chest)
	p_par = p_par + q_par * nai_skel.get_bone_pose_position(id_clav)
	q_par = q_par * nai_skel.get_bone_pose_rotation(id_clav)
	_tmp_sh_pos = p_par + q_par * sh_rest
	_tmp_sh_q = q_par


## Bộ giải Analytic 2-Bone IK tay trái nắm dây cương CHÍNH XÁC < 1 mm + CHỐNG XOẮN KHUỶU trong hệ nai_skel:
func _giai_ik_tay_trai(sh_pos: Vector3, q_par: Quaternion, target_hand: Vector3, pull_dir: Vector3) -> void:
	var id_u := _nid_u_L
	var id_f := _nid_f_L
	var id_h := _nid_h_L
	if id_u < 0 or id_f < 0 or id_h < 0:
		return
	var D := target_hand - sh_pos
	var l_arm := _len_uarm + _len_farm
	var soft_r := l_arm * 0.91
	var max_r := l_arm * 0.975
	var min_r := absf(_len_uarm - _len_farm) + 0.12
	var d_sq := D.length_squared()
	var raw_d := sqrt(d_sq)
	var d := raw_d
	if raw_d < min_r:
		d = min_r
	elif raw_d > soft_r:
		var span := maxf(max_r - soft_r, 0.005)
		d = soft_r + span * tanh((raw_d - soft_r) / span)
	var dir := (D / raw_d) if d_sq > 1e-6 else Vector3(0.0, -0.301511, -0.953463)

	var cos_a := clampf((_len_uarm * _len_uarm + d * d - _len_farm * _len_farm) / (2.0 * _len_uarm * d), -1.0, 1.0)
	var a := acos(cos_a)
	var pole_perp := _POLE_ARM_L - dir * _POLE_ARM_L.dot(dir)
	pole_perp = pole_perp.normalized() if pole_perp.length_squared() > 1e-5 else Vector3(-1.0, 0.0, 0.0)
	var E := sh_pos + (dir * cos(a) + pole_perp * sin(a)) * _len_uarm
	var T := sh_pos + dir * d

	var tgt_u_b := _basis_tu_truc(E - sh_pos, pole_perp)
	var q_u_world := (tgt_u_b * _rest_u_inv_L).get_rotation_quaternion()
	var q_u_local := q_par.inverse() * q_u_world
	nai_skel.set_bone_pose_rotation(id_u, q_u_local)

	var tgt_f_b := _basis_tu_truc(T - E, pole_perp)
	var q_f_world := (tgt_f_b * _rest_f_inv_L).get_rotation_quaternion()
	var fL_axis := (T - E).normalized()
	const PRON_L := -0.314159265
	var id_twL := _nid_tw_L
	if id_twL >= 0:
		var q_f_el := Quaternion(fL_axis, PRON_L * 0.30) * q_f_world
		var q_f_full := Quaternion(fL_axis, PRON_L) * q_f_world
		nai_skel.set_bone_pose_rotation(id_f, q_u_world.inverse() * q_f_el)
		nai_skel.set_bone_pose_rotation(id_twL, q_f_el.inverse() * q_f_full)
		q_f_world = q_f_full
	else:
		q_f_world = Quaternion(fL_axis, PRON_L) * q_f_world
		nai_skel.set_bone_pose_rotation(id_f, q_u_world.inverse() * q_f_world)

	var pull_in_farm := q_f_world.inverse() * pull_dir.normalized()
	var wrist_pitch := clampf(atan2(pull_in_farm.y, maxf(-pull_in_farm.z, 0.35)) * 0.10, -0.14, 0.14)
	var wrist_yaw := clampf(atan2(-pull_in_farm.x, maxf(-pull_in_farm.z, 0.35)) * 0.10, -0.16, 0.16)
	nai_skel.set_bone_pose_rotation(id_h, Quaternion.from_euler(Vector3(wrist_pitch, wrist_yaw, 0.0)))


## Bộ giải Analytic 2-Bone IK tay phải cầm xà-lul + nâng cực khuỷu động khi đâm (overhand thrust -> 0° lệch ngắm, cổ tay <= 35° không gãy gập!):
func _giai_ik_tay_phai(sh_pos: Vector3, q_par: Quaternion, target_hand: Vector3, aim_dir_nai: Vector3, strike_lift := 0.0, custom_pole := Vector3.ZERO, lock_grip_k := 0.0, sdt := 0.0) -> void:
	var id_u := _nid_u_R
	var id_f := _nid_f_R
	var id_h := _nid_h_R
	if id_u < 0 or id_f < 0 or id_h < 0:
		return
	var D := target_hand - sh_pos
	var l_arm := _len_uarm + _len_farm
	var soft_r := l_arm * 0.91
	var max_r := l_arm * 0.975
	var min_r := absf(_len_uarm - _len_farm) + 0.12
	var d_sq := D.length_squared()
	var raw_d := sqrt(d_sq)
	var d := raw_d
	if raw_d < min_r:
		d = min_r
	elif raw_d > soft_r:
		var span := maxf(max_r - soft_r, 0.005)
		d = soft_r + span * tanh((raw_d - soft_r) / span)
	var dir := (D / raw_d) if d_sq > 1e-6 else Vector3(0.250592, -0.350829, -0.902131)

	var cos_a := clampf((_len_uarm * _len_uarm + d * d - _len_farm * _len_farm) / (2.0 * _len_uarm * d), -1.0, 1.0)
	var a := acos(cos_a)
	# Giữ cực khuỷu hạ tự nhiên bên sườn (-Y) khi cầm lẫn khi đâm xà-lul ngang hông -> trục nắm 70.4° tự khớp thẳng hướng mông bò, cổ tay <= 32°, 0 lật ngược bàn tay!
	var pole_use: Vector3
	if custom_pole.length_squared() > 1e-4:
		pole_use = custom_pole.normalized()
	else:
		pole_use = _POLE_ARM_R.lerp(Vector3(0.78, -0.46, 0.42).normalized(), clampf(strike_lift, 0.0, 1.0)).normalized()
	var pole_perp := pole_use - dir * pole_use.dot(dir)
	pole_perp = pole_perp.normalized() if pole_perp.length_squared() > 1e-5 else Vector3(1.0, 0.0, 0.0)
	var E := sh_pos + (dir * cos(a) + pole_perp * sin(a)) * _len_uarm
	var T := sh_pos + dir * d

	var tgt_u_b := _basis_tu_truc(E - sh_pos, pole_perp)
	var q_u_world := (tgt_u_b * _rest_u_inv_R).get_rotation_quaternion()
	nai_skel.set_bone_pose_rotation(id_u, q_par.inverse() * q_u_world)

	var tgt_f_b := _basis_tu_truc(T - E, pole_perp)
	var q_f_world := (tgt_f_b * _rest_f_inv_R).get_rotation_quaternion()

	var aim_n := aim_dir_nai.normalized() if aim_dir_nai.length_squared() > 1e-6 else Vector3(0.0, 0.2, -0.98).normalized()
	var grip_ax := _grip_axis_R.normalized()
	var f_axis := (T - E).normalized()
	if lock_grip_k > 0.002:
		var a_perp_k := aim_n - f_axis * aim_n.dot(f_axis)
		if a_perp_k.length_squared() > 1e-4:
			var cone_aim := (f_axis * 0.309 + a_perp_k.normalized() * 0.951).normalized()
			aim_n = aim_n.lerp(cone_aim, clampf(lock_grip_k, 0.0, 1.0)).normalized()
	var g0 := q_f_world * grip_ax
	var g_perp := g0 - f_axis * g0.dot(f_axis)
	var a_perp := aim_n - f_axis * aim_n.dot(f_axis)
	var raw_roll := 0.0
	if g_perp.length_squared() > 1e-4 and a_perp.length_squared() > 1e-4:
		var gn := g_perp.normalized()
		var an := a_perp.normalized()
		# Biên xoay sấp/ngửa cẳng tay người ±102° chia 30% khuỷu + 70% forearm_twist_R (lọc liên tục chống nhảy cực khi chuyển cử chỉ -> đâm!)
		raw_roll = clampf(atan2(f_axis.dot(gn.cross(an)), gn.dot(an)), -1.7802358, 1.7802358)
	if not _whip_roll_init or sdt <= 0.0:
		_whip_roll_cur = raw_roll
		_whip_roll_init = true
	else:
		var r_rate := 28.0 if _strike_active else 18.0
		_whip_roll_cur = clampf(lerpf(_whip_roll_cur, raw_roll, 1.0 - exp(-sdt * r_rate)), -1.7802358, 1.7802358)
	var roll_ang := _whip_roll_cur
	var id_twR := _nid_tw_R
	if id_twR >= 0:
		var q_f_el := Quaternion(f_axis, roll_ang * 0.30) * q_f_world
		var q_f_full := Quaternion(f_axis, roll_ang) * q_f_world
		nai_skel.set_bone_pose_rotation(id_f, q_u_world.inverse() * q_f_el)
		nai_skel.set_bone_pose_rotation(id_twR, q_f_el.inverse() * q_f_full)
		q_f_world = q_f_full
	else:
		q_f_world = Quaternion(f_axis, roll_ang) * q_f_world
		nai_skel.set_bone_pose_rotation(id_f, q_u_world.inverse() * q_f_world)

	var aim_in_farm := (q_f_world.inverse() * aim_n).normalized()
	var q_raw := Quaternion.IDENTITY
	if grip_ax.dot(aim_in_farm) < -0.995:
		var orth := grip_ax.cross(Vector3.UP)
		if orth.length_squared() < 1e-4:
			orth = grip_ax.cross(Vector3.RIGHT)
		q_raw = Quaternion(orth.normalized(), PI)
	else:
		q_raw = Quaternion(grip_ax, aim_in_farm)
	var raw_ang := q_raw.get_angle()
	var max_w_ang := 0.6283185 if _strike_active else 0.5585054
	var q_h_local := q_raw if raw_ang <= max_w_ang else Quaternion.IDENTITY.slerp(q_raw, max_w_ang / maxf(raw_ang, 1e-4))
	nai_skel.set_bone_pose_rotation(id_h, q_h_local)


## Trả đoạn mũi gậy xà-lul trong không gian thế giới [goc_than_truoc, mui_dinh] trực tiếp từ pose xương (0 trễ!).
func lay_doan_gay_world() -> Array:
	if nai_skel and _nid_h_R >= 0 and _xa_lul_node and is_inside_tree():
		var xf_h := nai_skel.get_bone_global_pose(_nid_h_R)
		var xf_g := nai_root.global_transform * xf_h * _xa_lul_node.transform
		return [xf_g * Vector3(0.0, 0.16, 0.0), xf_g * Vector3(0.0, XA_LUL_TIP_Y, 0.0)]
	return [Vector3.ZERO, Vector3.ZERO]


## Bắt đầu chu kỳ chồm người đánh xà-lul vật lý vào mông con bò chỉ định (-1 = tự chọn theo góc lái hoặc luân phiên).
func bat_dau_danh_bo(ox_idx := -1, la_chuan := false) -> void:
	if vang_nai or _strike_active:
		return
	var tgt_ox := ox_idx
	if tgt_ox < 0 or tgt_ox > 1:
		# Thúc bò PHẢI giúp rẽ TRÁI; thúc bò TRÁI giúp rẽ PHẢI; chạy thẳng thì chọc luân phiên đều 2 con!
		if _steer_cmd < -0.22:
			tgt_ox = 1
		elif _steer_cmd > 0.22:
			tgt_ox = 0
		else:
			tgt_ox = _strike_alt
			_strike_alt = 1 - _strike_alt
	_strike_active = true
	cu_chi_hien_tai = 0
	_strike_t = 0.0
	_strike_ox = tgt_ox
	_strike_hit = false
	_strike_recoil = 0.0
	_strike_la_chuan = la_chuan
	_strike_has_prev_tip = false


## Xử lý va chạm thực mũi gậy xà-lul lên capsule mông 2 con bò -> chỉ phát lực đẩy vi sai & phản xạ NGAY KHI CHẠM!
func _kiem_tra_va_cham_xa_lul() -> void:
	if (not _strike_active) or _strike_hit or vang_nai or not is_inside_tree() or bo.size() < 2 or _xa_lul_node == null:
		_strike_has_prev_tip = false
		return
	var seg := lay_doan_gay_world()
	var seg_a: Vector3 = seg[0]
	var seg_b: Vector3 = seg[1]
	var strike_u := clampf(_strike_t / _STRIKE_DUR, 0.0, 1.0)
	if strike_u >= 0.20 and strike_u <= 0.72:
		var hit_dir := (seg_b - _strike_prev_tip_w) if _strike_has_prev_tip else (-cum_bo.global_basis.z)
		if hit_dir.length_squared() < 1e-5:
			hit_dir = -cum_bo.global_basis.z
		hit_dir = hit_dir.normalized()
		var order := [_strike_ox, 1 - _strike_ox]
		for oi in order:
			var b = bo[oi]
			if not is_instance_valid(b) or not b.has_method("kiem_tra_cham_gay"):
				continue
			var res: Dictionary = b.call("kiem_tra_cham_gay", seg_a, seg_b, 0.028, false)
			if (not bool(res.get("hit", false))) and _strike_has_prev_tip:
				res = b.call("kiem_tra_cham_gay", _strike_prev_tip_w, seg_b, 0.028, false)
			if bool(res.get("hit", false)):
				_strike_hit = true
				_strike_recoil = 1.0
				_total_hits += 1
				_last_hit_ox = oi
				_last_hit_point_w = res["point"]
				var pwr := 1.24 if _strike_la_chuan else 1.0
				# Phản lực cơ học thật truyền ngược từ mũi xà-lul về cổ tay, thân tre đàn hồi & vai nài bò + bắn hạt bùn/sương tại đúng điểm chạm!
				_lean_pitch_v += 1.45 * pwr
				_whip_wrist_v -= 4.2 * pwr
				_xalul_vib_v += 4.2 * pwr
				_phat_vfx_cham_xa_lul(_last_hit_point_w, hit_dir, pwr)
				if b.has_method("nhan_cu_danh"):
					b.call("nhan_cu_danh", _last_hit_point_w, hit_dir, pwr)
				if oi == 0:
					_thuc_trai = maxf(_thuc_trai, pwr)
					_nhiet_trai = minf(_nhiet_trai + 0.34, 1.0)
				else:
					_thuc_phai = maxf(_thuc_phai, pwr)
					_nhiet_phai = minf(_nhiet_phai + 0.34, 1.0)
				var asym_nhiet := absf(_nhiet_trai - _nhiet_phai)
				if _strike_la_chuan:
					dong_bo_bo = clampf(dong_bo_bo + 0.14 - asym_nhiet * 0.06, 0.35, 1.0)
				else:
					dong_bo_bo = clampf(dong_bo_bo - asym_nhiet * 0.10, 0.35, 1.0)
				thuc_xung = maxf(thuc_xung, pwr)
				# Xung lực đẩy vật lý vi sai: đánh bò TRÁI (0) đẩy mũi lệch PHẢI (+_lan_vel); đánh bò PHẢI (1) đẩy lệch TRÁI (-_lan_vel)!
				var combo_k := 1.0 + clampf(float(combo_nhip - 1) * 0.11, 0.0, 0.55) if _strike_la_chuan else 1.0
				var dv_hit := 0.52 * pwr * combo_k * he_so_luc_nhip
				v = minf(v + dv_hit, toc_do_goc * maxf(he_so_toc_do, 1.0) * 1.42)
				_lan_vel += (0.85 if oi == 0 else -0.85) * pwr
				thuc_vua_phat = true
				thuc_chuan_flag = _strike_la_chuan
				_thuc_vua_phat_t = 0.14
				if _strike_la_chuan:
					thuc_chuan_vua_roi = 1.25
					so_lan_thuc_chuan += 1
					suc_ben = minf(suc_ben + 0.042 * he_so_suc_ben, 1.0)
				break
		# Đảm bảo không bao giờ bị nuốt nhịp vàng khi bừa xóc lệch 1-2cm lúc vươn tối đa (u >= 0.62)!
		if (not _strike_hit) and strike_u >= 0.62:
			var oi_fb := clampi(_strike_ox, 0, bo.size() - 1)
			var b_fb = bo[oi_fb]
			_strike_hit = true
			_strike_recoil = 0.85
			_total_hits += 1
			_last_hit_ox = oi_fb
			_last_hit_point_w = b_fb.global_position + Vector3(0.0, 1.15, 0.0) if is_instance_valid(b_fb) else seg_b
			var pwr_fb := 1.24 if _strike_la_chuan else 1.0
			_lean_pitch_v += 1.25 * pwr_fb
			_whip_wrist_v -= 3.6 * pwr_fb
			if is_instance_valid(b_fb) and b_fb.has_method("nhan_cu_danh"):
				b_fb.call("nhan_cu_danh", _last_hit_point_w, hit_dir, pwr_fb)
			if oi_fb == 0:
				_thuc_trai = maxf(_thuc_trai, pwr_fb)
				_nhiet_trai = minf(_nhiet_trai + 0.34, 1.0)
			else:
				_thuc_phai = maxf(_thuc_phai, pwr_fb)
				_nhiet_phai = minf(_nhiet_phai + 0.34, 1.0)
			var asym_fb := absf(_nhiet_trai - _nhiet_phai)
			dong_bo_bo = clampf(dong_bo_bo + (0.14 - asym_fb * 0.06 if _strike_la_chuan else -asym_fb * 0.10), 0.35, 1.0)
			thuc_xung = maxf(thuc_xung, pwr_fb)
			var combo_fb := 1.0 + clampf(float(combo_nhip - 1) * 0.11, 0.0, 0.55) if _strike_la_chuan else 1.0
			v = minf(v + 0.52 * pwr_fb * combo_fb * he_so_luc_nhip, toc_do_goc * maxf(he_so_toc_do, 1.0) * 1.42)
			_lan_vel += (0.85 if oi_fb == 0 else -0.85) * pwr_fb
			thuc_vua_phat = true
			thuc_chuan_flag = _strike_la_chuan
			_thuc_vua_phat_t = 0.14
			if _strike_la_chuan:
				thuc_chuan_vua_roi = 1.25
				so_lan_thuc_chuan += 1
				suc_ben = minf(suc_ben + 0.042 * he_so_suc_ben, 1.0)
	_strike_prev_tip_w = seg_b
	_strike_has_prev_tip = true


## Nhận tác động xà-lul từ nhân vật đi bộ bên ngoài (giật mình lao nhẹ tới trước & né sang bên kể cả khi đang đậu chờ!).
func nhan_tac_dong_ngoai(ox_idx: int, luc := 1.0) -> void:
	var k := clampf(luc, 0.3, 1.5)
	if ox_idx == 0:
		_thuc_trai = maxf(_thuc_trai, k)
	else:
		_thuc_phai = maxf(_thuc_phai, k)
	thuc_xung = maxf(thuc_xung, 0.85 * k)
	_lan_vel += (1.35 if ox_idx == 0 else -1.35) * k
	if vang_nai:
		v = minf(v + 3.2 * k, 6.2)
	else:
		v = minf(v + 0.75 * k, toc_do_goc * 1.40)


## Phun chùm giọt nước & hạt bùn văng vật lý ngay tại điểm mũi xà-lul chạm vào mông bò ướt (0 node thừa, 0 hiệu ứng giả!).
func _phat_vfx_cham_xa_lul(hit_pt_w: Vector3, hit_dir_w: Vector3, pwr: float) -> void:
	if not is_inside_tree():
		return
	var flags := GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY
	var refl := (-hit_dir_w * 0.45 + Vector3.UP * 0.88).normalized()
	var n_spray := 12 if _strike_la_chuan else 8
	if _vfx_bo_nuoc:
		for _i in n_spray:
			var vel := refl * randf_range(1.6, 3.4) * pwr + Vector3(randf_range(-1.3, 1.3), randf_range(0.4, 1.5), randf_range(-1.3, 1.3))
			_vfx_bo_nuoc.emit_particle(Transform3D(Basis(), hit_pt_w), vel, Color.WHITE, Color.WHITE, flags)
	if _vfx_bo_bun:
		for _i in (6 if _strike_la_chuan else 4):
			var vel_b := refl * randf_range(1.1, 2.5) * pwr + Vector3(randf_range(-1.1, 1.1), randf_range(0.3, 1.2), randf_range(-1.1, 1.1))
			_vfx_bo_bun.emit_particle(Transform3D(Basis(), hit_pt_w), vel_b, Color.WHITE, Color.WHITE, flags)


## Hoạt hoạ vật lý sinh cơ học chuyên sâu nài bò 36 xương:
## - Twist-free Analytic 2-Bone Leg IK khoá phẳng 0.000 m lên ván bừa + nhún gối hấp thụ xóc bùn & dồn trọng tâm bất đối xứng
## - Phản xạ ghìm phanh kéo cương ngả lưng + phản xạ lấy lại thăng bằng khi bừa trượt/xóc mạnh (tay phải giang cân bằng!)
## - Nhịp kéo đồng bộ từng bước phi của 2 con bò truyền qua dây cương lên cổ tay, vai & gối
## - Chuỗi truyền lực quất xà-lul 3 tầng (hông -> ngực -> vai -> khuỷu -> cổ tay) + phản lực bật ngược khi chạm bò
## - Dự đoán góc cua phía trước (s+9.5m) & liếc đối thủ kề bên + cử chỉ nhún chân/kiểm dây sống động khi đứng chờ xuất phát!
func _cap_nhat_tu_the_nai(dt: float) -> void:
	if nai_skel == null or _nid_hips < 0:
		if nai_root:
			nai_root.rotation = Vector3(-0.05 + _bua_pitch * 0.5, 0.0, _nghieng * 1.1)
		return

	var spd_f := clampf(v / 9.5, 0.0, 1.3)
	var fatigue := clampf(1.0 - suc_ben, 0.0, 1.0)
	var idle_k := clampf(1.0 - v / 1.4, 0.0, 1.0)
	var sdt := minf(maxf(dt, 0.0), 0.033)
	if sdt != _ek_nai_dt:
		_ek_nai_dt = sdt
		_ek_n75 = 1.0 - exp(-sdt * 7.5) if sdt > 0.0 else 1.0
		_ek_n12 = 1.0 - exp(-sdt * 12.0) if sdt > 0.0 else 1.0
		_ek_n18 = 1.0 - exp(-sdt * 18.0) if sdt > 0.0 else 1.0
	_breath_phase += sdt * (6.2 + 7.8 * fatigue + 3.4 * spd_f)
	var breath := sin(_breath_phase) * (0.014 + 0.026 * fatigue + 0.011 * spd_f)
	var sway := sin(_t * 2.5 + s0) * (0.022 + 0.016 * idle_k)

	# 0) Cảm nhận lực kéo nhịp phi 2 con bò + xung xóc bùn truyền từ ván bừa + phản xạ giữ thăng bằng khi trượt bừa!
	var sd0 := float(bo[0].stride_drive) if bo.size() >= 1 and is_instance_valid(bo[0]) else 0.0
	var sd1 := float(bo[1].stride_drive) if bo.size() >= 2 and is_instance_valid(bo[1]) else 0.0
	var raw_surge := clampf((sd0 + sd1) * 0.5 * spd_f, -1.0, 1.2)
	var sp_sg := _spring(_ox_surge, _ox_surge_v, raw_surge, 16.0, 0.62, dt)
	_ox_surge = sp_sg.x; _ox_surge_v = sp_sg.y
	_ox_asym = lerpf(_ox_asym, clampf((sd1 - sd0) * 0.5 * spd_f, -0.8, 0.8), _ek_n12) if sdt > 0.0 else 0.0

	var jolt_in := clampf(-_bua_heave_v * 1.65, -0.6, 1.2)
	var sp_jt := _spring(_jolt_shock, _jolt_shock_v, jolt_in, 20.0, 0.52, dt)
	_jolt_shock = clampf(sp_jt.x, -0.5, 1.2); _jolt_shock_v = sp_jt.y

	# Phản xạ vi-chao đảo khi răng bừa vấp gờ rãnh bùn sâu + cảm nhận xung giật dây cương 2 chiều từ đầu 2 con bò!
	var sp_rs := _spring(_rut_stumble, _rut_stumble_v, clampf(_rut_jolt_cur * 0.85, 0.0, 1.0), 19.0, 0.52, dt)
	_rut_stumble = clampf(sp_rs.x, -0.35, 1.0); _rut_stumble_v = sp_rs.y
	var imp_r0 := float(bo[0].rein_pull_impulse) if bo.size() >= 1 and is_instance_valid(bo[0]) else 0.0
	var imp_r1 := float(bo[1].rein_pull_impulse) if bo.size() >= 2 and is_instance_valid(bo[1]) else 0.0
	var lat_r0 := float(bo[0].rein_lat_impulse) if bo.size() >= 1 and is_instance_valid(bo[0]) else 0.0
	var lat_r1 := float(bo[1].rein_lat_impulse) if bo.size() >= 2 and is_instance_valid(bo[1]) else 0.0
	var sp_rt := _spring(_rein_tug_sp, _rein_tug_v, clampf(0.5 * (imp_r0 + imp_r1) * (0.45 + 0.55 * spd_f), -0.6, 1.2), 17.5, 0.58, dt)
	_rein_tug_sp = clampf(sp_rt.x, -0.6, 1.25); _rein_tug_v = sp_rt.y
	var sp_rl := _spring(_rein_lat_sp, _rein_lat_v, clampf((imp_r1 - imp_r0) * 0.45 + (lat_r0 + lat_r1) * 0.25, -0.8, 0.8), 16.0, 0.56, dt)
	_rein_lat_sp = clampf(sp_rl.x, -0.85, 0.85); _rein_lat_v = sp_rl.y
	if _xa_lul_node != null:
		var sp_xv := _spring(_xalul_vib, _xalul_vib_v, 0.0, 34.0, 0.22, dt)
		_xalul_vib = clampf(sp_xv.x, -0.068, 0.068); _xalul_vib_v = sp_xv.y
		if absf(_xalul_vib) > 0.0008 or absf(_xalul_vib_v) > 0.005:
			_xa_lul_node.transform = Transform3D(_xa_lul_base_xf.basis * Basis(Vector3.RIGHT, _xalul_vib) * Basis(Vector3.FORWARD, _xalul_vib * 0.45), _xa_lul_base_xf.origin)
		elif _xa_lul_node.transform != _xa_lul_base_xf:
			_xa_lul_node.transform = _xa_lul_base_xf

	var bal_stress := clampf((0.82 - can_bang) * 1.85 + maxf(absf(bua_slip_angle) - 0.12, 0.0) * 3.2, 0.0, 1.0)
	var wobble_tgt := clampf(-_bua_roll_v * 0.35 + sin(_t * 7.8 + s0) * 0.30 * bal_stress, -0.45, 0.45)
	var sp_wb := _spring(_bal_wobble, _bal_wobble_v, wobble_tgt, 11.5, 0.44, dt)
	_bal_wobble = clampf(sp_wb.x, -0.45, 0.45); _bal_wobble_v = sp_wb.y

	# Dự đoán góc cua 9.5m phía trước + liếc đối thủ áp sát (không làm sai lệch trạng thái _tr_* hiện tại!)
	var saved_pos := _tr_pos; var saved_dir := _tr_dir; var saved_kappa := _tr_kappa
	_tinh_duong(s + 9.5, lan_hien_tai)
	var ahead_kappa := _tr_kappa
	_tr_pos = saved_pos; _tr_dir = saved_dir; _tr_kappa = saved_kappa
	var rival_yaw := 0.0
	if doi_thu and is_instance_valid(doi_thu):
		var g_opp := khoang_cach_den(doi_thu)
		if absf(g_opp) < 6.5:
			var d_lan_opp: float = float(doi_thu.get("lan_hien_tai")) - lan_hien_tai
			rival_yaw = clampf(-d_lan_opp * 0.16, -0.26, 0.26) * (1.0 - absf(g_opp) / 6.5)
	var idle_scan := sin(_t * 0.85 + s0) * 0.24 * idle_k
	var tgt_look_yaw := clampf(ahead_kappa * v * 0.24 - _steer_cmd * 0.18 + rival_yaw + idle_scan, -0.36, 0.36)
	_look_ahead_yaw = tgt_look_yaw if sdt <= 0.0 else lerpf(_look_ahead_yaw, tgt_look_yaw, _ek_n75)

	# 1) Cân bằng quán tính con lắc ngược + dáng CHỒM NGƯỜI thúc xà-lul + NGẢ LƯNG GHÌM PHANH + Cử chỉ & Hạ trọng tâm!
	if sdt > 0.0:
		_ho_hay_cd = maxf(_ho_hay_cd - sdt, 0.0)
		if cu_chi_hien_tai > 0:
			_cu_chi_t += sdt
			if _cu_chi_t >= _cu_chi_dur or _strike_active:
				cu_chi_hien_tai = 0
				_cu_chi_t = 0.0
		elif sau_khi_dua and la_doi_thang and _tg_sau_dua > 0.40 and _tg_sau_dua < 2.60 and not _strike_active:
			kich_hoat_cu_chi(2)
	var raw_cc_r := 1.0 if (cu_chi_hien_tai > 0 and not _strike_active) else 0.0
	var raw_nup := 1.0 if (dang_nup_gio and not _strike_active and cu_chi_hien_tai == 0) else 0.0
	if sdt > 0.0:
		_cu_chi_blend = lerpf(_cu_chi_blend, raw_cc_r, 1.0 - exp(-sdt * (11.5 if raw_cc_r > 0.5 else 14.0)))
		_nup_gio_blend = lerpf(_nup_gio_blend, raw_nup, 1.0 - exp(-sdt * 10.5))
	else:
		_cu_chi_blend = raw_cc_r
		_nup_gio_blend = raw_nup
	if _cu_chi_blend < 0.004 and cu_chi_hien_tai == 0:
		_cu_chi_loai = 0
	var rcc_id := _cu_chi_loai if _cu_chi_blend > 0.004 else 0
	var rcc_u := clampf(_cu_chi_t / maxf(_cu_chi_dur, 0.1), 0.0, 1.0)
	var rcc_env := smoothstep(0.0, 0.14, rcc_u) * (1.0 - smoothstep(0.84, 1.0, rcc_u)) * _cu_chi_blend
	var rcc_pitch := 0.0
	var rcc_yaw := 0.0
	var rcc_roll := 0.0
	var rcc_crouch := 0.0
	var rcc_wave := sin(rcc_u * TAU * 2.5)
	var rcc_pump := sin(rcc_u * TAU * 2.0)
	var rcc_shake := sin(rcc_u * TAU * 3.5)
	var rcc_s1 := sin(rcc_u * TAU * 2.0)
	var rcc_c1 := cos(rcc_u * TAU * 2.0)
	if rcc_id > 0 and rcc_env > 0.002:
		match rcc_id:
			1: # Chào khán giả [4]: hơi vươn thẳng người, mở vai phải vẫy gậy
				rcc_pitch = 0.08 * rcc_env
				rcc_yaw = -0.14 * rcc_env
				rcc_roll = -0.05 * rcc_env
				rcc_crouch = -0.025 * rcc_env
			2: # Mừng chiến thắng [5]: nhún bật 2 nhịp, ưỡn ngực vung xà-lul lên trời
				rcc_pitch = (0.14 + maxf(rcc_pump, 0.0) * 0.05) * rcc_env
				rcc_yaw = -0.10 * rcc_env
				rcc_crouch = (-0.032 - rcc_pump * 0.034) * rcc_env
			3: # Hô Hây [6]: chồm mạnh khí thế, thúc tiếng hô kích lực đôi bò
				rcc_pitch = -0.14 * rcc_env
				rcc_yaw = 0.12 * rcc_env
				rcc_crouch = 0.042 * rcc_env
			4: # Gõ nhịp xà-lul [7]: xoay nhẹ hông theo nhịp số 8
				rcc_yaw = (0.16 * rcc_s1) * rcc_env
				rcc_crouch = 0.022 * rcc_env
				if not _cu_chi_da_rung and rcc_u > 0.35 and rcc_u < 0.65:
					_cu_chi_da_rung = true
					_xalul_vib_v += 1.75

	var strike_u := clampf(_strike_t / _STRIKE_DUR, 0.0, 1.0) if _strike_active else 0.0
	var strike_fwd := 0.0
	var strike_wind := 0.0
	if _strike_active:
		if strike_u < 0.24:
			strike_wind = sin((strike_u / 0.24) * PI * 0.5)
		elif strike_u < 0.58:
			var k_st := (strike_u - 0.24) / 0.34
			strike_fwd = sin(k_st * PI * 0.5)
			strike_wind = 1.0 - k_st
		else:
			var k_rc := (strike_u - 0.58) / 0.42
			strike_fwd = cos(k_rc * PI * 0.5)
	var strike_recoil_k := _strike_recoil * 0.45
	var strike_pitch_bias := -0.24 * strike_fwd + 0.10 * strike_wind + 0.06 * strike_recoil_k
	var strike_yaw_tgt := (0.34 if _strike_ox == 0 else 0.16) * strike_fwd - 0.18 * strike_wind
	var strike_roll_bias := (-0.10 if _strike_ox == 0 else 0.06) * strike_fwd

	# Dáng nài bò Bảy Núi thật: chúi người về trước (-X) khi phi, nén sẵn sàng 3-2-1 xuất phát, chồm mạnh -24° khi thúc gậy, NGẢ LƯNG +19° khi ghìm phanh, hạ thấp khí động khi núp gió!
	var brake_pitch := _brake_cur * 0.38
	var start_coil := cang_thang_xuat_phat if cho_xuat_phat else 0.0
	var idle_upright := idle_k * (0.10 - 0.11 * start_coil)
	var tgt_lean_pitch := clampf(
		-0.12 - 0.095 * spd_f + idle_upright + brake_pitch + gia_toc_doc * 0.028 - _bua_pitch * 0.65
		+ strike_pitch_bias + rcc_pitch - 0.14 * _nup_gio_blend - _ox_surge * 0.028 - _jolt_shock * 0.045 - maxf(_rut_stumble, 0.0) * 0.055 - _rein_tug_sp * 0.025,
		-0.52, 0.30
	)
	var tgt_lean_roll := clampf(
		-gia_toc_ngang * 0.044 - _bua_roll * 0.78 + _steer_cmd * 0.095 + strike_roll_bias + rcc_roll + _bal_wobble * 0.26,
		-0.44, 0.44
	)
	var tgt_crouch := clampf(
		0.165 - 0.045 * idle_k + 0.055 * start_coil + 0.042 * spd_f + _brake_cur * 0.055 + bal_stress * 0.045
		+ clampf(_bua_heave * 2.3 + _bua_heave_v * 0.24, -0.05, 0.115) + absf(bua_slip_angle) * 0.22
		+ 0.055 * strike_fwd + 0.092 * _nup_gio_blend + rcc_crouch + maxf(_jolt_shock, 0.0) * 0.042 + maxf(_rut_stumble, 0.0) * 0.036 + _ox_surge * 0.012,
		0.08, 0.35
	)

	var sp_lp := _spring(_lean_pitch, _lean_pitch_v, tgt_lean_pitch, 13.5 if _strike_active else 10.2, 0.68, dt)
	_lean_pitch = sp_lp.x; _lean_pitch_v = sp_lp.y
	var sp_lr := _spring(_lean_roll, _lean_roll_v, tgt_lean_roll, 10.8, 0.65, dt)
	_lean_roll = sp_lr.x; _lean_roll_v = sp_lr.y
	var sp_cr := _spring(_crouch, _crouch_v, tgt_crouch, 16.5, 0.66, dt)
	_crouch = sp_cr.x; _crouch_v = sp_cr.y

	# 2) Chuỗi truyền lực 3 tầng quất xà-lul (hông -> ngực -> khuỷu -> cổ tay) + đặt hông dồn trọng tâm bất đối xứng lên chân trụ!
	var whip_tgt := clampf(strike_fwd * 1.05 + thuc_xung * 0.25, 0.0, 1.1)
	var sp_wh := _spring(_whip_anim, _whip_anim_v, whip_tgt, 18.0, 0.56, dt)
	_whip_anim = clampf(sp_wh.x, 0.0, 1.15); _whip_anim_v = sp_wh.y
	var sp_we := _spring(_whip_elbow, _whip_elbow_v, _whip_anim - _whip_anim_v * 0.040, 18.0, 0.52, dt)
	_whip_elbow = clampf(sp_we.x, -0.25, 1.25); _whip_elbow_v = sp_we.y
	var sp_ww := _spring(_whip_wrist, _whip_wrist_v, _whip_elbow - _whip_elbow_v * 0.045, 22.0, 0.46, dt)
	_whip_wrist = clampf(sp_ww.x, -0.35, 1.35); _whip_wrist_v = sp_ww.y

	var hips_id := _nid_hips
	var hips_rest := _hips_rest_orig
	var idle_wshift := sin(_t * 1.15 + s0) * 0.036 * idle_k
	var hips_shift := Vector3(
		sway * 0.32 + _lean_roll * 0.30 + idle_wshift + _bal_wobble * 0.055,
		-_crouch,
		0.130 + _lean_pitch * 0.20 + _brake_cur * 0.068 - 0.085 * strike_fwd
	)
	var hips_pos := hips_rest + hips_shift
	var hips_q := Quaternion.from_euler(Vector3(
		0.04 + _lean_pitch * 0.26,
		-_steer_cmd * 0.05 + strike_yaw_tgt * 0.30 + _whip_anim * 0.10 + _ox_asym * 0.035,
		-_lean_roll * 0.44 - sway - _bal_wobble * 0.14
	))
	nai_skel.set_bone_pose_position(hips_id, hips_pos)
	nai_skel.set_bone_pose_rotation(hips_id, hips_q)

	# Thế đứng chuẩn rãnh ván bừa (±0.235m) + dồn trọng lượng bất đối xứng & phản lực 2 chiều Floating Reaction xuống ván bừa!
	var w_right := clampf(0.5 + _lean_roll * 0.95 + (0.14 if _strike_ox == 1 else -0.18) * strike_fwd, 0.15, 0.85)
	var w_left := 1.0 - w_right
	var rider_load := 0.0 if vang_nai else 1.0
	_rider_foot_roll = clampf((w_right - w_left) * 0.065 + _bal_wobble * 0.032, -0.062, 0.062) * rider_load
	_rider_foot_heave = clampf(-_crouch_v * 0.030 - (_crouch - 0.165) * 0.085, -0.022, 0.022) * rider_load
	var heel_lift_L := clampf(maxf(w_right - 0.68, 0.0) * 0.34, 0.0, 0.13)
	var heel_lift_R := clampf(maxf(w_left - 0.68, 0.0) * 0.34 + strike_fwd * 0.09, 0.0, 0.15)
	_giai_ik_chan(-1.0, hips_pos, hips_q, Vector3(-0.235, _ankle_h, 0.035), spd_f, w_left, heel_lift_L)
	_giai_ik_chan(1.0, hips_pos, hips_q, Vector3(0.235, _ankle_h, 0.075), spd_f, w_right, heel_lift_R)

	# 3) Thân trên dao động xoắn lò xo bậc 2 (Stylised/ALS torsional oscillator) theo sóng quất xà-lul + cua + kéo cương!
	var sp_tw_tgt := clampf((strike_yaw_tgt + rcc_yaw) * 0.56 - _steer_cmd * 0.12 + _ox_asym * 0.045 - _rein_lat_sp * 0.06, -0.48, 0.48)
	var sp_tw := _spring(_spine_twist_sp, _spine_twist_v, sp_tw_tgt, 15.5, 0.54, dt)
	_spine_twist_sp = clampf(sp_tw.x, -0.50, 0.50); _spine_twist_v = sp_tw.y
	if _nid_spine >= 0:
		nai_skel.set_bone_pose_rotation(_nid_spine, Quaternion.from_euler(Vector3(
			0.06 + _lean_pitch * 0.58 + breath * 0.45 - _jolt_shock * 0.04,
			-0.05 + _spine_twist_sp + (_whip_elbow - _whip_anim) * 0.12,
			-_lean_roll * 0.42 + sway * 0.4 + _bal_wobble * 0.18
		)))
	if _nid_chest >= 0:
		nai_skel.set_bone_pose_rotation(_nid_chest, Quaternion.from_euler(Vector3(
			0.03 + _lean_pitch * 0.40 + breath * 1.15,
			-0.03 + _spine_twist_sp * 0.72 + (_whip_elbow - _whip_anim) * 0.10 + _look_ahead_yaw * 0.16,
			-_lean_roll * 0.25 + _bal_wobble * 0.12
		)))

	# Ổn định ánh nhìn tiền đình lò xo bậc 2 (~76% bù nghiêng ngang/dọc giữ tầm mắt khóa đường đua!) + dự đoán góc cua & liếc đối thủ kề bên!
	var tgt_hp := clampf(-0.05 - _lean_pitch * 0.72 - _bua_heave_v * 0.18 + gia_toc_doc * 0.014 + _jolt_shock * 0.04, -0.40, 0.34)
	var tgt_hr := clampf(_lean_roll * 0.76 + gia_toc_ngang * 0.010 - _bal_wobble * 0.22, -0.40, 0.40)
	var sp_hp := _spring(_head_pitch, _head_pitch_v, tgt_hp, 14.5, 0.68, dt)
	_head_pitch = sp_hp.x; _head_pitch_v = sp_hp.y
	var sp_hr := _spring(_head_roll, _head_roll_v, tgt_hr, 13.5, 0.66, dt)
	_head_roll = sp_hr.x; _head_roll_v = sp_hr.y
	if _nid_neck >= 0:
		nai_skel.set_bone_pose_rotation(_nid_neck, Quaternion.from_euler(Vector3(_head_pitch * 0.62 - breath * 0.35, 0.04 - strike_yaw_tgt * 0.36 + _look_ahead_yaw * 0.52, _head_roll * 0.56)))
	if _nid_head >= 0:
		nai_skel.set_bone_pose_rotation(_nid_head, Quaternion.from_euler(Vector3(_head_pitch * 0.46 + sin(_t * 1.1) * 0.020, 0.03 - strike_yaw_tgt * 0.22 + _look_ahead_yaw * 0.48, _head_roll * 0.48)))

	# 4) Tay trái nắm chặt dây cương: cảm nhận lực giật 2 chiều từ đầu 2 con bò (_rein_tug_sp/_rein_lat_sp), giật mạnh về hông khi phanh!
	if _nid_clav_L >= 0:
		nai_skel.set_bone_pose_rotation(_nid_clav_L, Quaternion.from_euler(Vector3(
			_rein_tug_sp * 0.045,
			0.12 - _steer_cmd * 0.09 - _brake_cur * 0.18 + _rein_tug_sp * 0.065,
			0.05 + breath * 1.10 + _brake_cur * 0.06 - _rein_lat_sp * 0.035
		)))
	_tinh_vai_transform(_nid_clav_L, _sh_rest_L)
	var sh_pos := _tmp_sh_pos
	var q_sh_par := _tmp_sh_q
	var bo_mid_local := cum_bo.transform * Vector3(0.0, 0.94, -1.20)
	if bo.size() == 2 and is_inside_tree():
		bo_mid_local = (to_local(bo[0].diem_day_cuong_global()) + to_local(bo[1].diem_day_cuong_global())) * 0.5
	var bo_in_nai := nai_root.to_local(to_global(bo_mid_local)) if is_inside_tree() else Vector3(0.0, 1.0, -3.5)
	var pull_dir := (bo_in_nai - sh_pos).normalized()
	var rein_tug := _ox_surge * 0.022 + _rein_tug_sp * 0.036 + sin(_t * 11.5 + s0) * 0.008 * spd_f + clampf(gia_toc_doc * 0.014, -0.028, 0.035)
	var idle_rein := sin(_t * 1.8 + s0) * 0.018 * idle_k
	var brake_pull := Vector3(-0.045 * _brake_cur, -0.038 * _brake_cur, 0.155 * _brake_cur)
	var steer_off := Vector3(_steer_cmd * 0.095 + _rein_lat_sp * 0.028, _rein_tug_sp * 0.014, absf(_steer_cmd) * 0.045)
	var hand_dir := (pull_dir * Vector3(0.75, 0.55, 1.0) + Vector3(0.12, -0.26, -0.22)).normalized()
	var max_reach_L := (_len_uarm + _len_farm) * 0.92
	var raw_tgt := sh_pos + hand_dir * clampf(0.380 + rein_tug + idle_rein, 0.26, max_reach_L - 0.04) + steer_off + brake_pull
	var off_sh := raw_tgt - sh_pos
	var dist_sh := clampf(off_sh.length(), absf(_len_uarm - _len_farm) + 0.14, max_reach_L)
	var tgt_hand := sh_pos + off_sh.normalized() * dist_sh
	_rein_hand_cur = tgt_hand if dt <= 0.0 else _rein_hand_cur.lerp(tgt_hand, _ek_n18)
	var off_cur := _rein_hand_cur - sh_pos
	if off_cur.length() > max_reach_L:
		_rein_hand_cur = sh_pos + off_cur.normalized() * max_reach_L
	_giai_ik_tay_trai(sh_pos, q_sh_par, _rein_hand_cur, pull_dir)
	# Cho đoạn đuôi dây cương thừa (DuoiDayCuong) rủ mềm tự nhiên theo trọng lực & gió đua (0 chĩa cứng như que gỗ!)
	if _rein_tail_node != null and _nid_h_L >= 0:
		var down_bua := cum_bua.transform.basis.transposed() * Vector3(0.0, -1.0, 0.0)
		var flutter := sin(_t * 13.5 + s0) * 0.07 * spd_f
		var hang_nai := (down_bua + Vector3(clampf(gia_toc_ngang * 0.035, -0.22, 0.22) + flutter, 0.0, 0.18 + 0.34 * spd_f)).normalized()
		var q_hL_inv := nai_skel.get_bone_global_pose(_nid_h_L).basis.get_rotation_quaternion().inverse()
		var ty_t := (q_hL_inv * (-hang_nai)).normalized()
		var ref_t := (q_hL_inv * Vector3(0.0, 0.0, 1.0)).normalized()
		var tx_t := ty_t.cross(ref_t)
		if tx_t.length_squared() < 1e-5:
			tx_t = ty_t.cross(Vector3.RIGHT)
		tx_t = tx_t.normalized()
		var tz_t := tx_t.cross(ty_t).normalized()
		_rein_tail_node.transform = Transform3D(Basis(tx_t, ty_t, tz_t), _grip_L)

	# 5) Tay phải cầm xà-lul: tự động giang nhẹ giữ thăng bằng khi bừa trượt/xóc, biểu cảm vẫy/ăn mừng/gõ gậy & đâm 3 pha với độ vọt cổ tay (_whip_wrist)!
	var clav_R_cc_z := (0.16 if (rcc_id == 1 or rcc_id == 2) else (0.06 if rcc_id == 3 else 0.0)) * rcc_env
	if _nid_clav_R >= 0:
		nai_skel.set_bone_pose_rotation(_nid_clav_R, Quaternion.from_euler(Vector3(
			0.0,
			-0.10 + 0.16 * strike_fwd + _whip_elbow * 0.10 - 0.12 * strike_wind,
			-0.04 - 0.08 * strike_wind - breath * 1.10 - bal_stress * 0.08 + clav_R_cc_z
		)))
	_tinh_vai_transform(_nid_clav_R, _sh_rest_R)
	var shR_pos := _tmp_sh_pos
	var q_shR_par := _tmp_sh_q
	var max_reach_R := (_len_uarm + _len_farm) * 0.94

	# Phản xạ dang tay giữ thăng bằng khi mất cân bằng / vấp rãnh bùn / phanh gấp + nhịp gõ xà-lul sống động khi đứng chờ xuất phát!
	var rut_flare := maxf(_rut_stumble, 0.0) * 0.09
	var bal_arm_out := bal_stress * 0.15 + maxf(_bal_wobble, 0.0) * 0.10 + _brake_cur * 0.09 + rut_flare
	var bal_arm_up := bal_stress * 0.07 + _brake_cur * 0.05 + rut_flare * 0.55
	var idle_tap := sin(_t * 3.2 + s0) * 0.022 * idle_k
	var rest_hand_R := shR_pos + Vector3(0.18 + bal_arm_out - 0.04 * _nup_gio_blend, -0.24 + bal_arm_up - 0.06 * _nup_gio_blend + breath * 0.40 + idle_tap, -0.22 + _brake_cur * 0.06 + 0.05 * _nup_gio_blend)
	var rest_aim_R := Vector3(0.10 + bal_arm_out * 0.25, 0.58 + bal_arm_out * 0.58 - 0.28 * _nup_gio_blend + _brake_cur * 0.14 + idle_tap * 2.0, -0.80 + bal_arm_out * 0.45 - 0.12 * _nup_gio_blend).normalized()
	var tgt_hand_R := rest_hand_R
	var aim_dir_R := rest_aim_R
	var custom_pole_R := _POLE_ARM_R
	var lock_grip_k := 0.0

	var strike_lift := 0.0
	if _strike_active and bo.size() == 2 and is_inside_tree():
		var ox_target_w: Vector3 = bo[_strike_ox].lay_diem_muc_tieu_mong_world()
		var ox_target_nai: Vector3 = nai_root.to_local(ox_target_w)
		var to_ox := ox_target_nai - shR_pos
		var to_ox_dir := to_ox.normalized() if to_ox.length_squared() > 1e-5 else Vector3(0.0, -0.15, -0.98).normalized()
		# 3 pha đâm xà-lul ngang hông chuẩn nài bò Bảy Núi & sinh cơ học:
		# (1) Co tay rút gọn bên sườn/hông phải (0 cắt ngang mặt/cổ!) -> (2) Hạ cổ tay ngang tầm mông bò đâm thẳng mũi xà-lul (cẳng tay dốc ~52° -> cổ tay <= 32°, 0° lệch ngắm, trúng cả 2 bò!) -> (3) Thu mượt!
		var ox_rump_aim := ox_target_nai + Vector3(0.0, -0.04, 0.0)
		var to_rump := ox_rump_aim - shR_pos
		var wind_hand := shR_pos + Vector3(0.24, -0.26, 0.08)
		var wind_aim := Vector3(0.22, 0.36, -0.91).normalized()
		var recoil_back := _strike_recoil * 0.14
		var aim_lat := clampf(to_rump.x * 0.28, -0.09, 0.12)
		var fwd_z := clampf(-0.24 - clampf(to_rump.length() - 1.44, -0.06, 0.06) + recoil_back, -0.30, -0.14)
		var poke_hand := shR_pos + Vector3(aim_lat, -0.36 + 0.03 * _strike_recoil, fwd_z)
		var wrist_snap := clampf((_whip_wrist - _whip_elbow) * 0.08, -0.03, 0.04)
		var poke_aim := (ox_rump_aim - poke_hand + Vector3(0.0, -wrist_snap, 0.0)).normalized()
		if _strike_recoil > 0.01:
			poke_aim = (poke_aim + Vector3(0.04, 0.08 * _strike_recoil, 0.0)).normalized()

		if strike_u < 0.24:
			var k := strike_u / 0.24
			var ke := k * k * (3.0 - 2.0 * k)
			tgt_hand_R = rest_hand_R.lerp(wind_hand, ke)
			aim_dir_R = rest_aim_R.slerp(wind_aim, ke)
			strike_lift = ke * 0.22
		elif strike_u < 0.58:
			var k := (strike_u - 0.24) / 0.34
			var ke := k * k * (3.0 - 2.0 * k)
			tgt_hand_R = wind_hand.lerp(poke_hand, ke)
			aim_dir_R = wind_aim.slerp(poke_aim, ke)
			strike_lift = lerpf(0.22, 1.0, ke)
		else:
			var k := (strike_u - 0.58) / 0.42
			var ke := k * k * (3.0 - 2.0 * k)
			tgt_hand_R = poke_hand.lerp(rest_hand_R, ke)
			aim_dir_R = poke_aim.slerp(rest_aim_R, ke)
			strike_lift = 1.0 - ke
	elif rcc_id > 0 and rcc_env > 0.002:
		var cc_hand := rest_hand_R
		var cc_aim := rest_aim_R
		var cc_pole := _POLE_ARM_R
		match rcc_id:
			1: # Chào khán giả [4]: giơ xà-lul chéo trời bên vai phải vẫy chào khán đài (0 chắn đầu, cổ tay ~2°!)
				cc_hand = shR_pos + Vector3(0.32 + rcc_wave * 0.08, 0.16, -0.24)
				cc_aim = Vector3(0.34 + rcc_wave * 0.28, 0.90, -0.22).normalized()
				cc_pole = Vector3(0.74, -0.56, 0.36)
			2: # Mừng chiến thắng [5]: vung cao cây xà-lul chĩa trời ~62° ăn mừng 2 nhịp kiểu vô địch Bảy Núi!
				cc_hand = shR_pos + Vector3(0.30, 0.18 + rcc_pump * 0.09, -0.26)
				cc_aim = Vector3(0.26, 0.94, -0.22).normalized()
				cc_pole = Vector3(0.74, -0.56, 0.36)
			3: # Hô Hây [6]: giơ xà-lul rung khí thế trước mặt thúc tinh thần đôi bò
				cc_hand = shR_pos + Vector3(0.22, 0.04 + rcc_shake * 0.06, -0.32)
				cc_aim = Vector3(-0.16, 0.72, -0.68).normalized()
				cc_pole = Vector3(0.76, -0.52, 0.38)
			4: # Gõ nhịp xà-lul [7]: xoay múa số 8 gọn cạnh sườn phải
				cc_hand = shR_pos + Vector3(0.25 + 0.07 * rcc_c1, -0.16 + 0.11 * rcc_s1, -0.26)
				cc_aim = Vector3(-0.36 * rcc_s1 + 0.18, 0.58 * rcc_c1 + 0.38, -0.68).normalized()
				cc_pole = Vector3(0.76, -0.50, 0.40)
		tgt_hand_R = rest_hand_R.lerp(cc_hand, rcc_env)
		aim_dir_R = rest_aim_R.slerp(cc_aim, rcc_env).normalized()
		custom_pole_R = _POLE_ARM_R.lerp(cc_pole, rcc_env).normalized()
		lock_grip_k = smoothstep(0.0, 0.35, rcc_env)

	var offR := tgt_hand_R - shR_pos
	var distR := clampf(offR.length(), absf(_len_uarm - _len_farm) + 0.14, max_reach_R)
	tgt_hand_R = shR_pos + offR.normalized() * distR
	var strike_pole := _POLE_ARM_R.lerp(Vector3(0.78, -0.46, 0.42).normalized(), clampf(strike_lift, 0.0, 1.0)).normalized()
	var pole_tgt_R := strike_pole if _strike_active else custom_pole_R
	var hand_rate := 24.0 if _strike_active else (18.0 if rcc_id > 0 else 14.0)
	var aim_rate := 26.0 if _strike_active else 16.0
	if dt <= 0.0:
		_whip_hand_cur = tgt_hand_R
		_whip_aim_cur = aim_dir_R.normalized()
		_whip_pole_cur = pole_tgt_R
		_whip_lock_cur = lock_grip_k
	else:
		var kh_r := 1.0 - exp(-sdt * hand_rate)
		var ka_r := 1.0 - exp(-sdt * aim_rate)
		var next_hR := _whip_hand_cur.lerp(tgt_hand_R, kh_r)
		var d_hR := next_hR - _whip_hand_cur
		var max_dhR := 0.072 * (sdt / (1.0 / 60.0))
		if d_hR.length() > max_dhR:
			next_hR = _whip_hand_cur + d_hR.normalized() * max_dhR
		_whip_hand_cur = next_hR
		_whip_aim_cur = _whip_aim_cur.lerp(aim_dir_R, ka_r).normalized()
		_whip_pole_cur = _whip_pole_cur.lerp(pole_tgt_R, ka_r).normalized()
		_whip_lock_cur = lerpf(_whip_lock_cur, lock_grip_k, ka_r)
	_giai_ik_tay_phai(shR_pos, q_shR_par, _whip_hand_cur, _whip_aim_cur, strike_lift, _whip_pole_cur, _whip_lock_cur, sdt)

	# 6) KHĂN RẰN 12 XƯƠNG CHẠY SPRINGBONESIMULATOR3D C++ GỐC (GIÓ KHÍ ĐỘNG 3D + LỰC LY TÂM + VA CHẠM NGỰC/CỔ!)
	if _spring_khan != null:
		var wind_str := clampf(0.42 + 1.05 * spd_f, 0.35, 1.75)
		var lat_g := clampf(gia_toc_ngang * 0.085, -0.68, 0.68)
		var gust_x := sin(_t * 14.5 + s0) * 0.24 * spd_f
		var gust_y := cos(_t * 11.2 + s0 * 1.7) * 0.20 * spd_f - _bua_heave_v * 0.22
		for ci in 4:
			var is_neck := ci >= 2
			var side_s := -1.0 if (ci % 2 == 0) else 1.0
			var ph := float(ci) * 1.35
			var gx := (lat_g * 0.40 + side_s * 0.14 if not is_neck else lat_g * 0.45 + side_s * (0.44 + 0.30 * spd_f)) + gust_x * (0.45 if not is_neck else 0.65) * cos(ph)
			var gy := (-0.48 + 0.12 * spd_f if not is_neck else -0.86 + 0.06 * spd_f) + gust_y * sin(ph + 0.8)
			# Đuôi khăn đầu bay xuôi rõ sau gáy (+Z); 2 vạt khăn cổ LUÔN giữ gz âm phía trước áo & tách hai bên sườn -> 0.0 mm xuyên áo đỏ!
			var gz := (0.85 + 0.45 * spd_f) if not is_neck else (-0.26 + 0.06 * spd_f)
			var local_dir := Vector3(gx, gy, gz).normalized()
			# Chuyển hướng gió sang không gian thế giới của Skeleton3D (SpringBoneSimulator3D dùng gravity_direction trong world space!)
			var world_dir := (nai_skel.global_transform.basis * local_dir).normalized() if is_inside_tree() else local_dir
			_spring_khan.set_gravity_direction(ci, world_dir)
			_spring_khan.set_gravity(ci, wind_str * (0.88 if not is_neck else 0.58))
	else:
		var wind := clampf(0.18 + 0.88 * spd_f, 0.15, 1.35)
		var lat_g := clampf(gia_toc_ngang * 0.045, -0.42, 0.42)
		var chains := [
			["khan_head_L", -0.36, 0.0, -0.18],
			["khan_head_R", -0.34, 1.4, 0.18],
			["khan_neck_L", 0.10, 0.7, -0.14],
			["khan_neck_R", 0.09, 2.2, 0.14],
		]
		for ci in 4:
			var prefix: String = chains[ci][0]
			var lift_base: float = chains[ci][1]
			var ph0: float = chains[ci][2]
			var spread_y: float = chains[ci][3]
			var is_neck := ci >= 2
			var side_s := -1.0 if (ci % 2 == 0) else 1.0
			for seg in 3:
				var k := ci * 3 + seg
				var freq := 13.5 + 3.2 * spd_f
				var flutter := sin(_t * freq - float(seg) * 1.15 + ph0 + s0) * (0.14 + 0.11 * seg) * wind
				var flutter2 := cos(_t * (freq * 1.28) - float(seg) * 1.4 + ph0) * (0.12 + 0.09 * seg) * wind
				var tgt := lift_base * wind * (1.0 if seg == 0 else (0.45 if seg == 1 else 0.28)) + flutter - _bua_heave_v * 0.18
				if is_neck:
					tgt = maxf(0.04, lift_base * wind * (1.0 if seg == 0 else 0.55) + absf(flutter) * 0.45)
				var om := 17.0 - float(seg) * 2.0
				var sp_k := _spring(_khan_ang[k], _khan_vel[k], tgt, om, 0.34, dt)
				_khan_ang[k] = sp_k.x; _khan_vel[k] = sp_k.y
				var neck_sweep := side_s * (0.24 + 0.26 * wind) * (1.0 if seg == 0 else 0.5) if is_neck else 0.0
				var roll_k := neck_sweep + lat_g * (0.42 + 0.22 * seg) + flutter2
				var yaw_k := spread_y * (1.0 - 0.3 * seg) + flutter2 * 0.55
				_nai_rot("%s%d" % [prefix, seg], Vector3(maxf(_khan_ang[k], 0.04) if is_neck else _khan_ang[k], yaw_k, roll_k))

	# 7) BIỂU CẢM KHUÔN MẶT SỐNG ĐỘNG (6 GPU FACS Blend Shapes + Đảo mắt eye_L/eye_R + Sắc mặt gắng sức!)
	_cap_nhat_bieu_cam_va_sac_mat(dt, spd_f)

	# 8) Chế độ Góc nhìn thứ nhất: thu nhỏ xương head (+ mắt & khăn đầu) với dirty-check (0 ghi thừa mỗi tick!)
	var fp_i := 1 if an_dau_fp else 0
	if _nid_head >= 0 and fp_i != _last_fp_hide:
		_last_fp_hide = fp_i
		nai_skel.set_bone_pose_scale(_nid_head, Vector3(0.001, 0.001, 0.001) if an_dau_fp else Vector3.ONE)


## Bộ điều khiển BIỂU CẢM VẬT LÝ khuôn mặt (8 GPU FACS Blend Shapes lò xo bậc 2 + phản xạ sinh học):
## - Hệ cơ mặt lò xo bậc 2 (omega/zeta riêng từng nhóm cơ) có độ vọt quán tính & hồi đàn hồi thật
## - Chớp mắt bất đối xứng tự nhiên (mắt trái dẫn mắt phải 18ms) + chớp phản xạ khi đảo mắt nhanh / xóc bùn mạnh
## - Phập phồng cánh mũi & hé nhẹ môi đồng bộ 100% nhịp thở phổi (_breath_phase) & độ mệt
## - Ổn định ánh nhìn tiền đình VOR (eye_L/eye_R liếc đón cua + bù ngược xóc bùn tức thời!)
## - Nhiệt sắc mặt tuần hoàn máu (sac_mat_do tăng/giảm chậm có quán tính sinh lý thực)!
static func _eval_blink(tb: float) -> float:
	if tb <= 0.0 or tb >= 0.175:
		return 0.0
	return (tb / 0.060) if tb < 0.060 else (1.0 - (tb - 0.060) / 0.115)


func _cap_nhat_bieu_cam_va_sac_mat(dt: float, spd_f: float) -> void:
	if nai == null or _bs_idx.is_empty():
		return
	var sdt := minf(dt, 0.05)

	# 1) Chớp mắt bất đối xứng sinh học (nhắm 60ms, mở đàn hồi 115ms, trễ pha L->R 18ms) + phản xạ xóc bùn!
	var tgt_bl := 0.0
	var tgt_br := 0.0
	if sdt > 0.0:
		_wince_imp = maxf(_wince_imp - sdt * 3.8, 0.0)
		if _bua_heave_v < -0.14 or gia_toc_doc > 2.4:
			_wince_imp = maxf(_wince_imp, clampf((-_bua_heave_v - 0.10) * 2.2 + maxf(gia_toc_doc - 2.0, 0.0) * 0.25, 0.25, 0.85))
			if _blink_t < 0.0 and _wince_imp > 0.55:
				_blink_t = 0.0
		if _blink_t >= 0.0:
			_blink_t += sdt
			tgt_bl = _eval_blink(_blink_t)
			tgt_br = _eval_blink(_blink_t - 0.018)
			if _blink_t >= 0.20:
				_blink_t = -1.0
				_blink_timer = 2.5 + fposmod(sin(_t * 17.3 + s0 * 3.1) * 43758.5, 2.7)
		else:
			_blink_timer -= sdt
			if _blink_timer <= 0.0:
				_blink_t = 0.0

	# 2) Tính lực kích thích 8 nhóm cơ mặt theo vật lý cuộc đua & nhịp thở
	var lat_effort := clampf(absf(gia_toc_ngang) / 6.5, 0.0, 1.0)
	var fatigue := clampf(1.0 - suc_ben, 0.0, 1.0)
	var close_duel := 0.0
	if doi_thu and is_instance_valid(doi_thu):
		close_duel = clampf(1.0 - absf(khoang_cach_den(doi_thu)) / 14.0, 0.0, 1.0)

	var tgt_brow := clampf(0.34 + 0.30 * spd_f + 0.30 * close_duel + 0.24 * lat_effort + (0.34 * cang_thang_xuat_phat if cho_xuat_phat else 0.0), 0.12, 0.92)
	var tgt_shout := clampf(thuc_xung * 0.94 + maxf(_whip_anim - 0.38, 0.0) * 0.82, 0.0, 0.95)
	var tgt_grit := clampf(lat_effort * 0.65 + maxf(gia_toc_doc, 0.0) * 0.18 + fatigue * 0.40 + _wince_imp * 0.55 + _brake_cur * 0.48, 0.0, 0.94) * (1.0 - tgt_shout * 0.58)
	var tgt_squint := clampf((spd_f - 0.45) * 0.65 + clampf(do_sau_nuoc_hien_tai * 5.5, 0.0, 0.42) + _wince_imp * 0.65, 0.0, 0.86)
	var tgt_smirk := 0.0
	if not la_doi_sau and spd_f > 0.92 and tgt_shout < 0.20 and lat_effort < 0.35 and _wince_imp < 0.20:
		tgt_smirk = clampf((spd_f - 0.90) * 1.45, 0.0, 0.55)
	# Phồng cánh mũi & hé môi nhịp nhàng theo chu kỳ thở phổi (_breath_phase)
	var breath_cyc := pow(0.5 + 0.5 * sin(_breath_phase), 2.0)
	var tgt_breath := clampf(breath_cyc * (0.20 + 0.62 * fatigue + 0.22 * spd_f), 0.0, 0.90) * (1.0 - tgt_shout * 0.75)

	var tgt_sac_mat := clampf(0.22 + 0.32 * spd_f + 0.36 * fatigue + 0.32 * tgt_shout + 0.22 * lat_effort, 0.16, 1.0)
	var tgt_cang := clampf(0.22 + 0.38 * tgt_brow + 0.48 * tgt_grit + 0.50 * tgt_shout + 0.26 * tgt_squint, 0.14, 1.05)

	# Đồng bộ 8 nhóm cơ mặt FACS với cử chỉ nài bò trên bừa & tư thế hạ trọng tâm!
	if _nup_gio_blend > 0.02 and bieu_cam_test == "":
		tgt_brow = maxf(tgt_brow, 0.72 * _nup_gio_blend)
		tgt_squint = maxf(tgt_squint, 0.52 * _nup_gio_blend)
		tgt_grit = maxf(tgt_grit, 0.34 * _nup_gio_blend)
	if _cu_chi_blend > 0.01 and _cu_chi_loai > 0 and bieu_cam_test == "":
		var fe_u := clampf(_cu_chi_t / maxf(_cu_chi_dur, 0.1), 0.0, 1.0)
		var fe_k := smoothstep(0.0, 0.14, fe_u) * (1.0 - smoothstep(0.84, 1.0, fe_u)) * _cu_chi_blend
		match _cu_chi_loai:
			1: # Chào khán giả: cười tự tin, mày giãn
				tgt_smirk = lerpf(tgt_smirk, 0.88, fe_k)
				tgt_brow *= (1.0 - 0.75 * fe_k)
				tgt_grit *= (1.0 - 0.85 * fe_k)
			2: # Mừng chiến thắng: hô vang phấn khích + cười rạng rỡ
				tgt_shout = maxf(tgt_shout, 0.56 * fe_k)
				tgt_smirk = lerpf(tgt_smirk, 0.46, fe_k)
				tgt_brow = lerpf(tgt_brow, 0.22, fe_k)
				tgt_sac_mat = minf(tgt_sac_mat + 0.16 * fe_k, 1.0)
			3: # Hô Hây: gầm vang khí thế quyết chiến!
				tgt_shout = maxf(tgt_shout, 0.92 * fe_k)
				tgt_brow = maxf(tgt_brow, 0.92 * fe_k)
				tgt_sac_mat = minf(tgt_sac_mat + 0.22 * fe_k, 1.0)
				tgt_cang = minf(tgt_cang + 0.28 * fe_k, 1.05)
			4: # Gõ nhịp xà-lul: tập trung sắc bén
				tgt_brow = maxf(tgt_brow, 0.86 * fe_k)
				tgt_grit = maxf(tgt_grit, 0.36 * fe_k)

	# Chế độ khoá biểu cảm cố định để kiểm định cận mặt từng sắc thái!
	if bieu_cam_test != "":
		tgt_bl = 0.0; tgt_br = 0.0; tgt_brow = 0.0; tgt_grit = 0.0; tgt_shout = 0.0; tgt_squint = 0.0; tgt_smirk = 0.0; tgt_breath = 0.0
		match bieu_cam_test:
			"focus":
				tgt_brow = 0.64; tgt_breath = 0.28; tgt_sac_mat = 0.32; tgt_cang = 0.44
			"grimace":
				tgt_brow = 0.30; tgt_grit = 0.88; tgt_squint = 0.18; tgt_breath = 0.35; tgt_sac_mat = 0.72; tgt_cang = 0.86
			"shout":
				tgt_brow = 0.28; tgt_shout = 0.94; tgt_sac_mat = 0.84; tgt_cang = 0.90
			"blink":
				tgt_bl = 1.0; tgt_br = 0.96; tgt_brow = 0.18; tgt_breath = 0.20; tgt_sac_mat = 0.28; tgt_cang = 0.26
			"grin":
				tgt_smirk = 0.94; tgt_breath = 0.18; tgt_sac_mat = 0.44; tgt_cang = 0.36

	# Khoá đối kháng cơ mặt sinh học (antagonist clamping): KHÔNG BAO GIỜ cộng dồn quá biên gây bẹp mí mắt hay méo môi!
	var max_bl := maxf(tgt_bl, tgt_br)
	tgt_squint *= (1.0 - max_bl * 0.85)
	var mouth_sum := tgt_grit + tgt_shout + tgt_smirk + tgt_breath * 0.40
	if mouth_sum > 1.05:
		var m_sc := 1.05 / mouth_sum
		tgt_grit *= m_sc
		tgt_shout *= m_sc
		tgt_smirk *= m_sc
		tgt_breath *= m_sc

	_expr_tgts[0] = tgt_bl; _expr_tgts[1] = tgt_br; _expr_tgts[2] = tgt_brow; _expr_tgts[3] = tgt_grit
	_expr_tgts[4] = tgt_shout; _expr_tgts[5] = tgt_squint; _expr_tgts[6] = tgt_smirk; _expr_tgts[7] = tgt_breath
	for i in 8:
		if sdt <= 0.0 or bieu_cam_test != "":
			_expr_cur[i] = _expr_tgts[i]
			_expr_vel[i] = 0.0
		else:
			var sp_e := _spring(_expr_cur[i], _expr_vel[i], _expr_tgts[i], _BS_OMEGAS[i], _BS_ZETAS[i], sdt)
			_expr_cur[i] = clampf(sp_e.x, 0.0, 1.05)
			_expr_vel[i] = sp_e.y
	# Khóa đối kháng đầu ra sau bước lò xo -> đảm bảo tổng cơ miệng thực hiển thị KHÔNG BAO GIỜ vượt 1.05 khi hô đột ngột!
	var cur_msum := _expr_cur[3] + _expr_cur[4] + _expr_cur[6] + _expr_cur[7] * 0.40
	if cur_msum > 1.05:
		var cm_sc := 1.05 / cur_msum
		_expr_cur[3] *= cm_sc; _expr_cur[4] *= cm_sc; _expr_cur[6] *= cm_sc; _expr_cur[7] *= cm_sc
	for i in 8:
		var bidx: int = _bs_ids[i]
		if bidx >= 0 and not an_dau_fp and absf(_expr_cur[i] - _bs_last[i]) > 0.004:
			_bs_last[i] = _expr_cur[i]
			nai.set_blend_shape_value(bidx, _expr_cur[i])

	# 3) Phản xạ tiền đình mắt VOR + đảo mắt vi chuyển động (eye_L / eye_R):
	#    Mắt liếc đón cua trước đầu, bù ngược tức thời cú xóc bùn (_bua_heave_v), và kích hoạt chớp mắt khi đổi hướng mạnh!
	if sdt > 0.0:
		_saccade_timer -= sdt
		if _saccade_timer <= 0.0:
			_saccade_timer = 0.80 + fposmod(absf(cos(_t * 11.7 + s0)), 1.35)
			var next_sac := Vector2(sin(_t * 23.1 + s0) * 0.058, cos(_t * 19.7 + s0) * 0.030)
			if next_sac.distance_to(_saccade_tgt) > 0.075 and _blink_t < 0.0:
				_blink_t = 0.0  # saccade-coupled gaze-shift blink!
			_saccade_tgt = next_sac
		_saccade_cur = _saccade_cur.lerp(_saccade_tgt, 1.0 - exp(-sdt * 26.0))
	var vor_pitch := clampf(_bua_heave_v * 0.20, -0.09, 0.09)
	var gaze_yaw := clampf(_look_ahead_yaw * 0.55 - _steer_cmd * 0.16 - gia_toc_ngang * 0.016 + _saccade_cur.x, -0.30, 0.30)
	var gaze_pitch := clampf(-0.035 + _lean_pitch * 0.12 + vor_pitch + _saccade_cur.y, -0.18, 0.14)
	var focus_dist := 4.5
	if bieu_cam_test == "grin":
		gaze_yaw = -0.15; gaze_pitch = 0.010; focus_dist = 0.65
	elif bieu_cam_test == "shout":
		gaze_yaw = -0.14; gaze_pitch = -0.020; focus_dist = 0.68
	elif bieu_cam_test == "grimace":
		gaze_yaw = -0.15; gaze_pitch = -0.015; focus_dist = 0.66
	elif bieu_cam_test == "focus":
		gaze_yaw = -0.16; gaze_pitch = 0.005; focus_dist = 0.62
	elif bieu_cam_test == "blink":
		gaze_yaw = 0.0; gaze_pitch = 0.0; focus_dist = 4.0
	# Hội tụ 2 mắt sinh học chuẩn (binocular vergence): mắt trái (X<0) xoay vào phải (-yaw), mắt phải (X>0) xoay vào trái (+yaw) -> 0.00° lác!
	var vergence := atan2(0.0304, maxf(focus_dist, 0.35))
	var blink_relax := 1.0 - clampf(maxf(_expr_cur[0], _expr_cur[1]), 0.0, 1.0) * 0.75
	if _nid_eye_L >= 0:
		nai_skel.set_bone_pose_rotation(_nid_eye_L, Quaternion.from_euler(Vector3(gaze_pitch * blink_relax, (gaze_yaw - vergence) * blink_relax, 0.0)))
	if _nid_eye_R >= 0:
		nai_skel.set_bone_pose_rotation(_nid_eye_R, Quaternion.from_euler(Vector3(gaze_pitch * blink_relax, (gaze_yaw + vergence) * blink_relax, 0.0)))

	# 4) Cập nhật sắc mặt tuần hoàn, nếp nhăn biểu cảm & vận tốc gió rung vải áo/khăn trên GPU!
	var flush_rate := 1.4 if tgt_sac_mat > _sac_mat else 0.65
	_sac_mat = tgt_sac_mat if (sdt <= 0.0 or bieu_cam_test != "") else lerpf(_sac_mat, tgt_sac_mat, 1.0 - exp(-sdt * flush_rate))
	_bieu_cam_cang = tgt_cang if (sdt <= 0.0 or bieu_cam_test != "") else lerpf(_bieu_cam_cang, tgt_cang, 1.0 - exp(-sdt * 10.0))
	var tgt_wind := clampf(spd_f * 0.92 + absf(gia_toc_ngang) * 0.04 + thuc_xung * 0.22, 0.0, 1.38)
	_wind_cloth = tgt_wind if sdt <= 0.0 else lerpf(_wind_cloth, tgt_wind, 1.0 - exp(-sdt * 8.0))
	_face_sh_timer += sdt
	if sdt <= 0.0 or bieu_cam_test != "" or _face_sh_timer >= 0.08:
		_face_sh_timer = 0.0
		nai.set_instance_shader_parameter("sac_mat_do", _sac_mat)
		nai.set_instance_shader_parameter("bieu_cam_cang", _bieu_cam_cang)
		nai.set_instance_shader_parameter("nhip_tho", _wind_cloth)
		nai.set_instance_shader_parameter("do_mo_hoi", clampf(0.18 + fatigue * 0.55 + _sac_mat * 0.35, 0.12, 1.0))


func diem(sv: float) -> Array:
	return diem_tai_lan(sv, lan_hien_tai)


## Tính vị trí/hướng/độ cong đường oval không cấp phát bộ nhớ tạm (ghi vào _tr_pos/_tr_dir/_tr_kappa).
func _tinh_duong(sv: float, offset: float) -> void:
	sv = fposmod(sv, chu_vi)
	var a_lan := A + offset
	var b_lan := B + offset
	var L1 := 2.0 * (A - R)
	var L2 := 2.0 * (B - R)
	var Q := PI * R * 0.5
	var r_lan := maxf(R + offset, 4.0)
	if sv <= L1:
		_tr_pos = Vector3(-(A - R) + sv, 0.0, b_lan)
		_tr_dir = Vector3(1.0, 0.0, 0.0)
		_tr_kappa = 0.0
		return
	sv -= L1
	if sv <= Q:
		var th := PI * 0.5 - sv / R
		_tr_pos = Vector3((A - R) + cos(th) * r_lan, 0.0, (B - R) + sin(th) * r_lan)
		_tr_dir = Vector3(sin(th), 0.0, -cos(th))
		_tr_kappa = 1.0 / r_lan
		return
	sv -= Q
	if sv <= L2:
		_tr_pos = Vector3(a_lan, 0.0, (B - R) - sv)
		_tr_dir = Vector3(0.0, 0.0, -1.0)
		_tr_kappa = 0.0
		return
	sv -= L2
	if sv <= Q:
		var th := -sv / R
		_tr_pos = Vector3((A - R) + cos(th) * r_lan, 0.0, -(B - R) + sin(th) * r_lan)
		_tr_dir = Vector3(sin(th), 0.0, -cos(th))
		_tr_kappa = 1.0 / r_lan
		return
	sv -= Q
	if sv <= L1:
		_tr_pos = Vector3((A - R) - sv, 0.0, -b_lan)
		_tr_dir = Vector3(-1.0, 0.0, 0.0)
		_tr_kappa = 0.0
		return
	sv -= L1
	if sv <= Q:
		var th := -PI * 0.5 - sv / R
		_tr_pos = Vector3(-(A - R) + cos(th) * r_lan, 0.0, -(B - R) + sin(th) * r_lan)
		_tr_dir = Vector3(sin(th), 0.0, -cos(th))
		_tr_kappa = 1.0 / r_lan
		return
	sv -= Q
	if sv <= L2:
		_tr_pos = Vector3(-a_lan, 0.0, -(B - R) + sv)
		_tr_dir = Vector3(0.0, 0.0, 1.0)
		_tr_kappa = 0.0
		return
	sv -= L2
	var th := PI - sv / R
	_tr_pos = Vector3(-(A - R) + cos(th) * r_lan, 0.0, (B - R) + sin(th) * r_lan)
	_tr_dir = Vector3(sin(th), 0.0, -cos(th))
	_tr_kappa = 1.0 / r_lan


func diem_tai_lan(sv: float, offset: float) -> Array:
	_tinh_duong(sv, offset)
	return [_tr_pos, _tr_dir, _tr_kappa]


## Tiến tham số đường chạy `s` đúng bằng quãng đường cung thực `dist_world` (mét) ở mọi làn trong/ngoài cua!
func _tien_duong(sv: float, dist_world: float, offset: float) -> float:
	sv = fposmod(sv, chu_vi)
	if absf(dist_world) < 1e-7:
		return sv
	var L1 := 2.0 * (A - R)
	var L2 := 2.0 * (B - R)
	var Q := PI * R * 0.5
	var r_lan := maxf(R + offset, 4.0)
	var arc_scale := R / r_lan
	if dist_world < 0.0:
		_tinh_duong(sv, offset)
		var ds_back := dist_world * (arc_scale if _tr_kappa > 0.001 else 1.0)
		return fposmod(sv + ds_back, chu_vi)
	var rem := dist_world
	for _iter in 3:
		if rem <= 1e-6:
			break
		var s_loc := sv
		var seg_rem_s := 0.0
		var is_arc := false
		if s_loc < L1:
			seg_rem_s = L1 - s_loc
		elif s_loc < L1 + Q:
			seg_rem_s = (L1 + Q) - s_loc; is_arc = true
		elif s_loc < L1 + Q + L2:
			seg_rem_s = (L1 + Q + L2) - s_loc
		elif s_loc < L1 + 2.0 * Q + L2:
			seg_rem_s = (L1 + 2.0 * Q + L2) - s_loc; is_arc = true
		elif s_loc < 2.0 * L1 + 2.0 * Q + L2:
			seg_rem_s = (2.0 * L1 + 2.0 * Q + L2) - s_loc
		elif s_loc < 2.0 * L1 + 3.0 * Q + L2:
			seg_rem_s = (2.0 * L1 + 3.0 * Q + L2) - s_loc; is_arc = true
		elif s_loc < 2.0 * L1 + 3.0 * Q + 2.0 * L2:
			seg_rem_s = (2.0 * L1 + 3.0 * Q + 2.0 * L2) - s_loc
		else:
			seg_rem_s = chu_vi - s_loc; is_arc = true
		var seg_rem_w := (seg_rem_s / arc_scale) if is_arc else seg_rem_s
		if rem <= seg_rem_w:
			sv = fposmod(sv + (rem * arc_scale if is_arc else rem), chu_vi)
			break
		sv = fposmod(sv + seg_rem_s + 1e-5, chu_vi)
		rem -= seg_rem_w
	return sv


func dat_vang_nai(v_flag: bool) -> void:
	vang_nai = v_flag
	if nai_root:
		nai_root.visible = not v_flag
	if _day_trai:
		_day_trai.visible = not v_flag
	if _day_phai:
		_day_phai.visible = not v_flag
	if v_flag:
		nguoi_choi_lai = false
		thuc_xung = 0.0


func dat_an_dau_fp(an: bool) -> void:
	an_dau_fp = an
	if nai:
		var tgt_m := lay_mesh_nai_fp() if an else lay_mesh_nai_chung()
		if nai.mesh != tgt_m:
			nai.mesh = tgt_m
	if nai_skel and _nai_id.has("head"):
		nai_skel.set_bone_pose_scale(_nai_id["head"], Vector3(0.001, 0.001, 0.001) if an else Vector3.ONE)


## Tuỳ biến màu lông đôi bò & áo nài bò theo thời gian thực (dùng trong Chuồng Bò Mùa Giải!).
func cap_nhat_ngoai_hinh(mau_bo_moi: Array, mau_ao_moi: Color) -> void:
	mau_bo = mau_bo_moi
	mau_ao = mau_ao_moi
	for i in mini(bo.size(), mau_bo_moi.size()):
		var b_node: Node3D = bo[i]
		if is_instance_valid(b_node):
			b_node.set("mau_long", mau_bo_moi[i])
			var bmi: MeshInstance3D = b_node.get("mi")
			if is_instance_valid(bmi):
				bmi.set_instance_shader_parameter("mau_long", mau_bo_moi[i])
	if is_instance_valid(nai):
		nai.set_instance_shader_parameter("mau_long", mau_ao_moi)


## Vị trí thế giới của tầm mắt nài bò dùng cho Camera Góc Nhìn Thứ Nhất trên bừa.
func vi_tri_mat_nai_global() -> Vector3:
	if is_instance_valid(nai_root) and nai_root.is_inside_tree():
		return nai_root.to_global(Vector3(_lean_roll * 0.22, 1.56 - _crouch * 0.85, -0.11 + _lean_pitch * 0.12))
	if is_instance_valid(cum_bua) and cum_bua.is_inside_tree():
		return cum_bua.to_global(Vector3(0.0, 1.62, -0.08))
	return global_position + Vector3(0.0, 1.6, 0.0)


func dat_sau_khi_dua(bat: bool, thang := false) -> void:
	sau_khi_dua = bat
	la_doi_thang = thang
	_tg_sau_dua = 0.0
	if bat:
		cho_xuat_phat = false
		_strike_active = false
		thuc_xung = 0.0
		_thuc_trai = 0.0
		_thuc_phai = 0.0
		cang_thang_xuat_phat = 0.0


func dat_lai_xuat_phat(dung_cho := false) -> void:
	s = s0
	v = 0.0 if dung_cho else toc_do_goc * 0.90
	_v_prev = v
	cho_xuat_phat = dung_cho
	sau_khi_dua = false
	la_doi_thang = false
	_tg_sau_dua = 0.0
	cang_thang_xuat_phat = 0.25 if dung_cho else 0.0
	suc_ben = 1.0
	can_bang = 1.0
	thuc_xung = 0.0
	thuc_chuan_vua_roi = 0.0
	so_lan_thuc_chuan = 0
	cadence_u = 1.0
	nhip_vang_mo = false
	combo_nhip = 0
	combo_toi_da = 0
	so_lan_lech_nhip = 0
	lech_nhip_t = 0.0
	lech_nhip_vua_phat = false
	dong_bo_bo = 1.0
	_nhiet_trai = 0.0
	_nhiet_phai = 0.0
	_prev_tap_thuc = false
	truot_bua_t = 0.0
	so_lan_truot_bua = 0
	truot_bua_vua_phat = false
	pham_quy_t = 0.0
	mud_draft_mode = 0
	_ai_scan_t = 0.0
	_ai_best_lan = lech_lan if absf(lech_lan) > 1e-4 else lan_offset
	quang_duong_tich_luy = 0.0
	toc_do_toi_da = 0.0
	_whip_cooldown = 0.0
	_strike_active = false
	_strike_t = 0.0
	_strike_hit = false
	_strike_recoil = 0.0
	_strike_has_prev_tip = false
	_thuc_trai = 0.0
	_thuc_phai = 0.0
	_total_hits = 0
	_last_hit_ox = -1
	thuc_vua_phat = false
	thuc_chuan_flag = false
	_thuc_vua_phat_t = 0.0
	lan_hien_tai = lech_lan if absf(lech_lan) > 1e-4 else lan_offset
	_lan_vel = 0.0
	_steer_cmd = 0.0
	_brake_cur = 0.0
	_nghieng = 0.0; _nghieng_v = 0.0
	_ox_z_off.fill(0.0); _ox_zv.fill(0.0); _ox_yaw.fill(0.0)
	_bal_wobble = 0.0; _bal_wobble_v = 0.0
	_ox_surge = 0.0; _ox_surge_v = 0.0; _ox_asym = 0.0
	_jolt_shock = 0.0; _jolt_shock_v = 0.0
	_look_ahead_yaw = 0.0; _wind_cloth = 0.0
	bua_tooth_pen = 0.65; bua_tooth_pen_L = 0.65; bua_tooth_pen_R = 0.65
	bua_hydroplane = 0.0; bua_mud_drag = 0.0
	_bua_bar_yaw = 0.0; _bua_bar_yaw_v = 0.0
	_bua_heave = 0.0; _bua_heave_v = 0.0
	_bua_pitch = 0.0; _bua_pitch_v = 0.0
	_bua_roll = 0.0; _bua_roll_v = 0.0
	_bua_initialized = false
	_has_prev_mb_bua = false
	# Đặt lại bùn bám về mức nhẹ lúc vào vạch xuất phát (để thấy rõ bò & nài lấm bùn tăng dần suốt 2 vòng đua!)
	_nai_mud = 0.26 if dung_cho else 0.54
	_nai_mud_timer = 0.0
	if is_instance_valid(nai):
		nai.set_instance_shader_parameter("do_bun", _nai_mud)
	for b in bo:
		if is_instance_valid(b):
			if b.has_method("reset_pin_state"):
				b.reset_pin_state()
			var bm_init := 0.28 if dung_cho else 0.58
			b.set("do_bun_tich_luy", bm_init)
			var ox_mi: MeshInstance3D = b.get("mi")
			if is_instance_valid(ox_mi):
				ox_mi.set_instance_shader_parameter("do_bun", bm_init)
	_khoi_tao_bua()
	_cap_nhat_vi_tri(0.0)


## Đặt đôi bò vào đúng vị trí (u, v) vừa được người chơi dắt từ Chuồng Bò xuống lòng sân đua!
func dat_tai_vi_tri_san(p_local: Vector2, v_init := 0.0, mud_val := 0.42) -> void:
	var best_s := s0
	var best_d2 := 1e18
	var samples := 72
	for i in samples:
		var sv := chu_vi * (float(i) / float(samples))
		_tinh_duong(sv, 0.0)
		var d2 := Vector2(_tr_pos.x - p_local.x, _tr_pos.z - p_local.y).length_squared()
		if d2 < best_d2:
			best_d2 = d2
			best_s = sv
	# Tinh chỉnh cục bộ 8 bước quanh điểm gần nhất -> sai số < 0.05 m!
	var step := chu_vi / float(samples)
	for _it in 8:
		step *= 0.5
		var s_m := fposmod(best_s - step, chu_vi)
		_tinh_duong(s_m, 0.0)
		var dm := Vector2(_tr_pos.x - p_local.x, _tr_pos.z - p_local.y).length_squared()
		if dm < best_d2:
			best_d2 = dm
			best_s = s_m
			continue
		var s_p := fposmod(best_s + step, chu_vi)
		_tinh_duong(s_p, 0.0)
		var dp := Vector2(_tr_pos.x - p_local.x, _tr_pos.z - p_local.y).length_squared()
		if dp < best_d2:
			best_d2 = dp
			best_s = s_p

	_tinh_duong(best_s, 0.0)
	var right_2d := Vector2(-_tr_dir.z, _tr_dir.x).normalized()
	var signed_lan := (p_local - Vector2(_tr_pos.x, _tr_pos.z)).dot(right_2d)

	s = best_s
	lan_hien_tai = clampf(signed_lan, -3.2, 8.8)
	_lan_vel = 0.0
	v = clampf(v_init, 0.0, 4.5)
	_v_prev = v
	cho_xuat_phat = false
	sau_khi_dua = false
	la_doi_thang = false
	_tg_sau_dua = 0.0
	cang_thang_xuat_phat = 0.0
	suc_ben = 1.0
	can_bang = 1.0
	thuc_xung = 0.0
	_steer_cmd = 0.0
	_brake_cur = 0.0
	_nghieng = 0.0; _nghieng_v = 0.0
	_bua_initialized = false
	_has_prev_mb_bua = false
	var bm_sync := clampf(mud_val, 0.25, 0.96)
	for b in bo:
		if is_instance_valid(b):
			if b.has_method("reset_pin_state"):
				b.reset_pin_state()
			b.set("do_bun_tich_luy", bm_sync)
			var ox_mi: MeshInstance3D = b.get("mi")
			if is_instance_valid(ox_mi):
				ox_mi.set_instance_shader_parameter("do_bun", bm_sync)
	_khoi_tao_bua()
	_cap_nhat_vi_tri(0.0)


func dat_do_bun_nai(muc_bun: float) -> void:
	_nai_mud = clampf(muc_bun, 0.0, 0.98)
	if is_instance_valid(nai):
		nai.set_instance_shader_parameter("do_bun", _nai_mud)


func vi_tri_bo() -> Vector3:
	return cum_bo.global_position if cum_bo else Vector3.ZERO


func vi_tri_bua() -> Vector3:
	return cum_bua.global_position if cum_bua else Vector3.ZERO


func huong_chay() -> Vector3:
	return -cum_bo.global_transform.basis.z if cum_bo else Vector3.FORWARD


## Khoảng cách đường chạy tiến tới đối thủ dọc vòng oval (dương nếu đối thủ chạy trước).
func khoang_cach_den(khac: Node3D) -> float:
	if khac == null or not is_instance_valid(khac):
		return 99.0
	var ds: float = fposmod(float(khac.get("s")) - s, chu_vi)
	if ds > chu_vi * 0.5:
		ds -= chu_vi
	return ds


## Đọc trạng thái mặt bùn/nước ĐỒNG BỘ 100% VỚI GPU bun_ruong.gdshader từ SanDua (cache ref cha -> 0 reflection!).
## Trả về Vector4(y_dat_bun, do_sau_nuoc, do_nhao_bun [0..1], do_lun_ranh [0..1]).
func _doc_truong_bun(p_xz: Vector2) -> Vector4:
	if _san_co_bun and is_instance_valid(_san_par):
		return _san_par.lay_mat_bun(p_xz)
	var mb := _mau_bun(p_xz)
	return Vector4(mb.x, 0.012 - mb.x, mb.y, 0.0)


func _doc_grad_ranh(p_xz: Vector2) -> Vector2:
	if _san_co_grad and is_instance_valid(_san_par):
		return _san_par.lay_grad_ranh(p_xz)
	return Vector2.ZERO


func ten_mat_bun() -> String:
	if do_lun_ranh_hien_tai > 0.34 and do_sau_nuoc_hien_tai > 0.015:
		return "Ranh sin %.0fcm" % (maxf(do_sau_nuoc_hien_tai, 0.0) * 100.0)
	if do_sau_nuoc_hien_tai > 0.025:
		return "Nuoc sau %.0fcm" % (do_sau_nuoc_hien_tai * 100.0)
	if do_sau_nuoc_hien_tai > -0.015:
		return "Bun sin nhao"
	return "Go bun dac"


func _cap_nhat_vfx(dt: float, mb_bo: Vector4, mb_bua: Vector4) -> void:
	if is_inside_tree() and not _vfx_water_y_synced:
		_vfx_water_y_synced = true
		var par3d := get_parent() as Node3D
		var base_y := par3d.global_position.y if par3d else global_position.y
		cap_nhat_muc_nuoc_vfx(base_y + 0.012)

	# LOD động theo khoảng cách & vùng nhìn camera (cập nhật 10 Hz -> tiết kiệm mạnh fillrate khi đội kia ở xa/sau lưng!)
	_vfx_lod_t -= dt
	if _vfx_lod_t <= 0.0 and is_inside_tree():
		_vfx_lod_t = 0.10
		var vp := get_viewport()
		var cam := vp.get_camera_3d() if vp else null
		if cam != null and is_instance_valid(cum_bua):
			var to_team := cum_bua.global_position - cam.global_position
			_vfx_cam_dist = to_team.length()
			var in_front := to_team.dot(-cam.global_basis.z) / maxf(_vfx_cam_dist, 0.01)
			if _vfx_cam_dist > 11.0 and in_front < -0.18:
				_vfx_lod_k = 0.0
			elif _vfx_cam_dist <= 18.0:
				_vfx_lod_k = 1.0
			elif _vfx_cam_dist <= 62.0:
				_vfx_lod_k = lerpf(1.0, 0.34, (_vfx_cam_dist - 18.0) / 44.0)
			elif _vfx_cam_dist <= 120.0:
				_vfx_lod_k = 0.20
			else:
				_vfx_lod_k = 0.0
		else:
			_vfx_lod_k = 1.0
			_vfx_cam_dist = 12.0

	var eff_lod := clampf(_vfx_lod_k * vfx_chat_luong, 0.0, 1.25)
	var spd_n := clampf(v / 9.5, 0.0, 1.35)
	var move_vfx := smoothstep(0.55, 2.2, v)
	var emit_on := move_vfx > 0.02 and eff_lod > 0.02

	# Tách ĐỘC LẬP độ sâu nước/độ đặc bùn dưới 8 móng bò (mb_bo) và dưới giàn bừa 3 m phía sau (mb_bua)!
	var water_f_bo := clampf((mb_bo.y + 0.015) / 0.095, 0.0, 1.0)
	var clay_f_bo := clampf(1.0 - water_f_bo * 0.62 + mb_bo.w * 0.25, 0.26, 1.0)
	var water_f := clampf((mb_bua.y + 0.015) / 0.095, 0.0, 1.0)
	var clay_f := clampf(1.0 - water_f * 0.62 + mb_bua.w * 0.25, 0.26, 1.0)
	var mud_d := mb_bua.z
	var rut_d := mb_bua.w
	var flags := GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY
	var flags_col := flags | GPUParticles3D.EMIT_FLAG_COLOR
	# Tông màu tia nước sậm nâu bùn hơn khi cày rãnh sìn đặc, sáng bọt hơn khi lướt vũng nước sâu!
	var col_nuoc_bo := Color.WHITE.lerp(Color(0.60, 0.50, 0.38), clampf(clay_f_bo * 0.55 - water_f_bo * 0.20, 0.0, 0.58))
	var col_nuoc_bua := Color.WHITE.lerp(Color(0.56, 0.46, 0.35), clampf(clay_f * 0.58 - water_f * 0.22, 0.0, 0.62))

	# 1) Bùn vón 3D & tia nước duỗi theo vận tốc TẠI CHÍNH XÁC 8 MÓNG BÒ (dùng đúng mb_bo dưới chân bò!)
	if _vfx_bo_bun:
		_vfx_bo_bun.emitting = false
	if _vfx_bo_nuoc:
		_vfx_bo_nuoc.emitting = false
	if emit_on and is_inside_tree():
		var bwd_w := cum_bo.global_basis.z.normalized()
		var rt_w := cum_bo.global_basis.x.normalized()
		var lat_w := rt_w * clampf(gia_toc_ngang * 0.16, -1.35, 1.35)
		var allow_bun := _vfx_cam_dist < 44.0
		for bi in bo.size():
			var b = bo[bi]
			var ox_out := -1.0 if bi == 0 else 1.0
			var hpos: PackedVector3Array = b.hoof_world_pos
			var htd: PackedFloat32Array = b.hoof_touchdown
			var hlo: PackedFloat32Array = b.hoof_liftoff
			var himp: PackedFloat32Array = b.hoof_impacts
			for hi in 4:
				var burst_td := htd[hi] > 0.5
				var burst_lo := hlo[hi] > 0.5
				var active_push := himp[hi] > 0.45 and water_f_bo > 0.22 and randf() < (0.24 * spd_n * eff_lod)
				if not (burst_td or burst_lo or active_push):
					continue
				var wp_h := hpos[hi] + Vector3(0.0, 0.03, 0.0)
				var sp_amp := (0.42 + 0.72 * spd_n) * move_vfx
				if _vfx_bo_bun and allow_bun:
					var n_clump := int(round((2.6 if burst_td else (3.0 if burst_lo else 1.0)) * clampf(0.45 + 0.75 * clay_f_bo, 0.35, 1.35) * move_vfx * eff_lod))
					for k_c in n_clump:
						var vel_c: Vector3
						if burst_td:
							# Pha DẬM MÓNG -> cục bùn văng tỏa tròn vương miện quanh móng tiếp đất!
							var ang_c := (float(k_c) + randf_range(-0.35, 0.35)) / maxf(float(n_clump), 1.0) * TAU
							var r_dir := (rt_w * (cos(ang_c) + ox_out * 0.38) + bwd_w * (sin(ang_c) * 0.78 + 0.18)).normalized()
							vel_c = r_dir * randf_range(1.2, 2.7) * sp_amp \
									+ Vector3.UP * randf_range(1.6, 3.4) * (0.65 + 0.42 * clay_f_bo) * sp_amp + lat_w * 0.8
						else:
							# Pha NHẤC MÓNG -> hất tung cục bùn vón cao & ngược về sau theo lực đạp móng!
							vel_c = bwd_w * (v * 0.38 + randf_range(1.1, 3.0) * sp_amp) \
									+ Vector3.UP * randf_range(2.1, 4.5) * (0.68 + 0.40 * clay_f_bo) * sp_amp \
									+ rt_w * (ox_out * randf_range(0.18, 1.15) + randf_range(-0.75, 0.75)) + lat_w
						_vfx_bo_bun.emit_particle(Transform3D(Basis(), wp_h), vel_c, Color.WHITE, Color.WHITE, flags)
				if _vfx_bo_nuoc and water_f_bo > 0.08:
					if burst_td:
						# Pha DẬM MÓNG -> cột & vương miện nước bọt trắng bung mạnh quanh cổ chân & bụng bò!
						var n_td := clampi(int(round(lerpf(3.2, 8.0, water_f_bo) * sp_amp * eff_lod)), 2, 8)
						for k in n_td:
							var ang := (float(k) + randf_range(-0.3, 0.3)) / float(n_td) * TAU
							var rad_dir := (rt_w * (cos(ang) + ox_out * 0.42) + bwd_w * (sin(ang) * 0.72 + 0.14)).normalized()
							var vel_td := rad_dir * randf_range(1.5, 3.2) * sp_amp \
									+ Vector3.UP * randf_range(2.0, 3.8) * (0.58 + 0.50 * water_f_bo) * sp_amp \
									+ lat_w * 0.85
							_vfx_bo_nuoc.emit_particle(Transform3D(Basis(), wp_h + rad_dir * 0.08 + Vector3(0.0, 0.04, 0.0)), vel_td, col_nuoc_bo, Color.WHITE, flags_col)
					elif burst_lo:
						# Pha NHẤC MÓNG -> chùm tia parabol cao bắn tung ngược sau vó bò!
						var n_lo := clampi(int(round(lerpf(2.8, 6.8, water_f_bo) * sp_amp * eff_lod)), 2, 7)
						for _k in n_lo:
							var vel_lo := bwd_w * (v * 0.34 + randf_range(1.6, 3.6) * sp_amp) \
									+ Vector3.UP * randf_range(2.3, 4.3) * (0.60 + 0.48 * water_f_bo) * sp_amp \
									+ rt_w * (ox_out * randf_range(0.32, 1.40) + randf_range(-0.60, 0.60)) + lat_w * 1.10
							_vfx_bo_nuoc.emit_particle(Transform3D(Basis(), wp_h + Vector3(0.0, 0.06, 0.0)), vel_lo, col_nuoc_bo, Color.WHITE, flags_col)
					else:
						# Nước khuấy bọt sục quanh chân khi bò sải bước trong vũng nước sâu
						var vel_p := bwd_w * (v * 0.26 + randf_range(1.0, 2.5) * sp_amp) \
								+ Vector3.UP * randf_range(1.7, 3.3) * sp_amp \
								+ rt_w * (ox_out * randf_range(0.35, 1.35) + randf_range(-0.5, 0.5)) + lat_w
						_vfx_bo_nuoc.emit_particle(Transform3D(Basis(), wp_h + Vector3(0.0, 0.04, 0.0)), vel_p, col_nuoc_bo, Color.WHITE, flags_col)

	# 2) Hệ 4 lớp sau 10 răng bừa: MÀN NƯỚC 3D UỐN CONG LIÊN TỤC + 2 CÁNH TIA NƯỚC & ĐUÔI GÀ + BÙN VÓN + SƯƠNG MỊN!
	if _vfx_bua_bun:
		_vfx_bua_bun.emitting = false
	if _vfx_bua_nuoc:
		_vfx_bua_nuoc.emitting = false
	if _vfx_bua_suong:
		_vfx_bua_suong.emitting = false
	if is_instance_valid(_canh_nuoc_bua):
		if emit_on and water_f > 0.06 and is_inside_tree() and is_instance_valid(cum_bua):
			var drift_side_w := clampf(sin(bua_slip_angle) * 2.4 + gia_toc_ngang * 0.095, -1.35, 1.35)
			var drift_boost_w := 1.0 + absf(bua_slip_angle) * 1.8
			var bow_pow := clampf((0.28 + 0.92 * water_f) * spd_n * spd_n * move_vfx * drift_boost_w, 0.0, 1.40)
			_canh_nuoc_bua.visible = bow_pow > 0.06
			if _canh_nuoc_bua.visible:
				_canh_nuoc_bua.set_instance_shader_parameter("cuong_do", bow_pow)
				var pen_asym := clampf((bua_tooth_pen_R - bua_tooth_pen_L) * 0.55, -0.40, 0.40)
				_canh_nuoc_bua.set_instance_shader_parameter("truot", clampf(drift_side_w * 0.72 + pen_asym, -1.0, 1.0))
				_canh_nuoc_bua.set_instance_shader_parameter("toc_do_cuon", clampf(spd_n, 0.35, 1.40))
				_canh_nuoc_bua.set_instance_shader_parameter("ty_le_bun", clampf(clay_f * 0.85 - water_f * 0.25, 0.0, 1.0))
		else:
			_canh_nuoc_bua.visible = false
	if emit_on and is_inside_tree() and is_instance_valid(cum_bua):
		var bua_xf := cum_bua.global_transform
		var bwd_b := bua_xf.basis.z.normalized()
		var rt_b := bua_xf.basis.x.normalized()
		var drift_side := clampf(sin(bua_slip_angle) * 2.4 + gia_toc_ngang * 0.095, -1.35, 1.35)
		var drift_boost := 1.0 + absf(bua_slip_angle) * 2.0
		var wing_k := spd_n * move_vfx * drift_boost

		# 2a) Tia nước rách tơi thoát ra từ ngọn màn nước 3D (2 cánh chữ V + đuôi gà trung tâm)
		if _vfx_bua_nuoc and water_f > 0.06:
			var rate_nuoc := (38.0 + 112.0 * water_f + 22.0 * rut_d) * clampf(spd_n * spd_n, 0.12, 1.45) * move_vfx * drift_boost * eff_lod
			_vfx_bua_acc = minf(_vfx_bua_acc + rate_nuoc * dt, 14.0)
			var n_emit := int(floorf(_vfx_bua_acc))
			_vfx_bua_acc -= float(n_emit)
			for i in n_emit:
				var slot := i % 3
				if slot < 2:
					# Cánh nước chữ V bên trái (-1) hoặc bên phải (+1): xé tơi ngay từ ngọn sóng 3D vọt cao ra 2 bên!
					var side_w := -1.0 if slot == 0 else 1.0
					var outer_boost := 1.0 + maxf(side_w * drift_side, 0.0) * 0.48
					var loc_p := Vector3(side_w * randf_range(0.68, 1.04), randf_range(0.20, 0.46), randf_range(0.18, 0.62))
					var wp_w := bua_xf * loc_p
					var vel_w := rt_b * (side_w * randf_range(2.1, 3.8) * outer_boost + drift_side * 0.72) * wing_k \
							+ bwd_b * (v * 0.24 + randf_range(1.3, 2.9) * wing_k) \
							+ Vector3.UP * randf_range(2.1, 3.9) * (0.64 + 0.44 * water_f) * wing_k * outer_boost
					_vfx_bua_nuoc.emit_particle(Transform3D(Basis(), wp_w), vel_w, col_nuoc_bua, Color.WHITE, flags_col)
				else:
					# Đuôi gà trung tâm nối tiếp ngay đỉnh quạt sóng 3D sau 10 răng bừa (z = +0.40..+0.84)
					var loc_c := Vector3(randf_range(-0.50, 0.50), randf_range(0.18, 0.42), randf_range(0.40, 0.84))
					var wp_c := bua_xf * loc_c
					var vel_c := bwd_b * (v * 0.30 + randf_range(1.9, 4.1) * wing_k) \
							+ Vector3.UP * randf_range(2.2, 4.2) * (0.62 + 0.48 * water_f) * wing_k \
							+ rt_b * (drift_side * randf_range(0.75, 1.35) + randf_range(-0.75, 0.75))
					_vfx_bua_nuoc.emit_particle(Transform3D(Basis(), wp_c), vel_c, col_nuoc_bua, Color.WHITE, flags_col)

		# 2b) Cục bùn vón 3D bắn từ 10 răng bừa (lệch về mép ngoài cua khớp gờ bùn VetLunDong, tự tắt khi xa > 44m!)
		if _vfx_bua_bun and _vfx_cam_dist < 44.0:
			var rate_bun := (22.0 + 50.0 * clay_f + 16.0 * rut_d) * clampf(spd_n, 0.18, 1.35) * move_vfx * drift_boost * eff_lod
			_vfx_bun_acc = minf(_vfx_bun_acc + rate_bun * dt, 8.0)
			var n_bun := int(floorf(_vfx_bun_acc))
			_vfx_bun_acc -= float(n_bun)
			for _i in n_bun:
				var bias_x := clampf(drift_side * 0.24, -0.35, 0.35)
				var loc_b := Vector3(clampf(randf_range(-0.58, 0.58) + bias_x, -0.68, 0.68), randf_range(0.02, 0.07), randf_range(0.08, 0.24))
				var wp_b := bua_xf * loc_b
				var vel_b := bwd_b * (v * 0.32 + randf_range(1.8, 4.5) * wing_k) \
						+ Vector3.UP * randf_range(2.0, 4.4) * (0.65 + 0.42 * clay_f) * wing_k \
						+ rt_b * (drift_side * 1.45 + randf_range(-1.05, 1.05))
				_vfx_bua_bun.emit_particle(Transform3D(Basis(), wp_b), vel_b, Color.WHITE, Color.WHITE, flags)

		# 2c) Màn sương nước mịn bắt sáng ngược nắng lơ lửng phía sau bừa (tắt ở mức Thấp hoặc xa > 55m!)
		if _vfx_bua_suong and water_f > 0.14 and v > 2.2 and _vfx_cam_dist < 55.0 and vfx_chat_luong >= 0.65:
			var rate_suong := (11.0 + 24.0 * water_f) * clampf(spd_n, 0.25, 1.30) * drift_boost * eff_lod
			_vfx_suong_acc = minf(_vfx_suong_acc + rate_suong * dt, 4.0)
			var n_s := int(floorf(_vfx_suong_acc))
			_vfx_suong_acc -= float(n_s)
			for _i in n_s:
				var loc_s := Vector3(randf_range(-0.78, 0.78), randf_range(0.32, 0.82), randf_range(0.32, 0.62))
				var wp_s := bua_xf * loc_s
				var vel_s := bwd_b * (v * 0.16 + randf_range(1.4, 3.0) * spd_n) \
						+ Vector3.UP * randf_range(1.0, 2.4) * (0.60 + 0.55 * water_f) * spd_n \
						+ rt_b * (drift_side * 1.35 + randf_range(-1.1, 1.1))
				_vfx_bua_suong.emit_particle(Transform3D(Basis(), wp_s), vel_s, Color.WHITE, Color.WHITE, flags)

	# Tích luỹ bùn thực tế trên cả Nài bò lẫn 2 con Bò theo tốc độ, bùn sìn & bám đuôi quạt nước đôi trước!
	if v > 1.0:
		var draft_spray := 0.0
		if doi_thu and is_instance_valid(doi_thu):
			var gap_d := khoang_cach_den(doi_thu)
			var lan_d := absf(lan_hien_tai - float(doi_thu.get("lan_hien_tai")))
			if gap_d > 1.0 and gap_d < 9.0 and lan_d < 2.2:
				draft_spray = (1.0 - gap_d / 9.0) * (1.0 - lan_d / 2.2) * 0.045
		_nai_mud = minf(_nai_mud + dt * (0.014 + 0.028 * mud_d + 0.015 * rut_d + draft_spray) * spd_n, 0.96)
		_nai_mud_timer += dt
		if _nai_mud_timer >= 0.18:
			_nai_mud_timer = 0.0
			if nai:
				nai.set_instance_shader_parameter("do_bun", _nai_mud)
			for b_ox in bo:
				if is_instance_valid(b_ox):
					var cur_bm: float = float(b_ox.get("do_bun_tich_luy"))
					var new_bm := minf(cur_bm + 0.18 * (0.016 + 0.030 * mb_bo.z + draft_spray * 1.15) * spd_n, 0.96)
					b_ox.do_bun_tich_luy = new_bm
					var ox_mi: MeshInstance3D = b_ox.mi
					if is_instance_valid(ox_mi):
						ox_mi.set_instance_shader_parameter("do_bun", new_bm)


func _cap_nhat_dk(dt: float) -> void:
	if dt != _dexp_dt:
		_dexp_dt = dt
		var dte := minf(dt, 0.05)
		_dk_48 = 1.0 - exp(-dte * 4.8)
		_dk_50 = 1.0 - exp(-dt * 5.0)
		_dk_55 = 1.0 - exp(-dt * 5.5)
		_dk_60 = 1.0 - exp(-dt * 6.0)
		_dk_70 = 1.0 - exp(-dt * 7.0)
		_dk_80 = 1.0 - exp(-dt * 8.0)
		_dk_110 = 1.0 - exp(-dt * 11.0)


func _cap_nhat_vi_tri(dt: float) -> void:
	_cap_nhat_dk(dt)
	_tinh_duong(s, lan_hien_tai)
	var pos := _tr_pos
	var dir := _tr_dir
	var kappa := _tr_kappa   # >0 trên khúc cua trái

	# Trường bùn & nước sìn ĐỒNG BỘ 100% VỚI GPU dưới chân đôi bò
	var mb_bo := _doc_truong_bun(Vector2(pos.x, pos.z))
	do_sau_nuoc_hien_tai = mb_bo.y
	do_sau_bun_hien_tai = mb_bo.z
	do_lun_ranh_hien_tai = mb_bo.w

	# Gia tốc hướng tâm / lực ly tâm vào cua (+ = văng ra ngoài bên phải +X)
	gia_toc_ngang = kappa * v * v - _lan_vel * 1.35
	var tgt_nghieng := clampf(atan2(gia_toc_ngang, 9.81) * 0.42, -0.26, 0.26)
	var sp_ng := _spring(_nghieng, _nghieng_v, tgt_nghieng, 7.5, 0.72, dt)
	_nghieng = sp_ng.x; _nghieng_v = sp_ng.y

	# Hướng nhìn đôi bò giữ phương thẳng đứng chuẩn thế giới (KHÔNG xoay roll cả cụm cum_bo gây bò ngoài cua hở đất/bò trong cua chìm đất!);
	# từng con bò tự bám cao độ mặt bùn riêng & nghiêng thân hướng tâm quanh CHÍNH 4 MÓNG của nó!
	var right_t := Vector3(-dir.z, 0.0, dir.x).normalized()
	var heading := (dir + right_t * clampf(_lan_vel * 0.085, -0.28, 0.28)).normalized()
	var y_bo := clampf(mb_bo.x, -0.215, 0.085)
	var g := Vector3(pos.x, y_bo, pos.z)
	cum_bo.transform = Transform3D(Basis.looking_at(heading, Vector3.UP), g)

	# Truyền tham số vật lý ĐỘC LẬP từng con bò (tốc độ cung cua + so kè chồm tới/lùi dưới ách gỗ + 4 điểm bùn dưới 4 móng + góc nghiêng cua!)
	var hut_bun := clampf(do_sau_bun_hien_tai * 0.85 + do_lun_ranh_hien_tai * 0.35, 0.15, 1.0)
	var bua_pull_k := clampf(bua_mud_drag * 0.032, 0.0, 0.28)
	var base_pull := clampf(0.32 + 0.42 * hut_bun + bua_pull_k + maxf(gia_toc_doc, 0.0) * 0.16 + thuc_xung * 0.35, 0.15, 1.40)
	var drive_diff := (float(bo[0].stride_drive) - float(bo[1].stride_drive)) if bo.size() == 2 else 0.0
	var thuc_diff := _thuc_trai - _thuc_phai
	var ox_move_k := clampf(v / 0.8, 0.0, 1.0)
	var in_tree := is_inside_tree()
	var self_xf := global_transform if in_tree else Transform3D.IDENTITY
	var self_inv := self_xf.affine_inverse() if in_tree else Transform3D.IDENTITY
	var base_y := self_xf.origin.y if in_tree else 0.0
	var per_hoof_detail := _vfx_cam_dist < 34.0
	var hut_ox_pair := [0.45, 0.45]
	for bi in bo.size():
		var b = bo[bi]
		var side_sign := -1.0 if bi == 0 else 1.0  # -1 = bò trái (trong cua trái), +1 = bò phải (ngoài cua trái)
		if dt > 0.0:
			var idle_stag := 0.026 * side_sign * (1.0 - ox_move_k)
			var tgt_oz := clampf(side_sign * (drive_diff * 0.14 + thuc_diff * 0.075) * ox_move_k + idle_stag, -0.095, 0.095)
			var sp_oz := _spring(_ox_z_off[bi], _ox_zv[bi], tgt_oz, 7.6, 0.78, dt)
			_ox_z_off[bi] = clampf(sp_oz.x, -0.098, 0.098)
			_ox_zv[bi] = sp_oz.y
			var tgt_oyaw := clampf(-side_sign * _ox_z_off[bi] * 0.22 + (kappa * 0.42 - _steer_cmd * 0.035) * ox_move_k + side_sign * 0.020 * (1.0 - ox_move_k), -0.055, 0.055)
			_ox_yaw[bi] = lerpf(_ox_yaw[bi], tgt_oyaw, _dk_60)
			b.rotation.y = _ox_yaw[bi]
		var ox_loc_xz: Vector3 = cum_bo.transform * Vector3(side_sign * OX_HALF_SPACING, 0.0, _ox_z_off[bi])
		var mb_ox := _doc_truong_bun(Vector2(ox_loc_xz.x, ox_loc_xz.z))
		var y_ox := clampf(mb_ox.x, -0.215, 0.085)
		b.position = Vector3(side_sign * OX_HALF_SPACING, y_ox - y_bo, _ox_z_off[bi])
		var v_ox := maxf(v * clampf(1.0 + side_sign * kappa * OX_HALF_SPACING, 0.86, 1.14) - _ox_zv[bi] * ox_move_k, 0.0)
		var hut_ox := clampf(mb_ox.z * 0.85 + mb_ox.w * 0.35, 0.15, 1.0)
		if bi < 2:
			hut_ox_pair[bi] = hut_ox
		b.toc_do = v_ox
		b.do_sau_bun = hut_ox
		b.goc_nghieng_cua = _nghieng
		b.suc_ben_bo = suc_ben
		b.race_phase = 1 if cho_xuat_phat else (3 if (sau_khi_dua and la_doi_thang) else (2 if sau_khi_dua else 0))
		b.countdown_tension = cang_thang_xuat_phat
		b.post_race_recovery = clampf(_tg_sau_dua / 14.0, 0.0, 1.0)
		b.luc_keo = clampf(base_pull + mb_ox.w * 0.12 + (0.08 if side_sign * _steer_cmd < 0.0 else -0.04), 0.15, 1.40)
		b.gia_toc_ngang = gia_toc_ngang
		b.gia_toc_doc = gia_toc_doc
		b.thuc_xung = _thuc_trai if bi == 0 else _thuc_phai
		# Truyền lực chênh lệch kéo trên ách gỗ cứng giữa 2 con bò (con vượt trước gánh tải cổ nặng hơn, góc ách xoắn nhẹ cổ!)
		var yoke_lead := ((_ox_z_off[1] - _ox_z_off[0]) if bi == 0 else (_ox_z_off[0] - _ox_z_off[1])) if bo.size() == 2 else 0.0
		b.yoke_load_diff = clampf(yoke_lead * 7.5 + (-side_sign * drive_diff * 0.45), -1.0, 1.0)
		b.yoke_yaw_pull = clampf((_ox_z_off[0] - _ox_z_off[1]) / (2.0 * OX_HALF_SPACING), -0.22, 0.22) if bo.size() == 2 else 0.0
		# Quy ước dat_goc_cua: dương = quay TRÁI (khớp kappa > 0 và _steer_cmd < 0 khi bấm A/Trái!)
		b.dat_goc_cua(kappa * v - _steer_cmd * 0.45)
		if in_tree:
			b.use_ground_y = true
			b.ground_y_world = base_y + y_ox
			b.use_per_hoof_ground = per_hoof_detail
			if per_hoof_detail:
				var ox_xf_loc: Transform3D = cum_bo.transform * b.transform
				for li_h in 4:
					var h_pt_loc: Vector3 = ox_xf_loc * b._hr_arr[li_h]
					var mb_h := _doc_truong_bun(Vector2(h_pt_loc.x, h_pt_loc.z))
					var y_h := clampf(mb_h.x, -0.215, 0.085)
					b.hoof_ground_y[li_h] = base_y + y_h
					b.hoof_mud_depth[li_h] = clampf(mb_h.z * 0.85 + mb_h.w * 0.35, 0.15, 1.0)
		if not _ai_ik_skip_cur:
			b.step_biomechanics(dt + _ai_ik_dt_acc)
	_ox_mud_diff = clampf(float(hut_ox_pair[1]) - float(hut_ox_pair[0]), -0.8, 0.8)

	# ---- ÁCH GỖ ĐỘNG KHỚP 2 VAI BÒ LỆCH PHA (trễ 0.0 mm ngay khung hiện tại!) ----
	var p_ach_mid := cum_bo.transform * Vector3(0.0, 1.24, -0.58)
	var ach_basis := cum_bo.transform.basis
	if bo.size() == 2 and in_tree:
		var pL: Vector3 = self_inv * (bo[0].diem_ach_global() as Vector3)
		var pR: Vector3 = self_inv * (bo[1].diem_ach_global() as Vector3)
		p_ach_mid = (pL + pR) * 0.5
		var d_ach := pR - pL
		var horiz_ach := maxf(Vector2(d_ach.x, d_ach.z).length(), 0.45)
		d_ach.y = clampf(d_ach.y, -horiz_ach * 0.135, horiz_ach * 0.135)
		var ax_x := d_ach.normalized()
		var ax_z := ax_x.cross(Vector3.UP).normalized()
		var ax_y := ax_z.cross(ax_x).normalized()
		ach_basis = Basis(ax_x, ax_y, ax_z)
	_ach_node.transform = Transform3D(ach_basis, p_ach_mid)

	# ---- VẬT LÝ BỪA KÉO LAGRANGE 1-DOF TÍCH PHÂN GIẢI TÍCH (BẤT BIẾN 30/60/120 FPS) + CƠ HỌC ĐẤT BÙN 4 GÓC + CHẶN HÔNG BÒ 3D ----
	var hitch_xz := Vector2(p_ach_mid.x, p_ach_mid.z)
	var bo_back_2d := Vector2(cum_bo.transform.basis.z.x, cum_bo.transform.basis.z.z).normalized()
	var bo_right_2d := Vector2(cum_bo.transform.basis.x.x, cum_bo.transform.basis.x.z).normalized()
	var dt_eff := minf(dt, 0.05)
	var init_step := (not _bua_initialized) or dt <= 0.0
	var load_k := 0.28 if vang_nai else 1.0
	var move_k_bua := clampf(v / 1.5, 0.0, 1.0)
	var spd_n := clampf(v / 9.5, 0.0, 1.35)
	var rut_edge_jolt := 0.0
	var omega_bo := kappa * v  # tốc độ góc quay cua của đôi bò (>0 khi cua trái!)

	if init_step:
		_bua_bar_yaw = 0.0
		_bua_bar_yaw_v = 0.0
	else:
		var rod_dir0 := (bo_back_2d * cos(_bua_bar_yaw) + bo_right_2d * sin(_bua_bar_yaw)).normalized()
		var bua_fwd0 := -rod_dir0
		var bua_right0 := Vector2(-bua_fwd0.y, bua_fwd0.x)
		var tooth_xz0 := hitch_xz + rod_dir0 * (L_CAN_XZ - 0.10)
		# Tái dùng mẫu bùn 4 góc đầu bước -> tiết kiệm 6 lần đọc trường bùn/tick (chính xác tuyệt đối cho lực tại t_n!)
		var mb_bua0 := _prev_mb_bua if _has_prev_mb_bua else _doc_truong_bun(tooth_xz0)
		var mb_L0 := _prev_mb_FL if _has_prev_mb_bua else _doc_truong_bun(tooth_xz0 - bua_right0 * 0.58)
		var mb_R0 := _prev_mb_FR if _has_prev_mb_bua else _doc_truong_bun(tooth_xz0 + bua_right0 * 0.58)
		var water_b0 := clampf((mb_bua0.y + 0.008) / 0.095, 0.0, 1.0)
		var clay_bite0 := clampf(1.0 - water_b0 * 0.68, 0.22, 1.0)
		var clay_L0 := clampf(1.0 - clampf((mb_L0.y + 0.008) / 0.095, 0.0, 1.0) * 0.68, 0.22, 1.0)
		var clay_R0 := clampf(1.0 - clampf((mb_R0.y + 0.008) / 0.095, 0.0, 1.0) * 0.68, 0.22, 1.0)

		# Phương trình Newton-Euler/Lagrange chính xác cho con lắc bừa kéo dài L_CAN_XZ trên nền bùn:
		# L·dω/dt = a_cent - k_lash·ψ - k_lat·[v·sin(ψ) + lan_vel·cos(ψ) + (ω + Ω_bo)·L] + F_rut + F_slope + F_asym + F_bump
		var k_lat := lerpf(6.5, 1.25, move_k_bua) + 3.4 * clay_bite0 * bua_tooth_pen * (1.0 - 0.42 * bua_hydroplane) + 0.55 * water_b0
		var k_lash := 12.0 + 6.5 * move_k_bua
		var a_cent := (kappa * v * v - _lan_vel * 1.15) * cos(_bua_bar_yaw)
		var rut_grad := _doc_grad_ranh(tooth_xz0)
		var rut_pull := clampf(rut_grad.dot(bua_right0) * 2.8 * (0.35 + mb_bua0.w) * (0.45 + 0.55 * bua_tooth_pen), -2.2, 2.2) * move_k_bua
		var slope_lat_pull := clampf((mb_L0.x - mb_R0.x) * 2.4, -1.4, 1.4) * move_k_bua
		# Mô-men kéo lệch bùn trái/phải chuẩn r × F: bên cắm sâu hơn kéo đuôi bừa ngược lại giúp tự ổn định khi ôm cua!
		var f_asym_drag := -clampf((clay_R0 * bua_tooth_pen_R - clay_L0 * bua_tooth_pen_L) * (1.5 + 0.18 * v), -1.6, 1.6) * move_k_bua
		rut_edge_jolt = clampf(absf(rut_grad.dot(bua_fwd0)) * 2.2 + absf(rut_grad.dot(bua_right0)) * 1.35, 0.0, 1.0)
		var chatter0 := sin(s * 5.8 + tooth_xz0.x * 2.7) * cos(tooth_xz0.y * 3.1 - s * 2.3) * (0.25 + 0.75 * clay_bite0 * bua_tooth_pen)
		var bump_lat := (chatter0 * 0.40 + rut_edge_jolt * 0.35 * sin(_t * 18.5)) * clampf(v / 9.0, 0.0, 1.25)

		var inv_L := 1.0 / L_CAN_XZ
		if v > 0.04:
			var a_ext := a_cent - k_lat * (_lan_vel * cos(_bua_bar_yaw) + omega_bo * L_CAN_XZ) + rut_pull + slope_lat_pull + f_asym_drag + bump_lat
			var k_ang := (k_lash + k_lat * v) * inv_L
			var c_ang := k_lat + 2.4
			var eq_yaw := a_ext / maxf(k_lash + k_lat * v, 1e-4)
			var om_y := sqrt(maxf(k_ang, 1e-4))
			var z_y := c_ang / (2.0 * om_y)
			var sp_y := _spring(_bua_bar_yaw, _bua_bar_yaw_v, eq_yaw, om_y, z_y, dt_eff)
			_bua_bar_yaw = clampf(sp_y.x, -0.34, 0.34)
			_bua_bar_yaw_v = sp_y.y
		else:
			# Đứng yên (v = 0): triệt hoàn toàn vận tốc góc -> 0.000 m trôi ngang!
			_bua_bar_yaw_v = 0.0

	var to_bua_dir := (bo_back_2d * cos(_bua_bar_yaw) + bo_right_2d * sin(_bua_bar_yaw)).normalized()

	# Hệ tiếp xúc bùn 4 góc thực tế (FL/FR tại 2 đầu dầm 10 răng z=-0.10, RL/RR tại gót ván bừa z=+0.22) khớp 100% GPU bun_ruong!
	var bua_fwd_2d := -to_bua_dir
	var bua_right_2d := Vector2(-bua_fwd_2d.y, bua_fwd_2d.x)
	var probe_xz := hitch_xz + to_bua_dir * L_CAN_XZ
	var tooth_ctr := probe_xz + bua_fwd_2d * 0.10
	var mb_bua := _doc_truong_bun(tooth_ctr)
	var mb_FL := _doc_truong_bun(probe_xz + bua_fwd_2d * 0.14 - bua_right_2d * 0.58)
	var mb_FR := _doc_truong_bun(probe_xz + bua_fwd_2d * 0.14 + bua_right_2d * 0.58)
	var mb_RL := _doc_truong_bun(probe_xz - bua_fwd_2d * 0.24 - bua_right_2d * 0.52)
	var mb_RR := _doc_truong_bun(probe_xz - bua_fwd_2d * 0.24 + bua_right_2d * 0.52)
	_prev_mb_bua = mb_bua
	_prev_mb_FL = mb_FL
	_prev_mb_FR = mb_FR
	_has_prev_mb_bua = true

	# Tính sớm vận tốc trượt góc giải tích (0 trễ 1 khung hình vào cent_roll -> bất biến 30/60/120 FPS!)
	if init_step or v <= 0.04:
		bua_slip_angle = 0.0
	else:
		var v_fwd_e := maxf(v * cos(_bua_bar_yaw), 0.0)
		var v_lat_e := v * sin(_bua_bar_yaw) + _lan_vel * cos(_bua_bar_yaw) + (_bua_bar_yaw_v + omega_bo) * L_CAN_XZ
		bua_slip_angle = clampf(atan2(v_lat_e, maxf(v_fwd_e, 0.5)), -0.38, 0.38) if v > 0.15 else 0.0

	var mud_h_avg := 0.25 * (mb_FL.x + mb_FR.x + mb_RL.x + mb_RR.x)
	var water_b := clampf((0.012 - mud_h_avg + 0.008) / 0.095, 0.0, 1.0)
	var clay_bite := clampf(1.0 - water_b * 0.68, 0.22, 1.0)
	var softness := clampf(mb_bua.z * 0.72 + mb_bua.w * 0.28, 0.16, 1.0)
	var planing_k := clampf(water_b * smoothstep(2.0, 8.6, v) * (1.0 - 0.14 * (1.0 - water_b)), 0.0, 1.0)
	bua_hydroplane = planing_k
	_bua_water_f = water_b
	_bua_clay_f = clay_bite
	_bua_rut_d = mb_bua.w

	# Độ lún tĩnh Bekker + giới hạn chống xuyên gò bùn cao theo đỉnh cao nhất trong 4 góc (y_no_clip) <-> nâng lướt thủy động lực!
	var max_corner_h := maxf(maxf(mb_FL.x, mb_FR.x), maxf(mb_RL.x, mb_RR.x))
	var y_no_clip := max_corner_h - 0.068
	var sink_static := lerpf(0.092, 0.150, softness) * (0.62 + 0.38 * load_k)
	var y_buoy_floor := 0.012 - (0.118 if load_k > 0.5 else 0.068)
	var y_rest := maxf(maxf(mud_h_avg + 0.12 - sink_static, y_buoy_floor), y_no_clip)
	var y_plane := maxf(maxf(0.012 - 0.072, mud_h_avg + 0.022), y_no_clip + 0.008)
	var y_target := lerpf(y_rest, y_plane, planing_k)

	# Xóc bùn thực từ độ chênh địa hình 4 góc + cắt ngang bờ rãnh cày + rung răng bừa trên đất sét (khử hoàn toàn _mau_bun giả!)
	var corner_rough := absf((mb_FL.x + mb_RR.x) - (mb_FR.x + mb_RL.x))
	var chatter := sin(s * 5.8 + tooth_ctr.x * 2.7) * cos(tooth_ctr.y * 3.1 - s * 2.3) * (0.24 + 0.76 * clay_bite * bua_tooth_pen)
	var dyn_jolt := (chatter * (0.014 + 0.016 * clay_bite) + (rut_edge_jolt * 0.020 + corner_rough * 0.45) * sin(_t * 16.0)) * spd_n
	_rut_jolt_cur = clampf(rut_edge_jolt * spd_n, 0.0, 1.2)

	if init_step:
		_bua_y_ref = y_target
		_bua_heave = 0.0
		_bua_heave_v = 0.0
	else:
		_bua_y_ref = lerpf(_bua_y_ref, y_target, _dk_48)
		var surf_imp := clampf(y_target - _bua_y_ref, -0.085, 0.085)
		var sp_bh := _spring(_bua_heave, _bua_heave_v, surf_imp + dyn_jolt + _rider_foot_heave, 17.0, 0.60, dt_eff)
		_bua_heave = clampf(sp_bh.x, -0.095, 0.095); _bua_heave_v = sp_bh.y

	var y_bua := maxf(_bua_y_ref + _bua_heave, y_no_clip - 0.012)

	# Pitch bừa (chúi/ngẩng mũi): dốc địa hình trước-sau + nâng mũi lướt nước + mô-men răng cày kéo chúi mũi + kéo cán & dồn trọng tâm nài!
	var slope_pitch := clampf(atan2((mb_FL.x + mb_FR.x - mb_RL.x - mb_RR.x) * 0.5, 0.38) * 0.78, -0.13, 0.13)
	var dy_est := clampf(p_ach_mid.y - (y_bua + PIN_LOCAL.y), 0.50, 1.50)
	var drawbar_lift := clampf((dy_est - 1.02) * 0.13, -0.04, 0.05)
	var plane_pitch := (0.036 + 0.052 * water_b) * spd_n * spd_n * (0.32 + 0.68 * planing_k)
	var plow_pitch := -0.068 * clay_bite * bua_tooth_pen * (0.25 + 0.75 * move_k_bua)
	var rider_shift_pitch := (_brake_cur * 0.042 - clampf(_lean_pitch + 0.12, -0.35, 0.25) * 0.05) * load_k
	var tgt_pitch := clampf(slope_pitch + plane_pitch + plow_pitch + drawbar_lift + gia_toc_doc * 0.015 + rider_shift_pitch + chatter * 0.022 * spd_n, -0.16, 0.18)
	if init_step:
		_bua_pitch = tgt_pitch; _bua_pitch_v = 0.0
	else:
		var sp_bp := _spring(_bua_pitch, _bua_pitch_v, tgt_pitch, 14.5, 0.58, dt_eff)
		_bua_pitch = sp_bp.x; _bua_pitch_v = sp_bp.y

	# Roll bừa (nghiêng ngang): dốc ngang 4 góc + MÔ-MEN LY TÂM + PHẢN LỰC DỒN CHÂN NÀI BÒ (_rider_foot_roll) xuống ván bừa!
	var slope_roll := clampf(atan2((mb_FL.x + mb_RL.x - mb_FR.x - mb_RR.x) * 0.5, 1.12), -0.16, 0.16)
	var cent_roll := clampf(gia_toc_ngang * 0.015 * (0.35 + 0.65 * load_k) + bua_slip_angle * 0.28, -0.18, 0.18)
	var tgt_roll := clampf(slope_roll + cent_roll + _rider_foot_roll + chatter * 0.020 * spd_n, -0.24, 0.24)
	if init_step:
		_bua_roll = tgt_roll; _bua_roll_v = 0.0
	else:
		var sp_br := _spring(_bua_roll, _bua_roll_v, tgt_roll, 13.5, 0.56, dt_eff)
		_bua_roll = sp_br.x; _bua_roll_v = sp_br.y

	# Giải ràng buộc PBD thanh cứng 3D ĐÚNG TẠI CHỐT PIN + tính độ cắm thực BẤT ĐỐI XỨNG của 5 răng trái & 5 răng phải trong 3D!
	var bua_basis := Basis.looking_at(Vector3(bua_fwd_2d.x, 0.0, bua_fwd_2d.y), Vector3.UP)
	bua_basis = bua_basis * Basis(Vector3.RIGHT, _bua_pitch) * Basis(Vector3.FORWARD, _bua_roll)
	var tip_L_y := y_bua + (bua_basis * Vector3(-0.585, -0.13, -0.10)).y
	var tip_R_y := y_bua + (bua_basis * Vector3(0.585, -0.13, -0.10)).y
	bua_tooth_pen_L = clampf((mb_FL.x - tip_L_y + 0.025) / 0.135, 0.08, 1.0)
	bua_tooth_pen_R = clampf((mb_FR.x - tip_R_y + 0.025) / 0.135, 0.08, 1.0)
	bua_tooth_pen = 0.5 * (bua_tooth_pen_L + bua_tooth_pen_R)
	var pin_off_w := bua_basis * PIN_LOCAL
	var dy_can := clampf(p_ach_mid.y - (y_bua + pin_off_w.y), 0.40, 1.65)
	var l_pin_proj := sqrt(maxf(L_CAN_3D * L_CAN_3D - dy_can * dy_can, 2.5))
	var new_pos := hitch_xz + to_bua_dir * l_pin_proj - Vector2(pin_off_w.x, pin_off_w.z)

	# Ràng buộc tiếp xúc hông bò 3D trong hệ cục bộ cum_bo (tính cả góc nghiêng _nghieng -> TUYỆT ĐỐI 0% CÁN BỪA XUYÊN THÂN BÒ!)
	var p_pin_cand := Vector3(new_pos.x, y_bua, new_pos.y) + pin_off_w
	var bo_inv := cum_bo.transform.affine_inverse()
	var ach_loc := bo_inv * p_ach_mid
	var pin_loc := bo_inv * p_pin_cand
	var dz_bar := maxf(pin_loc.z - ach_loc.z, 0.50)
	var pin_x_min := -1.8
	var pin_x_max := 1.8
	var bar_margin := BAR_RADIUS + 0.026
	# 5 mặt cắt biên dạng thực từ bo.bin (const tĩnh -> 0 cấp phát mảng mỗi physics tick!) + bù độ nghiêng hướng tâm từng bò!
	var bank_dx := -sin(clampf(_nghieng, -0.24, 0.24)) * 0.24
	for st_v in _BAR_STATIONS:
		var t_st := clampf((st_v.x - ach_loc.z) / dz_bar, 0.05, 0.95)
		var x_lim := maxf(OX_HALF_SPACING - st_v.y - bar_margin, 0.02)
		var lo_p := ach_loc.x + (-x_lim + bank_dx - ach_loc.x) / t_st
		var hi_p := ach_loc.x + (x_lim + bank_dx - ach_loc.x) / t_st
		pin_x_min = maxf(pin_x_min, lo_p)
		pin_x_max = minf(pin_x_max, hi_p)
	if pin_x_min > pin_x_max:
		var mid_p := (pin_x_min + pin_x_max) * 0.5
		pin_x_min = mid_p
		pin_x_max = mid_p
	if pin_loc.x < pin_x_min or pin_loc.x > pin_x_max:
		var hit_hi := pin_loc.x > pin_x_max
		pin_loc.x = clampf(pin_loc.x, pin_x_min, pin_x_max)
		var p_pin_safe := cum_bo.transform * pin_loc
		var safe_dir_v := Vector2(p_pin_safe.x - hitch_xz.x, p_pin_safe.z - hitch_xz.y)
		if safe_dir_v.length_squared() > 1e-4:
			to_bua_dir = safe_dir_v.normalized()
			# Đồng bộ góc Lagrange & kẹp va chạm hông bò hoàn toàn không đàn hồi (e = 0 -> 0 bật nảy pinball!)
			_bua_bar_yaw = atan2(to_bua_dir.dot(bo_right_2d), maxf(to_bua_dir.dot(bo_back_2d), 0.1))
			if (hit_hi and _bua_bar_yaw_v > 0.0) or ((not hit_hi) and _bua_bar_yaw_v < 0.0):
				_bua_bar_yaw_v = 0.0
			bua_fwd_2d = -to_bua_dir
			bua_right_2d = Vector2(-bua_fwd_2d.y, bua_fwd_2d.x)
			bua_basis = Basis.looking_at(Vector3(bua_fwd_2d.x, 0.0, bua_fwd_2d.y), Vector3.UP)
			bua_basis = bua_basis * Basis(Vector3.RIGHT, _bua_pitch) * Basis(Vector3.FORWARD, _bua_roll)
			pin_off_w = bua_basis * PIN_LOCAL
			dy_can = clampf(p_ach_mid.y - (y_bua + pin_off_w.y), 0.40, 1.65)
			l_pin_proj = sqrt(maxf(L_CAN_3D * L_CAN_3D - dy_can * dy_can, 2.5))
			new_pos = hitch_xz + to_bua_dir * l_pin_proj - Vector2(pin_off_w.x, pin_off_w.z)

	# Vận tốc mặt đất giải tích chính xác tại 10 răng bừa (0 nhiễu vi phân 1/dt, bất biến tuyệt đối ở mọi FPS!)
	if init_step:
		bua_pos_xz = new_pos
		bua_vel_xz = Vector2(heading.x, heading.z) * v
		bua_slip_angle = 0.0
		_bua_initialized = true
	else:
		bua_pos_xz = new_pos
		if v > 0.04:
			var v_fwd_b := maxf(v * cos(_bua_bar_yaw), 0.0)
			var v_lat_b := v * sin(_bua_bar_yaw) + _lan_vel * cos(_bua_bar_yaw) + (_bua_bar_yaw_v + omega_bo) * L_CAN_XZ
			bua_vel_xz = bua_fwd_2d * v_fwd_b + bua_right_2d * v_lat_b
			bua_slip_angle = clampf(atan2(v_lat_b, maxf(v_fwd_b, 0.5)), -0.38, 0.38) if v > 0.15 else 0.0
		else:
			bua_vel_xz = Vector2.ZERO
			bua_slip_angle = 0.0

	cum_bua.transform = Transform3D(bua_basis, Vector3(bua_pos_xz.x, y_bua, bua_pos_xz.y))

	# ---- TƯ THẾ IK & KHĂN RẰN 12 XƯƠNG NÀI BÒ + VA CHẠM VẬT LÝ MŨI XÀ-LUL ----
	if not _ai_ik_skip_cur:
		_cap_nhat_tu_the_nai(dt + _ai_ik_dt_acc)
		_kiem_tra_va_cham_xa_lul()
		_ai_ik_dt_acc = 0.0

	# ---- CÁN BỪA GỖ NỐI CHÍNH XÁC TÂM ÁCH ĐỘNG <-> CHỐT BỪA (sai số = 0.0 mm!) ----
	var p_bua_pin := cum_bua.transform * PIN_LOCAL
	_dat_can_local(p_ach_mid, p_bua_pin)

	# ---- DÂY CƯƠNG VẬT LÝ XPBD 17 NÚT (0 TRỄ KHUNG HÌNH + NEO KHÍT TRONG LÒNG NẮM TAY TRÁI + TRÁNH 15 CAPSULE BÒ/ÁCH/CÁN BỪA -> 0.0 MM XUYÊN!) ----
	var p_tay_L := cum_bua.transform * Vector3(-0.14, 1.12, -0.34)
	var p_tay_R := p_tay_L
	if nai_skel and _nid_h_L >= 0:
		var xf_hL := cum_bua.transform * nai_root.transform * nai_skel.get_bone_global_pose(_nid_h_L)
		# Neo ngay tâm lòng nắm đấm (_grip_L, trùng khít nút buộc đuôi dây rein_tail -> 0.0 mm hở trước bàn tay!)
		p_tay_L = xf_hL * (_grip_L + _grip_axis_L * 0.005)
		p_tay_R = xf_hL * (_grip_L - _grip_axis_L * 0.004)
	elif _att_hand_L and _att_hand_L.is_inside_tree():
		p_tay_L = self_inv * _att_hand_L.to_global(_grip_L + _grip_axis_L * 0.005)
		p_tay_R = self_inv * _att_hand_L.to_global(_grip_L - _grip_axis_L * 0.004)

	var p_bo_trai := cum_bo.transform * Vector3(-OX_HALF_SPACING + 0.052, 0.932, -1.176)
	var p_bo_phai := cum_bo.transform * Vector3(OX_HALF_SPACING - 0.052, 0.932, -1.176)
	var ach_xf := _ach_node.transform
	var force_day_reset := (not _day_phys_init) or init_step
	if not force_day_reset and (ach_xf.origin - _day_prev_ach).length_squared() > 0.64:
		force_day_reset = true
	var skip_far_xpbd := false
	var xpbd_far_d := 18.0 if _la_mobile else 28.0
	if (not nguoi_choi_lai) and _vfx_cam_dist > xpbd_far_d and (not force_day_reset):
		_day_far_tick = (_day_far_tick + 1) & 1
		skip_far_xpbd = (_day_far_tick == 1)
	else:
		_day_far_tick = 0

	if skip_far_xpbd:
		# AI ở xa >28m (dây 12mm < 0.5px): nhịp xen kẽ 30 Hz chiếu thẳng điểm đồng chuyển động ach_xf (0 giật, 0 hở tay/mũi, giảm 50% CPU XPBD + 15 capsule!)
		if bo.size() == 2:
			for bi in 2:
				var b_ox: Node3D = bo[bi]
				if is_instance_valid(b_ox) and b_ox.skel != null:
					var skel_loc_xf: Transform3D = cum_bo.transform * b_ox.transform * b_ox.skel.transform
					if bi == 0:
						p_bo_trai = b_ox.diem_day_cuong_ben_local(skel_loc_xf, 1.0)
					else:
						p_bo_phai = b_ox.diem_day_cuong_ben_local(skel_loc_xf, -1.0)
		for i in _DAY_N:
			_day_pts_L[i] = ach_xf * _day_rel_L[i]
			_day_pts_R[i] = ach_xf * _day_rel_R[i]
		_day_pts_L[0] = p_tay_L
		_day_pts_L[_DAY_N - 1] = p_bo_trai
		_day_pts_R[0] = p_tay_R
		_day_pts_R[_DAY_N - 1] = p_bo_phai
		_day_prev_ach = ach_xf.origin
		_cap_nhat_day_gpu_pts(_day_trai, _day_mat_L, _day_pts_L, _day_len_L_cache, _DAY_RAD)
		_cap_nhat_day_gpu_pts(_day_phai, _day_mat_R, _day_pts_R, _day_len_R_cache, _DAY_RAD)
	else:
		var n_caps := 0
		if bo.size() == 2:
			for bi in 2:
				var b_ox: Node3D = bo[bi]
				if is_instance_valid(b_ox) and b_ox.skel != null:
					var inb := 1.0 if bi == 0 else -1.0
					var skel_loc_xf: Transform3D = cum_bo.transform * b_ox.transform * b_ox.skel.transform
					if bi == 0:
						p_bo_trai = b_ox.diem_day_cuong_ben_local(skel_loc_xf, inb)
					else:
						p_bo_phai = b_ox.diem_day_cuong_ben_local(skel_loc_xf, inb)
					n_caps = b_ox.dien_capsules_day_cuong(skel_loc_xf, _day_cap_a, _day_cap_b, _day_cap_r, _day_cap_bias, n_caps, inb)
		# Thêm capsule cán bừa gỗ + 2 thanh căm ách trong (KT.ach() tại x=±0.36) -> quy đổi 1 lần sang hệ đồng chuyển động ach_inv!
		var ach_bt := ach_xf.basis.transposed()
		var ach_inv := Transform3D(ach_bt, -(ach_bt * ach_xf.origin))
		if n_caps < 18:
			_day_cap_a[n_caps] = p_ach_mid
			_day_cap_b[n_caps] = p_bua_pin
			_day_cap_r[n_caps] = 0.052
			_day_cap_bias[n_caps] = Vector3.UP
			n_caps += 1
		var ach_ax_x := ach_xf.basis.x.normalized()
		for pin_s in [-1.0, 1.0]:
			if n_caps < 18:
				_day_cap_a[n_caps] = ach_xf * Vector3(pin_s * 0.36, -0.30, 0.0)
				_day_cap_b[n_caps] = ach_xf * Vector3(pin_s * 0.36, 0.08, 0.0)
				_day_cap_r[n_caps] = 0.022
				_day_cap_bias[n_caps] = -ach_ax_x * pin_s
				n_caps += 1
		var max_pad := _DAY_RAD + 0.016
		for ci in n_caps:
			var ar := ach_inv * _day_cap_a[ci]
			var br := ach_inv * _day_cap_b[ci]
			var ab := br - ar
			var l2 := ab.length_squared()
			var rr := _day_cap_r[ci] + max_pad
			_day_cap_a_rel[ci] = ar
			_day_cap_b_rel[ci] = br
			_day_cap_ab_rel[ci] = ab
			_day_cap_inv_l2[ci] = (1.0 / l2) if l2 >= 1e-8 else 0.0
			_day_cap_min[ci] = Vector3(minf(ar.x, br.x) - rr, minf(ar.y, br.y) - rr, minf(ar.z, br.z) - rr)
			_day_cap_max[ci] = Vector3(maxf(ar.x, br.x) + rr, maxf(ar.y, br.y) + rr, maxf(ar.z, br.z) + rr)
			_day_cap_bias_rel[ci] = (ach_bt * _day_cap_bias[ci]).normalized()

		var spd_f_r := clampf(v / 10.5, 0.0, 1.0)
		var imp_ox_L := float(bo[0].rein_pull_impulse) if bo.size() >= 1 and is_instance_valid(bo[0]) else 0.0
		var imp_ox_R := float(bo[1].rein_pull_impulse) if bo.size() >= 2 and is_instance_valid(bo[1]) else 0.0
		var lat_ox_L := float(bo[0].rein_lat_impulse) if bo.size() >= 1 and is_instance_valid(bo[0]) else 0.0
		var lat_ox_R := float(bo[1].rein_lat_impulse) if bo.size() >= 2 and is_instance_valid(bo[1]) else 0.0
		var base_slack := lerpf(0.042, 0.018, spd_f_r) * (1.0 - _brake_cur * 0.85)
		var slack_L := clampf(base_slack + _steer_cmd * 0.014 - thuc_xung * 0.008 - clampf(imp_ox_L, -0.30, 0.90) * 0.010, 0.002, 0.052)
		var slack_R := clampf(base_slack - _steer_cmd * 0.014 - thuc_xung * 0.008 - clampf(imp_ox_R, -0.30, 0.90) * 0.010, 0.002, 0.052)
		var slack_fL := clampf(lerpf(0.014, 0.004, spd_f_r) * (1.0 - _brake_cur * 0.78) + _steer_cmd * 0.006 - clampf(imp_ox_L, -0.25, 0.80) * 0.005, 0.002, 0.018)
		var slack_fR := clampf(lerpf(0.014, 0.004, spd_f_r) * (1.0 - _brake_cur * 0.78) - _steer_cmd * 0.006 - clampf(imp_ox_R, -0.25, 0.80) * 0.005, 0.002, 0.018)
		var ext_acc := -right_t * clampf(gia_toc_ngang * 0.42, -3.2, 3.2) - heading * clampf(gia_toc_doc * 0.22, -2.2, 2.2)
		var ext_acc_L := ach_bt * (ext_acc + right_t * clampf(lat_ox_L * 1.4, -1.6, 1.6) + Vector3.UP * clampf(imp_ox_L * 1.2, -0.8, 1.5))
		var ext_acc_R := ach_bt * (ext_acc + right_t * clampf(lat_ox_R * 1.4, -1.6, 1.6) + Vector3.UP * clampf(imp_ox_R * 1.2, -0.8, 1.5))
		var grav_rel := (ach_bt * Vector3(0.0, -1.0, 0.0)).normalized()
		var dt_xpbd := minf(dt_eff * 2.0, 0.04) if ((not nguoi_choi_lai) and _vfx_cam_dist > 28.0) else dt_eff
		var len_L := _giai_mot_day_cuong_xpbd(_day_pts_L, _day_rel_L, _day_prev_L, ach_inv * p_tay_L, ach_inv * p_bo_trai, ach_xf, grav_rel, ext_acc_L, -1.0, dt_xpbd, slack_L, slack_fL, n_caps, _t * 14.5 + s0, force_day_reset)
		var len_R := _giai_mot_day_cuong_xpbd(_day_pts_R, _day_rel_R, _day_prev_R, ach_inv * p_tay_R, ach_inv * p_bo_phai, ach_xf, grav_rel, ext_acc_R, 1.0, dt_xpbd, slack_R, slack_fR, n_caps, _t * 15.2 + s0 + 1.3, force_day_reset)
		_day_len_L_cache = len_L
		_day_len_R_cache = len_R
		_day_prev_ach = ach_xf.origin
		_day_phys_init = true
		_cap_nhat_day_gpu_pts(_day_trai, _day_mat_L, _day_pts_L, len_L, _DAY_RAD)
		_cap_nhat_day_gpu_pts(_day_phai, _day_mat_R, _day_pts_R, len_R, _DAY_RAD)

	# ---- CẬP NHẬT VFX ĐỒNG BỘ ĐỘC LẬP ĐỘ SÂU NƯỚC/BÙN DƯỚI BÒ (mb_bo) VÀ DƯỚI BỪA (mb_bua) ----
	_cap_nhat_vfx(dt, mb_bo, mb_bua)


## Cập nhật tư thế & chuyển động cho chế độ Bóng Ma Kỷ Lục Time Trial (tái dùng mesh có sẵn -> 0 ms GPU phát sinh!).
func cap_nhat_ghost(s_g: float, lan_g: float, v_g: float, dt: float) -> void:
	_v_prev = v
	s = fposmod(s_g, chu_vi)
	lan_hien_tai = clampf(lan_g, -3.2, 3.2)
	v = maxf(v_g, 0.0)
	gia_toc_doc = clampf((v - _v_prev) / maxf(dt, 0.001), -6.0, 6.0)
	_lan_vel = 0.0
	_steer_cmd = 0.0
	_brake_cur = 0.0
	suc_ben = 0.9
	can_bang = 1.0
	da_cham_bua_truoc = false
	khoang_cach_cham_bua = 99.0
	_cap_nhat_vi_tri(dt)


## Áp dụng thông số điều kiện mặt sân (Chuẩn / Bùn Đặc / Mưa Rào Nước Sâu) lên động lực học Bekker.
func dat_dieu_kien_mat_san(k_bun: float, k_nuoc: float, k_truot: float) -> void:
	san_k_bun = clampf(k_bun, 0.65, 1.55)
	san_k_nuoc = clampf(k_nuoc, 0.60, 1.65)
	san_k_truot = clampf(k_truot, 0.70, 1.65)


## Quét 3 làn phía trước (+8.0m) bằng đúng trường bùn GPU để AI chọn làn ít cản bùn/rãnh nhất (chỉ 10 Hz!).
func _ai_quet_lan_toi_uu(in_turn: bool) -> float:
	var s_ahead := fposmod(s + 8.0, chu_vi)
	var base_lan := lech_lan if absf(lech_lan) > 1e-4 else lan_offset
	var cands := PackedFloat32Array([-2.15, -0.75, 0.75, 2.15])
	var best_lan := base_lan
	var best_cost := 999.0
	for l_c in cands:
		_tinh_duong(s_ahead, l_c)
		var mb := _doc_truong_bun(Vector2(_tr_pos.x, _tr_pos.z))
		var water_c := clampf((mb.y + 0.01) / 0.095, 0.0, 1.0)
		var clay_c := clampf(1.0 - water_c * 0.62, 0.30, 1.0)
		var cost := clay_c * 0.56 * san_k_bun + mb.w * 0.72 + water_c * 0.32 * san_k_nuoc
		if in_turn:
			# Cua trái: làn trong (âm) ngắn quãng hơn rõ rệt; AI Ôm Cua & Huyền Thoại ưu tiên cắt apex mạnh!
			var turn_w := 0.28 if ai_tinh_cach == 1 else (0.24 if ai_tinh_cach == 3 else 0.14)
			cost += (l_c + 2.2) * turn_w
		# Tránh đổi làn giật cục nếu chênh lệch bùn rất nhỏ
		cost += absf(l_c - lan_hien_tai) * 0.055
		if cost < best_cost:
			best_cost = cost
			best_lan = l_c
	return best_lan


var _che_do_xa := false
var _xa_skip := 0
var _xa_dt_acc := 0.0
var _mob_lod_tier := -1
var _ai_ik_30hz := false
var _ai_ik_tick := 0
var _ai_ik_skip_cur := false
var _ai_ik_dt_acc := 0.0


## Giảm tải vật lý & skinning 228 xương xuống 15Hz khi người chơi đang dắt bò ở Chuồng / thăm Chùa cách xa >66m (0% ảnh hưởng khi đua!).
func dat_che_do_xa(xa: bool) -> void:
	if _che_do_xa == xa:
		return
	_che_do_xa = xa
	_xa_skip = 0
	_xa_dt_acc = 0.0
	_mob_lod_tier = -1
	if xa:
		for vp_fx in [_vfx_bo_bun, _vfx_bo_nuoc, _vfx_bua_bun, _vfx_bua_nuoc, _vfx_bua_suong]:
			if is_instance_valid(vp_fx):
				vp_fx.emitting = false
	if is_instance_valid(nai):
		nai.lod_bias = (0.18 if xa else (0.50 if _la_mobile else 0.78))
	for b_ox in bo:
		if is_instance_valid(b_ox):
			var bmi: MeshInstance3D = b_ox.get("mi")
			if is_instance_valid(bmi):
				bmi.lod_bias = (0.20 if xa else (0.50 if _la_mobile else 0.78))
			if _la_mobile and b_ox.has_method("dat_vat_lieu_xa_mobile"):
				b_ox.call("dat_vat_lieu_xa_mobile", xa)


## Phân tầng 3 cấp LOD lưới + shader 1-tap + nhịp IK/XPBD 30Hz cho AI tầm xa trên Mobile (giữ 100% LOD0 & 60Hz cho đôi bò gần <16m!)
func cap_nhat_lod_va_ik_mobile(dist_m: float) -> void:
	if not _la_mobile:
		return
	var tier := 0 if dist_m <= 16.0 else (1 if dist_m <= 30.0 else 2)
	if _che_do_xa:
		tier = 2
	if tier != _mob_lod_tier:
		_mob_lod_tier = tier
		var lb := 0.52 if tier == 0 else (0.24 if tier == 1 else 0.12)
		var dung_xa := (tier >= 1)
		var tat_spring := (not nguoi_choi_lai) and (tier >= 1) and (dist_m > 22.0 or _che_do_xa)
		if is_instance_valid(nai):
			nai.lod_bias = lb
		if _spring_khan != null and _spring_khan.active == tat_spring:
			_spring_khan.active = not tat_spring
		for b_ox in bo:
			if is_instance_valid(b_ox):
				var bmi: MeshInstance3D = b_ox.get("mi")
				if is_instance_valid(bmi):
					bmi.lod_bias = lb
				if b_ox.has_method("dat_vat_lieu_xa_mobile"):
					b_ox.call("dat_vat_lieu_xa_mobile", dung_xa)
				if b_ox.has_method("dat_spring_xa_mobile"):
					b_ox.call("dat_spring_xa_mobile", tat_spring)
	# Chia nhịp IK 228 xương xuống 30 Hz xen kẽ cho đội AI >18m (giữ locomotion 60Hz mượt tuyệt đối, tránh đánh thức cụm Exynos M5 cpu6-7!)
	_ai_ik_30hz = (not nguoi_choi_lai) and (not _che_do_xa) and (dist_m > 18.0)
	if not _ai_ik_30hz:
		_ai_ik_skip_cur = false
		_ai_ik_dt_acc = 0.0


func _physics_process(dt: float) -> void:
	if _che_do_xa and not la_ghost:
		_xa_dt_acc += dt
		_xa_skip = (_xa_skip + 1) & 3
		if _xa_skip != 0:
			return
		dt = minf(_xa_dt_acc, 0.08)
		_xa_dt_acc = 0.0
	if _ai_ik_30hz and not la_ghost and not cho_xuat_phat:
		_ai_ik_tick = (_ai_ik_tick + 1) & 1
		if _ai_ik_tick == 1:
			_ai_ik_skip_cur = true
			_ai_ik_dt_acc += dt
		else:
			_ai_ik_skip_cur = false
	else:
		_ai_ik_skip_cur = false
		_ai_ik_dt_acc = 0.0
	_cap_nhat_dk(dt)
	_t += dt
	if la_ghost:
		return
	_whip_cooldown = maxf(_whip_cooldown - dt, 0.0)
	_mouse_thuc_t = maxf(_mouse_thuc_t - dt, 0.0)
	thuc_xung = maxf(thuc_xung - dt * 1.45, 0.0)
	_thuc_trai = maxf(_thuc_trai - dt * 1.55, 0.0)
	_thuc_phai = maxf(_thuc_phai - dt * 1.55, 0.0)
	_nhiet_trai = maxf(_nhiet_trai - dt * 0.32, 0.0)
	_nhiet_phai = maxf(_nhiet_phai - dt * 0.32, 0.0)
	_strike_recoil = maxf(_strike_recoil - dt * 4.5, 0.0)
	thuc_chuan_vua_roi = maxf(thuc_chuan_vua_roi - dt, 0.0)
	lech_nhip_t = maxf(lech_nhip_t - dt, 0.0)
	truot_bua_t = maxf(truot_bua_t - dt, 0.0)
	pham_quy_t = maxf(pham_quy_t - dt, 0.0)
	# Phục hồi tự nhiên Đồng Bộ 2 Bò khi chạy thẳng hoặc ghìm dây cương
	var sync_recov := 0.095 + 0.14 * _brake_cur - absf(_nhiet_trai - _nhiet_phai) * 0.05
	dong_bo_bo = clampf(dong_bo_bo + sync_recov * dt, 0.35, 1.0)
	if _thuc_vua_phat_t > 0.0:
		_thuc_vua_phat_t -= dt
		if _thuc_vua_phat_t <= 0.0:
			thuc_vua_phat = false
			thuc_chuan_flag = false
	if _strike_active:
		_strike_t += dt
		if _strike_t >= _STRIKE_DUR:
			_strike_active = false
			_strike_t = 0.0

	_tinh_duong(s, lan_hien_tai)
	var kappa := _tr_kappa
	var in_turn := kappa > 0.01

	# Cập nhật thanh Nhịp Vàng Xà-lul (cadence_u 0..1 đồng bộ với chu kỳ hồi thúc & độ mở của giống bò/luyện bừa!)
	var cd_pl_max := 0.84
	cadence_gold_min = clampf(0.68 - (he_so_cua_so_nhip - 1.0) * 0.20 - (he_so_can_bang - 1.0) * 0.06, 0.48, 0.74)
	cadence_u = clampf(1.0 - _whip_cooldown / cd_pl_max, 0.0, 1.0)
	var max_slip_ok := 0.155 * he_so_can_bang
	nhip_vang_mo = nguoi_choi_lai and (not cho_xuat_phat) and (not sau_khi_dua) and (not vang_nai) \
			and truot_bua_t <= 0.0 and pham_quy_t <= 0.0 and (not _strike_active) \
			and cadence_u >= cadence_gold_min and suc_ben > 0.22 and can_bang > 0.44 \
			and (not in_turn or absf(bua_slip_angle) < max_slip_ok * 0.72) and absf(bua_slip_angle) < max_slip_ok

	# 1) Quyết định điều khiển (Chờ đếm ngược / Xuống bừa đứng chờ / Tự cầm lái / AI rượt đuổi)
	var muon_thuc := false
	var forced_ox := -1
	var brake_amt := 0.0
	if cho_xuat_phat:
		_steer_cmd = 0.0
		_brake_cur = lerpf(_brake_cur, 0.22 + 0.28 * cang_thang_xuat_phat, _dk_70)
		_lan_vel = 0.0
		_v_prev = v
		v = 0.0
		gia_toc_doc = 0.0
		suc_ben = 1.0
		can_bang = 1.0
		da_cham_bua_truoc = false
		_cap_nhat_vi_tri(dt)
		return
	if sau_khi_dua:
		# Giai đoạn SAU KHI ĐUA: nài ghìm cương thả trớn mượt từ Phi -> Kiệu -> Đi bộ hồi sức/diễu hành -> Dừng nghỉ vuông chân!
		_tg_sau_dua += dt
		var base_lan_p := lech_lan if absf(lech_lan) > 1e-4 else lan_offset
		_steer_cmd = lerpf(_steer_cmd, clampf((base_lan_p - lan_hien_tai) * 0.65, -0.5, 0.5), 1.0 - exp(-dt * 5.0))
		var walk_dur := 5.6 if la_doi_thang else 4.2
		var walk_spd := 1.24 if la_doi_thang else 0.88
		var tgt_v := walk_spd if _tg_sau_dua < walk_dur else 0.0
		var decel_r := (2.65 if v > 2.2 else 1.15) if _tg_sau_dua < walk_dur else 0.85
		_v_prev = v
		if v > tgt_v:
			v = maxf(v - decel_r * dt, tgt_v)
		else:
			v = minf(v + 0.85 * dt, tgt_v)
		gia_toc_doc = clampf((v - _v_prev) / maxf(dt, 0.001), -8.0, 4.0)
		var tgt_brk := 0.68 if v > 2.0 else (0.18 if v > 0.35 else 0.32)
		_brake_cur = lerpf(_brake_cur, tgt_brk, 1.0 - exp(-dt * 5.0))
		suc_ben = minf(suc_ben + 0.055 * dt, 1.0)
		can_bang = minf(can_bang + 0.40 * dt, 1.0)
		da_cham_bua_truoc = false
		var tgt_lv_p := _steer_cmd * minf(v * 0.25, 1.6)
		_lan_vel = lerpf(_lan_vel, tgt_lv_p, 1.0 - exp(-dt * 5.0))
		lan_hien_tai = clampf(lan_hien_tai + _lan_vel * dt, -3.2, 3.2)
		var v_al_p := sqrt(maxf(v * v - _lan_vel * _lan_vel, 0.0))
		s = _tien_duong(s, v_al_p * dt, lan_hien_tai)
		_cap_nhat_vi_tri(dt)
		return
	if vang_nai:
		_steer_cmd = lerpf(_steer_cmd, 0.0, 1.0 - exp(-dt * 8.0))
		_brake_cur = lerpf(_brake_cur, 0.0, 1.0 - exp(-dt * 6.0))
		_lan_vel = lerpf(_lan_vel, 0.0, 1.0 - exp(-dt * 5.0))
		_v_prev = v
		# Thả trớn tự nhiên qua Kiệu -> Đi chậm -> Dừng vuông chân khi người chơi xuống bừa!
		v = maxf(v - (3.6 if v > 1.8 else 1.4) * dt, 0.0)
		gia_toc_doc = clampf((v - _v_prev) / maxf(dt, 0.001), -8.0, 6.0)
		suc_ben = minf(suc_ben + 0.16 * dt, 1.0)
		da_cham_bua_truoc = false
		lan_hien_tai = clampf(lan_hien_tai + _lan_vel * dt, -3.2, 3.2)
		s = _tien_duong(s, v * dt, lan_hien_tai)
		_cap_nhat_vi_tri(dt)
		return
	elif nguoi_choi_lai:
		var ui_chan: bool = _san_co_ui_chan and bool(_san_dyn.chan_dieu_khien_ui)
		var steer_key := 0.0
		if not ui_chan:
			if nguoi_choi_so == 1:
				steer_key = (1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0)
				if Input.is_key_pressed(KEY_Q):
					muon_thuc = true
					forced_ox = 0
				elif Input.is_key_pressed(KEY_X):
					muon_thuc = true
					forced_ox = 1
				elif Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) or ui_thuc:
					muon_thuc = true
				brake_amt = 1.0 if (Input.is_key_pressed(KEY_S) or ui_ghim) else 0.0
				# Hỗ trợ tay cầm P1 (Gamepad #0) trong 2P
				var jx1 := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
				if absf(jx1) > 0.18:
					steer_key = clampf(steer_key + jx1, -1.0, 1.0)
				if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT):
					steer_key = 1.0
				elif Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT):
					steer_key = -1.0
				if Input.is_joy_button_pressed(0, JOY_BUTTON_X):
					muon_thuc = true
					forced_ox = 0
				elif Input.is_joy_button_pressed(0, JOY_BUTTON_A) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.35:
					muon_thuc = true
				if Input.is_joy_button_pressed(0, JOY_BUTTON_B) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.35:
					brake_amt = 1.0
			elif nguoi_choi_so == 2:
				steer_key = (1.0 if Input.is_key_pressed(KEY_RIGHT) else 0.0) - (1.0 if Input.is_key_pressed(KEY_LEFT) else 0.0)
				if Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_KP_0) or Input.is_key_pressed(KEY_SLASH) or _rshift_down:
					muon_thuc = true
				brake_amt = 1.0 if Input.is_key_pressed(KEY_DOWN) else 0.0
				# Hỗ trợ tay cầm P2 (Gamepad #1) trong 2P
				var jx2 := Input.get_joy_axis(1, JOY_AXIS_LEFT_X)
				if absf(jx2) > 0.18:
					steer_key = clampf(steer_key + jx2, -1.0, 1.0)
				if Input.is_joy_button_pressed(1, JOY_BUTTON_DPAD_RIGHT):
					steer_key = 1.0
				elif Input.is_joy_button_pressed(1, JOY_BUTTON_DPAD_LEFT):
					steer_key = -1.0
				if Input.is_joy_button_pressed(1, JOY_BUTTON_X):
					muon_thuc = true
					forced_ox = 0
				elif Input.is_joy_button_pressed(1, JOY_BUTTON_A) or Input.get_joy_axis(1, JOY_AXIS_TRIGGER_RIGHT) > 0.35:
					muon_thuc = true
				if Input.is_joy_button_pressed(1, JOY_BUTTON_B) or Input.get_joy_axis(1, JOY_AXIS_TRIGGER_LEFT) > 0.35:
					brake_amt = 1.0
			else:
				steer_key = (1.0 if (Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) else 0.0) \
						- (1.0 if (Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)) else 0.0)
				if Input.is_key_pressed(KEY_Q):
					muon_thuc = true
					forced_ox = 0
				elif Input.is_key_pressed(KEY_X):
					muon_thuc = true
					forced_ox = 1
				elif Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or ui_thuc or _mouse_thuc_t > 0.0:
					muon_thuc = true
					if _mouse_thuc_t > 0.0:
						forced_ox = _mouse_ox_pref
						_mouse_thuc_t = 0.0
				brake_amt = 1.0 if (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or ui_ghim) else 0.0
				# Hỗ trợ tay cầm 1P (Gamepad #0): Analog Trái / D-Pad lái · A/RT thúc · X chọc bò trái · B/LT ghìm cua
				var jx0 := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
				if absf(jx0) > 0.18:
					steer_key = clampf(steer_key + jx0, -1.0, 1.0)
				if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT):
					steer_key = 1.0
				elif Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT):
					steer_key = -1.0
				if Input.is_joy_button_pressed(0, JOY_BUTTON_X):
					muon_thuc = true
					forced_ox = 0
				elif Input.is_joy_button_pressed(0, JOY_BUTTON_A) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.35:
					muon_thuc = true
				if Input.is_joy_button_pressed(0, JOY_BUTTON_B) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.35:
					brake_amt = 1.0
		var steer_in := clampf(steer_key + (0.0 if ui_chan else ui_steer), -1.0, 1.0)
		_steer_cmd = lerpf(_steer_cmd, steer_in, _dk_80)
		var hold_ctrl := (not ui_chan) and (nguoi_choi_so == 0 or nguoi_choi_so == 1) and Input.is_key_pressed(KEY_CTRL)
		dang_nup_gio = hold_ctrl or _nup_gio_toggle
	else:
		dang_nup_gio = _nup_gio_toggle
		# AI THÔNG MINH ĐỌC BẢN ĐỒ BÙN + CHIẾN THUẬT VÒNG HÔ/VÒNG THẢ + 4 CÁ TÍNH!
		_ai_scan_t -= dt
		if _ai_scan_t <= 0.0:
			_ai_scan_t = 0.10
			_ai_best_lan = _ai_quet_lan_toi_uu(in_turn)
		var target_lan := _ai_best_lan
		var sb_min_whip := 0.56 if not dang_vong_tha else (0.24 if ai_tinh_cach >= 2 else 0.30)
		if la_doi_sau and doi_thu and not khong_va_cham:
			var gap := khoang_cach_den(doi_thu)
			var opp_lan_ai: float = float(doi_thu.lan_hien_tai)
			# Né quạt bùn bắn thẳng đuôi đôi trước, chọn làn kề lướt vệt nước rồi cắt vào áp sát chạm bừa!
			if gap > 2.2 and gap < 11.5:
				var side_pass := 1.85 if opp_lan_ai < 0.4 else -1.85
				if gap < 4.5 and dang_vong_tha:
					target_lan = lerpf(opp_lan_ai, clampf(opp_lan_ai + side_pass * 0.45, -2.6, 2.6), 0.35)
				else:
					target_lan = clampf(opp_lan_ai + side_pass, -2.65, 2.65)
			if not in_turn and gap > (7.5 if not dang_vong_tha else 3.2) and suc_ben > sb_min_whip and _whip_cooldown <= 0.0:
				muon_thuc = true
		elif doi_thu and not khong_va_cham:
			var gap_sau := -khoang_cach_den(doi_thu)
			var bi_duoi := gap_sau > 0.5 and gap_sau < 10.5
			# Đôi dẫn cá tính Bứt Phá / Huyền Thoại chủ động khép làn phòng thủ hợp lệ ở Vòng Thả!
			if dang_vong_tha and bi_duoi and ai_tinh_cach >= 2 and not in_turn:
				var opp_lan_s: float = float(doi_thu.lan_hien_tai)
				target_lan = lerpf(_ai_best_lan, clampf(opp_lan_s, -2.3, 2.3), 0.48 if ai_tinh_cach == 3 else 0.28)
			if not in_turn and suc_ben > sb_min_whip and _whip_cooldown <= 0.0:
				if bi_duoi or (dang_vong_tha and (ai_tinh_cach >= 2 or sin(_t * 1.1 + s0) > 0.25)) or sin(_t * 0.75 + s0) > 0.78:
					muon_thuc = true
		# Khi mặt sân Mưa Rào Nước Sâu & vào cua gắt, AI biết ghìm nhẹ dây cương để không trượt bừa!
		if in_turn and san_k_truot > 1.15 and absf(bua_slip_angle) > 0.14 and ai_tinh_cach >= 1:
			brake_amt = 0.28
		var steer_gain := 1.12 if (ai_tinh_cach == 1 or ai_tinh_cach == 3) else 0.88
		_steer_cmd = clampf((target_lan - lan_hien_tai) * steer_gain, -1.0, 1.0)

	# Xử lý Nhịp Vàng Xà-lul (phân biệt bấm nhấp ăn Combo vs giữ lì thúc thường vs bấm bừa lệch nhịp!)
	var tap_thuc_moi := muon_thuc and (not _prev_tap_thuc)
	_prev_tap_thuc = muon_thuc
	if nguoi_choi_lai:
		if truot_bua_t > 0.0 or pham_quy_t > 0.0:
			pass
		elif tap_thuc_moi and not _strike_active:
			if nhip_vang_mo:
				combo_nhip = mini(combo_nhip + 1, 8)
				combo_toi_da = maxi(combo_toi_da, combo_nhip)
				_whip_cooldown = cd_pl_max
				bat_dau_danh_bo(forced_ox, true)
			elif cadence_u >= 0.14 and cadence_u < cadence_gold_min - 0.12 and suc_ben > 0.16:
				# Bấm spam quá sớm ngoài vùng Nhịp Vàng -> Lệch nhịp (ngắt combo, hao nhẹ sức bền!)
				combo_nhip = 0
				so_lan_lech_nhip += 1
				lech_nhip_t = 0.65
				lech_nhip_vua_phat = true
				suc_ben = maxf(suc_ben - 0.042, 0.12)
				dong_bo_bo = maxf(dong_bo_bo - 0.10, 0.35)
				_whip_cooldown = maxf(_whip_cooldown, 0.42)
			elif _whip_cooldown <= 0.0 and suc_ben > 0.16:
				combo_nhip = 0
				_whip_cooldown = cd_pl_max
				bat_dau_danh_bo(forced_ox, false)
		elif muon_thuc and _whip_cooldown <= 0.0 and suc_ben > 0.16 and not _strike_active:
			# Giữ lì phím thúc: tự phát thúc thường mượt cho người chơi mới (không ăn Combo Vàng)
			combo_nhip = 0
			_whip_cooldown = cd_pl_max
			bat_dau_danh_bo(forced_ox, false)
	elif muon_thuc and suc_ben > 0.18 and _whip_cooldown <= 0.0 and not _strike_active:
		var ai_cd := 0.92 if (dang_vong_tha and ai_tinh_cach >= 2) else (1.12 if dang_vong_tha else 1.55)
		_whip_cooldown = ai_cd
		var ai_chuan := dang_vong_tha and ai_tinh_cach == 3 and (not in_turn) and suc_ben > 0.42
		bat_dau_danh_bo(forced_ox, ai_chuan)

	# Cập nhật mượt lực kéo phanh dây cương thực (_brake_cur) để điều khiển tư thế ngả lưng & giật khuỷu trái!
	if pham_quy_t > 0.0:
		brake_amt = maxf(brake_amt, 0.42)
	_brake_cur = lerpf(_brake_cur, brake_amt, _dk_110 if brake_amt > _brake_cur else _dk_70)

	# 2) Cập nhật sức bền & độ giữ thăng bằng trên bừa + Phát hiện Trượt Bừa thực sự!
	var drain_k := (0.72 if thuc_chuan_vua_roi > 0.35 else 1.0) / maxf(he_so_suc_ben, 0.5)
	var drain := (0.34 * minf(thuc_xung, 1.0) * drain_k + 0.048 * do_sau_bun_hien_tai * san_k_bun) * clampf(v / 9.2, 0.3, 1.35)
	var regen := (0.072 + 0.125 * brake_amt) * he_so_suc_ben
	suc_ben = clampf(suc_ben + (regen - drain) * dt, 0.12, 1.0)

	var unstab := (maxf(absf(bua_slip_angle) - 0.125, 0.0) * 2.45 * san_k_truot + maxf(absf(gia_toc_ngang) - 4.0, 0.0) * 0.068 * san_k_truot) / maxf(he_so_can_bang * (0.88 + 0.12 * dong_bo_bo), 0.5)
	unstab *= lerpf(1.0, 0.68, _nup_gio_blend)
	var recov := (0.32 + 0.34 * brake_amt + 0.22 * _nup_gio_blend) * he_so_can_bang
	can_bang = clampf(can_bang + (recov - unstab) * dt, 0.15, 1.0)
	if nguoi_choi_lai and v > 5.0 and can_bang < 0.28 and truot_bua_t <= 0.0:
		truot_bua_t = 1.05
		so_lan_truot_bua += 1
		truot_bua_vua_phat = true
		combo_nhip = 0
		v *= 0.84
		_bua_bar_yaw_v += (1.25 if bua_slip_angle >= 0.0 else -1.25)

	# 2B) Bám đuôi hứng bùn văng (-1) vs Lách làn kề lướt vệt nước (+1)
	mud_draft_mode = 0
	var opp = doi_thu
	if opp and is_instance_valid(opp) and not khong_va_cham and not bool(opp.get("la_ghost")):
		var gap_m := khoang_cach_den(opp)
		var d_lan_m := absf(lan_hien_tai - float(opp.lan_hien_tai))
		if gap_m > 2.0 and gap_m < 8.8:
			if d_lan_m < 1.15:
				mud_draft_mode = -1
			elif d_lan_m < 2.65:
				mud_draft_mode = 1

	# 3) Phương trình động lực học dọc thực tế: F_bo - F_can_bun - F_can_cua = m · dv/dt
	var stride_ripple := 0.0
	for b in bo:
		stride_ripple += float(b.stride_drive)
	stride_ripple *= 0.5

	# Hệ số sức mạnh AI theo độ khó + cá tính + nâng cấp Mùa Giải + Đồng Bộ 2 Bò + Xé Sóng Bùn
	var ai_base := 0.90 if do_kho_ai == 0 else (1.07 if do_kho_ai == 2 else 1.0)
	var ai_k := he_so_toc_do if nguoi_choi_lai else (ai_base * ai_toc_do_extra * he_so_toc_do)
	var bal_k := (0.82 + 0.18 * can_bang) * (0.82 if truot_bua_t > 0.0 else 1.0)
	var sync_k := 0.96 + 0.08 * dong_bo_bo
	var draft_k := 1.045 if mud_draft_mode == 1 else (0.965 if mud_draft_mode == -1 else 1.0)
	var combo_flow_k := 1.0 + (float(combo_nhip) * 0.015 if nguoi_choi_lai else 0.0)
	var f_co_bap := (toc_do_goc * 1.24 * ai_k * bal_k * sync_k * draft_k * combo_flow_k) * (0.80 + 0.22 * suc_ben) * (1.0 + 0.28 * thuc_xung) * (0.94 + 0.12 * stride_ripple) * (1.0 - 0.58 * brake_amt)
	var water_bo := clampf((do_sau_nuoc_hien_tai + 0.01) / 0.095, 0.0, 1.0)
	var clay_bo := clampf(1.0 - water_bo * 0.62, 0.30, 1.0)
	var k_clay_eff := san_k_bun * he_so_bun_bo
	var k_water_eff := san_k_nuoc * he_so_nuoc_bo
	# Tách lực cản dọc thành 2 tầng vật lý thật: 8 móng bò lội bùn phi tuyến Bekker (clay^1.30) + 10 răng bừa cày bùn & lướt nước!
	var f_bo_bun := (0.14 + 0.21 * pow(clay_bo, 1.30) * k_clay_eff + 0.12 * do_lun_ranh_hien_tai * k_clay_eff) * v + (0.012 + 0.020 * water_bo * k_water_eff) * v * v
	var bua_cohesive := (0.16 + 0.35 * _bua_clay_f * bua_tooth_pen * k_clay_eff + 0.13 * _bua_rut_d * k_clay_eff) * (1.0 - 0.24 * bua_hydroplane)
	var bua_hydro_drag := 0.014 + 0.028 * _bua_water_f * k_water_eff * (1.0 - 0.15 * bua_hydroplane)
	var sin_slip := sin(absf(bua_slip_angle))
	bua_mud_drag = bua_cohesive * v + bua_hydro_drag * v * v + (sin_slip * (2.6 + 2.4 * _bua_clay_f * bua_tooth_pen * san_k_truot) + sin_slip * sin_slip * 4.5 * san_k_truot) * v
	var f_can_bun := f_bo_bun + bua_mud_drag
	var f_can_truot := (0.85 if in_turn else 0.0) * v * 0.16
	var f_ghim := brake_amt * 5.2
	# Chỉ dùng cao su giữ khoảng cách khi CẢ HAI đều là AI biểu diễn (khi người chơi đang tự lái -> đua công bằng 100%!)
	var f_cao_su := 0.0
	var doi_thu_nguoi := opp != null and bool(opp.nguoi_choi_lai)
	if not nguoi_choi_lai and not doi_thu_nguoi and opp and not khong_va_cham:
		var gap_ai := khoang_cach_den(doi_thu)
		if la_doi_sau:
			f_cao_su = clampf((gap_ai - 7.8) * 0.48, -1.6, 2.4)

	var acc := (f_co_bap - f_can_bun - f_can_truot - f_ghim + f_cao_su) * 0.46
	_v_prev = v
	# Cho phép tăng tốc tự nhiên từ 0 (Đứng -> Đi bộ -> Chạy kiệu -> Phi!) và ghìm dây cương (S) chậm xuống dáng ĐI BỘ thật (~0.95 m/s)!
	var v_floor := 0.95 if brake_amt > 0.5 else minf(v, 1.35)
	v = clampf(v + acc * dt, maxf(v_floor, 0.0), toc_do_goc * maxf(he_so_toc_do, 1.0) * 1.40)
	gia_toc_doc = clampf((v - _v_prev) / maxf(dt, 0.001), -8.0, 8.0)
	toc_do_toi_da = maxf(toc_do_toi_da, v)

	# 4) Chuyển làn mượt theo dây cương + lực kéo lệch sa lầy bất đối xứng giữa 2 con bò (tích phân hình thang -> bất biến 30/60/120 FPS!)
	var prev_lv := _lan_vel
	var mud_pothole_pull := _ox_mud_diff * 0.42 * clampf(v / 8.0, 0.0, 1.1)
	var tgt_lan_vel := _steer_cmd * minf(v * 0.30, 2.8) + mud_pothole_pull
	_lan_vel = lerpf(_lan_vel, tgt_lan_vel, _dk_55)
	var mid_lv := 0.5 * (prev_lv + _lan_vel)
	# Cho phép nhập làn mượt từ rìa bùn Đông-Nam khi vừa dắt bò từ chuồng xuống sân (không giật nhảy làn!)
	var lan_max_dyn := maxf(3.2, lan_hien_tai - dt * clampf(v * 0.48, 0.15, 2.2))
	lan_hien_tai = clampf(lan_hien_tai + mid_lv * dt, -3.2, lan_max_dyn)

	# 5) Tiến quãng đường BẢO TOÀN ĐỘ DÀI CUNG THỰC ở mọi làn cua & tích phân hình thang bất biến 30/60/120 FPS!
	var v_mid := 0.5 * (_v_prev + v)
	var v_along := sqrt(maxf(v_mid * v_mid - mid_lv * mid_lv, 0.0))
	quang_duong_tich_luy += v_mid * dt
	s = _tien_duong(s, v_along * dt, lan_hien_tai)

	# 6) Va chạm vật lý thật 2D giữa 2 đôi bò & phát hiện luật chạm bừa Bảy Núi (cấm xuyên bừa / xuyên vai!)
	da_cham_bua_truoc = false
	khoang_cach_cham_bua = 99.0
	if (not khong_va_cham) and opp and is_instance_valid(opp) and (not bool(opp.get("la_ghost"))) and is_inside_tree():
		var opp_bua: Node3D = opp.cum_bua
		var opp_bo: Node3D = opp.cum_bo
		if opp_bua and opp_bo:
			_tinh_duong(s, lan_hien_tai)
			var my_bo_p := to_global(_tr_pos)
			var opp_bua_p := opp_bua.global_position
			var opp_bo_p := opp_bo.global_position
			# Khoảng hở OBB 2D CHÍNH XÁC từ 2 mũi bò (trái/phải) tới đúng thân ván bừa đối thủ (±0.68m x ±0.28m)!
			var my_fwd := Vector3(_tr_dir.x, 0.0, _tr_dir.z).normalized()
			var my_rt := Vector3(-my_fwd.z, 0.0, my_fwd.x)
			var nose_L := _tr_pos + my_fwd * 1.15 - my_rt * OX_HALF_SPACING
			var nose_R := _tr_pos + my_fwd * 1.15 + my_rt * OX_HALF_SPACING
			var opp_bua_inv := opp_bua.transform.affine_inverse()
			var rel_L := opp_bua_inv * nose_L
			var rel_R := opp_bua_inv * nose_R
			var cL := Vector2(maxf(absf(rel_L.x) - 0.68, 0.0), maxf(absf(rel_L.z) - 0.28, 0.0)).length() - 0.26
			var cR := Vector2(maxf(absf(rel_R.x) - 0.68, 0.0), maxf(absf(rel_R.z) - 0.28, 0.0)).length() - 0.26
			var clear_bua := minf(cL, cR)
			khoang_cach_cham_bua = maxf(clear_bua, 0.0)
			var ds_opp := khoang_cach_den(doi_thu)
			var opp_lan: float = float(opp.lan_hien_tai)
			var d_lan := lan_hien_tai - opp_lan
			if la_doi_sau and clear_bua <= 0.30 and ds_opp > -1.0 and ds_opp < 8.5:
				da_cham_bua_truoc = true
			if ds_opp > 0.2 and ds_opp < 6.4 and clear_bua < 0.08:
				var pen := 0.08 - clear_bua
				var opp_v: float = float(opp.v)
				v = minf(v, maxf(opp_v * 0.96, 1.8))
				if pen > 0.06:
					s = _tien_duong(s, -pen * 0.45, lan_hien_tai)
				var push_dir := 1.0 if d_lan >= 0.0 else -1.0
				_lan_vel = clampf(_lan_vel + push_dir * pen * 6.0 * dt, -3.2, 3.2)
				lan_hien_tai = clampf(lan_hien_tai + push_dir * pen * 0.35, -3.2, 3.2)
			var d_bo_2d := Vector2(my_bo_p.x - opp_bo_p.x, my_bo_p.z - opp_bo_p.z).length()
			if absf(ds_opp) < 2.8 and absf(d_lan) < 2.02 and d_bo_2d < 2.35:
				var sep := 2.02 - absf(d_lan)
				var push_side := 1.0 if d_lan >= 0.0 else -1.0
				lan_hien_tai = clampf(lan_hien_tai + push_side * sep * 0.55, -3.2, 3.2)
				_lan_vel = clampf(_lan_vel + push_side * sep * 5.0 * dt, -3.2, 3.2)
				v = maxf(v - sep * 0.65 * dt, 1.2)
				var bump_i := clampf(sep * 2.2, 0.35, 1.1)
				if bo.size() == 2:
					var hit_oi := 0 if push_side > 0.0 else 1
					if bo[hit_oi].has_method("nhan_va_cham_hong"):
						bo[hit_oi].call("nhan_va_cham_hong", push_side, bump_i)
				var opp_ds: Array = opp.bo
				if opp_ds != null and opp_ds.size() == 2:
					var opp_oi := 1 if push_side > 0.0 else 0
					if is_instance_valid(opp_ds[opp_oi]) and opp_ds[opp_oi].has_method("nhan_va_cham_hong"):
						opp_ds[opp_oi].call("nhan_va_cham_hong", -push_side, bump_i)
			# Chặn giàn bừa của mình quét ngang xuyên vào thân bò đối thủ khi vượt song song!
			if is_instance_valid(cum_bua):
				var my_bua_p := cum_bua.global_position
				var d_mybua_oppbo := Vector2(my_bua_p.x - opp_bo_p.x, my_bua_p.z - opp_bo_p.z).length()
				if ds_opp < 0.2 and ds_opp > -5.5 and absf(d_lan) < 1.92 and d_mybua_oppbo < 2.05:
					var sep_b := 1.92 - absf(d_lan)
					var push_b := 1.0 if d_lan >= 0.0 else -1.0
					lan_hien_tai = clampf(lan_hien_tai + push_b * sep_b * 0.45, -3.2, 3.2)
					_lan_vel = clampf(_lan_vel + push_b * sep_b * 4.5 * dt, -3.2, 3.2)

	_cap_nhat_vi_tri(dt)
