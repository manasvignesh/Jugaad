# Performance & Telemetry Report — JUGAAD: Make It Work

---

## 1. Frame-Time Benchmark (`tests/test_frame_budget.gd`)

Measured on desktop Windows 11 (`Godot Engine v4.7.2-stable`, `Jolt Physics`, 60Hz fixed physics tick, `test_frame_budget.gd` post-final physics edits):

- **Average Frame Time (`avg_ms`):** `0.21 ms`
- **95th Percentile (`p95_ms`):** `0.24 ms` (well below `16.6 ms` target budget for 60 FPS mobile targets)
- **99th Percentile (`p99_ms`):** `0.59 ms`
- **Observed Max Spike (`max_ms`):** `25.80 ms` (one-time first-frame Jolt/node initialization spike before steady-state loop; steady simulation runs `< 0.6 ms/frame`)
- **Exit Status:** `EXIT_PERF=0`

---

## 2. Rendering & Mobile Optimization Architecture

- **Renderer Selection:** Configured `GL Compatibility` (`gl_compatibility`) in `godot/project.godot` for both desktop and `.mobile`, alongside ETC2/ASTC VRAM texture compression (`import_etc2_astc=true`) to maximize hardware compatibility across affordable Android smartphones.
- **Deterministic Fixed-Timestep & Physics Interpolation:** `physics/common/physics_ticks_per_second=60`, `max_physics_steps_per_frame=4`, `physics_interpolation=true`. Verified invariant trajectory output between `--fixed-fps 30` and `--fixed-fps 144` (`rate_probe.gd`: `y=-8.222268`).
- **Allocation & GC Controls (`simulation_controller.gd`, `object_pool.gd`):**
  - Hailstorm/falling debris obstacles reuse a pre-allocated `ObjectPool` (`debris_pool` inside `debris_container`) instead of runtime `instantiate()` / `queue_free()` allocations.
  - Multi-stage impact burst FX cap concurrent nodes and clean up automatically via short timers.
- **Adaptive Quality & Battery Handling (`mobile_platform.gd`):**
  - Exposes Low / Medium / High runtime quality presets adjusting directional shadow softness, pixel scaling (`rendering_scaling_3d_scale`), and MSAA.
  - Binds `NOTIFICATION_APPLICATION_PAUSED` / `FOCUS_OUT` lifecycle signals to auto-flush atomic `user://` progress saves before OS background suspension.
  - Applies dynamic screen `DisplayServer.get_display_safe_area()` inset padding so notch/cutout phones never obscure top/bottom construction controls.
