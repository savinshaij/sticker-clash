# Sunbreak Outpost — Kenney Desert Shooter Pack Asset Mapping

Every visual element in `/godot_project/` is mapped directly to its pixel-verified coordinate inside the supplied Kenney CC0 spritesheets:

## 1. Weapons (`res://assets/PNG/Weapons/Tilemap/tilemap_packed.png` — 10×4 of 24×24)
- **Row 0** = Standard weapons ONLY (with Mini Militia-style weighted spawning):
  - `(0)` Pistol (`pistol`, weight `22`) — starter weapon
  - `(1)` Revolver (`revolver`, weight `14`)
  - `(2)` Micro SMG (`smg`, weight `18`)
  - `(3)` Sniper Rifle (`sniper`, weight `4`)
  - `(4)` Rocket Launcher (`launcher`, weight `2`)
  - `(5)` Assault Rifle (`rifle`, weight `12`)
  - `(6)` Machine Gun (`mg`, weight `5`)
  - `(7)` Shotgun (`shotgun`, weight `12`)
  - `(8)` Knife (`knife`, weight `12`) — starter melee
  - `(9)` Battle Axe (`axe`, weight `8`) — heavy melee
- **Row 2** = Outlined aim icons (unused)
- **Row 3** = **No-outline aim icons** (used exclusively for all dynamic weapon reticles & hit markers):
  - `(0,3)` / `(1,3)` Pistol & Assault Rifle brackets
  - `(2,3)` Micro SMG angled diamond brackets
  - `(3,3)` Sniper precision center dot
  - `(4,3)` Revolver plus
  - `(5,3)` Rocket Launcher circular reticle lock
  - `(6,3)` Shotgun 4-dot scatter spread
  - `(7,3)` Machine Gun open 4-tick plus
  - `(8,3)` Knife melee chevrons
  - `(9,3)` Battle Axe / hit marker X

## 2. Interface (`res://assets/PNG/Interface/Tilemap/tilemap_packed.png` — 18×11 of 16×16)
- **3×3 NinePatch Panels**:
  - `(0..2, 0..2)` Circular amber radar bezel
  - `(3..5, 0..2)` Square amber radar bezel
  - `(6..8, 0..2)` Crimson dialogue / boss / end frame
  - `(9..11, 0..2)` Slate panel / secondary button
  - `(12..14, 0..2)` Crimson primary button
  - `(15..17, 0..2)` Slate-blue weapon hotbar frame
- **Icons**:
  - `(0,3)` / `(1,3)` Small / Big Skull (HUD kill counter & end screen)
  - `(2,3)` / `(3,3)` Home base marker
  - `(4,3)` Rocket icon (Rocket Launcher ammo indicator & projectile)
  - `(5,3)` Speech bubble `...` (NPC idle)
  - `(6,3)` Quest bubble `!` (Quartermaster bounty ready/available)
  - `(4,4)` Cartridge bullet icon (gun ammo UI)
  - `(6,4)` White cursor arrow (alignment-fixed hover/focus indicator)
- **Bitmap Alphabet Font** (built at runtime by `scripts/ui_theme.gd` into a Godot `FontFile`):
  - Row `5` cols `0..12`: `% + - 0 1 2 3 4 5 6 7 8 9`
  - Row `6` cols `0..12`: `A B C D E F G H I J K L M`
  - Row `7` cols `0..12`: `N O P Q R S T U V W X Y Z`

## 3. Characters, Enemies & Terrain
- **Players (`PNG/Players/Tilemap/tilemap_packed.png`)**: 4 heroes × 4 frames (walk 0–1, jump/idle 2, downed 3). Row 3 doubles as boss Ironfang.
- **Enemies (`PNG/Enemies/Tilemap/tilemap_packed.png`)**: Grub (row 0), Moth (row 1), Hopper (row 2), Brute (row 3).
- **Tiles (`PNG/Tiles/Tilemap/tilemap_packed.png`)**:
  - Used across `TileMapLayer`s for `Sunbreak Outpost` (38×26) and `Rift Yard Arena` (72×48, ground layer only).
  - Explosive red/blue barrels (`WorldProp`), Medkit (`tile_0222.png` at col `6`, row `12`, `Rect2(96, 192, 16, 16)`) & offline-only Coin (`ItemPickup`).
  - Spinning **Blade** hazard (`DesertHazard`) reuses tile `(16, 6)` (`Rect2(256, 96, 16, 16)`).
- **Sounds (`Sounds/*.ogg`)**: All 40 effects pooled on dedicated `SFX` bus + procedural desert pulse loop on `Music` bus.
