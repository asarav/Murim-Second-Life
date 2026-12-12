# Presentation Guardrails

- Use a classic top-down 2D pixel-art view; never switch to isometric presentation.
- Use original project art. References guide lighting, depth, and spectacle only; do not copy characters, art, music, or other protected assets.
- Prefer a readable, restrained pixel-art baseline. Add lighting, particles, and animation only where they improve gameplay feedback.
- Use generated or clearly temporary placeholder art until art is intentionally authored. Keep gameplay readable without shaders or effects.
- Keep UI legible at the project's target resolution and test it at the actual game window size.
- Avoid visual work that expands the active milestone or masks incomplete gameplay.

See `tools/generate_art.py` and the art-generation instructions when that generator exists; generated asset files must remain reproducible from their source.
