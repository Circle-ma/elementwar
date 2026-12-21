#!/usr/bin/env python3
"""Element Wars v5 — Stage 4B Biome BGM (Lyria 3 REST v1beta) & Stereo Ambience .ogg Builder.

Generates:
  - godot/assets/audio/bgm_temperate.ogg  (Lyria 3 sunlit Kyoto/Mediterranean chamber BGM)
  - godot/assets/audio/bgm_arid.ogg       (Lyria 3 dramatic desert-forge rhythmic bronze/cello BGM)
  - godot/assets/audio/bgm_boss.ogg       (Lyria 3 epic clockwork-brass & taiko boss theme)
  - godot/assets/audio/amb_temperate_water.ogg (48kHz stereo looping aqueduct stream + breeze)
  - godot/assets/audio/amb_arid_forge.ogg      (48kHz stereo looping forge crackle + desert wind)
"""
from __future__ import annotations

import base64
import json
import math
import os
import subprocess
import tempfile
import urllib.error
import urllib.request
import wave
from pathlib import Path

import numpy as np

REPO_ROOT = Path(__file__).resolve().parent.parent
AUDIO_DIR = REPO_ROOT / "godot" / "assets" / "audio"
API_REVISION = "2026-05-20"
SR = 48000


def load_api_key() -> str:
    key = os.environ.get("GEMINI_API_KEY", "").strip()
    if key:
        return key
    env_file = REPO_ROOT / ".env"
    if env_file.exists():
        for raw in env_file.read_text(encoding="utf-8", errors="ignore").splitlines():
            ln = raw.strip()
            if ln and not ln.startswith("#") and "=" in ln:
                k, v = ln.split("=", 1)
                if k.strip() == "GEMINI_API_KEY":
                    return v.strip().strip('"').strip("'")
    return ""


def encode_seamless_ogg(src_audio: Path, dst_ogg: Path, crossfade_sec: float = 2.5) -> None:
    probe = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "default=nw=1:nk=1", str(src_audio)],
        capture_output=True, text=True, check=True,
    )
    dur = float(probe.stdout.strip())
    fade = min(crossfade_sec, max(0.5, dur * 0.15))
    body_dur = max(4.0, dur - fade)
    # Tail [dur-fade..dur] crossfades seamlessly into head [0..fade], followed by mid [fade..dur-fade]
    fc = (
        f"[0:a]aformat=sample_rates={SR}:channel_layouts=stereo,asplit=3[head][mid][tail];"
        f"[head]atrim=start=0:end={fade:.4f},asetpts=PTS-STARTPTS[h];"
        f"[mid]atrim=start={fade:.4f}:end={body_dur:.4f},asetpts=PTS-STARTPTS[m];"
        f"[tail]atrim=start={body_dur:.4f}:end={dur:.4f},asetpts=PTS-STARTPTS[t];"
        f"[t][h]acrossfade=d={fade:.4f}:c1=qsin:c2=qsin[seam];"
        f"[seam][m]concat=n=2:v=0:a=1[joined];"
        f"[joined]loudnorm=I=-16:TP=-1.5:LRA=11[out]"
    )
    subprocess.run(
        [
            "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(src_audio),
            "-filter_complex", fc, "-map", "[out]",
            "-ar", str(SR), "-ac", "2", "-c:a", "vorbis", "-strict", "-2", "-b:a", "192k",
            str(dst_ogg),
        ],
        capture_output=True, text=True, check=True,
    )


def find_audio_blob(obj: object) -> tuple[bytes, str] | None:
    if isinstance(obj, dict):
        if obj.get("type") == "audio" and obj.get("data"):
            return base64.b64decode(obj["data"]), str(obj.get("mime_type", "audio/mpeg"))
        inline = obj.get("inlineData")
        if isinstance(inline, dict) and inline.get("data") and str(inline.get("mimeType", "")).startswith("audio/"):
            return base64.b64decode(inline["data"]), str(inline["mimeType"])
        for v in obj.values():
            res = find_audio_blob(v)
            if res:
                return res
    elif isinstance(obj, list):
        for item in reversed(obj):
            res = find_audio_blob(item)
            if res:
                return res
    return None


