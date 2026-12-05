# Engine, Renderer, and Physics Verification Architecture Decision

**Project:** JUGAAD — Make It Work  
**Status:** Accepted  
**Target Platforms:** Android (first-class, API 24 min / API 36 target), Desktop (Windows/Linux for development, QA, and replay verification)

---

## 1. Engine Selection: Godot 4.7.2 (Standard GDScript)

We evaluated four candidate stacks for **JUGAAD — Make It Work**:

| Candidate | Android Performance & Footprint | 3D Diorama + Physics Support | Competitive Server Verification | Export Pipeline | Verdict |
|---|---|---|---|---|---|
| **Godot 4.7.2 Standard (GDScript + Jolt 3D)** | Native C++ engine; ~35–45 MB APK/AAB; smooth 30–60 FPS on budget Mali/Adreno GPUs | Native `Node3D`, `Jolt Physics` (`RigidBody3D`, joints, ray/shape queries), `Camera3D`, stylized materials & shaders | Headless `godot --headless` runs the exact same physics scenes and GDScript challenge evaluator on the authoritative server | Built-in CLI `--export-release` for Android `.apk` and `.aab`, plus Windows/Linux | **Selected** |
| Godot 4.7.2 .NET (C# + Klotho FP64) | Larger runtime (~90+ MB APK), extra AOT build complexity | Custom `FPPhysicsWorld` lacks Godot's out-of-box 3D joints, buoyancy, and collider ecosystem without extensive custom authoring | Bit-identical cross-platform FP64 determinism | No Web export; heavier Android template setup | Rejected (too heavy for budget mobile & high integration risk for 3D multi-joint contraptions) |
| Three.js + Rapier3D (`compat`) + Capacitor WebView | WebView memory overhead & JS GC hitches on 2–3 GB RAM Android phones | Good WebGL 3D, requires manual React/HTML HUD bridging & native WebGL reliability across cheap Android drivers | Deterministic WASM (`enhanced-determinism`), easy Node reuse | Requires Capacitor Gradle wrapper; loses native Godot toolchain | Rejected (inferior low-end Android thermal/memory profile vs native Godot) |
| Unity 6.3 LTS | Native mobile runtime; larger binary footprint & licensing/royalty thresholds | Mature 3D/2D physics | Requires headless Unity Dedicated Server license/build | Heavy editor & CLI licensing | Rejected (Godot preferred, lighter, MIT) |

---

## 2. Renderer Selection: Godot Compatibility (`gl_compatibility` / GLES3)

- **Decision:** `rendering/renderer/rendering_method = "gl_compatibility"` with **AgX/ACES-calibrated stylized lighting** and mobile texture/mesh budgets.
- **Why:**
  1. Targets affordable Android smartphones (budget MediaTek/Snapdragon/Unisoc GPUs where Vulkan Mobile driver bugs or shader compile hitches often degrade frame stability).
  2. Guarantees visual parity across Android devices, Windows/Linux desktop playtesting, and automated software/GPU screenshot capture.
  3. Supports user-configurable quality tiers (`Eco 30 FPS`, `Balanced`, `High 60 FPS`) with scaled shadow resolution, particle density, and render scale (`0.75x`–`1.0x`).

---

## 3. Physics Consistency & Authoritative Verification Architecture

As established in our engineering specification, **floating-point physics (`Jolt Physics` on ARM64 Android vs x86_64 Linux/Windows servers) must NOT be assumed bit-for-bit deterministic across heterogeneous CPUs**.

We enforce competitive integrity through a **Blueprint + Authoritative Headless Verification** architecture:

1. **Client Simulation (Immediate 60 FPS Feedback):**
   - Fixed timestep `physics_ticks_per_second = 60` (`max_physics_steps_per_frame = 4`), `physics_interpolation = true`.
   - Deterministic `RandomNumberGenerator` seeded from the server-issued match/daily challenge seed (`seed`).
   - Canonical component & joint instantiation order (sorted lexicographically by component `id` before creating `RigidBody3D` / `Joint3D` nodes) so local retries behave consistently.
   - Records timed player actions (motor toggles, latch releases, fan boost switches) as integer physics tick events (`tick`, `control_id`, `value`).

2. **Authoritative Verification (Ranked, Daily Jugaad, Competitive 1v1/Group, Creator Rooms):**
   - The client **never** submits an authoritative score.
   - Instead, the client submits a signed/authenticated **Construction Blueprint + Control Timeline JSON**.
   - The backend server (`Node.js 22` + `SQLite`) validates:
     - Match version compatibility (`ruleset_version`)
     - Material inventory budgets & unlock/rule limits
     - Placement bounds, impossible overlap checks, joint connectivity, and parameter clamping
     - Rate limits & anti-tampering nonce/token checks
   - The backend then dispatches the submission to an isolated **`godot --headless` Authoritative Verifier** running the exact challenge scene and scoring rules on server hardware.
   - The authoritative verifier produces the official pass/fail, completion tick, efficiency metrics, score, and compressed **verified replay keyframe trace**, which the backend persists and distributes to leaderboards and opponents.
