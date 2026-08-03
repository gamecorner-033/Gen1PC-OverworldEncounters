## Changelog

### Fixed
- Restored the native post-battle flow for overworld encounters.
- Fixed a bug where Pokémon defeated through visible overworld encounters would gain experience but fail to trigger level-up evolutions.
- Overworld encounters now correctly use the game's native battle completion callback, matching vanilla wild encounters.

### Notes
- Trainer battles were never affected.
- Rare Candy evolutions were never affected.
- This issue only affected Pokémon that leveled up after visible overworld wild battles, making it easy to overlook during normal gameplay.