# Overworld Wild Encounters Mod for Pokémon Gen 1 Recomp

Replaces invisible random encounters with visible, real-time roaming overworld Pokémon sprites across Kanto!

---
## Changelog

### Fixed
- Restored the native post-battle flow for overworld encounters.
- Fixed a bug where Pokémon defeated through visible overworld encounters would gain experience but fail to trigger level-up evolutions.
- Overworld encounters now correctly use the game's native battle completion callback, matching vanilla wild encounters.

### Notes
- Trainer battles were never affected.
- Rare Candy evolutions were never affected.
- This issue only affected Pokémon that leveled up after visible overworld wild battles, making it easy to overlook during normal gameplay.
---

## 🌟 Key Features

- **Visible Roaming Wild Pokémon**: See wild Pokémon moving around in grass, caves, and routes in real time.
- **Authentic Dispersal & Biomes**: Roaming species dynamically match location biomes (Grass, Caves, Water, Forests) for all 151 Gen 1 Pokémon.
- **Dynamic Density Scaling**:
  - Small routes: 4–5 visible wild Pokémon.
  - Large routes & caves: 5–8 visible wild Pokémon.
- **Time-of-Day Species Rotation**: Species spawn rates adapt based on Morning, Day, and Night time cycles.
- **Full 3D Voxel & 2D Compatibility**: Seamlessly integrates with 3D Voxel camera modes and Follower Pokémon mods.
- **Seamless Battle Transitions**: Walking directly into a roaming wild Pokémon initiates a wild battle with that exact species and level.

---

## 🛠️ Installation

1. Download `overworld_encounters.zip` from the latest release.
2. Place `overworld_encounters.zip` (or extract the folder) into your `mods/` directory:
   ```
   pokemon-gen1-recomp/mods/overworld_encounters/
   ```
3. Enable the mod in the in-game Mod Manager menu!
