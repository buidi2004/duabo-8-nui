extends Node
## Hệ thống Chế Độ Chơi Mở Rộng cho Đua Bò 8 Núi · Tỉnh Mèo (0 ms GPU phát sinh):
## 1. Mặt Sân Động (Chuẩn Sene Dolta / Bùn Đặc Nặng Bừa / Mưa Rào Nước Sâu)
## 2. 3 Giống Bò Đặc Hữu có chỉ số vật lý & phong cách lái khác biệt thực sự
## 3. 4 Cá Tính AI đối thủ
## 4. Bấm Giờ Kỷ Lục & Bóng Ma Ghost (Time Trial 10Hz + Sector 1/2 + Delta + 4 hạng Huy Chương)
## 5. Lôi Đài Bất Bại (Endless Gauntlet: Chuỗi thắng sinh tồn + xoay tua sân/vai + 8 Phúc Lợi chọn 1 trong 3)
## 6. 4 Thử Thách Kỹ Năng Nài Bò (Xuất phát / Nhịp Xà-lul / Ôm cua bùn / Chạm bừa 18s)

const SAVE_TT := "user://ky_luc_time_trial.json"
const SAVE_LD := "user://loi_dai_bay_nui.json"
const SAVE_TH := "user://thu_thach_bay_nui.json"

## 3 Điều kiện mặt sân thay đổi trực tiếp động lực học Bekker & hydroplaning (0 pass GPU thêm!)
const MAT_SAN := [
	{
		"id": 0,
		"ten": "Chuẩn Sene Dolta",
		"ngan": "Chuẩn",
		"mo_ta": "Bùn sình cân bằng · Nước ngập vừa · Độ bám & lướt chuẩn lễ hội",
		"k_bun": 1.00,
		"k_nuoc": 1.00,
		"k_truot": 1.00,
		"buoi_goi_y": 2,
	},
	{
		"id": 1,
		"ten": "Nắng Gắt · Bùn Đặc",
		"ngan": "Bùn Đặc",
		"mo_ta": "Đất sét quánh nặng răng bừa (+42% cản bùn), ôm cua đầm hơn · Hợp Bò Vàng",
		"k_bun": 1.42,
		"k_nuoc": 0.90,
		"k_truot": 0.86,
		"buoi_goi_y": 1,
	},
	{
		"id": 2,
		"ten": "Mưa Rào · Nước Sâu",
		"ngan": "Mưa Sâu",
		"mo_ta": "Nước ngập lướt thẳng nhanh nhưng cua rất trơn (+52% trượt bừa) · Cần ghìm [S]",
		"k_bun": 0.80,
		"k_nuoc": 1.24,
		"k_truot": 1.52,
		"buoi_goi_y": 0,
	},
]

## 3 Giống Bò Đặc Hữu Bảy Núi (ảnh hưởng trực tiếp lực kéo, bùn, nước, thăng bằng & cửa sổ nhịp vàng)
const GIONG_BO := [
	{
		"id": 0,
		"ten": "Bò Trắng Khmer",
		"biet_danh": "Lướt Sóng",
		"mo_ta": "+5% Tốc tối đa · -18% Cản nước · +12% Cửa sổ nhịp vàng (nhưng kỵ bùn đặc)",
		"toc_do": 1.05,
		"suc_ben": 0.96,
		"can_bang": 0.96,
		"k_bun": 1.08,
		"k_nuoc": 0.82,
		"k_nhip": 1.12,
		"mau_bo": [Color(0.86, 0.83, 0.77), Color(0.80, 0.75, 0.67)],
	},
	{
		"id": 1,
		"ten": "Bò Vàng Bảy Núi",
		"biet_danh": "Trâu Bùn",
		"mo_ta": "-18% Cản bùn đặc · +14% Giữ thăng bằng vào cua · Đầm chắc trên rãnh sâu",
		"toc_do": 1.00,
		"suc_ben": 1.02,
		"can_bang": 1.14,
		"k_bun": 0.82,
		"k_nuoc": 1.04,
		"k_nhip": 1.00,
		"mau_bo": [Color(0.78, 0.56, 0.28), Color(0.70, 0.48, 0.24)],
	},
	{
		"id": 2,
		"ten": "Bò Nâu Ô Lâm",
		"biet_danh": "Bền Bỉ",
		"mo_ta": "+16% Sức bền & hồi thể lực nhanh ở Vòng Hô · Bung nước rút cực dài Vòng Thả",
		"toc_do": 1.02,
		"suc_ben": 1.16,
		"can_bang": 1.04,
		"k_bun": 0.94,
		"k_nuoc": 0.96,
		"k_nhip": 1.06,
		"mau_bo": [Color(0.56, 0.28, 0.16), Color(0.48, 0.23, 0.13)],
	},
]

