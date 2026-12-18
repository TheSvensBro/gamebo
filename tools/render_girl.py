#!/usr/bin/env python3
"""Запекает кадры девушки: цельные конечности гнутся по костям (без швов).
python tools/render_girl.py  ->  assets/sprites/girl_base.png, girl_tactical.png"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from slice_character import remove_background
from slice_female import POLY

HERE = Path(__file__).resolve().parent
S = 1/3                      # рабочий масштаб отрисовки
W, H = 1150, 1650; OX, OY = 63, 80
CELL = (260, 300); COLS = 8; K = 256/1456   # высота героини в кадре 256 px
GROUND = 1468
CHAIN = {"near_arm": [(485,400),(430,625),(420,775)], "far_arm": [(670,400),(615,625),(605,775)],
         "near_leg": [(545,730),(500,1050),(425,1370)], "far_leg": [(645,735),(662,1050),(668,1370)]}

def mask(size, *polys):
    m = Image.new("L", size); d = ImageDraw.Draw(m)
    for p in polys: d.polygon(p, fill=255)
    return np.array(m) > 0

def capsule(a, b, r, col, size):
    im = Image.new("RGBA", size); d = ImageDraw.Draw(im)
    d.line([a, b], fill=col, width=2*r)
    for x, y in (a, b): d.ellipse([x-r, y-r, x+r, y+r], fill=col)
    return im

def shade(img):      # дальняя рука = цельная копия ближней, темнее и правее
    a = np.array(img); a[..., :3] = (a[..., :3]*0.72).astype(np.uint8)
    out = Image.new("RGBA", img.size); out.paste(Image.fromarray(a), (185, 0)); return out

def layers(name, dy):
    img = remove_background(Image.open(HERE/name), 238, True)
    full = Image.new("RGBA", img.size); full.paste(img, (0, dy))
    a = np.array(full); size = full.size
    def color(x, y):
        for r in (8, 20, 40, 80):
            p = a[y-r:y+r, x-r:x+r].reshape(-1, 4); p = p[(p[:,3] > 0) & (p[:,:3].sum(1) > 90)]
            if len(p): return tuple(int(v) for v in np.median(p, 0)[:3]) + (255,)
        return (60, 30, 30, 255)
    def part(m, under=()):
        out = Image.new("RGBA", size)
        for c in under: out.alpha_composite(capsule(*c, size))
        cut = a.copy(); cut[~m, 3] = 0
        out.alpha_composite(Image.fromarray(cut))
        return out
    arm = mask(size, POLY["UpperArmFront"], POLY["ForearmFront"], POLY["HandFront"])
    farm = mask(size, POLY["UpperArmBack"], POLY["ForearmBack"], POLY["HandBack"])
    hair = mask(size, POLY["HairBack"])
    nleg = mask(size, POLY["ThighFront"], POLY["ShinFront"], POLY["FootFront"])
    fleg = mask(size, POLY["ThighBack"], POLY["ShinBack"], POLY["FootBack"])
    body = mask(size, [(0,0),(1023,0),(1023,740),(720,740),(690,805),(610,840),(500,820),(440,740),(0,700)]) & ~arm & ~farm & ~hair
    return {
        "far_arm": shade(part(arm)),
        "far_leg": part(fleg, [((640,720),(660,900),62,color(670,880))]),
        "near_leg": part(nleg, [((560,720),(535,860),70,color(540,900))]),
        "body": part(body, [((545,420),(560,600),38,color(575,450)), ((520,660),(520,760),38,color(590,720))]),
        "hair": part(hair), "near_arm": part(arm, [((490,400),(470,470),34,color(465,450))]),
    }

def rot(deg, c):
    t = np.radians(deg); co, si = np.cos(t), np.sin(t)
    m = np.array([[co,-si,0],[si,co,0],[0,0,1.0]])
    m[:2,2] = np.array(c) - m[:2,:2] @ np.array(c)
    return m

def smooth(y, at, w=55):
    t = np.clip((y - at + w) / (2*w), 0, 1); return t*t*(3-2*t)

def skin_limb(joints, angles):
    mats, m = [], np.eye(3)
    for j, a in zip(joints, angles):
        m = m @ rot(a, j); mats.append(m)
    def f(p):
        h = np.c_[p, np.ones(len(p))]; out = h @ mats[0].T
        for i in (1, 2):
            w = smooth(p[:,1], joints[i][1], 55 if i == 1 else 30)[:,None]
            out = out*(1-w) + (h @ mats[i].T)*w
        return out[:,:2]
    return f

def warp(img, f, canvas):
    """Сетка 24 px: вершины двигаются костями, треугольники перерисовываются."""
    box = img.getbbox(); step = 24
    xs = np.arange(box[0]-step, box[2]+2*step, step); ys = np.arange(box[1]-step, box[3]+2*step, step)
    src = np.array([(x, y) for y in ys for x in xs], float)
    dst = (f(src) + (OX, OY)) * S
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
                b = np.linalg.solve(T, np.stack([gx.ravel()-d[0,0], gy.ravel()-d[0,1]]))
                inside = (b[0] >= -0.01) & (b[1] >= -0.01) & (b.sum(0) <= 1.01)
                p = s[0] + b[:,inside].T @ np.array([s[1]-s[0], s[2]-s[0]])
                p = np.clip(p.astype(int), 0, [tex.shape[1]-1, tex.shape[0]-1])
                c = tex[p[:,1], p[:,0]]; keep = c[:,3] > 127
                out[gy.ravel()[inside].astype(int)[keep], gx.ravel()[inside].astype(int)[keep]] = c[keep]
    return out

def frame(L, q):
    g = q.get
    lean, hips = g("lean", 0), np.array([g("dx", 0), g("dy", 0)], float)
    torso = rot(lean, (590,700))
    def upper(p):
        h = np.c_[p, np.ones(len(p))]; w = smooth(p[:,1], 660, 60)[:,None]
        return (h @ torso.T)[:,:2]*(1-w) + p*w
    def arm(name, ang):
        sk = skin_limb(CHAIN[name], ang); sh = np.array(CHAIN[name][0], float)
        move = (torso @ [*sh, 1])[:2] - sh
        return lambda p: sk(p) + move
    fs = {"far_arm": arm("far_arm", (g("fa", (0,0,0))[0]-13,)+tuple(g("fa", (0,0,0))[1:])), "near_arm": arm("near_arm", g("na", (0,0,0))),
          "far_leg": skin_limb(CHAIN["far_leg"], g("fl", (0,0,0))), "near_leg": skin_limb(CHAIN["near_leg"], g("nl", (0,0,0))),
          "body": upper, "hair": lambda p: upper(skin_limb([(465,110),(380,260),(300,400)], g("hair", (0,0,0)))(p))}
    # ступни всегда на полу
    low = max(fs[n](np.array([[CHAIN[n][2][0], 1465.0]]))[0,1] for n in ("near_leg","far_leg"))
    ground = np.array([0, GROUND - low - g("air", 0)])
    canvas = np.zeros((int(H*S), int(W*S), 4), np.uint8); total = Image.fromarray(canvas)
    for n in ("far_arm","far_leg","near_leg","body","hair","near_arm"):
        total.alpha_composite(Image.fromarray(warp(L[n], lambda p, n=n: fs[n](p)+ground+hips, canvas)))
    small = total.resize((round(W*K), round(H*K)), Image.LANCZOS)
    cell = Image.new("RGBA", CELL)
    feet = ((590+OX)*K, (GROUND+OY)*K)
    cell.paste(small, (round(CELL[0]/2-feet[0]), round(CELL[1]-12-feet[1])))
    return cell

def poses():
    P = []
    for i in range(8):     # idle: дышит, ноги неподвижны
        s = np.sin(i/8*2*np.pi)
        P.append(dict(lean=0.7*s, na=(1.5*s,-1.5*s,0), fa=(-1.5*s,-1.5*s,0), hair=(1.5*np.sin(i/8*2*np.pi-1),2*s,0)))
    def leg(p):
        t = -27*np.cos(2*np.pi*p); k = 8+70*max(0,-np.sin(2*np.pi*p)); return (t, k, -0.3*k)
    for i in range(12):    # run
        p = i/12; c = np.cos(2*np.pi*p)
        P.append(dict(lean=10, nl=leg(p), fl=leg(p+0.5), na=(32*c,-55-12*c,0), fa=(-32*c,-55+12*c,0),
                      hair=(20+6*np.cos(4*np.pi*p),8,0), air=26*abs(np.sin(2*np.pi*p))))
    P += [dict(lean=8, nl=(-40,75,-20), fl=(-5,45,10), na=(-70,-35,0), fa=(30,-40,0), hair=(-8,-6,0)),
          dict(lean=5, nl=(-28,40,-5), fl=(8,30,10), na=(-45,-30,0), fa=(35,-30,0), hair=(28,14,0))]  # jump, fall
    for lean, na, fa, leg_n, leg_f in [(-5,(25,-70,0),(-20,-60,0),(-4,6,-2),(4,4,0)), (-7,(40,-100,0),(-30,-70,0),(-6,8,-2),(8,4,0)),
            (8,(-55,-40,0),(10,-70,0),(-14,16,-2),(12,4,-4)), (13,(-88,-3,5),(28,-85,0),(-18,20,-2),(16,4,-6)),
            (10,(-80,-10,0),(22,-80,0),(-15,17,-2),(13,4,-5)), (3,(-25,-45,0),(5,-30,0),(-5,6,0),(4,2,0))]:
        P.append(dict(lean=lean, na=na, fa=fa, nl=leg_n, fl=leg_f, hair=(lean,lean/2,0)))
    for a in (0.3, 0.65, 1, 1, 0.65, 0.3):   # pickup
        P.append(dict(lean=48*a, nl=(-65*a,100*a,-35*a), fl=(-20*a,95*a,-20*a), na=(-65*a,-15*a,0), fa=(10*a,-30*a,0), hair=(-30*a,-10*a,0)))
    return P

if __name__ == "__main__":
    out = HERE.parent/"assets"/"sprites"
    out.mkdir(parents=True, exist_ok=True)
    for tag, src, dy in (("base","female_base.png",0), ("tactical","female_tactical.png",-22)):
        L, P = layers(src, dy), poses()
        sheet = Image.new("RGBA", (CELL[0]*COLS, CELL[1]*((len(P)+COLS-1)//COLS)))
        for i, q in enumerate(P):
            sheet.paste(frame(L, q), (i % COLS*CELL[0], i//COLS*CELL[1]))
        sheet.save(out/f"girl_{tag}.png"); print(tag, len(P))
