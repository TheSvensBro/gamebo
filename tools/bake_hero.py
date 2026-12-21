#!/usr/bin/env python3
"""Запекает кадры героя из ОДНОЙ картинки (вид сбоку, белый фон) + костюмов.
Одинаковый скелет и позы для всех героев, различается только tools/heroes/<имя>.json
(многоугольники частей и суставы в пикселях исходной картинки).
Запуск из корня:  python tools/bake_hero.py girl
Результат: assets/sprites/<имя>_<костюм>.png (+ <имя>_anchors.json: где кисть, для оружия).
Новый костюм: рисунок в ТОЙ ЖЕ позе и размере -> строка в "outfits" конфига -> запуск."""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, str(Path(__file__).parent))
from slice_character import remove_background

HERE = Path(__file__).resolve().parent
RUN_ARM, RB = 1.0, {"na": 0, "fa": 0, "nl": 0, "fl": 0}
S, CELL, COLS, K = 1/3, (300, 300), 8, 256/1456     # K: рост героя в кадре 256 px
LEGS, ARMS = ("near_leg", "far_leg"), ("near_arm", "far_arm")

def load_cfg(name):
    global S, K
    c = json.loads((HERE/"heroes"/f"{name}.json").read_text())
    global RUN_ARM, RB; RUN_ARM = c.get("run_arm", 1.0); RB = {"na": 0, "fa": 0, "nl": 0, "fl": 0, **c.get("run_bias", {})}
    S = c.get("S", 1/3); K = c.get("px", 256) / c.get("src_h", 1456)
    c["W"], c["H"], c["OX"], c["OY"] = c["canvas"]
    return c

def tup(p): return tuple(int(v) for v in p)
def mask(size, *polys):
    m = Image.new("L", size); d = ImageDraw.Draw(m)
    for p in polys: d.polygon([tuple(q) for q in p], fill=255)
    return np.array(m) > 0
def capsule(a, b, r, col, size):
    im = Image.new("RGBA", size); d = ImageDraw.Draw(im); col = tup(col)+(255,)
    d.line([tuple(a), tuple(b)], fill=col, width=2*r)
    for x, y in (a, b): d.ellipse([x-r, y-r, x+r, y+r], fill=col)
    return im

def make_layers(c, file, dy):
    img = remove_background(Image.open(HERE/file), 238, True)
    full = Image.new("RGBA", img.size); full.paste(img, (0, dy))
    a = np.array(full); size = full.size; P = c["poly"]
    def color(pt):
        x, y = pt
        for r in (8, 20, 40, 80):
            p = a[max(y-r, 0):y+r, max(x-r, 0):x+r].reshape(-1, 4); p = p[(p[:, 3] > 0) & (p[:, :3].sum(1) > 200)]
            if len(p):
                q = p[:, :3]//16; u, inv, cnt = np.unique(q, axis=0, return_inverse=True, return_counts=True)
                return tuple(p[inv.ravel() == cnt.argmax(), :3].mean(0))
        return (60, 30, 30)
    def part(m, caps=()):
        out = Image.new("RGBA", size)
        for p0, p1, r, cp in caps: out.alpha_composite(capsule(p0, p1, r, color(cp), size))
        cut = a.copy(); cut[~m, 3] = 0; out.alpha_composite(Image.fromarray(cut)); return out
    arm = mask(size, P["UpperArmFront"], P["ForearmFront"], P["HandFront"])
    farm = mask(size, P["UpperArmBack"], P["ForearmBack"], P["HandBack"])
    hair = mask(size, P["HairBack"])
    nleg = mask(size, P["ThighFront"], P["ShinFront"], P["FootFront"])
    fleg = mask(size, P["ThighBack"], P["ShinBack"], P["FootBack"])
    body = mask(size, c["body_cut"]) & ~arm & ~farm & ~hair
    return {"far_arm": part(farm, [c["far_arm_cap"]]), "far_leg": part(fleg), "near_leg": part(nleg),
            "body": part(body, c["body_caps"]), "hair": part(hair), "near_arm": part(arm, [c["near_arm_cap"]])}

def rot(deg, p):
    t = np.radians(deg); co, si = np.cos(t), np.sin(t)
    m = np.array([[co, -si, 0], [si, co, 0], [0, 0, 1.0]]); m[:2, 2] = np.array(p) - m[:2, :2] @ np.array(p); return m
def smooth(y, at, w):
    t = np.clip((y - at + w) / (2*w), 0, 1); return t*t*(3-2*t)
