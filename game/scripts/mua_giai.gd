extends Node
## Chế độ Mùa Giải "Lễ Hội Đua Bò Sene Dolta - 8 Núi, Tỉnh Mèo" Chuyên Sâu:
## - 4 Vòng Đấu Giải Nhánh 8 Đội: Vòng 1/8 Đồi Mèo Vàng -> Tứ Kết Chùa Soài Chek -> Bán Kết Cánh Đồng Tà Pạ -> Chung Kết Bát Sơn!
## - Mỗi đối thủ có mặt sân, buổi, cá tính AI riêng & mục tiêu phụ thưởng thêm điểm huấn luyện.
## - 3 Giống Bò Đặc Hữu (Trắng Khmer / Vàng Bảy Núi / Nâu Ô Lâm) + Chăm Bò & Phong Độ Chuồng Bò trước trận.
## - Tự động lưu/tải tương thích ngược vào user://mua_giai_bay_nui.json.

const CheDoMoRong := preload("res://scripts/che_do_mo_rong.gd")

const SAVE_PATH := "user://mua_giai_bay_nui.json"
const MAX_CAP := 5

const CHANG_DAU := [
	{
		"ten": "Vòng 1/8 · Đồi Mèo Vàng",
		"doi_thu": "Đôi Bò Nâu Linh Sơn",
		"do_kho": 0,
		"buoi": 0,
		"mat_san": 0,
		"ai_tinh_cach": 0,
		"ai_toc_do": 0.96,
		"vai_doi_sau": true,
		"thuong_thang": 340,
		"thuong_thua": 130,
		"muc_tieu_id": "combo3",
		"muc_tieu_ten": "Đạt Combo Nhịp Vàng ≥ ×3 (+120đ)",
		"muc_tieu_diem": 120,
		"mau_bo_dt": [Color(0.58, 0.36, 0.20), Color(0.50, 0.30, 0.16)],
		"mau_ao_dt": Color(0.16, 0.56, 0.24),
	},
	{
		"ten": "Tứ Kết · Chùa Soài Chek",
		"doi_thu": "Đôi Bò Xám Mây Bạc",
		"do_kho": 1,
		"buoi": 1,
		"mat_san": 1,
		"ai_tinh_cach": 1,
		"ai_toc_do": 1.00,
		"vai_doi_sau": true,
		"thuong_thang": 480,
		"thuong_thua": 170,
		"muc_tieu_id": "khong_truot",
		"muc_tieu_ten": "Không trượt bừa suốt 2 vòng (+160đ)",
		"muc_tieu_diem": 160,
		"mau_bo_dt": [Color(0.56, 0.55, 0.52), Color(0.48, 0.47, 0.44)],
		"mau_ao_dt": Color(0.84, 0.52, 0.10),
	},
	{
		"ten": "Bán Kết · Cánh Đồng Tà Pạ",
		"doi_thu": "Song Ngưu Đen Núi Tô",
		"do_kho": 1,
		"buoi": 0,
		"mat_san": 2,
		"ai_tinh_cach": 2,
		"ai_toc_do": 1.04,
		"vai_doi_sau": false,
		"thuong_thang": 680,
		"thuong_thua": 210,
		"muc_tieu_id": "giu_dau",
		"muc_tieu_ten": "Giữ ngôi Đôi Dẫn không bị chạm bừa (+200đ)",
		"muc_tieu_diem": 200,
		"mau_bo_dt": [Color(0.24, 0.22, 0.21), Color(0.19, 0.18, 0.17)],
		"mau_ao_dt": Color(0.58, 0.16, 0.68),
	},
	{
		"ten": "Chung Kết · Cúp Vàng 8 Núi",
		"doi_thu": "Đôi Bò Vàng Thần Tiên Bát Sơn",
		"do_kho": 2,
		"buoi": 2,
		"mat_san": 0,
		"ai_tinh_cach": 3,
		"ai_toc_do": 1.08,
		"vai_doi_sau": true,
		"thuong_thang": 1150,
		"thuong_thua": 280,
		"muc_tieu_id": "cham_bua",
		"muc_tieu_ten": "Thắng Knockout Chạm Bừa Vòng Thả (+280đ)",
		"muc_tieu_diem": 280,
		"mau_bo_dt": [Color(0.82, 0.58, 0.24), Color(0.74, 0.49, 0.20)],
		"mau_ao_dt": Color(0.80, 0.10, 0.08),
	},
]

