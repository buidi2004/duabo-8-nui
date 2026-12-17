extends Node3D
## Nhân vật Nài Bò điều khiển góc nhìn thứ 3 (xuống khỏi bừa tự do đi bộ, chạy, nhảy, lội bùn & vung xà-lul vật lý).
## - Tái sử dụng 100% khung xương 36 xương MakeHuman (gồm toe_L/toe_R có trọng số thật) + shader da/áo/quần/khăn rằn/FACS.
## - Sinh cơ học đi/chạy v2:
##   + World-Space Zero-Slide Foot Pinning (khóa tọa độ thế giới từng bàn chân trong pha trụ -> 0% trượt chân!).
##   + Tách rõ đi bộ (con lắc ngược, có pha chống kép duty=0.58) và chạy nước rút (mô hình lò xo, có PHA BAY duty=0.34).
##   + Đúng pha bob, hip_yaw, foot_pitch + uốn ngón chân (toe_L/toe_R) + IK bám dốc độc lập từng bàn chân.
##   + Hysteresis thể lực chạy bộ (hết giật khi cạn thể lực), va chạm bò/bừa/chùa/khán đài + đánh xà-lul vật lý (Q / Click).

const NapMesh := preload("res://thu_tuc/nap_mesh.gd")
const DoiBo := preload("res://thu_tuc/doi_bo.gd")

const TOC_DO_DI := 2.65
const TOC_DO_CHAY := 6.35
const TOC_DO_CUI := 1.62
const TOC_DO_LUOT := 8.85
const LUC_NHAY := 5.65
const TRONG_LUC := 16.5
const BAN_KINH_MAP := 620.0
const BAN_KINH_NGUOI := 0.34

var mau_ao := Color(0.10, 0.30, 0.68)
var dang_hoat_dong := false
var an_dau_fp := false      ## true ở Góc nhìn thứ nhất (thu nhỏ xương head -> không xuyên đầu, vẫn thấy tay cầm xà-lul & chân!)

# Tham chiếu thế giới & camera
var san_dua: Node3D
var ban_do: Node3D
var camera: Camera3D

# Trạng thái vận động & sinh lý
var van_toc := Vector3.ZERO
var toc_do_ngang := 0.0
var dang_tren_dat := true
var dang_chay_nhanh := false
var dang_cui := false       ## Cúi thấp / rón rén (Ctrl / nút HUD)
var dang_luot := false      ## Lướt né bùn nhanh (X / nút HUD)
var cu_chi_hien_tai := 0    ## 0=Không, 1=Chào [4], 2=Mừng [5], 3=Lau mồ hôi [6], 4=Múa gậy [7], 5=Vuốt bò / Chào lễ [8]
var dang_loi_bun := false
var the_luc := 1.0          ## 0..1 thể lực chạy bộ
var _can_hoi_the_luc := false
var do_bun := 0.38          ## 0..1 bùn bám chân/quần khi lội ruộng
var do_sau_nuoc := 0.0

# Dữ liệu chân xuất ra hệ thống vết lún bùn & gợn sóng nước (0 = trái, 1 = phải)
var foot_world_pos := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var foot_stance := PackedFloat32Array([1.0, 1.0])
var foot_touchdown := PackedFloat32Array([0.0, 0.0])
var foot_impact := PackedFloat32Array([0.0, 0.0])

# Hook điều khiển từ nút UI trên màn hình
var ui_chay := false
var ui_nhay := false
var ui_cui := false
var ui_luot := false

# Mô hình & khung xương MakeHuman 36 xương
var skel: Skeleton3D
var mesh_mi: MeshInstance3D
var _id := {}
var _bs_idx := {}
var _att_hand_R: BoneAttachment3D
var _xa_lul: Node3D
var _vfx_buoc_nuoc: GPUParticles3D
var _vfx_buoc_bun: GPUParticles3D
var _vfx_cham_gay: GPUParticles3D

var _thigh_rest_L := Vector3(-0.1022, 0.0056, -0.0486)
var _thigh_rest_R := Vector3(0.1022, 0.0056, -0.0486)
var _v_thigh_L := Vector3(-0.0402, -0.4110, -0.0309)
var _v_thigh_R := Vector3(0.0402, -0.4110, -0.0309)
var _v_shin_L := Vector3(-0.0437, -0.3990, 0.0099)
var _v_shin_R := Vector3(0.0437, -0.3990, 0.0099)
var _v_uarm_L := Vector3(-0.1618, -0.1846, 0.0024)
var _v_uarm_R := Vector3(0.1618, -0.1846, 0.0024)
var _v_farm_L := Vector3(-0.1291, -0.1213, -0.1816)
var _v_farm_R := Vector3(0.1291, -0.1213, -0.1816)
var _len_thigh := 0.414
var _len_shin := 0.402
var _ankle_h := 0.0686
var _grip_R := Vector3(0.0329, -0.0610, -0.0843)
var _grip_L := Vector3(-0.0329, -0.0610, -0.0843)
var _grip_axis_R := Vector3(-0.3883, 0.4422, -0.8085)

# Trạng thái dắt đôi bò từ Chuồng Bò ra sân đua
var dang_dat_bo := false
var chuong_dat: Node3D = null
var _lead_blend := 0.0
var _lead_dir_loc_s := Vector3(-0.30, -0.38, 0.86)
var _lead_uL_s := Vector3(-0.26, -0.88, 0.24)
var _lead_fL_s := Vector3(-0.18, -0.34, 0.78)
var _lead_arm_init := false
var ui_di_chuyen_w := Vector2.ZERO ## vector hướng đi thế giới (x, z) tùy chọn cho điều khiển tự động / kiểm thử!
var ui_stick := Vector2.ZERO        ## cần gạt ảo cảm ứng tương đối theo Camera (x = phải, y = tiến tới!)

# Trạng thái bước chân, nhảy mượt & World-Space Foot Pinning (0 = trái, 1 = phải)
var _t := 0.0
var _pha_buoc := 0.0
var _yaw_than := 0.0
var _prev_yaw := 0.0
var _prev_vel_xz := Vector3.ZERO
var _turn_roll := 0.0
var _turn_roll_v := 0.0
var _turn_yaw_rate := 0.0
var _accel_pitch := 0.0
var _accel_pitch_v := 0.0
var _torso_twist := 0.0
var _torso_twist_v := 0.0
var _pivot_plant := 0.0
var _float_y := 0.0
var _float_vy := 0.0
var _brake_blend := 0.0
var _slope_pitch := 0.0
var _gaze_ox_t := 0.10
var _gaze_ox_cache: Node3D = null
var _ek_dt := -1.0
var _ek_85 := 0.13
var _ek_95 := 0.14
var _ek_100 := 0.15
var _ek_110 := 0.16
var _ek_115 := 0.17
var _ek_120 := 0.18
var _ek_140 := 0.21
var _ek_180 := 0.26
var _move_blend := 0.0
var _run_blend := 0.0
var _mud_blend := 0.0
var _ground_nrm_w := Vector3.UP
var _air_blend := 0.0
var _coyote_t := 0.0
var _jump_buf_t := 0.0
var _prev_jump_down := false
var _just_landed := false
var _land_impact_v := 0.0
var _land_crouch := 0.0
var _land_crouch_v := 0.0
var _land_shock := 0.0
var _land_shock_v := 0.0
var _xalul_vib := 0.0
var _xalul_vib_v := 0.0
var _xa_lul_base_xf := Transform3D.IDENTITY
var _spring_khan: SpringBoneSimulator3D
var _last_fp_hide := -1

# Cache ID xương, rest inverse basis & blend shapes (0 tra Dictionary / 0 nối String ở 60 Hz!)
var _id_hips := -1
var _id_spine := -1
var _id_chest := -1
var _id_neck := -1
var _id_head := -1
var _id_eye_L := -1
var _id_eye_R := -1
var _id_th_L := -1
var _id_sh_L := -1
var _id_ft_L := -1
var _id_to_L := -1
var _id_th_R := -1
var _id_sh_R := -1
var _id_ft_R := -1
var _id_to_R := -1
var _id_cl_L := -1
var _id_u_L := -1
var _id_f_L := -1
var _id_tw_L := -1
var _id_h_L := -1
var _id_cl_R := -1
var _id_u_R := -1
var _id_f_R := -1
var _id_tw_R := -1
var _id_h_R := -1
var _hips_rest_orig := Vector3.ZERO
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
var _bs_vals := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var _foot_pinned := [false, false]
var _prev_foot_stance := [false, false]
var _foot_pin_w := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _foot_liftoff_loc := PackedVector3Array([Vector3(-0.140, 0.0686, -0.025), Vector3(0.140, 0.0686, 0.035)])
var _foot_liftoff_lift := PackedFloat32Array([0.0, 0.0])
var _last_ground_tgt := PackedVector3Array([Vector3(-0.140, 0.0686, -0.025), Vector3(0.140, 0.0686, 0.035)])
var _last_ground_fp := PackedFloat32Array([0.0, 0.0])
var _last_ground_tb := PackedFloat32Array([0.0, 0.0])
var _foot_tgts_buf := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _foot_out_loc := PackedVector3Array([Vector3(-0.140, 0.0686, -0.025), Vector3(0.140, 0.0686, 0.035)])
var _foot_out_init := false
var _arm_cur_init := false
var _uL_cur := Vector3(-0.14, -0.92, 0.02)
var _fL_cur := Vector3(-0.06, -0.88, -0.24)
var _uR_cur := Vector3(0.24, -0.90, -0.02)
var _fR_cur := Vector3(0.28, -0.84, -0.28)
var _aimR_cur := Vector3(0.32, 0.04, -0.94)
var _poleL_cur := Vector3(-0.84, -0.38, 0.38)
var _poleR_cur := Vector3(0.84, -0.38, 0.38)
var _clavL_cur := Vector3.ZERO
var _clavR_cur := Vector3.ZERO
var _supL_cur := -0.9773844
var _farm_roll_R := 0.9773844
var _farm_roll_init := false
var _foot_fp_buf := PackedFloat32Array([0.0, 0.0])
var _foot_roll_buf := PackedFloat32Array([0.0, 0.0])
var _foot_tb_buf := PackedFloat32Array([0.0, 0.0])
var _floor_y_buf := PackedFloat32Array([0.0, 0.0])
var _hip_slope_y := 0.0
var _eye_saccade := Vector2.ZERO
var _eye_saccade_tgt := Vector2.ZERO
var _eye_saccade_t := 1.6
var _gaze_yaw := 0.0
var _gaze_pitch := 0.0
var _eye_gaze_yaw := 0.0
var _eye_gaze_pitch := 0.0

# Trạng thái vung/chọc cây xà-lul vật lý khi đi bộ
var _danh_dang_chay := false
var _danh_t := 0.0
const _DANH_THOI_LUONG := 0.44
var _danh_cooldown := 0.0
var _danh_da_trung := false
var _danh_da_phat_gio := false
var _danh_da_te_nuoc := false
var _danh_recoil := 0.0
var _danh_prev_tip_w := Vector3.ZERO
var _danh_has_prev_tip := false
var _click_press_pos := Vector2.ZERO
var _click_down := false
var thuc_vua_phat := false
var _thuc_vua_phat_t := 0.0

# Trạng thái cúi thấp, lướt né & 5 cử chỉ biểu cảm chân thật (đồng bộ FACS + cánh tay + cột sống)
var _cui_blend := 0.0
var _luot_t := 0.0
const _LUOT_THOI_LUONG := 0.34
var _luot_cd := 0.0
var _luot_dir := Vector3(0.0, 0.0, -1.0)
var _cu_chi_loai_hien := 0
var _cu_chi_t := 0.0
var _cu_chi_dur := 2.0
var _cu_chi_blend := 0.0
var _cu_chi_co_bo := false
var _cu_chi_ox: Node3D = null
var _cu_chi_da_rung_gay := false

# Khăn rằn 12 xương & biểu cảm
var _khan_ang := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var _khan_vel := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var _blink_timer := 2.8
var _blink_t := -1.0
var _mud_sync_t := 0.0


func _ready() -> void:
	_dung_nhan_vat()
	_tao_vfx_chan()
	_tao_vfx_cham_gay()
	visible = false
	set_physics_process(false)


func _dung_nhan_vat() -> void:
	var meta := NapMesh.doc("nai")
	var bones: Array = meta.get("bones", [])
	if meta.has("grip_R"):
		var gr: Array = meta.grip_R
		_grip_R = Vector3(float(gr[0]), float(gr[1]), float(gr[2]))
	if meta.has("grip_L"):
		var gl: Array = meta.grip_L
		_grip_L = Vector3(float(gl[0]), float(gl[1]), float(gl[2]))
	if meta.has("grip_axis_R"):
		var ar: Array = meta.grip_axis_R
		_grip_axis_R = Vector3(float(ar[0]), float(ar[1]), float(ar[2])).normalized()
	if meta.has("ankle_height"):
		_ankle_h = float(meta.ankle_height)

	var m_nai: ArrayMesh = DoiBo.lay_mesh_nai_chung()
	skel = Skeleton3D.new()
	skel.name = "KhungXuongNguoiChoi"
	skel.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	add_child(skel)

	for b in bones:
		_id[b.name] = skel.add_bone(b.name)
	var skin := Skin.new()
	for b in bones:
		var i: int = _id[b.name]
		var gp := Vector3(float(b.pos[0]), float(b.pos[1]), float(b.pos[2]))
		var lp := gp
		if int(b.parent) >= 0:
			var pb: Dictionary = bones[int(b.parent)]
			lp = gp - Vector3(float(pb.pos[0]), float(pb.pos[1]), float(pb.pos[2]))
			skel.set_bone_parent(i, int(b.parent))
		skel.set_bone_rest(i, Transform3D(Basis(), lp))
		skin.add_bind(i, Transform3D(Basis(), -gp))
	skel.reset_bone_poses()

	if _id.has("thigh_L") and _id.has("shin_L") and _id.has("foot_L"):
		_thigh_rest_L = skel.get_bone_rest(_id["thigh_L"]).origin
		_thigh_rest_R = skel.get_bone_rest(_id["thigh_R"]).origin
		_v_thigh_L = skel.get_bone_rest(_id["shin_L"]).origin
		_v_thigh_R = skel.get_bone_rest(_id["shin_R"]).origin
		_v_shin_L = skel.get_bone_rest(_id["foot_L"]).origin
		_v_shin_R = skel.get_bone_rest(_id["foot_R"]).origin
		_len_thigh = _v_thigh_L.length()
		_len_shin = _v_shin_L.length()
	if _id.has("upperarm_L") and _id.has("forearm_L") and _id.has("hand_L"):
		_v_uarm_L = skel.get_bone_rest(_id["forearm_L"]).origin
		_v_uarm_R = skel.get_bone_rest(_id["forearm_R"]).origin
		_v_farm_L = (skel.get_bone_rest(_id["forearm_twist_L"]).origin + skel.get_bone_rest(_id["hand_L"]).origin) if _id.has("forearm_twist_L") else skel.get_bone_rest(_id["hand_L"]).origin
		_v_farm_R = (skel.get_bone_rest(_id["forearm_twist_R"]).origin + skel.get_bone_rest(_id["hand_R"]).origin) if _id.has("forearm_twist_R") else skel.get_bone_rest(_id["hand_R"]).origin

	# Cache ID xương cốt lõi & nghịch đảo Basis rest IK một lần duy nhất -> 0 tra Dictionary / 0 tính inverse ở 60 Hz!
	_id_hips = _id.get("hips", -1)
	_id_spine = _id.get("spine", -1)
	_id_chest = _id.get("chest", -1)
	_id_neck = _id.get("neck", -1)
	_id_head = _id.get("head", -1)
	_id_eye_L = _id.get("eye_L", -1)
	_id_eye_R = _id.get("eye_R", -1)
	_id_th_L = _id.get("thigh_L", -1); _id_sh_L = _id.get("shin_L", -1); _id_ft_L = _id.get("foot_L", -1); _id_to_L = _id.get("toe_L", -1)
	_id_th_R = _id.get("thigh_R", -1); _id_sh_R = _id.get("shin_R", -1); _id_ft_R = _id.get("foot_R", -1); _id_to_R = _id.get("toe_R", -1)
	_id_cl_L = _id.get("clavicle_L", -1); _id_u_L = _id.get("upperarm_L", -1); _id_f_L = _id.get("forearm_L", -1); _id_tw_L = _id.get("forearm_twist_L", -1); _id_h_L = _id.get("hand_L", -1)
	_id_cl_R = _id.get("clavicle_R", -1); _id_u_R = _id.get("upperarm_R", -1); _id_f_R = _id.get("forearm_R", -1); _id_tw_R = _id.get("forearm_twist_R", -1); _id_h_R = _id.get("hand_R", -1)
	if _id_hips >= 0:
		_hips_rest_orig = skel.get_bone_rest(_id_hips).origin
	_rest_th_inv_L = _basis_tu_truc(_v_thigh_L, Vector3(0.0, 0.0, -1.0)).inverse()
	_rest_th_inv_R = _basis_tu_truc(_v_thigh_R, Vector3(0.0, 0.0, -1.0)).inverse()
	_rest_sh_inv_L = _basis_tu_truc(_v_shin_L, Vector3(0.0, 0.0, -1.0)).inverse()
	_rest_sh_inv_R = _basis_tu_truc(_v_shin_R, Vector3(0.0, 0.0, -1.0)).inverse()
	var vuL := _v_uarm_L.normalized()
	var vfL := _v_farm_L.normalized()
	var relL := vuL - vfL
	if relL.length_squared() < 1e-4:
		relL = Vector3(-0.6, -0.4, 0.7)
	_rest_u_inv_L = _basis_tu_truc(vuL, relL).inverse()
	_rest_f_inv_L = _basis_tu_truc(vfL, relL).inverse()
	var vuR := _v_uarm_R.normalized()
	var vfR := _v_farm_R.normalized()
	var relR := vuR - vfR
	if relR.length_squared() < 1e-4:
		relR = Vector3(0.6, -0.4, 0.7)
	_rest_u_inv_R = _basis_tu_truc(vuR, relR).inverse()
	_rest_f_inv_R = _basis_tu_truc(vfR, relR).inverse()

	mesh_mi = MeshInstance3D.new()
	mesh_mi.name = "ThanNguoiChoi"
	mesh_mi.mesh = m_nai
	mesh_mi.skin = skin
	mesh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skel.add_child(mesh_mi)
	mesh_mi.skeleton = NodePath("..")
	mesh_mi.extra_cull_margin = 1.2
	var mob_pl := OS.has_feature("mobile") or OS.get_name() == "Android" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]
	# Giữ lưới mịn quanh mặt/bàn tay/khớp vai/khuỷu/cổ tay/gối cho nhân vật người chơi chính ở cận cảnh 3rd-person & dắt bò!
	mesh_mi.lod_bias = 0.56 if mob_pl else 0.92
	var m_nai_b: ArrayMesh = DoiBo.lay_mesh_bong_nai_chung()
	if m_nai_b != null and m_nai_b.get_surface_count() > 0:
		var mb_pl := MeshInstance3D.new()
		mb_pl.name = "NguoiChoiShadowProxy"
		mb_pl.mesh = m_nai_b
		mb_pl.skin = skin
		mb_pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mb_pl.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if mob_pl:
			mb_pl.lod_bias = 0.28
			mb_pl.visibility_range_end = 52.0
			mb_pl.visibility_range_end_margin = 6.0
		skel.add_child(mb_pl)
		mb_pl.skeleton = NodePath("..")
		mb_pl.extra_cull_margin = 1.2
	mesh_mi.set_instance_shader_parameter("mau_long", mau_ao)
	mesh_mi.set_instance_shader_parameter("do_bun", do_bun)
	mesh_mi.set_instance_shader_parameter("sac_mat_do", 0.28)
	mesh_mi.set_instance_shader_parameter("bieu_cam_cang", 0.20)

	var bs_names := ["blink_L", "blink_R", "brow_fierce", "grit_strain", "shout_urge", "wind_squint", "smirk_charm", "breath_flare"]
	for bsi in 8:
		var bsn: String = bs_names[bsi]
		var bi := mesh_mi.find_blend_shape_by_name(bsn)
		_bs_ids[bsi] = bi
		if bi >= 0:
			_bs_idx[bsn] = bi

	# Gắn cây xà-lul trên tay phải trùng khít 100% trục ống nắm đấm thật (_grip_axis_R -> hướng về trước -Z!)
	_att_hand_R = BoneAttachment3D.new()
	_att_hand_R.name = "GanTayPhai"
	skel.add_child(_att_hand_R)
	_att_hand_R.bone_name = "hand_R"
	if _id_h_R >= 0:
		_att_hand_R.bone_idx = _id_h_R
	_xa_lul = _tao_cay_xa_lul()
	var ax_y := _grip_axis_R.normalized()
	var ref_v := Vector3.UP if absf(ax_y.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var ax_x := ref_v.cross(ax_y).normalized()
	var ax_z := ax_x.cross(ax_y).normalized()
	_xa_lul_base_xf = Transform3D(Basis(ax_x, ax_y, ax_z), _grip_R)
	_xa_lul.transform = _xa_lul_base_xf
	_att_hand_R.add_child(_xa_lul)

	# Bộ mô phỏng vải C++ gốc Godot 4.8 (SpringBoneSimulator3D + 4 collider .position_offset chuẩn thân ngực/cổ/đầu) cho 12 xương khăn rằn!
	if _id.has("khan_head_L0") and _id.has("khan_neck_R2") and _id_chest >= 0 and _id_head >= 0 and _id_neck >= 0:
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
			_spring_khan.set_root_bone(ci, _id[kchains[ci][0]])
			_spring_khan.set_end_bone(ci, _id[kchains[ci][1]])
			_spring_khan.set_center_from(ci, SpringBoneSimulator3D.CENTER_FROM_BONE)
			_spring_khan.set_center_bone(ci, _id_chest if ci >= 2 else _id_head)
			_spring_khan.set_stiffness(ci, float(kchains[ci][2]))
			_spring_khan.set_drag(ci, float(kchains[ci][3]))
			_spring_khan.set_gravity(ci, 0.72)
			_spring_khan.set_gravity_direction(ci, Vector3(0.0, -0.92, 0.38).normalized())
			_spring_khan.set_radius(ci, 0.015)
			_spring_khan.set_enable_all_child_collisions(ci, true)
		var col_chest := SpringBoneCollisionCapsule3D.new()
		col_chest.name = "ColChest"
		col_chest.bone = _id_chest
		col_chest.radius = 0.162
		col_chest.height = 0.46
		col_chest.position_offset = Vector3(0.0, 0.145, -0.052)
		_spring_khan.add_child(col_chest)
		var col_upper_chest := SpringBoneCollisionSphere3D.new()
		col_upper_chest.name = "ColUpperChest"
		col_upper_chest.bone = _id_chest
		col_upper_chest.radius = 0.152
		col_upper_chest.position_offset = Vector3(0.0, 0.255, -0.048)
		_spring_khan.add_child(col_upper_chest)
		var col_neck := SpringBoneCollisionCapsule3D.new()
		col_neck.name = "ColNeck"
		col_neck.bone = _id_neck
		col_neck.radius = 0.080
		col_neck.height = 0.18
		col_neck.position_offset = Vector3(0.0, 0.055, -0.012)
		_spring_khan.add_child(col_neck)
		var col_head := SpringBoneCollisionSphere3D.new()
		col_head.name = "ColHead"
		col_head.bone = _id_head
		col_head.radius = 0.110
		col_head.position_offset = Vector3(0.0, 0.088, 0.008)
		_spring_khan.add_child(col_head)
		skel.add_child(_spring_khan)


func _tao_cay_xa_lul() -> Node3D:
	# Dùng chung cây xà-lul tre Bảy Núi thanh gọn (bọc da 2.24cm vừa khít 4 ngón tay -> 0mm xuyên ngón!)
	var g := DoiBo.tao_cay_xa_lul_chung()
	g.name = "CayXaLulDiBo"
	return g


func _tao_vfx_chan() -> void:
	_vfx_buoc_nuoc = GPUParticles3D.new()
	_vfx_buoc_nuoc.name = "TiaNuocChan"
	_vfx_buoc_nuoc.amount = 64
	_vfx_buoc_nuoc.lifetime = 0.46
	_vfx_buoc_nuoc.emitting = false
	_vfx_buoc_nuoc.local_coords = false
	_vfx_buoc_nuoc.visibility_aabb = AABB(Vector3(-12, -4, -12), Vector3(24, 8, 24))
	_vfx_buoc_nuoc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_align_y = true
	pm.gravity = Vector3(0.0, -10.8, 0.0)
	pm.damping_min = 1.1
	pm.damping_max = 2.0
	pm.scale_min = 0.55
	pm.scale_max = 1.15
	pm.anim_offset_min = 0.0
	pm.anim_offset_max = 1.0
	var sc_curve := Curve.new()
	sc_curve.add_point(Vector2(0.0, 0.45))
	sc_curve.add_point(Vector2(0.25, 1.0))
	sc_curve.add_point(Vector2(1.0, 0.65))
	var sc_tex := CurveTexture.new()
	sc_tex.curve = sc_curve
	pm.scale_curve = sc_tex
	var c_grad := Gradient.new()
	c_grad.offsets = PackedFloat32Array([0.0, 0.14, 0.62, 1.0])
	c_grad.colors = PackedColorArray([
		Color(0.96, 0.92, 0.84, 0.0),
		Color(0.94, 0.88, 0.78, 0.76),
		Color(0.86, 0.80, 0.68, 0.36),
		Color(0.78, 0.72, 0.60, 0.0),
	])
	var c_tex := GradientTexture1D.new()
	c_tex.gradient = c_grad
	pm.color_ramp = c_tex
	_vfx_buoc_nuoc.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.14)
	qm.material = DoiBo.lay_vat_lieu_tia_nuoc_chung()
	_vfx_buoc_nuoc.draw_pass_1 = qm
	_vfx_buoc_nuoc.position = Vector3(0.0, 0.04, 0.0)
	add_child(_vfx_buoc_nuoc)

	# Cục bùn 3D siêu nhẹ bắn quanh bàn chân khi đi/chạy trên gò bùn đặc (dùng chung mesh & shader unshaded với DoiBo!)
	_vfx_buoc_bun = GPUParticles3D.new()
	_vfx_buoc_bun.name = "CucBunChan"
	_vfx_buoc_bun.amount = 24
	_vfx_buoc_bun.lifetime = 0.50
	_vfx_buoc_bun.emitting = false
	_vfx_buoc_bun.local_coords = false
	_vfx_buoc_bun.visibility_aabb = AABB(Vector3(-10, -4, -10), Vector3(20, 8, 20))
	_vfx_buoc_bun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm_b := ParticleProcessMaterial.new()
	pm_b.particle_flag_align_y = true
	pm_b.gravity = Vector3(0.0, -12.6, 0.0)
	pm_b.damping_min = 0.65
	pm_b.damping_max = 1.35
	pm_b.anim_offset_min = 0.0
	pm_b.anim_offset_max = 1.0
	pm_b.scale_min = 0.34
	pm_b.scale_max = 0.92
	var sc_b := Curve.new()
	sc_b.add_point(Vector2(0.0, 0.90))
	sc_b.add_point(Vector2(0.75, 0.78))
	sc_b.add_point(Vector2(1.0, 0.08))
	var sc_bt := CurveTexture.new()
	sc_bt.curve = sc_b
	pm_b.scale_curve = sc_bt
	_vfx_buoc_bun.process_material = pm_b
	_vfx_buoc_bun.draw_pass_1 = DoiBo.tao_mesh_cuc_bun_chung()
	_vfx_buoc_bun.position = Vector3(0.0, 0.03, 0.0)
	add_child(_vfx_buoc_bun)