def generate_lyria_bgm(api_key: str, out_name: str, prompt: str) -> bool:
    dst = AUDIO_DIR / out_name
    if dst.exists() and dst.stat().st_size > 200_000:
        print(f"SKIP existing Lyria {out_name} ({dst.stat().st_size // 1024}KB)")
        return True
    url = "https://generativelanguage.googleapis.com/v1beta/interactions"
    for model in ("lyria-3-clip-preview", "lyria-3.5"):
        payload = {
            "model": model,
            "input": [{"type": "text", "text": prompt}],
        }
        req = urllib.request.Request(
            url,
            data=json.dumps(payload).encode("utf-8"),
            headers={
                "Content-Type": "application/json",
                "x-goog-api-key": api_key,
                "Api-Revision": API_REVISION,
            },
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=180) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            found = find_audio_blob(data)
            if not found:
                print(f"WARN Lyria ({model}) empty audio for {out_name}: keys={list(data.keys())}")
                continue
            raw_bytes, mime = found
            ext = ".wav" if "wav" in mime else ".mp3"
            with tempfile.TemporaryDirectory() as td:
                raw_p = Path(td) / f"raw{ext}"
                raw_p.write_bytes(raw_bytes)
                encode_seamless_ogg(raw_p, dst)
            print(f"LYRIA_OK {out_name} ({model}): {dst.stat().st_size // 1024}KB", flush=True)
            return True
        except urllib.error.HTTPError as exc:
            body = exc.read().decode("utf-8", errors="ignore")[:300]
            print(f"WARN Lyria ({model}) HTTP {exc.code} for {out_name}: {body}", flush=True)
        except Exception as exc:
            print(f"WARN Lyria ({model}) failed for {out_name}: {exc}", flush=True)
    return False


def write_wav_to_ogg(stereo: np.ndarray, dst_ogg: Path, bitrate: str = "160k") -> None:
    peak = float(np.max(np.abs(stereo))) + 1e-9
    clipped = np.clip(stereo / max(1.0, peak) * 0.88, -1.0, 1.0)
    pcm = (clipped * 32767.0).astype(np.int16)
    with tempfile.TemporaryDirectory() as td:
        wav_p = Path(td) / "tmp.wav"
        with wave.open(str(wav_p), "wb") as wf:
            wf.setnchannels(2)
            wf.setsampwidth(2)
            wf.setframerate(SR)
            wf.writeframes(pcm.tobytes())
        subprocess.run(
            ["ffmpeg", "-y", "-i", str(wav_p), "-ar", str(SR), "-ac", "2", "-c:a", "vorbis", "-strict", "-2", "-b:a", bitrate, str(dst_ogg)],
            capture_output=True, text=True, check=True,
        )


def make_seamless_loop(stereo: np.ndarray, fade_sec: float = 1.5) -> np.ndarray:
    n_fade = int(fade_sec * SR)
    body = stereo[:-n_fade].copy()
    tail = stereo[-n_fade:]
    w = np.linspace(0.0, 1.0, n_fade, dtype=np.float32)[:, None]
    body[:n_fade] = body[:n_fade] * w + tail * (1.0 - w)
    return body