const BO_MAU_LONG := [
	["Trắng Mây Tiên", [Color(0.86, 0.83, 0.77), Color(0.80, 0.75, 0.67)]],
	["Vàng Kim Miêu", [Color(0.78, 0.56, 0.28), Color(0.70, 0.48, 0.24)]],
	["Nâu Đỏ Bát Sơn", [Color(0.56, 0.28, 0.16), Color(0.48, 0.23, 0.13)]],
	["Đen Huyền Vũ", [Color(0.22, 0.21, 0.20), Color(0.17, 0.16, 0.16)]],
]

const BO_MAU_AO := [
	["Xanh Lam", Color(0.10, 0.30, 0.68)],
	["Đỏ Son", Color(0.78, 0.11, 0.08)],
	["Vàng Nghệ", Color(0.86, 0.62, 0.12)],
	["Xanh Lục", Color(0.14, 0.52, 0.26)],
]

## 3 Hành động chăm bò tại Chuồng Bò trước mỗi trận (liên kết trực tiếp với 3 pha Chuồng Bò 3D!)
const CHAM_BO_ACTIONS := [
	{
		"id": "tam_bun",
		"ten": "Tắm Bùn & Xoa Bóp",
		"gia": 80,
		"pha_chuong": 0,
		"mo_ta": "Giảm -35% mệt mỏi · +14% phong độ trận kế",
	},
	{
		"id": "co_non",
		"ten": "Cỏ Non & Cám Nếp",
		"gia": 95,
		"pha_chuong": 1,
		"mo_ta": "+12% Sức bền & hồi lực riêng cho trận kế",
	},
	{
		"id": "tap_nhip",
		"ten": "Tập Nhịp Xà-lul",
		"gia": 95,
		"pha_chuong": 2,
		"mo_ta": "+22% Cửa sổ Nhịp Vàng & +8% Giữ cua trận kế",
	},
]

var dang_o_mua_giai := false
var chang_hien_tai := 0          ## 0..3
var so_cup_vo_dich := 0
var diem_thuong := 280           ## Điểm khởi đầu để thử nâng cấp / chăm bò ngay!
var cap_toc_do := 1              ## 1..5
var cap_suc_ben := 1             ## 1..5
var cap_can_bang := 1            ## 1..5
var mau_long_idx := 0            ## 0..3
var mau_ao_idx := 0              ## 0..3
var giong_bo_idx := 0            ## 0 = Trắng Khmer, 1 = Vàng Bảy Núi, 2 = Nâu Ô Lâm
var phong_do := 100              ## 70..115% phong độ thi đấu (ảnh hưởng tốc độ & độ mượt)
var met_moi := 0                 ## 0..100% độ mệt sau các chặng căng thẳng
var buff_tran_ke := ""           ## "", "tam_bun", "co_non", "tap_nhip"


func _ready() -> void:
	tai_tien_do()


func gia_nang_cap(cap_hien_tai: int) -> int:
	if cap_hien_tai >= MAX_CAP:
		return 0
	var bang: PackedInt32Array = PackedInt32Array([0, 200, 320, 460, 640])
	return bang[clampi(cap_hien_tai, 1, 4)]


func giong_bo_hien_tai() -> Dictionary:
	return CheDoMoRong.GIONG_BO[clampi(giong_bo_idx, 0, CheDoMoRong.GIONG_BO.size() - 1)]


