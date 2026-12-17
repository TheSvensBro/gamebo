#!/usr/bin/env python3
"""Режет персонажа (вид СБОКУ, смотрит вправо, белый фон) на 16 слоёв.

Тело:   python tools/slice_character.py base female_base.png --name female
Костюм: python tools/slice_character.py outfit female_tactical.png --base female_base.png --name tactical

Все слои одного размера холста, pivot-точки лежат в rig.json.
--preview сохраняет картинку с рамками и суставами для проверки.
--config my.json переопределяет {"boxes": {...}, "pivots": {...}} (доли от рамки тела).
"""
import argparse
import json
from collections import deque
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
PAD = 24

# Порядок = порядок отрисовки (сзади вперёд)
PARTS = ["UpperArmBack", "ForearmBack", "HandBack", "ThighBack", "ShinBack", "FootBack",
         "HairBack", "Hips", "Torso", "ThighFront", "ShinFront", "FootFront", "Head",
         "UpperArmFront", "ForearmFront", "HandFront"]

# x0, y0, x1, y1 в долях рамки тела (края вынесены наружу, чтобы захватить одежду)
BOXES = {
    "HairBack": (-0.5, -0.2, 0.38, 0.45),
    "Head": (0.38, -0.2, 1.5, 0.21),
    "Torso": (-0.5, 0.21, 1.5, 0.42),
    "Hips": (-0.5, 0.42, 1.5, 0.52),
    "UpperArmFront": (0.30, 0.23, 0.70, 0.38),
    "ForearmFront": (0.30, 0.38, 0.70, 0.50),
    "HandFront": (0.30, 0.50, 0.70, 0.58),
    "ThighFront": (-0.5, 0.52, 1.5, 0.71),
    "ShinFront": (-0.5, 0.71, 1.5, 0.91),
    "FootFront": (-0.5, 0.91, 1.5, 1.2),
}
PIVOTS = {
    "Hips": (0.50, 0.47), "Torso": (0.50, 0.43), "Head": (0.52, 0.21), "HairBack": (0.42, 0.10),
    "UpperArmFront": (0.50, 0.25), "ForearmFront": (0.50, 0.38), "HandFront": (0.50, 0.50),
    "ThighFront": (0.50, 0.51), "ShinFront": (0.50, 0.71), "FootFront": (0.48, 0.91),
}


def remove_background(img, white, holes):
    """Убирает белый фон, связанный с краями (белое внутри фигуры остаётся)."""
    img = img.convert("RGBA")
    w, h = img.size
    px = img.load()

    def is_bg(x, y):
        r, g, b, a = px[x, y]
        return a < 128 or min(r, g, b) >= white

    seen = bytearray(w * h)

    def flood(sx, sy):
        queue, found = deque([(sx, sy)]), []
        seen[sy * w + sx] = 1
        while queue:
            x, y = queue.popleft()
            found.append((x, y))
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < w and 0 <= ny < h and not seen[ny * w + nx] and is_bg(nx, ny):
                    seen[ny * w + nx] = 1
                    queue.append((nx, ny))
        return found

    erase = []
    border = [(x, y) for x in range(w) for y in (0, h - 1)]
    border += [(x, y) for y in range(h) for x in (0, w - 1)]
    for x, y in border:
        if not seen[y * w + x] and is_bg(x, y):
            erase += flood(x, y)
    if holes:  # замкнутые белые «дырки» между рукой и телом
        for y in range(h):
            for x in range(w):
                if not seen[y * w + x] and is_bg(x, y):
                    region = flood(x, y)
                    if len(region) > w * h * 0.001:
                        erase += region
    for x, y in erase:
        px[x, y] = (0, 0, 0, 0)
    img.putalpha(img.getchannel("A").point(lambda a: 255 if a >= 128 else 0))
    return img


def load_clean(path, args):
    img = remove_background(Image.open(path), args.white, args.holes)
    if not img.getbbox():
        raise SystemExit(f"{path}: после удаления фона ничего не осталось")
    return img


