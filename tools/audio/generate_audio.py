"""Original procedural audio generator for JUGAAD -- Make It Work.

Generates 100% original synthesized Indian-percussion music loops and
material-specific physical Foley SFX as 16-bit PCM WAV files with safe
headroom (<= -1.5 dBFS). Zero third-party samples or copyrighted loops.
"""

from __future__ import annotations

import math
import os
import wave
from pathlib import Path

import numpy as np

SR = 44100


def write_wav(path: Path, samples: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    peak = float(np.max(np.abs(samples))) if samples.size else 1.0
    if peak > 0.84:
        samples = samples * (0.84 / peak)
    pcm = np.clip(samples * 32767.0, -32767, 32767).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def env_exp(n: int, attack_s: float, decay_s: float) -> np.ndarray:
    t = np.arange(n, dtype=np.float64) / SR
    att = np.minimum(1.0, t / max(attack_s, 1e-4))
    dec = np.exp(-t / max(decay_s, 1e-4))
    return att * dec


def synth_tabla_dayan(n: int, base_hz: float = 293.66, pitch_drop: float = 1.25) -> np.ndarray:
    t = np.arange(n, dtype=np.float64) / SR
    # Exponential pitch glide + harmonic modal ratios typical of tuned membrane
    f = base_hz * (1.0 + (pitch_drop - 1.0) * np.exp(-t / 0.025))
    phase = 2.0 * np.pi * np.cumsum(f) / SR
    body = 0.65 * np.sin(phase) + 0.28 * np.sin(2.0 * phase) + 0.14 * np.sin(3.01 * phase)
    click = 0.25 * np.sin(2.0 * np.pi * 1650.0 * t) * np.exp(-t / 0.008)
    return (body + click) * env_exp(n, 0.002, 0.14)


def synth_tabla_bayan(n: int, start_hz: float = 148.0, end_hz: float = 82.0) -> np.ndarray:
    t = np.arange(n, dtype=np.float64) / SR
    f = end_hz + (start_hz - end_hz) * np.exp(-t / 0.065)
    phase = 2.0 * np.pi * np.cumsum(f) / SR
    body = 0.85 * np.sin(phase) + 0.22 * np.sin(1.98 * phase)
    return body * env_exp(n, 0.004, 0.22)


def synth_ghungroo(n: int, rng: np.random.Generator) -> np.ndarray:
    t = np.arange(n, dtype=np.float64) / SR
    noise = rng.normal(0.0, 1.0, n)
    # Sum metallic high partials + air
    bells = (
        0.35 * np.sin(2.0 * np.pi * 4320.0 * t)
        + 0.30 * np.sin(2.0 * np.pi * 5890.0 * t)
        + 0.22 * np.sin(2.0 * np.pi * 7410.0 * t)
        + 0.25 * noise
    )
    return bells * env_exp(n, 0.001, 0.045)


def synth_pluck(n: int, freq: float, bright: float = 0.45) -> np.ndarray:
    t = np.arange(n, dtype=np.float64) / SR
    # Plucked string harmonic stack with progressive high-harmonic damping
    sig = np.zeros(n, dtype=np.float64)
    for k in range(1, 7):
        amp = (1.0 / (k ** 1.25)) * np.exp(-t * (1.2 + k * (1.5 - bright)))
        sig += amp * np.sin(2.0 * np.pi * freq * k * t)
    return sig * env_exp(n, 0.003, 0.42) * 0.45


def mix_at(buf: np.ndarray, hit: np.ndarray, start_idx: int, gain: float = 1.0) -> None:
    end = min(buf.size, start_idx + hit.size)
    if start_idx < buf.size and end > start_idx:
        buf[start_idx:end] += gain * hit[: end - start_idx]


def generate_music(out_dir: Path, rng: np.random.Generator) -> None:
    # 112 BPM, 8 bars of 4/4 (32 beats) => exact seamless loop
    bpm = 112.0
    beat_s = 60.0 / bpm
    total_beats = 32
    total_samples = int(round(total_beats * beat_s * SR))
    t = np.arange(total_samples, dtype=np.float64) / SR

    # Raag Bhupali (C4 major pentatonic: C4, D4, E4, G4, A4, C5)
    notes = {
        "C3": 130.81,
        "G3": 196.00,
        "C4": 261.63,
        "D4": 293.66,
        "E4": 329.63,
        "G4": 392.00,
        "A4": 440.00,
        "C5": 523.25,
    }

    # Soft Tanpura-style drone (Sa + Pa)
    drone = (
        0.07 * np.sin(2.0 * np.pi * notes["C3"] * t)
        + 0.04 * np.sin(2.0 * np.pi * notes["G3"] * t)
        + 0.025 * np.sin(2.0 * np.pi * notes["C4"] * t) * (0.7 + 0.3 * np.sin(2.0 * np.pi * 0.35 * t))
    )

    workshop = drone.copy()
    sim = drone.copy()

    eighth_s = beat_s * 0.5
    total_eighths = total_beats * 2
    hit_len = int(0.45 * SR)
    mel_len = int(0.65 * SR)

    melody_workshop = [
        "C4", None, "E4", None, "G4", None, "E4", "D4",
        "C4", None, "D4", "E4", "G4", None, "A4", None,
        "C5", None, "A4", "G4", "E4", None, "G4", None,
        "E4", "D4", "C4", None, "G3", None, "C4", None,
        "C4", None, "E4", "G4", "A4", None, "G4", None,
        "E4", None, "D4", "E4", "C4", None, None, None,
        "G4", None, "A4", "C5", "A4", None, "G4", "E4",
        "D4", None, "E4", "D4", "C4", None, None, None,
    ]

    melody_sim = [
        "C4", "E4", "G4", "E4", "A4", "G4", "E4", "D4",
        "C4", "D4", "E4", "G4", "C5", "A4", "G4", "E4",
        "G4", "A4", "C5", "A4", "G4", "E4", "D4", "E4",
        "C4", "G4", "E4", "D4", "C4", "G3", "C4", "E4",
        "G4", "G4", "A4", "C5", "A4", "G4", "E4", "G4",
        "A4", "G4", "E4", "D4", "C4", "D4", "E4", "G4",
        "C5", "A4", "G4", "E4", "D4", "E4", "G4", "A4",
        "G4", "E4", "D4", "C4", "G3", "C4", "D4", "E4",
    ]

    for i in range(total_eighths):
        idx = int(round(i * eighth_s * SR))
        step = i % 16

        # Workshop groove: gentle Teentaal-flavored pulse
        if step in (0, 6, 8, 12):
            mix_at(workshop, synth_tabla_bayan(hit_len), idx, 0.36)
        if step in (0, 2, 4, 8, 10, 14):
            mix_at(workshop, synth_tabla_dayan(hit_len, 293.66 if step % 4 == 0 else 329.63), idx, 0.25)
        if step in (4, 12):
            mix_at(workshop, synth_ghungroo(int(0.12 * SR), rng), idx, 0.10)
        note_w = melody_workshop[i % len(melody_workshop)]
        if note_w:
            mix_at(workshop, synth_pluck(mel_len, notes[note_w], 0.4), idx, 0.42)

        # Simulation groove: driving Dholak/Tabla + Ghungroo + bright melody
        if step in (0, 3, 6, 8, 11, 14):
            mix_at(sim, synth_tabla_bayan(hit_len, 165.0, 78.0), idx, 0.44)
        if step % 2 == 0 or step in (7, 15):
            mix_at(sim, synth_tabla_dayan(hit_len, 329.63 if step % 4 == 0 else 293.66), idx, 0.34)
        if step % 2 == 1:
            mix_at(sim, synth_ghungroo(int(0.10 * SR), rng), idx, 0.16)
        note_s = melody_sim[i % len(melody_sim)]
        if note_s:
            mix_at(sim, synth_pluck(int(0.38 * SR), notes[note_s], 0.68), idx, 0.45)

    # Crossfade last 20 ms into start for sample-accurate loop click suppression
    fade_n = int(0.02 * SR)
    for track in (workshop, sim):
        w = np.linspace(0.0, 1.0, fade_n)
        track[:fade_n] = track[:fade_n] * w + track[-fade_n:] * (1.0 - w)

    write_wav(out_dir / "music_workshop.wav", workshop)
    write_wav(out_dir / "music_simulation.wav", sim)


def generate_sfx(out_dir: Path, rng: np.random.Generator) -> None:
    # 1. Snap click
    n = int(0.09 * SR)
    t = np.arange(n) / SR
    snap = (0.65 * np.sin(2 * np.pi * 1180 * t) + 0.45 * np.sin(2 * np.pi * 1860 * t)) * env_exp(n, 0.001, 0.014)
    write_wav(out_dir / "sfx_snap_click.wav", snap)

    # 2. UI tap
    n = int(0.06 * SR)
    t = np.arange(n) / SR
    ui = (0.6 * np.sin(2 * np.pi * 780 * t) + 0.3 * np.sin(2 * np.pi * 1170 * t)) * env_exp(n, 0.001, 0.012)
    write_wav(out_dir / "sfx_ui_tap.wav", ui)

    # 3. Undo
    n = int(0.14 * SR)
    t = np.arange(n) / SR
    f = 640.0 * np.exp(-t / 0.08) + 210.0
    undo = 0.55 * np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(n, 0.002, 0.045)
    write_wav(out_dir / "sfx_undo.wav", undo)

    # 4. Wood / Bamboo hit
    n = int(0.18 * SR)
    t = np.arange(n) / SR
    wood = (
        0.65 * np.sin(2 * np.pi * 340 * t)
        + 0.42 * np.sin(2 * np.pi * 695 * t)
        + 0.18 * rng.normal(0, 1, n) * np.exp(-t / 0.008)
    ) * env_exp(n, 0.001, 0.032)
    write_wav(out_dir / "sfx_hit_wood.wav", wood)

    # 5. Plastic bottle hollow bonk
    n = int(0.20 * SR)
    t = np.arange(n) / SR
    f = 220 + 180 * np.exp(-t / 0.018)
    plastic = 0.72 * np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(n, 0.002, 0.055)
    write_wav(out_dir / "sfx_hit_plastic.wav", plastic)

    # 6. Metal hinge/spring ping
    n = int(0.32 * SR)
    t = np.arange(n) / SR
    metal = (
        0.55 * np.sin(2 * np.pi * 1120 * t)
        + 0.35 * np.sin(2 * np.pi * 2390 * t)
        + 0.25 * np.sin(2 * np.pi * 3620 * t)
    ) * env_exp(n, 0.001, 0.085)
    write_wav(out_dir / "sfx_hit_metal.wav", metal)

    # 7. Elastic rubber band twang
    n = int(0.30 * SR)
    t = np.arange(n) / SR
    f = 185 + 140 * np.sin(2 * np.pi * 16 * t) * np.exp(-t / 0.12)
    elastic = 0.62 * np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(n, 0.003, 0.10)
    write_wav(out_dir / "sfx_elastic_stretch.wav", elastic)

    # 8. Spring boing
    n = int(0.38 * SR)
    t = np.arange(n) / SR
    f = 260 + 210 * np.sin(2 * np.pi * 18 * t) * np.exp(-t / 0.16)
    boing = (0.65 * np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.2 * np.sin(4 * np.pi * np.cumsum(f) / SR)) * env_exp(n, 0.002, 0.14)
    write_wav(out_dir / "sfx_spring_boing.wav", boing)

    # 9. Water splash
    n = int(0.42 * SR)
    t = np.arange(n) / SR
    noise = rng.normal(0, 1, n)
    # Simple moving-average smoothing + bubble pops
    kernel = np.ones(18) / 18.0
    smooth = np.convolve(noise, kernel, mode="same")
    bubbles = 0.25 * np.sin(2 * np.pi * (420 + 600 * t) * t) * np.exp(-((t - 0.12) ** 2) / 0.004)
    splash = (0.75 * smooth * env_exp(n, 0.01, 0.14) + bubbles)
    write_wav(out_dir / "sfx_water_splash.wav", splash)

    # 10. Balloon pop
    n = int(0.16 * SR)
    t = np.arange(n) / SR
    pop = (0.9 * rng.normal(0, 1, n) * env_exp(n, 0.0005, 0.016)) + 0.35 * np.sin(2 * np.pi * 160 * t) * env_exp(n, 0.001, 0.025)
    write_wav(out_dir / "sfx_balloon_pop.wav", pop)

    # 11. Motor hum loop (1.0s exact integer cycles)
    n = SR
    t = np.arange(n) / SR
    motor = (
        0.24 * np.sin(2 * np.pi * 92.0 * t)
        + 0.16 * np.sin(2 * np.pi * 184.0 * t)
        + 0.09 * np.sin(2 * np.pi * 276.0 * t)
        + 0.04 * np.sin(2 * np.pi * 460.0 * t)
    )
    write_wav(out_dir / "sfx_motor_loop.wav", motor)

    # 12. Comedic failure
    n = int(0.75 * SR)
    t = np.arange(n) / SR
    f = 420.0 * np.exp(-t / 0.28) + 95.0
    slide = 0.52 * np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(n, 0.008, 0.28)
    clatter = 0.22 * synth_tabla_dayan(int(0.15 * SR), 190.0)
    mix_at(slide, clatter, int(0.24 * SR), 0.7)
    write_wav(out_dir / "sfx_fail_comedy.wav", slide)

    # 13. Victory stinger (Raag Bhupali celebration)
    n = int(1.15 * SR)
    win = np.zeros(n, dtype=np.float64)
    arp = [(0.00, 261.63), (0.10, 329.63), (0.20, 392.00), (0.30, 523.25), (0.44, 659.25)]
    for onset, hz in arp:
        mix_at(win, synth_pluck(int(0.65 * SR), hz, 0.8), int(onset * SR), 0.72)
    mix_at(win, synth_tabla_bayan(int(0.3 * SR)), 0, 0.55)
    mix_at(win, synth_tabla_dayan(int(0.25 * SR), 329.63), int(0.15 * SR), 0.45)
    mix_at(win, synth_ghungroo(int(0.2 * SR), rng), int(0.30 * SR), 0.35)
    write_wav(out_dir / "sfx_victory_stinger.wav", win)

    # 14. Gentle rooftop/street breeze ambience loop (3.0s)
    n = 3 * SR
    raw = rng.normal(0, 1, n)
    breeze = np.convolve(raw, np.ones(160) / 160.0, mode="same") * 0.35
    fade_n = int(0.1 * SR)
    w = np.linspace(0.0, 1.0, fade_n)
    breeze[:fade_n] = breeze[:fade_n] * w + breeze[-fade_n:] * (1.0 - w)
    write_wav(out_dir / "sfx_ambience_rooftop.wav", breeze)


def main() -> None:
    root = Path(__file__).resolve().parents[2]
    audio_dir = root / "godot" / "assets" / "audio"
    rng = np.random.default_rng(20261205)
    generate_music(audio_dir, rng)
    generate_sfx(audio_dir, rng)
    files = sorted(p.name for p in audio_dir.glob("*.wav"))
    print(f"Generated {len(files)} audio files in {audio_dir}: {', '.join(files)}")


if __name__ == "__main__":
    main()
