"""Deterministic normal maps derived from existing generated art.

The maps are used by CanvasTexture so the existing PointLight2D lanterns and
sun shafts light ground plates, props and actor sheets with subtle 2D shading.
They carry no new pixels from outside the source art and rebuild byte-for-byte.
"""

from __future__ import annotations

import numpy as np
from PIL import Image

from .canvas import Canvas


def normal_image(image: Image.Image, strength: float = 1.6) -> Image.Image:
    rgba = image.convert("RGBA")
    pixels = np.asarray(rgba, dtype=np.float32) / 255.0
    alpha = pixels[..., 3]
    height = (0.2126 * pixels[..., 0] + 0.7152 * pixels[..., 1]
              + 0.0722 * pixels[..., 2]) * alpha
    padded = np.pad(height, 1, mode="edge")
    height = (padded[:-2, :-2] + padded[:-2, 1:-1] + padded[:-2, 2:]
              + padded[1:-1, :-2] + 2.0 * padded[1:-1, 1:-1] + padded[1:-1, 2:]
              + padded[2:, :-2] + padded[2:, 1:-1] + padded[2:, 2:]) / 10.0
    dx = np.zeros_like(height)
    dy = np.zeros_like(height)
    dx[:, 1:-1] = (height[:, 2:] - height[:, :-2]) * 0.5
    dy[1:-1, :] = (height[2:, :] - height[:-2, :]) * 0.5
    nx = -dx * strength * 5.0
    ny = -dy * strength * 5.0
    nz = np.ones_like(height)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    length = np.where(length < 1e-6, 1.0, length)
    result = np.empty((height.shape[0], height.shape[1], 4), dtype=np.uint8)
    result[..., 0] = np.clip((nx / length * 0.5 + 0.5) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    result[..., 1] = np.clip((ny / length * 0.5 + 0.5) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    result[..., 2] = np.clip((nz / length * 0.5 + 0.5) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    result[..., 3] = 255
    return Image.fromarray(result, "RGBA")


def normal_canvas(image: Image.Image, strength: float = 1.6) -> Canvas:
    return Canvas.from_image(normal_image(image, strength))
