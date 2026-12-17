extends Node3D
## Khu Chuồng Bò Đua Chuẩn Miền Tây – An Giang (sống động thời gian thực 100%):
## - Kiến trúc chuồng 3 gian mái lá dừa nước PBR, máng cỏ voi, bể nước, 2 lu nước, cây rơm, bàn trà, võng dù, xe máy & giá gác ách/bừa.
## - 2 con bò thật (BoDua 41 xương) nghỉ & gặm cỏ trong gian chuồng (nhai lại jaw, vẫy tai, quất đuôi).
## - 1 đôi bò đua trắng Khmer chuẩn bị xuất trận + Nài bò dẫn dắt (36 xương) + Phụ tá buộc ách/bừa (36 xương)
##   diễn hoạt liên hoàn 3 pha thật:
##     Pha 0 [0..1]: Vuốt cổ chăm bò trong sân chuồng, phụ tá khiêng ách gỗ lại gần.
##     Pha 1 [1..2]: Hạ ách gỗ cong khớp lên gáy/u vai 2 con bò & buộc chốt cán cày bừa gỗ.
##     Pha 2 [2..3]: Nài bước đi kéo dây mũi dắt đôi bò đeo ách kéo bừa ra sân đua Sene Dolta!

const XomAG := preload("res://thu_tuc/xom_an_giang.gd")
const KT := preload("res://thu_tuc/kien_truc.gd")
const BoDuaScript := preload("res://thu_tuc/bo_dua.gd")
const DoiBo := preload("res://thu_tuc/doi_bo.gd")
const NapMesh := preload("res://thu_tuc/nap_mesh.gd")

const OX_HALF := 0.66
const BUA_GAP := 2.55
const OX_STAGE_Z := 5.95
const ROPE_SLACK_LEN := 1.65    ## m: dưới ngưỡng này dây mũi chùng tự nhiên, lực kéo = 0
const ROPE_MAX_LEN := 3.10      ## m: ngưỡng căng tối đa kéo níu người dắt lại (không dãn cao su!)
const LEAD_MAX_SPD := 3.65      ## m/s: tốc độ dắt nhanh tối đa của đôi bò kéo bừa (~13 km/h)
const LEAD_MAX_YAW_RATE := 1.08 ## rad/s: tốc độ chuyển hướng thực của đôi bò ~1 tấn dưới ách gỗ
const BUA_MAX_JACKKNIFE := 0.80 ## rad (~46°): giới hạn góc gập cán bừa để thanh kéo không xuyên đùi bò

var che_do_cutscene := false    ## true = Cutscene điều khiển pha chính xác; false = tự tuần hoàn sống động ở Menu/Demo!
var che_do_nhe := false         ## true khi đang đua xa >55m -> tạm dừng tính toán IK chuồng để giữ 100% FPS đua!
var pha_hien_tai := 0.0         ## 0..3 (0..1 chăm bò, 1..2 đeo ách móc bừa, 2..3 dắt bò ra sân)
var lay_cao_dat: Callable       ## callback(wx, wz) -> cao độ mặt đất thật để chân người/bò/bừa KHÔNG BAO GIỜ lún đất!

# Trạng thái vật lý dắt bò tương tác (người chơi cầm dây mũi dắt trực tiếp từ Chuồng Bò qua dốc bờ đê xuống lòng sân đua!)
var dang_duoc_dat := false
var da_tach_khoi_chuong := false
var bo_da_an_len_san := false
var da_vao_san_dua_flag := false
var _lead_initialized := false
var _nguoi_dat: Node3D = null
var _san_dua_ref: Node3D = null
var _lead_pos_w := Vector3.ZERO
var _lead_vel_xz := Vector2.ZERO
var _lead_yaw := 0.0
var _lead_yaw_v := 0.0
var _lead_bua_pos_w := Vector3.ZERO
var _lead_bua_yaw := 0.0
var _lead_bua_slip := 0.0
var _lead_rope_tension := 0.0
var _lead_rope_pull_w := Vector3.ZERO
var _lead_mud_level := 0.42
var _lead_mud_timer := 0.0
var _lead_ox_z_off := PackedFloat32Array([0.0, 0.0])
var _lead_ox_zv := PackedFloat32Array([0.0, 0.0])
var _lead_walk_dist := 0.0
var _lead_prev_spd := 0.0
var _lead_pitch_L := 0.0
var _lead_roll_L := 0.0
var _lead_pitch_R := 0.0
var _lead_roll_R := 0.0
var _lead_bua_pitch := 0.0
var _lead_bua_roll := 0.0
var _day_mi: MeshInstance3D = null
var _t := 0.0
var _walk_phase := 0.0
var _idle_tick := 0
var _eat_n1_id := -1
var _eat_hd_id := -1

# 3 con bò nghỉ/ăn/buộc cọc + 1 bê con vàng miền Tây đáng yêu + 2 con bò đua trắng chuẩn bị ra sân!
var _bo_an_co: Node3D
var _bo_nghi: Node3D
var _bo_vang_buoc: Node3D
var _be_con: Node3D
var _bo_L: Node3D
var _bo_R: Node3D

# Nài dắt bò + Phụ tá buộc ách/bừa + Ông Hai chủ bò tiếp trà (MakeHuman 36 xương dùng chung PBR!)
var _nai_dat: Node3D
var _nai_dat_skel: Skeleton3D
var _nai_dat_mi: MeshInstance3D
var _phu_ta: Node3D
var _phu_ta_skel: Skeleton3D
var _phu_ta_mi: MeshInstance3D
var _ong_hai: Node3D
var _ong_hai_skel: Skeleton3D

# Đàn gà ta thả vườn (5 con đi mổ thóc sống động quanh cây rơm & sân chuồng)
var _ga_nodes: Array = []
var _ga_cfg: Array = [] # [base_pos, radius, speed, phase, is_rooster]

# Ách gỗ cong 3D, Cái Bừa gỗ, Thanh cán bừa, Dây thừng đay lò xo & hiệu ứng khói bếp + bụi móng!
var _ach_dong: Node3D
var _bua_dong: Node3D
var _can_bua: MeshInstance3D
var _day_mesh: ImmediateMesh
var _mat_day: StandardMaterial3D
var _gay_xa_lul: Node3D
var _vfx_khoi_bep: GPUParticles3D
var _vfx_bui_chan: GPUParticles3D
var _rope_sag := 0.14
var _rope_sag_v := 0.0
var _rope_sway := 0.0
var _rope_sway_v := 0.0
var _cb_char_mis: Array[MeshInstance3D] = []
var _cb_human_mis: Array[MeshInstance3D] = []
var _cb_hero_ox_mis: Array[MeshInstance3D] = []
var _cb_xe_mis: Array[MeshInstance3D] = []
var _chuong_mi: MeshInstance3D = null
var _chuong_bong: MeshInstance3D = null
var _den_hien: OmniLight3D = null
var _rest_bulls: Array[Node3D] = []
var _nai_hand_L_id := -1
var _pt_hand_L_id := -1
var _pt_hand_R_id := -1
var _nai_prev_rots: Array[Quaternion] = []
var _nai_prev_hips := Vector3.ZERO
var _pt_prev_rots: Array[Quaternion] = []
var _pt_prev_hips := Vector3.ZERO
var _la_mobile := false


func _ready() -> void:
	_la_mobile = OS.has_feature("mobile") or OS.get_name() == "Android" or str(RenderingServer.get_current_rendering_method()) in ["mobile", "gl_compatibility"]
	# Chạy _physics_process sau NguoiChoiDiBo (priority 0) -> đọc đúng vị trí hand_L cùng khung (0.0mm trễ dây mũi!)
	process_physics_priority = 10
	for mi_i in 8:
		var sm: ShaderMaterial = XomAG.mat_chuong_mien_tay(mi_i)
		sm.set_shader_parameter("chuong_origin", global_position)
		sm.set_shader_parameter("chuong_yaw", global_rotation.y)
	for sm_s: ShaderMaterial in [XomAG.mat_chuong_san_dat_dac(), XomAG.mat_chuong_san_dat_kho()]:
		sm_s.set_shader_parameter("chuong_origin", global_position)
		sm_s.set_shader_parameter("chuong_yaw", global_rotation.y)
	_tao_kien_truc_va_dao_cu()
	_tao_bo_va_nguoi()
	ap_dung_pha(0.45, 0.016)


func _tao_kien_truc_va_dao_cu() -> void:
	# 1) Chuồng bò 3 gian chuẩn Miền Tây đa vật liệu PBR phong hóa (7 surfaces) + 1-DC Shadow Proxy auto-LOD!
	var chuong := MeshInstance3D.new()
	chuong.mesh = XomAG.chuong_bo_chuan_mien_tay()
	chuong.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _la_mobile:
		chuong.lod_bias = 0.52
	add_child(chuong)
	_chuong_mi = chuong

	var chuong_bong := MeshInstance3D.new()
	chuong_bong.name = "ChuongBoShadowProxy"
	chuong_bong.mesh = XomAG.chuong_bo_bong_proxy()
	chuong_bong.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	chuong_bong.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if _la_mobile:
		chuong_bong.visibility_range_end = 46.0
		chuong_bong.visibility_range_end_margin = 6.0
		chuong_bong.lod_bias = 0.20
	add_child(chuong_bong)
	_chuong_bong = chuong_bong

	# 5 hộp Occluder lùi gọn tuyệt đối bên trong lõi mái lá dốc, vách hậu chuồng & lõi cây rơm đặc (0 cắt pixel -> loại bỏ sân đua/cây/lúa khuất sau chuồng!)
	for occ_cfg in [
		[Vector3(0.0, 3.10, 1.55), Vector3(11.8, 0.14, 3.00), Vector3(0.45, 0.0, 0.0)],
		[Vector3(0.0, 3.06, -1.52), Vector3(11.8, 0.14, 2.95), Vector3(-0.46, 0.0, 0.0)],
		[Vector3(-7.3, 1.15, -1.4), Vector3(1.50, 1.35, 1.50), Vector3.ZERO],
		[Vector3(0.0, 1.10, -2.55), Vector3(10.8, 1.85, 0.16), Vector3.ZERO],
		[Vector3(-5.55, 1.10, -0.45), Vector3(0.16, 1.80, 4.00), Vector3.ZERO],
	]:
		var oi := OccluderInstance3D.new()
		var bo := BoxOccluder3D.new()
		bo.size = occ_cfg[1]
		oi.occluder = bo
		oi.position = occ_cfg[0]
		oi.rotation = occ_cfg[2]
		add_child(oi)

	var san_dat := _tao_san_dat_go_ghe()
	add_child(san_dat)
	var co_dai := _tao_co_dai_san()
	co_dai.visibility_range_end = 58.0
	co_dai.visibility_range_end_margin = 8.0
	add_child(co_dai)

	# 2) Tấm bảng gỗ xẻ thô 3 tấm cũ phong hóa treo dây thép rỉ THOÁNG HẲN PHÍA NGOÀI & DƯỚI MÉP MÁI HIÊN (z=3.86, y=2.16 -> 100% RÕ CHỮ, 0 BAO GIỜ BỊ LÁ CHE!)
	var bang_goc := _tao_bang_ten_go_cu()
	bang_goc.position = Vector3(0.0, 2.16, 3.86)
	bang_goc.rotation = Vector3(0.02, 0.0, -0.010)
	add_child(bang_goc)

	var lbl := Label3D.new()
	lbl.text = "Chuồng Bò 8 Núi · Tỉnh Mèo"
	lbl.font = load("res://assets/ui/fonts/Charm-Bold.ttf")
	lbl.font_size = 54
	lbl.pixel_size = 0.0046
	lbl.modulate = Color(0.98, 0.86, 0.38)
	lbl.outline_modulate = Color(0.07, 0.035, 0.015)
	lbl.outline_size = 15
	lbl.position = Vector3(0.0, 0.0, 0.048)
	lbl.visibility_range_end = 52.0
	lbl.visibility_range_end_margin = 6.0
	bang_goc.add_child(lbl)

	# 3) Giá dự phòng & ách gỗ đẽo tay nhẵn bóng mồ hôi (dùng brown_planks_04 vân mịn -> 0 bị khía sâu vỏ cây trên ách bò!)
	var m_ach := KT.ach()
	var m_bua := KT.bua()
	var mat_ach_go := StandardMaterial3D.new()
	mat_ach_go.albedo_color = Color(0.42, 0.27, 0.15)
	mat_ach_go.albedo_texture = load("res://thu_tuc/pbr/brown_planks_04/diff.jpg")
	mat_ach_go.normal_enabled = true
	mat_ach_go.normal_texture = load("res://thu_tuc/pbr/brown_planks_04/nor.jpg")
	mat_ach_go.normal_scale = 0.42
	mat_ach_go.roughness_texture = load("res://thu_tuc/pbr/brown_planks_04/rough.jpg")
	mat_ach_go.roughness = 0.72
	mat_ach_go.uv1_triplanar = true
	mat_ach_go.uv1_scale = Vector3(0.65, 0.65, 0.65)

	for az: float in [3.15, 3.80]:
		var a_sp := MeshInstance3D.new()
		a_sp.mesh = m_ach
		a_sp.set_surface_override_material(0, mat_ach_go)
		a_sp.position = Vector3(-5.1, 0.34, az)
		a_sp.rotation = Vector3(0.0, PI * 0.5, 0.18)
		add_child(a_sp)

	var mm_bua := MultiMesh.new()
	mm_bua.transform_format = MultiMesh.TRANSFORM_3D
	mm_bua.mesh = m_bua
	mm_bua.instance_count = 2
	mm_bua.set_instance_transform(0, Transform3D(Basis.from_euler(Vector3(-1.12, -0.35, 0.0)), Vector3(6.45, 0.42, 0.85)))
	mm_bua.set_instance_transform(1, Transform3D(Basis.from_euler(Vector3(-1.18, PI * 0.5 + 0.15, 0.0)), Vector3(-5.85, 0.38, 1.40)))
	var bua_sp := MultiMeshInstance3D.new()
	bua_sp.name = "BuaDuPhong"
	bua_sp.multimesh = mm_bua
	bua_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bua_sp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(bua_sp)

	# 4) 2 chiếc xe máy nông thôn bám bụi đậu gọn thoáng 2 bên sân (bám đúng cao độ sân đất gồ ghề -> 0 lún bánh lốp!)
	var xm := MeshInstance3D.new()
	xm.mesh = XomAG.xe_may_mien_tay(Color(0.48, 0.14, 0.11))
	xm.position = Vector3(8.75, _y_dat_local(8.75, 5.20) + 0.04, 5.20)
	xm.rotation.y = -0.65
	if _la_mobile:
		xm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(xm)
	_cb_xe_mis.append(xm)

	var xm_l := MeshInstance3D.new()
	xm_l.mesh = XomAG.xe_may_mien_tay(Color(0.16, 0.30, 0.44))
	xm_l.position = Vector3(-6.85, _y_dat_local(-6.85, 5.15) + 0.04, 5.15)
	xm_l.rotation.y = 0.62
	if _la_mobile:
		xm_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(xm_l)
	_cb_xe_mis.append(xm_l)
	# Bó cỏ voi xanh ô-liu rũ cong 2 đầu cột dây buộc ngang yên sau xe máy (44 lá mảnh tự nhiên!)
	var co_xe := _tao_bo_co_xe_may()
	co_xe.position = Vector3(0.0, 0.86, -0.45)
	co_xe.visibility_range_end = 56.0
	co_xe.visibility_range_end_margin = 8.0
	xm_l.add_child(co_xe)

	# Đèn lồng ấm áp rọi nhẹ mái hiên & bảng tên (shadow OFF -> hầu như 0 tốn GPU!)
	var den_hien := OmniLight3D.new()
	den_hien.light_color = Color(1.0, 0.72, 0.34)
	den_hien.light_energy = 1.45
	den_hien.omni_range = 7.2
	den_hien.omni_attenuation = 1.4
	den_hien.shadow_enabled = false
	den_hien.position = Vector3(0.0, 2.15, 3.85)
	add_child(den_hien)
	_den_hien = den_hien

	# Làn khói bếp củi mảnh dịu bay tản tự nhiên (không làm đục nền, không rớt FPS khi soi cận góc Bếp Cám!)
	_vfx_khoi_bep = _tao_hat_mem(12, 3.1, Color(0.76, 0.74, 0.70, 0.085), 0.14, 0.48, Vector3(0.08, 0.34, 0.05))
	_vfx_khoi_bep.position = Vector3(6.65, 0.78, 3.55)
	add_child(_vfx_khoi_bep)

	_vfx_bui_chan = _tao_hat_mem(20, 1.05, Color(0.66, 0.54, 0.38, 0.15), 0.12, 0.36, Vector3(0.0, 0.22, -0.45))
	_vfx_bui_chan.position = Vector3(0.0, 0.10, 3.0)
	_vfx_bui_chan.emitting = false
	add_child(_vfx_bui_chan)

	# 2 bụi chuối sứ PBR thật (dùng chung mesh `chuoi` + shader tàu lá chuối rách gió la_chuoi.gdshader -> siêu thật & nhẹ!)
	var mat_than_ch := StandardMaterial3D.new()
	mat_than_ch.vertex_color_use_as_albedo = true
	mat_than_ch.albedo_texture = load("res://thu_tuc/pbr/bark_brown_02/diff.jpg")
	mat_than_ch.normal_enabled = true
	mat_than_ch.normal_texture = load("res://thu_tuc/pbr/bark_brown_02/nor.jpg")
	mat_than_ch.roughness = 0.86
	mat_than_ch.uv1_triplanar = true
	var mat_la_ch := NapMesh.shader_mat("res://thu_tuc/shaders/la_chuoi.gdshader", {"gio": 1.0})
	var m_chuoi_pbr := NapMesh.tao("chuoi", [mat_than_ch, mat_la_ch], true)
	var mm_ch := MultiMesh.new()
	mm_ch.transform_format = MultiMesh.TRANSFORM_3D
	mm_ch.mesh = m_chuoi_pbr
	mm_ch.instance_count = 2
	mm_ch.set_instance_transform(0, Transform3D(Basis(Vector3.UP, 0.4).scaled(Vector3.ONE * 1.05), Vector3(-9.1, -0.05, -1.6)))
	mm_ch.set_instance_transform(1, Transform3D(Basis(Vector3.UP, -0.6).scaled(Vector3.ONE * 1.08), Vector3(9.65, -0.05, -0.95)))
	var mmi_ch := MultiMeshInstance3D.new()
	mmi_ch.name = "BuiChuoiChuong"
	mmi_ch.multimesh = mm_ch
	mmi_ch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi_ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi_ch)

	# Đàn 5 con gà ta thả vườn (dời gà #2 sang x=-4.05, z=6.65 tránh hẳn cái cày cổ truyền!)
	var ga_defs := [
		[Vector3(-6.15, 0.02, 3.55), 0.55, 0.45, 0.2, true, Color(0.68, 0.24, 0.10)],
		[Vector3(-4.05, 0.02, 6.65), 0.42, 0.55, 1.6, false, Color(0.76, 0.56, 0.30)],
		[Vector3(3.15, 0.02, 5.55), 0.55, 0.48, 3.1, false, Color(0.88, 0.84, 0.74)],
		[Vector3(5.85, 0.02, 5.15), 0.48, 0.52, 4.4, false, Color(0.48, 0.32, 0.18)],
		[Vector3(-2.65, 0.02, 6.45), 0.48, 0.50, 5.2, false, Color(0.72, 0.46, 0.22)],
	]
	for gd_i in ga_defs.size():
		var gd: Array = ga_defs[gd_i]
		var gn := _tao_con_ga(bool(gd[4]), gd[5])
		for ch in gn.get_children():
			if ch is GeometryInstance3D:
				# Đàn gà đã có bóng tiếp đất BongTiepDatGa mềm -> bỏ directional shadow draw thừa (giảm 10 shadow draws ở chuồng!)
				ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ch.visibility_range_end = 52.0
				ch.visibility_range_end_margin = 8.0
		add_child(gn)
		_ga_nodes.append(gn)
		_ga_cfg.append(gd)

	# 5) Ách gỗ cong động + Cái bừa gỗ động + Thanh cán bừa chắc khoẻ + Dây thừng đay sáng rõ!
	_ach_dong = Node3D.new()
	add_child(_ach_dong)
	var ach_mi := MeshInstance3D.new()
	ach_mi.mesh = m_ach
	ach_mi.set_surface_override_material(0, mat_ach_go)
	ach_mi.position = Vector3(0.0, -1.24, 0.0)
	_ach_dong.add_child(ach_mi)

	_bua_dong = Node3D.new()
	add_child(_bua_dong)
	var bua_mi := MeshInstance3D.new()
	bua_mi.mesh = m_bua
	_bua_dong.add_child(bua_mi)

	_can_bua = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.042
	cm.bottom_radius = 0.048
	cm.height = 1.0
	cm.radial_segments = 10
	cm.material = mat_ach_go
	_can_bua.mesh = cm
	add_child(_can_bua)

	_mat_day = StandardMaterial3D.new()
	_mat_day.albedo_color = Color(0.92, 0.85, 0.70)
	_mat_day.albedo_texture = load("res://assets/bo/tex/bo_day_alb.png")
	_mat_day.normal_enabled = true
	_mat_day.normal_texture = load("res://assets/bo/tex/bo_day_nor.png")
	_mat_day.normal_scale = 1.15
	_mat_day.roughness = 0.90
	_mat_day.metallic_specular = 0.18
	_mat_day.cull_mode = BaseMaterial3D.CULL_BACK
	_day_mesh = ImmediateMesh.new()
	_day_mi = MeshInstance3D.new()
	_day_mi.mesh = _day_mesh
	_day_mi.material_override = _mat_day
	_day_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_day_mi.visibility_range_end = 58.0
	_day_mi.visibility_range_end_margin = 8.0
	_day_mi.extra_cull_margin = 4.0
	_day_mi.ignore_occlusion_culling = true
	add_child(_day_mi)


