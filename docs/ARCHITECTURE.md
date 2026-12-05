# JUGAAD — Make It Work — System Architecture

## 1. High-Level Topology

```
+-------------------------------------------------------------------+
|                   Godot 4.7.2 Client (Android / Desktop)          |
|-------------------------------------------------------------------|
|  UI Screen Stack (16 Screens)   |  AudioManager (Buses/Randomizer)|
|  Touch / Mouse / Gamepad Input  |  MeshFactory & Diorama Renderer |
|-------------------------------------------------------------------|
|  Construction Workspace (BlueprintModel + Undo/Redo + Validators) |
|  Physics Simulation Controller (60 Hz Jolt 3D + Replay Recorder)  |
|  SaveManager (Atomic .tmp/.bak JSON + Version Migrations)         |
|  ApiClient (HTTP REST + WebSocket w/ Offline Fallback)            |
+---------------------------------+---------------------------------+
                                  | Blueprint JSON + Control Timeline
                                  v
+-------------------------------------------------------------------+
|               Authoritative Backend (Node.js 22 + SQLite)         |
|-------------------------------------------------------------------|
|  REST API (/api/v1/*)  |  WebSocket Rooms (/ws/rooms)             |
|  Auth (HMAC Guest/Account Tokens) | Rate Limiter | Workshop Guard |
|  Pre-Physics Blueprint Validator (Inventory, Bounds, Rules)       |
+---------------------------------+---------------------------------+
                                  | Job JSON (blueprint + seed + controls)
                                  v
+-------------------------------------------------------------------+
|      Authoritative Godot 4.7.2 Headless Verifier (`--headless`)   |
|  Executes exact Challenge Scene + Physics + Scoring + ReplayHash  |
+-------------------------------------------------------------------+
```

## 2. Clean Module Boundaries (`godot/scripts/`)

| Module | Responsibility | Forbidden Dependencies |
|---|---|---|
| `data/` | `ComponentCatalog`, `BlueprintModel`, `ChallengeModel`, `ScoringEngine`, `BlueprintValidator` | Never instantiates `Node3D`, `RigidBody3D`, or `Control` UI |
| `challenges/` | Data definitions for 42 challenges across Tutorial, Transportation, Construction, Mechanical Invention, and Survival | Never calls network or persistence directly |
| `physics/` | `ContraptionBuilder3D`, `SimulationController`, `BuoyancySystem`, `WindAerodynamics`, `ObjectPool` | Never reads UI nodes directly; communicates via signals |
| `presentation/` | `MeshFactory` (16 stylized low-poly parts + payloads + props), `WorldDiorama`, `CameraRig`, `FeedbackManager` | Never alters physics state or simulation outcomes |
| `audio/` | `AudioManager` routing `Master -> Music/MusicDuck/SFX/Ambience/UI` with dB sliders and sample variation | Never owns game state |
| `persistence/` | `SaveManager` atomic writes (`user://`), schema version `1 -> N` migrations, local inventions & replays | Never trusts online ranking data from local storage |
| `multiplayer/` | `ApiClient` for Daily, Competitive rooms, Creator rooms, Leaderboards, Workshop, and Profile Sync | Always degrades gracefully offline |
| `platform/` | `MobilePlatform` safe areas, Android lifecycle/back-key handling, quality/FPS scaling, accessibility flags | Isolated platform OS calls |
| `ui/` | Screen-stack manager + all 16 user-facing screens driven by events/signals | Never runs physics math |

## 3. Collision Layer Matrix (3D Physics)

| Bit | Name | Purpose |
|---:|---|---|
| 1 | `world` | Terrain, banks, pedestals, static obstacles, bridges |
| 2 | `structure` | Player structural parts (bamboo, planks, bottles, buckets, fans, balloons, etc.) |
| 3 | `wheel` | Bicycle wheels & pulleys (Z-offset visual/collision separation from `structure` so wheels spin freely on frames!) |
| 4 | `payload` | Challenge objectives (mangoes, fragile eggs, parcels, heavy crates, water droplets) |
| 5 | `water` | `Area3D` buoyancy & water-fill volumes |
| 6 | `hazard` | Spikes, sharp thorns, falling monsoon debris, wind/storm zones, lava/pit triggers |
| 7 | `trigger` | Goal zones, pressure pads, switches, chain-reaction targets |

## 4. Competitive Integrity Guarantees

1. **No Client Score Trust:** Competitive, Daily Jugaad, and Creator Room verified scores are computed solely by the server invoking `godot --headless` on the player's submitted `BlueprintModel` + `ControlTimeline`.
2. **Pre-Simulation Sanity Gate:** Both the backend TypeScript validator and the Godot headless verifier reject unknown part IDs, exceeded budgets, locked parts, out-of-bounds coordinates, coincident overlapping parts (`< 0.18m` center separation without valid axle pairing), invalid joint endpoints, out-of-range RPM/tension parameters, and mismatched `ruleset_version`.
3. **Abuse & Moderation Controls:** Fixed-window per-IP/user rate limits, profanity/URL/payload-length sanitization on Workshop titles/descriptions, report & quarantine workflow (`moderation_status`: `pending` / `approved` / `flagged`), and zero administrative secrets in client files.
