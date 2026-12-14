"""Turn an AI character reference into a 128x192 pixel-art cell, faithfully."""

from collections import deque
from pathlib import Path
from PIL import Image
import sys

src = Path(sys.argv[1])
out = Path(sys.argv[2])
preview = Path(sys.argv[3])
target_height = int(sys.argv[4]) if len(sys.argv) > 4 else 176

im = Image.open(src).convert("RGB")
width, height = im.size
raw = im.load()


corners = [raw[2, 2], raw[width - 3, 2], raw[2, height - 3], raw[width - 3, height - 3]]
bg = tuple(sorted(c[i] for c in corners)[2] for i in range(3))


def is_bg(color: tuple[int, int, int]) -> bool:
    return (abs(color[0] - bg[0]) < 26 and abs(color[1] - bg[1]) < 26
            and abs(color[2] - bg[2]) < 26 and max(color) - min(color) < 16)


rgba = im.convert("RGBA")
pixels = rgba.load()
seen = bytearray(width * height)
queue = deque()
for x in range(width):
    queue.append((x, 0))
    queue.append((x, height - 1))
for y in range(height):
    queue.append((0, y))
    queue.append((width - 1, y))
while queue:
    x, y = queue.popleft()
    if x < 0 or y < 0 or x >= width or y >= height:
        continue
    index = y * width + x
    if seen[index]:
        continue
    seen[index] = 1
    if not is_bg(raw[x, y]):
        continue
    pixels[x, y] = (0, 0, 0, 0)
    queue.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))

# Remove the pale halo the model paints around the figure.
for y in range(height):
    for x in range(width):
        if pixels[x, y][3] == 0 or not is_bg(raw[x, y]):
            continue
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < width and 0 <= ny < height and pixels[nx, ny][3] == 0:
                pixels[x, y] = (0, 0, 0, 0)
                break

box = rgba.getbbox()
rgba = rgba.crop(box)
scale = target_height / rgba.height
size = (max(1, round(rgba.width * scale)), target_height)
small = rgba.resize(size, Image.LANCZOS)
alpha = small.getchannel("A")
rgb = small.convert("RGB").quantize(48, method=Image.MEDIANCUT,
                                    dither=Image.Dither.NONE).convert("RGB")
small = rgb.convert("RGBA")
small.putalpha(alpha)

cell = Image.new("RGBA", (128, 192), (0, 0, 0, 0))
cell.paste(small, ((128 - small.width) // 2, 192 - small.height - 2), small)
cell.save(out)

sheet = Image.new("RGBA", (128 * 6, 192 * 6), (18, 18, 22, 255))
big = cell.resize((128 * 6, 192 * 6), Image.NEAREST)
sheet.paste(big, (0, 0), big)
sheet.save(preview)
print("cell", out, "figure", small.size, "crop", box)
