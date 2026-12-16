class_name Bo
extends Node3D
## Bò đua Bảy Núi (bò vàng / bò trắng Khmer, dáng bò u - zebu): mesh SDF có u vai, yếm, sừng ngắn,
## tai cụp, chân cao. Khung xương 24 xương, dáng phi/kiệu thủ tục (không cần phần mềm ngoài).
## Mặt trước của bò là -Z, chân chạm y = 0.

enum X { GOC, HONG, NGUC, CO, DAU, DUOI1, DUOI2, DUOI3,
	VAI_T, KHUYU_T, GOI_T, CHAN_T, VAI_P, KHUYU_P, GOI_P, CHAN_P,
	HANG_T, KHOEO_T, KHEO_T, CHANS_T, HANG_P, KHOEO_P, KHEO_P, CHANS_P }

## [tên, cha, vị trí toàn cục ở dáng nghỉ]. T = trái (-x), P = phải (+x).
const XUONG := [
	["goc", -1, Vector3(0, 0.97, 0.0)],
	["hong", 0, Vector3(0, 1.0, 0.42)],
	["nguc", 0, Vector3(0, 1.0, -0.38)],
	["co", 2, Vector3(0, 1.1, -0.6)],
	["dau", 3, Vector3(0, 1.16, -0.9)],
	["duoi1", 1, Vector3(0, 1.13, 0.79)],
	["duoi2", 5, Vector3(0, 0.9, 0.88)],
	["duoi3", 6, Vector3(0, 0.62, 0.89)],
	["vai_T", 2, Vector3(-0.17, 0.97, -0.44)],
	["khuyu_T", 8, Vector3(-0.16, 0.62, -0.47)],
	["goi_T", 9, Vector3(-0.15, 0.36, -0.47)],
	["chan_T", 10, Vector3(-0.15, 0.11, -0.47)],
	["vai_P", 2, Vector3(0.17, 0.97, -0.44)],
	["khuyu_P", 12, Vector3(0.16, 0.62, -0.47)],
	["goi_P", 13, Vector3(0.15, 0.36, -0.47)],
	["chan_P", 14, Vector3(0.15, 0.11, -0.47)],
	["hang_T", 1, Vector3(-0.16, 1.0, 0.5)],
	["khoeo_T", 16, Vector3(-0.17, 0.64, 0.4)],
	["kheo_T", 17, Vector3(-0.15, 0.42, 0.62)],
	["chanS_T", 18, Vector3(-0.15, 0.11, 0.58)],
	["hang_P", 1, Vector3(0.16, 1.0, 0.5)],
	["khoeo_P", 20, Vector3(0.17, 0.64, 0.4)],
	["kheo_P", 21, Vector3(0.15, 0.42, 0.62)],
	["chanS_P", 22, Vector3(0.15, 0.11, 0.58)],
]

@export var mau_long := Color(0.80, 0.58, 0.34)
@export var toc_do := 0.0          ## m/s, điều khiển dáng (0 đứng, ~3 kiệu, >6 phi)
@export var bun_cao := 0.55
var pha := 0.0
var lech_pha := 0.0
var skel: Skeleton3D
var than: MeshInstance3D
var _t := 0.0
var _duoi_lac := 0.0


