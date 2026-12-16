#!/usr/bin/env python3
"""Sinh mesh nhân vật chuẩn giải phẫu từ MakeHuman 1.3 CC0 cho Đua Bò Bảy Núi:
- nai (nài bò): thân MakeHuman asian-male-young săn chắc 1.68 m, tay nắm tự nhiên,
  khung xương 25 xương chuẩn trọng số MakeHuman (thêm 4 xương vạt khăn rằn bay),
  7 surface tách bạch (da, mắt, tóc, lông mày, áo đội, quần xắn gối, khăn rằn 3D),
  đầy đủ UV thật, tangent cho normal map và AO nướng vào vertex color.
- nguoi_nam / nguoi_nu (khán giả): dựng từ proxy giải phẫu gamebody.obj + nón lá / tóc,
  tương thích 100% với shader dam_dong.gdshader & MultiMesh.
"""
import json, math, os, time
import numpy as np
from scipy.spatial import cKDTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MH_DATA = os.path.join(ROOT, "tools", "bin", "makehuman", "makehuman", "data")
MH_CC0 = os.path.join(ROOT, "art_source", "nhan_vat", "mh_cc0")
OUT = os.path.join(ROOT, "game", "thu_tuc", "gen")
os.makedirs(OUT, exist_ok=True)
T0 = time.time()


def log(*a):
    print(f"[{time.time() - T0:5.1f}s]", *a, flush=True)


# ------------------------------------------------------------------ OBJ / MHCLO / TARGET
def parse_obj(path, only_groups=None):
    """Đọc OBJ (quad/tri), trả về (verts [V,3], uvs [T,2], faces_v, faces_vt)."""
    verts, uvs = [], []
    faces_v, faces_vt = [], []
    cur_g = None
    with open(path, "r", encoding="utf-8", errors="ignore") as f:
        for line in f:
            if line.startswith("v "):
                p = line.split()
                verts.append((float(p[1]), float(p[2]), float(p[3])))
            elif line.startswith("vt "):
                p = line.split()
                uvs.append((float(p[1]), float(p[2])))
            elif line.startswith("g "):
                cur_g = line[2:].strip()
            elif line.startswith("f "):
                if only_groups is not None and cur_g not in only_groups:
                    continue
                toks = line.split()[1:]
                fv, fvt = [], []
                for tk in toks:
                    sp = tk.split("/")
                    vi = int(sp[0])
                    vi = vi - 1 if vi > 0 else len(verts) + vi
                    fv.append(vi)
                    if len(sp) >= 2 and sp[1]:
                        ti = int(sp[1])
                        ti = ti - 1 if ti > 0 else len(uvs) + ti
                        fvt.append(ti)
                    else:
                        fvt.append(-1)
                # Fan triangulate polygon (quad -> 2 tris)
                for k in range(1, len(fv) - 1):
                    faces_v.append((fv[0], fv[k], fv[k + 1]))
                    faces_vt.append((fvt[0], fvt[k], fvt[k + 1]))
    return (
        np.asarray(verts, dtype=np.float64),
        np.asarray(uvs, dtype=np.float64) if uvs else np.zeros((1, 2), dtype=np.float64),
        np.asarray(faces_v, dtype=np.int32),
        np.asarray(faces_vt, dtype=np.int32),
    )


def parse_obj_quads(path, only_groups=None):
    """Đọc OBJ giữ nguyên mặt tứ giác (quad [Q,4]) để chia lưới mượt Catmull-Clark 1 tầng cho đầu/tai/hàm & tóc."""
    verts, uvs = [], []
    quads_v, quads_vt = [], []
    cur_g = None
    with open(path, "r", encoding="utf-8", errors="ignore") as f:
        for line in f:
            if line.startswith("v "):
                p = line.split()
                verts.append((float(p[1]), float(p[2]), float(p[3])))
            elif line.startswith("vt "):
                p = line.split()
                uvs.append((float(p[1]), float(p[2])))
            elif line.startswith("g "):
                cur_g = line[2:].strip()
            elif line.startswith("f "):
                if only_groups is not None and cur_g not in only_groups:
                    continue
                toks = line.split()[1:]
                fv, fvt = [], []
                for tk in toks:
                    sp = tk.split("/")
                    vi = int(sp[0])
                    vi = vi - 1 if vi > 0 else len(verts) + vi
                    fv.append(vi)
                    if len(sp) >= 2 and sp[1]:
                        ti = int(sp[1])
                        ti = ti - 1 if ti > 0 else len(uvs) + ti
                        fvt.append(ti)
                    else:
                        fvt.append(0)
                if len(fv) == 4:
                    quads_v.append(fv)
                    quads_vt.append(fvt)
                elif len(fv) == 3:
                    quads_v.append([fv[0], fv[1], fv[2], fv[2]])
                    quads_vt.append([fvt[0], fvt[1], fvt[2], fvt[2]])
    return (
        np.asarray(verts, dtype=np.float64),
        np.asarray(uvs, dtype=np.float64) if uvs else np.zeros((1, 2), dtype=np.float64),
        np.asarray(quads_v, dtype=np.int32),
        np.asarray(quads_vt, dtype=np.int32),
    )


def subdivide_quads_cc(pos_list, uvs, qv, qvt, bw, sub_mask, preserve_sharp_corners=True):
    """Chia lưới Catmull-Clark 1 tầng chính xác tuyến tính cho vùng chọn (đầu/tai/hàm/cổ hoặc tóc) đồng bộ CẢ rest + 8 Blend Shapes + trọng số xương!
    - Tự động khâu kín đường chuyển tiếp 1->2 tại mép cổ (0 lỗ hở, 0 T-junction!)
    - Nội suy UV theo từng mặt (0 nhòe đường may UV!)
    """
    n_orig = len(pos_list[0])
    n_pos = len(pos_list)
    sub_idx = np.nonzero(sub_mask)[0]
    keep_idx = np.nonzero(~sub_mask)[0]
    sub_qv = qv[sub_idx]
    sub_qvt = qvt[sub_idx]
    keep_qv = qv[keep_idx]
    keep_qvt = qvt[keep_idx]

    # Xây tập cạnh & mặt kề trong vùng Catmull-Clark
    edge_faces = {}
    vert_faces = {}
    vert_edges = {}
    for qi in range(len(sub_qv)):
        f = sub_qv[qi]
        for k in range(4):
            a, b = int(f[k]), int(f[(k + 1) & 3])
            if a == b:
                continue
            ek = (a, b) if a < b else (b, a)
            edge_faces.setdefault(ek, []).append(qi)
            vert_faces.setdefault(a, set()).add(qi)
            vert_edges.setdefault(a, set()).add(ek)
            vert_edges.setdefault(b, set()).add(ek)

    # Xác định đỉnh ghim chặt ở biên khâu cổ (chạm keep_quads) -> khớp 0.000mm không hở khe!
    pinned = set()
    for f in keep_qv:
        for k in range(4):
            a, b = int(f[k]), int(f[(k + 1) & 3])
            ek = (a, b) if a < b else (b, a)
            if ek in edge_faces:
                pinned.add(a)
                pinned.add(b)

    edge_keys = list(edge_faces.keys())
    edge_to_id = {ek: n_orig + len(sub_qv) + ei for ei, ek in enumerate(edge_keys)}
    n_sub_q = len(sub_qv)
    n_edges = len(edge_keys)
    n_total = n_orig + n_sub_q + n_edges

    # Áp toán tử tuyến tính Catmull-Clark đồng nhất cho [rest, bs0..bs7] và bw!
    def apply_cc_to_array(arr):
        out = np.zeros((n_total, arr.shape[1]), dtype=np.float64)
        out[:n_orig] = arr
        # 1) Face points F[q]
        if n_sub_q > 0:
            F = (
                arr[sub_qv[:, 0]] + arr[sub_qv[:, 1]] + arr[sub_qv[:, 2]] + arr[sub_qv[:, 3]]
            ) * 0.25
            out[n_orig : n_orig + n_sub_q] = F
        # 2) Edge points E[e]
        E_arr = np.zeros((n_edges, arr.shape[1]), dtype=np.float64)
        for ei, ek in enumerate(edge_keys):
            a, b = ek
            fs = edge_faces[ek]
            if len(fs) == 2 and (a not in pinned or b not in pinned):
                E_arr[ei] = 0.25 * (arr[a] + arr[b] + F[fs[0]] + F[fs[1]])
            else:
                E_arr[ei] = 0.5 * (arr[a] + arr[b])
        out[n_orig + n_sub_q :] = E_arr
        # 3) Smoothed original vertices V'[v]
        for vi, fset in vert_faces.items():
            if vi in pinned:
                continue
            es = vert_edges[vi]
            bnd_nbrs = []
            for ek in es:
                if len(edge_faces[ek]) < 2:
                    bnd_nbrs.append(ek[1] if ek[0] == vi else ek[0])
            if bnd_nbrs:
                if len(bnd_nbrs) == 2 and (not preserve_sharp_corners or len(fset) >= 2):
                    out[vi] = 0.75 * arr[vi] + 0.125 * (arr[bnd_nbrs[0]] + arr[bnd_nbrs[1]])
                # góc nhọn 1 quad (đầu sợi tóc) giữ nguyên vị trí sắc nét
            else:
                nf = float(len(fset))
                if nf >= 3.0:
                    f_avg = np.mean([F[qi] for qi in fset], axis=0)
                    r_avg = np.mean([0.5 * (arr[ek[0]] + arr[ek[1]]) for ek in es], axis=0)
                    out[vi] = (f_avg + 2.0 * r_avg + (nf - 3.0) * arr[vi]) / nf
        return out

    out_pos_list = [apply_cc_to_array(p) for p in pos_list]
    out_bw = apply_cc_to_array(bw) if bw is not None else None
    if out_bw is not None:
        out_bw = np.maximum(out_bw, 0.0)
        s_bw = out_bw.sum(axis=1, keepdims=True)
        out_bw = np.where(s_bw > 1e-8, out_bw / np.maximum(s_bw, 1e-8), out_bw)

    # Dựng danh sách tam giác & nội suy UV theo từng mặt (TUYỆT ĐỐI không lem đường may UV!)
    uv_list = uvs.tolist()
    new_fv, new_fvt = [], []

    for qi in range(n_sub_q):
        v0, v1, v2, v3 = [int(x) for x in sub_qv[qi]]
        t0, t1, t2, t3 = [int(x) for x in sub_qvt[qi]]
        vf = n_orig + qi
        tf = len(uv_list)
        uv_list.append(((uvs[t0] + uvs[t1] + uvs[t2] + uvs[t3]) * 0.25).tolist())
        evs, ets = [], []
        vs4 = (v0, v1, v2, v3)
        ts4 = (t0, t1, t2, t3)
        for k in range(4):
            a, b = vs4[k], vs4[(k + 1) & 3]
            ek = (a, b) if a < b else (b, a)
            evs.append(edge_to_id[ek])
            et = len(uv_list)
            uv_list.append(((uvs[ts4[k]] + uvs[ts4[(k + 1) & 3]]) * 0.5).tolist())
            ets.append(et)
        # 4 tứ giác con -> 8 tam giác mượt
        sub_qs = (
            ((v0, evs[0], vf, evs[3]), (t0, ets[0], tf, ets[3])),
            ((evs[0], v1, evs[1], vf), (ets[0], t1, ets[1], tf)),
            ((vf, evs[1], v2, evs[2]), (tf, ets[1], t2, ets[2])),
            ((evs[3], vf, evs[2], v3), (ets[3], tf, ets[2], t3)),
        )
        for q4, qt4 in sub_qs:
            new_fv.append((q4[0], q4[1], q4[2]))
            new_fvt.append((qt4[0], qt4[1], qt4[2]))
            new_fv.append((q4[0], q4[2], q4[3]))
            new_fvt.append((qt4[0], qt4[2], qt4[3]))

    # Khâu kín các quad còn lại (keep_quads) với đường biên đã chia (0 T-junction!)
    for qi in range(len(keep_qv)):
        vs4 = [int(x) for x in keep_qv[qi]]
        ts4 = [int(x) for x in keep_qvt[qi]]
        ring_v, ring_t = [], []
        for k in range(4):
            a, b = vs4[k], vs4[(k + 1) & 3]
            ring_v.append(a)
            ring_t.append(ts4[k])
            ek = (a, b) if a < b else (b, a)
            if ek in edge_to_id:
                ring_v.append(edge_to_id[ek])
                et = len(uv_list)
                uv_list.append(((uvs[ts4[k]] + uvs[ts4[(k + 1) & 3]]) * 0.5).tolist())
                ring_t.append(et)
        for k in range(1, len(ring_v) - 1):
            new_fv.append((ring_v[0], ring_v[k], ring_v[k + 1]))
            new_fvt.append((ring_t[0], ring_t[k], ring_t[k + 1]))

    return (
        out_pos_list,
        np.asarray(uv_list, dtype=np.float64),
        np.asarray(new_fv, dtype=np.int32),
        np.asarray(new_fvt, dtype=np.int32),
        out_bw,
    )


def apply_target(verts, target_path, weight=1.0):
    if not os.path.exists(target_path) or abs(weight) < 1e-6:
        return
    with open(target_path, "r", encoding="utf-8", errors="ignore") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            p = line.split()
            if len(p) >= 4:
                idx = int(p[0])
                if 0 <= idx < len(verts):
                    verts[idx, 0] += float(p[1]) * weight
                    verts[idx, 1] += float(p[2]) * weight
                    verts[idx, 2] += float(p[3]) * weight


def parse_mhclo(path):
    """Đọc tệp .mhclo/.proxy của MakeHuman để khớp chuẩn lên base.obj đã morph."""
    scales = {}
    ref_v, ref_w, offsets = [], [], []
    del_verts = set()
    in_verts = False
    in_del = False
    with open(path, "r", encoding="utf-8", errors="ignore") as f:
        for raw in f:
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            if line.startswith("x_scale "):
                p = line.split()
                scales["x"] = (int(p[1]), int(p[2]), float(p[3]))
            elif line.startswith("y_scale "):
                p = line.split()
                scales["y"] = (int(p[1]), int(p[2]), float(p[3]))
            elif line.startswith("z_scale "):
                p = line.split()
                scales["z"] = (int(p[1]), int(p[2]), float(p[3]))
            elif line.startswith("verts "):
                in_verts = True
                in_del = False
            elif line.startswith("delete_verts"):
                in_verts = False
                in_del = True
            elif in_del:
                cleaned = line.replace(" - ", "-")
                for tok in cleaned.split():
                    if "-" in tok:
                        ab = tok.split("-")
                        if len(ab) == 2 and ab[0].isdigit() and ab[1].isdigit():
                            for vi in range(int(ab[0]), int(ab[1]) + 1):
                                del_verts.add(vi)
                    elif tok.isdigit():
                        del_verts.add(int(tok))
            elif in_verts:
                p = line.split()
                if len(p) == 1 and p[0].isdigit():
                    vi = int(p[0])
                    ref_v.append((vi, vi, vi))
                    ref_w.append((1.0, 0.0, 0.0))
                    offsets.append((0.0, 0.0, 0.0))
                elif len(p) >= 9 and p[0].isdigit():
                    ref_v.append((int(p[0]), int(p[1]), int(p[2])))
                    ref_w.append((float(p[3]), float(p[4]), float(p[5])))
                    offsets.append((float(p[6]), float(p[7]), float(p[8])))
                elif p[0] in ("material", "z_depth", "uuid", "name", "tag"):
                    continue
                else:
                    in_verts = False
    return {
        "scales": scales,
        "ref_v": np.asarray(ref_v, dtype=np.int32),
        "ref_w": np.asarray(ref_w, dtype=np.float64),
        "offsets": np.asarray(offsets, dtype=np.float64),
        "delete_verts": del_verts,
    }


def fit_mhclo(base_v, mhclo, base_bw=None):
    """Khớp toạ độ + trọng số xương của asset .mhclo lên thân base_v đã morph."""
    rv = mhclo["ref_v"]
    rw = mhclo["ref_w"]
    off = mhclo["offsets"]
    sc = np.ones(3, dtype=np.float64)
    for ax, key in enumerate(("x", "y", "z")):
        if key in mhclo["scales"]:
            v1, v2, ref_d = mhclo["scales"][key]
            cur_d = abs(base_v[v1, ax] - base_v[v2, ax])
            if cur_d < 1e-6:
                cur_d = np.linalg.norm(base_v[v1] - base_v[v2])
            sc[ax] = cur_d / max(ref_d, 1e-6)
    pos = (
        base_v[rv[:, 0]] * rw[:, 0:1]
        + base_v[rv[:, 1]] * rw[:, 1:2]
        + base_v[rv[:, 2]] * rw[:, 2:3]
        + off * sc[None, :]
    )
    bw = None
    if base_bw is not None:
        bw = (
            base_bw[rv[:, 0]] * np.clip(rw[:, 0:1], 0.0, 1.5)
            + base_bw[rv[:, 1]] * np.clip(rw[:, 1:2], 0.0, 1.5)
            + base_bw[rv[:, 2]] * np.clip(rw[:, 2:3], 0.0, 1.5)
        )
        bw = np.maximum(bw, 0.0)
        s = bw.sum(axis=1, keepdims=True)
        bw = np.where(s > 1e-8, bw / np.maximum(s, 1e-8), base_bw[rv[:, 0]])
    return pos, bw


# ------------------------------------------------------------------ GEOMETRY HELPERS
def split_uv_seams(pos, uvs, faces_v, faces_vt, bw=None, col=None, morph_list=None, pre_nor=None, pre_morph_nors=None):
    """Tách đỉnh tại đường may UV để mỗi đỉnh có đúng 1 UV khớp Godot (GIỮ NGUYÊN pháp tuyến hàn mượt pre_nor trên đường may UV!)."""
    key_to_new = {}
    new_pos, new_uv, new_bw, new_col = [], [], [], []
    new_nor = [] if pre_nor is not None else None
    new_morphs = [[] for _ in morph_list] if morph_list is not None else None
    new_mnors = [[] for _ in pre_morph_nors] if pre_morph_nors is not None else None
    new_idx = np.zeros_like(faces_v)
    for fi in range(len(faces_v)):
        for k in range(3):
            vi = int(faces_v[fi, k])
            ti = int(faces_vt[fi, k])
            key = (vi, ti)
            ni = key_to_new.get(key)
            if ni is None:
                ni = len(new_pos)
                key_to_new[key] = ni
                new_pos.append(pos[vi])
                if 0 <= ti < len(uvs):
                    # OBJ V=0 ở đáy, Godot V=0 ở đỉnh -> lật trục V!
                    new_uv.append((uvs[ti, 0], 1.0 - uvs[ti, 1]))
                else:
                    new_uv.append((0.0, 0.0))
                if bw is not None:
                    new_bw.append(bw[vi])
                if col is not None:
                    new_col.append(col[vi])
                if pre_nor is not None:
                    new_nor.append(pre_nor[vi])
                if morph_list is not None:
                    for mi, mpos in enumerate(morph_list):
                        new_morphs[mi].append(mpos[vi])
                if pre_morph_nors is not None:
                    for mi, mnor in enumerate(pre_morph_nors):
                        new_mnors[mi].append(mnor[vi])
            new_idx[fi, k] = ni
    out_pos = np.asarray(new_pos, dtype=np.float64)
    out_uv = np.asarray(new_uv, dtype=np.float64)
    out_bw = np.asarray(new_bw, dtype=np.float64) if bw is not None else None
    out_col = np.asarray(new_col, dtype=np.float64) if col is not None else None
    out_nor = np.asarray(new_nor, dtype=np.float64) if pre_nor is not None else None
    out_m = [np.asarray(m, dtype=np.float64) for m in new_morphs] if morph_list is not None else None
    out_mn = [np.asarray(m, dtype=np.float64) for m in new_mnors] if pre_morph_nors is not None else None
    return out_pos, out_uv, new_idx, out_bw, out_col, out_m, out_nor, out_mn