func _tao_bo_va_nguoi() -> void:
	# 1) 2 con bò thật (BoDua 41 xương) đang nghỉ & gặm cỏ trong gian chuồng 1 & 2 (external_step=true trước add_child -> không chạy trùng 60Hz!)
	_bo_an_co = BoDuaScript.new()
	_bo_an_co.external_step = true
	_bo_an_co.mau_long = Color(0.58, 0.35, 0.16)
	_bo_an_co.mau_yem = Color(0.76, 0.12, 0.08)
	_bo_an_co.toc_do = 0.0
	_bo_an_co.lech_pha = 0.12
	_bo_an_co.position = Vector3(-3.55, 0.14, -0.55)
	_bo_an_co.rotation.y = 0.08 # quay mũi (-Z) sát máng cỏ voi xanh tươi!
	add_child(_bo_an_co)

	_bo_nghi = BoDuaScript.new()
	_bo_nghi.external_step = true
	_bo_nghi.mau_long = Color(0.68, 0.58, 0.44)
	_bo_nghi.mau_yem = Color(0.84, 0.62, 0.10)
	_bo_nghi.toc_do = 0.0
	_bo_nghi.lech_pha = 0.64
	_bo_nghi.position = Vector3(0.0, 0.14, 0.05)
	_bo_nghi.rotation.y = PI + 0.20 # quay đầu nhìn ra sân chuồng
	add_child(_bo_nghi)

	# 1b) Con bò vàng Bảy Núi thứ 3 đứng lùi thoáng sau cọc buộc (0.8m cách thanh rào -> 0 xuyên cổ, 0 chạm xe máy!)
	_bo_vang_buoc = BoDuaScript.new()
	_bo_vang_buoc.external_step = true
	_bo_vang_buoc.mau_long = Color(0.72, 0.46, 0.20)
	_bo_vang_buoc.mau_yem = Color(0.80, 0.12, 0.08)
	_bo_vang_buoc.toc_do = 0.0
	_bo_vang_buoc.lech_pha = 0.35
	_bo_vang_buoc.position = Vector3(-4.20, 0.04, 3.25)
	_bo_vang_buoc.rotation.y = PI - 0.32
	add_child(_bo_vang_buoc)

	# 1c) Chú bê con vàng miền Tây (0.56x, 41 xương sống động) đứng thoáng hẳn trên sân nắng trước chậu hoa & thanh rào!
	_be_con = BoDuaScript.new()
	_be_con.external_step = true
	_be_con.mau_long = Color(0.78, 0.56, 0.28)
	_be_con.mau_yem = Color(0.92, 0.72, 0.14)
	_be_con.toc_do = 0.0
	_be_con.lech_pha = 0.78
	_be_con.scale = Vector3(0.56, 0.56, 0.56)
	_be_con.position = Vector3(-2.60, 0.04, 4.35)
	_be_con.rotation.y = PI - 0.18
	add_child(_be_con)

	# 2) Đôi bò đua trắng Khmer chuẩn bị đeo ách & dắt ra sân đua (quay mũi về +Z ra sân!)
	_bo_L = BoDuaScript.new()
	_bo_L.external_step = true
	_bo_L.mau_long = Color(0.68, 0.62, 0.52)
	_bo_L.mau_yem = Color(0.84, 0.62, 0.10)
	_bo_L.toc_do = 0.0
	_bo_L.lech_pha = 0.0
	_bo_L.rotation.y = PI
	add_child(_bo_L)

	_bo_R = BoDuaScript.new()
	_bo_R.external_step = true
	_bo_R.mau_long = Color(0.60, 0.54, 0.45)
	_bo_R.mau_yem = Color(0.84, 0.62, 0.10)
	_bo_R.toc_do = 0.0
	_bo_R.lech_pha = 0.42
	_bo_R.rotation.y = PI
	add_child(_bo_R)

	# Bò ở sân đất chuồng bám bùn/sình khô rõ nét quanh móng & cổ chân dưới 25cm; giữ tắt shadow & 60Hz IK thừa cho 2 con đứng trong bóng râm sâu!
	var mud_lvls := [_bo_an_co, _bo_nghi, _bo_vang_buoc, _be_con, _bo_L, _bo_R]
	var mud_vals := [0.52, 0.48, 0.56, 0.36, 0.42, 0.44]
	for bi in mud_lvls.size():
		var b_clean: Node3D = mud_lvls[bi]
		var mv: float = mud_vals[bi]
		b_clean.set("do_bun_tich_luy", mv)
		var bmi: MeshInstance3D = b_clean.get("mi")
		if bmi != null:
			bmi.set_instance_shader_parameter("do_bun", mv)
			var is_hero_ox := (b_clean == _bo_L or b_clean == _bo_R)
			# Giữ lưới mịn sắc nét quanh khớp chân/vai/móng cho đôi bò chính ở gần, giữ nhẹ cho 4 con bò nền để Chuồng Bò đạt >75 FPS PC!
			bmi.lod_bias = (0.85 if is_hero_ox else 0.42) if _la_mobile else (0.85 if is_hero_ox else 0.38)
			if is_hero_ox:
				_cb_hero_ox_mis.append(bmi)
			else:
				bmi.visibility_range_end = 46.0 if _la_mobile else 115.0
				bmi.visibility_range_end_margin = 6.0 if _la_mobile else 10.0
				_cb_char_mis.append(bmi)
				if _la_mobile and b_clean.has_method("dat_vat_lieu_xa_mobile"):
					b_clean.call("dat_vat_lieu_xa_mobile", true)
			var bsk: Node = b_clean.get("skel")
			var bsp: GeometryInstance3D = bsk.get_node_or_null("BoShadowProxy") as GeometryInstance3D if bsk != null else null
			if b_clean == _bo_an_co or b_clean == _bo_nghi:
				bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if bsp != null:
					bsp.visible = false
			elif bsp != null:
				bsp.visibility_range_end = 44.0 if _la_mobile else 66.0
				bsp.visibility_range_end_margin = 6.0 if _la_mobile else 10.0
	# Chuyển 4 con bò đứng nghỉ sang bước cập nhật tiết kiệm CPU (không chạy 60Hz full leg IK khi toc_do = 0!)
	for b_rest: Node3D in [_bo_an_co, _bo_nghi, _bo_vang_buoc, _be_con]:
		b_rest.set("external_step", true)
		b_rest.call("step_biomechanics", 0.016)

	# 3) Nài bò dẫn dắt (áo chàm miền Tây) + Phụ tá đeo ách/móc bừa (áo bà ba nâu đất)
	var d_nai := _tao_nguoi_36_xuong(Color(0.08, 0.24, 0.56))
	_nai_dat = d_nai[0]
	_nai_dat_skel = d_nai[1]
	_nai_dat_mi = d_nai[2]
	add_child(_nai_dat)

	# Gắn trực tiếp cây xà-lul chuẩn chung (tre 3 đốt + cán bọc da + mũi thép) vào BoneAttachment3D("hand_R") đúng trục ống nắm đấm thật -> 0mm hở tay ở mọi pha!
	var att_hr := BoneAttachment3D.new()
	att_hr.name = "GanXaLulChuong"
	_nai_dat_skel.add_child(att_hr)
	att_hr.bone_name = "hand_R"
	_gay_xa_lul = DoiBo.tao_cay_xa_lul_chung()
	var ax_y := DoiBo._grip_axis_R.normalized()
	var ax_ref := Vector3.UP if absf(ax_y.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var ax_x := ax_ref.cross(ax_y).normalized()
	var ax_z := ax_x.cross(ax_y).normalized()
	_gay_xa_lul.transform = Transform3D(Basis(ax_x, ax_y, ax_z), DoiBo._grip_R)
	att_hr.add_child(_gay_xa_lul)

	var d_pt := _tao_nguoi_36_xuong(Color(0.36, 0.24, 0.14))
	_phu_ta = d_pt[0]
	_phu_ta_skel = d_pt[1]
	_phu_ta_mi = d_pt[2]
	add_child(_phu_ta)

	# Ông Hai chủ bò mặc áo bà ba sáng màu đứng gọn cạnh bàn trà (không che trống Chhay-dăm, lu nước & không chạm mép Menu!)
	var d_oh := _tao_nguoi_36_xuong(Color(0.62, 0.56, 0.44))
	_ong_hai = d_oh[0]
	_ong_hai_skel = d_oh[1]
	_ong_hai.position = Vector3(4.35, 0.12, 4.65)
	_ong_hai.rotation.y = PI * 0.5 + 0.35
	add_child(_ong_hai)


func _tao_nguoi_36_xuong(mau_ao: Color) -> Array:
	var root := Node3D.new()
	var mesh := DoiBo.lay_mesh_nai_chuong()
	var meta := NapMesh.doc("nai")
	var bones: Array = meta.bones if meta.has("bones") else []
	var sk := Skeleton3D.new()
	root.add_child(sk)
	var ids := {}
	for b in bones:
		ids[b.name] = sk.add_bone(b.name)
	var skin := Skin.new()
	for b in bones:
		var i: int = ids[b.name]
		var gp := Vector3(float(b.pos[0]), float(b.pos[1]), float(b.pos[2]))
		var lp := gp
		if int(b.parent) >= 0:
			var pb: Dictionary = bones[int(b.parent)]
			lp = gp - Vector3(float(pb.pos[0]), float(pb.pos[1]), float(pb.pos[2]))
			sk.set_bone_parent(i, int(b.parent))
		sk.set_bone_rest(i, Transform3D(Basis(), lp))
		skin.add_bind(i, Transform3D(Basis(), -gp))
	sk.reset_bone_poses()

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.skin = skin
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.extra_cull_margin = 1.2
	mi.lod_bias = 0.58 if _la_mobile else 0.64
	mi.visibility_range_end = 50.0 if _la_mobile else 115.0
	mi.visibility_range_end_margin = 6.0 if _la_mobile else 10.0
	_cb_human_mis.append(mi)
	var m_bong := DoiBo.lay_mesh_bong_nai_chung()
	if m_bong != null and m_bong.get_surface_count() > 0:
		var mi_b := MeshInstance3D.new()
		mi_b.name = "NaiShadowProxy"
		mi_b.mesh = m_bong
		mi_b.skin = skin
		mi_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi_b.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi_b.visibility_range_end = 44.0 if _la_mobile else 66.0
		mi_b.visibility_range_end_margin = 6.0 if _la_mobile else 10.0
		sk.add_child(mi_b)
		mi_b.skeleton = NodePath("..")
		mi_b.extra_cull_margin = 1.2
	mi.set_instance_shader_parameter("mau_long", mau_ao)
	mi.set_instance_shader_parameter("do_bun", 0.38)
	mi.set_instance_shader_parameter("sac_mat_do", 0.04)
	return [root, sk, mi]


func dat_che_do_nhe(nhe: bool) -> void:
	if dang_duoc_dat or da_tach_khoi_chuong:
		nhe = false
	if che_do_nhe == nhe:
		return
	che_do_nhe = nhe
	var rest_ox_lb := (0.16 if nhe else 0.28) if _la_mobile else (0.20 if nhe else 0.38)
	for cmi in _cb_char_mis:
		if is_instance_valid(cmi):
			cmi.lod_bias = rest_ox_lb
	var human_lb := (0.14 if nhe else 0.48) if _la_mobile else (0.22 if nhe else 0.82)
	for hmi in _cb_human_mis:
		if is_instance_valid(hmi):
			hmi.lod_bias = human_lb
	var hero_ox_lb := (0.18 if nhe else 0.54) if _la_mobile else (0.26 if nhe else 0.90)
	for omi in _cb_hero_ox_mis:
		if is_instance_valid(omi):
			omi.lod_bias = hero_ox_lb
	if _la_mobile:
		for bh in [_bo_L, _bo_R]:
			if is_instance_valid(bh) and bh.has_method("dat_vat_lieu_xa_mobile"):
				bh.call("dat_vat_lieu_xa_mobile", nhe)
		# Khi đang đua xa Chuồng >44m trên Mobile: ẩn tạm động vật/người/xe máy bên trong chuồng (giữ nguyên 100% khung mái chuồng 3 gian!) -> cắt ~40k tri & ~28 DC!
		for nd_cb in [_bo_an_co, _bo_nghi, _bo_vang_buoc, _be_con, _bo_L, _bo_R, _nai_dat, _phu_ta, _ong_hai, _ach_dong, _bua_dong, _can_bua]:
			if is_instance_valid(nd_cb):
				(nd_cb as Node3D).visible = not nhe
		for xmi_v in _cb_xe_mis:
			if is_instance_valid(xmi_v):
				xmi_v.visible = not nhe
	for gn in _ga_nodes:
		if is_instance_valid(gn):
			(gn as Node3D).visible = not nhe
	var xm_cs := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if nhe else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for xmi in _cb_xe_mis:
		if is_instance_valid(xmi):
			xmi.cast_shadow = xm_cs
	if is_instance_valid(_chuong_mi):
		_chuong_mi.lod_bias = (0.12 if nhe else 0.52) if _la_mobile else (0.45 if nhe else 1.0)
	if is_instance_valid(_chuong_bong):
		_chuong_bong.lod_bias = (0.14 if nhe else 0.20) if _la_mobile else (0.24 if nhe else 1.0)
		if _la_mobile:
			_chuong_bong.visible = not nhe
	if is_instance_valid(_den_hien):
		_den_hien.visible = not nhe
	if is_instance_valid(_vfx_khoi_bep):
		_vfx_khoi_bep.emitting = not nhe
	if nhe and is_instance_valid(_vfx_bui_chan):
		_vfx_bui_chan.emitting = false


func _process(dt: float) -> void:
	if che_do_nhe:
		return
	_t += dt
	# 4 con bò nghỉ/ăn/bê con cập nhật nhẹ nhịp 15 Hz (luân phiên 1 con/khung, 0 cấp phát mảng/frame!)
	if _rest_bulls.is_empty():
		_rest_bulls = [_bo_an_co, _bo_nghi, _bo_vang_buoc, _be_con]
	_idle_tick = (_idle_tick + 1) & 3
	var rb := _rest_bulls[_idle_tick]
	if is_instance_valid(rb):
		rb.call("step_biomechanics", clampf(dt * 4.0, 0.016, 0.08))
		if rb == _bo_an_co:
			var sk_eat: Skeleton3D = _bo_an_co.get("skel")
			if sk_eat != null:
				if _eat_n1_id < 0:
					_eat_n1_id = sk_eat.find_bone("neck1")
					_eat_hd_id = sk_eat.find_bone("head")
				var eat_w := 0.5 + 0.5 * sin(_t * 1.15)
				if _eat_n1_id >= 0:
					sk_eat.set_bone_pose_rotation(_eat_n1_id, Quaternion.from_euler(Vector3(-0.34 * eat_w - 0.12, sin(_t * 0.7) * 0.12, 0.0)))
				if _eat_hd_id >= 0:
					sk_eat.set_bone_pose_rotation(_eat_hd_id, Quaternion.from_euler(Vector3(-0.18 * eat_w, sin(_t * 0.9) * 0.10, 0.0)))
		elif rb == _bo_vang_buoc or rb == _be_con:
			rb.position.y = _y_dat_local(rb.position.x, rb.position.z)
	if is_instance_valid(_ong_hai):
		_ong_hai.position.y = _y_dat_local(_ong_hai.position.x, _ong_hai.position.z)
		if (_idle_tick & 1) == 0:
			_tu_the_chu_bo_tiep_tra(_ong_hai_skel, _t)
			_cap_nhat_sinh_khi_nguoi(_ong_hai_skel, _cb_human_mis[2] if _cb_human_mis.size() >= 3 else null, _t, 2.7, sin(_t * 0.9) * 0.14, 0.32)

	# Đàn gà ta đi vòng mổ thóc sống động trên sân đất!
	for gi in _ga_nodes.size():
		var gn: Node3D = _ga_nodes[gi]
		var cfg: Array = _ga_cfg[gi]
		var bp: Vector3 = cfg[0]
		var rad: float = float(cfg[1])
		var spd: float = float(cfg[2])
		var ph: float = float(cfg[3])
		var ang := _t * spd + ph
		var gx := bp.x + cos(ang) * rad
		var gz := bp.z + sin(ang * 1.15) * rad * 0.75
		var peck := maxf(sin(_t * 5.2 + ph * 2.3), 0.0)
		gn.position = Vector3(gx, _y_dat_local(gx, gz) + 0.005, gz)
		gn.rotation.y = atan2(-sin(ang) * rad, cos(ang * 1.15) * rad * 0.75)
		gn.rotation.x = peck * 0.20

	if not che_do_cutscene:
		if dang_duoc_dat or da_tach_khoi_chuong:
			# Phụ tá đứng hiên chuồng vẫy tay tiễn đôi bò ra sân
			if is_instance_valid(_phu_ta) and is_instance_valid(_phu_ta_skel):
				var px := -1.85
				var pz := 4.45
				_phu_ta.position = Vector3(px, _y_dat_local(px, pz), pz)
				_phu_ta.rotation.y = PI - 0.25
				_tu_the_vay_tay(_phu_ta_skel, _t)
		elif not bo_da_an_len_san:
			# Khi ở Menu / Demo: tự tuần hoàn mượt qua 3 pha (chăm bò -> đeo ách móc bừa -> dắt bò ra sân) mỗi ~15 giây!
			pha_hien_tai = fposmod(pha_hien_tai + dt * 0.21, 3.0)
			ap_dung_pha(pha_hien_tai, dt)


func _physics_process(dt: float) -> void:
	if che_do_cutscene or bo_da_an_len_san:
		return
	if dang_duoc_dat or da_tach_khoi_chuong:
		_cap_nhat_vat_ly_dat_bo(dt)


## Cao độ địa hình thế giới (dùng callback thống nhất từ SanDua/NguoiChoiDiBo để đi liền mạch sân chuồng -> dốc bờ đê -> lòng bùn!).
func _y_dat_world(wx: float, wz: float) -> float:
	if lay_cao_dat.is_valid() and is_inside_tree():
		return float(lay_cao_dat.call(wx, wz))
	return global_position.y + 0.04


## Tính độ dốc pitch & roll theo 4 điểm mặt đất quanh bất kỳ góc quay 360° (local -Z = tiến tới, +X = phải, +Y = lên).
func _do_doc_world_yaw(pos_w: Vector3, yaw: float, hx: float, hz: float) -> Vector2:
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var yf := _y_dat_world(pos_w.x + fwd.x * hz, pos_w.z + fwd.z * hz)
	var yb := _y_dat_world(pos_w.x - fwd.x * hz, pos_w.z - fwd.z * hz)
	var yr := _y_dat_world(pos_w.x + right.x * hx, pos_w.z + right.z * hx)
	var yl := _y_dat_world(pos_w.x - right.x * hx, pos_w.z - right.z * hx)
	var pitch := clampf(atan2(yf - yb, maxf(2.0 * hz, 0.1)), -0.32, 0.32)
	var roll_z := clampf(atan2(yr - yl, maxf(2.0 * hx, 0.1)), -0.26, 0.26)
	return Vector2(pitch, roll_z)


static func _basis_yaw_doc(yaw: float, pitch: float, roll_z: float) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll_z)


