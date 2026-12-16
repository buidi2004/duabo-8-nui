extends Node
## Hệ Âm Thanh Vật Lý 3D, Nhạc Lễ Hội Đa Bài & Lồng Tiếng Chuyên Sâu cho "Đua Bò 8 Núi · Tỉnh Mèo" (Godot 4.8):
## - Tự động kết nối & quan sát toàn bộ thế giới 3D từ cây Scene (Sân đua, 2 Đôi bò, Người đi bộ, Cutscene,
##   Sảnh Vào Game, Ánh Sáng, Chế Độ Mở Rộng / Mặt Sân Động) mà không cần sửa chồng chéo các script khác!
## - Kiến trúc AudioServer 7 Bus chuẩn rạp/ngoài trời:
##     Master (Limiter) <- Music (LowPass SlowMo + Sidechain Ducking -7.2 dB khi có giọng nói)
##                      <- Voice_MC_PA (Loa phóng thanh Khán Đài: Horn EQ + Compressor + Valley Slapback Delay + Reverb)
##                      <- Voice_Narrator (Thuyết minh Bát Sơn & thoại Cutscene cận mặt rõ ấm)
##                      <- Voice_Nai (Tiếng hô Nài Bò 3D + Doppler + Reverb thung lũng)
##                      <- SFX_World (Móng bò 3D, lướt nước/bùn bừa, roi xà-lul, bò rống, chuông chùa + LowPass SlowMo)
##                      <- Ambience (Gió đồng, chim sáng, ve chiều, tiếng đám đông khán đài theo buổi)
##                      <- UI (Phản hồi bấm nút tre/gỗ nhẹ)
## - 12 bản nhạc Việt & Ngũ Âm Khmer không đứt quãng (seamless crossfade 2 deck, đổi bài [L]):
##     Sảnh Bát Sơn · Đờn Ca Tài Tử Nam Bộ · Chiều Vàng Chùa Miêu Tiên · Hò Sông Hậu · Ngũ Âm Khmer Sene Dolta ·
##     Cutscene Khai Hội · Vòng Hô · Lý Ngựa Ô Nam Bộ · Vòng Thả · Trống Hội Lôi Đài · Đối Kháng 2P · Đăng Quang.
## - 93 câu lồng tiếng tiếng Việt chuyên sâu (6 tuyến giọng: MC PA sân đấu, Nữ thuyết minh văn hoá Bát Sơn,
##   Ông Hai chủ chuồng bò miền Tây, 3 Boss Cutscene, Nài Hero 3D & Khán giả cổ vũ 3D) + phụ đề tiếng Việt realtime!
## - Vật lý âm học 3D tối ưu 0 cấp phát/khung:
##     + Suy hao nghịch đảo bình phương khoảng cách (Inverse-Square) + Hấp thụ tần cao không khí ẩm (Air Absorption).
##     + Hiệu ứng Doppler thật (DOPPLER_TRACKING_PHYSICS_STEP) cho 2 đôi bò phi nước đại & tiếng hô nài.
##     + Pool cố định 10 AudioStreamPlayer3D móng chân + 6 SFX 3D + Distance Culling bình phương -> 0% tốn FPS!

signal phu_de_thoai(nguoi_noi: String, noi_dung: String, thoi_luong: float)
signal nhac_doi(id_nhac: String, ten_nhac: String, thu_cong: bool)

const SR := 22050
const DIR_NHAC := "res://assets/am_thanh/nhac/"
const DIR_GIONG := "res://assets/am_thanh/giong/"
const DIR_SFX := "res://assets/am_thanh/sfx/"

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_MC_PA := &"Voice_MC_PA"
const BUS_NARRATOR := &"Voice_Narrator"
const BUS_NAI := &"Voice_Nai"
const BUS_SFX := &"SFX_World"
const BUS_AMB := &"Ambience"
const BUS_UI := &"UI"

const PRIO_LOW := 25
const PRIO_NORMAL := 50
const PRIO_HIGH := 75
const PRIO_CRITICAL := 100

const _LEGS_0 := [0, 3]
const _LEGS_1 := [1, 2]

const DS_NHAC := [
	{"id": "sanh", "file": "nhac_sanh_bat_son.ogg", "ten": "Sương Sớm Bát Sơn", "db": -10.5},
	{"id": "don_ca_tai_tu", "file": "nhac_don_ca_tai_tu.ogg", "ten": "Đờn Ca Tài Tử Nam Bộ", "db": -10.8},
	{"id": "kham_pha", "file": "nhac_kham_pha_xom_chua.ogg", "ten": "Chiều Vàng Chùa Miêu Tiên", "db": -11.5},
	{"id": "ho_song_hau", "file": "nhac_ho_song_hau_chieu_ta.ogg", "ten": "Hò Sông Hậu Chiều Tà", "db": -11.0},
	{"id": "sene_dolta", "file": "nhac_ngu_am_khmer_sene_dolta.ogg", "ten": "Ngũ Âm Khmer Sene Dolta", "db": -10.2},
	{"id": "cutscene", "file": "nhac_cutscene_khai_hoi.ogg", "ten": "Khai Hội Sương Tiên", "db": -10.0},
	{"id": "vong_ho", "file": "nhac_dua_vong_ho.ogg", "ten": "Vòng Hô Bảy Núi", "db": -10.5},
	{"id": "ly_ngua_o", "file": "nhac_ly_ngua_o_nam_bo.ogg", "ten": "Lý Ngựa Ô Nam Bộ", "db": -9.8},
	{"id": "vong_tha", "file": "nhac_dua_vong_tha.ogg", "ten": "Vòng Thả Bứt Tốc", "db": -9.5},
	{"id": "loi_dai", "file": "nhac_trong_hoi_loi_dai.ogg", "ten": "Trống Hội Lôi Đài", "db": -9.4},
	{"id": "doi_khang_2p", "file": "nhac_doi_khang_2p.ogg", "ten": "Quyết Đấu Song Nài", "db": -10.0},
	{"id": "chien_thang", "file": "nhac_chien_thang.ogg", "ten": "Đăng Quang Cúp Bát Sơn", "db": -9.2},
]

var bat_am := true
var bat_giong_noi := true
var bat_phu_de := true
var vol_nhac := 1.0
var vol_giong := 1.0
var vol_sfx := 1.0
var khoa_nhac_thu_cong := false
var nhac_hien_tai_id := ""
var ten_nhac_hien_tai := ""

# Tham chiếu thế giới 3D (tự động phát hiện từ cây Scene)
var _san: Node3D
var _ban_do: Node3D
var _anh_sang: Node
var _cam: Camera3D
var _doi_truoc: Node3D
var _doi_sau: Node3D
var _nguoi_choi: Node3D
var _mua_giai: Node
var _cutscene: Node
var _sanh_vao: Node
var _the_gioi_san_sang := false
var _scan_retry_t := 0.0

# Cache tài nguyên âm thanh (nạp lười theo nhu cầu -> mở game siêu nhanh, 0 disk I/O khi đã cache!)
var _nhac_streams := {}
var _nhac_paths := {}
var _nhac_db := {}
var _nhac_ten := {}
var _giong_streams := {}
var _giong_paths := {}
var _phu_de_map := {}
var _sfx_mong_nuoc: Array[AudioStream] = []
var _sfx_mong_bun: Array[AudioStream] = []
var _sfx_buoc_dat: Array[AudioStream] = []
var _sfx_buoc_bun: Array[AudioStream] = []
var _sfx_roi: Array[AudioStream] = []
var _sfx_roi_chuan: AudioStream
var _sfx_bo_rong: Array[AudioStream] = []
var _sfx_bo_phi_mui: AudioStream
var _sfx_trong_nhip: AudioStream
var _sfx_trong_hay: AudioStream
var _sfx_cong_chieng: AudioStream
var _sfx_chuong_chua: AudioStream
var _sfx_ui_click: AudioStream
var _sfx_ui_chon: AudioStream
var _sfx_reo_ho: Array[AudioStream] = []
var _sfx_luot_nuoc: AudioStream
var _sfx_cay_bun: AudioStream
var _sfx_bo_tho: AudioStream
var _sfx_gio_dong: AudioStream
var _sfx_chim_sang: AudioStream
var _sfx_ve_chieu: AudioStream
var _sfx_dam_dong: AudioStream

# Dự phòng sóng thủ tục siêu nhẹ khi thiếu file bên ngoài
var _fb_trong_nhip: AudioStreamWAV
var _fb_trong_hay: AudioStreamWAV
var _fb_roi: AudioStreamWAV
var _fb_bun: AudioStreamWAV
var _fb_lech: AudioStreamWAV
var _fb_thang: AudioStreamWAV

# Hiệu ứng DSP realtime
var _fx_music_lp: AudioEffectLowPassFilter
var _fx_sfx_lp: AudioEffectLowPassFilter
var _bus_music_idx := -1
var _bus_mc_idx := -1
var _bus_nar_idx := -1
var _bus_nai_idx := -1
var _bus_sfx_idx := -1
var _bus_amb_idx := -1
var _bus_ui_idx := -1

# Dual-deck Music Crossfader
var _nhac_decks: Array[AudioStreamPlayer] = []
var _nhac_active := 0
var _nhac_xfade := 1.0
var _nhac_xfade_dur := 1.4
var _nhac_target_db := -10.5
var _nhac_prev_db := -10.5
var _nhac_duck_db := 0.0
var _nhac_sanh_mo := false
var _quay_cham := false
var _quay_cham_ep := false

# Hệ thống phát thoại: 2 Loa PA 3D định hướng trên Khán Đài + fill nhẹ + Nữ thuyết minh + Cutscene + 2 Nài 3D + Ông Hai + Khán Giả 3D
var _p_pa_L: AudioStreamPlayer3D
var _p_pa_R: AudioStreamPlayer3D
var _p_mc_fill: AudioStreamPlayer
var _p_narrator: AudioStreamPlayer
var _p_cutscene_2d: AudioStreamPlayer
var _p_cutscene_3d: AudioStreamPlayer3D
var _p_nai_3d: Array[AudioStreamPlayer3D] = []
var _p_ong_hai_3d: AudioStreamPlayer3D
var _p_kg_3d: Array[AudioStreamPlayer3D] = []

var _voice_prio := 0
var _voice_busy_t := 0.0
var _voice_cd := {}
var _cd_erase: Array[String] = []
var _nai_cd := PackedFloat32Array([0.0, 0.0])
var _bo_rong_cd := 0.0
var _reo_cd := 0.0
var _slip_sfx_cd := 0.0
var _da_chao_sanh := false
var _sanh_vao_count := 0

# Kênh 2D trống/cồng/reo/roi/UI
var _p_drum: AudioStreamPlayer
var _p_gong: AudioStreamPlayer
var _p_reo: AudioStreamPlayer
var _p_ui: AudioStreamPlayer
var _p_roi_2d: AudioStreamPlayer

# Pool cố định 3D (10 móng bò + 6 SFX thế giới -> 0 allocation!)
var _pool_mong: Array[AudioStreamPlayer3D] = []
var _pool_mong_idx := 0
var _pool_sfx3d: Array[AudioStreamPlayer3D] = []
var _pool_sfx3d_idx := 0

# Nguồn 3D liên tục cho 2 đôi bò (Nước bừa + Cày bùn + Hơi thở bò -> Doppler thật!)
var _p_nuoc_bua: Array[AudioStreamPlayer3D] = []
var _p_bun_bua: Array[AudioStreamPlayer3D] = []
var _p_tho_bo: Array[AudioStreamPlayer3D] = []

# Nguồn 3D địa danh & môi trường theo buổi
var _p_chuong_chua: AudioStreamPlayer3D
var _p_crowd_bac: AudioStreamPlayer3D
var _p_crowd_nam: AudioStreamPlayer3D
var _p_gio: AudioStreamPlayer
var _p_chim: AudioStreamPlayer
var _p_ve: AudioStreamPlayer

# Bộ đệm trạng thái móng, bước chân & quan sát sự kiện gameplay tự động
var _prev_hoof_td := [PackedFloat32Array([0, 0, 0, 0]), PackedFloat32Array([0, 0, 0, 0])]
var _hoof_cd := [PackedFloat32Array([0, 0, 0, 0]), PackedFloat32Array([0, 0, 0, 0])]
var _prev_foot_td := PackedFloat32Array([0.0, 0.0])
var _foot_cd := PackedFloat32Array([0.0, 0.0])
var _chuong_timer := 14.0
var _bun_timer := 0.0
var _rng := RandomNumberGenerator.new()

# Biến theo dõi chuyển trạng thái tự động (0 cần sửa san_dua / cutscene / ui!)
var _obs_tt_dua := -1
var _obs_dem_so := 4
var _obs_vong_tha := false
var _obs_sanh_mo := false
var _obs_di_bo := false
var _obs_chuong_bo := false
var _obs_2p := false
var _obs_cs_chay := false
var _obs_cs_shot := -999
var _obs_dia_danh := ""
var _obs_ai_whip_cd := 0.0
var _obs_buoi := -1
var _obs_mat_san := -1
var _obs_cup := -1
var _obs_cap_bo := -1
var _obs_dat_bo := false
var _da_di_bo_gt := false
var _prev_gap_m := 99.0
var _mc_near_cd := 0.0
var _mc_slip_cd := 0.0
var _mc_boost_cd := 0.0
var _mc_cua_cd := 0.0
var _mc_met_cd := 0.0
var _mc_lech_cd := 0.0
var _mc_co_vu_cd := 0.0
var _kg_cd := 0.0
var _ong_hai_cd := 0.0
var _mc_vong_ho_da_doc := false
var _mc_nuoc_rut_da_doc := false
var _luot_dua_dem := 0
var _t_zone_poll := 0.0
var _crowd_excite := 0.0


func _ready() -> void:
	_rng.randomize()
	_thiet_lap_audio_buses()
	_tao_du_phong_thu_tuc()
	_nap_tai_nguyen_am_thanh()
	_dung_cac_kenh_phat()
	dat_ngu_canh_nhac("sanh", 0.6)
	call_deferred("_tu_dong_ket_noi_the_gioi")


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	var kc := (e as InputEventKey).keycode
	if kc == KEY_L:
		var lbl := doi_bai_nhac_ke_tiep()
		if is_instance_valid(_san) and _san.has_signal("trang_thai_doi"):
			_san.emit_signal("trang_thai_doi", "♪ Nhạc lễ hội: %s [L đổi bài]" % lbl)
		get_viewport().set_input_as_handled()


