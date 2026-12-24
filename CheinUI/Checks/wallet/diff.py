#!/usr/bin/env python3
"""逐图逐像素比两个目录里的 PNG。用法：diff.py <改前目录> <改后目录> [对照图目录，默认 <改后目录>-diff]
退出 0：全一样。1：有不同、尺寸不同、少图。2：没有图可比、用法不对。
对照图从左到右：改前｜改后｜差处放大（不同的像素是品红，其余是压暗的改后图）。"""
import sys
from pathlib import Path
from PIL import Image, ImageChops


def differ(a, b):
    """每个像素四个通道里差得最多的那个。"""
    bands = ImageChops.difference(a, b).split()
    most = bands[0]
    for band in bands[1:]:
        most = ImageChops.lighter(most, band)
    return most


def side_by_side(a, b, most, box, path):
    w, h = a.size
    gap = 20
    pad = 12
    crop = (max(0, box[0] - pad), max(0, box[1] - pad), min(w, box[2] + pad), min(h, box[3] + pad))
    marked = Image.blend(b.convert("RGB"), Image.new("RGB", b.size), 0.6)
    marked.paste((255, 0, 255), mask=most.point(lambda v: 255 if v else 0))
    part = marked.crop(crop)
    k = min(w / part.width, h / part.height)
    part = part.resize((max(1, int(part.width * k)), max(1, int(part.height * k))), Image.NEAREST)
    sheet = Image.new("RGB", (w * 3 + gap * 2, h), (90, 90, 90))
    for i, picture in enumerate((a.convert("RGB"), b.convert("RGB"), part)):
        sheet.paste(picture, (i * (w + gap), 0))
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(path)


def main(args):
    if len(args) not in (2, 3) or not all(Path(p).is_dir() for p in args[:2]):
        print(__doc__)
        return 2
    before, after = Path(args[0]), Path(args[1])
    out = Path(args[2]) if len(args) == 3 else after.resolve().with_name(after.resolve().name + "-diff")
    if out.resolve() in (before.resolve(), after.resolve()):
        print("对照图不能放进改前或改后的目录")
        return 2
    names = sorted({p.name for d in (before, after) for p in d.glob("*.png")})
    if not names:
        print("两个目录里都没有 PNG，什么都没比")
        return 2
    bad = 0
    for name in names:
        lost = [side for side, d in (("改前", before), ("改后", after)) if not (d / name).is_file()]
        if lost:
            bad += 1
            print(f"不同  {name}  {lost[0]}没有这张")
            continue
        a, b = (Image.open(d / name).convert("RGBA") for d in (before, after))
        size = f"{a.width}×{a.height}"
        if a.size != b.size:
            bad += 1
            print(f"不同  {name}  尺寸不同：改前 {size}，改后 {b.width}×{b.height}")
            continue
        most = differ(a, b)
        box = most.getbbox()
        if box is None:
            print(f"一样  {name}  {size}  差 0 个像素，最大差 0")
            continue
        bad += 1
        count = a.width * a.height - most.histogram()[0]
        side_by_side(a, b, most, box, out / name)
        print(f"不同  {name}  {size}  差 {count} 个像素，最大差 {most.getextrema()[1]}/255，"
              f"在 x {box[0]}–{box[2] - 1}、y {box[1]}–{box[3] - 1}（像素）  对照图 {out / name}")
    print(f"合计 {len(names)} 张，{bad} 张不同")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
