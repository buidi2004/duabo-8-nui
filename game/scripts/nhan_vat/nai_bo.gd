class_name NaiBo
extends Node3D
## Người (nài bò và khán giả) dựng bằng SDF. Mặt trước -Z, chân chạm y = 0, cao ~1.65 m.
## Nài: có khung xương 17 xương, dáng đứng trên bừa thủ tục (khuỵu gối, ngả người, tay giữ dây, vung roi).

enum X { HONG, LUNG, NGUC, CO, DAU, VAI_T, KHUYU_T, TAY_T, VAI_P, KHUYU_P, TAY_P,
	DUI_T, GOI_T, CHAN_T, DUI_P, GOI_P, CHAN_P }

const XUONG := [
	["hong", -1, Vector3(0, 0.95, 0)],
	["lung", 0, Vector3(0, 1.12, 0)],
	["nguc", 1, Vector3(0, 1.32, 0)],
	["co", 2, Vector3(0, 1.47, 0)],
	["dau", 3, Vector3(0, 1.57, 0)],
	["vai_T", 2, Vector3(-0.17, 1.41, 0)],
	["khuyu_T", 5, Vector3(-0.31, 1.19, 0)],
	["tay_T", 6, Vector3(-0.43, 0.99, 0)],
	["vai_P", 2, Vector3(0.17, 1.41, 0)],
	["khuyu_P", 8, Vector3(0.31, 1.19, 0)],
	["tay_P", 9, Vector3(0.43, 0.99, 0)],
	["dui_T", 0, Vector3(-0.09, 0.92, 0)],
	["goi_T", 11, Vector3(-0.1, 0.5, -0.01)],
	["chan_T", 12, Vector3(-0.1, 0.09, 0)],
	["dui_P", 0, Vector3(0.09, 0.92, 0)],
	["goi_P", 14, Vector3(0.1, 0.5, -0.01)],
	["chan_P", 15, Vector3(0.1, 0.09, 0)],
]

## Mã bộ phận cho khán giả (UV2.x): 0 thân, 1 tay trái, 2 tay phải, 3 đầu
const BO_PHAN := {X.VAI_T: 1, X.KHUYU_T: 1, X.TAY_T: 1, X.VAI_P: 2, X.KHUYU_P: 2, X.TAY_P: 2, X.CO: 3, X.DAU: 3}

@export var mau_ao := Color(0.9, 0.9, 0.88)
var skel: Skeleton3D
var than: MeshInstance3D
var nhun := 0.0          ## dao động do bừa xóc (m)
var vung_roi := 0.0      ## 0..1 giơ roi
var _t := 0.0


