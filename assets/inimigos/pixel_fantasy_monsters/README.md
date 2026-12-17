# PIXEL FANTASY MONSTERS PACK

12 AI-assisted 16-bit pixel-art enemy sprites for top-down 2D RPGs.
Every sprite was curated, cleaned and finished by hand.
Free for commercial and non-commercial use with credit to Laphkal (see LICENSE.txt).

## CONTENTS

12 monster folders, 16 frames each (64x64 PNG, transparent background),
plus one combined 256x256 4x4 sprite sheet per monster:

| Monster            | Folder             | Description                              |
|--------------------|--------------------|------------------------------------------|
| Slime              | `slime/`           | Green blob, squash-and-stretch wobble    |
| Goblin             | `goblin/`          | Small humanoid with a crude dagger       |
| Skeleton Warrior   | `skeleton_warrior/`| Undead with rusty sword and cracked shield|
| Orc Brute          | `orc_brute/`       | Huge muscular orc with a wooden club     |
| Cave Bat           | `cave_bat/`        | Purple-winged bat, flying                |
| Giant Spider       | `giant_spider/`    | Black-and-purple spider, red eyes        |
| Ghost Wisp         | `ghost_wisp/`      | Floating cyan spirit                     |
| Stone Golem        | `stone_golem/`     | Rock humanoid with glowing cracks        |
| Mushroom Brute     | `mushroom_brute/`  | Bulky myconid, red cap with white spots  |
| Dark Acolyte       | `dark_acolyte/`    | Robed mage with skull staff              |
| Dire Wolf          | `dire_wolf/`       | Large dark wolf, glowing yellow eyes     |
| Imp                | `imp/`             | Small red demon with pitchfork           |

## FRAME LAYOUT (per monster, all face RIGHT)

| Frames | Animation | Description                                      |
|--------|-----------|--------------------------------------------------|
| 01–04  | Idle      | Subtle bob / breathe / sway — 4 distinct poses   |
| 05–12  | Walk      | 8-frame movement cycle — loops (frame 12 → 05)   |
| 13–16  | Attack    | Wind-up, strike, recover                         |

The 256x256 sheet holds the same 16 frames in a 4x4 grid (row-major).

## GODOT 4 — ANIMATEDSPRITE2D SETUP

1. Add an `AnimatedSprite2D` node to your enemy scene.
2. In the Inspector, create a new `SpriteFrames` resource.
3. Add three animations: `idle`, `walk`, `attack`.
4. Drag `frame_01`–`frame_04` into `idle`, `frame_05`–`frame_12` into
   `walk` (set loop on), and `frame_13`–`frame_16` into `attack`.
5. Set `walk` speed ~8 FPS, `attack` ~10 FPS, `idle` ~4 FPS.

Alternative: use `<monster>_sheet.png` directly — set the
AnimatedSprite2D texture to the sheet with `Hframes = 4`, `Vframes = 4`,
then map frames 0–3 = idle, 4–11 = walk, 12–15 = attack.

## COMPANION PACKS

Pairs with the Pixel Fantasy Character Sprites Pack (heroes & NPCs),
Tileset / Terrain Packs (maps), and Portraits Pack (dialogue):
https://laphkal.itch.io/
