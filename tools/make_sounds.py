#!/usr/bin/env python3
"""Generate Duolingo-style mono 22.05 kHz PCM WAV feedback sounds under agent/assets/."""

from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path
from typing import Iterable, Tuple

RATE = 22050
ASSETS = Path(__file__).resolve().parents[1] / "agent" / "assets"


def tone_segment(
    frequency: float,
    duration_ms: float,
    peak: float = 0.75,
    decay: float = 14.0,
) -> list[float]:
    frames = int(RATE * duration_ms / 1000.0)
    attack = max(1, int(RATE * 0.005))
    release = max(1, int(RATE * 0.015))
    samples: list[float] = []
    for i in range(frames):
        t = i / RATE
        env = math.exp(-t * decay)
        if i < attack:
            env *= i / attack
        if i > frames - release:
            env *= max(0.0, (frames - i) / release)
        val = peak * env * (
            0.82 * math.sin(2.0 * math.pi * frequency * t)
            + 0.18 * math.sin(4.0 * math.pi * frequency * t)
        )
        samples.append(val)
    return samples


def pack_pcm(samples: Iterable[float]) -> bytes:
    return b"".join(
        struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767))
        for s in samples
    )


def build_sequence(notes: list[Tuple[float, float, float]]) -> bytes:
    out: list[float] = []
    for freq, dur_ms, peak in notes:
        if freq <= 0:
            out.extend([0.0] * int(RATE * dur_ms / 1000.0))
        else:
            out.extend(tone_segment(freq, dur_ms, peak=peak))
    return pack_pcm(out)


def build_shutter() -> bytes:
    rng = random.Random(42)
    frames = int(RATE * 24 / 1000.0)
    samples: list[float] = []
    for i in range(frames):
        t = i / RATE
        env = math.exp(-t * 140.0)
        click = 0.65 * math.sin(2.0 * math.pi * 1650.0 * t) + 0.35 * (rng.random() * 2.0 - 1.0)
        samples.append(0.75 * env * click)
    return pack_pcm(samples)


def write_wav(path: Path, data: bytes) -> None:
    with wave.open(str(path), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes(data)


def main() -> None:
    ASSETS.mkdir(parents=True, exist_ok=True)
    files = {
        # Crisp C5 -> E5 success chime
        "ding.wav": build_sequence([(523.25, 95, 0.72), (659.25, 175, 0.85)]),
        # Celebratory C5 -> E5 -> G5 -> C6 combo arpeggio
        "combo.wav": build_sequence([
            (523.25, 70, 0.68),
            (659.25, 70, 0.72),
            (783.99, 75, 0.78),
            (1046.50, 210, 0.88),
        ]),
        # Gentle double pulse for partial credit
        "partial.wav": build_sequence([(659.25, 85, 0.65), (0, 35, 0.0), (659.25, 110, 0.65)]),
        # Soft low two-note error cue
        "wrong.wav": build_sequence([(293.66, 110, 0.65), (220.00, 180, 0.62)]),
        # Tactile camera shutter snap
        "snap.wav": build_shutter(),
    }
    for name, data in files.items():
        target = ASSETS / name
        write_wav(target, data)
        print(f"{name}: {target.stat().st_size} bytes")


if __name__ == "__main__":
    main()