const AI_TINH_CACH := [
	{"id": 0, "ten": "Cân Bằng", "mo_ta": "Chạy đều nhịp, né rãnh cơ bản"},
	{"id": 1, "ten": "Ôm Cua Sát", "mo_ta": "Cắt làn trong cực rát, chọn mặt bùn tốt nhất"},
	{"id": 2, "ten": "Bứt Phá", "mo_ta": "Giữ sức Vòng Hô, tung toàn lực thúc dồn ở Vòng Thả"},
	{"id": 3, "ten": "Huyền Thoại", "mo_ta": "Đọc bùn tối ưu, phòng thủ tạt làn & nước rút áp đảo"},
]

## Ngưỡng Huy Chương Time Trial (giây cho 2 vòng = 563.4m; 1=Đồng, 2=Bạc, 3=Vàng, 4=Huyền Thoại)
const TT_MEDAL_SEC := [
	[68.0, 62.5, 58.0, 53.5], # Chuẩn Sene Dolta
	[71.5, 65.5, 60.5, 55.5], # Bùn Đặc (nặng bừa hơn ~3s)
	[70.5, 64.5, 59.8, 55.0], # Mưa Sâu (trơn cua & cản nước sâu)
]
const TEN_HUY_CHUONG := ["Chưa có", "Đồng", "Bạc", "Vàng", "Huyền Thoại"]

## 8 Phúc Lợi Chiến Thuật cho Lôi Đài Bất Bại (cộng dồn qua chuỗi thắng!)
const LOI_DAI_PERKS := [
	{"id": "dinh_xa_lul", "ten": "Đinh Xà-lul Thép", "mo_ta": "+12% xung lực thúc chuẩn & +4% tốc kéo", "toc_do": 0.04, "nhip_pwr": 0.12},
	{"id": "co_non_bay_nui", "ten": "Cỏ Non Sene Dolta", "mo_ta": "+16% sức bền & tốc độ hồi thể lực", "suc_ben": 0.16},
	{"id": "bua_go_cam_lai", "ten": "Bừa Gỗ Cẩm Lai", "mo_ta": "+18% độ bám & chống trượt bừa khi vào cua", "can_bang": 0.18},
	{"id": "rang_bua_sac", "ten": "Răng Bừa Sắc Bén", "mo_ta": "-16% lực cản bùn đặc & rãnh sâu", "k_bun": -0.16},
	{"id": "van_luot_nuoc", "ten": "Ván Lướt Phù Sa", "mo_ta": "-16% cản nước ngập, tăng đà đoạn thẳng", "k_nuoc": -0.16},
	{"id": "linh_giac_nhip", "ten": "Linh Giác Nhịp Vàng", "mo_ta": "+24% độ rộng cửa sổ Nhịp Vàng Xà-lul", "k_nhip": 0.24},
	{"id": "day_cuong_may", "ten": "Dây Cương Song Mây", "mo_ta": "+10% thăng bằng +8% sức bền +3% tốc", "toc_do": 0.03, "suc_ben": 0.08, "can_bang": 0.10},
	{"id": "mau_lua_bat_son", "ten": "Máu Lửa Bát Sơn", "mo_ta": "+7% tốc kéo nhưng giảm nhẹ -5% cân bằng", "toc_do": 0.07, "can_bang": -0.05},
]

