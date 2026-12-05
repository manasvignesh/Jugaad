# JUGAAD — Make It Work

A physics-based competitive contraption construction game inspired by everyday Indian resourcefulness, playful improvisation, and creative engineering.

**Same problem. Same materials. Completely different solutions.**

---

## Key Features
- **16 Modular Everyday Components** with distinct mass, friction, buoyancy, elasticity, durability, aerodynamic drag, and motor torque (`bamboo_stick`, `wooden_plank`, `cardboard_sheet`, `plastic_bottle`, `bicycle_wheel`, `small_motor`, `old_fan`, `rope`, `rubber_band`, `spring`, `hinge`, `pulley`, `bucket`, `umbrella`, `balloon`, `slipper`).
- **42 Handcrafted Campaign Challenges** across **Tutorial**, **Transportation**, **Construction**, **Mechanical Invention**, and **Survival**, set in stylized miniature Indian worlds (Terracotta Rooftop, Village Ghat, Monsoon Lane, School Science Fair, Railway Arch).
- **6 Game Modes:** Campaign, Free Sandbox (configurable wind/rain/gravity), Daily Jugaad, Competitive Jugaad (1v1 & group), Creator Rooms (with spectators), and Moderated Community Workshop.
- **Authoritative Physics Integrity:** Ranked/Daily/Competitive submissions send Construction Blueprints + Control Timelines to the Node.js 22 backend, which validates inventory/geometry and dispatches **`godot --headless`** to verify scores and replays authoritatively.
- **100% Offline Playable:** Campaign, Sandbox, local saves (atomic `.tmp` + `.bak` writes with schema migration), and replays work completely offline.

---

## Project Structure

```text
Jugaad/
├── godot/                 # Godot 4.7.2 game client & authoritative headless verifier
│   ├── scripts/
│   │   ├── data/          # Pure schemas, ComponentCatalog, BlueprintModel, ScoringEngine
│   │   ├── challenges/    # 42-challenge ChallengeRegistry
│   │   ├── physics/       # ContraptionBuilder3D, SimulationController, ObjectPool
│   │   ├── presentation/  # Procedural stylized 3D MeshFactory & WorldDiorama
│   │   ├── audio/         # Bus-routed AudioManager
│   │   ├── persistence/   # Atomic versioned SaveManager
│   │   ├── multiplayer/   # REST + WebSocket ApiClient w/ offline fallback
│   │   ├── platform/      # Android safe-area, lifecycle, quality/FPS scaling
│   │   ├── workspace/     # Touch-first 3D ConstructionWorkspace
│   │   ├── ui/            # Screen-stack UI covering all user flows
│   │   └── headless/      # Server verifier & catalog JSON exporter
│   ├── assets/            # Original synthesized Indian percussion WAVs & branding PNGs
│   └── tests/             # Headless unit, UI layout, frame-budget & multi-solution physics tests
├── server/                # Authoritative Node.js 22 + SQLite + WebSocket backend
├── tools/                 # Deterministic audio & branding asset generators
├── store/                 # Feature graphic & captured in-game screenshots
└── docs/                  # GDD, Architecture, Engine Decision, Prior Art, Reports, Play Checklist
```

---

## Quick Start (Desktop & Headless Tests)

### Prerequisites
- **Godot 4.7.2-stable** (Standard GDScript)
- **Node.js 22+**
- **Android SDK** (API 36, Build-Tools 35+/36, JDK 17/21) for `.apk` / `.aab` exports

### 1. Run Godot Game & Headless Tests
```powershell
# Import assets on a fresh checkout
godot --headless --path godot --import --quit

# Run automated unit, UI layout, frame-budget, and physics solution suites
godot --headless --path godot --script res://tests/test_suite.gd
godot --headless --path godot --script res://tests/test_ui_layout.gd
godot --headless --path godot --script res://tests/test_frame_budget.gd
godot --headless --path godot --script res://tests/test_physics_solutions.gd
```

### 2. Run Authoritative Backend Locally
See [server/README.md](server/README.md) for full instructions:
```powershell
cd server
Copy-Item .env.example .env
npm ci
npm run build
npm test
npm start
```

### 3. Build Android APK & App Bundle (AAB)
```powershell
# Export debug-signed APK (installable via adb install)
godot --headless --path godot --export-debug "Android APK" ../build/android/jugaad-debug.apk

# Export Google Play Android App Bundle (AAB)
godot --headless --path godot --export-release "Android AAB" ../build/android/jugaad-release.aab
```
See [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md) for Play Console upload keystore setup.