func _tao_vfx_cham_gay() -> void:
	_vfx_cham_gay = GPUParticles3D.new()
	_vfx_cham_gay.name = "VfxChamXaLul"
	_vfx_cham_gay.amount = 24
	_vfx_cham_gay.lifetime = 0.32
	_vfx_cham_gay.emitting = false
	_vfx_cham_gay.local_coords = false
	_vfx_cham_gay.visibility_aabb = AABB(Vector3(-8, -4, -8), Vector3(16, 8, 16))
	_vfx_cham_gay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 0.7, 0.0)
	pm.spread = 58.0
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 3.6
	pm.gravity = Vector3(0.0, -9.5, 0.0)
	pm.scale_min = 0.14
	pm.scale_max = 0.30
	pm.color = Color(0.86, 0.76, 0.60, 0.75)
	_vfx_cham_gay.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.28, 0.28)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = load("res://assets/vfx/tia_nuoc_vang.png")
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.roughness = 0.4
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	qm.material = sm
	_vfx_cham_gay.draw_pass_1 = qm
	add_child(_vfx_cham_gay)


func _reset_foot_pins() -> void:
	_foot_pinned[0] = false
	_foot_pinned[1] = false
	_prev_foot_stance[0] = false
	_prev_foot_stance[1] = false
	_foot_liftoff_loc[0] = Vector3(-0.140, _ankle_h, -0.025)
	_foot_liftoff_loc[1] = Vector3(0.140, _ankle_h, 0.035)
	_last_ground_tgt[0] = Vector3(-0.140, _ankle_h, -0.025)
	_last_ground_tgt[1] = Vector3(0.140, _ankle_h, 0.035)
	_foot_out_loc[0] = Vector3(-0.140, _ankle_h, -0.025)
	_foot_out_loc[1] = Vector3(0.140, _ankle_h, 0.035)
	_foot_out_init = false
	_arm_cur_init = false
	_farm_roll_init = false
	_last_ground_fp[0] = 0.0
	_last_ground_fp[1] = 0.0
	_last_ground_tb[0] = 0.0
	_last_ground_tb[1] = 0.0
	foot_stance[0] = 1.0
	foot_stance[1] = 1.0
	foot_touchdown[0] = 0.0
	foot_touchdown[1] = 0.0
	foot_impact[0] = 0.0
	foot_impact[1] = 0.0
	_hip_slope_y = 0.0
	_move_blend = 0.0
	_run_blend = 0.0
	_mud_blend = 1.0 if dang_loi_bun else 0.0
	_brake_blend = 0.0
	_turn_yaw_rate = 0.0


## Kích hoạt cú vung/chọc cây xà-lul vật lý khi đang đi bộ (phím Q / Click nhanh / nút UI).
func kich_hoat_danh_gay() -> void:
	if not dang_hoat_dong or _danh_dang_chay or _danh_cooldown > 0.0:
		return
	cu_chi_hien_tai = 0
	dang_cui = false
	_danh_dang_chay = true
	_danh_t = 0.0
	_danh_da_trung = false
	_danh_da_phat_gio = false
	_danh_da_te_nuoc = false
	_danh_recoil = 0.0
	_danh_has_prev_tip = false


## Bật/tắt tư thế cúi thấp rón rén (Ctrl / nút HUD). `bat_ep = 1` ép bật, `0` ép đứng, `-1` đảo trạng thái.
func chuyen_cui_thap(bat_ep := -1) -> void:
	if not dang_hoat_dong:
		return
	var muc_tieu := (not dang_cui) if bat_ep < 0 else (bat_ep > 0)
	if muc_tieu and (not dang_tren_dat or dang_luot):
		return
	dang_cui = muc_tieu
	if dang_cui:
		cu_chi_hien_tai = 0


## Kích hoạt pha lướt né / bứt tốc ngắn trên ruộng bùn (phím X / nút B tay cầm / nút HUD).
func kich_hoat_luot() -> void:
	if not dang_hoat_dong or dang_dat_bo or not dang_tren_dat or dang_luot or _luot_cd > 0.0 or the_luc < 0.18:
		return
	dang_cui = false
	cu_chi_hien_tai = 0
	dang_luot = true
	_luot_t = 0.0
	_luot_cd = 0.78
	the_luc = maxf(the_luc - 0.22, 0.0)
	var v_xz := Vector3(van_toc.x, 0.0, van_toc.z)
	if v_xz.length_squared() > 0.09:
		_luot_dir = v_xz.normalized()
	else:
		_luot_dir = Vector3(-sin(_yaw_than), 0.0, -cos(_yaw_than)).normalized()
	_land_crouch_v += 0.65
	if dang_loi_bun and is_inside_tree():
		_phat_tia_bun_chan(global_position, 1.15, true)


## Kích hoạt 1 trong 5 cử chỉ chân thật có biểu cảm FACS:
## 1=Chào khán giả [4], 2=Mừng chiến thắng [5], 3=Lau mồ hôi [6], 4=Múa gậy xà-lul [7], 5=Vuốt bò / Chào lễ [8].
func kich_hoat_cu_chi(loai: int) -> void:
	if not dang_hoat_dong or _danh_dang_chay or dang_luot or not dang_tren_dat:
		return
	var l := clampi(loai, 0, 5)
	if l == 0 or (cu_chi_hien_tai == l and _cu_chi_t > 0.18):
		cu_chi_hien_tai = 0
		return
	dang_cui = false
	cu_chi_hien_tai = l
	_cu_chi_loai_hien = l
	_cu_chi_t = 0.0
	_cu_chi_da_rung_gay = false
	match l:
		1: _cu_chi_dur = 2.05
		2: _cu_chi_dur = 2.15
		3: _cu_chi_dur = 2.05
		4: _cu_chi_dur = 1.95
		5:
			_cu_chi_ox = _tim_bo_gan_nhat(3.8)
			_cu_chi_co_bo = _cu_chi_ox != null
			_cu_chi_dur = 2.25 if _cu_chi_co_bo else 2.10


func ten_cu_chi_hien_tai() -> String:
	if dang_luot:
		return "Lướt né"
	if dang_cui:
		return "Cúi thấp"
	match cu_chi_hien_tai:
		1: return "Chào khán giả"
		2: return "Mừng chiến thắng"
		3: return "Lau mồ hôi"
		4: return "Múa gậy xà-lul"
		5: return "Vuốt cổ bò" if _cu_chi_co_bo else "Chào lễ hội"
	return ""


## Trả tọa độ 2 đầu cây xà-lul hiện tại [goc_tay_cam, mui_dinh] theo hệ thế giới (dùng trực tiếp từ pose xương, 0 trễ!).
func lay_doan_gay_world() -> Array:
	if skel == null or not _id.has("hand_R") or _xa_lul == null or not is_inside_tree():
		var p0 := global_position + Vector3(0.25, 0.9, 0.0)
		return [p0, p0 - global_basis.z * 1.0]
	var ha_xf: Transform3D = skel.get_bone_global_pose(_id["hand_R"])
	var stick_loc_xf: Transform3D = ha_xf * _xa_lul.transform
	var p_butt: Vector3 = skel.to_global(stick_loc_xf * Vector3(0.0, -0.16, 0.0))
	var p_tip: Vector3 = skel.to_global(stick_loc_xf * Vector3(0.0, 1.08, 0.0))
	return [p_butt, p_tip]


## Kích hoạt nhân vật xuống đất tại vị trí thế giới `pos_w` hướng `yaw_w`.
func kich_hoat(pos_w: Vector3, yaw_w: float, bun_ban_dau := 0.38) -> void:
	dang_hoat_dong = true
	visible = true
	set_physics_process(true)
	do_bun = bun_ban_dau
	if mesh_mi:
		mesh_mi.set_instance_shader_parameter("do_bun", do_bun)
	var gy := lay_do_cao_mat_dat(pos_w.x, pos_w.z)
	if is_inside_tree():
		global_position = Vector3(pos_w.x, gy, pos_w.z)
	else:
		position = Vector3(pos_w.x, gy, pos_w.z)
	_yaw_than = yaw_w
	_prev_yaw = yaw_w
	_prev_vel_xz = Vector3.ZERO
	_turn_roll = 0.0
	_accel_pitch = 0.0
	_slope_pitch = 0.0
	_air_blend = 0.0
	_coyote_t = 0.11
	_jump_buf_t = 0.0
	_just_landed = false
	_land_impact_v = 0.0
	rotation = Vector3(0.0, _yaw_than, 0.0)
	van_toc = Vector3.ZERO
	toc_do_ngang = 0.0
	dang_tren_dat = true
	_can_hoi_the_luc = false
	_danh_dang_chay = false
	_danh_t = 0.0
	_danh_cooldown = 0.0
	dang_cui = false
	_cui_blend = 0.0
	dang_luot = false
	_luot_t = 0.0
	_luot_cd = 0.0
	cu_chi_hien_tai = 0
	_cu_chi_loai_hien = 0
	_cu_chi_t = 0.0
	_cu_chi_blend = 0.0
	_cu_chi_co_bo = false
	_cu_chi_ox = null
	_land_crouch = 0.06
	_land_crouch_v = 0.45
	_reset_foot_pins()
	dat_an_dau_fp(an_dau_fp)
	_cap_nhat_hoat_anh(0.0)


func tat_hoat_dong() -> void:
	dang_hoat_dong = false
	dang_dat_bo = false
	chuong_dat = null
	_lead_blend = 0.0
	visible = false
	set_physics_process(false)
	_danh_dang_chay = false
	dang_cui = false
	_cui_blend = 0.0
	dang_luot = false
	_luot_t = 0.0
	cu_chi_hien_tai = 0
	_cu_chi_blend = 0.0
	ui_chay = false
	ui_nhay = false
	ui_cui = false
	ui_luot = false
	_click_down = false
	if _vfx_buoc_nuoc:
		_vfx_buoc_nuoc.emitting = false
	if _vfx_buoc_bun:
		_vfx_buoc_bun.emitting = false


func dat_trang_thai_dat_bo(bat: bool, cb: Node3D = null) -> void:
	dang_dat_bo = bat
	chuong_dat = cb if bat else null


## Vị trí thế giới chính xác của lòng bàn tay trái (_grip_L) để nối khít dây mũi bò (0.0mm hở/trễ!).
func lay_tay_cam_day_world() -> Vector3:
	if skel and is_inside_tree() and _id.has("hand_L"):
		return skel.global_transform * (skel.get_bone_global_pose(_id["hand_L"]) * _grip_L)
	return global_position + global_basis * Vector3(-0.26, 1.02, 0.14)


func dat_an_dau_fp(an: bool) -> void:
	an_dau_fp = an
	if skel and _id.has("head"):
		skel.set_bone_pose_scale(_id["head"], Vector3(0.001, 0.001, 0.001) if an else Vector3.ONE)


## Vị trí tầm mắt thế giới bám theo xương đầu, nhún gối & địa hình cho Camera Góc Nhìn Thứ Nhất đi bộ.
func vi_tri_mat_global() -> Vector3:
	if skel and is_inside_tree() and _id.has("head"):
		var head_xf: Transform3D = skel.get_bone_global_pose(_id["head"])
		var neck_b: Basis = skel.get_bone_global_pose(_id["neck"]).basis if _id.has("neck") else Basis.IDENTITY
		# Đẩy mắt ra trước 9.5cm & cao 5.6cm để không bao giờ cắt cổ áo / khăn rằn khi cúi nhìn chân!
		return skel.to_global(head_xf.origin + neck_b * Vector3(0.0, 0.056, -0.095))
	var fwd := -global_basis.z
	return global_position + Vector3(0.0, 1.56 - _land_crouch * 0.75 + _hip_slope_y, 0.0) + fwd * 0.09


func dat_vi_tri_the_gioi(pos_w: Vector3, yaw_w: float) -> void:
	var gy := lay_do_cao_mat_dat(pos_w.x, pos_w.z)
	if is_inside_tree():
		global_position = Vector3(pos_w.x, gy, pos_w.z)
	else:
		position = Vector3(pos_w.x, gy, pos_w.z)
	_yaw_than = yaw_w
	_prev_yaw = yaw_w
	_prev_vel_xz = Vector3.ZERO
	_turn_roll = 0.0
	_accel_pitch = 0.0
	_slope_pitch = 0.0
	_air_blend = 0.0
	_coyote_t = 0.11
	_jump_buf_t = 0.0
	rotation = Vector3(0.0, _yaw_than, 0.0)
	van_toc = Vector3.ZERO
	toc_do_ngang = 0.0
	dang_tren_dat = true
	_reset_foot_pins()
	_cap_nhat_hoat_anh(0.0)


func _unhandled_input(e: InputEvent) -> void:
	if not dang_hoat_dong:
		return
	if san_dua != null and ((san_dua.get("chan_dieu_khien_ui") == true) or (san_dua.has_method("dang_cutscene") and bool(san_dua.call("dang_cutscene")))):
		_click_down = false
		return
	if camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo")):
		return
	if e is InputEventJoypadButton and e.pressed:
		match (e as InputEventJoypadButton).button_index:
			JOY_BUTTON_X:
				kich_hoat_danh_gay()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_B:
				kich_hoat_luot()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_RIGHT_STICK:
				chuyen_cui_thap()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_UP:
				kich_hoat_cu_chi(2)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_RIGHT:
				kich_hoat_cu_chi(1)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_DOWN:
				kich_hoat_cu_chi(5)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_LEFT:
				kich_hoat_cu_chi(4)
				get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		var kc := (e as InputEventKey).keycode
		match kc:
			KEY_Q:
				kich_hoat_danh_gay()
				get_viewport().set_input_as_handled()
			KEY_CTRL:
				chuyen_cui_thap()
				get_viewport().set_input_as_handled()
			KEY_X:
				kich_hoat_luot()
				get_viewport().set_input_as_handled()
			KEY_4:
				kich_hoat_cu_chi(1)
				get_viewport().set_input_as_handled()
			KEY_5:
				kich_hoat_cu_chi(2)
				get_viewport().set_input_as_handled()
			KEY_6:
				kich_hoat_cu_chi(3)
				get_viewport().set_input_as_handled()
			KEY_7:
				kich_hoat_cu_chi(4)
				get_viewport().set_input_as_handled()
			KEY_8:
				kich_hoat_cu_chi(5)
				get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_click_down = true
				_click_press_pos = mb.position
				# Nếu đang tắt trỏ chuột xoay tự do (không giữ Alt tạm hiện trỏ) thì bấm chuột trái đánh xà-lul ngay!
				var khoa_that := camera != null and (bool(camera.call("dang_khoa_chuot_that")) if camera.has_method("dang_khoa_chuot_that") else bool(camera.get("khoa_chuot")))
				if khoa_that:
					kich_hoat_danh_gay()
					_click_down = false
					get_viewport().set_input_as_handled()
			else:
				if _click_down and mb.position.distance_to(_click_press_pos) < 7.0:
					kich_hoat_danh_gay()
				_click_down = false


