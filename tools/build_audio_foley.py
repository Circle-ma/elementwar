#!/usr/bin/env python3
"""Element Wars v5 — Stage 3B 48kHz Stereo Audio Foley & Ambient Wind Bank Builder.

Synthesizes rich physical-modeling 48kHz stereo sound effects & seamless winter wind ambience
(filtered pink/brown noise, modal resonant glass/ceramic/brass partials, sub-bass punch,
paper rustle transients, subtle stereo Haas & lush hall tail), encoded via ffmpeg into
godot/assets/audio/*.ogg (normalized -16 LUFS, < 250 KB each).
"""
from __future__ import annotations

import json
import math
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np
from scipy import signal

REPO = Path(__file__).resolve().parent.parent
AUDIO_DIR = REPO / "godot" / "assets" / "audio"
SR = 48000


def write_wav_stereo(path: Path, stereo: np.ndarray) -> None:
    s = np.clip(stereo, -0.98, 0.98)
    pcm = (s * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def encode_ogg(wav_p: Path, ogg_p: Path, target_lufs: float = -16.0, kbps: int = 160) -> int:
    ogg_p.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
        "-i", str(wav_p),
        "-af", f"loudnorm=I={target_lufs}:TP=-1.5:LRA=11",
        "-ar", str(SR), "-ac", "2",
        "-c:a", "vorbis", "-strict", "-2", "-b:a", f"{kbps}k",
        str(ogg_p),
    ]
    subprocess.check_call(cmd)
    return ogg_p.stat().st_size


def add_stereo_reverb(mono: np.ndarray, wet: float = 0.28, decay_sec: float = 0.55) -> np.ndarray:
    n = len(mono)
    out_l = mono.copy()
    out_r = mono.copy()
    taps = [(0.017, 0.34), (0.029, 0.28), (0.043, 0.22), (0.067, 0.16), (0.097, 0.12), (0.141, 0.08)]
    for idx, (delay_s, gain) in enumerate(taps):
        d = int(delay_s * SR)
        g = gain * (0.72 ** (delay_s / max(0.08, decay_sec)))
        if d < n:
            if idx % 2 == 0:
                out_l[d:] += mono[:n - d] * g * wet * 1.4
                out_r[d:] += mono[:n - d] * g * wet * 0.85
            else:
                out_r[d:] += mono[:n - d] * g * wet * 1.4
                out_l[d:] += mono[:n - d] * g * wet * 0.85
    # Gentle air rolloff
    b, a = signal.butter(2, 9500 / (SR * 0.5), btype="low")
    out_l = signal.lfilter(b, a, out_l)
    out_r = signal.lfilter(b, a, out_r)
    st = np.stack([out_l, out_r], axis=1)
    peak = max(1e-6, float(np.max(np.abs(st))))
    return (st / peak * 0.86).astype(np.float32)


def pink_noise(n: int, rng: np.random.Generator) -> np.ndarray:
    white = rng.standard_normal(n).astype(np.float64)
    # Spectral 1/sqrt(f) pink shaping
    spec = np.fft.rfft(white)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    freqs[0] = 1.0
    spec /= np.sqrt(freqs)
    pink = np.fft.irfft(spec, n=n)
    return (pink / max(1e-6, float(np.max(np.abs(pink))))).astype(np.float32)


def modal_bell(t: np.ndarray, freq: float, partials: list[tuple[float, float, float]]) -> np.ndarray:
    acc = np.zeros_like(t, dtype=np.float32)
    for mult, amp, dec in partials:
        acc += (np.sin(2.0 * math.pi * freq * mult * t) * np.exp(-t * dec) * amp).astype(np.float32)
    return acc


def bp_filter(x: np.ndarray, lo: float, hi: float, order: int = 3) -> np.ndarray:
    sos = signal.butter(order, [max(25.0, lo) / (SR * 0.5), min(SR * 0.48, hi) / (SR * 0.5)], btype="bandpass", output="sos")
    return signal.sosfilt(sos, x).astype(np.float32)


def lp_filter(x: np.ndarray, cutoff: float, order: int = 3) -> np.ndarray:
    sos = signal.butter(order, min(SR * 0.48, cutoff) / (SR * 0.5), btype="lowpass", output="sos")
    return signal.sosfilt(sos, x).astype(np.float32)


