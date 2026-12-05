# JUGAAD — Make It Work — Game Design Document

**Version:** 1.0 · **Updated:** 2026-12-05 · [Architecture](ARCHITECTURE.md) · [Engine Decision](ENGINE_DECISION.md) · [Features](#feature-index) · [Decisions](#decisions) · [Change log](#change-log)

## Summary
**JUGAAD — Make It Work** is a physics-based competitive construction game celebrating everyday Indian ingenuity, resourcefulness, and playful engineering. Given a challenge objective and a fixed kit of ordinary household objects (bamboo, plastic bottles, bicycle wheels, rubber bands, ropes, buckets, umbrellas, small motors, fans, springs, hinges, pulleys, balloons, slippers, cardboard, and wooden planks), players invent wildly different machines inside a stylized miniature Indian diorama and compete offline or online with authoritative server replay verification.

| | |
|---|---|
| Genre and camera | Physics contraption construction & competitive engineering sandbox; miniature 3D diorama camera with 2.5D constrained-plane construction and pan/zoom/orbit preview |
| Audience | Casual mobile players, students, families, puzzle/engineering fans, streamers, and competitive builders |
| Platforms and input | Android-first (touch-first landscape, API 24 min / API 36 target) + Windows/Linux desktop testing (mouse/keyboard/gamepad) |
| Session | 1–4 minutes per challenge; 42 handcrafted campaign challenges + infinite Sandbox, Daily Jugaad, Competitive rooms, and Community Workshop |
| Engine | Godot 4.7.2 Standard (GDScript + Jolt Physics 3D, `gl_compatibility` renderer) + Node.js 22 authoritative verification backend |
| Scope | Complete commercial-quality launch build, backend, tests, and Google Play release package |
| References | *Bad Piggies* (modular vehicle/machine parts & tactile build-test loop), *Poly Bridge* (structural joints, stress & budget efficiency), *Fantastic Contraption* (multiple emergent physical solutions) |

## Pillars
1. **Same problem, same materials, completely different solutions.** Every challenge permits multiple valid physical designs (boats, catapults, ropeways, motorized climbers, buoyant rafts, counterweights); no challenge forces a single hidden solution.
2. **Tactile Indian miniature charm without clutter or clichés.** Warm terracotta rooftops, village ghats, monsoon lanes, railway arches, and school science fairs rendered cleanly so every component silhouette reads effortlessly on a 6-inch phone.
3. **Touch-first engineering without spreadsheet friction.** Drag, rotate, snap, link, tune within safe limits, undo/redo, and simulate in one tap—never burying players under CAD menus.
4. **Fair competition verified by physics, not popularity.** Competitive and Daily Jugaad scores come from authoritative server-side Godot simulation of submitted blueprints, never trusted client scores or subjective votes.
5. **Respect players' time and privacy.** Zero energy timers, zero pay-to-win upgrades, zero lootboxes, and 100% playable offline campaigns and local inventions without an account.

## Core loop
```
Observe visual challenge demo → Select & snap limited materials → Test in real-time physics
→ Observe emergent success/failure → Tweak & retry in 1 tap → Score medals / Share blueprint / Compete
```
- **Seconds:** Dragging parts onto snap nodes, seeing attachment previews, rotating, tuning motor RPM/rubber tension, hitting Play, feeling wood/plastic/spring/splash feedback.
- **Minutes:** Clearing challenges via multiple creative solutions, earning Bronze/Silver/Gold/Master medals, unlocking new components and cosmetic workshop themes.
- **Session and between sessions:** Mastering 42 campaign stages across 4 themes, chasing the standardized Daily Jugaad board, entering 1v1/group Competitive rooms or streamer Creator Rooms, and importing/sharing moderated Community Workshop designs.

## Feature index

| Feature | Status | Scope | Summary | Docs |
|---|---|---|---|---|
| Modular 16-part physics builder | implemented | Launch | 16 distinct materials with mass, buoyancy, friction, elasticity, torque, and breakable joints | [ARCHITECTURE](ARCHITECTURE.md) |
| 42-challenge campaign | implemented | Launch | Tutorials + Transportation, Construction, Mechanical Invention, and Survival stages | [ARCHITECTURE](ARCHITECTURE.md) |
| Sandbox & configurable climate | implemented | Launch | Unrestricted building with adjustable wind, rain, gravity, and terrain presets | [ARCHITECTURE](ARCHITECTURE.md) |
| Daily & Competitive Jugaad | implemented | Launch | Standardized seed, timed build + sim phases, authoritative server verification | [ARCHITECTURE](ARCHITECTURE.md) |
| Creator Rooms & Spectating | implemented | Launch | Host private rooms, choose challenges/rules, invite by code, watch replays | [ARCHITECTURE](ARCHITECTURE.md) |
| Moderated Community Workshop | implemented | Launch | Share, version, import, filter, and report inventions/challenges safely | [ARCHITECTURE](ARCHITECTURE.md) |
| Audio & tactile feedback | implemented | Launch | Synthesized Indian percussion stems, material Foley pools, trauma shake, hit-stop | [ARCHITECTURE](ARCHITECTURE.md) |
| Google Play release readiness | implemented | Launch | APK + AAB builds, store copy, privacy draft, icon, feature graphic, real screenshots | [ARCHITECTURE](ARCHITECTURE.md) |

## Screens and flow
`Splash/Load → First-Time Tutorial (or Main Menu) → Campaign / Sandbox / Multiplayer / Rankings / Profile / Settings / Accessibility / Privacy / Credits`  
`Challenge Select → Construction Workspace ⇄ Simulation & Controls → Results & Replay Playback → Retry/Edit or Next`

## Direction
- **Art & Visuals:** Stylized low-poly miniature Indian dioramas with crisp silhouette contrast (`4.5:1+` HUD text), colour-independent shape/pattern indicators on triggers and hazards, and four unlockable workshop bench themes.
- **Audio:** Original percussion-driven adaptive groove (Dholak/Tabla/Ghungroo + melodic pluck) that settles gently during careful building and energizes during simulation, paired with distinct wooden, plastic, metallic, elastic, spring, and comedic collapse SFX.
- **Accessibility & Fair Play:** Reduced-motion toggle (disables camera shake and particle bursts), configurable shake intensity (`0–100%`), UI scaling, colour-blind shape cues, offline-first play, and strict no-pay-to-win cosmetic-only workshop themes.

## Decisions

| ID | Date | Decision | Alternatives considered | Why | Affects |
|---|---|---|---|---|---|
| D-001 | 2026-12-05 | Use Godot 4.7.2 Standard (GDScript + Jolt Physics 3D, `gl_compatibility`) | Godot .NET + Klotho C#, Three.js + Rapier3D + Capacitor, Unity | Smallest mobile footprint, native APK/AAB CLI, reliable low-end GPU compatibility, identical headless server binary | Client, Verifier, Export |
| D-002 | 2026-12-05 | 3D miniature diorama presentation with constrained 2.5D XY physics plane + Z-lane collision separation | Free 6-DOF 3D placement | Eliminates frustrating depth alignment errors on phone touchscreens while keeping genuine 3D physics and visuals | Builder, Physics, Challenges |
| D-003 | 2026-12-05 | Authoritative verification via Node.js 22 + SQLite dispatching `godot --headless` | Trusting client scores or re-implementing physics in JS | Guarantees real Godot Jolt verification against cheating and cross-device float drift | Backend, Ranked Modes |
| D-004 | 2026-12-05 | 100% original procedural 3D meshes, icons, and synthesized Indian audio | Third-party CC-BY/store asset packs | Eliminates licensing ambiguity, keeps art & audio cohesive, and keeps APK/AAB compact | Assets, Licensing |

## Change log
**1.0 (2026-12-05):** Complete GDD locked for launch production (`D-001` through `D-004`).