## Tính cao độ mặt đất liền mạch tại bất kỳ tọa độ thế giới (x, z) nào (tính đúng theo san_dua.global_position.y):
## lòng ruộng bùn <-> sườn bờ đê BoDatTrong <-> nền Terrain3D & bậc thềm Sân Chùa Khmer.
func lay_do_cao_mat_dat(wx: float, wz: float) -> float:
	var ht := 0.85
	if ban_do and ban_do.has_method("cao_dat"):
		ht = float(ban_do.call("cao_dat", wx, wz, 0.85))

	if san_dua == null or not san_dua.is_inside_tree():
		return ht

	var san_y := san_dua.global_position.y
	var p_loc: Vector3 = san_dua.to_local(Vector3(wx, san_y, wz))
	var au := absf(p_loc.x)
	var av := absf(p_loc.z)
	var sd_in := maxf(au - 71.8, av - 27.2)

	# 1) Trong lòng ruộng đua (khớp 100% độ cao bùn GPU!)
	if sd_in <= 0.0:
		if san_dua.has_method("lay_mat_bun"):
			var mb: Vector4 = san_dua.call("lay_mat_bun", Vector2(p_loc.x, p_loc.z))
			return san_y + mb.x + 0.02
		return san_y - 0.075

	# 2) Sườn dốc & đỉnh bờ bao đất BoDatTrong (chuyển mượt từ lòng ruộng -> 1.24 -> Terrain3D; làm dốc thoai thoải tại lối dắt bò Đông-Nam!)
	if sd_in < 6.4:
		var y_ruong := san_y
		if san_dua.has_method("lay_mat_bun"):
			var mb2: Vector4 = san_dua.call("lay_mat_bun", Vector2(clampf(p_loc.x, -71.8, 71.8), clampf(p_loc.z, -27.2, 27.2)))
			y_ruong = san_y + mb2.x + 0.02
		var y_dinh := maxf(san_y + 1.24, ht + 0.08)
		var y_embank: float
		if sd_in < 1.5:
			y_embank = lerpf(y_ruong, san_y + 0.28, smoothstep(0.0, 1.5, sd_in))
		elif sd_in < 2.7:
			y_embank = lerpf(san_y + 0.28, san_y + 0.86, smoothstep(1.5, 2.7, sd_in))
		elif sd_in < 4.0:
			y_embank = lerpf(san_y + 0.86, y_dinh, smoothstep(2.7, 4.0, sd_in))
		else:
			y_embank = lerpf(y_dinh, ht, smoothstep(4.0, 6.4, sd_in))
		var ramp_k := 0.0
		if p_loc.x >= 58.0 and p_loc.x <= 80.5 and p_loc.z >= 23.0 and p_loc.z <= 39.5:
			var ku := smoothstep(58.0, 64.0, p_loc.x) * (1.0 - smoothstep(75.5, 80.5, p_loc.x))
			var kv := smoothstep(23.0, 27.0, p_loc.z) * (1.0 - smoothstep(34.5, 39.5, p_loc.z))
			ramp_k = ku * kv
		if ramp_k > 0.001:
			var y_crest := lerpf(maxf(ht, san_y + 0.88), ht, smoothstep(4.6, 6.4, sd_in))
			var y_ramp := lerpf(y_ruong, y_crest, smoothstep(0.0, 5.2, sd_in))
			return lerpf(y_embank, y_ramp, ramp_k)
		return y_embank

	# 3) Sân bê tông Chùa Khmer Bắc (-86, -68) nâng mượt +0.16 m (không bị gờ bậc đứng!)
	var d_chua := Vector2(p_loc.x + 86.0, p_loc.z + 68.0).length()
	if d_chua < 17.6:
		return ht + 0.16 * smoothstep(17.6, 15.8, d_chua)

	return ht


## Pháp tuyến mặt đất thực tại (wx, wz) để nghiêng bàn chân & dốc thân theo sườn bờ đê BoDatTrong.
func lay_phap_tuyen_dat(wx: float, wz: float) -> Vector3:
	var e := 0.22
	var hx0 := lay_do_cao_mat_dat(wx - e, wz)
	var hx1 := lay_do_cao_mat_dat(wx + e, wz)
	var hz0 := lay_do_cao_mat_dat(wx, wz - e)
	var hz1 := lay_do_cao_mat_dat(wx, wz + e)
	return Vector3(hx0 - hx1, 2.0 * e, hz0 - hz1).normalized()


## Trả về tên khu vực lễ hội hiện tại để hiển thị trên HUD & La bàn.
func ten_khu_vuc() -> String:
	if san_dua == null or not san_dua.is_inside_tree():
		return "Đường Đua 8 Núi · Tỉnh Mèo"
	var p: Vector3 = san_dua.to_local(global_position)
	var u := p.x
	var v := p.z
	if absf(u) < 73.5 and absf(v) < 28.5:
		return "Lòng Ruộng Bùn Ngọc · 8 Núi"
	if Vector2(u + 86.0, v + 68.0).length() < 28.0:
		return "Khuôn Viên Chùa Miêu Tiên"
	if Vector2(u - 82.0, v - 46.0).length() < 18.0:
		return "Chuồng Bò 8 Núi · Tỉnh Mèo"
	if absf(u) < 22.0 and v < -30.0 and v > -43.0:
		return "Khán Đài Chính Lễ Hội"
	if u < -72.0 and u > -92.0 and absf(v) < 14.0:
		return "Cổng Chào Lễ Hội 8 Núi"
	if absf(u) < 84.0 and absf(v) < 42.0:
		return "Bờ Đê Khán Giả"
	if Vector2(u + 120.0, v + 44.0).length() < 34.0 or Vector2(u - 78.0, v + 60.0).length() < 34.0 or Vector2(u + 106.0, v - 56.0).length() < 34.0:
		return "Xóm Mèo Trắng"
	return "Thung Lũng Lúa Tiên · 8 Núi"


func _physics_process(dt: float) -> void:
	if not dang_hoat_dong:
		return
	var sdt := minf(dt, 0.05)
	_t += sdt
	_danh_cooldown = maxf(_danh_cooldown - sdt, 0.0)
	_luot_cd = maxf(_luot_cd - sdt, 0.0)
	_danh_recoil = maxf(_danh_recoil - sdt * 4.2, 0.0)
	if ui_luot:
		ui_luot = false
		kich_hoat_luot()
	if ui_cui:
		ui_cui = false
		chuyen_cui_thap()
	if _thuc_vua_phat_t > 0.0:
		_thuc_vua_phat_t -= sdt
		if _thuc_vua_phat_t <= 0.0:
			thuc_vua_phat = false

	if _click_down and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_click_down = false
	var ui_chan: bool = (san_dua != null and ((san_dua.get("chan_dieu_khien_ui") == true) or (san_dua.has_method("dang_cutscene") and bool(san_dua.call("dang_cutscene"))))) or (camera != null and camera.has_method("dang_o_chuong_bo") and bool(camera.call("dang_o_chuong_bo")))

	# 1) Đọc hướng di chuyển tương đối theo hướng nhìn Camera hiện tại (WASD / Mũi tên / Tay cầm; tạm khóa khi Sảnh/Modal mở!)
	var in_x := 0.0
	var in_z := 0.0
	if not ui_chan:
		in_x = (1.0 if (Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) else 0.0) \
				- (1.0 if (Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)) else 0.0)
		in_z = (1.0 if (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) else 0.0) \
				- (1.0 if (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) else 0.0)
		var jx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		var jy := -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
		if absf(jx) > 0.18:
			in_x = clampf(in_x + jx, -1.0, 1.0)
		if absf(jy) > 0.18:
			in_z = clampf(in_z + jy, -1.0, 1.0)
		if ui_stick.length_squared() > 0.01:
			in_x = clampf(in_x + ui_stick.x, -1.0, 1.0)
			in_z = clampf(in_z + ui_stick.y, -1.0, 1.0)
		if Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.55 and not _danh_dang_chay and _danh_cooldown <= 0.0:
			kich_hoat_danh_gay()
	var input_vec := Vector2(in_x, in_z)
	if input_vec.length_squared() > 1.0:
		input_vec = input_vec.normalized()

	var cam_fwd := Vector3(0.0, 0.0, -1.0)
	var cam_right := Vector3(1.0, 0.0, 0.0)
	if camera and camera.is_inside_tree():
		var cf := -camera.global_basis.z
		cf.y = 0.0
		if cf.length_squared() > 1e-4:
			cam_fwd = cf.normalized()
		cam_right = Vector3(-cam_fwd.z, 0.0, cam_fwd.x)

	var move_dir := cam_fwd * input_vec.y + cam_right * input_vec.x
	if ui_di_chuyen_w.length_squared() > 0.001:
		move_dir = Vector3(ui_di_chuyen_w.x, 0.0, ui_di_chuyen_w.y)
	var has_move := move_dir.length_squared() > 0.001

	# Kiểm tra xem đang lội trong bùn lòng sân đua không
	dang_loi_bun = false
	do_sau_nuoc = 0.0
	if san_dua and san_dua.is_inside_tree():
		var pl: Vector3 = san_dua.to_local(global_position)
		if absf(pl.x) < 73.2 and absf(pl.z) < 28.4:
			dang_loi_bun = true
			if san_dua.has_method("lay_mat_bun"):
				var mb: Vector4 = san_dua.call("lay_mat_bun", Vector2(pl.x, pl.z))
				do_sau_nuoc = maxf(mb.y, 0.0)

	# Thể lực chạy bộ có hysteresis (cạn <= 2% phải hồi >= 22% mới bật chạy lại -> 0% rung giật!)
	if _can_hoi_the_luc and the_luc >= 0.22:
		_can_hoi_the_luc = false
	var giu_chay := (not ui_chan) and (Input.is_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_STICK) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.35 or ui_chay) and has_move
	if giu_chay and dang_cui:
		dang_cui = false
	dang_chay_nhanh = giu_chay and (not _can_hoi_the_luc) and the_luc > 0.02 and (not dang_cui)
	if dang_chay_nhanh and cu_chi_hien_tai != 0:
		cu_chi_hien_tai = 0
	if dang_chay_nhanh:
		the_luc = maxf(the_luc - sdt * (0.20 if not dang_loi_bun else 0.30), 0.0)
		if the_luc <= 0.02:
			_can_hoi_the_luc = true
			dang_chay_nhanh = false
	elif not dang_luot:
		the_luc = minf(the_luc + sdt * (0.26 if not has_move else 0.14), 1.0)

	var mud_slow := lerpf(0.68, 0.54, clampf(do_sau_nuoc / 0.18, 0.0, 1.0)) if dang_loi_bun else 1.0
	# Biến điệu tốc độ theo độ dốc địa hình (leo dốc bờ đê nặng chân, xuống dốc thoai thoải nhanh hơn)
	var ground_nrm := lay_phap_tuyen_dat(global_position.x, global_position.z) if is_inside_tree() else Vector3.UP
	var move_n := move_dir.normalized() if has_move else Vector3.ZERO
	var slope_along := -ground_nrm.dot(move_n) if has_move else 0.0
	var slope_spd_k := clampf(1.0 - slope_along * 0.42, 0.72, 1.14)
	var base_walk := 2.35 if dang_dat_bo else TOC_DO_DI
	if dang_cui:
		base_walk = 1.45 if dang_dat_bo else TOC_DO_CUI
	elif cu_chi_hien_tai == 4 or cu_chi_hien_tai == 5:
		base_walk *= 0.45
	var base_run := 3.50 if dang_dat_bo else TOC_DO_CHAY
	var max_spd := (base_run if dang_chay_nhanh else base_walk) * mud_slow * slope_spd_k
	var tgt_vel := move_n * max_spd if has_move else Vector3.ZERO
	var accel := (11.5 if not dang_loi_bun else 8.2) if dang_tren_dat else 4.2
	if dang_luot:
		_luot_t += sdt
		if _luot_t >= _LUOT_THOI_LUONG:
			dang_luot = false
			_luot_t = 0.0
		else:
			var lu := clampf(_luot_t / _LUOT_THOI_LUONG, 0.0, 1.0)
			if has_move:
				_luot_dir = _luot_dir.lerp(move_n, 1.0 - exp(-sdt * 3.5)).normalized()
			var dash_spd := lerpf(4.6, TOC_DO_LUOT, sin(lu * PI)) * mud_slow * slope_spd_k
			tgt_vel = _luot_dir * dash_spd
			accel = 22.0
	if not has_move and not dang_luot and dang_tren_dat:
		accel = 13.5 if not dang_loi_bun else 11.0
	van_toc.x = lerpf(van_toc.x, tgt_vel.x, 1.0 - exp(-sdt * accel))
	van_toc.z = lerpf(van_toc.z, tgt_vel.z, 1.0 - exp(-sdt * accel))
	# Phản lực kéo níu từ dây mũi đôi bò 1 tấn truyền ngược về tay người dắt (cảm nhận rõ độ nặng khi leo dốc/vào bùn!)
	if dang_dat_bo and is_instance_valid(chuong_dat) and chuong_dat.has_method("lay_luc_keo_len_nguoi"):
		var tug: Vector3 = chuong_dat.call("lay_luc_keo_len_nguoi")
		van_toc.x += tug.x * sdt * 0.55
		van_toc.z += tug.z * sdt * 0.55
	toc_do_ngang = Vector2(van_toc.x, van_toc.z).length()

	# 2) Nhảy mượt với Coyote Time (0.11s), Jump Buffer (0.12s) (khóa nhảy khi đang cầm dây mũi dắt đôi bò!)
	var key_space := (not ui_chan) and (not dang_dat_bo) and (Input.is_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_A))
	var jump_down := key_space or ((not ui_chan) and (not dang_dat_bo) and ui_nhay)
	var jump_pressed := (jump_down and not _prev_jump_down) or ((not ui_chan) and (not dang_dat_bo) and ui_nhay)
	_prev_jump_down = key_space
	ui_nhay = false
	if dang_tren_dat:
		_coyote_t = 0.11
	else:
		_coyote_t = maxf(_coyote_t - sdt, 0.0)
	if jump_pressed:
		_jump_buf_t = 0.12
	else:
		_jump_buf_t = maxf(_jump_buf_t - sdt, 0.0)

	if _jump_buf_t > 0.0 and _coyote_t > 0.0:
		dang_cui = false
		dang_luot = false
		cu_chi_hien_tai = 0
		van_toc.y = LUC_NHAY * (0.82 if dang_loi_bun else 1.0)
		dang_tren_dat = false
		_coyote_t = 0.0
		_jump_buf_t = 0.0
		_foot_pinned[0] = false
		_foot_pinned[1] = false
	var grav_scale := 1.0
	if van_toc.y > 0.0 and not jump_down:
		grav_scale = 1.65
	elif van_toc.y < 0.0:
		grav_scale = 1.12
	van_toc.y -= TRONG_LUC * grav_scale * sdt

	# 3) Tích phân vị trí + giới hạn bản đồ + va chạm bò, giàn bừa, chùa Khmer, khán đài & cổng chào!
	var next_p := global_position + van_toc * sdt
	var r2 := Vector2(next_p.x, next_p.z).length()
	if r2 > BAN_KINH_MAP:
		var k := BAN_KINH_MAP / r2
		next_p.x *= k
		next_p.z *= k
	# Ràng buộc chiều dài tối đa dây mũi khi đang dắt bò (không cho người chạy giãn dây cao su xa hơn 3.15 m!)
	if dang_dat_bo and is_instance_valid(chuong_dat) and chuong_dat.has_method("lay_diem_mui_trung_tam_world"):
		var nose_w: Vector3 = chuong_dat.call("lay_diem_mui_trung_tam_world")
		var d_xz := Vector2(next_p.x - nose_w.x, next_p.z - nose_w.z)
		var d_len := d_xz.length()
		var max_leash := 3.15
		if d_len > max_leash:
			var rn := d_xz / d_len
			next_p.x = nose_w.x + rn.x * max_leash
			next_p.z = nose_w.z + rn.y * max_leash
			var v_out := van_toc.x * rn.x + van_toc.z * rn.y
			if v_out > 0.0:
				van_toc.x -= rn.x * v_out * 0.85
				van_toc.z -= rn.y * v_out * 0.85
	var pre_col := next_p
	next_p = _giai_va_cham_the_gioi(next_p)
	var col_push := Vector2(next_p.x - pre_col.x, next_p.z - pre_col.z)
	if col_push.length_squared() > 1e-8:
		var cn := col_push.normalized()
		var vn := van_toc.x * cn.x + van_toc.z * cn.y
		if vn < 0.0:
			van_toc.x -= cn.x * vn
			van_toc.z -= cn.y * vn
			toc_do_ngang = Vector2(van_toc.x, van_toc.z).length()

	var gy := lay_do_cao_mat_dat(next_p.x, next_p.z)
	var was_grounded := dang_tren_dat
	_just_landed = false
	_land_impact_v = 0.0
	# Floating Capsule + Bám dốc mượt (step-down 18cm chống bật hụt không khí trên bờ đê, hấp thụ bậc/rãnh bùn bằng lò xo đệm _float_y!)
	if next_p.y <= gy + (0.18 if was_grounded else 0.025) and van_toc.y <= 0.0:
		var step_dy := gy - next_p.y
		if not was_grounded:
			_just_landed = true
			_land_impact_v = absf(van_toc.y)
			_land_crouch_v += clampf(_land_impact_v * 0.36, 0.70, 2.35)
			_land_shock_v += clampf(_land_impact_v * 0.44, 0.75, 3.10)
			_float_vy -= clampf(_land_impact_v * 0.18, 0.12, 0.75)
		elif absf(step_dy) > 0.004:
			# Bù ngược bước nhảy địa hình vào lò xo treo Floating Capsule -> thân người lướt êm qua rãnh bùn/bờ cỏ trong khi bàn chân IK ghim chặt mặt đất!
			_float_y = clampf(_float_y - step_dy * 0.65, -0.14, 0.14)
		next_p.y = gy
		van_toc.y = 0.0
		dang_tren_dat = true
	else:
		if next_p.y < gy:
			if not was_grounded:
				_just_landed = true
				_land_impact_v = absf(van_toc.y)
				_land_crouch_v += clampf(_land_impact_v * 0.36, 0.70, 2.35)
				_land_shock_v += clampf(_land_impact_v * 0.44, 0.75, 3.10)
				_float_vy -= clampf(_land_impact_v * 0.18, 0.12, 0.75)
			next_p.y = gy
			van_toc.y = 0.0
			dang_tren_dat = true
		else:
			dang_tren_dat = false
	if sdt > 0.0:
		var sp_fl := _spring_imp(_float_y, _float_vy, 0.0, 20.0, 0.72, sdt)
		_float_y = clampf(sp_fl.x, -0.14, 0.12); _float_vy = sp_fl.y
	global_position = next_p

	if sdt != _ek_dt:
		_ek_dt = sdt
		_ek_85 = 1.0 - exp(-sdt * 8.5)
		_ek_95 = 1.0 - exp(-sdt * 9.5)
		_ek_100 = 1.0 - exp(-sdt * 10.0)
		_ek_110 = 1.0 - exp(-sdt * 11.0)
		_ek_115 = 1.0 - exp(-sdt * 11.5)
		_ek_120 = 1.0 - exp(-sdt * 12.0)
		_ek_140 = 1.0 - exp(-sdt * 14.0)
		_ek_180 = 1.0 - exp(-sdt * 18.0)

	# 4) Xoay thân nhân vật mượt theo hướng di chuyển (hoặc bám chặt hướng mắt khi ở Góc nhìn thứ nhất!)
	_prev_yaw = _yaw_than
	if an_dau_fp and camera and camera.is_inside_tree():
		var cf_fp := -camera.global_basis.z
		cf_fp.y = 0.0
		if cf_fp.length_squared() > 1e-4:
			var eye_yaw := atan2(-cf_fp.x, -cf_fp.z)
			_yaw_than = lerp_angle(_yaw_than, eye_yaw, 1.0 - exp(-sdt * 24.0))
	elif _danh_dang_chay and _danh_t < 0.18 and toc_do_ngang < 1.3:
		# Khi vung gậy (đứng yên hoặc bước chậm), xoay về hướng con bò gần nhất trong tầm đánh — nếu không có bò thì hướng theo tầm nhìn camera!
		var near_ox := _tim_bo_gan_nhat(3.4)
		if near_ox != null:
			var to_ox := near_ox.global_position - global_position
			to_ox.y = 0.0
			if to_ox.length_squared() > 0.04:
				_yaw_than = lerp_angle(_yaw_than, atan2(-to_ox.x, -to_ox.z), 1.0 - exp(-sdt * 16.0))
		elif not has_move and cam_fwd.length_squared() > 1e-4:
			_yaw_than = lerp_angle(_yaw_than, atan2(-cam_fwd.x, -cam_fwd.z), _ek_140)
	elif dang_luot:
		_yaw_than = lerp_angle(_yaw_than, atan2(-_luot_dir.x, -_luot_dir.z), _ek_180)
	elif cu_chi_hien_tai == 5 and _cu_chi_co_bo and is_instance_valid(_cu_chi_ox) and not has_move:
		var to_pat := _cu_chi_ox.global_position - global_position
		to_pat.y = 0.0
		if to_pat.length_squared() > 0.04:
			_yaw_than = lerp_angle(_yaw_than, atan2(-to_pat.x, -to_pat.z), _ek_100)
	elif has_move:
		var tgt_yaw := atan2(-move_dir.x, -move_dir.z)
		_yaw_than = lerp_angle(_yaw_than, tgt_yaw, _ek_115)
	rotation = Vector3(0.0, _yaw_than, 0.0)

	# Độ nghiêng cua + gia tốc đa hướng kiểu ALS + lò xo xoắn bậc 2 (Stylised Controller) + 180° Pivot Plant!
	_ground_nrm_w = ground_nrm
	var yaw_rate := wrapf(_yaw_than - _prev_yaw, -PI, PI) / maxf(sdt, 0.001)
	_turn_yaw_rate = lerpf(_turn_yaw_rate, clampf(yaw_rate, -5.5, 5.5), _ek_100)

	var fwd_v := Vector3(-sin(_yaw_than), 0.0, -cos(_yaw_than))
	var rt_v := Vector3(cos(_yaw_than), 0.0, -sin(_yaw_than))
	var cur_vxz := Vector3(van_toc.x, 0.0, van_toc.z)
	var acc_v := (cur_vxz - _prev_vel_xz) / maxf(sdt, 0.001)
	var fwd_acc := acc_v.dot(fwd_v)
	var lat_acc := acc_v.dot(rt_v)
	_prev_vel_xz = cur_vxz

	var tgt_turn_roll := clampf(yaw_rate * toc_do_ngang * 0.022 - lat_acc * 0.012, -0.26, 0.26) if dang_tren_dat else 0.0
	var sp_tr := _spring_imp(_turn_roll, _turn_roll_v, tgt_turn_roll, 12.5, 0.68, sdt)
	_turn_roll = clampf(sp_tr.x, -0.28, 0.28); _turn_roll_v = sp_tr.y

	var tgt_acc_pitch := clampf(fwd_acc * 0.018, -0.16, 0.18) if dang_tren_dat else clampf(-van_toc.y * 0.022, -0.14, 0.14)
	var sp_ap := _spring_imp(_accel_pitch, _accel_pitch_v, tgt_acc_pitch, 13.0, 0.66, sdt)
	_accel_pitch = clampf(sp_ap.x, -0.18, 0.20); _accel_pitch_v = sp_ap.y

	# Phát hiện đảo hướng gấp 180° (ALS Pivot Plant): nhạy cả trên cỏ lẫn khi lội bùn sâu (>1.35 m/s), hạ thấp trọng tâm nhẹ + nén đà đổi chiều!
	var pivot_tgt := 0.0
	if has_move and dang_tren_dat and toc_do_ngang > 1.35:
		var vel_dir := cur_vxz / toc_do_ngang
		pivot_tgt = clampf((-move_n.dot(vel_dir) - 0.30) / 0.70, 0.0, 1.0) * clampf((toc_do_ngang - 1.25) / 2.2, 0.0, 1.0)
	_pivot_plant = lerpf(_pivot_plant, pivot_tgt, _ek_140)

	var tgt_twist := clampf(-_turn_yaw_rate * 0.068 * clampf(toc_do_ngang / 2.5, 0.25, 1.0), -0.24, 0.24) if dang_tren_dat else 0.0
	var sp_tw := _spring_imp(_torso_twist, _torso_twist_v, tgt_twist, 14.5, 0.56, sdt)
	_torso_twist = clampf(sp_tw.x, -0.28, 0.28); _torso_twist_v = sp_tw.y

	var tgt_brake := clampf((-fwd_acc - 1.4) / 7.5, 0.0, 1.0) * clampf(toc_do_ngang / 1.8, 0.0, 1.0) if dang_tren_dat else 0.0
	_brake_blend = lerpf(_brake_blend, maxf(tgt_brake, _pivot_plant * 0.65), _ek_110)

	var inv_b := global_basis.transposed()
	var n_loc := (inv_b * ground_nrm).normalized()
	var tgt_slope_p := clampf(atan2(n_loc.z, n_loc.y), -0.38, 0.38) if dang_tren_dat else 0.0
	_slope_pitch = lerpf(_slope_pitch, tgt_slope_p, _ek_100)

	# 5) Đồng bộ bùn bám chân & VFX té nước khi lội ruộng (tăng nhanh hơn khi chạy/lội sâu, khô dần khi đi bờ cỏ!)
	if dang_loi_bun:
		var depth_k := clampf((do_sau_nuoc + 0.03) / 0.12, 0.25, 1.25)
		if toc_do_ngang > 0.25:
			var run_mul := 1.85 if dang_chay_nhanh else 1.0
			do_bun = minf(do_bun + sdt * 0.072 * run_mul * depth_k, 0.96)
		elif do_sau_nuoc > 0.01:
			# Đứng ngâm chân trong vũng bùn nước vẫn thấm ẩm cổ chân ngay lập tức
			do_bun = maxf(do_bun, minf(do_bun + sdt * 0.16, 0.42))
	elif toc_do_ngang > 0.35:
		do_bun = maxf(do_bun - sdt * 0.018, 0.10)
	_mud_sync_t += sdt
	if _mud_sync_t >= 0.22 and mesh_mi:
		_mud_sync_t = 0.0
		mesh_mi.set_instance_shader_parameter("do_bun", do_bun)
		var fatigue := 1.0 - the_luc
		mesh_mi.set_instance_shader_parameter("sac_mat_do", clampf(0.24 + fatigue * 0.45 + (0.16 if _danh_dang_chay else 0.0), 0.22, 0.85))
		mesh_mi.set_instance_shader_parameter("bieu_cam_cang", clampf(0.18 + fatigue * 0.40 + (0.28 if dang_chay_nhanh else 0.0), 0.15, 0.90))
	if _vfx_buoc_nuoc:
		_vfx_buoc_nuoc.emitting = false
	if _vfx_buoc_bun:
		_vfx_buoc_bun.emitting = false

	# 6) Cập nhật chu kỳ đánh xà-lul + cử chỉ chân thật + hoạt ảnh 36 xương + kiểm tra va chạm mũi gậy vào mông/thân bò!
	if _danh_dang_chay:
		_danh_t += sdt
		if _danh_t >= _DANH_THOI_LUONG:
			_danh_dang_chay = false
			_danh_t = 0.0
			_danh_cooldown = 0.26
			_danh_has_prev_tip = false
	if cu_chi_hien_tai > 0:
		_cu_chi_t += sdt
		if _cu_chi_t >= _cu_chi_dur or not dang_tren_dat:
			cu_chi_hien_tai = 0
			_cu_chi_t = 0.0

	_cap_nhat_hoat_anh(sdt)

	if _danh_dang_chay:
		_kiem_tra_va_cham_xa_lul_di_bo()


