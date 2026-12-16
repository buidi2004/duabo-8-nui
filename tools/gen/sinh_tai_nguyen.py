#!/usr/bin/env python3
"""Sinh tài nguyên 3D thủ tục cho "Đua Bò Bảy Núi - An Giang".

Xuất ra game/assets/gen/*.json + *.bin (float32/int32 thô) để Godot nạp nhanh.
- bo:           bò đua (SDF -> marching cubes), có xương để chạy
- nai:          nài bò đứng trên bừa (tạo dáng sẵn)
- nguoi_nam/nu: khán giả (mask màu để đổi áo theo instance)
- thot_not_*:   cây thốt nốt 3 biến thể
- cay_*:        cây tán tròn (xoài, bàng) cho làng
- lua:          bụi lúa
- dia_hinh:     địa hình 2.4 km (ruộng, bờ, kênh, đường, gò làng, đồi)
- dong_xa, nui: đồng xa + núi Tô, núi Cấm, núi Dài...
- bo_tri.json:  vị trí đặt cây, lúa, nhà
"""
import json, os, sys, time
import numpy as np
from skimage.measure import marching_cubes

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../game/thu_tuc/gen")
os.makedirs(OUT, exist_ok=True)
T0 = time.time()

def log(*a):
    print(f"[{time.time()-T0:6.1f}s]", *a, flush=True)

