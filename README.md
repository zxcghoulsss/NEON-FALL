# NEON FALL 3D — Prototype 0.1

Playable Godot 4 3D prototype. This is a first gameplay foundation, not a finished commercial game.

## Requirements
- Godot Engine 4.3 or newer (4.x)
- No external asset packs required for this first prototype.

## Run
1. Download this repository as ZIP and extract it.
2. Open Godot Project Manager.
3. Choose **Import** and select the extracted folder containing `project.godot`.
4. Open the project and press **F6/F5** (or the Play button).

## Controls
- WASD — move
- Mouse — aim
- Left mouse — fire
- R — reload
- Space — dash
- E — EMP area attack
- I — inventory and equipment screen (1–4 equip collected items, 5 use a medkit)
- P — skill tree (spend skill points with 1–4)
- TAB — sector map/info
- Mouse wheel / +/- — camera zoom
- Home — reset camera zoom
- ESC — pause / close panels
- F5 — run the whole project from the editor
- F6 — run/restart the current main scene (also after game over)

## Included
- Isometric 3D camera
- Rain-soaked cyberpunk plaza with modular pavement, reflective puddles, red-leaf planters, neon kiosks, ad panels, street lamps, utility channels and scattered debris
- Player and enemy visuals load external GLB models from `assets/models/` when supplied, with procedural fallback meshes
- Third-person top-down aiming and projectile combat
- Enemy pursuit and contact damage
- EMP pulse, dash, reload, ammo, XP, levels and waves
- HUD and inventory/map panels
- Enemy health readouts above hostile units
- Enemy loot drops: medkits, weapons, armor and implants; walk over drops to collect
- Equipment slots with weapon damage, armor health and implant bonuses
- Level-up skill points and four upgrade branches: ballistic damage, vitality, EMP tech and loot chance

## Important asset note
The project now has GLB loading hooks for the player and two enemy types. See `assets/README.md` for exact CC0 downloads, filenames and folder paths. Binary model files are not bundled in the repository yet; until you place them there, the game intentionally uses its procedural fallback meshes. The suggested first Mint character/robot models are static and have no skeletal animation. The Afterglow city scene is a separate optional environment asset that still needs scale/origin/collision validation. The new RPG systems are playable prototype implementations; replacing the procedural visuals with licensed external assets remains a separate asset-integration pass.

## Project structure
- `project.godot` — project settings
- `scenes/main.tscn` — main scene
- `scripts/main.gd` — gameplay prototype
