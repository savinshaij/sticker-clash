# Sunbreak Outpost — Godot 4.8 Editor Guide

Both maps are single self-contained `.tscn` files (no separate `rooms/` scenes).

## Maps

- `maps/outpost/outpost.tscn` — **Sunbreak Outpost (38×26)**
  - Contains all 5 `TileMapLayer`s, `Markers/` (including `PvPSpawns/` and dedicated `MedkitSpawns/`), `Props/` (red/blue explosive barrels), `Hazards/` (spinning `blade` hazards), `WeaponSpawns/` (fixed weighted-random weapon pads), and offline `ItemPickups/`.
  - Below the map sits **`CopyPastePalette`** (editor-only; automatically stripped when the game runs) holding explosive barrels, the spinning blade hazard, Medkit (`tile_0222.png`, universal) & Coin (offline only), all 10 standard weapons, all 4 heroes, all 3 NPCs, all 4 enemies, the boss, and sample spawn markers.
- `maps/rift_yard/rift_yard.tscn` — **Rift Yard Arena (72×48 — 4× larger area)**
  - Contains only `GroundLayer` (blank sand floor), `Markers/` (`HomeTile`, `PlayerSpawn`, `PvPSpawns/`, `MedkitSpawns/`), and fixed `WeaponSpawns/` pads so you can design the rest from scratch.

## Gameplay Rules

- **3-slot weapon system**: Slots 1 & 2 are for guns (duplicate guns allowed — never merged); Slot 3 is permanently reserved for melee weapons. Picking up a weapon into an occupied slot (including melee while holding a gun or picking up the same weapon type) always drops the displaced weapon with its exact remaining `mag`/`reserve`.
- **Standard weapons only**: Each gun owns its own magazine and reserve ammo (`mag`/`reserve`). Common weapons spawn more often than rare weapons on fixed weapon spawn pads.
- **Dropped weapons**: Empty guns must be dropped; empty drops despawn after `25s`, loaded drops after `45s` (blinking during the final `5s`), synced by the host in multiplayer.
- **Dedicated Medkits**: Medkits (`tile_0222.png`) spawn exclusively at `Markers/MedkitSpawns/`. Coins exist in offline single-player only.
- **Hazard**: Spinning **Blade** (`scenes/hazards/blade.tscn`) reusing the animated portal graphic.
- **Mobile Aim Guide**: Small white barrel-direction line shown on mobile/touch only (no auto-aim).
