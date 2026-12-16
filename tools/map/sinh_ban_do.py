#!/usr/bin/env python3
"""Sinh dữ liệu bản đồ "Đua Bò Bảy Núi" từ địa hình thật + OSM.

Đầu vào : art_source/map/dem_bay_nui.npy (SRTM), osm_bay_nui.json (đường, kênh, ao, chùa - © OpenStreetMap)
Đầu ra  : game/assets/map/dia_hinh/
  gan_height.r32 / gan_control.r32 / gan_color.png  - vùng gần 3072x3072 m @1 m (Terrain3D)
  xa_height.r32 / xa_albedo.png / xa_normal.png     - toàn vùng Bảy Núi ~31x40 km (mesh nền xa)
  ban_do.json                                       - ruộng, kênh, ao, cây, nhà, chùa, hàng cây xa...
Quy ước: 1 đơn vị = 1 m, +X = Đông, -Z = Bắc, y = 0 là mặt sân đua.
"""
import json, math, os, time
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = os.path.join(ROOT, "art_source", "map")
OUT = os.path.join(ROOT, "game", "assets", "map", "dia_hinh")
HALF = 1536                       # vùng gần: [-1536, 1536) m
N = HALF * 2
TARGET = (105.003, 10.422)        # khu sân đua bò Tà Pạ - Soài Chek (Tri Tôn), xấp xỉ
FIELD_HU, FIELD_HV = 75.0, 30.0   # sân đua 150 x 60 m
BELT_R = 16000.0                  # bán kính vẽ hàng cây xa
rng = np.random.default_rng(1977)
T0 = time.time()


def log(*a):
    print("[%5.1fs]" % (time.time() - T0), *a, flush=True)


# ------------------------------------------------------------------ tiện ích số
def box1d(a, r, axis):
    pad = [(0, 0)] * a.ndim
    pad[axis] = (r + 1, r)
    c = np.cumsum(np.pad(a, pad, mode="edge"), axis=axis, dtype=np.float64)
    n = a.shape[axis]
    hi = np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=axis)
    lo = np.take(c, np.arange(0, n), axis=axis)
    return ((hi - lo) / (2 * r + 1)).astype(np.float32)


def blur(a, r, it=3):
    a = a.astype(np.float32)
    if r <= 0:
        return a
    for _ in range(it):
        a = box1d(box1d(a, r, 0), r, 1)
    return a


