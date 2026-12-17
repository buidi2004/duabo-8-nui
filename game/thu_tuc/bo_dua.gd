extends Node3D
## Bò đua Bảy Núi (Bos indicus) vận động sinh cơ học 41 xương chuyên sâu v5 (Godot 4.8):
## - Khung 41 xương chuẩn giải phẫu: cột sống 6 đốt + hàm dưới (`jaw`), mô mềm u vai (`hump`),
##   pít-tông bụng/dạ cỏ (`belly`), tai/yếm/chuông/đuôi 4 đốt (`SpringBoneSimulator3D` C++),
##   và 4 chân 5 đốt chuẩn bò thật (bả vai/háng -> khuỷu/gối đùi -> gối/kheo -> khớp bàn -> móng chẻ đôi `*4`).
## - Đầy đủ 4 dáng vận động chuyển tiếp vật lý mượt liên tục theo vận tốc thực:
##   1. ĐỨNG NGHỈ (`IDLE`, v < 0.15 m/s): chuyển trọng tâm trái/phải, thở bụng/ngực sâu, vẩy tai đuổi ruồi, nhai lại, vẫy đuôi — 4 móng ghim chặt đất.
##   2. ĐI BỘ (`WALK`, 0.15..2.3 m/s): bước 4 nhịp chéo bên chuẩn bò (`RL->FL->RR->FR`, duty 0.68), uốn ngang cột sống chữ S,
##      nhún hông/vai lệch pha, gật đầu kéo bước đặc trưng của bò thật & khóa móng 0 trượt.
##   3. CHẠY NƯỚC KIỆU (`TROT`, 2.3..5.2 m/s): 2 nhịp đối chéo `(RL+FR)/(RR+FL)` bật đàn hồi gọn chắc.
##   4. PHI NƯỚC ĐẠI (`GALLOP`, > 5.2 m/s): 4 nhịp xoay (`RL->RR->FR->FL`), co giãn thắt lưng, nén đàn hồi khớp bàn `*3` + khóa móng `*4` phẳng trên bùn!

const NapMesh := preload("res://thu_tuc/nap_mesh.gd")

const LEG_NAMES: Array[String] = ["FL", "FR", "RL", "RR"]
const HOOF_BONES: Array[String] = ["FL4", "FR4", "RL4", "RR4"]
const ACT_CALM_CUD := 0
const ACT_SNIFF_GROUND := 1
const ACT_CURIOUS_LOOK := 2
const ACT_SNORT_SHAKE := 3
const ACT_FLANK_TWITCH_SWISH := 4
const ACT_WEIGHT_REST_SHIFT := 5
const _DEG := PI / 180.0
const _IDLE_CYCLE := [
	ACT_SNIFF_GROUND, ACT_CURIOUS_LOOK, ACT_FLANK_TWITCH_SWISH,
	ACT_WEIGHT_REST_SHIFT, ACT_SNORT_SHAKE, ACT_CALM_CUD,
]
const _SLOW_CYCLE := [
	ACT_SNIFF_GROUND, ACT_CURIOUS_LOOK, ACT_FLANK_TWITCH_SWISH, ACT_CALM_CUD,
]
static var _vfx_hit_pm: ParticleProcessMaterial
static var _vfx_hit_qm: QuadMesh

@export var mau_long := Color(0.72, 0.49, 0.27)
@export var mau_yem := Color(0.86, 0.12, 0.08)
@export var toc_do := 0.0
@export var lech_pha := 0.0

## Nếu true, DoiBo sẽ gọi trực tiếp `step_biomechanics(dt)` ngay sau khi dịch chuyển cum_bo (trễ = 0.0 mm!).
var external_step := false

## Tham số vật lý động do DoiBo truyền vào mỗi khung hình
var do_sau_bun := 0.45        ## 0 = bùn nông chắc, 1 = nước bùn sâu nặng
var luc_keo := 0.55           ## 0..1.4 tải kéo bừa
var gia_toc_ngang := 0.0      ## m/s² lực hướng tâm khi vào cua
var gia_toc_doc := 0.0        ## m/s² gia tốc dọc thân
var thuc_xung := 0.0          ## 0..1 xung kích thích khi nài thúc xà-lul
var do_bun_tich_luy := 0.32   ## 0..1 bùn bám dần trên chân & bụng theo thời gian chạy
var do_mo_hoi := 0.18         ## 0..1 mồ hôi tích tụ theo gắng sức
var suc_ben_bo := 1.0         ## 0.12..1.0 sức bền thực do DoiBo truyền vào (ảnh hưởng thở gấp & độ rũ cổ khi mệt)
var race_phase := 0           ## 0=BÌNH THƯỜNG, 1=TRƯỚC KHI ĐUA (căng thẳng/dậm móng), 2=SAU KHI ĐUA (thả lỏng hồi sức), 3=SAU KHI ĐUA (đội thắng kiêu hãnh)
var countdown_tension := 0.0  ## 0..1 độ căng thẳng tăng dần theo nhịp đếm ngược 3-2-1 trước lúc thả bò
var post_race_recovery := 0.0 ## 0..1 tiến trình hồi hơi thở sau khi cán đích (0 = vừa cán đích thở dốc nhất)
var use_ground_y := false     ## true khi DoiBo cấp cao độ mặt bùn thực dưới từng con bò
var ground_y_world := 0.0     ## cao độ mặt bùn thế giới (m) tại vị trí con bò này
var use_per_hoof_ground := false ## true khi DoiBo cấp cao độ & độ nhão bùn riêng từng móng (FL/FR/RL/RR)
var hoof_ground_y := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var hoof_mud_depth := PackedFloat32Array([0.45, 0.45, 0.45, 0.45])
var goc_nghieng_cua := 0.0    ## rad nghiêng thân hướng tâm khi ôm cua (+ = nghiêng trái vào cua trái quanh chính 4 móng!)
var yoke_load_diff := 0.0     ## -1..+1 chênh lệch tải kéo trên ách gỗ (+ = bò này vượt trước chịu ghì cổ nhiều hơn)
var yoke_yaw_pull := 0.0      ## rad góc xoay ách gỗ tác động xoắn cổ ngang

## Dữ liệu vật lý đầu ra cho DoiBo & VetLunDong (thứ tự: 0=FL, 1=FR, 2=RL, 3=RR)
var hoof_world_pos := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var hoof_impacts := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var hoof_stance := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var hoof_touchdown := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var hoof_liftoff := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var stride_drive := 0.0
var rein_pull_impulse := 0.0  ## Xung giật dọc dây cương từ nhịp bơm cổ/lắc đầu/giật mình bị thúc (truyền 2 chiều về tay nài!)
var rein_lat_impulse := 0.0   ## Xung lắc ngang dây cương từ động tác hất đầu/khịt mũi/né đòn
var gait_mode := 0            ## 0=IDLE, 1=WALK, 2=TROT, 3=GALLOP
var gallop_lead := -1         ## -1 = chân dẫn trái (FL dẫn khi cua trái), +1 = chân dẫn phải (FR dẫn khi cua phải)
var idle_action := 0          ## 0=NHAI_NGHI, 1=CUI_NGUI_BUN, 2=QUAY_NHIN_TO_MO, 3=KHI_MUI_LAC_DAU, 4=RUNG_DA_QUAT_DUOI, 5=CHUYEN_CHAN_NGHI

static var _mesh: ArrayMesh
static var _mesh_bong: ArrayMesh
static var _mat_bo_xa_mobile: ShaderMaterial
static var _bones: Array
static var _rein_anchor_local := Vector3(0.0, -0.268, -0.230)
static var _yoke_anchor_local := Vector3(0.0, 0.240, 0.020)
static var _hoof_rest := {
	"FL": Vector3(-0.155, 0.0, -0.458),
	"FR": Vector3( 0.155, 0.0, -0.458),
	"RL": Vector3(-0.158, 0.0,  0.635),
	"RR": Vector3( 0.158, 0.0,  0.635),
}
static var _fetlock_h := 0.132
static var _hoof_bone_h := 0.052

var skel: Skeleton3D
var mi: MeshInstance3D
var _dang_dung_mat_xa_mob := false
var _att_head: BoneAttachment3D
var _att_neck: BoneAttachment3D
var _ik_legs: TwoBoneIK3D
var _hoof_align: _HoofAlignModifier
var _spring_bo: SpringBoneSimulator3D
var _rump_area: Area3D
var _body_col: AnimatableBody3D
var _vfx_cham_gay: GPUParticles3D

# Bộ đệm đặt sẵn (zero-allocation hot path theo thứ tự 0=FL, 1=FR, 2=RL, 3=RR)
var _tgt_arr: Array[Node3D] = []
var _pole_arr: Array[Node3D] = []
var _hr_arr := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _r1_arr := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _f0_rest_arr := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _v34_arr := PackedVector3Array([
	Vector3(0.0, -0.080, -0.032),
	Vector3(0.0, -0.080, -0.032),
	Vector3(0.0, -0.080, -0.033),
	Vector3(0.0, -0.080, -0.033),
])
var _max_r_arr := PackedFloat32Array([0.585, 0.585, 0.625, 0.625])
var _b0_ids := PackedInt32Array([-1, -1, -1, -1])
var _b1_ids := PackedInt32Array([-1, -1, -1, -1])
var _b2_ids := PackedInt32Array([-1, -1, -1, -1])
var _b3_ids := PackedInt32Array([-1, -1, -1, -1])
var _b4_ids := PackedInt32Array([-1, -1, -1, -1])
var _st_arr: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
var _swing_s := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _stance_u := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _leg_var := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _off_arr := PackedFloat32Array([0.25, 0.75, 0.0, 0.50])
var _off_inited := false

var _rest_pos := {}
var _id := {}
var _id_pelvis := -1
var _id_lumbar := -1
var _id_belly := -1
var _id_thorax := -1
var _id_neck1 := -1
var _id_neck2 := -1
var _id_head := -1
var _id_jaw := -1
var _id_hump := -1
var _id_hump_tip := -1
var _id_tail1 := -1
var _id_tail2 := -1
var _id_ear_L := -1
var _id_ear_R := -1
var _bs_blink_L := -1
var _bs_blink_R := -1
var _bs_nostril := -1
var _bs_chew_lip := -1
var _bs_brow := -1
var _bs_twitch := -1
var _bs_eye_yaw := -1
var _pelvis_rest := Vector3.ZERO
var _belly_rest := Vector3.ZERO

var pha := 0.0
var _t := 0.0
var _breath_phase := 0.0
var _prev_world_pos := Vector3.ZERO
var _has_prev_pos := false
var _world_vel := Vector3.ZERO
var _hoof_impact := 0.0
var _prev_stance := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _hoof_pinned := [false, false, false, false]
var _hoof_pin_world := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _hoof_liftoff_local := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _last_tgt_local := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _has_last_tgt := false
var _param_timer := 0.0
var _jolt_sync_t := 0.0
var _leg_floor_y := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _leg_mud_arr := PackedFloat32Array([0.45, 0.45, 0.45, 0.45])
var _bs_last := PackedFloat32Array([-1.0, -1.0, -1.0, -1.0, -1.0, -1.0, -1.0])
var _exp_dt := -1.0
var _ek_12 := 0.0
var _ek_95 := 0.0
var _ek_14 := 0.0
var _ek_75 := 0.0
var _ek_70 := 0.0
var _ek_16 := 0.0
var _ek_120 := 0.0
var _ek_28 := 0.0
var _ek_68 := 0.0
var _ek_56 := 0.0
var _ek_26 := 0.0
var _ek_18 := 0.0
var _ek_85 := 0.0
var _ek_32 := 0.0

# Lò xo ẩn bậc 2 cho trọng tâm thân (Y/X/Z), góc chúi/lắc, cổ/đầu, u vai, bụng nội tạng & hành vi tự nhiên
var _com_y := 0.0
var _com_vy := 0.0
var _com_x := 0.0
var _com_vx := 0.0
var _com_z := 0.0
var _com_vz := 0.0
var _pitch_v := 0.0
var _pitch_vel := 0.0
var _roll_v := 0.0
var _roll_vel := 0.0
var _neck_p := 0.0
var _neck_vp := 0.0
var _head_p := 0.0
var _head_vp := 0.0
var _head_yaw := 0.0
var _head_yaw_v := 0.0
var _spine_yaw_sp := 0.0
var _spine_yaw_v := 0.0
var _yaw_turn := 0.0
var _hump_p := 0.0
var _hump_vp := 0.0
var _hump_r := 0.0
var _hump_vr := 0.0
var _hump_tip_p := 0.0
var _hump_tip_vp := 0.0
var _hump_tip_r := 0.0
var _hump_tip_vr := 0.0
var _hump_sq := 0.0
var _hump_sq_v := 0.0
var _sb_tune_t := 0.0
var _belly_y := 0.0
var _belly_vy := 0.0
var _belly_z := 0.0
var _belly_vz := 0.0
var _belly_x := 0.0
var _belly_vx := 0.0
var _ear_flick_L := 0.0
var _ear_flick_R := 0.0
var _ear_timer_L := 2.2
var _ear_timer_R := 3.7
var _glance_yaw := 0.0
var _glance_tgt := 0.0
var _glance_timer := 1.9
var _head_shake := 0.0
var _shake_timer := 6.2
var _paw_active := false
var _paw_leg := 0
var _paw_t := 0.0
var _paw_timer := 1.4
var _stride_idx := 0
var _prev_pha := 0.0
var _pastern_v := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _pastern_vel := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _terrain_pitch := 0.0
var _terrain_roll := 0.0
var _terrain_y_avg := 0.0
var _bump_cd := 0.0

# Máy trạng thái 6 hành vi đứng yên/đi chậm & 7 GPU Blend Shapes biểu cảm mặt/da (60 Hz)
var _act_t := 0.0
var _act_dur := 2.4
var _act_side := 1.0
var _act_seq := 0
var _act_forced := false
var _act_v_env := 0.0
var _rest_hind_k := 0.0
var _rest_hind_leg := 2
var _blink_t := -1.0
var _blink_timer := 2.6
var _blink_look_done := false
var _eye_yaw_cur := 0.0
var _nostril_cur := 0.0
var _chew_lip_cur := 0.0
var _brow_cur := 0.08
var _twitch_cur := 0.0
var _lid_L_cur := 0.0
var _lid_R_cur := 0.0

# Trạng thái phản ứng vật lý khi bị chọc/đánh cây xà-lul vào mông/hông (lò xo ẩn bậc 2)
var _hit_flinch := 0.0
var _hit_flinch_v := 0.0
var _hit_side := 0.0
var _hit_surge := 0.0
var _hit_tail_whip := 0.0
var _hit_tail_whip_v := 0.0
var _hit_head_toss := 0.0
var _hit_head_toss_v := 0.0
var _hit_ear_pin := 0.0
var _hit_spring_impulse := Vector3.ZERO
var _hit_count := 0


static func _spring_imp(x: float, vel: float, tgt: float, k: float, c: float, dt: float) -> Vector2:
	if dt <= 0.0:
		return Vector2(tgt, 0.0)
	var sdt := minf(dt, 0.05)
	if k <= 1e-4:
		return Vector2(x + vel * sdt, vel)
	var omega := sqrt(k)
	var zeta := c / (2.0 * omega)
	var x0 := x - tgt
	if zeta < 0.999:
		var zw := zeta * omega
		var wd := omega * sqrt(maxf(1.0 - zeta * zeta, 1e-6))
		var e := exp(-zw * sdt)
		var cs := cos(wd * sdt)
		var sn := sin(wd * sdt)
		var inv_wd := 1.0 / wd
		return Vector2(
			tgt + e * (x0 * cs + (vel + zw * x0) * inv_wd * sn),
			e * (vel * cs - (k * x0 + zw * vel) * inv_wd * sn)
		)
	var e2 := exp(-omega * sdt)
	var a := vel + omega * x0
	return Vector2(tgt + e2 * (x0 + a * sdt), e2 * (vel - omega * a * sdt))


static func _la_mobile_bo() -> bool:
	var rm := str(RenderingServer.get_current_rendering_method())
	return OS.has_feature("mobile") or OS.get_name() == "Android" or rm == "mobile" or rm == "gl_compatibility"


static func lay_mat_bo_xa_mobile() -> ShaderMaterial:
	if _mat_bo_xa_mobile == null:
		_mat_bo_xa_mobile = NapMesh.shader_mat("res://thu_tuc/shaders/nhan_vat_bo_long_xa_mobile.gdshader", {
			"bun_cao": 0.50,
			"tex_detail": load("res://assets/bo/tex/bo_long_detail.png"),
		})
	return _mat_bo_xa_mobile


func dat_vat_lieu_xa_mobile(xa: bool) -> void:
	if not _la_mobile_bo() or not is_instance_valid(mi):
		return
	if _dang_dung_mat_xa_mob == xa:
		return
	_dang_dung_mat_xa_mob = xa
	mi.set_surface_override_material(0, lay_mat_bo_xa_mobile() if xa else null)


func dat_spring_xa_mobile(tat: bool) -> void:
	if _spring_bo != null and _spring_bo.active == tat:
		_spring_bo.active = not tat


