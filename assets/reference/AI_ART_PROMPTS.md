# AI-drawn reference notes

New references added for the pre-expansion pass were generated with the
project image generation tool on 2026-12-16 and then converted by `tools/art`:

- `icon_item_*.png`, `icon_method_*.png`, `icon_style_*.png`,
  `icon_symbol_*.png`: one 1024x1024 pixel-art icon each on a flat light grey
  backdrop, cut and palette-snapped by `tools/art/icons.py` into 32x32 item
  icons and 24x24 emblems/symbols. `icon_item_iron_staff.png` is rotated to a
  diagonal in its reference so the staff reads at icon size.
- `prop_herb_patch.png`, `prop_ore_rock.png`, `prop_forge.png`,
  `prop_alchemy_table.png`: drawn props on a flat light grey backdrop, keyed,
  cropped, sized and snapped by `tools/art/props.py`.
- `merchant_chibi_{front,side,back}.png`, `apothecary_chibi_*`,
  `smith_chibi_*`: full-body chibi character sprites in the existing cast
  style, keyed and fitted to the 128x192 cell by `tools/art/refgen.py`. Side
  views face left. Idle, walk, settle, turn and hurt key cells were derived
  from those drawn cells by `tools/art/refgen.py npc <id>`.
- `portrait_merchant.png`, `portrait_apothecary.png`, `portrait_smith.png`:
  manhwa-style busts on a warm light backdrop, cut and snapped by
  `tools/art/portraits.py`.
- `scenery_wilds_sky.png`: wide ink-wash wilderness backdrop plate cut and
  snapped by `tools/art/scenery.py` into `assets/backdrops/wilds_sky.png`.
- `scenery_grass.png` (2x2 sway keyframes), `scenery_tree.png` (3 sway
  keyframes), `scenery_water.png` (2x2 ripple keyframes), `scenery_wind.png`
  (4x3 wind-wisp keyframes) and `scenery_clouds.png` (4 cloud shapes): generated
  on 2026-12-16 with the project image generation tool on flat backdrops, then
  cut, keyed and palette-snapped by `tools/art/scenery.py` through
  `strips.slice_cells()` and `refs.key_flat_background()` into
  `assets/scenery/*.png` and `assets/backdrops/clouds.png`.
- `wild_boar_battle_{idle,attack}_raw.jpg`, `wild_serpent_battle_{idle,attack}_raw.jpg`:
  side-view pixel-art beast sprites facing left on a flat light grey backdrop (a
  Bristleback Boar and a Venomous Wild Serpent, each in an idle and an attack pose).
  `tools/art/refgen.py battle <id>` keys the backdrop, drops the grey ground shadow,
  fits the 128x192 baseline and derives the four side idle keys and four attack keys;
  `tools/art/battle.py` expands them into `assets/characters/wild_boar_battle.png`
  and `wild_serpent_battle.png`.