# ==============================================================================
# 1. KIẾN TRÚC AUDIOSERVER BUS & DSP VẬT LÝ
# ==============================================================================

func _ensure_bus(bus_name: StringName, send_to: StringName = BUS_MASTER) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(idx, bus_name)
	if bus_name != BUS_MASTER:
		AudioServer.set_bus_send(idx, send_to)
	return idx


func _clear_bus_fx(idx: int) -> void:
	while AudioServer.get_bus_effect_count(idx) > 0:
		AudioServer.remove_bus_effect(idx, 0)


func _thiet_lap_audio_buses() -> void:
	# Master: Limiter chống méo tín hiệu
	var i_master := 0
	var co_lim := false
	for e_i in AudioServer.get_bus_effect_count(i_master):
		if AudioServer.get_bus_effect(i_master, e_i) is AudioEffectLimiter:
			co_lim = true
			break
	if not co_lim:
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -0.8
		lim.threshold_db = -2.0
		lim.soft_clip_db = 2.0
		AudioServer.add_bus_effect(i_master, lim)

	# Music: LowPass động (Slow-Mo & Sảnh) + Sidechain Ducking
	_bus_music_idx = _ensure_bus(BUS_MUSIC, BUS_MASTER)
	_clear_bus_fx(_bus_music_idx)
	_fx_music_lp = AudioEffectLowPassFilter.new()
	_fx_music_lp.cutoff_hz = 20500.0
	_fx_music_lp.resonance = 0.52
	AudioServer.add_bus_effect(_bus_music_idx, _fx_music_lp)

	# Voice_MC_PA: Âm học loa phóng thanh Khán Đài Bảy Núi (Horn EQ + Comp + Valley Slapback Delay + Outdoor Reverb)
	var i_mc := _ensure_bus(BUS_MC_PA, BUS_MASTER)
	_bus_mc_idx = i_mc
	_clear_bus_fx(i_mc)
	var hp_pa := AudioEffectHighPassFilter.new()
	hp_pa.cutoff_hz = 300.0
	AudioServer.add_bus_effect(i_mc, hp_pa)

	var lp_pa := AudioEffectLowPassFilter.new()
	lp_pa.cutoff_hz = 5800.0
	AudioServer.add_bus_effect(i_mc, lp_pa)

	var eq_pa := AudioEffectEQ6.new()
	eq_pa.set_band_gain_db(1, -2.2) # 100Hz
	eq_pa.set_band_gain_db(2, -1.0) # 320Hz
	eq_pa.set_band_gain_db(3, 2.6)  # 1000Hz (horn presence)
	eq_pa.set_band_gain_db(4, 3.8)  # 3200Hz (crisp intelligibility)
	eq_pa.set_band_gain_db(5, -2.5) # 10000Hz
	AudioServer.add_bus_effect(i_mc, eq_pa)

	var comp_pa := AudioEffectCompressor.new()
	comp_pa.threshold = -14.0
	comp_pa.ratio = 3.8
	comp_pa.attack_us = 18000.0
	comp_pa.release_ms = 140.0
	comp_pa.gain = 2.0
	AudioServer.add_bus_effect(i_mc, comp_pa)

	var dly_pa := AudioEffectDelay.new()
	dly_pa.dry = 1.0
	dly_pa.tap1_active = true
	dly_pa.tap1_delay_ms = 165.0
	dly_pa.tap1_level_db = -15.5
	dly_pa.tap1_pan = -0.35
	dly_pa.tap2_active = true
	dly_pa.tap2_delay_ms = 310.0
	dly_pa.tap2_level_db = -21.0
	dly_pa.tap2_pan = 0.35
	dly_pa.feedback_active = true
	dly_pa.feedback_delay_ms = 245.0
	dly_pa.feedback_level_db = -23.0
	AudioServer.add_bus_effect(i_mc, dly_pa)

	var rev_pa := AudioEffectReverb.new()
	rev_pa.room_size = 0.64
	rev_pa.damping = 0.56
	rev_pa.spread = 0.85
	rev_pa.wet = 0.18
	rev_pa.dry = 0.94
	AudioServer.add_bus_effect(i_mc, rev_pa)

	# Voice_Narrator: Ấm áp rõ nét cho nữ thuyết minh & thoại Cutscene cận mặt
	var i_nar := _ensure_bus(BUS_NARRATOR, BUS_MASTER)
	_bus_nar_idx = i_nar
	_clear_bus_fx(i_nar)
	var rev_nar := AudioEffectReverb.new()
	rev_nar.room_size = 0.34
	rev_nar.damping = 0.68
	rev_nar.wet = 0.07
	rev_nar.dry = 0.98
	AudioServer.add_bus_effect(i_nar, rev_nar)

	# Voice_Nai: Tiếng hô Nài Bò 3D ngoài trời
	var i_nai := _ensure_bus(BUS_NAI, BUS_MASTER)
	_bus_nai_idx = i_nai
	_clear_bus_fx(i_nai)
	var rev_nai := AudioEffectReverb.new()
	rev_nai.room_size = 0.52
	rev_nai.damping = 0.60
	rev_nai.wet = 0.14
	rev_nai.dry = 0.96
	AudioServer.add_bus_effect(i_nai, rev_nai)

	# SFX_World: Vang thung lũng tự nhiên + LowPass khi quay chậm
	_bus_sfx_idx = _ensure_bus(BUS_SFX, BUS_MASTER)
	_clear_bus_fx(_bus_sfx_idx)
	_fx_sfx_lp = AudioEffectLowPassFilter.new()
	_fx_sfx_lp.cutoff_hz = 20500.0
	_fx_sfx_lp.resonance = 0.50
	AudioServer.add_bus_effect(_bus_sfx_idx, _fx_sfx_lp)
	var rev_sfx := AudioEffectReverb.new()
	rev_sfx.room_size = 0.50
	rev_sfx.damping = 0.64
	rev_sfx.spread = 0.78
	rev_sfx.wet = 0.13
	rev_sfx.dry = 0.96
	AudioServer.add_bus_effect(_bus_sfx_idx, rev_sfx)

	_bus_amb_idx = _ensure_bus(BUS_AMB, BUS_MASTER)
	_clear_bus_fx(_bus_amb_idx)
	_bus_ui_idx = _ensure_bus(BUS_UI, BUS_MASTER)
	_clear_bus_fx(_bus_ui_idx)
	_ap_dung_am_luong_bus()


# ==============================================================================
# 2. TẢI TÀI NGUYÊN ÂM THANH (NHẠC, GIỌNG NÓI, SFX 3D)
# ==============================================================================

func _nap_stream(path: String, loop_ogg := false) -> AudioStream:
	var st: AudioStream = null
	if ResourceLoader.exists(path):
		st = load(path) as AudioStream
	elif path.ends_with(".ogg") and FileAccess.file_exists(path):
		st = AudioStreamOggVorbis.load_from_file(path)
	if st == null:
		return null
	if loop_ogg and st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	return st


func _co_nhac(id: String) -> bool:
	return _nhac_paths.has(id) or _nhac_streams.has(id)


func _lay_nhac(id: String) -> AudioStream:
	if _nhac_streams.has(id):
		return _nhac_streams[id] as AudioStream
	if _nhac_paths.has(id):
		var st := _nap_stream(str(_nhac_paths[id]), true)
		if st != null:
			_nhac_streams[id] = st
			return st
	return null


func _co_giong(id: String) -> bool:
	return _giong_paths.has(id) or _giong_streams.has(id)


func _lay_giong(id: String) -> AudioStream:
	if _giong_streams.has(id):
		return _giong_streams[id] as AudioStream
	if _giong_paths.has(id):
		var st := _nap_stream(str(_giong_paths[id]), false)
		if st != null:
			_giong_streams[id] = st
			return st
	return null


func _nap_tai_nguyen_am_thanh() -> void:
	for item in DS_NHAC:
		var id: String = item["id"]
		var p_nhac := DIR_NHAC + str(item["file"])
		if ResourceLoader.exists(p_nhac) or FileAccess.file_exists(p_nhac):
			_nhac_paths[id] = p_nhac
		_nhac_db[id] = float(item["db"])
		_nhac_ten[id] = str(item["ten"])
	# Chỉ nạp sẵn 1 bài nhạc Sảnh lúc khởi động (11 bài còn lại nạp lười khi phát -> giảm >1s cold-start Android!)
	_lay_nhac("sanh")

	# Tải bảng phụ đề tiếng Việt chuẩn (93 câu lồng tiếng 6 tuyến giọng) — 93 clip .ogg nạp lười khi đọc!
	var sub_path := DIR_GIONG + "phu_de_giong.json"
	if FileAccess.file_exists(sub_path):
		var f_sub := FileAccess.open(sub_path, FileAccess.READ)
		if f_sub != null:
			var parsed: Variant = JSON.parse_string(f_sub.get_as_text())
			if parsed is Dictionary:
				_phu_de_map = parsed

	var ds_giong := [
		"mc_chao_mung", "mc_vao_vach", "mc_dem_3", "mc_dem_2", "mc_dem_1",
		"mc_xuat_phat", "mc_xuat_phat_dep", "mc_vong_ho", "mc_vong_tha",
		"mc_sap_cham_bua", "mc_ap_sat_kich_tinh", "mc_thuc_chuan", "mc_truot_cua",
		"mc_thang_cham_bua", "mc_thang_ve_dich", "mc_thua_dong_vien",
		"mc_doi_khang_2p", "mc_2p_p1_thang", "mc_2p_p2_thang",
		"mc_chang_1", "mc_chang_2", "mc_chang_3",
		"mc_pham_quy", "mc_combo_3", "mc_combo_5", "mc_lech_nhip", "mc_bo_met",
		"mc_vuot_mat", "mc_cua_gat", "mc_nuoc_rut", "mc_loi_nguoc_dong",
		"mc_time_trial", "mc_loi_dai", "mc_thu_thach", "mc_mua_mua_sau",
		"mc_gio_sang", "mc_gio_chieu", "mc_co_vu_chung",
		"nu_sanh_chao", "nu_cutscene_chuong_1", "nu_cutscene_chuong_2",
		"nu_cutscene_chuong_3", "nu_cutscene_san", "nu_cutscene_outro",
		"nu_diem_chua", "nu_diem_xom", "nu_diem_chuong", "nu_diem_khan_dai", "nu_diem_bo_nam",
		"nu_van_hoa_sene", "nu_luat_dua", "nu_nang_cap_bo", "nu_di_bo_tu_do",
		"nu_mua_giai_vo_dich", "nu_thot_not", "nu_buoi_sang", "nu_buoi_chieu",
		"ong_hai_chao_0", "ong_hai_chao_1", "ong_hai_chao_2", "ong_hai_dat_bo",
		"boss_0_intro", "boss_1_intro", "boss_2_intro", "boss_outro_thang",
		"hero_0_intro", "hero_1_intro", "hero_2_intro", "hero_outro_thang",
		"nai_thuc_0", "nai_thuc_1", "nai_thuc_2", "nai_thuc_3", "nai_thuc_4", "nai_thuc_5", "nai_thuc_6",
		"nai_combo_0", "nai_combo_1", "nai_ghim_0", "nai_ghim_1", "nai_cua_0",
		"nai_thang_0", "nai_thang_1",
		"nai_dt_thuc_0", "nai_dt_thuc_1", "nai_dt_thuc_2", "nai_dt_thuc_3",
		"kg_co_vu_0", "kg_co_vu_1", "kg_co_vu_2", "kg_co_vu_3", "kg_co_vu_4", "kg_co_vu_5",
	]
	for g_id in ds_giong:
		var pg: String = DIR_GIONG + str(g_id) + ".ogg"
		if ResourceLoader.exists(pg) or FileAccess.file_exists(pg):
			_giong_paths[str(g_id)] = pg
	for k_sub in _phu_de_map:
		var ks := str(k_sub)
		if not _giong_paths.has(ks):
			var pg2 := DIR_GIONG + ks + ".ogg"
			if ResourceLoader.exists(pg2) or FileAccess.file_exists(pg2):
				_giong_paths[ks] = pg2

	# Chỉ nạp ngay 3 SFX cốt lõi cho Sảnh (UI click/chon + gió nền); 35 SFX đua bò nạp nền chia nhỏ sau khi vào Sảnh!
	_sfx_ui_click = _nap_stream(DIR_SFX + "ui_click.wav")
	_sfx_ui_chon = _nap_stream(DIR_SFX + "ui_chon.wav")
	_sfx_gio_dong = _nap_stream(DIR_SFX + "nen_gio_dong.ogg", true)
	call_deferred("_tai_sfx_nen_dan")