static func _tao_vat_lieu_bo() -> Array:
	var mob := _la_mobile_bo()
	var sh_long := "res://thu_tuc/shaders/nhan_vat_bo_long_mobile.gdshader" if mob else "res://thu_tuc/shaders/nhan_vat_bo_long.gdshader"
	var sh_opaq := "res://thu_tuc/shaders/nhan_vat_opaque_mobile.gdshader" if mob else "res://thu_tuc/shaders/nhan_vat_opaque.gdshader"
	var sh_cut := "res://thu_tuc/shaders/nhan_vat_cutout_mobile.gdshader" if mob else "res://thu_tuc/shaders/nhan_vat_cutout.gdshader"
	var bun_alb: Texture2D = load("res://assets/map/dia_hinh/tex/0_bun_uot_albedo_height.png")
	var bun_nr: Texture2D = load("res://assets/map/dia_hinh/tex/0_bun_uot_normal_rough.png")
	var base := {
		"bun_cao": 0.50,
		"tex_bun_alb": bun_alb,
		"tex_bun_nr": bun_nr,
	}
	var m0 := NapMesh.shader_mat(sh_long, base.merged({
		"tex_nor": load("res://assets/bo/tex/bo_long_nor.png"),
		"tex_detail": load("res://assets/bo/tex/bo_long_detail.png"),
	}))
	var m1 := NapMesh.shader_mat(sh_opaq, base.merged({
		"loai": 1,
		"tex_alb": load("res://assets/bo/tex/bo_sung_alb.png"),
		"tex_nor": load("res://assets/bo/tex/bo_sung_nor.png"),
		"tex_detail": load("res://assets/bo/tex/bo_mong_nor.png"),
	}))
	var m2 := NapMesh.shader_mat(sh_opaq, base.merged({
		"loai": 2,
		"bun_cao": 0.0,
	}))
	var m3 := NapMesh.shader_mat(sh_cut, base.merged({
		"loai": 3,
		"tex_nor": load("res://assets/bo/tex/bo_mom_nor.png"),
	}))
	var m4 := NapMesh.shader_mat(sh_cut, base.merged({
		"loai": 4,
	}))
	var m5 := NapMesh.shader_mat(sh_opaq, base.merged({
		"loai": 5,
		"tex_alb": load("res://assets/bo/tex/bo_le_hoi_alb.png"),
		"tex_nor": load("res://assets/bo/tex/bo_le_hoi_nor.png"),
	}))
	var m6 := NapMesh.shader_mat(sh_opaq, base.merged({
		"loai": 6,
		"tex_alb": load("res://assets/bo/tex/bo_day_alb.png"),
		"tex_nor": load("res://assets/bo/tex/bo_day_nor.png"),
	}))
	return [m0, m1, m2, m3, m4, m5, m6]


func _ready() -> void:
	if _mesh == null:
		var meta := NapMesh.doc("bo")
		_bones = meta.bones
		if meta.has("rein_anchor_head"):
			var r: Array = meta.rein_anchor_head
			_rein_anchor_local = Vector3(float(r[0]), float(r[1]), float(r[2]))
		if meta.has("yoke_anchor_neck"):
			var yk: Array = meta.yoke_anchor_neck
			_yoke_anchor_local = Vector3(float(yk[0]), float(yk[1]), float(yk[2]))
		if meta.has("hoof_rest"):
			var hr: Dictionary = meta.hoof_rest
			for k in LEG_NAMES:
				if hr.has(k):
					var arr: Array = hr[k]
					_hoof_rest[k] = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
		if meta.has("fetlock_height"):
			_fetlock_h = float(meta.fetlock_height)
		if meta.has("hoof_bone_height"):
			_hoof_bone_h = float(meta.hoof_bone_height)
		_mesh = NapMesh.tao("bo", _tao_vat_lieu_bo(), true)
		_mesh_bong = NapMesh.tao_bong("bo", _mesh, [0, 1], {0: 1450, 1: 220} if _la_mobile_bo() else {0: 3750, 1: 490})

	skel = Skeleton3D.new()
	skel.name = "BoSkel"
	skel.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	add_child(skel)

	for b in _bones:
		var nm: String = b.name
		_id[nm] = skel.add_bone(nm)
		_rest_pos[nm] = Vector3(float(b.pos[0]), float(b.pos[1]), float(b.pos[2]))
	var skin := Skin.new()
	for b in _bones:
		var nm: String = b.name
		var i: int = _id[nm]
		var gp: Vector3 = _rest_pos[nm]
		var lp := gp
		if int(b.parent) >= 0:
			var pb: Dictionary = _bones[int(b.parent)]
			lp = gp - Vector3(float(pb.pos[0]), float(pb.pos[1]), float(pb.pos[2]))
			skel.set_bone_parent(i, int(b.parent))
		skel.set_bone_rest(i, Transform3D(Basis(), lp))
		skin.add_bind(i, Transform3D(Basis(), -gp))
	skel.reset_bone_poses()

	# Cache ID xương cốt lõi để không phải tra Dictionary trong vòng lặp 60 Hz!
	_id_pelvis = _id.get("pelvis", -1)
	_id_lumbar = _id.get("lumbar", -1)
	_id_belly = _id.get("belly", -1)
	_id_thorax = _id.get("thorax", -1)
	_id_neck1 = _id.get("neck1", -1)
	_id_neck2 = _id.get("neck2", -1)
	_id_head = _id.get("head", -1)
	_id_jaw = _id.get("jaw", -1)
	_id_hump = _id.get("hump", -1)
	_id_hump_tip = _id.get("hump_tip", -1)
	_id_tail1 = _id.get("tail1", -1)
	_id_tail2 = _id.get("tail2", -1)
	_id_ear_L = _id.get("ear_L", -1)
	_id_ear_R = _id.get("ear_R", -1)
	if _id_pelvis >= 0:
		_pelvis_rest = skel.get_bone_rest(_id_pelvis).origin
	if _id_belly >= 0:
		_belly_rest = skel.get_bone_rest(_id_belly).origin

	mi = MeshInstance3D.new()
	mi.mesh = _mesh
	mi.skin = skin
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.extra_cull_margin = 1.6
	var mob_bo := _la_mobile_bo()
	# Giữ lưới khớp chân/cổ/sừng/móng/bắp cơ mịn nét ở cận cảnh PC; trên Mobile tối ưu tam giác theo màn 6.9 inch!
	mi.lod_bias = 0.50 if mob_bo else 0.90
	if mob_bo:
		mi.visibility_range_end = 128.0
		mi.visibility_range_end_margin = 12.0
	if _mesh_bong != null and _mesh_bong.get_surface_count() > 0:
		var mi_b := MeshInstance3D.new()
		mi_b.name = "BoShadowProxy"
		mi_b.mesh = _mesh_bong
		mi_b.skin = skin
		mi_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi_b.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if mob_bo:
			mi_b.lod_bias = 0.28
			mi_b.visibility_range_end = 52.0
			mi_b.visibility_range_end_margin = 6.0
		skel.add_child(mi_b)
		mi_b.skeleton = NodePath("..")
		mi_b.extra_cull_margin = 1.6
	_bs_blink_L = mi.find_blend_shape_by_name("blink_L")
	_bs_blink_R = mi.find_blend_shape_by_name("blink_R")
	_bs_nostril = mi.find_blend_shape_by_name("nostril_flare")
	_bs_chew_lip = mi.find_blend_shape_by_name("chew_lip")
	_bs_brow = mi.find_blend_shape_by_name("brow_alert")
	_bs_twitch = mi.find_blend_shape_by_name("skin_twitch")
	_bs_eye_yaw = mi.find_blend_shape_by_name("eye_yaw")
	_act_dur = 1.8 + fposmod(absf(lech_pha * 3.1), 1.6)
	_blink_timer = 1.8 + fposmod(absf(lech_pha * 5.3), 2.4)
	mi.set_instance_shader_parameter("mau_long", mau_long)
	do_bun_tich_luy = 0.24 if toc_do < 0.1 else 0.58
	do_mo_hoi = 0.14 if toc_do < 0.1 else 0.42
	mi.set_instance_shader_parameter("do_bun", do_bun_tich_luy)
	mi.set_instance_shader_parameter("do_mo_hoi", do_mo_hoi)
	mi.set_instance_shader_parameter("nhip_tho", 0.0)

	# 1) Tạo đích khóa móng & cực hướng gối/kheo, lưu phẳng vào mảng cố định (0 cấp phát tạm!)
	_tgt_arr.resize(4)
	_pole_arr.resize(4)
	for li in 4:
		var leg: String = LEG_NAMES[li]
		var hr: Vector3 = _hoof_rest[leg]
		var rest_tgt := Vector3(hr.x, _fetlock_h, hr.z)
		_hr_arr[li] = hr
		_r1_arr[li] = _rest_pos[leg + "1"]
		_b0_ids[li] = _id[leg + "0"]
		_b1_ids[li] = _id[leg + "1"]
		_b2_ids[li] = _id[leg + "2"]
		_b3_ids[li] = _id[leg + "3"]
		_b4_ids[li] = _id.get(leg + "4", -1)
		if _b4_ids[li] >= 0:
			_v34_arr[li] = skel.get_bone_rest(_b4_ids[li]).origin
		_f0_rest_arr[li] = skel.get_bone_rest(_b0_ids[li]).origin
		_hoof_liftoff_local[li] = rest_tgt

		var t_node := Node3D.new()
		t_node.name = "HoofTgt_" + leg
		t_node.position = rest_tgt
		add_child(t_node)
		_tgt_arr[li] = t_node

		var p_node := Node3D.new()
		p_node.name = "LegPole_" + leg
		var is_front := li < 2
		p_node.position = Vector3(hr.x, 0.45, -1.80 if is_front else 1.85)
		add_child(p_node)
		_pole_arr[li] = p_node

		var l_upper: float = skel.get_bone_rest(_id[leg + "2"]).origin.length()
		var l_lower: float = skel.get_bone_rest(_id[leg + "3"]).origin.length()
		_max_r_arr[li] = (l_upper + l_lower) * 0.996

	# 2) Godot 4.8 TwoBoneIK3D khóa cả 4 chân xuống mặt bùn
	_ik_legs = TwoBoneIK3D.new()
	_ik_legs.name = "OxLegIK"
	_ik_legs.setting_count = 4
	for idx in 4:
		var lg: String = LEG_NAMES[idx]
		var is_front := idx < 2
		_ik_legs.set_root_bone(idx, _id[lg + "1"])
		_ik_legs.set_middle_bone(idx, _id[lg + "2"])
		_ik_legs.set_end_bone(idx, _id[lg + "3"])
		_ik_legs.set_pole_direction(
			idx,
			SkeletonModifier3D.SECONDARY_DIRECTION_MINUS_Z if is_front else SkeletonModifier3D.SECONDARY_DIRECTION_PLUS_Z
		)
	skel.add_child(_ik_legs)
	for idx in 4:
		_ik_legs.set_target_node(idx, _ik_legs.get_path_to(_tgt_arr[idx]))
		_ik_legs.set_pole_node(idx, _ik_legs.get_path_to(_pole_arr[idx]))

	# 2b) Khóa khớp bàn `*3` đàn hồi tải trọng + khóa móng chẻ đôi `*4` phẳng tuyệt đối trên bùn (sau OxLegIK!)
	_hoof_align = _HoofAlignModifier.new()
	_hoof_align.name = "OxHoofGroundAlign"
	_hoof_align.b2_ids = _b2_ids
	_hoof_align.b3_ids = _b3_ids
	_hoof_align.b4_ids = _b4_ids
	skel.add_child(_hoof_align)

	# 3) Godot 4.8 SpringBoneSimulator3D gốc C++ cho tai, yếm cổ & đuôi 4 đốt
	if _id.has("ear_tip_L") and _id.has("tail4"):
		_spring_bo = SpringBoneSimulator3D.new()
		_spring_bo.name = "OxSpringPhysics"
		_spring_bo.setting_count = 4
		_spring_bo.set_root_bone(0, _id["ear_L"])
		_spring_bo.set_end_bone(0, _id["ear_tip_L"])
		_spring_bo.set_center_from(0, SpringBoneSimulator3D.CENTER_FROM_BONE)
		_spring_bo.set_center_bone(0, _id["head"])
		_spring_bo.set_stiffness(0, 5.6)
		_spring_bo.set_drag(0, 0.62)
		_spring_bo.set_gravity(0, 0.30)
		_spring_bo.set_root_bone(1, _id["ear_R"])
		_spring_bo.set_end_bone(1, _id["ear_tip_R"])
		_spring_bo.set_center_from(1, SpringBoneSimulator3D.CENTER_FROM_BONE)
		_spring_bo.set_center_bone(1, _id["head"])
		_spring_bo.set_stiffness(1, 5.6)
		_spring_bo.set_drag(1, 0.62)
		_spring_bo.set_gravity(1, 0.30)
		_spring_bo.set_root_bone(2, _id["dewlap"])
		_spring_bo.set_end_bone(2, _id["dewlap_tip"])
		_spring_bo.set_center_from(2, SpringBoneSimulator3D.CENTER_FROM_BONE)
		_spring_bo.set_center_bone(2, _id["thorax"])
		_spring_bo.set_stiffness(2, 7.8)
		_spring_bo.set_drag(2, 0.72)
		_spring_bo.set_gravity(2, 0.55)
		_spring_bo.set_root_bone(3, _id["tail1"])
		_spring_bo.set_end_bone(3, _id["tail4"])
		_spring_bo.set_center_from(3, SpringBoneSimulator3D.CENTER_FROM_BONE)
		_spring_bo.set_center_bone(3, _id["pelvis"])
		_spring_bo.set_stiffness(3, 0.62)
		_spring_bo.set_drag(3, 0.38)
		_spring_bo.set_gravity(3, 1.42)
		# Bán kính từng chuỗi mềm & 5 collider giải phẫu gốc C++ chặn tuyệt đối đuôi xuyên mông/đùi, yếm xuyên ức & tai xuyên sọ!
		_spring_bo.set_radius(0, 0.014)
		_spring_bo.set_radius(1, 0.014)
		_spring_bo.set_radius(2, 0.018)
		_spring_bo.set_radius(3, 0.022)
		for ci_s in 4:
			_spring_bo.set_enable_all_child_collisions(ci_s, true)
		var col_rump := SpringBoneCollisionSphere3D.new()
		col_rump.name = "ColRump"
		col_rump.bone = _id["pelvis"]
		col_rump.radius = 0.248
		col_rump.position_offset = Vector3(0.0, -0.08, 0.145)
		_spring_bo.add_child(col_rump)
		for side_t in [-1.0, 1.0]:
			var col_th := SpringBoneCollisionCapsule3D.new()
			col_th.name = "ColThighL" if side_t < 0.0 else "ColThighR"
			col_th.bone = _id["pelvis"]
			col_th.radius = 0.168
			col_th.height = 0.66
			col_th.position_offset = Vector3(side_t * 0.145, -0.42, 0.195)
			_spring_bo.add_child(col_th)
		var col_brisket := SpringBoneCollisionSphere3D.new()
		col_brisket.name = "ColBrisket"
		col_brisket.bone = _id["thorax"]
		col_brisket.radius = 0.175
		col_brisket.position_offset = Vector3(0.0, -0.24, -0.030)
		_spring_bo.add_child(col_brisket)
		var col_skull := SpringBoneCollisionSphere3D.new()
		col_skull.name = "ColSkull"
		col_skull.bone = _id["head"]
		col_skull.radius = 0.115
		col_skull.position_offset = Vector3(0.0, 0.02, -0.020)
		_spring_bo.add_child(col_skull)
		skel.add_child(_spring_bo)

	skel.skeleton_updated.connect(_cap_nhat_vi_tri_mong_thuc)

	_att_head = BoneAttachment3D.new()
	_att_head.bone_name = "head"
	skel.add_child(_att_head)

	_att_neck = BoneAttachment3D.new()
	_att_neck.bone_name = "neck1"
	skel.add_child(_att_neck)

	# 4) Hitbox Jolt Physics bám sát xương mông (Area3D) & thân bò (StaticBody3D) + VFX điểm chạm xà-lul!
	_tao_hitbox_va_vfx_danh()

	pha = lech_pha
	_breath_phase = lech_pha * TAU
	if external_step:
		set_physics_process(false)


func _tao_hitbox_va_vfx_danh() -> void:
	# Hitbox mông/hông bò (layer 4) đồng bộ 0 trễ theo xương pelvis trong step_biomechanics()
	_rump_area = Area3D.new()
	_rump_area.name = "HitboxMongBo"
	_rump_area.collision_layer = 4
	_rump_area.collision_mask = 0
	_rump_area.monitoring = false
	_rump_area.monitorable = true
	var cs_r := CollisionShape3D.new()
	var cap_r := CapsuleShape3D.new()
	cap_r.radius = 0.27
	cap_r.height = 0.90
	cs_r.shape = cap_r
	cs_r.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	_rump_area.add_child(cs_r)
	_rump_area.position = Vector3(0.0, 1.055, 0.44)
	add_child(_rump_area)

	# Collider thân bò Jolt Physics (AnimatableBody3D layer 2) đồng bộ cả vị trí lẫn trục xương sống pelvis->thorax!
	_body_col = AnimatableBody3D.new()
	_body_col.name = "ThanVaChamBo"
	_body_col.sync_to_physics = false
	_body_col.collision_layer = 2
	_body_col.collision_mask = 0
	var cs_b := CollisionShape3D.new()
	var cap_b := CapsuleShape3D.new()
	cap_b.radius = 0.30
	cap_b.height = 1.86
	cs_b.shape = cap_b
	cs_b.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	_body_col.add_child(cs_b)
	_body_col.position = Vector3(0.0, 0.96, -0.05)
	add_child(_body_col)

	# VFX bụi khô / mồ hôi / giọt bùn bắn tung ngay tại điểm mũi xà-lul chạm mông bò!
	_vfx_cham_gay = GPUParticles3D.new()
	_vfx_cham_gay.name = "VfxChamXaLulBo"
	_vfx_cham_gay.amount = 28
	_vfx_cham_gay.lifetime = 0.36
	_vfx_cham_gay.emitting = false
	_vfx_cham_gay.local_coords = false
	_vfx_cham_gay.visibility_aabb = AABB(Vector3(-8, -4, -8), Vector3(16, 8, 16))
	_vfx_cham_gay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _vfx_hit_pm == null:
		_vfx_hit_pm = ParticleProcessMaterial.new()
		_vfx_hit_pm.direction = Vector3(0.0, 0.8, 0.4)
		_vfx_hit_pm.spread = 56.0
		_vfx_hit_pm.initial_velocity_min = 1.5
		_vfx_hit_pm.initial_velocity_max = 3.8
		_vfx_hit_pm.gravity = Vector3(0.0, -9.8, 0.0)
		_vfx_hit_pm.scale_min = 0.14
		_vfx_hit_pm.scale_max = 0.32
		_vfx_hit_pm.color = Color(0.84, 0.72, 0.54, 0.78)
	_vfx_cham_gay.process_material = _vfx_hit_pm
	if _vfx_hit_qm == null:
		_vfx_hit_qm = QuadMesh.new()
		_vfx_hit_qm.size = Vector2(0.28, 0.28)
		var sm := StandardMaterial3D.new()
		if ResourceLoader.exists("res://assets/vfx/tia_nuoc_vang.png"):
			sm.albedo_texture = load("res://assets/vfx/tia_nuoc_vang.png")
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		sm.roughness = 0.40
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_vfx_hit_qm.material = sm
	_vfx_cham_gay.draw_pass_1 = _vfx_hit_qm
	add_child(_vfx_cham_gay)


