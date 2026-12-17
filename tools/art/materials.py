"""Deterministic specular maps and shininess profiles derived from generated art.

Each opaque pixel is classified by its exact Ink and Ember palette family and
modulated by luminance, so shiny materials (steel, gold, lantern glass, water)
reflect much more light than matte materials (cloth, skin, wood, paper, leaf).
The maps reuse only the source pixel positions and rebuild byte-for-byte.
"""

from __future__ import annotations

import numpy as np
from PIL import Image

from .canvas import Canvas
from .palette import PALETTE

# Base reflection strength and tint per palette family. The alpha/luminance of
# the source pixel scales the result, so outlines and deep folds stay dull.
FAMILY_SPECS: dict[str, tuple[float, tuple[float, float, float]]] = {
    "steel": (0.98, (0.86, 0.94, 1.00)),
    "gold": (0.98, (1.00, 0.86, 0.52)),
    "lantern": (0.92, (1.00, 0.82, 0.48)),
    "water": (0.94, (0.62, 0.88, 1.00)),
    "jade": (0.42, (0.68, 1.00, 0.78)),
    "cinnabar": (0.36, (1.00, 0.68, 0.62)),
    "clay": (0.34, (1.00, 0.84, 0.68)),
    "roof": (0.32, (0.84, 0.90, 1.00)),
    "ember": (0.30, (1.00, 0.72, 0.42)),
    "stone": (0.28, (0.94, 0.92, 0.90)),
    "wood": (0.14, (0.96, 0.86, 0.74)),
    "rice": (0.12, (1.00, 0.95, 0.82)),
    "cloth_blue": (0.12, (0.78, 0.88, 1.00)),
    "cloth_red": (0.12, (1.00, 0.78, 0.74)),
    "skin": (0.10, (1.00, 0.92, 0.84)),
    "paper": (0.10, (1.00, 0.95, 0.86)),
    "blossom": (0.10, (1.00, 0.86, 0.90)),
    "leaf": (0.10, (0.82, 1.00, 0.80)),
    "moss": (0.09, (0.84, 1.00, 0.84)),
    "pine": (0.08, (0.80, 0.96, 0.84)),
    "sky": (0.02, (0.86, 0.92, 1.00)),
    "ink": (0.02, (0.90, 0.92, 1.00)),
}

FAMILY_PREFIXES = (
    "cloth_blue", "cloth_red", "steel", "gold", "lantern", "water",
    "stone", "roof", "clay", "jade", "cinnabar", "ember", "skin", "wood",
    "paper", "rice", "leaf", "moss", "pine", "blossom", "sky", "ink",
)

PROFILE_SHININESS: dict[str, float] = {
    "water": 64.0,
    "metal": 56.0,
    "polished": 40.0,
    "mixed": 32.0,
    "satin": 20.0,
    "cloth_skin": 12.0,
    "matte": 8.0,
}

POLISHED_PROPS = {
    "forge", "alchemy_table", "pot", "lantern_post", "stone_lantern",
    "bucket", "well",
}

_SPEC_BY_RGB: dict[tuple[int, int, int], np.ndarray] = {}
_PACKED_INDEX: np.ndarray | None = None
_SPEC_TABLE: np.ndarray | None = None
_FAMILY_PREFIXES = tuple(sorted(FAMILY_PREFIXES, key=len, reverse=True))


def _family_for(name: str) -> str:
    if name == "white":
        return "paper"
    for prefix in _FAMILY_PREFIXES:
        if name == prefix or name.startswith(prefix + "_"):
            return prefix
    raise ValueError(
        f"Palette colour '{name}' has no specular family; add it to materials.py")


def _build_lookup() -> None:
    global _PACKED_INDEX, _SPEC_TABLE
    if _SPEC_BY_RGB and _PACKED_INDEX is not None and _SPEC_TABLE is not None:
        return
    rows = [np.zeros(3, dtype=np.float32)]
    packed_index = np.zeros(1 << 24, dtype=np.uint16)
    for index, (name, value) in enumerate(PALETTE.items(), start=1):
        raw = value.lstrip("#")
        rgb = (int(raw[0:2], 16), int(raw[2:4], 16), int(raw[4:6], 16))
        strength, tint = FAMILY_SPECS[_family_for(name)]
        spec = np.array([strength * channel for channel in tint], dtype=np.float32)
        _SPEC_BY_RGB[rgb] = spec
        rows.append(spec)
        packed_index[(rgb[0] << 16) | (rgb[1] << 8) | rgb[2]] = index
    _SPEC_TABLE = np.stack(rows, axis=0)
    _PACKED_INDEX = packed_index


def _nearest_spec(rgb: tuple[int, int, int]) -> np.ndarray:
    target = np.array(rgb, dtype=np.float32)
    best_key = min(_SPEC_BY_RGB,
                   key=lambda key: float(np.sum((np.array(key, dtype=np.float32) - target) ** 2)))
    return _SPEC_BY_RGB[best_key]


def specular_image(image: Image.Image) -> Image.Image:
    """Return an RGBA specular map: RGB reflection strength/tint, A = source alpha."""
    _build_lookup()
    rgba = np.asarray(image.convert("RGBA"), dtype=np.uint8)
    alpha = rgba[..., 3]
    packed = ((rgba[..., 0].astype(np.uint32) << 16)
              | (rgba[..., 1].astype(np.uint32) << 8)
              | rgba[..., 2].astype(np.uint32))
    indices = _PACKED_INDEX[packed]
    spec = _SPEC_TABLE[indices]
    unknown = indices == 0
    if np.any(unknown):
        for value in np.unique(packed[unknown]).tolist():
            color = ((value >> 16) & 255, (value >> 8) & 255, value & 255)
            spec[unknown & (packed == value)] = _nearest_spec(color)
    luma = (0.2126 * rgba[..., 0] + 0.7152 * rgba[..., 1]
            + 0.0722 * rgba[..., 2]) / 255.0
    alpha_factor = alpha.astype(np.float32) / 255.0
    strength = (0.35 + 0.65 * luma) * alpha_factor
    rgb_out = np.clip(spec * strength[..., None] * 255.0 + 0.5, 0, 255).astype(np.uint8)
    rgb_out[alpha == 0] = 0
    result = np.empty((rgba.shape[0], rgba.shape[1], 4), dtype=np.uint8)
    result[..., :3] = rgb_out
    result[..., 3] = alpha
    return Image.fromarray(result, "RGBA")


def specular_canvas(image: Image.Image) -> Canvas:
    return Canvas.from_image(specular_image(image))


def profile_for(relative: str, image: Image.Image) -> tuple[str, float]:
    """Return the material profile name and shininess for a diffuse asset."""
    name = relative.rsplit("/", 1)[-1].removesuffix(".png")
    if relative == "scenery/water.png":
        profile = "water"
    elif relative.endswith("_weapon.png"):
        profile = "metal"
    elif relative.endswith("_battle.png"):
        profile = "mixed"
    elif relative.startswith("characters/"):
        if name.endswith(("_body", "_sleeve", "_arm", "_head")):
            profile = "cloth_skin"
        else:
            profile = "mixed"
    elif relative.startswith("backdrops/"):
        profile = "satin" if name == "battle" else "matte"
    elif relative.startswith("scenery/"):
        profile = "matte"
    elif relative.startswith("props/"):
        profile = "polished" if name in POLISHED_PROPS else "matte"
    else:
        profile = "satin"
    return profile, PROFILE_SHININESS[profile]
