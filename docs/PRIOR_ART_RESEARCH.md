# Prior-Art, Reusable Component & Licensing Research (BeenHere)

Research conducted using the **BeenHere** discovery and license-auditing workflow (`github_search.py`, `paper_search.py`, `repo_inspector.py`, `cross_industry_analyzer.py`) paired with official documentation verification.

---

## 1. Prior Art & Open-Source Candidates Inspected

| Repository / Paper | License / Venue | Verification Depth | Key Technical Takeaways & Reuse Posture |
|---|---|---|---|
| `xpTURN/Klotho` | Apache-2.0 (`CLEAR`) | `[VERIFIED-METADATA]` via `repo_inspector.py` | Pure C# FP64 fixed-point deterministic engine for Unity & Godot (.NET). Valuable architectural reference for separating **verified tick timelines** from **client prediction** and seed-driven replays. **Posture:** *Architectural Inspiration Only* (not adopted directly to avoid .NET Android APK bloat and keep standard GDScript + Godot 4.7 3D Jolt joint/buoyancy productivity). |
| `Ocean3D-Org/ocean3d-lite` | MIT (`CLEAR`) | `[VERIFIED-METADATA]` via `github_search.py` | Godot 4 buoyancy + physics-visual water sync pattern. **Posture:** *Concept Inspiration* — we implement a clean, lightweight, deterministic submerged-sample buoyancy solver tailored to plastic bottles, bamboo, wooden planks, buckets, and water transfer challenges. |
| `DAShoe1/Godot-Easy-Vehicle-Physics` | MIT (`CLEAR`) | `[VERIFIED-METADATA]` via `github_search.py` | Godot 4 vehicle physics patterns. **Posture:** *Concept Inspiration* — JUGAAD uses player-assembled `RigidBody3D` + `HingeJoint3D` motorized axles and rubber-band springs rather than a rigid 4-wheel car prefab, so any player contraption shape works organically. |
| `GodotGarden/contraption-game` | MIT (`CLEAR`) | `[VERIFIED-METADATA]` via `github_search.py` | Archived Godot 3 drag-and-drop physics sandbox. Confirms snapping & mode-switching UX pitfalls (must separate Construction Data from live Physics nodes so editing never accumulates float drift!). |
| `svdragster/Godot-Verlet-Solver` | MIT (`CLEAR`) | `[VERIFIED-METADATA]` via `github_search.py` | GDScript Verlet rope solver concept. Useful reference for visual sagging rope rendering alongside tension-only physics constraints. |
| *Tracer: A Forensic Framework for Detecting Fraudulent Speedruns from Game Replays* (Yoo & Kim, CHI PLAY 2025) | ACM (`10.1145/3744736.3749335`) | `[VERIFIED-METADATA]` via `paper_search.py` | Demonstrates why replay verification must check continuity, input timing plausibility, and invariant bounds rather than trusting client-emitted final metrics. Directly informs our server-side blueprint & control-timeline verifier. |
| Cross-Industry Patterns (Dynamic Batch Dispatch & Queue Relaxation) | BeenHere Cross-Industry Analyzer | `[INFERRED]` | Sliding-window batch matchmaking (2–5s windows) & bounded skill-window relaxation transfer cleanly to our Competitive Jugaad 1v1/group matchmaking queue. |

---

## 2. Asset Strategy & Licensing Clearance Decision

To ensure **zero copyright ambiguity**, cohesive stylized miniature Indian art direction, and a compact mobile download (< 50 MB):

- **3D Models & Textures:** 100% original procedural low-poly 3D geometry & vertex/surface PBR materials generated in-project (`mesh_factory.gd`), plus original SVG/PNG app icon, feature graphic, and UI vector badges created for this repository.
- **Audio & Music:** 100% original synthesized Indian-percussion music (Tabla/Dholak/Ghungroo/Tanpura/Pluck grooves) and physical material Foley SFX (bamboo, plastic, wood, metal, rubber band, spring, water, comedic fail, celebration stinger) generated cleanly via an original deterministic Python DSP pipeline (`tools/audio/generate_audio.py`) outputting CC0-clean / project-owned `.wav` assets routed through Godot's audio buses.
- **Engine & Runtime Dependencies:**
  - Godot Engine 4.7.2 (MIT License)
  - Jolt Physics (MIT License, bundled in Godot 4.7)
  - Node.js 22 runtime + MIT/ISC server dependencies (`ws`, `zod` or zero-dep native Node + `node:sqlite`)
- **Provenance Register:** Tracked in full in `docs/ASSET_LICENSING_REGISTER.md`.