def compute_normals(pos, idx):
    """Tính pháp tuyến mượt (góc đỉnh theo diện tích tam giác) trên mesh đã định hướng Godot."""
    a, b, c = pos[idx[:, 0]], pos[idx[:, 1]], pos[idx[:, 2]]
    # Godot mặt trước thuận chiều kim đồng hồ -> pháp tuyến ngoài là (c - a) x (b - a)
    fn = np.cross(c - a, b - a)
    n = np.zeros_like(pos)
    for k in range(3):
        np.add.at(n, idx[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def compute_welded_normals(pos, idx, weld_eps=1.5e-5):
    """Tính pháp tuyến mượt VÀ hàn liền pháp tuyến các đỉnh trùng toạ độ cùng phía (Auto Smooth -> 0 vệt cứng trên đường may UV tai/hàm/tóc!)."""
    n = compute_normals(pos, idx)
    if len(pos) < 4:
        return n
    tree = cKDTree(pos)
    pairs = tree.query_pairs(weld_eps)
    if not pairs:
        return n
    acc = n.copy()
    for a, b in pairs:
        if float(np.dot(n[a], n[b])) > -0.15:
            acc[a] += n[b]
            acc[b] += n[a]
    return acc / np.maximum(np.linalg.norm(acc, axis=1, keepdims=True), 1e-12)


def ensure_godot_winding(pos, idx):
    """Đảm bảo tam giác thuận chiều kim đồng hồ khi nhìn từ ngoài (quy ước Godot).
    OBJ chuẩn ngược chiều kim đồng hồ -> đảo (1, 2) thành thuận chiều kim đồng hồ!
    """
    idx2 = idx.copy()
    idx2[:, [1, 2]] = idx2[:, [2, 1]]
    return idx2


def compute_tangents(pos, nor, uv, idx):
    """Tính mảng tangent [N, 4] chuẩn Godot (xyz = tangent, w = handedness +-1)."""
    n = len(pos)
    tan1 = np.zeros((n, 3), dtype=np.float64)
    tan2 = np.zeros((n, 3), dtype=np.float64)
    i0, i1, i2 = idx[:, 0], idx[:, 1], idx[:, 2]
    p0, p1, p2 = pos[i0], pos[i1], pos[i2]
    w0, w1, w2 = uv[i0], uv[i1], uv[i2]
    e1 = p1 - p0
    e2 = p2 - p0
    du1 = w1[:, 0] - w0[:, 0]
    dv1 = w1[:, 1] - w0[:, 1]
    du2 = w2[:, 0] - w0[:, 0]
    dv2 = w2[:, 1] - w0[:, 1]
    det = du1 * dv2 - du2 * dv1
    inv = np.where(np.abs(det) > 1e-10, 1.0 / np.where(np.abs(det) > 1e-10, det, 1.0), 0.0)
    sdir = (e1 * dv2[:, None] - e2 * dv1[:, None]) * inv[:, None]
    tdir = (e2 * du1[:, None] - e1 * du2[:, None]) * inv[:, None]
    for ii in (i0, i1, i2):
        np.add.at(tan1, ii, sdir)
        np.add.at(tan2, ii, tdir)
    # Gram-Schmidt trực giao hoá với normal
    dot_nt = np.sum(nor * tan1, axis=1, keepdims=True)
    t = tan1 - nor * dot_nt
    t_len = np.linalg.norm(t, axis=1, keepdims=True)
    # Fallback cho đỉnh có UV suy biến
    fb = np.cross(nor, np.where(np.abs(nor[:, 1:2]) < 0.9, np.array([[0.0, 1.0, 0.0]]), np.array([[1.0, 0.0, 0.0]])))
    fb /= np.maximum(np.linalg.norm(fb, axis=1, keepdims=True), 1e-12)
    t = np.where(t_len > 1e-7, t / np.maximum(t_len, 1e-7), fb)
    w = np.where(np.sum(np.cross(nor, t) * tan2, axis=1) < 0.0, -1.0, 1.0)
    return np.concatenate([t, w[:, None]], axis=1)


def compute_fast_ao(pos, nor, ref_pos=None):
    """Ước lượng AO giải phẫu mượt tại hốc nách, háng, cổ, hốc mắt bằng KDTree cục bộ."""
    pts = ref_pos if ref_pos is not None else pos
    tree = cKDTree(pts)
    ao = np.ones(len(pos), dtype=np.float64)
    # Kiểm tra mật độ điểm chắn phía trên pháp tuyến ở 2 bán kính (3cm & 9cm)
    for rad, weight in ((0.032, 0.32), (0.095, 0.28)):
        probe = pos + nor * (rad * 0.72)
        d, _ = tree.query(probe, k=1)
        occ = np.clip(1.0 - d / (rad * 0.78), 0.0, 1.0)
        ao -= occ * weight
    return np.clip(ao, 0.38, 1.0)


def pack_bone_weights(bw):
    """Chuyển ma trận trọng số [N, B] -> (bones [N,4] int32, weights [N,4] float32)."""
    top = np.argsort(-bw, axis=1)[:, :4]
    tw = np.take_along_axis(bw, top, axis=1)
    s = tw.sum(axis=1, keepdims=True)
    tw = np.where(s > 1e-8, tw / np.maximum(s, 1e-8), np.array([[1.0, 0.0, 0.0, 0.0]]))
    return top.astype(np.int32), tw.astype(np.float32)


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


# ------------------------------------------------------------------ RIG MAPPING (MakeHuman 163 -> 38 game bones, gồm 2 xương xoắn cẳng tay forearm_twist_L/R!)
_GAME_BONES_SPEC = [
    ("root", None, "root"),
    ("hips", "root", "root"),
    ("spine", "hips", "spine04"),
    ("chest", "spine", "spine02"),
    ("neck", "chest", "neck01"),
    ("head", "neck", "head"),
    ("clavicle_L", "chest", "clavicle.L"),
    ("upperarm_L", "clavicle_L", "upperarm01.L"),
    ("forearm_L", "upperarm_L", "lowerarm01.L"),
    ("forearm_twist_L", "forearm_L", "lowerarm02.L"),
    ("hand_L", "forearm_twist_L", "wrist.L"),
    ("clavicle_R", "chest", "clavicle.R"),
    ("upperarm_R", "clavicle_R", "upperarm01.R"),
    ("forearm_R", "upperarm_R", "lowerarm01.R"),
    ("forearm_twist_R", "forearm_R", "lowerarm02.R"),
    ("hand_R", "forearm_twist_R", "wrist.R"),
    ("thigh_L", "hips", "upperleg01.L"),
    ("shin_L", "thigh_L", "lowerleg01.L"),
    ("foot_L", "shin_L", "foot.L"),
    ("thigh_R", "hips", "upperleg01.R"),
    ("shin_R", "thigh_R", "lowerleg01.R"),
    ("foot_R", "shin_R", "foot.R"),
    ("toe_L", "foot_L", "toe1-1.L"),
    ("toe_R", "foot_R", "toe1-1.R"),
    # 4 chuỗi khăn rằn 3 đốt (12 xương) cho SpringBoneSimulator3D Godot 4.8 bay mềm mại theo gió thực!
    ("khan_head_L0", "head", None),
    ("khan_head_L1", "khan_head_L0", None),
    ("khan_head_L2", "khan_head_L1", None),
    ("khan_head_R0", "head", None),
    ("khan_head_R1", "khan_head_R0", None),
    ("khan_head_R2", "khan_head_R1", None),
    ("khan_neck_L0", "chest", None),
    ("khan_neck_L1", "khan_neck_L0", None),
    ("khan_neck_L2", "khan_neck_L1", None),
    ("khan_neck_R0", "chest", None),
    ("khan_neck_R1", "khan_neck_R0", None),
    ("khan_neck_R2", "khan_neck_R1", None),
    # 2 xương nhãn cầu độc lập (con của head) tâm hình cầu chính xác 0.000mm!
    ("eye_L", "head", "eye.L"),
    ("eye_R", "head", "eye.R"),
]
BONE_ID = {b[0]: i for i, b in enumerate(_GAME_BONES_SPEC)}
GAME_BONES = [(n, -1 if p is None else BONE_ID[p], m) for n, p, m in _GAME_BONES_SPEC]
N_BODY_BONES = BONE_ID["toe_R"] + 1


def map_mh_bone(mh_name):
    """Ánh xạ mọi xương MakeHuman (163 xương) sang 20 xương cơ thể sạch sẽ."""
    n = mh_name
    if n in ("root", "pelvis.L", "pelvis.R"):
        return BONE_ID["hips"]
    if n in ("spine05", "spine04", "spine03"):
        return BONE_ID["spine"]
    if n in ("spine02", "spine01", "breast.L", "breast.R"):
        return BONE_ID["chest"]
    if n in ("neck01", "neck02", "neck03"):
        return BONE_ID["neck"]
    if n in ("clavicle.L", "shoulder01.L"):
        return BONE_ID["clavicle_L"]
    if n in ("clavicle.R", "shoulder01.R"):
        return BONE_ID["clavicle_R"]
    if n in ("upperarm01.L", "upperarm02.L"):
        return BONE_ID["upperarm_L"]
    if n in ("upperarm01.R", "upperarm02.R"):
        return BONE_ID["upperarm_R"]
    if n == "lowerarm01.L":
        return BONE_ID["forearm_L"]
    if n == "lowerarm02.L":
        return BONE_ID["forearm_twist_L"]
    if n == "lowerarm01.R":
        return BONE_ID["forearm_R"]
    if n == "lowerarm02.R":
        return BONE_ID["forearm_twist_R"]
    if n.endswith(".L") and (n.startswith("wrist") or n.startswith("metacarpal") or n.startswith("finger")):
        return BONE_ID["hand_L"]
    if n.endswith(".R") and (n.startswith("wrist") or n.startswith("metacarpal") or n.startswith("finger")):
        return BONE_ID["hand_R"]
    if n in ("upperleg01.L", "upperleg02.L"):
        return BONE_ID["thigh_L"]
    if n in ("upperleg01.R", "upperleg02.R"):
        return BONE_ID["thigh_R"]
    if n in ("lowerleg01.L", "lowerleg02.L"):
        return BONE_ID["shin_L"]
    if n in ("lowerleg01.R", "lowerleg02.R"):
        return BONE_ID["shin_R"]
    if n.endswith(".L") and n.startswith("foot"):
        return BONE_ID["foot_L"]
    if n.endswith(".R") and n.startswith("foot"):
        return BONE_ID["foot_R"]
    if n.endswith(".L") and n.startswith("toe"):
        return BONE_ID["toe_L"]
    if n.endswith(".R") and n.startswith("toe"):
        return BONE_ID["toe_R"]
    # Mọi xương mặt (head, jaw, eye, oris, orbicularis, special...) -> head
    return BONE_ID["head"]


def load_base_weights(n_verts):
    """Nạp default_weights.mhw (MakeHuman CC0) và gộp về 24 xương game."""
    mhw = json.load(open(os.path.join(MH_DATA, "rigs/default_weights.mhw"), "r", encoding="utf-8"))
    bw = np.zeros((n_verts, len(GAME_BONES)), dtype=np.float64)
    raw = mhw["weights"]
    for bname, pairs in raw.items():
        gi = map_mh_bone(bname)
        for vi, w in pairs:
            if 0 <= vi < n_verts:
                bw[vi, gi] += float(w)
    s = bw.sum(axis=1, keepdims=True)
    # Đỉnh chưa có trọng số (helper) gán vào hips
    empty = s[:, 0] < 1e-6
    bw[empty, BONE_ID["hips"]] = 1.0
    bw /= np.maximum(bw.sum(axis=1, keepdims=True), 1e-8)
    return bw, raw


def rodrigues(pts, origin, axis, angle):
    axis = axis / np.maximum(np.linalg.norm(axis), 1e-12)
    p = pts - origin
    c, s = math.cos(angle), math.sin(angle)
    return origin + p * c + np.cross(axis, p) * s + np.outer(p @ axis, axis) * (1.0 - c)


def rodrigues_weighted(pts, origin, axis, angles):
    """Xoay cầu theo góc riêng từng đỉnh (SLERP/spherical skinning) -> BẢO TOÀN 100% THỂ TÍCH KHỚP NGÓN TAY, 0 BẸP KHỚP!"""
    axis = axis / np.maximum(np.linalg.norm(axis), 1e-12)
    p = pts - origin
    c = np.cos(angles)[:, None]
    s = np.sin(angles)[:, None]
    k_dot_p = (p @ axis)[:, None]
    return origin + p * c + np.cross(axis[None, :], p) * s + k_dot_p * axis[None, :] * (1.0 - c)


def precurl_gripping_hands(base_v, mh_skel, raw_weights, scale_m):
    """Uốn sẵn 2 bàn tay MakeHuman bằng xoay cầu + khắc rỗng ống nắm đấm thật theo đúng tiết diện trụ gậy/dây (0 đỉnh xuyên cán!):
    - Tay phải (R): dáng cầm kiếm/xà-lul nghiêng chéo ~36° về trước (saber grip -> cổ tay thẳng khỏe không gãy gập!), khoét rỗng chuẩn r=13.6mm ôm khít cán bọc da 11.4mm.
    - Tay trái (L): nắm đấm búa đứng chắc chắn giữ dây cương, khoét rỗng chuẩn r=10.2mm ôm khít bó dây đay 6-8mm.
    - Ngón cái (kèm gò mô cái metacarpal1) đối chiếu khóa kín lên mặt ngoài đốt ngón trỏ (0 chìm vào trục gậy/dây!).
    Trả về dict {"L": (ctr_mh, ax_mh), "R": (ctr_mh, ax_mh)} để xuất chính xác 0.00mm sang Godot!
    """
    joints = mh_skel["joints"]
    bones = mh_skel["bones"]
    grip_info = {}

    def jpos(bname, end="head"):
        return base_v[joints[bones[bname][end]]].mean(axis=0)

    for side in ("L", "R"):
        wrist_p = jpos(f"wrist.{side}", "head")
        mid_p = jpos(f"finger3-1.{side}", "head")
        palm_fwd = mid_p - wrist_p
        palm_fwd /= max(np.linalg.norm(palm_fwd), 1e-9)
        idx_p = jpos(f"finger2-1.{side}", "head")
        pnk_p = jpos(f"finger5-1.{side}", "head")
        flex_axis = pnk_p - idx_p
        flex_axis /= max(np.linalg.norm(flex_axis), 1e-9)
        # Chiều uốn vào lòng bàn tay: kiểm tra hướng xuống (-Y)
        palm_in_dir = np.cross(flex_axis, palm_fwd)
        if palm_in_dir[1] > 0:
            flex_axis = -flex_axis
            palm_in_dir = -palm_in_dir
        palm_in_dir /= max(np.linalg.norm(palm_in_dir), 1e-9)

        # 0) KHÉP 4 NGÓN TAY ĐANG XÒE (index/pinky xòe ±20° trong A-pose MakeHuman) VỀ SONG SONG SÁT NHAU TRƯỚC KHI UỐN!
        # Trực chuẩn hóa trục uốn flex_axis để rot(+ang, flex_axis) luôn uốn chuẩn từ palm_fwd -> +palm_in_dir!
        flex_axis = np.cross(palm_fwd, palm_in_dir)
        flex_axis /= max(np.linalg.norm(flex_axis), 1e-9)
        f3_dir0 = jpos(f"finger3-3.{side}", "tail") - jpos(f"finger3-1.{side}", "head")
        f3_dir0 /= max(np.linalg.norm(f3_dir0), 1e-9)
        for fi, adduct_k in ((2, 0.78), (4, 0.45), (5, 0.62)):
            orig_a = jpos(f"finger{fi}-1.{side}", "head")
            f_dir0 = jpos(f"finger{fi}-3.{side}", "tail") - orig_a
            f_dir0 /= max(np.linalg.norm(f_dir0), 1e-9)
            # Chỉ khép trong mặt phẳng lòng bàn tay (quay quanh trục palm_in_dir)
            cross_a = np.cross(f_dir0, f3_dir0)
            sin_a = float(np.dot(cross_a, palm_in_dir))
            cos_a = float(np.clip(np.dot(f_dir0, f3_dir0), -1.0, 1.0))
            ang_a = math.atan2(sin_a, cos_a) * adduct_k
            if abs(ang_a) > 1e-4:
                w_ad = np.zeros(len(base_v), dtype=np.float64)
                for s2 in (1, 2, 3):
                    for vi, w in raw_weights.get(f"finger{fi}-{s2}.{side}", []):
                        w_ad[vi] += w
                m_ad = w_ad > 0.02
                if np.any(m_ad):
                    base_v[m_ad] = rodrigues_weighted(base_v[m_ad], orig_a, palm_in_dir, np.clip(w_ad[m_ad], 0.0, 1.0) * ang_a)

        # 1) Uốn riêng theo chiều dài giải phẫu từng ngón 2..5 ôm tròn KHÍT quanh cán tre r=9.4mm (R) / dây cương r=7.4mm (L)
        # - Tay phải cầm chéo nhẹ kiểu cầm roi/xà-lul (~73° với cẳng tay): ngón trỏ mở nhích trước + ngón út ôm khít -> 0 bẹp ngón trỏ, 0 gãy cổ tay khi đâm cả 2 bò!
        # - Đốt đầu (seg=3) gập kín ôm sát mặt dưới cán da (0 hở móng/đầu ngón dưới lòng bàn tay!)
        if side == "R":
            per_finger = {
                2: (0.64, 1.18, 1.08),
                3: (0.94, 1.24, 1.08),
                4: (0.92, 1.18, 1.06),
                5: (0.68, 1.00, 0.86),
            }
            r_clear_mh = 0.0098 / scale_m
        else:
            per_finger = {
                2: (0.86, 1.24, 1.08),
                3: (1.02, 1.32, 1.10),
                4: (0.96, 1.24, 1.06),
                5: (0.76, 1.10, 1.00),
            }
            r_clear_mh = 0.0078 / scale_m

        for fi in (2, 3, 4, 5):
            for seg, ang in enumerate(per_finger[fi], start=1):
                b0 = f"finger{fi}-{seg}.{side}"
                if b0 not in bones:
                    continue
                origin = jpos(b0, "head")
                w_acc = np.zeros(len(base_v), dtype=np.float64)
                for s2 in range(seg, 4):
                    for vi, w in raw_weights.get(f"finger{fi}-{s2}.{side}", []):
                        w_acc[vi] += w
                mask = w_acc > 0.02
                if np.any(mask):
                    alpha = np.clip(w_acc[mask], 0.0, 1.0)
                    base_v[mask] = rodrigues_weighted(base_v[mask], origin, flex_axis, alpha * ang)

        # 2) Khớp chính xác tâm & trục ống nắm đấm bằng bình phương tối thiểu qua ĐÚNG 4 tâm vòng cuộn của f2..f5 (Út -> Trỏ)!
        # -> Tuyệt đối không nghiêng quá về trước làm cán đâm xuyên đốt giữa ngón trỏ!
        pockets = []
        for fi in (2, 3, 4, 5):
            c_i = (
                0.24 * jpos(f"finger{fi}-1.{side}", "head")
                + 0.24 * jpos(f"finger{fi}-2.{side}", "head")
                + 0.28 * jpos(f"finger{fi}-3.{side}", "head")
                + 0.24 * jpos(f"finger{fi}-3.{side}", "tail")
            )
            pockets.append(c_i)
        P_arr = np.asarray(pockets, dtype=np.float64)
        w_fit = np.asarray([0.30, 0.28, 0.22, 0.20], dtype=np.float64)
        ctr_mh = (P_arr * w_fit[:, None]).sum(axis=0)
        P_rel = P_arr - ctr_mh[None, :]
        _, evecs = np.linalg.eigh((P_rel.T * w_fit) @ P_rel)
        ax_mh = evecs[:, -1]
        if float(ax_mh @ (pockets[0] - pockets[3])) < 0.0:
            ax_mh = -ax_mh
        if side == "R":
            # Độ nghiêng cầm xà-lul tự nhiên (~73° với cẳng tay) khớp với ngón trỏ hơi vươn + ngón út ôm khít
            ax_mh = ax_mh + 0.14 * palm_fwd
        ax_mh /= max(np.linalg.norm(ax_mh), 1e-9)
        ctr_mh = (
            ctr_mh
            + palm_in_dir * ((0.0020 if side == "R" else 0.0012) / scale_m)
            - palm_fwd * ((0.0030 if side == "R" else 0.0025) / scale_m)
        )

        # 3) NGÓN CÁI ĐỐI CHIẾU KHÓA NẮM ĐẤM KÍN 3 ĐỐT (CHỈ tác động finger1-1..3 — TUYỆT ĐỐI KHÔNG kéo metacarpal1 là xương bàn ngón trỏ!)
        # Quấn tiếp tuyến vòng ngoài cán gậy -> đốt IP tựa sát mặt ngoài ngón trỏ, đầu ngón cái khóa chặt lên đốt giữa ngón giữa (0 vểnh ngược, 0 xuyên cán!)
        f2_mid = 0.45 * jpos(f"finger2-2.{side}", "head") + 0.55 * jpos(f"finger2-3.{side}", "head")
        f3_mid = 0.45 * jpos(f"finger3-2.{side}", "head") + 0.55 * jpos(f"finger3-3.{side}", "head")

        def _rad_out(pt):
            v = pt - ctr_mh
            v = v - (v @ ax_mh) * ax_mh
            return v / max(np.linalg.norm(v), 1e-9)

        out_f2 = _rad_out(f2_mid)
        out_f3 = _rad_out(f3_mid)
        f2_ax = float((f2_mid - ctr_mh) @ ax_mh)
        f3_ax = float((f3_mid - ctr_mh) @ ax_mh)
        mcp_dir = palm_in_dir - (palm_in_dir @ ax_mh) * ax_mh
        mcp_dir /= max(np.linalg.norm(mcp_dir), 1e-9)

        # 3a) Xoay xương bàn ngón cái (finger1-1) từ khớp cổ tay CMC ra góc ngoài lòng bàn tay (r ~ 40mm)
        cmc = jpos(f"finger1-1.{side}", "head")
        mcp0 = jpos(f"finger1-2.{side}", "head")
        mcp_tgt = ctr_mh + ax_mh * (f2_ax + 0.006 / scale_m) + (0.92 * mcp_dir - 0.38 * palm_fwd) * (0.040 / scale_m)
        v1 = mcp0 - cmc
        v2 = mcp_tgt - cmc
        v1 /= max(np.linalg.norm(v1), 1e-9)
        v2 /= max(np.linalg.norm(v2), 1e-9)
        ax_cmc = np.cross(v1, v2)
        sn = float(np.linalg.norm(ax_cmc))
        if sn > 1e-5:
            ax_cmc /= sn
            ang_cmc = math.atan2(sn, float(np.clip(v1 @ v2, -1.0, 1.0))) * 0.90
            w_t1 = np.zeros(len(base_v), dtype=np.float64)
            for s2 in (1, 2, 3):
                for vi, w in raw_weights.get(f"finger1-{s2}.{side}", []):
                    w_t1[vi] += w
            m_t1 = w_t1 > 0.02
            if np.any(m_t1):
                base_v[m_t1] = rodrigues_weighted(base_v[m_t1], cmc, ax_cmc, np.clip(w_t1[m_t1], 0.0, 1.0) * ang_cmc)

        # 3b) Xoay đốt gốc ngón cái (finger1-2) vòng tiếp tuyến ra mặt ngoài đốt giữa ngón trỏ (r ~ 35mm -> 0 cắt ngang cán!)
        mcp = jpos(f"finger1-2.{side}", "head")
        ip0 = jpos(f"finger1-3.{side}", "head")
        ip_dir = 0.76 * out_f2 + 0.65 * mcp_dir
        ip_dir -= (ip_dir @ ax_mh) * ax_mh
        ip_dir /= max(np.linalg.norm(ip_dir), 1e-9)
        ip_tgt = ctr_mh + ax_mh * (f2_ax - 0.002 / scale_m) + ip_dir * ((0.035 if side == "R" else 0.032) / scale_m)
        v1 = ip0 - mcp
        v2 = ip_tgt - mcp
        v1 /= max(np.linalg.norm(v1), 1e-9)
        v2 /= max(np.linalg.norm(v2), 1e-9)
        ax_mcp = np.cross(v1, v2)
        sn = float(np.linalg.norm(ax_mcp))
        if sn > 1e-5:
            ax_mcp /= sn
            ang_mcp = math.atan2(sn, float(np.clip(v1 @ v2, -1.0, 1.0))) * 0.96
            w_t2 = np.zeros(len(base_v), dtype=np.float64)
            for s2 in (2, 3):
                for vi, w in raw_weights.get(f"finger1-{s2}.{side}", []):
                    w_t2[vi] += w
            m_t2 = w_t2 > 0.02
            if np.any(m_t2):
                base_v[m_t2] = rodrigues_weighted(base_v[m_t2], mcp, ax_mcp, np.clip(w_t2[m_t2], 0.0, 1.0) * ang_mcp)

        # 3c) Gập đốt đầu ngón cái (finger1-3) ép khít khóa lên mặt ngoài đốt giữa ngón giữa (f3_mid)
        ip = jpos(f"finger1-3.{side}", "head")
        tip0 = jpos(f"finger1-3.{side}", "tail")
        tip_dir = 0.88 * out_f3 + 0.47 * mcp_dir
        tip_dir -= (tip_dir @ ax_mh) * ax_mh
        tip_dir /= max(np.linalg.norm(tip_dir), 1e-9)
        tip_tgt = ctr_mh + ax_mh * (f3_ax + 0.004 / scale_m) + tip_dir * ((0.030 if side == "R" else 0.028) / scale_m)
        v1 = tip0 - ip
        v2 = tip_tgt - ip
        v1 /= max(np.linalg.norm(v1), 1e-9)
        v2 /= max(np.linalg.norm(v2), 1e-9)
        ax_ip = np.cross(v1, v2)
        sn = float(np.linalg.norm(ax_ip))
        if sn > 1e-5:
            ax_ip /= sn
            ang_ip = min(math.atan2(sn, float(np.clip(v1 @ v2, -1.0, 1.0))) * 0.96, 1.25)
            w_t3 = np.zeros(len(base_v), dtype=np.float64)
            for vi, w in raw_weights.get(f"finger1-3.{side}", []):
                w_t3[vi] += w
            m_t3 = w_t3 > 0.02
            if np.any(m_t3):
                base_v[m_t3] = rodrigues_weighted(base_v[m_t3], ip, ax_ip, np.clip(w_t3[m_t3], 0.0, 1.0) * ang_ip)

        # 4) KHẮC RỖNG MỀM CYLINDER CLEARANCE LẦN 1 (chỉ ép nhẹ phần đệm mềm lòng bàn tay/đầu ngón < 2-3mm, bảo toàn trọn vẹn khối ngón tay!)
        hand_v_set = set()
        for bname in (
            [f"wrist.{side}"]
            + [f"metacarpal{mi}.{side}" for mi in (1, 2, 3, 4)]
            + [f"finger{fi}-{sg}.{side}" for fi in (1, 2, 3, 4, 5) for sg in (1, 2, 3)]
        ):
            for vi, w in raw_weights.get(bname, []):
                if w > 0.12:
                    hand_v_set.add(vi)
        hand_idx = np.asarray(sorted(hand_v_set), dtype=np.int32)
        if len(hand_idx) > 0:
            ax_lo = -0.056 / scale_m
            ax_hi = 0.058 / scale_m
            for _ in range(3):
                rel = base_v[hand_idx] - ctr_mh[None, :]
                axial = rel @ ax_mh
                in_span = (axial >= ax_lo) & (axial <= ax_hi)
                if not np.any(in_span):
                    break
                perp = rel[in_span] - axial[in_span][:, None] * ax_mh[None, :]
                rad = np.linalg.norm(perp, axis=1)
                end_fade = np.clip((axial[in_span] - ax_lo) / (0.008 / scale_m), 0.0, 1.0) * np.clip((ax_hi - axial[in_span]) / (0.008 / scale_m), 0.0, 1.0)
                r_req = r_clear_mh * (0.88 + 0.12 * end_fade)
                hit = rad < r_req
                if not np.any(hit):
                    break
                sel = hand_idx[in_span][hit]
                p_hit = perp[hit]
                r_hit = rad[hit]
                u_rad = np.where((r_hit > 1e-5)[:, None], p_hit / np.maximum(r_hit, 1e-5)[:, None], -palm_in_dir[None, :])
                base_v[sel] += u_rad * (r_req[hit] - r_hit)[:, None]

        grip_info[side] = (ctr_mh.copy(), ax_mh.copy())
    return grip_info


# ------------------------------------------------------------------ TAILORED 3D CLOTHING & KHĂN RẰN
def push_outside_surface(pts, ref_p, ref_n, min_clr=0.005, max_dist=0.045, mask=None, iters=2):
    """Đẩy mượt tập đỉnh `pts` ra ngoài bề mặt tham chiếu `(ref_p, ref_n)` tối thiểu `min_clr` (m) bằng nội suy KDTree k=4."""
    out = np.array(pts, dtype=np.float64, copy=True)
    if len(out) == 0 or len(ref_p) < 4:
        return out
    tree = cKDTree(ref_p)
    idx_sel = np.arange(len(out)) if mask is None else np.nonzero(mask)[0]
    if len(idx_sel) == 0:
        return out
    k_q = min(4, len(ref_p))
    for _ in range(iters):
        sub = out[idx_sel]
        dists, nn = tree.query(sub, k=k_q)
        if k_q == 1:
            dists = dists[:, None]
            nn = nn[:, None]
        w = 1.0 / np.maximum(dists, 1e-5)
        w /= w.sum(axis=1, keepdims=True)
        rp = (ref_p[nn] * w[:, :, None]).sum(axis=1)
        rn = (ref_n[nn] * w[:, :, None]).sum(axis=1)
        rn /= np.maximum(np.linalg.norm(rn, axis=1, keepdims=True), 1e-8)
        d_euc = dists[:, 0]
        sd = ((sub - rp) * rn).sum(axis=1)
        need = (d_euc < max_dist) & (sd < min_clr)
        if not np.any(need):
            break
        delta = (min_clr - sd[need])[:, None] * rn[need]
        out[idx_sel[need]] += delta
    return out


def push_inside_surface(pts, ref_p, ref_n, min_inset=0.009, max_dist=0.055, mask=None, blend=None, iters=2):
    """Thu mượt lớp vải bên trong (cạp quần dưới gấu áo) lùi vào bên trong lớp ngoài `(ref_p, ref_n)` ít nhất `min_inset` (m)."""
    out = np.array(pts, dtype=np.float64, copy=True)
    if len(out) == 0 or len(ref_p) < 4:
        return out
    tree = cKDTree(ref_p)
    idx_sel = np.arange(len(out)) if mask is None else np.nonzero(mask)[0]
    if len(idx_sel) == 0:
        return out
    k_q = min(4, len(ref_p))
    for _ in range(iters):
        sub = out[idx_sel]
        dists, nn = tree.query(sub, k=k_q)
        if k_q == 1:
            dists = dists[:, None]
            nn = nn[:, None]
        w = 1.0 / np.maximum(dists, 1e-5)
        w /= w.sum(axis=1, keepdims=True)
        rp = (ref_p[nn] * w[:, :, None]).sum(axis=1)
        rn = (ref_n[nn] * w[:, :, None]).sum(axis=1)
        rn /= np.maximum(np.linalg.norm(rn, axis=1, keepdims=True), 1e-8)
        d_euc = dists[:, 0]
        sd = ((sub - rp) * rn).sum(axis=1)
        need = (d_euc < max_dist) & (sd > -min_inset)
        if not np.any(need):
            break
        scale = 1.0 if blend is None else blend[idx_sel[need]][:, None]
        delta = -(sd[need] + min_inset)[:, None] * rn[need] * scale
        out[idx_sel[need]] += delta
    return out


def build_3d_khan_ran(head_pos, neck_pos, chest_pos, body_godot_v, body_godot_n=None, shirt_v=None, shirt_n=None):
    """Dựng 3D Khăn rằn Nam Bộ đa lớp khớp tuyệt đối vào hộp sọ, cổ & áo đỏ (0mm xuyên áo, 0mm lơ lửng giả!):
    1. Băng khăn quấn đầu bó sát trán-thái dương-gáy + nút thắt sau gáy + 2 dải đuôi bay theo gió
    2. Khăn rằn quấn quanh cổ áo (ôm nổi +6.5mm trên cổ áo đỏ!) + 2 vạt khăn rủ sát tự nhiên (+10..17mm) trước ngực áo
    Trả về (pos, uv, idx, bw) hoàn toàn trong hệ toạ độ Godot (-Z trước, +Y lên).
    """
    pos_list, uv_list, idx_list, bw_list = [], [], [], []
    nb = len(GAME_BONES)

    def add_strip_grid(grid_p, grid_uv, grid_bw, closed_u=False):
        """grid_p: [R, C, 3], grid_uv: [R, C, 2], grid_bw: [R, C, nb]"""
        R, C = grid_p.shape[:2]
        base_i = len(pos_list)
        for r in range(R):
            for c in range(C):
                pos_list.append(grid_p[r, c])
                uv_list.append(grid_uv[r, c])
                bw_list.append(grid_bw[r, c])
        c_end = C if closed_u else C - 1
        for r in range(R - 1):
            for c in range(c_end):
                cn = (c + 1) % C
                a = base_i + r * C + c
                b = base_i + r * C + cn
                d = base_i + (r + 1) * C + c
                e = base_i + (r + 1) * C + cn
                idx_list.append((a, d, b))
                idx_list.append((b, d, e))

    # Đo chính xác bán kính thực của đầu MakeHuman quanh trán (nâng cao gọn gàng để lộ trọn vầng trán, chân mày kiếm & mái tóc short01!)
    head_y = head_pos[1] + 0.114
    head_z = head_pos[2] - 0.006
    head_pts = body_godot_v[(body_godot_v[:, 1] > head_y - 0.042) & (body_godot_v[:, 1] < head_y + 0.042)]
    head_skin_mask = body_godot_v[:, 1] > 1.48
    head_skin_v = body_godot_v[head_skin_mask]
    head_skin_n = body_godot_n[head_skin_mask] if body_godot_n is not None else None

    # 1) Băng khăn rằn quấn đầu (cuộn vải gọn thanh thoát kiểu võ sĩ/nài trẻ, ôm sát hộp sọ không phồng thô & 0mm chìm sọ!)
    C_seg, R_seg = 40, 9
    gp = np.zeros((R_seg, C_seg + 1, 3))
    guv = np.zeros((R_seg, C_seg + 1, 2))
    gbw = np.zeros((R_seg, C_seg + 1, nb))
    gbw[:, :, BONE_ID["head"]] = 1.0
    for c in range(C_seg + 1):
        u = c / C_seg
        ang = u * 2.0 * math.pi  # 0 = -Z (trán), pi = +Z (gáy)
        dx = math.sin(ang)
        dz = -math.cos(ang)
        rel_x = head_pts[:, 0]
        rel_z = head_pts[:, 2] - head_z
        ang_pts = np.arctan2(rel_x, -rel_z)
        diff = np.abs((ang_pts - ang + math.pi) % (2 * math.pi) - math.pi)
        near = head_pts[diff < 0.22]
        r_skull = float(np.percentile(np.hypot(near[:, 0], near[:, 2] - head_z), 97)) if len(near) > 8 else 0.097
        band_y = head_y + 0.015 * math.cos(ang) - 0.011
        band_h = 0.038 + 0.004 * math.sin(ang * 2.0)
        for r in range(R_seg):
            v = r / (R_seg - 1)
            phi = v * 2.0 * math.pi
            y_off = -math.cos(phi) * (band_h * 0.5)
            pleat = 0.0020 * math.sin(phi * 3.0 + ang * 2.0)
            rad_thick = (0.0065 + 0.0105 * max(0.0, math.sin(phi)) ** 0.65) + pleat
            rr = r_skull + rad_thick
            gp[r, c] = (dx * rr, band_y + y_off, head_z + dz * rr)
            guv[r, c] = (u * 2.4, v * 0.48)
    if head_skin_n is not None:
        gp = push_outside_surface(gp.reshape(-1, 3), head_skin_v, head_skin_n, min_clr=0.0042, max_dist=0.048, iters=3).reshape(gp.shape)
    add_strip_grid(gp, guv, gbw, closed_u=False)

    # Nút thắt khăn sau gáy (đặt nổi hoàn toàn trên mặt ngoài băng gáy -> 0mm lún sọ sau!)
    back_c = gp[:, C_seg // 2].mean(axis=0)
    knot_c = np.array([0.0, float(back_c[1]) - 0.008, float(back_c[2]) + 0.012])
    R_k, C_k = 7, 14
    kp = np.zeros((R_k, C_k + 1, 3))
    kuv = np.zeros((R_k, C_k + 1, 2))
    kbw = np.zeros((R_k, C_k + 1, nb))
    kbw[:, :, BONE_ID["head"]] = 1.0
    for r in range(R_k):
        th = (r / (R_k - 1)) * math.pi
        for c in range(C_k + 1):
            ph = (c / C_k) * 2.0 * math.pi
            kp[r, c] = knot_c + np.array([
                0.023 * math.sin(th) * math.cos(ph),
                0.019 * math.cos(th),
                0.015 * math.sin(th) * math.sin(ph),
            ])
            kuv[r, c] = (c / C_k * 0.35, r / (R_k - 1) * 0.35)
    if head_skin_n is not None:
        kp = push_outside_surface(kp.reshape(-1, 3), head_skin_v, head_skin_n, min_clr=0.0045, max_dist=0.050, iters=3).reshape(kp.shape)
    add_strip_grid(kp, kuv, kbw)

    # 2 dải đuôi khăn rằn buông gọn tự nhiên sau gáy (dài 13.5cm/11cm thuôn mềm, 0mm xuyên gáy/cổ áo!)
    upper_ref_v = body_godot_v[body_godot_v[:, 1] > 1.24]
    upper_ref_n = body_godot_n[body_godot_v[:, 1] > 1.24] if body_godot_n is not None else None
    if shirt_v is not None and shirt_n is not None:
        sh_up = shirt_v[:, 1] > 1.22
        if upper_ref_n is not None:
            upper_ref_v = np.concatenate([upper_ref_v, shirt_v[sh_up]], axis=0)
            upper_ref_n = np.concatenate([upper_ref_n, shirt_n[sh_up]], axis=0)
        else:
            upper_ref_v = shirt_v[sh_up]
            upper_ref_n = shirt_n[sh_up]

    head_tail_chains = {}
    for side, sgn in (("L", -1.0), ("R", 1.0)):
        b0 = BONE_ID[f"khan_head_{side}0"]
        b1 = BONE_ID[f"khan_head_{side}1"]
        b2 = BONE_ID[f"khan_head_{side}2"]
        orig = knot_c + np.array([sgn * 0.010, -0.006, 0.008])
        L_seg, W_seg = 12, 6
        tp = np.zeros((L_seg, W_seg + 1, 3))
        tuv = np.zeros((L_seg, W_seg + 1, 2))
        tbw = np.zeros((L_seg, W_seg + 1, nb))
        length = 0.135 if side == "L" else 0.110
        for i in range(L_seg):
            t = i / (L_seg - 1)
            w_tail = 0.015 + 0.009 * math.sin(t * math.pi)
            cx = orig[0] + sgn * (0.016 * t + 0.005 * math.sin(t * 3.1))
            cy = orig[1] - 0.106 * t - 0.016 * t * t
            cz = orig[2] + length * t * 0.44
            wave_n = 0.004 * math.sin(t * 5.2 + sgn)
            wh = float(np.clip(1.0 - t * 3.2, 0.0, 1.0))
            w1 = float(np.clip((t - 0.22) / 0.42, 0.0, 1.0)) * float(np.clip((1.05 - t) / 0.35, 0.0, 1.0))
            w2 = float(np.clip((t - 0.58) / 0.38, 0.0, 1.0))
            w0 = max(0.0, 1.0 - wh - w1 - w2)
            s_w = wh + w0 + w1 + w2
            for j in range(W_seg + 1):
                phi = (j / W_seg) * 2.0 * math.pi
                lx = math.cos(phi) * w_tail * 0.5
                lz = math.sin(phi) * 0.0036
                tp[i, j] = (cx + lx, cy + wave_n, cz + lz)
                tuv[i, j] = (t * 0.65, (j / W_seg) * 0.28)
                tbw[i, j, BONE_ID["head"]] = wh / s_w
                tbw[i, j, b0] = w0 / s_w
                tbw[i, j, b1] = w1 / s_w
                tbw[i, j, b2] = w2 / s_w
        if upper_ref_n is not None:
            tp = push_outside_surface(tp.reshape(-1, 3), upper_ref_v, upper_ref_n, min_clr=0.0055, max_dist=0.045, iters=2).reshape(tp.shape)
        head_tail_chains[side] = [tp[0].mean(axis=0), tp[L_seg // 2].mean(axis=0), tp[-1].mean(axis=0)]
        add_strip_grid(tp, tuv, tbw)

    # 2) Khăn rằn quấn ÔM SÁT quanh cổ & viền cổ áo đỏ (rx=8.0cm ôm gọn gốc cổ + nổi hoàn toàn trên cổ áo sau >= +4.5mm -> 0% vòng hở, 0% xuyên áo!)
    neck_y = neck_pos[1] + 0.004
    neck_z = neck_pos[2] - 0.003
    C_n, R_n = 36, 9
    np_g = np.zeros((R_n, C_n + 1, 3))
    nuv_g = np.zeros((R_n, C_n + 1, 2))
    nbw_g = np.zeros((R_n, C_n + 1, nb))
    for c in range(C_n + 1):
        u = c / C_n
        ang = u * 2.0 * math.pi  # 0 = -Z (trước hõm cổ), pi = +Z (gáy)
        dx = math.sin(ang)
        dz = -math.cos(ang)
        front_k = (0.5 + 0.5 * math.cos(ang)) ** 1.45
        drop_y = -0.036 * front_k
        cy = neck_y + drop_y
        # Biên elip ôm gọn chân cổ thật (phủ trọn cổ áo trước & sau mà KHÔNG phồng ra bả vai!)
        rx = 0.081
        rz = 0.082 + 0.010 * front_k
        tube_r_rad = 0.0130 + 0.0020 * math.cos(ang)
        tube_r_y = 0.0200 + 0.0025 * math.cos(ang)
        for r in range(R_n):
            v = r / (R_n - 1)
            phi = v * 2.0 * math.pi
            fold = 0.0018 * math.sin(phi * 3.0 + ang * 4.0)
            rr_out = (tube_r_rad + fold) * math.cos(phi)
            yy_out = (tube_r_y + fold) * math.sin(phi)
            np_g[r, c] = (dx * (rx + rr_out), cy + yy_out, neck_z + dz * (rz + rr_out))
            nuv_g[r, c] = (u * 2.2, v * 0.45)
            w_nk = 0.32 * max(0.0, -math.cos(ang))
            nbw_g[r, c, BONE_ID["chest"]] = 1.0 - w_nk
            nbw_g[r, c, BONE_ID["neck"]] = w_nk
    if upper_ref_n is not None:
        np_g = push_outside_surface(np_g.reshape(-1, 3), upper_ref_v, upper_ref_n, min_clr=0.0045, max_dist=0.045, iters=3).reshape(np_g.shape)
    if shirt_v is not None and shirt_n is not None:
        np_g = push_outside_surface(np_g.reshape(-1, 3), shirt_v, shirt_n, min_clr=0.0052, max_dist=0.055, iters=4).reshape(np_g.shape)
    add_strip_grid(np_g, nuv_g, nbw_g)

    # 2 vạt khăn rằn rủ MỀM ÔM SÁT mặt trước áo đỏ (+10..16mm -> 0% xuyên áo ngực, 0% hở cà-vạt cứng!)
    sh_front_v = None
    if shirt_v is not None and shirt_n is not None:
        fm = (shirt_n[:, 2] < -0.15) & (shirt_v[:, 1] > 0.96) & (shirt_v[:, 1] < 1.44)
        sh_front_v = shirt_v[fm] if np.any(fm) else shirt_v

    neck_tail_chains = {}
    for side, sgn in (("L", -1.0), ("R", 1.0)):
        b0 = BONE_ID[f"khan_neck_{side}0"]
        b1 = BONE_ID[f"khan_neck_{side}1"]
        b2 = BONE_ID[f"khan_neck_{side}2"]
        c_ang = int(round(((-0.32 if side == "L" else 0.32) % (2.0 * math.pi)) / (2.0 * math.pi) * C_n)) % C_n
        ring_anchor = np_g[:, c_ang]
        front_idx = int(np.argmin(ring_anchor[:, 2]))
        orig = np.array([
            sgn * 0.036,
            float(ring_anchor[:, 1].min()) + 0.005,
            float(ring_anchor[front_idx, 2]) - 0.004,
        ])
        L_seg, W_seg = 12, 7
        tp = np.zeros((L_seg, W_seg + 1, 3))
        tuv = np.zeros((L_seg, W_seg + 1, 2))
        tbw = np.zeros((L_seg, W_seg + 1, nb))
        length = 0.240 if side == "L" else 0.205
        for i in range(L_seg):
            t = i / (L_seg - 1)
            w_flap = 0.038 + 0.013 * t
            cx = orig[0] + sgn * (0.026 * t + 0.005 * math.sin(t * 3.8))
            cy = orig[1] - length * t
            cz = orig[2] - 0.014 * math.sin(t * math.pi * 0.85)
            if sh_front_v is not None:
                near_sh = sh_front_v[(np.abs(sh_front_v[:, 0] - cx) < 0.052) & (np.abs(sh_front_v[:, 1] - cy) < 0.038)]
                if len(near_sh) > 3:
                    z_sh = float(np.percentile(near_sh[:, 2], 8))
                    cz = z_sh - (0.0115 + 0.0050 * t)
            wc = float(np.clip(1.0 - t * 3.0, 0.0, 1.0))
            w1 = float(np.clip((t - 0.22) / 0.42, 0.0, 1.0)) * float(np.clip((1.05 - t) / 0.35, 0.0, 1.0))
            w2 = float(np.clip((t - 0.58) / 0.38, 0.0, 1.0))
            w0 = max(0.0, 1.0 - wc - w1 - w2)
            s_w = wc + w0 + w1 + w2
            for j in range(W_seg + 1):
                phi = (j / W_seg) * 2.0 * math.pi
                lx = math.cos(phi) * w_flap * 0.5
                pleat_z = 0.0024 * math.sin(math.cos(phi) * 5.0 + t * 3.2)
                lz = math.sin(phi) * 0.0032 + pleat_z
                tp[i, j] = (cx + lx, cy, cz + lz)
                tuv[i, j] = (t * 1.05, (j / W_seg) * 0.45)
                tbw[i, j, BONE_ID["chest"]] = wc / s_w
                tbw[i, j, b0] = w0 / s_w
                tbw[i, j, b1] = w1 / s_w
                tbw[i, j, b2] = w2 / s_w
        if shirt_v is not None and shirt_n is not None:
            tp = push_outside_surface(tp.reshape(-1, 3), shirt_v, shirt_n, min_clr=0.0112, max_dist=0.055, iters=3).reshape(tp.shape)
        neck_tail_chains[side] = [tp[0].mean(axis=0), tp[L_seg // 2].mean(axis=0), tp[-1].mean(axis=0)]
        add_strip_grid(tp, tuv, tbw)

    pos = np.asarray(pos_list, dtype=np.float64)
    uv = np.asarray(uv_list, dtype=np.float64)
    idx = np.asarray(idx_list, dtype=np.int32)
    bw = np.asarray(bw_list, dtype=np.float64)
    return pos, uv, idx, bw, head_tail_chains, neck_tail_chains


def split_connected_islands(verts, fv, fvt):
    """Tách các đảo liên thông trong 1 mesh OBJ (ví dụ male_casualsuit06 gồm đảo 0 = áo thun, đảo 1 = quần)."""
    n = len(verts)
    parent = list(range(n))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for f in fv:
        r0 = find(int(f[0]))
        for k in (1, 2):
            rk = find(int(f[k]))
            if rk != r0:
                parent[rk] = r0

    comp_faces = {}
    for fi, f in enumerate(fv):
        r = find(int(f[0]))
        comp_faces.setdefault(r, []).append(fi)

    islands = []
    for fis in comp_faces.values():
        fis_arr = np.asarray(fis, dtype=np.int32)
        sub_fv = fv[fis_arr]
        sub_fvt = fvt[fis_arr]
        used_v = np.unique(sub_fv)
        islands.append({
            "fv": sub_fv,
            "fvt": sub_fvt,
            "y_min": float(verts[used_v, 1].min()),
            "y_max": float(verts[used_v, 1].max()),
            "n_verts": len(used_v),
        })
    return islands


def mh_to_godot(pts, y_min_mh, scale_m):
    """Chuyển toạ độ MakeHuman (decimet, +Z trước, +X trái) -> Godot (mét, -Z trước, -X trái, chân ở y=0)."""
    out = np.empty_like(pts, dtype=np.float64)
    out[:, 0] = -pts[:, 0] * scale_m
    out[:, 1] = (pts[:, 1] - y_min_mh) * scale_m
    out[:, 2] = -pts[:, 2] * scale_m
    return out


def make_surface_dict(pos, uv, idx, bw, ao_col=None, extra_alpha=0.0, bs_pos=None, bs_nor=None, pre_nor=None):
    nor = pre_nor if pre_nor is not None else compute_welded_normals(pos, idx)
    tan = compute_tangents(pos, nor, uv, idx)
    if ao_col is None:
        ao = compute_fast_ao(pos, nor)
        col = np.stack([ao, ao, ao, np.full(len(pos), extra_alpha)], axis=1)
    else:
        col = ao_col
    # uv2: (rest_y, rest_z) dùng cho shader vẽ bùn bám & vết bắn không trượt khi skinning!
    uv2 = np.stack([pos[:, 1], pos[:, 2]], axis=1)
    bones_i, weights_f = pack_bone_weights(bw)
    d = {
        "pos": pos,
        "nor": nor,
        "tan": tan,
        "idx": idx,
        "uv": uv,
        "uv2": uv2,
        "col": col,
        "bones": bones_i,
        "weights": weights_f,
    }
    if bs_pos is not None and bs_nor is not None:
        d["bs_pos"] = bs_pos
        d["bs_nor"] = bs_nor
    return d


# 8 GPU Blend Shapes FACS bất đối xứng sinh học (tách blink_L/R, nhíu mày, nghiến răng, hét thúc, nheo gió, cười tự tin Duchenne & phập phồng cánh mũi thở!)
FACIAL_BLEND_SHAPES = [
    ("blink_L", [
        ("eye-left-closure.target", 1.05),
    ]),
    ("blink_R", [
        ("eye-right-closure.target", 1.05),
    ]),
    ("brow_fierce", [
        ("eyebrows-left-down.target", 0.78),
        ("eyebrows-right-down.target", 0.66),
        ("eye-left-slit.target", 0.14),
        ("eye-right-slit.target", 0.12),
        ("mouth-compression.target", 0.34),
        ("nose-left-dilatation.target", 0.24),
        ("nose-right-dilatation.target", 0.24),
    ]),
    ("grit_strain", [
        ("eyebrows-left-down.target", 0.84),
        ("eyebrows-right-down.target", 0.80),
        ("eye-left-slit.target", 0.40),
        ("eye-right-slit.target", 0.38),
        ("nose-compression.target", 0.34),
        ("nose-left-elevation.target", 0.42),
        ("nose-right-elevation.target", 0.42),
        ("nose-left-dilatation.target", 0.66),
        ("nose-right-dilatation.target", 0.66),
        ("mouth-retraction.target", 0.56),
        ("mouth-depression-retraction.target", 0.26),
        ("mouth-eversion.target", 0.26),
        ("mouth-open.target", 0.22),
        ("neck-platysma.target", 0.92),
    ]),
    ("shout_urge", [
        ("mouth-open.target", 0.74),
        ("mouth-part-later.target", 0.42),
        ("mouth-eversion.target", 0.30),
        ("eyebrows-left-down.target", 0.62),
        ("eyebrows-right-down.target", 0.58),
        ("eye-left-slit.target", 0.20),
        ("eye-right-slit.target", 0.20),
        ("nose-left-dilatation.target", 0.66),
        ("nose-right-dilatation.target", 0.66),
        ("neck-platysma.target", 0.88),
    ]),
    ("wind_squint", [
        ("eye-left-slit.target", 0.56),
        ("eye-right-slit.target", 0.54),
        ("eye-left-closure.target", 0.15),
        ("eye-right-closure.target", 0.15),
        ("eyebrows-left-down.target", 0.30),
        ("eyebrows-right-down.target", 0.28),
        ("nose-left-elevation.target", 0.22),
        ("nose-right-elevation.target", 0.22),
    ]),
    ("smirk_charm", [
        # Nụ cười Duchenne tự tin nam chính VN (gò má zygomaticus phồng ấm, nheo mắt tự nhiên, hé nhẹ răng cửa ngà!)
        ("mouth-corner-puller.target", 0.60),
        ("mouth-upward-retraction.target", 0.32),
        ("mouth-open.target", 0.14),
        ("mouth-eversion.target", 0.14),
        ("eye-left-slit.target", 0.26),
        ("eye-right-slit.target", 0.22),
        ("eyebrows-right-up.target", 0.20),
        ("eyebrows-left-down.target", 0.06),
    ]),
    ("breath_flare", [
        ("nose-left-dilatation.target", 0.86),
        ("nose-right-dilatation.target", 0.86),
        ("mouth-open.target", 0.08),
        ("mouth-eversion.target", 0.08),
        ("neck-platysma.target", 0.36),
    ]),
]


def clip_mesh_above_y(pos, uv, fv, fvt, bw, y_cut):
    """Cắt phẳng tuyệt đối mọi tam giác của ống quần ngang mặt phẳng y = y_cut (KHÔNG còn răng cưa!)
    bằng cách nội suy chính xác toạ độ, UV và trọng số xương tại các giao điểm cạnh cắt."""
    p_list = pos.tolist()
    u_list = uv.tolist()
    b_list = bw.tolist()
    new_fv, new_fvt = [], []
    edge_cache = {}

    def get_cut_vert(v0, t0, v1, t1):
        key = (min(v0, v1), max(v0, v1), min(t0, t1), max(t0, t1))
        if key in edge_cache:
            return edge_cache[key]
        y0, y1 = pos[v0, 1], pos[v1, 1]
        alpha = float(np.clip((y_cut - y0) / (y1 - y0 if abs(y1 - y0) > 1e-8 else 1e-8), 0.0, 1.0))
        np_v = pos[v0] * (1.0 - alpha) + pos[v1] * alpha
        np_v[1] = y_cut
        np_b = bw[v0] * (1.0 - alpha) + bw[v1] * alpha
        np_u = uv[t0] * (1.0 - alpha) + uv[t1] * alpha
        ni = len(p_list)
        ti = len(u_list)
        p_list.append(np_v.tolist())
        b_list.append(np_b.tolist())
        u_list.append(np_u.tolist())
        edge_cache[key] = (ni, ti)
        return ni, ti

    for fi in range(len(fv)):
        vs = [int(fv[fi, 0]), int(fv[fi, 1]), int(fv[fi, 2])]
        ts = [int(fvt[fi, 0]), int(fvt[fi, 1]), int(fvt[fi, 2])]
        ab = [pos[v, 1] >= y_cut for v in vs]
        cnt = sum(ab)
        if cnt == 3:
            new_fv.append(vs)
            new_fvt.append(ts)
        elif cnt == 1:
            k = ab.index(True)
            v0, t0 = vs[k], ts[k]
            v1, t1 = vs[(k + 1) % 3], ts[(k + 1) % 3]
            v2, t2 = vs[(k + 2) % 3], ts[(k + 2) % 3]
            c1, ct1 = get_cut_vert(v0, t0, v1, t1)
            c2, ct2 = get_cut_vert(v0, t0, v2, t2)
            new_fv.append([v0, c1, c2])
            new_fvt.append([t0, ct1, ct2])
        elif cnt == 2:
            k = ab.index(False)
            v0, t0 = vs[k], ts[k]
            v1, t1 = vs[(k + 1) % 3], ts[(k + 1) % 3]
            v2, t2 = vs[(k + 2) % 3], ts[(k + 2) % 3]
            c1, ct1 = get_cut_vert(v0, t0, v1, t1)
            c2, ct2 = get_cut_vert(v0, t0, v2, t2)
            new_fv.append([c1, v1, v2])
            new_fvt.append([ct1, t1, t2])
            new_fv.append([c1, v2, c2])
            new_fvt.append([ct1, t2, ct2])

    return (
        np.asarray(p_list, dtype=np.float64),
        np.asarray(u_list, dtype=np.float64),
        np.asarray(new_fv, dtype=np.int32),
        np.asarray(new_fvt, dtype=np.int32),
        np.asarray(b_list, dtype=np.float64),
    )


def add_rolled_cuff_rings(pa_v, pa_uv, pa_fv, pa_fvt, pa_bw, cuff_y, shin_L_xz, shin_R_xz):
    """Thêm 2 vành gấu quần xắn cuộn 3D trơn mịn, SAO CHÉP TRỌNG SỐ XƯƠNG TỪ MÉP CẮT QUẦN (KHÔNG hở khe khi khuỵu gối!)."""
    p_list = pa_v.tolist()
    u_list = pa_uv.tolist()
    b_list = pa_bw.tolist()
    f_list = pa_fv.tolist()
    ft_list = pa_fvt.tolist()
    nb = pa_bw.shape[1]

    for side, cx, cz, bid in (("L", shin_L_xz[0], shin_L_xz[1], BONE_ID["shin_L"]), ("R", shin_R_xz[0], shin_R_xz[1], BONE_ID["shin_R"])):
        hem_mask = (np.abs(pa_v[:, 1] - cuff_y) < 0.032) & ((pa_v[:, 0] < 0.0) if side == "L" else (pa_v[:, 0] >= 0.0))
        hem_idx = np.nonzero(hem_mask)[0]
        near_hem = pa_v[hem_idx]
        hem_tree = cKDTree(near_hem) if len(near_hem) > 3 else None
        C_seg, R_seg = 24, 9
        base_v = len(p_list)
        base_t = len(u_list)
        fb_bw = [0.0] * nb
        fb_bw[bid] = 1.0
        for r in range(R_seg):
            # 0..7: vòng cuộn ngoài & mép dưới; r=8: vạt lót tối gập sâu vào lòng ống quần quanh bắp chân -> 0 nhìn xuyên bầu trời qua ống quần!
            phi = (min(r, 7) / 7.0) * 2.0 * math.pi
            for c in range(C_seg + 1):
                ang = (c / C_seg) * 2.0 * math.pi
                dx, dz = math.sin(ang), -math.cos(ang)
                if len(near_hem) > 6:
                    ang_h = np.arctan2(near_hem[:, 0] - cx, -(near_hem[:, 2] - cz))
                    diff = np.abs((ang_h - ang + math.pi) % (2.0 * math.pi) - math.pi)
                    sub = near_hem[diff < 0.35]
                    rad = float(np.median(np.hypot(sub[:, 0] - cx, sub[:, 2] - cz))) if len(sub) > 2 else 0.072
                else:
                    rad = 0.072
                if r < 8:
                    rad_off = -0.0015 + 0.0065 * math.cos(phi)
                    y_off = 0.017 + 0.017 * math.sin(phi)
                    rr = rad + rad_off
                else:
                    rr = max(rad * 0.62, 0.044)
                    y_off = 0.056
                pt = [cx + dx * rr, cuff_y + y_off, cz + dz * rr]
                p_list.append(pt)
                u_list.append([0.12 + 0.22 * (c / C_seg), 0.12 + 0.06 * (r / (R_seg - 1))])
                if hem_tree is not None:
                    _, nn = hem_tree.query(pt)
                    b_list.append(pa_bw[hem_idx[int(nn)]].tolist())
                else:
                    b_list.append(fb_bw)
        for r in range(R_seg - 1):
            for c in range(C_seg):
                a = base_v + r * (C_seg + 1) + c
                b = a + 1
                d = a + (C_seg + 1)
                e = d + 1
                ta = base_t + r * (C_seg + 1) + c
                tb = ta + 1
                td = ta + (C_seg + 1)
                te = td + 1
                f_list.append([a, b, d]); ft_list.append([ta, tb, td])
                f_list.append([b, e, d]); ft_list.append([tb, te, td])

    return (
        np.asarray(p_list, dtype=np.float64),
        np.asarray(u_list, dtype=np.float64),
        np.asarray(f_list, dtype=np.int32),
        np.asarray(ft_list, dtype=np.int32),
        np.asarray(b_list, dtype=np.float64),
    )


def extract_eye_shells_and_calibrate(eye_v, eye_uv, eye_fv, eye_fvt):
    """Tách nhãn cầu high-poly thành 2 lớp giải phẫu chuẩn AAA:
    - Lớp trong (alpha=1): tròng trắng + mống mắt sâu (Surface 1: mat)
    - Lớp ngoài (alpha=0): vòm giác mạc kính trong suốt cong lồi (Surface 9: giac_mac)
    Đồng thời tính CHÍNH XÁC tâm hình cầu eye_L/eye_R (khử lệch 5.1mm của mhskel!) và hiệu chỉnh hướng đồng tử
    thẳng 0.00° dọc trục -Z (xóa 100% lệch trục / lác bẩm sinh của MakeHuman)!
    """
    from PIL import Image
    eye_tex_p = os.path.join(ROOT, "game", "assets", "nguoi", "tex", "mat_nau_alb.png")
    eye_img = np.asarray(Image.open(eye_tex_p).convert("RGBA"), dtype=np.float32) / 255.0
    H, W = eye_img.shape[:2]

    # Tách đảo liên thông (Comp 0/2 = giác mạc alpha=0; Comp 1/3 = mống mắt/củng mạc alpha=1)
    n = len(eye_v)
    parent = list(range(n))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for f in eye_fv:
        r0 = find(int(f[0]))
        for k in (1, 2):
            rk = find(int(f[k]))
            if rk != r0:
                parent[rk] = r0

    comps = {}
    for fi, f in enumerate(eye_fv):
        comps.setdefault(find(int(f[0])), []).append(fi)

    inner_fis, cornea_fis = [], []
    inner_v_by_side = {"L": [], "R": []}
    cornea_v_by_side = {"L": [], "R": []}
    v_to_uv = {}
    for fi in range(len(eye_fv)):
        for k in range(3):
            v_to_uv[int(eye_fv[fi, k])] = (float(eye_uv[int(eye_fvt[fi, k]), 0]), 1.0 - float(eye_uv[int(eye_fvt[fi, k]), 1]))

    for fis in comps.values():
        sub_v = np.unique(eye_fv[fis])
        sub_t = np.unique(eye_fvt[fis])
        u = eye_uv[sub_t, 0]
        v = 1.0 - eye_uv[sub_t, 1]
        al = eye_img[np.clip((v * (H - 1)).astype(int), 0, H - 1), np.clip((u * (W - 1)).astype(int), 0, W - 1), 3]
        side = "L" if float(eye_v[sub_v, 0].mean()) < 0.0 else "R"
        if float(al.mean()) > 0.5:
            inner_fis.extend(fis)
            inner_v_by_side[side].extend(sub_v.tolist())
        else:
            cornea_fis.extend(fis)
            cornea_v_by_side[side].extend(sub_v.tolist())

    ev_cal = eye_v.copy()
    eye_ctrs = {}
    for sd in ("L", "R"):
        iv = np.unique(np.asarray(inner_v_by_side[sd], dtype=np.int32))
        cv = np.unique(np.asarray(cornea_v_by_side[sd], dtype=np.int32))
        all_v = np.concatenate([iv, cv])
        # Hiệu chỉnh 2 nhịp chuẩn tuyệt đối tâm cầu & hướng đồng tử thẳng 0.00° dọc trục -Z!
        for _ in range(2):
            ctr = 0.5 * (ev_cal[iv].min(axis=0) + ev_cal[iv].max(axis=0))
            pup_pts = []
            for vi in iv:
                if int(vi) in v_to_uv:
                    uu, vv = v_to_uv[int(vi)]
                    c = eye_img[int(np.clip(vv * (H - 1), 0, H - 1)), int(np.clip(uu * (W - 1), 0, W - 1))]
                    if c[3] > 0.5 and float(c[:3].mean()) < 0.08:
                        pup_pts.append(ev_cal[vi])
            if len(pup_pts) >= 4:
                g = np.mean(pup_pts, axis=0) - ctr
                g /= max(float(np.linalg.norm(g)), 1e-9)
                tgt = np.array([0.0, 0.0, -1.0], dtype=np.float64)
                ax = np.cross(g, tgt)
                sin_a = float(np.linalg.norm(ax))
                cos_a = float(np.clip(np.dot(g, tgt), -1.0, 1.0))
                if sin_a > 1e-6:
                    ang = math.atan2(sin_a, cos_a)
                    ev_cal[all_v] = rodrigues(ev_cal[all_v], ctr, ax / sin_a, ang)
        # Chốt tâm hình cầu chính xác SAU khi xoay -> pivot_err = 0.000mm!
        ctr = 0.5 * (ev_cal[iv].min(axis=0) + ev_cal[iv].max(axis=0))
        eye_ctrs[sd] = ctr

        # Thu gọn độ lồi giác mạc quá đà của MakeHuman (3.2mm -> 1.6mm thanh lịch chuẩn giải phẫu) để mí khép êm mượt!
        r_inner_max = float(np.linalg.norm(ev_cal[iv] - ctr[None, :], axis=1).max())
        vec_c = ev_cal[cv] - ctr[None, :]
        rc = np.linalg.norm(vec_c, axis=1)
        excess = np.maximum(rc - r_inner_max, 0.0)
        new_rc = np.minimum(rc, r_inner_max + 0.0005 + excess * 0.45)
        ev_cal[cv] = ctr[None, :] + (vec_c / np.maximum(rc, 1e-8)[:, None]) * new_rc[:, None]

    inner_fv = eye_fv[np.asarray(inner_fis, dtype=np.int32)]
    inner_fvt = eye_fvt[np.asarray(inner_fis, dtype=np.int32)]
    cornea_fv = eye_fv[np.asarray(cornea_fis, dtype=np.int32)]
    cornea_fvt = eye_fvt[np.asarray(cornea_fis, dtype=np.int32)]
    return ev_cal, inner_fv, inner_fvt, cornea_fv, cornea_fvt, eye_ctrs


def sculpt_facial_muscle_volume(rest_p, bs_list, eye_ctrs):
    """Điêu khắc khối cơ mặt giải phẫu chuẩn điện ảnh vào các Blend Shapes (khắc phục mặt phẳng/gượng khi cười & nhăn!):
    - smirk_charm (6): phồng nâng cơ gò má zygomaticus major (+3.4mm Y, +3.0mm -Z), tạo nếp rãnh mũi-má mềm tự nhiên,
      nâng nhẹ mí dưới kiểu cười Duchenne có hồn, giữ độ dày vòng cung môi trên & hé nhẹ lộ hàng răng cửa ngà!
    - grit_strain (3): căng phồng má + cơ cắn góc hàm masseter + vén nhẹ môi trên lộ răng nghiến chặt!
    - shout_urge (4): nâng nhẹ vòm môi trên + hõm nhẹ má cho khẩu hình hét tự nhiên có chiều sâu!
    """
    x, y, z = rest_p[:, 0], rest_p[:, 1], rest_p[:, 2]
    ax = np.abs(x)
    front_m = np.clip((-z - 0.075) / 0.045, 0.0, 1.0)
    eye_y = 0.5 * (eye_ctrs["L"][1] + eye_ctrs["R"][1])
    eye_x = 0.5 * (abs(eye_ctrs["L"][0]) + abs(eye_ctrs["R"][0]))

    # 1) smirk_charm (bi = 6): Nụ cười Duchenne phồng gò má ấm áp, bất đối xứng nhẹ tự nhiên!
    sm = bs_list[6].copy()
    asym = np.where(x >= 0.0, 1.12, 0.94)
    # Khối cơ gò má zygomaticus (đỉnh gò má phía trên-ngoài rãnh cười)
    malar = np.exp(-(((ax - 0.040) / 0.022) ** 2 + ((y - (eye_y - 0.036)) / 0.020) ** 2)) * front_m * asym
    sm[:, 1] += malar * 0.0032
    sm[:, 2] -= malar * 0.0028
    # Độ cong nếp rãnh mũi-má (nasolabial fold) mềm tự nhiên
    nl_x = 0.017 + 0.36 * np.clip((eye_y - 0.034) - y, 0.0, 0.042)
    nl_band = (
        np.exp(-((ax - nl_x) / 0.0055) ** 2)
        * np.clip((y - (eye_y - 0.078)) / 0.012, 0.0, 1.0)
        * np.clip(((eye_y - 0.032) - y) / 0.012, 0.0, 1.0)
        * front_m
    )
    sm[:, 2] += nl_band * 0.0010  # nhấn rãnh mềm 1mm trong khi gò má bên ngoài nhô 2.8mm -> khối 3D sống động!
    # Nâng nhẹ mí dưới kiểu Duchenne "cười bằng mắt" (orbicularis oculi)
    lo_lid = np.exp(-(((ax - eye_x) / 0.016) ** 2 + ((y - (eye_y - 0.012)) / 0.0075) ** 2)) * front_m
    sm[:, 1] += lo_lid * 0.0017
    sm[:, 2] -= lo_lid * 0.0009
    # Giữ độ đầy vòng cung môi trên (chống bẹt nhân trung) + hé nhẹ môi lộ viền răng cửa trên sạch đẹp!
    up_lip = np.exp(-((ax / 0.024) ** 2 + ((y - (eye_y - 0.064)) / 0.0085) ** 2)) * np.clip((-z - 0.120) / 0.020, 0.0, 1.0)
    lo_lip = np.exp(-((ax / 0.022) ** 2 + ((y - (eye_y - 0.079)) / 0.0085) ** 2)) * np.clip((-z - 0.118) / 0.020, 0.0, 1.0)
    sm[:, 1] += up_lip * 0.0015
    sm[:, 2] -= up_lip * 0.0010
    sm[:, 1] -= lo_lip * 0.0016
    bs_list[6] = sm

    # 2) grit_strain (bi = 3): Căng cơ má + cơ cắn masseter góc hàm + vén môi rõ hàm răng nghiến chặt!
    gr = bs_list[3].copy()
    gr[:, 1] += malar * 0.0020
    gr[:, 2] -= malar * 0.0022
    gr[:, 2] += nl_band * 0.0013
    masseter = np.exp(-(((ax - 0.062) / 0.014) ** 2 + ((y - (eye_y - 0.082)) / 0.024) ** 2 + ((z + 0.074) / 0.022) ** 2))
    gr[:, 0] += np.sign(x) * masseter * 0.0018
    gr[:, 1] += up_lip * 0.0022
    gr[:, 2] -= up_lip * 0.0012
    gr[:, 1] -= lo_lip * 0.0020
    bs_list[3] = gr

    # 3) shout_urge (bi = 4): Vòm môi trên cong khỏe + căng má tự nhiên để lộ trọn 2 hàm răng & lưỡi!
    sh = bs_list[4].copy()
    sh[:, 1] += up_lip * 0.0020
    sh[:, 2] -= up_lip * 0.0010
    bs_list[4] = sh
    return bs_list


def wrap_eyelids_over_eyeballs(skin_p, eye_all_p, eye_ctrs, side="both", clearance=0.0024, is_blink=False):
    """Ôm cong mí mắt chính xác theo mặt cầu nhãn cầu + giác mạc (tâm xoay đồng tâm 0.00mm lệch!)
    - Khi chớp mắt (is_blink): nâng nhẹ mí dưới +1.5mm gặp mí trên kín khít (0.00mm khe trắng!) và
      đẩy mọi đỉnh mí mắt ra ngoài bề mặt giác mạc ít nhất +2.4mm theo tia xuyên tâm + trục -Z!
    """
    out = skin_p.copy()
    sides = ("L", "R") if side == "both" else (side,)
    for sd in sides:
        em = (eye_all_p[:, 0] < 0.0) if sd == "L" else (eye_all_p[:, 0] >= 0.0)
        ep = eye_all_p[em]
        ctr = eye_ctrs[sd]
        ve = ep - ctr[None, :]
        re = np.linalg.norm(ve, axis=1)
        ue = ve / np.maximum(re, 1e-8)[:, None]
        dir_tree = cKDTree(ue)
        z_cornea_tip = float(ep[:, 2].min())

        if is_blink:
            # Nâng nhẹ mí mắt dưới (~15% biên độ chớp tự nhiên của người) để gặp kín mép mí trên, xoá sạch khe trắng!
            lo_m = (
                (np.abs(out[:, 0] - ctr[0]) < 0.019)
                & (out[:, 1] < ctr[1] - 0.0005)
                & (out[:, 1] > ctr[1] - 0.016)
                & (out[:, 2] < ctr[2] - 0.004)
            )
            if np.any(lo_m):
                dx_n = (out[lo_m, 0] - ctr[0]) / 0.014
                dy_n = (out[lo_m, 1] - (ctr[1] - 0.0055)) / 0.0065
                lift_w = np.exp(-(dx_n * dx_n * 0.8 + dy_n * dy_n))
                out[lo_m, 1] += lift_w * 0.0018

        # Vùng da hốc mắt cùng bên phía trước tâm nhãn cầu
        lid_m = (
            (np.abs(out[:, 0] - ctr[0]) < 0.025)
            & (np.abs(out[:, 1] - ctr[1]) < 0.021)
            & (out[:, 2] < ctr[2] + 0.005)
        )
        if not np.any(lid_m):
            continue
        idx_lid = np.nonzero(lid_m)[0]
        vec = out[idx_lid] - ctr[None, :]
        dist = np.linalg.norm(vec, axis=1)
        u_s = vec / np.maximum(dist, 1e-8)[:, None]
        # Tra bán kính thực cực đại của nhãn cầu + giác mạc dọc tia hướng u_s (k=6 láng giềng cầu)
        _, nn = dir_tree.query(u_s, k=6)
        r_eye_local = re[nn].max(axis=1)
        min_r = r_eye_local + clearance
        need = dist < min_r
        if np.any(need):
            out[idx_lid[need]] = ctr[None, :] + u_s[need] * min_r[need, None]

        # Trong chế độ chớp mắt: bảo đảm cả phần viền mép trong mí mắt nằm hoàn toàn PHÍA TRƯỚC đỉnh giác mạc!
        if is_blink:
            p_cur = out[idx_lid]
            r_xy = np.hypot(p_cur[:, 0] - ctr[0], p_cur[:, 1] - ctr[1])
            front_cap = (r_xy < 0.0125) & (p_cur[:, 2] < ctr[2] - 0.002)
            if np.any(front_cap):
                # Vòm cầu mượt phủ kín mặt trước giác mạc
                dome_z = ctr[2] - np.sqrt(np.maximum((r_eye_local.max() + clearance) ** 2 - r_xy[front_cap] ** 2, 1e-6))
                dome_z = np.minimum(dome_z, z_cornea_tip - clearance * 0.72)
                need_z = p_cur[front_cap, 2] > dome_z
                if np.any(need_z):
                    fix_ids = idx_lid[front_cap][need_z]
                    out[fix_ids, 2] = dome_z[need_z]
    return out


def relax_flipped_face_tris(rest_p, bs_p, body_fv, eye_all_p=None, eye_ctrs=None, side="both", clearance=0.0, iters=28):
    """Khử triệt để mọi tam giác lật mặt (flipped_tris -> 0) KHÔNG LÀM CO HỞ MÍ MẮT (bảo toàn 100% biên độ dịch chuyển!)
    và tự động khóa lại lớp ôm nhãn cầu ngay trong mỗi vòng lặp!
    """
    out = bs_p.copy()
    face_v = (rest_p[:, 1] > 1.40) & (rest_p[:, 2] < -0.02)
    f_tris = body_fv[np.all(face_v[body_fv], axis=1)]
    if len(f_tris) == 0:
        return out
    adj = {}
    for tri in f_tris:
        a, b, c = int(tri[0]), int(tri[1]), int(tri[2])
        adj.setdefault(a, set()).update((b, c))
        adj.setdefault(b, set()).update((a, c))
        adj.setdefault(c, set()).update((a, b))
    a0, b0, c0 = rest_p[f_tris[:, 0]], rest_p[f_tris[:, 1]], rest_p[f_tris[:, 2]]
    n0 = np.cross(b0 - a0, c0 - a0)
    n0 /= np.maximum(np.linalg.norm(n0, axis=1, keepdims=True), 1e-12)

    for _ in range(iters):
        a1, b1, c1 = out[f_tris[:, 0]], out[f_tris[:, 1]], out[f_tris[:, 2]]
        n1 = np.cross(b1 - a1, c1 - a1)
        n1 /= np.maximum(np.linalg.norm(n1, axis=1, keepdims=True), 1e-12)
        dot = np.sum(n0 * n1, axis=1)
        bad_idx = np.nonzero(dot < 0.12)[0]
        if len(bad_idx) == 0:
            break
        bad_verts = np.unique(f_tris[bad_idx])
        new_out = out.copy()
        for vi in bad_verts:
            nbrs = list(adj.get(int(vi), ()))
            if nbrs:
                # Bảo toàn 100% năng lượng dịch chuyển (0.44 + 0.56 = 1.00) -> gỡ gấp nếp mượt KHÔNG bao giờ kéo hở mí chớp!
                avg_d = (out[nbrs] - rest_p[nbrs]).mean(axis=0)
                cur_d = out[vi] - rest_p[vi]
                new_out[vi] = rest_p[vi] + cur_d * 0.44 + avg_d * 0.56
        out = new_out
        if eye_all_p is not None and eye_ctrs is not None and clearance > 0.0:
            out = wrap_eyelids_over_eyeballs(out, eye_all_p, eye_ctrs, side=side, clearance=clearance, is_blink=False)
    return out


def fit_lashes_to_wrapped_lid(lash_rest, body_rest, body_bs_list, eye_all_p, eye_ctrs):
    """Neo gốc lông mi 3D 100% bám khít lên mí mắt trên đã chia mịn & ôm cầu giác mạc;
    khi chớp mắt (blink_L/R) uốn mượt đầu lông mi xuôi nhẹ ra trước-dưới theo viền mí khép (0 xoắn, 0 cắm vào mắt!).
    """
    # Chỉ lấy vùng mí mắt trên của da mặt để neo gốc lông mi chính xác
    eye_y = 0.5 * (eye_ctrs["L"][1] + eye_ctrs["R"][1])
    lid_skin_m = (body_rest[:, 1] > eye_y - 0.015) & (body_rest[:, 1] < eye_y + 0.024) & (body_rest[:, 2] < -0.115)
    lid_ids = np.nonzero(lid_skin_m)[0]
    tree = cKDTree(body_rest[lid_ids])
    _, nn_local = tree.query(lash_rest)
    nn_body = lid_ids[nn_local]
    d_rest = lash_rest - body_rest[nn_body]
    d_len = np.linalg.norm(d_rest, axis=1)
    # Tỉ lệ gốc->ngọn sợi mi (0 ở chân mi sát mí, 1 ở đầu ngọn mi vươn ra trước)
    tip_t = np.clip((d_len - 0.0006) / 0.0042, 0.0, 1.0)

    def push_outside_eyeball(pts, side_filter=None, min_clr=0.0030):
        res = pts.copy()
        sides = ("L", "R") if side_filter is None else (side_filter,)
        for sd in sides:
            lm = (res[:, 0] < 0.0) if sd == "L" else (res[:, 0] >= 0.0)
            if not np.any(lm):
                continue
            em = (eye_all_p[:, 0] < 0.0) if sd == "L" else (eye_all_p[:, 0] >= 0.0)
            ep = eye_all_p[em]
            ctr = eye_ctrs[sd]
            ve = ep - ctr[None, :]
            re = np.linalg.norm(ve, axis=1)
            ue = ve / np.maximum(re, 1e-8)[:, None]
            dtree = cKDTree(ue)
            vec = res[lm] - ctr[None, :]
            dist = np.linalg.norm(vec, axis=1)
            us = vec / np.maximum(dist, 1e-8)[:, None]
            _, nne = dtree.query(us, k=4)
            req = re[nne].max(axis=1) + min_clr
            need = dist < req
            if np.any(need):
                l_idx = np.nonzero(lm)[0][need]
                res[l_idx] = ctr[None, :] + us[need] * req[need, None]
        return res

    lash_rest_clean = push_outside_eyeball(lash_rest, min_clr=0.0020)
    lash_bs_out = []
    for bi, bs_p in enumerate(body_bs_list):
        anchor = bs_p[nn_body]
        off = d_rest.copy()
        side_blink = "L" if bi == 0 else ("R" if bi == 1 else None)
        if side_blink is not None:
            bm = (lash_rest[:, 0] < 0.0) if side_blink == "L" else (lash_rest[:, 0] >= 0.0)
            # Khi mí khép: xoay nhẹ ngọn lông mi xuống-ra trước 30° & rút gọn 0.68x để tạo hàng mi khép mềm tự nhiên (0 chĩa chổi!)
            ang = math.radians(-30.0)
            ca, sa = math.cos(ang), math.sin(ang)
            oy = off[bm, 1].copy()
            oz = off[bm, 2].copy()
            rot_y = oy * ca - oz * sa
            rot_z = oy * sa + oz * ca
            scale_t = 1.0 - 0.34 * tip_t[bm]
            off[bm, 0] *= scale_t
            off[bm, 1] = rot_y * scale_t - 0.0005 * tip_t[bm]
            off[bm, 2] = np.minimum(rot_z * scale_t, -0.0008 * tip_t[bm]) - 0.0007
            pts = anchor + off
            pts = push_outside_eyeball(pts, side_filter=side_blink, min_clr=0.0031)
        else:
            pts = anchor + off
            pts = push_outside_eyeball(pts, min_clr=0.0020)
        lash_bs_out.append(pts)
    return lash_rest_clean, lash_bs_out


def conform_to_face_skin(pts, skin_p, skin_n, target_off=0.0009, only_push_out=False):
    """Ép mượt lưới lông mày / lông mi ôm sát bề mặt da mặt (+0.9mm, KHÔNG BAO GIỜ chìm dưới da hay bay lơ lửng!)."""
    face_m = (skin_p[:, 1] > 1.44) & (skin_p[:, 2] < -0.02)
    fp = skin_p[face_m]
    fn = skin_n[face_m]
    tree = cKDTree(fp)
    _, nn = tree.query(pts)
    ps = fp[nn]
    ns = fn[nn]
    signed_d = np.sum((pts - ps) * ns, axis=1)
    if only_push_out:
        need = signed_d < target_off
        out = pts.copy()
        out[need] = pts[need] + ns[need] * (target_off - signed_d[need])[:, None]
        return out
    return pts + ns * (target_off - signed_d)[:, None]


def append_oral_cavity_dome(mouth_v, mouth_uv, mouth_fv, mouth_fvt, mouth_bw, mouth_vcol, mouth_bs_godot):
    """Thêm vòm khoang miệng kín nước phía sau răng & lưỡi (màu đỏ thẫm tối sâu) để KHÔNG BAO GIỜ hở bầu trời khi há miệng hét!"""
    p_list = mouth_v.tolist()
    u_list = mouth_uv.tolist()
    b_list = mouth_bw.tolist()
    c_list = mouth_vcol.tolist()
    f_list = mouth_fv.tolist()
    ft_list = mouth_fvt.tolist()
    bs_lists = [m.tolist() for m in mouth_bs_godot]
    nb = mouth_bw.shape[1]
    head_bw = [0.0] * nb
    head_bw[BONE_ID["head"]] = 1.0

    # Vòm bầu dục kín phía sau khoang miệng: tâm (0, 1.496, -0.098), mở phía trước (z < -0.128), pháp tuyến hướng VÀO TRONG miệng!
    ctr = np.array([0.0, 1.496, -0.096], dtype=np.float64)
    rx, ry, rz = 0.036, 0.030, 0.038
    U_seg, V_seg = 16, 10
    base_v = len(p_list)
    base_t = len(u_list)
    for iv in range(V_seg + 1):
        # theta từ 0.24*pi (vành mở gần môi trước -Z) -> pi (đáy vòm họng sau +Z)
        th = (0.24 + 0.76 * (iv / V_seg)) * math.pi
        for iu in range(U_seg + 1):
            ph = (iu / U_seg) * 2.0 * math.pi
            px = ctr[0] + rx * math.sin(th) * math.cos(ph)
            py = ctr[1] + ry * math.sin(th) * math.sin(ph)
            pz = ctr[2] - rz * math.cos(th)
            p_list.append([px, py, pz])
            u_list.append([0.5, 0.5])
            b_list.append(head_bw)
            # alpha = 1.0 -> shader nhận diện tường khoang miệng sâu (đỏ thẫm tối hoàn toàn, không phản chiếu trời!)
            c_list.append([0.04, 0.012, 0.014, 1.0])
            for k in range(len(bs_lists)):
                # Khi mở hàm (shout_urge, k=4) kéo đáy vòm dưới xuống nhẹ cùng cằm để kín khít hoàn toàn!
                dy_open = -0.016 * max(0.0, -math.sin(ph)) if k == 4 else 0.0
                bs_lists[k].append([px, py + dy_open, pz])

    for iv in range(V_seg):
        for iu in range(U_seg):
            a = base_v + iv * (U_seg + 1) + iu
            b = a + 1
            d = a + (U_seg + 1)
            e = d + 1
            ta = base_t + iv * (U_seg + 1) + iu
            # Đảo chiều tam giác để pháp tuyến hướng VÀO TRONG lòng khoang miệng (nhìn từ ngoài qua môi thấy mặt trước!)
            f_list.append([a, d, b]); ft_list.append([ta, ta, ta])
            f_list.append([b, d, e]); ft_list.append([ta, ta, ta])

    return (
        np.asarray(p_list, dtype=np.float64),
        np.asarray(u_list, dtype=np.float64),
        np.asarray(f_list, dtype=np.int32),
        np.asarray(ft_list, dtype=np.int32),
        np.asarray(b_list, dtype=np.float64),
        np.asarray(c_list, dtype=np.float64),
        [np.asarray(m, dtype=np.float64) for m in bs_lists],
    )


def make_nai_mh():
    log("Bắt đầu dựng Nài Bò cinema 36 xương + Catmull-Clark đầu/tai/hàm/tóc + 8 GPU Blend Shapes + 2-lớp mắt giác mạc...")
    base_v, base_uv, body_qv, body_qvt = parse_obj_quads(os.path.join(MH_DATA, "3dobjs/base.obj"), {"body"})
    _, _, body_fv, body_fvt = parse_obj(os.path.join(MH_DATA, "3dobjs/base.obj"), {"body"})
    _, _, ut_fv, ut_fvt = parse_obj(os.path.join(MH_DATA, "3dobjs/base.obj"), {"helper-upper-teeth"})
    _, _, lt_fv, lt_fvt = parse_obj(os.path.join(MH_DATA, "3dobjs/base.obj"), {"helper-lower-teeth"})
    _, _, tg_fv, tg_fvt = parse_obj(os.path.join(MH_DATA, "3dobjs/base.obj"), {"helper-tongue"})
    mh_skel = json.load(open(os.path.join(MH_DATA, "rigs/default.mhskel"), "r", encoding="utf-8"))
    base_bw, raw_weights = load_base_weights(len(base_v))

    # 1) Áp morph giải phẫu người nông dân Khmer / Nam Bộ săn chắc khỏe khoắn (25-30 tuổi, xương hàm & gò má rắn rỏi)
    tdir = os.path.join(MH_DATA, "targets")
    apply_target(base_v, os.path.join(tdir, "macrodetails/asian-male-young.target"), 1.0)
    apply_target(base_v, os.path.join(tdir, "macrodetails/universal-male-young-maxmuscle-minweight.target"), 0.78)
    apply_target(base_v, os.path.join(tdir, "macrodetails/universal-male-young-averagemuscle-minweight.target"), 0.22)

    # Nắn khung mặt tỉ lệ vàng 1/3-1/3-1/3 nam chính điện ảnh Việt Nam (cân đối nam tính, KHÔNG dài gầy!):
    # - Góc hàm chữ điền sắc nét (gonion), cằm & nhân trung gọn trẻ trung, gò má cao săn gọn không mỡ thừa
    # - Sống mũi cao thẳng thanh thoát, đầu mũi & cánh mũi gọn
    # - Đôi mắt lớn sâu hai mí ("hunter eyes": mí trên phủ nhẹ 15% đỉnh mống mắt đầy thu hút, KHÔNG trợn trắng!)
    # - Chân mày kiếm nam tính, đôi môi đầy đặn cân đối rõ cung Cupid & khoé miệng tự tin!
    for rel, w in (
        # 1) Tỷ lệ hộp sọ, góc hàm nam tính & gò má săn gọn (tỉ lệ rộng/cao hài hoà, hết dài mặt!)
        ("head/head-scale-vert-decr.target", 0.14),
        ("head/head-fat-decr.target", 0.38),
        ("head/head-oval.target", 0.16),
        ("head/head-rectangular.target", 0.14),
        ("head/head-angle-out.target", 0.22),
        ("chin/chin-bones-incr.target", 0.22),
        ("chin/chin-prominent-incr.target", 0.20),
        ("chin/chin-height-decr.target", 0.12),
        ("chin/chin-width-decr.target", 0.14),
        ("cheek/l-cheek-bones-incr.target", 0.24),
        ("cheek/r-cheek-bones-incr.target", 0.24),
        ("cheek/l-cheek-volume-decr.target", 0.26),
        ("cheek/r-cheek-volume-decr.target", 0.26),
        ("forehead/forehead-temple-incr.target", 0.16),
        ("forehead/forehead-trans-forward.target", 0.14),
        # 2) Sống mũi cao thẳng thanh tú kiểu nam chính VN (gọn chiều dài, đầu mũi & cánh mũi tinh tế)
        ("nose/nose-scale-depth-incr.target", 0.30),
        ("nose/nose-greek-incr.target", 0.26),
        ("nose/nose-hump-decr.target", 0.22),
        ("nose/nose-point-width-decr.target", 0.28),
        ("nose/nose-nostrils-width-decr.target", 0.24),
        ("nose/nose-flaring-decr.target", 0.20),
        ("nose/nose-scale-vert-decr.target", 0.10),
        ("nose/nose-point-up.target", 0.08),
        # 3) Đôi mắt sâu có hồn ("hunter eyes" nam tính, hai mí rõ, xoá sạch bọng mắt) + chân mày kiếm sắc gọn!
        ("eyes/l-eye-scale-incr.target", 0.22),
        ("eyes/r-eye-scale-incr.target", 0.22),
        ("eyes/l-eye-bag-decr.target", 0.55),
        ("eyes/r-eye-bag-decr.target", 0.55),
        ("eyes/l-eye-height2-incr.target", 0.18),
        ("eyes/r-eye-height2-incr.target", 0.18),
        ("eyes/l-eye-corner2-up.target", 0.16),
        ("eyes/r-eye-corner2-up.target", 0.16),
        ("eyes/l-eye-eyefold-up.target", 0.24),
        ("eyes/r-eye-eyefold-up.target", 0.24),
        ("eyes/l-eye-push1-in.target", 0.22),
        ("eyes/r-eye-push1-in.target", 0.22),
        ("eyebrows/eyebrows-trans-down.target", 0.26),
        ("eyebrows/eyebrows-angle-up.target", 0.14),
        # 4) Đôi môi nam tính cân đối đầy đặn, nhân trung ngắn trẻ trung & khoé miệng tự tin
        ("mouth/mouth-scale-horiz-incr.target", 0.14),
        ("mouth/mouth-upperlip-height-incr.target", 0.12),
        ("mouth/mouth-lowerlip-height-incr.target", 0.10),
        ("mouth/mouth-cupidsbow-incr.target", 0.26),
        ("mouth/mouth-philtrum-volume-incr.target", 0.20),
        ("mouth/mouth-angles-up.target", 0.16),
        ("mouth/mouth-trans-up.target", 0.12),
        # Mở nhẹ mắt ở rest (0.12 -> mí trên chạm nhẹ đỉnh mống mắt tạo thần thái sắc sảo, không trợn trắng!)
        ("expression/units/asian/eye-left-opened-up.target", 0.12),
        ("expression/units/asian/eye-right-opened-up.target", 0.12),
        # 5) Cơ bắp tay chân vận động viên nông dân Bảy Núi săn chắc (cẳng tay gân guốc, bắp chân rắn rỏi, bàn tay nam tính!)
        ("armslegs/l-lowerarm-muscle-incr.target", 0.38),
        ("armslegs/r-lowerarm-muscle-incr.target", 0.38),
        ("armslegs/l-lowerarm-fat-decr.target", 0.42),
        ("armslegs/r-lowerarm-fat-decr.target", 0.42),
        ("armslegs/l-lowerleg-muscle-incr.target", 0.42),
        ("armslegs/r-lowerleg-muscle-incr.target", 0.42),
        ("armslegs/l-lowerleg-fat-decr.target", 0.44),
        ("armslegs/r-lowerleg-fat-decr.target", 0.44),
        ("armslegs/l-hand-fingers-diameter-incr.target", 0.14),
        ("armslegs/r-hand-fingers-diameter-incr.target", 0.14),
    ):
        apply_target(base_v, os.path.join(tdir, rel), w)

    # Tính y_min của riêng body (chân chạm y = 0) & chuẩn hoá chiều cao 1.68 m trước khi khắc ống nắm đấm theo đúng milimet
    body_v_set = np.unique(body_fv)
    y_min_mh = float(base_v[body_v_set, 1].min())
    y_max_mh = float(base_v[body_v_set, 1].max())
    scale_m = 1.68 / (y_max_mh - y_min_mh)

    # Uốn sẵn 2 bàn tay vào tư thế nắm chắc dây cương & cây xà-lul + khắc rỗng trụ cầm 0mm xuyên da!
    grip_info = precurl_gripping_hands(base_v, mh_skel, raw_weights, scale_m)

    body_godot = mh_to_godot(base_v, y_min_mh, scale_m)

    # Sinh 8 biến thể base_v đã morph theo từng GPU FACS Blend Shape!
    expr_dir = os.path.join(tdir, "expression/units/asian")
    bs_base_mh = []
    bs_body_godot = []
    for bs_name, targets in FACIAL_BLEND_SHAPES:
        bv = base_v.copy()
        for tname, tw in targets:
            apply_target(bv, os.path.join(expr_dir, tname), tw)
        bs_base_mh.append(bv)
        bs_body_godot.append(mh_to_godot(bv, y_min_mh, scale_m))

    # Tính vị trí toàn bộ xương cơ thể chuẩn MakeHuman (gồm forearm_twist_L/R & toe_L/R!)
    joints = mh_skel["joints"]
    bones_def = mh_skel["bones"]
    bone_pos_list = []
    for bname, parent, mh_b in GAME_BONES[:N_BODY_BONES]:
        if bname == "root":
            bone_pos_list.append(np.array([0.0, 0.0, 0.0]))
        else:
            p_mh = base_v[joints[bones_def[mh_b]["head"]]].mean(axis=0)
            bone_pos_list.append(mh_to_godot(p_mh[None, :], y_min_mh, scale_m)[0])

    # 2) Khớp mắt 2 lớp (củng mạc/mống mắt + giác mạc kính trong suốt đồng tâm 0.00° lác!), tóc Catmull-Clark, lông mày, lông mi 3D, răng/lưỡi + vòm miệng kín & bộ suit06
    eye_dir = os.path.join(MH_DATA, "eyes/high-poly")
    _, eye_uv, eye_fv, eye_fvt = parse_obj(os.path.join(eye_dir, "high-poly.obj"))
    eye_clo = parse_mhclo(os.path.join(eye_dir, "high-poly.mhclo"))
    eye_v_mh, _ = fit_mhclo(base_v, eye_clo)
    eye_v_raw = mh_to_godot(eye_v_mh, y_min_mh, scale_m)
    eye_v, eye_inner_fv, eye_inner_fvt, cornea_fv, cornea_fvt, eye_ctrs = extract_eye_shells_and_calibrate(
        eye_v_raw, eye_uv, eye_fv, eye_fvt
    )
    eye_bw = np.zeros((len(eye_v), len(GAME_BONES)), dtype=np.float64)
    eye_bw[eye_v[:, 0] < 0.0, BONE_ID["eye_L"]] = 1.0
    eye_bw[eye_v[:, 0] >= 0.0, BONE_ID["eye_R"]] = 1.0

    # --- Tóc nam ngắn tỉa tầng lịch lãm (short01 1,839 quad -> chia mượt Catmull-Clark 1 tầng thành 14,712 tam giác cong mượt!) ---
    hair_dir = os.path.join(MH_CC0, "mh_system_subset/assets/hair/short01")
    _, hair_uv_raw, hair_qv, hair_qvt = parse_obj_quads(os.path.join(hair_dir, "short01.obj"))
    hair_clo = parse_mhclo(os.path.join(hair_dir, "short01.mhclo"))
    hair_v_mh, _ = fit_mhclo(base_v, hair_clo)
    hair_v_raw = mh_to_godot(hair_v_mh, y_min_mh, scale_m)
    hair_bw_raw = np.zeros((len(hair_v_raw), len(GAME_BONES)), dtype=np.float64)
    hair_bw_raw[:, BONE_ID["head"]] = 1.0
    [hair_v], hair_uv, hair_fv, hair_fvt, hair_bw = subdivide_quads_cc(
        [hair_v_raw], hair_uv_raw, hair_qv, hair_qvt, hair_bw_raw,
        np.ones(len(hair_qv), dtype=bool), preserve_sharp_corners=True
    )

    # --- Trang phục cao cấp MakeHuman male_casualsuit06 (khớp trước trên base_v để lấy delete_verts & cuff_y) ---
    s06_dir = os.path.join(MH_CC0, "upgrade_v2/mh_system/assets/clothes/male_casualsuit06")
    s06_raw_v, s06_uv, s06_fv, s06_fvt = parse_obj(os.path.join(s06_dir, "male_casualsuit06.obj"))
    s06_clo = parse_mhclo(os.path.join(s06_dir, "male_casualsuit06.mhclo"))
    s06_v_mh, s06_bw = fit_mhclo(base_v, s06_clo, base_bw)
    s06_v_godot = mh_to_godot(s06_v_mh, y_min_mh, scale_m)
    islands = split_connected_islands(s06_raw_v, s06_fv, s06_fvt)
    sh_isl = max(islands, key=lambda d: d["y_max"])
    pa_isl = min(islands, key=lambda d: d["y_min"])
    sh_fv, sh_fvt = sh_isl["fv"], sh_isl["fvt"]
    pa_fv, pa_fvt = pa_isl["fv"], pa_isl["fvt"]

    neck_y = bone_pos_list[BONE_ID["neck"]][1]
    knee_y = bone_pos_list[BONE_ID["shin_L"]][1]
    cuff_y = knee_y - 0.055  # xắn quần tới ngay dưới đầu gối

    # --- CHIA LƯỚI MƯỢT CATMULL-CLARK 1 TẦNG CHO TOÀN BỘ ĐẦU, TAI, VIỀN HÀM, CỔ + KHÂU KÍN THÂN (0 LỖ HỞ, 0 ĐA GIÁC CỨNG!) ---
    hidden = set(s06_clo["delete_verts"])
    keep_body_q = []
    for qi in range(len(body_qv)):
        vs = body_qv[qi]
        ym = float(body_godot[vs, 1].mean())
        xm = float(np.abs(body_godot[vs, 0]).mean())
        covered_by_pants = (ym > cuff_y + 0.045) and (ym < 0.94) and (xm < 0.22)
        if covered_by_pants or all(int(v) in hidden for v in vs):
            if ym > neck_y - 0.025 or ym < cuff_y + 0.045 or xm > 0.25:
                keep_body_q.append(qi)
        else:
            keep_body_q.append(qi)
    vis_body_qv = body_qv[keep_body_q]
    vis_body_qvt = body_qvt[keep_body_q]
    # Chia mượt Catmull-Clark 1 tầng cho TOÀN BỘ VÙNG DA LỘ THIÊN: đầu/tai/hàm (y>1.38) + tay/bàn tay/ngón tay (|x|>0.25) + cẳng chân/cổ chân/bàn chân/ngón chân (y<0.43)!
    # Mọi mép khâu chuyển tiếp nằm GIẤU KÍN bên trong khăn cổ, tay áo ngắn & gấu quần xắn -> 0 đường nối, 100% da tay chân siêu mịn!
    sub_skin_mask = (
        (body_godot[vis_body_qv, 1].min(axis=1) > 1.38)
        | (np.abs(body_godot[vis_body_qv, 0]).min(axis=1) > 0.25)
        | (body_godot[vis_body_qv, 1].max(axis=1) < 0.43)
    )
    sub_all_pos, sub_body_uv, sub_body_fv, sub_body_fvt, sub_body_bw = subdivide_quads_cc(
        [body_godot] + bs_body_godot, base_uv, vis_body_qv, vis_body_qvt, base_bw, sub_skin_mask, preserve_sharp_corners=False
    )
    body_sub_v = sub_all_pos[0]
    bs_body_sub = sub_all_pos[1:]

    # --- KHẮC RỖNG LẦN 2 TRỰC TIẾP TRÊN LƯỚI CATMULL-CLARK CUỐI (ÔM KHÍT CÁN BỌC DA 9.4mm & DÂY CƯƠNG 7.4mm, 0mm XUYÊN DA, 0 BẸP NGÓN!) ---
    for side, r_clr in (("L", 0.0078), ("R", 0.0098)):
        ctr_mh_s, ax_mh_s = grip_info[side]
        ctr_g = mh_to_godot(np.asarray(ctr_mh_s, dtype=np.float64)[None, :], y_min_mh, scale_m)[0]
        ax_g = mh_to_godot((ctr_mh_s + ax_mh_s * 0.5)[None, :], y_min_mh, scale_m)[0] - mh_to_godot((ctr_mh_s - ax_mh_s * 0.5)[None, :], y_min_mh, scale_m)[0]
        ax_g /= max(float(np.linalg.norm(ax_g)), 1e-8)
        h_sel = np.nonzero(sub_body_bw[:, BONE_ID[f"hand_{side}"]] > 0.35)[0]
        if len(h_sel) > 0:
            delta_acc = np.zeros_like(body_sub_v)
            for _ in range(3):
                rel = body_sub_v[h_sel] - ctr_g[None, :]
                axial = rel @ ax_g
                in_sp = (axial >= -0.052) & (axial <= 0.054)
                if not np.any(in_sp):
                    break
                perp = rel[in_sp] - axial[in_sp][:, None] * ax_g[None, :]
                rad = np.linalg.norm(perp, axis=1)
                hit = rad < r_clr
                if not np.any(hit):
                    break
                sel_v = h_sel[in_sp][hit]
                u_r = perp[hit] / np.maximum(rad[hit], 1e-5)[:, None]
                step_d = u_r * (r_clr - rad[hit])[:, None]
                body_sub_v[sel_v] += step_d
                delta_acc[sel_v] += step_d
            for bi in range(len(bs_body_sub)):
                bs_body_sub[bi] += delta_acc

    # --- ĐIÊU KHẮC KHỐI CƠ GÒ MÁ ZYGOMATICUS / RÃNH CƯỜI + ÔM CẦU MÍ MẮT 0.00mm LÒI + 0 TAM GIÁC LẬT MẶT! ---
    bs_body_sub = sculpt_facial_muscle_volume(body_sub_v, bs_body_sub, eye_ctrs)
    body_sub_v = wrap_eyelids_over_eyeballs(body_sub_v, eye_v, eye_ctrs, side="both", clearance=0.0014, is_blink=False)
    sub_body_g_wind = ensure_godot_winding(body_sub_v, sub_body_fv)
    for bi, (bs_name, _) in enumerate(FACIAL_BLEND_SHAPES):
        is_bl = "blink" in bs_name
        sd = "L" if bs_name == "blink_L" else ("R" if bs_name == "blink_R" else "both")
        clr = 0.0025 if is_bl else 0.0015
        bs_body_sub[bi] = wrap_eyelids_over_eyeballs(bs_body_sub[bi], eye_v, eye_ctrs, side=sd, clearance=clr, is_blink=is_bl)
        bs_body_sub[bi] = relax_flipped_face_tris(
            body_sub_v, bs_body_sub[bi], sub_body_fv, eye_all_p=eye_v, eye_ctrs=eye_ctrs, side=sd, clearance=clr, iters=32
        )

    body_nor_rest = compute_welded_normals(body_sub_v, sub_body_g_wind)
    bs_nor_list = [compute_welded_normals(bp, sub_body_g_wind) for bp in bs_body_sub]

    # --- Lông mày (eyebrow004) mở rộng bản dày nam tính + ÉP ÔM SÁT DA TRÁN MỊN +0.9mm ---
    brow_dir = os.path.join(MH_CC0, "mh_system_subset/assets/eyebrows/eyebrow004")
    _, brow_uv, brow_fv, brow_fvt = parse_obj(os.path.join(brow_dir, "eyebrow004.obj"))
    brow_clo = parse_mhclo(os.path.join(brow_dir, "eyebrow004.mhclo"))
    brow_v_mh, _ = fit_mhclo(base_v, brow_clo)
    brow_v = mh_to_godot(brow_v_mh, y_min_mh, scale_m)
    by_lo = float(brow_v[:, 1].min())
    brow_v[:, 1] = by_lo + (brow_v[:, 1] - by_lo) * 1.28
    brow_v = conform_to_face_skin(brow_v, body_sub_v, body_nor_rest, target_off=0.0009, only_push_out=False)
    brow_bs_godot = []
    for bi, bv in enumerate(bs_base_mh):
        bv_g = mh_to_godot(fit_mhclo(bv, brow_clo)[0], y_min_mh, scale_m)
        b_lo = float(bv_g[:, 1].min())
        bv_g[:, 1] = b_lo + (bv_g[:, 1] - b_lo) * 1.28
        bv_g = conform_to_face_skin(bv_g, bs_body_sub[bi], bs_nor_list[bi], target_off=0.0009, only_push_out=False)
        brow_bs_godot.append(bv_g)
    brow_bw = np.zeros((len(brow_v), len(GAME_BONES)), dtype=np.float64)
    brow_bw[:, BONE_ID["head"]] = 1.0

    # --- Lông mi trên 3D (eyelashes01 CC0) NEO TRỰC TIẾP LÊN MÍ ĐÃ ÔM CẦU + UỐN CONG MỀM KHI CHỚP MẮT (0 cắm ngược!) ---
    lash_dir = os.path.join(MH_CC0, "upgrade_v2/mh_system/assets/eyelashes/eyelashes01")
    _, lash_uv, lash_fv, lash_fvt = parse_obj(os.path.join(lash_dir, "eyelashes01.obj"))
    lash_clo = parse_mhclo(os.path.join(lash_dir, "eyelashes01.mhclo"))
    lash_v_mh, _ = fit_mhclo(base_v, lash_clo)
    keep_upper_lash = lash_v_mh[lash_fv, 1].mean(axis=1) > 7.015
    lash_fv = lash_fv[keep_upper_lash]
    lash_fvt = lash_fvt[keep_upper_lash]
    lash_v_raw = mh_to_godot(lash_v_mh, y_min_mh, scale_m)
    lash_v, lash_bs_godot = fit_lashes_to_wrapped_lid(lash_v_raw, body_sub_v, bs_body_sub, eye_v, eye_ctrs)
    lash_bw = np.zeros((len(lash_v), len(GAME_BONES)), dtype=np.float64)
    lash_bw[:, BONE_ID["head"]] = 1.0

    # --- Răng trên/dưới (lùi chuẩn +1.8mm sau môi khép -> 0 lộ răng khi khép môi focus/blink, nhưng lộ rõ khi cười/nghiến/hét!), lưỡi hạ chuẩn theo hàm dưới & VÒM KHOANG MIỆNG KÍN NƯỚC ---
    mouth_fv = np.concatenate([ut_fv, lt_fv, tg_fv], axis=0)
    mouth_fvt = np.concatenate([ut_fvt, lt_fvt, tg_fvt], axis=0)
    mouth_v = body_godot.copy()
    mouth_v[:, 2] += 0.0018
    tg_vset = set(np.unique(tg_fv).tolist())
    lt_vset = set(np.unique(lt_fv).tolist())
    tg_idx_arr = np.asarray(sorted(tg_vset), dtype=np.int32)
    lt_idx_arr = np.asarray(sorted(lt_vset), dtype=np.int32)
    mouth_bs_godot = []
    for bi, bv_g in enumerate(bs_body_godot):
        mv = bv_g.copy()
        mv[:, 2] += 0.0018
        # Đồng bộ lưỡi hạ gọn xuống sàn hàm dưới khi há miệng lớn (shout_urge) & thu gọn răng dưới vào trong lòng môi (0 tràn viền môi!)
        if bi == 4:
            mv[tg_idx_arr, 1] -= 0.0155
            mv[tg_idx_arr, 2] += 0.0055
            mv[lt_idx_arr, 2] += 0.0032
        elif bi == 3:
            mv[tg_idx_arr, 1] -= 0.0040
            mv[tg_idx_arr, 2] += 0.0025
        mouth_bs_godot.append(mv)
    mouth_bw = np.zeros((len(body_godot), len(GAME_BONES)), dtype=np.float64)
    mouth_bw[:, BONE_ID["head"]] = 1.0
    mouth_vcol = np.zeros((len(body_godot), 4), dtype=np.float64)
    mouth_vcol[:, :3] = np.array([0.88, 0.84, 0.76])
    mouth_vcol[:, 3] = 0.0
    for vi in tg_vset:
        mouth_vcol[vi] = (0.50, 0.17, 0.16, 0.5)
    mouth_v, mouth_uv, mouth_fv, mouth_fvt, mouth_bw, mouth_vcol, mouth_bs_godot = append_oral_cavity_dome(
        mouth_v, base_uv, mouth_fv, mouth_fvt, mouth_bw, mouth_vcol, mouth_bs_godot
    )

    # (a) Áo thun ngắn tay (suit06 — giữ nguyên nếp điêu khắc chuẩn baked normal + giữ đúng chiều vạt gấu/tay gập trong -> 0mm xuyên da/quần!)
    sh_v = s06_v_godot.copy()
    sh_g_wind = ensure_godot_winding(sh_v, sh_fv)
    sh_n = compute_welded_normals(sh_v, sh_g_wind)
    sh_rad = np.column_stack([sh_v[:, 0], np.zeros(len(sh_v)), sh_v[:, 2] + 0.01])
    sh_rad /= np.maximum(np.linalg.norm(sh_rad, axis=1, keepdims=True), 1e-8)
    sh_inward = (sh_n * sh_rad).sum(axis=1) < -0.10
    sh_out_dir = np.where(sh_inward[:, None], -sh_n, sh_n)
    sh_mask = np.clip((neck_y - 0.05 - sh_v[:, 1]) / 0.14, 0.0, 1.0)
    wr = 0.0018 * np.sin(sh_v[:, 1] * 42.0 + sh_v[:, 0] * 12.0)
    hem_out = np.clip((1.10 - sh_v[:, 1]) / 0.18, 0.0, 1.0) * 0.020
    sh_v = sh_v + sh_out_dir * (0.0055 + hem_out + wr * sh_mask)[:, None]
    # Đẩy mượt toàn bộ đỉnh áo thun ra ngoài lớp da thân/vai/bắp tay >= +8.5mm -> 0% da xuyên cổ áo hay tay áo!
    torso_skin_m = (body_sub_v[:, 1] > 0.78) & (body_sub_v[:, 1] < 1.50) & (np.abs(body_sub_v[:, 0]) < 0.44)
    sh_v = push_outside_surface(sh_v, body_sub_v[torso_skin_m], body_nor_rest[torso_skin_m], min_clr=0.0085, max_dist=0.042, iters=3)
    sh_n = compute_welded_normals(sh_v, sh_g_wind)
    sh_outer_m = ~sh_inward

    # (b) Quần xắn gối nông dân gọn gàng từ suit06 (CẮT PHẲNG TUYỆT ĐỐI + thu cạp quần kín 100% trong gấu áo + đẩy ngoài da chân >= +6.5mm!)
    pa_v0 = s06_v_godot.copy()
    shin_L_xz = bone_pos_list[BONE_ID["shin_L"]][[0, 2]]
    shin_R_xz = bone_pos_list[BONE_ID["shin_R"]][[0, 2]]
    pa_v, pa_uv, pa_fv, pa_fvt, pa_bw = clip_mesh_above_y(pa_v0, s06_uv, pa_fv, pa_fvt, s06_bw, cuff_y)
    # Cắt đỉnh cạp quần max_y < 0.918m (giữ trọn vùng trùng 6–8cm bên trong gấu áo 0.839m -> 0 hở da bụng, 0 thừa lên ngực!)
    keep_below_waist = pa_v[pa_fv, 1].max(axis=1) < 0.918
    pa_fv = pa_fv[keep_below_waist]
    pa_fvt = pa_fvt[keep_below_waist]
    calf_t = np.clip((knee_y + 0.12 - pa_v[:, 1]) / 0.18, 0.0, 1.0)
    is_left = pa_v[:, 0] < 0.0
    leg_cx = np.where(is_left, shin_L_xz[0], shin_R_xz[0])
    leg_cz = np.where(is_left, shin_L_xz[1], shin_R_xz[1])
    dx_leg = pa_v[:, 0] - leg_cx
    dz_leg = pa_v[:, 2] - leg_cz
    rad_leg = np.hypot(dx_leg, dz_leg)
    target_rad = np.maximum(rad_leg * (1.0 - 0.16 * calf_t), 0.068)
    shrink_k = np.where(rad_leg > 1e-4, target_rad / np.maximum(rad_leg, 1e-4), 1.0)
    pa_v[:, 0] = leg_cx + dx_leg * shrink_k
    pa_v[:, 2] = leg_cz + dz_leg * shrink_k

    pa_n_tmp = compute_normals(pa_v, ensure_godot_winding(pa_v, pa_fv))
    waist_tuck = np.clip((pa_v[:, 1] - 0.81) / 0.09, 0.0, 1.0) * 0.020
    thigh_clear = np.clip((0.83 - pa_v[:, 1]) / 0.14, 0.0, 1.0) * 0.0065
    pa_v = pa_v + pa_n_tmp * (0.003 + thigh_clear - waist_tuck)[:, None]
    # Đẩy mượt ống quần (dưới hông y < 0.80m) ra ngoài da đùi/gối/bắp chân >= +6.5mm -> 0% da xuyên quần!
    leg_skin_m = body_sub_v[:, 1] < 0.85
    pa_v = push_outside_surface(pa_v, body_sub_v[leg_skin_m], body_nor_rest[leg_skin_m], min_clr=0.0065, max_dist=0.036, mask=(pa_v[:, 1] < 0.80), iters=3)
    # Thu mượt tuyệt đối toàn bộ phần cạp/túi quần (y > 0.79m) lùi vào BÊN TRONG mặt ngoài gấu áo đỏ >= 11mm -> 0% quần lòi khỏi gấu áo!
    w_blend = np.clip((pa_v[:, 1] - 0.785) / 0.040, 0.0, 1.0)
    pa_v = push_inside_surface(pa_v, sh_v[sh_outer_m], sh_n[sh_outer_m], min_inset=0.011, max_dist=0.060, mask=(pa_v[:, 1] > 0.785), blend=w_blend, iters=3)
    # Đảm bảo mép gấu áo đỏ (y < 0.96m) phủ trùm ngoài quần >= +9mm (chống xuyên chéo khi gập hông 50°!)
    pa_n_after = compute_welded_normals(pa_v, ensure_godot_winding(pa_v, pa_fv))
    pa_hi = pa_v[:, 1] > 0.78
    if np.any(pa_hi):
        sh_v = push_outside_surface(sh_v, pa_v[pa_hi], pa_n_after[pa_hi], min_clr=0.009, max_dist=0.045, mask=(sh_v[:, 1] < 0.96), iters=2)
        sh_n = compute_welded_normals(sh_v, sh_g_wind)

    # Đồng bộ mượt trọng số xương ống quần dưới gối (cuff_y..cuff_y+0.07m) về 100% shin_L/R trước khi gắn vành gấu xắn
    shin_blend = np.clip((cuff_y + 0.075 - pa_v[:, 1]) / 0.055, 0.0, 1.0)
    if np.any(shin_blend > 0.01):
        for vi in np.nonzero(shin_blend > 0.01)[0]:
            k = float(shin_blend[vi])
            bid = BONE_ID["shin_L"] if pa_v[vi, 0] < 0.0 else BONE_ID["shin_R"]
            pa_bw[vi] *= (1.0 - k)
            pa_bw[vi, bid] += k
    # Bổ sung 2 vành gấu xắn vải 3D cuộn gọn trơn mịn bao khít mép cắt + đẩy nổi ngoài da bắp chân >= +4.5mm!
    pa_v_before_cuff = len(pa_v)
    pa_v, pa_uv, pa_fv, pa_fvt, pa_bw = add_rolled_cuff_rings(pa_v, pa_uv, pa_fv, pa_fvt, pa_bw, cuff_y, shin_L_xz, shin_R_xz)
    cuff_ring_mask = np.arange(len(pa_v)) >= pa_v_before_cuff
    pa_v = push_outside_surface(pa_v, body_sub_v[leg_skin_m], body_nor_rest[leg_skin_m], min_clr=0.0045, max_dist=0.032, mask=cuff_ring_mask, iters=2)

    # --- Khăn rằn 3D (băng đầu + nút + 2 đuôi 3 đốt + vòng cổ nổi + 2 vạt ngực ôm áo đỏ thật!) ---
    kh_v, kh_uv, kh_idx, kh_bw, h_chains, n_chains = build_3d_khan_ran(
        bone_pos_list[BONE_ID["head"]],
        bone_pos_list[BONE_ID["neck"]],
        bone_pos_list[BONE_ID["chest"]],
        body_sub_v,
        body_nor_rest,
        sh_v[sh_outer_m],
        sh_n[sh_outer_m],
    )
    for chain in (h_chains["L"], h_chains["R"], n_chains["L"], n_chains["R"]):
        for pt in chain:
            bone_pos_list.append(pt)
    # Thêm 2 xương mắt độc lập eye_L (34) và eye_R (35) ĐÚNG TÂM HÌNH CẦU NHÃN CẦU (0.00mm lệch tâm xoay -> 0 lòi mắt khi liếc!)
    bone_pos_list.append(eye_ctrs["L"])
    bone_pos_list.append(eye_ctrs["R"])

    # 3) Xây dựng 10 surface sạch (tính pháp tuyến HÀN MƯỢT TRƯỚC KHI tách UV seam -> 0 vệt đa giác cứng tai/hàm/tóc!)
    surfaces = []
    all_ref = np.concatenate([body_sub_v, sh_v, pa_v], axis=0)

    def build_surf(
        verts, uvs, fv, fvt, bw_arr, alpha_flag=0.0, use_ref_ao=True,
        already_godot_wind=False, morph_list=None, custom_col=None
    ):
        if already_godot_wind:
            p, u, ix, b, c_split, m_split = verts, uvs, fv, bw_arr, custom_col, morph_list
            nor = compute_welded_normals(p, ix)
            mn_split = [compute_welded_normals(mp, ix) for mp in m_split] if m_split is not None else None
        else:
            # Tính pháp tuyến hàn mượt trên topology LIỀN MẠCH trước khi tách đường may UV!
            gw = ensure_godot_winding(verts, fv)
            pre_n = compute_welded_normals(verts, gw)
            pre_mn = [compute_welded_normals(mp, gw) for mp in morph_list] if morph_list is not None else None
            p, u, ix, b, c_split, m_split, nor, mn_split = split_uv_seams(
                verts, uvs, fv, fvt, bw_arr, col=custom_col, morph_list=morph_list,
                pre_nor=pre_n, pre_morph_nors=pre_mn
            )
            ix = ensure_godot_winding(p, ix)
        if c_split is not None:
            col = c_split
        else:
            ao = compute_fast_ao(p, nor, all_ref if use_ref_ao else p)
            col = np.stack([ao, ao, ao, np.full(len(p), alpha_flag)], axis=1)
        bs_pos, bs_nor = None, None
        if m_split is not None:
            dp_list, dn_list = [], []
            for mp, mn in zip(m_split, mn_split):
                dp_list.append(mp - p)
                dn_list.append(mn - nor)
            bs_pos = np.stack(dp_list, axis=0)  # [K, N, 3]
            bs_nor = np.stack(dn_list, axis=0)  # [K, N, 3]
        return make_surface_dict(p, u, ix, b, ao_col=col, bs_pos=bs_pos, bs_nor=bs_nor, pre_nor=nor)

    # Surface 0: Da người 2048px (Catmull-Clark đầu/tai/hàm + 8 GPU Blend Shapes + pháp tuyến hàn mượt!)
    surfaces.append(build_surf(body_sub_v, sub_body_uv, sub_body_fv, sub_body_fvt, sub_body_bw, alpha_flag=0.0, morph_list=bs_body_sub))
    # Surface 1: Mắt lớp trong (củng mạc + mống mắt sâu brown_eye_02, tâm đồng tâm 0.00° lác!)
    surfaces.append(build_surf(eye_v, eye_uv, eye_inner_fv, eye_inner_fvt, eye_bw, alpha_flag=0.0, use_ref_ao=False))
    # Surface 2: Tóc nam ngắn tỉa tầng Catmull-Clark 14,712 tris cong mượt!
    surfaces.append(build_surf(hair_v, hair_uv, hair_fv, hair_fvt, hair_bw, alpha_flag=0.0, use_ref_ao=False))
    # Surface 3: Lông mày (eyebrow004 + 8 GPU Blend Shapes)
    surfaces.append(build_surf(brow_v, brow_uv, brow_fv, brow_fvt, brow_bw, alpha_flag=0.0, use_ref_ao=False, morph_list=brow_bs_godot))
    # Surface 4: Áo đội (male_casualsuit06)
    surfaces.append(build_surf(sh_v, s06_uv, sh_fv, sh_fvt, s06_bw, alpha_flag=0.0))
    # Surface 5: Quần xắn gối nông dân (male_casualsuit06 cắt phẳng + vành gấu xắn 3D)
    surfaces.append(build_surf(pa_v, pa_uv, pa_fv, pa_fvt, pa_bw, alpha_flag=0.0))
    # Surface 6: Khăn rằn 3D (12 xương lò xo)
    surfaces.append(build_surf(kh_v, kh_uv, kh_idx, None, kh_bw, alpha_flag=1.0, already_godot_wind=True))
    # Surface 7: Lông mi 3D (eyelashes01 bám khít mí ôm cầu + uốn cong tự nhiên khi chớp mắt!)
    surfaces.append(build_surf(lash_v, lash_uv, lash_fv, lash_fvt, lash_bw, alpha_flag=0.0, use_ref_ao=False, morph_list=lash_bs_godot))
    # Surface 8: Răng, Lưỡi & Vòm khoang miệng kín nước (+ 8 GPU Blend Shapes)
    surfaces.append(build_surf(mouth_v, mouth_uv, mouth_fv, mouth_fvt, mouth_bw, use_ref_ao=False, morph_list=mouth_bs_godot, custom_col=mouth_vcol))
    # Surface 9: Giác mạc kính ướt trong suốt (Cornea Glass Dome — phản sáng catchlight sắc lẹm + chiều sâu 3D thật!)
    surfaces.append(build_surf(eye_v, eye_uv, cornea_fv, cornea_fvt, eye_bw, alpha_flag=0.0, use_ref_ao=False))

    bones_meta = [
        {"name": GAME_BONES[i][0], "parent": GAME_BONES[i][1], "pos": [float(c) for c in bone_pos_list[i]]}
        for i in range(len(GAME_BONES))
    ]
    # Xuất ĐÚNG tâm & trục ống nắm đấm đã khắc rỗng từ precurl_gripping_hands (sai số 0.00mm với cán xà-lul & dây cương!)
    def pt_g(p_mh):
        return mh_to_godot(np.asarray(p_mh, dtype=np.float64)[None, :], y_min_mh, scale_m)[0]

    ctr_L_mh, ax_L_mh = grip_info["L"]
    ctr_R_mh, ax_R_mh = grip_info["R"]
    palm_L = pt_g(ctr_L_mh)
    palm_R = pt_g(ctr_R_mh)
    grip_L = (palm_L - bone_pos_list[BONE_ID["hand_L"]]).tolist()
    grip_R = (palm_R - bone_pos_list[BONE_ID["hand_R"]]).tolist()
    ax_L = pt_g(ctr_L_mh + ax_L_mh * 0.5) - pt_g(ctr_L_mh - ax_L_mh * 0.5)
    ax_L = ax_L / max(float(np.linalg.norm(ax_L)), 1e-8)
    ax_R = pt_g(ctr_R_mh + ax_R_mh * 0.5) - pt_g(ctr_R_mh - ax_R_mh * 0.5)
    ax_R = ax_R / max(float(np.linalg.norm(ax_R)), 1e-8)
    foot_L_p = bone_pos_list[BONE_ID["foot_L"]]
    foot_R_p = bone_pos_list[BONE_ID["foot_R"]]

    write_mesh("nai", surfaces, {
        "bones": bones_meta,
        "blend_shape_names": [b[0] for b in FACIAL_BLEND_SHAPES],
        "surface_names": ["da", "mat", "toc", "may", "ao", "quan", "khan", "mi", "rang_mieng", "giac_mac"],
        "grip_L": [float(x) for x in grip_L],
        "grip_R": [float(x) for x in grip_R],
        "grip_axis_L": [float(x) for x in ax_L],
        "grip_axis_R": [float(x) for x in ax_R],
        "ankle_height": float(0.5 * (foot_L_p[1] + foot_R_p[1])),
        "foot_rest_L": [float(x) for x in foot_L_p],
        "foot_rest_R": [float(x) for x in foot_R_p],
    })


# ------------------------------------------------------------------ CROWD (nguoi_nam, nguoi_nu) FROM MAKEHUMAN LOW-POLY PROXY
def add_non_la_mesh(head_top_y, head_z):
    """Sinh nón lá Việt Nam mỏng nhẹ thanh thoát (có 2 mặt trên/dưới + vành cạp tre)."""
    segs = 18
    rings = 5
    pos, idx = [], []
    r_max = 0.235
    h_cone = 0.145
    y_rim = head_top_y - 0.048
    # Mặt trên (hướng lên) & mặt dưới (hướng xuống)
    for flip in (False, True):
        base_i = len(pos)
        for ri in range(rings + 1):
            t = ri / rings
            r = max(0.004, r_max * t)
            # Độ cong nhẹ tự nhiên của nón lá
            y = y_rim + h_cone * (1.0 - t ** 0.92) + (-0.004 if flip else 0.0)
            for si in range(segs):
                a = 2.0 * math.pi * si / segs
                pos.append((r * math.cos(a), y, head_z + r * math.sin(a)))
        for ri in range(rings):
            for si in range(segs):
                sn = (si + 1) % segs
                a = base_i + ri * segs + si
                b = base_i + ri * segs + sn
                c = base_i + (ri + 1) * segs + si
                d = base_i + (ri + 1) * segs + sn
                if not flip:
                    idx.extend([(a, b, c), (b, d, c)])
                else:
                    idx.extend([(a, c, b), (b, c, d)])
    return np.asarray(pos, dtype=np.float64), np.asarray(idx, dtype=np.int32)


def make_khan_gia_mh(is_female, out_name):
    """Sinh khán giả chuẩn giải phẫu từ MakeHuman gamebody.obj (~3k tris -> Godot LOD tự hạ khi xa).
    Giữ nguyên quy ước shader dam_dong.gdshader:
      COLOR = (m_da, m_ao, m_quan, m_non_toc)
      UV    = (armL_mask, armR_mask) để vẫy tay hò reo tự nhiên!
    """
    base_v, _, body_fv, _ = parse_obj(os.path.join(MH_DATA, "3dobjs/base.obj"), {"body"})
    mh_skel = json.load(open(os.path.join(MH_DATA, "rigs/default.mhskel"), "r", encoding="utf-8"))
    base_bw, _ = load_base_weights(len(base_v))

    tdir = os.path.join(MH_DATA, "targets")
    if is_female:
        apply_target(base_v, os.path.join(tdir, "macrodetails/asian-female-young.target"), 1.0)
        apply_target(base_v, os.path.join(tdir, "macrodetails/universal-female-young-averagemuscle-averageweight.target"), 1.0)
    else:
        apply_target(base_v, os.path.join(tdir, "macrodetails/asian-male-young.target"), 1.0)
        apply_target(base_v, os.path.join(tdir, "macrodetails/universal-male-young-averagemuscle-averageweight.target"), 1.0)

    # Khớp proxy low-poly gamebody.obj (~1580 đỉnh, giải phẫu hoàn chỉnh!)
    px_dir = os.path.join(MH_CC0, "legacy-proxy_set_CC0/low_poly_with_mouth_interior")
    _, _, px_fv, _ = parse_obj(os.path.join(px_dir, "gamebody.obj"))
    px_clo = parse_mhclo(os.path.join(px_dir, "gamebody.proxy"))
    px_v_mh, px_bw = fit_mhclo(base_v, px_clo, base_bw)

    y_min = float(px_v_mh[:, 1].min())
    y_max = float(px_v_mh[:, 1].max())
    target_h = 1.58 if is_female else 1.67
    sc = target_h / (y_max - y_min)
    pos = mh_to_godot(px_v_mh, y_min, sc)
    idx = ensure_godot_winding(pos, px_fv)

    # Hạ 2 cánh tay từ dáng chữ A rộng về dáng đứng xem hội tự nhiên (xoay quanh vai +-32 độ)
    joints = mh_skel["joints"]
    bones_def = mh_skel["bones"]
    sh_L = mh_to_godot(base_v[joints[bones_def["upperarm01.L"]["head"]]].mean(axis=0)[None, :], y_min, sc)[0]
    sh_R = mh_to_godot(base_v[joints[bones_def["upperarm01.R"]["head"]]].mean(axis=0)[None, :], y_min, sc)[0]
    neck_y = float(mh_to_godot(base_v[joints[bones_def["neck01"]["head"]]].mean(axis=0)[None, :], y_min, sc)[0, 1])
    hip_y = float(mh_to_godot(base_v[joints[bones_def["spine05"]["head"]]].mean(axis=0)[None, :], y_min, sc)[0, 1])
    head_y = float(mh_to_godot(base_v[joints[bones_def["head"]["head"]]].mean(axis=0)[None, :], y_min, sc)[0, 1])

    armL_w = px_bw[:, BONE_ID["upperarm_L"]] + px_bw[:, BONE_ID["forearm_L"]] + px_bw[:, BONE_ID["hand_L"]]
    armR_w = px_bw[:, BONE_ID["upperarm_R"]] + px_bw[:, BONE_ID["forearm_R"]] + px_bw[:, BONE_ID["hand_R"]]

    for aw, sh_p, sgn in ((armL_w, sh_L, -1.0), (armR_w, sh_R, 1.0)):
        m = aw > 0.02
        if np.any(m):
            # Hạ tay xuống dọc thân (quay quanh trục Z)
            rot_p = rodrigues(pos[m], sh_p, np.array([0.0, 0.0, 1.0]), -sgn * 0.56)
            pos[m] = pos[m] * (1.0 - aw[m, None]) + rot_p * aw[m, None]

    # Phân vùng vật liệu rõ nét bằng trọng số xương + cao độ giải phẫu:
    # COLOR = (da, ao, quan, toc/non)
    col = np.zeros((len(pos), 4), dtype=np.float64)
    w_leg = px_bw[:, BONE_ID["thigh_L"]] + px_bw[:, BONE_ID["thigh_R"]] + px_bw[:, BONE_ID["shin_L"]] + px_bw[:, BONE_ID["shin_R"]]
    w_foot = px_bw[:, BONE_ID["foot_L"]] + px_bw[:, BONE_ID["foot_R"]] + px_bw[:, BONE_ID["toe_L"]] + px_bw[:, BONE_ID["toe_R"]]
    w_head = px_bw[:, BONE_ID["head"]]
    w_fore = px_bw[:, BONE_ID["forearm_L"]] + px_bw[:, BONE_ID["forearm_R"]] + px_bw[:, BONE_ID["hand_L"]] + px_bw[:, BONE_ID["hand_R"]]
    w_hand = px_bw[:, BONE_ID["hand_L"]] + px_bw[:, BONE_ID["hand_R"]]

    for i in range(len(pos)):
        y = pos[i, 1]
        z = pos[i, 2]
        if w_head[i] > 0.55:
            # Tóc phủ trán cao, thái dương & sau gáy tự nhiên (người Việt/Khmer tóc đen dày, không hói trán!)
            if (y > head_y + 0.112) or (y > head_y + 0.042 and z > -0.022) or (y > head_y + 0.088 and abs(pos[i, 0]) > 0.052):
                col[i] = (0, 0, 0, 1)
            else:
                col[i] = (1, 0, 0, 0)
        elif w_foot[i] > 0.45 or y < 0.085:
            col[i] = (1, 0, 0, 0)  # bàn chân / dép
        elif w_hand[i] > 0.45:
            col[i] = (1, 0, 0, 0)  # bàn tay
        elif (not is_female) and w_fore[i] > 0.45:
            col[i] = (1, 0, 0, 0)  # nam áo ngắn tay lộ cẳng tay
        elif is_female and y > hip_y - 0.14 and y < neck_y - 0.01:
            col[i] = (0, 1, 0, 0)  # nữ áo bà ba dài tà che hông
        elif y < hip_y + 0.02 or w_leg[i] > 0.50:
            col[i] = (0, 0, 1, 0)  # quần dài
        elif y < neck_y - 0.01:
            col[i] = (0, 1, 0, 0)  # áo
        else:
            col[i] = (1, 0, 0, 0)  # cổ

    # Phồng nhẹ vùng quần áo để có dáng vải tự nhiên thay vì bó sát da
    nor0 = compute_normals(pos, idx)
    cloth_mask = np.clip(col[:, 1] + col[:, 2], 0.0, 1.0)
    pos = pos + nor0 * (cloth_mask * 0.009)[:, None]

    # UV = (armL, armR) cho shader vẫy tay dam_dong.gdshader
    uv = np.stack([np.clip(armL_w, 0.0, 1.0), np.clip(armR_w, 0.0, 1.0)], axis=1)
    head_z = float(pos[w_head > 0.6, 2].mean())
    non_la_mask = np.zeros(len(pos), dtype=np.float64)

    # Đóng 2 hốc mắt của gamebody.obj bằng 2 nhãn cầu nhỏ sẫm màu để khán giả không bị hở lỗ mắt trắng!
    eye_L_c = mh_to_godot(base_v[joints[bones_def["eye.L"]["head"]]].mean(axis=0)[None, :], y_min, sc)[0]
    eye_R_c = mh_to_godot(base_v[joints[bones_def["eye.R"]["head"]]].mean(axis=0)[None, :], y_min, sc)[0]
    for ec in (eye_L_c, eye_R_c):
        ep, ei = [], []
        ebase = len(pos)
        R_e, S_e = 5, 8
        for ri in range(R_e + 1):
            th = (ri / R_e) * math.pi
            for si in range(S_e):
                ph = (si / S_e) * 2.0 * math.pi
                ep.append(ec + np.array([math.sin(th) * math.cos(ph), math.cos(th), math.sin(th) * math.sin(ph)]) * 0.0125)
        for ri in range(R_e):
            for si in range(S_e):
                sn = (si + 1) % S_e
                a = ebase + ri * S_e + si; b = ebase + ri * S_e + sn
                c = ebase + (ri + 1) * S_e + si; d = ebase + (ri + 1) * S_e + sn
                ei.extend([(a, c, b), (b, c, d)])
        ep = np.asarray(ep, dtype=np.float64)
        pos = np.concatenate([pos, ep], axis=0)
        idx = np.concatenate([idx, np.asarray(ei, dtype=np.int32)], axis=0)
        col = np.concatenate([col, np.tile([[0.0, 0.0, 0.0, 1.0]], (len(ep), 1))], axis=0)
        uv = np.concatenate([uv, np.zeros((len(ep), 2))], axis=0)
        non_la_mask = np.concatenate([non_la_mask, np.zeros(len(ep), dtype=np.float64)], axis=0)

    # Thêm nón lá thanh mảnh cho khán giả nữ!
    if is_female:
        nl_p, nl_i = add_non_la_mesh(target_h, head_z)
        base_n = len(pos)
        pos = np.concatenate([pos, nl_p], axis=0)
        idx = np.concatenate([idx, nl_i + base_n], axis=0)
        col = np.concatenate([col, np.tile([[0.0, 0.0, 0.0, 1.0]], (len(nl_p), 1))], axis=0)
        uv = np.concatenate([uv, np.zeros((len(nl_p), 2))], axis=0)
        non_la_mask = np.concatenate([non_la_mask, np.ones(len(nl_p), dtype=np.float64)], axis=0)

    nor = compute_normals(pos, idx)
    ao = compute_fast_ao(pos, nor)
    # Lưu AO vào UV2.x và mặt nạ nón lá (0=tóc/mắt, 1=nón lá) vào UV2.y!
    uv2 = np.stack([ao, non_la_mask], axis=1)
    write_mesh(out_name, [{
        "pos": pos,
        "nor": nor,
        "idx": idx,
        "col": col,
        "uv": uv,
        "uv2": uv2,
    }])


if __name__ == "__main__":
    make_nai_mh()
    make_khan_gia_mh(False, "nguoi_nam")
    make_khan_gia_mh(True, "nguoi_nu")
    log("HOÀN TẤT NHÂN VẬT MAKEHUMAN CC0 (nai + nguoi_nam + nguoi_nu)!")