func _tim_bo_gan_nhat(max_dist: float) -> Node3D:
	if san_dua == null:
		return null
	var best: Node3D = null
	var best_d2 := max_dist * max_dist
	for doi in _lay_ds_doi_bo():
		var ds_bo: Array = doi.get("bo")
		for b in ds_bo:
			if is_instance_valid(b) and (b as Node3D).is_inside_tree():
				var d2 := global_position.distance_squared_to((b as Node3D).global_position)
				if d2 < best_d2:
					best_d2 = d2
					best = b as Node3D
	return best


func _lay_ds_doi_bo() -> Array:
	var out: Array = []
	if san_dua == null:
		return out
	if san_dua.has_method("tat_ca_doi_bo"):
		return san_dua.call("tat_ca_doi_bo")
	var d1 = san_dua.get("doi_truoc")
	var d2 = san_dua.get("doi_sau")
	if is_instance_valid(d1):
		out.append(d1)
	if is_instance_valid(d2):
		out.append(d2)
	return out


func _kiem_tra_va_cham_xa_lul_di_bo() -> void:
	var u := _danh_t / _DANH_THOI_LUONG
	var seg := lay_doan_gay_world()
	var p_butt: Vector3 = seg[0]
	var p_tip: Vector3 = seg[1]
	if _danh_da_trung or u < 0.20 or u > 0.68:
		_danh_prev_tip_w = p_tip
		_danh_has_prev_tip = true
		return

	# Phát âm vung gậy gió gọn gàng ở đỉnh pha đâm để mỗi cú vung đều có cảm giác lực thật!
	if not _danh_da_phat_gio and u >= 0.28:
		_danh_da_phat_gio = true
		thuc_vua_phat = true
		_thuc_vua_phat_t = 0.10

	# Nếu đầu gậy quét sát mặt ruộng bùn/nước -> bắn vọt tia bùn nước tại mũi gậy!
	if dang_loi_bun and not _danh_da_te_nuoc and is_inside_tree():
		var gy_tip := lay_do_cao_mat_dat(p_tip.x, p_tip.z)
		if p_tip.y <= gy_tip + 0.18:
			_danh_da_te_nuoc = true
			_phat_tia_bun_chan(Vector3(p_tip.x, gy_tip, p_tip.z), 0.95, false)

	var seg_a := p_butt.lerp(p_tip, 0.35)
	var sweep_a := _danh_prev_tip_w if _danh_has_prev_tip else seg_a
	var hit_dir := (p_tip - sweep_a)
	hit_dir = hit_dir.normalized() if hit_dir.length_squared() > 1e-5 else -global_basis.z

	for doi in _lay_ds_doi_bo():
		var ds_bo: Array = doi.get("bo")
		for bi in ds_bo.size():
			var b: Node3D = ds_bo[bi]
			if not is_instance_valid(b) or not b.has_method("kiem_tra_cham_gay"):
				continue
			# Quét cả thân gậy hiện tại lẫn đoạn quét đầu gậy giữa 2 khung (bán kính 7.5cm nhạy chắc, 0 xuyên vật thể!)
			var res: Dictionary = b.call("kiem_tra_cham_gay", seg_a, p_tip, 0.075, true)
			if not bool(res.get("hit", false)) and _danh_has_prev_tip:
				res = b.call("kiem_tra_cham_gay", _danh_prev_tip_w, p_tip, 0.075, true)
			if bool(res.get("hit", false)):
				_danh_da_trung = true
				_danh_recoil = 1.0
				_xalul_vib_v += 4.0
				_land_shock_v += 0.95
				thuc_vua_phat = true
				_thuc_vua_phat_t = 0.14
				var hp: Vector3 = res["point"]
				if b.has_method("nhan_cu_danh"):
					b.call("nhan_cu_danh", hp, hit_dir, 1.05)
				if doi.has_method("nhan_tac_dong_ngoai"):
					doi.call("nhan_tac_dong_ngoai", bi, 1.0)
				if _vfx_cham_gay:
					var flags := GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY
					var nrm: Vector3 = res.get("normal", Vector3.UP)
					for _k in 10:
						var vel := nrm * randf_range(1.2, 3.0) + Vector3(randf_range(-1.2, 1.2), randf_range(0.6, 2.2), randf_range(-1.2, 1.2))
						_vfx_cham_gay.emit_particle(Transform3D(Basis(), hp), vel, Color.WHITE, Color.WHITE, flags)
				break
		if _danh_da_trung:
			break

	_danh_prev_tip_w = p_tip
	_danh_has_prev_tip = true


## Giải va chạm vật lý (đẩy trượt mượt trên mặt phẳng XZ) với đôi bò, giàn bừa, chùa Khmer, khán đài & cổng chào!
func _giai_va_cham_the_gioi(p_w: Vector3) -> Vector3:
	var out := p_w
	var r_nv := BAN_KINH_NGUOI

	# 1) Va chạm với cả 2 đôi bò (OBB thống nhất cả cặp bò dưới ách gỗ -> không bao giờ kẹt giữa 2 con!) & 2 giàn bừa
	for doi in _lay_ds_doi_bo():
		var cbo = doi.get("cum_bo")
		if is_instance_valid(cbo) and (cbo as Node3D).is_inside_tree():
			var bo_n := cbo as Node3D
			var loc := bo_n.to_local(Vector3(out.x, bo_n.global_position.y, out.z))
			# Cặp bò dưới ách: rộng ±0.54 + 0.35 = 0.89m mỗi bên, dài z ∈ [-1.18 .. +0.98]
			var pushed := _day_khoi_obb_xz(loc, Vector2(0.0, -0.10), Vector2(0.89 + r_nv, 1.08 + r_nv))
			if pushed != Vector2(loc.x, loc.z):
				var nw := bo_n.to_global(Vector3(pushed.x, loc.y, pushed.y))
				out.x = nw.x
				out.z = nw.z
		var cbua = doi.get("cum_bua")
		if is_instance_valid(cbua) and (cbua as Node3D).is_inside_tree():
			var bua_n := cbua as Node3D
			var loc_b := bua_n.to_local(Vector3(out.x, bua_n.global_position.y, out.z))
			var pushed_b := _day_khoi_obb_xz(loc_b, Vector2(0.0, 0.0), Vector2(0.68 + r_nv, 0.28 + r_nv))
			if pushed_b != Vector2(loc_b.x, loc_b.z):
				var nw_b := bua_n.to_global(Vector3(pushed_b.x, loc_b.y, pushed_b.y))
				out.x = nw_b.x
				out.z = nw_b.z

	# 2) Va chạm công trình chính trong hệ cục bộ SanDua (Chùa Khmer, Khán Đài Chính, 2 trụ Cổng Chào)
	if san_dua != null and san_dua.is_inside_tree():
		var pl: Vector3 = san_dua.to_local(out)
		var p2 := Vector2(pl.x, pl.z)
		var orig_p2 := p2
		# Chánh điện Chùa Khmer Bắc (-86, -68)
		p2 = _day_khoi_aabb_2d(p2, Vector2(-86.0, -68.0), Vector2(7.2 + r_nv, 10.2 + r_nv))
		# Khán Đài Chính Bắc (0, -36.5) — mặt trước thoáng cho khán giả, thân khán đài ở z = -34..-41
		p2 = _day_khoi_aabb_2d(p2, Vector2(0.0, -37.2), Vector2(16.5 + r_nv, 3.6 + r_nv))
		# 2 trụ Cổng Chào Lễ Hội phía Tây (-77, ±7.6)
		p2 = _day_khoi_aabb_2d(p2, Vector2(-77.0, -7.6), Vector2(1.1 + r_nv, 1.1 + r_nv))
		p2 = _day_khoi_aabb_2d(p2, Vector2(-77.0, 7.6), Vector2(1.1 + r_nv, 1.1 + r_nv))
		if p2 != orig_p2:
			pl.x = p2.x
			pl.z = p2.y
			var out_w: Vector3 = san_dua.to_global(pl)
			out.x = out_w.x
			out.z = out_w.z

	# 3) Va chạm khung Chuồng Bò 3 gian + thân đôi bò & cái bừa đang dắt/đậu (chừa thoáng vùng mũi để cầm dây!)
	if ban_do != null and is_instance_valid(ban_do.get("chuong_bo")):
		var cb_n: Node3D = ban_do.get("chuong_bo")
		if cb_n.is_inside_tree():
			var loc_c := cb_n.to_local(Vector3(out.x, cb_n.global_position.y, out.z))
			var pushed_c := _day_khoi_obb_xz(loc_c, Vector2(0.0, 0.2), Vector2(5.4 + r_nv, 3.2 + r_nv))
			if pushed_c != Vector2(loc_c.x, loc_c.z):
				var nw_c := cb_n.to_global(Vector3(pushed_c.x, loc_c.y, pushed_c.y))
				out.x = nw_c.x
				out.z = nw_c.z
			if cb_n.has_method("lay_bo_dat"):
				var bo_ds: Array = cb_n.call("lay_bo_dat")
				for b_it in bo_ds:
					var b_n := b_it as Node3D
					if is_instance_valid(b_n) and b_n.is_inside_tree() and b_n.visible:
						var loc_b2 := b_n.to_local(Vector3(out.x, b_n.global_position.y, out.z))
						var pushed_b2 := _day_khoi_obb_xz(loc_b2, Vector2(0.0, 0.14), Vector2(0.38 + r_nv, 0.82 + r_nv))
						if pushed_b2 != Vector2(loc_b2.x, loc_b2.z):
							var nw_b2 := b_n.to_global(Vector3(pushed_b2.x, loc_b2.y, pushed_b2.y))
							out.x = nw_b2.x
							out.z = nw_b2.z
			if cb_n.has_method("lay_bua_dat"):
				var bua_d: Node3D = cb_n.call("lay_bua_dat")
				if is_instance_valid(bua_d) and bua_d.is_inside_tree() and bua_d.visible:
					var loc_bd := bua_d.to_local(Vector3(out.x, bua_d.global_position.y, out.z))
					var pushed_bd := _day_khoi_obb_xz(loc_bd, Vector2(0.0, 0.0), Vector2(0.68 + r_nv, 0.28 + r_nv))
					if pushed_bd != Vector2(loc_bd.x, loc_bd.z):
						var nw_bd := bua_d.to_global(Vector3(pushed_bd.x, loc_bd.y, pushed_bd.y))
						out.x = nw_bd.x
						out.z = nw_bd.z
	return out


static func _day_khoi_aabb_2d(p: Vector2, c: Vector2, half: Vector2) -> Vector2:
	var d := p - c
	if absf(d.x) < half.x and absf(d.y) < half.y:
		var ox := half.x - absf(d.x)
		var oz := half.y - absf(d.y)
		if ox < oz:
			return Vector2(c.x + (half.x if d.x >= 0.0 else -half.x), p.y)
		return Vector2(p.x, c.y + (half.y if d.y >= 0.0 else -half.y))
	return p


static func _day_khoi_obb_xz(loc: Vector3, c: Vector2, half: Vector2) -> Vector2:
	return _day_khoi_aabb_2d(Vector2(loc.x, loc.z), c, half)


func _rot(ten: String, eul: Vector3) -> void:
	if _id.has(ten):
		skel.set_bone_pose_rotation(_id[ten], Quaternion.from_euler(eul))


## Lò xo giải tích chính xác dao động tắt dần (bất biến tuyệt đối 30/60/120 FPS, ổn định vô điều kiện).
static func _spring_imp(val: float, vel: float, tgt: float, omega: float, zeta: float, dt: float) -> Vector2:
	if dt <= 0.0:
		return Vector2(tgt, 0.0)
	var sdt := minf(dt, 0.05)
	if omega <= 1e-4:
		return Vector2(val + vel * sdt, vel)
	var x0 := val - tgt
	if zeta < 0.999:
		var zw := zeta * omega
		var wd := omega * sqrt(maxf(1.0 - zeta * zeta, 1e-6))
		var e := exp(-zw * sdt)
		var cs := cos(wd * sdt)
		var sn := sin(wd * sdt)
		var inv_wd := 1.0 / wd
		return Vector2(
			tgt + e * (x0 * cs + (vel + zw * x0) * inv_wd * sn),
			e * (vel * cs - (omega * omega * x0 + zw * vel) * inv_wd * sn)
		)
	var e2 := exp(-omega * sdt)
	var a := vel + omega * x0
	return Vector2(tgt + e2 * (x0 + a * sdt), e2 * (vel - omega * a * sdt))


## Bắn tia nước vương miện & cục bùn 3D đồng bộ độ sâu nước thực (gò bùn đặc văng bùn, vũng ngập nước té nước!)
func _phat_tia_bun_chan(pos_w: Vector3, cuong_do: float, is_liftoff := false) -> void:
	if not is_inside_tree():
		return
	var water_f := clampf((do_sau_nuoc + 0.012) / 0.075, 0.0, 1.0)
	var clay_f := clampf(1.0 - water_f * 0.55, 0.25, 1.0)
	var flags := GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY
	var flags_col := flags | GPUParticles3D.EMIT_FLAG_COLOR
	var spd_k := lerpf(0.85, 1.75, cuong_do)
	var back_v := global_basis.z * ((1.05 if is_liftoff else 0.55) * cuong_do)
	var rt_v := global_basis.x
	if _vfx_buoc_nuoc != null and water_f > 0.08:
		var n_hat := clampi(int(round(lerpf(3.0, 9.0, cuong_do * water_f))), 2, 10)
		var col_n := Color.WHITE.lerp(Color(0.58, 0.48, 0.36), clampf(clay_f * 0.55 - water_f * 0.20, 0.0, 0.55))
		for k in n_hat:
			var ang := (float(k) + randf_range(-0.3, 0.3)) / float(n_hat) * TAU
			var rad := (rt_v * cos(ang) + global_basis.z * sin(ang)).normalized()
			var vel := rad * randf_range(0.75, 1.55) * spd_k + Vector3.UP * randf_range(1.25, 2.45) * (0.6 + 0.45 * water_f) * spd_k + back_v
			_vfx_buoc_nuoc.emit_particle(Transform3D(Basis(), pos_w + rad * 0.05 + Vector3(0.0, 0.03, 0.0)), vel, col_n, Color.WHITE, flags_col)
	if _vfx_buoc_bun != null:
		var n_bun := clampi(int(round(lerpf(2.0, 5.0, cuong_do) * clay_f)), 1, 5)
		for kb in n_bun:
			var ang_b := (float(kb) + randf_range(-0.35, 0.35)) / maxf(float(n_bun), 1.0) * TAU
			var rad_b := (rt_v * cos(ang_b) + global_basis.z * sin(ang_b)).normalized()
			var vel_b := (rad_b * randf_range(0.45, 1.15) + back_v * 1.15) * spd_k + Vector3.UP * randf_range(1.15, 2.35) * spd_k
			_vfx_buoc_bun.emit_particle(Transform3D(Basis(), pos_w + rad_b * 0.04 + Vector3(0.0, 0.03, 0.0)), vel_b, Color.WHITE, Color.WHITE, flags)