## Trả tọa độ thế giới điểm mục tiêu trên mông/hông bò để mũi xà-lul chọc trúng trực tiếp sát bề mặt da (0 trễ!).
func lay_diem_muc_tieu_mong_world() -> Vector3:
	if skel and _id_pelvis >= 0 and skel.is_inside_tree():
		var gp := skel.get_bone_global_pose(_id_pelvis)
		return skel.to_global(gp * Vector3(0.0, 0.03, 0.34))
	return to_global(Vector3(0.0, 1.07, 0.78))


## Trả capsule hitbox trong không gian thế giới [diem_a, diem_b, ban_kinh] khớp sát bề mặt da thực bo.bin (Z_max = 0.899 m!).
## toan_than = false: vùng mông/đùi sau (mặt sau capsule tại z = 0.44 + 0.18 + 0.27 = 0.89 m, trùng 100% HitboxMongBo!).
## toan_than = true : toàn thân từ vai tới mông (dùng khi người chơi đi bộ đánh ngang).
func lay_capsule_mong_world(toan_than := false) -> Array:
	if skel and _id_pelvis >= 0 and skel.is_inside_tree():
		var gp_p := skel.get_bone_global_pose(_id_pelvis)
		if toan_than and _id_thorax >= 0:
			var gp_t := skel.get_bone_global_pose(_id_thorax)
			var p_front := skel.to_global(gp_t * Vector3(0.0, 0.0, -0.32))
			var p_back_full := skel.to_global(gp_p * Vector3(0.0, 0.0, 0.16))
			return [p_front, p_back_full, 0.30]
		var p_mid := skel.to_global(gp_p * Vector3(0.0, 0.02, -0.18))
		var p_back := skel.to_global(gp_p * Vector3(0.0, 0.01, 0.18))
		return [p_mid, p_back, 0.27]
	if toan_than:
		return [to_global(Vector3(0.0, 1.04, -0.66)), to_global(Vector3(0.0, 1.04, 0.60)), 0.30]
	return [to_global(Vector3(0.0, 1.06, 0.26)), to_global(Vector3(0.0, 1.05, 0.62)), 0.27]