## kieu: "nai" (nài bò: khăn rằn quấn đầu, áo thun, quần xắn gối, chân trần)
##       "nam" (khán giả nam: áo trắng để nhuộm theo instance, quần dài)
##       "nu"  (khán giả nữ: áo bà ba, quần dài, tóc búi, đội nón lá)
static func dinh_nghia(kieu: String) -> SdfMesh:
	var s := SdfMesh.new()
	var da := Color(0.62, 0.43, 0.30)
	var ao := Color(1, 1, 1)
	var quan := Color(1, 1, 1)
	var toc := Color(0.05, 0.04, 0.035)
	var krama := Color(0.45, 0.06, 0.06)
	var mat := Color(0.03, 0.025, 0.02)
	var non_la := Color(0.86, 0.78, 0.58)
	if kieu == "nai":
		ao = Color(0.95, 0.95, 0.95)
		quan = Color(0.12, 0.12, 0.13)
		krama = Color(0.08, 0.08, 0.09)
	var quan_dai := kieu != "nai"
	# thân
	s.elip(Vector3(0, 0.95, 0), Vector3(0.165, 0.11, 0.11), quan, X.HONG, 12, 0.05)
	s.elip(Vector3(0, 1.1, 0.0), Vector3(0.145, 0.12, 0.1), ao, X.LUNG, 6, 0.06)
	s.elip(Vector3(0, 1.3, -0.005), Vector3(0.17, 0.13, 0.105), ao, X.NGUC, 6, 0.06)
	if kieu == "nu":
		s.elip2(Vector3(0.06, 1.28, -0.06), Vector3(0.055, 0.055, 0.05), ao, X.NGUC, X.NGUC, 6, 0.04)
		s.elip(Vector3(0, 1.0, 0.0), Vector3(0.18, 0.17, 0.12), ao, X.LUNG, 6, 0.05)   # vạt áo bà ba
	else:
		s.elip2(Vector3(0.07, 1.3, -0.055), Vector3(0.07, 0.06, 0.05), ao, X.NGUC, X.NGUC, 6, 0.04)
	s.non(Vector3(-0.15, 1.41, 0), Vector3(0.15, 1.41, 0), 0.06, 0.06, ao, X.NGUC, 6, 0.05)
	s.non(Vector3(0, 1.42, 0), Vector3(0, 1.54, -0.01), 0.052, 0.048, da, X.CO, 5, 0.03)
	# đầu, mặt
	s.elip(Vector3(0, 1.635, 0.005), Vector3(0.078, 0.1, 0.095), da, X.DAU, 5, 0.03)
	s.elip(Vector3(0, 1.585, -0.035), Vector3(0.066, 0.06, 0.07), da, X.DAU, 5, 0.03)
	s.elip(Vector3(0, 1.615, -0.098), Vector3(0.013, 0.024, 0.02), da, X.DAU, 5, 0.012)
	s.elip(Vector3(0, 1.655, -0.08), Vector3(0.06, 0.016, 0.022), da, X.DAU, 5, 0.02)
	s.elip2(Vector3(0.078, 1.62, 0.0), Vector3(0.012, 0.028, 0.018), da, X.DAU, X.DAU, 5, 0.01)
	s.elip2(Vector3(0.031, 1.636, -0.082), Vector3(0.011, 0.009, 0.008), mat, X.DAU, X.DAU, 3, 0.004)
	s.elip(Vector3(0, 1.672, 0.014), Vector3(0.083, 0.072, 0.094), toc, X.DAU, 8, 0.02)
	if kieu == "nai":
		s.elip(Vector3(0, 1.69, 0.0), Vector3(0.092, 0.034, 0.102), krama, X.DAU, 7, 0.015)
		s.non(Vector3(0.02, 1.69, 0.09), Vector3(0.05, 1.56, 0.14), 0.022, 0.012, krama, X.DAU, 7, 0.01)
	elif kieu == "nu":
		s.elip(Vector3(0, 1.64, 0.1), Vector3(0.05, 0.05, 0.045), toc, X.DAU, 8, 0.02)    # búi tóc
		s.non(Vector3(0, 1.84, 0.0), Vector3(0, 1.71, 0.0), 0.004, 0.25, non_la, X.DAU, 11, 0.005)   # nón lá
	else:
		s.non(Vector3(-0.1, 1.45, -0.03), Vector3(0.1, 1.45, -0.03), 0.03, 0.03, krama, X.NGUC, 7, 0.02)  # khăn vắt cổ
	# tay (dáng chữ A để tay không dính vào hông khi lưới hoá)
	var vai := Vector3(0.17, 1.41, 0)
	var khuyu := Vector3(0.31, 1.19, 0)
	var co_tay := Vector3(0.43, 0.99, 0)
	var t_tay := 0.6 if kieu == "nai" else 0.95
	s.non2(vai, vai.lerp(khuyu, t_tay), 0.056, 0.05, ao, X.VAI_P, X.VAI_T, 6, 0.03)
	s.non2(vai.lerp(khuyu, 0.55), khuyu, 0.046, 0.04, da, X.VAI_P, X.VAI_T, 5, 0.02)
	if kieu == "nu":
		s.non2(khuyu, co_tay, 0.042, 0.034, ao, X.KHUYU_P, X.KHUYU_T, 6, 0.025)
	else:
		s.non2(khuyu, co_tay, 0.04, 0.03, da, X.KHUYU_P, X.KHUYU_T, 5, 0.025)
	s.elip2(Vector3(0.458, 0.945, -0.005), Vector3(0.024, 0.055, 0.035), da, X.TAY_P, X.TAY_T, 5, 0.02, Basis(Vector3.BACK, 0.54))
	# chân
	s.non2(Vector3(0.09, 0.93, 0), Vector3(0.1, 0.5, -0.01), 0.08, 0.055, quan, X.DUI_P, X.DUI_T, 12, 0.04)
	if quan_dai:
		s.non2(Vector3(0.1, 0.5, -0.01), Vector3(0.1, 0.12, 0), 0.054, 0.045, quan, X.GOI_P, X.GOI_T, 12, 0.03)
	else:
		s.elip2(Vector3(0.1, 0.52, -0.01), Vector3(0.065, 0.03, 0.065), quan, X.DUI_P, X.DUI_T, 12, 0.02)
		s.non2(Vector3(0.1, 0.5, -0.01), Vector3(0.1, 0.09, 0), 0.048, 0.035, da, X.GOI_P, X.GOI_T, 5, 0.03)
		s.elip2(Vector3(0.1, 0.36, 0.025), Vector3(0.045, 0.09, 0.045), da, X.GOI_P, X.GOI_T, 5, 0.03)
	s.elip2(Vector3(0.1, 0.04, -0.05), Vector3(0.045, 0.035, 0.11), da, X.CHAN_P, X.CHAN_T, 5, 0.03)
	return s


