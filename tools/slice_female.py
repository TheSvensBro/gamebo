#!/usr/bin/env python3
"""Нарезка девушки по многоугольникам (координаты исходной картинки 1024x1536).
Запуск из корня проекта: python tools/slice_female.py"""
import json, argparse
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter
from slice_character import remove_background, PARTS

HERE = Path(__file__).resolve().parent
SPR = HERE.parent / "assets" / "sprites"
FRAME = (100, -40, 940, 1540)          # общий кадр
FEET = (590, 1468)
SCALE = 128 / 1456
def P(s): return [tuple(map(int, p.split(","))) for p in s.split()]
POLY = {
 "HairBack": P("170,0 495,0 495,110 445,170 440,350 475,385 385,525 170,525"),
 "Head": P("490,60 760,60 760,345 600,352 520,345 468,300 438,200 438,110"),
 "Torso": P("500,325 650,330 775,440 775,575 690,585 700,675 490,665 520,560 535,450 500,380"),
 "Hips": P("480,640 700,635 725,720 695,800 610,835 480,825 450,720"),
 "UpperArmFront": P("420,365 515,345 558,430 535,530 495,635 368,635 385,500"),
 "ForearmFront": P("368,615 498,615 468,740 470,775 372,775 370,690"),
 "HandFront": P("362,755 478,755 485,865 362,865"),
 "UpperArmBack": P("690,560 740,550 752,655 690,665"),
 "ForearmBack": P("685,650 750,642 785,752 722,762 695,700"),
 "HandBack": P("722,742 795,742 815,865 730,865"),
 "ThighFront": P("440,740 485,720 605,795 625,860 585,975 548,1060 425,1060 428,870"),
 "ShinFront": P("398,1040 550,1040 505,1150 468,1280 462,1345 345,1345 348,1180"),
 "FootFront": P("330,1320 480,1320 515,1420 515,1510 295,1510"),
 "ThighBack": P("600,800 700,690 752,760 748,880 718,1060 602,1060 595,900"),
 "ShinBack": P("578,1040 718,1040 730,1180 722,1340 615,1340 580,1160"),
 "FootBack": P("612,1320 745,1320 865,1430 865,1510 612,1510"),
}
PIVOT = {"Hips":(590,730),"Torso":(590,650),"Head":(580,340),"HairBack":(465,110),
 "UpperArmFront":(485,400),"ForearmFront":(430,625),"HandFront":(420,775),
 "UpperArmBack":(712,565),"ForearmBack":(715,652),"HandBack":(755,755),
 "ThighFront":(545,760),"ShinFront":(480,1050),"FootFront":(410,1335),
 "ThighBack":(650,770),"ShinBack":(655,1050),"FootBack":(665,1335)}

def pt(p): return (round((p[0]-FRAME[0])*SCALE), round((p[1]-FRAME[1])*SCALE))

def run(src, out, dy):
    args = argparse.Namespace(white=238, holes=True)
    img = remove_background(Image.open(HERE / src), args.white, args.holes)
    full = Image.new("RGBA", img.size); full.paste(img, (0, dy))
    size = (round((FRAME[2]-FRAME[0])*SCALE), round((FRAME[3]-FRAME[1])*SCALE))
    small = full.crop(FRAME).resize(size, Image.NEAREST)
    out.mkdir(parents=True, exist_ok=True)
    for part in PARTS:
        m = Image.new("L", size); ImageDraw.Draw(m).polygon([pt(p) for p in POLY[part]], fill=255)
        cut = small.copy()
        cut.putalpha(ImageChops.multiply(small.getchannel("A"), m.filter(ImageFilter.MaxFilter(7))))
        cut.save(out / f"{part}.png")
    return size

if __name__ == "__main__":
    size = run("female_base.png", SPR/"characters"/"female", 0)
    run("female_tactical.png", SPR/"outfits"/"tactical", -22)   # подошвы ботинок ниже босых ног
    rig = {"canvas": size, "height": 128, "feet": pt(FEET), "pivots": {k: pt(v) for k, v in PIVOT.items()}}
    (SPR/"characters"/"female"/"rig.json").write_text(json.dumps(rig, indent=1))
    print("OK", size)
