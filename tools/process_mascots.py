#!/usr/bin/env python3
"""Crop, remove #000000 background to true alpha RGBA PNG, and optimize GrabLingo mascot sprites."""
import os
from pathlib import Path
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = Path(os.environ.get("GRABLINGO_RAW_MASCOT_DIR", str(ROOT / "artifacts" / "raw_mascots")))
ASSETS = ROOT / "agent" / "assets"
ICON_OUT = ROOT / "artifacts" / "icon" / "grablingo-512.png"

SOURCES = {
    "mascot-home.png": RAW_DIR / "mascot_greeting_1797599778796.jpg",
    "mascot-speak.png": RAW_DIR / "mascot_speaking_1797599802288.jpg",
    "mascot-peek.png": RAW_DIR / "mascot_curious_ar_1797599780283.jpg",
    "mascot-cheer.png": RAW_DIR / "mascot_victory_jump_1797599807967.jpg",
    "mascot-ouch.png": RAW_DIR / "owl_mascot_heartbroken_1797599781269.jpg",
    "mascot-trophy.png": RAW_DIR / "owl_mascot_champion_1797599798912.jpg",
}


def knockout_black_to_rgba(img: Image.Image) -> Image.Image:
    rgb = img.convert("RGB")
    w, h = rgb.size
    px = rgb.load()

    # Build alpha mask: pure black outside character becomes transparent;
    # keep dark pupils inside character opaque by flood-filling from image borders!
    bg_mask = Image.new("L", (w, h), 255)
    mpx = bg_mask.load()

    from collections import deque
    visited = bytearray(w * h)
    q = deque()

    def is_bg(r, g, b):
        return max(r, g, b) < 42

    for x in range(w):
        for y in (0, h - 1):
            idx = y * w + x
            if not visited[idx] and is_bg(*px[x, y]):
                visited[idx] = 1
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            idx = y * w + x
            if not visited[idx] and is_bg(*px[x, y]):
                visited[idx] = 1
                q.append((x, y))

    while q:
        cx, cy = q.popleft()
        r, g, b = px[cx, cy]
        mx = max(r, g, b)
        if mx <= 24:
            mpx[cx, cy] = 0
        else:
            # Soft edge ramp 24..42 -> 0..255
            mpx[cx, cy] = int((mx - 24) * 255 / 18)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                nidx = ny * w + nx
                if not visited[nidx] and is_bg(*px[nx, ny]):
                    visited[nidx] = 1
                    q.append((nx, ny))

    # Slight 0.6px blur on alpha edge for silky silhouette
    smooth_alpha = bg_mask.filter(ImageFilter.GaussianBlur(radius=0.6))
    rgba = rgb.convert("RGBA")
    rgba.putalpha(smooth_alpha)
    return rgba


def fit_square(rgba: Image.Image, target_size: int = 220, fill_ratio: float = 0.88) -> Image.Image:
    bbox = rgba.getbbox()
    if bbox:
        rgba = rgba.crop(bbox)
    cw, ch = rgba.size
    scale = (target_size * fill_ratio) / max(cw, ch)
    nw, nh = max(1, round(cw * scale)), max(1, round(ch * scale))
    resized = rgba.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (target_size, target_size), (0, 0, 0, 0))
    ox = (target_size - nw) // 2
    oy = (target_size - nh) // 2
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def main():
    ASSETS.mkdir(parents=True, exist_ok=True)
    total_kb = 0.0
    home_hi = None
    for out_name, src_path in SOURCES.items():
        raw = Image.open(src_path)
        rgba = knockout_black_to_rgba(raw)
        if out_name == "mascot-home.png":
            home_hi = rgba
        sprite = fit_square(rgba, target_size=200, fill_ratio=0.90)
        # Quantize RGBA to 96 colors for super lightweight .aix bundle (~14-20 KB each) while staying razor sharp
        quantized = sprite.quantize(colors=96, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE)
        out_path = ASSETS / out_name
        quantized.save(out_path, format="PNG", optimize=True)
        kb = out_path.stat().st_size / 1024
        total_kb += kb
        print(f"Saved {out_name}: {kb:.1f} KB")

    if home_hi is not None:
        ICON_OUT.parent.mkdir(parents=True, exist_ok=True)
        icon_bg = Image.new("RGBA", (512, 512), (10, 22, 14, 255))
        mascot_512 = fit_square(home_hi, target_size=512, fill_ratio=0.84)
        icon_bg.alpha_composite(mascot_512)
        icon_bg.convert("RGB").save(ICON_OUT, format="PNG", optimize=True)
        print(f"Updated 512x512 store icon: {ICON_OUT} ({ICON_OUT.stat().st_size / 1024:.1f} KB)")

    print(f"Total mascot sprite bundle size: {total_kb:.1f} KB")


if __name__ == "__main__":
    main()
