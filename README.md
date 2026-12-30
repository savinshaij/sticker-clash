# Sunbreak Outpost — Godot 4.x (4.8 Compatible)

Self-contained Godot 4 project built strictly from the **Kenney Desert Shooter Pack (1.0)** tileset, sprites, UI atlas, and `.ogg` audio — all included inside `assets/`.

## How to Run
1. Download the `godot_project/` folder.
2. Open `godot_project/project.godot` in **Godot 4.4 – 4.8**.
3. Wait a moment for asset import, then press **F5** (Play)!

## What's Fixed & Built
- **Pure `TileSet` + `TileMapLayer` Desert Outpost**: Built with 5 layered `TileMapLayer` nodes (`GroundLayer`, `DecalLayer`, `WallLayer`, `PropLayer`, `OverheadLayer`) using exact 3×3 auto-tiled cliffs, sandstone rock faces, purple plateau, mint mesa, slate bunker deck, 2×2 cave arches, yellow vault door, orange shutter, slate/orange fences, ramps, trees, cacti, signs, lamps, and giant skull.
- **Working Item Pickups (`scenes/item_pickup.tscn` + `scripts/item_pickup.gd`)**: Dedicated `Area2D` overlap + magnetic pull + SFX + floating text for:
  - **Coins / Supply Packs** (`tile_0226`)
  - **Ammo Shells** (`tile_0225`)
  - **Medkits** (`tile_0228`, only picked up when HP < max)
  - **Armor / Tech Chips** (`tile_0227`, restores stamina + adds shield)
  - **Gold Key** (`tile_0201`, unlocks the Southwest Vault)
  - **Silver Key** (`tile_0198`, unlocks bonus Bunker Cache)
- **Authentic Kenney UI (`Interface/Tilemap/tilemap_packed.png`)**:
  - Correct **`...` speech bubble (`5,3` / `tile_0059`)** and **`!` quest bubble (`6,3` / `tile_0060`)** over NPCs.
  - Real Kenney **3-segment red health bar** + **blue stamina/ammo bar**.
  - Real Kenney **circular amber radar** (`0..2, 0..2`) with **home (`3,3`)**, **player arrow (`3,4`)**, and **enemy skulls (`1,3`)**.
  - Real Kenney **slate-blue weapon locker frame** (`15..17, 0..2`) with **hand cursor (`5,4`)**.
  - Real Kenney **red/slate 9-slice menu buttons** with **white arrow cursor (`6,4`)**.
  - Real Kenney **crimson dialogue frame** (`6..8, 0..2`) for NPCs and boss **Ironfang** (`"YOU WILL NEVER DEFEAT ME"`).
  - Exact Kenney **target crosshair reticle** (`Weapons` `5,2`).
- **Player & Friendly NPCs**: Play as Kip (Fox), Bramble (Bear), Pip (Mouse), or Rook (Bunny). Talk to **Chief Bramble** for bounties/shop/upgrades, fight alongside **Scout Pip**, and upgrade allies with **Tinker Vex**.
- **Web, Mobile & PC Ready**: Uses `gl_compatibility` renderer, nearest-neighbor filtering (`default_texture_filter=0`), and auto-detected dual-thumbstick touch controls on mobile devices.
