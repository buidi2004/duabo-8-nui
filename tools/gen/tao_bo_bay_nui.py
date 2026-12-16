#!/usr/bin/env python3
"""Điêu khắc Bò Đua Bảy Núi (Bos indicus / Zebu Khmer) chuẩn giải phẫu chuyên sâu v2:
- Khung giải phẫu bò u Zebu thể thao (đối chiếu Brahman / Zebu thật):
  + Lồng ngực sâu hình giọt nước liền mạch bả vai, u vai cơ bắp nối mượt bờ gáy -> sống lưng.
  + Yếm cổ mỏng rủ cong chữ S từ hầu xuống ức kèm nếp gấp da chéo tự nhiên + nếp rốn bò đực.
  + Mông dốc thanh thoát, đùi thuôn khối thống nhất nối liền gân kheo (Achilles) & khớp kheo sắc góc cạnh
    (khử sạch u cục rời rạc ở xương hông & sau đùi).
  + 4 chân săn chắc đúng tỉ lệ xương bò (cẳng tay, gối, ống chân + gân gập, khớp bàn, cổ móng nghiêng)
    thẳng trục khớp với TwoBoneIK3D (không cong gập gối khi đứng nghỉ!).
  + Đầu bò điêu khắc rõ diện khối xương trán, gờ mày che mắt, gò má, sống mũi hơi cong đặc trưng Bos indicus,
    hốc mắt + mí mắt rõ nét, cánh mũi & hốc lỗ mũi khum thật, đường miệng & cằm sắc nét.
- Khắc chi tiết vi giải phẫu trực tiếp lên lưới sau marching cubes (nếp gấp da cổ/yếm, gân sườn dịu,
  tĩnh mạch nông hông/vai bò đua, rãnh phân cơ đùi/vai, mốc xương) + nướng độ cong (curvature) & AO 5 tầng.
- 7 surface tách bạch chuẩn PBR:
    [0] long_bo   : thân bò + cặp tai cụp hình lá tulip có vành sụn (UV mượt không cắt khớp, tangent chuẩn,
                    COLOR = [SDF_AO, melanin_pigment, sss_thinness, muscle_curvature])
    [1] sung_mong : cặp sừng lyre hữu cơ (vòng tăng trưởng chỉ ở 40% gốc) + 4 bộ móng chẻ đôi hình nêm
                    đế phẳng chạm y=0 có rãnh chẻ V rõ + móng huyền gọn gàng
    [2] mat_bo    : nhãn cầu ướt bóng có đồng tử ngang loài nhai lại + viền mi tối
    [3] mom_bo    : mõm ướt chuyển tiếp lông-da mềm ở viền (COLOR.a) + hốc lỗ mũi tối sâu
    [4] chum_duoi : chùm lông đuôi 28 dải sợi mảnh uốn lượn đa tầng mềm mại
    [5] le_hoi    : mão trán hình khiên Khmer buộc dây quanh gốc sừng + yếm cổ thổ cẩm ôm sát da cổ (+5mm)
    [6] dong_day  : 3 lục lạc đồng khắc gờ treo sát mép yếm + dây cương/dây mũi bện mảnh ôm khít mõm
"""
import json, math, os, time
import numpy as np
from skimage.measure import marching_cubes

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "game", "thu_tuc", "gen")
os.makedirs(OUT, exist_ok=True)
T0 = time.time()


def log(*a):
    print(f"[{time.time() - T0:5.1f}s]", *a, flush=True)


# ------------------------------------------------------------------ SDF PRIMITIVES (ROTATABLE)
def rot_x(deg):
    a = math.radians(deg); c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]], dtype=np.float64)


def rot_y(deg):
    a = math.radians(deg); c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], dtype=np.float64)


def rot_z(deg):
    a = math.radians(deg); c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], dtype=np.float64)


def sd_ellipsoid(P, c, r, inv_rot=None):
    q = P - c
    if inv_rot is not None:
        q = q @ inv_rot.T
    qr = q / r
    k0 = np.linalg.norm(qr, axis=-1)
    k1 = np.linalg.norm(qr / r, axis=-1)
    return np.where(k1 > 1e-9, k0 * (k0 - 1.0) / np.maximum(k1, 1e-9), -float(np.min(r)))


def sd_roundcone(P, a, b, r1, r2):
    ba = b - a
    l2 = float(ba @ ba)
    rr = r1 - r2
    a2 = l2 - rr * rr
    il2 = 1.0 / max(l2, 1e-12)
    pa = P - a
    y = pa @ ba
    z = y - l2
    v = pa * l2 - y[..., None] * ba
    x2 = np.einsum("...i,...i->...", v, v)
    y2 = y * y * l2
    z2 = z * z * l2
    k = np.sign(rr) * rr * rr * x2
    d1 = np.sqrt(x2 + z2) * il2 - r2
    d2 = np.sqrt(x2 + y2) * il2 - r1
    d3 = (np.sqrt(np.maximum(x2 * a2 * il2, 0.0)) + y * rr) * il2 - r1
    return np.where(np.sign(z) * a2 * z2 > k, d1, np.where(np.sign(y) * a2 * y2 < k, d2, d3))


def E(c, r, k=0.03, rot=None, sub=False, ripple=None):
    R = np.asarray(rot, dtype=np.float64) if rot is not None else None
    return dict(t="e", c=np.asarray(c, float), r=np.asarray(r, float), k=float(k),
                inv_rot=R.T if R is not None else None, sub=sub, ripple=ripple)


def C(a, b, r1, r2, k=0.03, sub=False):
    return dict(t="c", a=np.asarray(a, float), b=np.asarray(b, float), r1=float(r1), r2=float(r2), k=float(k), sub=sub)


def prim_sd(p, P):
    if p["t"] == "e":
        d = sd_ellipsoid(P, p["c"], p["r"], p["inv_rot"])
        if p["ripple"] is not None:
            ax, freq, amp = p["ripple"]
            d = d + np.sin(P[..., ax] * freq) * amp
        return d
    return sd_roundcone(P, p["a"], p["b"], p["r1"], p["r2"])


def prim_bbox(p):
    if p["t"] == "e":
        rm = float(np.max(p["r"])) if p["inv_rot"] is not None else p["r"]
        return p["c"] - rm, p["c"] + rm
    return np.minimum(p["a"] - p["r1"], p["b"] - p["r2"]), np.maximum(p["a"] + p["r1"], p["b"] + p["r2"])