## Chu kỳ 1 bàn chân sinh cơ học V3:
## - Đi bộ (run_f=0): tiếp gót (Heel Strike +13°) -> phẳng chân -> nhấc gót đẩy mũi (-21°).
## - Chạy nước rút (run_f=1): tiếp nửa bàn/mũi chân đàn hồi (-3.5°) -> đẩy mũi bùng nổ (-31°) ->
##   vung 2 pha (đá gót thu chân cao sát hông -> nâng gối trước cao -> quét chân ngược paw-back đón đất!).
## - Lội bùn (mud_f=1): rút chân dứt khoát & nâng cao thẳng đứng thoát lực hút bùn sìn.
## Trả về Vector4(u_z [+1 trước .. -1 sau], lift [0..1], foot_pitch_rad, is_stance [1/0]).
static func _chu_ky_chan(p: float, duty: float, run_f: float, mud_f: float) -> Vector4:
	p = fposmod(p, 1.0)
	if p < duty:
		var u := p / maxf(duty, 0.05)
		var u_z := 1.0 - 2.0 * u
		var fp := 0.0
		var hs_pitch := lerpf(0.34, -0.05, run_f) * (1.0 - 0.35 * mud_f * (1.0 - run_f))
		var flat_end := lerpf(0.60, 0.42, run_f)
		var push_pitch := -lerpf(0.68, 0.86, run_f)
		if u < 0.18:
			var ku := u / 0.18
			fp = lerpf(hs_pitch, 0.0, ku * ku * (3.0 - 2.0 * ku))
		elif u < flat_end:
			# Giữa pha trụ (Mid-Stance): bàn chân đặt phẳng tuyệt đối 0° trên mặt đất!
			fp = 0.0
		else:
			# Nhấc gót cao -> cuộn mũi chân đàn hồi (Heel-Off -> Toe-Off 39°..49°!)
			var tu := (u - flat_end) / maxf(1.0 - flat_end, 0.05)
			fp = push_pitch * (tu * tu * (3.0 - 2.0 * tu))
		return Vector4(u_z, 0.0, fp, 1.0)

	var s := (p - duty) / maxf(1.0 - duty, 0.05)
	# Chạy nước rút: giữ đùi sau duỗi quá hông (+16..20°) trước khi thu gót; lội bùn: đưa gối ra trước sớm tránh chạm ống quần trụ!
	var s_exp := lerpf(lerpf(1.0, 0.90, mud_f), 1.48, run_f)
	var s_shape := pow(s, s_exp)
	var s_ease := s_shape * s_shape * (3.0 - 2.0 * s_shape)
	# Quét chân ngược chủ động (active paw-back) mượt ở nửa cuối pha vung khi chạy nước rút: vượt tới nâng gối rồi hạ êm đúng điểm tiếp đất!
	var pb_u := clampf((s - 0.50) / 0.50, 0.0, 1.0)
	var paw_over := sin(pb_u * PI) * 0.24 * run_f
	var u_z := -1.0 + 2.0 * s_ease + paw_over

	# Quỹ đạo nâng chân 2 chế độ (hạ êm từ s=0.66..1.0 xóa hoàn toàn cú đập gối 1 khung hình khi tiếp đất!):
	# - Đi bộ: vòm thấp gọn gàng (cao rõ khi lội bùn).
	# - Chạy: 2 thùy rõ nét — đá gót thu chân cao (s ~ 0.26) nối mượt sang nâng gối trước cao (s ~ 0.62) rồi hạ đàn hồi chạm đất!
	var walk_lift := pow(sin(PI * clampf(pow(s, lerpf(0.84, 0.78, mud_f)), 0.0, 1.0)), lerpf(1.20, 0.82, mud_f))
	var heel_kick := exp(-pow((s - 0.26) / 0.21, 2.0)) * 0.96 * smoothstep(0.0, 0.12, s)
	var knee_carry := exp(-pow((s - 0.62) / 0.22, 2.0)) * 0.92 * (1.0 - smoothstep(0.68, 1.0, s))
	var run_lift := clampf(maxf(heel_kick, knee_carry) * (1.0 - smoothstep(0.76, 1.0, s)), 0.0, 1.0)
	var lift := lerpf(walk_lift, run_lift, run_f)

	# Góc cổ chân pha vung: duỗi mũi sau đẩy -> gập mu chân tránh quẹt đất (lội bùn thả nhẹ mũi chân tự nhiên!) -> vào đúng góc tiếp đất!
	var start_fp := -lerpf(0.56, 0.72, run_f)
	var end_fp := lerpf(0.34, -0.05, run_f) * (1.0 - 0.35 * mud_f * (1.0 - run_f))
	var mid_dorsi := sin(PI * clampf(pow(s, 0.85), 0.0, 1.0)) * lerpf(lerpf(0.16, -0.14, mud_f), 0.24, run_f)
	var fp := lerpf(start_fp, end_fp, smoothstep(0.04, 0.90, s)) + mid_dorsi
	return Vector4(u_z, clampf(lift, 0.0, 1.0), fp, 0.0)


static func _basis_tu_truc(dir_y: Vector3, hint_fwd: Vector3) -> Basis:
	var ay := dir_y.normalized()
	var f := hint_fwd - ay * hint_fwd.dot(ay)
	if f.length_squared() < 1e-6:
		f = Vector3(0.0, 0.0, -1.0) - ay * (-ay.z)
		if f.length_squared() < 1e-6:
			f = Vector3(1.0, 0.0, 0.0)
	var az := -f.normalized()
	var ax := ay.cross(az).normalized()
	az = ax.cross(ay).normalized()
	return Basis(ax, ay, az)


func _giai_ik_chan(side: float, hips_pos: Vector3, hips_q: Quaternion, target_ankle: Vector3, foot_pitch := 0.0, toe_bend := 0.0, foot_slope_roll := 0.0, foot_turn_yaw := 0.0) -> void:
	var is_l := side < 0.0
	var id_th := _id_th_L if is_l else _id_th_R
	var id_sh := _id_sh_L if is_l else _id_sh_R
	var id_ft := _id_ft_L if is_l else _id_ft_R
	var id_to := _id_to_L if is_l else _id_to_R
	if id_th < 0 or id_sh < 0 or id_ft < 0:
		return
	var thigh_off := _thigh_rest_L if is_l else _thigh_rest_R
	var rest_th_inv := _rest_th_inv_L if is_l else _rest_th_inv_R
	var rest_sh_inv := _rest_sh_inv_L if is_l else _rest_sh_inv_R

	var H := hips_pos + hips_q * thigh_off
	var D := target_ankle - H
	# Giảm chấn mềm tanh ở 4% cuối tầm với (giữ độ chùng sinh học ~14-18° chống khóa cứng đầu gối -> xóa hoàn toàn bật khớp gối knee-pop mà 0% trượt chân!)
	var l_sum := _len_thigh + _len_shin
	var soft_r := l_sum * 0.955
	var hard_r := l_sum * 0.984
	var min_reach := absf(_len_thigh - _len_shin) + 0.14
	var d_sq := D.length_squared()
	var raw_d := sqrt(d_sq)
	var d := raw_d
	if raw_d < min_reach:
		d = min_reach
	elif raw_d > soft_r:
		var span := hard_r - soft_r
		d = soft_r + span * tanh((raw_d - soft_r) / span)
	var dir := (D / raw_d) if d_sq > 1e-6 else Vector3.DOWN
	var T := H + dir * d

	var cos_a := clampf((_len_thigh * _len_thigh + d * d - _len_shin * _len_shin) / (2.0 * _len_thigh * d), -1.0, 1.0)
	var a := acos(cos_a)
	var pole := Vector3(side * (lerpf(0.085, 0.025, _run_blend) + 0.14 * _air_blend + 0.13 * _cui_blend) - foot_turn_yaw * 0.30, 0.04, -1.0).normalized()
	var pole_perp := pole - dir * pole.dot(dir)
	pole_perp = pole_perp.normalized() if pole_perp.length_squared() > 1e-5 else Vector3(0.0, 0.0, -1.0)
	var K := H + (dir * cos(a) + pole_perp * sin(a)) * _len_thigh

	# Giải IK đùi & cẳng chân KHÔNG XOẮN TRỤC theo mặt phẳng cực gối (H, K, T) bằng rest_inv cache sẵn (0 tính inverse!)
	var tgt_th_b := _basis_tu_truc(K - H, pole_perp)
	var q_th_world := (tgt_th_b * rest_th_inv).get_rotation_quaternion()
	skel.set_bone_pose_rotation(id_th, hips_q.inverse() * q_th_world)

	var tgt_sh_b := _basis_tu_truc(T - K, pole_perp)
	var q_sh_world := (tgt_sh_b * rest_sh_inv).get_rotation_quaternion()
	skel.set_bone_pose_rotation(id_sh, q_th_world.inverse() * q_sh_world)

	# Bù góc rest chụm trong 11.3° của MakeHuman -> bàn chân mở ngoài tự nhiên +4.7° (khép thẳng hơn khi chạy nước rút & hướng nhẹ vào cua!)
	var foot_world := Quaternion.from_euler(Vector3(foot_pitch, -side * lerpf(0.28, 0.21, _run_blend) + foot_turn_yaw, foot_slope_roll))
	skel.set_bone_pose_rotation(id_ft, q_sh_world.inverse() * foot_world)
	if id_to >= 0:
		skel.set_bone_pose_rotation(id_to, Quaternion(Vector3.RIGHT, clampf(toe_bend, -0.32, 0.90)))


## Định hướng cánh tay CHỐNG XOẮN TRỤC (_basis_tu_truc) + đòn vai (clavicle) động theo nhịp đánh tay & hít thở!
func _dat_canh_tay(side: float, u_dir_target: Vector3, f_dir_target: Vector3, q_chest: Quaternion, hand_eul := Vector3.ZERO, aim_stick_dir := Vector3.ZERO, strike_lift := 0.0, clav_eul := Vector3.ZERO, custom_pole := Vector3.ZERO, sup_override := 999.0, sdt := 0.0) -> void:
	var is_l := side < 0.0
	var id_cl := _id_cl_L if is_l else _id_cl_R
	var id_u := _id_u_L if is_l else _id_u_R
	var id_f := _id_f_L if is_l else _id_f_R
	var id_tw := _id_tw_L if is_l else _id_tw_R
	var id_h := _id_h_L if is_l else _id_h_R
	if id_u < 0 or id_f < 0:
		return
	var q_cl := Quaternion.from_euler(Vector3(clav_eul.x, clav_eul.y, side * 0.05 + clav_eul.z))
	if id_cl >= 0:
		skel.set_bone_pose_rotation(id_cl, q_cl)
	var q_par := q_chest * q_cl
	var u_t := u_dir_target.normalized()
	var f_t := f_dir_target.normalized()
	var pole_base := Vector3(side * 0.84, -0.38, 0.38).normalized()
	var pole_use: Vector3
	if custom_pole.length_squared() > 1e-4:
		pole_use = custom_pole.normalized()
	else:
		pole_use = pole_base if is_l else pole_base.lerp(Vector3(0.76, -0.46, 0.44).normalized(), clampf(strike_lift, 0.0, 1.0)).normalized()

	var tgt_u_b := _basis_tu_truc(u_t, pole_use)
	var q_u_w := (tgt_u_b * (_rest_u_inv_L if is_l else _rest_u_inv_R)).get_rotation_quaternion()
	skel.set_bone_pose_rotation(id_u, q_par.inverse() * q_u_w)

	# Chống suy biến gần cực khuỷu khi cẳng tay quét nhanh ngang trục +X (vd: từ giơ cao ăn mừng hạ xuống lấy đà vung gậy!)
	var pole_f := pole_use
	var dfp := absf(f_t.dot(pole_f))
	if dfp > 0.72:
		var safe_p := Vector3(side * 0.25, -0.82, 0.52).normalized()
		pole_f = pole_f.lerp(safe_p, smoothstep(0.72, 0.94, dfp)).normalized()
	var tgt_f_b := _basis_tu_truc(f_t, pole_f)
	var q_f_w := (tgt_f_b * (_rest_f_inv_L if is_l else _rest_f_inv_R)).get_rotation_quaternion()
	if id_h >= 0 and side > 0.0 and aim_stick_dir.length_squared() > 1e-4:
		var aim_n := aim_stick_dir.normalized()
		var grip_ax := _grip_axis_R.normalized()
		var f_axis := f_t
		# Bảo vệ nón cầm giải phẫu khi cầm di chuyển thường (tránh aim trùng trục cẳng tay gây đảo cực ±180° & bão hòa cổ tay!)
		if not _danh_dang_chay:
			var d_fa := f_axis.dot(aim_n)
			if d_fa > 0.56:
				var ap := aim_n - f_axis * d_fa
				if ap.length_squared() < 1e-4:
					ap = Vector3.UP - f_axis * f_axis.y
				aim_n = (f_axis * 0.56 + ap.normalized() * 0.8285).normalized()
		# Bù góc sấp rest pose +56° của MakeHuman về lòng bàn tay trung tính, kẹp biên giải phẫu thực & lọc liên tục (0 đảo cực 140°!)
		var q_f_base := Quaternion(f_axis, deg_to_rad(56.0)) * q_f_w
		var g0 := q_f_base * grip_ax
		var g_perp := g0 - f_axis * g0.dot(f_axis)
		var a_perp := aim_n - f_axis * aim_n.dot(f_axis)
		var roll_ang := 0.0
		if g_perp.length_squared() > 1e-4 and a_perp.length_squared() > 1e-4:
			roll_ang = atan2(f_axis.dot(g_perp.normalized().cross(a_perp.normalized())), g_perp.normalized().dot(a_perp.normalized()))
		var raw_tot_roll := clampf(deg_to_rad(56.0) + roll_ang, deg_to_rad(-48.0), deg_to_rad(106.0))
		if not _farm_roll_init or sdt <= 0.0:
			_farm_roll_R = raw_tot_roll
			_farm_roll_init = true
		else:
			var r_rate := 28.0 if _danh_dang_chay else 20.0
			_farm_roll_R = clampf(lerpf(_farm_roll_R, raw_tot_roll, 1.0 - exp(-sdt * r_rate)), deg_to_rad(-48.0), deg_to_rad(106.0))
		var tot_roll := _farm_roll_R
		# Chia xoay cẳng tay phải 30% khuỷu + 70% forearm_twist_R (<= 74° giải phẫu, 0 xoắn kẹo khuỷu!) & kẹp cổ tay <= 34°!
		if id_tw >= 0:
			var q_f_el := Quaternion(f_axis, tot_roll * 0.30) * q_f_w
			var q_f_full := Quaternion(f_axis, tot_roll) * q_f_w
			skel.set_bone_pose_rotation(id_f, q_u_w.inverse() * q_f_el)
			skel.set_bone_pose_rotation(id_tw, q_f_el.inverse() * q_f_full)
			q_f_w = q_f_full
		else:
			q_f_w = Quaternion(f_axis, tot_roll) * q_f_w
			skel.set_bone_pose_rotation(id_f, q_u_w.inverse() * q_f_w)
		var aim_in_farm := (q_f_w.inverse() * aim_n).normalized()
		var q_raw := Quaternion.IDENTITY
		if grip_ax.dot(aim_in_farm) < -0.995:
			var orth := grip_ax.cross(Vector3.UP)
			if orth.length_squared() < 1e-4:
				orth = grip_ax.cross(Vector3.RIGHT)
			q_raw = Quaternion(orth.normalized(), PI)
		else:
			q_raw = Quaternion(grip_ax, aim_in_farm)
		var raw_ang := q_raw.get_angle()
		var max_w := deg_to_rad(34.0 if _danh_dang_chay else 30.0)
		var q_h_clamped := q_raw if raw_ang <= max_w else Quaternion.IDENTITY.slerp(q_raw, max_w / maxf(raw_ang, 1e-4))
		skel.set_bone_pose_rotation(id_h, q_h_clamped)
	else:
		# Bù góc sấp rest pose MakeHuman cho tay trái (-56° chia 30% khuỷu + 70% forearm_twist_L) -> lòng bàn tay hướng tự nhiên vào thân, hết tay vặn ngược!
		var sup_ang := sup_override if absf(sup_override) < 50.0 else (side * deg_to_rad(56.0))
		if id_tw >= 0:
			var q_f_el := Quaternion(f_t, sup_ang * 0.30) * q_f_w
			var q_f_full := Quaternion(f_t, sup_ang) * q_f_w
			skel.set_bone_pose_rotation(id_f, q_u_w.inverse() * q_f_el)
			skel.set_bone_pose_rotation(id_tw, q_f_el.inverse() * q_f_full)
		else:
			skel.set_bone_pose_rotation(id_f, q_u_w.inverse() * (Quaternion(f_t, sup_ang) * q_f_w))
		if id_h >= 0:
			var h_e := hand_eul if hand_eul != Vector3.ZERO else Vector3(0.04, -side * 0.05, 0.0)
			skel.set_bone_pose_rotation(id_h, Quaternion.from_euler(h_e))


func _lay_san_cuc_bo(local_x: float, local_z: float) -> float:
	if not is_inside_tree() or san_dua == null:
		return 0.0
	var wp := to_global(Vector3(local_x, 0.0, local_z))
	return clampf(lay_do_cao_mat_dat(wp.x, wp.z) - global_position.y, -0.26, 0.24)


