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


def _mix(target: list[float], source: list[float], offset: int) -> None:
    for index, value in enumerate(source):
        if 0 <= offset + index < len(target):
            target[offset + index] += value


def _pluck(freq: float, seconds: float, volume: float) -> list[float]:
    count = int(RATE * seconds)
    samples = []
    for index in range(count):
        t = index / RATE
        envelope = math.exp(-t * 3.6)
        samples.append((math.sin(2 * math.pi * freq * t) * 0.62
                        + math.sin(2 * math.pi * freq * 2 * t) * 0.22
                        + math.sin(2 * math.pi * freq * 3 * t) * 0.08)
                       * volume * envelope)
    return samples


def _pad(freq: float, seconds: float, volume: float) -> list[float]:
    count = int(RATE * seconds)
    samples = []
    for index in range(count):
        t = index / RATE
        rise = min(1.0, t / 0.7)
        samples.append((math.sin(2 * math.pi * freq * t)
                        + math.sin(2 * math.pi * freq * 1.003 * t)) * 0.5
                       * volume * rise)
    return samples


def _taiko(seconds: float, volume: float) -> list[float]:
    rng = random.Random(11)
    count = int(RATE * seconds)
    samples = []
    for index in range(count):
        t = index / RATE
        drop = math.sin(2 * math.pi * (120 - 70 * index / count) * t)
        skin = rng.uniform(-1, 1) * math.exp(-t * 30.0) * 0.25
        samples.append((drop * 0.8 + skin) * volume * math.exp(-t * 7.0))
    return samples


def _theme(bpm: float, beats: int, scale: tuple[float, ...], pattern: list[tuple],
           pads, bass, seed: int, drums: bool) -> list[float]:
    """One seamless loop: a pad bed, a pentatonic phrase and optional taiko."""
    beat = 60.0 / bpm
    duration = beats * beat
    total = [0.0] * int(RATE * (duration + beat))
    for freq in pads:
        _mix(total, _pad(freq, duration, 0.075), 0)
    for index in range(beats):
        if index % 2 == 0:
            _mix(total, _pluck(bass, beat * 1.9, 0.16), int(index * beat * RATE))
    for start, degree, length in pattern:
        _mix(total, _pluck(scale[degree % len(scale)], beat * length * 0.95, 0.22),
             int(start * beat * RATE))
    if drums:
        rng = random.Random(seed)
        for index in range(beats):
            if index % 2 == 1:
                _mix(total, _taiko(0.28, 0.20), int(index * beat * RATE))
            if index % 4 == 2:
                _mix(total, _taiko(0.22, 0.12), int((index + 0.5) * beat * RATE))
        for _ in range(beats):
            offset = rng.randrange(0, max(1, int(RATE * beat)))
            if rng.random() < 0.25:
                _mix(total, _taiko(0.12, 0.05), offset)
    # Fold the tail onto the head so the loop point is a real join, not a gap.
    head = int(RATE * duration)
    tail = total[head:]
    loop = total[:head]
    _mix(loop, tail, 0)
    return loop


def theme_village() -> list[float]:
    scale = (293.66, 349.23, 392.0, 440.0, 523.25, 587.33)
    pattern = [(0, 0, 2), (2, 2, 1), (3, 3, 1), (4, 4, 2), (6, 3, 1), (7, 2, 1),
               (8, 0, 2), (10, 2, 1), (11, 3, 1), (12, 5, 2), (14, 4, 1), (15, 3, 1)]
    return _theme(76.0, 16, scale, pattern, (146.83, 220.0), 146.83, 3, False)


def theme_inn() -> list[float]:
    scale = (174.61, 196.0, 220.0, 261.63, 293.66, 349.23)
    pattern = [(0, 0, 3), (3, 2, 1), (4, 3, 2), (6, 4, 2),
               (8, 3, 3), (11, 1, 1), (12, 0, 4)]
    return _theme(64.0, 16, scale, pattern, (87.31, 130.81), 87.31, 5, False)


def theme_battle() -> list[float]:
    scale = (220.0, 261.63, 293.66, 329.63, 392.0, 440.0)
    pattern = [(0, 0, 1), (1, 2, 1), (2, 3, 1), (3, 2, 1), (4, 4, 1), (5, 3, 1),
               (6, 2, 1), (7, 1, 1), (8, 0, 1), (9, 3, 1), (10, 4, 1), (11, 5, 1),
               (12, 4, 1), (13, 3, 1), (14, 2, 1), (15, 0, 1)]
    return _theme(132.0, 16, scale, pattern, (110.0, 164.81), 110.0, 7, True)


def theme_wilds() -> list[float]:
    scale = (196.0, 233.08, 261.63, 293.66, 329.63, 392.0)
    pattern = [(0, 0, 2), (2, 2, 2), (4, 1, 1), (5, 3, 1), (6, 4, 2),
               (8, 2, 1), (9, 1, 1), (10, 0, 2), (12, 3, 2), (14, 4, 1), (15, 2, 1)]
    return _theme(72.0, 16, scale, pattern, (98.0, 146.83), 98.0, 9, False)


def build_all(directory: Path) -> None:
    for name, samples in (
        ("footstep", footstep()), ("cloth", cloth()), ("hit", hit()),
        ("heavy_hit", heavy_hit()), ("whoosh", whoosh()), ("heal", heal()),
        ("click", click()), ("chime", chime()),
        ("theme_village", theme_village()), ("theme_inn", theme_inn()),
        ("theme_wilds", theme_wilds()), ("theme_battle", theme_battle()),
    ):
        _write(directory / f"{name}.wav", samples)