func _tai_sfx_nen_dan() -> void:
	var tree := get_tree()
	if tree == null:
		return
	# Nạp toàn bộ 35 SFX đua bò trên luồng nền (load_threaded_request) -> triệt tiêu 100% 6 cú khựng 57..126ms khi vào Sảnh Mobile!
	var jobs: Array = []
	for i in 4:
		jobs.append([DIR_SFX + "mong_nuoc_%d.wav" % i, false, "mong_nuoc"])
		jobs.append([DIR_SFX + "mong_bun_%d.wav" % i, false, "mong_bun"])
	for i in 3:
		jobs.append([DIR_SFX + "buoc_dat_%d.wav" % i, false, "buoc_dat"])
		jobs.append([DIR_SFX + "buoc_bun_%d.wav" % i, false, "buoc_bun"])
		jobs.append([DIR_SFX + "roi_xalul_%d.wav" % i, false, "roi"])
		jobs.append([DIR_SFX + "bo_rong_%d.wav" % i, false, "bo_rong"])
	for i in 2:
		jobs.append([DIR_SFX + "dam_dong_reo_%d.ogg" % i, false, "reo_ho"])
	jobs.append([DIR_SFX + "roi_chuan.wav", false, "roi_chuan"])
	jobs.append([DIR_SFX + "bo_phi_mui.wav", false, "bo_phi_mui"])
	jobs.append([DIR_SFX + "trong_nhip.wav", false, "trong_nhip"])
	jobs.append([DIR_SFX + "trong_hay.wav", false, "trong_hay"])
	jobs.append([DIR_SFX + "cong_chieng.wav", false, "cong_chieng"])
	jobs.append([DIR_SFX + "chuong_chua.ogg", false, "chuong_chua"])
	jobs.append([DIR_SFX + "luot_nuoc_bua.ogg", true, "luot_nuoc"])
	jobs.append([DIR_SFX + "cay_bun_bua.ogg", true, "cay_bun"])
	jobs.append([DIR_SFX + "bo_tho_chay.ogg", true, "bo_tho"])
	jobs.append([DIR_SFX + "nen_chim_sang.ogg", true, "chim_sang"])
	jobs.append([DIR_SFX + "nen_ve_chieu.ogg", true, "ve_chieu"])
	jobs.append([DIR_SFX + "nen_dam_dong.ogg", true, "dam_dong"])

	var pending: Array = []
	for j in jobs:
		var p: String = str(j[0])
		if ResourceLoader.exists(p):
			ResourceLoader.load_threaded_request(p, "AudioStream")
			pending.append(j)
		elif p.ends_with(".ogg") and FileAccess.file_exists(p):
			pending.append(j)

	await tree.process_frame
	var guard := 0
	while not pending.is_empty() and guard < 600:
		guard += 1
		var harvested := 0
		var next_pending: Array = []
		for j in pending:
			var p: String = str(j[0])
			var loop_ogg: bool = bool(j[1])
			var slot: String = str(j[2])
			var st: AudioStream = null
			var done := false
			if harvested < 3:
				if ResourceLoader.exists(p):
					var status := ResourceLoader.load_threaded_get_status(p)
					if status == ResourceLoader.THREAD_LOAD_LOADED:
						st = ResourceLoader.load_threaded_get(p) as AudioStream
						done = true
					elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
						st = _nap_stream(p, loop_ogg)
						done = true
				else:
					st = _nap_stream(p, loop_ogg)
					done = true
			if done:
				harvested += 1
				if st != null:
					if loop_ogg and st is AudioStreamOggVorbis:
						(st as AudioStreamOggVorbis).loop = true
					match slot:
						"mong_nuoc": _sfx_mong_nuoc.append(st)
						"mong_bun": _sfx_mong_bun.append(st)
						"buoc_dat": _sfx_buoc_dat.append(st)
						"buoc_bun": _sfx_buoc_bun.append(st)
						"roi": _sfx_roi.append(st)
						"bo_rong": _sfx_bo_rong.append(st)
						"reo_ho": _sfx_reo_ho.append(st)
						"roi_chuan": _sfx_roi_chuan = st
						"bo_phi_mui": _sfx_bo_phi_mui = st
						"trong_nhip": _sfx_trong_nhip = st
						"trong_hay": _sfx_trong_hay = st
						"cong_chieng": _sfx_cong_chieng = st
						"chuong_chua": _sfx_chuong_chua = st
						"luot_nuoc": _sfx_luot_nuoc = st
						"cay_bun": _sfx_cay_bun = st
						"bo_tho": _sfx_bo_tho = st
						"chim_sang": _sfx_chim_sang = st
						"ve_chieu": _sfx_ve_chieu = st
						"dam_dong": _sfx_dam_dong = st
			else:
				next_pending.append(j)
		pending = next_pending
		if not pending.is_empty():
			await tree.process_frame

	# Gắn tự động các lớp âm liên tục vừa tải xong
	for i in _p_nuoc_bua.size():
		if is_instance_valid(_p_nuoc_bua[i]): _p_nuoc_bua[i].stream = _sfx_luot_nuoc
	for i in _p_bun_bua.size():
		if is_instance_valid(_p_bun_bua[i]): _p_bun_bua[i].stream = _sfx_cay_bun
	for i in _p_tho_bo.size():
		if is_instance_valid(_p_tho_bo[i]): _p_tho_bo[i].stream = _sfx_bo_tho
	if is_instance_valid(_p_chuong_chua): _p_chuong_chua.stream = _sfx_chuong_chua
	if is_instance_valid(_p_crowd_bac): _p_crowd_bac.stream = _sfx_dam_dong
	if is_instance_valid(_p_crowd_nam): _p_crowd_nam.stream = _sfx_dam_dong
	if is_instance_valid(_p_chim): _p_chim.stream = _sfx_chim_sang
	if is_instance_valid(_p_ve): _p_ve.stream = _sfx_ve_chieu
	if bat_am and _the_gioi_san_sang:
		_bat_lop_moi_truong()


func _tao_p3d(ten: String, bus: StringName, unit_sz: float, max_dist: float,
		air_cutoff := 4200.0, air_db := -18.0, inv_sq := true, doppler := true) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = ten
	p.bus = bus
	p.attenuation_model = (AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE if inv_sq
		else AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE)
	p.unit_size = unit_sz
	p.max_distance = max_dist
	p.attenuation_filter_cutoff_hz = air_cutoff
	p.attenuation_filter_db = air_db
	p.doppler_tracking = (AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP if doppler
		else AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED)
	p.max_db = 3.0
	add_child(p)
	return p


func _dung_cac_kenh_phat() -> void:
	for i in 2:
		var mp := AudioStreamPlayer.new()
		mp.name = "NhacDeck%d" % i
		mp.bus = BUS_MUSIC
		mp.volume_db = -80.0
		add_child(mp)
		_nhac_decks.append(mp)

	# 2 Loa phóng thanh PA định hướng (directional cone) tại Khán Đài Chính + fill nhẹ
	_p_pa_L = _tao_p3d("LoaPA_Trai", BUS_MC_PA, 34.0, 210.0, 4600.0, -14.0, false, false)
	_p_pa_R = _tao_p3d("LoaPA_Phai", BUS_MC_PA, 34.0, 210.0, 4600.0, -14.0, false, false)
	for pa in [_p_pa_L, _p_pa_R]:
		pa.emission_angle_enabled = true
		pa.emission_angle_degrees = 78.0
		pa.emission_angle_filter_attenuation_db = -8.5
		pa.volume_db = -1.5

	_p_mc_fill = AudioStreamPlayer.new()
	_p_mc_fill.name = "MCFill"
	_p_mc_fill.bus = BUS_MC_PA
	_p_mc_fill.volume_db = -7.5
	add_child(_p_mc_fill)

	_p_narrator = AudioStreamPlayer.new()
	_p_narrator.name = "NuThuyetMinh"
	_p_narrator.bus = BUS_NARRATOR
	_p_narrator.volume_db = -1.5
	add_child(_p_narrator)

	_p_cutscene_2d = AudioStreamPlayer.new()
	_p_cutscene_2d.name = "ThoaiCutscene2D"
	_p_cutscene_2d.bus = BUS_NARRATOR
	_p_cutscene_2d.volume_db = -0.5
	add_child(_p_cutscene_2d)

	_p_cutscene_3d = _tao_p3d("ThoaiCutscene3D", BUS_NARRATOR, 12.0, 60.0, 6500.0, -10.0, false, false)
	_p_cutscene_3d.volume_db = 0.0

	for i in 2:
		var pn := _tao_p3d("GiongNai3D_%d" % i, BUS_NAI, 10.5, 68.0, 4800.0, -16.0, false, true)
		pn.volume_db = -1.0
		_p_nai_3d.append(pn)

	# Giọng Ông Hai chủ chuồng bò 3D ấm áp & 2 cụm Khán giả cổ vũ tiếng Việt 3D quanh sân
	_p_ong_hai_3d = _tao_p3d("GiongOngHai3D", BUS_NARRATOR, 12.0, 46.0, 5600.0, -12.0, false, false)
	_p_ong_hai_3d.volume_db = -0.5
	for i in 2:
		var pkg := _tao_p3d("KhanGiaCoVu3D_%d" % i, BUS_NAI, 18.0, 115.0, 4200.0, -16.0, false, false)
		pkg.volume_db = -4.5
		_p_kg_3d.append(pkg)

	_p_drum = AudioStreamPlayer.new()
	_p_drum.bus = BUS_SFX
	_p_drum.volume_db = -3.0
	add_child(_p_drum)

	_p_gong = AudioStreamPlayer.new()
	_p_gong.bus = BUS_SFX
	_p_gong.volume_db = -5.0
	add_child(_p_gong)

	_p_reo = AudioStreamPlayer.new()
	_p_reo.bus = BUS_AMB
	_p_reo.volume_db = -8.0
	add_child(_p_reo)

	_p_roi_2d = AudioStreamPlayer.new()
	_p_roi_2d.bus = BUS_SFX
	_p_roi_2d.volume_db = -5.5
	add_child(_p_roi_2d)

	_p_ui = AudioStreamPlayer.new()
	_p_ui.bus = BUS_UI
	_p_ui.volume_db = -10.0
	add_child(_p_ui)

	# Pool cố định 3D (10 móng bò + 6 SFX thế giới) -> 0 cấp phát!
	for i in 10:
		_pool_mong.append(_tao_p3d("PoolMong_%d" % i, BUS_SFX, 5.2, 52.0, 3900.0, -18.0, true, true))
	for i in 6:
		_pool_sfx3d.append(_tao_p3d("PoolSFX3D_%d" % i, BUS_SFX, 7.8, 76.0, 4400.0, -16.0, false, true))

	# Nguồn 3D liên tục cho 2 đôi bò (có Doppler thật!)
	for i in 2:
		var pw := _tao_p3d("LuotNuocBua_%d" % i, BUS_SFX, 8.0, 68.0, 4200.0, -18.0, false, true)
		pw.stream = _sfx_luot_nuoc
		pw.volume_db = -60.0
		_p_nuoc_bua.append(pw)

		var pm := _tao_p3d("CayBunBua_%d" % i, BUS_SFX, 7.2, 62.0, 3600.0, -18.0, false, true)
		pm.stream = _sfx_cay_bun
		pm.volume_db = -60.0
		_p_bun_bua.append(pm)

		var pb := _tao_p3d("ThoBo_%d" % i, BUS_SFX, 5.5, 45.0, 3400.0, -18.0, true, true)
		pb.stream = _sfx_bo_tho
		pb.volume_db = -60.0
		_p_tho_bo.append(pb)

	# Nguồn địa danh 3D
	_p_chuong_chua = _tao_p3d("ChuongChuaMieuTien", BUS_SFX, 26.0, 260.0, 2800.0, -20.0, false, false)
	_p_chuong_chua.stream = _sfx_chuong_chua
	_p_chuong_chua.volume_db = -4.0

	_p_crowd_bac = _tao_p3d("DamDongKhanDaiBac", BUS_AMB, 24.0, 150.0, 3200.0, -16.0, false, false)
	_p_crowd_bac.stream = _sfx_dam_dong
	_p_crowd_bac.volume_db = -14.0

	_p_crowd_nam = _tao_p3d("DamDongBoDeNam", BUS_AMB, 20.0, 130.0, 3000.0, -16.0, false, false)
	_p_crowd_nam.stream = _sfx_dam_dong
	_p_crowd_nam.volume_db = -17.0

	# Lớp môi trường stereo theo buổi
	_p_gio = AudioStreamPlayer.new()
	_p_gio.name = "NenGioDong"
	_p_gio.bus = BUS_AMB
	_p_gio.stream = _sfx_gio_dong
	_p_gio.volume_db = -24.0
	add_child(_p_gio)

	_p_chim = AudioStreamPlayer.new()
	_p_chim.name = "NenChimSang"
	_p_chim.bus = BUS_AMB
	_p_chim.stream = _sfx_chim_sang
	_p_chim.volume_db = -60.0
	add_child(_p_chim)

	_p_ve = AudioStreamPlayer.new()
	_p_ve.name = "NenVeChieu"
	_p_ve.bus = BUS_AMB
	_p_ve.stream = _sfx_ve_chieu
	_p_ve.volume_db = -60.0
	add_child(_p_ve)


# ==============================================================================
# 3. TỰ ĐỘNG KẾT NỐI THẾ GIỚI 3D & QUAN SÁT TRẠNG THÁI GAMEPLAY
# ==============================================================================

func _tu_dong_ket_noi_the_gioi() -> void:
	var par := get_parent()
	if par is Node3D and par.get("doi_truoc") != null:
		_san = par as Node3D
		_doi_truoc = _san.get("doi_truoc") as Node3D
		_doi_sau = _san.get("doi_sau") as Node3D
		_nguoi_choi = _san.get("nguoi_choi") as Node3D
		_ban_do = _san.get("ban_do") as Node3D
		_cam = _san.get("camera") as Camera3D
		_mua_giai = _san.get("mua_giai") as Node
		_cutscene = _san.get("cutscene") as Node
		var root_sc := _san.get_parent()
		if root_sc != null:
			_anh_sang = root_sc.get_node_or_null("AnhSang")
			if _ban_do == null:
				_ban_do = root_sc.get_node_or_null("BanDoBayNui") as Node3D
			if _cam == null:
				_cam = root_sc.get_node_or_null("Camera3D") as Camera3D
		_tim_sanh_vao()
		_the_gioi_san_sang = true
		_neo_nguon_dia_danh()
		if bat_am:
			_bat_lop_moi_truong()


func _tim_sanh_vao() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var found := tree.root.find_child("ManHinhVaoGame", true, false)
	if found != null:
		_sanh_vao = found


func khoi_tao_the_gioi(san: Node3D, ban_do_ref: Node3D, anh_sang_ref: Node, cam_ref: Camera3D,
		d_truoc: Node3D, d_sau: Node3D, nv: Node3D) -> void:
	_san = san
	_ban_do = ban_do_ref
	_anh_sang = anh_sang_ref
	_cam = cam_ref
	_doi_truoc = d_truoc
	_doi_sau = d_sau
	_nguoi_choi = nv
	_the_gioi_san_sang = is_instance_valid(_san)
	_neo_nguon_dia_danh()
	if bat_am:
		_bat_lop_moi_truong()


