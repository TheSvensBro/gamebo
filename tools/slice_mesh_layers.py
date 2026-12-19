#!/usr/bin/env python3
"""Пакетный парсер двойных листов (side/back) в 4 чистых слоя под 16-костный меш Godot 4."""
import argparse, json, sys
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = ROOT / "raw_sheets"
CHAR_OUT = ROOT / "assets" / "sprites" / "characters" / "female"
OUTFIT_OUT = ROOT / "assets" / "sprites" / "outfits"
CANVAS = 256
FOOT_PAD = 6

LAYERS = {
    "side": {
        "hair_back": [(72, 8), (124, 8), (126, 40), (114, 72), (108, 98), (72, 98)],
        "arm_front": [(119, 73), (129, 75), (124, 108), (120, 152), (104, 152), (108, 106)],
        "arm_back": [(160, 103), (174, 103), (180, 148), (165, 152), (158, 122)],
    },
    "back": {
        "hair_back": [(110, 28), (146, 28), (146, 112), (110, 112)],
        "arm_back": [(82, 8), (109, 8), (110, 56), (116, 76), (106, 86), (82, 70)],
        "arm_front": [(147, 8), (174, 8), (174, 70), (150, 86), (140, 76), (146, 56)],
    },
}

PIVOTS = {
    "side": {
        "Hip": [132, 134], "Chest": [136, 98], "Head": [136, 62], "HairBack": [122, 34],
        "UpperArmFront": [122, 78], "ForearmFront": [116, 108], "HandFront": [114, 140],
        "UpperArmBack": [156, 100], "ForearmBack": [164, 120], "HandBack": [170, 140],
        "ThighFront": [122, 144], "ShinFront": [118, 186], "FootFront": [110, 240],
        "ThighBack": [146, 144], "ShinBack": [150, 186], "FootBack": [158, 240],
    },
    "back": {
        "Hip": [128, 134], "Chest": [128, 98], "Head": [128, 56], "HairBack": [128, 36],
        "UpperArmFront": [146, 76], "ForearmFront": [162, 56], "HandFront": [156, 28],
        "UpperArmBack": [110, 76], "ForearmBack": [94, 56], "HandBack": [100, 28],
        "ThighFront": [142, 146], "ShinFront": [144, 190], "FootFront": [148, 240],
        "ThighBack": [114, 146], "ShinBack": [112, 190], "FootBack": [108, 240],
    },
}


