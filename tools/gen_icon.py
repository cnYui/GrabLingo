#!/usr/bin/env python3
"""Generate the 512x512 full-color GrabLingo (拿捏英语) agent icon."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parents[1] / "artifacts" / "icon"


def main() -> None:
    size = 512
    img = Image.new("RGBA", (size, size), (12, 22, 16, 255))
    d = ImageDraw.Draw(img)

    # Outer vibrant emerald rounded frame
    d.rounded_rectangle((16, 16, 495, 495), radius=104, fill=(14, 28, 20, 255), outline=(88, 204, 2, 255), width=16)

    # Subtle inner sky-blue radar ring
    d.ellipse((78, 78, 434, 434), outline=(28, 176, 246, 160), width=8)

    # Viewfinder corners (bright emerald green)
    c = (88, 204, 2, 255)
    w = 18
    L = 62
    for (x0, y0, dx, dy) in [
        (110, 110, 1, 1),
        (402, 110, -1, 1),
        (110, 402, 1, -1),
        (402, 402, -1, -1),
    ]:
        d.line([(x0, y0), (x0 + dx * L, y0)], fill=c, width=w)
        d.line([(x0, y0), (x0, y0 + dy * L)], fill=c, width=w)

    # Center amber gold badge circle
    d.ellipse((158, 158, 354, 354), fill=(255, 200, 0, 255), outline=(255, 244, 180, 255), width=8)

    # Bold "EN" glyph drawn crisply via vector strokes (no font dependency)
    ink = (18, 34, 22, 255)
    sw = 22
    # Letter 'E' (x: 192..242, y: 205..307)
    d.line([(198, 208), (198, 304)], fill=ink, width=sw)
    d.line([(192, 212), (246, 212)], fill=ink, width=18)
    d.line([(192, 256), (238, 256)], fill=ink, width=18)
    d.line([(192, 300), (246, 300)], fill=ink, width=18)
    # Letter 'N' (x: 266..318, y: 205..307)
    d.line([(268, 206), (268, 306)], fill=ink, width=20)
    d.line([(268, 208), (318, 304)], fill=ink, width=20)
    d.line([(318, 206), (318, 306)], fill=ink, width=20)

    # Top-right spark diamond (sky blue)
    d.polygon([(388, 108), (402, 134), (428, 148), (402, 162), (388, 188), (374, 162), (348, 148), (374, 134)], fill=(28, 176, 246, 255))

    OUT.mkdir(parents=True, exist_ok=True)
    out_path = OUT / "grablingo-512.png"
    img.convert("RGB").save(out_path)
    print(f"Wrote {out_path} ({out_path.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