func _neo_nguon_dia_danh() -> void:
	if not is_instance_valid(_san):
		return
	var p_pa_l := _san.to_global(Vector3(-14.5, 5.8, -32.6))
	var p_pa_r := _san.to_global(Vector3(14.5, 5.8, -32.6))
	var tgt_track := _san.to_global(Vector3(0.0, 1.0, 4.0))
	_p_pa_L.global_position = p_pa_l
	_p_pa_L.look_at(tgt_track, Vector3.UP)
	_p_pa_R.global_position = p_pa_r
	_p_pa_R.look_at(tgt_track, Vector3.UP)
	_p_chuong_chua.global_position = _san.to_global(Vector3(-86.0, 6.5, -68.0))
	_p_crowd_bac.global_position = _san.to_global(Vector3(0.0, 3.6, -34.5))
	_p_crowd_nam.global_position = _san.to_global(Vector3(-4.0, 2.5, 35.5))
	if _p_kg_3d.size() >= 2:
		_p_kg_3d[0].global_position = _san.to_global(Vector3(-6.0, 3.4, -33.2))
		_p_kg_3d[1].global_position = _san.to_global(Vector3(6.0, 2.6, 34.8))
	if _p_ong_hai_3d != null:
		var cb_n: Node3D = _ban_do.get("chuong_bo") as Node3D if is_instance_valid(_ban_do) else null
		if is_instance_valid(cb_n) and cb_n.is_inside_tree():
			_p_ong_hai_3d.global_position = cb_n.to_global(Vector3(0.0, 1.8, 5.5))
		else:
			_p_ong_hai_3d.global_position = _san.to_global(Vector3(82.0, 1.8, 46.0))


func _bat_lop_moi_truong() -> void:
	for p in [_p_gio, _p_chim, _p_ve]:
		if p.stream and not p.playing:
			p.play()
	for p3 in [_p_crowd_bac, _p_crowd_nam]:
		if p3.stream and not p3.playing:
			p3.play()


func _process(dt: float) -> void:
	var rdt := clampf(dt / maxf(Engine.time_scale, 0.08), 0.001, 0.08)
	# Tự động cập nhật tham chiếu trễ (cutscene & ManHinhVaoGame được tạo deferred sau _ready)
	if _the_gioi_san_sang and (not is_instance_valid(_cutscene) or not is_instance_valid(_sanh_vao)):
		_scan_retry_t -= rdt
		if _scan_retry_t <= 0.0:
			_scan_retry_t = 0.45
			if is_instance_valid(_san) and not is_instance_valid(_cutscene):
				_cutscene = _san.get("cutscene") as Node
			if not is_instance_valid(_sanh_vao):
				_tim_sanh_vao()

	_cap_nhat_nhac_va_dsp(rdt)
	if not bat_am:
		return
	_cap_nhat_bo_dem_thoai(rdt)
	if _the_gioi_san_sang:
		_quan_sat_su_kien_gameplay(rdt)
		_cap_nhat_am_hoc_the_gioi(rdt)


func _quan_sat_su_kien_gameplay(rdt: float) -> void:
	if not is_instance_valid(_san):
		return

	# 1) Quay chậm (Slow-Mo) tự động đồng bộ DSP LowPass & Pitch!
	var qc := _quay_cham_ep or bool(_san.get("quay_cham")) or Engine.time_scale < 0.72
	if qc != _quay_cham:
		_quay_cham = qc

	# 2) Sảnh Vào Game mở / đóng
	var sanh_mo := is_instance_valid(_sanh_vao) and bool(_sanh_vao.get("dang_mo"))
	if sanh_mo != _obs_sanh_mo:
		_obs_sanh_mo = sanh_mo
		dat_sanh_mo(sanh_mo)

	# 3) Cutscene Điện Ảnh (đồng bộ 100% thoại Việt vào đúng từng shot & lip-sync!)
	var cs_chay := is_instance_valid(_cutscene) and bool(_cutscene.get("dang_chay"))
	if cs_chay:
		if not _obs_cs_chay:
			_obs_cs_chay = true
			_obs_cs_shot = -999
			var kieu_cs := int(_cutscene.get("kieu_hien_tai"))
			var v_cs := int(_cutscene.get("_vong_idx"))
			if kieu_cs == 3 and bool(_cutscene.get("_nguoi_choi_thang")):
				dat_ngu_canh_nhac("chien_thang", 0.6)
			elif v_cs == 1 and _co_nhac("sene_dolta"):
				dat_ngu_canh_nhac("sene_dolta", 0.75)
			elif v_cs == 2 and _co_nhac("loi_dai"):
				dat_ngu_canh_nhac("loi_dai", 0.75)
			else:
				dat_ngu_canh_nhac("cutscene", 0.75)
		var shot_now := int(_cutscene.get("_shot_cu"))
		if shot_now != _obs_cs_shot and shot_now > 0:
			_obs_cs_shot = shot_now
			_phat_thoai_theo_shot_cutscene(shot_now)
	elif _obs_cs_chay:
		_obs_cs_chay = false
		_obs_cs_shot = -999
		dung_thoai_cutscene()
		if not sanh_mo:
			var tt_after := int(_san.get("trang_thai_dua"))
			if tt_after == 1:
				dat_ngu_canh_nhac("vong_ho", 0.9)
			elif tt_after == 2 and bool(_san.get("_da_bao_vong_tha")):
				dat_ngu_canh_nhac("vong_tha", 0.6)

	# 4) Máy trạng thái đường đua (Vào vạch -> Đếm 3-2-1 -> Xuất phát -> Vòng Thả -> Kết thúc)
	var tt_dua := int(_san.get("trang_thai_dua"))
	var la_2p := bool(_san.get("dang_2_nguoi"))
	if la_2p != _obs_2p:
		_obs_2p = la_2p
		if la_2p:
			dat_ngu_canh_nhac("doi_khang_2p", 0.9)
		elif not sanh_mo and not cs_chay:
			dat_ngu_canh_nhac("vong_ho", 1.1)

	if tt_dua != _obs_tt_dua:
		var prev_tt := _obs_tt_dua
		_obs_tt_dua = tt_dua
		if tt_dua == 1: # DEM_NGUOC
			_obs_dem_so = 4
			_obs_vong_tha = false
			if not cs_chay:
				var la_mg := is_instance_valid(_mua_giai) and bool(_mua_giai.get("dang_o_mua_giai"))
				var ch_i := int(_mua_giai.get("chang_hien_tai")) if la_mg else 0
				su_kien_vao_vach(la_2p, la_mg, ch_i)
		elif tt_dua == 2 and prev_tt == 1: # DEM_NGUOC -> DANG_DUA (XUẤT PHÁT!)
			_obs_vong_tha = false
			var xp_dep := bool(_san.get("_xuat_phat_hoan_hao"))
			su_kien_xuat_phat(xp_dep, la_2p, false) # drum đã được san_dua gọi sẵn!
		elif tt_dua == 3: # KET_THUC
			var kq: Variant = _san.get("ket_qua_cuoi")
			var thang := true
			var do_cham := false
			var sau_thang := true
			if kq is Dictionary:
				thang = bool(kq.get("thang", true))
				var td := str(kq.get("tieu_de", ""))
				do_cham = td.contains("CHẠM BỪA")
				sau_thang = not td.contains("P2")
			su_kien_ket_thuc(thang, do_cham, la_2p, sau_thang)
		elif tt_dua == 0 and not sanh_mo and not cs_chay:
			dat_ngu_canh_nhac("kham_pha" if bool(_san.get("dang_di_bo")) else "vong_ho", 1.3)

	if tt_dua == 1 and not cs_chay:
		var dn_t := float(_san.get("dem_nguoc_t"))
		var so := int(ceilf(dn_t))
		if so != _obs_dem_so and so >= 1 and so <= 3:
			_obs_dem_so = so
			su_kien_dem_so(so, false) # drum đã được san_dua gọi sẵn!
	elif tt_dua == 2:
		var vt_now := bool(_san.get("_da_bao_vong_tha"))
		if vt_now and not _obs_vong_tha:
			_obs_vong_tha = true
			su_kien_vong_tha(false) # drum đã được san_dua gọi sẵn!

	# 5) Chế độ Đi Bộ Khám Phá, Thăm Chuồng Bò, Dắt Bò, Thời Tiết/Buổi & Thuyết Minh Địa Danh Tự Động!
	var buoi_obs := int(_anh_sang.get("buoi")) if is_instance_valid(_anh_sang) else 2
	if _obs_buoi < 0:
		_obs_buoi = buoi_obs
	elif buoi_obs != _obs_buoi:
		_obs_buoi = buoi_obs
		if not sanh_mo and not cs_chay:
			if buoi_obs == 0:
				if bool(_san.get("dang_di_bo")):
					phat_nu_thuyet_minh("nu_buoi_sang", PRIO_LOW, 24.0)
				else:
					phat_mc("mc_gio_sang", PRIO_LOW, 24.0)
			elif buoi_obs == 2:
				if bool(_san.get("dang_di_bo")):
					phat_nu_thuyet_minh("nu_buoi_chieu", PRIO_LOW, 24.0)
				else:
					phat_mc("mc_gio_chieu", PRIO_LOW, 24.0)

	var ms_obs := int(_san.get("mat_san_idx")) if _san.get("mat_san_idx") != null else 0
	if _obs_mat_san < 0:
		_obs_mat_san = ms_obs
	elif ms_obs != _obs_mat_san:
		_obs_mat_san = ms_obs
		if ms_obs == 2 and not sanh_mo and not cs_chay:
			phat_mc("mc_mua_mua_sau", PRIO_NORMAL, 16.0)

	if is_instance_valid(_mua_giai):
		var cup_now := int(_mua_giai.get("so_cup_vo_dich"))
		if _obs_cup < 0:
			_obs_cup = cup_now
		elif cup_now > _obs_cup:
			_obs_cup = cup_now
			phat_nu_thuyet_minh("nu_mua_giai_vo_dich", PRIO_CRITICAL, 10.0)
		var cap_sum := int(_mua_giai.get("cap_toc_do")) + int(_mua_giai.get("cap_suc_ben")) + int(_mua_giai.get("cap_can_bang"))
		if _obs_cap_bo < 0:
			_obs_cap_bo = cap_sum
		elif cap_sum > _obs_cap_bo:
			_obs_cap_bo = cap_sum
			phat_nu_thuyet_minh("nu_nang_cap_bo", PRIO_HIGH, 6.0)

	var cb_ref: Node3D = _ban_do.get("chuong_bo") as Node3D if is_instance_valid(_ban_do) else null
	var dat_bo_now := is_instance_valid(cb_ref) and bool(cb_ref.get("dang_duoc_dat"))
	if dat_bo_now != _obs_dat_bo:
		_obs_dat_bo = dat_bo_now
		if dat_bo_now and not sanh_mo and not cs_chay:
			var pos_oh := cb_ref.global_position + Vector3(0.0, 1.8, 0.0) if is_instance_valid(cb_ref) else Vector3.ZERO
			phat_ong_hai("ong_hai_dat_bo", pos_oh, PRIO_HIGH, 10.0)

	var di_bo := bool(_san.get("dang_di_bo"))
	if di_bo != _obs_di_bo:
		_obs_di_bo = di_bo
		_obs_dia_danh = ""
		if not sanh_mo and not cs_chay:
			dat_ngu_canh_nhac(_chon_nhac_kham_pha() if di_bo else "vong_ho", 1.2)
			if di_bo and not _da_di_bo_gt:
				_da_di_bo_gt = true
				phat_nu_thuyet_minh("nu_di_bo_tu_do", PRIO_NORMAL, 35.0)

	var o_cb := is_instance_valid(_cam) and _cam.has_method("dang_o_chuong_bo") and bool(_cam.call("dang_o_chuong_bo"))
	if o_cb != _obs_chuong_bo:
		_obs_chuong_bo = o_cb
		if o_cb:
			su_kien_dich_chuyen_dia_danh("chuong_bo")
		elif not sanh_mo and not cs_chay:
			dat_ngu_canh_nhac(_chon_nhac_kham_pha() if di_bo else "vong_ho", 1.2)

	_t_zone_poll -= rdt
	if di_bo and is_instance_valid(_nguoi_choi) and not sanh_mo and not cs_chay and _t_zone_poll <= 0.0:
		_t_zone_poll = 0.22
		var p_loc := _san.to_local(_nguoi_choi.global_position)
		var zone := ""
		if p_loc.distance_squared_to(Vector3(-82.0, 0.0, -64.0)) < 676.0:
			zone = "chua"
		elif p_loc.distance_squared_to(Vector3(-112.0, 0.0, -46.0)) < 576.0:
			zone = "xom_lang"
		elif p_loc.distance_squared_to(Vector3(0.0, 0.0, -33.0)) < 256.0:
			zone = "khan_dai"
		elif p_loc.distance_squared_to(Vector3(-12.0, 0.0, 35.5)) < 256.0:
			zone = "bo_nam"
		elif is_instance_valid(cb_ref):
			var d_cb_sq := _nguoi_choi.global_position.distance_squared_to(cb_ref.global_position)
			if d_cb_sq < 400.0:
				zone = "chuong_bo"
				if d_cb_sq < 182.0 and _ong_hai_cd <= 0.0:
					_ong_hai_cd = 26.0
					var oh_pick := "ong_hai_chao_%d" % (_rng.randi() % 3)
					phat_ong_hai(oh_pick, cb_ref.global_position + Vector3(0.0, 1.8, 0.0), PRIO_HIGH, 22.0)
		elif p_loc.x > 40.0 and p_loc.z < -18.0:
			zone = "thot_not"
		if zone != "" and zone != _obs_dia_danh:
			_obs_dia_danh = zone
			su_kien_dich_chuyen_dia_danh(zone)

	# 6) Bắt nhịp quất xà-lul của đội AI (để cả 2 đội đều có tiếng roi & tiếng hô Nài 3D!)
	_obs_ai_whip_cd = maxf(_obs_ai_whip_cd - rdt, 0.0)
	if tt_dua == 2 and not la_2p and _obs_ai_whip_cd <= 0.0 and _san.has_method("doi_cua_ai"):
		var doi_ai: Node3D = _san.call("doi_cua_ai")
		if is_instance_valid(doi_ai) and bool(doi_ai.get("thuc_vua_phat")):
			doi_ai.set("thuc_vua_phat", false)
			_obs_ai_whip_cd = 0.45
			var idx_ai := 0 if doi_ai == _doi_truoc else 1
			var pos_ai: Vector3 = doi_ai.call("vi_tri_bua") if doi_ai.has_method("vi_tri_bua") else doi_ai.global_position
			var st_r := _sfx_roi[_rng.randi() % _sfx_roi.size()] if _sfx_roi.size() > 0 else _fb_roi
			_phat_sfx_3d(st_r, pos_ai, -5.0, _rng.randf_range(0.92, 1.06))
			if _rng.randf() < 0.50:
				phat_tieng_nai(idx_ai, "thuc", pos_ai)