def _is_bg(r: int, g: int, b: int, a: int, tol: int = 30) -> bool:
    return a < 16 or ((r + g + b) // 3 >= 255 - tol and max(r, g, b) - min(r, g, b) <= 22)


def _is_hair_tone(r: int, g: int, b: int, a: int) -> bool:
    # Отличает тёмно-рыжие/каштановые волосы от персиковой кожи (для back-хвоста)
    return a > 16 and r < 185 and (r - g) > 15 and g < 110


def remove_bg(im: Image.Image, tol: int = 30) -> Image.Image:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    vis = [[False] * w for _ in range(h)]
    q = deque()

    def push(x: int, y: int) -> None:
        if 0 <= x < w and 0 <= y < h and not vis[y][x] and _is_bg(*px[x, y], tol):
            vis[y][x] = True
            q.append((x, y))

    for x in range(w):
        push(x, 0)
        push(x, h - 1)
    for y in range(h):
        push(0, y)
        push(w - 1, y)
    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        push(x + 1, y)
        push(x - 1, y)
        push(x, y + 1)
        push(x, y - 1)

    seen = [[False] * w for _ in range(h)]
    for sy in range(h):
        for sx in range(w):
            if seen[sy][sx] or px[sx, sy][3] == 0 or not _is_bg(*px[sx, sy], 22):
                continue
            comp = []
            dq = deque([(sx, sy)])
            seen[sy][sx] = True
            while dq:
                cx, cy = dq.popleft()
                comp.append((cx, cy))
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and px[nx, ny][3] > 0 and _is_bg(*px[nx, ny], 22):
                        seen[ny][nx] = True
                        dq.append((nx, ny))
            if len(comp) >= 20:
                for cx, cy in comp:
                    px[cx, cy] = (0, 0, 0, 0)
    return rgba


def split_and_norm(sheet_path: Path) -> dict[str, Image.Image]:
    src = Image.open(sheet_path).convert("RGBA")
    w, h = src.size
    out = {}
    for view, box in (("side", (0, 0, w // 2, h)), ("back", (w // 2, 0, w, h))):
        clean = remove_bg(src.crop(box))
        bb = clean.getbbox()
        canvas = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
        if bb:
            crop = clean.crop(bb)
            cw, ch = crop.size
            sc = min((CANVAS - 16) / cw, (CANVAS - FOOT_PAD - 12) / ch)
            nw, nh = max(1, round(cw * sc)), max(1, round(ch * sc))
            crop = crop.resize((nw, nh), Image.Resampling.NEAREST)
            canvas.paste(crop, ((CANVAS - nw) // 2, CANVAS - FOOT_PAD - nh), crop)
        out[view] = canvas
    return out


def poly_mask(poly: list[tuple[int, int]]) -> Image.Image:
    m = Image.new("L", (CANVAS, CANVAS), 0)
    ImageDraw.Draw(m).polygon(poly, fill=255)
    return m


def inpaint_under_arms(body: Image.Image, removed_mask: Image.Image) -> Image.Image:
    px = body.load()
    mp = removed_mask.load()
    for _ in range(5):
        fills = []
        for y in range(2, CANVAS - 2):
            for x in range(2, CANVAS - 2):
                if mp[x, y] == 0 or px[x, y][3] > 0:
                    continue
                samples = [px[nx, ny] for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)) if px[nx, ny][3] > 128]
                if len(samples) >= 2:
                    fills.append((x, y, tuple(sum(c[i] for c in samples) // len(samples) for i in range(3)) + (255,)))
        for x, y, col in fills:
            px[x, y] = col
    return body


def slice_view(im: Image.Image, view: str, fill_body: bool = True) -> dict[str, Image.Image]:
    layers: dict[str, Image.Image] = {}
    taken = Image.new("L", (CANVAS, CANVAS), 0)
    ip = im.load()
    tp = taken.load()
    for lname in ("hair_back", "arm_back", "arm_front"):
        m = poly_mask(LAYERS[view][lname])
        mp = m.load()
        layer = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
        lp = layer.load()
        for y in range(CANVAS):
            for x in range(CANVAS):
                if mp[x, y] == 0:
                    continue
                if view == "back" and lname == "hair_back" and fill_body:
                    if not _is_hair_tone(*ip[x, y]):
                        continue
                lp[x, y] = ip[x, y]
                if ip[x, y][3] > 0:
                    tp[x, y] = 255
        layers[lname] = layer

    keep = Image.eval(taken, lambda v: 0 if v > 0 else 255)
    body = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    body.paste(im, (0, 0), keep)
    if fill_body:
        body = inpaint_under_arms(body, taken)
    layers["body_and_legs"] = body
    return layers


def pixel_diff(outfit_im: Image.Image, base_im: Image.Image, thresh: int = 24) -> Image.Image:
    out = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    op, bp, dp = outfit_im.load(), base_im.load(), out.load()
    for y in range(CANVAS):
        for x in range(CANVAS):
            r, g, b, a = op[x, y]
            if a < 16:
                continue
            br, bg, bb, ba = bp[x, y]
            if ba < 16 or abs(r - br) + abs(g - bg) + abs(b - bb) > thresh:
                dp[x, y] = (r, g, b, a)
    return out


def save_debug_preview(all_layers: dict[str, dict[str, Image.Image]], out_path: Path) -> None:
    order = ("hair_back", "arm_back", "body_and_legs", "arm_front")
    prev = Image.new("RGBA", (5 * CANVAS + 60, 2 * CANVAS + 60), (26, 29, 36, 255))
    d = ImageDraw.Draw(prev)
    for ri, view in enumerate(("side", "back")):
        ry = 30 + ri * (CANVAS + 20)
        d.text((8, ry - 18), f"{view.upper()}: hair_back | arm_back | body_and_legs | arm_front | COMPOSITE", fill=(255, 215, 110))
        comp = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
        for ci, lname in enumerate(order):
            rx = 10 + ci * (CANVAS + 10)
            prev.alpha_composite(all_layers[view][lname], (rx, ry))
            comp.alpha_composite(all_layers[view][lname])
        prev.alpha_composite(comp, (10 + 4 * (CANVAS + 10), ry))
    prev.save(out_path, "PNG")


def save_layers(layers: dict[str, dict[str, Image.Image]], dst: Path) -> None:
    for view, ldict in layers.items():
        vd = dst / view
        vd.mkdir(parents=True, exist_ok=True)
        for lname, im in ldict.items():
            im.save(vd / f"{lname}.png", "PNG")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--batch", action="store_true")
    ap.add_argument("--raw-dir", type=Path, default=RAW_DIR)
    ap.add_argument("--base", type=Path, default=RAW_DIR / "female_base.png")
    args = ap.parse_args()
    if not args.base.exists():
        print(f"[INFO] Базовый лист не найден: {args.base}")
        return 0
    base_views = split_and_norm(args.base)
    base_layers = {v: slice_view(base_views[v], v, fill_body=True) for v in ("side", "back")}
    save_layers(base_layers, CHAR_OUT)
    rig = {"canvas": [CANVAS, CANVAS], "feet": [CANVAS // 2, CANVAS - FOOT_PAD], "pivots": PIVOTS}
    (CHAR_OUT / "rig.json").write_text(json.dumps(rig, indent=2), encoding="utf-8")
    save_debug_preview(base_layers, CHAR_OUT / "debug_layers.png")
    print(f"[OK] База -> {CHAR_OUT}")
    if args.batch and args.raw_dir.exists():
        for f in sorted(args.raw_dir.iterdir()):
            if f.suffix.lower() not in (".png", ".jpg", ".jpeg", ".webp") or f.resolve() == args.base.resolve():
                continue
            dst = OUTFIT_OUT / f.stem
            if dst.exists() and (dst / "side" / "body_and_legs.png").exists():
                print(f"[SKIP] {f.stem}")
                continue
            ov = split_and_norm(f)
            save_layers({v: slice_view(pixel_diff(ov[v], base_views[v]), v, fill_body=False) for v in ("side", "back")}, dst)
            print(f"[OK] Костюм {f.stem}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