def place(img, box, scale, canvas, offset=(0, 0)):
    """Вырезает box, масштабирует NEAREST и кладёт по центру низа холста."""
    crop = img.crop(box)
    size = (max(1, round(crop.width * scale)), max(1, round(crop.height * scale)))
    crop = crop.resize(size, Image.NEAREST)
    out = Image.new("RGBA", canvas)
    out.paste(crop, ((canvas[0] - size[0]) // 2 + offset[0], canvas[1] - PAD - size[1] + offset[1]))
    return out


def part_mask(part, boxes, body, canvas, overlap):
    key = part if part in boxes else part.replace("Back", "Front")
    x0, y0, x1, y1 = boxes[key]
    bx, by, bw, bh = body
    mask = Image.new("L", canvas)
    ImageDraw.Draw(mask).rectangle(
        [bx + x0 * bw, by + y0 * bh, bx + x1 * bw - 1, by + y1 * bh - 1], fill=255)
    return mask.filter(ImageFilter.MaxFilter(overlap * 2 + 1))


def cut(img, mask, darken):
    out = img.copy()
    out.putalpha(ImageChops.multiply(img.getchannel("A"), mask))
    if darken:
        r, g, b, a = out.split()
        out = Image.merge("RGBA", [c.point(lambda v: int(v * 0.7)) for c in (r, g, b)] + [a])
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("mode", choices=["base", "outfit"])
    ap.add_argument("image")
    ap.add_argument("--base", help="базовое тело (режим outfit)")
    ap.add_argument("--name", required=True, help="имя папки: female, tactical ...")
    ap.add_argument("--height", type=int, default=128, help="высота тела в пикселях")
    ap.add_argument("--overlap", type=int, default=4, help="расширение рамок; 3-4 = стык 6-8 px")
    ap.add_argument("--white", type=int, default=238)
    ap.add_argument("--tolerance", type=int, default=40, help="порог отличия одежды от тела")
    ap.add_argument("--dx", type=int, default=0)
    ap.add_argument("--dy", type=int, default=0)
    ap.add_argument("--holes", action="store_true")
    ap.add_argument("--preview", action="store_true")
    ap.add_argument("--config")
    ap.add_argument("--out", help="другая папка вывода")
    args = ap.parse_args()

    boxes, pivots = dict(BOXES), dict(PIVOTS)
    if args.config:
        cfg = json.loads(Path(args.config).read_text(encoding="utf-8"))
        boxes.update(cfg.get("boxes", {}))
        pivots.update(cfg.get("pivots", {}))

    base_path = args.image if args.mode == "base" else args.base
    if not base_path:
        ap.error("для режима outfit нужен --base")
    base_src = load_clean(base_path, args)
    bbox = base_src.getbbox()
    scale = args.height / (bbox[3] - bbox[1])
    bw, bh = round((bbox[2] - bbox[0]) * scale), args.height
    canvas = (bw + PAD * 2 + args.height // 2, bh + PAD * 2)
    body = ((canvas[0] - bw) // 2, canvas[1] - PAD - bh, bw, bh)
    base = place(base_src, bbox, scale, canvas)

    source = base
    if args.mode == "outfit":
        dressed_src = load_clean(args.image, args)
        if dressed_src.size == base_src.size:  # та же сетка пикселей: общий кадр
            margin = round(PAD / scale)
            wide = (bbox[0] - margin, bbox[1] - margin, bbox[2] + margin, bbox[3] + margin)
            crop = dressed_src.crop(wide)
            crop = crop.resize((round(crop.width * scale), round(crop.height * scale)), Image.NEAREST)
            dressed = Image.new("RGBA", canvas)
            dressed.paste(crop, (body[0] - PAD + args.dx, body[1] - PAD + args.dy))
        else:  # разные размеры: выравниваем по низу и центру
            print("Внимание: размеры картинок разные, выравниваю по ногам")
            dressed = place(dressed_src, dressed_src.getbbox(), scale, canvas, (args.dx, args.dy))
        r, g, b = ImageChops.difference(dressed.convert("RGB"), base.convert("RGB")).split()
        differs = ImageChops.lighter(ImageChops.lighter(r, g), b).point(
            lambda v: 255 if v > args.tolerance else 0)
        differs = ImageChops.lighter(differs, ImageChops.invert(base.getchannel("A")))
        differs = differs.filter(ImageFilter.MedianFilter(3))
        source = dressed.copy()
        source.putalpha(ImageChops.multiply(dressed.getchannel("A"), differs))

    sub = "characters" if args.mode == "base" else "outfits"
    out = Path(args.out) if args.out else ROOT / "assets" / "sprites" / sub / args.name
    out.mkdir(parents=True, exist_ok=True)
    for part in PARTS:
        mask = part_mask(part, boxes, body, canvas, args.overlap)
        cut(source, mask, part.endswith("Back") and part != "HairBack").save(out / f"{part}.png")

    def to_px(p):
        return [round(body[0] + p[0] * bw), round(body[1] + p[1] * bh)]

    points = {part: to_px(pivots[part if part in pivots else part.replace("Back", "Front")])
              for part in PARTS}
    if args.mode == "base":
        rig = {"canvas": list(canvas), "height": bh, "feet": to_px((0.5, 1.0)), "pivots": points}
        (out / "rig.json").write_text(json.dumps(rig, indent=1), encoding="utf-8")

    if args.preview:
        view = Image.new("RGBA", canvas, (60, 60, 70, 255))
        view.alpha_composite(base if args.mode == "base" else dressed)
        draw = ImageDraw.Draw(view)
        for key, (x0, y0, x1, y1) in boxes.items():
            draw.rectangle([body[0] + x0 * bw, body[1] + y0 * bh,
                            body[0] + x1 * bw, body[1] + y1 * bh], outline=(0, 255, 255, 255))
        for x, y in points.values():
            draw.ellipse([x - 1, y - 1, x + 1, y + 1], fill=(255, 0, 0, 255))
        view.resize((canvas[0] * 4, canvas[1] * 4), Image.NEAREST).save(
            ROOT / "tools" / f"preview_{args.name}.png")

    print(f"Готово: {len(PARTS)} слоёв -> {out}")


if __name__ == "__main__":
    main()