func _phat_thoai_theo_shot_cutscene(shot_id: int) -> void:
	var v_i := clampi(int(_cutscene.get("_vong_idx")), 0, 2) if is_instance_valid(_cutscene) else 0
	var pl_thang := bool(_cutscene.get("_nguoi_choi_thang")) if is_instance_valid(_cutscene) else true
	match shot_id:
		101:
			phat_thoai_cutscene("nu_cutscene_chuong_1")
			if is_instance_valid(_doi_sau):
				phat_tieng_bo("phi_mui", _doi_sau.call("vi_tri_bo"))
		102:
			phat_thoai_cutscene("nu_cutscene_chuong_2")
		103:
			phat_thoai_cutscene("nu_cutscene_chuong_3")
		1:
			phat_thoai_cutscene("nu_cutscene_san")
			if is_instance_valid(_doi_sau):
				phat_tieng_bo("phi_mui", _doi_sau.call("vi_tri_bo"))
		2:
			phat_thoai_cutscene("boss_%d_intro" % v_i)
		3:
			phat_thoai_cutscene("hero_%d_intro" % v_i)
			if is_instance_valid(_doi_sau):
				phat_tieng_bo("rong", _doi_sau.call("vi_tri_bo"))
		10:
			if is_instance_valid(_doi_sau):
				phat_tieng_nai(1, "thuc", _doi_sau.call("vi_tri_bua"))
		20:
			phat_thoai_cutscene("nu_cutscene_outro")
			phat_reo_ho(1.0)
		21:
			phat_thoai_cutscene("hero_outro_thang" if pl_thang else "boss_outro_thang")


func _cap_nhat_nhac_va_dsp(rdt: float) -> void:
	var dang_noi := (
		_p_mc_fill.playing or _p_pa_L.playing or _p_narrator.playing
		or _p_cutscene_2d.playing or _p_cutscene_3d.playing
	)
	var target_duck := -7.2 if dang_noi else 0.0
	var duck_spd := 11.0 if dang_noi else 2.6
	_nhac_duck_db = lerpf(_nhac_duck_db, target_duck, 1.0 - exp(-rdt * duck_spd))

	if _nhac_xfade < 1.0:
		_nhac_xfade = minf(_nhac_xfade + rdt / maxf(_nhac_xfade_dur, 0.15), 1.0)
	var cur := _nhac_decks[_nhac_active]
	var prev := _nhac_decks[1 - _nhac_active]
	var sanh_trim := -2.0 if _nhac_sanh_mo else 0.0
	if bat_am:
		var g_in := sqrt(clampf(_nhac_xfade, 0.0001, 1.0))
		var g_out := sqrt(clampf(1.0 - _nhac_xfade, 0.0, 1.0))
		cur.volume_db = _nhac_target_db + linear_to_db(g_in) + _nhac_duck_db + sanh_trim
		if _nhac_xfade >= 0.999:
			if prev.playing:
				prev.stop()
			prev.volume_db = -80.0
		elif prev.playing:
			prev.volume_db = _nhac_prev_db + linear_to_db(maxf(g_out, 0.0001)) + _nhac_duck_db + sanh_trim
		var p_tgt := 0.92 if _quay_cham else 1.0
		cur.pitch_scale = lerpf(cur.pitch_scale, p_tgt, 1.0 - exp(-rdt * 6.0))
	else:
		cur.volume_db = -80.0
		prev.volume_db = -80.0

	if _fx_music_lp != null:
		var cut_m := 1750.0 if _quay_cham else (11500.0 if _nhac_sanh_mo else 20500.0)
		_fx_music_lp.cutoff_hz = lerpf(_fx_music_lp.cutoff_hz, cut_m, 1.0 - exp(-rdt * 6.5))
	if _fx_sfx_lp != null:
		var cut_s := 2400.0 if _quay_cham else 20500.0
		_fx_sfx_lp.cutoff_hz = lerpf(_fx_sfx_lp.cutoff_hz, cut_s, 1.0 - exp(-rdt * 7.5))


func _cap_nhat_bo_dem_thoai(rdt: float) -> void:
	if _voice_busy_t > 0.0:
		_voice_busy_t = maxf(_voice_busy_t - rdt, 0.0)
		if _voice_busy_t <= 0.0:
			_voice_prio = 0
	if not _voice_cd.is_empty():
		_cd_erase.clear()
		for k in _voice_cd:
			var v: float = float(_voice_cd[k]) - rdt
			if v <= 0.0:
				_cd_erase.append(str(k))
			else:
				_voice_cd[k] = v
		for ek in _cd_erase:
			_voice_cd.erase(ek)
	_nai_cd[0] = maxf(_nai_cd[0] - rdt, 0.0)
	_nai_cd[1] = maxf(_nai_cd[1] - rdt, 0.0)
	_bo_rong_cd = maxf(_bo_rong_cd - rdt, 0.0)
	_reo_cd = maxf(_reo_cd - rdt, 0.0)
	_slip_sfx_cd = maxf(_slip_sfx_cd - rdt, 0.0)
	_mc_near_cd = maxf(_mc_near_cd - rdt, 0.0)
	_mc_slip_cd = maxf(_mc_slip_cd - rdt, 0.0)
	_mc_boost_cd = maxf(_mc_boost_cd - rdt, 0.0)
	_mc_cua_cd = maxf(_mc_cua_cd - rdt, 0.0)
	_mc_met_cd = maxf(_mc_met_cd - rdt, 0.0)
	_mc_lech_cd = maxf(_mc_lech_cd - rdt, 0.0)
	_mc_co_vu_cd = maxf(_mc_co_vu_cd - rdt, 0.0)
	_kg_cd = maxf(_kg_cd - rdt, 0.0)
	_ong_hai_cd = maxf(_ong_hai_cd - rdt, 0.0)


func _cap_nhat_am_hoc_the_gioi(rdt: float) -> void:
	var cam_pos := _cam.global_position if is_instance_valid(_cam) else Vector3.ZERO
	var slow_pitch := 0.66 if _quay_cham else 1.0
	# Điều chỉnh vật lý âm thanh theo 3 Mặt Sân Động (0=Chuẩn, 1=Bùn Đặc, 2=Mưa Sâu)
	var mat_idx := int(_san.get("mat_san_idx")) if is_instance_valid(_san) and _san.get("mat_san_idx") != null else 0
	var k_water_surf := 0.72 if mat_idx == 1 else (1.35 if mat_idx == 2 else 1.0)
	var k_mud_surf := 1.30 if mat_idx == 1 else (0.85 if mat_idx == 2 else 1.0)

	var max_v := 0.0
	var k_smooth_fast := 1.0 - exp(-rdt * 8.2)
	var k_smooth_fade := 1.0 - exp(-rdt * 7.0)
	var k_smooth_med := 1.0 - exp(-rdt * 5.2)
	for ti in 2:
		var d: Node3D = _doi_truoc if ti == 0 else _doi_sau
		if not is_instance_valid(d):
			continue
		var v: float = float(d.get("v"))
		max_v = maxf(max_v, v)
		var v_n := clampf(v / 12.0, 0.0, 1.25)
		var water_d: float = float(d.get("do_sau_nuoc_hien_tai"))
		var rut_d: float = float(d.get("do_lun_ranh_hien_tai"))
		var slip: float = absf(float(d.get("bua_slip_angle")))
		var suc_ben: float = float(d.get("suc_ben"))
		var water_f := clampf((water_d + 0.01) / 0.055 * k_water_surf, 0.0, 1.25)
		var mud_f := clampf((1.0 - water_f * 0.35 + rut_d * 0.45) * k_mud_surf, 0.25, 1.35)
		var drift_boost := 1.0 + clampf(slip * 2.2, 0.0, 0.85)

		var pos_bua: Vector3 = d.call("vi_tri_bua") if d.has_method("vi_tri_bua") else d.global_position
		var pos_bo: Vector3 = d.call("vi_tri_bo") if d.has_method("vi_tri_bo") else d.global_position
		var dist_sq := cam_pos.distance_squared_to(pos_bua)
		var in_range := dist_sq < 4624.0 # 68m^2

		# A) Xé nước bừa 3D (Doppler + vận tốc^2 + trượt ngang)
		var pw := _p_nuoc_bua[ti]
		pw.global_position = pos_bua + Vector3(0.0, 0.25, 0.0)
		var w_amp := v_n * v_n * (0.22 + 0.78 * water_f) * drift_boost
		if in_range and w_amp > 0.035 and pw.stream != null:
			if not pw.playing:
				pw.play(_rng.randf_range(0.0, 3.5))
			pw.volume_db = lerpf(pw.volume_db, lerpf(-34.0, -6.5, clampf(w_amp, 0.0, 1.0)), k_smooth_fast)
			pw.pitch_scale = clampf((0.80 + 0.46 * v_n + slip * 0.25) * slow_pitch, 0.45, 1.55)
		else:
			pw.volume_db = lerpf(pw.volume_db, -60.0, k_smooth_fade)
			if pw.playing and pw.volume_db < -55.0:
				pw.stop()

		# B) Cày bùn sình & cọt kẹt bừa gỗ 3D
		var pm := _p_bun_bua[ti]
		pm.global_position = pos_bua + Vector3(0.0, 0.18, 0.0)
		var m_amp := v_n * mud_f * (0.65 + 0.35 * drift_boost)
		if in_range and m_amp > 0.05 and pm.stream != null:
			if not pm.playing:
				pm.play(_rng.randf_range(0.0, 3.5))
			pm.volume_db = lerpf(pm.volume_db, lerpf(-34.0, -8.5, clampf(m_amp, 0.0, 1.0)), k_smooth_fast)
			pm.pitch_scale = clampf((0.76 + 0.42 * v_n) * slow_pitch, 0.45, 1.45)
		else:
			pm.volume_db = lerpf(pm.volume_db, -60.0, k_smooth_fade)
			if pm.playing and pm.volume_db < -55.0:
				pm.stop()

		# C) Hơi thở dốc của đôi bò phi nước đại 3D
		var pb := _p_tho_bo[ti]
		pb.global_position = pos_bo + Vector3(0.0, 1.15, 0.0)
		var b_amp := clampf((v_n - 0.18) * (0.65 + 0.55 * (1.0 - suc_ben)), 0.0, 1.0)
		if dist_sq < 2025.0 and b_amp > 0.05 and pb.stream != null:
			if not pb.playing:
				pb.play(_rng.randf_range(0.0, 2.5))
			pb.volume_db = lerpf(pb.volume_db, lerpf(-32.0, -11.5, b_amp), k_smooth_med)
			pb.pitch_scale = clampf((0.85 + 0.38 * v_n) * slow_pitch, 0.50, 1.40)
		else:
			pb.volume_db = lerpf(pb.volume_db, -60.0, k_smooth_fade)
			if pb.playing and pb.volume_db < -55.0:
				pb.stop()

		# D) Đồng bộ 1:1 móng bò chạm bùn/nước 3D tại đúng tọa độ thế giới của từng móng!
		var prev_arr: PackedFloat32Array = _prev_hoof_td[ti]
		var cd_arr: PackedFloat32Array = _hoof_cd[ti]
		for hi in 4:
			cd_arr[hi] = maxf(cd_arr[hi] - rdt, 0.0)
		if dist_sq < 2704.0 and v > 0.45:
			var bo_list: Variant = d.get("bo")
			if bo_list is Array and bo_list.size() > 0:
				for b_idx in mini(bo_list.size(), 2):
					var ox: Node3D = bo_list[b_idx]
					if not is_instance_valid(ox):
						continue
					var td_arr: PackedFloat32Array = ox.get("hoof_touchdown")
					var pos_arr: PackedVector3Array = ox.get("hoof_world_pos")
					var imp_arr: PackedFloat32Array = ox.get("hoof_impacts")
					var mud_arr: PackedFloat32Array = ox.get("hoof_mud_depth")
					if td_arr.size() < 4 or pos_arr.size() < 4:
						continue
					var legs := _LEGS_0 if b_idx == 0 else _LEGS_1
					for li in legs:
						var slot := b_idx * 2 + (0 if li < 2 else 1)
						var td_now := td_arr[li]
						if td_now > 0.5 and prev_arr[slot] <= 0.5 and cd_arr[slot] <= 0.0:
							cd_arr[slot] = 0.10
							var imp := imp_arr[li] if li < imp_arr.size() else 0.7
							var md := mud_arr[li] if li < mud_arr.size() else 0.5
							var use_water := water_f > 0.42 or (md > 0.55 and mat_idx != 1 and _rng.randf() < 0.55)
							_phat_mong_3d(pos_arr[li], use_water, clampf(v_n * 0.75 + imp * 0.35, 0.25, 1.15), slow_pitch)
						prev_arr[slot] = td_now

		if d.has_method("vi_tri_mat_nai_global"):
			_p_nai_3d[ti].global_position = d.call("vi_tri_mat_nai_global")
		else:
			_p_nai_3d[ti].global_position = pos_bua + Vector3(0.0, 1.5, 0.0)

	# 2) Bước chân 3D của nhân vật đi bộ (đất khô vs bùn ướt)
	if is_instance_valid(_nguoi_choi) and bool(_nguoi_choi.get("dang_hoat_dong")):
		var f_td: PackedFloat32Array = _nguoi_choi.get("foot_touchdown")
		var f_pos: PackedVector3Array = _nguoi_choi.get("foot_world_pos")
		var f_spd: float = float(_nguoi_choi.get("toc_do_ngang"))
		var loi_bun: bool = bool(_nguoi_choi.get("dang_loi_bun"))
		for fi in 2:
			_foot_cd[fi] = maxf(_foot_cd[fi] - rdt, 0.0)
			if fi < f_td.size() and fi < f_pos.size():
				if f_td[fi] > 0.5 and _prev_foot_td[fi] <= 0.5 and _foot_cd[fi] <= 0.0 and f_spd > 0.45:
					_foot_cd[fi] = 0.16
					_phat_buoc_chan_3d(f_pos[fi], loi_bun, clampf(f_spd / 5.5, 0.35, 1.0), slow_pitch)
				_prev_foot_td[fi] = f_td[fi]

	# 3) Phản ứng đám đông 3D, cổ vũ tiếng Việt 3D & bình luận kịch tính chuyên sâu
	var tt_dua := int(_san.get("trang_thai_dua")) if is_instance_valid(_san) else 0
	var target_excite := 0.18
	if tt_dua == 2:
		var vong := int(_san.call("vong_hien_tai")) if _san.has_method("vong_hien_tai") else 1
		target_excite = 0.55 if vong == 1 else 0.86
		var t_dua: float = float(_san.get("thoi_gian_dua"))
		var doi_ban: Node3D = _san.call("doi_cua_nguoi_choi") if _san.has_method("doi_cua_nguoi_choi") else _doi_sau
		if is_instance_valid(_doi_truoc) and is_instance_valid(_doi_sau):
			var gap: float = _doi_sau.call("vi_tri_bua").distance_to(_doi_truoc.call("vi_tri_bua"))
			var closing_spd := (_prev_gap_m - gap) / maxf(rdt, 0.004) if _prev_gap_m < 80.0 else 0.0
			_prev_gap_m = gap
			if gap < 5.5:
				target_excite = 1.0
			if not _mc_vong_ho_da_doc and vong == 1 and t_dua > 5.0 and t_dua < 11.0:
				_mc_vong_ho_da_doc = true
				phat_mc("mc_vong_ho", PRIO_LOW, 18.0)
			if t_dua > 4.5 and gap < 4.8 and _mc_near_cd <= 0.0:
				_mc_near_cd = 11.5
				var near_clip := "mc_vuot_mat" if gap < 2.4 else ("mc_sap_cham_bua" if _rng.randf() < 0.55 else "mc_ap_sat_kich_tinh")
				phat_mc(near_clip, PRIO_NORMAL, 10.0)
				phat_reo_ho(0.85)
				phat_khan_gia_3d(1 if gap < 3.6 else 0)
			elif t_dua > 8.0 and vong >= 2 and closing_spd > 2.4 and gap < 11.0 and _mc_near_cd <= 0.0:
				_mc_near_cd = 13.0
				phat_mc("mc_loi_nguoc_dong", PRIO_NORMAL, 14.0)
				phat_khan_gia_3d(2)
		if is_instance_valid(doi_ban):
			var cv_db := maxf(float(doi_ban.get("chu_vi")), 1.0)
			var qd_db := float(doi_ban.get("quang_duong_tich_luy"))
			if not _mc_nuoc_rut_da_doc and vong >= 2 and (cv_db * 2.0 - qd_db) < 36.0 and qd_db > cv_db * 1.4:
				_mc_nuoc_rut_da_doc = true
				phat_mc("mc_nuoc_rut", PRIO_HIGH, 18.0)
				phat_reo_ho(1.0)
				phat_khan_gia_3d(4)
			elif float(doi_ban.get("suc_ben")) < 0.24 and t_dua > 8.0 and _mc_met_cd <= 0.0:
				_mc_met_cd = 22.0
				phat_mc("mc_bo_met", PRIO_LOW, 20.0)
			elif float(doi_ban.get("_tr_kappa")) > 0.030 and float(doi_ban.get("v")) > 8.2 and _mc_cua_cd <= 0.0:
				_mc_cua_cd = 17.0
				var idx_p := 1 if doi_ban == _doi_sau else 0
				phat_tieng_nai(idx_p, "cua", doi_ban.call("vi_tri_bua"))
				if _rng.randf() < 0.55:
					phat_mc("mc_cua_gat", PRIO_LOW, 16.0)
				else:
					phat_khan_gia_3d(3)
		if t_dua > 12.0 and _voice_busy_t <= 0.0 and _mc_co_vu_cd <= 0.0:
			_mc_co_vu_cd = 20.0
			phat_mc("mc_co_vu_chung", PRIO_LOW, 24.0)
		if _kg_cd <= 0.0 and _crowd_excite > 0.60 and _rng.randf() < rdt * 0.28:
			phat_khan_gia_3d(-1)
	elif tt_dua == 3:
		target_excite = 0.92
	elif tt_dua == 1:
		target_excite = 0.45

	_crowd_excite = lerpf(_crowd_excite, target_excite, 1.0 - exp(-rdt * 2.4))
	_p_crowd_bac.volume_db = lerpf(-20.0, -7.5, _crowd_excite)
	_p_crowd_nam.volume_db = lerpf(-23.0, -10.5, _crowd_excite)
	_p_crowd_bac.pitch_scale = lerpf(0.95, 1.08, _crowd_excite)

	# 4) Không gian môi trường theo buổi (Sáng / Trưa / Chiều Vàng) & Chuông Chùa Miêu Tiên
	var buoi_now := int(_anh_sang.get("buoi")) if is_instance_valid(_anh_sang) else 2
	var gio_db := -24.0 if buoi_now == 0 else (-20.0 if buoi_now == 1 else -21.5)
	var chim_db := -17.5 if buoi_now == 0 else (-38.0 if buoi_now == 1 else -30.0)
	var ve_db := -42.0 if buoi_now == 0 else (-21.0 if buoi_now == 1 else -18.5)
	if is_instance_valid(_san) and bool(_san.get("dang_di_bo")):
		gio_db += 2.5
		chim_db += 3.5
		ve_db += 3.0
	_p_gio.volume_db = lerpf(_p_gio.volume_db, gio_db, 1.0 - exp(-rdt * 1.8))
	_p_chim.volume_db = lerpf(_p_chim.volume_db, chim_db, 1.0 - exp(-rdt * 1.8))
	_p_ve.volume_db = lerpf(_p_ve.volume_db, ve_db, 1.0 - exp(-rdt * 1.8))

	_chuong_timer -= rdt
	if _chuong_timer <= 0.0:
		if cam_pos.distance_to(_p_chuong_chua.global_position) < 240.0 and _p_chuong_chua.stream != null and not _p_chuong_chua.playing:
			_p_chuong_chua.pitch_scale = _rng.randf_range(0.985, 1.015)
			_p_chuong_chua.play()
		_chuong_timer = _rng.randf_range(24.0, 38.0) if buoi_now == 2 else _rng.randf_range(34.0, 52.0)

	# Tiếng bò rống tự nhiên khi phi nước đại
	if tt_dua == 2 and max_v > 7.8 and _bo_rong_cd <= 0.0 and _rng.randf() < rdt * 0.22:
		var t_pick: Node3D = _doi_sau if _rng.randf() < 0.55 else _doi_truoc
		if is_instance_valid(t_pick):
			phat_tieng_bo("rong", t_pick.call("vi_tri_bo"))
			_bo_rong_cd = _rng.randf_range(7.5, 13.0)


