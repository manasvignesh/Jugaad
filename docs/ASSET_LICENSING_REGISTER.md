# Asset Provenance & Licensing Register

All assets shipped inside **JUGAAD — Make It Work** are documented below with verified provenance and license clearance.

---

## 1. Original Project-Authored Visual Assets (Repository Owned)

| Asset Path | Type | Generator / Author | License | Notes |
|---|---|---|---|---|
| `godot/assets/branding/app_icon.png` | 512×512 RGBA PNG | `tools/assets/generate_store_art.py` (original) | Project MIT / Original | Passed `create-game-assets/scripts/asset_report.py` |
| `godot/assets/branding/icon_adaptive_fg.png` | 432×432 RGBA PNG | `tools/assets/generate_store_art.py` (original) | Project MIT / Original | Android adaptive icon foreground |
| `godot/assets/branding/icon_adaptive_bg.png` | 432×432 RGBA PNG | `tools/assets/generate_store_art.py` (original) | Project MIT / Original | Android adaptive icon background |
| `store/feature_graphic.png` | 1024×500 RGBA PNG | `tools/assets/generate_store_art.py` (original) | Project MIT / Original | Google Play Feature Graphic |
| `godot/assets/textures/blueprint_grid.png` | 256×256 RGBA PNG | `tools/assets/generate_store_art.py` (original) | Project MIT / Original | Construction grid texture |
| `godot/assets/textures/colorblind_stripes.png` | 64×64 RGBA PNG | `tools/assets/generate_store_art.py` (original) | Project MIT / Original | Pattern cue texture |
| Procedural 3D Component & Diorama Meshes | Runtime 3D `Mesh` | `godot/scripts/presentation/mesh_factory.gd` & `world_diorama.gd` | Project MIT / Original | 16 modular parts + 5 payloads + 5 diorama worlds |

---

## 2. Original Project-Authored Audio Assets (Repository Owned)

Generated cleanly via deterministic DSP synthesis (`tools/audio/generate_audio.py`, zero third-party samples):

| Asset Path | Category | Duration / Format | License |
|---|---|---|---|
| `godot/assets/audio/music_workshop.wav` | Indian Percussion + Raag Bhupali Groove | 44.1 kHz 16-bit mono loop | Project MIT / Original |
| `godot/assets/audio/music_simulation.wav` | Energetic Dholak/Tabla + Ghungroo Loop | 44.1 kHz 16-bit mono loop | Project MIT / Original |
| `godot/assets/audio/sfx_ambience_rooftop.wav` | Rooftop Breeze Ambience Loop | 44.1 kHz 16-bit mono loop | Project MIT / Original |
| `godot/assets/audio/sfx_motor_loop.wav` | Small Toy/Mixer Motor Hum Loop | 44.1 kHz 16-bit mono loop | Project MIT / Original |
| `godot/assets/audio/sfx_snap_click.wav` | Snap Joint Click | 44.1 kHz 16-bit mono | Project MIT / Original |
| `godot/assets/audio/sfx_ui_tap.wav` | Tactile UI Tap | 44.1 kHz 16-bit mono | Project MIT / Original |
| `godot/assets/audio/sfx_undo.wav` | Undo Whoosh Click | 44.1 kHz 16-bit mono | Project MIT / Original |
| `godot/assets/audio/sfx_hit_wood.wav` | Bamboo/Wood Collision | 44.1 kHz 16-bit mono | Project MIT / Original |
| `godot/assets/audio/sfx_hit_plastic.wav` | Hollow Plastic Bottle Thump | 44.1 kHz 16-bit mono | Project MIT / Original |
| `godot/assets/audio/sfx_hit_metal.wav` | Brass Hinge/Pulley Ping | 44.1 kHz 16-bit mono | Project MIT / Original |
| `godot/assets/audio/sfx_elastic_stretch.wav` | Rubber Band Elastic Twang | 44.1 kHz 16-bit mono | Project MIT / Original |
| `godot/assets/audio/sfx_spring_boing.wav` | Coil Spring Boing | 44.1 kHz 16-bit mono | Project MIT / Original |
| `godot/assets/audio/sfx_water_splash.wav` | River/Flood Water Splash | 44.1 kHz 16-bit mono | Project MIT / Original |
| `godot/assets/audio/sfx_balloon_pop.wav` | Festive Balloon Pop | 44.1 kHz 16-bit mono | Project MIT / Original |
| `godot/assets/audio/sfx_fail_comedy.wav` | Comedic Mechanical Collapse | 44.1 kHz 16-bit mono | Project MIT / Original |
| `godot/assets/audio/sfx_victory_stinger.wav` | Celebratory Tabla/Pluck Stinger | 44.1 kHz 16-bit mono | Project MIT / Original |

---

## 3. Third-Party Engine & Runtime Dependencies

| Dependency | Version | License | Clearance |
|---|---|---|---|
| Godot Engine | 4.7.2-stable | MIT | CLEAR — include Godot MIT notice in Credits |
| Jolt Physics (bundled in Godot 4.7) | Upstream Jolt | MIT | CLEAR |
| `ws` (Node backend WebSocket library) | ^8.18.1 | MIT | CLEAR |
| `node:sqlite` (Node.js 22 built-in) | Node 22.22.2 | MIT / Public Domain (SQLite) | CLEAR |
| `vitest` / `typescript` (backend dev/test only) | ^3.2.4 / ^5.8.3 | MIT / Apache-2.0 | CLEAR (devDependencies) |