## Kiểm tra xem tọa độ thế giới (wx, wz) có đang nằm trong lòng ruộng đua SanDua không.
func _trong_long_san(pos_w: Vector3) -> bool:
	if not is_instance_valid(_san_dua_ref) or not _san_dua_ref.is_inside_tree():
		return false
	var pl := _san_dua_ref.to_local(pos_w)
	return absf(pl.x) < 71.8 and absf(pl.z) < 27.6


## Giải va chạm cho đôi bò khi đang được dắt (tránh xuyên thân chuồng 3 gian & rào tre đóng kín ngoài cổng mở).
func _giai_va_cham_bo_dat(pos_w: Vector3) -> Vector3:
	var out := pos_w
	var r_pair := 1.28
	# 1) Giữ đôi bò không lùi/xuyên vào thân nhà Chuồng Bò 3 gian (x ∈ [-6.2..6.2], z ∈ [-3.2..3.7])
	if is_inside_tree():
		var lc := to_local(out)
		var dx := lc.x
		var dz := lc.z - 0.25
		var hx := 5.6 + r_pair
		var hz := 3.35 + r_pair
		if absf(dx) < hx and absf(dz) < hz:
			var ox := hx - absf(dx)
			var oz := hz - absf(dz)
			if oz <= ox:
				lc.z = 0.25 + (hz if dz >= 0.0 else -hz)
			else:
				lc.x = hx if dx >= 0.0 else -hx
			var nw := to_global(lc)
			out.x = nw.x
			out.z = nw.z

	# 2) Giữ đôi bò chỉ qua hàng rào tre tại Cổng Dắt Bò Đông-Nam (u > 63.5 & v > 23.5) hoặc Cổng Tây (u < -71.5 & |v| < 5.2)!
	if is_instance_valid(_san_dua_ref) and _san_dua_ref.is_inside_tree():
		var pl := _san_dua_ref.to_local(out)
		var u := pl.x
		var v := pl.z
		var in_se_gate := (u > 63.6 and v > 23.4)
		var in_west_gate := (u < -71.5 and absf(v) < 5.2)
		if not in_se_gate and not in_west_gate:
			if u > -75.8 and u < 63.8 and absf(v - 30.4) < r_pair:
				pl.z = 30.4 + (r_pair if v >= 30.4 else -r_pair)
			if absf(u) < 75.8 and absf(v + 30.4) < r_pair:
				pl.z = -30.4 + (r_pair if v >= -30.4 else -r_pair)
			if v > -30.8 and v < 23.6 and absf(u - 75.4) < r_pair:
				pl.x = 75.4 + (r_pair if u >= 75.4 else -r_pair)
			if absf(v) >= 5.2 and absf(v) < 30.8 and absf(u + 75.4) < r_pair:
				pl.x = -75.4 + (r_pair if u >= -75.4 else -r_pair)
		var nw2 := _san_dua_ref.to_global(pl)
		out.x = nw2.x
		out.z = nw2.z
	return out


## Bước vật lý liên hoàn 60 Hz cho đôi bò đeo ách kéo bừa gỗ khi người chơi cầm dây mũi dắt trực tiếp từ Chuồng Bò ra Sân Đua!
func _cap_nhat_vat_ly_dat_bo(dt: float) -> void:
	if not is_instance_valid(_bo_L) or not is_instance_valid(_bo_R) or not is_inside_tree():
		return
	var sdt := clampf(dt, 0.004, 0.04)
	var fwd_w := Vector3(-sin(_lead_yaw), 0.0, -cos(_lead_yaw))
	var right_w := Vector3(cos(_lead_yaw), 0.0, -sin(_lead_yaw))
	var fwd_xz := Vector2(fwd_w.x, fwd_w.z)

	# 1) Vị trí bàn tay cầm dây mũi thực của người chơi + trung điểm 2 khuyên mũi bò
	var mL_w: Vector3 = _bo_L.call("diem_day_cuong_global")
	var mR_w: Vector3 = _bo_R.call("diem_day_cuong_global")
	var nose_mid_w := (mL_w + mR_w) * 0.5
	var hand_w := nose_mid_w + fwd_w * 0.65
	var has_handler := dang_duoc_dat and is_instance_valid(_nguoi_dat) and _nguoi_dat.is_inside_tree()
	if has_handler:
		if _nguoi_dat.has_method("lay_tay_cam_day_world"):
			hand_w = _nguoi_dat.call("lay_tay_cam_day_world")
		else:
			hand_w = _nguoi_dat.global_position + Vector3(0.0, 1.05, 0.0)

	# 2) Trạng thái địa hình & bùn thực dưới chân đôi bò (đồng bộ 100% SanDua.lay_mat_bun!)
	var on_mud := _trong_long_san(_lead_pos_w)
	da_vao_san_dua_flag = on_mud
	var mb_ox := Vector4(0.0, 0.0, 0.18, 0.0)
	if on_mud and is_instance_valid(_san_dua_ref) and _san_dua_ref.has_method("lay_mat_bun"):
		var pl_s := _san_dua_ref.to_local(_lead_pos_w)
		mb_ox = _san_dua_ref.call("lay_mat_bun", Vector2(pl_s.x, pl_s.z))
	var mud_drag := (1.0 + 0.52 * mb_ox.z + 0.34 * mb_ox.w) if on_mud else 1.0
	var sl_center := _do_doc_world_yaw(_lead_pos_w, _lead_yaw, 0.65, 0.85)
	var slope_fwd := sin(sl_center.x) # >0 khi leo dốc, <0 khi xuống dốc ra sân!

	# 3) Cơ học dây mũi đàn hồi-giảm chấn + phản hồi hiểu ý nài của đôi bò ~1 tấn
	var stretch := 0.0
	var rope_dir_xz := fwd_xz
	var d_rope := 0.0
	var tgt_spd := 0.0
	var tgt_yaw_v := 0.0
	var head_pull_bias := 0.0
	_lead_rope_pull_w = Vector3.ZERO

	if has_handler:
		var to_h := Vector2(hand_w.x - nose_mid_w.x, hand_w.z - nose_mid_w.z)
		d_rope = to_h.length()
		if d_rope > 0.04:
			rope_dir_xz = to_h / d_rope
		stretch = maxf(d_rope - ROPE_SLACK_LEN, 0.0)
		var raw_ten := clampf(stretch / maxf(ROPE_MAX_LEN - ROPE_SLACK_LEN, 0.2), 0.0, 1.35)
		_lead_rope_tension = lerpf(_lead_rope_tension, raw_ten, 1.0 - exp(-sdt * 14.0))

		# Góc lệch giữa hướng dây kéo và mũi bò (-PI..PI; >0 = dây kéo sang TRÁI!)
		var rope_yaw := atan2(-rope_dir_xz.x, -rope_dir_xz.y)
		var ang_err := wrapf(rope_yaw - _lead_yaw, -PI, PI)
		head_pull_bias = clampf(ang_err * 0.55, -0.55, 0.55) * clampf(_lead_rope_tension + 0.25, 0.0, 1.0)

		var align_fwd := clampf((rope_dir_xz.dot(fwd_xz) + 0.28) / 1.28, 0.0, 1.0)
		if stretch > 0.12:
			# Bò quay đầu theo góc dây kéo với bán kính quay thực tế (chậm & đầm, không xoay tại chỗ kiểu arcade!)
			var steer_gain := lerpf(1.35, 2.05, clampf(_lead_rope_tension, 0.0, 1.0))
			var max_yr := LEAD_MAX_YAW_RATE * lerpf(0.68, 1.0, clampf(_lead_vel_xz.length() / 1.6, 0.0, 1.0)) / sqrt(mud_drag)
			tgt_yaw_v = clampf(ang_err * steer_gain, -max_yr, max_yr)

			# Tốc độ tiến theo độ căng dây (khớp nhịp đi bộ/chạy dắt của nài) + ảnh hưởng dốc bờ đê & bùn sìn!
			var pull_spd := clampf((stretch - 0.10) * 3.35, 0.0, LEAD_MAX_SPD)
			var slope_k := clampf(1.0 - slope_fwd * 0.72, 0.64, 1.18)
			var mud_k := 1.0 / (0.72 + 0.28 * mud_drag)
			tgt_spd = pull_spd * align_fwd * slope_k * mud_k
			if absf(ang_err) > 1.15 and stretch > 0.25:
				tgt_spd = maxf(tgt_spd, 0.65 * slope_k * mud_k)

			# Phản lực kéo níu ngược lên người dắt (người chơi CẢM NHẬN ĐƯỢC trọng lượng đôi bò 1 tấn + sức kéo bừa!)
			var pull_mag := clampf(stretch * 3.2 * mud_drag * (1.0 + maxf(slope_fwd, 0.0) * 1.2), 0.0, 5.2)
			_lead_rope_pull_w = Vector3(-rope_dir_xz.x * pull_mag, 0.0, -rope_dir_xz.y * pull_mag)
		else:
			tgt_spd = 0.0
			tgt_yaw_v = 0.0
	else:
		_lead_rope_tension = lerpf(_lead_rope_tension, 0.0, 1.0 - exp(-sdt * 8.0))
		tgt_spd = 0.0
		tgt_yaw_v = 0.0

	# 4) Tích phân vận tốc góc & vận tốc tiến với quán tính đôi bò 1 tấn (tăng tốc đầm, phanh bùn nặng!)
	_lead_yaw_v = lerpf(_lead_yaw_v, tgt_yaw_v, 1.0 - exp(-sdt * 5.2))
	_lead_yaw = wrapf(_lead_yaw + _lead_yaw_v * sdt, -PI, PI)
	fwd_w = Vector3(-sin(_lead_yaw), 0.0, -cos(_lead_yaw))
	right_w = Vector3(cos(_lead_yaw), 0.0, -sin(_lead_yaw))
	fwd_xz = Vector2(fwd_w.x, fwd_w.z)

	var cur_fwd_spd := maxf(_lead_vel_xz.dot(fwd_xz), 0.0)
	var accel_rate := (2.65 / mud_drag) if tgt_spd > cur_fwd_spd else (4.20 * mud_drag)
	var new_spd := lerpf(cur_fwd_spd, tgt_spd, 1.0 - exp(-sdt * accel_rate))
	if new_spd < 0.03 and tgt_spd < 0.03:
		new_spd = 0.0
	var gia_toc_doc := clampf((new_spd - _lead_prev_spd) / sdt, -6.0, 6.0)
	_lead_prev_spd = new_spd
	_lead_vel_xz = fwd_xz * new_spd
	_lead_walk_dist += new_spd * sdt

	var next_pos := _lead_pos_w + Vector3(_lead_vel_xz.x * sdt, 0.0, _lead_vel_xz.y * sdt)
	var post_col := _giai_va_cham_bo_dat(next_pos)
	if post_col.distance_squared_to(next_pos) > 1e-6:
		var push_xz := Vector2(post_col.x - next_pos.x, post_col.z - next_pos.z).normalized()
		var vn := _lead_vel_xz.dot(push_xz)
		if vn < 0.0:
			_lead_vel_xz -= push_xz * vn
		new_spd = maxf(_lead_vel_xz.dot(fwd_xz), 0.0)
	_lead_pos_w = Vector3(post_col.x, _y_dat_world(post_col.x, post_col.z), post_col.z)

	# 5) Động học khớp nối móc bừa kéo (Articulated Trailer ODE): d(bua_yaw)/dt = (v / L) * sin(ox_yaw - bua_yaw)!
	var hitch_diff := wrapf(_lead_yaw - _lead_bua_yaw, -PI, PI)
	if new_spd > 0.02:
		var bua_yaw_v := (new_spd / BUA_GAP) * sin(hitch_diff)
		_lead_bua_yaw = wrapf(_lead_bua_yaw + bua_yaw_v * sdt, -PI, PI)
	var post_diff := wrapf(_lead_yaw - _lead_bua_yaw, -PI, PI)
	if absf(post_diff) > BUA_MAX_JACKKNIFE:
		_lead_bua_yaw = wrapf(_lead_yaw - signf(post_diff) * BUA_MAX_JACKKNIFE, -PI, PI)
	_lead_bua_slip = wrapf(_lead_yaw - _lead_bua_yaw, -PI, PI)

	var bua_fwd_w := Vector3(-sin(_lead_bua_yaw), 0.0, -cos(_lead_bua_yaw))
	var bua_xz := Vector2(_lead_pos_w.x - bua_fwd_w.x * BUA_GAP, _lead_pos_w.z - bua_fwd_w.z * BUA_GAP)
	var y_bua_w := _y_dat_world(bua_xz.x, bua_xz.y)
	_lead_bua_pos_w = Vector3(bua_xz.x, y_bua_w, bua_xz.y)

	# 6) Cập nhật độc lập 2 con bò (bám dốc 4 điểm mượt + 4 móng độc lập trên dốc bờ đê & lòng bùn + so kè nhịp bước dưới ách!)
	var ox_move_k := clampf(new_spd / 0.5, 0.0, 1.0)
	var drive_diff := float(_bo_L.get("stride_drive")) - float(_bo_R.get("stride_drive"))
	var gia_toc_ngang := _lead_yaw_v * new_spd
	var hut_bun := clampf(mb_ox.z * 0.85 + mb_ox.w * 0.35, 0.08, 1.0) if on_mud else 0.08
	var pull_load := clampf(0.28 + (0.35 * hut_bun if on_mud else 0.14) + maxf(slope_fwd, 0.0) * 0.95 + maxf(gia_toc_doc, 0.0) * 0.14, 0.18, 1.25)

	var bo_pair: Array[Node3D] = [_bo_L, _bo_R]
	for bi in 2:
		var b := bo_pair[bi]
		var side_sign := -1.0 if bi == 0 else 1.0 # -1 = bò trái (-right_w), +1 = bò phải (+right_w)
		var tgt_oz := clampf(side_sign * drive_diff * 0.10 * ox_move_k + 0.022 * side_sign * (1.0 - ox_move_k), -0.075, 0.075)
		var dv_oz := (tgt_oz - _lead_ox_z_off[bi]) * 52.0 - _lead_ox_zv[bi] * 11.5
		_lead_ox_zv[bi] += dv_oz * sdt
		_lead_ox_z_off[bi] = clampf(_lead_ox_z_off[bi] + _lead_ox_zv[bi] * sdt, -0.08, 0.08)

		var p_ox_xz := _lead_pos_w + right_w * (side_sign * OX_HALF) + fwd_w * _lead_ox_z_off[bi]
		# Giữ khung node BoDua thẳng đứng chuẩn Vector3.UP (KHÔNG nhân đôi độ nghiêng với BoDua._terrain_pitch!)
		# và đặt cao độ gốc bằng trung bình 4 móng -> cả 4 chân IK bám khít sườn dốc bờ đê với sai số < 3 cm!
		var bas_level := Basis(Vector3.UP, _lead_yaw)
		var h_y: PackedFloat32Array = b.get("hoof_ground_y")
		var h_m: PackedFloat32Array = b.get("hoof_mud_depth")
		var h_prev_p: PackedVector3Array = b.get("hoof_world_pos")
		var h_prev_st: PackedFloat32Array = b.get("hoof_stance")
		var hr_pts := [
			Vector3(-0.155, 0.0, -0.458), Vector3(0.155, 0.0, -0.458),
			Vector3(-0.158, 0.0,  0.635), Vector3(0.158, 0.0,  0.635),
		]
		var y_avg_4 := 0.0
		var y_min_4 := 1e9
		for hi in 4:
			var hw: Vector3 = p_ox_xz + bas_level * (hr_pts[hi] as Vector3)
			# Khi móng đang ghim trụ (stance > 0.5), lấy đúng cao độ địa hình ngay dưới vị trí đặt móng thật (khử 100% sai số dốc khi sải bước!)
			if h_prev_st.size() > hi and h_prev_st[hi] > 0.5 and h_prev_p.size() > hi and h_prev_p[hi].length_squared() > 0.01:
				var d2_hp := Vector2(h_prev_p[hi].x - hw.x, h_prev_p[hi].z - hw.z).length_squared()
				if d2_hp < 0.85:
					hw.x = h_prev_p[hi].x
					hw.z = h_prev_p[hi].z
			var gy_h := _y_dat_world(hw.x, hw.z)
			h_y[hi] = gy_h
			h_m[hi] = hut_bun
			y_avg_4 += gy_h
			if gy_h < y_min_4:
				y_min_4 = gy_h
		# Trên dốc bờ đê: hạ nhẹ trọng tâm theo móng thấp nhất (chân trên dễ gập gối, chân dưới không bao giờ căng hụt tầm IK!)
		var y_ox := minf(y_avg_4 * 0.25, y_min_4 + 0.11)
		b.global_transform = Transform3D(bas_level, Vector3(p_ox_xz.x, y_ox, p_ox_xz.z))

		# Tốc độ vi sai theo bán kính cua (bò trong cua bước ngắn hơn, bò ngoài cua bước dài hơn!)
		var v_ox := maxf(new_spd + side_sign * _lead_yaw_v * OX_HALF, 0.0)
		b.set("toc_do", v_ox)
		b.set("do_sau_bun", hut_bun)
		b.set("luc_keo", pull_load)
		b.set("gia_toc_ngang", gia_toc_ngang)
		b.set("gia_toc_doc", gia_toc_doc)
		b.set("goc_nghieng_cua", clampf(atan2(gia_toc_ngang, 9.81) * 0.35, -0.18, 0.18))
		b.set("use_ground_y", true)
		b.set("ground_y_world", y_ox)
		b.set("use_per_hoof_ground", true)
		b.set("hoof_ground_y", h_y)
		b.set("hoof_mud_depth", h_m)
		b.call("dat_goc_cua", _lead_yaw_v * 1.15 + head_pull_bias)
		b.call("step_biomechanics", sdt)

	# Tích luỹ bùn thực trên chân & bụng bò khi dắt vào lòng ruộng bùn!
	if on_mud and new_spd > 0.20:
		_lead_mud_level = minf(_lead_mud_level + sdt * (0.018 + 0.032 * mb_ox.z) * clampf(new_spd / 2.5, 0.2, 1.2), 0.92)
		_lead_mud_timer += sdt
		if _lead_mud_timer >= 0.22:
			_lead_mud_timer = 0.0
			for b_m in bo_pair:
				b_m.set("do_bun_tich_luy", _lead_mud_level)
				var bmi: MeshInstance3D = b_m.get("mi")
				if is_instance_valid(bmi):
					bmi.set_instance_shader_parameter("do_bun", _lead_mud_level)

	# 7) Đặt Ách gỗ cong khớp tuyệt đối 2 vai bò ở mọi góc 360° & mọi độ nghiêng địa hình!
	var p_aL_w: Vector3 = _bo_L.call("diem_ach_global")
	var p_aR_w: Vector3 = _bo_R.call("diem_ach_global")
	var ach_mid_w := (p_aL_w + p_aR_w) * 0.5
	var ax_x := (p_aR_w - p_aL_w).normalized()
	if ax_x.length_squared() < 1e-4:
		ax_x = right_w
	var ax_z := (-fwd_w)
	var ax_y := ax_z.cross(ax_x).normalized()
	ax_z = ax_x.cross(ax_y).normalized()
	_ach_dong.global_transform = Transform3D(Basis(ax_x, ax_y, ax_z), ach_mid_w)

	# 8) Đặt Cái Bừa gỗ khớp nối theo _lead_bua_yaw + bám dốc đất 4 điểm + khóa cứng thanh cán bừa!
	var sl_b := _do_doc_world_yaw(_lead_bua_pos_w, _lead_bua_yaw, 0.58, 0.28)
	var k_sb := 1.0 - exp(-sdt * 12.0)
	_lead_bua_pitch = lerpf(_lead_bua_pitch, sl_b.x, k_sb)
	_lead_bua_roll = lerpf(_lead_bua_roll, sl_b.y, k_sb)
	var bua_bob := sin(_lead_walk_dist * 4.5) * 0.014 if new_spd > 0.12 else 0.0
	var bua_jolt := sin(_lead_walk_dist * 7.8) * 0.025 if new_spd > 0.12 else 0.0
	var bua_y_off := 0.015 if on_mud else 0.032
	_bua_dong.global_transform = Transform3D(
		_basis_yaw_doc(_lead_bua_yaw, _lead_bua_pitch + bua_jolt, _lead_bua_roll),
		_lead_bua_pos_w + Vector3(0.0, bua_y_off + bua_bob, 0.0)
	)
	var pin_bua_w: Vector3 = _bua_dong.to_global(Vector3(0.0, 0.21, -0.24))
	var pin_ach_w: Vector3 = _ach_dong.global_position + Vector3(0.0, -0.02, 0.0)
	_dat_tru_noi(_can_bua, to_local(pin_bua_w), to_local(pin_ach_w))

	if is_instance_valid(_vfx_bui_chan):
		var rear_bua_w: Vector3 = _bua_dong.to_global(Vector3(0.0, 0.08, 0.45))
		_vfx_bui_chan.position = to_local(rear_bua_w)
		_vfx_bui_chan.emitting = (new_spd > 0.28) and (not on_mud) and (not che_do_nhe)

	# 9) Vẽ dây thừng đay nối ĐÚNG tâm nắm đấm tay trái người chơi (hoặc vắt gọn lên tâm ách khi đã thả dây!)
	var mL_l := to_local(_bo_L.call("diem_day_cuong_global"))
	var mR_l := to_local(_bo_R.call("diem_day_cuong_global"))
	var anchor_l: Vector3
	var tgt_sag: float
	var tgt_sway: float
	if has_handler:
		anchor_l = to_local(hand_w)
		tgt_sag = lerpf(0.24, 0.032, clampf(_lead_rope_tension, 0.0, 1.0)) + (sin(_lead_walk_dist * 4.8) * 0.014 if new_spd > 0.15 else 0.0)
		tgt_sway = (sin(_lead_walk_dist * 2.6) * 0.036 * (1.0 - 0.55 * clampf(_lead_rope_tension, 0.0, 1.0))) if new_spd > 0.15 else sin(_t * 1.6) * 0.012
	else:
		anchor_l = to_local(pin_ach_w + Vector3(0.0, 0.16, 0.0))
		tgt_sag = 0.20
		tgt_sway = sin(_t * 1.4) * 0.008
	_rope_sag_v += ((tgt_sag - _rope_sag) * 46.0 - _rope_sag_v * 10.5) * sdt
	_rope_sag = clampf(_rope_sag + _rope_sag_v * sdt, 0.02, 0.34)
	_rope_sway_v += ((tgt_sway - _rope_sway) * 30.0 - _rope_sway_v * 8.0) * sdt
	_rope_sway = clampf(_rope_sway + _rope_sway_v * sdt, -0.09, 0.09)
	_ve_day_thung(anchor_l, mL_l, mR_l, _rope_sag, _rope_sway, true)