# ----------------------------------------------------------------------------- noise
def _hash(ix, iz, seed):
    h = (ix.astype(np.int64) * 374761393 + iz.astype(np.int64) * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    h = h ^ (h >> 16)
    return (h & 0xFFFFFF) / float(0xFFFFFF)

def vnoise(x, z, seed=0):
    ix = np.floor(x); iz = np.floor(z)
    fx = x - ix; fz = z - iz
    ux = fx * fx * (3 - 2 * fx); uz = fz * fz * (3 - 2 * fz)
    ix = ix.astype(np.int64); iz = iz.astype(np.int64)
    a = _hash(ix, iz, seed); b = _hash(ix + 1, iz, seed)
    c = _hash(ix, iz + 1, seed); d = _hash(ix + 1, iz + 1, seed)
    return (a + (b - a) * ux + (c - a) * uz + (a - b - c + d) * ux * uz) * 2 - 1

def fbm(x, z, octv=5, seed=0):
    s = np.zeros_like(x, dtype=np.float64); amp = 0.5; f = 1.0
    for i in range(octv):
        s += amp * vnoise(x * f, z * f, seed + i * 17); f *= 2.03; amp *= 0.5
    return s

def ridged(x, z, octv=5, seed=0):
    s = np.zeros_like(x, dtype=np.float64); amp = 0.5; f = 1.0
    for i in range(octv):
        n = 1 - np.abs(vnoise(x * f, z * f, seed + i * 31)); s += amp * n * n; f *= 2.1; amp *= 0.5
    return s

def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

# ----------------------------------------------------------------------------- writer
def orient_godot(pos, idx, nor):
    """Godot coi tam giác thuận chiều kim đồng hồ là mặt trước."""
    a, b, c = pos[idx[:, 0]], pos[idx[:, 1]], pos[idx[:, 2]]
    fn = np.cross(b - a, c - a)
    vn = nor[idx[:, 0]] + nor[idx[:, 1]] + nor[idx[:, 2]]
    flip = (fn * vn).sum(1) > 0
    idx = idx.copy()
    t = idx[flip, 1].copy(); idx[flip, 1] = idx[flip, 2]; idx[flip, 2] = t
    return idx

def write_mesh(name, surfaces, extra=None):
    blobs, off, meta = [], 0, {"surfaces": []}
    for s in surfaces:
        sm = {}
        for key, arr in s.items():
            a = np.ascontiguousarray(arr, dtype=np.int32 if key in ("idx", "bones") else np.float32)
            b = a.tobytes(); sm[key] = [off, int(a.size)]; blobs.append(b); off += len(b)
        meta["surfaces"].append(sm)
    if extra: meta.update(extra)
    with open(os.path.join(OUT, name + ".bin"), "wb") as f: f.write(b"".join(blobs))
    with open(os.path.join(OUT, name + ".json"), "w") as f: json.dump(meta, f)
    ntri = sum(s["idx"].size // 3 for s in surfaces)
    log(f"{name}: {ntri} tam giác, {off/1e6:.1f} MB")

def vertex_normals(pos, idx):
    a, b, c = pos[idx[:, 0]], pos[idx[:, 1]], pos[idx[:, 2]]
    fn = np.cross(b - a, c - a)
    n = np.zeros_like(pos)
    for k in range(3): np.add.at(n, idx[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)

# ----------------------------------------------------------------------------- SDF
def sd_ellipsoid(p, c, r):
    q = (p - c) / r
    k0 = np.linalg.norm(q, axis=-1); k1 = np.linalg.norm(q / r, axis=-1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)

def sd_roundcone(p, a, b, r1, r2):
    ba = b - a; l2 = ba @ ba; rr = r1 - r2; a2 = l2 - rr * rr; il2 = 1.0 / l2
    pa = p - a; y = pa @ ba; z = y - l2
    v = pa * l2 - y[..., None] * ba
    x2 = np.einsum("...i,...i->...", v, v); y2 = y * y * l2; z2 = z * z * l2
    k = np.sign(rr) * rr * rr * x2
    d1 = np.sqrt(x2 + z2) * il2 - r2
    d2 = np.sqrt(x2 + y2) * il2 - r1
    d3 = (np.sqrt(np.maximum(x2 * a2 * il2, 0)) + y * rr) * il2 - r1
    return np.where(np.sign(z) * a2 * z2 > k, d1, np.where(np.sign(y) * a2 * y2 < k, d2, d3))

def sd_cone(p, c, h, r1, r2):  # nón cụt đứng, tâm c, nửa chiều cao h
    q = p - c
    qx = np.sqrt(q[..., 0] ** 2 + q[..., 2] ** 2); qy = q[..., 1]
    k1 = np.array([r2, h]); k2 = np.array([r2 - r1, 2 * h])
    cax = qx - np.minimum(qx, np.where(qy < 0, r1, r2)); cay = np.abs(qy) - h
    t = np.clip(((k1[0] - qx) * k2[0] + (k1[1] - qy) * k2[1]) / (k2 @ k2), 0, 1)
    cbx = qx - k1[0] + k2[0] * t; cby = qy - k1[1] + k2[1] * t
    s = np.where((cbx < 0) & (cay < 0), -1.0, 1.0)
    return s * np.sqrt(np.minimum(cax ** 2 + cay ** 2, cbx ** 2 + cby ** 2))

def E(c, r, **kw): return dict(t="e", c=np.array(c, float), r=np.array(r, float), **kw)
def C(a, b, r1, r2, **kw): return dict(t="c", a=np.array(a, float), b=np.array(b, float), r1=r1, r2=r2, **kw)
def K(c, h, r1, r2, **kw): return dict(t="k", c=np.array(c, float), h=h, r1=r1, r2=r2, **kw)

def prim_sd(p, P):
    if p["t"] == "e": return sd_ellipsoid(P, p["c"], p["r"])
    if p["t"] == "c": return sd_roundcone(P, p["a"], p["b"], p["r1"], p["r2"])
    return sd_cone(P, p["c"], p["h"], p["r1"], p["r2"])

def prim_bbox(p):
    if p["t"] == "e": return p["c"] - p["r"], p["c"] + p["r"]
    if p["t"] == "c":
        return np.minimum(p["a"] - p["r1"], p["b"] - p["r2"]), np.maximum(p["a"] + p["r1"], p["b"] + p["r2"])
    r = max(p["r1"], p["r2"])
    return p["c"] - [r, p["h"], r], p["c"] + [r, p["h"], r]

def smin(a, b, k):
    if k <= 0: return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)

def smax(a, b, k): return -smin(-a, -b, k)

def eval_field(prims, P):
    F = np.full(P.shape[:-1], 1.0)
    for p in prims:
        d = prim_sd(p, P)
        F = smax(F, -d, p.get("k", 0.0)) if p.get("sub") else smin(F, d, p.get("k", 0.0))
    return F

def sdf_mesh(prims, h, T=0.02, nbones=0, keys=("col", "rough")):
    """prims -> mesh. Mỗi prim có: k (độ hoà trộn), col (rgba), rough, bone, mask..."""
    for p in prims:
        p.setdefault("k", 0.02); p.setdefault("col", (1, 1, 1, 1)); p.setdefault("rough", 0.7)
        p.setdefault("bone", 0); p.setdefault("uv", (0.0, 0.0))
    los, his = zip(*[prim_bbox(p) for p in prims])
    lo = np.min(los, 0) - 4 * h - 0.03; hi = np.max(his, 0) + 4 * h + 0.03
    n = (np.ceil((hi - lo) / h) + 1).astype(int)
    xs = [lo[i] + h * np.arange(n[i]) for i in range(3)]
    F = np.full(n, 1.0, np.float32)
    for p in prims:
        plo, phi = prim_bbox(p); m = p["k"] + 3 * h
        i0 = np.clip(np.floor((plo - m - lo) / h).astype(int), 0, n - 1)
        i1 = np.clip(np.ceil((phi + m - lo) / h).astype(int) + 1, 1, n)
        X, Y, Z = np.meshgrid(xs[0][i0[0]:i1[0]], xs[1][i0[1]:i1[1]], xs[2][i0[2]:i1[2]], indexing="ij")
        d = prim_sd(p, np.stack([X, Y, Z], -1)).astype(np.float32)
        sl = tuple(slice(i0[i], i1[i]) for i in range(3))
        F[sl] = smax(F[sl], -d, p["k"]) if p.get("sub") else smin(F[sl], d, p["k"])
    verts, faces, _, _ = marching_cubes(F, 0.0, spacing=(h, h, h))
    pos = verts + lo
    # pháp tuyến từ gradient SDF (mượt, chính xác)
    e = h * 0.5; g = np.zeros_like(pos)
    for i in range(3):
        o = np.zeros(3); o[i] = e
        g[:, i] = eval_field(prims, pos + o) - eval_field(prims, pos - o)
    nor = g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-12)
    idx = orient_godot(pos, faces.astype(np.int64), nor)
    # thuộc tính hoà trộn theo prim gần nhất (softmax khoảng cách)
    adds = [p for p in prims if not p.get("sub")]
    D = np.stack([prim_sd(p, pos) for p in adds], 1)
    W = np.exp(-(D - D.min(1, keepdims=True)) / T); W /= W.sum(1, keepdims=True)
    out = dict(pos=pos, nor=nor, idx=idx)
    out["col"] = W @ np.array([p["col"] for p in adds], float)
    # Nướng SDF Ambient Occlusion + độ lõm cơ bắp cho nhân vật chính (0 ms chi phí GPU!)
    if h < 0.025:
        ao = np.zeros(len(pos), dtype=np.float64)
        for step_d, w_ao in ((0.02, 0.34), (0.05, 0.28), (0.11, 0.22), (0.22, 0.16)):
            sd_val = eval_field(prims, pos + nor * step_d)
            ao += w_ao * np.clip((step_d - sd_val) / step_d, 0.0, 1.0)
        occ = np.clip(1.0 - ao * 0.72, 0.38, 1.0)[:, None]
        out["col"][:, :3] *= occ
    out["uv2"] = np.stack([np.zeros(len(pos)), W @ np.array([p["rough"] for p in adds])], 1)
    out["uv"] = W @ np.array([p["uv"] for p in adds], float)
    if nbones:
        oh = np.zeros((len(adds), nbones)); oh[np.arange(len(adds)), [p["bone"] for p in adds]] = 1
        BW = W @ oh
        top = np.argsort(-BW, 1)[:, :4]
        tw = np.take_along_axis(BW, top, 1); tw /= np.maximum(tw.sum(1, keepdims=True), 1e-9)
        out["bones"] = top; out["weights"] = tw
    return out

# ============================================================================ BÒ
def make_bo():
    bones = []  # (tên, cha, vị trí toàn cục)
    def B(name, parent, pos):
        bones.append((name, parent, pos)); return len(bones) - 1
    root = B("root", -1, (0, 0, 0))
    spine = B("spine", root, (0, 0.95, 0.35))
    chest = B("chest", spine, (0, 1.0, -0.40))
    neck = B("neck", chest, (0, 1.08, -0.65))
    head = B("head", neck, (0, 1.15, -0.98))
    t1 = B("tail1", spine, (0, 1.10, 0.84))
    t2 = B("tail2", t1, (0, 0.75, 0.92))
    COAT = lambda m=1.0: (m, m, m, 1.0)          # alpha=1: phần lông, tô màu theo instance
    HOOF = (0.045, 0.038, 0.032, 0.0); HORN = (0.30, 0.25, 0.19, 0.0)
    MUZ = (0.10, 0.085, 0.08, 0.0); EYE = (0.015, 0.01, 0.008, 0.0); SWITCH = (0.06, 0.045, 0.035, 0.0)
    P = []
    # thân bò Bảy Núi (ngực sâu, u vai cao rõ, thân dày cơ bắp)
    P += [E((0, 0.94, 0.02), (0.31, 0.34, 0.62), k=0.10, col=COAT(), bone=spine),
          E((0, 0.98, -0.40), (0.28, 0.36, 0.33), k=0.10, col=COAT(0.95), bone=chest),
          E((0, 1.29, -0.44), (0.145, 0.19, 0.21), k=0.10, col=COAT(0.70), bone=chest),    # u vai bò u (Zebu hump)
          E((0, 1.01, 0.50), (0.28, 0.27, 0.30), k=0.08, col=COAT(), bone=spine),
          E((0, 0.68, -0.52), (0.15, 0.13, 0.18), k=0.08, col=COAT(0.95), bone=chest),     # ức sâu
          E((0, 0.66, 0.02), (0.08, 0.07, 0.18), k=0.06, col=COAT(0.9), bone=spine)]
    for s in (-1, 1):
        P += [E((s * 0.19, 1.15, 0.42), (0.08, 0.07, 0.09), k=0.06, col=COAT(0.95), bone=spine),
              E((s * 0.10, 1.10, 0.76), (0.06, 0.06, 0.06), k=0.05, col=COAT(), bone=spine),
              E((s * 0.20, 1.00, -0.44), (0.10, 0.22, 0.18), k=0.07, col=COAT(0.88), bone=chest),  # bả vai vạm vỡ
              E((s * 0.23, 0.93, -0.08), (0.07, 0.23, 0.32), k=0.10, col=COAT(), bone=spine)]
    P += [C((0, 1.13, 0.70), (0, 1.08, 0.84), 0.075, 0.042, k=0.04, col=COAT(), bone=spine)]
    # cổ chắc, yếm rủ đặc trưng bò Khmer, đầu vuông ngắn khoẻ (không bị dài nhọn)
    P += [C((0, 1.05, -0.56), (0, 1.16, -0.84), 0.23, 0.155, k=0.09, col=COAT(0.82), bone=neck),
          E((0, 0.78, -0.68), (0.055, 0.27, 0.22), k=0.07, col=COAT(0.86), bone=neck),     # yếm rủ
          # hộp sọ rộng + mặt ngắn dốc tự nhiên chuẩn bò Bảy Núi
          E((0, 1.19, -0.90), (0.128, 0.108, 0.105), k=0.04, col=COAT(0.82), bone=head),   # trán rộng
          C((0, 1.15, -0.92), (0, 0.99, -1.11), 0.116, 0.086, k=0.035, col=COAT(0.85), bone=head), # sống mũi gọn
          E((0, 0.97, -1.14), (0.088, 0.074, 0.056), k=0.022, col=MUZ, rough=0.22, bone=head),     # mõm vuông ướt
          E((0, 0.95, -1.06), (0.082, 0.066, 0.085), k=0.035, col=COAT(0.85), bone=head)]          # hàm dưới dày
    for s in (-1, 1):
        P += [E((s * 0.080, 1.07, -0.98), (0.062, 0.076, 0.082), k=0.04, col=COAT(0.85), bone=head),
              E((s * 0.088, 1.17, -0.95), (0.036, 0.024, 0.038), k=0.02, col=COAT(0.78), bone=head),
              C((s * 0.11, 1.15, -0.89), (s * 0.25, 1.06, -0.89), 0.042, 0.024, k=0.02, col=COAT(0.82), bone=head),
              C((s * 0.08, 1.25, -0.89), (s * 0.21, 1.33, -0.88), 0.035, 0.020, k=0.015, col=HORN, rough=0.42, bone=head),
              C((s * 0.21, 1.33, -0.88), (s * 0.24, 1.48, -0.92), 0.020, 0.007, k=0.006, col=HORN, rough=0.42, bone=head)]
    # chân
    for s, nm in ((-1, "L"), (1, "R")):
        x = s * 0.14
        f1 = B("F%s1" % nm, chest, (x, 0.95, -0.45)); f2 = B("F%s2" % nm, f1, (x, 0.38, -0.47)); f3 = B("F%s3" % nm, f2, (x, 0.10, -0.47))
        P += [C((x, 0.92, -0.45), (x, 0.62, -0.46), 0.11, 0.07, k=0.07, col=COAT(0.95), bone=f1),
              C((x, 0.66, -0.46), (x, 0.38, -0.47), 0.07, 0.045, k=0.03, col=COAT(0.9), bone=f1),
              E((x, 0.38, -0.47), (0.045, 0.05, 0.045), k=0.02, col=COAT(0.85), bone=f2),
              C((x, 0.38, -0.47), (x, 0.11, -0.47), 0.036, 0.030, k=0.02, col=COAT(0.8), bone=f2),
              E((x, 0.10, -0.465), (0.035, 0.035, 0.04), k=0.015, col=COAT(0.75), bone=f2),
              C((x, 0.10, -0.47), (x, 0.045, -0.50), 0.030, 0.034, k=0.015, col=COAT(0.6), bone=f3)]
        for c in (-1, 1):
            P += [E((x + c * 0.018, 0.03, -0.515), (0.02, 0.03, 0.045), k=0.006, col=HOOF, rough=0.6, bone=f3)]
        x = s * 0.15
        r1 = B("R%s1" % nm, spine, (x, 1.0, 0.5)); r2 = B("R%s2" % nm, r1, (x, 0.45, 0.72)); r3 = B("R%s3" % nm, r2, (x, 0.10, 0.66))
        P += [C((x, 0.98, 0.50), (x, 0.62, 0.62), 0.15, 0.08, k=0.08, col=COAT(), bone=r1),
              E((x, 0.85, 0.64), (0.10, 0.18, 0.10), k=0.06, col=COAT(), bone=r1),
              C((x, 0.62, 0.62), (x, 0.45, 0.72), 0.075, 0.045, k=0.03, col=COAT(0.9), bone=r1),
              E((x, 0.45, 0.74), (0.035, 0.05, 0.05), k=0.02, col=COAT(0.85), bone=r2),
              C((x, 0.45, 0.72), (x, 0.11, 0.66), 0.036, 0.030, k=0.02, col=COAT(0.8), bone=r2),
              E((x, 0.10, 0.655), (0.035, 0.035, 0.04), k=0.015, col=COAT(0.75), bone=r2),
              C((x, 0.10, 0.66), (x, 0.045, 0.625), 0.030, 0.034, k=0.015, col=COAT(0.6), bone=r3)]
        for c in (-1, 1):
            P += [E((x + c * 0.018, 0.03, 0.60), (0.02, 0.03, 0.045), k=0.006, col=HOOF, rough=0.6, bone=r3)]
    # đuôi
    P += [C((0, 1.08, 0.84), (0, 0.75, 0.92), 0.035, 0.022, k=0.02, col=COAT(0.9), bone=t1),
          C((0, 0.75, 0.92), (0, 0.42, 0.94), 0.022, 0.016, k=0.01, col=COAT(0.8), bone=t2),
          E((0, 0.35, 0.945), (0.04, 0.09, 0.04), k=0.02, col=SWITCH, rough=0.8, bone=t2)]
    # mắt, mũi, miệng khớp đầu mới
    for s in (-1, 1):
        P += [E((s * 0.106, 1.14, -0.95), (0.026, 0.026, 0.026), sub=True, k=0.014),
              E((s * 0.036, 0.975, -1.19), (0.015, 0.013, 0.016), sub=True, k=0.008)]
    P += [E((0, 0.92, -1.14), (0.076, 0.008, 0.052), sub=True, k=0.005)]
    for s in (-1, 1):
        P += [E((s * 0.100, 1.14, -0.95), (0.022, 0.022, 0.022), k=0.004, col=EYE, rough=0.05, bone=head)]
    m = sdf_mesh(P, 0.0195, T=0.025, nbones=len(bones))
    m["uv"] = m["pos"][:, [0, 1]]; m["uv2"][:, 0] = m["pos"][:, 2]   # vị trí nghỉ -> triplanar trong shader
    write_mesh("bo", [m], {"bones": [{"name": n, "parent": p, "pos": list(map(float, q))} for n, p, q in bones]})

# ============================================================================ NGƯỜI
SKIN = (0.36, 0.22, 0.15, 0.0)

def make_nai():
    """Nài bò: chân trùng gối đứng trên bừa, người ngả sau, tay phải giơ roi, tay trái nắm dây."""
    SH = (0.72, 0.10, 0.07, 0.0); PA = (0.07, 0.07, 0.09, 0.0); HA = (0.025, 0.02, 0.018, 0.0)
    KH = (1.0, 1.0, 1.0, 1.0)   # alpha=1: khăn rằn, shader vẽ ô caro
    P = []
    for s in (-1, 1):
        x = s * 0.22
        P += [E((x, 0.045, -0.06), (0.052, 0.038, 0.12), k=0.02, col=SKIN, rough=0.6),
              C((x, 0.07, 0.0), (s * 0.20, 0.47, -0.13), 0.050, 0.064, k=0.02, col=SKIN, rough=0.55),
              C((s * 0.20, 0.47, -0.13), (s * 0.11, 0.89, 0.04), 0.076, 0.108, k=0.03, col=PA, rough=0.85),
              E((s * 0.195, 0.47, -0.15), (0.054, 0.058, 0.048), k=0.02, col=SKIN, rough=0.55)]
    P += [E((0, 0.94, 0.05), (0.195, 0.135, 0.13), k=0.05, col=PA, rough=0.85),
          E((0, 1.11, 0.08), (0.185, 0.175, 0.13), k=0.06, col=SH, rough=0.8),
          E((0, 1.31, 0.11), (0.215, 0.165, 0.135), k=0.06, col=SH, rough=0.8),
          C((0, 1.41, 0.12), (0, 1.50, 0.105), 0.052, 0.045, k=0.03, col=SKIN, rough=0.55),
          E((0, 1.60, 0.095), (0.082, 0.105, 0.098), k=0.03, col=SKIN, rough=0.5),
          E((0, 1.535, 0.06), (0.068, 0.058, 0.072), k=0.03, col=SKIN, rough=0.5),
          C((0, 1.605, 0.005), (0, 1.572, -0.012), 0.014, 0.019, k=0.012, col=SKIN, rough=0.45),
          E((0, 1.652, 0.11), (0.088, 0.072, 0.098), k=0.015, col=HA, rough=0.7),
          E((0, 1.648, 0.10), (0.092, 0.026, 0.104), k=0.008, col=KH, rough=0.85),
          C((0, 1.65, 0.20), (0.02, 1.57, 0.27), 0.022, 0.014, k=0.01, col=KH, rough=0.85),
          # khăn rằn quấn cổ thả hai vạt trước ngực
          E((0, 1.43, 0.10), (0.095, 0.042, 0.095), k=0.012, col=KH, rough=0.85),
          C((-0.05, 1.40, 0.02), (-0.06, 1.18, -0.02), 0.032, 0.026, k=0.012, col=KH, rough=0.85),
          C((0.05, 1.40, 0.02), (0.07, 1.22, -0.01), 0.030, 0.024, k=0.012, col=KH, rough=0.85),
          E((0, 1.632, 0.03), (0.06, 0.012, 0.03), k=0.01, col=SKIN, rough=0.5)]          # chân mày
    for s in (-1, 1):
        P += [E((s * 0.083, 1.60, 0.10), (0.014, 0.03, 0.02), k=0.008, col=SKIN, rough=0.5),
              E((s * 0.19, 1.36, 0.11), (0.06, 0.055, 0.06), k=0.04, col=SH, rough=0.8)]
    # tay trái nắm dây phía trước
    P += [C((-0.19, 1.36, 0.11), (-0.25, 1.12, -0.04), 0.055, 0.042, k=0.03, col=SH, rough=0.8),
          C((-0.25, 1.12, -0.04), (-0.17, 1.02, -0.30), 0.037, 0.028, k=0.02, col=SKIN, rough=0.55),
          E((-0.16, 1.01, -0.35), (0.032, 0.04, 0.05), k=0.015, col=SKIN, rough=0.55)]
    # tay phải giơ roi
    P += [C((0.19, 1.36, 0.11), (0.31, 1.52, 0.05), 0.055, 0.042, k=0.03, col=SH, rough=0.8),
          C((0.31, 1.52, 0.05), (0.30, 1.75, -0.06), 0.037, 0.028, k=0.02, col=SKIN, rough=0.55),
          E((0.30, 1.80, -0.08), (0.035, 0.045, 0.035), k=0.015, col=SKIN, rough=0.55)]
    for s in (-1, 1):
        P += [E((s * 0.032, 1.612, 0.012), (0.019, 0.016, 0.016), sub=True, k=0.01)]
    for s in (-1, 1):
        P += [E((s * 0.032, 1.611, 0.02), (0.012, 0.011, 0.011), k=0.003, col=(0.02, 0.015, 0.012, 0), rough=0.08)]
    P += [E((0, 1.515, 0.0), (0.03, 0.005, 0.02), sub=True, k=0.004)]
    m = sdf_mesh(P, 0.0122, T=0.015)
    m["uv"] = m["pos"][:, [0, 1]]; m["uv2"][:, 0] = m["pos"][:, 2]
    write_mesh("nai", [m])

def make_khan_gia(nu, name):
    """Khán giả đứng. COLOR = mask (da, áo, quần, nón/tóc). UV = mask tay trái/phải để vẫy."""
    sk, sh, pa, ha = (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)
    w = 0.9 if nu else 1.0
    P = []
    for s in (-1, 1):
        x = s * 0.1 * w
        P += [E((x, 0.04, -0.04), (0.045, 0.04, 0.11), k=0.02, col=sk),
              C((x, 0.07, 0), (x, 0.48, 0), 0.04, 0.05 * w, k=0.02, col=pa),
              C((x, 0.48, 0), (x * 0.95, 0.88, 0), 0.055 * w, 0.085 * w, k=0.03, col=pa)]
    P += [E((0, 0.92, 0), (0.17 * w, 0.11, 0.11), k=0.05, col=pa),
          E((0, 1.10, 0), (0.15 * w, 0.15, 0.10), k=0.06, col=sh),
          E((0, 1.30, 0), (0.18 * w, 0.14, 0.11), k=0.06, col=sh),
          C((0, 1.41, 0), (0, 1.50, -0.005), 0.05, 0.045, k=0.03, col=sk),
          E((0, 1.60, -0.01), (0.082, 0.105, 0.098), k=0.03, col=sk),
          E((0, 1.535, -0.045), (0.066, 0.056, 0.07), k=0.03, col=sk)]
    if nu:
        P += [K((0, 1.76, 0.0), 0.075, 0.24, 0.006, k=0.0, col=ha)]   # nón lá
    else:
        P += [E((0, 1.655, 0.01), (0.088, 0.07, 0.098), k=0.015, col=ha)]  # tóc / mũ
    for s in (-1, 1):
        uvm = (1.0, 0.0) if s < 0 else (0.0, 1.0)
        x = s * 0.2 * w
        P += [C((x, 1.36, 0), (s * 0.23 * w, 1.1, 0.02), 0.05, 0.04, k=0.03, col=sh, uv=uvm),
              C((s * 0.23 * w, 1.1, 0.02), (s * 0.24 * w, 0.86, -0.02), 0.037, 0.03, k=0.02, col=sh if nu else sk, uv=uvm),
              E((s * 0.24 * w, 0.80, -0.03), (0.03, 0.05, 0.04), k=0.015, col=sk, uv=uvm)]
    m = sdf_mesh(P, 0.048, T=0.022)
    write_mesh(name, [m])

# ============================================================================ CÂY THỐT NỐT
def make_thot_not(seed):
    rng = np.random.default_rng(seed + 11)
    # 3 dáng cây thốt nốt tự nhiên khác nhau: nghiêng cong mạnh, uốn chữ S nhẹ, cao hơi nghiêng (không thẳng đứng như cột điện!)
    H = [12.4, 14.8, 16.2][seed % 3] + rng.uniform(-0.8, 0.9)
    bend = [np.array([1.75, 0.55]), np.array([-1.35, 1.10]), np.array([0.85, -1.65])][seed % 3]
    sway_s = [0.35, -0.55, 0.25][seed % 3]
    # thân
    rings, seg = 34, 10
    pos, nor, col, uv = [], [], [], []
    def center(t):
        return np.array([bend[0] * t * t + sway_s * np.sin(t * np.pi), t * H, bend[1] * t * t - sway_s * 0.6 * np.sin(t * np.pi)])
    for i in range(rings + 1):
        t = i / rings
        # Phình cổ bẹ lá đan chéo đặc trưng sát ngọn thốt nốt Bảy Núi (t > 0.88)
        crown_boot = 0.095 * np.exp(-((t - 0.94) / 0.055) ** 2)
        r = 0.30 - 0.09 * t + 0.10 * np.exp(-t * 14) + crown_boot + 0.014 * np.sin(t * H * 8.5)
        cpt = center(t)
        dark = (0.85 + 0.15 * np.sin(t * H * 8.5)) * (1.0 - 0.26 * (t > 0.87))
        for j in range(seg):
            a = 2 * np.pi * j / seg
            d = np.array([np.cos(a), 0, np.sin(a)])
            pos.append(cpt + d * r); nor.append(d)
            col.append((0.24 * dark, 0.21 * dark, 0.18 * dark, 1.0)); uv.append((j / seg, t * H))
    idx = []
    for i in range(rings):
        for j in range(seg):
            a = i * seg + j; b = i * seg + (j + 1) % seg; c = a + seg; d = b + seg
            idx += [(a, c, b), (b, c, d)]
    # Biến thể 0: gắn thêm cây tre ngoéo leo lấy mật thốt nốt (đặc sản Bảy Núi Tri Tôn!) dọc thân cong
    if seed == 0:
        p_off = len(pos)
        p_seg = 6
        for i in range(rings):
            t = i / rings
            r_tr = 0.30 - 0.09 * t + 0.10 * np.exp(-t * 14)
            cpt = center(t) + np.array([r_tr + 0.07, 0.0, 0.0])
            for j in range(p_seg):
                a = 2 * np.pi * j / p_seg
                d = np.array([np.cos(a), 0, np.sin(a)])
                pos.append(cpt + d * 0.048); nor.append(d)
                col.append((0.52, 0.43, 0.22, 1.0)); uv.append((j / p_seg, t * H))
        for i in range(rings - 1):
            for j in range(p_seg):
                a = p_off + i * p_seg + j; b = p_off + i * p_seg + (j + 1) % p_seg; c = a + p_seg; d = b + p_seg
                idx += [(a, c, b), (b, c, d)]
        # Các bậc nhánh tre ngang làm chân leo hái nước thốt nốt rõ nét
        for step_i in range(2, rings - 1, 2):
            t = step_i / rings
            r_tr = 0.30 - 0.09 * t + 0.10 * np.exp(-t * 14)
            base_peg = center(t) + np.array([r_tr + 0.07, 0.0, 0.0])
            s_dir = 1.0 if (step_i // 2) % 2 == 0 else -1.0
            peg_tip = base_peg + np.array([0.06, 0.08, s_dir * 0.36])
            b0 = len(pos)
            for p_end, rad in [(base_peg, 0.028), (peg_tip, 0.019)]:
                for j in range(4):
                    a = 2 * np.pi * j / 4
                    d = np.array([np.cos(a), np.sin(a), 0.0])
                    pos.append(p_end + d * rad); nor.append(d)
                    col.append((0.54, 0.45, 0.23, 1.0)); uv.append((0.2, t * H))
            for j in range(4):
                a = b0 + j; b = b0 + (j + 1) % 4; c = a + 4; d = b + 4
                idx += [(a, c, b), (b, c, d)]
    pos = np.array(pos); nor = np.array(nor); idx = np.array(idx)
    trunk = dict(pos=pos, nor=nor, idx=orient_godot(pos, idx, nor), col=np.array(col), uv=np.array(uv),
                 uv2=np.zeros((len(pos), 2)))
    # tán lá
    top = center(1.0) + [0, 0.25, 0]
    LP, LN, LC, LU, LU2, LI = [], [], [], [], [], []
    def add_tri_strip(pts, nrm, cols, uvs, uv2s, rows, cols_n):
        base = len(LP)
        LP.extend(pts); LN.extend(nrm); LC.extend(cols); LU.extend(uvs); LU2.extend(uv2s)
        for r in range(rows - 1):
            for c in range(cols_n - 1):
                a = base + r * cols_n + c; b = a + 1; cc = a + cols_n; d = cc + 1
                LI.extend([(a, cc, b), (b, cc, d)])
    nleaf = 30
    for j in range(nleaf + 10):
        dead = j >= nleaf
        if dead:
            el = np.radians(rng.uniform(-80, -60)); R = rng.uniform(0.9, 1.2); span = np.radians(40); L = 0.5
            c0 = np.array([0.38, 0.29, 0.17]) * rng.uniform(0.8, 1.1)
        else:
            u = j / nleaf
            el = np.radians(70 - 105 * u + rng.uniform(-8, 8)); R = rng.uniform(1.15, 1.5); span = np.radians(rng.uniform(95, 120))
            L = rng.uniform(1.1, 1.6)
            g = rng.uniform(0.75, 1.15)
            c0 = np.array([0.10, 0.20, 0.05]) * g if u < 0.85 else np.array([0.30, 0.30, 0.10]) * g
        az = j * 2.39996 + rng.uniform(-0.2, 0.2)
        dvec = np.array([np.cos(el) * np.cos(az), np.sin(el), np.cos(el) * np.sin(az)])
        side = np.cross(dvec, [0, 1, 0]); side /= max(np.linalg.norm(side), 1e-6)
        fn = np.cross(side, dvec)
        # cuống lá: dải mảnh hơi võng
        start = top + dvec * 0.15
        F = start + dvec * L - np.array([0, 0.12 * L * np.cos(el), 0])
        pts, nr, cs, us, u2 = [], [], [], [], []
        for k in range(5):
            t = k / 4
            pc = start + (F - start) * t - np.array([0, 0.1 * np.sin(np.pi * t), 0])
            for sgn in (-1, 1):
                pts.append(pc + side * 0.035 * sgn); nr.append(fn); cs.append((*(c0 * 1.3), 0)); us.append((0.5, 0.0)); u2.append((0.15 * t, 0))
        add_tri_strip(pts, nr, cs, us, u2, 5, 2)
        # phiến lá hình quạt có nếp gấp
        K_ = 16; RINGS = (0.06, 0.4, 0.72, 1.0)
        pts, nr, cs, us, u2 = [], [], [], [], []
        for ri, rho in enumerate(RINGS):
            for k in range(K_ + 1):
                th = -span + 2 * span * k / K_
                pleat = (0.07 if k % 2 else -0.07) * rho
                droop = 0.35 * R * rho * rho * (1 if not dead else 0.2)
                p = F + R * rho * (np.cos(th) * dvec + np.sin(th) * side) + fn * pleat - np.array([0, droop, 0])
                pts.append(p); nr.append(fn if k % 2 else fn * 0.9 + side * 0.1)
                cs.append((*(c0 * (0.9 + 0.2 * rho)), 0)); us.append((k / K_, rho)); u2.append((0.3 + 0.7 * rho, 0))
        add_tri_strip(pts, nr, cs, us, u2, len(RINGS), K_ + 1)
    # 3 buồng trái thốt nốt nâu bóng (15 trái) + 2 ống tre hứng mật thốt nốt treo dưới cổ ngọn ở biến thể 0!
    for grp in range(3):
        ga = grp * 2.094 + rng.uniform(-0.3, 0.3)
        for f in range(5):
            a = ga + rng.uniform(-0.38, 0.38)
            rad_g = 0.36 + rng.uniform(0.0, 0.18)
            cpos = top + [rad_g * np.cos(a), -0.45 - 0.16 * (f // 2) + rng.uniform(-0.08, 0.08), rad_g * np.sin(a)]
            base = len(LP); sgs, rgs = 6, 4
            for r in range(rgs + 1):
                ph = np.pi * r / rgs
                for s_ in range(sgs + 1):
                    th = 2 * np.pi * s_ / sgs
                    d = np.array([np.sin(ph) * np.cos(th), np.cos(ph), np.sin(ph) * np.sin(th)])
                    LP.append(cpos + d * 0.115); LN.append(d); LC.append((0.055, 0.040, 0.028, 0)); LU.append((0.5, 0.0)); LU2.append((0.0, 0))
            for r in range(rgs):
                for s_ in range(sgs):
                    a_ = base + r * (sgs + 1) + s_; b_ = a_ + 1; c_ = a_ + sgs + 1; d_ = c_ + 1
                    LI.extend([(a_, c_, b_), (b_, c_, d_)])
    if seed == 0:
        for ta in (0.45, -0.55):
            tp0 = top + np.array([0.48 * np.cos(ta), -0.35, 0.48 * np.sin(ta)])
            b0 = len(LP); sgs = 6
            for ri, dy in enumerate([0.0, -0.68]):
                for s_ in range(sgs):
                    th = 2 * np.pi * s_ / sgs
                    d = np.array([np.cos(th), 0.0, np.sin(th)])
                    LP.append(tp0 + np.array([0.0, dy, 0.0]) + d * 0.068)
                    LN.append(d); LC.append((0.38, 0.31, 0.16, 0)); LU.append((0.5, 0.0)); LU2.append((0.0, 0))
            for s_ in range(sgs):
                a_ = b0 + s_; b_ = b0 + (s_ + 1) % sgs; c_ = a_ + sgs; d_ = b_ + sgs
                LI.extend([(a_, c_, b_), (b_, c_, d_)])
    LP = np.array(LP); LN = np.array(LN); LN /= np.maximum(np.linalg.norm(LN, axis=1, keepdims=True), 1e-9)
    LI = np.array(LI)
    leaves = dict(pos=LP, nor=LN, idx=orient_godot(LP, LI, LN), col=np.array(LC), uv=np.array(LU), uv2=np.array(LU2))
    write_mesh("thot_not_%d" % seed, [trunk, leaves], {"height": float(H)})

# ============================================================================ CÂY TÁN LÁ THẬT & BỤI TRE BẢY NÚI (2-SURFACE: THÂN NHÁNH + THẺ LÁ ALPHA-CUTOUT!)
def make_cay(seed):
    """Tạo cây xoài/me tây (seed=0) và bụi tre Bảy Núi (seed=1) bằng thân/cành 3D + thẻ cành lá alpha-cutout thật
    -> Nhẹ hơn 4 lần so với khối SDF cũ (chỉ ~1.600 tris/cây) mà rìa tán xé lá tự nhiên như cây thật!"""
    rng = np.random.default_rng(100 + seed)
    TP, TN, TC, TU, TU2, TI = [], [], [], [], [], []
    LP, LN, LC, LU, LU2, LI = [], [], [], [], [], []

    def add_tube(pts, rads, col_rgb, seg=6):
        base = len(TP)
        for k, (pt, r) in enumerate(zip(pts, rads)):
            pt = np.asarray(pt, float)
            tang = np.asarray(pts[min(k + 1, len(pts) - 1)], float) - np.asarray(pts[max(k - 1, 0)], float)
            tl = np.linalg.norm(tang)
            tang = tang / tl if tl > 1e-6 else np.array([0.0, 1.0, 0.0])
            ref = np.array([0.0, 0.0, 1.0]) if abs(tang[2]) < 0.85 else np.array([1.0, 0.0, 0.0])
            u_ax = np.cross(tang, ref); u_ax /= np.linalg.norm(u_ax)
            v_ax = np.cross(tang, u_ax)
            for j in range(seg):
                a = 2 * np.pi * j / seg
                d = u_ax * np.cos(a) + v_ax * np.sin(a)
                TP.append(pt + d * r); TN.append(d)
                TC.append((*col_rgb, 0.0)); TU.append((j / seg, k * 0.7)); TU2.append((0.0, 0.0))
        for k in range(len(pts) - 1):
            for j in range(seg):
                a = base + k * seg + j; b = base + k * seg + (j + 1) % seg; c = a + seg; d = b + seg
                TI.extend([(a, c, b), (b, c, d)])

    def add_leaf_card(center, size, pitch, yaw, roll, col_rgb, crown_center):
        # Thẻ nhánh lá hơi uốn vòm (2x2 lưới nhỏ = 4 tam giác) + pháp tuyến hướng tâm tán cho ánh sáng mượt như thật!
        cp, sp = np.cos(pitch), np.sin(pitch)
        cy, sy = np.cos(yaw), np.sin(yaw)
        cr, sr = np.cos(roll), np.sin(roll)
        Ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
        Rx = np.array([[1, 0, 0], [0, cp, -sp], [0, sp, cp]])
        Rz = np.array([[cr, -sr, 0], [sr, cr, 0], [0, 0, 1]])
        R = Ry @ Rx @ Rz
        base = len(LP)
        w, h = size
        for iv, v in enumerate((0.0, 0.5, 1.0)):
            for iu, u in enumerate((0.0, 0.5, 1.0)):
                lx = (u - 0.5) * w
                ly = (v - 0.5) * h
                lz = -0.14 * w * ((u - 0.5) ** 2 + (v - 0.5) ** 2)
                wp = center + R @ np.array([lx, ly, lz])
                nrm = wp - crown_center
                nrm[1] = max(nrm[1] + 1.4, 0.25)
                nrm /= max(np.linalg.norm(nrm), 1e-6)
                LP.append(wp); LN.append(nrm); LC.append((*col_rgb, 1.0))
                LU.append((u, v)); LU2.append((v, 0.0))
        for iv in range(2):
            for iu in range(2):
                a = base + iv * 3 + iu; b = a + 1; c = a + 3; d = b + 3
                LI.extend([(a, c, b), (b, c, d)])

    if seed == 0:
        # Cây xoài / me tây tán rộng miền Tây: thân sần hơi cong + 6 cành vươn + 110 thẻ tán lá xanh đậm-vàng nắng
        BARK = (0.24, 0.19, 0.14)
        add_tube([(0, -0.35, 0), (0.18, 1.2, -0.08), (0.32, 2.5, -0.12), (0.25, 3.6, 0.05)], [0.46, 0.34, 0.28, 0.21], BARK, 7)
        limb_tips = []
        for i in range(6):
            a = i * 1.05 + rng.uniform(-0.28, 0.28)
            reach = rng.uniform(2.5, 4.1)
            h1 = rng.uniform(3.8, 5.2)
            h2 = h1 + rng.uniform(0.7, 2.1)
            p0 = (0.26, 2.7 + rng.uniform(-0.2, 0.5), -0.05)
            p1 = (reach * 0.55 * np.cos(a), h1, reach * 0.55 * np.sin(a))
            p2 = (reach * np.cos(a), h2, reach * np.sin(a))
            add_tube([p0, p1, p2], [0.19, 0.12, 0.055], BARK, 5)
            limb_tips.append(np.array(p1)); limb_tips.append(np.array(p2))
        crown_c = np.array([0.2, 4.6, 0.0])
        for _ in range(72):
            anchor = limb_tips[int(rng.integers(0, len(limb_tips)))]
            off = rng.normal(0.0, [1.25, 0.85, 1.25])
            pos = anchor + off
            pos[1] = max(pos[1], 2.9)
            dist_c = np.linalg.norm((pos - crown_c) * np.array([0.75, 1.0, 0.75]))
            ao = np.clip(0.54 + 0.16 * dist_c + 0.12 * (pos[1] - 4.2), 0.45, 1.15)
            g = rng.uniform(0.84, 1.18) * ao
            col = (0.38 * g, 0.58 * g, 0.24 * g)
            sz = (rng.uniform(1.90, 3.05), rng.uniform(1.68, 2.70))
            add_leaf_card(pos, sz, rng.uniform(-0.85, 0.85), rng.uniform(0, 6.28), rng.uniform(-0.6, 0.6), col, crown_c)
    else:
        # Bụi tre Bảy Núi (7 thân tre cong vút rủ ngọn + 63 chùm lá tre thưa bay gió — nhẹ overdraw 35% giữ 60+ FPS!)
        BAM = (0.28, 0.30, 0.14)
        crown_c = np.array([0.0, 6.2, 0.0])
        for i in range(7):
            a = i * 0.90 + rng.uniform(-0.25, 0.25)
            h_top = rng.uniform(7.2, 10.6)
            lean = rng.uniform(1.8, 3.6)
            r0 = rng.uniform(0.20, 0.70)
            pts = []
            rads = []
            for k in range(6):
                t = k / 5.0
                rr = r0 + lean * (t ** 1.7)
                yy = -0.3 + h_top * t - 0.55 * (t ** 3.2) * lean * 0.45
                pts.append((rr * np.cos(a), yy, rr * np.sin(a)))
                rads.append(0.11 * (1.0 - 0.72 * t))
            add_tube(pts, rads, BAM, 5)
            # Rải chùm thẻ lá tre rủ dọc nửa trên mỗi thân tre
            for k_l in range(9):
                u = rng.uniform(0.38, 1.0)
                rr = r0 + lean * (u ** 1.7)
                yy = h_top * u - 0.55 * (u ** 3.2) * lean * 0.45
                pos = np.array([rr * np.cos(a), yy, rr * np.sin(a)]) + rng.normal(0.0, [0.75, 0.55, 0.75])
                g = rng.uniform(0.82, 1.24) * (0.68 + 0.42 * u)
                col = (0.44 * g, 0.64 * g, 0.25 * g)
                sz = (rng.uniform(1.60, 2.55), rng.uniform(1.35, 2.15))
                add_leaf_card(pos, sz, rng.uniform(-0.9, 0.9), rng.uniform(0, 6.28), rng.uniform(-0.7, 0.7), col, crown_c)

    TP = np.array(TP); TN = np.array(TN); TI = np.array(TI)
    LP = np.array(LP); LN = np.array(LN); LI = np.array(LI)
    surf_tr = dict(pos=TP, nor=TN, idx=orient_godot(TP, TI, TN), col=np.array(TC), uv=np.array(TU), uv2=np.array(TU2))
    surf_lf = dict(pos=LP, nor=LN, idx=orient_godot(LP, LI, LN), col=np.array(LC), uv=np.array(LU), uv2=np.array(LU2))
    write_mesh("cay_%d" % seed, [surf_tr, surf_lf])


# ============================================================================ CỎ NĂNG / LÁC MÉP NƯỚC RUỘNG BẢY NÚI
def make_co_nang():
    """Khóm cỏ năng / lác cao vươn mềm dọc mép nước bùn sân đua (~190 tam giác)."""
    rng = np.random.default_rng(707)
    pos, nor, uv2, idx, col = [], [], [], [], []
    for b in range(12):
        a = rng.uniform(0, 2 * np.pi); off = rng.uniform(0.02, 0.24)
        hgt = rng.uniform(0.72, 1.28); lean = rng.uniform(0.18, 0.46)
        d = np.array([np.cos(a), 0, np.sin(a)]); side = np.array([-d[2], 0, d[0]])
        base = len(pos); segs = 4
        for s in range(segs + 1):
            t = s / segs
            c = d * (off + lean * hgt * t * t) + np.array([0, hgt * t - 0.08, 0])
            w = 0.018 * (1 - 0.82 * t)
            for sg in (-1, 1):
                pos.append(c + side * w * sg); nor.append(np.array([0, 0.35, 0]) + d * 0.65); uv2.append((t, 0)); col.append((t, 0, 0, 1))
        for s in range(segs):
            i = base + s * 2
            idx += [(i, i + 2, i + 1), (i + 1, i + 2, i + 3)]
    pos = np.array(pos); nor = np.array(nor); nor /= np.linalg.norm(nor, axis=1, keepdims=True); idx = np.array(idx)
    write_mesh("co_nang", [dict(pos=pos, nor=nor, idx=orient_godot(pos, idx, nor), uv2=np.array(uv2), col=np.array(col))])

# ============================================================================ BỤI CHUỐI MIỀN TÂY AN GIANG
def make_chuoi():
    """Bụi chuối 3 thân cong tự nhiên + 21 tàu lá bản rộng rủ cong + bắp chuối đỏ tía (đặc trưng vườn nhà miền Tây)."""
    rng = np.random.default_rng(2027)
    SP, SN, SC, SU, SU2, SI = [], [], [], [], [], []
    LP, LN, LC, LU, LU2, LI = [], [], [], [], [], []
    stems = [
        (0.0, 0.0, 3.35, 0.16, 0.12, 0.05, 8, True),
        (0.55, 0.35, 2.75, 0.13, 0.38, 0.26, 7, False),
        (-0.48, 0.42, 2.25, 0.11, -0.32, 0.34, 6, False),
    ]
    for (ox, oz, H, r0, bx, bz, n_leaves, co_bap) in stems:
        # Thân giả chuối có gốc phình bẹ khô nâu xơ (KHÔNG trơn xanh như ống nhựa!) chuyển dần lên xanh sẫm gần ngọn
        rings, seg = 12, 7
        base_s = len(SP)
        for i in range(rings + 1):
            t = i / rings
            sheath_bump = 0.014 * np.sin(t * 22.0)
            rad = r0 * (1.0 - 0.42 * t) + 0.08 * np.exp(-t * 5.2) + sheath_bump
            cx = ox + bx * t * t + 0.06 * np.sin(t * np.pi); cz = oz + bz * t * t; cy = t * H - 0.14
            # Gốc thân sẫm nâu đất + bẹ chuối khô, giữa thân pha nâu-ôliu, sát ngọn mới xanh lục thẫm
            dry_mix = np.clip((1.0 - t) * 1.35 + 0.18 * np.sin(t * 17.0), 0.0, 1.0)
            c_dry = np.array([0.21, 0.15, 0.09])
            c_grn = np.array([0.12, 0.21, 0.055])
            c_st = c_grn * (1.0 - dry_mix) + c_dry * dry_mix
            c_st *= (0.62 + 0.38 * t)
            for j in range(seg):
                a = 2 * np.pi * j / seg
                d = np.array([np.cos(a), 0.0, np.sin(a)])
                j_var = 0.84 + 0.24 * ((j % 3) / 2.0)
                SP.append([cx + d[0] * rad, cy, cz + d[2] * rad])
                SN.append(d)
                SC.append((float(c_st[0] * j_var), float(c_st[1] * j_var), float(c_st[2] * j_var), 0.0))
                SU.append((j / seg, t * 2.5)); SU2.append((0.0, 0.0))
        for i in range(rings):
            for j in range(seg):
                a = base_s + i * seg + j; b = base_s + i * seg + (j + 1) % seg; c = a + seg; d = b + seg
                SI += [(a, c, b), (b, c, d)]
        top = np.array([ox + bx, H - 0.14, oz + bz])
        # Bắp chuối đỏ tía treo rủ trên thân chính
        if co_bap:
            bp = top + np.array([0.42, -0.58, 0.28])
            b0 = len(SP); sr, ss = 6, 6
            for ri in range(sr + 1):
                t = ri / sr
                rr = 0.11 * np.sin(t * np.pi) * (1.15 - 0.35 * t)
                py = bp[1] - t * 0.42
                for si_ in range(ss):
                    a = 2 * np.pi * si_ / ss
                    d = np.array([np.cos(a), 0.15 - 0.3 * t, np.sin(a)])
                    d /= np.linalg.norm(d)
                    SP.append([bp[0] + np.cos(a) * rr, py, bp[2] + np.sin(a) * rr])
                    SN.append(d); SC.append((0.36, 0.08, 0.11, 0.0)); SU.append((0.5, t)); SU2.append((0.0, 0.0))
            for ri in range(sr):
                for si_ in range(ss):
                    a = b0 + ri * ss + si_; b = b0 + ri * ss + (si_ + 1) % ss; c = a + ss; d = b + ss
                    SI += [(a, c, b), (b, c, d)]
        # Tàu lá chuối bản rộng uốn vòng cung mềm (+ 2 tàu lá khô nâu rủ sát thân cực thật!)
        for li in range(n_leaves + 2):
            is_dead = li >= n_leaves
            az = li * 2.39996 + rng.uniform(-0.22, 0.22)
            u_el = li / max(n_leaves - 1, 1) if not is_dead else 1.0
            el0 = np.radians(-42.0 + rng.uniform(-12, 8)) if is_dead else np.radians(66.0 - 72.0 * u_el + rng.uniform(-8, 8))
            L_leaf = rng.uniform(1.1, 1.45) if is_dead else rng.uniform(1.65, 2.35) * (0.85 + 0.15 * (H / 3.35))
            W_leaf = rng.uniform(0.24, 0.32) if is_dead else rng.uniform(0.38, 0.52)
            horiz = np.array([np.cos(az), 0.0, np.sin(az)])
            side = np.array([-horiz[2], 0.0, horiz[0]])
            g_var = rng.uniform(0.82, 1.18)
            c_leaf = np.array([0.28 * g_var, 0.20 * g_var, 0.10 * g_var]) if is_dead else np.array([0.105 * g_var, 0.24 * g_var, 0.052 * g_var])
            n_u = 7
            base_l = len(LP)
            for ku in range(n_u):
                t = ku / (n_u - 1)
                # Cuống lá vươn lên rồi rủ cong mềm về đầu lá
                dist_h = (0.18 + t * L_leaf) * np.cos(el0 * 0.45)
                y_arc = (0.18 + t * L_leaf) * np.sin(el0) - (0.58 + 0.38 * u_el) * L_leaf * (t ** 1.85)
                p_mid = top + horiz * dist_h + np.array([0.0, y_arc, 0.0])
                w = W_leaf * np.sin(np.clip((t - 0.08) / 0.92, 0.0, 1.0) * np.pi) ** 0.72 if t > 0.08 else 0.03
                # Pháp tuyến gần đúng hướng lên trên dọc theo độ cong lá
                up_n = np.array([-horiz[0] * (t - 0.35), 1.0, -horiz[2] * (t - 0.35)])
                up_n /= np.linalg.norm(up_n)
                # 3 điểm cắt ngang: mép trái (hơi vểnh V), gân giữa, mép phải
                for s_i, (s_w, y_v, uvx) in enumerate([(-w, 0.07 * w, 0.0), (0.0, -0.02 * w, 0.5), (w, 0.07 * w, 1.0)]):
                    LP.append(p_mid + side * s_w + np.array([0.0, y_v, 0.0]))
                    LN.append(up_n)
                    LC.append((*(c_leaf * (0.85 + 0.25 * t)), 0.0))
                    LU.append((uvx, t)); LU2.append((t, 0.0))
            for ku in range(n_u - 1):
                for s_i in range(2):
                    a = base_l + ku * 3 + s_i; b = a + 1; c = a + 3; d = b + 3
                    LI += [(a, c, b), (b, c, d)]
    SP = np.array(SP); SN = np.array(SN); SI = np.array(SI)
    LP = np.array(LP); LN = np.array(LN); LI = np.array(LI)
    stem_s = dict(pos=SP, nor=SN, idx=orient_godot(SP, SI, SN), col=np.array(SC), uv=np.array(SU), uv2=np.array(SU2))
    leaf_s = dict(pos=LP, nor=LN, idx=orient_godot(LP, LI, LN), col=np.array(LC), uv=np.array(LU), uv2=np.array(LU2))
    write_mesh("chuoi", [stem_s, leaf_s])

# ============================================================================ LÚA
def make_lua():
    rng = np.random.default_rng(7)
    pos, nor, uv2, idx, col = [], [], [], [], []
    for b in range(7):
        a = rng.uniform(0, 2 * np.pi); off = rng.uniform(0, 0.05)
        hgt = rng.uniform(0.55, 0.85); lean = rng.uniform(0.15, 0.4)
        d = np.array([np.cos(a), 0, np.sin(a)]); side = np.array([-d[2], 0, d[0]])
        base = len(pos); segs = 4
        for s in range(segs + 1):
            t = s / segs
            c = d * (off + lean * hgt * t * t) + np.array([0, hgt * t, 0])
            w = 0.011 * (1 - t) + 0.002
            for sg in (-1, 1):
                pos.append(c + side * w * sg); nor.append(np.array([0, 0.3, 0]) + d * 0.7); uv2.append((t, 0)); col.append((t, 0, 0, 1))
        for s in range(segs):
            i = base + s * 2
            idx += [(i, i + 2, i + 1), (i + 1, i + 2, i + 3)]
    pos = np.array(pos); nor = np.array(nor); nor /= np.linalg.norm(nor, axis=1, keepdims=True); idx = np.array(idx)
    write_mesh("lua", [dict(pos=pos, nor=nor, idx=orient_godot(pos, idx, nor), uv2=np.array(uv2), col=np.array(col))])

# ============================================================================ ĐỊA HÌNH
HALF = 1200.0; WL = -0.08; FX, FZ, R_AR = 75.0, 35.0, 21.0
VILLAGES = [(-420.0, -380.0), (520.0, 260.0), (-560.0, 520.0), (380.0, -560.0), (-150.0, 700.0)]
HILL = (700.0, -780.0)
PAGODA = (0.0, -175.0)

def rect_sd(x, z, hx, hz, cx=0.0, cz=0.0):
    dx = np.abs(x - cx) - hx; dz = np.abs(z - cz) - hz
    return np.sqrt(np.maximum(dx, 0) ** 2 + np.maximum(dz, 0) ** 2) + np.minimum(np.maximum(dx, dz), 0)

def arena_sd(x, z):
    """Đấu trường bò bo tròn 4 góc (R=21m) + bờ đất đắp tay uốn lượn tự nhiên (KHÔNG vuông góc 90 độ!)."""
    dx = np.abs(x) - (FX - R_AR)
    dz = np.abs(z) - (FZ - R_AR)
    base = np.sqrt(np.maximum(dx, 0) ** 2 + np.maximum(dz, 0) ** 2) + np.minimum(np.maximum(dx, dz), 0) - R_AR
    wobble = 2.1 * fbm(x / 22.0, z / 22.0, 3, 11) + 0.75 * fbm(x / 7.5, z / 7.5, 2, 13)
    return base + wobble

def road_cx(z):
    """Con đường đất làng uốn lượn tự nhiên từ sân đua lên Chùa Khmer."""
    t = np.clip((-z - 46.0) / 100.0, 0.0, 1.0)
    env = np.sin(t * np.pi)
    return (4.2 * np.sin((z + 46.0) * 0.042) + 1.3 * np.sin((z + 18.0) * 0.095)) * (0.25 + 0.75 * env)

def plot_coords(x, z):
    # Xoay nghiêng 28° + uốn sóng mạnh bờ ruộng hữu cơ (xóa hẳn ô vuông bàn cờ ở góc toàn cảnh!)
    w1 = 18.0 * np.sin(z * 0.009) + 12.5 * np.sin(x * 0.013) + 16.0 * fbm(x / 160.0, z / 160.0, 2, 19)
    w2 = 15.0 * np.sin(x * 0.011) + 11.0 * np.sin(z * 0.015) + 14.0 * fbm(x / 170.0, z / 170.0, 2, 23)
    u = x * 0.8829 + z * 0.4695 + w1
    v = -x * 0.4695 + z * 0.8829 + w2
    return u / 52.0, v / 34.0

def ground(x, z):
    """Trả về (độ cao, màu rgba). a = lượng lúa (shader thêm sợi lúa)."""
    x = np.asarray(x, float); z = np.asarray(z, float)
    r = arena_sd(x, z)
    pu, pv = plot_coords(x, z)
    iu = np.floor(pu); iv = np.floor(pv)
    dl = np.minimum((0.5 - np.abs(pu - iu - 0.5)) * 48.0, (0.5 - np.abs(pv - iv - 0.5)) * 31.0)
    dike = 0.30 * (1 - smoothstep(0.35, 1.15, dl))
    hsh = _hash(iu.astype(np.int64), iv.astype(np.int64), 3)
    ptype = np.select([hsh < 0.22, hsh < 0.52, hsh < 0.74, hsh < 0.9], [0, 1, 2, 3], 4)
    base = np.choose(ptype, [-0.20, -0.03, -0.03, 0.0, 0.04])
    pcols = np.array([[0.15, 0.11, 0.07, 0], [0.11, 0.28, 0.045, 1], [0.54, 0.45, 0.13, 1],
                      [0.24, 0.34, 0.08, 0.7], [0.16, 0.29, 0.07, 0.5]])
    col = pcols[ptype]
    dk = (dike / 0.30)[..., None]
    col = col * (1 - dk) + np.array([0.15, 0.26, 0.07, 0.0]) * dk
    h = base + dike + 0.03 * fbm(x / 6, z / 6, 3, 1)
    # vùng trống quanh sân (rạp, nhà dân gần sân, khán giả) có cỏ lẫn đất khô cao trên mặt nước
    t_open = smoothstep(32, 48, r)[..., None]
    h = h * t_open[..., 0] + (1 - t_open[..., 0]) * (0.24 + 0.07 * fbm(x / 11, z / 11, 2, 4))
    grass_patch = smoothstep(-0.1, 0.45, fbm(x / 8.5, z / 8.5, 3, 27))[..., None]
    trampled = (np.array([0.32, 0.26, 0.17, 0.0]) * (1 - grass_patch * 0.58)
                + np.array([0.16, 0.26, 0.08, 0.0]) * (grass_patch * 0.58)) * (0.85 + 0.18 * fbm(x / 4, z / 4, 2, 8)[..., None])
    col = col * t_open + trampled * (1 - t_open)
    # Gò đất xóm dân cư chạy dọc 2 bên đường đất cong lên Chùa Khmer (cao hẳn +0.28m -> CẤM nước trũng tràn vào sân nhà!)
    z_xom = smoothstep(-172.0, -148.0, z) * (1.0 - smoothstep(-52.0, -34.0, z))
    d_xom = np.abs(x - road_cx(z))
    m_xom = z_xom * (1.0 - smoothstep(26.0, 42.0, d_xom))
    h_xom = 0.28 + 0.06 * fbm(x / 12.0, z / 12.0, 2, 61)
    h = h * (1.0 - m_xom) + np.maximum(h, h_xom) * m_xom
    xg = smoothstep(-0.18, 0.36, fbm(x / 7.5, z / 7.5, 3, 63))[..., None]
    xom_col = (np.array([0.29, 0.24, 0.16, 0.0]) * (1.0 - xg * 0.68)
               + np.array([0.14, 0.25, 0.07, 0.0]) * (xg * 0.68)) * (0.86 + 0.16 * fbm(x / 4.0, z / 4.0, 2, 65)[..., None])
    col = col * (1.0 - m_xom[..., None]) + xom_col * m_xom[..., None]
    # Bờ đất sân đua đắp tay thoai thoải hữu cơ (dốc lên mượt 5.0 m, đỉnh bờ lượn sóng, hạ dốc 6.0 m — KHÔNG bậc vuông!)
    crest_var = 0.86 + 0.16 * fbm(x / 12.0, z / 12.0, 2, 31)
    up_slope = -0.60 + (crest_var + 0.60) * smoothstep(-1.0, 4.4, r)
    dn_slope = crest_var - (crest_var - 0.18) * smoothstep(6.2, 12.8, r)
    ring = np.where(r < 5.0, up_slope, dn_slope)
    h = np.where(r < -1.0, -0.60, np.where(r < 13.0, ring, h))
    bank_grass = smoothstep(1.2, 5.5, r) * smoothstep(-0.15, 0.40, fbm(x / 7.0, z / 7.0, 3, 41))
    bank_col = (np.array([0.28, 0.22, 0.14, 0.0]) * (1 - bank_grass[..., None] * 0.62)
                + np.array([0.15, 0.25, 0.07, 0.0]) * (bank_grass[..., None] * 0.62))
    inring = ((r >= -1.0) & (r < 12.5))[..., None]
    col = np.where(inring, bank_col, col)
    # đường đất uốn lượn mềm + mép cỏ ăn lấn tự nhiên (ra chùa + ngang)
    def road(d, hh=0.42, w=2.8):
        return hh * (1 - smoothstep(w, w + 3.4, d))
    edge_n = 0.85 * fbm(x / 5.5, z / 5.5, 2, 53)
    rd1 = np.where(z < -FZ - 7, road(np.abs(x - road_cx(z)) + edge_n), 0.0)
    rd2 = road(np.abs(z + 260 + 6.0 * np.sin(x * 0.012)) + edge_n)
    rd = np.maximum(rd1, rd2)
    road_blend = smoothstep(0.14, 0.36, rd)[..., None]
    h = np.where(rd > 0.005, np.maximum(h, rd), h)
    road_col = np.array([0.44, 0.35, 0.24, 0.0]) * (0.86 + 0.24 * fbm(x / 3.5, z / 3.5, 2, 59)[..., None])
    col = col * (1 - road_blend) + road_col * road_blend
    # kênh
    dc = np.abs(z - 330)
    h = np.where(dc < 6, -1.5, np.where(dc < 9, np.maximum(h, 0.5), h))
    col = np.where((dc < 9)[..., None], np.array([0.24, 0.27, 0.12, 0.0]), col)
    # chùa
    dp = rect_sd(x, z, 38, 32, PAGODA[0], PAGODA[1])
    tp = (1 - smoothstep(0, 6, dp))
    h = h * (1 - tp) + 0.6 * tp
    col = np.where((dp < 2)[..., None], np.array([0.30, 0.34, 0.14, 0.0]), col)
    # gò làng
    for (vx, vz) in VILLAGES:
        dv = np.sqrt((x - vx) ** 2 + (z - vz) ** 2)
        tv = 1 - smoothstep(45, 75, dv)
        h = np.where(tv > 0.005, np.maximum(h, 0.7 * tv + 0.1 * fbm(x / 9, z / 9, 2, 6) * tv), h)
        col = np.where((tv > 0.5)[..., None], np.array([0.22, 0.27, 0.10, 0.0]), col)
    # đồi đá
    dh = np.sqrt((x - HILL[0]) ** 2 + (z - HILL[1]) ** 2)
    hill = 90 * np.exp(-(dh / 190) ** 2) * (0.8 + 0.4 * ridged(x / 120, z / 120, 4, 2))
    h = h + hill
    rock = smoothstep(18, 45, hill)[..., None]
    col = col * (1 - rock) + np.array([0.30, 0.29, 0.26, 0.0]) * rock * (0.8 + 0.3 * fbm(x / 15, z / 15, 3, 9)[..., None])
    hillg = (smoothstep(1.5, 8, hill) * (1 - rock[..., 0]))[..., None]
    col = col * (1 - hillg) + np.array([0.12, 0.19, 0.07, 0.0]) * hillg
    # mép bản đồ
    e = np.maximum(np.abs(x), np.abs(z))
    f = smoothstep(1060, 1195, e)
    h = h * (1 - f) + (-0.25) * f
    return h, col

def make_dia_hinh():
    N = 360; a = 0.12
    t = np.linspace(-1, 1, N + 1)
    g = HALF * (a * t + (1 - a) * t ** 3)
    X, Z = np.meshgrid(g, g, indexing="xy")
    Hh, col = ground(X, Z)
    pos = np.stack([X, Hh, Z], -1).reshape(-1, 3)
    idx = []
    ii = np.arange((N + 1) * (N + 1)).reshape(N + 1, N + 1)
    a_ = ii[:-1, :-1].ravel(); b_ = ii[:-1, 1:].ravel(); c_ = ii[1:, :-1].ravel(); d_ = ii[1:, 1:].ravel()
    idx = np.concatenate([np.stack([a_, c_, b_], 1), np.stack([b_, c_, d_], 1)])
    nor = vertex_normals(pos, idx)
    nor = np.where(nor[:, 1:2] < 0, -nor, nor)
    write_mesh("dia_hinh", [dict(pos=pos, nor=nor, idx=orient_godot(pos, idx, nor), col=col.reshape(-1, 4))])

def make_dong_xa():
    R0, R1, nr, ns = 1100.0, 12000.0, 48, 96
    rr = R0 * (R1 / R0) ** np.linspace(0, 1, nr + 1)
    th = np.linspace(0, 2 * np.pi, ns, endpoint=False)
    Rr, Th = np.meshgrid(rr, th, indexing="ij")
    X = Rr * np.cos(Th); Z = Rr * np.sin(Th)
    Y = -0.3 + smoothstep(1700, 2300, Rr) * 0.3
    n1 = fbm(X / 180, Z / 180, 4, 21)
    c = np.stack([0.11 + 0.09 * n1, 0.25 + 0.06 * n1, 0.055 + 0.02 * n1, np.zeros_like(n1)], -1)
    gold = smoothstep(0.15, 0.45, fbm(X / 400, Z / 400, 3, 33))[..., None]
    c = c * (1 - gold) + np.array([0.46, 0.39, 0.12, 0]) * gold
    pos = np.stack([X, Y, Z], -1).reshape(-1, 3)
    ii = np.arange((nr + 1) * ns).reshape(nr + 1, ns)
    a_ = ii[:-1].ravel(); b_ = np.roll(ii, -1, 1)[:-1].ravel(); c_ = ii[1:].ravel(); d_ = np.roll(ii, -1, 1)[1:].ravel()
    idx = np.concatenate([np.stack([a_, c_, b_], 1), np.stack([b_, c_, d_], 1)])
    nor = np.tile([0.0, 1.0, 0.0], (len(pos), 1))
    write_mesh("dong_xa", [dict(pos=pos, nor=nor, idx=orient_godot(pos, idx, nor), col=c.reshape(-1, 4))])

def make_nui():
    """Dãy Bảy Núi thật từ dữ liệu SRTM DEM An Giang (Núi Cấm 701m, Cô Tô 599m, Dài 592m, Tà Pạ)."""
    dem_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../art_source/map/dem_bay_nui.npy")
    meta_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../art_source/map/dem_bay_nui.json")
    if os.path.exists(dem_path) and os.path.exists(meta_path):
        meta = json.load(open(meta_path))
        dem = np.load(dem_path).astype(np.float64)
        H_img, W_img = dem.shape
        m_px = float(meta["m_per_px"])
        # Tâm đồng Tri Tôn (gần sân đua bò chùa Tà Pạ): lat 10.415, lon 105.005
        r0 = (meta["lat1"] - 10.415) / (meta["lat1"] - meta["lat0"]) * H_img
        c0 = (105.005 - meta["lon0"]) / (meta["lon1"] - meta["lon0"]) * W_img
        # Lưới tròn log-radial từ r = 1050 m tới 12500 m quanh đồng Tri Tôn
        nr, ns = 128, 256
        rr = 1050.0 * (12500.0 / 1050.0) ** np.linspace(0, 1, nr + 1)
        th = np.linspace(0, 2 * np.pi, ns, endpoint=False)
        Rr, Th = np.meshgrid(rr, th, indexing="ij")
        X = Rr * np.cos(Th)
        Z = Rr * np.sin(Th)
        # Xoay nhẹ 35° để Núi Cô Tô + Núi Cấm hiện nổi bật ngay hướng nhìn chính
        ang = np.radians(35.0)
        ex = X * np.cos(ang) - Z * np.sin(ang)
        ez = X * np.sin(ang) + Z * np.cos(ang)
        # Nội suy song tuyến trên DEM
        cc = np.clip(c0 + ex / m_px, 0, W_img - 1.001)
        rr_i = np.clip(r0 + ez / m_px, 0, H_img - 1.001)
        ci = cc.astype(np.int64); ri = rr_i.astype(np.int64)
        fc = cc - ci; fr = rr_i - ri
        elev = (dem[ri, ci] * (1 - fc) * (1 - fr) + dem[ri, ci + 1] * fc * (1 - fr)
                + dem[ri + 1, ci] * (1 - fc) * fr + dem[ri + 1, ci + 1] * fc * fr)
        # Chỉ giữ phần núi nhô trên mặt đồng (~12 m), kéo mượt vào đồng phẳng quanh sân
        mt_h = np.maximum(elev - 14.0, 0.0) * 1.18
        fade_in = smoothstep(1150.0, 2100.0, Rr)
        fade_out = 1.0 - smoothstep(10500.0, 12500.0, Rr)
        detail = ridged(X / 260.0, Z / 260.0, 4, 19) * smoothstep(20.0, 140.0, mt_h) * 24.0
        Y = (mt_h + detail) * fade_in * fade_out - 2.0 * (1.0 - smoothstep(2.0, 25.0, mt_h * fade_in))
        pos = np.stack([X, Y, Z], -1).reshape(-1, 3)
        ii = np.arange((nr + 1) * ns).reshape(nr + 1, ns)
        a_ = ii[:-1].ravel(); b_ = np.roll(ii, -1, 1)[:-1].ravel()
        c_ = ii[1:].ravel(); d_ = np.roll(ii, -1, 1)[1:].ravel()
        idx = np.concatenate([np.stack([a_, c_, b_], 1), np.stack([b_, c_, d_], 1)])
        # Bỏ các tam giác phẳng dưới mặt đồng để nhẹ GPU
        keep_tri = (pos[idx[:, 0], 1] > -1.2) | (pos[idx[:, 1], 1] > -1.2) | (pos[idx[:, 2], 1] > -1.2)
        idx = idx[keep_tri]
        nor = vertex_normals(pos, idx)
        nor = np.where(nor[:, 1:2] < 0, -nor, nor)
        n1 = fbm(X / 110.0, Z / 110.0, 3, 7).reshape(-1)
        rock = smoothstep(0.32, 0.62, 1.0 - nor[:, 1])
        jungle = np.stack([0.085 + 0.03 * n1, 0.145 + 0.045 * n1, 0.055 + 0.02 * n1], -1)
        granite = np.stack([0.32 + 0.05 * n1, 0.30 + 0.05 * n1, 0.26 + 0.04 * n1], -1)
        rgb = jungle * (1 - rock[:, None]) + granite * rock[:, None]
        col = np.concatenate([rgb, rock[:, None]], axis=1)
        write_mesh("nui", [dict(pos=pos, nor=nor, idx=orient_godot(pos, idx, nor), col=col)])
        return
    # Fallback núi thủ tục nếu chưa có DEM
    MT = [(-2300, 600, 430, 900, 650, 1), (5200, -6200, 710, 2600, 2000, 2), (-4200, -4300, 560, 2400, 900, 3)]
    surfs_pos, surfs_col, surfs_idx, off = [], [], [], 0
    for (cx, cz, H, rx, rz, sd) in MT:
        nr, ns = 70, 110
        rr = np.linspace(0, 1.35, nr + 1); th = np.linspace(0, 2 * np.pi, ns, endpoint=False)
        Rr, Th = np.meshgrid(rr, th, indexing="ij")
        lx = Rr * np.cos(Th) * rx; lz = Rr * np.sin(Th) * rz
        rn = np.sqrt((lx / rx) ** 2 + (lz / rz) ** 2)
        prof = np.exp(-rn ** 2 * 2.2) * (1 - smoothstep(1.0, 1.35, rn))
        Y = H * prof * (0.55 + 0.75 * ridged(lx / (rx * 0.45), lz / (rz * 0.45), 6, sd)) - 6 * smoothstep(1.1, 1.35, Rr)
        pos = np.stack([cx + lx, Y, cz + lz], -1).reshape(-1, 3)
        ii = np.arange((nr + 1) * ns).reshape(nr + 1, ns)
        idx = np.concatenate([np.stack([ii[:-1].ravel(), ii[1:].ravel(), np.roll(ii, -1, 1)[:-1].ravel()], 1),
                              np.stack([np.roll(ii, -1, 1)[:-1].ravel(), ii[1:].ravel(), np.roll(ii, -1, 1)[1:].ravel()], 1)])
        col = np.tile([0.10, 0.16, 0.07, 0.0], (len(pos), 1))
        surfs_pos.append(pos); surfs_col.append(col); surfs_idx.append(idx + off); off += len(pos)
    pos = np.concatenate(surfs_pos); col = np.concatenate(surfs_col); idx = np.concatenate(surfs_idx)
    nor = vertex_normals(pos, idx); nor = np.where(nor[:, 1:2] < 0, -nor, nor)
    write_mesh("nui", [dict(pos=pos, nor=nor, idx=orient_godot(pos, idx, nor), col=col)])

# ============================================================================ BỐ TRÍ
def make_bo_tri():
    rng = np.random.default_rng(42)
    palms, trees, rice, houses = [], [], [], []
    def gh(x, z): return float(ground(np.array([x]), np.array([z]))[0][0])
    def ok(x, z, clear=30):
        if arena_sd(np.array(x), np.array(z)) < clear: return False
        if abs(z - 330) < 10: return False
        return True
    def add_palm(x, z, s=1.0):
        palms.append([x, gh(x, z), z, rng.uniform(0, 6.283), s * rng.uniform(0.76, 1.26), int(rng.integers(0, 3))])
    # cụm thốt nốt tự nhiên quanh đường bao bầu dục sân đua (nhóm 2-3 cây, không đứng đều như lính!)
    for i in range(38):
        ang = (i / 38.0) * 2 * np.pi + rng.uniform(-0.08, 0.08)
        rx = FX + 18 + rng.uniform(-4, 10)
        rz = FZ + 18 + rng.uniform(-4, 10)
        x = rx * np.cos(ang); z = rz * np.sin(ang)
        if abs(x - float(road_cx(np.array(z)))) < 11 and z < 0: continue
        if rng.random() < 0.78:
            add_palm(x, z)
            if rng.random() < 0.35:
                add_palm(x + rng.uniform(-5, 5), z + rng.uniform(-5, 5), 0.88)
    # dọc đường đất uốn lượn (so le bất đối xứng tự nhiên, không hai hàng gương!)
    for zz in np.arange(-FZ - 26, -1150, -15):
        cx = float(road_cx(np.array(zz)))
        for sx in (-1.0, 1.0):
            if rng.random() < 0.55 and not (-215 < zz < -135):
                add_palm(cx + sx * rng.uniform(7.5, 13.5), zz + rng.uniform(-4.0, 4.0))
    for xx in np.arange(-1100, 1100, 26):
        if rng.random() < 0.42 and abs(xx) > 22:
            zc = -265.0 + 28.0 * np.sin(xx * 0.009) + rng.uniform(-16.0, 16.0)
            add_palm(xx + rng.uniform(-8, 8), zc)
    # trên bờ ruộng
    for _ in range(1400):
        x, z = rng.uniform(-1050, 1050, 2)
        pu, pv = plot_coords(np.array(x), np.array(z))
        # dời về bờ gần nhất
        fu = pu - np.floor(pu); fv = pv - np.floor(pv)
        if min(fu, 1 - fu) * 46 > 1.0 and min(fv, 1 - fv) * 29 > 1.0:
            continue
        if not ok(x, z, 35): continue
        if np.hypot(x - HILL[0], z - HILL[1]) < 260: continue
        if rng.random() < 0.6: add_palm(x, z)
    for _ in range(9000):
        if len(palms) > 620: break
        x, z = rng.uniform(-1050, 1050, 2)
        u, v = plot_coords(np.array(x), np.array(z))
        if (min(u % 1, 1 - u % 1) * 46 < 0.6 or min(v % 1, 1 - v % 1) * 29 < 0.6) and ok(x, z, 40) \
                and np.hypot(x - HILL[0], z - HILL[1]) > 260 and rng.random() < 0.5:
            add_palm(x, z)
    # chùa + làng
    for _ in range(26):
        x = PAGODA[0] + rng.uniform(-36, 36); z = PAGODA[1] + rng.uniform(-30, 30)
        if abs(x) > 18 or abs(z - PAGODA[1]) > 18: add_palm(x, z)
        else:
            trees.append([x + 20 * np.sign(x + 1e-3), gh(x, z), z, rng.uniform(0, 6.28), rng.uniform(0.8, 1.2), int(rng.integers(0, 2))])
    for (vx, vz) in VILLAGES:
        for _ in range(28):
            a = rng.uniform(0, 6.283); d = rng.uniform(5, 55)
            x, z = vx + d * np.cos(a), vz + d * np.sin(a)
            trees.append([x, gh(x, z), z, rng.uniform(0, 6.28), rng.uniform(0.7, 1.3), int(rng.integers(0, 2))])
        for _ in range(8): add_palm(vx + rng.uniform(-60, 60), vz + rng.uniform(-60, 60))
        for _ in range(11):
            a = rng.uniform(0, 6.283); d = rng.uniform(8, 38)
            x, z = vx + d * np.cos(a), vz + d * np.sin(a)
            houses.append([x, gh(x, z), z, float(rng.choice([0, 1.5708, 3.1416, 4.712]) + rng.uniform(-0.15, 0.15)), int(rng.integers(0, 3))])
    for xx in np.arange(-1100, 1100, 9):
        if rng.random() < 0.35:
            z = 330 + rng.choice([-11, 11]) + rng.uniform(-2, 2)
            trees.append([xx, gh(xx, z), z, rng.uniform(0, 6.28), rng.uniform(0.6, 1.0), int(rng.integers(0, 2))])
    # Dải rừng cây phum sóc & bụi tre dày nhiều tầng phủ kín chân trời Bắc / Đông Bắc / Đông (xóa sạch đường chân trời phẳng ở góc 02!)
    for (r0, r1, count, sc_lo, sc_hi) in [
        (290.0, 520.0, 140, 1.15, 1.95),
        (520.0, 820.0, 160, 1.55, 2.55),
        (820.0, 1100.0, 120, 1.90, 3.10),
    ]:
        for _ in range(count):
            ang = rng.uniform(-2.45, 0.45) # Phủ từ Tây Bắc (-140°) qua Bắc (-90°), Đông Bắc (-45°) tới Đông (+26°)
            dist = rng.uniform(r0, r1)
            x = dist * np.cos(ang); z = dist * np.sin(ang)
            if np.hypot(x - HILL[0], z - HILL[1]) < 220: continue
            if abs(x - float(road_cx(np.array(z)))) < 24 and z > -210: continue
            trees.append([x, gh(x, z), z, rng.uniform(0, 6.28), rng.uniform(sc_lo, sc_hi), int(rng.integers(0, 2))])
            if rng.random() < 0.38:
                add_palm(x + rng.uniform(-18, 18), z + rng.uniform(-18, 18), rng.uniform(1.0, 1.35))
    # lúa gần sân
    step = 1.5
    for x in np.arange(-240, 240, step):
        zs = np.arange(-200, 200, step)
        xs = np.full_like(zs, x) + rng.uniform(-0.35, 0.35, zs.size)
        zj = zs + rng.uniform(-0.35, 0.35, zs.size)
        r = arena_sd(xs, zj)
        msk = (r > 38) & (np.hypot(xs, zj) < 230)
        if not msk.any(): continue
        xs = xs[msk]; zj = zj[msk]
        pu, pv = plot_coords(xs, zj)
        iu = np.floor(pu); iv = np.floor(pv)
        dl = np.minimum((0.5 - np.abs(pu - iu - 0.5)) * 46.0, (0.5 - np.abs(pv - iv - 0.5)) * 29.0)
        hsh = _hash(iu.astype(np.int64), iv.astype(np.int64), 3)
        keep = (dl > 1.1) & (hsh >= 0.22) & (hsh < 0.74) & (np.abs(xs) > 6)
        hh, _ = ground(xs, zj)
        for i in np.nonzero(keep)[0]:
            rice.append([float(xs[i]), float(hh[i]), float(zj[i]), float(rng.uniform(0, 6.28)), float(rng.uniform(0.8, 1.2)), 1.0 if hsh[i] >= 0.52 else 0.0])
    data = dict(palms=palms, trees=trees, rice=rice, houses=houses, water_level=WL, field=[FX, FZ], dike_top=0.9,
                pagoda=[PAGODA[0], 0.6, PAGODA[1]])
    with open(os.path.join(OUT, "bo_tri.json"), "w") as f: json.dump(data, f, default=float)
    log(f"bo_tri: {len(palms)} thốt nốt, {len(trees)} cây, {len(rice)} bụi lúa, {len(houses)} nhà")

if __name__ == "__main__":
    import tao_bo_bay_nui, tao_nhan_vat_mh
    only = set(sys.argv[1:])
    jobs = [("bo", tao_bo_bay_nui.make_bo_bay_nui),
            ("nai", tao_nhan_vat_mh.make_nai_mh),
            ("nguoi", lambda: (tao_nhan_vat_mh.make_khan_gia_mh(False, "nguoi_nam"), tao_nhan_vat_mh.make_khan_gia_mh(True, "nguoi_nu"))),
            ("thot_not", lambda: [make_thot_not(i) for i in range(3)]), ("cay", lambda: [make_cay(i) for i in range(2)]),
            ("chuoi", make_chuoi), ("co_nang", make_co_nang), ("lua", make_lua), ("dia_hinh", make_dia_hinh), ("dong_xa", make_dong_xa), ("nui", make_nui), ("bo_tri", make_bo_tri)]
    for name, fn in jobs:
        if not only or name in only:
            fn()
    log("XONG ->", os.path.normpath(OUT))