func he_so_phong_do() -> float:
	# 100% phong độ = 1.00x; 115% = 1.045x; mệt mỏi > 50% giảm nhẹ tốc độ tối đa -4%
	var f_pd := 1.0 + (float(phong_do) - 100.0) * 0.003
	var f_met := 1.0 - maxf(float(met_moi) - 45.0, 0.0) * 0.0008
	return clampf(f_pd * f_met, 0.92, 1.06)


func he_so_toc_do(bo_qua_met := false) -> float:
	var gb := giong_bo_hien_tai()
	var pd_k := 1.0 if bo_qua_met else he_so_phong_do()
	return (1.0 + float(cap_toc_do - 1) * 0.036) * float(gb["toc_do"]) * pd_k


func he_so_suc_ben() -> float:
	var gb := giong_bo_hien_tai()
	var b_co := 1.12 if buff_tran_ke == "co_non" else 1.0
	return (1.0 + float(cap_suc_ben - 1) * 0.085) * float(gb["suc_ben"]) * b_co


func he_so_can_bang() -> float:
	var gb := giong_bo_hien_tai()
	var b_cb := 1.08 if buff_tran_ke == "tap_nhip" else 1.0
	return (1.0 + float(cap_can_bang - 1) * 0.11) * float(gb["can_bang"]) * b_cb


func he_so_bun_giong() -> float:
	return float(giong_bo_hien_tai()["k_bun"])


func he_so_nuoc_giong() -> float:
	return float(giong_bo_hien_tai()["k_nuoc"])


func he_so_nhip_giong() -> float:
	var b_nh := 1.22 if buff_tran_ke == "tap_nhip" else 1.0
	return float(giong_bo_hien_tai()["k_nhip"]) * b_nh


func thong_tin_chang() -> Dictionary:
	return CHANG_DAU[clampi(chang_hien_tai, 0, CHANG_DAU.size() - 1)]


func ap_dung_len_doi_bo(doi_ban: Node3D, nguoi_choi_nv: Node3D = null, extra_perks: Dictionary = {}, bo_qua_met := false) -> void:
	if is_instance_valid(doi_ban):
		var pk_td := float(extra_perks.get("toc_do", 1.0))
		var pk_sb := float(extra_perks.get("suc_ben", 1.0))
		var pk_cb := float(extra_perks.get("can_bang", 1.0))
		var pk_bun := float(extra_perks.get("k_bun", 1.0))
		var pk_nuoc := float(extra_perks.get("k_nuoc", 1.0))
		var pk_nhip := float(extra_perks.get("k_nhip", 1.0))
		var pk_pwr := float(extra_perks.get("nhip_pwr", 1.0))
		doi_ban.set("he_so_toc_do", he_so_toc_do(bo_qua_met) * pk_td)
		doi_ban.set("he_so_suc_ben", he_so_suc_ben() * pk_sb)
		doi_ban.set("he_so_can_bang", he_so_can_bang() * pk_cb)
		doi_ban.set("he_so_bun_bo", he_so_bun_giong() * pk_bun)
		doi_ban.set("he_so_nuoc_bo", he_so_nuoc_giong() * pk_nuoc)
		doi_ban.set("he_so_cua_so_nhip", he_so_nhip_giong() * pk_nhip)
		doi_ban.set("he_so_luc_nhip", pk_pwr)
		var m_long: Array = BO_MAU_LONG[clampi(mau_long_idx, 0, BO_MAU_LONG.size() - 1)][1]
		var m_ao: Color = BO_MAU_AO[clampi(mau_ao_idx, 0, BO_MAU_AO.size() - 1)][1]
		if doi_ban.has_method("cap_nhat_ngoai_hinh"):
			doi_ban.call("cap_nhat_ngoai_hinh", m_long, m_ao)
	if is_instance_valid(nguoi_choi_nv):
		var m_ao2: Color = BO_MAU_AO[clampi(mau_ao_idx, 0, BO_MAU_AO.size() - 1)][1]
		nguoi_choi_nv.set("mau_ao", m_ao2)
		var mi_nv: MeshInstance3D = nguoi_choi_nv.get("mesh_mi")
		if is_instance_valid(mi_nv):
			mi_nv.set_instance_shader_parameter("mau_long", m_ao2)