def _karplus_pluck(freq: float, dur_s: float, rng: np.random.Generator, brightness: float = 0.52) -> np.ndarray:
    n = int(dur_s * SR)
    period = max(8, int(round(SR / max(40.0, freq))))
    buf = rng.uniform(-1.0, 1.0, period).astype(np.float32)
    # Soften initial burst to emulate wood/silk string pluck
    buf = np.convolve(buf, np.array([0.25, 0.5, 0.25], dtype=np.float32), mode="same")
    out = np.zeros(n, dtype=np.float32)
    decay = 0.9968 if freq < 450.0 else 0.9945
    for i in range(n):
        idx = i % period
        nxt = (idx + 1) % period
        val = buf[idx]
        out[i] = val
        buf[idx] = decay * (brightness * val + (1.0 - brightness) * buf[nxt])
    # Gentle attack ramp & tail taper
    att = min(n, int(0.004 * SR))
    out[:att] *= np.linspace(0.0, 1.0, att, dtype=np.float32)
    out *= np.exp(-np.arange(n, dtype=np.float32) / (SR * max(0.45, dur_s * 0.58)))
    return out


def _bowed_string_note(freq: float, dur_s: float, warm_formant: float = 1.0) -> np.ndarray:
    n = int(dur_s * SR)
    t = np.arange(n, dtype=np.float32) / SR
    vib = 1.0 + 0.0045 * np.sin(2.0 * math.pi * 5.2 * t) * np.minimum(1.0, t * 2.5)
    phase = 2.0 * math.pi * np.cumsum(freq * vib) / SR
    sig = (
        0.55 * np.sin(phase)
        + 0.26 * warm_formant * np.sin(2.0 * phase + 0.2)
        + 0.14 * np.sin(3.0 * phase + 0.5)
        + 0.07 * np.sin(4.0 * phase)
        + 0.04 * np.sin(5.0 * phase)
    )
    att = np.minimum(1.0, t / 0.18)
    rel = np.minimum(1.0, (dur_s - t) / 0.24)
    return (sig * att * np.maximum(0.0, rel)).astype(np.float32)


def _percussion_hit(kind: str, rng: np.random.Generator) -> np.ndarray:
    if kind == "taiko":
        n = int(0.55 * SR)
        t = np.arange(n, dtype=np.float32) / SR
        pitch = 92.0 * np.exp(-t * 14.0) + 54.0
        body = np.sin(2.0 * math.pi * np.cumsum(pitch) / SR) * np.exp(-t * 6.5)
        slap = rng.normal(0.0, 1.0, n).astype(np.float32) * np.exp(-t * 95.0) * 0.25
        return (body * 0.72 + slap).astype(np.float32)
    if kind == "anvil":
        n = int(0.65 * SR)
        t = np.arange(n, dtype=np.float32) / SR
        ratios = (1.0, 1.51, 2.38, 3.19, 4.72)
        sig = sum((0.45 / (i + 1)) * np.sin(2.0 * math.pi * 680.0 * r * t) * np.exp(-t * (4.5 + i * 2.2)) for i, r in enumerate(ratios))
        return sig.astype(np.float32)
    # Warm frame drum
    n = int(0.32 * SR)
    t = np.arange(n, dtype=np.float32) / SR
    pitch = 165.0 * np.exp(-t * 22.0) + 98.0
    body = np.sin(2.0 * math.pi * np.cumsum(pitch) / SR) * np.exp(-t * 12.0)
    brush = rng.normal(0.0, 1.0, n).astype(np.float32) * np.exp(-t * 70.0) * 0.16
    return (body * 0.55 + brush).astype(np.float32)


