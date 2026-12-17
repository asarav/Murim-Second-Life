"""Effect sheets: sparks, slash arcs, dust, embers, petals, glow, light."""

from __future__ import annotations

import math
import random

from .canvas import Canvas


def spark_frames() -> list[Canvas]:
    frames = []
    for index in range(6):
        c = Canvas(32, 32)
        progress = index / 5
        radius = 2 + int(progress * 10)
        alpha = 255
        for angle in range(0, 360, 30):
            rad = math.radians(angle)
            x = int(16 + math.cos(rad) * radius)
            y = int(16 + math.sin(rad) * radius * 0.7)
            length = max(1, int(6 * (1 - progress)))
            for step in range(length):
                px = int(x + math.cos(rad) * step)
                py = int(y + math.sin(rad) * step * 0.7)
                if 0 <= px < 32 and 0 <= py < 32:
                    tone = "lantern_high" if step == 0 else "lantern"
                    c.image.putpixel((px, py), (242, 180, 92, alpha))
        c.disc(16, 16, max(0, 4 - index), "white" if index < 2 else "lantern_high")
        frames.append(c)
    return frames


def slash_frames(flip: bool = False) -> list[Canvas]:
    frames = []
    for index in range(6):
        c = Canvas(48, 48)
        sweep = (index + 1) / 6
        for step in range(28):
            t = step / 27
            if t > sweep:
                continue
            x = int(6 + t * 36)
            y = int(38 - math.sin(t * math.pi) * 30)
            width = 3 if step > 20 else 2
            c.rect(x, y, x + width, y + 1, "rice")
            c.px(x, y + 2, "sky_dusk")
            if step % 5 == 0:
                c.px(x + 2, y - 1, "white")
        c.px(10, 40, "lantern_high")
        frames.append(c.flipped() if flip else c)
    return frames


def burst_frames() -> list[Canvas]:
    """Impact flash: a white core with gold rays flying outward and dying."""
    frames = []
    for index in range(6):
        c = Canvas(64, 64)
        progress = index / 5
        core = max(0, 7 - int(progress * 7))
        if core > 0:
            c.disc(32, 32, core, "lantern_high" if index < 2 else "lantern")
            if index < 2:
                c.disc(32, 32, max(0, core - 3), "white")
        ray = 26 * (1.0 - progress) + 4
        for spoke in range(8):
            angle = math.radians(spoke * 45 + progress * 20)
            length = int(ray if spoke % 2 == 0 else max(3, ray * 0.55))
            for step in range(length):
                px = int(round(32 + math.cos(angle) * (3 + step)))
                py = int(round(32 + math.sin(angle) * (3 + step)))
                if step < 2 and progress < 0.6:
                    c.px(px, py, "white")
                elif spoke % 2 == 0:
                    c.px(px, py, "lantern_high")
                else:
                    c.px(px, py, "lantern")
        frames.append(c)
    return frames


def ring_frames() -> list[Canvas]:
    """Expanding shockwave ring, tinted by the caller for the hit type."""
    frames = []
    for index in range(6):
        c = Canvas(64, 64)
        progress = index / 5
        radius = 7 + progress * 23
        thickness = 1.4 if progress > 0.5 else 2.2
        tone = "white" if progress < 0.4 else ("paper_low" if progress < 0.75 else "paper")
        for y in range(64):
            for x in range(64):
                distance = math.sqrt((x - 32) ** 2 + (y - 32) ** 2)
                if abs(distance - radius) <= thickness:
                    c.px(x, y, tone, int(255 * (1.0 - progress * 0.55)))
        frames.append(c)
    return frames


def dust_frames() -> list[Canvas]:
    frames = []
    for index in range(6):
        c = Canvas(16, 16)
        rng = random.Random(40 + index)
        for _ in range(5):
            x = rng.randrange(2, 14)
            y = rng.randrange(8, 14)
            c.disc(x, y, 1 + index // 3, "paper_low")
        frames.append(c)
    return frames


def ember_frames() -> list[Canvas]:
    frames = []
    for index in range(6):
        c = Canvas(16, 16)
        rng = random.Random(70 + index)
        for _ in range(6):
            x = rng.randrange(1, 15)
            y = rng.randrange(1, 15)
            c.px(x, y, "lantern")
            if rng.random() < 0.4:
                c.px(x, y + 1, "ember")
        frames.append(c)
    return frames


def footstep_frames() -> list[Canvas]:
    frames = []
    for index in range(6):
        c = Canvas(12, 12)
        rng = random.Random(320 + index)
        for _ in range(3):
            x = rng.randrange(1, 10)
            y = rng.randrange(6, 11)
            c.px(x, y, "paper_low")
            c.px(x + 1, y, "paper_mid")
        frames.append(c)
    return frames


def mote() -> Canvas:
    c = Canvas(4, 4)
    c.px(1, 1, "paper_high")
    c.px(2, 1, "paper_mid")
    c.px(1, 2, "paper_mid")
    c.px(2, 2, "paper_high")
    return c



def lily() -> Canvas:
    c = Canvas(16, 8)
    c.ellipse(1, 2, 14, 7, "leaf_low")
    c.ellipse(2, 3, 13, 6, "leaf")
    c.ellipse(8, 1, 14, 4, "leaf")
    c.px(4, 5, "jade_high")
    c.px(11, 4, "jade_high")
    c.px(8, 2, "blossom")
    c.px(9, 2, "blossom_high")
    c.px(8, 3, "blossom_low")
    return c



def petal_frames() -> list[Canvas]:
    frames = []
    for index in range(3):
        c = Canvas(8, 8)
        c.rect(2 + index % 2, 2, 4 + index % 2, 4, "cinnabar_high")
        c.px(3, 3, "rice")
        frames.append(c)
    return frames


def sparkle_frames() -> list[Canvas]:
    frames = []
    for index in range(4):
        c = Canvas(8, 8)
        arm = 1 + index
        c.hline(4 - arm, 4 + arm, 4, "lantern_high")
        c.vline(4, 4 - arm, 4 + arm, "lantern_high")
        c.px(4, 4, "white")
        frames.append(c)
    return frames


def glow(radius: int = 48) -> Canvas:
    c = Canvas(radius * 2, radius * 2)
    for y in range(radius * 2):
        for x in range(radius * 2):
            dx = (x - radius) / radius
            dy = (y - radius) / radius
            distance = math.sqrt(dx * dx + dy * dy)
            if distance < 1:
                alpha = int(150 * (1 - distance) ** 2)
                if alpha:
                    c.image.putpixel((x, y), (242, 180, 92, alpha))
    return c


def moon_pool() -> Canvas:
    c = Canvas(96, 48)
    for y in range(48):
        for x in range(96):
            dx = (x - 48) / 48
            dy = (y - 24) / 24
            distance = math.sqrt(dx * dx + dy * dy)
            if distance < 1:
                alpha = int(70 * (1 - distance))
                if alpha:
                    c.image.putpixel((x, y), (179, 192, 203, alpha))
    return c