func chon_giong_bo(idx: int) -> void:
	giong_bo_idx = posmod(idx, CheDoMoRong.GIONG_BO.size())
	# Đồng bộ mặc định màu lông đặc trưng của giống bò (người chơi vẫn đổi màu lông riêng được sau đó)
	mau_long_idx = clampi(giong_bo_idx, 0, BO_MAU_LONG.size() - 1)
	luu_tien_do()


func cham_bo_truoc_tran(action_id: String) -> Dictionary:
	var act: Dictionary = {}
	for a in CHAM_BO_ACTIONS:
		if str(a["id"]) == action_id:
			act = a
			break
	if act.is_empty():
		return {"ok": false, "msg": "Hành động chăm bò không hợp lệ"}
	var gia := int(act["gia"])
	if diem_thuong < gia:
		return {"ok": false, "msg": "Cần %d điểm (hiện có %d điểm)!" % [gia, diem_thuong]}
	diem_thuong -= gia
	buff_tran_ke = action_id
	match action_id:
		"tam_bun":
			met_moi = maxi(met_moi - 35, 0)
			phong_do = mini(phong_do + 14, 115)
		"co_non":
			met_moi = maxi(met_moi - 15, 0)
			phong_do = mini(phong_do + 6, 115)
		"tap_nhip":
			phong_do = mini(phong_do + 8, 115)
	luu_tien_do()
	return {
		"ok": true,
		"pha_chuong": int(act["pha_chuong"]),
		"msg": "Đã %s (-%dđ) · Phong độ %d%% · Mệt %d%%" % [str(act["ten"]), gia, phong_do, met_moi],
	}


func cong_diem_thuong(so_diem: int) -> void:
	if so_diem <= 0:
		return
	diem_thuong += so_diem
	luu_tien_do()


func nang_cap(loai: String) -> Dictionary:
	var cap := 1
	match loai:
		"toc_do": cap = cap_toc_do
		"suc_ben": cap = cap_suc_ben
		"can_bang": cap = cap_can_bang
		_: return {"ok": false, "msg": "Hạng mục không hợp lệ"}
	if cap >= MAX_CAP:
		return {"ok": false, "msg": "Đã đạt cấp tối đa (Lv %d)!" % MAX_CAP}
	var gia := gia_nang_cap(cap)
	if diem_thuong < gia:
		return {"ok": false, "msg": "Cần %d điểm (hiện có %d điểm)!" % [gia, diem_thuong]}
	diem_thuong -= gia
	var ten_hm := ""
	match loai:
		"toc_do":
			cap_toc_do += 1
			ten_hm = "Cơ Bắp & Tốc Độ Lv %d" % cap_toc_do
		"suc_ben":
			cap_suc_ben += 1
			ten_hm = "Thể Lực & Sức Bền Lv %d" % cap_suc_ben
		"can_bang":
			cap_can_bang += 1
			ten_hm = "Luyện Bừa & Giữ Cua Lv %d" % cap_can_bang
	luu_tien_do()
	return {"ok": true, "msg": "Nâng cấp thành công: %s (-%d điểm)" % [ten_hm, gia]}


func chon_ngoai_hinh(long_idx: int, ao_idx: int) -> void:
	mau_long_idx = posmod(long_idx, BO_MAU_LONG.size())
	mau_ao_idx = posmod(ao_idx, BO_MAU_AO.size())
	luu_tien_do()