static func dinh_nghia() -> SdfMesh:
	var s := SdfMesh.new()
	var thn := Color(0.92, 0.92, 0.92)
	var bung := Color(1.0, 1.0, 1.0)
	var u := Color(0.66, 0.64, 0.62)
	var co := Color(0.76, 0.75, 0.74)
	var mat := Color(0.86, 0.86, 0.86)
	var chan := Color(0.72, 0.72, 0.72)
	var sung := Color(0.30, 0.27, 0.22)
	var mong := Color(0.10, 0.09, 0.08)
	var den := Color(0.06, 0.05, 0.04)
	var mui := Color(0.16, 0.13, 0.12)
	# --- thân ---
	s.elip(Vector3(0, 0.98, 0.02), Vector3(0.29, 0.31, 0.58), thn, X.GOC, 0, 0.12)
	s.elip(Vector3(0, 0.83, 0.04), Vector3(0.26, 0.22, 0.44), bung, X.GOC, 0, 0.12)
	s.elip(Vector3(0, 1.0, -0.40), Vector3(0.25, 0.33, 0.30), thn, X.NGUC, 0, 0.1)
	s.elip(Vector3(0, 1.01, 0.50), Vector3(0.245, 0.29, 0.30), thn, X.HONG, 0, 0.1)
	s.non(Vector3(0, 1.2, -0.35), Vector3(0, 1.17, 0.6), 0.1, 0.1, thn, X.GOC, 0, 0.09)
	s.elip(Vector3(0, 1.31, -0.47), Vector3(0.11, 0.15, 0.15), u, X.NGUC, 0, 0.1)            # u vai
	s.elip2(Vector3(0.17, 1.16, 0.48), Vector3(0.065, 0.065, 0.08), thn, X.HONG, X.HONG, 0, 0.07)  # xương hông
	s.elip(Vector3(0, 1.15, 0.74), Vector3(0.12, 0.08, 0.1), thn, X.HONG, 0, 0.06)
	s.elip(Vector3(0, 0.84, -0.63), Vector3(0.035, 0.22, 0.15), co, X.NGUC, 0, 0.07, Basis(Vector3.RIGHT, 0.35))  # yếm
	s.elip(Vector3(0, 0.9, -0.82), Vector3(0.03, 0.12, 0.12), co, X.CO, 0, 0.06)
	# --- cổ, đầu ---
	s.non(Vector3(0, 1.06, -0.52), Vector3(0, 1.12, -0.84), 0.205, 0.13, co, X.CO, 0, 0.09)
	s.non(Vector3(0, 1.17, -0.9), Vector3(0, 0.94, -1.19), 0.11, 0.08, mat, X.DAU, 0, 0.05)
	s.elip(Vector3(0, 1.03, -1.0), Vector3(0.105, 0.09, 0.12), mat, X.DAU, 0, 0.05)
	s.elip(Vector3(0, 1.2, -0.93), Vector3(0.1, 0.06, 0.07), co, X.DAU, 0, 0.04)
	s.elip(Vector3(0, 0.895, -1.235), Vector3(0.085, 0.07, 0.072), mui, X.DAU, 4, 0.03)
	s.elip2(Vector3(0.2, 1.12, -0.94), Vector3(0.11, 0.022, 0.05), mat, X.DAU, X.DAU, 0, 0.02, Basis(Vector3.BACK, -0.55))  # tai cụp
	s.non2(Vector3(0.07, 1.24, -0.93), Vector3(0.13, 1.33, -0.9), 0.033, 0.02, sung, X.DAU, X.DAU, 1, 0.015)   # sừng
	s.non2(Vector3(0.13, 1.33, -0.9), Vector3(0.115, 1.41, -0.93), 0.02, 0.007, sung, X.DAU, X.DAU, 1, 0.008)
	s.elip2(Vector3(0.093, 1.13, -0.985), Vector3(0.032, 0.02, 0.032), co, X.DAU, X.DAU, 0, 0.02)              # gờ mày
	s.elip2(Vector3(0.099, 1.1, -1.008), Vector3(0.021, 0.021, 0.021), den, X.DAU, X.DAU, 3, 0.006)           # mắt
	s.elip2(Vector3(0.036, 0.885, -1.31), Vector3(0.014, 0.012, 0.022), mui, X.DAU, X.DAU, 4, 0.012)
	s.khoi[-1]["tru"] = true
	s.khoi[-2]["tru"] = true
	# --- chân trước ---
	s.elip2(Vector3(0.2, 1.02, -0.44), Vector3(0.07, 0.22, 0.15), thn, X.VAI_P, X.VAI_T, 0, 0.07)
	s.non2(Vector3(0.17, 0.96, -0.44), Vector3(0.16, 0.62, -0.47), 0.11, 0.075, thn, X.VAI_P, X.VAI_T, 0, 0.06)
	s.non2(Vector3(0.16, 0.62, -0.47), Vector3(0.15, 0.36, -0.47), 0.07, 0.045, chan, X.KHUYU_P, X.KHUYU_T, 0, 0.04)
	s.elip2(Vector3(0.15, 0.36, -0.465), Vector3(0.05, 0.05, 0.05), chan, X.GOI_P, X.GOI_T, 0, 0.03)
	s.non2(Vector3(0.15, 0.36, -0.47), Vector3(0.15, 0.11, -0.47), 0.04, 0.035, chan, X.GOI_P, X.GOI_T, 0, 0.03)
	s.elip2(Vector3(0.15, 0.1, -0.47), Vector3(0.045, 0.045, 0.05), chan, X.CHAN_P, X.CHAN_T, 0, 0.02)
	s.non2(Vector3(0.15, 0.1, -0.48), Vector3(0.15, 0.035, -0.5), 0.04, 0.05, mong, X.CHAN_P, X.CHAN_T, 2, 0.015)
	# --- chân sau ---
	s.elip2(Vector3(0.17, 0.86, 0.52), Vector3(0.1, 0.24, 0.18), thn, X.HANG_P, X.HANG_T, 0, 0.08)
	s.non2(Vector3(0.16, 1.0, 0.5), Vector3(0.17, 0.64, 0.4), 0.12, 0.085, thn, X.HANG_P, X.HANG_T, 0, 0.07)
	s.non2(Vector3(0.17, 0.64, 0.4), Vector3(0.15, 0.42, 0.62), 0.075, 0.045, chan, X.KHOEO_P, X.KHOEO_T, 0, 0.04)
	s.elip2(Vector3(0.15, 0.42, 0.63), Vector3(0.045, 0.06, 0.055), chan, X.KHEO_P, X.KHEO_T, 0, 0.025)
	s.non2(Vector3(0.15, 0.42, 0.62), Vector3(0.15, 0.11, 0.58), 0.042, 0.036, chan, X.KHEO_P, X.KHEO_T, 0, 0.03)
	s.elip2(Vector3(0.15, 0.1, 0.58), Vector3(0.045, 0.045, 0.05), chan, X.CHANS_P, X.CHANS_T, 0, 0.02)
	s.non2(Vector3(0.15, 0.1, 0.575), Vector3(0.15, 0.035, 0.555), 0.04, 0.05, mong, X.CHANS_P, X.CHANS_T, 2, 0.015)
	# --- đuôi ---
	s.non(Vector3(0, 1.14, 0.78), Vector3(0, 0.92, 0.88), 0.045, 0.035, thn, X.DUOI1, 0, 0.03)
	s.non(Vector3(0, 0.92, 0.88), Vector3(0, 0.62, 0.89), 0.033, 0.025, thn, X.DUOI2, 0, 0.02)
	s.non(Vector3(0, 0.62, 0.89), Vector3(0, 0.42, 0.89), 0.024, 0.02, thn, X.DUOI3, 0, 0.02)
	s.elip(Vector3(0, 0.34, 0.89), Vector3(0.045, 0.11, 0.045), den, X.DUOI3, 8, 0.02)
	return s


