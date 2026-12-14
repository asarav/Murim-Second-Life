"""Single source of truth for the Ink and Ember palette.

Every generated pixel must come from this table. Tools and tests both read it,
so an off-palette colour fails the asset check instead of slipping into the art.
"""

from __future__ import annotations

PALETTE: dict[str, str] = {
    "ink": "#0b0f14",
    "ink_soft": "#161d26",
    "ink_edge": "#222c38",
    "paper": "#efe3c8",
    "paper_high": "#f7efdc",
    "paper_mid": "#d8c7a2",
    "paper_low": "#b9a67f",
    "jade": "#4f7d5a",
    "jade_high": "#6e9c72",
    "jade_low": "#35583f",
    "moss": "#3f5a3a",
    "moss_high": "#557244",
    "moss_low": "#2c3f2a",
    "pine": "#24352b",
    "pine_low": "#182520",
    "rice": "#e6d59b",
    "rice_high": "#f3e6bb",
    "rice_low": "#c3ad72",
    "clay": "#a9744a",
    "clay_high": "#c08d5c",
    "clay_low": "#7c4f33",
    "wood": "#6b4a33",
    "wood_high": "#8a6344",
    "wood_low": "#4a3021",
    "wood_dark": "#33231a",
    "lantern": "#f2b45c",
    "lantern_high": "#ffd68f",
    "ember": "#d9773a",
    "cinnabar": "#b23a34",
    "cinnabar_high": "#d05248",
    "cinnabar_low": "#82211f",
    "steel": "#8b9aa8",
    "steel_high": "#b3c0cb",
    "steel_low": "#5d6b78",
    "skin": "#e8bf95",
    "skin_high": "#f6d6b2",
    "skin_low": "#c99a74",
    "cloth_blue": "#3b5470",
    "cloth_blue_high": "#55708f",
    "cloth_blue_low": "#27394d",
    "cloth_red": "#8e3a34",
    "cloth_red_high": "#a9554d",
    "water": "#3f6f86",
    "water_high": "#5f93a8",
    "water_low": "#2a4d60",
    "stone": "#7b7f83",
    "stone_high": "#9aa0a4",
    "stone_low": "#565b5f",
    "leaf": "#3e6b45",
    "leaf_high": "#5b8a55",
    "leaf_low": "#274a30",
    "gold": "#d9a33c",
    "sky_dusk": "#7c8bb0",
    "white": "#f7f3ea",
    "blossom": "#e8a2ab",
    "blossom_high": "#f8cdd2",
    "blossom_low": "#c07a85",
    "roof": "#5a6a76",
    "roof_high": "#8091a0",
    "roof_low": "#414f5a",
    "jade_bright": "#77a878",
}


def rgb(name: str) -> tuple[int, int, int]:
    value = PALETTE[name].lstrip("#")
    return int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16)


def rgba(name: str, alpha: int = 255) -> tuple[int, int, int, int]:
    red, green, blue = rgb(name)
    return red, green, blue, alpha


def allowed_colors() -> set[tuple[int, int, int]]:
    return {rgb(name) for name in PALETTE}


def _hex(value: tuple[int, int, int]) -> str:
    return "#%02x%02x%02x" % tuple(int(round(channel)) for channel in value)


def _mix(a: tuple[int, int, int], b: tuple[int, int, int],
         t: float) -> tuple[int, int, int]:
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def _clamp(value: tuple[int, int, int]) -> tuple[int, int, int]:
    return tuple(max(0, min(255, channel)) for channel in value)


def _ramp(family: str, low: str, mid: str, high: str, steps: int = 10) -> None:
    """Ten values from shadow to highlight, hue-shifted the way painted light
    behaves: shadows lean blue-violet, highlights lean warm gold. No grey."""
    lo, mi, hi = rgb(low), rgb(mid), rgb(high)
    for index in range(steps):
        t = index / (steps - 1)
        if t <= 0.5:
            base = _mix(lo, mi, t * 2.0)
            cool = (1.0 - t * 2.0)
            shift = (-4.0 * cool, -7.0 * cool, 20.0 * cool)
        else:
            base = _mix(mi, hi, (t - 0.5) * 2.0)
            warm = (t - 0.5) * 2.0
            shift = (18.0 * warm, 11.0 * warm, -9.0 * warm)
        PALETTE[f"{family}_{index}"] = _hex(_clamp(tuple(
            base[i] + shift[i] for i in range(3))))


RAMPS = {
    "skin": ("skin_low", "skin", "skin_high"),
    "ink": ("ink", "ink_edge", "steel_low"),
    "water": ("water_low", "water", "water_high"),
    "paper": ("paper_low", "paper", "paper_high"),
    "clay": ("clay_low", "clay", "clay_high"),
    "rice": ("rice_low", "rice", "rice_high"),
    "stone": ("stone_low", "stone", "stone_high"),
    "jade": ("jade_low", "jade", "jade_high"),
    "cinnabar": ("cinnabar_low", "cinnabar", "cinnabar_high"),
    "gold": ("clay_low", "gold", "lantern_high"),
    "wood": ("wood_dark", "wood", "wood_high"),
    "steel": ("steel_low", "steel", "steel_high"),
    "leaf": ("leaf_low", "leaf", "leaf_high"),
    "sky": ("ink_soft", "sky_dusk", "paper_high"),
    "ember": ("cinnabar_low", "ember", "lantern_high"),
    "moss": ("moss_low", "moss", "moss_high"),
    "roof": ("roof_low", "roof", "roof_high"),
    "blossom": ("blossom_low", "blossom", "blossom_high"),
    "lantern": ("clay_low", "lantern", "lantern_high"),
    "pine": ("pine_low", "pine", "moss_low"),
}

for _family, (_low, _mid, _high) in RAMPS.items():
    _ramp(_family, _low, _mid, _high)


def ramp(family: str) -> list[str]:
    return [f"{family}_{index}" for index in range(10)]


PALETTE_VERSION = 4