def _apply_hall_reverb(stereo: np.ndarray, rng: np.random.Generator, wet: float = 0.28) -> np.ndarray:
    ir_len = int(1.35 * SR)
    t = np.arange(ir_len, dtype=np.float32) / SR
    env = np.exp(-t * 3.4) * (1.0 - np.exp(-t * 90.0))
    ir_l = rng.normal(0.0, 1.0, ir_len).astype(np.float32) * env
    ir_r = rng.normal(0.0, 1.0, ir_len).astype(np.float32) * env
    # Low-pass dampen the hall tail for natural studio warmth
    f_ir = np.fft.rfftfreq(ir_len, 1.0 / SR)
    lp = 1.0 / (1.0 + (f_ir / 2400.0) ** 2)
    ir_l = np.fft.irfft(np.fft.rfft(ir_l) * lp, n=ir_len).astype(np.float32)
    ir_r = np.fft.irfft(np.fft.rfft(ir_r) * lp, n=ir_len).astype(np.float32)
    ir_l /= float(np.sqrt(np.sum(ir_l * ir_l)) + 1e-6)
    ir_r /= float(np.sqrt(np.sum(ir_r * ir_r)) + 1e-6)
    n = stereo.shape[0]
    n_fft = 1 << int(math.ceil(math.log2(n + ir_len)))
    rev_l = np.fft.irfft(np.fft.rfft(stereo[:, 0], n_fft) * np.fft.rfft(ir_l, n_fft), n_fft)[:n]
    rev_r = np.fft.irfft(np.fft.rfft(stereo[:, 1], n_fft) * np.fft.rfft(ir_r, n_fft), n_fft)[:n]
    out = np.empty_like(stereo)
    out[:, 0] = stereo[:, 0] * (1.0 - wet) + rev_l * wet
    out[:, 1] = stereo[:, 1] * (1.0 - wet) + rev_r * wet
    return out


def synth_fallback_bgm(out_name: str, notes: list[float], tempo: float, bass_hz: float) -> None:
    """Studio-grade multi-instrument chamber soundtrack (Karplus-Strong strings, bowed cello/flute, percussion, hall reverb)."""
    dst = AUDIO_DIR / out_name
    rng = np.random.default_rng(abs(hash(out_name)) % (2**31))
    is_boss = "boss" in out_name
    is_arid = "arid" in out_name
    beat_s = 60.0 / tempo
    # 8 bars of 4/4 + 2s tail for seamless crossfade
    bars = 8
    dur = bars * 4.0 * beat_s + 2.2
    n = int(dur * SR)
    l = np.zeros(n, dtype=np.float32)
    r = np.zeros(n, dtype=np.float32)

    def mix_at(sig: np.ndarray, start_s: float, gain: float, pan: float) -> None:
        s0 = int(start_s * SR)
        if s0 >= n:
            return
        seg = sig[: min(len(sig), n - s0)] * gain
        l[s0 : s0 + len(seg)] += seg * math.cos(pan * math.pi * 0.5)
        r[s0 : s0 + len(seg)] += seg * math.sin(pan * math.pi * 0.5)

    chord_roots = [1.0, 0.8909, 0.7492, 0.8909, 1.0, 1.1225, 0.8909, 0.7492] if not is_boss else [1.0, 0.9439, 0.8409, 0.8909, 1.0, 1.1225, 0.9439, 0.7492]
    for bar in range(bars):
        bar_t = bar * 4.0 * beat_s
        root = bass_hz * chord_roots[bar % len(chord_roots)]
        # 1. Warm sustained cello / chamber string chord pad
        pad_dur = 4.0 * beat_s + 0.35
        mix_at(_bowed_string_note(root, pad_dur, 1.1), bar_t, 0.24, 0.38)
        mix_at(_bowed_string_note(root * 1.5, pad_dur, 0.9), bar_t, 0.16, 0.64)
        third_ratio = 1.2599 if not (is_boss or is_arid) else 1.1892
        mix_at(_bowed_string_note(root * third_ratio * 2.0, pad_dur, 0.7), bar_t, 0.11, 0.52)

        # 2. Karplus-Strong plucked koto / oud / harp rhythmic ostinato
        subdiv = 8 if (is_boss or is_arid) else 4
        step = (4.0 * beat_s) / subdiv
        for s_i in range(subdiv):
            note_f = notes[(bar * 3 + s_i * 2) % len(notes)]
            if is_boss and s_i % 2 == 1:
                note_f *= 0.5
            pluck = _karplus_pluck(note_f, min(1.8, step * 2.6), rng, 0.58 if not is_arid else 0.48)
            pan = 0.26 + 0.48 * ((s_i % 4) / 3.0)
            mix_at(pluck, bar_t + s_i * step, 0.22 if s_i % 2 == 0 else 0.15, pan)

        # 3. Expressive wooden flute / solo horn melody phrase on alternate beats
        for m_i in range(2):
            mf = notes[(bar + m_i * 2 + 1) % len(notes)] * (2.0 if not is_boss else 1.0)
            mel = _bowed_string_note(mf, beat_s * 1.85, 0.45 if not is_boss else 1.35)
            mix_at(mel, bar_t + m_i * 2.0 * beat_s + (0.5 * beat_s if bar % 2 == 1 else 0.0), 0.18, 0.58)

        # 4. Biome percussion (taiko + anvil for Boss, frame drum for Arid, gentle wood chime for Temperate)
        if is_boss:
            for b_i in range(4):
                mix_at(_percussion_hit("taiko", rng), bar_t + b_i * beat_s, 0.34 if b_i == 0 else 0.22, 0.45 + 0.1 * (b_i % 2))
            if bar % 2 == 0:
                mix_at(_percussion_hit("anvil", rng), bar_t + 2.5 * beat_s, 0.14, 0.72)
        elif is_arid:
            for b_i in (0.0, 1.5, 2.0, 3.0):
                mix_at(_percussion_hit("frame", rng), bar_t + b_i * beat_s, 0.22 if b_i in (0.0, 2.0) else 0.14, 0.35 + 0.3 * (b_i > 1.5))
        else:
            if bar % 2 == 0:
                chime = _karplus_pluck(notes[-1] * 2.0, 1.6, rng, 0.72)
                mix_at(chime, bar_t + 3.0 * beat_s, 0.10, 0.78)

    stereo = _apply_hall_reverb(np.stack([l, r], axis=1), rng, 0.30)
    stereo = make_seamless_loop(stereo, 2.0)
    write_wav_to_ogg(stereo, dst, "192k")
    print(f"STUDIO_DSP_BGM {out_name}: {dst.stat().st_size // 1024}KB", flush=True)