def skin(joints, angles, fat=True):
    """Мягкая деформация конечности. Веса считаются вдоль самой кости (любое направление), а не по оси Y."""
    mats, m = [], np.eye(3)
    for j, a in zip(joints, angles): m = m @ rot(a, j); mats.append(m)
    J = [np.array(j, float) for j in joints]
    unit = lambda v: v/(np.linalg.norm(v) or 1)
    U = {1: unit(J[2]-J[0]), 2: unit(J[2]-J[1])}; axis = unit(J[2]-J[0]); nrm = np.array([-axis[1], axis[0]])
    gain = 0.30*min(1, abs(angles[1])/90)
    def f(p):
        if fat and gain > 0:   # объём в сгибе: без этого локоть и колено «худеют»
            s1 = (p-J[1]) @ axis; side = (p-J[0]) @ nrm; bell = np.exp(-(s1/55.0)**2)
            p = p + np.outer(side*gain*bell, nrm)
        h = np.c_[p, np.ones(len(p))]; out = h @ mats[0].T
        for i, w_ in ((1, 55), (2, 30)):
            w = smooth((p-J[i]) @ U[i] + J[i][1]*0, 0, w_)[:, None]; out = out*(1-w) + (h @ mats[i].T)*w
        return out[:, :2]
    return f

def warp(img, f, c, canvas):
    """Сетка из треугольников: вершины двигают кости, каждый треугольник перерисовывается."""
    box = img.getbbox(); step = 16
    if box is None: return np.zeros_like(canvas)
    xs = np.arange(box[0]-step, box[2]+2*step, step); ys = np.arange(box[1]-step, box[3]+2*step, step)
    src = np.array([(x, y) for y in ys for x in xs], float)
    dst = (f(src) + (c["OX"], c["OY"])) * S
    tex = np.array(img); out = np.zeros_like(canvas); nx = len(xs)
    for j in range(len(ys)-1):
        for i in range(nx-1):
            q = j*nx+i
            for tri in ((q, q+1, q+nx), (q+1, q+nx+1, q+nx)):
                d, s = dst[list(tri)], src[list(tri)]
                x0, y0 = np.maximum(np.floor(d.min(0)).astype(int), 0)
                x1, y1 = np.minimum(np.ceil(d.max(0)).astype(int)+1, [out.shape[1], out.shape[0]])
                T = np.c_[d[1]-d[0], d[2]-d[0]]
                if x1 <= x0 or y1 <= y0 or abs(np.linalg.det(T)) < 1e-6: continue
                gx, gy = np.meshgrid(np.arange(x0, x1)+0.5, np.arange(y0, y1)+0.5)
                b = np.linalg.solve(T, np.stack([gx.ravel()-d[0, 0], gy.ravel()-d[0, 1]]))
                ok = (b[0] >= -0.02) & (b[1] >= -0.02) & (b.sum(0) <= 1.02)
                p = s[0] + b[:, ok].T @ np.array([s[1]-s[0], s[2]-s[0]])
                p = np.clip(p.astype(int), 0, [tex.shape[1]-1, tex.shape[0]-1]); col = tex[p[:, 1], p[:, 0]]; keep = col[:, 3] > 127
                out[gy.ravel()[ok].astype(int)[keep], gx.ravel()[ok].astype(int)[keep]] = col[keep]
    return out

def solve(c, q):
    """Поза -> функции движения слоёв, сдвиг на землю."""
    g, C = q.get, c["chain"]
    if c.get("auto_bias"):   # нарисованную позу приводим к нейтральной: позы в poses() = абсолютные углы
        def rr(ch):
            th = [np.degrees(np.arctan2(-(ch[i+1][0]-ch[i][0]), ch[i+1][1]-ch[i][1])) for i in range(2)]; return (th[0], th[1]-th[0], 0)
        RR = {k: rr(C[n]) for k, n in (("na", "near_arm"), ("fa", "far_arm"), ("nl", "near_leg"), ("fl", "far_leg"))}
        g0 = q.get; g = lambda k, d=None: tuple(a-r for a, r in zip(g0(k, (0, 0, 0)), RR[k])) if k in RR else g0(k, d)
    torso = rot(g("lean", 0), c["lean_pivot"])
    def upper(p):
        w = smooth(p[:, 1], c.get("waist", 660), 60)[:, None]; return (np.c_[p, np.ones(len(p))] @ torso.T)[:, :2]*(1-w) + p*w
    def arm(n, ang):
        sk = skin(C[n], ang); sh = np.array(C[n][0], float); mv = (torso @ [*sh, 1])[:2] - sh
        return lambda p: sk(p) + mv
    hair = skin(c["hair_chain"], g("hair", (0, 0, 0)), False)
    fs = {"far_arm": arm("far_arm", g("fa", (0, 0, 0))), "near_arm": arm("near_arm", g("na", (0, 0, 0))),
          "far_leg": skin(C["far_leg"], g("fl", (0, 0, 0))), "near_leg": skin(C["near_leg"], g("nl", (0, 0, 0))),
          "body": upper, "hair": lambda p: upper(hair(p))}
    low = max(fs[n](np.array([[C[n][2][0], c["ground"]-3.0]]))[0, 1] for n in LEGS)
    shift = np.array([g("dx", 0), c["ground"] - low - g("air", 0) + g("dy", 0)], float)
    return fs, shift