const LOI_DAI_TEN_DOI_THU := [
	["Đôi Bò Xóm Tràm", [Color(0.58, 0.36, 0.20), Color(0.50, 0.30, 0.16)], Color(0.18, 0.56, 0.28)],
	["Song Ngưu Ô Lâm", [Color(0.42, 0.26, 0.16), Color(0.36, 0.22, 0.14)], Color(0.84, 0.48, 0.10)],
	["Bạch Ngưu Soài Chek", [Color(0.86, 0.84, 0.80), Color(0.79, 0.76, 0.72)], Color(0.16, 0.44, 0.76)],
	["Hắc Ngưu Núi Tô", [Color(0.22, 0.21, 0.20), Color(0.18, 0.17, 0.17)], Color(0.76, 0.14, 0.14)],
	["Kim Ngưu Tà Pạ", [Color(0.82, 0.58, 0.24), Color(0.74, 0.49, 0.20)], Color(0.86, 0.66, 0.12)],
	["Thần Ngưu Bát Sơn", [Color(0.88, 0.68, 0.30), Color(0.80, 0.58, 0.24)], Color(0.68, 0.12, 0.56)],
]

## 4 Thử Thách Kỹ Năng chuyên sâu
const THU_THACH := [
	{
		"id": 0,
		"ten": "1. Cổng Trống Xuất Phát",
		"mo_ta": "Bứt tốc 100m đầu thật nhanh — căn [SPACE] sát lúc HÂY lấy đà xuất phát!",
		"muc_tieu": "100m < 11.2s (Vàng < 10.1s)",
		"mat_san": 0,
		"buoi": 0,
		"thuong_diem": 220,
	},
	{
		"id": 1,
		"ten": "2. Nhịp Vàng Xà-lul",
		"mo_ta": "Đạt chuỗi Combo ×5 Thúc Chuẩn trong 34 giây (Vàng: Combo ×7, tối đa 1 lần lệch nhịp)!",
		"muc_tieu": "Combo ≥ ×5 trong 34s (Vàng ×7)",
		"mat_san": 0,
		"buoi": 2,
		"thuong_diem": 260,
	},
	{
		"id": 2,
		"ten": "3. Vũ Điệu Ôm Cua Bùn",
		"mo_ta": "Hoàn thành 1 vòng (282m) trên Mưa Rào Nước Sâu · KHÔNG trượt bừa (ghìm [S] khi vào cua)!",
		"muc_tieu": "1 vòng < 34.0s · 0 trượt (Vàng < 30.2s)",
		"mat_san": 2,
		"buoi": 1,
		"thuong_diem": 300,
	},
	{
		"id": 3,
		"ten": "4. Áp Sát Chạm Bừa 18s",
		"mo_ta": "Vào thẳng Vòng Thả cách đối thủ 15m — lách bùn văng, lướt vệt nước & chạm bừa ≤ 18 giây!",
		"muc_tieu": "Chạm bừa ≤ 18.0s (Vàng ≤ 13.5s)",
		"mat_san": 1,
		"buoi": 2,
		"thuong_diem": 350,
	},
]

# --- Trạng thái Time Trial & Ghost ---
var tt_records: Dictionary = {}  # "0","1","2" -> {best_time, best_s1, best_s2, medal, ghost: Array}
var tt_rec_samples: Array = []   # [[t, s, lan, v], ...] đang ghi trong lượt chạy
var tt_rec_timer := 0.0
var tt_s1_time := 0.0

# --- Trạng thái Lôi Đài Bất Bại ---
var ld_dang_chay := false
var ld_chuoi := 0
var ld_ky_luc := 0
var ld_diem := 0
var ld_perks: Array[String] = []
var ld_lua_chon_perk: Array = []
var ld_cho_chon_perk := false
var ld_vong_hien_tai: Dictionary = {}

# --- Trạng thái Thử Thách Kỹ Năng ---
var th_ket_qua: Dictionary = {}  # "0".."3" -> {medal: 0..3, best_val: float, da_thuong: bool}

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	tai_tat_ca()


func thong_tin_mat_san(idx: int) -> Dictionary:
	return MAT_SAN[clampi(idx, 0, MAT_SAN.size() - 1)]


func thong_tin_giong_bo(idx: int) -> Dictionary:
	return GIONG_BO[clampi(idx, 0, GIONG_BO.size() - 1)]


func thong_tin_tinh_cach_ai(idx: int) -> Dictionary:
	return AI_TINH_CACH[clampi(idx, 0, AI_TINH_CACH.size() - 1)]


# ==================== TIME TRIAL & GHOST ====================

func tt_bat_dau_ghi() -> void:
	tt_rec_samples.clear()
	tt_rec_timer = 0.0
	tt_s1_time = 0.0