# ---------------- API CÔNG KHAI DẮT ĐÔI BÒ TỪ CHUỒNG RA SÂN ĐUA ----------------

func khoang_cach_toi_doi_bo(pos_w: Vector3) -> float:
	if not is_instance_valid(_bo_L) or not is_instance_valid(_bo_R) or not is_inside_tree():
		return 999.0
	var tam := diem_tam_doi_bo_world()
	var nose := lay_diem_mui_trung_tam_world()
	return minf(pos_w.distance_to(tam), pos_w.distance_to(nose))


func co_the_dat_bo(pos_w: Vector3, ban_kinh := 5.8) -> bool:
	if bo_da_an_len_san or che_do_cutscene or not is_inside_tree():
		return false
	return khoang_cach_toi_doi_bo(pos_w) <= ban_kinh


func bat_dau_nguoi_dat(nv: Node3D, san: Node3D) -> bool:
	if bo_da_an_len_san or che_do_cutscene or not is_instance_valid(nv) or not is_instance_valid(_bo_L) or not is_instance_valid(_bo_R):
		return false
	_nguoi_dat = nv
	_san_dua_ref = san
	dat_che_do_nhe(false)
	if not _lead_initialized:
		var pL := _bo_L.global_position
		var pR := _bo_R.global_position
		_lead_pos_w = (pL + pR) * 0.5
		_lead_pos_w.y = _y_dat_world(_lead_pos_w.x, _lead_pos_w.z)
		var f_cur := -_bo_L.global_basis.z
		f_cur.y = 0.0
		_lead_yaw = atan2(-f_cur.x, -f_cur.z) if f_cur.length_squared() > 1e-4 else global_rotation.y + PI
		_lead_yaw_v = 0.0
		_lead_vel_xz = Vector2.ZERO
		_lead_bua_yaw = _lead_yaw
		var fwd_i := Vector3(-sin(_lead_yaw), 0.0, -cos(_lead_yaw))
		_lead_bua_pos_w = _lead_pos_w - fwd_i * BUA_GAP
		_lead_bua_pos_w.y = _y_dat_world(_lead_bua_pos_w.x, _lead_bua_pos_w.z)
		_lead_pitch_L = 0.0; _lead_roll_L = 0.0
		_lead_pitch_R = 0.0; _lead_roll_R = 0.0
		_lead_bua_pitch = 0.0; _lead_bua_roll = 0.0
		_lead_mud_level = 0.42
		_lead_initialized = true
	dang_duoc_dat = true
	da_tach_khoi_chuong = true
	if is_instance_valid(_nai_dat):
		_nai_dat.visible = false
	if is_instance_valid(_day_mi):
		_day_mi.visibility_range_end = 0.0
	for b_p: Node3D in [_bo_L, _bo_R]:
		if b_p.has_method("reset_pin_state"):
			b_p.call("reset_pin_state")
	_cap_nhat_vat_ly_dat_bo(0.016)
	return true


func ket_thuc_nguoi_dat(tra_ve_chuong := false) -> void:
	dang_duoc_dat = false
	_nguoi_dat = null
	_lead_rope_pull_w = Vector3.ZERO
	_lead_rope_tension = 0.0
	if tra_ve_chuong:
		dat_lai_ve_chuong()


func an_doi_bo_chuong(an: bool) -> void:
	bo_da_an_len_san = an
	if an:
		dang_duoc_dat = false
		_nguoi_dat = null
		_lead_rope_pull_w = Vector3.ZERO
	for n: Node3D in [_bo_L, _bo_R, _ach_dong, _bua_dong, _can_bua]:
		if is_instance_valid(n):
			n.visible = not an
	if is_instance_valid(_nai_dat):
		_nai_dat.visible = (not an) and (not dang_duoc_dat) and (not da_tach_khoi_chuong)
	if an and is_instance_valid(_vfx_bui_chan):
		_vfx_bui_chan.emitting = false
	if an and is_instance_valid(_day_mesh):
		_ve_day_thung(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.14, 0.0, false)


func dat_lai_ve_chuong() -> void:
	dang_duoc_dat = false
	da_tach_khoi_chuong = false
	bo_da_an_len_san = false
	da_vao_san_dua_flag = false
	_lead_initialized = false
	_nguoi_dat = null
	_lead_vel_xz = Vector2.ZERO
	_lead_yaw_v = 0.0
	_lead_rope_tension = 0.0
	_lead_rope_pull_w = Vector3.ZERO
	_lead_mud_level = 0.42
	for n: Node3D in [_bo_L, _bo_R, _ach_dong, _bua_dong, _can_bua, _nai_dat]:
		if is_instance_valid(n):
			n.visible = true
	if is_instance_valid(_day_mi):
		_day_mi.visibility_range_end = 58.0
	for b_r: Node3D in [_bo_L, _bo_R]:
		if is_instance_valid(b_r):
			b_r.set("use_ground_y", false)
			b_r.set("use_per_hoof_ground", false)
			b_r.set("do_bun_tich_luy", 0.42)
			var bmi: MeshInstance3D = b_r.get("mi")
			if is_instance_valid(bmi):
				bmi.set_instance_shader_parameter("do_bun", 0.42)
			if b_r.has_method("reset_pin_state"):
				b_r.call("reset_pin_state")
	ap_dung_pha(0.45, 0.016)


func lay_luc_keo_len_nguoi() -> Vector3:
	return _lead_rope_pull_w if dang_duoc_dat else Vector3.ZERO


func lay_do_cang_day() -> float:
	return _lead_rope_tension if dang_duoc_dat else 0.0


func lay_diem_mui_trung_tam_world() -> Vector3:
	if not is_instance_valid(_bo_L) or not is_instance_valid(_bo_R) or not is_inside_tree():
		return global_position + Vector3(0.0, 1.0, 0.0)
	return (_bo_L.call("diem_day_cuong_global") + _bo_R.call("diem_day_cuong_global")) * 0.5


func da_vao_san_dua() -> bool:
	return da_vao_san_dua_flag and not bo_da_an_len_san


func khoang_cach_toi_san_dua() -> float:
	if da_vao_san_dua_flag:
		return 0.0
	if not is_instance_valid(_san_dua_ref) or not _san_dua_ref.is_inside_tree():
		return 0.0
	var p_loc := _san_dua_ref.to_local(_lead_pos_w if _lead_initialized else diem_tam_doi_bo_world())
	var dx := maxf(absf(p_loc.x) - 71.0, 0.0)
	var dz := maxf(absf(p_loc.z) - 26.5, 0.0)
	return Vector2(dx, dz).length()


func lay_bo_dat() -> Array[Node3D]:
	if bo_da_an_len_san or not is_instance_valid(_bo_L) or not is_instance_valid(_bo_R):
		return []
	return [_bo_L, _bo_R]


func lay_bua_dat() -> Node3D:
	return _bua_dong if (not bo_da_an_len_san and is_instance_valid(_bua_dong)) else null


func lay_toc_do_dat() -> float:
	return _lead_vel_xz.length() if (dang_duoc_dat or da_tach_khoi_chuong) else 0.0


func lay_thong_tin_dat_bo() -> Dictionary:
	return {
		"dang_dat": dang_duoc_dat,
		"da_tach": da_tach_khoi_chuong,
		"da_vao_san": da_vao_san_dua_flag,
		"toc_do_mps": _lead_vel_xz.length(),
		"cang_day": _lead_rope_tension,
		"goc_gap_bua_deg": rad_to_deg(_lead_bua_slip),
		"kc_san_m": khoang_cach_toi_san_dua(),
		"do_bun": _lead_mud_level,
		"pos_w": _lead_pos_w if _lead_initialized else diem_tam_doi_bo_world(),
		"yaw": _lead_yaw,
		"bua_pos_w": _lead_bua_pos_w if _lead_initialized else (_bua_dong.global_position if is_instance_valid(_bua_dong) else Vector3.ZERO),
		"bua_yaw": _lead_bua_yaw,
	}


## Tính cao độ cục bộ bám khít mặt đất địa hình thật tại (lx, lz) -> chân người, móng bò & bừa KHÔNG BAO GIỜ lún hay bay!
func _y_dat_local(lx: float, lz: float) -> float:
	if lay_cao_dat.is_valid() and is_inside_tree():
		var wp := to_global(Vector3(lx, 0.0, lz))
		var wy: float = float(lay_cao_dat.call(wp.x, wp.z))
		return wy - global_position.y
	return 0.04


## Tính góc nghiêng dọc (pitch) & ngang (roll) thật theo mặt dốc địa hình 4 góc cho bò & giàn bừa gỗ!
func _do_doc_dat_local(lx: float, lz: float, hx: float, hz: float) -> Vector2:
	var yf := _y_dat_local(lx, lz + hz)
	var yb := _y_dat_local(lx, lz - hz)
	var yr := _y_dat_local(lx + hx, lz)
	var yl := _y_dat_local(lx - hx, lz)
	var pitch := atan2(yf - yb, maxf(hz * 2.0, 0.1))
	var roll := atan2(yl - yr, maxf(hx * 2.0, 0.1))
	return Vector2(clampf(pitch, -0.22, 0.22), clampf(roll, -0.22, 0.22))