def make_amb_frost_wind(rng: np.random.Generator) -> np.ndarray:
    dur = 12.0
    n = int(dur * SR)
    t = np.linspace(0.0, dur, n, endpoint=False, dtype=np.float32)
    nl = pink_noise(n, rng)
    nr = pink_noise(n, rng)
    # Slow breathing mountain breeze + delicate glass-ice high shimmer
    mod1 = 0.55 + 0.45 * np.sin(2.0 * math.pi * t / dur * 2.0)
    mod2 = 0.55 + 0.45 * np.sin(2.0 * math.pi * t / dur * 3.0 + 1.1)
    wl = bp_filter(nl, 140, 680) * mod1 * 0.65 + bp_filter(nl, 1800, 4200) * mod2 * 0.14
    wr = bp_filter(nr, 160, 740) * mod2 * 0.65 + bp_filter(nr, 1900, 4600) * mod1 * 0.14
    # Subtle crystalline distant chime glints
    for ch_t, ch_f in [(2.1, 1568.0), (5.8, 2093.0), (9.4, 1318.5)]:
        idx = int(ch_t * SR)
        seg_n = min(int(2.2 * SR), n - idx)
        ct = np.linspace(0.0, seg_n / SR, seg_n, dtype=np.float32)
        bell = modal_bell(ct, ch_f, [(1.0, 0.08, 1.8), (2.76, 0.04, 3.2)]) * np.minimum(1.0, ct * 40.0)
        wl[idx:idx + seg_n] += bell * 0.8
        wr[idx:idx + seg_n] += bell * 1.0
    # Seamless wrap crossfade over 1.2s
    fade = int(1.2 * SR)
    w = np.linspace(0.0, 1.0, fade, dtype=np.float32)
    env_h = np.sin(w * math.pi * 0.5)
    env_t = np.cos(w * math.pi * 0.5)
    wl[:fade] = wl[:fade] * env_h + wl[-fade:] * env_t
    wr[:fade] = wr[:fade] * env_h + wr[-fade:] * env_t
    out = np.stack([wl[:-fade], wr[:-fade]], axis=1)
    return (out / max(1e-6, float(np.max(np.abs(out)))) * 0.72).astype(np.float32)