def frame(c, L, q):
    fs, shift = solve(c, q)
    canvas = np.zeros((int(c["H"]*S), int(c["W"]*S), 4), np.uint8); total = Image.fromarray(canvas)
    order = ("far_leg", "near_leg", "body", "far_arm", "hair", "near_arm") if c.get("far_arm_front") else ("far_arm", "far_leg", "near_leg", "body", "hair", "near_arm")
    for n in order:
        total.alpha_composite(Image.fromarray(warp(L[n], lambda p, n=n: fs[n](p)+shift, c, canvas)))
    small = total.resize((round(c["W"]*K), round(c["H"]*K)), Image.LANCZOS)
    a = np.array(small); a[(a[..., :3].min(2) > 215) & (a[..., 3] < 230), 3] = 0   # белая кайма по краю
    from scipy import ndimage
    lab, n = ndimage.label(a[..., 3] > 0, structure=np.ones((3, 3)))
    if n:
        size = ndimage.sum(np.ones_like(lab), lab, range(1, n+1)); a[np.isin(lab, [i+1 for i, v in enumerate(size) if v < 30]), 3] = 0   # одиночные точки
    small = Image.fromarray(a)
    fx, fy = (c["feet_x"]+c["OX"])*K, (c["ground"]+c["OY"])*K
    ox, oy = round(CELL[0]/2-fx), round(CELL[1]-12-fy)
    cell = Image.new("RGBA", CELL); cell.paste(small, (ox, oy))
    hx, hy = (fs["near_arm"](np.array([c["hand"]], float))[0] + shift + (c["OX"], c["OY"])) * K + (ox, oy)
    return cell, [round((hx-CELL[0]/2)*0.25, 1), round((hy-(CELL[1]-12))*0.25, 1)]   # кисть, игровые px от ног

ANIM_LEN = {"idle": 16, "run": 24, "jump": 6, "attack_punch": 10, "pickup": 10}   # кадров (порядок = порядок в листе)

def _vec(q):
    return np.array([q.get("lean", 0), q.get("air", 0), *q.get("na", (0, 0, 0)), *q.get("fa", (0, 0, 0)),
                     *q.get("nl", (0, 0, 0)), *q.get("fl", (0, 0, 0)), *q.get("hair", (0, 0, 0))], float)
def _pose(v):
    return dict(lean=v[0], air=v[1], na=tuple(v[2:5]), fa=tuple(v[5:8]), nl=tuple(v[8:11]), fl=tuple(v[11:14]), hair=tuple(v[14:17]))

def sample(keys, times, n):
    """Ключевые позы -> n кадров, плавно (Catmull-Rom), times = моменты ключей от 0 до 1."""
    V = [_vec(k) for k in keys]; out = []
    for i in range(n):
        t = i/(n-1); j = max(k for k in range(len(times)) if times[k] <= t+1e-9); j = min(j, len(V)-2)
        u = (t-times[j])/(times[j+1]-times[j]); p0, p1, p2, p3 = V[max(j-1, 0)], V[j], V[j+1], V[min(j+2, len(V)-1)]
        out.append(_pose(0.5*(2*p1+(p2-p0)*u+(2*p0-5*p1+4*p2-p3)*u*u+(3*p1-p0-3*p2+p3)*u**3)))
    return out