## Khoảng cách 3D chính xác giữa 2 đoạn thẳng (p1-q1) và (p2-q2); trả về [closest_on_1, closest_on_2].
static func _diem_gan_nhat_2_doan(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> Array:
	var d1 := q1 - p1
	var d2 := q2 - p2
	var r := p1 - p2
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	var s := 0.0
	var t := 0.0
	if a <= 1e-8 and e <= 1e-8:
		return [p1, p2]
	if a <= 1e-8:
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c := d1.dot(r)
		if e <= 1e-8:
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var b := d1.dot(d2)
			var denom := a * e - b * b
			if denom > 1e-8:
				s = clampf((b * f - c * e) / denom, 0.0, 1.0)
			t = (b * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((b - c) / a, 0.0, 1.0)
	return [p1 + d1 * s, p2 + d2 * t]


## Kiểm tra va chạm vật lý giữa đoạn gậy xà-lul (seg_a_w -> seg_b_w) và capsule mông/thân bò!
func kiem_tra_cham_gay(seg_a_w: Vector3, seg_b_w: Vector3, stick_rad := 0.045, toan_than := false) -> Dictionary:
	var cap := lay_capsule_mong_world(toan_than)
	var ca: Vector3 = cap[0]
	var cb: Vector3 = cap[1]
	var rad: float = float(cap[2]) + stick_rad
	var pair := _diem_gan_nhat_2_doan(seg_a_w, seg_b_w, ca, cb)
	var p_stick: Vector3 = pair[0]
	var p_cap: Vector3 = pair[1]
	var diff := p_stick - p_cap
	var dist := diff.length()
	if dist <= rad:
		var nrm := diff / dist if dist > 1e-5 else global_basis.z.normalized()
		var surface_pt := p_cap + nrm * float(cap[2])
		return {"hit": true, "point": surface_pt, "normal": nrm, "dist": dist, "depth": rad - dist}
	return {"hit": false, "point": p_cap, "normal": Vector3.UP, "dist": dist, "depth": 0.0}


## Nhận cú đánh/chọc xà-lul vật lý tại đúng tọa độ `hit_pos_w`:
## tạo phản xạ giật mình mông/cột sống, bật chân sau, quật đuôi, cụp tai, hất đầu & bắn VFX điểm chạm!
func nhan_cu_danh(hit_pos_w: Vector3, impulse_dir_w: Vector3, luc := 1.0) -> void:
	var k := clampf(luc, 0.25, 1.6)
	_hit_count += 1
	if is_inside_tree():
		var loc := to_local(hit_pos_w)
		_hit_side = clampf(-loc.x * 2.8, -1.0, 1.0)
		if absf(_hit_side) < 0.12:
			_hit_side = 1.0 if (_hit_count % 2 == 0) else -1.0
	_com_vy -= 0.58 * k
	_pitch_vel += 0.38 * k
	_hit_flinch_v += 11.5 * k
	_hit_tail_whip_v += 13.5 * k
	_hit_head_toss_v += 5.4 * k
	_hit_surge = clampf(_hit_surge + 0.95 * k, 0.0, 1.35)
	_hit_ear_pin = clampf(_hit_ear_pin + 0.95 * k, 0.0, 1.0)
	_hit_spring_impulse = impulse_dir_w.normalized() * (2.2 * k) + Vector3.UP * (1.1 * k)
	_blink_t = 0.0
	idle_action = ACT_CALM_CUD
	_act_t = 0.0
	_act_forced = false
	do_mo_hoi = minf(do_mo_hoi + 0.035 * k, 0.98)

	if _vfx_cham_gay and is_inside_tree():
		var flags := GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY
		var out_n := -impulse_dir_w.normalized() * 0.45 + Vector3.UP * 0.85
		for _i in 12:
			var vel := out_n * randf_range(1.4, 3.4) + Vector3(randf_range(-1.4, 1.4), randf_range(0.5, 2.1), randf_range(-1.4, 1.4))
			_vfx_cham_gay.emit_particle(Transform3D(Basis(), hit_pos_w), vel, Color.WHITE, Color.WHITE, flags)


func _cap_nhat_vi_tri_mong_thuc() -> void:
	if not is_inside_tree() or skel == null:
		return
	var sole_off4 := Vector3(0.0, -_hoof_bone_h, 0.0)
	var sole_off3 := Vector3(0.0, -_fetlock_h, -0.025)
	for hi in 4:
		var bid4 := _b4_ids[hi]
		if bid4 >= 0:
			hoof_world_pos[hi] = skel.to_global(skel.get_bone_global_pose(bid4) * sole_off4)
		elif _b3_ids[hi] >= 0:
			hoof_world_pos[hi] = skel.to_global(skel.get_bone_global_pose(_b3_ids[hi]) * sole_off3)


## Trả tọa độ thực điểm buộc dây cương ngay trong khung hiện tại (0 trễ khung hình!).
func diem_day_cuong_global() -> Vector3:
	if skel and _id_head >= 0 and skel.is_inside_tree():
		return skel.to_global(skel.get_bone_global_pose(_id_head) * _rein_anchor_local)
	return to_global(Vector3(0.0, 0.92, -1.20))


## Trả tọa độ điểm buộc dây cương ở mép trong vòng mũi (hướng về hành lang giữa 2 bò -> dây thoát tiếp tuyến, 0 xuyên thịt mõm!).
## inboard_sign = +1.0 cho bò trái (hướng +X vào giữa), -1.0 cho bò phải (hướng -X vào giữa).
func diem_day_cuong_ben_local(to_local_xf: Transform3D, inboard_sign: float) -> Vector3:
	var off := _rein_anchor_local + Vector3(inboard_sign * 0.052, 0.012, 0.014)
	if skel and _id_head >= 0:
		return to_local_xf * (skel.get_bone_global_pose(_id_head) * off)
	return to_local_xf * Vector3(inboard_sign * 0.052, 0.932, -1.176)


## Điền 7 capsule giải phẫu sống khớp sát 100% biên dạng da bo.bin (mông, thân/vai, u vai, cổ, yếm cổ, đầu/má, tai trong)
## vào mảng đã cấp phát sẵn (0 cấp phát mỗi physics tick!) để bộ giải XPBD dây cương tránh va chạm tuyệt đối 0.0 mm.
func dien_capsules_day_cuong(
		to_local_xf: Transform3D,
		out_a: PackedVector3Array,
		out_b: PackedVector3Array,
		out_r: PackedFloat32Array,
		out_bias: PackedVector3Array,
		idx: int,
		inboard_sign: float
) -> int:
	if skel == null or _id_pelvis < 0 or _id_thorax < 0 or _id_neck1 < 0 or _id_neck2 < 0 or _id_head < 0:
		return idx
	var gp_p := skel.get_bone_global_pose(_id_pelvis)
	var gp_t := skel.get_bone_global_pose(_id_thorax)
	var gp_n1 := skel.get_bone_global_pose(_id_neck1)
	var gp_n2 := skel.get_bone_global_pose(_id_neck2)
	var gp_h := skel.get_bone_global_pose(_id_head)
	# Hướng đẩy ưu tiên NGANG vào hành lang mở giữa 2 con bò (0 đẩy ngược lên lưng bò hay ép tụt sâu xuống ngực!)
	var ax_x := to_local_xf.basis.x.normalized()
	var ax_y := to_local_xf.basis.y.normalized()
	var bias_in := (ax_x * inboard_sign + ax_y * 0.04).normalized()
	var bias_up := (ax_x * inboard_sign * 0.88 + ax_y * 0.48).normalized()

	# 0) Mông / hông sau (bo.bin z=+0.28..+0.78, max|x|=0.327m)
	out_a[idx] = to_local_xf * (gp_p * Vector3(0.0, -0.01, 0.24))
	out_b[idx] = to_local_xf * (gp_p * Vector3(0.0, -0.01, -0.18))
	out_r[idx] = 0.335
	out_bias[idx] = bias_in
	idx += 1

	# 1) Thân giữa / bụng / lồng ngực / vai trước (bo.bin max|x|=0.307m)
	out_a[idx] = to_local_xf * (gp_p * Vector3(0.0, -0.03, -0.14))
	out_b[idx] = to_local_xf * (gp_t * Vector3(0.0, -0.02, -0.22))
	out_r[idx] = 0.320
	out_bias[idx] = bias_in
	idx += 1

	# 2) U vai bò Bảy Núi (bo.bin y_max=1.513m)
	out_a[idx] = to_local_xf * (gp_t * Vector3(0.0, 0.22, -0.10))
	out_b[idx] = to_local_xf * (gp_t * Vector3(0.0, 0.39, -0.05))
	out_r[idx] = 0.180
	out_bias[idx] = bias_up
	idx += 1

	# 3) Cổ trên + vòng cổ đỏ (neck1 -> neck2, bo.bin max|x|=0.179m + đệm vòng cổ -> 0.208m)
	out_a[idx] = to_local_xf * (gp_n1 * Vector3(0.0, -0.02, 0.06))
	out_b[idx] = to_local_xf * (gp_n2 * Vector3(0.0, -0.03, -0.06))
	out_r[idx] = 0.208
	out_bias[idx] = bias_in
	idx += 1

	# 4) Yếm cổ & ức trước (bo.bin y=0.58..1.00m)
	out_a[idx] = to_local_xf * (gp_n1 * Vector3(0.0, -0.24, 0.04))
	out_b[idx] = to_local_xf * (gp_n2 * Vector3(0.0, -0.27, 0.04))
	out_r[idx] = 0.185
	out_bias[idx] = bias_in
	idx += 1

	# 5) Đầu / gốc sừng trong / gò má / hàm (dừng cách vòng mũi 12 cm để dây bám gọn vòng mũi mà không cắt má hay gốc sừng!)
	out_a[idx] = to_local_xf * (gp_h * Vector3(0.0, 0.06, 0.02))
	out_b[idx] = to_local_xf * (gp_h * Vector3(0.0, -0.11, -0.10))
	out_r[idx] = 0.145
	out_bias[idx] = bias_in
	idx += 1

	# 6) Tai phía trong hành lang (ear_R của bò trái hoặc ear_L của bò phải): khớp kích thước thật bo.bin, đẩy gọn vào trong & hơi dưới tai!
	var id_ear := _id_ear_R if inboard_sign > 0.0 else _id_ear_L
	if id_ear >= 0:
		var gp_e := skel.get_bone_global_pose(id_ear)
		out_a[idx] = to_local_xf * (gp_e * Vector3.ZERO)
		out_b[idx] = to_local_xf * (gp_e * Vector3(inboard_sign * 0.13, -0.04, 0.0))
		out_r[idx] = 0.048
		out_bias[idx] = (ax_x * inboard_sign * 0.82 - ax_y * 0.57).normalized()
		idx += 1
	return idx


## Trả tọa độ thực điểm tỳ ách gỗ ngay trong khung hiện tại (0 trễ khung hình!).
func diem_ach_global() -> Vector3:
	if skel and _id_neck1 >= 0 and skel.is_inside_tree():
		return skel.to_global(skel.get_bone_global_pose(_id_neck1) * _yoke_anchor_local)
	return to_global(Vector3(0.0, 1.24, -0.58))


func hoof_impact_power() -> float:
	return _hoof_impact


func dat_goc_cua(yaw_rate: float) -> void:
	_yaw_turn = clampf(yaw_rate, -1.5, 1.5)


## Chủ động kích hoạt một trong 6 hành vi đứng yên / đi chậm (dùng cho cutscene, điểm nhấn sự kiện hoặc kiểm thử):
## 0=NHAI_NGHI, 1=CUI_NGUI_BUN, 2=QUAY_NHIN_TO_MO, 3=KHI_MUI_LAC_DAU, 4=RUNG_DA_QUAT_DUOI, 5=CHUYEN_CHAN_NGHI
func dat_hanh_dong_nghi(act_id: int, dur := 3.6, side := 1.0) -> void:
	idle_action = clampi(act_id, ACT_CALM_CUD, ACT_WEIGHT_REST_SHIFT)
	_act_t = 0.0
	_act_dur = maxf(dur, 0.5)
	_act_side = -1.0 if side < 0.0 else 1.0
	_act_forced = true
	_blink_look_done = false
	if idle_action == ACT_WEIGHT_REST_SHIFT:
		_rest_hind_leg = 2 if _act_side > 0.0 else 3
	elif idle_action == ACT_SNORT_SHAKE:
		_ear_flick_L = 1.0
		_ear_flick_R = 1.0


func kich_hoat_chop_mat() -> void:
	_blink_t = 0.0


## Phản xạ vật lý thực khi hai đôi bò áp sát cọ vai/hông nhau trên đường đua (side = +1 bị đẩy sang phải, -1 sang trái).
func nhan_va_cham_hong(side: float, intensity := 0.8) -> void:
	if _bump_cd > 0.0:
		return
	var k := clampf(intensity, 0.2, 1.4)
	var s_dir := 1.0 if side >= 0.0 else -1.0
	_bump_cd = 0.34
	_com_vx += s_dir * 0.42 * k
	_roll_vel += s_dir * 0.85 * k
	_hump_vr += s_dir * 1.15 * k
	_hit_ear_pin = maxf(_hit_ear_pin, 0.45 * k)
	_brow_cur = maxf(_brow_cur, 0.65)
	_glance_tgt = clampf(-s_dir * 0.34, -0.45, 0.45)
	_blink_t = 0.0


func reset_pin_state() -> void:
	for li in 4:
		_hoof_pinned[li] = false
		_prev_stance[li] = 0.0
		_pastern_v[li] = 0.0
		_pastern_vel[li] = 0.0
	_terrain_pitch = 0.0
	_terrain_roll = 0.0
	_terrain_y_avg = 0.0
	_com_x = 0.0; _com_vx = 0.0
	_com_y = 0.0; _com_vy = 0.0
	_com_z = 0.0; _com_vz = 0.0
	_pitch_v = 0.0; _pitch_vel = 0.0
	_roll_v = 0.0; _roll_vel = 0.0
	_neck_p = 0.0; _neck_vp = 0.0
	_head_p = 0.0; _head_vp = 0.0
	_head_yaw = 0.0; _yaw_turn = 0.0
	_hump_p = 0.0; _hump_vp = 0.0
	_hump_r = 0.0; _hump_vr = 0.0
	_belly_x = 0.0; _belly_vx = 0.0
	_belly_y = 0.0; _belly_vy = 0.0
	_belly_z = 0.0; _belly_vz = 0.0
	_hit_flinch = 0.0; _hit_flinch_v = 0.0
	_hit_tail_whip = 0.0; _hit_tail_whip_v = 0.0
	_hit_head_toss = 0.0; _hit_head_toss_v = 0.0
	_hit_surge = 0.0; _hit_ear_pin = 0.0
	_world_vel = Vector3.ZERO
	_bump_cd = 0.0
	_has_prev_pos = false
	_has_last_tgt = false
	_paw_active = false
	_paw_t = 0.0
	_paw_timer = 0.9 + fposmod(absf(lech_pha * 3.7), 1.2)
	idle_action = ACT_CALM_CUD
	_act_t = 0.0
	_act_dur = 1.8 + fposmod(absf(lech_pha * 3.1), 1.6)
	_act_forced = false
	_act_v_env = 0.0
	_rest_hind_k = 0.0
	_blink_t = -1.0
	_blink_timer = 1.8 + fposmod(absf(lech_pha * 5.3), 2.4)
	_blink_look_done = false
	_eye_yaw_cur = 0.0
	_nostril_cur = 0.0
	_chew_lip_cur = 0.0
	_brow_cur = 0.08
	_twitch_cur = 0.0
	_lid_L_cur = 0.0
	_lid_R_cur = 0.0
	_hit_flinch = 0.0
	_hit_flinch_v = 0.0
	_hit_surge = 0.0
	_hit_tail_whip = 0.0
	_hit_tail_whip_v = 0.0
	_hit_head_toss = 0.0
	_hit_head_toss_v = 0.0
	_hit_ear_pin = 0.0
	_hit_spring_impulse = Vector3.ZERO
	_hit_count = 0


static func _chu_ky_mong(p: float, duty: float, mud_d: float, retract_amt := 0.0) -> Vector4:
	p = fposmod(p, 1.0)
	if p < duty:
		var u := p / duty
		var impact_peak := sin(PI * clampf(u * 2.4, 0.0, 1.0)) * pow(1.0 - u, 0.85)
		var push_peak := 0.68 * sin(PI * clampf((u - 0.16) / 0.84, 0.0, 1.0))
		return Vector4(1.0 - 2.0 * u, 0.0, clampf(impact_peak + push_peak, 0.0, 1.28), 1.0)
	var s := (p - duty) / maxf(1.0 - duty, 0.05)
	# Lực hút bùn trễ nhẹ đầu pha nhấc chân -> vung mạnh vượt đỉnh trước (protraction) -> THU CHÂN NGƯỢC (retraction) khớp vận tốc đất trước khi tiếp đất!
	var s_mud := pow(s, 1.0 + 0.18 * mud_d)
	var ease_z := s_mud * s_mud * (3.0 - 2.0 * s_mud)
	var u_ret := clampf((s - 0.50) / 0.50, 0.0, 1.0)
	var pro_ret := retract_amt * (u_ret * u_ret) * (1.0 - u_ret) * 6.75
	var u_lift := clampf(s + (0.18 + 0.08 * mud_d) * s * (1.0 - s), 0.0, 1.0)
	var lift := pow(sin(PI * u_lift), lerpf(1.85, 1.62, mud_d)) * (1.0 + 0.24 * mud_d)
	return Vector4(-1.0 + 2.0 * (ease_z + pro_ret), clampf(lift, 0.0, 1.32), 0.0, 0.0)


func _physics_process(dt: float) -> void:
	if external_step:
		return
	step_biomechanics(dt)


func step_biomechanics(dt: float) -> void:
	_t += dt
	var dt_c := clampf(dt, 0.0001, 0.05)
	if dt_c != _exp_dt:
		_exp_dt = dt_c
		_ek_12 = 1.0 - exp(-dt_c * 1.2)
		_ek_95 = 1.0 - exp(-dt_c * 9.5)
		_ek_14 = 1.0 - exp(-dt_c * 14.0)
		_ek_75 = 1.0 - exp(-dt_c * 7.5)
		_ek_70 = 1.0 - exp(-dt_c * 7.0)
		_ek_16 = 1.0 - exp(-dt_c * 16.0)
		_ek_120 = 1.0 - exp(-dt_c * 12.0)
		_ek_28 = 1.0 - exp(-dt_c * 2.8)
		_ek_68 = 1.0 - exp(-dt_c * 6.8)
		_ek_56 = 1.0 - exp(-dt_c * 56.0)
		_ek_26 = 1.0 - exp(-dt_c * 26.0)
		_ek_18 = 1.0 - exp(-dt_c * 18.0)
		_ek_85 = 1.0 - exp(-dt_c * 8.5)
		_ek_32 = 1.0 - exp(-dt_c * 32.0)

	var in_tree := is_inside_tree()
	var xf_g := global_transform if in_tree else Transform3D.IDENTITY
	var xf_bt := xf_g.basis.transposed()
	var xf_g_inv := Transform3D(xf_bt, -(xf_bt * xf_g.origin)) if in_tree else Transform3D.IDENTITY

	var inst_spd := 0.0
	if in_tree:
		var cur_wp := xf_g.origin
		if _has_prev_pos and dt > 0.0005:
			var disp := cur_wp - _prev_world_pos
			if disp.length_squared() < 9.0:
				var inst_vel := disp / dt
				inst_spd = inst_vel.length()
				_world_vel = _world_vel.lerp(inst_vel, _ek_14)
			else:
				for li in 4:
					_hoof_pinned[li] = false
		_prev_world_pos = cur_wp
		_has_prev_pos = true

	var w_spd := _world_vel.length()
	var v := toc_do
	if v < 0.05 and w_spd > 0.10:
		v = w_spd

	# Chuyển tiếp mượt 4 chế độ vận động thực + trễ Schmitt-trigger chống lật dáng khi tốc độ dao động quanh ranh giới!
	var move_amt := smoothstep(0.06, 0.45, v)
	var w_idle := 1.0 - move_amt
	var t_wt := smoothstep(1.9, 2.9, v)
	var t_tg := smoothstep(4.6, 6.2, v)
	var w_walk := move_amt * (1.0 - t_wt)
	var w_trot := move_amt * t_wt * (1.0 - t_tg)
	var w_gallop := move_amt * t_tg
	if not _off_inited:
		gait_mode = 0 if v < 0.20 else (1 if v < 2.40 else (2 if v < 5.40 else 3))
	else:
		if gait_mode == 0 and v > 0.28:
			gait_mode = 1
		if gait_mode == 1 and v > 2.75:
			gait_mode = 2
		if gait_mode == 2 and v > 5.80:
			gait_mode = 3
		if gait_mode == 3 and v < 4.95:
			gait_mode = 2
		if gait_mode == 2 and v < 2.05:
			gait_mode = 1
		if gait_mode == 1 and v < 0.12:
			gait_mode = 0

	var phi := clampf((v - 1.8) / 5.8, 0.0, 1.0)
	var mud_d := clampf(do_sau_bun, 0.0, 1.0)
	var pull := clampf(luc_keo, 0.0, 1.4)

	# Tích phân lò xo phản xạ bị đánh xà-lul (ổn định vô điều kiện ở mọi FPS/dt!)
	var sp_hf := _spring_imp(_hit_flinch, _hit_flinch_v, 0.0, 185.0, 15.0, dt_c)
	_hit_flinch = clampf(sp_hf.x, -0.35, 0.55); _hit_flinch_v = sp_hf.y
	var sp_ht := _spring_imp(_hit_tail_whip, _hit_tail_whip_v, 0.0, 110.0, 9.5, dt_c)
	_hit_tail_whip = clampf(sp_ht.x, -0.55, 0.85); _hit_tail_whip_v = sp_ht.y
	var sp_hh := _spring_imp(_hit_head_toss, _hit_head_toss_v, 0.0, 95.0, 11.5, dt_c)
	_hit_head_toss = clampf(sp_hh.x, -0.25, 0.42); _hit_head_toss_v = sp_hh.y
	_hit_surge = maxf(_hit_surge - dt_c * 1.35, 0.0)
	_hit_ear_pin = maxf(_hit_ear_pin - dt_c * 2.1, 0.0)
	_hit_spring_impulse = _hit_spring_impulse.lerp(Vector3.ZERO, _ek_14)
	var surge := clampf(maxf(thuc_xung, _hit_surge), 0.0, 1.35)

	# 1) Bước đi/kiệu/phi gắn 1:1 vận tốc thực + co sải chuẩn ĐI CHẬM (`0.12..1.5 m/s`) + đổi chân dẫn khi phi!
	var fatigue := clampf(1.0 - suc_ben_bo, 0.0, 0.88)
	var is_pre := race_phase == 1 and v < 0.35
	var is_post := race_phase == 2 or race_phase == 3
	var is_post_win := race_phase == 3
	var pre_tens := clampf(countdown_tension, 0.0, 1.0) if is_pre else 0.0
	var post_pant := clampf(1.0 - post_race_recovery * 0.62, 0.35, 1.0) if is_post else 0.0

	var yaw_eff := _yaw_turn if absf(_yaw_turn) > 0.01 else clampf(gia_toc_ngang * 0.12, -0.8, 0.8)
	if yaw_eff > 0.18:
		gallop_lead = -1
	elif yaw_eff < -0.18:
		gallop_lead = 1

	# Đi chậm (`0.12..1.5 m/s`): co ngắn sải chân tự nhiên (0.46 -> 1.02m) & tăng duty (0.78 -> 0.68) cho bước nặng chắc!
	var slow_k := clampf((v - 0.12) / 1.38, 0.0, 1.0)
	var walk_duty := lerpf(0.78, 0.68, slow_k)
	var walk_stride := lerpf(0.46, 1.02, pow(slow_k, 0.72))
	var duty := clampf(walk_duty * (1.0 - t_wt) + 0.46 * t_wt * (1.0 - t_tg) + 0.285 * t_tg + 0.025 * mud_d, 0.27, 0.80)
	var stride_raw := (walk_stride * (1.0 - t_wt) + 1.52 * t_wt * (1.0 - t_tg) + 2.46 * t_tg) * (1.0 - 0.04 * mud_d) * (1.0 - 0.05 * fatigue)
	var stride_len := minf(stride_raw, 0.64 / duty)
	if v > 0.06:
		_prev_pha = pha
		pha = fposmod(pha + (v * dt_c) / stride_len, 1.0)
		if pha < _prev_pha:
			_stride_idx += 1
			for li_v in 4:
				_leg_var[li_v] = sin(float(_stride_idx) * (2.37 + float(li_v) * 1.13) + lech_pha * 17.0)

	# Pha 4 chân chuẩn bò thật + đổi chân dẫn trái/phải tự nhiên khi phi nước đại vào cua:
	# - Đi bộ 4 nhịp chéo bên: RL(0.00) -> FL(0.25) -> RR(0.50) -> FR(0.75)
	# - Chạy kiệu 2 nhịp đối chéo: (RL:0.00, FR:0.03) <-> (RR:0.50, FL:0.53)
	# - Phi nước đại chân dẫn TRÁI (FL dẫn): RR(0.86) -> RL(0.00) -> FR(0.34) -> FL(0.48)
	# - Phi nước đại chân dẫn PHẢI (FR dẫn): RL(0.00) -> RR(0.14) -> FL(0.48) -> FR(0.62)
	var off_tgt_0 := 0.25 if gait_mode <= 1 else (0.53 if gait_mode == 2 else 0.48)
	var off_tgt_1 := 0.75 if gait_mode <= 1 else (0.03 if gait_mode == 2 else (0.34 if gallop_lead < 0 else 0.62))
	var off_tgt_3 := 0.50 if gait_mode <= 2 else (0.86 if gallop_lead < 0 else 0.14)
	if not _off_inited:
		_off_arr[0] = off_tgt_0; _off_arr[1] = off_tgt_1; _off_arr[2] = 0.0; _off_arr[3] = off_tgt_3
		_off_inited = true
	else:
		# Đổi pha dáng đi & đổi chân dẫn chủ yếu khi chân ĐANG NHẤC TRÊN KHÔNG (0 cấp phát mảng mỗi tick!)
		_off_arr[2] = 0.0
		var k_o0 := _ek_12 if _st_arr[0].w > 0.5 else _ek_95
		_off_arr[0] = fposmod(_off_arr[0] + (fposmod(off_tgt_0 - _off_arr[0] + 0.5, 1.0) - 0.5) * k_o0, 1.0)
		var k_o1 := _ek_12 if _st_arr[1].w > 0.5 else _ek_95
		_off_arr[1] = fposmod(_off_arr[1] + (fposmod(off_tgt_1 - _off_arr[1] + 0.5, 1.0) - 0.5) * k_o1, 1.0)
		var k_o3 := _ek_12 if _st_arr[3].w > 0.5 else _ek_95
		_off_arr[3] = fposmod(_off_arr[3] + (fposmod(off_tgt_3 - _off_arr[3] + 0.5, 1.0) - 0.5) * k_o3, 1.0)

	var retract_amt := 0.035 * w_walk + 0.085 * w_trot + 0.115 * w_gallop
	var hind_drive := 0.0
	var front_brake := 0.0
	var walk_vault := 0.0
	for li in 4:
		var p_leg := fposmod(pha - _off_arr[li], 1.0)
		var st := _chu_ky_mong(p_leg, duty, mud_d, retract_amt)
		_st_arr[li] = st
		if p_leg < duty:
			_stance_u[li] = p_leg / maxf(duty, 0.05)
			_swing_s[li] = 0.0
		else:
			_stance_u[li] = 0.0
			_swing_s[li] = (p_leg - duty) / maxf(1.0 - duty, 0.05)
		var stance_now := st.w * move_amt
		var td := 1.0 if (_prev_stance[li] < 0.5 and stance_now >= 0.5) else 0.0
		var lo := 1.0 if (_prev_stance[li] >= 0.5 and stance_now < 0.5) else 0.0
		_prev_stance[li] = stance_now
		hoof_stance[li] = stance_now
		hoof_touchdown[li] = td
		hoof_liftoff[li] = lo
		hoof_impacts[li] = clampf(maxf(st.z * move_amt, td * 0.98) * (0.35 + 0.65 * maxf(phi, w_trot * 0.5)), 0.0, 1.0)
		if st.w > 0.5:
			walk_vault += cos(st.x * PI * 0.5) * 0.25
		if li >= 2:
			hind_drive += maxf(-st.x, 0.0) * stance_now
		else:
			front_brake += maxf(st.x, 0.0) * stance_now
	stride_drive = clampf(hind_drive * 0.65 + _hit_surge * 0.25, 0.0, 1.2)

	# 2) Lực phản đất (GRF), Khóa nhịp thở–bước 1:1 khi phi & Trọng tâm 3D (X/Y/Z surge) chuẩn bò thật!
	var grf_FL: float = _st_arr[0].z * move_amt
	var grf_FR: float = _st_arr[1].z * move_amt
	var grf_RL: float = _st_arr[2].z * move_amt
	var grf_RR: float = _st_arr[3].z * move_amt
	var grf_front := grf_FL + grf_FR
	var grf_rear := grf_RL + grf_RR
	var grf_left := grf_FL + grf_RL
	var grf_right := grf_FR + grf_RR
	_hoof_impact = clampf((grf_rear + grf_front) * 0.45, 0.0, 1.0)

	# Dậm móng cào bùn trước giờ xuất phát (`PRE_RACE`, 5 đốt giải phẫu đầy đủ: nâng vai + gập cổ chân + cào bùn bắn nước!)
	var paw_u := 0.0
	var paw_lift_n := 0.0
	if is_pre and v < 0.20:
		if _paw_active:
			_paw_t += dt_c
			paw_u = clampf(_paw_t / 0.78, 0.0, 1.0)
			if _paw_t >= 0.78:
				_paw_active = false
				_paw_t = 0.0
				_paw_timer = 1.85 + fposmod(absf(sin(_t * 9.7 + lech_pha * 13.0) * 17.3), 1.45)
			else:
				paw_lift_n = sin(paw_u * PI)
		else:
			_paw_timer -= dt_c
			# Dừng cào bùn trong 0.4s cuối trước "THẢ BÒ!" (pre_tens > 0.88) để ghim chặt 4 móng sẵn sàng phóng!
			if _paw_timer <= 0.0 and pre_tens < 0.88:
				_paw_active = true
				_paw_t = 0.0
				_paw_leg = 0 if ((int(_t * 1.7 + lech_pha * 5.0) % 2) == 0) else 1
	else:
		_paw_active = false
		_paw_t = 0.0

	# 2b) Máy trạng thái 6 hành vi hữu cơ khi ĐỨNG YÊN (`v < 0.18`) & ĐI CHẬM (`0.18..1.65 m/s`, tự nhường chỗ ngay khi đua/bị thúc!)
	var allow_idle_act := (race_phase == 0) and (v < 1.65) and (_hit_flinch < 0.08)
	var act_v_tgt := (1.0 - smoothstep(1.22, 1.65, v)) if allow_idle_act else 0.0
	_act_v_env = lerpf(_act_v_env, act_v_tgt, _ek_75)
	if allow_idle_act:
		if v > 0.22 and (idle_action == ACT_SNORT_SHAKE or idle_action == ACT_WEIGHT_REST_SHIFT) and not _act_forced:
			idle_action = ACT_CALM_CUD
			_act_t = 0.0
			_act_dur = 2.0
		_act_t += dt_c
		if _act_t >= _act_dur:
			_act_t = 0.0
			_act_forced = false
			_act_seq += 1
			_blink_look_done = false
			var h_a := fposmod(absf(sin(float(_act_seq) * 7.91 + lech_pha * 17.3 + _t * 0.37) * 53.1), 1.0)
			_act_side = 1.0 if ((_act_seq + int(absf(lech_pha * 11.0)) + (1 if h_a > 0.72 else 0)) % 2 == 0) else -1.0
			if v < 0.18:
				var idx_c := (_act_seq + int(absf(lech_pha * 13.0))) % _IDLE_CYCLE.size()
				idle_action = int(_IDLE_CYCLE[idx_c])
				if idle_action == ACT_SNORT_SHAKE:
					_act_dur = 2.1 + h_a * 0.7
				elif idle_action == ACT_WEIGHT_REST_SHIFT:
					_act_dur = 3.8 + h_a * 1.4
					_rest_hind_leg = 2 if _act_side > 0.0 else 3
				elif idle_action == ACT_CALM_CUD:
					_act_dur = 2.4 + h_a * 1.2
				else:
					_act_dur = 3.0 + h_a * 1.3
			else:
				var idx_s := (_act_seq + int(absf(lech_pha * 11.0))) % _SLOW_CYCLE.size()
				idle_action = int(_SLOW_CYCLE[idx_s])
				_act_dur = 2.6 + h_a * 1.3
	else:
		if not _act_forced:
			idle_action = ACT_CALM_CUD
			_act_t = 0.0
			_act_dur = 1.8

	var act_u := clampf(_act_t / maxf(_act_dur, 0.5), 0.0, 1.0)
	var act_trap := smoothstep(0.0, 0.18, act_u) * (1.0 - smoothstep(0.82, 1.0, act_u))
	var act_env := act_trap * _act_v_env
	var sniff_env := act_env if idle_action == ACT_SNIFF_GROUND else 0.0
	var look_env := (smoothstep(0.10, 0.28, act_u) * (1.0 - smoothstep(0.76, 0.96, act_u)) * _act_v_env) if idle_action == ACT_CURIOUS_LOOK else 0.0
	var look_eye_env := (smoothstep(0.0, 0.12, act_u) * (1.0 - smoothstep(0.78, 0.94, act_u)) * _act_v_env) if idle_action == ACT_CURIOUS_LOOK else 0.0
	var snort_env := (act_env * w_idle) if idle_action == ACT_SNORT_SHAKE else 0.0
	var twitch_act_env := act_env if idle_action == ACT_FLANK_TWITCH_SWISH else 0.0
	var rest_tgt := (act_env * w_idle) if (idle_action == ACT_WEIGHT_REST_SHIFT and v < 0.14 and not _paw_active) else 0.0
	_rest_hind_k = lerpf(_rest_hind_k, rest_tgt, _ek_70 if rest_tgt > 0.01 else _ek_16)
	if idle_action == ACT_CURIOUS_LOOK and act_u > 0.74 and not _blink_look_done and _act_v_env > 0.35:
		_blink_look_done = true
		_blink_t = 0.0
	if idle_action == ACT_FLANK_TWITCH_SWISH and act_u > 0.14 and act_u < 0.22:
		if _act_side < 0.0:
			_ear_flick_L = maxf(_ear_flick_L, 0.85)
		else:
			_ear_flick_R = maxf(_ear_flick_R, 0.85)
	if idle_action == ACT_SNORT_SHAKE and act_u > 0.26 and act_u < 0.42:
		_ear_flick_L = maxf(_ear_flick_L, 0.95)
		_ear_flick_R = maxf(_ear_flick_R, 0.95)

	# Khớp nhịp thở sinh lý: bình thường chậm khi đứng, hưng phấn khi TRƯỚC ĐUA, khóa 1:1 khi PHI, và thở dốc sâu khi SAU ĐUA!
	var free_br_hz := lerpf(0.36, 1.45, clampf(w_walk * 0.25 + w_trot * 0.65 + pull * 0.25 + fatigue * 0.35, 0.0, 1.0))
	if is_pre:
		free_br_hz = lerpf(0.84, 1.32, pre_tens)
	elif is_post:
		free_br_hz = maxf(free_br_hz, lerpf(0.82, 1.68, post_pant))
	var stride_hz := (v / stride_len) if v > 0.06 else free_br_hz
	var eff_br_hz := lerpf(free_br_hz, stride_hz, w_gallop)
	_breath_phase = fposmod(_breath_phase + dt_c * eff_br_hz * TAU, TAU)
	if w_gallop > 0.05:
		var target_br := fposmod((pha + 0.18) * TAU, TAU)
		var d_br := fposmod(target_br - _breath_phase + PI, TAU) - PI
		_breath_phase = fposmod(_breath_phase + d_br * w_gallop * _ek_120, TAU)
	var br_amp := 0.45 + 0.65 * clampf(phi + w_trot * 0.35 + pull * 0.30 + fatigue * 0.35, 0.0, 1.0)
	if is_pre:
		br_amp = maxf(br_amp, 0.72 + 0.34 * pre_tens)
	elif is_post:
		br_amp = maxf(br_amp, 0.75 + 0.62 * post_pant)
	var breath_sig := sin(_breath_phase) * br_amp

	var tho := breath_sig * 0.0058 * (1.0 - 0.35 * phi)
	_bump_cd = maxf(_bump_cd - dt_c, 0.0)

	# Tính chính xác cao độ & độ dốc mặt bùn 3D dưới cả 4 móng (`FL/FR/RL/RR`) trước khi giải trọng tâm & cột sống! (0 cấp phát mảng!)
	var leg_floor_y := _leg_floor_y
	var leg_mud_arr := _leg_mud_arr
	for li_z in 4:
		leg_floor_y[li_z] = 0.0
		leg_mud_arr[li_z] = mud_d
	if in_tree:
		if use_per_hoof_ground:
			var by := xf_g.origin.y
			for li_g in 4:
				leg_floor_y[li_g] = clampf(hoof_ground_y[li_g] - by, -0.32, 0.32)
				leg_mud_arr[li_g] = clampf(hoof_mud_depth[li_g], 0.0, 1.0)
		elif use_ground_y:
			var flat_dy := clampf(ground_y_world - xf_g.origin.y, -0.18, 0.18)
			for li_g in 4:
				leg_floor_y[li_g] = flat_dy
	var fy_front := 0.5 * (leg_floor_y[0] + leg_floor_y[1])
	var fy_rear := 0.5 * (leg_floor_y[2] + leg_floor_y[3])
	var fy_left := 0.5 * (leg_floor_y[0] + leg_floor_y[2])
	var fy_right := 0.5 * (leg_floor_y[1] + leg_floor_y[3])
	var k_ter := _ek_14
	_terrain_y_avg = lerpf(_terrain_y_avg, clampf(0.25 * (leg_floor_y[0] + leg_floor_y[1] + leg_floor_y[2] + leg_floor_y[3]), -0.16, 0.16), k_ter)
	_terrain_pitch = lerpf(_terrain_pitch, clampf(atan2(fy_front - fy_rear, 1.093), -0.28, 0.28), k_ter)
	_terrain_roll = lerpf(_terrain_roll, clampf(atan2(fy_left - fy_right, 0.314), -0.22, 0.22), k_ter)

	# Nghiêng thân hướng tâm quanh CHÍNH 4 MÓNG khi vào cua (khử 100% lỗi bò ngoài cua hở đất/bò trong cua chìm đất!) + chuyển trọng tâm phanh/tăng tốc!
	var bank_rad := clampf(goc_nghieng_cua, -0.24, 0.24)
	var bank_com_x := -sin(bank_rad) * 0.24
	var bank_com_y := -(1.0 - cos(bank_rad)) * 0.42
	var decel_k := clampf(-gia_toc_doc / 5.5, 0.0, 1.0)
	var accel_k := clampf(gia_toc_doc / 5.0, 0.0, 1.0)

	var idle_relax := -0.011 * w_idle
	var pre_crouch := -0.024 * pre_tens * w_idle
	var brake_squat := -(0.020 * decel_k + 0.015 * accel_k) * move_amt
	var sink_mud := -(0.015 * w_walk + 0.025 * w_trot + (0.048 + 0.040 * mud_d) * w_gallop) - (0.018 * mud_d + 0.008 * pull) * move_amt
	var walk_heave := (walk_vault * 0.028 - 0.014) * w_walk
	var trot_heave := ((grf_rear + grf_front) * 0.026 - 0.020) * w_trot
	var gallop_heave := ((grf_rear + grf_front) * 0.046 - 0.034) * w_gallop
	var target_y := _terrain_y_avg + idle_relax + pre_crouch + bank_com_y + brake_squat + walk_heave + trot_heave + gallop_heave + tho + sink_mud
	var sp_y := _spring_imp(_com_y, _com_vy, target_y, 140.0, 17.5, dt_c)
	_com_y = clampf(sp_y.x, -0.125, 0.095); _com_vy = sp_y.y

	# Chuyển trọng tâm ngang tự nhiên: nghiêng hướng tâm vào cua + tỳ sang 3 chân trụ khi dậm móng/nghỉ + lắc nặng khi đi chậm!
	var idle_shift := (sin(_t * 0.37 + lech_pha * 4.0) + 0.55 * sin(_t * 0.19 + lech_pha * 9.0)) * (0.006 if is_pre else 0.0105) * w_idle * (1.0 - 0.65 * _rest_hind_k)
	var rest_shift_x := _act_side * 0.020 * _rest_hind_k
	var paw_shift_x := ((0.018 if _paw_leg == 0 else -0.018) * paw_lift_n) if _paw_active else 0.0
	var walk_sway_x := (grf_RR - grf_RL) * lerpf(0.020, 0.016, slow_k) * w_walk
	var sp_x := _spring_imp(_com_x, _com_vx, bank_com_x + idle_shift + rest_shift_x + paw_shift_x + walk_sway_x, 92.0, 14.5, dt_c)
	_com_x = clampf(sp_x.x, -0.088, 0.088); _com_vx = sp_x.y

	# Nhịp chồm dọc thân (`_com_z`): ghìm phanh lùi trọng tâm về hông sau (+Z), đạp phóng/đếm ngược chồm vai tới trước (-Z)!
	var pre_lean_z := -0.024 * pre_tens * w_idle
	var brake_shift_z := (0.022 * decel_k - 0.016 * accel_k) * move_amt
	var tgt_z := pre_lean_z + brake_shift_z + (-hind_drive * 0.048 + front_brake * 0.036) * (0.14 * w_walk + 0.42 * w_trot + 1.0 * w_gallop) \
			- clampf(gia_toc_doc * 0.0024, -0.014, 0.014) * move_amt
	var sp_z := _spring_imp(_com_z, _com_vz, tgt_z, 195.0, 14.5, dt_c)
	_com_z = clampf(sp_z.x, -0.040, 0.040); _com_vz = sp_z.y

	var pitch_amp := (2.2 * _DEG) * w_walk + (3.4 * _DEG) * w_trot + (6.2 * _DEG) * w_gallop
	var brake_pitch := ((5.8 * _DEG) * decel_k - (2.2 * _DEG) * accel_k) * move_amt
	var target_pitch := _terrain_pitch * 0.72 + brake_pitch + (grf_front - grf_rear) * pitch_amp - (2.4 * _DEG) * pull * move_amt
	var sp_p := _spring_imp(_pitch_v, _pitch_vel, target_pitch, 122.0, 15.5, dt_c)
	_pitch_v = clampf(sp_p.x, -0.22, 0.22); _pitch_vel = sp_p.y

	var turn_lean := clampf(-gia_toc_ngang * 0.016, -0.12, 0.12)
	var bank_roll_pelvis := -bank_rad * 0.68
	var roll_amp := (3.0 * _DEG) * w_walk + (2.0 * _DEG) * w_trot + (2.6 * _DEG) * w_gallop
	var target_roll := _terrain_roll * 0.65 + bank_roll_pelvis + (grf_left - grf_right) * roll_amp + turn_lean * 0.25 + idle_shift * 1.6
	var sp_r := _spring_imp(_roll_v, _roll_vel, target_roll, 112.0, 15.0, dt_c)
	_roll_v = clampf(sp_r.x, -0.24, 0.24); _roll_vel = sp_r.y

	if _id_pelvis >= 0:
		skel.set_bone_pose_position(_id_pelvis, _pelvis_rest + Vector3(_com_x, _com_y, _com_z))

	# Uốn ngang cột sống chữ S + đối xoắn vai/hông khi ĐI BỘ & co giãn thắt lưng bùng nổ khi PHI NƯỚC ĐẠI!
	var s_yaw_pelvis := (_st_arr[3].x - _st_arr[2].x) * ((2.3 * _DEG) * w_walk + (1.1 * _DEG) * w_trot)
	var s_yaw_thorax := (_st_arr[1].x - _st_arr[0].x) * ((2.1 * _DEG) * w_walk + (1.0 * _DEG) * w_trot)
	var hip_drop_walk := (grf_RL - grf_RR) * (2.8 * _DEG) * w_walk - _act_side * (2.6 * _DEG) * _rest_hind_k
	var sh_roll_walk := (grf_FL - grf_FR) * (2.4 * _DEG) * w_walk
	var gather_k := (0.28 * w_trot + 1.0 * w_gallop) * (1.0 + 0.18 * surge)
	var gather_hind := clampf(_st_arr[2].x - _st_arr[0].x, -2.0, 2.0) * 0.5 * gather_k
	var gather_thorax := clampf(_st_arr[3].x - _st_arr[1].x, -2.0, 2.0) * 0.5 * gather_k

	if _id_pelvis >= 0:
		skel.set_bone_pose_rotation(
			_id_pelvis,
			Quaternion(Vector3.RIGHT, _pitch_v * 1.12 - gather_hind * (6.0 * _DEG) + _hit_flinch * 0.16)
			* Quaternion(Vector3.FORWARD, _roll_v + hip_drop_walk + _hit_flinch * _hit_side * 0.26)
			* Quaternion(Vector3.UP, s_yaw_pelvis)
		)
	# Lò xo xoắn cột sống đàn hồi bậc 2 (Stylised/ALS torsional spine oscillator) -> uốn cua & bật đẩy hông 500kg mượt không giật!
	var sp_sy := _spring_imp(_spine_yaw_sp, _spine_yaw_v, yaw_eff * 0.24, 98.0, 13.5, dt_c)
	_spine_yaw_sp = clampf(sp_sy.x, -0.32, 0.32); _spine_yaw_v = sp_sy.y
	if _id_lumbar >= 0:
		var lumbar_yaw := _spine_yaw_sp * 0.46 + (s_yaw_thorax - s_yaw_pelvis) * 0.55 + _hit_flinch * _hit_side * 0.22
		skel.set_bone_pose_rotation(
			_id_lumbar,
			Quaternion(Vector3.RIGHT, gather_hind * (11.5 * _DEG) - _hit_flinch * 0.28)
			* Quaternion(Vector3.UP, lumbar_yaw)
		)
	var yoke_load := clampf(yoke_load_diff, -1.0, 1.0)
	var yoke_yaw_c := clampf(yoke_yaw_pull, -0.25, 0.25)
	if _id_thorax >= 0:
		var thorax_yaw := _spine_yaw_sp * 0.54 + (s_yaw_thorax - s_yaw_pelvis) * 0.45 + yoke_yaw_c * 0.10 * move_amt
		# Giữ nguyên độ nghiêng cua hướng tâm trên vai/ngực (chỉ giảm phản lắc bước chân, KHÔNG triệt tiêu bank_roll_pelvis!)
		var th_roll := -(_roll_v - bank_roll_pelvis) * 0.65 - bank_roll_pelvis * 0.12 + sh_roll_walk - _hit_flinch * _hit_side * 0.18
		skel.set_bone_pose_rotation(
			_id_thorax,
			Quaternion(Vector3.RIGHT, -_pitch_v * 0.45 - gather_thorax * (4.6 * _DEG) + breath_sig * (0.85 * _DEG) + _hit_flinch * 0.12 - yoke_load * (1.8 * _DEG) * move_amt)
			* Quaternion(Vector3.FORWARD, th_roll)
			* Quaternion(Vector3.UP, thorax_yaw)
		)

	# Pít-tông mô mềm bụng/dạ cỏ (`belly`) nhún ngược pha nhịp bước + phập phồng thở sâu!
	if _id_belly >= 0:
		var tgt_by := clampf(-_com_vy * 0.055 - _hoof_impact * (0.008 * w_walk + 0.018 * (w_trot + w_gallop)) + breath_sig * 0.0085, -0.026, 0.024)
		var tgt_bz := clampf(-gia_toc_doc * 0.0032 + gather_hind * 0.018, -0.022, 0.022)
		# Quán tính ly tâm văng khối bụng sang +X (ngoài cua) khi cua trái (gia_toc_ngang > 0)
		var tgt_bx := clampf(gia_toc_ngang * 0.0028 + (_roll_v + hip_drop_walk) * 0.045, -0.020, 0.020)
		var sp_by := _spring_imp(_belly_y, _belly_vy, tgt_by, 130.0, 11.5, dt_c)
		_belly_y = clampf(sp_by.x, -0.030, 0.026); _belly_vy = sp_by.y
		var sp_bz := _spring_imp(_belly_z, _belly_vz, tgt_bz, 120.0, 11.0, dt_c)
		_belly_z = clampf(sp_bz.x, -0.024, 0.024); _belly_vz = sp_bz.y
		var sp_bx := _spring_imp(_belly_x, _belly_vx, tgt_bx, 110.0, 10.5, dt_c)
		_belly_x = clampf(sp_bx.x, -0.022, 0.022); _belly_vx = sp_bx.y
		skel.set_bone_pose_position(_id_belly, _belly_rest + Vector3(_belly_x, _belly_y, _belly_z))
		# Bụng rũ xuống (-Y): xoay âm quanh Vector3.FORWARD (-Z) đẩy đáy bụng sang +X đồng pha _belly_x!
		skel.set_bone_pose_rotation(_id_belly, Quaternion(Vector3.FORWARD, -_belly_x * 2.4))

	# Quán tính đàn hồi 2 đốt mô cơ u vai Zebu (`hump` + đỉnh mô mềm `hump_tip` có độ trễ pha & nén giữ thể tích!)
	if _id_hump >= 0:
		var td_front := hoof_touchdown[0] + hoof_touchdown[1]
		var walk_hump_jolt := -sin((pha - 0.25) * TAU * 2.0) * 0.032 * w_walk
		var imp_h := (grf_front - 0.65) * (0.035 * w_trot + 0.068 * w_gallop) + td_front * (0.045 * w_walk + 0.085 * (w_trot + w_gallop))
		var tgt_hp := clampf(-_com_vy * 0.42 - gia_toc_doc * 0.014 - imp_h + walk_hump_jolt - _hit_flinch * 0.14 + yoke_load * 0.035 * move_amt, -0.15, 0.15)
		# U vai hướng lên (+Y): xoay dương quanh Vector3.FORWARD (-Z) nghiêng đỉnh u vai ra ngoài cua (+X) khi cua trái!
		var tgt_hr := clampf(gia_toc_ngang * 0.016 - _roll_vel * 0.12 - sh_roll_walk * 1.45 - _hit_flinch * _hit_side * 0.12, -0.15, 0.15)
		var sp_hp := _spring_imp(_hump_p, _hump_vp, tgt_hp, 108.0, 9.2, dt_c)
		_hump_p = clampf(sp_hp.x, -0.16, 0.16); _hump_vp = sp_hp.y
		var sp_hr := _spring_imp(_hump_r, _hump_vr, tgt_hr, 102.0, 8.8, dt_c)
		_hump_r = clampf(sp_hr.x, -0.16, 0.16); _hump_vr = sp_hr.y
		skel.set_bone_pose_rotation(_id_hump, Quaternion(Vector3.RIGHT, _hump_p) * Quaternion(Vector3.FORWARD, _hump_r))
		if _id_hump_tip >= 0:
			# Đỉnh mô mỡ/cơ u vai (`hump_tip`) dao động mềm hơn (k=68) -> tạo sóng rung trễ pha thật khi dậm móng, vào cua & bị thúc!
			var tip_p_tgt := clampf(-_hump_vp * 0.085 - _com_vy * 0.34 - td_front * (0.055 * w_walk + 0.105 * (w_trot + w_gallop)) - gia_toc_doc * 0.012, -0.20, 0.20)
			var tip_r_tgt := clampf(gia_toc_ngang * 0.016 - _hump_vr * 0.095 - _hit_flinch * _hit_side * 0.14, -0.20, 0.20)
			var sp_htp := _spring_imp(_hump_tip_p, _hump_tip_vp, tip_p_tgt, 68.0, 6.2, dt_c)
			_hump_tip_p = clampf(sp_htp.x, -0.22, 0.22); _hump_tip_vp = sp_htp.y
			var sp_htr := _spring_imp(_hump_tip_r, _hump_tip_vr, tip_r_tgt, 64.0, 5.8, dt_c)
			_hump_tip_r = clampf(sp_htr.x, -0.22, 0.22); _hump_tip_vr = sp_htr.y
			var sq_tgt := clampf(td_front * 0.036 * move_amt + maxf(-_com_vy, 0.0) * 0.045 + absf(_hit_flinch) * 0.030 - maxf(_com_vy, 0.0) * 0.025, -0.032, 0.044)
			var sp_sq := _spring_imp(_hump_sq, _hump_sq_v, sq_tgt, 135.0, 11.5, dt_c)
			_hump_sq = clampf(sp_sq.x, -0.036, 0.046); _hump_sq_v = sp_sq.y
			skel.set_bone_pose_rotation(_id_hump_tip, Quaternion(Vector3.RIGHT, _hump_tip_p) * Quaternion(Vector3.FORWARD, _hump_tip_r))
			var sq_xz := 1.0 + _hump_sq * 0.45
			skel.set_bone_pose_scale(_id_hump_tip, Vector3(sq_xz, 1.0 - _hump_sq, sq_xz))

	# 3) Cổ, đầu, hàm dưới & tai: hành vi đứng/đi chậm (cúi ngửi bùn, quay nhìn tò mò, khịt mũi lắc đầu, rung da đuổi ruồi), gật cổ đi bộ & bơm cổ phi!
	_glance_timer -= dt_c
	if _glance_timer <= 0.0:
		var h_gl := fposmod(absf(sin(_t * 7.31 + lech_pha * 19.0) * 43.7), 1.0)
		_glance_timer = 2.6 + h_gl * 3.0
		_glance_tgt = 0.0 if h_gl < 0.45 else ((h_gl - 0.72) * 0.46)
	var free_glance_k := (w_idle + 0.35 * w_walk) * (1.0 - maxf(look_env, sniff_env))
	_glance_yaw = lerpf(_glance_yaw, _glance_tgt * free_glance_k, _ek_28)

	_shake_timer -= dt_c
	if _shake_timer <= 0.0:
		_shake_timer = 8.5 + fposmod(absf(cos(_t * 5.17 + lech_pha * 13.0) * 19.3), 4.8)
		if w_gallop < 0.25 and w_trot < 0.35 and idle_action != ACT_SNORT_SHAKE:
			_head_shake = 0.85
			_ear_flick_L = 1.0
			_ear_flick_R = 1.0
	_head_shake = maxf(_head_shake - dt_c * 2.4, 0.0)
	var snort_shake_env := (smoothstep(0.28, 0.38, act_u) * (1.0 - smoothstep(0.74, 0.88, act_u)) * snort_env) if idle_action == ACT_SNORT_SHAKE else 0.0
	var snort_inhale_env := (smoothstep(0.0, 0.24, act_u) * (1.0 - smoothstep(0.26, 0.40, act_u)) * snort_env) if idle_action == ACT_SNORT_SHAKE else 0.0
	var shake_roll := sin(_head_shake * PI * 3.0) * _head_shake * 0.14 + sin(act_u * PI * 7.0) * snort_shake_env * (11.5 * _DEG)
	var shake_yaw := cos(_head_shake * PI * 3.0) * _head_shake * 0.11 + cos(act_u * PI * 7.0) * snort_shake_env * (9.0 * _DEG)
	var look_head_roll := _act_side * (4.2 * _DEG) * look_env + bank_rad * 0.45

	var accel_dip := clampf(-gia_toc_doc * 0.018, -0.10, 0.10)
	var fatigue_dip := -(3.2 * _DEG) * fatigue * move_amt
	var walk_bob_amp := lerpf(4.6, 6.8, slow_k)
	var walk_head_bob := (-sin((pha - 0.25) * TAU * 2.0) * (walk_bob_amp * _DEG) - (2.2 * _DEG) * pull) * w_walk
	var trot_neck := (-(6.0 + 2.5 * pull) * _DEG - _com_vy * 0.20) * w_trot
	# Bơm cổ cervico-thoracic đặc trưng bò đua Bảy Núi: chúi vươn thẳng về trước & bơm theo nhịp đẩy hông!
	var gallop_pump := -gather_hind * (7.2 * _DEG) + _com_vz * 0.20
	var gallop_neck := (-(12.2 + 5.8 * pull + 4.2 * surge) * _DEG - _com_vy * 0.24 + gallop_pump) * w_gallop
	var idle_neck := (sin(_t * 0.62 + lech_pha * 5.0) * 0.026 + cos(_t * 0.27 + lech_pha * 11.0) * 0.018) * w_idle
	# Đóng góp tư thế cổ/đầu từ 6 hành vi đứng yên & đi chậm:
	var sniff_neck_dip := -((23.5 * _DEG) * w_idle + (9.5 * _DEG) * w_walk) * sniff_env
	var sniff_head_dip := -((10.5 * _DEG) * w_idle + (4.2 * _DEG) * w_walk) * sniff_env
	var look_neck_lift := (3.8 * _DEG) * look_env
	var look_head_lift := (3.2 * _DEG) * look_env
	var snort_neck_lift := (5.8 * _DEG) * snort_inhale_env - (3.2 * _DEG) * snort_shake_env
	var rest_neck_relax := -(3.2 * _DEG) * _rest_hind_k
	var act_neck_off := sniff_neck_dip + look_neck_lift + snort_neck_lift + rest_neck_relax
	var act_head_off := sniff_head_dip + look_head_lift + (3.5 * _DEG) * snort_inhale_env
	# Tư thế đầu/cổ đặc thù theo giai đoạn TRƯỚC ĐUA (cúi sừng hất đầu sẵn sàng phóng) & SAU ĐUA (hồi hơi thở / thắng kiêu hãnh)!
	var pre_neck_off := (-(3.8 + 5.8 * pre_tens) * _DEG + pow(maxf(sin(_t * 2.1 + lech_pha * 6.0), 0.0), 5.0) * (5.2 * _DEG) * (1.0 - 0.45 * pre_tens) - paw_lift_n * (4.0 * _DEG)) if is_pre else 0.0
	var post_neck_off := ((2.6 * _DEG) - (3.2 * _DEG) * post_pant * w_idle if is_post_win else -(6.8 + 3.4 * post_pant) * _DEG) if is_post else 0.0
	var post_pant_nod := -breath_sig * (1.4 * _DEG) * post_pant if is_post else 0.0
	var yoke_neck_dip := -yoke_load * (3.2 * _DEG) * move_amt
	var target_neck := walk_head_bob + trot_neck + gallop_neck + fatigue_dip + pre_neck_off + post_neck_off + post_pant_nod + act_neck_off + yoke_neck_dip + (-_pitch_v * 0.55 + accel_dip) * move_amt + idle_neck

	var walk_head_comp := -walk_head_bob * 0.52
	var pre_head_off := ((3.2 + 4.4 * pre_tens) * _DEG) if is_pre else 0.0
	var post_head_off := ((3.0 * _DEG) if is_post_win else -(2.2 * _DEG) * post_pant) if is_post else 0.0
	var target_head := walk_head_comp + pre_head_off + post_head_off + act_head_off + ((5.5 * _DEG) * w_trot + ((13.2 + 4.5 * pull) * _DEG) * w_gallop) \
			+ (_pitch_v * 0.55 + _com_vy * 0.18 * (w_trot + w_gallop) + gather_hind * (4.2 * _DEG) * w_gallop) * move_amt \
			+ sin(_t * 0.54 + lech_pha * 3.0) * 0.022 * (w_idle + 0.35 * w_walk)

	var sp_nk := _spring_imp(_neck_p, _neck_vp, target_neck, 96.0, 14.0, dt_c)
	_neck_p = clampf(sp_nk.x, -0.58, 0.25); _neck_vp = sp_nk.y
	var sp_hd := _spring_imp(_head_p, _head_vp, target_head, 88.0, 13.0, dt_c)
	_head_p = clampf(sp_hd.x, -0.32, 0.44); _head_vp = sp_hd.y
	var tired_sway := sin(_t * 2.1 + lech_pha * 7.0) * 0.028 * fatigue * move_amt
	var sniff_sweep_yaw := sin(act_u * TAU * 1.65) * ((9.5 * _DEG) * w_idle + (5.2 * _DEG) * w_walk) * sniff_env
	var look_turn_yaw := _act_side * ((23.5 * _DEG) * w_idle + (13.0 * _DEG) * w_walk) * look_env
	var twitch_glance_yaw := _act_side * (9.0 * _DEG) * twitch_act_env
	var tgt_yaw := yaw_eff * 0.24 - s_yaw_thorax * 0.42 + _glance_yaw + sniff_sweep_yaw + look_turn_yaw + twitch_glance_yaw + tired_sway
	var sp_hy := _spring_imp(_head_yaw, _head_yaw_v, tgt_yaw, 74.0, 12.2, dt_c)
	_head_yaw = clampf(sp_hy.x, -0.68, 0.68); _head_yaw_v = sp_hy.y
	if _id_neck1 >= 0:
		skel.set_bone_pose_rotation(_id_neck1, Quaternion(Vector3.RIGHT, _neck_p * 0.56 - _hit_head_toss * 0.28) * Quaternion(Vector3.UP, _head_yaw * 0.36 + yoke_yaw_c * 0.22 * move_amt))
	if _id_neck2 >= 0:
		skel.set_bone_pose_rotation(_id_neck2, Quaternion(Vector3.RIGHT, _neck_p * 0.44 + _hit_head_toss * 0.18) * Quaternion(Vector3.UP, _head_yaw * 0.30 + shake_yaw * 0.35))
	if _id_head >= 0:
		skel.set_bone_pose_rotation(
			_id_head,
			Quaternion(Vector3.RIGHT, _head_p + _hit_head_toss * 0.45)
			* Quaternion(Vector3.UP, _head_yaw * 0.34 + shake_yaw)
			* Quaternion(Vector3.FORWARD, shake_roll + look_head_roll)
		)
	# Xuất xung giật dây cương thực 2 chiều (bơm cổ/hất đầu/khịt mũi/bị thúc -> truyền ngược về XPBD dây cương & tay trái nài bò!)
	rein_pull_impulse = clampf(
		-_neck_vp * 0.16 - _head_vp * 0.12 + _hit_head_toss * 0.95 + maxf(_hit_head_toss_v, 0.0) * 0.10
		+ snort_shake_env * 0.40 + maxf(yoke_load, 0.0) * 0.22 * move_amt + surge * 0.20,
		-0.65, 1.35
	)
	rein_lat_impulse = clampf(shake_yaw * 2.2 + (tgt_yaw - _head_yaw) * 0.85 + _hit_flinch * _hit_side * 0.55, -1.0, 1.0)

	# Hàm dưới (`jaw`): nhai nghiền đồng bộ với blend shape `chew_lip` khi thư thái (tạm dừng lúc cúi ngửi bùn, khịt mũi, trước đua hay thở dốc sau đua!)
	var chew_lip_sig := 0.0
	if _id_jaw >= 0:
		var allow_chew := 0.0 if (is_pre or is_post or sniff_env > 0.25 or snort_env > 0.25) else 1.0
		var cud_bias := 0.28 if (idle_action == ACT_CALM_CUD or idle_action == ACT_WEIGHT_REST_SHIFT) else 0.0
		var chew_burst := smoothstep(0.06, 0.42, sin(_t * 0.55 + lech_pha * 5.0) + cud_bias) * allow_chew
		var chew_wave := sin(_t * 7.2 + lech_pha * 6.0)
		var chew_pos := maxf(chew_wave, 0.0) * chew_burst * (w_idle + 0.52 * w_walk)
		chew_lip_sig = clampf(chew_pos * 0.95, 0.0, 1.0)
		var chew := chew_pos * (3.2 * _DEG)
		var chew_grind := cos(_t * 3.6 + lech_pha * 6.0) * chew_burst * (2.2 * _DEG) * (w_idle + 0.48 * w_walk)
		var run_pant := (0.5 + 0.5 * breath_sig) * ((1.8 + 3.4 * clampf(w_gallop * 0.65 + surge * 0.40 + fatigue * 0.45, 0.0, 1.15)) * _DEG) * (w_trot * 0.4 + w_gallop)
		var post_jaw_pant := (0.42 + 0.58 * maxf(breath_sig, -0.35)) * (5.8 * _DEG) * post_pant if is_post else 0.0
		var pre_snort := maxf(sin(_breath_phase), 0.0) * (1.8 * _DEG) * (0.4 + 0.6 * pre_tens) if is_pre else 0.0
		var act_snort_jaw := snort_shake_env * (2.2 * _DEG)
		var jaw_open := -(chew + maxf(run_pant, post_jaw_pant) + pre_snort + act_snort_jaw + _hit_head_toss * 0.18)
		skel.set_bone_pose_rotation(_id_jaw, Quaternion(Vector3.RIGHT, clampf(jaw_open, -0.17, 0.0)) * Quaternion(Vector3.UP, chew_grind))

	# Vẩy tai đuổi ruồi độc lập + xoay tai nghe ngóng khi tò mò/đánh hơi + cụp tai trước đua + rũ tai khi mệt!
	_ear_timer_L -= dt_c
	if _ear_timer_L <= 0.0:
		_ear_timer_L = (1.6 if is_pre else 2.6) + fposmod(absf(sin(_t * 13.7 + lech_pha * 9.0)) * 9.7, 2.2 if is_pre else 3.8)
		if w_gallop < 0.5:
			_ear_flick_L = 1.0
	_ear_timer_R -= dt_c
	if _ear_timer_R <= 0.0:
		_ear_timer_R = (1.9 if is_pre else 3.1) + fposmod(absf(cos(_t * 11.3 + lech_pha * 7.0)) * 8.3, 2.4 if is_pre else 4.2)
		if w_gallop < 0.5:
			_ear_flick_R = 1.0
	_ear_flick_L = maxf(_ear_flick_L - dt_c * 4.5, 0.0)
	_ear_flick_R = maxf(_ear_flick_R - dt_c * 4.5, 0.0)
	var fl_L := sin(_ear_flick_L * PI * 2.0) * _ear_flick_L * 0.28
	var fl_R := sin(_ear_flick_R * PI * 2.0) * _ear_flick_R * 0.28
	var ear_pin_eff := _hit_ear_pin * 0.32 + (0.16 + 0.22 * pre_tens if is_pre else 0.0)
	var ear_droop := (0.14 * post_pant) if (is_post and not is_post_win) else (0.04 * _rest_hind_k)
	var ear_fwd_L := 0.16 * sniff_env + (0.22 * look_env if _act_side > 0.0 else -0.08 * look_env)
	var ear_fwd_R := 0.16 * sniff_env + (0.22 * look_env if _act_side < 0.0 else -0.08 * look_env)
	if _id_ear_L >= 0:
		skel.set_bone_pose_rotation(_id_ear_L, Quaternion(Vector3.UP, -ear_pin_eff + ear_fwd_L + fl_L) * Quaternion(Vector3.FORWARD, -_hit_ear_pin * 0.15 + ear_droop + fl_L * 0.45))
	if _id_ear_R >= 0:
		skel.set_bone_pose_rotation(_id_ear_R, Quaternion(Vector3.UP, ear_pin_eff - ear_fwd_R - fl_R) * Quaternion(Vector3.FORWARD, _hit_ear_pin * 0.15 - ear_droop - fl_R * 0.45))

	# 3b) 7 GPU Blend Shapes biểu cảm mặt & gợn da: chớp mắt lệch 16ms, liếc mắt dẫn đầu, phập phồng mũi, nhai môi, nhíu mày, giật da!
	if _blink_t >= 0.0:
		_blink_t += dt_c
		if _blink_t >= 0.24:
			_blink_t = -1.0
	else:
		_blink_timer -= dt_c
		if _blink_timer <= 0.0:
			var h_bl := fposmod(absf(sin(_t * 11.13 + lech_pha * 23.0) * 37.9), 1.0)
			_blink_timer = (1.9 if is_pre else 2.5) + h_bl * (2.0 if is_pre else 2.9)
			_blink_t = 0.0
	var bl_L := 0.0
	var bl_R := 0.0
	if _blink_t >= 0.0:
		var u_L := clampf(_blink_t / 0.21, 0.0, 1.0)
		var u_R := clampf((_blink_t - 0.016) / 0.21, 0.0, 1.0)
		bl_L = pow(sin(u_L * PI), 1.15) if (u_L > 0.0 and u_L < 1.0) else 0.0
		bl_R = pow(sin(u_R * PI), 1.15) if (u_R > 0.0 and u_R < 1.0) else 0.0
	var alert_wake := clampf(look_env + sniff_env * 0.75 + w_trot * 0.8 + w_gallop + (1.0 if is_pre else 0.0), 0.0, 1.0)
	var lid_droop := (0.18 * w_idle + 0.07 * w_walk + 0.10 * _rest_hind_k) * (1.0 - alert_wake)
	if is_post and not is_post_win:
		lid_droop = maxf(lid_droop, 0.26 * post_pant)
	var lid_squint := maxf(snort_shake_env * 0.78, _hit_ear_pin * 0.72)
	var tgt_lid_L := clampf(maxf(maxf(lid_droop, lid_squint), bl_L), 0.0, 1.0)
	var tgt_lid_R := clampf(maxf(maxf(lid_droop, lid_squint), bl_R), 0.0, 1.0)
	var k_lid_L := _ek_56 if tgt_lid_L > _lid_L_cur else _ek_26
	var k_lid_R := _ek_56 if tgt_lid_R > _lid_R_cur else _ek_26
	_lid_L_cur = lerpf(_lid_L_cur, tgt_lid_L, k_lid_L)
	_lid_R_cur = lerpf(_lid_R_cur, tgt_lid_R, k_lid_R)

	var br_in := maxf(sin(_breath_phase), 0.0)
	var nos_base := br_in * (0.18 * w_idle + 0.24 * w_walk + 0.45 * w_trot + 0.72 * w_gallop)
	var nos_sniff := (0.28 + 0.64 * pow(0.5 + 0.5 * sin(_t * 17.5 + lech_pha * 6.0), 1.6)) * sniff_env
	var nos_snort := maxf(snort_inhale_env * 1.0, snort_shake_env * 0.72)
	var nos_pre := (0.36 + 0.42 * pre_tens + 0.20 * br_in) if is_pre else 0.0
	var nos_post := (0.40 + 0.52 * post_pant * (0.5 + 0.5 * maxf(sin(_breath_phase), -0.2))) if is_post else 0.0
	var tgt_nos := clampf(maxf(maxf(maxf(nos_base, nos_sniff), nos_snort), maxf(nos_pre, nos_post)) + maxf(yoke_load, 0.0) * 0.14 * move_amt, 0.0, 1.0)
	_nostril_cur = lerpf(_nostril_cur, tgt_nos, _ek_16)
	_chew_lip_cur = lerpf(_chew_lip_cur, chew_lip_sig, _ek_18)

	var tgt_brow := clampf(
		maxf(
			maxf(0.08 + 0.34 * w_trot + 0.66 * w_gallop, maxf(0.26 * sniff_env, 0.50 * look_env)),
			maxf(maxf(0.55 * snort_env, 0.32 * twitch_act_env), maxf((0.62 + 0.30 * pre_tens) if is_pre else 0.0, 0.90 * _hit_ear_pin))
		), 0.0, 1.0
	)
	_brow_cur = lerpf(_brow_cur, tgt_brow, _ek_85)

	var tw_burst := sin(act_u * PI * 14.0) * smoothstep(0.06, 0.16, act_u) * (1.0 - smoothstep(0.52, 0.68, act_u)) * twitch_act_env * 0.95
	var tw_hit := sin(_t * 42.0) * _hit_ear_pin * 0.85
	var tgt_twitch := clampf(tw_burst + tw_hit, -1.0, 1.0)
	_twitch_cur = lerpf(_twitch_cur, tgt_twitch, _ek_32)

	# Liếc tròng mắt DẪN TRƯỚC khi quay cổ (saccade lead): mắt liếc tới trước 150ms rồi đầu mới xoay theo!
	var look_eye_lead := _act_side * (0.92 * look_eye_env - 0.34 * look_env)
	var tgt_eye_yaw := clampf(look_eye_lead + (tgt_yaw - _head_yaw) * 2.4 + _head_yaw * 0.65 + yaw_eff * 0.45, -1.0, 1.0)
	_eye_yaw_cur = lerpf(_eye_yaw_cur, tgt_eye_yaw, _ek_16)

	if mi != null:
		if _bs_blink_L >= 0 and absf(_lid_L_cur - _bs_last[0]) > 0.004:
			_bs_last[0] = _lid_L_cur
			mi.set_blend_shape_value(_bs_blink_L, _lid_L_cur)
		if _bs_blink_R >= 0 and absf(_lid_R_cur - _bs_last[1]) > 0.004:
			_bs_last[1] = _lid_R_cur
			mi.set_blend_shape_value(_bs_blink_R, _lid_R_cur)
		if _bs_nostril >= 0 and absf(_nostril_cur - _bs_last[2]) > 0.004:
			_bs_last[2] = _nostril_cur
			mi.set_blend_shape_value(_bs_nostril, _nostril_cur)
		if _bs_chew_lip >= 0 and absf(_chew_lip_cur - _bs_last[3]) > 0.004:
			_bs_last[3] = _chew_lip_cur
			mi.set_blend_shape_value(_bs_chew_lip, _chew_lip_cur)
		if _bs_brow >= 0 and absf(_brow_cur - _bs_last[4]) > 0.004:
			_bs_last[4] = _brow_cur
			mi.set_blend_shape_value(_bs_brow, _brow_cur)
		if _bs_twitch >= 0 and absf(_twitch_cur - _bs_last[5]) > 0.004:
			_bs_last[5] = _twitch_cur
			mi.set_blend_shape_value(_bs_twitch, _twitch_cur)
		if _bs_eye_yaw >= 0 and absf(_eye_yaw_cur - _bs_last[6]) > 0.004:
			_bs_last[6] = _eye_yaw_cur
			mi.set_blend_shape_value(_bs_eye_yaw, _eye_yaw_cur)

	# 4) Vận động 4 chân 5 ĐỐT KHÓA MÓNG KHÔNG GIAN THỰC (Đi chậm co sải 1:1 / Dậm móng trước đua / Dừng thu chân êm 0 giật!)
	var half_stance := stride_len * duty * 0.5
	var walk_lift_f := lerpf(0.052, 0.095, slow_k)
	var walk_lift_r := lerpf(0.048, 0.088, slow_k)
	var lift_f := (walk_lift_f * w_walk + 0.175 * w_trot + 0.270 * w_gallop)
	var lift_r := (walk_lift_r * w_walk + 0.160 * w_trot + 0.240 * w_gallop)
	var use_world_pin := in_tree and (w_spd > 0.08 or inst_spd > 0.08) and move_amt > 0.08
	var mud_shear_spd := (0.004 * w_walk + 0.026 * w_trot + (0.028 + 0.095 * mud_d) * w_gallop) * pull * clampf(v / 8.5, 0.12, 1.3)
	var bwd_world := xf_g.basis.z.normalized() if in_tree else Vector3.BACK
	var rt_world := xf_g.basis.x.normalized() if in_tree else Vector3.RIGHT
	var lat_shear_base := signf(gia_toc_ngang) * maxf(absf(gia_toc_ngang) - 2.0, 0.0) * 0.016 * move_amt
	var pole_turn_x := clampf(-yaw_eff * 0.18, -0.20, 0.20)

	for li in 4:
		var st := _st_arr[li]
		var is_front := li < 2
		var hr := _hr_arr[li]
		var local_floor_y: float = leg_floor_y[li]
		var leg_mud: float = leg_mud_arr[li]
		# Độ lún móng phi tuyến Bekker (z ~ mud^1.25): đất chắc lún ~1.0cm, rãnh bùn sâu nhão lún ~3.6cm (rõ khớp bàn không chôn ngập cổ chân!)
		var mud_nl := pow(clampf(leg_mud, 0.0, 1.0), 1.25)
		var leg_mud_sink := (0.002 + 0.018 * mud_nl) * w_walk + (0.003 + 0.026 * mud_nl) * w_trot + (0.004 + 0.036 * mud_nl) * w_gallop

		var is_lead_leg := (li == 0 and gallop_lead < 0) or (li == 1 and gallop_lead > 0) or (li == 2 and gallop_lead < 0) or (li == 3 and gallop_lead > 0)
		var side_s := -1.0 if hr.x < 0.0 else 1.0
		var v_org := _leg_var[li] * move_amt
		# Bất đối xứng chân dẫn/chân theo khi phi nước đại + nhấc gối cao hơn khi lội bùn sâu + biến thiên vi mô hữu cơ!
		var z_lead_bias := ((-0.036 if is_lead_leg else 0.014) if is_front else (-0.024 if is_lead_leg else 0.012)) * w_gallop
		var lift_k := (1.0 + (0.07 if is_lead_leg else -0.03) * w_gallop) * (1.0 + 0.045 * v_org) * (1.0 + 0.10 * leg_mud)
		var spread_amp := (0.016 if is_front else 0.025) * (0.35 * w_walk + 0.65 * w_trot + 1.0 * w_gallop)
		var x_spread := side_s * spread_amp * st.y + 0.008 * v_org * st.y

		# Lún bùn tăng tiến mượt + độ trễ lực hút bùn dính lúc vừa rút móng (suction release) -> cảm giác lội sình thật!
		var u_st := _stance_u[li]
		var sw_s := _swing_s[li]
		var mud_prog := smoothstep(0.0, 0.16, u_st) * pow(maxf(u_st, 0.001), 0.65) * (1.0 - 0.28 * u_st * u_st) * (0.45 + 0.55 * st.z) if st.w > 0.5 else 0.0
		var suction_lag := (1.0 - smoothstep(0.0, 0.26, sw_s)) * (1.0 - st.w) * leg_mud_sink * 0.52 * move_amt
		var y_hoof := local_floor_y + (st.y * (lift_f if is_front else lift_r) * lift_k) - (mud_prog * leg_mud_sink * st.w) - suction_lag

		# Lò xo gân đàn hồi khớp bàn `*3` (viscoelastic fetlock spring) + chuyển tải phanh (dồn chân trước) / tăng tốc (dồn chân sau)!
		var prep_ext := smoothstep(0.72, 0.94, sw_s) * (1.0 - st.w) * move_amt
		var load_transfer := ((6.0 * _DEG) * decel_k - (2.0 * _DEG) * accel_k) if is_front else ((5.5 * _DEG) * accel_k - (2.5 * _DEG) * decel_k)
		var pastern_load := st.z * (((9.5 + 2.2 * leg_mud) * _DEG) * w_walk + ((14.5 + 2.5 * leg_mud) * _DEG) * w_trot + ((19.5 + 3.0 * leg_mud) * _DEG) * w_gallop + maxf(load_transfer, -0.05))
		var breakover := smoothstep(-0.42, -0.98, st.x) * st.w
		var pastern_tgt := (pastern_load - breakover * (12.0 * _DEG)) * move_amt
		var sp_pas := _spring_imp(_pastern_v[li], _pastern_vel[li], pastern_tgt, 260.0, 24.0, dt_c)
		_pastern_v[li] = clampf(sp_pas.x, -0.32, 0.52); _pastern_vel[li] = sp_pas.y
		var pastern_pitch := _pastern_v[li] if st.w > 0.5 else pastern_tgt
		var heel_strike := smoothstep(0.68, 1.0, st.x) * st.w
		var hoof_ground_pitch := (heel_strike * (3.8 * _DEG) - breakover * ((12.0 * _DEG) * w_walk + (18.0 * _DEG) * (w_trot + w_gallop))) * move_amt
		var suction_curl := (sin(clampf(sw_s / 0.28, 0.0, 1.0) * PI) * (8.5 * _DEG) * maxf(leg_mud - 0.35, 0.0) * (1.0 - st.w) * move_amt) if sw_s < 0.28 else 0.0
		var swing_fold_3 := -st.y * ((19.0 * _DEG) * w_walk + (26.0 * _DEG) * w_trot + ((32.0 if is_front else 28.0) * _DEG) * w_gallop) + prep_ext * (5.0 * _DEG) - suction_curl
		var swing_fold_4 := -st.y * ((15.0 * _DEG) * w_walk + (21.0 * _DEG) * w_trot + (26.0 * _DEG) * w_gallop) + prep_ext * (4.2 * _DEG) - suction_curl * 0.85

		# Bù hình học chính xác đoạn khớp bàn -> móng (`_v34_arr[li]`) + góc lăn gót/mũi móng `*4` -> khóa móng 0 trượt & 0 xuyên đất!
		var v34 := _v34_arr[li]
		var dz_34 := (v34.y * sin(pastern_pitch) - v34.z * (1.0 - cos(pastern_pitch))) * st.w
		var dy_34 := (-v34.y * (1.0 - cos(pastern_pitch)) - v34.z * sin(pastern_pitch)) * st.w
		var dz_4s := (-_hoof_bone_h * sin(hoof_ground_pitch)) * st.w
		var dy_roll := (_hoof_bone_h * (cos(hoof_ground_pitch) - 1.0) + (0.032 if hoof_ground_pitch > 0.0 else -0.045) * sin(hoof_ground_pitch)) * st.w
		var z_rest_leg := hr.z + z_lead_bias
		var rest_p := Vector3(hr.x, _fetlock_h + local_floor_y, hr.z)
		var tgt_p := Vector3(hr.x + x_spread, _fetlock_h + y_hoof + dy_roll - dy_34, z_rest_leg - st.x * half_stance * move_amt - dz_34 - dz_4s)
		var is_paw_leg := _paw_active and li == _paw_leg and not use_world_pin
		var is_rest_hind := (not use_world_pin) and (not is_paw_leg) and (_rest_hind_k > 0.002) and (li == _rest_hind_leg)

		if use_world_pin:
			if hoof_touchdown[li] > 0.5:
				var td_local := Vector3(hr.x + 0.008 * v_org, _fetlock_h + local_floor_y, z_rest_leg - half_stance)
				_hoof_pin_world[li] = xf_g * td_local
				_hoof_pinned[li] = true
			elif st.w > 0.5 and not _hoof_pinned[li]:
				var cur_local := Vector3(hr.x, _fetlock_h + local_floor_y, z_rest_leg - st.x * half_stance)
				_hoof_pin_world[li] = xf_g * cur_local
				_hoof_pinned[li] = true
			if st.w > 0.5 and _hoof_pinned[li]:
				var lat_shear_leg := clampf(lat_shear_base * (0.45 + 1.35 * leg_mud), -0.14, 0.14)
				_hoof_pin_world[li] += bwd_world * (mud_shear_spd * st.z * dt_c) + rt_world * (lat_shear_leg * (0.35 + 0.65 * st.z) * dt_c)
				var pin_loc := xf_g_inv * _hoof_pin_world[li]
				var pin_off := Vector2(pin_loc.x - hr.x, pin_loc.z - hr.z)
				var pin_dist := pin_off.length()
				if pin_dist > 0.72:
					# Kẹp trượt mềm trên vòng biên 0.72m thay vì teleport giật móng khi cua ngoắt / va chạm!
					var cl_v := pin_off * (0.72 / pin_dist)
					pin_loc.x = lerpf(hr.x + cl_v.x, hr.x, 0.22)
					pin_loc.z = lerpf(hr.z + cl_v.y, z_rest_leg - st.x * half_stance, 0.22)
					_hoof_pin_world[li] = xf_g * pin_loc
				tgt_p = Vector3(clampf(pin_loc.x, hr.x - 0.24, hr.x + 0.24), _fetlock_h + y_hoof + dy_roll - dy_34, pin_loc.z - dz_34 - dz_4s)
				_hoof_liftoff_local[li] = tgt_p
			else:
				_hoof_pinned[li] = false
				# Giữ trọn vẹn đường cong vượt đỉnh -> THU CHÂN NGƯỢC + nối mượt độ sâu rút móng khỏi hố bùn (0 giật đứng lúc nhấc chân!)
				var u_sw := (st.x + 1.0) * 0.5
				var z_start: float = clampf(_hoof_liftoff_local[li].z, hr.z - 0.50, hr.z + 0.55)
				var z_goal: float = z_rest_leg - half_stance
				var lo_y_res := clampf(_hoof_liftoff_local[li].y - (_fetlock_h + local_floor_y), -0.06, 0.06)
				var lo_fade := 1.0 - smoothstep(0.0, 0.24, sw_s)
				tgt_p = Vector3(hr.x + x_spread, _fetlock_h + y_hoof + lo_y_res * lo_fade, z_start + (z_goal - z_start) * u_sw)
		else:
			_hoof_pinned[li] = false
			if is_paw_leg:
				# Chu kỳ dậm móng cào bùn 3 pha chuẩn bò thật: (1) nhấc vươn trước -> (2) cào mạnh xuống bùn -> (3) thu gọn về đất!
				var p_lift := 0.0
				var p_z := 0.0
				if paw_u < 0.38:
					var q1 := paw_u / 0.38
					p_lift = pow(sin(q1 * PI * 0.5), 1.25) * 0.145
					p_z = -sin(q1 * PI * 0.5) * 0.140
				elif paw_u < 0.76:
					var q2 := (paw_u - 0.38) / 0.38
					p_lift = lerpf(0.145, -0.012, pow(q2, 0.72)) * (1.0 - smoothstep(0.55, 1.0, q2) * 0.65)
					p_z = lerpf(-0.140, 0.095, q2 * q2 * (3.0 - 2.0 * q2))
					if q2 > 0.35 and q2 < 0.78:
						hoof_impacts[li] = maxf(hoof_impacts[li], 0.82)
				else:
					var q3 := (paw_u - 0.76) / 0.24
					p_lift = sin(q3 * PI) * 0.045
					p_z = lerpf(0.095, 0.0, q3 * q3 * (3.0 - 2.0 * q3))
				tgt_p = Vector3(hr.x + side_s * 0.012 * paw_lift_n, _fetlock_h + local_floor_y + p_lift, hr.z + p_z)
				swing_fold_3 = -clampf(p_lift / 0.14, 0.0, 1.0) * (25.0 * _DEG)
				swing_fold_4 = -clampf(p_lift / 0.14, 0.0, 1.0) * (22.0 * _DEG)
			elif is_rest_hind:
				# Chống nhẹ mũi móng chân sau nghỉ (nhấc gót +10.5°, thả khớp cổ chân -6° trên trục mũi móng -> 0 trượt & 0 xuyên bùn!)
				pastern_pitch = -(6.0 * _DEG) * _rest_hind_k
				hoof_ground_pitch = -(10.5 * _DEG) * _rest_hind_k
				var dz_34_r := v34.y * sin(pastern_pitch) - v34.z * (1.0 - cos(pastern_pitch))
				var dy_34_r := -v34.y * (1.0 - cos(pastern_pitch)) - v34.z * sin(pastern_pitch)
				var dz_4s_r := -_hoof_bone_h * sin(hoof_ground_pitch)
				var dy_roll_r := _hoof_bone_h * (cos(hoof_ground_pitch) - 1.0) - 0.045 * sin(hoof_ground_pitch)
				tgt_p = Vector3(rest_p.x, rest_p.y + dy_roll_r - dy_34_r, rest_p.z - dz_34_r - dz_4s_r)
			elif v < 0.25 and _has_last_tgt:
				# Dừng hẳn từ đi chậm (ngay khi nhả khóa móng thế giới!) -> bước thu chân vuông vắn mượt mà (nhấc nhẹ ~3.5 cm nếu lệch >2.2 cm, 0 giật!)
				var prev_t := _last_tgt_local[li]
				var dist_xz := Vector2(prev_t.x - rest_p.x, prev_t.z - rest_p.z).length()
				if dist_xz > 0.004:
					var k_sq := _ek_85
					var nx := lerpf(prev_t.x, rest_p.x, k_sq)
					var nz := lerpf(prev_t.z, rest_p.z, k_sq)
					var sq_lift := minf(dist_xz * 0.34, 0.038) if dist_xz > 0.022 else 0.0
					tgt_p = Vector3(nx, rest_p.y + sq_lift, nz)
					swing_fold_3 = -clampf(sq_lift / 0.04, 0.0, 1.0) * (12.0 * _DEG)
					swing_fold_4 = -clampf(sq_lift / 0.04, 0.0, 1.0) * (10.0 * _DEG)
				else:
					tgt_p = rest_p
			elif v < 0.25:
				tgt_p = rest_p

		var track_x := clampf((z_rest_leg - tgt_p.z) / maxf(half_stance, 0.22), -1.35, 1.35) if (st.w > 0.5 and use_world_pin) else st.x
		var upper_amp := (18.5 * w_walk + 23.0 * w_trot + (28.0 if is_front else 30.0) * w_gallop) * _DEG
		var upper_ang := ((hr.z - tgt_p.z) * 1.15) if is_paw_leg else (track_x * upper_amp + st.y * ((5.5 if is_front else 7.5) * _DEG) * move_amt)
		if is_front:
			# Bả vai (scapula) vừa xoay vừa nghiêng ôm nhẹ về chân trụ + nâng nhẹ đỉnh vai khi chịu tải lúc đi chậm!
			var sh_bear := side_s * st.z * (2.8 * _DEG) * move_amt
			skel.set_bone_pose_rotation(_b0_ids[li], Quaternion(Vector3.RIGHT, upper_ang) * Quaternion(Vector3.FORWARD, sh_bear))
			var hit_drop := -maxf(_hit_flinch, 0.0) * 0.055 - maxf(_pitch_v, 0.0) * 0.30
			var sc_crest := (0.011 * cos(st.x * PI * 0.5) * st.w * w_walk) if (not is_paw_leg) else (0.015 * paw_lift_n)
			var sc_drop := -(1.0 - cos(upper_ang)) * 0.34 - (0.024 * w_walk + 0.032 * w_trot + 0.036 * w_gallop) * st.w - 0.014 * move_amt - 0.006 * w_idle + hit_drop + sc_crest
			var sc_fwd := -track_x * (0.036 * w_walk + 0.052 * w_trot + 0.068 * w_gallop)
			skel.set_bone_pose_position(_b0_ids[li], _f0_rest_arr[li] + Vector3(0.0, sc_drop, sc_fwd))
		else:
			# Khớp háng & gối đùi sau hơi mở nhẹ ra ngoài khi co chân sâu dưới bụng (tránh kẹp bụng đúng giải phẫu bò thật!)
			var stifle_out := maxf(track_x, 0.0) * (0.45 * w_walk + 0.70 * w_trot + 1.0 * w_gallop) * (4.6 * _DEG)
			skel.set_bone_pose_rotation(
				_b0_ids[li],
				Quaternion(Vector3.RIGHT, upper_ang)
				* Quaternion(Vector3.UP, side_s * stifle_out)
				* Quaternion(Vector3.FORWARD, -side_s * stifle_out * 0.55)
			)

		# Đọc CHÍNH XÁC vị trí khớp khuỷu/gối thực (FL1..RR1) + kẹp mềm tanh chống bật khớp gối ở MỌI trạng thái!
		var root_pos := skel.get_bone_global_pose(_b1_ids[li]).origin if _b1_ids[li] >= 0 else _r1_arr[li]
		var max_r := _max_r_arr[li] * 0.996
		var soft_r := max_r * 0.945
		var diff := tgt_p - root_pos
		var dlen := diff.length()
		if dlen > soft_r:
			var span := maxf(max_r - soft_r, 0.005)
			var d_soft := soft_r + span * tanh((dlen - soft_r) / span)
			tgt_p = root_pos + diff * (d_soft / dlen)
		_tgt_arr[li].position = tgt_p
		_last_tgt_local[li] = tgt_p
		_pole_arr[li].position = Vector3(hr.x + pole_turn_x, 0.44 + y_hoof * 0.4, (tgt_p.z - 1.40) if is_front else (tgt_p.z + 1.40))
		skel.set_bone_pose_rotation(_b3_ids[li], Quaternion(Vector3.RIGHT, swing_fold_3))
		if _b4_ids[li] >= 0:
			skel.set_bone_pose_rotation(_b4_ids[li], Quaternion(Vector3.RIGHT, swing_fold_4))
		if _hoof_align != null:
			# Khóa 100% móng phẳng/chống mũi nghỉ khi chạm đất (thả tự do khi đang dậm móng cào bùn hoặc bước thu chân!)
			var in_sq := (not use_world_pin) and (not is_rest_hind) and (is_paw_leg or v < 0.25)
			var paw_air := clampf((tgt_p.y - rest_p.y) / 0.028, 0.0, 1.0) if in_sq else 0.0
			var tgt_al := 1.0 if is_rest_hind else ((1.0 - paw_air) if in_sq else maxf(st.w, w_idle))
			_hoof_align.stance[li] = tgt_al if tgt_al >= _hoof_align.stance[li] else lerpf(_hoof_align.stance[li], tgt_al, _ek_32)
			_hoof_align.pastern_pitch[li] = pastern_pitch
			_hoof_align.hoof_pitch[li] = hoof_ground_pitch + _terrain_pitch
			var hoof_bank_roll := clampf(-gia_toc_ngang * (0.014 + 0.010 * leg_mud) * move_amt, -0.16, 0.16)
			_hoof_align.hoof_roll[li] = clampf(_terrain_roll + hoof_bank_roll, -0.26, 0.26)
			_hoof_align.hoof_swing[li] = swing_fold_4
		if in_tree:
			hoof_world_pos[li] = xf_g * (tgt_p + Vector3(0.0, -_fetlock_h, -0.025))
	_has_last_tgt = true

	# 5) Nâng gốc đuôi tự nhiên + cong rủ chữ S mềm mại theo trọng lực chùm lông ướt (0 chĩa ngang cứng như que khi phi!) + vẫy đuổi ruồi & trường gió!
	var swish_tail := (_act_side * (38.0 * _DEG) * sin(act_u * PI * 3.0) * twitch_act_env) if idle_action == ACT_FLANK_TWITCH_SWISH else 0.0
	var tail_lat_g := clampf(-gia_toc_ngang * 0.038, -0.22, 0.22) * move_amt
	if _id_tail1 >= 0:
		var tail_lift := (4.5 * _DEG) * w_walk + (10.5 * _DEG) * w_trot + ((15.5 + 5.5 * surge) * _DEG) * w_gallop \
				+ ((6.0 * _DEG) * pre_tens if is_pre else 0.0) + (14.0 * _DEG) * twitch_act_env
		var tail_pitch := -tail_lift - 0.03 - _hit_tail_whip * 0.52
		var idle_tail := sin(_t * 1.45 + lech_pha * 8.0) * pow(maxf(sin(_t * 0.35 + lech_pha * 3.0), 0.0), 3.0) * 0.24 * (w_idle + 0.7 * w_walk)
		var pre_tail := sin(_t * (3.6 + 2.4 * pre_tens) + lech_pha * 7.0) * (0.16 + 0.16 * pre_tens) if is_pre else 0.0
		var move_tail := sin(_t * (2.2 + 2.8 * phi) + lech_pha * 9.0) * (0.12 * w_walk + 0.18 * (w_trot + w_gallop))
		var tail_sway := _hit_tail_whip * _hit_side * 0.52 + idle_tail + swish_tail + pre_tail + move_tail + tail_lat_g * 0.55
		skel.set_bone_pose_rotation(_id_tail1, Quaternion(Vector3.RIGHT, tail_pitch) * Quaternion(Vector3.FORWARD, tail_sway))
	if _id_tail2 >= 0:
		# Khúc giữa đuôi uốn rủ mềm mại xuống theo trọng lượng chùm đuôi ướt & sóng nhún trễ pha nhịp phi!
		var tail2_droop := (11.5 * _DEG) * (0.28 + 0.72 * w_gallop + 0.35 * w_trot) + sin((pha - 0.34) * TAU) * (6.2 * _DEG) * w_gallop
		skel.set_bone_pose_rotation(_id_tail2, Quaternion(Vector3.RIGHT, tail2_droop) * Quaternion(Vector3.FORWARD, swish_tail * 0.65 + tail_lat_g))
	if _spring_bo != null:
		var wind_w := Vector3.ZERO
		if in_tree:
			var fwd_w := -xf_g.basis.z
			var rt_w := xf_g.basis.x
			var swish := sin(_t * (1.8 + 1.2 * w_walk + 3.6 * phi) + lech_pha * 9.0) * (0.08 * w_idle + 0.12 * w_walk + 0.22 * (w_trot + w_gallop))
			var act_jingle := sin(act_u * PI * 7.0) * snort_shake_env * 0.95 + _act_side * sin(act_u * PI * 3.0) * twitch_act_env * 1.45
			var bounce_y := clampf(-_com_vy * 1.20 - _hoof_impact * 0.35, -1.15, 1.05)
			# Cân bằng lực cản khí động với trọng lượng chùm đuôi ướt (trần 1.55 thay vì 3.04 -> đuôi uốn cong mềm chứ không chĩa ngang đơ!)
			var aero_back := clampf(v * 0.155 + gia_toc_doc * 0.04, 0.0, 1.55)
			wind_w = -fwd_w * aero_back + rt_w * (swish + act_jingle + clampf(gia_toc_ngang * 0.12, -1.2, 1.2)) + Vector3.UP * bounce_y + _hit_spring_impulse
		_spring_bo.set_external_force(wind_w)
		# Biến điệu độ cứng/cản riêng từng chuỗi mô mềm (20 Hz): tai căng khi đua/cụp, yếm đung đưa nặng khi phi, đuôi uốn mềm tự nhiên!
		_sb_tune_t += dt_c
		if _sb_tune_t >= 0.05:
			_sb_tune_t = 0.0
			var ear_tense := clampf(_hit_ear_pin + pre_tens * 0.55 + w_gallop * 0.42, 0.0, 1.0)
			var ear_k := lerpf(4.9, 8.6, ear_tense)
			var ear_d := lerpf(0.56, 0.78, ear_tense)
			_spring_bo.set_stiffness(0, ear_k); _spring_bo.set_drag(0, ear_d)
			_spring_bo.set_stiffness(1, ear_k); _spring_bo.set_drag(1, ear_d)
			var dew_dyn := clampf(move_amt * 0.65 + _hoof_impact * 0.45, 0.0, 1.0)
			_spring_bo.set_stiffness(2, lerpf(7.8, 6.3, dew_dyn))
			_spring_bo.set_gravity(2, lerpf(0.52, 0.86, dew_dyn))
			var tail_whip_dyn := clampf(absf(_hit_tail_whip) * 0.8 + twitch_act_env * 0.7 + absf(gia_toc_ngang) * 0.08, 0.0, 1.0)
			_spring_bo.set_stiffness(3, lerpf(0.60, 0.36, tail_whip_dyn))
			_spring_bo.set_drag(3, lerpf(0.36, 0.25, tail_whip_dyn))
			_spring_bo.set_gravity(3, lerpf(1.42, 1.28, w_gallop))

	# 5b) Đồng bộ Hitbox Jolt mông & thân bò ở 15 Hz (kiem_tra_cham_gay dùng capsule giải tích 60 Hz trực tiếp từ xương -> giảm 75% broadphase wake!)
	_jolt_sync_t += dt_c
	if _jolt_sync_t >= 0.066:
		_jolt_sync_t = 0.0
		if _rump_area != null and _id_pelvis >= 0:
			var gp_p := skel.get_bone_global_pose(_id_pelvis)
			_rump_area.transform = Transform3D(gp_p.basis, gp_p * Vector3(0.0, 0.015, 0.0))
			if _body_col != null and _id_thorax >= 0:
				var p_pel := gp_p.origin
				var p_th := skel.get_bone_global_pose(_id_thorax).origin
				var p_mid := (p_pel + p_th) * 0.5
				var sp_fwd := p_th - p_pel
				if sp_fwd.length_squared() > 1e-4:
					_body_col.transform = Transform3D(Basis.looking_at(sp_fwd.normalized(), Vector3.UP), p_mid + Vector3(0.0, -0.04, -0.05))
				else:
					_body_col.position = p_mid + Vector3(0.0, -0.04, -0.05)

	# 6) Cập nhật tham số sinh lý & vật liệu (nhịp thở lồng ngực GPU + bùn & mồ hôi)
	if v > 1.0:
		do_bun_tich_luy = minf(do_bun_tich_luy + dt_c * (0.012 + 0.026 * mud_d) * clampf(v / 9.0, 0.2, 1.4), 0.95)
		do_mo_hoi = minf(do_mo_hoi + dt_c * (0.010 + 0.018 * pull + 0.022 * surge) * clampf(v / 9.0, 0.2, 1.4), 0.96)
	elif is_post:
		do_mo_hoi = maxf(do_mo_hoi, 0.65 * post_pant)
	_param_timer += dt_c
	if _param_timer >= 0.05 and mi:
		_param_timer = 0.0
		mi.set_instance_shader_parameter("nhip_tho", breath_sig)
		mi.set_instance_shader_parameter("do_bun", do_bun_tich_luy)
		mi.set_instance_shader_parameter("do_mo_hoi", do_mo_hoi)


class _HoofAlignModifier extends SkeletonModifier3D:
	var b2_ids := PackedInt32Array([-1, -1, -1, -1])
	var b3_ids := PackedInt32Array([-1, -1, -1, -1])
	var b4_ids := PackedInt32Array([-1, -1, -1, -1])
	var stance := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var pastern_pitch := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var hoof_pitch := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var hoof_roll := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var hoof_swing := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])

	func _process_modification_with_delta(_delta: float) -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		for li in 4:
			var st := stance[li]
			var id2 := b2_ids[li]
			var id3 := b3_ids[li]
			var id4 := b4_ids[li]
			if id2 < 0 or id3 < 0:
				continue
			if st <= 0.01:
				if id4 >= 0:
					sk.set_bone_pose_rotation(id4, Quaternion(Vector3.RIGHT, hoof_swing[li]))
				continue
			var par_q2 := sk.get_bone_global_pose(id2).basis.get_rotation_quaternion()
			var tgt_q3_global := Quaternion(Vector3.RIGHT, pastern_pitch[li] if id4 >= 0 else hoof_pitch[li])
			var q3_flat_local := par_q2.inverse() * tgt_q3_global
			var cur_q3 := sk.get_bone_pose_rotation(id3)
			var q3_final := cur_q3.slerp(q3_flat_local, st)
			sk.set_bone_pose_rotation(id3, q3_final)
			if id4 >= 0:
				var q3_world := par_q2 * q3_final
				var q4_ground := Quaternion(Vector3.FORWARD, hoof_roll[li]) * Quaternion(Vector3.RIGHT, hoof_pitch[li])
				var q4_flat_local := q3_world.inverse() * q4_ground
				var q4_sw := Quaternion(Vector3.RIGHT, hoof_swing[li])
				sk.set_bone_pose_rotation(id4, q4_sw.slerp(q4_flat_local, st))