## Điều khiển trực tiếp 3 pha chuẩn bị bò đua Miền Tây (0..1 Chăm bò, 1..2 Đeo ách & móc bừa, 2..3 Dắt bò kéo bừa ra sân!).
func ap_dung_pha(pha: float, dt: float) -> void:
	pha_hien_tai = clampf(pha, 0.0, 3.0)
	if not is_instance_valid(_bo_L) or not is_instance_valid(_bo_R):
		return

	var ox_z := OX_STAGE_Z
	var ox_spd := 0.0
	var ach_drop := 0.0      # 0 = phụ tá cầm chắc trên 2 tay, 1 = đã hạ khớp trên gáy 2 con bò
	var bua_z := OX_STAGE_Z - BUA_GAP - 0.18 # luôn ở z >= 3.22 (0.72m TRƯỚC rào tre z=2.5 -> 0 xuyên rào!)
	var hitch_u := 0.0       # 0 = cán bừa hạ chờ móc, 1 = đã móc khít tâm ách gỗ

	if pha_hien_tai < 1.0:
		# ---- PHA 0: CHĂM BÒ & VUỐT CỔ TRƯỚC CHUỒNG ----
		var u := pha_hien_tai
		ox_z = OX_STAGE_Z
		ox_spd = 0.0
		ach_drop = 0.0
		hitch_u = 0.0
		bua_z = OX_STAGE_Z - BUA_GAP - 0.18
		var ny := _y_dat_local(1.62, OX_STAGE_Z + 0.65)
		_nai_dat.position = Vector3(1.62, ny, OX_STAGE_Z + 0.65)
		_nai_dat.rotation.y = PI * 0.5 + 0.35
		_tu_the_vuot_bo(_nai_dat_skel, _t, u)
		var px := lerpf(-2.45, -1.62, _smooth(u))
		var pz := lerpf(OX_STAGE_Z - 0.10, OX_STAGE_Z + 0.25, _smooth(u))
		_phu_ta.position = Vector3(px, _y_dat_local(px, pz), pz)
		_phu_ta.rotation.y = -PI * 0.5 - 0.10
		_tu_the_khieng_ach(_phu_ta_skel, _t, 0.0)
		_gay_xa_lul.visible = false

	elif pha_hien_tai < 2.0:
		# ---- PHA 1: ĐEO ÁCH GỖ CONG & MÓC CÀY BỪA TRÊN SÂN RỘNG (0 XUYÊN RÀO, CÁN BỪA NỐI THẲNG TẮP!) ----
		var u := pha_hien_tai - 1.0
		ox_z = OX_STAGE_Z
		ox_spd = 0.0
		ach_drop = _smooth(clampf(u / 0.30, 0.0, 1.0))
		hitch_u = _smooth(clampf((u - 0.12) / 0.28, 0.0, 1.0))
		bua_z = lerpf(OX_STAGE_Z - BUA_GAP - 0.18, ox_z - BUA_GAP, hitch_u)
		# Nài bò đứng gọn phía trước-phải nắm chặt dây mũi giữ 2 con bò đứng êm
		var nx := lerpf(1.62, 1.08, _smooth(minf(u * 2.4, 1.0)))
		var nz := lerpf(OX_STAGE_Z + 0.65, OX_STAGE_Z + 1.80, _smooth(minf(u * 2.4, 1.0)))
		_nai_dat.position = Vector3(nx, _y_dat_local(nx, nz), nz)
		_nai_dat.rotation.y = lerpf(PI * 0.5 + 0.35, 0.42, _smooth(minf(u * 2.4, 1.0)))
		_tu_the_giu_day(_nai_dat_skel, _t)
		# Phụ tá đặt ách xuống gáy rồi lùi gọn bên cạnh chốt cán bừa (+X=1.08, z=3.95 -> thấy trọn dáng cúi buộc dây mây!)
		if u < 0.30:
			var px := 1.48
			var pz := OX_STAGE_Z + 0.35
			_phu_ta.position = Vector3(px, _y_dat_local(px, pz), pz)
			_phu_ta.rotation.y = PI * 0.5 + 0.10
			_tu_the_khieng_ach(_phu_ta_skel, _t, ach_drop)
		else:
			var ku := _smooth((u - 0.30) / 0.35)
			var px := lerpf(1.48, 1.08, ku)
			var pz := lerpf(OX_STAGE_Z + 0.35, bua_z + 0.52, ku)
			_phu_ta.position = Vector3(px, _y_dat_local(px, pz), pz)
			_phu_ta.rotation.y = lerpf(PI * 0.5 + 0.10, PI * 0.5 + 0.32, ku)
			_tu_the_buoc_bua(_phu_ta_skel, _t)
		_gay_xa_lul.visible = true

	else:
		# ---- PHA 2: NÀI BÒ BƯỚC ĐI PHÍA TRƯỚC KÉO DÂY MŨI DẮT ĐÔI BÒ ĐEO ÁCH KÉO BỪA RA SÂN ĐUA! ----
		var u := pha_hien_tai - 2.0
		var u_walk := clampf(u * 0.88 + _smooth(u) * 0.12, 0.0, 1.0)
		ox_z = lerpf(OX_STAGE_Z, 14.6, u_walk)
		# Gia tốc khởi hành mượt từ đứng yên -> bước đều có trọng lượng thật (không giật tốc đột ngột ở u=0!)
		ox_spd = lerpf(0.45, 1.82, _smooth(clampf(u / 0.18, 0.0, 1.0)))
		ach_drop = 1.0
		hitch_u = 1.0
		bua_z = ox_z - BUA_GAP
		_walk_phase = fposmod(_walk_phase + dt * 1.45, 1.0)
		# Nài bò đi thẳng về phía +Z (~2.15m trước mũi bò), 2 chân bước dài tự nhiên, tay trái kéo căng dây mũi, tay phải vác xà-lul!
		var nx := 0.72
		var nz := ox_z + 2.15
		_nai_dat.position = Vector3(nx, _y_dat_local(nx, nz), nz)
		_nai_dat.rotation.y = PI - 0.14
		_tu_the_dat_bo_buoc_di(_nai_dat_skel, _walk_phase if not che_do_cutscene else fposmod(u * 4.2 + 0.18, 1.0))
		# Phụ tá đứng bên hiên chuồng vẫy tay tiễn đôi bò ra sân
		var px := -1.85
		var pz := 4.45
		_phu_ta.position = Vector3(px, _y_dat_local(px, pz), pz)
		_phu_ta.rotation.y = PI - 0.25
		_tu_the_vay_tay(_phu_ta_skel, _t)
		_gay_xa_lul.visible = true

	# Lọc Quaternion SLERP mượt toàn bộ 36 khớp xương Nài & Phụ tá khi chuyển giữa Pha 0 <-> 1 <-> 2 (khử giật vai/khuỷu/gối!)
	var bone_k := 1.0 - exp(-clampf(dt, 0.004, 0.05) * 14.0)
	if is_instance_valid(_nai_dat_skel):
		_nai_prev_hips = _slerp_xuong_muot(_nai_dat_skel, _nai_prev_rots, _nai_prev_hips, bone_k)
		_cap_nhat_sinh_khi_nguoi(_nai_dat_skel, _nai_dat_mi, _t, 0.4, 0.12 if pha_hien_tai >= 2.0 else 0.0, 0.24 if pha_hien_tai < 1.0 else 0.10)
	if is_instance_valid(_phu_ta_skel):
		_pt_prev_hips = _slerp_xuong_muot(_phu_ta_skel, _pt_prev_rots, _pt_prev_hips, bone_k)
		_cap_nhat_sinh_khi_nguoi(_phu_ta_skel, _phu_ta_mi, _t, 1.9, -0.08, 0.30 if pha_hien_tai >= 2.0 else 0.08)

	# Cập nhật vị trí + khóa 4 móng độc lập (TwoBoneIK3D, không nhân đôi góc nghiêng!) của đôi bò trong Cutscene & Tham quan!
	var step_dt := maxf(dt, 0.016)
	var hr_cut: Array[Vector3] = [
		Vector3(-0.155, 0.0, -0.458), Vector3(0.155, 0.0, -0.458),
		Vector3(-0.158, 0.0,  0.635), Vector3(0.158, 0.0,  0.635),
	]
	var y_L := _y_dat_local(OX_HALF, ox_z)
	var y_R := _y_dat_local(-OX_HALF, ox_z)
	for bi in 2:
		var b_c: Node3D = _bo_L if bi == 0 else _bo_R
		var bx_loc := OX_HALF if bi == 0 else -OX_HALF
		var by_loc := y_L if bi == 0 else y_R
		b_c.position = Vector3(bx_loc, by_loc, ox_z)
		b_c.rotation = Vector3(0.0, PI, 0.0)
		b_c.set("toc_do", ox_spd)
		if b_c.is_inside_tree():
			var h_y: PackedFloat32Array = b_c.get("hoof_ground_y")
			var h_m: PackedFloat32Array = b_c.get("hoof_mud_depth")
			var y_avg_c := 0.0
			var b_xf := b_c.global_transform
			for hi in 4:
				var hw_c := b_xf * hr_cut[hi]
				var gy_c := _y_dat_world(hw_c.x, hw_c.z)
				if h_y.size() > hi:
					h_y[hi] = gy_c
				if h_m.size() > hi:
					h_m[hi] = 0.14
				y_avg_c += gy_c
			var y_c_w := y_avg_c * 0.25
			b_c.global_position.y = y_c_w
			b_c.set("use_ground_y", true)
			b_c.set("ground_y_world", y_c_w)
			b_c.set("use_per_hoof_ground", true)
			b_c.set("hoof_ground_y", h_y)
			b_c.set("hoof_mud_depth", h_m)
		b_c.call("step_biomechanics", step_dt)

	# Tính vị trí thật của 2 vai bò -> đặt Ách gỗ cong khớp tuyệt đối (hòa trộn mượt từ 2 lòng bàn tay phụ tá xuống gáy bò!)
	var p_aL: Vector3 = to_local(_bo_L.call("diem_ach_global")) if _bo_L.is_inside_tree() else Vector3(OX_HALF, y_L + 1.24, ox_z + 0.55)
	var p_aR: Vector3 = to_local(_bo_R.call("diem_ach_global")) if _bo_R.is_inside_tree() else Vector3(-OX_HALF, y_R + 1.24, ox_z + 0.55)
	var ach_mid := (p_aL + p_aR) * 0.5
	if _pt_hand_L_id < 0 and _phu_ta_skel != null:
		_pt_hand_L_id = _phu_ta_skel.find_bone("hand_L")
		_pt_hand_R_id = _phu_ta_skel.find_bone("hand_R")
	var hand_ach_xf := Transform3D(Basis.from_euler(Vector3(0.08, PI * 0.5, 0.04)), _phu_ta.position + Vector3(0.45, 1.38, 0.05))
	if _pt_hand_L_id >= 0 and _pt_hand_R_id >= 0:
		var p_hl := _phu_ta.transform * (_phu_ta_skel.get_bone_global_pose(_pt_hand_L_id) * DoiBo._grip_L)
		var p_hr := _phu_ta.transform * (_phu_ta_skel.get_bone_global_pose(_pt_hand_R_id) * DoiBo._grip_R)
		var x_ax := (p_hr - p_hl).normalized()
		var y_ax := Vector3.UP
		var z_ax := x_ax.cross(y_ax).normalized()
		y_ax = z_ax.cross(x_ax).normalized()
		hand_ach_xf = Transform3D(Basis(x_ax, y_ax, z_ax), (p_hl + p_hr) * 0.5)
	var ox_ach_xf := Transform3D(Basis.from_euler(Vector3(0.0, PI, clampf((p_aL.y - p_aR.y) * 0.45, -0.18, 0.18))), ach_mid + Vector3(0.0, (1.0 - ach_drop) * 0.36, 0.0))
	if ach_drop < 0.01:
		_ach_dong.transform = hand_ach_xf
	elif ach_drop < 0.35:
		var k_ach := _smooth((ach_drop - 0.01) / 0.34)
		_ach_dong.transform = hand_ach_xf.interpolate_with(ox_ach_xf, k_ach)
	else:
		_ach_dong.transform = ox_ach_xf

	# Đặt Cái Bừa gỗ bám đúng cao độ + góc dốc đất 4 điểm + xóc nhẹ tự nhiên + bụi mịn phía sau răng bừa!
	var y_bua := _y_dat_local(0.0, bua_z)
	var sl_bua := _do_doc_dat_local(0.0, bua_z, 0.58, 0.28)
	var bua_bob := sin(ox_z * 4.2) * 0.014 if ox_spd > 0.1 else 0.0
	var bua_jolt := sin(ox_z * 7.5) * 0.028 if ox_spd > 0.1 else 0.0
	_bua_dong.position = Vector3(0.0, y_bua + 0.03 + bua_bob, bua_z)
	_bua_dong.rotation = Vector3(sl_bua.x + bua_jolt, PI, sl_bua.y)
	if is_instance_valid(_vfx_bui_chan):
		_vfx_bui_chan.position = Vector3(0.0, y_bua + 0.09, bua_z - 0.48)
		_vfx_bui_chan.emitting = ox_spd > 0.25 and not che_do_nhe
	var pin_bua := _bua_dong.position + Vector3(0.0, 0.21, 0.24)
	var pin_ach := _ach_dong.position + Vector3(0.0, -0.02, 0.0)
	var rest_tip := pin_bua + Vector3(0.0, 0.08, 2.25)
	var can_front := rest_tip.lerp(pin_ach, hitch_u)
	_dat_tru_noi(_can_bua, pin_bua, can_front)

	# Cây gậy xà-lul đã gắn thẳng vào BoneAttachment3D("hand_R") theo đúng _grip_R & _grip_axis_R (0 trễ khung, 0 trượt khỏi nắm đấm!)

	# Vẽ sợi dây thừng đay nối ĐÚNG tâm nắm đấm tay trái (_grip_L thay vì cổ tay!)
	var m_L: Vector3 = to_local(_bo_L.call("diem_day_cuong_global")) if _bo_L.is_inside_tree() else Vector3(OX_HALF, y_L + 0.96, ox_z + 1.15)
	var m_R: Vector3 = to_local(_bo_R.call("diem_day_cuong_global")) if _bo_R.is_inside_tree() else Vector3(-OX_HALF, y_R + 0.96, ox_z + 1.15)
	var hand_w := _nai_dat.position + Vector3(-0.26, 1.05, -0.18)
	if _nai_hand_L_id < 0 and _nai_dat_skel != null:
		_nai_hand_L_id = _nai_dat_skel.find_bone("hand_L")
	if _nai_dat_skel != null and _nai_hand_L_id >= 0:
		hand_w = _nai_dat.transform * (_nai_dat_skel.get_bone_global_pose(_nai_hand_L_id) * DoiBo._grip_L)
	var tgt_sag := (0.065 + sin(_walk_phase * TAU * 2.0) * 0.018) if ox_spd > 0.1 else 0.145
	var tgt_sway := (sin(_walk_phase * TAU) * 0.045) if ox_spd > 0.1 else sin(_t * 1.8) * 0.014
	var rdt := clampf(dt, 0.005, 0.04)
	_rope_sag_v += ((tgt_sag - _rope_sag) * 42.0 - _rope_sag_v * 9.5) * rdt
	_rope_sag = clampf(_rope_sag + _rope_sag_v * rdt, 0.03, 0.24)
	_rope_sway_v += ((tgt_sway - _rope_sway) * 28.0 - _rope_sway_v * 7.5) * rdt
	_rope_sway = clampf(_rope_sway + _rope_sway_v * rdt, -0.09, 0.09)
	_ve_day_thung(hand_w, m_L, m_R, _rope_sag, _rope_sway)


## Lọc Quaternion SLERP mượt toàn bộ khớp xương khi chuyển pha hoạt ảnh (0 giật khớp khi đổi động tác!).
static func _slerp_xuong_muot(sk: Skeleton3D, prev_rots: Array[Quaternion], prev_hips: Vector3, k: float) -> Vector3:
	var n := sk.get_bone_count()
	var id_h := sk.find_bone("hips")
	var cur_hips := sk.get_bone_pose_position(id_h) if id_h >= 0 else Vector3.ZERO
	if prev_rots.size() != n:
		prev_rots.resize(n)
		for i in n:
			prev_rots[i] = sk.get_bone_pose_rotation(i)
		return cur_hips
	var kf := clampf(k, 0.05, 1.0)
	for i in n:
		var q_tgt := sk.get_bone_pose_rotation(i)
		var q_s := prev_rots[i].slerp(q_tgt, kf)
		prev_rots[i] = q_s
		sk.set_bone_pose_rotation(i, q_s)
	if id_h >= 0:
		var h_s := prev_hips.lerp(cur_hips, kf)
		sk.set_bone_pose_position(id_h, h_s)
		return h_s
	return cur_hips