def poses():
    """ОБЩИЕ позы всех героев. Градусы: минус = вперёд (вправо)."""
    P = []; n = ANIM_LEN
    for i in range(n["idle"]):
        s = np.sin(i/n["idle"]*2*np.pi)
        P.append(dict(lean=0.8*s, na=(1.8*s, -4-1.5*s, 0), fa=(-1.8*s, -4-1.5*s, 0), hair=(2*np.sin(i/n["idle"]*2*np.pi-1), 2*s, 0)))
    def leg(p):
        t = -38*np.cos(2*np.pi*p); k = 8+100*max(0, -np.sin(2*np.pi*p))**1.2; return (t, k, -0.3*k)
    run = []
    for i in range(n["run"]):
        p = i/n["run"]; cs = np.cos(2*np.pi*p)
        run.append(dict(lean=13+2*abs(np.sin(2*np.pi*p)), nl=(leg(p)[0]+RB["nl"],)+leg(p)[1:], fl=(leg(p+0.5)[0]+RB["fl"],)+leg(p+0.5)[1:],
                        na=(RUN_ARM*48*cs+RB["na"], RUN_ARM*(-80+10*cs), 0), fa=(-RUN_ARM*48*cs+RB["fa"], RUN_ARM*(-80-10*cs), 0),
                        air=28*abs(cs)))      # полёт в момент широкого шага, тело ниже всего при passing
    h = 20.0                                   # хвост запаздывает за корпусом
    for k in range(3):
        for q in run:
            h = 0.55*(22+9*q["lean"]/15+10*np.sin(q["air"]/10)) + 0.45*h
            if k == 2: q["hair"] = (h, 8+0.4*h, 0)
    P += run
    P += sample([dict(lean=12, nl=(-35, 70, -20), fl=(-20, 60, -10), na=(30, -60, 0), fa=(40, -50, 0), hair=(10, 6, 0)),
                 dict(lean=3, nl=(-5, 10, 10), fl=(10, 10, 10), na=(-100, -30, 0), fa=(-80, -30, 0), air=6, hair=(-12, -6, 0)),
                 dict(lean=6, nl=(-50, 85, -20), fl=(-10, 50, 10), na=(-70, -40, 0), fa=(20, -40, 0), air=30, hair=(-20, -8, 0)),
                 dict(lean=8, nl=(-45, 95, -25), fl=(-25, 80, -10), na=(-60, -45, 0), fa=(-20, -45, 0), air=50, hair=(10, 4, 0)),
                 dict(lean=4, nl=(-30, 55, -10), fl=(5, 45, 5), na=(-85, -25, 0), fa=(-60, -25, 0), air=40, hair=(34, 14, 0)),
                 dict(lean=0, nl=(-20, 25, 0), fl=(10, 20, 5), na=(-95, -15, 0), fa=(-80, -15, 0), air=45, hair=(40, 16, 0))],
                [0, .2, .4, .6, .8, 1], n["jump"])
    P += sample([dict(lean=0, na=(2, -4, 0), fa=(-2, -4, 0)),
                 dict(lean=-6, na=(30, -75, 0), fa=(-20, -60, 0), nl=(-4, 6, -2), fl=(4, 4, 0), hair=(10, 4, 0)),
                 dict(lean=-8, na=(45, -105, 0), fa=(-30, -75, 0), nl=(-6, 8, -2), fl=(8, 4, 0), hair=(18, 6, 0)),
                 dict(lean=8, na=(-60, -40, 0), fa=(10, -70, 0), nl=(-14, 16, -2), fl=(12, 4, -4), hair=(8, 3, 0)),
                 dict(lean=14, na=(-90, -3, 5), fa=(28, -88, 0), nl=(-18, 20, -2), fl=(16, 4, -6), hair=(-18, -8, 0)),
                 dict(lean=10, na=(-80, -10, 0), fa=(22, -80, 0), nl=(-15, 17, -2), fl=(13, 4, -5), hair=(-10, -4, 0)),
                 dict(lean=0, na=(2, -4, 0), fa=(-2, -4, 0), hair=(10, 4, 0))],
                [0, .16, .3, .42, .55, .72, 1], n["attack_punch"])
    P += sample([dict(lean=0), dict(lean=25, nl=(-35, 50, -15), fl=(-12, 45, -10), na=(-35, -10, 0), fa=(5, -15, 0), hair=(-15, -5, 0)),
                 dict(lean=50, nl=(-68, 102, -35), fl=(-20, 95, -20), na=(-66, -15, 0), fa=(10, -30, 0), hair=(-32, -10, 0)),
                 dict(lean=50, nl=(-68, 102, -35), fl=(-20, 95, -20), na=(-68, -12, 0), fa=(10, -30, 0), hair=(-30, -10, 0)),
                 dict(lean=25, nl=(-35, 50, -15), fl=(-12, 45, -10), na=(-35, -10, 0), fa=(5, -15, 0), hair=(0, 0, 0)),
                 dict(lean=0)], [0, .2, .42, .62, .82, 1], n["pickup"])
    assert len(P) == sum(n.values())
    return P

if __name__ == "__main__":
    name = sys.argv[1]; c = load_cfg(name); out = HERE.parent/"assets"/"sprites"; out.mkdir(parents=True, exist_ok=True)
    P = poses(); anchors = None
    for tag, o in {"base": {"file": c["base"], "dy": 0}, **c["outfits"]}.items():
        L = make_layers(c, o["file"], o["dy"])
        sheet = Image.new("RGBA", (CELL[0]*COLS, CELL[1]*((len(P)+COLS-1)//COLS))); anc = []
        for i, q in enumerate(P):
            cell, h = frame(c, L, q); sheet.paste(cell, (i % COLS*CELL[0], i//COLS*CELL[1])); anc.append(h)
        sheet.save(out/f"{name}_{tag}.png"); anchors = anchors or anc; print(tag, len(P))
    (out/f"{name}_anchors.json").write_text(json.dumps(anchors))