func _cap_nhat_hoat_anh(dt: float) -> void:
	if skel == null or _id_hips < 0:
		return
	var sdt := minf(dt, 0.05)
	var raw_move := clampf(toc_do_ngang / 1.25, 0.0, 1.0)
	var spd_run := smoothstep(3.32, 5.55, toc_do_ngang)
	var mud_sprint := clampf((toc_do_ngang - 2.35) / 1.75, 0.0, 0.72) if (dang_chay_nhanh and dang_loi_bun) else 0.0
	var raw_run := maxf(spd_run, mud_sprint)
	var raw_mud := 1.0 if dang_loi_bun else 0.0
	var raw_cui := 1.0 if (dang_cui and dang_tren_dat and not dang_luot) else 0.0
	var raw_cc := 1.0 if (cu_chi_hien_tai > 0 and not _danh_dang_chay and not dang_luot and dang_tren_dat) else 0.0
	if sdt > 0.0:
		_move_blend = lerpf(_move_blend, raw_move, 1.0 - exp(-sdt * 14.0))
		_run_blend = lerpf(_run_blend, raw_run, 1.0 - exp(-sdt * 9.0))
		_mud_blend = lerpf(_mud_blend, raw_mud, 1.0 - exp(-sdt * 7.5))
		_cui_blend = lerpf(_cui_blend, raw_cui, 1.0 - exp(-sdt * 10.5))
		_cu_chi_blend = lerpf(_cu_chi_blend, raw_cc, 1.0 - exp(-sdt * (11.5 if raw_cc > 0.5 else 13.5)))
	else:
		_move_blend = raw_move
		_run_blend = raw_run
		_mud_blend = raw_mud
		_cui_blend = raw_cui
		_cu_chi_blend = raw_cc
	if _cu_chi_blend < 0.004 and cu_chi_hien_tai == 0:
		_cu_chi_loai_hien = 0
	var dash_k := sin(clampf(_luot_t / _LUOT_THOI_LUONG, 0.0, 1.0) * PI) if dang_luot else 0.0
	var move_f := maxf(_move_blend, dash_k)
	var run_f := maxf(_run_blend, dash_k)
	var mud_f := _mud_blend
	var cui_f := _cui_blend
	var cc_k := _cu_chi_blend
	var cc_id := _cu_chi_loai_hien if cc_k > 0.004 else 0
	var cc_u := clampf(_cu_chi_t / maxf(_cu_chi_dur, 0.1), 0.0, 1.0)
	var cc_env := smoothstep(0.0, 0.14, cc_u) * (1.0 - smoothstep(0.84, 1.0, cc_u)) * cc_k

	# 1) Chu kỳ bước sinh cơ học V3.1:
	# - Đi bộ (duty ~ 0.58): con lắc ngược, bước chắc gọn (1.28..1.38 m), tiếp gót rõ -> cuộn mũi đẩy gót cao.
	# - Chạy nước rút (duty ~ 0.26): lò xo-khối lượng, tiếp đất gần trọng tâm (-0.25m) -> đẩy duỗi hông ra sau (+0.37m) -> ~48% pha bay thật!
	var duty := clampf(lerpf(0.58, 0.26, run_f) + 0.04 * mud_f + 0.06 * cui_f, 0.25, 0.68)
	var walk_stride := lerpf(1.10, 1.38, clampf(toc_do_ngang / 2.9, 0.0, 1.0)) * lerpf(1.0, 0.80, mud_f) * lerpf(1.0, 0.74, cui_f)
	var run_stride := lerpf(2.15, 2.52, clampf((toc_do_ngang - 3.2) / 3.15, 0.0, 1.0)) * lerpf(1.0, 0.78, mud_f)
	var stride_len := lerpf(walk_stride, run_stride, run_f)
	var max_stance_travel := lerpf(0.68, 0.60, run_f)
	stride_len = minf(stride_len, max_stance_travel / duty)
	if dang_tren_dat and toc_do_ngang > 0.08:
		_pha_buoc = fposmod(_pha_buoc + (toc_do_ngang * sdt) / maxf(stride_len, 0.5), 1.0)
	elif not dang_tren_dat:
		_pha_buoc = fposmod(_pha_buoc + sdt * 0.35, 1.0)

	# Giảm chấn nhún gối lò xo giải tích chính xác + chuyển mượt trạng thái trên không (_air_blend)
	if sdt > 0.0:
		var lc := _spring_imp(_land_crouch, _land_crouch_v, 0.0, 13.5, 0.76, sdt)
		_land_crouch = clampf(lc.x, 0.0, 0.22)
		_land_crouch_v = lc.y
		var tgt_air := 0.0 if dang_tren_dat else 1.0
		_air_blend = lerpf(_air_blend, tgt_air, 1.0 - exp(-sdt * (6.2 if not dang_tren_dat else 15.0)))
	else:
		_air_blend = 0.0 if dang_tren_dat else 1.0

	var half_stance := stride_len * duty * 0.5 * move_f
	# Chạy nước rút lệch vùng trụ về sau +6.5cm (chạm đất gần trọng tâm chống phanh, đẩy duỗi hông ra sau +15..20°!)
	var stance_z_bias := 0.065 * run_f * move_f
	var z_td_nom := -half_stance + stance_z_bias
	# Độ nâng chân theo chế độ: đi bộ gọn ~10.5cm | cúi rón rén ~8.5cm | lội bùn nhấc cao ~24.5cm | chạy bộ Bảy Núi chân trần ~36.5cm (êm mượt, 0 bật gối!)
	var lift_walk := lerpf(lerpf(0.105, 0.085, cui_f), 0.245, mud_f)
	var lift_run := lerpf(0.365, 0.335, mud_f)
	var lift_h := lerpf(lift_walk, lift_run, run_f) * move_f
	var use_pin := is_inside_tree() and dang_tren_dat and toc_do_ngang > 0.16 and move_f > 0.15

	# 2) Tính trước quỹ đạo + World-Space Foot Pinning + bước thu chân dừng + bám dốc độc lập từng bàn chân!
	var st_L := _chu_ky_chan(_pha_buoc, duty, run_f, mud_f)
	var st_R := _chu_ky_chan(_pha_buoc + 0.5, duty, run_f, mud_f)
	var foot_tgts := _foot_tgts_buf
	var foot_pitches := _foot_fp_buf
	var foot_rolls := _foot_roll_buf
	var toe_bends := _foot_tb_buf
	var floor_ys := _floor_y_buf
	var air_vy := clampf(van_toc.y / maxf(LUC_NHAY, 1.0), -1.2, 1.0)
	var on_slope := _ground_nrm_w.y < 0.996
	# Bề rộng thế chân giải phẫu: đứng rộng thoải mái (14.5cm), đi gọn (11.4cm), chạy thẳng trục khớp háng (10.4cm), cúi/múa gậy mở rộng trụ (+3.4cm)!
	var cc_wide := (0.032 if (cc_id == 2 or cc_id == 4) else 0.0) * cc_env
	var foot_x_mag := lerpf(0.145, lerpf(0.114, 0.104, run_f), move_f) + 0.032 * mud_f * move_f + 0.034 * cui_f + cc_wide
	var idle_k := 1.0 - move_f

	for side_i in 2:
		var side := -1.0 if side_i == 0 else 1.0
		var st: Vector4 = st_L if side_i == 0 else st_R
		var foot_x := side * foot_x_mag
		var is_stance := dang_tren_dat and (st.w > 0.5 or move_f <= 0.12)
		var fp := st.z * move_f
		var tb := (maxf(-fp, 0.0) * lerpf(0.96, 0.98, run_f) if fp < -0.02 else -0.04) if is_stance else clampf(-fp * 0.30, -0.18, 0.22)
		# Bù chiều cao mắt cá chính xác hình học: bóng chân cách cổ chân 9.6cm (-fp đẩy mũi) & gót cách cổ chân 5.4cm (+fp tiếp gót) -> 0 lơ lửng, 0 chìm gót!
		var ankle_heel_lift := (maxf(-sin(fp), 0.0) * 0.096 + maxf(sin(fp), 0.0) * 0.054) if is_stance else 0.0
		# Đứng chờ thế contrapposto rõ nét (chân trái trụ trước -4cm, chân phải thả lỏng sau +6.2cm)
		var idle_z := (-0.040 if side_i == 0 else 0.062) * idle_k
		var nom_z := -st.x * half_stance + stance_z_bias + idle_z
		var fl_y := _lay_san_cuc_bo(foot_x, nom_z) if dang_tren_dat else 0.0
		floor_ys[side_i] = fl_y

		var g_tgt := Vector3(foot_x, fl_y + _ankle_h + st.y * lift_h + ankle_heel_lift, nom_z)
		var td_evt := false
		var lo_evt := false

		if dang_tren_dat:
			if use_pin:
				var stance_now := st.w > 0.5
				if stance_now and not _prev_foot_stance[side_i]:
					# Tiếp đất thực sự đầu pha trụ -> khóa tại đúng vị trí chân đang hạ tới (trộn mềm với z_td_nom -> 0mm giật tiếp đất!)
					var td_z := clampf(lerpf(_last_ground_tgt[side_i].z, z_td_nom, 0.35), z_td_nom - 0.14, z_td_nom + 0.14)
					var td_fl := _lay_san_cuc_bo(foot_x, td_z)
					var td_loc := Vector3(foot_x, td_fl + _ankle_h, td_z)
					_foot_pin_w[side_i] = to_global(td_loc)
					_foot_pinned[side_i] = true
					td_evt = true
				elif stance_now and not _foot_pinned[side_i]:
					# Bật pin giữa pha trụ (ví dụ từ đứng yên bắt đầu đi) -> khóa TẠI ĐÚNG VỊ TRÍ CHÂN HIỆN TẠI, 0mm trượt giật!
					var prev_p := _last_ground_tgt[side_i]
					var cur_x := clampf(prev_p.x, foot_x - 0.16, foot_x + 0.16)
					var cur_z := clampf(prev_p.z, -0.45, 0.45)
					var cur_fl := _lay_san_cuc_bo(cur_x, cur_z)
					_foot_pin_w[side_i] = to_global(Vector3(cur_x, cur_fl + _ankle_h, cur_z))
					_foot_pinned[side_i] = true
				if stance_now and _foot_pinned[side_i]:
					var pin_loc := to_local(_foot_pin_w[side_i])
					var pin_off := Vector2(pin_loc.x - foot_x, pin_loc.z)
					var pin_dist := pin_off.length()
					if pin_dist > 0.64:
						# Kẹp trượt mềm trên vòng biên 0.64m thay vì nhảy tức thời -> 0 giật chân khi quay ngoắt 180° / va chạm!
						var clamped_v := pin_off * (0.64 / pin_dist)
						pin_loc.x = lerpf(foot_x + clamped_v.x, foot_x, 0.18)
						pin_loc.z = lerpf(clamped_v.y, nom_z, 0.18)
						_foot_pin_w[side_i] = to_global(pin_loc)
					var pin_fl := _lay_san_cuc_bo(pin_loc.x, pin_loc.z)
					floor_ys[side_i] = pin_fl
					g_tgt = Vector3(clampf(pin_loc.x, foot_x - 0.18, foot_x + 0.18), pin_fl + _ankle_h + ankle_heel_lift, pin_loc.z)
					_foot_liftoff_loc[side_i] = g_tgt
					_foot_liftoff_lift[side_i] = ankle_heel_lift
				else:
					if _prev_foot_stance[side_i]:
						lo_evt = true
					_foot_pinned[side_i] = false
					var s_sw := clampf((st.x + 1.0) * 0.5, 0.0, 1.24)
					var z_start := clampf(_foot_liftoff_loc[side_i].z, -0.48, 0.54)
					var z_goal := z_td_nom
					var cur_z := z_start + (z_goal - z_start) * s_sw
					var sw_fl := _lay_san_cuc_bo(foot_x, cur_z)
					floor_ys[side_i] = sw_fl
					# Nối liên tục độ nâng mũi chân lúc rời đất (Toe-Off) sang vòng nâng pha vung -> xóa hoàn toàn hụt gót 7cm & bật gối 46°!
					var lo_carry := _foot_liftoff_lift[side_i] * (1.0 - smoothstep(0.0, 0.22, s_sw))
					g_tgt = Vector3(foot_x, sw_fl + _ankle_h + maxf(st.y * lift_h, lo_carry), cur_z)
				_prev_foot_stance[side_i] = stance_now
			else:
				_foot_pinned[side_i] = false
				_prev_foot_stance[side_i] = true
				if move_f <= 0.12:
					fp = 0.0
					tb = 0.0
				# Bước thu chân dừng tự nhiên & xoay chân trụ khi quay người tại chỗ (nhấc nhẹ ~2.5-3.8 cm thay vì kéo lê gót!)
				if sdt > 0.0:
					var prev_g := _last_ground_tgt[side_i]
					var rem_xz := Vector2(g_tgt.x - prev_g.x, g_tgt.z - prev_g.z).length()
					var step_lift := minf(rem_xz * 0.22, 0.040) if rem_xz > 0.032 else 0.0
					var pivot_k := clampf((absf(_turn_yaw_rate) - 0.45) / 2.2, 0.0, 1.0) * idle_k
					if pivot_k > 0.01:
						var piv_wave := maxf(sin(_t * 6.5 + (0.0 if side_i == 0 else PI)), 0.0) * pivot_k
						step_lift = maxf(step_lift, piv_wave * 0.028)
					var k_stop := 1.0 - exp(-sdt * 11.5)
					g_tgt = Vector3(
						lerpf(prev_g.x, g_tgt.x, k_stop),
						lerpf(prev_g.y, g_tgt.y + step_lift, k_stop),
						lerpf(prev_g.z, g_tgt.z, k_stop)
					)
			_last_ground_tgt[side_i] = g_tgt
			_last_ground_fp[side_i] = fp
			_last_ground_tb[side_i] = tb
		else:
			_foot_pinned[side_i] = false
			_prev_foot_stance[side_i] = false
			g_tgt = _last_ground_tgt[side_i]
			fp = _last_ground_fp[side_i]
			tb = _last_ground_tb[side_i]

		# Tư thế chân trên không rộng vai tự nhiên (0 chụm gối chữ X khi nhảy từ chạy nước rút!), biến thiên theo van_toc.y!
		var air_tgt: Vector3
		var air_fp: float
		var air_tb: float
		var air_fx := side * 0.172
		if side_i == 0:
			air_tgt = Vector3(air_fx, _ankle_h + lerpf(0.08, 0.26, clampf((air_vy + 0.8) / 1.8, 0.0, 1.0)), lerpf(-0.08, -0.22, maxf(air_vy, 0.0)))
			air_fp = lerpf(-0.12, -0.26, maxf(air_vy, 0.0))
			air_tb = -0.06
		else:
			air_tgt = Vector3(air_fx, _ankle_h + lerpf(0.06, 0.16, clampf((air_vy + 0.6) / 1.6, 0.0, 1.0)), lerpf(0.08, 0.22, maxf(air_vy, 0.0)))
			air_fp = lerpf(-0.08, -0.22, maxf(air_vy, 0.0))
			air_tb = -0.06

		var tgt := g_tgt.lerp(air_tgt, _air_blend)
		# Giới hạn vận tốc chuyển đổi cổ chân trên pha vung / chuyển trạng thái (xóa hoàn toàn bật gối 34-64° mà vẫn giữ 0mm trượt pha trụ!)
		if not _foot_out_init or sdt <= 0.0:
			_foot_out_loc[side_i] = tgt
		else:
			var pinned_clean: bool = is_stance and use_pin and _foot_pinned[side_i] and (not _just_landed) and _air_blend < 0.05
			if pinned_clean:
				# Pha trụ đang ghim: khóa tuyệt đối XZ (0% trượt!), chỉ giới hạn bậc nhảy Y nếu có
				var prev_y := _foot_out_loc[side_i].y
				var dy := clampf(tgt.y - prev_y, -0.075, 0.075)
				tgt.y = prev_y + dy
				_foot_out_loc[side_i] = tgt
			else:
				var max_step := lerpf(0.085, 0.135, maxf(run_f, _air_blend)) * (sdt / (1.0 / 60.0))
				var delta_ft := tgt - _foot_out_loc[side_i]
				var dlen := delta_ft.length()
				if dlen > max_step and dlen > 1e-5:
					tgt = _foot_out_loc[side_i] + delta_ft * (max_step / dlen)
				_foot_out_loc[side_i] = tgt
		var out_fp := lerpf(fp, air_fp, _air_blend)
		var out_tb := lerpf(tb, air_tb, _air_blend)
		var out_roll := 0.0

		# Khớp góc bàn chân theo pháp tuyến sườn dốc thực (chỉ truy vấn per-foot khi đang trên dốc -> tiết kiệm 8 mẫu đất/tick trên mặt phẳng!)
		if is_stance and is_inside_tree() and _air_blend < 0.85:
			var fn_w := _ground_nrm_w
			if on_slope:
				var wp_f := to_global(Vector3(tgt.x, 0.0, tgt.z))
				fn_w = lay_phap_tuyen_dat(wp_f.x, wp_f.z)
			var fn_loc := (global_basis.inverse() * fn_w).normalized()
			var sl_k := 1.0 - _air_blend
			out_fp += clampf(atan2(fn_loc.z, fn_loc.y), -0.40, 0.40) * sl_k
			out_roll = clampf(-atan2(fn_loc.x, fn_loc.y), -0.34, 0.34) * sl_k

		foot_tgts[side_i] = tgt
		foot_pitches[side_i] = out_fp
		foot_rolls[side_i] = out_roll
		toe_bends[side_i] = out_tb

		# Xuất tọa độ & sự kiện bước chân cho VetLunDong (dấu chân bùn + gợn sóng nước) & VFX bắn bùn
		var f_w := to_global(Vector3(tgt.x, floor_ys[side_i], tgt.z)) if is_inside_tree() else global_position
		foot_world_pos[side_i] = f_w
		foot_stance[side_i] = 1.0 if is_stance else 0.0
		var td_any := td_evt or _just_landed
		foot_touchdown[side_i] = 1.0 if td_any else 0.0
		var imp := clampf(lerpf(0.42, 0.98, run_f) * move_f + (_land_impact_v * 0.18 if _just_landed else 0.0), 0.0, 1.4)
		foot_impact[side_i] = imp if td_any else 0.0
		if dang_loi_bun and (td_any or lo_evt) and (toc_do_ngang > 0.30 or _just_landed):
			_phat_tia_bun_chan(f_w, clampf(imp if td_any else move_f * 0.55, 0.25, 1.25), not td_any)
	_foot_out_init = true

	# 3) Trọng tâm hông & xương chậu 3 mặt phẳng ĐÚNG PHA & ĐÚNG DẤU GIẢI PHẪU:
	# - sup_ang = 0 tại giữa pha trụ chân TRÁI -> cos(sup_ang) = +1 | PI tại giữa pha trụ chân PHẢI -> cos(sup_ang) = -1!
	# - Đi bộ (con lắc ngược): CAO NHẤT giữa pha trụ (cos(2*sup_ang) = +1), THẤP NHẤT lúc chống kép / tiếp gót.
	# - Chạy (lò xo-khối lượng): THẤP NHẤT giữa pha trụ (hấp thụ lực đáp đất), CAO NHẤT giữa pha bay (flight apex +4.8 cm!).
	var sup_ang := (_pha_buoc - duty * 0.5) * TAU
	var sup_cos := cos(sup_ang)
	var bob_cos2 := cos(2.0 * sup_ang)
	var walk_bob := bob_cos2 * 0.026
	var run_bob := -bob_cos2 * 0.040 + 0.022
	var bob := lerpf(walk_bob, run_bob, run_f) * move_f * (1.0 - _air_blend)

	var target_slope_drop := minf(minf(floor_ys[0], floor_ys[1]), 0.0) * 0.92 if dang_tren_dat else 0.0
	_hip_slope_y = target_slope_drop if sdt <= 0.0 else lerpf(_hip_slope_y, target_slope_drop, 1.0 - exp(-sdt * 14.0))

	# Xoay chậu (hip_yaw): chân trái tiến trước (leg_diff_z > 0) -> xoay ÂM quanh +Y đẩy hông trái tới trước!
	var leg_diff_z: float = foot_tgts[1].z - foot_tgts[0].z
	var hip_yaw := -clampf(leg_diff_z, -0.82, 0.82) * lerpf(0.24, 0.38, run_f)
	# Nghiêng chậu Trendelenburg (hip_roll) & dịch trọng tâm ngang (hips_pos.x) ĐÚNG BÊN CHÂN TRỤ + thế nghỉ contrapposto rõ nét!
	var idle_hip_roll := -0.056 * idle_k
	var hip_roll := -sup_cos * lerpf(0.042, 0.064, run_f) * move_f * (1.0 - _air_blend) + idle_hip_roll + _turn_roll * 0.38
	var lat_amp := lerpf(0.024, 0.015, run_f) * (1.0 + 0.45 * mud_f)
	var idle_sway_x := (-0.024 + sin(_t * 0.62) * 0.007) * idle_k
	var lat_shift_x := -sup_cos * lat_amp * move_f * (1.0 - _air_blend) + idle_sway_x - _turn_roll * 0.085
	var breath := sin(_t * (2.0 + 2.4 * run_f + 2.2 * (1.0 - the_luc))) * (0.012 + 0.008 * run_f)
	var slope_lean := clampf(_slope_pitch * (0.38 if _slope_pitch > 0.0 else 0.24), -0.10, 0.16) * move_f
	# Chồm thân thể thao bù độ ưỡn lưng rest-pose MakeHuman (~6°): đi ~7° tự nhiên, lội bùn ~10°, chạy ~14°, cúi thấp & lướt né chồm thấp trọng tâm!
	var lean_fwd := lerpf(0.135, 0.320, run_f) * move_f + 0.115 * mud_f * move_f + _accel_pitch - _brake_blend * 0.14 + slope_lean + 0.22 * cui_f + 0.22 * dash_k

	# Biến điệu cột sống / trọng tâm / đầu theo 5 cử chỉ chân thật!
	var cc_lean := 0.0
	var cc_twist := 0.0
	var cc_roll := 0.0
	var cc_crouch := 0.0
	var cc_head_nod := 0.0
	var cc_head_tilt := 0.0
	var cc_pump := 0.0
	var cc_wave := 0.0
	var cc_sweep := 0.0
	var cc_s1 := 0.0
	var cc_c1 := 1.0
	var cc_pat := 0.0
	if cc_id > 0 and cc_env > 0.002:
		match cc_id:
			1: # Chào khán giả [4]: vẫy tay trái 3 nhịp, người nghiêng nhẹ thân thiện
				cc_wave = sin(cc_u * TAU * 2.6)
				cc_roll = 0.065 * cc_env
				cc_lean = -0.04 * cc_env
				cc_twist = -0.10 * cc_env
				cc_head_tilt = -0.07 * cc_env
			2: # Mừng chiến thắng [5]: nhún bật 2 nhịp, ngực ưỡn cao tự hào
				cc_pump = sin(cc_u * TAU * 2.0)
				cc_crouch = (0.042 - cc_pump * 0.036) * cc_env
				cc_lean = (-0.095 - maxf(cc_pump, 0.0) * 0.045) * cc_env
				cc_head_nod = 0.12 * cc_env
			3: # Lau mồ hôi [6]: ngửa nhẹ mặt lau trán rồi thở phào
				cc_sweep = sin((cc_u - 0.12) * PI * 1.25)
				cc_lean = (-0.055 + 0.075 * smoothstep(0.55, 0.90, cc_u)) * cc_env
				cc_roll = 0.05 * cc_env
				cc_head_nod = (0.11 - 0.17 * smoothstep(0.58, 0.92, cc_u)) * cc_env
			4: # Múa gậy xà-lul [7]: xuống tấn chắc + xoay eo theo đường số 8
				cc_s1 = sin(cc_u * TAU * 2.0)
				cc_c1 = cos(cc_u * TAU * 2.0)
				cc_crouch = 0.072 * cc_env
				cc_lean = 0.11 * cc_env
				cc_twist = (0.34 * cc_s1) * cc_env
				cc_roll = (-0.06 * cc_c1) * cc_env
				if not _cu_chi_da_rung_gay and cc_u > 0.34 and cc_u < 0.66:
					_cu_chi_da_rung_gay = true
					_xalul_vib_v += 1.45
			5: # Vuốt cổ bò (nếu gần bò) / Chào lễ hội Khmer–Nam Bộ (khi đứng xa bò)
				if _cu_chi_co_bo:
					cc_pat = sin(cc_u * TAU * 2.5)
					cc_crouch = 0.035 * cc_env
					cc_lean = 0.16 * cc_env
					cc_twist = -0.14 * cc_env
					cc_head_nod = -0.10 * cc_env
					cc_head_tilt = 0.07 * cc_env
				else:
					cc_crouch = 0.052 * cc_env
					cc_lean = 0.42 * cc_env
					cc_head_nod = -0.24 * cc_env

	# Thêm chồm người & vặn hông khi vung xà-lul đánh bò!
	var strike_u := clampf(_danh_t / _DANH_THOI_LUONG, 0.0, 1.0) if _danh_dang_chay else 0.0
	var strike_twist := 0.0
	var strike_lean := 0.0
	if _danh_dang_chay:
		if strike_u < 0.24:
			var k := strike_u / 0.24
			strike_twist = lerpf(0.0, -0.34, k)
			strike_lean = lerpf(0.0, -0.04, k)
		elif strike_u < 0.56:
			var k := (strike_u - 0.24) / 0.32
			var k_s := k * k * (3.0 - 2.0 * k)
			strike_twist = lerpf(-0.34, 0.42 - _danh_recoil * 0.16, k_s)
			strike_lean = lerpf(-0.04, 0.18 - _danh_recoil * 0.06, k_s)
		else:
			var k := (strike_u - 0.56) / 0.44
			strike_twist = lerpf(0.42 - _danh_recoil * 0.16, 0.0, k)
			strike_lean = lerpf(0.18 - _danh_recoil * 0.06, 0.0, k)

	# Hấp thụ xung tiếp đất nhảy, phanh gấp & độ rung đàn hồi thân tre xà-lul (lò xo bậc 2 giải tích!)
	if sdt > 0.0:
		var sp_ls := _spring_imp(_land_shock, _land_shock_v, _brake_blend * 0.16, 14.0, 0.62, sdt)
		_land_shock = clampf(sp_ls.x, -0.18, 0.42); _land_shock_v = sp_ls.y
		if _xa_lul != null:
			var sp_xv := _spring_imp(_xalul_vib, _xalul_vib_v, 0.0, 34.0, 0.22, sdt)
			_xalul_vib = clampf(sp_xv.x, -0.068, 0.068); _xalul_vib_v = sp_xv.y
			if absf(_xalul_vib) > 0.0008 or absf(_xalul_vib_v) > 0.005:
				_xa_lul.transform = Transform3D(_xa_lul_base_xf.basis * Basis(Vector3.RIGHT, _xalul_vib) * Basis(Vector3.FORWARD, _xalul_vib * 0.45), _xa_lul_base_xf.origin)
			elif _xa_lul.transform != _xa_lul_base_xf:
				_xa_lul.transform = _xa_lul_base_xf

	var mud_deep_k := clampf(do_sau_nuoc / 0.14, 0.0, 1.0) * mud_f
	var hips_id := _id_hips
	var hips_rest := _hips_rest_orig
	# Độ cao hông chuẩn sinh cơ học + lò xo treo Floating Capsule (_float_y) & nén trọng tâm ALS Pivot Plant -> êm tuyệt đối trên địa hình gồ ghề!
	var crouch_base := lerpf(0.016, lerpf(0.038, 0.026, run_f), move_f) + _brake_blend * 0.045 + _pivot_plant * 0.068 + _land_crouch + (0.002 + 0.008 * mud_deep_k) * mud_f * move_f + 0.272 * cui_f + 0.095 * dash_k + cc_crouch
	var hips_pos := hips_rest + Vector3(lat_shift_x, bob - crouch_base + _hip_slope_y + _float_y * (1.0 - _air_blend), lerpf(0.0, -0.010, run_f) * move_f + _brake_blend * 0.035 + 0.068 * cui_f)
	var tot_lean := lean_fwd + strike_lean + cc_lean + _land_shock * 0.42
	var hips_q := Quaternion.from_euler(Vector3(-tot_lean * 0.32, hip_yaw + (strike_twist + cc_twist) * 0.25, hip_roll + cc_roll * 0.35))
	skel.set_bone_pose_position(hips_id, hips_pos)
	skel.set_bone_pose_rotation(hips_id, hips_q)

	# 4) Giải Analytic 2-Bone Leg IK không xoắn bánh chè + uốn ngón chân + hướng mũi bàn chân nhẹ vào cua!
	var foot_turn_y := clampf(_turn_yaw_rate * 0.045, -0.14, 0.14) * move_f
	_giai_ik_chan(-1.0, hips_pos, hips_q, foot_tgts[0], foot_pitches[0], toe_bends[0], foot_rolls[0], foot_turn_y)
	_giai_ik_chan(1.0, hips_pos, hips_q, foot_tgts[1], foot_pitches[1], toe_bends[1], foot_rolls[1], foot_turn_y - 0.10 * idle_k * (1.0 - cui_f))

	# 5) Cột sống & lồng ngực xoay ngược pha chậu + dao động xoắn lò xo bậc 2 (_torso_twist) + chia độ chồm đều 32% / 38% / 30% = 100%!
	var q_sp := Quaternion.from_euler(Vector3(-tot_lean * 0.38 + breath * 0.85 - _land_shock * 0.18, -hip_yaw * 0.92 + _torso_twist * 0.55 + (strike_twist + cc_twist) * 0.45, -hip_roll * 0.68 + 0.014 * idle_k + _turn_roll * 0.42 + cc_roll * 0.40))
	var q_ch := Quaternion.from_euler(Vector3(-tot_lean * 0.30 + breath * 1.15 - _land_shock * 0.14, -hip_yaw * 0.82 + _torso_twist * 0.45 + (strike_twist + cc_twist) * 0.40, -hip_roll * 0.36 + 0.010 * idle_k + _turn_roll * 0.24 + cc_roll * 0.35))
	if _id_spine >= 0:
		skel.set_bone_pose_rotation(_id_spine, q_sp)
	if _id_chest >= 0:
		skel.set_bone_pose_rotation(_id_chest, q_ch)
	var q_chest_w := hips_q * q_sp * q_ch

	# Đầu, cổ & mắt có ánh nhìn chủ động (throttle tìm bò 10 Hz -> 0 cấp phát mảng mỗi physics tick!) + ổn định tiền đình ~98%!
	var tgt_gaze_yaw := clampf(_turn_yaw_rate * 0.085, -0.26, 0.26) * move_f
	var tgt_gaze_pitch := 0.0
	var cam_pitch_now := 0.0
	if camera and camera.is_inside_tree():
		var cf := -camera.global_basis.z
		cam_pitch_now = asin(clampf(cf.y, -0.88, 0.88))
	if not an_dau_fp:
		_gaze_ox_t += sdt
		if _gaze_ox_t >= 0.10 or not is_instance_valid(_gaze_ox_cache):
			_gaze_ox_t = 0.0
			_gaze_ox_cache = _tim_bo_gan_nhat(6.8)
		var look_ox := _gaze_ox_cache
		var da_nhin_bo := false
		if look_ox != null and is_inside_tree():
			var to_o := (look_ox.global_position + Vector3(0.0, 1.02, 0.0)) - (global_position + Vector3(0.0, 1.50, 0.0))
			var horiz := Vector2(to_o.x, to_o.z).length()
			if horiz > 0.35:
				var oy := atan2(-to_o.x, -to_o.z)
				var dy_o := wrapf(oy - _yaw_than, -PI, PI)
				if absf(dy_o) < 1.43:
					tgt_gaze_yaw = clampf(dy_o * lerpf(0.72, 0.35, run_f), -0.64, 0.64)
					tgt_gaze_pitch = clampf(atan2(to_o.y, horiz) * 0.65, -0.34, 0.28)
					da_nhin_bo = true
		if not da_nhin_bo and camera and camera.is_inside_tree():
			var cf2 := -camera.global_basis.z
			var cam_y := atan2(-cf2.x, -cf2.z)
			var dy := wrapf(cam_y - _yaw_than, -PI, PI)
			# Tắt dần quay cổ khi camera xoay ngang/trước mặt & khóa ánh nhìn về hướng chạy khi đang bứt tốc!
			var front_fade := smoothstep(2.05, 1.25, absf(dy))
			var run_focus := lerpf(1.0, 0.24, run_f)
			tgt_gaze_yaw = clampf(tgt_gaze_yaw + dy * 0.48 * front_fade * run_focus, -0.52, 0.52)
			tgt_gaze_pitch = clampf(cam_pitch_now * 0.42 * run_focus, -0.26, 0.24) * (0.35 + 0.65 * front_fade)
		# Khi đang dắt đôi bò phía sau: thỉnh thoảng liếc vai trái trông chừng đôi bò & phản xạ ngoái nhìn nhẹ khi dây căng!
		if _lead_blend > 0.15 and is_instance_valid(chuong_dat) and chuong_dat.has_method("lay_do_cang_day"):
			var rten_g: float = clampf(float(chuong_dat.call("lay_do_cang_day")), 0.0, 1.0)
			var check_ox := smoothstep(0.62, 0.92, sin(_t * 1.15)) * 0.34 + smoothstep(0.45, 0.90, rten_g) * 0.30
			tgt_gaze_yaw = lerpf(tgt_gaze_yaw, clampf(0.44 + _lead_dir_loc_s.x * 0.18, 0.24, 0.58), clampf(check_ox, 0.0, 0.68) * _lead_blend)
			tgt_gaze_pitch = lerpf(tgt_gaze_pitch, -0.06, clampf(check_ox, 0.0, 0.55) * _lead_blend)

	var k_head := 1.0 if sdt <= 0.0 else _ek_85
	var k_eye := 1.0 if sdt <= 0.0 else _ek_180
	_gaze_yaw = lerpf(_gaze_yaw, tgt_gaze_yaw, k_head)
	_gaze_pitch = lerpf(_gaze_pitch, tgt_gaze_pitch, k_head)
	_eye_gaze_yaw = lerpf(_eye_gaze_yaw, tgt_gaze_yaw, k_eye)
	_eye_gaze_pitch = lerpf(_eye_gaze_pitch, tgt_gaze_pitch, k_eye)

	# Ổn định tiền đình đầu ngang bằng (~98% bù độ chồm thân + quán tính gật nhẹ lúc đáp đất nhảy & cúi chào!)
	var head_stab_r := -_turn_roll * 0.42 - hip_roll * 0.06 + cc_head_tilt
	var head_shock_nod := -_land_shock * 0.22 + cc_head_nod
	var head_comp_lean := tot_lean - (cc_lean * 0.65 if (cc_id == 5 and not _cu_chi_co_bo) else 0.0)
	if _id_neck >= 0:
		skel.set_bone_pose_rotation(_id_neck, Quaternion.from_euler(Vector3(head_comp_lean * 0.48 + _gaze_pitch * 0.44 + head_shock_nod * 0.45, _gaze_yaw * 0.46 - (strike_twist + cc_twist) * 0.35, head_stab_r * 0.48)))
	if _id_head >= 0:
		skel.set_bone_pose_rotation(_id_head, Quaternion.from_euler(Vector3(head_comp_lean * 0.50 + _gaze_pitch * 0.56 + head_shock_nod * 0.55 + sin(_t * 1.2) * 0.012, _gaze_yaw * 0.54 - (strike_twist + cc_twist) * 0.35, head_stab_r * 0.52)))

	# Đảo mắt vi mô (micro-saccades) + mắt liếc DẪN ĐẦU trước khi cổ xoay xong!
	_eye_saccade_t -= sdt
	if _eye_saccade_t <= 0.0:
		_eye_saccade_t = 1.4 + fposmod(absf(sin(_t * 17.3 + 1.1)) * 7.0, 2.2)
		_eye_saccade_tgt = Vector2(sin(_t * 9.7) * 0.08, cos(_t * 6.3) * 0.05)
	_eye_saccade = _eye_saccade.lerp(_eye_saccade_tgt, 1.0 - exp(-sdt * 14.0))
	var eye_lead_y := (_eye_gaze_yaw - _gaze_yaw) * 0.65 + _eye_gaze_yaw * 0.32
	var eye_lead_p := (_eye_gaze_pitch - _gaze_pitch) * 0.60 + _eye_gaze_pitch * 0.35
	var q_eye := Quaternion.from_euler(Vector3(clampf(eye_lead_p + _eye_saccade.y, -0.26, 0.26), clampf(eye_lead_y + _eye_saccade.x, -0.34, 0.34), 0.0))
	if _id_eye_L >= 0:
		skel.set_bone_pose_rotation(_id_eye_L, q_eye)
	if _id_eye_R >= 0:
		skel.set_bone_pose_rotation(_id_eye_R, q_eye)

	# 6) Hai tay vung con lắc mượt ĐÚNG PHA từng dáng (đi bộ đỉnh tại tiếp gót +0.05; chạy nước rút đỉnh đúng giữa pha bay -0.10!) + đòn vai động + bơm tay 80..95° "má-tới-hông"!
	# arm_wave = +1 khi chân TRÁI tiến trước -> tay TRÁI giật SAU (+Z), tay PHẢI bơm TRƯỚC-LÊN (-Z, +Y)!
	var arm_phase_off := lerpf(0.05, -0.10, run_f)
	var arm_wave := cos((_pha_buoc - arm_phase_off) * TAU) * move_f
	var mud_flare := (0.28 + 0.08 * mud_deep_k) * mud_f * move_f + maxf(_land_shock, 0.0) * 0.14
	var fwd_L := maxf(-arm_wave, 0.0)
	var bwd_L := maxf(arm_wave, 0.0)
	var fwd_R := maxf(arm_wave, 0.0)
	var bwd_R := maxf(-arm_wave, 0.0)

	# Tay trái (tự do): đi bộ vung rõ ra sau lưng & trước hông | lội bùn dang mở ~22° gập khuỷu giữ thăng bằng | chạy gập ~80..95° xuyên suốt (trước lên má, sau giật khuỷu quá lưng ~58°!)
	var uL_walk := Vector3(-0.14 - mud_flare - 0.04 * bwd_L, -0.90 + 0.06 * absf(arm_wave) + 0.08 * mud_f * move_f, arm_wave * 0.56 + 0.04)
	var fL_walk := Vector3(lerpf(-0.06, 0.14, fwd_L) - mud_flare * 0.65, lerpf(-0.88, -0.54, fwd_L) + 0.42 * mud_f * move_f, arm_wave * 0.24 - lerpf(0.24, 0.78, fwd_L) - 0.24 * mud_f * move_f)
	var uL_run := Vector3(-0.14 - mud_flare * 0.45 - 0.12 * bwd_L, lerpf(-0.92, -0.42, absf(arm_wave)), arm_wave * 0.96 + 0.10 * bwd_L - 0.02)
	var fL_run := Vector3(0.08 + 0.24 * fwd_L - 0.06 * bwd_L - mud_flare * 0.28, 0.14 + 0.64 * fwd_L - 0.96 * bwd_L, -0.96 + 0.42 * fwd_L + 0.46 * bwd_L)
	var uL_g := uL_walk.lerp(uL_run, run_f)
	var fL_g := fL_walk.lerp(fL_run, run_f)
	var uL_air := Vector3(-0.38 - maxf(-air_vy, 0.0) * 0.12, lerpf(-0.68, -0.82, clampf((air_vy + 1.0) * 0.5, 0.0, 1.0)), lerpf(0.06, -0.22, maxf(air_vy, 0.0)))
	var fL_air := Vector3(-0.14, lerpf(-0.16, -0.34, maxf(air_vy, 0.0)), -0.94)
	var clav_L := Vector3(0.0, arm_wave * lerpf(0.065, 0.150, run_f), -0.028 * run_f - breath * 1.2 - mud_flare * 0.22 + _land_shock * 0.14)
	var hand_L_eul := Vector3(0.04 + fwd_L * lerpf(0.06, 0.12, run_f) - bwd_L * 0.05, 0.05 + 0.04 * run_f, 0.0)
	var uL_final := uL_g.lerp(uL_air, _air_blend)
	var fL_final := fL_g.lerp(fL_air, _air_blend)

	# Tư thế tay trái cầm & kéo dây mũi dắt đôi bò (hòa trộn C1 liên tục theo 360° + lọc mũ + cực khuỷu chống xoắn -> 0° giật khớp vai/khuỷu!)
	var tgt_lb := 1.0 if (dang_dat_bo and is_instance_valid(chuong_dat)) else 0.0
	_lead_blend = lerpf(_lead_blend, tgt_lb, 1.0 if sdt <= 0.0 else (1.0 - exp(-sdt * 9.5)))
	var pole_L_cc := Vector3.ZERO
	var sup_L_cc := 999.0
	if _lead_blend > 0.005 and is_instance_valid(chuong_dat) and chuong_dat.has_method("lay_diem_mui_trung_tam_world"):
		var nose_w2: Vector3 = chuong_dat.call("lay_diem_mui_trung_tam_world")
		var rope_ten: float = clampf(float(chuong_dat.call("lay_do_cang_day")), 0.0, 1.0)
		var shL_w := global_position + global_basis * Vector3(-0.20, 1.38, 0.0)
		var to_nose_w := nose_w2 - shL_w
		if to_nose_w.length_squared() > 1e-4:
			var dir_loc := (global_basis.inverse() * to_nose_w).normalized()
			_lead_dir_loc_s = _lead_dir_loc_s.lerp(dir_loc, 1.0 if sdt <= 0.0 else (1.0 - exp(-sdt * 12.0))).normalized()
		# Chuyển mượt liên tục từ kéo sau lưng (z > 0.14) sang nắm trước mặt (z < -0.24) bằng smoothstep (khử 100% bậc nhảy 45° tại z = -0.08!)
		var front_k := smoothstep(0.14, -0.24, _lead_dir_loc_s.z)
		var stride_arm := arm_wave * 0.085
		var uL_back := Vector3(
			clampf(_lead_dir_loc_s.x * 0.30 - 0.24, -0.46, -0.14),
			lerpf(-0.92, -0.82, rope_ten),
			clampf(_lead_dir_loc_s.z * lerpf(0.18, 0.34, rope_ten) + stride_arm, -0.10, 0.40)
		).normalized()
		var fL_back := Vector3(
			clampf(_lead_dir_loc_s.x * 0.56 - 0.14, -0.60, 0.14),
			lerpf(-0.42, -0.24, rope_ten),
			clampf(_lead_dir_loc_s.z * lerpf(0.68, 0.88, rope_ten) + stride_arm * 0.6, 0.08, 0.92)
		).normalized()
		var uL_front := Vector3(
			clampf(_lead_dir_loc_s.x * 0.46 - 0.20, -0.54, 0.08),
			-0.74,
			clampf(_lead_dir_loc_s.z * 0.52, -0.72, 0.06)
		).normalized()
		var fL_front := _lead_dir_loc_s.lerp(Vector3(-0.08, -0.24, -0.92), 0.32).normalized()
		var uL_lead_tgt := uL_back.lerp(uL_front, front_k).normalized()
		var fL_lead_tgt := fL_back.lerp(fL_front, front_k).normalized()
		if not _lead_arm_init or sdt <= 0.0:
			_lead_uL_s = uL_lead_tgt
			_lead_fL_s = fL_lead_tgt
			_lead_arm_init = true
		else:
			var k_arm := 1.0 - exp(-sdt * 14.0)
			_lead_uL_s = _lead_uL_s.lerp(uL_lead_tgt, k_arm).normalized()
			_lead_fL_s = _lead_fL_s.lerp(fL_lead_tgt, k_arm).normalized()
		uL_final = uL_final.lerp(_lead_uL_s, _lead_blend).normalized()
		fL_final = fL_final.lerp(_lead_fL_s, _lead_blend).normalized()
		clav_L = clav_L.lerp(Vector3(0.0, clampf(_lead_dir_loc_s.z, -0.5, 0.7) * 0.10 * rope_ten, -0.04 * rope_ten - breath), _lead_blend)
		hand_L_eul = hand_L_eul.lerp(Vector3(-0.04 * rope_ten, 0.03, 0.04), _lead_blend)
		# Cực khuỷu chống xoắn vai chuẩn giải phẫu khi kéo dây mũi + góc ngửa cẳng tay tự nhiên!
		var p_lead := Vector3(-0.78, -0.54, 0.30).lerp(Vector3(-0.82, -0.42, 0.36), front_k).normalized()
		pole_L_cc = Vector3(-0.84, -0.38, 0.38).normalized().lerp(p_lead, _lead_blend).normalized()
		sup_L_cc = lerpf(deg_to_rad(-56.0), lerpf(deg_to_rad(-44.0), deg_to_rad(-52.0), front_k), _lead_blend)
	else:
		_lead_arm_init = false
	if cui_f > 0.01 and _lead_blend < 0.5:
		uL_final = uL_final.lerp(Vector3(-0.24, -0.82, -0.34).normalized(), cui_f * 0.55).normalized()
		fL_final = fL_final.lerp(Vector3(-0.10, -0.44, -0.86).normalized(), cui_f * 0.55).normalized()
	if cc_id > 0 and cc_env > 0.002 and _lead_blend < 0.5:
		var uL_cc := uL_final
		var fL_cc := fL_final
		var clL_cc := clav_L
		var hL_cc := hand_L_eul
		var pL_cc := Vector3(-0.84, -0.38, 0.38)
		var sup_t := deg_to_rad(-56.0)
		match cc_id:
			1: # Chào [4]: giơ tay trái vẫy mượt hướng lòng bàn tay về khán giả
				uL_cc = Vector3(-0.74, 0.46, -0.28).normalized()
				fL_cc = Vector3(-0.16 + cc_wave * 0.32, 0.94, -0.24).normalized()
				pL_cc = Vector3(-0.68, -0.66, 0.32)
				clL_cc = Vector3(0.0, -0.06, -0.18)
				hL_cc = Vector3(0.06, 0.08, cc_wave * 0.16)
				sup_t = deg_to_rad(28.0)
			2: # Mừng [5]: nắm tay trái vung cao 2 nhịp chiến thắng
				uL_cc = Vector3(-0.70, 0.52 + cc_pump * 0.16, -0.28).normalized()
				fL_cc = Vector3(-0.26, 0.90 + cc_pump * 0.06, -0.28).normalized()
				pL_cc = Vector3(-0.68, -0.64, 0.34)
				clL_cc = Vector3(0.0, -0.05, -0.20)
				hL_cc = Vector3(-0.08, 0.05, 0.0)
				sup_t = deg_to_rad(-44.0)
			3: # Lau mồ hôi [6]: đưa mu cổ tay trái quệt ngang đúng giữa trán cách da ~3cm (0 xuyên mũi!)
				uL_cc = Vector3(-0.36, 0.08, -0.92).normalized()
				fL_cc = Vector3(0.84 - cc_sweep * 0.32, 0.36 - absf(cc_sweep) * 0.08, 0.26 - cc_sweep * 0.14).normalized()
				pL_cc = Vector3(-0.78, -0.56, 0.26)
				clL_cc = Vector3(0.0, -0.10, -0.10)
				hL_cc = Vector3(0.08, -0.12, 0.06)
				sup_t = deg_to_rad(-34.0)
			4: # Múa gậy [7]: tay trái mở thế giữ thăng bằng võ cổ truyền Nam Bộ
				uL_cc = Vector3(-0.50 - 0.08 * cc_c1, -0.70, -0.28 + 0.14 * cc_s1).normalized()
				fL_cc = Vector3(-0.30, -0.34, -0.88).normalized()
				pL_cc = Vector3(-0.82, -0.44, 0.36)
				clL_cc = Vector3(0.0, -0.06 * cc_s1, -0.06)
				sup_t = deg_to_rad(-62.0)
			5: # Vuốt cổ bò (gần bò) hoặc Chào lễ (đặt tay trái lịch sự trước ngực)
				if _cu_chi_co_bo:
					uL_cc = Vector3(-0.26, -0.36, -0.88).normalized()
					fL_cc = Vector3(0.06, -0.12 + cc_pat * 0.20, -0.96).normalized()
					pL_cc = Vector3(-0.82, -0.44, 0.36)
					clL_cc = Vector3(0.0, -0.12, -0.06)
					hL_cc = Vector3(-0.16 + cc_pat * 0.12, 0.04, 0.0)
					sup_t = deg_to_rad(-76.0)
				else:
					uL_cc = Vector3(-0.36, -0.78, -0.38).normalized()
					fL_cc = Vector3(0.68, -0.10, -0.66).normalized()
					pL_cc = Vector3(-0.82, -0.42, 0.38)
					clL_cc = Vector3(0.0, -0.08, -0.04)
					hL_cc = Vector3(0.04, 0.06, 0.0)
					sup_t = deg_to_rad(-48.0)
		uL_final = uL_final.lerp(uL_cc, cc_env).normalized()
		fL_final = fL_final.lerp(fL_cc, cc_env).normalized()
		clav_L = clav_L.lerp(clL_cc, cc_env)
		hand_L_eul = hand_L_eul.lerp(hL_cc, cc_env)
		pole_L_cc = Vector3(-0.84, -0.38, 0.38).lerp(pL_cc, cc_env).normalized()
		sup_L_cc = lerpf(deg_to_rad(-56.0), sup_t, cc_env)

	# Tay phải (cầm cây xà-lul): giữ cổ tay thư giãn tự nhiên (wR ~6-18°, 0% chạm kẹp!), chạy nước rút giữ cẳng tay bơm gọn ngang hông/sườn để gậy chĩa tới-lên (0 vung ngang 90°)!
	var fp_k := 1.0 if an_dau_fp else 0.0
	var uR_walk := Vector3(0.24 + mud_flare * 1.05 + 0.05 * bwd_R, -0.90 + 0.06 * absf(arm_wave) + 0.10 * mud_f * move_f, -arm_wave * 0.48 - 0.02)
	var fR_walk := Vector3(0.26 + mud_flare * 0.65 - 0.04 * fwd_R, lerpf(-0.84, -0.52, fwd_R) + 0.42 * mud_f * move_f, -arm_wave * 0.22 - lerpf(0.32, 0.78, fwd_R) - 0.24 * mud_f * move_f)
	var uR_run := Vector3(0.24 + mud_flare * 0.40 + 0.08 * bwd_R, lerpf(-0.88, -0.66, absf(arm_wave)), -arm_wave * 0.66 + 0.06 * bwd_R - 0.04)
	var fR_run := Vector3(0.20 + 0.04 * bwd_R + mud_flare * 0.24, lerpf(-0.46, -0.06, fwd_R) - 0.24 * bwd_R, -0.92 + 0.14 * bwd_R)
	var uR_tp := uR_walk.lerp(uR_run, run_f)
	var fR_tp := fR_walk.lerp(fR_run, run_f)
	if cui_f > 0.01:
		uR_tp = uR_tp.lerp(Vector3(0.28, -0.82, -0.24), cui_f * 0.55)
		fR_tp = fR_tp.lerp(Vector3(0.22, -0.50, -0.80), cui_f * 0.55)
	var uR_fp := Vector3(0.56, -0.02 + sin(_pha_buoc * TAU) * 0.025 * move_f, -0.82 - arm_wave * 0.05)
	var fR_fp := Vector3(-0.58, 0.16 + sin(_pha_buoc * TAU) * 0.03 * move_f, -0.80 - arm_wave * 0.06)
	var uR_carry := uR_tp.lerp(uR_fp, fp_k)
	var fR_carry := fR_tp.lerp(fR_fp, fp_k)
	var aim_idle := Vector3(0.32, 0.04, -0.94).normalized()
	var aim_walk := Vector3(0.30, 0.14 + fwd_R * 0.14 - bwd_R * 0.12, -0.93).normalized()
	var aim_mud := Vector3(0.42, 0.36, -0.83).normalized()
	var aim_run := Vector3(0.28, 0.60 + fwd_R * 0.16 - bwd_R * 0.22, -0.74).normalized()
	var tp_aim := aim_idle.lerp(aim_walk.lerp(aim_mud, mud_f), move_f).lerp(aim_run, run_f).normalized()
	if cui_f > 0.01:
		tp_aim = tp_aim.lerp(Vector3(0.34, 0.34, -0.88).normalized(), cui_f).normalized()
	var fp_aim := Vector3(0.06, 0.54, -0.84).normalized()
	var base_carry_aim := tp_aim.slerp(fp_aim, fp_k)
	# Khi đang dắt bò: tay phải giữ gậy xà-lul chĩa chếch lên-phải nổi bật khỏi bóng lưng (thấy rõ thân tre + mũi sắt ở mọi góc máy!)
	if _lead_blend > 0.005 and not an_dau_fp:
		var uR_lead_c := Vector3(0.32, -0.78, -0.18 - arm_wave * 0.10).normalized()
		var fR_lead_c := Vector3(0.28, -0.22, -0.88 - arm_wave * 0.08).normalized()
		var aim_lead_c := Vector3(0.54, 0.64, -0.55).normalized()
		uR_carry = uR_carry.lerp(uR_lead_c, _lead_blend)
		fR_carry = fR_carry.lerp(fR_lead_c, _lead_blend)
		base_carry_aim = base_carry_aim.slerp(aim_lead_c, _lead_blend).normalized()
	var clav_R := Vector3(0.0, arm_wave * lerpf(0.055, 0.130, run_f), 0.028 * run_f + breath * 1.2 + mud_flare * 0.22 - _land_shock * 0.14)

	var uR_tgt := uR_carry
	var fR_tgt := fR_carry
	var aimR_tgt := base_carry_aim
	var clavR_tgt := clav_R
	var poleR_tgt := Vector3(0.84, -0.38, 0.38).normalized()
	var liftR_tgt := 0.0

	if _danh_dang_chay:
		# Chu kỳ đâm xà-lul đi bộ 3 pha khớp 100% điểm đầu/cuối + bám góc ngắm dọc theo tầm nhìn (nhìn đâu chọc đó!)
		var aim_pitch_y := clampf(cam_pitch_now * 0.78, -0.45, 0.35) if an_dau_fp else clampf(_gaze_pitch * 0.85, -0.35, 0.25)
		var wind_aim := Vector3(0.26, 0.62 + aim_pitch_y * 0.35, -0.73).normalized()
		var rec := _danh_recoil * 0.32
		var thrust_aim := Vector3(0.02, clampf(-0.02 + aim_pitch_y + rec * 0.45, -0.55, 0.48), -0.999).normalized()
		var uR_wind := Vector3(0.40, -0.34, 0.34)
		var fR_wind := Vector3(0.28, 0.22, -0.26)
		# Cánh tay trên hạ-mở ngoài (-0.82), cẳng tay gập thuận bản lề khuỷu vào trong-tới (-0.36, -0.60, -0.71) -> khuỷu gập chuẩn giải phẫu (~128°), cổ tay ~24°, 0° lệch ngắm!
		var uR_thr := Vector3(0.38, clampf(-0.82 + aim_pitch_y * 0.50 + rec * 0.20, -0.92, 0.15), -0.42 + rec)
		var fR_thr := Vector3(-0.36, clampf(-0.60 + aim_pitch_y * 0.68 + rec * 0.25, -0.88, 0.25), -0.71 + rec)
		if strike_u < 0.24:
			var k := strike_u / 0.24
			var ke := k * k * (3.0 - 2.0 * k)
			uR_tgt = uR_carry.lerp(uR_wind, ke)
			fR_tgt = fR_carry.lerp(fR_wind, ke)
			aimR_tgt = base_carry_aim.slerp(wind_aim, ke)
			liftR_tgt = ke * 0.45
		elif strike_u < 0.56:
			var k := (strike_u - 0.24) / 0.32
			var ke := k * k * (3.0 - 2.0 * k)
			uR_tgt = uR_wind.lerp(uR_thr, ke)
			fR_tgt = fR_wind.lerp(fR_thr, ke)
			aimR_tgt = wind_aim.slerp(thrust_aim, ke)
			liftR_tgt = lerpf(0.45, 1.0, ke)
		else:
			var k := (strike_u - 0.56) / 0.44
			var ke := k * k * (3.0 - 2.0 * k)
			uR_tgt = uR_thr.lerp(uR_carry, ke)
			fR_tgt = fR_thr.lerp(fR_carry, ke)
			aimR_tgt = thrust_aim.slerp(base_carry_aim, ke)
			liftR_tgt = 1.0 - ke
		clavR_tgt = clav_R * 0.35
		poleR_tgt = Vector3(0.84, -0.38, 0.38).normalized().lerp(Vector3(0.76, -0.46, 0.44).normalized(), clampf(liftR_tgt, 0.0, 1.0)).normalized()
	else:
		var uR_air := Vector3(0.40 + maxf(-air_vy, 0.0) * 0.12, lerpf(-0.66, -0.80, clampf((air_vy + 1.0) * 0.5, 0.0, 1.0)), lerpf(0.06, -0.18, maxf(air_vy, 0.0)))
		var fR_air := Vector3(0.20, -0.26, -0.92)
		var air_aim := Vector3(0.26, 0.58, -0.77).normalized()
		uR_tgt = uR_carry.lerp(uR_air, _air_blend)
		fR_tgt = fR_carry.lerp(fR_air, _air_blend)
		aimR_tgt = base_carry_aim.slerp(air_aim, _air_blend)
		if cc_id > 0 and cc_env > 0.002 and not an_dau_fp:
			var uR_cc := uR_tgt
			var fR_cc := fR_tgt
			var aim_cc := aimR_tgt
			var clR_cc := clav_R
			var pR_cc := Vector3(0.84, -0.38, 0.38)
			match cc_id:
				1: # Chào [4]: nếu đang dắt bò thì giơ tay phải vẫy xà-lul chếch trời, bình thường hạ gọn lịch sự bên hông!
					if _lead_blend > 0.5:
						uR_cc = Vector3(0.76, 0.28, -0.36).normalized()
						fR_cc = Vector3(0.54 + cc_wave * 0.24, 0.48, -0.66).normalized()
						pR_cc = Vector3(0.72, -0.58, 0.36)
						clR_cc = Vector3(0.0, 0.06, 0.16)
						var sw1 := Vector3(0.28 + cc_wave * 0.26, 0.92, -0.22)
						var pp1 := (sw1 - fR_cc * sw1.dot(fR_cc)).normalized()
						aim_cc = (fR_cc * 0.309 + pp1 * 0.951).normalized()
					else:
						uR_cc = Vector3(0.26, -0.92, -0.05).normalized()
						fR_cc = Vector3(0.22, -0.74, -0.58).normalized()
						aim_cc = Vector3(0.32, 0.10, -0.94).normalized()
				2: # Mừng [5]: giơ cây xà-lul chĩa chéo trời ~62° ăn mừng kiểu vô địch Bảy Núi (0 chắn đầu, cổ tay ~2°!)
					uR_cc = Vector3(0.76, 0.32 + cc_pump * 0.16, -0.38).normalized()
					fR_cc = Vector3(0.56, 0.48 + cc_pump * 0.10, -0.66).normalized()
					pR_cc = Vector3(0.72, -0.58, 0.36)
					clR_cc = Vector3(0.0, 0.05, 0.18)
					var sw2 := Vector3(0.26, 0.94, -0.22)
					var pp2 := (sw2 - fR_cc * sw2.dot(fR_cc)).normalized()
					aim_cc = (fR_cc * 0.309 + pp2 * 0.951).normalized()
				3: # Lau mồ hôi [6]: tay phải thả lỏng cầm gậy thoải mái tách khỏi đùi
					uR_cc = Vector3(0.28, -0.91, -0.06).normalized()
					fR_cc = Vector3(0.22, -0.74, -0.60).normalized()
					aim_cc = Vector3(0.32, 0.08, -0.94).normalized()
				4: # Múa gậy xà-lul [7]: vẽ đường số 8 sắc nét trước thân phải, khóa đúng góc giải phẫu 72° so với cẳng tay!
					uR_cc = Vector3(0.46 + 0.14 * cc_c1, -0.58 + 0.24 * cc_s1, -0.46 - 0.14 * cc_s1).normalized()
					fR_cc = Vector3(0.18 + 0.36 * cc_c1, -0.32 + 0.46 * cc_s1, -0.78).normalized()
					pR_cc = Vector3(0.76, -0.52, 0.38)
					clR_cc = Vector3(0.0, 0.08 * cc_s1, 0.08 + 0.05 * cc_s1)
					var sw4 := Vector3(-0.48 * cc_s1 + 0.16, 0.60 * cc_c1 + 0.34, -0.64)
					var pp4 := sw4 - fR_cc * sw4.dot(fR_cc)
					if pp4.length_squared() < 1e-4:
						pp4 = Vector3.UP
					aim_cc = (fR_cc * 0.309 + pp4.normalized() * 0.951).normalized()
				5: # Vuốt bò / Chào lễ [8]: hạ gọn cây xà-lul sang hông phải an toàn, thân thiện
					uR_cc = Vector3(0.30, -0.90, 0.12).normalized()
					fR_cc = Vector3(0.24, -0.78, -0.54).normalized()
					var sw5 := Vector3(0.40, 0.10, -0.91)
					var pp5 := (sw5 - fR_cc * sw5.dot(fR_cc)).normalized()
					aim_cc = (fR_cc * 0.309 + pp5 * 0.951).normalized()
			uR_tgt = uR_tgt.lerp(uR_cc, cc_env).normalized()
			fR_tgt = fR_tgt.lerp(fR_cc, cc_env).normalized()
			aimR_tgt = aimR_tgt.slerp(aim_cc, cc_env).normalized()
			clavR_tgt = clavR_tgt.lerp(clR_cc, cc_env)
			poleR_tgt = Vector3(0.84, -0.38, 0.38).lerp(pR_cc, cc_env).normalized()

	# Lọc quán tính liên tục cho CẢ 2 cánh tay (xóa hoàn toàn giật vai 126° khi ngắt cử chỉ -> vung xà-lul hoặc đổi trạng thái đột ngột!)
	var poleL_tgt := pole_L_cc if pole_L_cc.length_squared() > 1e-4 else Vector3(-0.84, -0.38, 0.38).normalized()
	var supL_tgt := sup_L_cc if absf(sup_L_cc) < 50.0 else deg_to_rad(-56.0)
	if not _arm_cur_init or sdt <= 0.0:
		_uL_cur = uL_final.normalized(); _fL_cur = fL_final.normalized()
		_uR_cur = uR_tgt.normalized(); _fR_cur = fR_tgt.normalized()
		_aimR_cur = aimR_tgt.normalized()
		_poleL_cur = poleL_tgt; _poleR_cur = poleR_tgt
		_clavL_cur = clav_L; _clavR_cur = clavR_tgt
		_supL_cur = supL_tgt
		_arm_cur_init = true
	else:
		var k_arm_L := 1.0 - exp(-sdt * 18.0)
		var k_arm_R := 1.0 - exp(-sdt * (19.0 if _danh_dang_chay else 18.0))
		_uL_cur = _uL_cur.lerp(uL_final.normalized(), k_arm_L).normalized()
		_fL_cur = _fL_cur.lerp(fL_final.normalized(), k_arm_L).normalized()
		_poleL_cur = _poleL_cur.lerp(poleL_tgt, k_arm_L).normalized()
		_clavL_cur = _clavL_cur.lerp(clav_L, k_arm_L)
		_supL_cur = lerpf(_supL_cur, supL_tgt, k_arm_L)
		_uR_cur = _uR_cur.lerp(uR_tgt.normalized(), k_arm_R).normalized()
		_fR_cur = _fR_cur.lerp(fR_tgt.normalized(), k_arm_R).normalized()
		_aimR_cur = _aimR_cur.lerp(aimR_tgt.normalized(), k_arm_R).normalized()
		_poleR_cur = _poleR_cur.lerp(poleR_tgt, k_arm_R).normalized()
		_clavR_cur = _clavR_cur.lerp(clavR_tgt, k_arm_R)
	_dat_canh_tay(-1.0, _uL_cur, _fL_cur, q_chest_w, hand_L_eul, Vector3.ZERO, 0.0, _clavL_cur, _poleL_cur, _supL_cur, sdt)
	_dat_canh_tay(1.0, _uR_cur, _fR_cur, q_chest_w, Vector3.ZERO, _aimR_cur, liftR_tgt, _clavR_cur, _poleR_cur, 999.0, sdt)

	# 7) 12 xương khăn rằn chạy SpringBoneSimulator3D C++ gốc (gió chạy 3D + quán tính xoay/rơi/vung gậy + 4 collider ngực/cổ/đầu 0% xuyên!)
	if _spring_khan != null:
		var spd_k := clampf(toc_do_ngang / TOC_DO_CHAY, 0.0, 1.15)
		var local_v := (global_basis.inverse() * van_toc) if is_inside_tree() else van_toc
		var wind_str := clampf(0.46 + 0.98 * spd_k + clampf(-van_toc.y / 8.0, 0.0, 0.45), 0.42, 1.72)
		var lat_inert := clampf(-local_v.x * 0.10 - _turn_yaw_rate * 0.11 - (strike_twist + cc_twist) * 0.45, -0.68, 0.68)
		var fall_lift := clampf(-van_toc.y / 6.2, -0.22, 0.58)
		var gust_x := sin(_t * (2.6 + 9.5 * spd_k)) * (0.06 + 0.20 * spd_k)
		var gust_y := cos(_t * (2.1 + 7.8 * spd_k)) * (0.04 + 0.16 * spd_k) + _land_shock * 0.35
		var sk_basis := skel.global_transform.basis if is_inside_tree() else Basis.IDENTITY
		for ci in 4:
			var is_neck := ci >= 2
			var side_s := -1.0 if (ci % 2 == 0) else 1.0
			var ph := float(ci) * 1.35
			var gx := (lat_inert * 0.42 + side_s * 0.14 if not is_neck else lat_inert * 0.50 + side_s * (0.36 + 0.28 * spd_k)) + gust_x * (0.45 if not is_neck else 0.65) * cos(ph)
			var gy := (-0.50 + 0.14 * spd_k + fall_lift * 0.60 if not is_neck else -0.88 + 0.08 * spd_k + fall_lift * 0.30) + gust_y * sin(ph + 0.8)
			var gz := (0.76 + 0.54 * spd_k + clampf(-local_v.z * 0.06, -0.15, 0.35)) if not is_neck else (-0.24 + 0.06 * spd_k)
			var local_dir := Vector3(gx, gy, gz).normalized()
			_spring_khan.set_gravity_direction(ci, (sk_basis * local_dir).normalized())
			_spring_khan.set_gravity(ci, wind_str * (0.88 if not is_neck else 0.58))

	# 8) Chớp mắt bất đối xứng (L dẫn R 18ms) + khóa đối kháng cơ mặt + dirty-check > 0.004 cho 8 GPU FACS blend shapes!
	if mesh_mi != null:
		var blink_l := 0.0
		var blink_r := 0.0
		if _blink_t >= 0.0:
			_blink_t += sdt
			if _blink_t < 0.065:
				blink_l = _blink_t / 0.065
			elif _blink_t < 0.185:
				blink_l = 1.0 - (_blink_t - 0.065) / 0.12
			var tr := _blink_t - 0.018
			if tr > 0.0 and tr < 0.065:
				blink_r = tr / 0.065
			elif tr >= 0.065 and tr < 0.185:
				blink_r = 1.0 - (tr - 0.065) / 0.12
			if _blink_t >= 0.21:
				_blink_t = -1.0
				_blink_timer = 2.6 + fposmod(absf(sin(_t * 13.7)) * 9.0, 2.8)
		else:
			_blink_timer -= sdt
			if _blink_timer <= 0.0:
				_blink_t = 0.0
		var shout_v := sin(strike_u * PI) * 0.85 if _danh_dang_chay else 0.0
		var fatigue_v := clampf((1.0 - the_luc) * 0.85, 0.0, 0.85)
		var breath_v := clampf((0.5 + 0.5 * sin(_t * (2.6 + 4.8 * fatigue_v + 2.2 * run_f))) * (0.12 + 0.55 * fatigue_v + 0.25 * run_f), 0.0, 0.90)
		var brow_v := clampf(lerpf(0.10, 0.58, run_f) + shout_v * 0.42 + maxf(_land_shock, 0.0) * 0.35 + dash_k * 0.36 + cui_f * 0.24, 0.0, 0.95)
		var grit_v := clampf(run_f * 0.34 + fatigue_v * 0.55 + (0.18 if dang_loi_bun and move_f > 0.3 else 0.0) + maxf(_land_shock, 0.0) * 0.55 + dash_k * 0.34, 0.0, 0.90) * (1.0 - shout_v * 0.55)
		var max_bl := maxf(blink_l, blink_r)
		var squint_v := clampf(run_f * 0.42 + _air_blend * 0.22 + maxf(_land_shock, 0.0) * 0.30 + dash_k * 0.26, 0.0, 0.75) * (1.0 - max_bl * 0.85)
		var smirk_v := lerpf(0.24, 0.04, run_f) * (1.0 - shout_v) * (1.0 - fatigue_v * 0.7) * (1.0 - clampf(_land_shock * 1.8, 0.0, 1.0)) * (1.0 - dash_k * 0.9)
		if cc_id > 0 and cc_env > 0.002:
			match cc_id:
				1: # Chào: nụ cười rạng rỡ, lông mày thoải mái
					smirk_v = lerpf(smirk_v, 0.86, cc_env)
					brow_v *= (1.0 - 0.85 * cc_env)
					squint_v = lerpf(squint_v, 0.18, cc_env) * (1.0 - max_bl * 0.85)
				2: # Mừng chiến thắng: hô vang + cười tươi phấn khích
					shout_v = maxf(shout_v, (0.50 + 0.18 * maxf(cc_pump, 0.0)) * cc_env)
					smirk_v = lerpf(smirk_v, 0.44, cc_env)
					squint_v = lerpf(squint_v, 0.26, cc_env) * (1.0 - max_bl * 0.85)
					brow_v = lerpf(brow_v, 0.18, cc_env)
				3: # Lau mồ hôi: nheo mắt tránh nắng + thở phào nhẹ nhõm
					breath_v = maxf(breath_v, 0.82 * cc_env)
					squint_v = lerpf(squint_v, 0.46, cc_env) * (1.0 - max_bl * 0.85)
					smirk_v = lerpf(smirk_v, 0.30, cc_env)
					brow_v = lerpf(brow_v, 0.22, cc_env)
				4: # Múa gậy xà-lul: ánh mắt sắc bén, quyết liệt chuẩn nài bò
					brow_v = maxf(brow_v, 0.88 * cc_env)
					grit_v = maxf(grit_v, 0.38 * cc_env)
					squint_v = lerpf(squint_v, 0.30, cc_env) * (1.0 - max_bl * 0.85)
					smirk_v = lerpf(smirk_v, 0.14, cc_env)
				5: # Vuốt bò / Chào lễ: nụ cười hiền hòa, trìu mến
					smirk_v = lerpf(smirk_v, 0.86 if _cu_chi_co_bo else 0.56, cc_env)
					brow_v *= (1.0 - 0.90 * cc_env)
					squint_v = lerpf(squint_v, 0.22, cc_env) * (1.0 - max_bl * 0.85)
		var mouth_sum := grit_v + shout_v + smirk_v + breath_v * 0.40
		if mouth_sum > 1.05:
			var ms := 1.05 / mouth_sum
			grit_v *= ms; shout_v *= ms; smirk_v *= ms; breath_v *= ms
		_bs_vals[0] = clampf(blink_l, 0.0, 1.0); _bs_vals[1] = clampf(blink_r, 0.0, 1.0)
		_bs_vals[2] = brow_v; _bs_vals[3] = grit_v; _bs_vals[4] = shout_v
		_bs_vals[5] = squint_v; _bs_vals[6] = smirk_v; _bs_vals[7] = breath_v
		if not an_dau_fp:
			for bsi in 8:
				var bidx := _bs_ids[bsi]
				var bv := _bs_vals[bsi]
				if bidx >= 0 and absf(bv - _bs_last[bsi]) > 0.004:
					_bs_last[bsi] = bv
					mesh_mi.set_blend_shape_value(bidx, bv)
	var fp_i := 1 if an_dau_fp else 0
	if _id_head >= 0 and fp_i != _last_fp_hide:
		_last_fp_hide = fp_i
		skel.set_bone_pose_scale(_id_head, Vector3(0.001, 0.001, 0.001) if an_dau_fp else Vector3.ONE)