func tt_ghi_mau(dt: float, t_now: float, s_val: float, lan_val: float, v_val: float) -> void:
	tt_rec_timer -= dt
	if tt_rec_timer <= 0.0 or tt_rec_samples.is_empty():
		tt_rec_timer = 0.10
		# Làm tròn 2-3 chữ số thập phân để file JSON siêu gọn (< 12 KB)
		tt_rec_samples.append([
			snappedf(t_now, 0.01),
			snappedf(s_val, 0.02),
			snappedf(lan_val, 0.02),
			snappedf(v_val, 0.05),
		])


func tt_lay_ky_luc(mat_san_idx: int) -> Dictionary:
	var k := str(clampi(mat_san_idx, 0, MAT_SAN.size() - 1))
	return tt_records.get(k, {})


func tt_co_ghost(mat_san_idx: int) -> bool:
	var rec := tt_lay_ky_luc(mat_san_idx)
	var g: Variant = rec.get("ghost", [])
	return (g is Array) and (g as Array).size() >= 4


## Nội suy vị trí/làn/tốc độ của Bóng Ma tại thời điểm t_now (0 cấp phát mới đáng kể, O(log N) nhẹ).
func tt_mau_ghost_tai(mat_san_idx: int, t_now: float, chu_vi: float) -> Dictionary:
	var rec := tt_lay_ky_luc(mat_san_idx)
	var g: Variant = rec.get("ghost", [])
	if not (g is Array) or (g as Array).size() < 2:
		return {"ok": false}
	var arr: Array = g
	var last_i := arr.size() - 1
	if t_now <= float(arr[0][0]):
		return {"ok": true, "s": float(arr[0][1]), "lan": float(arr[0][2]), "v": float(arr[0][3]), "done": false}
	if t_now >= float(arr[last_i][0]):
		return {"ok": true, "s": float(arr[last_i][1]), "lan": float(arr[last_i][2]), "v": 0.0, "done": true}
	var lo := 0
	var hi := last_i
	while lo + 1 < hi:
		var mid := (lo + hi) >> 1
		if float(arr[mid][0]) <= t_now:
			lo = mid
		else:
			hi = mid
	var a: Array = arr[lo]
	var b: Array = arr[hi]
	var dt_seg := maxf(float(b[0]) - float(a[0]), 0.001)
	var u := clampf((t_now - float(a[0])) / dt_seg, 0.0, 1.0)
	var sa := float(a[1])
	var sb := float(b[1])
	var ds := sb - sa
	if ds < -chu_vi * 0.5:
		ds += chu_vi
	elif ds > chu_vi * 0.5:
		ds -= chu_vi
	var s_interp := fposmod(sa + ds * u, chu_vi)
	return {
		"ok": true,
		"s": s_interp,
		"lan": lerpf(float(a[2]), float(b[2]), u),
		"v": lerpf(float(a[3]), float(b[3]), u),
		"done": false,
	}


func tt_tinh_huy_chuong(mat_san_idx: int, tg: float) -> int:
	var ng: Array = TT_MEDAL_SEC[clampi(mat_san_idx, 0, TT_MEDAL_SEC.size() - 1)]
	if tg <= float(ng[3]): return 4
	if tg <= float(ng[2]): return 3
	if tg <= float(ng[1]): return 2
	if tg <= float(ng[0]): return 1
	return 0


func tt_chot_luot(mat_san_idx: int, tong_t: float, s1_t: float) -> Dictionary:
	var k := str(clampi(mat_san_idx, 0, MAT_SAN.size() - 1))
	var cu: Dictionary = tt_records.get(k, {})
	var best_cu := float(cu.get("best_time", 9999.0))
	var s2_t := maxf(tong_t - s1_t, 0.0)
	var medal := tt_tinh_huy_chuong(mat_san_idx, tong_t)
	var pha_ky_luc := tong_t < best_cu
	var delta := (tong_t - best_cu) if best_cu < 9000.0 else 0.0
	if pha_ky_luc:
		tt_records[k] = {
			"best_time": snappedf(tong_t, 0.01),
			"best_s1": snappedf(s1_t, 0.01),
			"best_s2": snappedf(s2_t, 0.01),
			"medal": maxi(medal, int(cu.get("medal", 0))),
			"ghost": tt_rec_samples.duplicate(true),
		}
		luu_time_trial()
	return {
		"pha_ky_luc": pha_ky_luc,
		"delta": delta,
		"best_cu": best_cu,
		"medal": medal,
		"ten_hc": TEN_HUY_CHUONG[clampi(medal, 0, TEN_HUY_CHUONG.size() - 1)],
		"s1": s1_t,
		"s2": s2_t,
	}


