#!/usr/bin/env python3
"""GIF-to-Game конвейер для Godot 4 (Pillow, NEAREST, удаление фона без ореолов, debug_preview.png)."""
import argparse, json, sys
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
MAP_PATH = Path(__file__).resolve().parent / "animation_map.json"
RAW_DIR = ROOT / "raw_gifs"
OUT_DIR = ROOT / "assets" / "outfits"


def is_bg(r: int, g: int, b: int, a: int, tol: int) -> bool:
    return a < 16 or ((r + g + b) // 3 >= 255 - tol and max(r, g, b) - min(r, g, b) <= 22)


def remove_bg(im: Image.Image, tol: int) -> Image.Image:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    vis = [[False] * w for _ in range(h)]
    q = deque()

    def push(x: int, y: int) -> None:
        if 0 <= x < w and 0 <= y < h and not vis[y][x] and is_bg(*px[x, y], tol):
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
    inner_tol = max(12, tol - 4)
    for sy in range(h):
        for sx in range(w):
            if seen[sy][sx] or px[sx, sy][3] == 0 or not is_bg(*px[sx, sy], inner_tol):
                continue
            comp = []
            dq = deque([(sx, sy)])
            seen[sy][sx] = True
            while dq:
                cx, cy = dq.popleft()
                comp.append((cx, cy))
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and px[nx, ny][3] > 0 and is_bg(*px[nx, ny], inner_tol):
                        seen[ny][nx] = True
                        dq.append((nx, ny))
            if len(comp) >= 16:
                for cx, cy in comp:
                    px[cx, cy] = (0, 0, 0, 0)

    for _ in range(2):
        kill = []
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                if any(px[nx, ny][3] == 0 for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))):
                    if (r + g + b) // 3 >= 175 and max(r, g, b) - min(r, g, b) <= 32:
                        kill.append((x, y))
        for x, y in kill:
            px[x, y] = (0, 0, 0, 0)
    return rgba


def scale_indices(start: int, end: int, expected: int, actual: int) -> list[int]:
    if actual <= 0:
        return []
    if actual == expected:
        return list(range(start, end + 1))
    s = max(0, min(actual - 1, round(start * actual / expected)))
    e = max(s, min(actual - 1, round((end + 1) * actual / expected) - 1))
    return list(range(s, e + 1))


def align_pack(frames: list[Image.Image], cw: int, ch: int, foot_margin: int) -> list[Image.Image]:
    mw = max(1, max((f.getbbox()[2] - f.getbbox()[0]) for f in frames if f.getbbox()))
    mh = max(1, max((f.getbbox()[3] - f.getbbox()[1]) for f in frames if f.getbbox()))
    sc = min(1.0, (cw - 6) / mw, (ch - foot_margin - 4) / mh)
    out = []
    for f in frames:
        c = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        bb = f.getbbox()
        if bb:
            crop = f.crop(bb)
            nw, nh = max(1, round(crop.width * sc)), max(1, round(crop.height * sc))
            crop = crop.resize((nw, nh), Image.Resampling.NEAREST)
            c.paste(crop, ((cw - nw) // 2, ch - foot_margin - nh), crop)
        out.append(c)
    return out


def make_preview(anims: dict[str, list[Image.Image]], cw: int, ch: int, fm: int, path: Path) -> None:
    if not anims:
        return
    cols, rows = max(len(v) for v in anims.values()), len(anims)
    lw, pad, hh = 120, 4, 22
    prev = Image.new("RGBA", (lw + cols * (cw + pad) + pad, hh + rows * (ch + pad) + pad), (28, 30, 38, 255))
    d = ImageDraw.Draw(prev)
    d.text((8, 4), f"DEBUG PREVIEW  {cw}x{ch}  floor_y={ch - fm}", fill=(220, 225, 240))
    for r, (name, frs) in enumerate(anims.items()):
        ry = hh + r * (ch + pad) + pad
        d.text((8, ry + ch // 2 - 6), f"{name} ({len(frs)})", fill=(255, 215, 110))
        for c, fr in enumerate(frs):
            rx = lw + c * (cw + pad) + pad
            for ty in range(0, ch, 16):
                for tx in range(0, cw, 16):
                    col = (62, 66, 78, 255) if ((tx // 16 + ty // 16) % 2 == 0) else (48, 52, 62, 255)
                    d.rectangle([rx + tx, ry + ty, rx + min(tx + 16, cw) - 1, ry + min(ty + 16, ch) - 1], fill=col)
            d.line([rx + cw // 2, ry, rx + cw // 2, ry + ch - 1], fill=(80, 140, 255, 160))
            prev.alpha_composite(fr, (rx, ry))
            d.line([rx, ry + ch - fm, rx + cw - 1, ry + ch - fm], fill=(255, 90, 90, 220))
            d.text((rx + 3, ry + 2), str(c), fill=(240, 240, 240))
    prev.save(path, "PNG")


def process_outfit(odir: Path, cfg: dict, out_root: Path) -> None:
    cw, ch = cfg["cell_size"]
    fm, tol = cfg.get("foot_margin", 4), cfg.get("bg_tolerance", 46)
    dst = out_root / odir.name
    dst.mkdir(parents=True, exist_ok=True)
    sliced, meta = {}, {"outfit": odir.name, "cell_size": [cw, ch], "foot_margin": fm, "animations": {}}
    for gname, pcfg in cfg["packs"].items():
        gp = odir / gname
        if not gp.exists():
            continue
        with Image.open(gp) as gif:
            raw = []
            for i in range(getattr(gif, "n_frames", 1)):
                gif.seek(i)
                raw.append(remove_bg(gif.copy(), tol))
        aligned = align_pack(raw, cw, ch, fm)
        for aname, acfg in pcfg["animations"].items():
            idxs = scale_indices(acfg["range"][0], acfg["range"][1], pcfg["expected_frames"], len(aligned))
            frs = [aligned[i] for i in idxs]
            sheet = Image.new("RGBA", (cw * len(frs), ch), (0, 0, 0, 0))
            for i, fr in enumerate(frs):
                sheet.paste(fr, (i * cw, 0), fr)
            sheet.save(dst / f"{aname}.png", "PNG")
            sliced[aname] = frs
            meta["animations"][aname] = {"file": f"{aname}.png", "frames": len(frs), "fps": acfg["fps"], "loop": acfg["loop"]}
    if sliced:
        (dst / "meta.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
        make_preview(sliced, cw, ch, fm, dst / "debug_preview.png")
        print(f"[OK] {odir.name}: {len(sliced)} анимаций -> {dst}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--outfit")
    ap.add_argument("--raw-dir", type=Path, default=RAW_DIR)
    ap.add_argument("--out-dir", type=Path, default=OUT_DIR)
    ap.add_argument("--map", type=Path, default=MAP_PATH)
    args = ap.parse_args()
    cfg = json.loads(args.map.read_text(encoding="utf-8"))
    if not args.raw_dir.exists():
        print(f"[INFO] {args.raw_dir} не найдена.")
        return 0
    targets = [args.raw_dir / args.outfit] if args.outfit else sorted(p for p in args.raw_dir.iterdir() if p.is_dir())
    for d in targets:
        if d.is_dir():
            process_outfit(d, cfg, args.out_dir)
    return 0


if __name__ == "__main__":
    sys.exit(main())