## Đặt trụ CylinderMesh (chiều cao 1.0) nối chính xác 2 điểm a -> b theo trục cột cục bộ (KHÔNG dùng .scaled() làm méo trục thế giới!)
static func _dat_tru_noi(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := maxf(d.length(), 0.05)
	var y_ax := d / l
	var ref := Vector3.UP if absf(y_ax.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var x_ax := ref.cross(y_ax).normalized()
	var z_ax := x_ax.cross(y_ax).normalized()
	mi.transform = Transform3D(Basis(x_ax, y_ax * l, z_ax), (a + b) * 0.5)


func _day_ngoai_bo_chuong(p: Vector3, ca_arr: PackedVector3Array, cb_arr: PackedVector3Array, cr_arr: PackedFloat32Array, cbias_arr: PackedVector3Array, n_c: int, rad: float) -> Vector3:
	for ci in n_c:
		var ca := ca_arr[ci]
		var cb := cb_arr[ci]
		var ab := cb - ca
		var l2 := ab.length_squared()
		var q := ca if l2 < 1e-8 else (ca + ab * clampf((p - ca).dot(ab) / l2, 0.0, 1.0))
		var diff := p - q
		var lim := cr_arr[ci] + rad
		var d2 := diff.length_squared()
		if d2 < lim * lim:
			var nrm := cbias_arr[ci] if d2 < 1e-6 else (diff / sqrt(d2))
			p = q + nrm * lim
	return p


func _ve_day_thung(hand: Vector3, m_l: Vector3, m_r: Vector3, sag: float, sway := 0.0, ve_doi_bo := true) -> void:
	# Gom capsule sống của các con bò trong chuồng để dây thừng dắt/buộc bò tuyệt đối không xuyên đầu/cổ/thân bò!
	var ca_arr := PackedVector3Array(); ca_arr.resize(24)
	var cb_arr := PackedVector3Array(); cb_arr.resize(24)
	var cbias_arr := PackedVector3Array(); cbias_arr.resize(24)
	var cr_arr := PackedFloat32Array(); cr_arr.resize(24)
	var n_c := 0
	var loc_inv := global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY
	var pairs_c := [[_bo_L, -1.0], [_bo_R, 1.0], [_bo_vang_buoc, 1.0]] if ve_doi_bo else [[_bo_vang_buoc, 1.0]]
	for pair_b in pairs_c:
		var bx: Node3D = pair_b[0]
		if is_instance_valid(bx) and bx.is_inside_tree() and bx.skel != null and bx.has_method("dien_capsules_day_cuong"):
			n_c = bx.dien_capsules_day_cuong(loc_inv * bx.skel.global_transform, ca_arr, cb_arr, cr_arr, cbias_arr, n_c, float(pair_b[1]))

	_day_mesh.clear_surfaces()
	_day_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	const N_SIDES := 5
	var cos_a := PackedFloat32Array(); var sin_a := PackedFloat32Array()
	cos_a.resize(N_SIDES + 1); sin_a.resize(N_SIDES + 1)
	for si in N_SIDES + 1:
		var ang := float(si) * TAU / float(N_SIDES)
		cos_a[si] = cos(ang); sin_a[si] = sin(ang)
	if ve_doi_bo:
		const N_SEG := 14
		var pts := PackedVector3Array(); pts.resize(N_SEG + 1)
		for tgt: Vector3 in [m_l, m_r]:
			var span := tgt - hand
			var span_side := Vector3(-span.z, 0.0, span.x)
			span_side = span_side.normalized() if span_side.length_squared() > 1e-5 else Vector3.RIGHT
			pts[0] = hand
			for k in range(1, N_SEG + 1):
				var f := float(k) / float(N_SEG)
				var bow := 4.0 * f * (1.0 - f)
				var cur := hand.lerp(tgt, f) + span_side * (bow * sway) + Vector3(0.0, -bow * sag, 0.0)
				if k < N_SEG and n_c > 0:
					cur = _day_ngoai_bo_chuong(cur, ca_arr, cb_arr, cr_arr, cbias_arr, n_c, 0.022)
				pts[k] = cur
			var rad_r := 0.0115
			var v_acc := 0.0
			for k in N_SEG:
				var p0 := pts[k]
				var p1 := pts[k + 1]
				var d_seg := p1 - p0
				var seg_len := d_seg.length()
				if seg_len < 1e-5:
					continue
				var dir := d_seg / seg_len
				var side_raw := dir.cross(Vector3.UP)
				var ax_u := side_raw.normalized() if side_raw.length_squared() > 1e-5 else Vector3.RIGHT
				var ax_v := ax_u.cross(dir).normalized()
				var v0 := v_acc * 4.2
				v_acc += seg_len
				var v1 := v_acc * 4.2
				for si in N_SIDES:
					var n0 := ax_u * cos_a[si] + ax_v * sin_a[si]
					var n1 := ax_u * cos_a[si + 1] + ax_v * sin_a[si + 1]
					var u0 := float(si) / float(N_SIDES)
					var u1 := float(si + 1) / float(N_SIDES)
					var a0 := p0 + n0 * rad_r; var b0 := p0 + n1 * rad_r
					var a1 := p1 + n0 * rad_r; var b1 := p1 + n1 * rad_r
					_day_mesh.surface_set_normal(n0); _day_mesh.surface_set_uv(Vector2(u0, v0)); _day_mesh.surface_add_vertex(a0)
					_day_mesh.surface_set_normal(n1); _day_mesh.surface_set_uv(Vector2(u1, v0)); _day_mesh.surface_add_vertex(b0)
					_day_mesh.surface_set_normal(n1); _day_mesh.surface_set_uv(Vector2(u1, v1)); _day_mesh.surface_add_vertex(b1)
					_day_mesh.surface_set_normal(n0); _day_mesh.surface_set_uv(Vector2(u0, v0)); _day_mesh.surface_add_vertex(a0)
					_day_mesh.surface_set_normal(n1); _day_mesh.surface_set_uv(Vector2(u1, v1)); _day_mesh.surface_add_vertex(b1)
					_day_mesh.surface_set_normal(n0); _day_mesh.surface_set_uv(Vector2(u0, v1)); _day_mesh.surface_add_vertex(a1)
	# Dây thừng buộc mũi con bò vàng sân trái dạng ống tròn bện sợi nối thẳng tới thanh cọc gỗ (-4.05, 1.15, 5.20)!
	if is_instance_valid(_bo_vang_buoc) and _bo_vang_buoc.is_inside_tree():
		var bv_m: Vector3 = to_local(_bo_vang_buoc.call("diem_day_cuong_global"))
		var coc_p := Vector3(-4.05, 1.15, 5.20)
		var prev_v := bv_m
		var rad_v := 0.0085
		var vv_acc := 0.0
		for k in range(1, 11):
			var f := float(k) / 10.0
			var bow := 4.0 * f * (1.0 - f)
			var cur_v := bv_m.lerp(coc_p, f) + Vector3(sin(_t * 1.4) * 0.010 * bow, -0.14 * bow, 0.0)
			if k < 10 and n_c > 0:
				cur_v = _day_ngoai_bo_chuong(cur_v, ca_arr, cb_arr, cr_arr, cbias_arr, n_c, 0.016)
			var dv_raw := cur_v - prev_v
			var dv_len := dv_raw.length()
			if dv_len > 1e-5:
				var dv := dv_raw / dv_len
				var sv_raw := dv.cross(Vector3.UP)
				var sv := sv_raw.normalized() if sv_raw.length_squared() > 1e-5 else Vector3.RIGHT
				var uv_ax := sv.cross(dv).normalized()
				var tv0 := vv_acc * 4.5
				vv_acc += dv_len
				var tv1 := vv_acc * 4.5
				for si in N_SIDES:
					var n0 := sv * cos_a[si] + uv_ax * sin_a[si]
					var n1 := sv * cos_a[si + 1] + uv_ax * sin_a[si + 1]
					var u0 := float(si) / float(N_SIDES)
					var u1 := float(si + 1) / float(N_SIDES)
					_day_mesh.surface_set_normal(n0); _day_mesh.surface_set_uv(Vector2(u0, tv0)); _day_mesh.surface_add_vertex(prev_v + n0 * rad_v)
					_day_mesh.surface_set_normal(n1); _day_mesh.surface_set_uv(Vector2(u1, tv0)); _day_mesh.surface_add_vertex(prev_v + n1 * rad_v)
					_day_mesh.surface_set_normal(n1); _day_mesh.surface_set_uv(Vector2(u1, tv1)); _day_mesh.surface_add_vertex(cur_v + n1 * rad_v)
					_day_mesh.surface_set_normal(n0); _day_mesh.surface_set_uv(Vector2(u0, tv0)); _day_mesh.surface_add_vertex(prev_v + n0 * rad_v)
					_day_mesh.surface_set_normal(n1); _day_mesh.surface_set_uv(Vector2(u1, tv1)); _day_mesh.surface_add_vertex(cur_v + n1 * rad_v)
					_day_mesh.surface_set_normal(n0); _day_mesh.surface_set_uv(Vector2(u0, tv1)); _day_mesh.surface_add_vertex(cur_v + n0 * rad_v)
			prev_v = cur_v
	_day_mesh.surface_end()


## Điểm nhìn gợi ý trong không gian thế giới cho Cutscene & Camera tham quan Chuồng Bò!
func diem_tam_doi_bo_world() -> Vector3:
	return to_global((_bo_L.position + _bo_R.position) * 0.5 + Vector3(0.0, 1.05, 0.0))


func diem_ach_world() -> Vector3:
	return to_global(_ach_dong.position)


func diem_nai_dat_world() -> Vector3:
	return to_global(_nai_dat.position + Vector3(0.0, 1.25, 0.0))


# ---------------- CÁC TƯ THẾ DIỄN HOẠT 36 XƯƠNG CHUẨN REST-VECTOR MAKEHUMAN (0 A-POSE, 0 LƠ LỬNG KHĂN!) ----------------
static func _rot(sk: Skeleton3D, ten: String, eul: Vector3) -> void:
	var idx := sk.find_bone(ten)
	if idx >= 0:
		sk.set_bone_pose_rotation(idx, Quaternion.from_euler(eul))


## Xếp gọn 4 gốc khăn rằn ôm êm lên vai & gáy (KHÔNG bị vòng khăn nổi lơ lửng!)
static func _xep_khan(sk: Skeleton3D) -> void:
	_rot(sk, "khan_neck_L0", Vector3(0.32, 0.12, -0.22))
	_rot(sk, "khan_neck_R0", Vector3(0.32, -0.12, 0.22))
	_rot(sk, "khan_head_L0", Vector3(-0.24, 0.08, -0.10))
	_rot(sk, "khan_head_R0", Vector3(-0.24, -0.08, 0.10))


## Giải Analytic 2-Bone Leg IK chuẩn giải phẫu (0 gập gối ngược, bàn chân đặt phẳng 100% trên đất, bù góc chụm trong MakeHuman!)
static func _giai_ik_chan_chuong(sk: Skeleton3D, side: float, hips_pos: Vector3, hips_q: Quaternion, target_ankle: Vector3, foot_pitch := 0.0, toe_bend := 0.0) -> void:
	var suf := "L" if side < 0.0 else "R"
	var id_th := sk.find_bone("thigh_" + suf)
	var id_sh := sk.find_bone("shin_" + suf)
	var id_ft := sk.find_bone("foot_" + suf)
	var id_to := sk.find_bone("toe_" + suf)
	if id_th < 0 or id_sh < 0 or id_ft < 0:
		return
	var thigh_off := sk.get_bone_rest(id_th).origin
	var v_th_rest := sk.get_bone_rest(id_sh).origin
	var v_sh_rest := sk.get_bone_rest(id_ft).origin
	var l_th := v_th_rest.length()
	var l_sh := v_sh_rest.length()
	var H := hips_pos + hips_q * thigh_off
	var D := target_ankle - H
	var l_sum := l_th + l_sh
	var d := clampf(D.length(), absf(l_th - l_sh) + 0.12, l_sum * 0.992)
	var dir := D.normalized() if D.length_squared() > 1e-6 else Vector3.DOWN
	var cos_a := clampf((l_th * l_th + d * d - l_sh * l_sh) / (2.0 * l_th * d), -1.0, 1.0)
	var a := acos(cos_a)
	var pole := Vector3(side * 0.14, 0.04, -1.0).normalized()
	var pole_perp := pole - dir * pole.dot(dir)
	pole_perp = pole_perp.normalized() if pole_perp.length_squared() > 1e-5 else Vector3(0.0, 0.0, -1.0)
	var K := H + (dir * cos(a) + pole_perp * sin(a)) * l_th
	var T := H + dir * d

	var rest_th_b := DoiBo._basis_tu_truc(v_th_rest, Vector3(0.0, 0.0, -1.0))
	var tgt_th_b := DoiBo._basis_tu_truc(K - H, pole_perp)
	var q_th_w := (tgt_th_b * rest_th_b.inverse()).get_rotation_quaternion()
	sk.set_bone_pose_rotation(id_th, hips_q.inverse() * q_th_w)

	var rest_sh_b := DoiBo._basis_tu_truc(v_sh_rest, Vector3(0.0, 0.0, -1.0))
	var tgt_sh_b := DoiBo._basis_tu_truc(T - K, pole_perp)
	var q_sh_w := (tgt_sh_b * rest_sh_b.inverse()).get_rotation_quaternion()
	sk.set_bone_pose_rotation(id_sh, q_th_w.inverse() * q_sh_w)

	var foot_w := Quaternion.from_euler(Vector3(foot_pitch, -side * 0.28, 0.0))
	sk.set_bone_pose_rotation(id_ft, q_sh_w.inverse() * foot_w)
	if id_to >= 0:
		sk.set_bone_pose_rotation(id_to, Quaternion(Vector3.RIGHT, clampf(toe_bend, -0.20, 0.50)))


## Đặt hông + 2 chân đứng bám phẳng mặt đất (mở mũi chân +5° tự nhiên, gối chùng nhẹ không cứng đờ!)
static func _dat_chan_dung(sk: Skeleton3D, hips_off := Vector3(0.0, -0.025, 0.0), hips_eul := Vector3.ZERO, foot_z_L := -0.02, foot_z_R := 0.03) -> Array:
	var id_h := sk.find_bone("hips")
	var id_ft := sk.find_bone("foot_L")
	var ankle_h := sk.get_bone_global_rest(id_ft).origin.y if id_ft >= 0 else 0.0686
	var hr := sk.get_bone_rest(id_h).origin if id_h >= 0 else Vector3(0.0, 0.90, 0.0)
	var hips_pos := hr + hips_off
	var hips_q := Quaternion.from_euler(hips_eul)
	if id_h >= 0:
		sk.set_bone_pose_position(id_h, hips_pos)
		sk.set_bone_pose_rotation(id_h, hips_q)
	_giai_ik_chan_chuong(sk, -1.0, hips_pos, hips_q, Vector3(-0.145, ankle_h, foot_z_L), 0.0, -0.04)
	_giai_ik_chan_chuong(sk, 1.0, hips_pos, hips_q, Vector3(0.145, ankle_h, foot_z_R), 0.0, -0.04)
	return [hips_pos, hips_q]


## Tính xoay toàn cục của chest sau khi đã đặt hips, spine, chest để khớp vai/cánh tay KHÔNG sai hệ tọa độ!
static func _lay_q_chest(sk: Skeleton3D, hips_q: Quaternion) -> Quaternion:
	var q := hips_q
	for bn: String in ["spine", "chest"]:
		var bi := sk.find_bone(bn)
		if bi >= 0:
			q = q * sk.get_bone_pose_rotation(bi)
	return q


## Hướng cánh tay trên + cẳng tay CHỐNG XOẮN KHUỶU (_basis_tu_truc) + bù sấp bàn tay MakeHuman qua forearm_twist_L/R + ngắm chuẩn cán xà-lul!
static func _aim_arm(sk: Skeleton3D, is_right: bool, u_dir: Vector3, f_dir: Vector3, q_chest := Quaternion.IDENTITY, aim_stick := Vector3.ZERO, custom_pole := Vector3.ZERO) -> void:
	var side := 1.0 if is_right else -1.0
	var suf := "R" if is_right else "L"
	var ic := sk.find_bone("clavicle_" + suf)
	var iu := sk.find_bone("upperarm_" + suf)
	var iff := sk.find_bone("forearm_" + suf)
	var itw := sk.find_bone("forearm_twist_" + suf)
	var ih := sk.find_bone("hand_" + suf)
	if iu < 0 or iff < 0 or ih < 0:
		return
	var clav_retract := side * clampf(u_dir.normalized().z * 0.22, -0.14, 0.18)
	var q_cl := Quaternion.from_euler(Vector3(0.0, clav_retract, side * 0.05))
	if ic >= 0:
		sk.set_bone_pose_rotation(ic, q_cl)
	var q_par := q_chest * q_cl

	var v_u_rest := sk.get_bone_rest(iff).origin.normalized()
	var v_f_rest := ((sk.get_bone_rest(itw).origin + sk.get_bone_rest(ih).origin) if itw >= 0 else sk.get_bone_rest(ih).origin).normalized()
	var rest_el := v_u_rest - v_f_rest
	if rest_el.length_squared() < 1e-4:
		rest_el = Vector3(side * 0.6, -0.4, 0.7)

	var u_t := u_dir.normalized()
	var f_t := f_dir.normalized()
	var pole := custom_pole.normalized() if custom_pole.length_squared() > 1e-4 else Vector3(side * 0.72, -0.52, 0.46).normalized()
	var rest_u_b := DoiBo._basis_tu_truc(v_u_rest, rest_el)
	var tgt_u_b := DoiBo._basis_tu_truc(u_t, pole)
	var q_u_w := (tgt_u_b * rest_u_b.inverse()).get_rotation_quaternion()
	sk.set_bone_pose_rotation(iu, q_par.inverse() * q_u_w)

	var rest_f_b := DoiBo._basis_tu_truc(v_f_rest, rest_el)
	var tgt_f_b := DoiBo._basis_tu_truc(f_t, pole)
	var q_f_w := (tgt_f_b * rest_f_b.inverse()).get_rotation_quaternion()

	if is_right and aim_stick.length_squared() > 1e-4:
		var aim_n := aim_stick.normalized()
		var grip_ax := DoiBo._grip_axis_R.normalized()
		var g0 := q_f_w * grip_ax
		var g_perp := g0 - f_t * g0.dot(f_t)
		var a_perp := aim_n - f_t * aim_n.dot(f_t)
		var roll_ang := 0.0
		if g_perp.length_squared() > 1e-4 and a_perp.length_squared() > 1e-4:
			roll_ang = clampf(atan2(f_t.dot(g_perp.normalized().cross(a_perp.normalized())), g_perp.normalized().dot(a_perp.normalized())), deg_to_rad(-102.0), deg_to_rad(102.0))
		if itw >= 0:
			var q_f_el := Quaternion(f_t, roll_ang * 0.30) * q_f_w
			var q_f_full := Quaternion(f_t, roll_ang) * q_f_w
			sk.set_bone_pose_rotation(iff, q_u_w.inverse() * q_f_el)
			sk.set_bone_pose_rotation(itw, q_f_el.inverse() * q_f_full)
			q_f_w = q_f_full
		else:
			q_f_w = Quaternion(f_t, roll_ang) * q_f_w
			sk.set_bone_pose_rotation(iff, q_u_w.inverse() * q_f_w)
		var aim_in_f := (q_f_w.inverse() * aim_n).normalized()
		var q_raw := Quaternion(grip_ax, aim_in_f) if grip_ax.dot(aim_in_f) > -0.995 else Quaternion(Vector3.UP, PI)
		var raw_ang := q_raw.get_angle()
		var max_w := deg_to_rad(32.0)
		sk.set_bone_pose_rotation(ih, q_raw if raw_ang <= max_w else Quaternion.IDENTITY.slerp(q_raw, max_w / maxf(raw_ang, 1e-4)))
	else:
		# Bù góc sấp rest pose MakeHuman (+52° ngửa nhẹ về thế bắt tay tự nhiên, lòng bàn tay hướng vào thân -> hết tay vặn kiểu ma-nơ-canh!)
		var sup_ang := side * deg_to_rad(52.0)
		if itw >= 0:
			var q_f_el := Quaternion(f_t, sup_ang * 0.30) * q_f_w
			var q_f_full := Quaternion(f_t, sup_ang) * q_f_w
			sk.set_bone_pose_rotation(iff, q_u_w.inverse() * q_f_el)
			sk.set_bone_pose_rotation(itw, q_f_el.inverse() * q_f_full)
		else:
			sk.set_bone_pose_rotation(iff, q_u_w.inverse() * (Quaternion(f_t, sup_ang) * q_f_w))
		sk.set_bone_pose_rotation(ih, Quaternion.from_euler(Vector3(0.04, -side * 0.06, 0.0)))


func _tu_the_vuot_bo(sk: Skeleton3D, t_now: float, _u: float) -> void:
	sk.reset_bone_poses()
	_xep_khan(sk)
	var pat := sin(t_now * 4.5) * 0.10
	var hp := _dat_chan_dung(sk, Vector3(0.0, -0.028, 0.0), Vector3(-0.04, 0.0, 0.0), -0.03, 0.04)
	_rot(sk, "spine", Vector3(-0.07, -0.10, 0.0))
	_rot(sk, "chest", Vector3(-0.05, -0.08, 0.0))
	_rot(sk, "head", Vector3(0.06, -0.08, 0.0))
	var qc := _lay_q_chest(sk, hp[1])
	_aim_arm(sk, true, Vector3(0.24, -0.42 + pat, -0.86), Vector3(-0.08, -0.18 + pat, -0.98), qc)
	_aim_arm(sk, false, Vector3(-0.22, -0.92, -0.24), Vector3(-0.08, -0.78, -0.60), qc)


func _tu_the_khieng_ach(sk: Skeleton3D, t_now: float, drop_k: float) -> void:
	sk.reset_bone_poses()
	_xep_khan(sk)
	var y_u := lerpf(0.05, -0.32, drop_k) + sin(t_now * 3.0) * 0.03
	var hp := _dat_chan_dung(sk, Vector3(0.0, -0.045 - 0.06 * drop_k, 0.03 * drop_k), Vector3(-0.06 - 0.08 * drop_k, 0.0, 0.0), -0.05, 0.05)
	_rot(sk, "spine", Vector3(-0.08 - 0.10 * drop_k, 0.0, 0.0))
	_rot(sk, "chest", Vector3(-0.06 - 0.06 * drop_k, 0.0, 0.0))
	_rot(sk, "head", Vector3(0.08 + 0.08 * drop_k, 0.0, 0.0))
	var qc := _lay_q_chest(sk, hp[1])
	_aim_arm(sk, false, Vector3(-0.24, y_u, -0.92), Vector3(-0.04, y_u + 0.24, -0.94), qc)
	_aim_arm(sk, true, Vector3(0.24, y_u, -0.92), Vector3(0.04, y_u + 0.24, -0.94), qc)


func _tu_the_giu_day(sk: Skeleton3D, t_now: float) -> void:
	sk.reset_bone_poses()
	_xep_khan(sk)
	var sw := sin(t_now * 2.2) * 0.04
	var hp := _dat_chan_dung(sk, Vector3(0.0, -0.030, 0.01), Vector3(-0.04, 0.04, 0.0), -0.04, 0.05)
	_rot(sk, "spine", Vector3(-0.06, 0.08, 0.0))
	_rot(sk, "chest", Vector3(-0.04, 0.06, 0.0))
	_rot(sk, "head", Vector3(0.05, 0.14, 0.0))
	var qc := _lay_q_chest(sk, hp[1])
	_aim_arm(sk, false, Vector3(-0.26, -0.48 + sw, -0.82), Vector3(0.08, -0.22, -0.96), qc)
	_aim_arm(sk, true, Vector3(0.28, -0.72, -0.58), Vector3(0.10, -0.28, -0.95), qc, Vector3(0.14, 0.58, -0.80))


func _tu_the_buoc_bua(sk: Skeleton3D, t_now: float) -> void:
	# Dáng nông dân ngồi xổm/cúi người về TRƯỚC (-X pitch!) buộc dây mây vào chốt cán bừa — 2 chân 2-Bone IK trụ vững trên đất (0 ngửa lưng, 0 gập gối ngược!)
	sk.reset_bone_poses()
	_xep_khan(sk)
	var tie := sin(t_now * 6.5) * 0.10
	var hp := _dat_chan_dung(sk, Vector3(0.0, -0.34, 0.14), Vector3(-0.22, 0.0, 0.0), -0.18, 0.18)
	_rot(sk, "spine", Vector3(-0.30, 0.0, 0.0))
	_rot(sk, "chest", Vector3(-0.24, 0.0, 0.0))
	_rot(sk, "neck", Vector3(0.16, 0.0, 0.0))
	_rot(sk, "head", Vector3(0.24, 0.0, 0.0))
	var qc := _lay_q_chest(sk, hp[1])
	_aim_arm(sk, false, Vector3(-0.22, -0.74, -0.64), Vector3(0.16, -0.56 + tie, -0.80), qc)
	_aim_arm(sk, true, Vector3(0.22, -0.74, -0.64), Vector3(-0.16, -0.56 - tie, -0.80), qc)


func _tu_the_dat_bo_buoc_di(sk: Skeleton3D, ph: float) -> void:
	# Dáng nài bò bước đi bằng 2-Bone Leg IK thật (gối gập chuẩn về trước, bàn chân nhấc-đặt tự nhiên, tay trái kéo dây sau, tay phải cầm xà-lul tự nhiên!)
	sk.reset_bone_poses()
	_xep_khan(sk)
	var id_h := sk.find_bone("hips")
	var id_ft := sk.find_bone("foot_L")
	var ankle_h := sk.get_bone_global_rest(id_ft).origin.y if id_ft >= 0 else 0.0686
	var hr := sk.get_bone_rest(id_h).origin if id_h >= 0 else Vector3(0.0, 0.90, 0.0)
	var s := sin(ph * TAU)
	var c := cos(ph * TAU)
	var half_st := 0.25
	var lift_L := maxf(c, 0.0) * 0.095
	var lift_R := maxf(-c, 0.0) * 0.095
	var z_L := -s * half_st
	var z_R := s * half_st
	var fp_L := (0.18 if s > 0.4 else (-0.22 if s < -0.4 else 0.0)) if lift_L < 0.01 else lerpf(-0.16, 0.16, clampf((s + 1.0) * 0.5, 0.0, 1.0))
	var fp_R := (0.18 if -s > 0.4 else (-0.22 if -s < -0.4 else 0.0)) if lift_R < 0.01 else lerpf(-0.16, 0.16, clampf((-s + 1.0) * 0.5, 0.0, 1.0))
	var heel_L := maxf(-sin(fp_L), 0.0) * 0.085 if lift_L < 0.01 else 0.0
	var heel_R := maxf(-sin(fp_R), 0.0) * 0.085 if lift_R < 0.01 else 0.0
	var bob := absf(c) * 0.026 - 0.052
	var hips_pos := hr + Vector3(s * 0.016, bob, 0.01)
	var hips_q := Quaternion.from_euler(Vector3(-0.06, -s * 0.12, -s * 0.03))
	if id_h >= 0:
		sk.set_bone_pose_position(id_h, hips_pos)
		sk.set_bone_pose_rotation(id_h, hips_q)
	_giai_ik_chan_chuong(sk, -1.0, hips_pos, hips_q, Vector3(-0.125, ankle_h + lift_L + heel_L, z_L), fp_L, maxf(-fp_L, 0.0) * 0.85)
	_giai_ik_chan_chuong(sk, 1.0, hips_pos, hips_q, Vector3(0.125, ankle_h + lift_R + heel_R, z_R), fp_R, maxf(-fp_R, 0.0) * 0.85)
	_rot(sk, "spine", Vector3(-0.06 + sin(ph * TAU * 2.0) * 0.014, s * 0.11, 0.025 * s))
	_rot(sk, "chest", Vector3(-0.04 + sin(ph * TAU * 2.0 - 0.5) * 0.012, 0.14 + s * 0.06, -0.015 * s))
	_rot(sk, "neck", Vector3(0.03, 0.10 - s * 0.04, 0.0))
	_rot(sk, "head", Vector3(0.04, 0.16 - s * 0.05, 0.0))
	var qc := _lay_q_chest(sk, hips_q)
	# Tay trái gập khuỷu tự nhiên (~116°) nắm căng dây mũi dắt đôi bò + nhún nhẹ theo bước chân (0 xoắn vai, 0 lòi da!)
	_aim_arm(sk, false, Vector3(-0.26, -0.86, 0.40 + s * 0.06), Vector3(-0.14, -0.24 + c * 0.03, 0.96), qc, Vector3.ZERO, Vector3(-0.78, -0.54, 0.30))
	# Tay phải vung đối pha bước chân nhẹ nhàng bên hông cầm xà-lul hướng chếch lên trước theo đúng trục nắm đấm thật!
	var arm_r_sw := -s * 0.13
	_aim_arm(sk, true, Vector3(0.22, -0.92, -0.24 + arm_r_sw), Vector3(0.15, -0.18 + maxf(-s, 0.0) * 0.06, -0.97 + arm_r_sw * 0.35), qc, Vector3(0.14, 0.58 + arm_r_sw * 0.25, -0.80))


## Thổi sinh khí tự nhiên cho 3 nhân vật Chuồng Bò (chớp mắt lệch pha 16ms, đảo mắt liếc vi mô, hơi thở lồng ngực & sắc thái mỉm cười thật!)
static func _cap_nhat_sinh_khi_nguoi(sk: Skeleton3D, mi_n: MeshInstance3D, t_now: float, ph_off: float, look_yaw := 0.0, smile_k := 0.18) -> void:
	if sk == null:
		return
	var br := sin(t_now * 2.15 + ph_off) * 0.014
	var id_ch := sk.find_bone("chest")
	if id_ch >= 0:
		sk.set_bone_pose_rotation(id_ch, sk.get_bone_pose_rotation(id_ch) * Quaternion(Vector3.RIGHT, br))
	var sac_x := sin(t_now * 0.85 + ph_off * 2.1) * 0.09 + sin(t_now * 2.3 + ph_off) * 0.04
	var sac_y := cos(t_now * 0.62 + ph_off * 1.4) * 0.045
	var q_eye := Quaternion.from_euler(Vector3(clampf(sac_y, -0.16, 0.16), clampf(look_yaw + sac_x, -0.26, 0.26), 0.0))
	var id_eL := sk.find_bone("eye_L")
	var id_eR := sk.find_bone("eye_R")
	if id_eL >= 0:
		sk.set_bone_pose_rotation(id_eL, q_eye)
	if id_eR >= 0:
		sk.set_bone_pose_rotation(id_eR, q_eye)
	if mi_n == null or not is_instance_valid(mi_n):
		return
	var cyc := fposmod(t_now + ph_off * 1.37, 3.6)
	var bl_L := sin(clampf(cyc / 0.18, 0.0, 1.0) * PI) if cyc < 0.18 else 0.0
	var bl_R := sin(clampf((cyc - 0.015) / 0.18, 0.0, 1.0) * PI) if (cyc >= 0.015 and cyc < 0.195) else 0.0
	var bL := mi_n.find_blend_shape_by_name("blink_L")
	var bR := mi_n.find_blend_shape_by_name("blink_R")
	var bSm := mi_n.find_blend_shape_by_name("smirk_charm")
	var bBr := mi_n.find_blend_shape_by_name("breath_flare")
	if bL >= 0:
		mi_n.set_blend_shape_value(bL, bl_L)
	if bR >= 0:
		mi_n.set_blend_shape_value(bR, bl_R)
	if bSm >= 0:
		mi_n.set_blend_shape_value(bSm, smile_k)
	if bBr >= 0:
		mi_n.set_blend_shape_value(bBr, 0.18 + maxf(sin(t_now * 2.15 + ph_off), 0.0) * 0.25)


func _tu_the_vay_tay(sk: Skeleton3D, t_now: float) -> void:
	sk.reset_bone_poses()
	_xep_khan(sk)
	var wv := sin(t_now * 7.5) * 0.20
	var hp := _dat_chan_dung(sk, Vector3(0.0, -0.024, 0.0), Vector3(-0.02, 0.0, 0.0), -0.03, 0.03)
	_rot(sk, "spine", Vector3(-0.03, 0.04, 0.0))
	_rot(sk, "head", Vector3(0.04, 0.12, 0.0))
	var qc := _lay_q_chest(sk, hp[1])
	_aim_arm(sk, false, Vector3(-0.20, -0.94, -0.18), Vector3(-0.08, -0.86, -0.48), qc)
	_aim_arm(sk, true, Vector3(0.56, 0.62, -0.36), Vector3(0.20 + wv, 0.94, -0.24), qc, Vector3.ZERO, Vector3(0.68, -0.64, 0.34))


func _tu_the_chu_bo_tiep_tra(sk: Skeleton3D, t_now: float) -> void:
	if sk == null:
		return
	sk.reset_bone_poses()
	_xep_khan(sk)
	var sw := sin(t_now * 1.45) * 0.06
	var hp := _dat_chan_dung(sk, Vector3(0.0, -0.024, 0.0), Vector3(-0.03, 0.0, 0.0), -0.02, 0.04)
	_rot(sk, "spine", Vector3(-0.04, -0.08, 0.0))
	_rot(sk, "head", Vector3(0.04, -0.14 + sw, 0.0))
	var qc := _lay_q_chest(sk, hp[1])
	# Tay trái khoan thai thả lỏng bên hông; tay phải nâng nhẹ chỉ về phía đôi bò đua tự hào!
	_aim_arm(sk, false, Vector3(-0.24, -0.86, -0.26), Vector3(-0.10, -0.62, -0.76), qc)
	_aim_arm(sk, true, Vector3(0.24, -0.44 + sw * 0.5, -0.84), Vector3(-0.06, 0.12 + sw, -0.98), qc)


## Tạo bảng tên gỗ xẻ thô 3 tấm cũ phong hóa phẳng mặt chữ, đầu ván sứt nhẹ & 2 dây thép treo lên xà hiên (100% rõ chữ!)
static func _tao_bang_ten_go_cu() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plank_ys := [0.192, 0.0, -0.192]
	var plank_ws := [3.98, 3.88, 3.94]
	var plank_cols := [Color(0.42, 0.29, 0.18), Color(0.36, 0.24, 0.15), Color(0.32, 0.21, 0.13)]
	for pi in 3:
		var rot_p := Basis.from_euler(Vector3(0.0, 0.0, (float(pi) - 1.0) * 0.004))
		KT.hop(st, Vector3((float(pi) - 1.0) * 0.025, plank_ys[pi], 0.0), Vector3(plank_ws[pi], 0.184, 0.064), plank_cols[pi], rot_p)
	# 2 nẹp gỗ đóng mặt sau giữ 3 tấm ván + 2 sợi dây thép/mây treo chéo lên xà hiên
	for sx: float in [-1.45, 1.45]:
		KT.hop(st, Vector3(sx, 0.0, -0.044), Vector3(0.11, 0.56, 0.032), Color(0.28, 0.18, 0.11))
		KT._tru_noi(st, Vector3(sx, 0.26, -0.02), Vector3(sx * 0.96, 0.46, -0.34), 0.009, 0.009, Color(0.14, 0.12, 0.10), 5)
	st.generate_normals()
	var m := st.commit()
	m.surface_set_material(0, XomAG.mat_chuong_mien_tay(1))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


## Tạo mặt sân đất 3D gồ ghề có viền alpha hòa nhiễu (nằm gọn TRÊN mặt đất thật -> 0 BAO GIỜ có đường cắt đa giác cứng!)
func _tao_san_dat_go_ghe() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 36
	var nz := 28
	var x0 := -11.6
	var x1 := 11.6
	var z0 := -5.4
	var z1 := 13.6

	var pts: Array = []
	var cols: Array = []
	for iz in nz + 1:
		var vz := float(iz) / float(nz)
		var lz := lerpf(z0, z1, vz)
		var row_p: Array[Vector3] = []
		var row_c: Array[Color] = []
		for ix in nx + 1:
			var ux := float(ix) / float(nx)
			var lx := lerpf(x0, x1, ux)
			var y_base := _y_dat_local(lx, lz)

			# Rìa ngoài mờ dần bằng alpha-feather mềm qua 2.8 m (luôn cao hơn địa hình +0.010 m -> 0 cạnh cắt địa hình!)
			var dx_edge := minf(lx - x0, x1 - lx)
			var dz_edge := minf(lz - z0, z1 - lz)
			var rim_k := smoothstep(0.0, 2.8, minf(dx_edge, dz_edge))

			# Vùng nền xi măng trung tâm: giảm nhẹ alpha & bám thấp dưới nền để 0 z-fight!
			var in_slab := (1.0 - smoothstep(5.3, 6.0, absf(lx))) * (1.0 - smoothstep(2.75, 3.40, absf(lz - 0.20)))
			var n_bump := XomAG._organ_noise(lx * 0.52, 1.3, lz * 0.52) * 0.022 + XomAG._organ_noise(lx * 1.45, 4.7, lz * 1.45) * 0.010

			# Gờ đất bùn đắp nhẹ dọc mép ngoài nền xi măng
			var curb_front := exp(-pow((lz - 3.38) / 0.62, 2.0)) * (1.0 - smoothstep(5.2, 6.6, absf(lx)))
			var curb_side := exp(-pow((absf(lx) - 6.02) / 0.58, 2.0)) * (1.0 - smoothstep(2.6, 3.8, absf(lz - 0.20)))
			var curb_mound := (curb_front + curb_side) * 0.036

			# Hai vệt móng bò & răng bừa dẫn từ cửa chuồng ra sân đua (lx ≈ ±0.66, lz = 3.4..12.2)
			var in_lane_z := smoothstep(3.0, 4.4, lz) * (1.0 - smoothstep(10.8, 13.2, lz))
			var rut_l := exp(-pow((lx - 0.66) / 0.45, 2.0))
			var rut_r := exp(-pow((lx + 0.66) / 0.45, 2.0))
			var berm_c := exp(-pow(lx / 0.36, 2.0)) + exp(-pow((absf(lx) - 1.38) / 0.42, 2.0))
			var rut_y := (-0.012 * (rut_l + rut_r) + 0.022 * berm_c) * in_lane_z

			var eave_drip := exp(-pow((lz - 3.78) / 0.34, 2.0)) * (1.0 - smoothstep(5.6, 6.8, absf(lx)))

			# 3 vũng nước đọng bóng mềm: chân 2 lu nước (5.95, 2.85), sân trước-phải (1.15, 4.85), gần cọc buộc bò (-3.95, 4.70)
			var p1 := exp(-Vector2(lx - 5.95, lz - 2.85).length_squared() / 2.4)
			var p2 := exp(-Vector2(lx - 1.15, lz - 4.85).length_squared() / 2.1)
			var p3 := exp(-Vector2(lx + 3.95, lz - 4.70).length_squared() / 1.5)
			var puddle_w := clampf(p1 * 1.15 + p2 * 0.90 + p3 * 0.78 + eave_drip * 0.42, 0.0, 1.0)

			var churn_w := clampf((rut_l + rut_r) * in_lane_z * 0.92 + curb_front * 0.65 + p1 * 0.8 + p3 * 0.85 + exp(-Vector2(lx + 7.6, lz - 2.8).length_squared() / 6.0) * 0.55, 0.0, 1.0)

			var m_hay := exp(-Vector2(lx + 7.3, lz + 1.4).length_squared() / 5.5)
			var m_cart := exp(-Vector2(lx + 7.65, lz - 2.05).length_squared() / 4.2)
			var m_vine := exp(-Vector2(lx - 7.4, lz - 4.0).length_squared() / 5.0)
			var moss_w := clampf(curb_side * 0.85 + curb_front * 0.40 + m_hay * 0.75 + m_cart * 0.55 + m_vine * 0.75, 0.0, 1.0)

			var dy := maxf(0.010, 0.022 + (n_bump + curb_mound + rut_y - puddle_w * 0.010) * rim_k)
			var py := y_base + dy * (1.0 - in_slab) - in_slab * 0.02
			var alpha_v := rim_k * (1.0 - in_slab * 0.95)
			row_p.append(Vector3(lx, py, lz))
			row_c.append(Color(puddle_w * rim_k, churn_w * rim_k, moss_w * rim_k, alpha_v))
		pts.append(row_p)
		cols.append(row_c)

	var nrms: Array = []
	for iz in nz + 1:
		var nrow: Array[Vector3] = []
		var iz0 := maxi(iz - 1, 0); var iz1 := mini(iz + 1, nz)
		for ix in nx + 1:
			var ix0 := maxi(ix - 1, 0); var ix1 := mini(ix + 1, nx)
			var d_x: Vector3 = pts[iz][ix1] - pts[iz][ix0]
			var d_z: Vector3 = pts[iz1][ix] - pts[iz0][ix]
			var n := d_z.cross(d_x)
			nrow.append(n.normalized() if n.length_squared() > 1e-8 else Vector3.UP)
		nrms.append(nrow)

	# Tách vùng lõi đặc (4 góc alpha >= 0.82 -> edge_alpha == 1.0 tuyệt đối!) thành 2 surface Opaque:
	# - Lõi KHÔ (4 góc wet_w <= 0.25 -> m_puddle == 0 tuyệt đối, ~85% sân): shader không Clearcoat!
	# - Lõi ƯỚT (vũng nước): giữ Clearcoat phản chiếu; viền ngoài giữ blend_mix mượt!
	var st_kho := SurfaceTool.new()
	st_kho.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_op := SurfaceTool.new()
	st_op.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_kho := false
	var has_op := false
	var has_tr := false
	for iz in nz:
		for ix in nx:
			var c00: Color = cols[iz][ix]
			var c10: Color = cols[iz][ix + 1]
			var c11: Color = cols[iz + 1][ix + 1]
			var c01: Color = cols[iz + 1][ix]
			var is_solid := (c00.a >= 0.82 and c10.a >= 0.82 and c11.a >= 0.82 and c01.a >= 0.82)
			var is_dry := is_solid and (c00.r <= 0.25 and c10.r <= 0.25 and c11.r <= 0.25 and c01.r <= 0.25)
			var dst_st := st_kho if is_dry else (st_op if is_solid else st)
			if is_dry:
				has_kho = true
			elif is_solid:
				has_op = true
			else:
				has_tr = true
			XomAG._smooth_quad(
				dst_st,
				pts[iz][ix], pts[iz][ix + 1], pts[iz + 1][ix + 1], pts[iz + 1][ix],
				nrms[iz][ix], nrms[iz][ix + 1], nrms[iz + 1][ix + 1], nrms[iz + 1][ix],
				c00, c10, c11, c01
			)

	var m := ArrayMesh.new()
	if has_kho:
		st_kho.index()
		st_kho.commit(m)
		m.surface_set_material(m.get_surface_count() - 1, XomAG.mat_chuong_san_dat_kho())
	if has_op:
		st_op.index()
		st_op.commit(m)
		m.surface_set_material(m.get_surface_count() - 1, XomAG.mat_chuong_san_dat_dac())
	if has_tr:
		st.index()
		st.commit(m)
		m.surface_set_material(m.get_surface_count() - 1, XomAG.mat_chuong_mien_tay(7))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Tạo 26 bụi cỏ dại lá bản dẹt cong tự nhiên ven mép nền/cọc/cây rơm + 22 cục đất/gạch vỡ (1 draw call, 0 kim nhựa cứng!)
func _tao_co_dai_san() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9031
	var spots := [
		Vector2(-5.95, 3.25), Vector2(-4.45, 3.30), Vector2(-2.75, 3.25), Vector2(2.65, 3.25), Vector2(5.85, 3.35),
		Vector2(-5.90, 1.55), Vector2(-5.95, -0.85), Vector2(-6.60, -2.55), Vector2(-8.35, -1.90), Vector2(-8.10, -0.35),
		Vector2(-6.35, 2.30), Vector2(-8.30, 2.65), Vector2(-5.25, 5.15), Vector2(-3.30, 5.25), Vector2(-5.95, 5.85),
		Vector2(5.45, 4.60), Vector2(8.15, 4.65), Vector2(7.65, 3.15), Vector2(6.95, 2.35), Vector2(8.10, 1.45),
		Vector2(8.15, -1.95), Vector2(-4.65, 2.65), Vector2(4.10, 2.68), Vector2(7.15, 5.15), Vector2(-6.90, 4.25), Vector2(3.35, 4.35),
	]
	for sp: Vector2 in spots:
		var sy := _y_dat_local(sp.x, sp.y) - 0.005
		var n_bl := rng.randi_range(7, 11)
		for bi in n_bl:
			var ang := rng.randf_range(0.0, TAU)
			var r0 := rng.randf_range(0.0, 0.16)
			var h := rng.randf_range(0.14, 0.34)
			var spread := rng.randf_range(0.14, 0.32)
			var dry := rng.randf()
			var col := Color(0.12, 0.23, 0.07, 0.0).lerp(Color(0.36, 0.30, 0.14, 0.0), dry * 0.50)
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var rt := Vector3(-sin(ang), 0.0, cos(ang))
			var p0 := Vector3(sp.x + dir.x * r0, sy, sp.y + dir.z * r0)
			var pm := p0 + dir * (spread * 0.45) + Vector3(0.0, h * 0.72, 0.0)
			var p1 := p0 + dir * spread + Vector3(0.0, h * 0.52 + rng.randf_range(-0.08, 0.05), 0.0)
			var w0 := rng.randf_range(0.018, 0.032)
			var w1 := w0 * 0.65
			var n_bl_v := Vector3.UP
			st.set_normal(n_bl_v)
			st.set_color(col.darkened(0.16))
			st.add_vertex(p0 - rt * w0); st.add_vertex(p0 + rt * w0); st.add_vertex(pm + rt * w1)
			st.add_vertex(p0 - rt * w0); st.add_vertex(pm + rt * w1); st.add_vertex(pm - rt * w1)
			st.set_color(col.lightened(0.05))
			st.add_vertex(pm - rt * w1); st.add_vertex(pm + rt * w1); st.add_vertex(p1)

	# 22 cục đất khô / mảnh gạch vỡ gồ ghề rải quanh bếp, mép nền & vệt bánh xe bò
	var clods := [
		Vector2(6.2, 3.9), Vector2(7.0, 4.1), Vector2(5.2, 3.2), Vector2(2.1, 4.2), Vector2(-1.6, 4.1),
		Vector2(-2.9, 3.5), Vector2(-4.5, 4.5), Vector2(-6.2, 4.8), Vector2(-7.1, 3.4), Vector2(-6.5, 1.1),
		Vector2(-3.4, 6.2), Vector2(2.6, 6.1), Vector2(3.8, 5.4), Vector2(6.1, 4.8), Vector2(7.8, 3.9),
		Vector2(0.4, 3.6), Vector2(-0.8, 3.5), Vector2(1.5, 3.4), Vector2(-5.4, 3.8), Vector2(4.8, 4.9),
		Vector2(-4.1, 5.6), Vector2(6.4, 2.2),
	]
	for ci in clods.size():
		var cp: Vector2 = clods[ci]
		var cy := _y_dat_local(cp.x, cp.y) - 0.01
		var is_brick := (ci % 3 == 0)
		var ccol := Color(0.42, 0.20, 0.13, 0.0) if is_brick else Color(0.28, 0.21, 0.14, 0.0)
		var cr := rng.randf_range(0.055, 0.115)
		var ch := rng.randf_range(0.035, 0.075)
		XomAG._lathe_huu_co(st, Vector3(cp.x, cy, cp.y), [Vector2(cr, 0.0), Vector2(cr * 0.85, ch * 0.55), Vector2(cr * 0.25, ch)], ccol, 7, Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0, TAU), rng.randf_range(-0.2, 0.2))), false, cr * 0.22, float(ci) * 1.9)

	st.generate_normals()
	var m := st.commit()
	m.surface_set_material(0, XomAG.mat_chuong_mien_tay(6))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Tạo bụi chuối sứ miền Tây 3 thân cong mộc có lá rách gió tự nhiên, 2 tàu lá khô nâu rũ, mô đất gốc & buồng chuối!