func xu_ly_ket_qua_chang(ban_thang: bool, stats: Dictionary = {}) -> Dictionary:
	var ch := thong_tin_chang()
	var thuong := int(ch["thuong_thang"]) if ban_thang else int(ch["thuong_thua"])
	var bonus_mt := 0
	var mt_id := str(ch.get("muc_tieu_id", ""))
	var mt_dat := false
	if ban_thang and mt_id != "":
		match mt_id:
			"combo3":
				mt_dat = int(stats.get("combo_max", 0)) >= 3
			"khong_truot":
				mt_dat = int(stats.get("so_lan_truot", 0)) == 0
			"giu_dau":
				mt_dat = not bool(stats.get("do_cham", false))
			"cham_bua":
				mt_dat = bool(stats.get("do_cham", false))
		if mt_dat:
			bonus_mt = int(ch.get("muc_tieu_diem", 0))
	diem_thuong += thuong + bonus_mt
	# Cập nhật độ mệt & phong độ sau trận đấu (xài hết buff trận vừa rồi)
	buff_tran_ke = ""
	met_moi = clampi(met_moi + (18 if ban_thang else 26), 0, 100)
	phong_do = clampi(phong_do + (5 if ban_thang else -8), 70, 115)
	var vo_dich := false
	var msg := ""
	var mt_txt := (" · Đạt mục tiêu phụ +%dđ!" % bonus_mt) if mt_dat else ""
	if ban_thang:
		if chang_hien_tai >= CHANG_DAU.size() - 1:
			so_cup_vo_dich += 1
			vo_dich = true
			chang_hien_tai = 0
			met_moi = 0
			phong_do = 108
			msg = "VÔ ĐỊCH CÚP VÀNG 8 NÚI! (+%dđ%s · Tổng %d Cúp)" % [thuong, mt_txt, so_cup_vo_dich]
		else:
			chang_hien_tai += 1
			msg = "THẮNG %s! (+%dđ%s · Mở vòng %d/4)" % [str(ch["ten"]), thuong, mt_txt, chang_hien_tai + 1]
	else:
		msg = "Chưa vượt qua %s (+%dđ rèn luyện · Chăm bò & tái đấu!)" % [str(ch["ten"]), thuong]
	dang_o_mua_giai = false
	luu_tien_do()
	return {"thuong": thuong + bonus_mt, "bonus_mt": bonus_mt, "mt_dat": mt_dat, "vo_dich": vo_dich, "msg": msg}


func dat_lai_mua_giai() -> void:
	chang_hien_tai = 0
	diem_thuong = 280
	cap_toc_do = 1
	cap_suc_ben = 1
	cap_can_bang = 1
	phong_do = 100
	met_moi = 0
	buff_tran_ke = ""
	dang_o_mua_giai = false
	luu_tien_do()


func luu_tien_do() -> void:
	var data := {
		"chang": chang_hien_tai,
		"cup": so_cup_vo_dich,
		"diem": diem_thuong,
		"toc_do": cap_toc_do,
		"suc_ben": cap_suc_ben,
		"can_bang": cap_can_bang,
		"mau_long": mau_long_idx,
		"mau_ao": mau_ao_idx,
		"giong_bo": giong_bo_idx,
		"phong_do": phong_do,
		"met_moi": met_moi,
		"buff": buff_tran_ke,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func tai_tien_do() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed
	chang_hien_tai = clampi(int(d.get("chang", 0)), 0, CHANG_DAU.size() - 1)
	so_cup_vo_dich = maxi(int(d.get("cup", 0)), 0)
	diem_thuong = maxi(int(d.get("diem", 280)), 0)
	cap_toc_do = clampi(int(d.get("toc_do", 1)), 1, MAX_CAP)
	cap_suc_ben = clampi(int(d.get("suc_ben", 1)), 1, MAX_CAP)
	cap_can_bang = clampi(int(d.get("can_bang", 1)), 1, MAX_CAP)
	mau_long_idx = clampi(int(d.get("mau_long", 0)), 0, BO_MAU_LONG.size() - 1)
	mau_ao_idx = clampi(int(d.get("mau_ao", 0)), 0, BO_MAU_AO.size() - 1)
	giong_bo_idx = clampi(int(d.get("giong_bo", 0)), 0, CheDoMoRong.GIONG_BO.size() - 1)
	phong_do = clampi(int(d.get("phong_do", 100)), 70, 115)
	met_moi = clampi(int(d.get("met_moi", 0)), 0, 100)
	buff_tran_ke = str(d.get("buff", ""))