func _ready() -> void:
	skel = Skeleton3D.new()
	add_child(skel)
	var skin := SdfMesh.dung_xuong(skel, XUONG)
	than = MeshInstance3D.new()
	than.mesh = KhoAsset.mesh_nai()
	than.skin = skin
	than.material_override = KhoAsset.vat_lieu()
	skel.add_child(than)
	than.skeleton = NodePath("..")
	than.set_instance_shader_parameter("mau_ao", mau_ao)
	than.set_instance_shader_parameter("bun_cao", 0.42)
	than.set_instance_shader_parameter("do_uot", 0.7)
	_t = randf() * 5.0


func _rot(i: int, x: float, y: float = 0.0, z: float = 0.0) -> void:
	skel.set_bone_pose_rotation(i, Quaternion.from_euler(Vector3(x, y, z)))


func _process(dt: float) -> void:
	_t += dt
	var xoc := nhun
	var lac := sin(_t * 2.3) * 0.04
	# chân: dang rộng, khuỵu gối, hấp thụ xóc
	var gap := 0.5 + xoc * 2.0
	_rot(X.DUI_T, gap, 0.0, -0.14)
	_rot(X.DUI_P, gap * 0.9, 0.0, 0.14)
	_rot(X.GOI_T, -gap * 1.7)
	_rot(X.GOI_P, -gap * 1.6)
	_rot(X.CHAN_T, gap * 0.8)
	_rot(X.CHAN_P, gap * 0.75)
	var ha := 0.43 * (1.0 - cos(gap)) + 0.41 * (1.0 - cos(gap * 0.7))
	skel.set_bone_pose_position(X.HONG, Vector3(0, 0.95 - ha, 0.06))
	# thân ngả ra sau để giữ thăng bằng, lắc theo bừa
	_rot(X.HONG, 0.0, 0.0, lac)
	_rot(X.LUNG, 0.22 + xoc * 0.6, 0.0, -lac * 0.5)
	_rot(X.NGUC, 0.12)
	_rot(X.CO, -0.25)
	_rot(X.DAU, -0.12 + sin(_t * 0.7) * 0.05, sin(_t * 0.5) * 0.15)
	# tay trái kéo dây về phía trước; tay phải cầm roi, thỉnh thoảng vung
	_rot(X.VAI_T, 0.95, 0.0, 0.37)
	_rot(X.KHUYU_T, 0.7)
	var vr := vung_roi
	_rot(X.VAI_P, lerpf(0.8, 2.6, vr), 0.0, lerpf(-0.32, -0.1, vr))
	_rot(X.KHUYU_P, lerpf(0.9, 0.3, vr) + sin(_t * 12.0) * 0.2 * vr)
