# Third-party asset review

The current slice already has complete drawn art for its world, cast, props, UI kit, effects and
audio. No third-party pack replaced any of that finished art. This review adds a small CC0
placeholder icon set for the inventory, status-effect and cultivation UI, and records the packs
that were checked but rejected on visual fit.

## Added placeholder icons

`assets/icons/` holds 28 palette-snapped placeholders built by `tools/art/placeholders.py` from
selected source files in `assets/third_party/`. The item icons are wired into the Status/Inventory
panel, and the status icons are wired into battle status badges; the remaining icons are staged
for later cultivation UI. They are described in
[`CULTIVATION_AND_COMBAT.md`](CULTIVATION_AND_COMBAT.md) and should be replaced with final art
where the fit notes below say so. Authored runtime items use `icons/item_potion.png` for Healing
Pill, `icons/item_skill_book.png` for Straight Palm Manual and `icons/item_consumable_bread.png`
for Travel Ration; status badges use `icons/status_guard.png`, `icons/status_stagger.png` and
`icons/status_bleed.png`.

The manifest records every icon with `source: "third_party"`, `placeholder: true`, its role,
author, source URL, `licence: "CC0 1.0"`, and the SHA-256 of its selected source file. Each
source folder has a `LICENSE.txt` with the source page, download URL, retrieval date and
licence evidence. All icons use only Ink and Ember palette colours and binary alpha.

| Pack | Licence | Used for | Visual fit |
| --- | --- | --- | --- |
| Idylwild's Inventory and Idylwild's Arcanum (Idylwild; hand-pixeled 32×32) | CC0 1.0 | 18 item placeholders: skill/cultivation/external-arts books, elixir, potion, mortar, herb, root, mushroom, ingot, ore, log, silk, cloth, bread, apple, quest key, quest note | **Best fit.** The muted parchment and earth palette, soft shading and dark edges sit naturally in the lacquer and gold UI panels. They are not Chinese-specific: glass bottles, a gold key and an open grimoire read as generic fantasy props. Use them for neutral objects and replace the vessels/key if a stronger Jianghu identity is needed. |
| 16px Inventory Icons (Daniel / Chequered Ink) | CC0 1.0 | 4 status icons: `status_guard`, `status_poison`, `status_bleed`, `status_stagger` | **Usable placeholder, visible mismatch.** After palette snapping these still read chunkier and louder than the ink-and-paper UI: bright retro fills, thick outlines and simpler shapes. Acceptable for small status badges; replace them first when custom status art exists. |
| Chinese Icons (Pixel Archer) | CC0 1.0 | 6 symbols: `symbol_coin`, `symbol_gem`, `symbol_sycee`, `symbol_blossom`, `symbol_yin_yang`, `symbol_scroll` | **Culturally right, style is lighter.** The 16×16 source icons are flat, bright and cuter than our painted UI, with little texture. Snapping them to the palette and adding the 1×1 ink outline helps them fit. The sheet's panda, peach and dumpling were skipped as too cute or too casual. Placeholder quality only. |

Sizes: item placeholders are 32×32, status icons are 16×16, and symbol icons are 18×18
(16×16 source plus a 1 px ink outline).

**Known gap:** no close-fitting CC0 pixel icon was found for a pill for Healing Pill. The wuxia
medicine packs with pills were rejected for the reasons below. Healing Pill therefore uses the
potion placeholder (`icons/item_potion.png`) in both the inventory panel and battle; draw a
custom pill icon to replace that placeholder.

## Checked and not used

| Source | Licence | Why it was not used |
| --- | --- | --- |
| Jianghu Lite and Jianghu Icons (InFreak; wuxia 32×32 and 16×16 pixel art) | Free for commercial and non-commercial games, not CC0 (no resale or redistribution of the assets themselves); AI-assisted | The wuxia theme fits, but the 32×32 top-down cast and tiles clash with our 128×192 chibi cast and painted 640×360 plates. The free Lite has only 10 icons; the 161-icon set is paid. The licence is also narrower than CC0, so the files were not added. |
| Wuxia icon series (ORHstudio; medicines, weapons, amulets and more) | CC0 1.0; AI-generated | Thematically strong, especially for pills and elixirs, but the 64/128 px semi-realistic, dark, high-detail rendering clashes with our flat ink-and-paper UI at game scale. The 32 px bonus size is marked “not recommended” on the pack page. No pill icon was pulled from it. |
| Kenney UI Pack and Game Icons | CC0 1.0 | Clean flat/vector UI pieces and controller glyphs. They do not match the pixel-art lacquer-and-gold nine-slice UI, and the project already has its own nine-slice kit and input prompts. |
| 496 pixel art icons for medieval/fantasy RPG (7Soul1) | CC0 1.0 | Good coverage, but the bright modern pixel style and thick white outlines read as a different art family from our muted icons. |
| 16x16 Assorted RPG Icons (Shade) | CC0 1.0 | Large recolour sets, but the small bright sprites with heavy outlines and Western fantasy motifs fit our UI less well than Idylwild. |
| CC0 Herb Icons (AntumDeluge) | CC0 1.0 | Painted 32×32 herbs with 131 colours; snapping them to the 61-role palette loses their detail, and Idylwild already covers herbs and roots. |
| Xianxia / Jianghu character and tileset packs | Various free or paid licences | Side-scrolling or 32×32 top-down proportions, animation families and palettes do not match the current cast or painted world. Replacing any current art with them would be jarring. |

Fonts already use the SIL Open Font License 1.1 subsets in `assets/fonts/`, and the sound and
music files are generated by `tools/art/audio.py`. No third-party audio or font was added.

## Changing placeholders

1. Edit `tools/art/placeholders.py` to add, remove or remap an icon, and put the selected source
   file plus licence record in `assets/third_party/<pack>/`.
2. Run `python tools/murim_dev.py assets --sheet` and inspect `assets/preview.png`.
3. Run `python tools/murim_dev.py assets --check` and `python tools/murim_dev.py check`.

Never hand-edit a file in `assets/icons/`; it is regenerated from its third-party source.