static func _tao_bui_chuoi_su() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6103
	# Mô đất bùn quanh gốc bụi chuối
	XomAG._lathe_huu_co(st, Vector3(0.05, -0.05, 0.12), [Vector2(0.88, 0.0), Vector2(0.72, 0.12), Vector2(0.28, 0.20)], Color(0.26, 0.20, 0.13, 0.0), 12, Basis.IDENTITY, false, 0.08, 1.0)
	var stems := [[Vector3(0.0, 0.0, 0.0), 2.55, 0.135, true], [Vector3(0.42, 0.0, 0.25), 2.05, 0.105, false], [Vector3(-0.36, 0.0, 0.30), 1.65, 0.088, false]]
	for scfg in stems:
		var bp: Vector3 = scfg[0]
		var h: float = float(scfg[1])
		var r: float = float(scfg[2])
		var lean_x := rng.randf_range(-0.14, 0.14)
		var lean_z := rng.randf_range(-0.14, 0.14)
		var top := bp + Vector3(lean_x, h, lean_z)
		XomAG._than_huu_co(st, bp - Vector3(0.0, 0.06, 0.0), top, r * 1.15, r * 0.62, Color(0.25, 0.35, 0.16, 0.0), 9, 6, 0.08, 0.0, h * 3.0)
		for li in 8:
			var is_dead := (li == 7)
			var ang := float(li) * TAU / 8.0 + r * 8.0 + rng.randf_range(-0.18, 0.18)
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var rt := Vector3(-sin(ang), 0.0, cos(ang))
			var l_len := (1.48 if h > 2.2 else 1.12) * (0.85 if is_dead else rng.randf_range(0.88, 1.10))
			var start_p := top - Vector3(0.0, 0.45 if is_dead else 0.0, 0.0)
			var pts := [
				start_p,
				start_p + dir * (l_len * 0.34) + Vector3(0.0, -0.18 if is_dead else 0.32, 0.0),
				start_p + dir * (l_len * 0.70) + Vector3(0.0, -0.58 if is_dead else 0.12, 0.0),
				start_p + dir * l_len + Vector3(0.0, -1.05 if is_dead else -0.40, 0.0),
			]
			var widths := [0.05, 0.22, 0.19, 0.03]
			var lcol := Color(0.36, 0.26, 0.13, 0.0) if is_dead else Color(0.15 + rng.randf_range(-0.02, 0.03), 0.34 + (li % 2) * 0.05, 0.09, 0.0)
			for si in 3:
				var a: Vector3 = pts[si]
				var b: Vector3 = pts[si + 1]
				var w0: float = widths[si]
				var w1: float = widths[si + 1]
				KT._tru_noi(st, a, b, 0.022 - si * 0.005, 0.016 - si * 0.004, lcol.darkened(0.14), 4)
				for sgn: float in [-1.0, 1.0]:
					if not is_dead and si == 1 and ((li + int(sgn > 0.0)) % 3 == 0):
						w0 *= 0.65
					var v00 := a
					var v10 := a + rt * (sgn * w0) + Vector3(0.0, -0.025, 0.0)
					var v11 := b + rt * (sgn * w1) + Vector3(0.0, -0.055, 0.0)
					var v01 := b
					var c_seg := lcol.lightened(si * 0.025)
					st.set_color(c_seg)
					if sgn > 0.0:
						st.add_vertex(v00); st.add_vertex(v10); st.add_vertex(v11)
						st.add_vertex(v00); st.add_vertex(v11); st.add_vertex(v01)
						st.add_vertex(v00); st.add_vertex(v11); st.add_vertex(v10)
						st.add_vertex(v00); st.add_vertex(v01); st.add_vertex(v11)
					else:
						st.add_vertex(v00); st.add_vertex(v11); st.add_vertex(v10)
						st.add_vertex(v00); st.add_vertex(v01); st.add_vertex(v11)
						st.add_vertex(v00); st.add_vertex(v10); st.add_vertex(v11)
						st.add_vertex(v00); st.add_vertex(v11); st.add_vertex(v01)
		if bool(scfg[3]):
			var bp_ch := top + Vector3(0.32, -0.35, 0.22)
			KT._tru_noi(st, top, bp_ch, 0.028, 0.022, Color(0.24, 0.34, 0.13, 0.0), 6)
			for n_i in 4:
				XomAG._lathe_huu_co(st, bp_ch - Vector3(0.0, 0.16 + float(n_i) * 0.13, 0.0), [Vector2(0.14 - float(n_i) * 0.015, 0.0), Vector2(0.11, 0.12)], Color(0.26, 0.44, 0.14, 0.0), 10, Basis.IDENTITY, false, 0.012, float(n_i))
			XomAG._lathe_huu_co(st, bp_ch - Vector3(0.0, 0.72, 0.0), [Vector2(0.012, 0.0), Vector2(0.056, 0.14), Vector2(0.032, 0.18)], Color(0.38, 0.12, 0.14, 0.0), 9, Basis.IDENTITY, false, 0.005, 5.0)
	st.generate_normals()
	var m := st.commit()
	m.surface_set_material(0, XomAG.mat_chuong_mien_tay(6))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	return mi


