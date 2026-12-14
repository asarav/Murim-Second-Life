"""Deterministic sound effects, written as small 16-bit mono WAV files."""

from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050


def _envelope(index: int, count: int, attack: float = 0.05, decay: float = 3.0) -> float:
    position = index / max(1, count - 1)
    if position < attack:
        return position / attack
    return math.exp(-(position - attack) * decay)


def _write(path: Path, samples: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    frames = bytearray()
    for value in samples:
        clipped = max(-1.0, min(1.0, value))
        frames.extend(struct.pack("<h", int(clipped * 32000)))
    with wave.open(str(path), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes(bytes(frames))


def _noise(count: int, rng: random.Random, tone: float = 0.0) -> list[float]:
    result = []
    previous = 0.0
    for _ in range(count):
        white = rng.uniform(-1, 1)
        previous = previous * 0.6 + white * 0.4
        result.append(previous * (1 - tone) + white * tone)
    return result


def footstep() -> list[float]:
    rng = random.Random(1)
    count = int(RATE * 0.11)
    noise = _noise(count, rng, 0.2)
    return [value * 0.35 * _envelope(i, count, 0.02, 8.0)
            for i, value in enumerate(noise)]


def cloth() -> list[float]:
    rng = random.Random(2)
    count = int(RATE * 0.18)
    noise = _noise(count, rng, 0.9)
    return [value * 0.18 * math.sin(i / count * math.pi)
            for i, value in enumerate(noise)]


def hit() -> list[float]:
    count = int(RATE * 0.16)
    samples = []
    for index in range(count):
        t = index / RATE
        body = math.sin(2 * math.pi * (140 - 60 * index / count) * t)
        samples.append(body * 0.5 * _envelope(index, count, 0.01, 9.0))
    return samples


def heavy_hit() -> list[float]:
    count = int(RATE * 0.32)
    samples = []
    for index in range(count):
        t = index / RATE
        body = math.sin(2 * math.pi * (90 - 40 * index / count) * t)
        samples.append(body * 0.65 * _envelope(index, count, 0.01, 6.0))
    return samples


def whoosh() -> list[float]:
    rng = random.Random(5)
    count = int(RATE * 0.26)
    noise = _noise(count, rng, 0.7)
    samples = []
    for index, value in enumerate(noise):
        sweep = math.sin(2 * math.pi * (500 + 900 * index / count) * index / RATE) * 0.2
        samples.append((value * 0.4 + sweep) * math.sin(index / count * math.pi))
    return samples


def heal() -> list[float]:
    notes = (523.25, 659.25, 783.99)
    count = int(RATE * 0.5)
    samples = []
    for index in range(count):
        position = index / count
        note = notes[min(2, int(position * 3))]
        samples.append(math.sin(2 * math.pi * note * index / RATE) * 0.22
                       * _envelope(index, count, 0.05, 3.0))
    return samples


def click() -> list[float]:
    count = int(RATE * 0.05)
    samples = []
    for index in range(count):
        samples.append(math.sin(2 * math.pi * 1200 * index / RATE) * 0.25
                       * _envelope(index, count, 0.02, 20.0))
    return samples


def chime() -> list[float]:
    count = int(RATE * 0.6)
    samples = []
    for index in range(count):
        position = index / count
        note = (659.25, 783.99, 1046.5)[min(2, int(position * 3))]
        samples.append(math.sin(2 * math.pi * note * index / RATE) * 0.20
                       * math.sin(position * math.pi))
    return samples


def build_all(directory: Path) -> None:
    for name, samples in (
        ("footstep", footstep()), ("cloth", cloth()), ("hit", hit()),
        ("heavy_hit", heavy_hit()), ("whoosh", whoosh()), ("heal", heal()),
        ("click", click()), ("chime", chime()),
    ):
        _write(directory / f"{name}.wav", samples)