def smin(a, b, k):
    if k <= 1e-6:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b * (1.0 - h) + a * h - k * h * (1.0 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def eval_field_fast(prims, P):
    """Đánh giá SDF tại tập điểm P [N, 3] (nhanh nhờ lọc bbox)."""
    F = np.full(len(P), 2.0, dtype=np.float64)
    for p in prims:
        plo, phi = prim_bbox(p)
        m = p["k"] + 0.08
        mask = np.all((P >= plo - m) & (P <= phi + m), axis=1)
        if not np.any(mask):
            continue
        d = prim_sd(p, P[mask])
        if p["sub"]:
            F[mask] = smax(F[mask], -d, p["k"])
        else:
            F[mask] = smin(F[mask], d, p["k"])
    return F


def taubin_smooth(pos, idx, iters=3, lam=0.45, mu=-0.47):
    """Làm mượt Taubin giữ nguyên thể tích & độ sắc nét gờ cơ."""
    n = len(pos)
    e0 = np.concatenate([idx[:, 0], idx[:, 1], idx[:, 2]])
    e1 = np.concatenate([idx[:, 1], idx[:, 2], idx[:, 0]])
    deg = np.zeros(n, dtype=np.float64)
    np.add.at(deg, e0, 1.0)
    np.add.at(deg, e1, 1.0)
    deg = np.maximum(deg, 1.0)[:, None]
    p = pos.copy()
    for _ in range(iters):
        for w in (lam, mu):
            acc = np.zeros_like(p)
            np.add.at(acc, e0, p[e1])
            np.add.at(acc, e1, p[e0])
            avg = acc / deg
            p = p + (avg - p) * w
    return p


def compute_vertex_curvature(pos, nor, idx, iters=2):
    """Tính độ cong trung bình cục bộ (lồi > 0.5 ở gờ cơ/xương, lõm < 0.5 ở rãnh cơ/nếp da)."""
    n = len(pos)
    e0 = np.concatenate([idx[:, 0], idx[:, 1], idx[:, 2]])
    e1 = np.concatenate([idx[:, 1], idx[:, 2], idx[:, 0]])
    deg = np.zeros(n, dtype=np.float64)
    np.add.at(deg, e0, 1.0)
    np.add.at(deg, e1, 1.0)
    deg = np.maximum(deg, 1.0)[:, None]
    avg = np.zeros_like(pos)
    np.add.at(avg, e0, pos[e1])
    np.add.at(avg, e1, pos[e0])
    avg /= deg
    # (pos - avg) · nor > 0 => lồi (gờ cơ/xương), < 0 => lõm (rãnh cơ/nếp gấp)
    lap = np.sum((pos - avg) * nor, axis=1)
    # Làm mượt nhẹ để tránh nhiễu tam giác
    c = lap
    for _ in range(iters):
        acc = np.zeros(n, dtype=np.float64)
        np.add.at(acc, e0, c[e1])
        np.add.at(acc, e1, c[e0])
        c = c * 0.45 + (acc / deg[:, 0]) * 0.55
    return np.clip(0.5 + c * 95.0, 0.0, 1.0)


def orient_godot(pos, idx, nor):
    a, b, c = pos[idx[:, 0]], pos[idx[:, 1]], pos[idx[:, 2]]
    fn = np.cross(c - a, b - a)
    vn = nor[idx[:, 0]] + nor[idx[:, 1]] + nor[idx[:, 2]]
    flip = (fn * vn).sum(1) < 0
    out = idx.copy()
    out[flip, 1], out[flip, 2] = idx[flip, 2], idx[flip, 1]
    return out


def compute_normals(pos, idx):
    a, b, c = pos[idx[:, 0]], pos[idx[:, 1]], pos[idx[:, 2]]
    fn = np.cross(c - a, b - a)
    n = np.zeros_like(pos)
    for k in range(3):
        np.add.at(n, idx[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def compute_tangents(pos, nor, uv, idx):
    n = len(pos)
    tan1 = np.zeros((n, 3), dtype=np.float64)
    tan2 = np.zeros((n, 3), dtype=np.float64)
    i0, i1, i2 = idx[:, 0], idx[:, 1], idx[:, 2]
    p0, p1, p2 = pos[i0], pos[i1], pos[i2]
    w0, w1, w2 = uv[i0], uv[i1], uv[i2]
    e1 = p1 - p0; e2 = p2 - p0
    du1 = w1[:, 0] - w0[:, 0]; dv1 = w1[:, 1] - w0[:, 1]
    du2 = w2[:, 0] - w0[:, 0]; dv2 = w2[:, 1] - w0[:, 1]
    det = du1 * dv2 - du2 * dv1
    inv = np.where(np.abs(det) > 1e-10, 1.0 / np.where(np.abs(det) > 1e-10, det, 1.0), 0.0)
    sdir = (e1 * dv2[:, None] - e2 * dv1[:, None]) * inv[:, None]
    tdir = (e2 * du1[:, None] - e1 * du2[:, None]) * inv[:, None]
    for ii in (i0, i1, i2):
        np.add.at(tan1, ii, sdir)
        np.add.at(tan2, ii, tdir)
    t = tan1 - nor * np.sum(nor * tan1, axis=1, keepdims=True)
    tl = np.linalg.norm(t, axis=1, keepdims=True)
    fb = np.cross(nor, np.where(np.abs(nor[:, 1:2]) < 0.9, np.array([[0.0, 1.0, 0.0]]), np.array([[1.0, 0.0, 0.0]])))
    fb /= np.maximum(np.linalg.norm(fb, axis=1, keepdims=True), 1e-12)
    t = np.where(tl > 1e-7, t / np.maximum(tl, 1e-7), fb)
    w = np.where(np.sum(np.cross(nor, t) * tan2, axis=1) < 0.0, -1.0, 1.0)
    return np.concatenate([t, w[:, None]], axis=1)


# ------------------------------------------------------------------ 41-BONE BIOMECHANICAL BOVINE RIG
def build_ox_skeleton():
    """41 xương chuẩn sinh cơ học bò Bos indicus:
    - Cột sống 6 đốt (pelvis -> lumbar -> thorax -> neck1 -> neck2 -> head) + jaw (hàm dưới nhai/thở).
    - Mô mềm đàn hồi: hump/hump_tip (u vai Zebu), belly (bụng/dạ cỏ pít-tông nội tạng), dewlap/dewlap_tip, ear L/R, tail1..4.
    - 4 chân giải phẫu 5 đốt chuẩn bò thật:
      Chân trước: F*0 (bả vai) -> F*1 (khuỷu) -> F*2 (gối trước) -> F*3 (khớp bàn/cổ chân) -> F*4 (móng chẻ đôi).
      Chân sau  : R*0 (háng)   -> R*1 (gối đùi) -> R*2 (kheo)     -> R*3 (khớp bàn sau)    -> R*4 (móng chẻ đôi).
    """
    bones = []
    def B(name, parent, pos):
        bones.append((name, parent, np.asarray(pos, dtype=np.float64)))
        return len(bones) - 1

    root = B("root", -1, (0.0, 0.0, 0.0))
    pelvis = B("pelvis", root, (0.0, 1.04, 0.44))
    lumbar = B("lumbar", pelvis, (0.0, 1.06, 0.14))
    belly = B("belly", lumbar, (0.0, 0.74, 0.04))
    thorax = B("thorax", lumbar, (0.0, 1.04, -0.34))
    neck1 = B("neck1", thorax, (0.0, 1.10, -0.64))
    neck2 = B("neck2", neck1, (0.0, 1.16, -0.84))
    head = B("head", neck2, (0.0, 1.19, -0.96))
    B("jaw", head, (0.0, 1.07, -1.03))
    ear_L = B("ear_L", head, (-0.112, 1.195, -0.920))
    B("ear_tip_L", ear_L, (-0.295, 1.065, -0.935))
    ear_R = B("ear_R", head, (0.112, 1.195, -0.920))
    B("ear_tip_R", ear_R, (0.295, 1.065, -0.935))
    dewlap = B("dewlap", neck1, (0.0, 0.80, -0.68))
    B("dewlap_tip", dewlap, (0.0, 0.56, -0.62))
    hump = B("hump", thorax, (0.0, 1.28, -0.43))
    B("hump_tip", hump, (0.0, 1.44, -0.39))
    tail1 = B("tail1", pelvis, (0.0, 1.14, 0.81))
    tail2 = B("tail2", tail1, (0.0, 0.82, 0.875))
    tail3 = B("tail3", tail2, (0.0, 0.50, 0.885))
    B("tail4", tail3, (0.0, 0.22, 0.895))

    # Chân trước 5 đốt: bả vai -> khuỷu -> gối trước -> khớp bàn (fetlock) -> khớp móng (coffin/hoof)
    for s, nm in ((-1.0, "L"), (1.0, "R")):
        x0 = s * 0.175
        x1 = s * 0.155
        f0 = B(f"F{nm}0", thorax, (x0, 1.06, -0.40))   # bả vai / điểm vai
        f1 = B(f"F{nm}1", f0, (x1, 0.72, -0.435))      # khuỷu (elbow)
        f2 = B(f"F{nm}2", f1, (x1, 0.415, -0.455))     # gối trước (carpus/knee)
        f3 = B(f"F{nm}3", f2, (x1, 0.132, -0.458))     # khớp bàn (fetlock/pastern)
        B(f"F{nm}4", f3, (x1, 0.052, -0.490))          # khớp móng (coffin/cloven hoof)

    # Chân sau 5 đốt: khớp háng -> khớp gối đùi (stifle) -> khớp kheo (hock) -> khớp bàn sau -> khớp móng
    for s, nm in ((-1.0, "L"), (1.0, "R")):
        x0 = s * 0.175
        x1 = s * 0.158
        r0 = B(f"R{nm}0", pelvis, (x0, 1.04, 0.48))    # khớp háng (hip)
        r1 = B(f"R{nm}1", r0, (x1, 0.70, 0.44))        # khớp gối đùi (stifle)
        r2 = B(f"R{nm}2", r1, (x1, 0.455, 0.685))      # khớp kheo (hock)
        r3 = B(f"R{nm}3", r2, (x1, 0.132, 0.635))      # khớp bàn sau (fetlock/pastern)
        B(f"R{nm}4", r3, (x1, 0.052, 0.602))           # khớp móng (coffin/cloven hoof)

    idx_map = {b[0]: i for i, b in enumerate(bones)}
    return bones, idx_map


def seg_dist(P, a, b):
    ba = b - a
    l2 = float(ba @ ba)
    if l2 < 1e-10:
        return np.linalg.norm(P - a, axis=1)
    t = np.clip(((P - a) @ ba) / l2, 0.0, 1.0)
    proj = a + t[:, None] * ba
    return np.linalg.norm(P - proj, axis=1)


def compute_ox_body_weights(pos, idx, bones, bid):
    """Trọng số xương giải phẫu siêu sạch cho 41 xương:
    - Cách ly hoàn toàn 4 chi (5 đốt mỗi chi), yếm, đuôi, bụng, u vai, hàm dưới và sọ.
    - Chuyển tiếp mượt thân <-> vai/hông (y=0.56..0.72) không còn đường gãy y=0.64.
    - Làm mượt Laplacian nội bộ riêng từng chuỗi 5 xương chân -> gối/kheo/khớp bàn/móng gập 65° siêu mềm không gấp nếp!
    """
    n = len(pos)
    nb = len(bones)
    bw = np.zeros((n, nb), dtype=np.float64)

    def bpos(nm): return bones[bid[nm]][2]

    segs = [
        (bid["pelvis"], (0, 1.03, 0.78), (0, 1.03, 0.28), 0.25, "core"),
        (bid["lumbar"], (0, 1.00, 0.28), (0, 1.00, -0.14), 0.26, "core"),
        (bid["belly"],  (0, 0.70, -0.12), (0, 0.72, 0.22), 0.16, "belly"),
        (bid["thorax"], (0, 1.02, -0.14), (0, 1.06, -0.58), 0.28, "core"),
        (bid["hump"],   (0, 1.32, -0.43), (0, 1.43, -0.39), 0.14, "hump"),
        (bid["neck1"],  (0, 1.10, -0.58), (0, 1.15, -0.82), 0.19, "core"),
        (bid["dewlap"], (0, 0.64, -0.58), (0, 0.88, -0.88), 0.11, "dewlap"),
        (bid["neck2"],  (0, 1.15, -0.82), (0, 1.18, -0.96), 0.15, "core"),
        (bid["head"],   (0, 1.19, -0.95), (0, 1.02, -1.24), 0.17, "core"),
        (bid["jaw"],    (0, 1.00, -1.03), (0, 0.94, -1.20), 0.068, "jaw"),
        (bid["tail1"],  bpos("tail1"), bpos("tail2"), 0.07, "tail"),
        (bid["tail2"],  bpos("tail2"), bpos("tail3"), 0.06, "tail"),
        (bid["tail3"],  bpos("tail3"), (0, 0.34, 0.89), 0.06, "tail"),
    ]
    for nm in ("L", "R"):
        f3p = bpos(f"F{nm}3"); f4p = bpos(f"F{nm}4")
        r3p = bpos(f"R{nm}3"); r4p = bpos(f"R{nm}4")
        segs += [
            (bid[f"F{nm}0"], bpos(f"F{nm}0"), bpos(f"F{nm}1"), 0.118, f"F{nm}"),
            (bid[f"F{nm}1"], bpos(f"F{nm}1"), bpos(f"F{nm}2"), 0.084, f"F{nm}"),
            (bid[f"F{nm}2"], bpos(f"F{nm}2"), f3p, 0.064, f"F{nm}"),
            (bid[f"F{nm}3"], f3p, (f3p[0], 0.068, f3p[2] - 0.022), 0.048, f"F{nm}"),
            (bid[f"F{nm}4"], (f4p[0], 0.056, f4p[2]), (f4p[0], 0.0, f4p[2] - 0.015), 0.046, f"F{nm}"),
            (bid[f"R{nm}0"], bpos(f"R{nm}0"), bpos(f"R{nm}1"), 0.138, f"R{nm}"),
            (bid[f"R{nm}1"], bpos(f"R{nm}1"), bpos(f"R{nm}2"), 0.094, f"R{nm}"),
            (bid[f"R{nm}2"], bpos(f"R{nm}2"), r3p, 0.066, f"R{nm}"),
            (bid[f"R{nm}3"], r3p, (r3p[0], 0.068, r3p[2] - 0.022), 0.048, f"R{nm}"),
            (bid[f"R{nm}4"], (r4p[0], 0.056, r4p[2]), (r4p[0], 0.0, r4p[2] - 0.015), 0.046, f"R{nm}"),
        ]

    x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
    is_tail = (z > 0.80) & (np.abs(x) < 0.088) & (y < 1.19)
    is_dewlap = (np.abs(x) < 0.075) & (z < -0.45) & (z > -0.96) & (y < 0.94)
    # Tách mềm vùng chân thấp (<0.56 cô lập 100%, 0.56..0.72 hòa trộn êm vào vai/hông!)
    is_leg_strict = (y < 0.56) & (~is_tail) & (~is_dewlap)
    is_leg_zone = (y < 0.72) & (~is_tail) & (~is_dewlap)
    is_FL = is_leg_strict & (z < 0.0) & (x < 0.0)
    is_FR = is_leg_strict & (z < 0.0) & (x >= 0.0)
    is_RL = is_leg_strict & (z >= 0.0) & (x < 0.0)
    is_RR = is_leg_strict & (z >= 0.0) & (x >= 0.0)
    core_leg_fade = np.clip((y - 0.56) / 0.16, 0.0, 1.0)

    for b_idx, pa, pb, rad, reg in segs:
        d = seg_dist(pos, np.asarray(pa, float), np.asarray(pb, float))
        sigma = rad * 0.54 + 0.032
        w = np.exp(-((d / sigma) ** 2))
        if reg == "FL":
            w = np.where((x > 0.005) | (z > 0.05) | is_tail | is_dewlap, 0.0, w)
        elif reg == "FR":
            w = np.where((x < -0.005) | (z > 0.05) | is_tail | is_dewlap, 0.0, w)
        elif reg == "RL":
            w = np.where((x > 0.005) | (z < -0.05) | is_tail, 0.0, w)
        elif reg == "RR":
            w = np.where((x < -0.005) | (z < -0.05) | is_tail, 0.0, w)
        elif reg == "tail":
            w = np.where(~is_tail & (z < 0.74), 0.0, w)
        elif reg == "dewlap":
            w = np.where((z > -0.44) | (y > 0.96) | (np.abs(x) > 0.10), 0.0, w)
        elif reg == "hump":
            hump_fade = np.clip((y - 1.24) / 0.14, 0.0, 1.0)
            w = np.where((z > -0.18) | (z < -0.60) | (np.abs(x) > 0.17), 0.0, w * hump_fade * 1.35)
        elif reg == "belly":
            # Chỉ bụng dưới/sườn mềm nhún pít-tông nội tạng & phập phồng thở, cách ly hoàn toàn 4 chân!
            belly_fade = np.clip((0.90 - y) / 0.18, 0.0, 1.0) * np.clip((y - 0.54) / 0.10, 0.0, 1.0)
            z_fade = np.clip((0.36 - z) / 0.14, 0.0, 1.0) * np.clip((z + 0.24) / 0.14, 0.0, 1.0)
            w = np.where(is_leg_strict | is_tail | is_dewlap | (np.abs(x) > 0.30), 0.0, w * belly_fade * z_fade * 1.15)
        elif reg == "jaw":
            # Chỉ vùng cằm/hàm dưới mềm (y < 1.045, z < -0.97) để nhai/thở gấp không làm méo mắt hay mũi trên!
            jaw_fade = np.clip((1.05 - y) / 0.08, 0.0, 1.0) * np.clip((-0.97 - z) / 0.06, 0.0, 1.0)
            w = np.where((np.abs(x) > 0.095) | (y > 1.055) | (z > -0.96), 0.0, w * jaw_fade * 0.85)
        elif reg == "core":
            w = np.where(is_tail, w * 0.015, np.where(is_leg_zone, w * core_leg_fade, w))
        bw[:, b_idx] += w

    for m_leg, b0 in ((is_FL, "FL"), (is_FR, "FR"), (is_RL, "RL"), (is_RR, "RR")):
        leg_cols = [bid[f"{b0}{k}"] for k in range(5)]
        other = [c for c in range(nb) if c not in leg_cols]
        bw[np.ix_(m_leg, other)] = 0.0

    # Vùng sọ trên/mắt/sừng (z < -0.96, y > 1.055): khóa sắc nét vào head; hàm dưới hòa trộn êm head <-> jaw!
    head_lock = (z < -0.96) & (y > 1.055)
    bw[head_lock] = 0.0
    bw[head_lock, bid["head"]] = 1.0
    jaw_zone = (z < -0.96) & (y <= 1.055) & (y > 0.88)
    jaw_other = [c for c in range(nb) if c not in (bid["head"], bid["jaw"])]
    bw[np.ix_(jaw_zone, jaw_other)] = 0.0
    bw[jaw_zone, bid["jaw"]] = np.minimum(bw[jaw_zone, bid["jaw"]], bw[jaw_zone, bid["head"]] * 1.45)

    s = bw.sum(axis=1, keepdims=True)
    empty = s[:, 0] < 1e-8
    bw[empty, bid["thorax"]] = 1.0
    bw /= np.maximum(bw.sum(axis=1, keepdims=True), 1e-8)

    # Xây đồ thị đỉnh-cạnh làm mượt Laplacian 2 tầng: (1) thân/vai/hông/cổ, (2) nội bộ từng chuỗi 5 đốt chân!
    e0 = np.concatenate([idx[:, 0], idx[:, 1], idx[:, 2]])
    e1 = np.concatenate([idx[:, 1], idx[:, 2], idx[:, 0]])
    deg = np.zeros(n, dtype=np.float64)
    np.add.at(deg, e0, 1.0)
    np.add.at(deg, e1, 1.0)
    deg = np.maximum(deg, 1.0)[:, None]

    # Tầng 1: làm mượt thân, vai, hông, cổ, bụng & hàm (pha mượt mềm từ y=0.50..0.64 -> không còn bước nhảy trọng số 0.48 tại y=0.56!)
    t1_blend = np.clip((y - 0.50) / 0.14, 0.0, 1.0)
    t1_blend = t1_blend * t1_blend * (3.0 - 2.0 * t1_blend)
    t1_alpha = np.where(head_lock | is_tail, 0.0, 0.45 * t1_blend)[:, None]
    for _ in range(4):
        acc = np.zeros_like(bw)
        np.add.at(acc, e0, bw[e1])
        np.add.at(acc, e1, bw[e0])
        bw = bw * (1.0 - t1_alpha) + (acc / deg) * t1_alpha
        bw /= np.maximum(bw.sum(axis=1, keepdims=True), 1e-8)

    # Cắt triệt để lem trọng số chéo giữa chân trái <-> chân phải (0 đỉnh lem chéo vùng ức & háng!)
    fl_cols = [bid[f"FL{k}"] for k in range(5)]
    fr_cols = [bid[f"FR{k}"] for k in range(5)]
    rl_cols = [bid[f"RL{k}"] for k in range(5)]
    rr_cols = [bid[f"RR{k}"] for k in range(5)]
    mid_fade_L = np.clip((-x - 0.012) / 0.036, 0.0, 1.0)
    mid_fade_R = np.clip((x - 0.012) / 0.036, 0.0, 1.0)
    for cols_L in (fl_cols, rl_cols):
        bw[:, cols_L] *= mid_fade_L[:, None]
    for cols_R in (fr_cols, rr_cols):
        bw[:, cols_R] *= mid_fade_R[:, None]
    # Bảo đảm không đỉnh chân nào bị lem lại thân bên dưới y=0.56
    for m_leg, b0 in ((is_FL, "FL"), (is_FR, "FR"), (is_RL, "RL"), (is_RR, "RR")):
        leg_cols = [bid[f"{b0}{k}"] for k in range(5)]
        other = [c for c in range(nb) if c not in leg_cols]
        bw[np.ix_(m_leg, other)] = 0.0
    bw /= np.maximum(bw.sum(axis=1, keepdims=True), 1e-8)

    # Tầng 2: làm mượt nội bộ RIÊNG TỪNG CHI 5 đốt (0..4) -> khuỷu, gối, kheo, khớp bàn & móng uốn mềm hoàn hảo không lem chéo!
    leg_defs = [
        ("FL", is_leg_zone & (z < 0.02) & (x < -0.012)),
        ("FR", is_leg_zone & (z < 0.02) & (x > 0.012)),
        ("RL", is_leg_zone & (z >= -0.02) & (x < -0.012)),
        ("RR", is_leg_zone & (z >= -0.02) & (x > 0.012)),
    ]
    for b0, m_zone in leg_defs:
        cols = [bid[f"{b0}{k}"] for k in range(5)]
        leg_sum = bw[:, cols].sum(axis=1, keepdims=True)
        sub = bw[:, cols].copy()
        for _ in range(5):
            acc_l = np.zeros_like(sub)
            np.add.at(acc_l, e0, sub[e1])
            np.add.at(acc_l, e1, sub[e0])
            sub_new = sub * 0.58 + (acc_l / deg) * 0.42
            sub[m_zone] = sub_new[m_zone]
        sub_sum = np.maximum(sub.sum(axis=1, keepdims=True), 1e-8)
        for ci, col_id in enumerate(cols):
            bw[m_zone, col_id] = (sub[m_zone, ci] / sub_sum[m_zone, 0]) * leg_sum[m_zone, 0]
        # Khóa phần da ống chân nằm TRONG lòng móng chẻ (y <= 0.050) hòa mượt vào 100% xương *4 qua dải 5.5 cm -> 0% lòi da & 0 bước nhảy trọng số!
        in_hoof = m_zone & (y < 0.105)
        if np.any(in_hoof):
            t_h4 = np.clip((0.105 - y[in_hoof]) / 0.055, 0.0, 1.0)
            t_h4 = t_h4 * t_h4 * (3.0 - 2.0 * t_h4)
            for ci, col_id in enumerate(cols):
                if ci < 4:
                    bw[in_hoof, col_id] *= (1.0 - t_h4)
                else:
                    bw[in_hoof, col_id] = bw[in_hoof, col_id] * (1.0 - t_h4) + t_h4 * leg_sum[in_hoof, 0]
        bw /= np.maximum(bw.sum(axis=1, keepdims=True), 1e-8)

    return bw


def pack_bone_weights(bw):
    top = np.argsort(-bw, axis=1)[:, :4]
    tw = np.take_along_axis(bw, top, axis=1)
    tw /= np.maximum(tw.sum(axis=1, keepdims=True), 1e-8)
    return top.astype(np.int32), tw.astype(np.float32)


# ------------------------------------------------------------------ ANATOMICAL BOS INDICUS BODY SDF v2
def build_ox_body_sdf():
    """Giải phẫu bò đua Bảy Núi (Bos indicus / Zebu Khmer) chuyên sâu v2:
    Thân lồng ngực sâu hình giọt nước, u vai cơ bắp nối liền bờ gáy, yếm cổ mỏng cong chữ S,
    đùi sau thống nhất nối gân kheo sắc nét, 4 chân rắn chắc chuẩn xương bò, đầu có diện khối rõ ràng!
    """
    P = []

    # ===== 1. THÂN, LỒNG NGỰC SÂU, U VAI CƠ BẮP, BỤNG THON, MÔNG DỐC ZEBU =====
    P += [
        # Lồng ngực sâu hình giọt nước (heart girth sâu ngang khuỷu y=0.67, đầy đặn sau vai!)
        E((0.0, 0.96, -0.32), (0.268, 0.315, 0.36), k=0.095),            # ngực trước rộng sâu
        E((0.0, 0.94,  0.00), (0.285, 0.295, 0.44), k=0.100),            # lồng xương sườn (barrel) nở đều mượt
        E((0.0, 0.82, -0.04), (0.250, 0.195, 0.38), k=0.090),            # đáy bụng/ngực liền mạch (không hóp gãy)
        E((0.0, 0.88,  0.22), (0.238, 0.220, 0.28), k=0.085),            # phần hông thon săn dần về sau
        # Ức bò (pectoral brisket) nhô tròn lực lưỡng giữa 2 chân trước
        E((0.0, 0.75, -0.49), (0.175, 0.145, 0.22), k=0.085),
        # Sống lưng & cơ thăn (longissimus dorsi) thẳng khỏe nối u vai -> mông
        C((0.0, 1.245, -0.34), (0.0, 1.215, 0.44), 0.135, 0.125, k=0.085),
        # U VAI (Zebu cervico-thoracic hump) — cơ bắp vuốt xuôi ra sau, hòa quyện liền vào cổ và bả vai!
        E((0.0, 1.32, -0.43), (0.142, 0.165, 0.230), k=0.088, rot=rot_x(20.0)),
        E((0.0, 1.385, -0.385), (0.102, 0.105, 0.148), k=0.068, rot=rot_x(28.0)),
        E((0.0, 1.255, -0.57), (0.148, 0.145, 0.185), k=0.082),          # gốc cổ cơ trapezius
        # Mông dốc kiểu bò u Zebu (sloping croup) + gốc đuôi
        E((0.0, 1.07, 0.46), (0.245, 0.240, 0.30), k=0.085),
        E((0.0, 1.09, 0.65), (0.195, 0.185, 0.21), k=0.072, rot=rot_x(-16.0)),
        C((0.0, 1.155, 0.62), (0.0, 1.138, 0.815), 0.080, 0.042, k=0.042), # đỉnh mông -> gốc đuôi (tailhead)
        # Nếp rốn bò đực (Zebu umbilical / preputial fold) mảnh gọn dưới bụng
        E((0.0, 0.695, 0.18), (0.024, 0.052, 0.135), k=0.036, rot=rot_x(-10.0)),
    ]

    # Hai bên thân đối xứng: bả vai hài hòa, hõm hông nhẹ, mốc xương hông/chậu tinh tế (KHÔNG cục lồi rời!)
    for s in (-1.0, 1.0):
        P += [
            # Bả vai (scapula + deltoid) áp sát lồng ngực, nghiêng 46° tới điểm vai
            E((s * 0.205, 1.06, -0.39), (0.072, 0.195, 0.155), k=0.068, rot=rot_x(-34.0)),
            C((s * 0.175, 1.22, -0.35), (s * 0.202, 0.93, -0.50), 0.062, 0.078, k=0.058), # sống bả vai -> điểm vai
            E((s * 0.198, 0.87, -0.42), (0.068, 0.125, 0.115), k=0.055, rot=rot_x(16.0)),  # triceps (sau cánh tay)
            E((s * 0.152, 0.78, -0.54), (0.078, 0.095, 0.110), k=0.052),                   # cơ ngực trước (pectoral)
            # Hõm hông tam giác (paralumbar fossa) lõm nhẹ tự nhiên ngay trước xương hông
            E((s * 0.258, 1.08, 0.24), (0.046, 0.068, 0.100), k=0.055, sub=True),
            # Mốc xương hông (hook bone) & xương chậu (pin bone) thanh gọn hòa vào khung chậu (hết u cục tròn!)
            E((s * 0.188, 1.168, 0.365), (0.048, 0.042, 0.082), k=0.056, rot=rot_y(-s * 14.0)),
            E((s * 0.106, 1.115, 0.775), (0.044, 0.042, 0.062), k=0.042),
            # Nếp da bẹn (flank fold) căng mượt từ đáy bụng tới khớp gối đùi (stifle)
            C((s * 0.185, 0.73, 0.18), (s * 0.178, 0.74, 0.42), 0.044, 0.052, k=0.052),
        ]

    # ===== 2. CỔ VẠM VỠ & YẾM RỦ MỎNG LIỀN MẠCH TỪ HẦU XUỐNG ỨC (KHÔNG HÕM HỌNG, KHÔNG CỤC ỨC!) =====
    P += [
        C((0.0, 1.07, -0.50), (0.0, 1.155, -0.87), 0.215, 0.138, k=0.078),                 # trục cổ chắc khỏe
        C((0.0, 1.25, -0.53), (0.0, 1.225, -0.90), 0.095, 0.064, k=0.058),                 # bờ gáy cơ splenius
        # Họng/dưới hàm nối mượt sang yếm cổ (xóa sạch khe hõm gãy dưới cằm!)
        C((0.0, 1.005, -0.98), (0.0, 0.905, -0.78), 0.075, 0.095, k=0.068),                # vùng hầu (throat latch) đầy tự nhiên
        # Yếm cổ mỏng rủ dọc từ dưới hầu xuôi mềm xuống ức giữa 2 chân trước
        C((0.0, 0.920, -0.92), (0.0, 0.720, -0.68), 0.022, 0.032, k=0.058),                # rìa trước yếm thẳng mềm
        E((0.0, 0.775, -0.73), (0.028, 0.148, 0.175), k=0.065, rot=rot_x(34.0)),           # dải yếm giữa cổ (gọn, không phồng cục!)
        E((0.0, 0.690, -0.56), (0.044, 0.095, 0.175), k=0.072, rot=rot_x(14.0)),           # phần ức giữa 2 chân trước
        E((0.0, 0.685, -0.36), (0.065, 0.080, 0.165), k=0.072),                            # vuốt mượt vào đáy lồng ngực
        # Cơ ức-đòn-chũm chạy xiên hai bên cổ
        C((-0.105, 0.93, -0.55), (-0.082, 1.09, -0.89), 0.078, 0.052, k=0.052),
        C(( 0.105, 0.93, -0.55), ( 0.082, 1.09, -0.89), 0.078, 0.052, k=0.052),
    ]

    # ===== 3. ĐẦU BÒ ĐIÊU KHẮC CHUẨN DIỆN KHỐI BOS INDICUS =====
    P += [
        # Hộp sọ rộng & đỉnh trán (poll) giữa 2 sừng
        E((0.0, 1.225, -0.955), (0.116, 0.084, 0.098), k=0.036),
        E((0.0, 1.262, -0.942), (0.084, 0.046, 0.056), k=0.024),                           # gờ chóp sọ (poll)
        # Diện trán phẳng hơi lõm nhẹ đặc trưng bò Zebu (tạo góc sọ sắc nét!)
        E((0.0, 1.228, -1.035), (0.068, 0.038, 0.030), k=0.018, sub=True),
        # Sống mũi hơi cong Roman nhẹ (Bos indicus profile) thon dần về mõm
        C((0.0, 1.188, -0.975), (0.0, 1.040, -1.178), 0.086, 0.060, k=0.028),
        C((0.0, 1.132, -0.998), (0.0, 1.005, -1.172), 0.094, 0.072, k=0.030),
        # Hàm dưới (mandible) gân guốc & cằm gọn vuông
        C((0.0, 1.045, -0.955), (0.0, 0.948, -1.168), 0.078, 0.054, k=0.024),
        E((0.0, 0.946, -1.196), (0.062, 0.038, 0.048), k=0.016),                           # cằm dưới (chin)
        # Mõm rộng vừa phải có gờ môi trên rõ ràng
        E((0.0, 0.998, -1.212), (0.084, 0.060, 0.050), k=0.018),
    ]
    for s in (-1.0, 1.0):
        P += [
            # Gờ mày (supraorbital ridge) nhô sắc che trên mắt đầy thần thái
            E((s * 0.098, 1.198, -1.010), (0.034, 0.021, 0.044), k=0.014, rot=rot_z(-s * 16.0)),
            # Gờ xương gò má (facial crest) & cơ cắn (masseter) rắn chắc
            E((s * 0.086, 1.084, -0.995), (0.054, 0.072, 0.078), k=0.026),
            C((s * 0.092, 1.142, -1.022), (s * 0.072, 1.058, -1.128), 0.024, 0.018, k=0.014),
            # Hõm thái dương (temporal fossa) & hõm má dưới xương gò má tạo diện khối thật
            E((s * 0.122, 1.224, -0.978), (0.026, 0.024, 0.030), k=0.014, sub=True),
            E((s * 0.086, 1.030, -1.115), (0.026, 0.022, 0.048), k=0.016, sub=True),
            # Gốc sừng (horn boss) mọc chắc từ góc sọ
            C((s * 0.070, 1.254, -0.942), (s * 0.104, 1.276, -0.942), 0.037, 0.028, k=0.014),
            # Khoét HỐC MẮT sâu + mí mắt trên/dưới bọc ôm sát nhãn cầu
            E((s * 0.105, 1.160, -1.022), (0.026, 0.021, 0.026), k=0.008, sub=True),
            E((s * 0.098, 1.177, -1.020), (0.025, 0.009, 0.025), k=0.006),                 # mí trên dày che nắng
            E((s * 0.098, 1.144, -1.022), (0.022, 0.008, 0.022), k=0.006),                 # mí dưới
            # Cánh mũi nở (alar rim) + khoét hốc lỗ mũi hình dấu phẩy rõ sâu!
            E((s * 0.062, 1.012, -1.236), (0.022, 0.018, 0.020), k=0.008),
            E((s * 0.046, 1.006, -1.258), (0.017, 0.014, 0.024), k=0.005, sub=True),
        ]
    P += [
        # Rãnh miệng ngang sắc nét tách môi trên - cằm dưới + nhân trung (philtrum)
        E((0.0, 0.956, -1.232), (0.068, 0.0055, 0.040), k=0.004, sub=True),
        E((0.0, 0.990, -1.262), (0.0055, 0.024, 0.012), k=0.004, sub=True),
    ]

    # ===== 4. BỐN CHÂN RẮN CHẮC ĐÚNG TỈ LỆ BÒ ĐUA (KHÔNG QUE TĂM!) =====
    for s in (-1.0, 1.0):
        # --- Chân trước (thẳng trục với F0..F3!) ---
        x0 = s * 0.175
        x1 = s * 0.155
        P += [
            C((x0, 1.06, -0.40), (x1, 0.72, -0.435), 0.125, 0.082, k=0.052),               # cánh tay trên (humerus) lực lưỡng
            E((x1, 0.72, -0.388), (0.048, 0.052, 0.056), k=0.024),                         # mỏm khuỷu (olecranon)
            C((x1, 0.73, -0.435), (x1, 0.42, -0.455), 0.084, 0.044, k=0.028),              # cẳng trước bắp trên nở, thuôn chắc
            E((x1, 0.415, -0.455), (0.044, 0.047, 0.045), k=0.018),                        # khớp gối trước (carpus) xương rộng
            E((x1, 0.415, -0.416), (0.025, 0.032, 0.025), k=0.014),                        # xương phụ sau gối (accessory carpal)
            # Xương ống chân (metacarpal) chắc khỏe + gân gập sau rõ rãnh
            C((x1, 0.41, -0.457), (x1, 0.135, -0.460), 0.033, 0.029, k=0.013),
            C((x1, 0.39, -0.428), (x1, 0.142, -0.436), 0.020, 0.019, k=0.010),             # gân gập sau (flexor tendon)
            E((x1, 0.132, -0.456), (0.038, 0.038, 0.040), k=0.014),                        # khớp bàn (fetlock)
            C((x1, 0.132, -0.458), (x1, 0.056, -0.495), 0.032, 0.039, k=0.012),            # cổ móng nghiêng (pastern) nở vào vành móng
        ]

        # --- Chân sau (đùi thống nhất thuôn đẹp, KHÔNG cục thừa sau mông, gân kheo sắc nét!) ---
        xh = s * 0.175
        xr = s * 0.158
        P += [
            # Khối đùi thống nhất: gluteus -> biceps femoris -> semitendinosus chảy liền từ mông xuống gối đùi & gân kheo
            C((xh, 1.05, 0.48), (xr, 0.70, 0.44), 0.152, 0.095, k=0.068),                  # khối đùi chính
            C((s * 0.148, 1.06, 0.63), (xr, 0.72, 0.56), 0.118, 0.072, k=0.064),           # cơ sau đùi thuôn liền mông (KHÔNG treo bóng!)
            E((xr, 0.71, 0.405), (0.064, 0.074, 0.068), k=0.036),                          # khớp gối đùi (stifle)
            # Cẳng sau (tibia) xiên chắc chắn ra khớp kheo + gân kheo (Achilles) sắc gọn
            C((xr, 0.70, 0.44), (xr, 0.46, 0.675), 0.086, 0.048, k=0.030),                 # bắp cẳng sau (gaskin)
            C((xr, 0.74, 0.585), (xr, 0.465, 0.712), 0.027, 0.022, k=0.015),               # dây gân Achilles căng nổi
            # Hõm nhẹ 2 bên màng gân kheo (vừa phải, không khoét thủng)
            E((s * 0.200, 0.57, 0.625), (0.020, 0.065, 0.026), k=0.016, sub=True),
            E((s * 0.116, 0.57, 0.625), (0.020, 0.065, 0.026), k=0.016, sub=True),
            # Khớp kheo (calcaneus / hock) góc cạnh chắc chắn
            E((xr, 0.468, 0.715), (0.033, 0.048, 0.040), k=0.014),
            E((xr, 0.455, 0.678), (0.042, 0.048, 0.044), k=0.016),
            # Ống chân sau chắc khỏe + gân gập sau
            C((xr, 0.455, 0.676), (xr, 0.135, 0.636), 0.035, 0.030, k=0.013),
            C((xr, 0.445, 0.702), (xr, 0.145, 0.658), 0.020, 0.019, k=0.010),
            E((xr, 0.132, 0.638), (0.038, 0.038, 0.040), k=0.014),                         # fetlock sau
            C((xr, 0.132, 0.635), (xr, 0.056, 0.598), 0.032, 0.039, k=0.012),              # pastern sau nở vào vành móng
        ]

    # ===== 5. ĐUÔI THON CONG TỰ NHIÊN ÔM MÔNG (CHÙM LÔNG 28 THẺ TẠO RIÊNG) =====
    P += [
        C((0.0, 1.138, 0.81), (0.0, 0.82, 0.875), 0.034, 0.021, k=0.022),
        C((0.0, 0.82, 0.875), (0.0, 0.49, 0.885), 0.021, 0.014, k=0.012),
    ]
    return P


def sculpt_micro_anatomy(pos, nor):
    """Điêu khắc vi giải phẫu trực tiếp lên đỉnh lưới (vượt giới hạn độ mịn voxel):
    - Nếp gấp da cổ & yếm rủ nghiêng tự nhiên (đặc trưng Bos indicus / Brahman)
    - Gợn xương sườn dịu trên thành ngực bò đua thể thao
    - Đường tĩnh mạch nông (athletic lateral thoracic / abdominal vein) dọc hông bụng & cánh tay
    - Rãnh phân nhóm cơ tinh tế ở vai (deltoid/triceps) & đùi (biceps femoris/semitendinosus)
    """
    x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
    ax = np.abs(x)
    disp = np.zeros(len(pos), dtype=np.float64)

    # 1) Nếp gấp da cổ & yếm Zebu (chạy chéo xuống-sau, mềm mại hữu cơ ở 2 bên cổ & rìa yếm)
    neck_mask = (
        np.exp(-(((z + 0.68) / 0.21) ** 2))
        * np.clip((1.16 - y) / 0.24, 0.0, 1.0)
        * np.clip((y - 0.52) / 0.14, 0.0, 1.0)
        * np.clip((0.20 - ax) / 0.09, 0.0, 1.0)
    )
    # Tọa độ pha chéo theo hướng da chảy của cổ bò Zebu
    fold_phase = (z * 0.85 - y * 0.52) * 58.0 + np.sin(y * 14.0 + ax * 12.0) * 0.65
    neck_folds = (np.sin(fold_phase) * 0.65 + 0.35 * np.sin(fold_phase * 2.0 + 0.8)) * 0.0042 * neck_mask
    disp += neck_folds

    # 2) Gợn xương sườn cực dịu (chỉ thoáng thấy 2-3 xương sườn cuối kiểu bò đua tuyển chọn săn khỏe, KHÔNG gầy sọc!)
    rib_mask = (
        np.exp(-(((z - 0.04) / 0.16) ** 2))
        * np.exp(-(((y - 0.95) / 0.13) ** 2))
        * np.clip((ax - 0.21) / 0.06, 0.0, 1.0)
        * np.clip(np.abs(nor[:, 0]) - 0.55, 0.0, 0.45) / 0.45
    )
    rib_phase = (z * 0.90 + y * 0.42) * 68.0
    disp += np.sin(rib_phase) * 0.00075 * rib_mask

    # 3) Rãnh phân cơ vai (triceps/deltoid) & cơ đùi (biceps femoris vs semitendinosus) tinh tế
    sh_groove = (
        np.exp(-(((z + 0.40 - (y - 0.92) * 0.35) / 0.032) ** 2))
        * np.exp(-(((y - 0.95) / 0.13) ** 2))
        * np.clip((ax - 0.17) / 0.05, 0.0, 1.0)
    )
    disp -= 0.0034 * sh_groove

    th_groove = (
        np.exp(-(((z - 0.56 + (y - 0.88) * 0.15) / 0.034) ** 2))
        * np.exp(-(((y - 0.88) / 0.16) ** 2))
        * np.clip((ax - 0.15) / 0.05, 0.0, 1.0)
    )
    disp -= 0.0036 * th_groove

    # 4) Tĩnh mạch nông chạy dọc bụng dưới -> sau vai (subtle athletic subcutaneous vein)
    vein_y = 0.77 + 0.032 * np.sin(z * 11.0) + 0.045 * np.clip((z + 0.25) / 0.45, 0.0, 1.0)
    vein_mask = (
        np.exp(-(((y - vein_y) / 0.012) ** 2))
        * np.clip((z + 0.30) / 0.08, 0.0, 1.0)
        * np.clip((0.20 - z) / 0.08, 0.0, 1.0)
        * np.clip((ax - 0.19) / 0.06, 0.0, 1.0)
    )
    disp += 0.0014 * vein_mask

    return pos + nor * disp[:, None]


def voxelize_body(prims, h=0.0148):
    los, his = zip(*[prim_bbox(p) for p in prims])
    lo = np.min(los, 0) - 3 * h - 0.02
    hi = np.max(his, 0) + 3 * h + 0.02
    n = (np.ceil((hi - lo) / h) + 1).astype(int)
    log(f"Lưới SDF thân bò: {n[0]}x{n[1]}x{n[2]} (h={h*1000:.1f}mm)")
    xs = [lo[i] + h * np.arange(n[i]) for i in range(3)]
    F = np.full(n, 1.0, dtype=np.float32)
    for p in prims:
        plo, phi = prim_bbox(p)
        m = p["k"] + 3 * h
        i0 = np.clip(np.floor((plo - m - lo) / h).astype(int), 0, n - 1)
        i1 = np.clip(np.ceil((phi + m - lo) / h).astype(int) + 1, 1, n)
        X, Y, Z = np.meshgrid(xs[0][i0[0]:i1[0]], xs[1][i0[1]:i1[1]], xs[2][i0[2]:i1[2]], indexing="ij")
        d = prim_sd(p, np.stack([X, Y, Z], -1)).astype(np.float32)
        sl = tuple(slice(i0[i], i1[i]) for i in range(3))
        F[sl] = smax(F[sl], -d, p["k"]) if p["sub"] else smin(F[sl], d, p["k"])

    verts, faces, _, _ = marching_cubes(F, 0.0, spacing=(h, h, h))
    pos = verts + lo
    idx = faces.astype(np.int32)

    # Làm mượt Taubin 3 vòng: xóa sạch răng cưa marching cubes mà vẫn giữ nguyên thể tích & góc xương!
    pos = taubin_smooth(pos, idx, iters=3, lam=0.45, mu=-0.47)

    # Pháp tuyến chuẩn từ gradient SDF để định hướng mặt tam giác
    e = h * 0.5
    g = np.zeros_like(pos)
    for ax in range(3):
        o = np.zeros(3); o[ax] = e
        g[:, ax] = eval_field_fast(prims, pos + o) - eval_field_fast(prims, pos - o)
    nor = g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-12)
    idx = orient_godot(pos, idx, nor)
    nor = compute_normals(pos, idx)

    # Khắc vi giải phẫu (nếp da cổ/yếm, sườn dịu, rãnh cơ, tĩnh mạch nông) rồi tính lại pháp tuyến & curvature
    pos = sculpt_micro_anatomy(pos, nor)
    nor = compute_normals(pos, idx)
    curv = compute_vertex_curvature(pos, nor, idx, iters=2)

    # Tính SDF Ambient Occlusion thật (5 bán kính dọc pháp tuyến!)
    ao = np.ones(len(pos), dtype=np.float64)
    for r_step, w_ao in ((0.03, 0.25), (0.07, 0.25), (0.14, 0.22), (0.26, 0.16), (0.44, 0.10)):
        d_sdf = eval_field_fast(prims, pos + nor * r_step)
        occ = np.clip((r_step - d_sdf) / r_step, 0.0, 1.0)
        ao -= occ * w_ao
    ao = np.clip(ao, 0.22, 1.0)
    return pos, nor, idx, ao, curv


# ------------------------------------------------------------------ PARAMETRIC HIGH-DETAIL PARTS
def swept_tube(pts, rads, segs=12, ring_amp=0.0, ring_freq=0.0, ring_decay=1.35, ellipse_ratio=1.0, uv_v_scale=1.0, cap_end=False):
    """Quét ống tiết diện elip dọc đường cong 3D pts [M, 3], trả về (pos, uv, idx)."""
    pts = np.asarray(pts, dtype=np.float64)
    rads = np.asarray(rads, dtype=np.float64)
    M = len(pts)
    tans = np.zeros_like(pts)
    tans[0] = pts[1] - pts[0]
    tans[-1] = pts[-1] - pts[-2]
    tans[1:-1] = pts[2:] - pts[:-2]
    tans /= np.maximum(np.linalg.norm(tans, axis=1, keepdims=True), 1e-12)

    ref = np.array([0.0, 1.0, 0.0]) if abs(tans[0, 1]) < 0.85 else np.array([1.0, 0.0, 0.0])
    n0 = np.cross(tans[0], ref); n0 /= max(np.linalg.norm(n0), 1e-12)
    b0 = np.cross(tans[0], n0)
    ns, bs = [n0], [b0]
    for i in range(1, M):
        v = np.cross(tans[i - 1], tans[i])
        s = np.linalg.norm(v)
        if s > 1e-8:
            ax = v / s
            ang = math.atan2(s, float(np.clip(tans[i - 1] @ tans[i], -1.0, 1.0)))
            c, sn = math.cos(ang), math.sin(ang)
            n_cur = ns[-1] * c + np.cross(ax, ns[-1]) * sn + ax * float(ax @ ns[-1]) * (1.0 - c)
        else:
            n_cur = ns[-1]
        n_cur = n_cur - tans[i] * float(n_cur @ tans[i])
        n_cur /= max(np.linalg.norm(n_cur), 1e-12)
        ns.append(n_cur)
        bs.append(np.cross(tans[i], n_cur))

    pos, uv, idx = [], [], []
    for i in range(M):
        t = i / max(M - 1, 1)
        r = rads[i]
        if ring_amp > 0.0:
            env = max(0.0, 1.0 - t * ring_decay) ** 1.4
            r = r * (1.0 + ring_amp * (0.65 * math.sin(t * ring_freq) + 0.35 * math.sin(t * ring_freq * 1.7 + 0.9)) * env)
        for j in range(segs + 1):
            u = j / segs
            ang = u * 2.0 * math.pi
            p = pts[i] + ns[i] * (math.cos(ang) * r) + bs[i] * (math.sin(ang) * r * ellipse_ratio)
            pos.append(p)
            uv.append((u, t * uv_v_scale))
    stride = segs + 1
    for i in range(M - 1):
        for j in range(segs):
            a = i * stride + j
            b = a + 1
            c = a + stride
            d = c + 1
            idx.append((a, b, c))
            idx.append((b, d, c))
    if cap_end:
        tip_i = len(pos)
        pos.append(pts[-1] + tans[-1] * rads[-1] * 0.55)
        uv.append((0.5, uv_v_scale))
        base = (M - 1) * stride
        for j in range(segs):
            idx.append((base + j, base + j + 1, tip_i))
    pos = np.asarray(pos, dtype=np.float64)
    uv = np.asarray(uv, dtype=np.float64)
    idx = np.asarray(idx, dtype=np.int32)
    c0 = pts[M // 2]
    tmid = idx[len(idx) // 2]
    pa, pb, pc = pos[tmid[0]], pos[tmid[1]], pos[tmid[2]]
    fn = np.cross(pc - pa, pb - pa)
    if float(fn @ (((pa + pb + pc) / 3.0) - c0)) < 0:
        idx[:, [1, 2]] = idx[:, [2, 1]]
    return pos, uv, idx


def build_tulip_ears(bones, bid):
    """Dựng cặp tai bò u Zebu hình lá tulip thanh thoát: đặt đúng sau gốc sừng,
    vành sụn hơi cuộn mép (helix), lòng tai lõm hồng ấm SSS cao, chóp tai viền sẫm tự nhiên."""
    nb = len(bones)
    pos_all, uv_all, idx_all, col_all, bw_all = [], [], [], [], []
    off = 0
    for s, side in ((-1.0, "L"), (1.0, "R")):
        eb = bid[f"ear_{side}"]
        hb = bid["head"]
        root = bones[eb][2]
        U, V = 16, 14
        pos, uv, col, bw = [], [], [], []
        for vi in range(V + 1):
            t = vi / V
            # Dáng lá tai bò Zebu/Brahman duyên dáng (hẹp ở cuống, nở giữa, vuốt mềm cụp xuống)
            width = 0.017 + 0.056 * math.sin(math.pi * (t ** 0.70)) * (1.0 - 0.14 * t)
            thick = 0.0075 * (1.0 - 0.62 * t) + 0.0022
            cx = root[0] + s * (0.185 * (t ** 0.92))
            cy = root[1] - 0.118 * (t ** 1.35) - 0.014 * math.sin(t * math.pi)
            cz = root[2] - 0.025 * t + 0.018 * (t * t)
            cup = 0.024 * math.sin(math.pi * t)
            w_ear = float(np.clip(t * 2.1, 0.0, 1.0))
            for ui in range(U + 1):
                phi = (ui / U) * 2.0 * math.pi
                ly = math.cos(phi) * width
                is_inner = 1.0 if math.sin(phi) < 0 else 0.0
                # Cuộn rõ vành sụn mép tai (helix) + 3 gờ sụn tỏa dọc lòng tai (antihelix — hết cảm giác phẳng trơn như sáp!)
                rim_curl = 0.0075 * (abs(math.cos(phi)) ** 2.6) * math.sin(math.pi * t)
                # 3 nếp sụn nổi dọc từ gốc tai ra 75% chiều dài lòng tai
                c_pos = math.cos(phi)  # -1 mép dưới .. +1 mép trên
                anti_ribs = (
                    math.exp(-((c_pos - 0.00) / 0.16) ** 2) * 0.0042
                    + math.exp(-((c_pos - 0.42) / 0.15) ** 2) * 0.0032
                    + math.exp(-((c_pos + 0.42) / 0.15) ** 2) * 0.0032
                ) * is_inner * math.sin(math.pi * (t ** 0.75)) * (1.0 - 0.35 * t)
                lz = math.sin(phi) * thick + cup * (c_pos ** 2) - rim_curl + anti_ribs
                p = np.array([cx, cy + ly * 0.76, cz + lz - ly * 0.22])
                pos.append(p)
                # Tăng mật độ UV lên 1.5x để vi sợi lông & da tai hiện nét rõ khi soi cận cảnh
                uv.append((ui / U * 1.35, t * 1.75))
                # COLOR = [AO, pigment(lòng tai có bóng hốc & gờ sụn, vành tai + chóp sẫm melanin!), sss_thin, curvature]
                ao_hollow = 0.42 + 0.34 * (1.0 - math.sin(math.pi * t)) + 0.22 * (anti_ribs / 0.0045)
                ao_e = float(np.clip(ao_hollow, 0.35, 0.92)) if is_inner else 0.96
                rim_dark = 0.48 * (abs(c_pos) ** 2.0) + 0.44 * (t ** 1.5)
                # Giảm vùng hồng trơn quá rộng: chỉ hốc giữa tai hơi ấm hồng, mép & rìa lòng tai pha màu lông tự nhiên
                pig_e = float(np.clip(0.18 + 0.32 * (abs(c_pos) ** 1.4) + 0.24 * t, 0.14, 0.82)) if is_inner else float(np.clip(0.56 + rim_dark, 0.46, 0.98))
                sss_e = 0.88 * (0.40 + 0.60 * t) * (1.0 - 0.35 * abs(c_pos)) if is_inner else 0.56 * (0.4 + 0.6 * t)
                curv_e = 0.78 if abs(c_pos) > 0.72 else (0.34 + 0.42 * (anti_ribs / 0.0045) if is_inner else 0.58)
                col.append((ao_e, pig_e, sss_e, curv_e))
                wvec = np.zeros(nb)
                wvec[hb] = 1.0 - w_ear
                wvec[eb] = w_ear
                bw.append(wvec)
        idx = []
        st = U + 1
        for vi in range(V):
            for ui in range(U):
                a = vi * st + ui; b = a + 1; c = a + st; d = c + 1
                idx.extend([(a, b, c), (b, d, c)])
        pos = np.asarray(pos); idx = np.asarray(idx, dtype=np.int32)
        mid_c = root + np.array([s * 0.08, -0.05, -0.01])
        tm = idx[len(idx) // 2]
        fn = np.cross(pos[tm[2]] - pos[tm[0]], pos[tm[1]] - pos[tm[0]])
        if float(fn @ (pos[tm[0]] - mid_c)) < 0:
            idx[:, [1, 2]] = idx[:, [2, 1]]
        pos_all.append(pos); uv_all.append(np.asarray(uv)); idx_all.append(idx + off)
        col_all.append(np.asarray(col)); bw_all.append(np.asarray(bw))
        off += len(pos)
    return (
        np.concatenate(pos_all), np.concatenate(uv_all), np.concatenate(idx_all),
        np.concatenate(col_all), np.concatenate(bw_all),
    )


def build_cloven_claw(fx, fz, claw_s, is_hind):
    """Dựng 1 móng chẻ bò hình nêm chuẩn giải phẫu:
    - Mặt đế phẳng chạm y=0.0, vách trước nghiêng 52°, mặt trong (interdigital) phẳng vát tạo khe chẻ V 7mm,
      mặt ngoài bo tròn tự nhiên, gót móng thấp chắc chắn.
    """
    M = 9
    S = 14
    pos, uv, idx = [], [], []
    # Chiều dài trước-sau & rộng của mỗi nửa móng (móng trước to hơn móng sau nhẹ)
    len_z = 0.088 if not is_hind else 0.084
    w_out = 0.025 if not is_hind else 0.0235
    w_in = 0.0135
    h_front = 0.070
    h_heel = 0.044
    cx_base = fx + claw_s * 0.0175

    for i in range(M):
        t = i / (M - 1)  # 0 = vành móng trên (coronary band), 1 = đế móng chạm đất (y=0)
        # Móng mở rộng dần xuống đế & hơi chúi về mũi (-Z)
        spread = 1.0 + 0.24 * (t ** 0.85)
        z_front = fz - 0.018 - 0.038 * t
        z_back = fz + 0.036 + 0.008 * t
        z_mid = 0.5 * (z_front + z_back)
        rz = 0.5 * (z_back - z_front) * (0.88 + 0.12 * spread)
        y_f = h_front * (1.0 - t)
        y_b = h_heel * (1.0 - t)
        # Khe chẻ V mở nhẹ ở mũi móng (t lớn + phía trước)
        x_shift = claw_s * (0.0025 * t)
        for j in range(S + 1):
            u = j / S
            ang = u * 2.0 * math.pi  # 0 = phía mũi (-Z), pi = phía gót (+Z)
            cz_l = -math.cos(ang)  # -1 mũi, +1 gót
            sx_l = math.sin(ang)   # dương = ngoài nếu claw_s > 0
            # Chuyển sang chiều ngoài (abaxial) vs trong (axial/khe chẻ)
            is_outer = (sx_l * claw_s) >= 0.0
            rx = (w_out if is_outer else w_in) * spread
            # Mặt trong phẳng vát tạo khe chẻ rõ ràng; mũi móng hơi thuôn nhọn tự nhiên
            taper_toe = 0.62 + 0.38 * (0.5 + 0.5 * cz_l)
            px = cx_base + x_shift + sx_l * rx * (1.0 if is_outer else 0.78) * taper_toe
            pz = z_mid + cz_l * rz
            # Độ cao vành móng cao ở mũi, dốc thấp dần về gót móng
            w_back = 0.5 + 0.5 * cz_l
            py = max(0.0, y_f * (1.0 - w_back) + y_b * w_back)
            pos.append((px, py, pz))
            uv.append((u * 1.2, t))
    stride = S + 1
    for i in range(M - 1):
        for j in range(S):
            a = i * stride + j; b = a + 1; c = a + stride; d = c + 1
            idx.extend([(a, b, c), (b, d, c)])
    # Đóng kín mặt đế móng ở y = 0
    sole_ctr = len(pos)
    base = (M - 1) * stride
    sole_pts = np.asarray(pos[base:base + S])
    pos.append(tuple(sole_pts.mean(axis=0)))
    uv.append((0.5, 1.0))
    for j in range(S):
        idx.append((base + j, base + j + 1, sole_ctr))
    # Đóng nắp trên (nằm chìm bên trong cổ móng)
    top_ctr = len(pos)
    top_pts = np.asarray(pos[0:S])
    pos.append(tuple(top_pts.mean(axis=0)))
    uv.append((0.5, 0.0))
    for j in range(S):
        idx.append((top_ctr, j + 1, j))

    pos = np.asarray(pos, dtype=np.float64)
    uv = np.asarray(uv, dtype=np.float64)
    idx = np.asarray(idx, dtype=np.int32)
    center = pos.mean(axis=0)
    tm = idx[len(idx) // 3]
    fn = np.cross(pos[tm[2]] - pos[tm[0]], pos[tm[1]] - pos[tm[0]])
    if float(fn @ (((pos[tm[0]] + pos[tm[1]] + pos[tm[2]]) / 3.0) - center)) < 0:
        idx[:, [1, 2]] = idx[:, [2, 1]]
    return pos, uv, idx


def build_horns_and_hooves(bones, bid):
    """Surface 1: Cặp sừng lyre hữu cơ (gờ tăng trưởng tinh tế chỉ 40% gốc) + 4 bộ móng chẻ đôi hình nêm."""
    nb = len(bones)
    ps, uvs, idxs, cols, bws = [], [], [], [], []
    off = 0

    def add_part(p, u, ix, b_id, col_rgba):
        nonlocal off
        ps.append(p); uvs.append(u); idxs.append(ix + off)
        cols.append(np.tile([col_rgba], (len(p), 1)))
        bw = np.zeros((len(p), nb), dtype=np.float64)
        bw[:, b_id] = 1.0
        bws.append(bw)
        off += len(p)

    # 1) Cặp sừng cong lyre khỏe khoắn kiểu bò đua Bảy Núi (vòng gờ nhẹ tự nhiên chỉ ở đoạn gốc!)
    for s in (-1.0, 1.0):
        pts, rads = [], []
        M = 26
        for i in range(M):
            t = i / (M - 1)
            x = s * (0.072 + 0.215 * math.sin(t * math.pi * 0.70) - 0.028 * (t ** 2.1))
            y = 1.254 + 0.038 * t + 0.218 * (t ** 1.62)
            z = -0.944 + 0.028 * math.sin(t * math.pi) - 0.088 * (t ** 1.75)
            r = 0.037 * ((1.0 - t) ** 0.70) + 0.0036
            # Vành chuyển tiếp gốc sừng (coronet cuff) hơi nở nhẹ ôm chân sừng tự nhiên
            if t < 0.08:
                r *= (1.0 + 0.10 * math.sin((t / 0.08) * math.pi))
            pts.append((x, y, z))
            rads.append(r)
        p, u, ix = swept_tube(
            pts, rads, segs=16,
            ring_amp=0.022, ring_freq=40.0, ring_decay=2.2,
            ellipse_ratio=0.86, uv_v_scale=1.0, cap_end=True,
        )
        # col.a = 0.0 -> shader nhận diện SỪNG
        add_part(p, u, ix, bid["head"], (1.0, 1.0, 1.0, 0.0))

    # 2) Bốn bộ MÓNG CHẺ ĐÔI gắn khớp móng (*4) + Móng huyền gắn khớp bàn (*3) đúng giải phẫu thật!
    feet = [
        ("FL", -0.155, -0.495, False),
        ("FR",  0.155, -0.495, False),
        ("RL", -0.158,  0.598, True),
        ("RR",  0.158,  0.598, True),
    ]
    for leg_nm, fx, fz, is_hind in feet:
        fb_hoof = bid[f"{leg_nm}4"]
        fb_fet = bid[f"{leg_nm}3"]
        for claw_s in (-1.0, 1.0):
            p, u, ix = build_cloven_claw(fx, fz, claw_s, is_hind)
            # col.a = 1.0 -> shader nhận diện MÓNG (dùng bo_mong_nor dọc thớ, KHÔNG vòng sừng!)
            add_part(p, u, ix, fb_hoof, (0.13, 0.115, 0.10, 1.0))

            # Móng huyền (dewclaw) bám khớp bàn (*3) phía trên khớp móng (*4) -> uốn tự nhiên khi móng chạm bùn!
            dc_z = (fz + 0.052) if not is_hind else (fz + 0.056)
            dc_pts = [
                (fx + claw_s * 0.022, 0.118, dc_z),
                (fx + claw_s * 0.023, 0.100, dc_z + 0.010),
                (fx + claw_s * 0.022, 0.084, dc_z + 0.007),
            ]
            dp, du, dix = swept_tube(dc_pts, [0.0085, 0.0068, 0.0032], segs=7, cap_end=True)
            add_part(dp, du, dix, fb_fet, (0.15, 0.135, 0.12, 1.0))

    return np.concatenate(ps), np.concatenate(uvs), np.concatenate(idxs), np.concatenate(cols), np.concatenate(bws)


def build_eyes_and_muzzle(bones, bid):
    """Surface 2 (Nhãn cầu ướt có đồng tử ngang) & Surface 3 (Mõm cobblestone ướt liền mạch lông-da)."""
    nb = len(bones)
    hb = bid["head"]

    # --- Nhãn cầu high-res đặt sâu 3mm trong hốc mắt dưới gờ mày đầy thần thái ---
    ep, euv, eidx = [], [], []
    off = 0
    for s in (-1.0, 1.0):
        c = np.array([s * 0.1008, 1.159, -1.022])
        r = 0.0228
        fwd = np.array([s * 0.78, 0.01, -0.625]); fwd /= np.linalg.norm(fwd)
        up = np.array([0.0, 1.0, 0.0])
        rt = np.cross(up, fwd); rt /= np.linalg.norm(rt)
        up = np.cross(fwd, rt)
        R, S = 12, 18
        pts, uvs, idx = [], [], []
        for ri in range(R + 1):
            th = 0.018 + (ri / R) * (math.pi - 0.036)
            for si in range(S + 1):
                ph = (si / S) * 2.0 * math.pi
                d = fwd * math.cos(th) + (rt * math.cos(ph) + up * math.sin(ph)) * math.sin(th)
                pts.append(c + d * r)
                rad_uv = th / math.pi
                uvs.append((0.5 + math.cos(ph) * rad_uv, 0.5 + math.sin(ph) * rad_uv))
        st = S + 1
        for ri in range(R):
            for si in range(S):
                a = ri * st + si; b = a + 1; cc = a + st; dd = cc + 1
                idx.extend([(a, cc, b), (b, cc, dd)])
        pts = np.asarray(pts); idx = np.asarray(idx, dtype=np.int32)
        tm = idx[len(idx) // 3]
        if float(np.cross(pts[tm[2]] - pts[tm[0]], pts[tm[1]] - pts[tm[0]]) @ (pts[tm[0]] - c)) < 0:
            idx[:, [1, 2]] = idx[:, [2, 1]]
        ep.append(pts); euv.append(np.asarray(uvs)); eidx.append(idx + off)
        off += len(pts)
    eye_p = np.concatenate(ep); eye_uv = np.concatenate(euv); eye_idx = np.concatenate(eidx)
    eye_bw = np.zeros((len(eye_p), nb)); eye_bw[:, hb] = 1.0

    # --- Mõm ướt ôm sát đầu mũi & khoét 2 hốc lỗ mũi tối sâu + biên lông mềm (COLOR.a)! ---
    mp, muv, mcol, midx = [], [], [], []
    U, V = 22, 14
    c_m = np.array([0.0, 0.997, -1.211])
    for vi in range(V + 1):
        v = vi / V
        lat = -0.482 * math.pi + v * 0.942 * math.pi
        for ui in range(U + 1):
            u = ui / U
            lon = -0.54 * math.pi + u * 1.08 * math.pi
            dx = math.sin(lon) * math.cos(lat)
            dy = math.sin(lat)
            dz = -math.cos(lon) * math.cos(lat)
            px = c_m[0] + dx * 0.0865
            py = c_m[1] + dy * 0.0615
            pz = c_m[2] + dz * 0.0525
            # Rãnh nhân trung giữa mõm
            philtrum = math.exp(-((px / 0.011) ** 2)) * max(0.0, 1.0 - abs(py - 0.992) / 0.036)
            pz += 0.0055 * philtrum
            # 2 hốc lỗ mũi hình dấu phẩy sâu tối + gờ cánh mũi lồi xung quanh
            nostril_depth = 0.0
            for ns in (-1.0, 1.0):
                # Xoay nhẹ hình dấu phẩy theo chiều mũi bò
                nx = (px - ns * 0.044) * 0.92 + (py - 1.007) * ns * 0.38
                ny = -(px - ns * 0.044) * ns * 0.38 + (py - 1.007) * 0.92
                nd2 = (nx / 0.017) ** 2 + (ny / 0.012) ** 2
                pit = math.exp(-nd2 * 2.1)
                rim = math.exp(-((math.sqrt(nd2) - 1.25) / 0.42) ** 2)
                pz += 0.020 * pit - 0.0035 * rim
                nostril_depth = max(nostril_depth, pit)
    # Biên ngoài mõm chuyển tiếp siêu mượt sang lông viền mõm (COLOR.a)
            edge_u = min(u, 1.0 - u) * 2.0
            edge_v = min(v, 1.0 - v) * 2.0
            edge_m = min(edge_u, edge_v)
            blend_a = float(np.clip((edge_m - 0.10) / 0.38, 0.0, 1.0))
            blend_a = blend_a * blend_a * (3.0 - 2.0 * blend_a)
            ao_m = float(np.clip(1.0 - 0.85 * nostril_depth - 0.20 * philtrum, 0.10, 1.0))
            mp.append((px, py, pz))
            muv.append((u * 1.4, v * 1.1))
            mcol.append((ao_m, 1.0 - nostril_depth, 0.5, blend_a))
    st = U + 1
    for vi in range(V):
        for ui in range(U):
            a = vi * st + ui; b = a + 1; cc = a + st; dd = cc + 1
            midx.extend([(a, b, cc), (b, dd, cc)])
    muz_p = np.asarray(mp); muz_uv = np.asarray(muv); muz_col = np.asarray(mcol); muz_idx = np.asarray(midx, dtype=np.int32)
    tm = muz_idx[len(muz_idx) // 2]
    if float(np.cross(muz_p[tm[2]] - muz_p[tm[0]], muz_p[tm[1]] - muz_p[tm[0]]) @ (muz_p[tm[0]] - c_m)) < 0:
        muz_idx[:, [1, 2]] = muz_idx[:, [2, 1]]
    muz_bw = np.zeros((len(muz_p), nb)); muz_bw[:, hb] = 1.0
    return (eye_p, eye_uv, eye_idx, eye_bw), (muz_p, muz_uv, muz_idx, muz_col, muz_bw)


def build_eyelids_and_lashes(bones, bid):
    """Dựng mí mắt 3D bọc ôm sát 25% đỉnh và 14% đáy nhãn cầu (khử hoàn toàn vẻ mắt lồi tròn!)
    + hàng lông mi trên mảnh cong đặc trưng loài bò (gắn Surface 4 dùng hair shader!)."""
    nb = len(bones)
    hb = bid["head"]
    lp, luv, lidx, lcol, lbw = [], [], [], [], []
    hp, huv, hidx, hcol, hbw = [], [], [], [], []
    loff, hoff = 0, 0

    for s in (-1.0, 1.0):
        c = np.array([s * 0.1008, 1.159, -1.022])
        r_eye = 0.0228
        fwd = np.array([s * 0.78, 0.01, -0.625]); fwd /= np.linalg.norm(fwd)
        up = np.array([0.0, 1.0, 0.0])
        rt = np.cross(up, fwd); rt /= np.linalg.norm(rt)
        up = np.cross(fwd, rt)

        # 1) Mí trên & mí dưới (2 dải vỏ bọc sát mặt cầu nhãn cầu với độ dày gờ mí 3.5mm!)
        for is_upper in (True, False):
            # Vòng cung góc ngang quanh mắt (-1.35..+1.35 rad)
            pts_lid, rads_lid = [], []
            M_l = 15
            for i in range(M_l):
                u = (i / (M_l - 1)) * 2.0 - 1.0  # -1 khóe sau .. +1 khóe trong (tear duct)
                ang_h = u * 1.18
                # Mí trên che thấp & sâu hơn mí dưới -> tạo ánh nhìn uy lực, tập trung!
                arch = math.cos(u * math.pi * 0.5)
                elev = (0.32 + 0.24 * arch) if is_upper else -(0.28 + 0.18 * arch)
                d_dir = fwd * (math.cos(ang_h) * math.cos(elev)) + rt * (math.sin(ang_h) * math.cos(elev)) + up * math.sin(elev)
                d_dir /= np.linalg.norm(d_dir)
                pts_lid.append(c + d_dir * (r_eye + 0.0022))
                rads_lid.append((0.0052 if is_upper else 0.0040) * (0.55 + 0.45 * arch))
            p, uv, ix = swept_tube(pts_lid, rads_lid, segs=8, ellipse_ratio=1.25, uv_v_scale=0.6, cap_end=False)
            lp.append(p); luv.append(uv); lidx.append(ix + loff)
            # Da mí mắt bò Zebu tối sắc tố (pig=0.95) + AO khe mí sâu (0.48)
            lcol.append(np.tile([(0.48, 0.95, 0.28, 0.65)], (len(p), 1)))
            bw = np.zeros((len(p), nb)); bw[:, hb] = 1.0
            lbw.append(bw)
            loff += len(p)

            # 2) Hàng lông mi trên mảnh cong ra ngoài & hơi chúc lên (10 dải nhỏ dọc mí trên!)
            if is_upper:
                for k in range(10):
                    u_k = -0.68 + (k / 9.0) * 1.36
                    ang_h = u_k * 1.10
                    arch = math.cos(u_k * math.pi * 0.5)
                    elev = 0.30 + 0.22 * arch
                    d_dir = fwd * (math.cos(ang_h) * math.cos(elev)) + rt * (math.sin(ang_h) * math.cos(elev)) + up * math.sin(elev)
                    d_dir /= np.linalg.norm(d_dir)
                    base_p = c + d_dir * (r_eye + 0.0042)
                    out_d = (d_dir * 0.85 + up * 0.22).normalized() if hasattr(d_dir, "normalized") else (d_dir * 0.85 + up * 0.22)
                    out_d = out_d / np.linalg.norm(out_d)
                    tang_l = np.cross(up, d_dir); tang_l /= max(np.linalg.norm(tang_l), 1e-9)
                    lash_len = 0.0115 * (0.65 + 0.45 * arch)
                    w0 = 0.0024
                    bi = hoff
                    # Mặt trước & mặt sau tách đỉnh riêng để pháp tuyến chuẩn đơn vị 2 mặt (0 đỉnh nor_zero!)
                    for back_pass in range(2):
                        b_off = bi + back_pass * 6
                        for si in range(3):
                            t_l = si / 2.0
                            ctr_l = base_p + out_d * (lash_len * t_l) + up * (0.0025 * t_l * t_l)
                            wl = w0 * (1.0 - 0.65 * t_l)
                            for sg in (-1.0, 1.0):
                                hp.append(ctr_l + tang_l * (wl * sg))
                                huv.append((0.5 + 0.45 * sg, t_l))
                                hcol.append((0.35 + 0.35 * t_l, 0.0, 0.1, 1.0))
                                wv = np.zeros(nb); wv[hb] = 1.0
                                hbw.append(wv)
                        for si in range(2):
                            a = b_off + si * 2; b = a + 1; cc = a + 2; dd = a + 3
                            if back_pass == 0:
                                hidx.extend([(a, cc, b), (b, cc, dd)])
                            else:
                                hidx.extend([(a, b, cc), (b, dd, cc)])
                    hoff += 12

    lids = (np.concatenate(lp), np.concatenate(luv), np.concatenate(lidx), np.concatenate(lcol), np.concatenate(lbw))
    lashes = (np.asarray(hp, dtype=np.float64), np.asarray(huv, dtype=np.float64), np.asarray(hidx, dtype=np.int32), np.asarray(hcol, dtype=np.float64), np.asarray(hbw, dtype=np.float64))
    return lids, lashes


def build_tail_switch(bones, bid):
    """Surface 4: Chùm lông đuôi 28 dải sợi mềm đa tầng rủ tự nhiên (KHÔNG cục đen cứng!)."""
    nb = len(bones)
    t2, t3, t4 = bid["tail2"], bid["tail3"], bid["tail4"]
    root = np.array([0.0, 0.50, 0.885])
    pos, uv, idx, col, bw = [], [], [], [], []
    rng = np.random.default_rng(29)
    n_cards = 28
    for ci in range(n_cards):
        ang = (ci / n_cards) * 2.0 * math.pi + rng.uniform(-0.14, 0.14)
        layer = ci % 3
        r0 = 0.005 + 0.0045 * layer
        length = 0.25 + 0.075 * (2 - layer) + rng.uniform(-0.025, 0.025)
        flare = 0.018 + 0.013 * layer
        w_half = 0.013 + 0.005 * (layer == 0)
        wave_ph = rng.uniform(0.0, 2.0 * math.pi)
        d_out = np.array([math.cos(ang), 0.0, math.sin(ang)])
        d_tan = np.array([-math.sin(ang), 0.0, math.cos(ang)])
        segs = 7
        # Tách đỉnh riêng mặt trước & mặt sau cho từng thẻ lông đuôi -> 0 đỉnh pháp tuyến bằng 0!
        for back_pass in range(2):
            base_i = len(pos)
            for si in range(segs + 1):
                t = si / segs
                rad = r0 + flare * math.sin(t * math.pi * 0.80) * (1.0 - 0.35 * t)
                w = w_half * (0.40 + 0.85 * math.sin(t * math.pi * 0.85)) * (1.0 - 0.72 * (t ** 1.9))
                sway = math.sin(t * 4.2 + wave_ph) * 0.007 * t
                ctr = root + d_out * rad + d_tan * sway + np.array([0.0, -length * t, 0.016 * (t * t)])
                w_t4 = float(np.clip((t - 0.32) / 0.68, 0.0, 1.0))
                w_t2 = float(np.clip(0.22 * (1.0 - t * 2.0), 0.0, 0.22))
                w_t3 = max(0.0, 1.0 - w_t4 - w_t2)
                wv = np.zeros(nb); wv[t2] = w_t2; wv[t3] = w_t3; wv[t4] = w_t4
                ao_t = 0.48 + 0.52 * (t ** 0.75)
                for sg in (-1.0, 1.0):
                    pos.append(ctr + d_tan * (w * sg))
                    uv.append((0.5 + 0.48 * sg, t))
                    col.append((ao_t, layer / 2.0, 0.2, 1.0))
                    bw.append(wv)
            for si in range(segs):
                a = base_i + si * 2; b = a + 1; c = a + 2; d = a + 3
                if back_pass == 0:
                    idx.extend([(a, c, b), (b, c, d)])
                else:
                    idx.extend([(a, b, c), (b, d, c)])
    return (
        np.asarray(pos, dtype=np.float64), np.asarray(uv, dtype=np.float64),
        np.asarray(idx, dtype=np.int32), np.asarray(col, dtype=np.float64),
        np.asarray(bw, dtype=np.float64),
    )


def snap_to_sdf(pts, prims, clearance=0.0055, steps=10):
    """Kéo MỌI điểm vải/dây bám sát đúng bề mặt da SDF + clearance (KHÔNG hở lơ lửng, KHÔNG xuyên da!)."""
    p = pts.copy()
    e = 0.005
    for _ in range(steps):
        d = eval_field_fast(prims, p)
        err = d - clearance
        need = np.abs(err) > 0.0012
        if not np.any(need):
            break
        q = p[need]
        g = np.zeros_like(q)
        for ax in range(3):
            o = np.zeros(3); o[ax] = e
            g[:, ax] = eval_field_fast(prims, q + o) - eval_field_fast(prims, q - o)
        gn = g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
        step = np.clip(err[need], -0.05, 0.05) * 0.78
        p[need] = q - gn * step[:, None]
    # Lần đẩy cuối đảm bảo tuyệt đối không âm (< clearance - 1mm)
    d_end = eval_field_fast(prims, p)
    low = d_end < clearance
    if np.any(low):
        q = p[low]
        g = np.zeros_like(q)
        for ax in range(3):
            o = np.zeros(3); o[ax] = e
            g[:, ax] = eval_field_fast(prims, q + o) - eval_field_fast(prims, q - o)
        gn = g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
        p[low] = q + gn * (clearance - d_end[low] + 0.001)[:, None]
    return p


def build_sene_dolta_tack(bones, bid, prims):
    """Surface 5: Mão trán thổ cẩm Khmer hình khiên ôm khít mặt trán + yếm cổ thổ cẩm ôm sát cổ (+5.5mm) + tua rua gọn.
       Surface 6: 3 lục lạc đồng có gờ chuông treo sát mép yếm + dây cương/dây mũi bện mảnh 5mm ôm khít mặt bò.
    """
    nb = len(bones)
    hb = bid["head"]
    n1, n2 = bid["neck1"], bid["neck2"]
    dw = bid["dewlap"]

    tp, tuv, tidx, tcol, tbw = [], [], [], [], []
    toff = 0

    def add_grid(gp, guv, gbw, clearance=0.0055, gcol=None):
        nonlocal toff
        R, C = gp.shape[:2]
        flat = snap_to_sdf(gp.reshape(-1, 3), prims, clearance=clearance)
        gp2 = flat.reshape(R, C, 3)
        # Tách riêng lớp đỉnh mặt ngoài & mặt trong để pháp tuyến 2 mặt chuẩn đơn vị (0 đỉnh nor_zero!)
        for back_pass in range(2):
            base_off = toff
            for r in range(R):
                for c in range(C):
                    tp.append(gp2[r, c]); tuv.append(guv[r, c]); tbw.append(gbw[r, c])
                    tcol.append(gcol[r, c] if gcol is not None else (1.0, 1.0, 1.0, 1.0))
            for r in range(R - 1):
                for c in range(C - 1):
                    a = base_off + r * C + c; b = a + 1; d = a + C; e = d + 1
                    if back_pass == 0:
                        tidx.extend([(a, d, b), (b, d, e)])
                    else:
                        tidx.extend([(a, b, d), (b, e, d)])
            toff += R * C
        return gp2

    # 5a) Mão trán thổ cẩm Khmer hình khiên vuốt nhọn tinh tế, bám sát da trán (+5mm)
    R_m, C_m = 9, 13
    gp = np.zeros((R_m, C_m, 3)); guv = np.zeros((R_m, C_m, 2)); gbw = np.zeros((R_m, C_m, nb))
    gbw[:, :, hb] = 1.0
    for r in range(R_m):
        v = r / (R_m - 1)
        # Hình khiên truyền thống: rộng giữa 2 sừng, thu nhọn uyển chuyển giữa 2 mắt
        half_w = 0.072 * (1.0 - 0.78 * (v ** 1.35)) + 0.008
        cy = 1.278 - 0.142 * v
        cz = -1.005 - 0.088 * v
        for c in range(C_m):
            u = (c / (C_m - 1)) * 2.0 - 1.0
            gp[r, c] = (u * half_w, cy - 0.008 * (u * u), cz + 0.014 * (u * u) - 0.015)
            guv[r, c] = (0.5 + u * 0.48, v)
    add_grid(gp, guv, gbw, clearance=0.005)

    # 5b) Vòng khăn yếm cổ thổ cẩm Khmer (đẩy/kéo bám khít mặt da cổ 360°, đặt gọn SAU tai ở z=-0.76!)
    R_y, C_y = 8, 36
    gp = np.zeros((R_y, C_y, 3)); guv = np.zeros((R_y, C_y, 2)); gbw = np.zeros((R_y, C_y, nb))
    for c in range(C_y):
        u = c / (C_y - 1)
        ang = u * 2.0 * math.pi  # 0 = trên gáy, pi = dưới hầu/yếm
        is_bot = 0.5 - 0.5 * math.cos(ang)
        # Tia xuất phát ngay ngoài cổ để snap_to_sdf hút bám sát thịt cổ & yếm (không bao giờ hở lơ lửng!)
        rx = 0.165
        rad_y = 0.185 * (1.0 - is_bot) + 0.295 * is_bot
        band_w = 0.068 + 0.048 * (is_bot ** 2.0)
        ctr = np.array([0.0, 1.085, -0.745])
        for r in range(R_y):
            v = r / (R_y - 1)
            dz_band = (v - 0.5) * band_w
            dx = math.sin(ang) * rx
            dy = math.cos(ang) * rad_y
            pz = ctr[2] + dz_band - dy * 0.28
            py = ctr[1] + dy - dz_band * 0.25
            gp[r, c] = (dx, py, pz)
            guv[r, c] = (u * 2.8, v)
            w_n2 = 0.52
            w_dw = 0.34 * is_bot
            gbw[r, c, n2] = w_n2
            gbw[r, c, n1] = max(0.0, 1.0 - w_n2 - w_dw)
            gbw[r, c, dw] = w_dw
    collar_gp = add_grid(gp, guv, gbw, clearance=0.0065)

    # 5c) Đôi tua rua đỏ vàng buộc sát chân sừng (gọn gàng, bám sát đầu sừng)
    for s in (-1.0, 1.0):
        t_pts = [
            (s * 0.100, 1.262, -0.946),
            (s * 0.122, 1.215, -0.962),
            (s * 0.128, 1.168, -0.970),
        ]
        p, u, ix = swept_tube(t_pts, [0.006, 0.011, 0.017], segs=8, cap_end=True)
        tp.extend(p); tuv.extend(u); tidx.extend(ix + toff)
        tcol.extend([(1.0, 1.0, 1.0, 1.0)] * len(p))
        w_arr = np.zeros((len(p), nb)); w_arr[:, hb] = 1.0
        tbw.extend(w_arr)
        toff += len(p)

    # ===== SURFACE 6: 3 LỤC LẠC ĐỒNG CHẠM GỜ + DÂY CƯƠNG BỆN MẢNH ÔM KHÍT =====
    mp, muv, midx, mcol, mbw = [], [], [], [], []
    moff = 0

    def add_metal(p, u, ix, b_id, rgba, w_extra=None):
        nonlocal moff
        mp.append(p); muv.append(u); midx.append(ix + moff)
        mcol.append(np.tile([rgba], (len(p), 1)))
        bw = np.zeros((len(p), nb))
        if w_extra is None:
            bw[:, b_id] = 1.0
        else:
            for k_b, w_v in w_extra:
                bw[:, k_b] = w_v
        mbw.append(bw)
        moff += len(p)

    # 3 chiếc chuông đồng gắn sát mép dưới vòng yếm cổ + lắc đàn hồi thực theo SpringBoneSimulator3D yếm cổ!
    c_bot = C_y // 2
    bell_anchors = [
        (collar_gp[3, c_bot],     1.00,  0.000, -0.016),
        (collar_gp[3, c_bot - 3], 0.82, -0.030, -0.026),
        (collar_gp[3, c_bot + 3], 0.82,  0.030, -0.026),
    ]
    bell_w = [(n2, 0.24), (n1, 0.12), (dw, 0.40), (bid["dewlap_tip"], 0.24)]
    collar_w = [(n2, 0.52), (n1, 0.14), (dw, 0.34)]
    for anc, sc, dx_out, dz_out in bell_anchors:
        # Quai dây nhỏ nối từ mép yếm xuống đỉnh chuông: đầu trên khớp 100% trọng số vòng cổ (0 tách mối!), đầu dưới hòa vào chuông!
        top_p = snap_to_sdf((anc + np.array([dx_out * 0.55, -0.004, dz_out * 0.65]))[None, :], prims, clearance=0.022, steps=5)[0]
        bot_p = snap_to_sdf((top_p + np.array([dx_out * 0.55, -0.062 * sc, dz_out * 0.55]))[None, :], prims, clearance=0.034, steps=6)[0]
        loop_p, loop_u, loop_ix = swept_tube([tuple(anc), tuple(top_p)], [0.0042, 0.0042], segs=6, uv_v_scale=1.0)
        mp.append(loop_p); muv.append(loop_u); midx.append(loop_ix + moff)
        mcol.append(np.tile([(0.48, 0.08, 0.05, 0.0)], (len(loop_p), 1)))
        bw_lp = np.zeros((len(loop_p), nb))
        t_lp = np.clip(loop_u[:, 1], 0.0, 1.0)
        for k_b, w_v in collar_w:
            bw_lp[:, k_b] += w_v * (1.0 - t_lp)
        for k_b, w_v in bell_w:
            bw_lp[:, k_b] += w_v * t_lp
        mbw.append(bw_lp)
        moff += len(loop_p)
        pts = [
            tuple(top_p),
            tuple(top_p * 0.78 + bot_p * 0.22),
            tuple(top_p * 0.50 + bot_p * 0.50),
            tuple(top_p * 0.22 + bot_p * 0.78),
            tuple(top_p * 0.08 + bot_p * 0.92),
            tuple(bot_p),
        ]
        rads = [0.007 * sc, 0.016 * sc, 0.020 * sc, 0.027 * sc, 0.032 * sc, 0.030 * sc]
        p, u, ix = swept_tube(pts, rads, segs=14, cap_end=False)
        add_metal(p, u, ix, n2, (0.94, 0.74, 0.26, 1.0), w_extra=bell_w)
        # Quả lắc đồng tròn nhỏ nhô nhẹ ở miệng chuông
        cl_top = top_p * 0.25 + bot_p * 0.75
        cl_bot = bot_p + (bot_p - top_p) * 0.14
        cp, cu, cix = swept_tube([tuple(cl_top), tuple(bot_p), tuple(cl_bot)], [0.003 * sc, 0.0085 * sc, 0.004 * sc], segs=8, cap_end=True)
        add_metal(cp, cu, cix, n2, (0.72, 0.54, 0.18, 1.0), w_extra=bell_w)

    # Dây buộc mão trán quanh gốc sừng trái-phải (nối liền mão vào sừng thật!)
    hb_pts = np.asarray([
        (-0.100, 1.262, -0.946),
        (-0.072, 1.278, -0.985),
        ( 0.000, 1.285, -1.005),
        ( 0.072, 1.278, -0.985),
        ( 0.100, 1.262, -0.946),
    ], dtype=np.float64)
    hb_pts = snap_to_sdf(hb_pts, prims, clearance=0.006, steps=6)
    p, u, ix = swept_tube(hb_pts, [0.0048] * len(hb_pts), segs=7, uv_v_scale=3.0)
    add_metal(p, u, ix, hb, (0.72, 0.14, 0.09, 0.0))

    # Dây cương mũi bện mảnh (r = 5.2mm — gọn thật như dây thừng đay, KHÔNG ống nhựa!)
    nb_pts = []
    for i in range(25):
        a = (i / 24.0) * 2.0 * math.pi
        nb_pts.append((math.sin(a) * 0.086, 1.008 + math.cos(a) * 0.072, -1.136 - math.cos(a) * 0.020))
    nb_pts = snap_to_sdf(np.asarray(nb_pts), prims, clearance=0.0045, steps=8)
    p, u, ix = swept_tube(nb_pts, [0.0052] * len(nb_pts), segs=8, uv_v_scale=5.0)
    add_metal(p, u, ix, hb, (0.64, 0.52, 0.36, 0.0))

    # Dây má 2 bên nối vòng mũi lên sau gốc sừng
    for s in (-1.0, 1.0):
        ck_pts = np.asarray([
            (s * 0.085, 1.008, -1.136),
            (s * 0.105, 1.088, -1.062),
            (s * 0.112, 1.195, -0.972),
            (s * 0.064, 1.268, -0.916),
            (0.0,       1.274, -0.905),
        ], dtype=np.float64)
        ck_pts = snap_to_sdf(ck_pts, prims, clearance=0.0048, steps=8)
        p, u, ix = swept_tube(ck_pts, [0.0048] * len(ck_pts), segs=8, uv_v_scale=4.0)
        add_metal(p, u, ix, hb, (0.64, 0.52, 0.36, 0.0))
        # Nút thắt dây đay bện tại điểm giao dây mũi & dây má!
        kp0 = ck_pts[0] + np.array([0.0, -0.006, 0.004])
        kp1 = ck_pts[0] + np.array([0.0,  0.006, -0.004])
        kp, ku, kix = swept_tube([tuple(kp0), tuple(ck_pts[0]), tuple(kp1)], [0.005, 0.0095, 0.005], segs=8, uv_v_scale=1.2, cap_end=True)
        add_metal(kp, ku, kix, hb, (0.58, 0.46, 0.31, 0.0))

    # Dây xỏ mũi mảnh màu đỏ sẫm Khmer (13 điểm cong mượt ôm NGOÀI mép môi dưới xuống cằm — TUYỆT ĐỐI không lún da!)
    nr_pts = []
    for i in range(13):
        u_n = (i / 12.0) * 2.0 - 1.0
        ang_n = u_n * math.pi * 0.5
        if i == 0 or i == 12:
            nr_pts.append(((-1.0 if i == 0 else 1.0) * 0.044, 1.005, -1.244))
        else:
            nx = math.sin(ang_n) * 0.068 * (0.76 + 0.24 * math.cos(ang_n * 0.5))
            ny = 0.916 + 0.086 * (abs(u_n) ** 1.40)
            nz = -1.200 - 0.048 * (abs(u_n) ** 1.30)
            nr_pts.append((nx, ny, nz))
    nr_pts = np.asarray(nr_pts, dtype=np.float64)
    # Chỉ đẩy RA NGOÀI bề mặt SDF (+5.5mm), không kéo lún vào khe môi!
    p_mid = nr_pts[1:-1].copy()
    for _ in range(6):
        d_nr = eval_field_fast(prims, p_mid)
        need = d_nr < 0.0058
        if not np.any(need):
            break
        q = p_mid[need]
        g = np.zeros_like(q)
        for ax in range(3):
            o = np.zeros(3); o[ax] = 0.005
            g[:, ax] = eval_field_fast(prims, q + o) - eval_field_fast(prims, q - o)
        gn = g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
        p_mid[need] = q + gn * (0.0058 - d_nr[need] + 0.0012)[:, None]
    nr_pts[1:-1] = p_mid
    p, u, ix = swept_tube(nr_pts, [0.0036] * len(nr_pts), segs=7, uv_v_scale=3.0)
    # Phần dây xỏ mũi ôm dưới cằm bám mượt theo chuyển động hàm dưới (`jaw`) để không xuyên da khi nhai/thở!
    mp.append(p); muv.append(u); midx.append(ix + moff)
    mcol.append(np.tile([(0.44, 0.075, 0.048, 0.0)], (len(p), 1)))
    bw_nr = np.zeros((len(p), nb))
    w_jaw_nr = 0.42 * np.clip((0.995 - p[:, 1]) / 0.075, 0.0, 1.0)
    bw_nr[:, bid["jaw"]] = w_jaw_nr
    bw_nr[:, hb] = 1.0 - w_jaw_nr
    mbw.append(bw_nr)
    moff += len(p)
    # Nút thắt dây cương dưới cằm (điểm móc dây nài thật, chuyển động đồng bộ hàm dưới!)
    chin_k = nr_pts[6]
    ckp, cku, ckix = swept_tube([tuple(chin_k + np.array([0, 0.005, -0.004])), tuple(chin_k), tuple(chin_k + np.array([0, -0.008, 0.006]))], [0.005, 0.009, 0.005], segs=8, uv_v_scale=1.2, cap_end=True)
    add_metal(ckp, cku, ckix, hb, (0.52, 0.36, 0.24, 0.0), w_extra=[(hb, 0.58), (bid["jaw"], 0.42)])

    return (
        (np.asarray(tp), np.asarray(tuv), np.asarray(tidx, dtype=np.int32), np.asarray(tcol), np.asarray(tbw)),
        (np.concatenate(mp), np.concatenate(muv), np.concatenate(midx), np.concatenate(mcol), np.concatenate(mbw)),
    )


def compute_fur_flow_uv(pos, nor):
    """Ánh xạ UV định hướng chiều lông mượt liên tục (hòa trộn mượt thân <-> chân thay vì cắt gãy ở y=0.72!)."""
    x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
    # Thân/cổ/đầu: U chạy theo góc trụ mượt quanh thân, V dọc chiều lông từ mũi -> đuôi
    ang_body = np.arctan2(y - 0.96, np.abs(x) + 1e-4) / math.pi  # -0.5..+0.5 (liên tục đối xứng, không cắt nhảy!)
    u_body = (ang_body + 0.5) * 2.1
    v_body = (z + 1.35) * 1.35
    # 4 chân: U vòng quanh ống chân, V dọc từ vai/hông xuống móng
    cx = np.where(x < 0, -0.156, 0.156)
    cz = np.where(z < 0, -0.455, 0.635)
    ang_leg = np.arctan2(np.abs(x - cx) + 1e-4, z - cz) / math.pi
    u_leg = ang_leg * 1.1
    v_leg = (0.78 - y) * 1.95
    # Trộn mượt (smoothstep) từ y=0.76 xuống y=0.60 để không có đường gãy UV ở vai & đùi!
    t_leg = np.clip((0.74 - y) / 0.16, 0.0, 1.0)
    t_leg = t_leg * t_leg * (3.0 - 2.0 * t_leg) * (z < 0.78)
    u = u_body * (1.0 - t_leg) + u_leg * t_leg
    v = v_body * (1.0 - t_leg) + v_leg * t_leg
    return np.stack([u, v], axis=1)


def compute_body_vertex_attributes(pos, nor, ao, curv):
    """Mã hoá 4 kênh sinh học vào COLOR của thân bò:
       R = Multi-radius SDF Ambient Occlusion thật (0.22..1.0)
       G = Melanin Pigmentation Mask (0.0 = vùng sáng kem bụng/đùi trong/viền mõm;
           0.5 = thân chính; 1.0 = vùng sẫm sắc tố: u vai, bờ cổ, quầng mắt, sống lưng, cẳng dưới!)
       B = Độ mỏng da / SSS (cao ở yếm cổ, nếp bẹn -> rực ấm đỏ cam dưới nắng chiều ngược sáng!)
       A = Độ cong giải phẫu (0.5 trung tính; >0.5 gờ cơ/xương/tĩnh mạch; <0.5 rãnh cơ/nếp da)
    """
    x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
    ax = np.abs(x)

    # Nền sắc tố trung tính 0.46
    pig = np.full(len(pos), 0.46, dtype=np.float64)

    # 1) Sống lưng, u vai, cổ, bả vai & mặt trước đùi sẫm sắc tố (đặc trưng bò Zebu / Brahman / Bảy Núi thật!)
    dorsal = np.clip((y - 0.94) / 0.38, 0.0, 1.0) * np.clip(1.0 - ax / 0.28, 0.0, 1.0)
    hump = np.exp(-(((z + 0.42) / 0.24) ** 2 + ((y - 1.32) / 0.24) ** 2))
    neck_dark = np.exp(-(((z + 0.68) / 0.28) ** 2)) * np.clip((y - 0.58) / 0.56, 0.0, 1.0) * 0.72
    shoulder_shade = np.exp(-(((z + 0.40) / 0.25) ** 2 + ((y - 0.95) / 0.28) ** 2)) * 0.45
    rump_shade = np.exp(-(((z - 0.56) / 0.26) ** 2 + ((y - 1.04) / 0.24) ** 2)) * 0.28
    head_shade = np.exp(-(((z + 1.02) / 0.16) ** 2 + ((y - 1.15) / 0.15) ** 2)) * 0.34
    pig += 0.28 * dorsal + 0.42 * hump + 0.30 * neck_dark + 0.24 * shoulder_shade + rump_shade + head_shade

    # 2) Quầng mắt & gốc sừng tối sắc nét (tạo chiều sâu ánh mắt cực thật!)
    eye_ring = np.exp(-(((ax - 0.104) / 0.044) ** 2 + ((y - 1.160) / 0.038) ** 2 + ((z + 1.022) / 0.046) ** 2))
    eyelid_rim = np.exp(-(((ax - 0.102) / 0.026) ** 2 + ((y - 1.160) / 0.022) ** 2 + ((z + 1.022) / 0.026) ** 2))
    horn_base = np.exp(-(((ax - 0.088) / 0.050) ** 2 + ((y - 1.265) / 0.044) ** 2 + ((z + 0.945) / 0.050) ** 2))
    pig += 0.34 * eye_ring + 0.45 * eyelid_rim + 0.28 * horn_base

    # 3) Mép rìa yếm cổ & ống chân dưới (từ gối/kheo xuống vành móng) sẫm điểm (dark points)
    dewlap_edge = np.exp(-(((ax / 0.052) ** 2) + (((z + 0.68) / 0.26) ** 2))) * np.clip((0.82 - y) / 0.24, 0.0, 1.0)
    lower_leg = np.clip((0.52 - y) / 0.36, 0.0, 1.0) * (z < 0.78)
    pig += 0.28 * dewlap_edge + 0.38 * lower_leg

    # 4) Vùng sáng dịu (counter-shading): bụng dưới, háng/đùi trong, viền quanh mõm (mealy muzzle halo!)
    belly = (
        np.clip((0.79 - y) / 0.18, 0.0, 1.0)
        * np.clip(1.0 - ax / 0.26, 0.0, 1.0)
        * np.clip((z + 0.38) / 0.15, 0.0, 1.0)
        * np.clip((0.52 - z) / 0.15, 0.0, 1.0)
    )
    inner_thigh = np.clip((0.12 - ax) / 0.09, 0.0, 1.0) * np.clip((0.92 - y) / 0.25, 0.0, 1.0) * (z > 0.25) * (z < 0.72)
    muzzle_halo = np.exp(-(((z + 1.185) / 0.075) ** 2 + ((y - 0.995) / 0.085) ** 2)) * np.clip((z + 1.24) / 0.04, 0.0, 1.0)
    pig -= 0.34 * belly + 0.26 * inner_thigh + 0.22 * muzzle_halo

    # 5) Độ mỏng da / SSS (cao ở yếm cổ & nếp bẹn -> đón nắng xuyên rực ấm)
    dewlap_m = np.exp(-(((ax / 0.055) ** 2) + (((z + 0.68) / 0.26) ** 2))) * np.clip((0.95 - y) / 0.30, 0.0, 1.0)
    flank_m = np.exp(-(((ax - 0.18) / 0.06) ** 2 + ((y - 0.74) / 0.08) ** 2 + ((z - 0.30) / 0.14) ** 2))
    sss_m = np.clip(0.22 + 0.68 * dewlap_m + 0.35 * flank_m, 0.0, 1.0)

    return np.stack([ao, np.clip(pig, 0.02, 0.99), sss_m, curv], axis=1)


OX_BLEND_SHAPES = [
    "blink_L", "blink_R", "nostril_flare", "chew_lip", "brow_alert", "skin_twitch", "eye_yaw",
]


def _rot_around_axis(vecs, axis, angle_arr):
    """Xoay Rodrigues từng vector quanh trục đơn vị `axis` theo góc `angle_arr` [N]."""
    ax = np.asarray(axis, dtype=np.float64)
    ax = ax / max(np.linalg.norm(ax), 1e-12)
    c = np.cos(angle_arr)[:, None]
    s = np.sin(angle_arr)[:, None]
    dot = np.sum(vecs * ax[None, :], axis=1, keepdims=True)
    return vecs * c + np.cross(ax[None, :], vecs) * s + ax[None, :] * dot * (1.0 - c)


def compute_ox_blend_shapes(pos, nor, idx, surf_kind, lid_start=-1, lash_start=-1):
    """Sinh 7 GPU Blend Shapes giải phẫu chuẩn bò Bos indicus:
    0: blink_L, 1: blink_R (nhắm mí mắt 3D + lông mi 3D ôm khít nhãn cầu),
    2: nostril_flare (phập phồng cánh mũi thở/đánh hơi/khịt),
    3: chew_lip (nhai môi & phồng má đồng bộ hàm nghiền),
    4: brow_alert (nhíu gờ mày tập trung),
    5: skin_twitch (giật gợn da vai/sườn đuổi ruồi panniculus carnosus),
    6: eye_yaw (liếc tròng mắt ±12° trước khi quay đầu).
    """
    K = len(OX_BLEND_SHAPES)
    nv = len(pos)
    bs_pos = np.zeros((K, nv, 3), dtype=np.float32)
    bs_nor = np.zeros((K, nv, 3), dtype=np.float32)
    x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]

    def eye_frame(side_s):
        c = np.array([side_s * 0.1008, 1.159, -1.022], dtype=np.float64)
        fwd = np.array([side_s * 0.78, 0.01, -0.625], dtype=np.float64)
        fwd /= np.linalg.norm(fwd)
        rt = np.cross(np.array([0.0, 1.0, 0.0]), fwd)
        rt /= np.linalg.norm(rt)
        return c, fwd, rt

    if surf_kind == "body":
        is_lid = np.zeros(nv, dtype=bool)
        if lid_start >= 0:
            is_lid[lid_start:] = True
        # 0 & 1: blink_L / blink_R (xoay mí trên 3D & da hốc mắt ôm sát mặt cầu nhãn cầu!)
        for bi_idx, side_s in ((0, -1.0), (1, 1.0)):
            c_e, _, rt_e = eye_frame(side_s)
            rel = pos - c_e[None, :]
            dist = np.linalg.norm(rel, axis=1)
            side_m = (x < 0.0) if side_s < 0.0 else (x > 0.0)
            in_eye = side_m & (dist < 0.046)
            if np.any(in_eye):
                w_orb = np.where(is_lid, 1.0, np.exp(-((np.maximum(dist - 0.023, 0.0) / 0.014) ** 2)))
                w_orb = np.where(in_eye, w_orb, 0.0)
                is_up = rel[:, 1] >= -0.0015
                # Trục rt hướng từ khóe sau sang khóe trong; kiểm tra chiều xoay đưa +Y xuống -Y về phía fwd
                test_rot = _rot_around_axis(np.array([[0.0, 1.0, 0.0]]), rt_e, np.array([0.5]))[0]
                sign_down = 1.0 if float(test_rot @ eye_frame(side_s)[1]) > 0.0 else -1.0
                ang = np.where(is_up, sign_down * 0.74 * w_orb, -sign_down * 0.22 * w_orb)
                rot_rel = _rot_around_axis(rel, rt_e, ang)
                # Đẩy nhẹ ra ngoài mặt cầu nhãn cầu (+1.6mm trên mí) chống xuyên giác mạc khi nhắm
                rad_dir = rot_rel / np.maximum(np.linalg.norm(rot_rel, axis=1, keepdims=True), 1e-6)
                out_push = np.where(is_lid & in_eye, 0.0016, 0.0005 * w_orb)[:, None] * rad_dir
                dp = (rot_rel - rel) + out_push
                dp[~in_eye] = 0.0
                bs_pos[bi_idx] = dp.astype(np.float32)

        # 2: nostril_flare trên viền mõm/cánh mũi phần thân
        dp_nf = np.zeros((nv, 3), dtype=np.float64)
        for side_s in (-1.0, 1.0):
            nc = np.array([side_s * 0.048, 1.008, -1.230])
            d2 = ((x - nc[0]) / 0.036) ** 2 + ((y - nc[1]) / 0.030) ** 2 + ((z - nc[2]) / 0.042) ** 2
            w_n = np.exp(-d2)
            dp_nf[:, 0] += side_s * 0.0048 * w_n
            dp_nf[:, 1] += 0.0026 * w_n
            dp_nf[:, 2] -= 0.0022 * w_n
        bs_pos[2] = dp_nf.astype(np.float32)

        # 3: chew_lip (phồng má & nhai môi dưới đồng bộ hàm nghiền!)
        w_cheek = np.exp(-(((np.abs(x) - 0.088) / 0.045) ** 2 + ((y - 1.022) / 0.045) ** 2 + ((z + 1.115) / 0.075) ** 2))
        w_lip = np.exp(-((x / 0.068) ** 2 + ((y - 0.962) / 0.032) ** 2 + ((z + 1.215) / 0.048) ** 2))
        dp_ch = np.zeros((nv, 3), dtype=np.float64)
        dp_ch[:, 0] = np.sign(x) * 0.0052 * w_cheek + 0.0045 * w_lip
        dp_ch[:, 1] = -0.0028 * w_lip + 0.0015 * w_cheek
        dp_ch[:, 2] = -0.0032 * w_lip
        bs_pos[3] = dp_ch.astype(np.float32)

        # 4: brow_alert (nhíu hạ nhẹ gờ mày trên mắt -> ánh nhìn tập trung uy lực!)
        dp_br = np.zeros((nv, 3), dtype=np.float64)
        for side_s in (-1.0, 1.0):
            w_b = np.exp(-(((x - side_s * 0.098) / 0.038) ** 2 + ((y - 1.196) / 0.026) ** 2 + ((z + 1.015) / 0.042) ** 2))
            dp_br[:, 0] += side_s * 0.0018 * w_b
            dp_br[:, 1] -= 0.0045 * w_b
            dp_br[:, 2] -= 0.0028 * w_b
        bs_pos[4] = dp_br.astype(np.float32)

        # 5: skin_twitch (gợn sóng cơ dưới da vai/sườn đuổi ruồi panniculus carnosus!)
        w_tw = (
            np.clip((np.abs(x) - 0.14) / 0.09, 0.0, 1.0)
            * np.exp(-(((y - 0.96) / 0.17) ** 2 + ((z + 0.22) / 0.24) ** 2))
        )
        wave_tw = np.sin(z * 52.0 + y * 18.0) * 0.0046 * w_tw
        bs_pos[5] = (nor * wave_tw[:, None]).astype(np.float32)

    elif surf_kind == "eye":
        # 6: eye_yaw (xoay đồng tử/nhãn cầu +12° sang trái quanh trục +Y -> truyền -1..+1 để liếc phải/trái!)
        dp_ey = np.zeros((nv, 3), dtype=np.float64)
        for side_s in (-1.0, 1.0):
            c_e, _, _ = eye_frame(side_s)
            m_s = (x < 0.0) if side_s < 0.0 else (x > 0.0)
            rel = pos[m_s] - c_e[None, :]
            rot_r = _rot_around_axis(rel, (0.0, 1.0, 0.0), np.full(int(m_s.sum()), math.radians(12.0)))
            dp_ey[m_s] = rot_r - rel
        bs_pos[6] = dp_ey.astype(np.float32)

    elif surf_kind == "muzzle":
        # 2: nostril_flare rõ nét ngay trên 2 hốc lỗ mũi ướt & gờ cánh mũi!
        dp_nf = np.zeros((nv, 3), dtype=np.float64)
        for side_s in (-1.0, 1.0):
            nc = np.array([side_s * 0.044, 1.007, -1.258])
            rel_n = pos - nc[None, :]
            d2 = (rel_n[:, 0] / 0.032) ** 2 + (rel_n[:, 1] / 0.026) ** 2 + (rel_n[:, 2] / 0.038) ** 2
            w_n = np.exp(-d2)
            # Nở vành cánh mũi ra ngoài + hơi nhấc gờ mũi trên khi hít sâu/khịt mũi
            rad_xy = np.stack([rel_n[:, 0], rel_n[:, 1] * 0.85, np.zeros(nv)], axis=1)
            rad_xy /= np.maximum(np.linalg.norm(rad_xy, axis=1, keepdims=True), 0.008)
            dp_nf += rad_xy * (0.0052 * w_n[:, None])
            dp_nf[:, 1] += 0.0028 * w_n
            dp_nf[:, 2] -= 0.0020 * w_n
        bs_pos[2] = dp_nf.astype(np.float32)
        # 3: chew_lip nhẹ trên môi dưới vùng mõm
        w_ml = np.clip((1.00 - y) / 0.055, 0.0, 1.0)
        dp_ch = np.zeros((nv, 3), dtype=np.float64)
        dp_ch[:, 0] = 0.0042 * w_ml
        dp_ch[:, 1] = -0.0026 * w_ml
        dp_ch[:, 2] = -0.0022 * w_ml
        bs_pos[3] = dp_ch.astype(np.float32)

    elif surf_kind == "tail_lashes" and lash_start >= 0:
        # 0 & 1: kéo hàng lông mi 3D khép đồng bộ 1:1 với mí mắt trên khi chớp mắt!
        for bi_idx, side_s in ((0, -1.0), (1, 1.0)):
            c_e, fwd_e, rt_e = eye_frame(side_s)
            m_l = np.zeros(nv, dtype=bool)
            m_l[lash_start:] = (x[lash_start:] < 0.0) if side_s < 0.0 else (x[lash_start:] > 0.0)
            if np.any(m_l):
                rel = pos[m_l] - c_e[None, :]
                test_rot = _rot_around_axis(np.array([[0.0, 1.0, 0.0]]), rt_e, np.array([0.5]))[0]
                sign_down = 1.0 if float(test_rot @ fwd_e) > 0.0 else -1.0
                rot_rel = _rot_around_axis(rel, rt_e, np.full(int(m_l.sum()), sign_down * 0.74))
                bs_pos[bi_idx, m_l] = (rot_rel - rel).astype(np.float32)

    # Tính chính xác delta pháp tuyến (`nor_target - base_nor`) cho từng blend shape có biến dạng!
    for k in range(K):
        if float(np.max(np.abs(bs_pos[k]))) > 1e-6:
            p_tgt = pos + bs_pos[k].astype(np.float64)
            n_tgt = compute_normals(p_tgt, idx)
            bs_nor[k] = (n_tgt - nor).astype(np.float32)
    return bs_pos, bs_nor


def pack_surface(pos, nor, uv, idx, col, bw, bs_pair=None):
    tan = compute_tangents(pos, nor, uv, idx)
    uv2 = np.stack([pos[:, 1], pos[:, 2]], axis=1)
    b_i, w_f = pack_bone_weights(bw)
    out = {
        "pos": pos, "nor": nor, "tan": tan, "idx": idx,
        "uv": uv, "uv2": uv2, "col": col, "bones": b_i, "weights": w_f,
    }
    if bs_pair is not None:
        out["bs_pos"] = bs_pair[0]
        out["bs_nor"] = bs_pair[1]
    return out


def write_mesh(name, surfaces, extra=None):
    blobs, off, meta = [], 0, {"surfaces": []}
    for s in surfaces:
        sm = {}
        for key, arr in s.items():
            a = np.ascontiguousarray(arr, dtype=np.int32 if key in ("idx", "bones") else np.float32)
            b = a.tobytes()
            sm[key] = [off, int(a.size)]
            blobs.append(b)
            off += len(b)
        meta["surfaces"].append(sm)
    if extra:
        meta.update(extra)
    with open(os.path.join(OUT, name + ".bin"), "wb") as f:
        f.write(b"".join(blobs))
    with open(os.path.join(OUT, name + ".json"), "w") as f:
        json.dump(meta, f)
    ntri = sum(s["idx"].size // 3 for s in surfaces)
    log(f"{name}: {len(surfaces)} surfaces, {ntri} tam giác, {off / 1e6:.2f} MB")


def make_bo_bay_nui():
    log("Bắt đầu điêu khắc Bò Đua Bảy Núi v2 (Bos indicus) chuẩn giải phẫu...")
    bones, bid = build_ox_skeleton()
    prims = build_ox_body_sdf()
    b_pos, b_nor, b_idx, b_ao, b_curv = voxelize_body(prims, h=0.0156)
    b_uv = compute_fur_flow_uv(b_pos, b_nor)
    b_col = compute_body_vertex_attributes(b_pos, b_nor, b_ao, b_curv)
    b_bw = compute_ox_body_weights(b_pos, b_idx, bones, bid)

    # Gộp cặp tai cụp tulip + mí mắt 3D bọc nhãn cầu vào Surface 0
    e_p, e_uv, e_idx, e_col, e_bw = build_tulip_ears(bones, bid)
    e_nor = compute_normals(e_p, e_idx)
    (lid_p, lid_uv, lid_idx, lid_col, lid_bw), (lash_p, lash_uv, lash_idx, lash_col, lash_bw) = build_eyelids_and_lashes(bones, bid)
    lid_nor = compute_normals(lid_p, lid_idx)
    off_e = len(b_pos)
    off_lid = off_e + len(e_p)
    s0_pos = np.concatenate([b_pos, e_p, lid_p], axis=0)
    s0_nor = np.concatenate([b_nor, e_nor, lid_nor], axis=0)
    s0_uv = np.concatenate([b_uv, e_uv, lid_uv], axis=0)
    s0_idx = np.concatenate([b_idx, e_idx + off_e, lid_idx + off_lid], axis=0)
    s0_col = np.concatenate([b_col, e_col, lid_col], axis=0)
    s0_bw = np.concatenate([b_bw, e_bw, lid_bw], axis=0)
    s0_bs = compute_ox_blend_shapes(s0_pos, s0_nor, s0_idx, "body", lid_start=off_lid)
    surf0 = pack_surface(s0_pos, s0_nor, s0_uv, s0_idx, s0_col, s0_bw, s0_bs)

    # Surface 1: Sừng lyre hữu cơ + Móng chẻ đôi hình nêm + Móng huyền gọn
    hh_p, hh_uv, hh_idx, hh_col, hh_bw = build_horns_and_hooves(bones, bid)
    surf1 = pack_surface(hh_p, compute_normals(hh_p, hh_idx), hh_uv, hh_idx, hh_col, hh_bw)

    # Surface 2 & 3: Mắt bóng ướt (liếc tròng mắt GPU) + Mõm cobblestone (phập phồng mũi & nhai môi GPU!)
    (ey_p, ey_uv, ey_idx, ey_bw), (mz_p, mz_uv, mz_idx, mz_col, mz_bw) = build_eyes_and_muzzle(bones, bid)
    ey_nor = compute_normals(ey_p, ey_idx)
    mz_nor = compute_normals(mz_p, mz_idx)
    surf2 = pack_surface(ey_p, ey_nor, ey_uv, ey_idx, np.ones((len(ey_p), 4)), ey_bw, compute_ox_blend_shapes(ey_p, ey_nor, ey_idx, "eye"))
    surf3 = pack_surface(mz_p, mz_nor, mz_uv, mz_idx, mz_col, mz_bw, compute_ox_blend_shapes(mz_p, mz_nor, mz_idx, "muzzle"))

    # Surface 4: Chùm lông đuôi 28 thẻ sợi mềm + hàng lông mi 3D khép đồng bộ mí mắt!
    ts_p, ts_uv, ts_idx, ts_col, ts_bw = build_tail_switch(bones, bid)
    off_la = len(ts_p)
    s4_p = np.concatenate([ts_p, lash_p], axis=0)
    s4_uv = np.concatenate([ts_uv, lash_uv], axis=0)
    s4_idx = np.concatenate([ts_idx, lash_idx + off_la], axis=0)
    s4_col = np.concatenate([ts_col, lash_col], axis=0)
    s4_bw = np.concatenate([ts_bw, lash_bw], axis=0)
    s4_nor = compute_normals(s4_p, s4_idx)
    surf4 = pack_surface(s4_p, s4_nor, s4_uv, s4_idx, s4_col, s4_bw, compute_ox_blend_shapes(s4_p, s4_nor, s4_idx, "tail_lashes", lash_start=off_la))

    # Surface 5 & 6: Thổ cẩm Sene Dolta ôm khít + Lục lạc đồng & dây mũi mảnh ôm sát
    (lh_p, lh_uv, lh_idx, lh_col, lh_bw), (dd_p, dd_uv, dd_idx, dd_col, dd_bw) = build_sene_dolta_tack(bones, bid, prims)
    surf5 = pack_surface(lh_p, compute_normals(lh_p, lh_idx), lh_uv, lh_idx, lh_col, lh_bw)
    surf6 = pack_surface(dd_p, compute_normals(dd_p, dd_idx), dd_uv, dd_idx, dd_col, dd_bw)

    bones_meta = [
        {"name": nm, "parent": par, "pos": [float(c) for c in pos_b]}
        for nm, par, pos_b in bones
    ]
    head_p = bones[bid["head"]][2]
    neck1_p = bones[bid["neck1"]][2]
    # Tự đo chính xác mặt da đỉnh gáy ngay trước u vai (z=-0.62) — đáy vòm thanh ách nằm đúng y=0 cục bộ nên clearance=-0.006 cho ách tỳ khít lên cổ!
    yoke_probe = np.array([[0.0, 1.48, -0.62]])
    yoke_surf = snap_to_sdf(yoke_probe, prims, clearance=0.002, steps=12)[0]
    yoke_surf[1] -= 0.012
    rein_anchor = (np.array([0.0, 0.922, -1.190]) - head_p).tolist()
    yoke_anchor = (yoke_surf - neck1_p).tolist()
    # Lưu đúng toạ độ nghỉ của khớp bàn (fetlock) tại x, z trùng khớp với F3/R3 để TwoBoneIK đứng thẳng 100%!
    hoof_rest = {
        "FL": [float(bones[bid["FL3"]][2][0]), 0.0, float(bones[bid["FL3"]][2][2])],
        "FR": [float(bones[bid["FR3"]][2][0]), 0.0, float(bones[bid["FR3"]][2][2])],
        "RL": [float(bones[bid["RL3"]][2][0]), 0.0, float(bones[bid["RL3"]][2][2])],
        "RR": [float(bones[bid["RR3"]][2][0]), 0.0, float(bones[bid["RR3"]][2][2])],
    }
    write_mesh("bo", [surf0, surf1, surf2, surf3, surf4, surf5, surf6], {
        "bones": bones_meta,
        "surface_names": ["long", "sung_mong", "mat", "mom", "duoi", "le_hoi", "dong_day"],
        "blend_shape_names": OX_BLEND_SHAPES,
        "rein_anchor_head": [float(v) for v in rein_anchor],
        "yoke_anchor_neck": [float(v) for v in yoke_anchor],
        "hoof_rest": hoof_rest,
        "fetlock_height": float(bones[bid["FL3"]][2][1]),
        "hoof_bone_height": float(bones[bid["FL4"]][2][1]),
    })


if __name__ == "__main__":
    make_bo_bay_nui()
    log("HOÀN TẤT BÒ ĐUA BẢY NÚI v2 (Bos indicus)!")