## Tạo bó cỏ voi cắt tay màu xanh ô-liu pha úa cột dây rũ cong 2 đầu đặt trên yên xe máy (44 nhánh lá mảnh, 0 neon!)
static func _tao_bo_co_xe_may() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4077
	for i in 44:
		var a := rng.randf_range(0.0, TAU)
		var r := sqrt(rng.randf()) * 0.13
		var y0 := sin(a) * r
		var z0 := cos(a) * r
		var x_len := rng.randf_range(0.42, 0.68)
		var droop := rng.randf_range(0.08, 0.22)
		var splay := rng.randf_range(0.06, 0.15)
		var gcol := Color(0.16, 0.32, 0.10, 0.0).lerp(Color(0.40, 0.35, 0.15, 0.0), rng.randf() * 0.36)
		var p_mid := Vector3(0.0, y0, z0)
		var p_l := Vector3(-x_len, y0 - droop + rng.randf_range(-0.04, 0.06), z0 + rng.randf_range(-splay, splay))
		var p_r := Vector3(x_len, y0 - droop + rng.randf_range(-0.04, 0.06), z0 + rng.randf_range(-splay, splay))
		KT._tru_noi(st, p_mid, p_l, 0.015, 0.004, gcol, 4)
		KT._tru_noi(st, p_mid, p_r, 0.015, 0.004, gcol.lightened(0.04), 4)
	for bx: float in [-0.20, 0.20]:
		KT._tru_noi(st, Vector3(bx - 0.018, 0.0, 0.0), Vector3(bx + 0.018, 0.0, 0.0), 0.145, 0.145, Color(0.46, 0.34, 0.18, 0.0), 12)
	st.generate_normals()
	var m := st.commit()
	m.surface_set_material(0, XomAG.mat_chuong_mien_tay(6))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	return mi


## Tạo 1 con gà ta thả vườn miền Tây dáng thuôn ngang hữu cơ (ức tròn, cổ cong chữ S, đuôi xòe mảnh, 0 khối hộp!)
static func _tao_con_ga(la_trong: bool, mau_long: Color) -> Node3D:
	var root := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sc := 1.16 if la_trong else 0.94
	# Thân ngang thuôn mượt từ đuôi -> ức tròn
	KT._tru_noi(st, Vector3(0.0, 0.18 * sc, -0.11 * sc), Vector3(0.0, 0.21 * sc, 0.10 * sc), 0.072 * sc, 0.088 * sc, mau_long, 10)
	KT._tru_noi(st, Vector3(0.0, 0.21 * sc, 0.09 * sc), Vector3(0.0, 0.22 * sc, 0.14 * sc), 0.082 * sc, 0.048 * sc, mau_long.lightened(0.06), 9)
	# Cổ cong chữ S + đầu tròn + mỏ vàng nhọn
	KT._tru_noi(st, Vector3(0.0, 0.23 * sc, 0.09 * sc), Vector3(0.0, 0.34 * sc, 0.13 * sc), 0.044 * sc, 0.032 * sc, mau_long.lightened(0.10), 8)
	KT._tru_noi(st, Vector3(0.0, 0.34 * sc, 0.12 * sc), Vector3(0.0, 0.37 * sc, 0.17 * sc), 0.036 * sc, 0.028 * sc, mau_long.lightened(0.12), 8)
	KT._tru_noi(st, Vector3(0.0, 0.355 * sc, 0.175 * sc), Vector3(0.0, 0.338 * sc, 0.235 * sc), 0.014 * sc, 0.003 * sc, Color(0.90, 0.70, 0.16), 5)
	# Mào đỏ tròn nhỏ + đuôi xòe nhiều lông mảnh
	var comb_h := 0.042 if la_trong else 0.018
	for ci in 3:
		KT.tru(st, Vector3(0.0, (0.382 + float(ci % 2) * 0.008) * sc, (0.125 + float(ci) * 0.018) * sc), comb_h * sc, 0.012 * sc, Color(0.84, 0.12, 0.10), 6, 0.006 * sc)
	var tail_col := Color(0.14, 0.22, 0.16) if la_trong else mau_long.darkened(0.14)
	for ti in 4:
		var ty := (0.30 + float(ti) * 0.038 if la_trong else 0.26 + float(ti) * 0.022) * sc
		var tz := (-0.21 - float(ti) * 0.018 if la_trong else -0.18 - float(ti) * 0.012) * sc
		var tx := (float(ti) - 1.5) * 0.016 * sc
		KT._tru_noi(st, Vector3(0.0, 0.21 * sc, -0.10 * sc), Vector3(tx, ty, tz), 0.022 * sc, 0.006 * sc, tail_col, 5)
	for lx: float in [-0.038, 0.038]:
		KT._tru_noi(st, Vector3(lx * sc, 0.0, 0.0), Vector3(lx * sc, 0.15 * sc, 0.0), 0.008 * sc, 0.008 * sc, Color(0.84, 0.64, 0.16), 4)
	st.generate_normals()
	var m := st.commit()
	m.surface_set_material(0, XomAG.mat_chuong_mien_tay(6))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	root.add_child(mi)
	# Đĩa bóng tiếp đất mềm (soft radial AO blob) dưới chân gà -> bám đất chân thật ngay cả trong vùng bóng mái hiên!
	var b_img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for py in 16:
		var dy := (float(py) - 7.5) / 7.5
		for px in 16:
			var dx := (float(px) - 7.5) / 7.5
			var a := pow(maxf(1.0 - (dx * dx + dy * dy), 0.0), 2.0) * 0.38
			b_img.set_pixel(px, py, Color(0.05, 0.035, 0.02, a))
	var b_mat := StandardMaterial3D.new()
	b_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	b_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	b_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b_mat.albedo_texture = ImageTexture.create_from_image(b_img)
	var b_qm := QuadMesh.new()
	b_qm.size = Vector2(0.36 * sc, 0.42 * sc)
	b_qm.orientation = PlaneMesh.FACE_Y
	b_qm.material = b_mat
	var b_mi := MeshInstance3D.new()
	b_mi.name = "BongTiepDatGa"
	b_mi.mesh = b_qm
	b_mi.position = Vector3(0.0, 0.015, 0.02 * sc)
	b_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(b_mi)
	return root


## Hạt khói bếp / bụi đất siêu nhẹ (billboard QuadMesh dùng ParticleProcessMaterial, ~1 draw call)
static func _tao_hat_mem(so_hat: int, doi_song: float, mau: Color, r0: float, r1: float, van_toc: Vector3) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.amount = so_hat
	gp.lifetime = doi_song
	gp.preprocess = doi_song * 0.5
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = van_toc.normalized()
	pm.spread = 28.0
	pm.initial_velocity_min = van_toc.length() * 0.65
	pm.initial_velocity_max = van_toc.length() * 1.35
	pm.gravity = Vector3(0.06, 0.08, 0.0)
	pm.scale_min = r0
	pm.scale_max = r1
	var grad := Gradient.new()
	grad.set_color(0, Color(mau.r, mau.g, mau.b, 0.0))
	grad.add_point(0.22, mau)
	grad.set_color(grad.get_point_count() - 1, Color(mau.r, mau.g, mau.b, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	gp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = false
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	for py in 24:
		var dy := (float(py) - 11.5) / 11.5
		for px in 24:
			var dx := (float(px) - 11.5) / 11.5
			var a := pow(maxf(1.0 - (dx * dx + dy * dy), 0.0), 1.8)
			img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a))
	mat.albedo_texture = ImageTexture.create_from_image(img)
	qm.material = mat
	gp.draw_pass_1 = qm
	return gp


static func _smooth(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)
