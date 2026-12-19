#!/usr/bin/env python3
"""Generate clean, Skia-compatible Lottie v5.7 vector animations for GrabLingo AR HUD."""
import json
from pathlib import Path

ASSETS = Path(__file__).resolve().parent.parent / "agent" / "assets"


def make_bar_layer(idx, x, color_rgb, min_h, max_h, phase_frame):
    # Animated vertical soundwave pill bar using scale Y keyframes
    f1 = phase_frame
    f2 = phase_frame + 15
    f3 = phase_frame + 30
    return {
        "ddd": 0,
        "ind": idx,
        "ty": 4,
        "nm": f"bar_{idx}",
        "sr": 1,
        "ks": {
            "o": {"a": 0, "k": 100},
            "r": {"a": 0, "k": 0},
            "p": {"a": 0, "k": [x, 40, 0]},
            "a": {"a": 0, "k": [0, 0, 0]},
            "s": {
                "a": 1,
                "k": [
                    {"i": {"x": [0.42, 0.42, 0.42], "y": [1, 1, 1]}, "o": {"x": [0.58, 0.58, 0.58], "y": [0, 0, 0]}, "t": 0, "s": [100, min_h, 100]},
                    {"i": {"x": [0.42, 0.42, 0.42], "y": [1, 1, 1]}, "o": {"x": [0.58, 0.58, 0.58], "y": [0, 0, 0]}, "t": f1, "s": [100, max_h, 100]},
                    {"i": {"x": [0.42, 0.42, 0.42], "y": [1, 1, 1]}, "o": {"x": [0.58, 0.58, 0.58], "y": [0, 0, 0]}, "t": f2, "s": [100, min_h, 100]},
                    {"i": {"x": [0.42, 0.42, 0.42], "y": [1, 1, 1]}, "o": {"x": [0.58, 0.58, 0.58], "y": [0, 0, 0]}, "t": f3, "s": [100, max_h, 100]},
                    {"t": 60, "s": [100, min_h, 100]},
                ],
            },
        },
        "ao": 0,
        "shapes": [
            {
                "ty": "gr",
                "it": [
                    {
                        "ty": "rc",
                        "d": 1,
                        "s": {"a": 0, "k": [10, 48]},
                        "p": {"a": 0, "k": [0, 0]},
                        "r": {"a": 0, "k": 5},
                        "nm": "Rect",
                    },
                    {
                        "ty": "fl",
                        "c": {"a": 0, "k": [color_rgb[0], color_rgb[1], color_rgb[2], 1]},
                        "o": {"a": 0, "k": 100},
                        "r": 1,
                        "nm": "Fill",
                    },
                    {
                        "ty": "tr",
                        "p": {"a": 0, "k": [0, 0]},
                        "a": {"a": 0, "k": [0, 0]},
                        "s": {"a": 0, "k": [100, 100]},
                        "r": {"a": 0, "k": 0},
                        "o": {"a": 0, "k": 100},
                    },
                ],
                "nm": "Pill",
            }
        ],
        "ip": 0,
        "op": 60,
        "st": 0,
        "bm": 0,
    }


def build_wave_lottie():
    emerald = [0.345, 0.800, 0.008]   # #58CC02
    cyan = [0.110, 0.690, 0.965]      # #1CB0F6
    gold = [1.000, 0.784, 0.000]      # #FFC800
    specs = [
        (1, 24, cyan, 32, 85, 8),
        (2, 46, emerald, 45, 100, 14),
        (3, 68, gold, 35, 95, 4),
        (4, 90, emerald, 50, 100, 18),
        (5, 112, cyan, 30, 82, 10),
    ]
    return {
        "v": "5.7.4",
        "fr": 30,
        "ip": 0,
        "op": 60,
        "w": 136,
        "h": 80,
        "nm": "GrabLingoWave",
        "ddd": 0,
        "assets": [],
        "layers": [make_bar_layer(*s) for s in specs],
    }


def make_orbit_dot(idx, cx, cy, radius, color_rgb, delay):
    t1 = delay
    t2 = delay + 20
    t3 = min(60, delay + 40)
    return {
        "ddd": 0,
        "ind": idx,
        "ty": 4,
        "nm": f"spark_{idx}",
        "sr": 1,
        "ks": {
            "o": {
                "a": 1,
                "k": [
                    {"t": 0, "s": [25]},
                    {"t": t1, "s": [100]},
                    {"t": t2, "s": [35]},
                    {"t": t3, "s": [95]},
                    {"t": 60, "s": [25]},
                ],
            },
            "r": {"a": 0, "k": 0},
            "p": {
                "a": 1,
                "k": [
                    {"t": 0, "s": [cx, cy, 0]},
                    {"t": 30, "s": [cx, cy - 8, 0]},
                    {"t": 60, "s": [cx, cy, 0]},
                ],
            },
            "a": {"a": 0, "k": [0, 0, 0]},
            "s": {
                "a": 1,
                "k": [
                    {"t": 0, "s": [65, 65, 100]},
                    {"t": t1, "s": [125, 125, 100]},
                    {"t": t2, "s": [75, 75, 100]},
                    {"t": 60, "s": [65, 65, 100]},
                ],
            },
        },
        "ao": 0,
        "shapes": [
            {
                "ty": "gr",
                "it": [
                    {
                        "ty": "el",
                        "d": 1,
                        "s": {"a": 0, "k": [radius * 2, radius * 2]},
                        "p": {"a": 0, "k": [0, 0]},
                        "nm": "Circle",
                    },
                    {
                        "ty": "fl",
                        "c": {"a": 0, "k": [color_rgb[0], color_rgb[1], color_rgb[2], 1]},
                        "o": {"a": 0, "k": 100},
                        "r": 1,
                        "nm": "Fill",
                    },
                    {
                        "ty": "tr",
                        "p": {"a": 0, "k": [0, 0]},
                        "a": {"a": 0, "k": [0, 0]},
                        "s": {"a": 0, "k": [100, 100]},
                        "r": {"a": 0, "k": 0},
                        "o": {"a": 0, "k": 100},
                    },
                ],
                "nm": "SparkleDot",
            }
        ],
        "ip": 0,
        "op": 60,
        "st": 0,
        "bm": 0,
    }


def build_sparkle_lottie():
    emerald = [0.345, 0.800, 0.008]
    cyan = [0.110, 0.690, 0.965]
    gold = [1.000, 0.784, 0.000]
    layers = [
        make_orbit_dot(1, 24, 34, 6, gold, 6),
        make_orbit_dot(2, 60, 20, 8, cyan, 14),
        make_orbit_dot(3, 100, 26, 5, emerald, 22),
        make_orbit_dot(4, 132, 38, 7, gold, 10),
    ]
    return {
        "v": "5.7.4",
        "fr": 30,
        "ip": 0,
        "op": 60,
        "w": 156,
        "h": 56,
        "nm": "GrabLingoSparkle",
        "ddd": 0,
        "assets": [],
        "layers": layers,
    }


def main():
    ASSETS.mkdir(parents=True, exist_ok=True)
    (ASSETS / "wave.json").write_text(json.dumps(build_wave_lottie(), separators=(",", ":")), encoding="utf-8")
    (ASSETS / "sparkle.json").write_text(json.dumps(build_sparkle_lottie(), separators=(",", ":")), encoding="utf-8")
    print("Generated wave.json and sparkle.json in", ASSETS)


if __name__ == "__main__":
    main()