func _ready() -> void:
	skel = Skeleton3D.new()
	add_child(skel)
	var skin := SdfMesh.dung_xuong(skel, XUONG)
	than = MeshInstance3D.new()
	than.mesh = KhoAsset.mesh_bo()
	than.skin = skin
	than.material_override = KhoAsset.vat_lieu()
	skel.add_child(than)
	than.skeleton = NodePath("..")
	than.set_instance_shader_parameter("mau_long", mau_long)
	than.set_instance_shader_parameter("bun_cao", bun_cao)
	than.set_instance_shader_parameter("do_uot", 0.8)
	_t = randf() * 10.0


static func _buoc(p: float, duty: float) -> Vector2:
	# x: góc lắc (-1 sau .. 1 trước), y: độ co gập khi nhấc chân
	if p < duty:
		return Vector2(lerpf(1.0, -1.0, p / duty), 0.0)
	var s := (p - duty) / (1.0 - duty)
	var e := s * s * (3.0 - 2.0 * s)
	return Vector2(lerpf(-1.0, 1.0, e), sin(PI * s))


func _rx(i: int, g: float) -> void:
	skel.set_bone_pose_rotation(i, Quaternion(Vector3.RIGHT, g))


func _process(dt: float) -> void:
	_t += dt
	var v := toc_do
	var f := clampf(v / 8.0, 0.0, 1.0)            # mức phi
	var tan_so := clampf(0.55 + v * 0.3, 0.55, 2.7) if v > 0.2 else 0.0
	pha = fposmod(pha + dt * tan_so, 1.0)
	var p := fposmod(pha + lech_pha, 1.0)
	var duty := lerpf(0.55, 0.38, f)
	var bien_do := lerpf(0.28, 0.55, f) * clampf(v / 1.5, 0.0, 1.0)
	# Pha từng chân: phi (sau trái, sau phải, trước trái, trước phải) / kiệu (chéo cặp)
	var lech_phi := [0.0, 0.1, 0.45, 0.56]
	var lech_kieu := [0.0, 0.5, 0.5, 0.0]
	var ofs: Array[float] = []
	for i in 4:
		ofs.append(lerpf(lech_kieu[i], lech_phi[i], f))
	# chân sau
	for k in 2:
		var b := _buoc(fposmod(p + ofs[k], 1.0), duty)
		var g0 := X.HANG_T if k == 0 else X.HANG_P
		_rx(g0, b.x * bien_do * 0.9)
		_rx(g0 + 1, -0.55 * b.y * bien_do * 1.6)
		_rx(g0 + 2, 1.0 * b.y * bien_do * 1.6)
		_rx(g0 + 3, -0.5 * b.y * bien_do)
	# chân trước
	for k in 2:
		var b := _buoc(fposmod(p + ofs[k + 2], 1.0), duty)
		var g0 := X.VAI_T if k == 0 else X.VAI_P
		_rx(g0, b.x * bien_do)
		_rx(g0 + 1, 0.35 * b.y * bien_do * 1.6)
		_rx(g0 + 2, -1.25 * b.y * bien_do * 1.6)
		_rx(g0 + 3, -0.45 * b.y * bien_do * 1.4)
	# thân: nhún + bập bênh theo nhịp phi, thở khi đứng
	var tho := sin(_t * 1.6) * 0.006
	var nhun := cos(TAU * p) * 0.045 * f * clampf(v / 2.0, 0.0, 1.0)
	var bap := sin(TAU * (p + 0.15)) * 0.06 * f
	skel.set_bone_pose_position(X.GOC, Vector3(0, 0.97 + nhun + tho, 0))
	skel.set_bone_pose_rotation(X.GOC, Quaternion(Vector3.RIGHT, bap))
	_rx(X.HONG, -bap * 0.5)
	# cổ, đầu: hạ thấp khi phi, gật theo nhịp
	_rx(X.CO, -0.12 * f - sin(TAU * p) * 0.08 * f + sin(_t * 0.4) * 0.05 * (1.0 - f))
	_rx(X.DAU, 0.1 * f + sin(TAU * p + 1.0) * 0.06 * f)
	# đuôi: dựng lên khi phi, lắc qua lại
	_duoi_lac = lerpf(_duoi_lac, -0.7 * f, dt * 3.0)
	var lac := sin(_t * (2.0 + 4.0 * f)) * (0.15 + 0.25 * f)
	skel.set_bone_pose_rotation(X.DUOI1, Quaternion(Vector3.RIGHT, _duoi_lac) * Quaternion(Vector3.BACK, lac * 0.5))
	skel.set_bone_pose_rotation(X.DUOI2, Quaternion(Vector3.RIGHT, -0.3 * f) * Quaternion(Vector3.BACK, lac))
	skel.set_bone_pose_rotation(X.DUOI3, Quaternion(Vector3.BACK, lac * 1.3))