def build_all() -> dict:
    rng = np.random.default_rng(20261220)
    specs: dict[str, tuple[np.ndarray, float]] = {}

    # Ambient winter sanctuary breeze (-24 LUFS bed)
    specs["amb_frost_wind"] = (make_amb_frost_wind(rng), -24.0)

    # Tactile cardstock click / ceramic stone tap
    t = np.linspace(0.0, 0.09, int(0.09 * SR), endpoint=False, dtype=np.float32)
    paper = bp_filter(rng.standard_normal(len(t)).astype(np.float32), 900, 4800) * np.exp(-t * 68.0) * 0.45
    tap = modal_bell(t, 1240.0, [(1.0, 0.5, 42.0), (2.1, 0.25, 65.0)])
    specs["sfx_click"] = (add_stereo_reverb(paper + tap, wet=0.18, decay_sec=0.18), -16.0)

    # Figurine lifted & set cleanly onto cotton-stone tile
    t = np.linspace(0.0, 0.18, int(0.18 * SR), endpoint=False, dtype=np.float32)
    thud = np.sin(2.0 * math.pi * (190.0 * np.exp(-t * 14.0) + 55.0) * t) * np.exp(-t * 28.0) * 0.75
    brush = bp_filter(pink_noise(len(t), rng), 700, 3200) * np.exp(-t * 36.0) * 0.35
    specs["sfx_move"] = (add_stereo_reverb(thud + brush, wet=0.22, decay_sec=0.22), -15.0)

    # Heavy shove / stone-and-brass slam
    t = np.linspace(0.0, 0.34, int(0.34 * SR), endpoint=False, dtype=np.float32)
    sub = np.sin(2.0 * math.pi * (165.0 * np.exp(-t * 9.0) + 38.0) * t) * np.exp(-t * 11.0) * 0.92
    cr = bp_filter(rng.standard_normal(len(t)).astype(np.float32), 280, 3800) * np.exp(-t * 22.0) * 0.55
    specs["sfx_push"] = (add_stereo_reverb(sub + cr, wet=0.30, decay_sec=0.45), -14.0)

    # Crystalline origami ice shatter & glass chime
    t = np.linspace(0.0, 0.52, int(0.52 * SR), endpoint=False, dtype=np.float32)
    ice = modal_bell(t, 1760.0, [(1.0, 0.45, 7.5), (1.498, 0.35, 9.0), (2.756, 0.28, 12.0), (4.12, 0.18, 16.0)])
    shimmer = bp_filter(rng.standard_normal(len(t)).astype(np.float32), 4500, 12000) * np.exp(-t * 16.0) * 0.40
    specs["sfx_frost"] = (add_stereo_reverb(ice + shimmer, wet=0.42, decay_sec=0.65), -15.0)

    # Crisp electric paper-lightning arc
    t = np.linspace(0.0, 0.32, int(0.32 * SR), endpoint=False, dtype=np.float32)
    crack = bp_filter(rng.standard_normal(len(t)).astype(np.float32), 1800, 10500) * np.exp(-t * 22.0) * 0.72
    buzz = np.sign(np.sin(2.0 * math.pi * (580.0 - 380.0 * t / 0.32) * t)) * 0.22 * np.exp(-t * 14.0)
    specs["sfx_spark"] = (add_stereo_reverb(crack + buzz, wet=0.28, decay_sec=0.38), -15.0)

    # Thunderous Overload shockwave
    t = np.linspace(0.0, 0.68, int(0.68 * SR), endpoint=False, dtype=np.float32)
    ov_sub = np.sin(2.0 * math.pi * (140.0 * np.exp(-t * 6.0) + 32.0) * t) * np.exp(-t * 5.2) * 0.95
    ov_arc = bp_filter(rng.standard_normal(len(t)).astype(np.float32), 1200, 11000) * np.exp(-t * 11.0) * 0.70
    ov_ring = modal_bell(t, 440.0, [(1.0, 0.24, 4.5), (1.5, 0.16, 5.5), (2.7, 0.12, 8.0)])
    specs["sfx_overload"] = (add_stereo_reverb(ov_sub + ov_arc + ov_ring, wet=0.42, decay_sec=0.80), -13.0)

    # Warm roaring paper-flame whoosh
    t = np.linspace(0.0, 0.44, int(0.44 * SR), endpoint=False, dtype=np.float32)
    env = np.sin(np.pi * np.clip(t / 0.44, 0, 1)) ** 0.7
    fl = bp_filter(pink_noise(len(t), rng), 180, 1600) * env * 0.85
    crackle = bp_filter(rng.standard_normal(len(t)).astype(np.float32), 2600, 7500) * (rng.random(len(t)) > 0.992) * 2.2
    specs["sfx_fire"] = (add_stereo_reverb(fl + crackle, wet=0.30, decay_sec=0.48), -15.0)

    # Explosive Flashover detonation
    t = np.linspace(0.0, 0.70, int(0.70 * SR), endpoint=False, dtype=np.float32)
    bo = np.sin(2.0 * math.pi * (180.0 * np.exp(-t * 7.0) + 34.0) * t) * np.exp(-t * 4.8) * 0.95
    who = lp_filter(pink_noise(len(t), rng), 2400) * np.exp(-t * 4.2) * 0.72
    specs["sfx_flashover"] = (add_stereo_reverb(bo + who, wet=0.40, decay_sec=0.78), -13.0)

    # Clear water splash
    t = np.linspace(0.0, 0.36, int(0.36 * SR), endpoint=False, dtype=np.float32)
    sp = bp_filter(pink_noise(len(t), rng), 450, 4200) * np.sin(np.pi * t / 0.36) * np.exp(-t * 6.5) * 0.75
    drop = np.sin(2.0 * math.pi * (380.0 + 480.0 * t / 0.36) * t) * np.exp(-t * 16.0) * 0.25
    specs["sfx_water"] = (add_stereo_reverb(sp + drop, wet=0.36, decay_sec=0.45), -16.0)

    # Acid/blight hiss
    t = np.linspace(0.0, 0.42, int(0.42 * SR), endpoint=False, dtype=np.float32)
    hi = bp_filter(rng.standard_normal(len(t)).astype(np.float32), 1800, 6800) * np.sin(np.pi * t / 0.42) * 0.65
    specs["sfx_blight"] = (add_stereo_reverb(hi, wet=0.28, decay_sec=0.42), -16.0)

    # Resonant magnetic brass hum & snap
    t = np.linspace(0.0, 0.46, int(0.46 * SR), endpoint=False, dtype=np.float32)
    mag = modal_bell(t, 220.0, [(1.0, 0.42, 4.0), (2.0, 0.30, 5.2), (3.0, 0.20, 6.8)]) * (1.0 + 0.25 * np.sin(2 * math.pi * 24 * t))
    snap = np.sin(2.0 * math.pi * (520.0 - 300.0 * t / 0.46) * t) * np.exp(-t * 18.0) * 0.45
    specs["sfx_magnet"] = (add_stereo_reverb(mag + snap, wet=0.34, decay_sec=0.55), -15.0)

    # Delicate champagne-gold flux / chime resonance
    t = np.linspace(0.0, 0.65, int(0.65 * SR), endpoint=False, dtype=np.float32)
    ch = modal_bell(t, 880.0, [(1.0, 0.45, 4.2), (1.5, 0.32, 5.0), (2.0, 0.20, 6.2), (3.0, 0.14, 7.5)])
    specs["sfx_flux"] = (add_stereo_reverb(ch, wet=0.45, decay_sec=0.72), -16.0)

    # Rich celestial harp chord
    t = np.linspace(0.0, 1.10, int(1.10 * SR), endpoint=False, dtype=np.float32)
    chord = np.zeros_like(t)
    for idx, f in enumerate((523.25, 659.25, 783.99, 1046.50, 1318.51)):
        st = int(idx * 0.055 * SR)
        if st < len(t):
            lt = t[:len(t) - st]
            chord[st:] += modal_bell(lt, f, [(1.0, 0.28, 2.8), (2.0, 0.12, 4.5)]) * np.minimum(1.0, lt * 60.0)
    specs["sfx_chime"] = (add_stereo_reverb(chord, wet=0.50, decay_sec=0.88), -15.0)

    # Victory fanfare arpeggio (luminous celesta + harp)
    t = np.linspace(0.0, 1.65, int(1.65 * SR), endpoint=False, dtype=np.float32)
    vic = np.zeros_like(t)
    for idx, f in enumerate((523.25, 659.25, 783.99, 987.77, 1318.51)):
        st = int(idx * 0.095 * SR)
        lt = t[:len(t) - st]
        vic[st:] += modal_bell(lt, f, [(1.0, 0.34, 1.9), (2.0, 0.16, 3.2), (3.0, 0.08, 4.8)]) * np.minimum(1.0, lt * 55.0)
    specs["sfx_victory"] = (add_stereo_reverb(vic, wet=0.52, decay_sec=1.05), -14.0)

    # Poetic minor defeat cadence
    t = np.linspace(0.0, 1.45, int(1.45 * SR), endpoint=False, dtype=np.float32)
    dft = np.zeros_like(t)
    for idx, f in enumerate((392.0, 349.23, 311.13, 261.63)):
        st = int(idx * 0.14 * SR)
        lt = t[:len(t) - st]
        dft[st:] += modal_bell(lt, f, [(1.0, 0.34, 2.1), (2.0, 0.12, 3.6)]) * np.minimum(1.0, lt * 45.0)
    specs["sfx_defeat"] = (add_stereo_reverb(dft, wet=0.48, decay_sec=0.95), -15.0)

    sizes = {}
    with tempfile.TemporaryDirectory() as td:
        td_p = Path(td)
        for name, (stereo, lufs) in specs.items():
            wp = td_p / f"{name}.wav"
            op = AUDIO_DIR / f"{name}.ogg"
            write_wav_stereo(wp, stereo)
            sz = encode_ogg(wp, op, target_lufs=lufs, kbps=160)
            sizes[op.name] = sz
            print(f"ENCODED {op.name}: {sz // 1024}KB")
    return sizes


if __name__ == "__main__":
    sizes = build_all()
    print(json.dumps({"ok": True, "count": len(sizes), "files": sizes}, indent=2))