func _phat_mong_3d(pos_w: Vector3, la_nuoc: bool, amp: float, slow_pitch: float) -> void:
	var arr := _sfx_mong_nuoc if (la_nuoc and _sfx_mong_nuoc.size() > 0) else _sfx_mong_bun
	if arr.is_empty():
		return
	var p := _pool_mong[_pool_mong_idx]
	_pool_mong_idx = (_pool_mong_idx + 1) % _pool_mong.size()
	p.global_position = pos_w
	p.stream = arr[_rng.randi() % arr.size()]
	p.pitch_scale = _rng.randf_range(0.88, 1.15) * slow_pitch
	p.volume_db = lerpf(-16.0, -3.5, clampf(amp, 0.0, 1.0))
	p.play()


func _phat_buoc_chan_3d(pos_w: Vector3, loi_bun: bool, amp: float, slow_pitch: float) -> void:
	var arr := _sfx_buoc_bun if (loi_bun and _sfx_buoc_bun.size() > 0) else _sfx_buoc_dat
	if arr.is_empty():
		return
	var p := _pool_mong[_pool_mong_idx]
	_pool_mong_idx = (_pool_mong_idx + 1) % _pool_mong.size()
	p.global_position = pos_w
	p.stream = arr[_rng.randi() % arr.size()]
	p.pitch_scale = _rng.randf_range(0.90, 1.12) * slow_pitch
	p.volume_db = lerpf(-15.0, -5.0, clampf(amp, 0.0, 1.0))
	p.play()


func _phat_sfx_3d(stream: AudioStream, pos_w: Vector3, vol_db := -3.0, pitch := 1.0) -> void:
	if not bat_am or stream == null:
		return
	if is_instance_valid(_cam) and _cam.global_position.distance_squared_to(pos_w) > 5776.0:
		return
	var p := _pool_sfx3d[_pool_sfx3d_idx]
	_pool_sfx3d_idx = (_pool_sfx3d_idx + 1) % _pool_sfx3d.size()
	p.global_position = pos_w
	p.stream = stream
	p.volume_db = vol_db
	p.pitch_scale = pitch * (0.70 if _quay_cham else 1.0)
	p.play()


# ==============================================================================
# 4. QUẢN LÝ NHẠC ĐA BÀI, LỒNG TIẾNG & SỰ KIỆN LỄ HỘI
# ==============================================================================

func _chon_nhac_kham_pha() -> String:
	var buoi_now := int(_anh_sang.get("buoi")) if is_instance_valid(_anh_sang) else 2
	if buoi_now == 2 and _co_nhac("ho_song_hau"):
		return "ho_song_hau"
	if buoi_now == 0 and _co_nhac("don_ca_tai_tu"):
		return "don_ca_tai_tu"
	return "kham_pha"


func _chon_nhac_vong_ho(la_2p := false, la_mua_giai := false, chang_idx := 0) -> String:
	var cd_choi := int(_san.get("che_do_choi")) if is_instance_valid(_san) and _san.get("che_do_choi") != null else 0
	if la_2p or cd_choi == 5:
		return "doi_khang_2p"
	if cd_choi == 3 and _co_nhac("loi_dai"):
		return "loi_dai"
	if cd_choi == 2 and _co_nhac("ly_ngua_o"):
		return "ly_ngua_o"
	if cd_choi == 4 and _co_nhac("ly_ngua_o"):
		return "ly_ngua_o"
	if la_mua_giai:
		if chang_idx == 1 and _co_nhac("sene_dolta"):
			return "sene_dolta"
		if chang_idx >= 2 and _co_nhac("ly_ngua_o"):
			return "ly_ngua_o"
		return "vong_ho"
	if (_luot_dua_dem % 2) == 1 and _co_nhac("ly_ngua_o"):
		return "ly_ngua_o"
	return "vong_ho"


func _chon_nhac_vong_tha() -> String:
	var cd_choi := int(_san.get("che_do_choi")) if is_instance_valid(_san) and _san.get("che_do_choi") != null else 0
	var la_mg := is_instance_valid(_mua_giai) and bool(_mua_giai.get("dang_o_mua_giai"))
	var ch_i := int(_mua_giai.get("chang_hien_tai")) if la_mg else 0
	if (cd_choi == 3 or (la_mg and ch_i >= 2)) and _co_nhac("loi_dai"):
		return "loi_dai"
	return "vong_tha"


func _ap_dung_am_luong_bus() -> void:
	var db_m := -80.0 if vol_nhac <= 0.01 else linear_to_db(clampf(vol_nhac, 0.01, 1.5))
	var db_v := -80.0 if (vol_giong <= 0.01 or not bat_giong_noi) else linear_to_db(clampf(vol_giong, 0.01, 1.5))
	var db_s := -80.0 if vol_sfx <= 0.01 else linear_to_db(clampf(vol_sfx, 0.01, 1.5))
	if _bus_music_idx >= 0:
		AudioServer.set_bus_volume_db(_bus_music_idx, db_m)
	for b_v in [_bus_mc_idx, _bus_nar_idx, _bus_nai_idx]:
		if b_v >= 0:
			AudioServer.set_bus_volume_db(b_v, db_v)
	for b_s in [_bus_sfx_idx, _bus_amb_idx, _bus_ui_idx]:
		if b_s >= 0:
			AudioServer.set_bus_volume_db(b_s, db_s)


func dat_am_luong_nhac(v: float) -> void:
	vol_nhac = clampf(v, 0.0, 1.25)
	_ap_dung_am_luong_bus()


func dat_am_luong_giong(v: float) -> void:
	vol_giong = clampf(v, 0.0, 1.25)
	_ap_dung_am_luong_bus()


func dat_am_luong_sfx(v: float) -> void:
	vol_sfx = clampf(v, 0.0, 1.25)
	_ap_dung_am_luong_bus()


func dat_bat_giong_noi(bat: bool) -> void:
	bat_giong_noi = bat
	_ap_dung_am_luong_bus()
	if not bat:
		for p in [_p_pa_L, _p_pa_R, _p_cutscene_3d, _p_ong_hai_3d]:
			if p: p.stop()
		for p2 in [_p_mc_fill, _p_narrator, _p_cutscene_2d]:
			if p2: p2.stop()
		for pn in _p_nai_3d:
			if pn: pn.stop()
		for pkg in _p_kg_3d:
			if pkg: pkg.stop()


func dat_bat_phu_de(bat: bool) -> void:
	bat_phu_de = bat


func chon_bai_nhac_theo_id(id_nhac: String, thu_cong := true) -> String:
	if not _co_nhac(id_nhac):
		return ten_nhac_hien_tai
	khoa_nhac_thu_cong = thu_cong
	dat_ngu_canh_nhac(id_nhac, 0.75, true)
	phat_ui("chon")
	return ten_nhac_hien_tai


func danh_sach_nhac() -> Array:
	return DS_NHAC


func phat_thuyet_minh_van_hoa(chu_de := "sene") -> void:
	if chu_de == "luat":
		phat_nu_thuyet_minh("nu_luat_dua", PRIO_CRITICAL, 1.5)
	elif chu_de == "thot_not":
		phat_nu_thuyet_minh("nu_thot_not", PRIO_HIGH, 1.5)
	else:
		phat_nu_thuyet_minh("nu_van_hoa_sene", PRIO_CRITICAL, 1.5)


func _phat_phu_de(id_clip: String, dur: float) -> void:
	if not bat_phu_de or not _phu_de_map.has(id_clip):
		return
	var info: Variant = _phu_de_map[id_clip]
	if info is Dictionary:
		var spk := str(info.get("nguoi_noi", ""))
		var txt := str(info.get("noi_dung", ""))
		if txt != "":
			phu_de_thoai.emit(spk, txt, clampf(dur + 0.65, 2.0, 9.5))