# ==================== LÔI ĐÀI BẤT BẠI (ENDLESS GAUNTLET) ====================

func ld_bat_dau_chuoi_moi() -> Dictionary:
	ld_dang_chay = true
	ld_chuoi = 0
	ld_diem = 0
	ld_perks.clear()
	ld_lua_chon_perk.clear()
	ld_cho_chon_perk = false
	ld_vong_hien_tai = _ld_sinh_vong(1)
	return ld_vong_hien_tai


func _ld_sinh_vong(vong_so: int) -> Dictionary:
	var dt_idx := (vong_so - 1) % LOI_DAI_TEN_DOI_THU.size()
	var dt_info: Array = LOI_DAI_TEN_DOI_THU[dt_idx]
	var mat_san := 0 if vong_so == 1 else ((vong_so - 1) % MAT_SAN.size())
	var vai_duoi := (vong_so % 2 == 1)  # Vòng lẻ: Đuổi chạm bừa · Vòng chẵn: Dẫn giữ ngôi đầu!
	var buoi := (vong_so + 1) % 3
	var do_kho := 0 if vong_so == 1 else (1 if vong_so <= 3 else 2)
	var tinh_cach := mini(vong_so - 1, 3) if vong_so <= 4 else _rng.randi_range(1, 3)
	var ai_scale := 0.96 + float(vong_so - 1) * 0.028
	return {
		"vong": vong_so,
		"doi_thu": str(dt_info[0]),
		"mau_bo_dt": dt_info[1],
		"mau_ao_dt": dt_info[2],
		"mat_san": mat_san,
		"vai_doi_sau": vai_duoi,
		"buoi": buoi,
		"do_kho": do_kho,
		"ai_tinh_cach": tinh_cach,
		"ai_toc_do": minf(ai_scale, 1.18),
		"ai_suc_ben": minf(0.98 + float(vong_so - 1) * 0.04, 1.28),
	}


func ld_tong_he_so_perk() -> Dictionary:
	var out := {
		"toc_do": 1.0,
		"suc_ben": 1.0,
		"can_bang": 1.0,
		"k_bun": 1.0,
		"k_nuoc": 1.0,
		"k_nhip": 1.0,
		"nhip_pwr": 1.0,
	}
	for pid in ld_perks:
		for pk in LOI_DAI_PERKS:
			if str(pk["id"]) == pid:
				out["toc_do"] += float(pk.get("toc_do", 0.0))
				out["suc_ben"] += float(pk.get("suc_ben", 0.0))
				out["can_bang"] += float(pk.get("can_bang", 0.0))
				out["k_bun"] += float(pk.get("k_bun", 0.0))
				out["k_nuoc"] += float(pk.get("k_nuoc", 0.0))
				out["k_nhip"] += float(pk.get("k_nhip", 0.0))
				out["nhip_pwr"] += float(pk.get("nhip_pwr", 0.0))
				break
	out["k_bun"] = maxf(float(out["k_bun"]), 0.60)
	out["k_nuoc"] = maxf(float(out["k_nuoc"]), 0.60)
	out["can_bang"] = maxf(float(out["can_bang"]), 0.70)
	return out


func ld_xu_ly_ket_qua(thang: bool, cham_bua: bool) -> Dictionary:
	if thang:
		ld_chuoi += 1
		var bonus := 200 + ld_chuoi * 65 + (80 if cham_bua else 0)
		ld_diem += bonus
		if ld_chuoi > ld_ky_luc:
			ld_ky_luc = ld_chuoi
		# Rút 3 Phúc Lợi ngẫu nhiên không trùng để người chơi chọn 1
		var pool: Array = LOI_DAI_PERKS.duplicate()
		pool.shuffle()
		ld_lua_chon_perk = pool.slice(0, mini(3, pool.size()))
		ld_cho_chon_perk = true
		ld_vong_hien_tai = _ld_sinh_vong(ld_chuoi + 1)
		luu_loi_dai()
		return {
			"thang": true,
			"chuoi": ld_chuoi,
			"ky_luc": ld_ky_luc,
			"diem_vong": bonus,
			"tong_diem": ld_diem,
			"perks": ld_lua_chon_perk,
		}
	else:
		var chuoi_dat := ld_chuoi
		var tong_d := ld_diem
		if chuoi_dat > ld_ky_luc:
			ld_ky_luc = chuoi_dat
		ld_dang_chay = false
		ld_cho_chon_perk = false
		luu_loi_dai()
		return {
			"thang": false,
			"chuoi": chuoi_dat,
			"ky_luc": ld_ky_luc,
			"tong_diem": tong_d,
		}