def sample(img, x, y):
    h, w = img.shape
    x = np.clip(x, 0, w - 1.001)
    y = np.clip(y, 0, h - 1.001)
    x0 = x.astype(np.int32); y0 = y.astype(np.int32)
    fx = (x - x0).astype(np.float32); fy = (y - y0).astype(np.float32)
    a = img[y0, x0]; b = img[y0, x0 + 1]; c = img[y0 + 1, x0]; d = img[y0 + 1, x0 + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def hash2(ix, iy, seed):
    h = (np.asarray(ix, np.int64) * 374761393 + np.asarray(iy, np.int64) * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    h = h ^ (h >> 16)
    return (h & 0xFFFFFF).astype(np.float32) / 16777216.0


def vnoise(x, y, seed):
    fx0 = np.floor(x); fy0 = np.floor(y)
    fx = (x - fx0).astype(np.float32); fy = (y - fy0).astype(np.float32)
    ix = fx0.astype(np.int64); iy = fy0.astype(np.int64)
    u = fx * fx * (3 - 2 * fx); v = fy * fy * (3 - 2 * fy)
    a = hash2(ix, iy, seed); b = hash2(ix + 1, iy, seed)
    c = hash2(ix, iy + 1, seed); d = hash2(ix + 1, iy + 1, seed)
    return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v


def fbm(x, y, octaves, seed):
    s, amp, tot = 0.0, 1.0, 0.0
    for i in range(octaves):
        s = s + vnoise(x * (2 ** i), y * (2 ** i), seed + i * 17) * amp
        tot += amp
        amp *= 0.5
    return s / tot


# ------------------------------------------------------------------ DEM
meta = json.load(open(os.path.join(SRC, "dem_bay_nui.json")))
dem = np.load(os.path.join(SRC, "dem_bay_nui.npy")).astype(np.float32)
M = meta["m_per_px"]
Z = meta["zoom"]
TX0, TY0 = meta["tile_origin"]
PX0, PY0 = meta["px_origin"]
DH, DW = dem.shape


def lonlat_px(lon, lat):
    n = 2 ** Z
    lon = np.asarray(lon, np.float64); lat = np.asarray(lat, np.float64)
    x = (lon + 180.0) / 360.0 * n
    y = (1.0 - np.arcsinh(np.tan(np.radians(lat))) / np.pi) / 2.0 * n
    return (x - TX0) * 256 - PX0, (y - TY0) * 256 - PY0


log("Làm sạch DEM", dem.shape)
dem = np.maximum(dem, 0.0)
light = blur(dem, 1, 2)
plain = blur(np.minimum(light, 14.0), 12)
rel = light - plain
mnt = blur(smoothstep(6.0, 18.0, blur(rel, 2, 2)), 1, 2)
far_h = plain + mnt * np.maximum(rel, 0.0)

# ------------------------------------------------------------------ OSM
osm = json.load(open(os.path.join(SRC, "osm_bay_nui.json")))["elements"]
ROAD_W = {"motorway": 22, "trunk": 11, "primary": 9, "secondary": 8, "tertiary": 6.5,
          "unclassified": 5, "residential": 3.5, "track": 3}
VILLAGE_HW = {"trunk": 42, "primary": 42, "secondary": 42, "tertiary": 38, "unclassified": 30,
              "residential": 28}
roads, canals, ponds, pagodas = [], [], [], []
for e in osm:
    t = e.get("tags", {})
    g = e.get("geometry")
    if e["type"] == "node" or (g is None and "center" in e):
        if t.get("amenity") == "place_of_worship":
            lat = e.get("lat", e.get("center", {}).get("lat")); lon = e.get("lon", e.get("center", {}).get("lon"))
            if lat is not None:
                pagodas.append((lon, lat, t.get("name", "chùa")))
        continue
    if not g:
        continue
    lon = np.array([p["lon"] for p in g]); lat = np.array([p["lat"] for p in g])
    px, py = lonlat_px(lon, lat)
    if t.get("amenity") == "place_of_worship":
        pagodas.append((float(lon.mean()), float(lat.mean()), t.get("name", "chùa")))
    elif "highway" in t and t["highway"] in ROAD_W:
        w = ROAD_W[t["highway"]]
        try:
            w = float(t.get("width", w))
        except ValueError:
            pass
        roads.append(dict(k=t["highway"], w=w, px=px, py=py))
    elif t.get("waterway") in ("canal", "river", "stream", "ditch", "drain"):
        w = {"canal": 12.0, "river": 40.0, "stream": 4.0}.get(t["waterway"], 3.0)
        try:
            w = float(t.get("width", w))
        except ValueError:
            pass
        canals.append(dict(w=min(w, 60.0), px=px, py=py))
    elif t.get("natural") == "water" or t.get("landuse") in ("reservoir", "basin"):
        if len(g) > 3 and g[0] == g[-1]:
            ponds.append(dict(px=px, py=py))
log("OSM: %d đường, %d kênh, %d ao/hồ, %d chùa" % (len(roads), len(canals), len(ponds), len(pagodas)))

# hướng chủ đạo của kênh quanh sân -> hướng lưới ruộng
tpx, tpy = lonlat_px(*TARGET)
hist = np.zeros(90)
for c in canals:
    dx = np.diff(c["px"]); dy = np.diff(c["py"])
    mx = (c["px"][:-1] + c["px"][1:]) / 2 - tpx; my = (c["py"][:-1] + c["py"][1:]) / 2 - tpy
    near = np.hypot(mx, my) * M < 8000
    ang = (np.degrees(np.arctan2(dy, dx)) % 90).astype(int) % 90
    np.add.at(hist, ang[near], np.hypot(dx, dy)[near])
hist = np.convolve(np.concatenate([hist[-5:], hist, hist[:5]]), np.ones(5) / 5, "same")[5:-5]
THETA = math.radians(float(np.argmax(hist)))
CT, ST = math.cos(THETA), math.sin(THETA)
log("Hướng lưới ruộng theo kênh: %.1f độ" % math.degrees(THETA))

# ------------------------------------------------------------------ chọn vị trí sân đua
def ve_mask(shape, scale, ox, oy, items, kind):
    """Vẽ mask đường/kênh lên ảnh L. (ox, oy) = toạ độ pixel DEM ứng với pixel (0,0); scale = px ảnh / px DEM."""
    im = Image.new("L", (shape[1], shape[0]), 0)
    d = ImageDraw.Draw(im)
    for it in items:
        xs = (it["px"] - ox) * scale; ys = (it["py"] - oy) * scale
        if kind == "poly":
            d.polygon(list(zip(xs.tolist(), ys.tolist())), fill=255)
        else:
            w = it[kind] if isinstance(kind, str) else kind(it)
            wpx = max(1, int(round(w / M * scale)))
            d.line(list(zip(xs.tolist(), ys.tolist())), fill=255, width=wpx, joint="curve")
    return np.asarray(im, np.float32) / 255.0


# raster thô (DEM px) để chọn vị trí
coarse_block = np.maximum.reduce([
    ve_mask(dem.shape, 1.0, 0, 0, roads, lambda it: it["w"] + 2 * M),
    ve_mask(dem.shape, 1.0, 0, 0, canals, lambda it: it["w"] + 2 * M),
    ve_mask(dem.shape, 1.0, 0, 0, ponds, "poly")])
best = None
for dy in range(-60, 61, 2):
    for dx in range(-60, 61, 2):
        cx, cy = tpx + dx, tpy + dy
        ix, iy = int(cx), int(cy)
        win = (slice(iy - 9, iy + 10), slice(ix - 9, ix + 10))
        if coarse_block[win].max() > 0 or mnt[win].max() > 0.05:
            continue
        flat = float(light[win].std())
        rd = float(np.min(np.hypot(*(np.argwhere(coarse_block[iy - 30:iy + 31, ix - 30:ix + 31] > 0) - 30).T))) \
            if coarse_block[iy - 30:iy + 31, ix - 30:ix + 31].max() > 0 else 99
        score = math.hypot(dx, dy) * M / 400 + flat + max(0, rd - 14) * 0.15
        if best is None or score < best[0]:
            best = (score, cx, cy)
_, PCX, PCY = best
HREF = float(sample(plain, np.array([PCX]), np.array([PCY]))[0])
n = 2 ** Z
flon = ((PCX + PX0) / 256 + TX0) / n * 360 - 180
flat_ = math.degrees(math.atan(math.sinh(math.pi * (1 - 2 * ((PCY + PY0) / 256 + TY0) / n))))
log("Sân đua tại %.5f N, %.5f E; cao độ thật %.1f m" % (flat_, flon, HREF))


def px_to_world(px, py):
    return (np.asarray(px) - PCX) * M, (np.asarray(py) - PCY) * M


def world_to_px(x, z):
    return PCX + np.asarray(x) / M, PCY + np.asarray(z) / M


# ------------------------------------------------------------------ lưới ô ruộng
BU, BV = 700.0, 1000.0


def o_ruong(u, v):
    u = np.asarray(u, np.float64); v = np.asarray(v, np.float64)
    bu = np.floor(u / BU); bv = np.floor(v / BV)
    ws = 28 + 22 * hash2(bu, bv, 11)
    uu = u - bu * BU
    s = np.floor(uu / ws)
    ks = bu * 131 + s
    pl = 70 + 100 * hash2(ks, bv, 12)
    off = hash2(ks, bv, 13) * pl
    vb = v - bv * BV
    vv = vb + off
    p = np.floor(vv / pl)
    du = np.minimum.reduce([uu - s * ws, (s + 1) * ws - uu, BU - uu])
    dv = np.minimum.reduce([vv - p * pl, (p + 1) * pl - vv, vb, BV - vb])
    key = (((bu + 4096) * 8192 + (bv + 4096)) * 64 + s) * 64 + (p + 8)
    st = hash2(ks * 977 + p, bv, 21)
    return np.minimum(du, dv), key.astype(np.int64), st, du, dv, (bu, bv, s, p, ws, pl, off)


def trang_thai(st):
    # 0 = lúa xanh (có nước dưới gốc), 1 = ruộng ngập nước, 2 = bỏ hoá / cỏ
    return np.where(st < 0.58, 0, np.where(st < 0.84, 1, 2))


# ------------------------------------------------------------------ RASTER VÙNG GẦN
log("Raster vùng gần 3072x3072 @1m")
gx0, gy0 = world_to_px(-HALF, -HALF)          # pixel DEM ứng với góc vùng gần
SC = M                                          # px ảnh / px DEM (1 m/px)
shp = (N, N)
m_road = ve_mask(shp, SC, gx0, gy0, roads, "w")
m_canal = ve_mask(shp, SC, gx0, gy0, canals, "w")
m_bank = ve_mask(shp, SC, gx0, gy0, canals, lambda it: it["w"] + 10)
m_pond = ve_mask(shp, SC, gx0, gy0, ponds, "poly")
vroads = [r for r in roads if r["k"] in VILLAGE_HW]
m_vil = ve_mask(shp, SC, gx0, gy0, vroads, lambda it: VILLAGE_HW[it["k"]] * 2)

# đường đất nối sân đua với đường gần nhất
ys, xs = np.nonzero(m_road > 0.5)
dd = np.hypot(xs - HALF, ys - HALF)
far_enough = dd > 60
j = np.argmin(np.where(far_enough, dd, 1e9))
ACCESS = (float(xs[j] - HALF), float(ys[j] - HALF))
im = Image.fromarray((m_road * 255).astype(np.uint8)); d = ImageDraw.Draw(im)
d.line([(HALF, HALF), (xs[j], ys[j])], fill=255, width=5)
m_road = np.asarray(im, np.float32) / 255.0

# chùa trong vùng gần -> khuôn viên chùa (cây to, sân đất)
chua = []
for lon, lat, name in pagodas:
    px, py = lonlat_px(lon, lat)
    x, z = px_to_world(px, py)
    if abs(x) < HALF - 120 and abs(z) < HALF - 120 and math.hypot(x, z) > 140:
        chua.append([float(x), float(z), name])
if not chua:
    # không có chùa OSM trong vùng gần -> đặt một chùa Khmer cạnh sân đua (sân đua thường nằm cạnh chùa)
    best_c = None
    for du_, dv_ in ((FIELD_HU + 120, 0), (-FIELD_HU - 120, 0), (0, FIELD_HV + 110), (0, -FIELD_HV - 110),
                     (FIELD_HU + 60, FIELD_HV + 100), (-FIELD_HU - 60, FIELD_HV + 100),
                     (FIELD_HU + 60, -FIELD_HV - 100), (-FIELD_HU - 60, -FIELD_HV - 100)):
        x = du_ * CT - dv_ * ST; z = du_ * ST + dv_ * CT
        ix, iz = int(x + HALF), int(z + HALF)
        win = (slice(iz - 60, iz + 60), slice(ix - 60, ix + 60))
        cost = float(m_road[win].mean() + 3 * m_canal[win].mean() + 3 * m_pond[win].mean()) + math.hypot(x - ACCESS[0], z - ACCESS[1]) / 3000
        if best_c is None or cost < best_c[0]:
            best_c = (cost, x, z)
    chua.append([float(best_c[1]), float(best_c[2]), "Chùa Khmer (giả lập cạnh sân đua)"])
im = Image.fromarray((m_vil * 255).astype(np.uint8)); d = ImageDraw.Draw(im)
for x, z, _ in chua:
    d.ellipse([x + HALF - 70, z + HALF - 70, x + HALF + 70, z + HALF + 70], fill=255)
m_vil = np.asarray(im, np.float32) / 255.0
log("Chùa trong vùng gần:", [c[2] for c in chua])

rs = blur(m_road, 2, 2)                       # vai đường
cw = blur(m_canal, 1, 2)
cb = blur(m_bank, 3, 2)
pw = blur(m_pond, 2, 2)
X1 = np.arange(N, dtype=np.float32) - HALF + 0.5
vn = fbm(X1[None, :] / 90.0 + 0 * X1[:, None], X1[:, None] / 90.0 + 0 * X1[None, :], 3, 5)
vs = smoothstep(0.32, 0.6, blur(m_vil, 8, 2) + (vn - 0.5) * 0.45)
vs = np.where(cw > 0.3, 0, vs)

# độ cao nền
GX, GZ = np.meshgrid(X1, X1)
PXg, PYg = world_to_px(GX, GZ)
base = sample(far_h, PXg, PYg) - HREF
base_s = blur(base, 5, 2)
plain_l = sample(plain, PXg, PYg) - HREF
mnt_l = sample(mnt, PXg, PYg)
del PXg, PYg

H = np.zeros(shp, np.float32)
CTRL = np.zeros(shp, np.uint32)
COL = np.zeros((N, N, 4), np.uint8)
plots_seen = {}
B = 384
for r0 in range(0, N, B):
    sl = slice(r0, r0 + B)
    X = GX[sl]; Zw = GZ[sl]
    u = X * CT + Zw * ST
    v = -X * ST + Zw * CT
    dpl, key, st, du, dv, prm = o_ruong(u, v)
    state = trang_thai(st)
    bu, bv, s, p, ws, pl, off = prm
    cu = bu * BU + np.minimum((s + 0.5) * ws, BU - 0.5 * ws)
    cv = bv * BV + (p + 0.5) * pl - off
    cx = cu * CT - cv * ST; cz = cu * ST + cv * CT
    floor = sample(plain, *world_to_px(cx, cz)) - HREF
    floor = floor + np.where(state == 1, -0.12, np.where(state == 2, 0.08, 0.0))
    bund = smoothstep(0.95, 0.25, dpl)
    t_plain = floor + 0.36 * bund
    m = mnt_l[sl]
    n1 = fbm(X / 6.0, Zw / 6.0, 3, 31)
    n2 = fbm(X / 45.0, Zw / 45.0, 4, 41)
    rock = (n2 - 0.5) * 7.0 + (fbm(X / 9.0, Zw / 9.0, 3, 51) - 0.5) * 2.2
    t = t_plain * (1 - m) + (base_s[sl] + rock * smoothstep(0.2, 0.8, m)) * m
    pl_ = plain_l[sl]
    # làng (gò nhà vườn)
    vsl = vs[sl] * (1 - m)
    t = t * (1 - vsl) + (pl_ + 0.85 + (n2 - 0.5) * 0.4) * vsl
    # kênh, ao
    t = t * (1 - cb[sl]) + (pl_ - 0.25) * cb[sl]
    t = t * (1 - cw[sl]) + (pl_ - 2.6) * cw[sl]
    t = t * (1 - pw[sl]) + (pl_ - 2.0) * pw[sl]
    # đường (đắp cao)
    rh = pl_ * (1 - m) + base_s[sl] * m + 1.3 * (1 - m) + 0.15
    rsl = rs[sl]
    t = t * (1 - rsl) + rh * rsl
    # sân đua: nền 0, bờ bao 1.2 m, bãi khán giả 0.7 m
    fu = np.abs(u) - FIELD_HU; fv = np.abs(v) - FIELD_HV
    sd = np.hypot(np.maximum(fu, 0), np.maximum(fv, 0)) + np.minimum(np.maximum(fu, fv), 0)
    emb = np.where(sd < 0, -0.05,
          np.where(sd < 1.5, 1.2 * smoothstep(0, 1.5, sd),
          np.where(sd < 5.5, 1.2,
          np.where(sd < 7.0, 1.2 - 0.5 * smoothstep(5.5, 7.0, sd), 0.7 + (n2 - 0.5) * 0.15))))
    fw = smoothstep(32.0, 25.0, sd)
    t = t * (1 - fw) + emb * fw
    # biên vùng gần: hoà vào mesh xa
    edge = smoothstep(HALF - 90, HALF - 12, np.maximum(np.abs(X), np.abs(Zw)))
    t = t * (1 - edge) + base[sl] * edge
    H[sl] = t

    # ---- control map (lớp texture) ----
    gyy, gxx = np.gradient(t)
    slope = np.hypot(gxx, gyy)
    nb = n1
    base_id = np.where(state == 2, 6, 0).astype(np.uint32)
    over_id = np.where(state == 2, 2, 6).astype(np.uint32)
    blend = np.where(state == 2, 0.3 + 0.5 * nb, 0.15 + 0.45 * smoothstep(0.45, 0.8, nb))
    sel = bund > 0.35
    base_id[sel] = 2; over_id[sel] = 1; blend = np.where(sel, 0.25 + 0.5 * nb, blend)
    sel = vsl > 0.4
    base_id[sel] = 2; over_id[sel] = 4; blend = np.where(sel, smoothstep(0.35, 0.7, n2 * 0.6 + nb * 0.4), blend)
    sel = (cb[sl] > 0.3) & (cw[sl] < 0.5)
    base_id[sel] = 1; over_id[sel] = 2; blend = np.where(sel, 0.3 + 0.6 * nb, blend)
    sel = (cw[sl] >= 0.5) | (pw[sl] > 0.5)
    base_id[sel] = 0; over_id[sel] = 6; blend = np.where(sel, 0.1, blend)
    sel = (rsl > 0.15) & (rsl <= 0.55)
    base_id[sel] = 2; over_id[sel] = 5; blend = np.where(sel, 0.4 + 0.4 * nb, blend)
    sel = rsl > 0.55
    base_id[sel] = 5; over_id[sel] = 1; blend = np.where(sel, 0.2 + 0.4 * nb, blend)
    msel = m > 0.35
    steep = smoothstep(0.55, 1.1, slope + (n2 - 0.5) * 0.6)
    base_id[msel] = 4; over_id[msel] = 3; blend = np.where(msel, steep, blend)
    sel = msel & (slope > 1.15)
    base_id[sel] = 3; over_id[sel] = 4; blend = np.where(sel, 0.15 * nb, blend)
    sel = fw > 0.5
    base_id[sel] = np.where(sd[sel] < 0, 0, np.where(sd[sel] < 7.0, 1, 6))
    over_id[sel] = np.where(sd[sel] < 0, 6, np.where(sd[sel] < 7.0, 5, 1))
    blend = np.where(sel, np.where(sd < 0, 0.2 * nb, 0.3 + 0.5 * nb), blend)
    bl8 = (np.clip(blend, 0, 1) * 255).astype(np.uint32)
    ctrl = (base_id << 27) | (over_id << 22) | (bl8 << 14)
    hole = sd < -1.0
    ctrl = ctrl | (hole.astype(np.uint32) << 2)
    CTRL[sl] = ctrl

    # ---- color map: RGB nhân albedo, A = độ nhám (0.5 = giữ nguyên) ----
    macro = 0.9 + 0.2 * fbm(X / 300.0, Zw / 300.0, 3, 61)
    r = np.full(t.shape, 1.0, np.float32); g = r.copy(); b_ = r.copy(); a = np.full(t.shape, 0.5, np.float32)
    wet = (state != 2) & (bund < 0.35) & (vsl < 0.4) & (rsl < 0.15) & (m < 0.35)
    r = np.where(wet, 0.86, r); g = np.where(wet, 0.92, g); b_ = np.where(wet, 0.78, b_); a = np.where(wet, 0.22, a)
    gr = (bund > 0.35) | (vsl > 0.4)
    gt = 0.85 + 0.25 * nb
    r = np.where(gr, 0.92 * gt, r); g = np.where(gr, 1.0 * gt, g); b_ = np.where(gr, 0.8 * gt, b_)
    a = np.where(cb[sl] > 0.3, 0.32, a)
    a = np.where(rsl > 0.55, 0.62, a)
    fr = m > 0.35
    r = np.where(fr, 0.78, r); g = np.where(fr, 0.9, g); b_ = np.where(fr, 0.72, b_)
    COL[sl, :, 0] = np.clip(r * macro * 255, 0, 255)
    COL[sl, :, 1] = np.clip(g * macro * 255, 0, 255)
    COL[sl, :, 2] = np.clip(b_ * macro * 255, 0, 255)
    COL[sl, :, 3] = np.clip(a * 255, 0, 255)

    # ---- ghi nhận ô ruộng (lấy mẫu thưa 4 m) ----
    kk = key[::4, ::4].ravel()
    bad = ((m_road[sl][::4, ::4] > 0.1) | (cb[sl][::4, ::4] > 0.1) | (vs[sl][::4, ::4] > 0.2)
           | (pw[sl][::4, ::4] > 0.1) | (m[::4, ::4] > 0.08) | (fw[::4, ::4] > 0.01) | (edge[::4, ::4] > 0)).ravel()
    uk, inv = np.unique(kk, return_inverse=True)
    badc = np.bincount(inv, weights=bad.astype(np.float64))
    tot = np.bincount(inv)
    for i, k in enumerate(uk.tolist()):
        o = plots_seen.setdefault(k, [0, 0])
        o[0] += tot[i]; o[1] += badc[i]
    log("  hàng", r0)
del GX, GZ

# ------------------------------------------------------------------ danh sách ô ruộng (nước + lúa)
log("Tổng hợp ô ruộng")
plots = []
for k, (tot, badc) in plots_seen.items():
    if tot < 20 or badc / tot > 0.02:
        continue
    pp = k % 64 - 8; k //= 64
    s = k % 64; k //= 64
    bv = k % 8192 - 4096; bu = k // 8192 - 4096
    ws = 28 + 22 * float(hash2(bu, bv, 11)); ks = bu * 131 + s
    pl = 70 + 100 * float(hash2(ks, bv, 12)); off = float(hash2(ks, bv, 13)) * pl
    u0 = bu * BU + s * ws; u1 = min(u0 + ws, (bu + 1) * BU)
    v0 = bv * BV + pp * pl - off; v1 = v0 + pl
    v0 = max(v0, bv * BV); v1 = min(v1, (bv + 1) * BV)
    if u1 - u0 < 6 or v1 - v0 < 6:
        continue
    st = int(trang_thai(float(hash2(ks * 977 + pp, bv, 21))))
    if st == 2:
        continue
    cu, cv = (u0 + u1) / 2, (v0 + v1) / 2
    cx, cz = cu * CT - cv * ST, cu * ST + cv * CT
    if max(abs(cx), abs(cz)) > HALF - 100:
        continue
    fl = float(sample(plain, *world_to_px(np.array([cx]), np.array([cz])))[0]) - HREF
    fl += -0.12 if st == 1 else 0.0
    water = fl + (0.2 if st == 1 else 0.1)
    plots.append([round(cx, 2), round(cz, 2), round((u1 - u0) / 2 - 0.55, 2), round((v1 - v0) / 2 - 0.55, 2),
                  round(water, 3), st, round(float(hash2(bu * 7 + s, pp + bv * 3, 5)), 3)])
log("Ô ruộng có nước:", len(plots), "(lúa %d)" % sum(1 for p in plots if p[5] == 0))

# ------------------------------------------------------------------ kênh + ao (mặt nước)
def world_lines(items, clip):
    out = []
    for it in items:
        x, z = px_to_world(it["px"], it["py"])
        inside = (np.abs(x) < clip) & (np.abs(z) < clip)
        if not inside.any():
            continue
        out.append((x, z, it))
    return out


kenh = []
for x, z, it in world_lines(canals, HALF + 200):
    # chia nhỏ 20 m, mực nước theo nền
    pts = []
    for i in range(len(x) - 1):
        L = math.hypot(x[i + 1] - x[i], z[i + 1] - z[i])
        nseg = max(1, int(L / 20))
        for k in range(nseg):
            f = k / nseg
            pts.append((x[i] + (x[i + 1] - x[i]) * f, z[i] + (z[i + 1] - z[i]) * f))
    pts.append((x[-1], z[-1]))
    P = np.array(pts)
    keep = (np.abs(P[:, 0]) < HALF - 20) & (np.abs(P[:, 1]) < HALF - 20)
    # tách thành các đoạn liên tục bên trong vùng gần
    seg = []
    for i, k in enumerate(keep):
        if k:
            seg.append(i)
        elif seg:
            if len(seg) > 1:
                Q = P[seg]
                y = sample(plain, *world_to_px(Q[:, 0], Q[:, 1])) - HREF - 0.9
                kenh.append(dict(w=round(it["w"] + 1.5, 1), p=[[round(a, 2), round(b, 2), round(float(c), 2)] for (a, b), c in zip(Q, y)]))
            seg = []
    if len(seg) > 1:
        Q = P[seg]
        y = sample(plain, *world_to_px(Q[:, 0], Q[:, 1])) - HREF - 0.9
        kenh.append(dict(w=round(it["w"] + 1.5, 1), p=[[round(a, 2), round(b, 2), round(float(c), 2)] for (a, b), c in zip(Q, y)]))
ao = []
for it in ponds:
    x, z = px_to_world(it["px"], it["py"])
    if (np.abs(x) < HALF - 30).all() and (np.abs(z) < HALF - 30).all():
        y = float((sample(plain, *world_to_px(x, z)) - HREF).min()) - 0.6
        ao.append(dict(y=round(y, 2), p=[[round(a, 2), round(b, 2)] for a, b in zip(x[:-1], z[:-1])]))
log("Kênh:", len(kenh), "đoạn; ao/hồ:", len(ao))

# ------------------------------------------------------------------ cây, thốt nốt, nhà
def hgt(x, z):
    ix = np.clip((np.asarray(x) + HALF).astype(int), 0, N - 1)
    iz = np.clip((np.asarray(z) + HALF).astype(int), 0, N - 1)
    return H[iz, ix], ix, iz


def lay_mau(step):
    g = np.arange(-HALF + 20, HALF - 20, step, dtype=np.float32)
    X, Zw = np.meshgrid(g, g)
    X = X + rng.uniform(-0.45, 0.45, X.shape).astype(np.float32) * step
    Zw = Zw + rng.uniform(-0.45, 0.45, X.shape).astype(np.float32) * step
    return X.ravel(), Zw.ravel()


log("Rải thốt nốt")
X, Zw = lay_mau(14.0)
u = X * CT + Zw * ST; v = -X * ST + Zw * CT
dpl, key, st, du, dv, prm = o_ruong(u, v)
bu, bv, s, p, ws, pl, off = prm
# hút về bờ ruộng gần nhất
uu = u - bu * BU; vv = v - bv * BV + off
uL = s * ws; uR = (s + 1) * ws; vL = p * pl; vR = (p + 1) * pl
snap_u = np.where(uu - uL < uR - uu, uL, uR) + bu * BU
snap_v = np.where(vv - vL < vR - vv, vL, vR) + bv * BV - off
use_u = du < dv
u2 = np.where(use_u, snap_u, u); v2 = np.where(use_u, v, snap_v)
X2 = u2 * CT - v2 * ST; Z2 = u2 * ST + v2 * CT
y, ix, iz = hgt(X2, Z2)
dist = np.hypot(X2, Z2)
clus = fbm(X2 / 260.0, Z2 / 260.0, 3, 77)
prob = 0.01 + 0.14 * smoothstep(0.55, 0.8, clus) + 0.4 * smoothstep(420, 120, dist)
ok = (rng.random(X2.shape) < prob) & (cw[iz, ix] < 0.1) & (m_road[iz, ix] < 0.1) & (pw[iz, ix] < 0.1) & (mnt_l[iz, ix] < 0.5)
uf = X2 * CT + Z2 * ST; vf = -X2 * ST + Z2 * CT
sdf = np.maximum(np.abs(uf) - FIELD_HU, np.abs(vf) - FIELD_HV)
ok &= (sdf > 30) | ((sdf > 8) & (sdf < 24) & (rng.random(X2.shape) < 0.35))
thot_not = [[round(float(a), 2), round(float(b), 2), round(float(c), 2), round(float(rng.uniform(11, 21)), 2), int(rng.integers(0, 1 << 16))]
            for a, b, c in zip(X2[ok], y[ok], Z2[ok])]
# thêm thốt nốt quanh làng/chùa
X, Zw = lay_mau(22.0)
y, ix, iz = hgt(X, Zw)
ok = (vs[iz, ix] > 0.5) & (rng.random(X.shape) < 0.18) & (m_road[iz, ix] < 0.1)
thot_not += [[round(float(a), 2), round(float(b), 2), round(float(c), 2), round(float(rng.uniform(13, 22)), 2), int(rng.integers(0, 1 << 16))]
             for a, b, c in zip(X[ok], y[ok], Zw[ok])]
log("Thốt nốt:", len(thot_not))

log("Rải cây xanh")
X, Zw = lay_mau(9.0)
y, ix, iz = hgt(X, Zw)
vsv = vs[iz, ix]; mv = mnt_l[iz, ix]
gy_, gx_ = np.gradient(H[::4, ::4])
sl4 = np.hypot(gx_, gy_)[np.clip(iz // 4, 0, N // 4 - 1), np.clip(ix // 4, 0, N // 4 - 1)] / 4.0
pv = np.where(vsv > 0.5, 0.42, 0.0)
pv = np.maximum(pv, np.where((cb[iz, ix] > 0.35) & (cw[iz, ix] < 0.2), 0.25, 0))
pv = np.maximum(pv, np.where((mv > 0.3) & (sl4 < 1.0), 0.45, 0))
ok = (rng.random(X.shape) < pv) & (m_road[iz, ix] < 0.05) & (rs[iz, ix] < 0.3) & (cw[iz, ix] < 0.1) & (pw[iz, ix] < 0.1)
for cx, cz, _ in chua:
    ok &= np.hypot(X - cx, Zw - cz) > 20
uf = X * CT + Zw * ST; vf = -X * ST + Zw * CT
ok &= np.maximum(np.abs(uf) - FIELD_HU, np.abs(vf) - FIELD_HV) > 30
loai = np.where(mv > 0.3, rng.choice([0, 1, 1], X.shape), rng.choice([0, 0, 1, 2, 3], X.shape))
cay = [[round(float(a), 2), round(float(b), 2), round(float(c), 2), round(float(sc), 2), int(t)]
       for a, b, c, sc, t in zip(X[ok], y[ok], Zw[ok], rng.uniform(0.75, 1.35, X.shape)[ok], loai[ok])]
# cây cổ thụ trong khuôn viên chùa
for cx, cz, _ in chua:
    for k in range(26):
        a = rng.uniform(0, 2 * math.pi); r = rng.uniform(24, 62)
        x, z = cx + math.cos(a) * r, cz + math.sin(a) * r
        yy = float(hgt(x, z)[0])
        cay.append([round(x, 2), round(yy, 2), round(z, 2), round(float(rng.uniform(1.4, 2.0)), 2), 1])
log("Cây:", len(cay))

log("Nhà ven đường")
nha = []
for x, z, it in world_lines([r for r in roads if r["k"] in ("residential", "unclassified", "tertiary", "secondary")], HALF):
    acc = rng.uniform(0, 30)
    for i in range(len(x) - 1):
        ax, az, bx, bz = x[i], z[i], x[i + 1], z[i + 1]
        L = math.hypot(bx - ax, bz - az)
        if L < 1:
            continue
        tx_, tz_ = (bx - ax) / L, (bz - az) / L
        d0 = acc
        while d0 < L:
            side = rng.choice([-1, 1])
            off_ = it["w"] / 2 + rng.uniform(9, 16)
            hx = ax + tx_ * d0 - tz_ * off_ * side
            hz = az + tz_ * d0 + tx_ * off_ * side
            if abs(hx) < HALF - 60 and abs(hz) < HALF - 60:
                hy, ix, iz = hgt(hx, hz)
                uf = hx * CT + hz * ST; vf = -hx * ST + hz * CT
                if vs[iz, ix] > 0.4 and cw[iz, ix] < 0.05 and m_road[iz, ix] < 0.05 and \
                        max(abs(uf) - FIELD_HU, abs(vf) - FIELD_HV) > 40 and \
                        all(math.hypot(hx - c[0], hz - c[1]) > 45 for c in chua):
                    nha.append([round(float(hx), 2), round(float(hy), 2), round(float(hz), 2),
                                round(math.atan2(tx_, tz_), 3), round(float(rng.uniform(6, 10)), 1),
                                round(float(rng.uniform(8, 14)), 1), int(rng.integers(0, 4)), int(side)])
            d0 += rng.uniform(18, 42)
        acc = d0 - L
log("Nhà:", len(nha))

chua_out = []
for cx, cz, name in chua:
    yy = float(hgt(cx, cz)[0])
    # quay chùa về hướng đông (truyền thống Khmer)
    chua_out.append([round(cx, 2), round(yy, 2), round(cz, 2), name])

# ------------------------------------------------------------------ GHI VÙNG GẦN
NG = os.path.join(OUT, "nguon")      # dữ liệu trung gian chỉ dùng lúc nhập Terrain3D (Godot bỏ qua)
os.makedirs(NG, exist_ok=True)
open(os.path.join(NG, ".gdignore"), "w").close()
H.astype("<f4").tofile(os.path.join(NG, "gan_height.r32"))
CTRL.astype("<u4").tofile(os.path.join(NG, "gan_control.r32"))
Image.fromarray(COL, "RGBA").save(os.path.join(NG, "gan_color.png"))
prev = np.clip((H + 3) / 30, 0, 1) ** 0.7
Image.fromarray((prev * 255).astype(np.uint8)).resize((1024, 1024)).save(os.path.join(SRC, "gan_preview.png"))
log("Đã ghi vùng gần")

# ------------------------------------------------------------------ VÙNG XA
log("Raster vùng xa")
FS = 2.0                                   # texture xa = 2x DEM (~9.4 m/px)
FH, FW = int(DH * FS), int(DW * FS)
fr_road = ve_mask((FH, FW), FS, 0, 0, roads, "w")
fr_canal = ve_mask((FH, FW), FS, 0, 0, canals, lambda it: max(it["w"], M / FS))
fr_pond = ve_mask((FH, FW), FS, 0, 0, ponds, "poly")
fr_vil = ve_mask((FH, FW), FS, 0, 0, vroads, lambda it: VILLAGE_HW[it["k"]] * 2)
alb = np.zeros((FH, FW, 4), np.uint8)
fx1 = (np.arange(FW, dtype=np.float32) + 0.5) / FS
for r0 in range(0, FH, 512):
    rows = (np.arange(r0, min(FH, r0 + 512), dtype=np.float32) + 0.5) / FS
    PX, PY = np.meshgrid(fx1, rows)
    X, Zw = px_to_world(PX, PY)
    X = X.astype(np.float32); Zw = Zw.astype(np.float32)
    u = X * CT + Zw * ST; v = -X * ST + Zw * CT
    dpl, key, st, du, dv, prm = o_ruong(u, v)
    state = trang_thai(st)
    hv = hash2(key % 100003, key // 100003, 3)
    rice = np.stack([70 + 40 * hv, 98 + 40 * hv, 30 + 18 * hv], -1)
    flood = np.stack([92 + 20 * hv, 96 + 18 * hv, 82 + 12 * hv], -1)
    fallow = np.stack([118 + 30 * hv, 104 + 22 * hv, 70 + 16 * hv], -1)
    col = np.where((state == 0)[..., None], rice, np.where((state == 1)[..., None], flood, fallow))
    wmask = (state == 1).astype(np.float32) * 0.85
    m = sample(mnt, PX, PY)
    sl_ = (slice(r0, r0 + PX.shape[0]),)
    vil = smoothstep(0.3, 0.6, fr_vil[sl_] + (fbm(X / 90, Zw / 90, 3, 5) - 0.5) * 0.45)
    n3 = fbm(X / 25.0, Zw / 25.0, 4, 91)
    village_col = np.stack([38 + 40 * n3, 58 + 45 * n3, 24 + 22 * n3], -1)
    col = col * (1 - vil[..., None]) + village_col * vil[..., None]
    wmask *= 1 - vil
    # núi: rừng + đá granite lộ
    hh = sample(far_h, PX, PY)
    gy_, gx_ = np.gradient(hh, 1.0 / FS)
    slope = np.hypot(gx_, gy_) / M
    rockm = smoothstep(0.45, 0.9, slope + (n3 - 0.5) * 0.7)
    forest = np.stack([44 + 36 * n3, 66 + 40 * n3, 30 + 20 * n3], -1)
    granite = np.stack([128 + 30 * n3, 122 + 28 * n3, 110 + 25 * n3], -1)
    mcol = forest * (1 - rockm[..., None]) + granite * rockm[..., None]
    col = col * (1 - m[..., None]) + mcol * m[..., None]
    wmask *= 1 - m
    rd = fr_road[sl_]
    col = col * (1 - rd[..., None]) + np.array([150, 132, 104]) * rd[..., None]
    wt = np.maximum(fr_canal[sl_], fr_pond[sl_])
    col = col * (1 - wt[..., None]) + np.array([72, 74, 60]) * wt[..., None]
    wmask = np.maximum(wmask * (1 - rd), wt)
    alb[r0:r0 + PX.shape[0], :, :3] = np.clip(col, 0, 255)
    alb[r0:r0 + PX.shape[0], :, 3] = np.clip(wmask * 255, 0, 255)
Image.fromarray(alb, "RGBA").save(os.path.join(OUT, "xa_albedo.png"))
IMP = ('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\n'
       'compress/normal_map=2\nmipmaps/generate=true\ndetect_3d/compress_to=0\n')
for f in ("xa_albedo.png", "xa_normal.png"):
    open(os.path.join(OUT, f + ".import"), "w").write(IMP)
Image.fromarray(alb[..., :3]).resize((FW // 4, FH // 4)).save(os.path.join(SRC, "xa_preview.jpg"), quality=85)

# chiều cao xa: hạ thấp bên trong vùng gần để Terrain3D phủ lên
PXa, PYa = np.meshgrid(np.arange(DW, dtype=np.float32), np.arange(DH, dtype=np.float32))
Xa, Za = px_to_world(PXa, PYa)
inner = np.maximum(np.abs(Xa), np.abs(Za))
drop = smoothstep(HALF - 2, HALF - 60, inner) * 6.0 + smoothstep(HALF + 2, HALF - 2, inner) * 0.3
xa_h = (far_h - HREF - drop).astype("<f4")
xa_h.tofile(os.path.join(OUT, "xa_height.r32"))
# normal map xa (từ DEM chi tiết + nhiễu)
nz = (fbm(Xa / 60.0, Za / 60.0, 3, 101) - 0.5) * 6.0 * mnt
hn = far_h + nz
gy_, gx_ = np.gradient(hn, M)
nrm = np.dstack([-gx_, np.ones_like(gx_), -gy_])
nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
# lưu kiểu tangent-space OpenGL cho mặt phẳng XZ: R = x, G = -z (ảnh xuống dưới = +z), B = y
nimg = np.dstack([nrm[..., 0] * 0.5 + 0.5, -nrm[..., 2] * 0.5 + 0.5, nrm[..., 1] * 0.5 + 0.5])
Image.fromarray((nimg * 255).astype(np.uint8)).save(os.path.join(OUT, "xa_normal.png"))
log("Đã ghi vùng xa", (FW, FH))

# ------------------------------------------------------------------ hàng cây xa (chân trời)
log("Hàng cây xa")
hang_cay = []
for it in vroads + [dict(px=c["px"], py=c["py"], k="canal") for c in canals if c["w"] >= 8]:
    x, z = px_to_world(it["px"], it["py"])
    pts = []
    for i in range(len(x) - 1):
        L = math.hypot(x[i + 1] - x[i], z[i + 1] - z[i])
        nseg = max(1, int(L / 28))
        for k in range(nseg):
            f = k / nseg
            pts.append((x[i] + (x[i + 1] - x[i]) * f, z[i] + (z[i + 1] - z[i]) * f))
    pts.append((x[-1], z[-1]))
    P = np.array(pts)
    if len(P) < 2:
        continue
    pxs, pys = world_to_px(P[:, 0], P[:, 1])
    mm = sample(mnt, pxs, pys)
    rr = np.hypot(P[:, 0], P[:, 1])
    keep = (mm < 0.15) & (rr < BELT_R) & (np.maximum(np.abs(P[:, 0]), np.abs(P[:, 1])) > HALF - 40) \
        & (pxs > 1) & (pys > 1) & (pxs < DW - 2) & (pys < DH - 2)
    yy = sample(far_h, pxs, pys) - HREF
    hw = 26.0 if it["k"] != "canal" else 9.0
    seg = []
    for i, k in enumerate(keep.tolist() + [False]):
        if k:
            seg.append(i)
        elif seg:
            if len(seg) > 1:
                hang_cay.append(dict(w=hw, p=[[round(float(P[j, 0]), 1), round(float(yy[j]), 1), round(float(P[j, 1]), 1)] for j in seg]))
            seg = []
log("Hàng cây xa:", len(hang_cay), "đoạn,", sum(len(h["p"]) for h in hang_cay), "điểm")

# ------------------------------------------------------------------ JSON
ox, oz = px_to_world(0.0, 0.0)
info = dict(
    nguon=["SRTM qua AWS Terrain Tiles (public domain)", "© OpenStreetMap contributors (ODbL)", "Poly Haven (CC0)"],
    san_dua=dict(lat=flat_, lon=flon, cao_do_that=HREF, hu=FIELD_HU, hv=FIELD_HV, goc=THETA,
                 duong_vao=ACCESS),
    gan=dict(half=HALF, file_h="gan_height.r32", file_c="gan_control.r32", file_col="gan_color.png"),
    xa=dict(w=DW, h=DH, m_px=M, ox=float(ox), oz=float(oz), tex_scale=FS),
    o_ruong=plots, kenh=kenh, ao=ao, thot_not=thot_not, cay=cay, nha=nha, chua=chua_out, hang_cay=hang_cay,
)
json.dump(info, open(os.path.join(OUT, "ban_do.json"), "w"), ensure_ascii=False, separators=(",", ":"))
log("XONG. ban_do.json %.1f MB" % (os.path.getsize(os.path.join(OUT, "ban_do.json")) / 1e6))