func dat_ngu_canh_nhac(id_nhac: String, fade_s := 1.4, ep_doi := false) -> void:
	if khoa_nhac_thu_cong and not ep_doi:
		return
	if id_nhac == nhac_hien_tai_id and _nhac_decks[_nhac_active].playing:
		return
	var st_m := _lay_nhac(id_nhac)
	if st_m == null:
		return
	nhac_hien_tai_id = id_nhac
	ten_nhac_hien_tai = str(_nhac_ten.get(id_nhac, id_nhac))
	_nhac_prev_db = _nhac_target_db
	_nhac_target_db = float(_nhac_db.get(id_nhac, -10.5))
	_nhac_active = 1 - _nhac_active
	_nhac_xfade = 0.0
	_nhac_xfade_dur = maxf(fade_s, 0.15)
	var deck := _nhac_decks[_nhac_active]
	deck.stream = st_m
	deck.volume_db = -72.0
	deck.pitch_scale = 0.92 if _quay_cham else 1.0
	if bat_am:
		deck.play()
	nhac_doi.emit(id_nhac, ten_nhac_hien_tai, khoa_nhac_thu_cong)


func doi_bai_nhac_ke_tiep() -> String:
	var ids: Array[String] = []
	for item in DS_NHAC:
		ids.append(str(item["id"]))
	var cur_i := ids.find(nhac_hien_tai_id)
	if khoa_nhac_thu_cong and cur_i == ids.size() - 1:
		khoa_nhac_thu_cong = false
		nhac_doi.emit(nhac_hien_tai_id, ten_nhac_hien_tai, false)
		return "Tự động theo cảnh · %s" % ten_nhac_hien_tai
	khoa_nhac_thu_cong = true
	var next_id := ids[(cur_i + 1) % ids.size()]
	dat_ngu_canh_nhac(next_id, 0.75, true)
	phat_ui("chon")
	return "%s (%d/%d)" % [ten_nhac_hien_tai, ((cur_i + 1) % ids.size()) + 1, ids.size()]


func dat_sanh_mo(mo: bool) -> void:
	_nhac_sanh_mo = mo
	if mo:
		_sanh_vao_count += 1
		var track_sanh := "don_ca_tai_tu" if ((_sanh_vao_count % 2) == 0 and _co_nhac("don_ca_tai_tu")) else "sanh"
		dat_ngu_canh_nhac(track_sanh, 1.2)
		if not _da_chao_sanh and bat_am:
			_da_chao_sanh = true
			phat_nu_thuyet_minh("nu_sanh_chao", PRIO_HIGH, 20.0)
	else:
		if is_instance_valid(_san):
			if bool(_san.get("dang_2_nguoi")):
				dat_ngu_canh_nhac("doi_khang_2p", 1.0)
			elif bool(_san.get("dang_di_bo")):
				dat_ngu_canh_nhac(_chon_nhac_kham_pha(), 1.2)
			elif int(_san.get("trang_thai_dua")) == 2 and bool(_san.get("_da_bao_vong_tha")):
				dat_ngu_canh_nhac(_chon_nhac_vong_tha(), 0.9)
			else:
				dat_ngu_canh_nhac("vong_ho", 1.3)


func dat_quay_cham(bat: bool) -> void:
	_quay_cham_ep = bat
	_quay_cham = bat


func phat_mc(id_clip: String, prio := PRIO_NORMAL, cd_s := 5.0) -> void:
	if not bat_am or not bat_giong_noi or not _co_giong(id_clip):
		return
	if _voice_cd.has(id_clip):
		return
	if _voice_busy_t > 0.0 and prio < _voice_prio:
		return
	var st: AudioStream = _lay_giong(id_clip)
	if st == null:
		return
	if prio >= PRIO_HIGH:
		_p_narrator.stop()
	_p_pa_L.stream = st
	_p_pa_R.stream = st
	_p_mc_fill.stream = st
	_p_pa_L.play()
	_p_pa_R.play()
	_p_mc_fill.play()
	var dur := clampf(st.get_length(), 0.7, 9.0)
	_voice_prio = prio
	_voice_busy_t = dur
	if cd_s > 0.0:
		_voice_cd[id_clip] = cd_s
	if id_clip != "mc_dem_3" and id_clip != "mc_dem_2" and id_clip != "mc_dem_1":
		_phat_phu_de(id_clip, dur)


func phat_nu_thuyet_minh(id_clip: String, prio := PRIO_HIGH, cd_s := 4.0) -> void:
	if not bat_am or not bat_giong_noi or not _co_giong(id_clip):
		return
	if _voice_cd.has(id_clip):
		return
	if _voice_busy_t > 0.0 and prio < _voice_prio:
		return
	var st: AudioStream = _lay_giong(id_clip)
	if st == null:
		return
	_p_pa_L.stop()
	_p_pa_R.stop()
	_p_mc_fill.stop()
	_p_narrator.stream = st
	_p_narrator.play()
	var dur := clampf(st.get_length(), 0.8, 11.0)
	_voice_prio = prio
	_voice_busy_t = dur
	if cd_s > 0.0:
		_voice_cd[id_clip] = cd_s
	_phat_phu_de(id_clip, dur)


func phat_ong_hai(id_clip: String, pos_w := Vector3.ZERO, prio := PRIO_HIGH, cd_s := 14.0) -> void:
	if not bat_am or not bat_giong_noi or not _co_giong(id_clip):
		return
	if _voice_cd.has(id_clip):
		return
	if _voice_busy_t > 0.0 and prio < _voice_prio:
		return
	var st: AudioStream = _lay_giong(id_clip)
	if st == null:
		return
	var dur := clampf(st.get_length(), 0.9, 9.5)
	if _p_ong_hai_3d != null and pos_w != Vector3.ZERO:
		_p_ong_hai_3d.global_position = pos_w
		_p_ong_hai_3d.stream = st
		_p_ong_hai_3d.play()
	else:
		_p_narrator.stream = st
		_p_narrator.play()
	_voice_prio = prio
	_voice_busy_t = dur
	if cd_s > 0.0:
		_voice_cd[id_clip] = cd_s
	_phat_phu_de(id_clip, dur)


func phat_khan_gia_3d(idx_clip := -1) -> void:
	if not bat_am or not bat_giong_noi or _kg_cd > 0.0 or _p_kg_3d.is_empty():
		return
	var k_i := idx_clip if (idx_clip >= 0 and idx_clip < 6) else (_rng.randi() % 6)
	var cid := "kg_co_vu_%d" % k_i
	var st_kg := _lay_giong(cid)
	if st_kg == null:
		return
	var p := _p_kg_3d[_rng.randi() % _p_kg_3d.size()]
	p.stream = st_kg
	p.pitch_scale = _rng.randf_range(0.95, 1.07) * (0.84 if _quay_cham else 1.0)
	p.play()
	_kg_cd = _rng.randf_range(5.5, 9.0)


func phat_thoai_cutscene(id_clip: String, pos_w := Vector3.ZERO, dung_3d := false) -> void:
	if not bat_am or not bat_giong_noi or not _co_giong(id_clip):
		return
	dung_thoai_cutscene()
	var st: AudioStream = _lay_giong(id_clip)
	if st == null:
		return
	if dung_3d and pos_w != Vector3.ZERO:
		_p_cutscene_3d.global_position = pos_w
		_p_cutscene_3d.stream = st
		_p_cutscene_3d.play()
	else:
		_p_cutscene_2d.stream = st
		_p_cutscene_2d.play()
	_voice_prio = PRIO_CRITICAL
	_voice_busy_t = clampf(st.get_length(), 1.0, 10.0)


func dung_thoai_cutscene() -> void:
	_p_cutscene_2d.stop()
	_p_cutscene_3d.stop()
	_p_narrator.stop()
	_voice_busy_t = 0.0
	_voice_prio = 0


func phat_tieng_nai(doi_idx: int, loai := "thuc", pos_w := Vector3.ZERO) -> void:
	if not bat_am or not bat_giong_noi:
		return
	var idx := clampi(doi_idx, 0, 1)
	if _nai_cd[idx] > 0.0 and loai != "thang" and loai != "combo":
		return
	var keys: Array = []
	if idx == 1:
		match loai:
			"ghim": keys = ["nai_ghim_0", "nai_ghim_1"]
			"cua": keys = ["nai_cua_0", "nai_ghim_1"]
			"combo": keys = ["nai_combo_0", "nai_combo_1"]
			"thang": keys = ["nai_thang_0", "nai_thang_1"]
			"gan_cham": keys = ["nai_thuc_6", "nai_thuc_5", "nai_thuc_2"]
			_: keys = ["nai_thuc_0", "nai_thuc_1", "nai_thuc_2", "nai_thuc_3", "nai_thuc_4", "nai_thuc_5", "nai_thuc_6"]
	else:
		match loai:
			"ghim": keys = ["nai_ghim_0"]
			"cua": keys = ["nai_cua_0", "nai_ghim_0"]
			"thang": keys = ["nai_thang_0"]
			_: keys = ["nai_dt_thuc_0", "nai_dt_thuc_1", "nai_dt_thuc_2", "nai_dt_thuc_3"]
	var k := str(keys[_rng.randi() % keys.size()])
	if not _co_giong(k):
		k = "nai_thuc_0"
	var st_nai := _lay_giong(k)
	if st_nai == null:
		return
	var p := _p_nai_3d[idx]
	if pos_w != Vector3.ZERO:
		p.global_position = pos_w
	p.stream = st_nai
	p.pitch_scale = _rng.randf_range(0.96, 1.05) * (0.82 if _quay_cham else 1.0)
	p.play()
	_nai_cd[idx] = _rng.randf_range(2.4, 4.0)


func phat_tieng_bo(loai := "rong", pos_w := Vector3.ZERO) -> void:
	if not bat_am:
		return
	var st: AudioStream = _sfx_bo_phi_mui if loai == "phi_mui" else (
		_sfx_bo_rong[_rng.randi() % _sfx_bo_rong.size()] if _sfx_bo_rong.size() > 0 else null
	)
	if st == null:
		return
	if pos_w != Vector3.ZERO:
		_phat_sfx_3d(st, pos_w, -2.5 if loai == "rong" else -4.0, _rng.randf_range(0.92, 1.08))
	else:
		_p_drum.stream = st
		_p_drum.volume_db = -5.0
		_p_drum.play()


func phat_reo_ho(cuong_do := 1.0) -> void:
	if not bat_am or _sfx_reo_ho.is_empty() or _reo_cd > 0.0:
		return
	_p_reo.stream = _sfx_reo_ho[_rng.randi() % _sfx_reo_ho.size()]
	_p_reo.volume_db = lerpf(-15.0, -5.5, clampf(cuong_do, 0.2, 1.0))
	_p_reo.pitch_scale = _rng.randf_range(0.96, 1.05)
	_p_reo.play()
	_reo_cd = 3.0


func phat_cong_chieng(vol_db := -5.0) -> void:
	if not bat_am or _sfx_cong_chieng == null:
		return
	_p_gong.stream = _sfx_cong_chieng
	_p_gong.volume_db = vol_db
	_p_gong.pitch_scale = _rng.randf_range(0.98, 1.02)
	_p_gong.play()


func phat_ui(loai := "click") -> void:
	if not bat_am:
		return
	var st := _sfx_ui_chon if loai == "chon" else _sfx_ui_click
	if st == null:
		return
	_p_ui.stream = st
	_p_ui.pitch_scale = _rng.randf_range(0.97, 1.04)
	_p_ui.play()


# ==============================================================================
# 5. SỰ KIỆN ĐUA & ĐỊA DANH
# ==============================================================================

func su_kien_vao_vach(la_2p := false, la_mua_giai := false, chang_idx := 0) -> void:
	_luot_dua_dem += 1
	_mc_vong_ho_da_doc = false
	_mc_nuoc_rut_da_doc = false
	_prev_gap_m = 99.0
	_mc_near_cd = 4.0
	_mc_slip_cd = 6.0
	_mc_boost_cd = 5.0
	_mc_cua_cd = 8.0
	_mc_met_cd = 10.0
	_mc_co_vu_cd = 14.0
	var cd_choi := int(_san.get("che_do_choi")) if is_instance_valid(_san) and _san.get("che_do_choi") != null else 0
	var mat_idx := int(_san.get("mat_san_idx")) if is_instance_valid(_san) and _san.get("mat_san_idx") != null else 0
	dat_ngu_canh_nhac(_chon_nhac_vong_ho(la_2p, la_mua_giai, chang_idx), 1.1)
	if la_2p or cd_choi == 5:
		phat_mc("mc_doi_khang_2p", PRIO_HIGH, 3.0)
	elif cd_choi == 2:
		phat_mc("mc_time_trial", PRIO_HIGH, 4.0)
	elif cd_choi == 3:
		phat_mc("mc_loi_dai", PRIO_HIGH, 4.0)
	elif cd_choi == 4:
		phat_mc("mc_thu_thach", PRIO_HIGH, 4.0)
	elif la_mua_giai:
		var keys := ["mc_chang_1", "mc_chang_2", "mc_chang_3"]
		phat_mc(keys[clampi(chang_idx, 0, 2)], PRIO_HIGH, 3.0)
	elif mat_idx == 2 and _co_giong("mc_mua_mua_sau"):
		phat_mc("mc_mua_mua_sau", PRIO_HIGH, 5.0)
	else:
		phat_mc("mc_chao_mung" if _luot_dua_dem == 1 else "mc_vao_vach", PRIO_HIGH, 4.0)


func su_kien_dem_so(so: int, kem_trong := true) -> void:
	if kem_trong:
		phat_dem_nguoc(false)
	match so:
		3: phat_mc("mc_dem_3", PRIO_CRITICAL, 0.5)
		2: phat_mc("mc_dem_2", PRIO_CRITICAL, 0.5)
		1:
			phat_mc("mc_dem_1", PRIO_CRITICAL, 0.5)
			if is_instance_valid(_doi_sau):
				phat_tieng_bo("phi_mui", _doi_sau.call("vi_tri_bo"))


func su_kien_xuat_phat(hoan_hao := false, la_2p := false, kem_trong := true) -> void:
	if kem_trong:
		phat_dem_nguoc(true)
	phat_cong_chieng(-6.0)
	phat_reo_ho(0.95)
	phat_mc("mc_xuat_phat_dep" if hoan_hao else "mc_xuat_phat", PRIO_CRITICAL, 1.0)
	if is_instance_valid(_doi_sau):
		phat_tieng_bo("rong", _doi_sau.call("vi_tri_bo"))
	var la_mg := is_instance_valid(_mua_giai) and bool(_mua_giai.get("dang_o_mua_giai"))
	var ch_i := int(_mua_giai.get("chang_hien_tai")) if la_mg else 0
	dat_ngu_canh_nhac(_chon_nhac_vong_ho(la_2p, la_mg, ch_i), 0.7)