func ld_chon_perk(idx: int) -> Dictionary:
	if idx < 0 or idx >= ld_lua_chon_perk.size():
		return {}
	var pk: Dictionary = ld_lua_chon_perk[idx]
	ld_perks.append(str(pk["id"]))
	ld_cho_chon_perk = false
	ld_lua_chon_perk.clear()
	return pk


func ld_tom_tat_perks() -> String:
	if ld_perks.is_empty():
		return "Chưa có phúc lợi"
	var counts := {}
	for pid in ld_perks:
		counts[pid] = int(counts.get(pid, 0)) + 1
	var parts: PackedStringArray = []
	for pid in counts:
		var ten := str(pid)
		for pk in LOI_DAI_PERKS:
			if str(pk["id"]) == pid:
				ten = str(pk["ten"])
				break
		var n := int(counts[pid])
		parts.append("%s%s" % [ten, (" ×%d" % n) if n > 1 else ""])
	return ", ".join(parts)


# ==================== 4 THỬ THÁCH KỸ NĂNG ====================

func th_lay_tien_do(idx: int) -> Dictionary:
	var k := str(clampi(idx, 0, THU_THACH.size() - 1))
	return th_ket_qua.get(k, {"medal": 0, "best_val": 0.0, "da_thuong": false})


func th_chot_ket_qua(idx: int, dat: bool, medal: int, gia_tri: float) -> Dictionary:
	var k := str(clampi(idx, 0, THU_THACH.size() - 1))
	var cu: Dictionary = th_lay_tien_do(idx)
	var medal_cu := int(cu.get("medal", 0))
	var da_thuong := bool(cu.get("da_thuong", false))
	var thuong := 0
	if dat and not da_thuong:
		thuong = int(THU_THACH[idx]["thuong_diem"])
		da_thuong = true
	elif dat and medal > medal_cu:
		thuong = int(int(THU_THACH[idx]["thuong_diem"]) / 2)
	var best_moi := float(cu.get("best_val", 0.0))
	if dat:
		if idx == 1:
			best_moi = maxf(best_moi, gia_tri)
		else:
			best_moi = gia_tri if best_moi <= 0.01 else minf(best_moi, gia_tri)
	th_ket_qua[k] = {
		"medal": maxi(medal_cu, medal if dat else 0),
		"best_val": snappedf(best_moi, 0.01),
		"da_thuong": da_thuong,
	}
	luu_thu_thach()
	return {
		"dat": dat,
		"medal": medal if dat else 0,
		"ten_hc": TEN_HUY_CHUONG[clampi(medal if dat else 0, 0, TEN_HUY_CHUONG.size() - 1)],
		"thuong_diem": thuong,
	}


# ==================== LƯU / TẢI JSON ====================

func _ghi_json(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func _doc_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if (parsed is Dictionary) else {}


func luu_time_trial() -> void:
	_ghi_json(SAVE_TT, tt_records)


func luu_loi_dai() -> void:
	_ghi_json(SAVE_LD, {"ky_luc": ld_ky_luc})


func luu_thu_thach() -> void:
	_ghi_json(SAVE_TH, th_ket_qua)


func tai_tat_ca() -> void:
	var d_tt := _doc_json(SAVE_TT)
	if not d_tt.is_empty():
		tt_records = d_tt
	var d_ld := _doc_json(SAVE_LD)
	ld_ky_luc = maxi(int(d_ld.get("ky_luc", 0)), 0)
	var d_th := _doc_json(SAVE_TH)
	if not d_th.is_empty():
		th_ket_qua = d_th