def build_ambience() -> None:
    rng = np.random.default_rng(4207)
    # 1. amb_temperate_water.ogg: gentle sunlit aqueduct flowing water + airy breeze (16s seamless)
    dur = 17.5
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float32) / SR
    wl = rng.normal(0.0, 1.0, n).astype(np.float32)
    wr = rng.normal(0.0, 1.0, n).astype(np.float32)
    # Band-shaped babbling water via FFT shaping
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    filt_w = np.exp(-((np.log2(np.maximum(freqs, 20.0) / 720.0)) ** 2) / 1.4) * (freqs > 140.0)
    bl = np.fft.irfft(np.fft.rfft(wl) * filt_w, n=n).astype(np.float32)
    br = np.fft.irfft(np.fft.rfft(wr) * filt_w, n=n).astype(np.float32)
    mod_l = 0.72 + 0.28 * np.sin(2.0 * math.pi * 0.38 * t + 0.3 * np.sin(2.0 * math.pi * 0.13 * t))
    mod_r = 0.72 + 0.28 * np.sin(2.0 * math.pi * 0.43 * t + 1.2)
    # Subtle water droplets
    for _ in range(28):
        pos = int(rng.integers(SR // 2, n - SR // 2))
        dl = int(0.045 * SR)
        dt = np.arange(dl, dtype=np.float32) / SR
        f0 = float(rng.uniform(750.0, 1650.0))
        drop = np.sin(2.0 * math.pi * (f0 + 620.0 * dt) * dt) * np.exp(-dt * 90.0) * 0.08
        if rng.random() > 0.5:
            bl[pos : pos + dl] += drop
        else:
            br[pos : pos + dl] += drop
    water_st = make_seamless_loop(np.stack([bl * mod_l * 0.26, br * mod_r * 0.26], axis=1), 1.5)
    write_wav_to_ogg(water_st, AUDIO_DIR / "amb_temperate_water.ogg", "160k")
    print(f"AMB_OK amb_temperate_water.ogg: {(AUDIO_DIR / 'amb_temperate_water.ogg').stat().st_size // 1024}KB")

    # 2. amb_arid_forge.ogg: warm deep forge hearth rumble + paper ember crackles (16s seamless)
    fl = rng.normal(0.0, 1.0, n).astype(np.float32)
    fr = rng.normal(0.0, 1.0, n).astype(np.float32)
    filt_f = np.exp(-((np.log2(np.maximum(freqs, 15.0) / 165.0)) ** 2) / 1.8) * (freqs > 40.0)
    al = np.fft.irfft(np.fft.rfft(fl) * filt_f, n=n).astype(np.float32)
    ar = np.fft.irfft(np.fft.rfft(fr) * filt_f, n=n).astype(np.float32)
    swell = 0.78 + 0.22 * np.sin(2.0 * math.pi * 0.22 * t)
    al *= swell * 0.34
    ar *= swell * 0.34
    for _ in range(42):
        pos = int(rng.integers(SR // 2, n - SR // 2))
        cl = int(0.018 * SR)
        ct = np.arange(cl, dtype=np.float32) / SR
        pop = rng.normal(0.0, 1.0, cl).astype(np.float32) * np.exp(-ct * 260.0) * 0.14
        pan = float(rng.uniform(0.2, 0.8))
        al[pos : pos + cl] += pop * (1.0 - pan)
        ar[pos : pos + cl] += pop * pan
    forge_st = make_seamless_loop(np.stack([al, ar], axis=1), 1.5)
    write_wav_to_ogg(forge_st, AUDIO_DIR / "amb_arid_forge.ogg", "160k")
    print(f"AMB_OK amb_arid_forge.ogg: {(AUDIO_DIR / 'amb_arid_forge.ogg').stat().st_size // 1024}KB")


def main() -> None:
    AUDIO_DIR.mkdir(parents=True, exist_ok=True)
    build_ambience()
    key = load_api_key()
    specs = [
        (
            "bgm_temperate.ogg",
            "Instrumental studio chamber music for a sunlit Japanese papercraft miniature diorama aqueduct game. "
            "Warm koto plucking, wooden concert flute, delicate pizzicato strings, soft marimba harmonics, crisp daytime elegance, "
            "no vocals, 96 BPM, seamless looping orchestral acoustic feel.",
            [293.66, 329.63, 392.0, 440.0, 523.25, 587.33], 96.0, 146.83,
        ),
        (
            "bgm_arid.ogg",
            "Instrumental tactical strategy game music for a sunlit terracotta sandstone foundry and oil bridge diorama. "
            "Rhythmic frame drums, warm bronze handbells, solo cello ostinato, oud plucks, adventurous desert-forge tension, "
            "no vocals, 108 BPM, crisp studio acoustic mastering.",
            [220.0, 261.63, 293.66, 329.63, 349.23, 440.0], 108.0, 110.0,
        ),
        (
            "bgm_boss.ogg",
            "Instrumental epic boss battle orchestral music for a giant clockwork brass magnetic furnace automaton in a papercraft sanctuary. "
            "Driving taiko drums, heroic French horn motifs, rapid rhythmic cellos, resonant metallic anvil chimes, intense yet noble, "
            "no vocals, 126 BPM, crisp cinematic mastering.",
            [196.0, 233.08, 261.63, 293.66, 349.23, 392.0], 126.0, 98.0,
        ),
    ]
    for fname, prompt, notes, tempo, bass in specs:
        ok = generate_lyria_bgm(key, fname, prompt) if key else False
        if not ok:
            synth_fallback_bgm(fname, notes, tempo, bass)
    print("ALL_BIOME_AUDIO_DONE")


if __name__ == "__main__":
    main()