func su_kien_vong_tha(kem_trong := true) -> void:
	if kem_trong:
		phat_dem_nguoc(true)
	phat_cong_chieng(-4.5)
	phat_reo_ho(1.0)
	phat_mc("mc_vong_tha", PRIO_CRITICAL, 2.0)
	phat_khan_gia_3d(0)
	dat_ngu_canh_nhac(_chon_nhac_vong_tha(), 0.55)


func su_kien_ket_thuc(ban_thang: bool, do_cham: bool, la_2p := false, sau_thang := true) -> void:
	phat_cong_chieng(-3.5)
	if ban_thang or la_2p:
		phat_reo_ho(1.0)
		dat_ngu_canh_nhac("chien_thang", 0.65)
		phat_khan_gia_3d(5)
		if is_instance_valid(_doi_sau):
			phat_tieng_nai(1 if sau_thang else 0, "thang", _doi_sau.call("vi_tri_bua"))
	else:
		dat_ngu_canh_nhac("ho_song_hau" if _co_nhac("ho_song_hau") else "kham_pha", 1.6)
	if la_2p:
		phat_mc("mc_2p_p1_thang" if sau_thang else "mc_2p_p2_thang", PRIO_CRITICAL, 1.0)
	elif ban_thang:
		phat_mc("mc_thang_cham_bua" if do_cham else "mc_thang_ve_dich", PRIO_CRITICAL, 1.0)
	else:
		phat_mc("mc_thua_dong_vien", PRIO_CRITICAL, 1.0)


func su_kien_dich_chuyen_dia_danh(id_diem: String) -> void:
	match id_diem:
		"chua":
			dat_ngu_canh_nhac("sene_dolta" if _co_nhac("sene_dolta") else "kham_pha", 1.2)
			phat_nu_thuyet_minh("nu_diem_chua", PRIO_HIGH, 18.0)
			if _p_chuong_chua.stream != null and not _p_chuong_chua.playing:
				_p_chuong_chua.play()
		"xom_lang":
			dat_ngu_canh_nhac("don_ca_tai_tu" if _co_nhac("don_ca_tai_tu") else "kham_pha", 1.2)
			phat_nu_thuyet_minh("nu_diem_xom", PRIO_HIGH, 18.0)
		"chuong_bo":
			dat_ngu_canh_nhac("don_ca_tai_tu" if _co_nhac("don_ca_tai_tu") else "cutscene", 1.2)
			phat_nu_thuyet_minh("nu_diem_chuong", PRIO_HIGH, 18.0)
		"khan_dai":
			phat_nu_thuyet_minh("nu_diem_khan_dai", PRIO_HIGH, 18.0)
		"bo_nam":
			dat_ngu_canh_nhac("ho_song_hau" if _co_nhac("ho_song_hau") else "kham_pha", 1.2)
			phat_nu_thuyet_minh("nu_diem_bo_nam", PRIO_HIGH, 18.0)
		"thot_not":
			dat_ngu_canh_nhac("ho_song_hau" if _co_nhac("ho_song_hau") else "kham_pha", 1.2)
			phat_nu_thuyet_minh("nu_thot_not", PRIO_HIGH, 22.0)


# ==============================================================================
# 6. API CÔNG KHAI TƯƠNG THÍCH 100% VỚI SAN_DUA, CUTSCENE & CHẾ ĐỘ MỞ RỘNG
# ==============================================================================

func dat_bat_am(bat: bool) -> void:
	bat_am = bat
	AudioServer.set_bus_mute(0, not bat)
	if not bat:
		for d in _nhac_decks:
			d.stop()
		for p in [_p_pa_L, _p_pa_R, _p_cutscene_3d, _p_ong_hai_3d, _p_chuong_chua, _p_crowd_bac, _p_crowd_nam]:
			if p: p.stop()
		for p2 in [_p_mc_fill, _p_narrator, _p_cutscene_2d, _p_drum, _p_gong, _p_reo, _p_roi_2d, _p_gio, _p_chim, _p_ve]:
			if p2: p2.stop()
		for pkg in _p_kg_3d:
			if pkg: pkg.stop()
		for i in 2:
			_p_nuoc_bua[i].stop()
			_p_bun_bua[i].stop()
			_p_tho_bo[i].stop()
			_p_nai_3d[i].stop()
	else:
		var id_play := nhac_hien_tai_id if nhac_hien_tai_id != "" else "sanh"
		var st_res := _lay_nhac(id_play)
		if st_res != null:
			var deck := _nhac_decks[_nhac_active]
			deck.stream = st_res
			deck.play()
			_nhac_xfade = 0.0
		if _the_gioi_san_sang:
			_bat_lop_moi_truong()


func phat_dem_nguoc(cuoi := false) -> void:
	if not bat_am or _p_drum == null:
		return
	var st := (_sfx_trong_hay if _sfx_trong_hay != null else _fb_trong_hay) if cuoi else (_sfx_trong_nhip if _sfx_trong_nhip != null else _fb_trong_nhip)
	_p_drum.stream = st
	_p_drum.pitch_scale = (1.06 if cuoi else 0.96) * (0.78 if _quay_cham else 1.0)
	_p_drum.volume_db = -2.5 if cuoi else -4.5
	_p_drum.play()


func phat_trong(cao := false) -> void:
	phat_dem_nguoc(cao)


## Tương thích cả 1 tham số `phat_thuc_roi(chuan)`, 2 tham số `phat_thuc_roi(chuan, combo)` lẫn `phat_thuc_roi(chuan, pos_w, doi_idx)`!
func phat_thuc_roi(chuan := false, arg2: Variant = 1, doi_idx_opt := -1) -> void:
	if not bat_am:
		return
	var combo := int(arg2) if (arg2 is int or arg2 is float) else 1
	var pos_w := (arg2 as Vector3) if (arg2 is Vector3) else Vector3.ZERO
	var doi_idx := doi_idx_opt
	var combo_mul := 1.0 + clampf(float(maxi(combo, 1) - 1) * 0.042, 0.0, 0.28)
	var st: AudioStream = _sfx_roi_chuan if (chuan and _sfx_roi_chuan != null) else (
		_sfx_roi[_rng.randi() % _sfx_roi.size()] if _sfx_roi.size() > 0 else _fb_roi
	)
	if pos_w == Vector3.ZERO and is_instance_valid(_san):
		if bool(_san.get("dang_di_bo")) and is_instance_valid(_nguoi_choi):
			pos_w = _nguoi_choi.global_position + Vector3(0.0, 1.35, 0.0)
		elif _san.has_method("doi_cua_nguoi_choi"):
			var db: Node3D = _san.call("doi_cua_nguoi_choi")
			if is_instance_valid(db):
				pos_w = db.call("vi_tri_bua") if db.has_method("vi_tri_bua") else db.global_position
				doi_idx = 1 if db == _doi_sau else 0

	if pos_w != Vector3.ZERO:
		_phat_sfx_3d(st, pos_w, -1.5 if chuan else -4.0, _rng.randf_range(0.95, 1.06) * combo_mul)
	elif _p_roi_2d != null:
		_p_roi_2d.stream = st
		_p_roi_2d.pitch_scale = (1.06 if chuan else _rng.randf_range(0.94, 1.05)) * combo_mul * (0.75 if _quay_cham else 1.0)
		_p_roi_2d.volume_db = -3.5 if chuan else -6.5
		_p_roi_2d.play()

	# Nài bò hô thúc 3D đúng nhịp quất xà-lul + MC tán dương Combo ×3 / ×5 / Thúc Chuẩn!
	if doi_idx >= 0 and _rng.randf() < (0.88 if chuan else 0.44):
		var loai_nai := "combo" if (chuan and combo >= 2) else ("gan_cham" if _prev_gap_m < 5.2 else "thuc")
		phat_tieng_nai(doi_idx, loai_nai, pos_w)
	if chuan and is_instance_valid(_san) and int(_san.get("trang_thai_dua")) == 2:
		if combo >= 5:
			phat_mc("mc_combo_5", PRIO_HIGH, 10.0)
			phat_reo_ho(0.95)
			_mc_boost_cd = 10.0
		elif combo == 3:
			phat_mc("mc_combo_3", PRIO_NORMAL, 10.0)
			_mc_boost_cd = 10.0
		elif _mc_boost_cd <= 0.0:
			_mc_boost_cd = 11.0
			phat_mc("mc_thuc_chuan", PRIO_NORMAL, 9.0)


func phat_thuc_bo(chuan_nhip := false) -> void:
	phat_thuc_roi(chuan_nhip, 1)


func phat_lech_nhip() -> void:
	if not bat_am:
		return
	if _p_roi_2d != null:
		_p_roi_2d.stream = _fb_lech
		_p_roi_2d.pitch_scale = _rng.randf_range(0.88, 0.98)
		_p_roi_2d.volume_db = -8.0
		_p_roi_2d.play()
	if _mc_lech_cd <= 0.0 and is_instance_valid(_san) and int(_san.get("trang_thai_dua")) == 2:
		_mc_lech_cd = 20.0
		phat_mc("mc_lech_nhip", PRIO_LOW, 18.0)


func phat_canh_bao_truot() -> void:
	if not bat_am or _slip_sfx_cd > 0.0:
		return
	_slip_sfx_cd = 1.6
	if is_instance_valid(_san) and _san.has_method("doi_cua_nguoi_choi"):
		var db: Node3D = _san.call("doi_cua_nguoi_choi")
		if is_instance_valid(db):
			var idx := 1 if db == _doi_sau else 0
			phat_tieng_nai(idx, "ghim", db.call("vi_tri_bua"))
	if _mc_slip_cd <= 0.0:
		_mc_slip_cd = 14.0
		phat_mc("mc_truot_cua", PRIO_NORMAL, 12.0)


func phat_ho_reo(cuong_do := 0.95) -> void:
	phat_reo_ho(cuong_do)


func phat_pham_quy() -> void:
	if not bat_am:
		return
	phat_cong_chieng(-4.0)
	phat_dem_nguoc(false)
	phat_mc("mc_pham_quy", PRIO_HIGH, 10.0)


func phat_chien_thang() -> void:
	if not bat_am:
		return
	phat_cong_chieng(-3.0)
	phat_reo_ho(1.0)
	if _co_nhac("chien_thang"):
		dat_ngu_canh_nhac("chien_thang", 0.55)
	elif _p_drum != null:
		_p_drum.stream = _fb_thang
		_p_drum.volume_db = -4.0
		_p_drum.play()


func cap_nhat_bun_chay(dt: float, toc_do: float, loi_bun: bool, dang_di_bo: bool) -> void:
	if _the_gioi_san_sang:
		return
	if not bat_am or toc_do < 1.1 or not loi_bun:
		_bun_timer = 0.0
		return
	_bun_timer -= dt
	if _bun_timer <= 0.0:
		_p_roi_2d.stream = _fb_bun
		_p_roi_2d.pitch_scale = _rng.randf_range(0.86, 1.18)
		_p_roi_2d.volume_db = lerpf(-18.0, -9.5, clampf(toc_do / 10.0, 0.0, 1.0))
		_p_roi_2d.play()
		_bun_timer = clampf(0.46 - toc_do * 0.028, 0.16, 0.44)


func thong_tin_trang_thai() -> Dictionary:
	return {
		"bat_am": bat_am,
		"bat_giong_noi": bat_giong_noi,
		"bat_phu_de": bat_phu_de,
		"vol_nhac": vol_nhac,
		"vol_giong": vol_giong,
		"vol_sfx": vol_sfx,
		"nhac_id": nhac_hien_tai_id,
		"nhac_ten": ten_nhac_hien_tai,
		"khoa_nhac_thu_cong": khoa_nhac_thu_cong,
		"so_bai_nhac": _nhac_paths.size(),
		"so_clip_giong": _giong_paths.size(),
		"so_phu_de": _phu_de_map.size(),
		"so_bus": AudioServer.get_bus_count(),
		"so_pool_3d": _pool_mong.size() + _pool_sfx3d.size(),
		"the_gioi_san_sang": _the_gioi_san_sang,
		"music_duck_db": _nhac_duck_db,
	}


# ==============================================================================
# 7. DỰ PHÒNG SÓNG THỦ TỤC NHỎ (0 PHỤ THUỘC KHI THIẾU FILE NGOÀI)
# ==============================================================================

func _tao_du_phong_thu_tuc() -> void:
	_fb_trong_nhip = _tao_trong_fb(0.32, 118.0, 58.0, 0.85)
	_fb_trong_hay = _tao_trong_fb(0.55, 165.0, 68.0, 1.0)
	_fb_roi = _tao_roi_fb()
	_fb_bun = _tao_bun_fb(0.20, 0.65)
	_fb_lech = _tao_trong_fb(0.14, 175.0, 95.0, 0.55)
	_fb_thang = _tao_trong_fb(0.65, 220.0, 90.0, 0.9)


func _dong_goi_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var buf := PackedByteArray()
	buf.resize(samples.size() * 2)
	for i in samples.size():
		var s := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		buf[i * 2] = s & 0xFF
		buf[i * 2 + 1] = (s >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = false
	w.data = buf
	return w


func _tao_trong_fb(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SR)
	var arr := PackedFloat32Array()
	arr.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / SR
		var u := t / dur
		ph += TAU * lerpf(f0, f1, pow(u, 0.45)) / SR
		arr[i] = clampf(sin(ph) * exp(-u * 6.5) * amp, -1.0, 1.0)
	return _dong_goi_wav(arr)


func _tao_roi_fb() -> AudioStreamWAV:
	var n := int(0.20 * SR)
	var arr := PackedFloat32Array()
	arr.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 404
	for i in n:
		var t := float(i) / SR
		arr[i] = clampf(r.randf_range(-1.0, 1.0) * exp(-pow((t - 0.12) / 0.009, 2.0)), -1.0, 1.0)
	return _dong_goi_wav(arr)


func _tao_bun_fb(dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * SR)
	var arr := PackedFloat32Array()
	arr.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 505
	var lp := 0.0
	for i in n:
		var t := float(i) / SR
		lp = lerpf(lp, r.randf_range(-1.0, 1.0), 0.25)
		arr[i] = clampf(lp * exp(-t * 14.0) * amp, -1.0, 1.0)
	return _dong_goi_wav(arr)
