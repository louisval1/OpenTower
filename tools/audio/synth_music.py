#!/usr/bin/env python3
"""OpenTower original music synthesiser.

Implements design/audio/audio-direction.md sections 4 (music plan) and 5
(production approach): four seamless beds, the five-layer tier-up motif, the
Landmark finale and the ledger / milestone stingers.  Every melody, chord
progression and sound here is original to this project (nothing from SimTower
or any existing piece).  Output is released CC0 (see assets/audio/LICENSES.md).

Requirements: python3, numpy, ffmpeg (libvorbis) on PATH.
Deterministic: fixed RNG seeds, no clock use, bit-exact ffmpeg flags.

Usage:  python3 tools/audio/synth_music.py [--out assets/audio/music] [--only id,id]
Config: every musical value (tempo, key, chords, melodies, layer plan) lives in
the data tables below the synthesis helpers; nothing is buried in the engines.
"""
import argparse
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

SR = 44100
TAU = 2.0 * np.pi
BITRATE = "64k"          # doc section 4: stereo OGG ~64 kbps
BED_RMS_DB = -21.0       # approx -20 LUFS for sparse tonal music
BED_PEAK_DB = -2.5       # headroom so the lossy encode stays under -1 dBFS
STG_PEAK_DB = -3.0


def hz(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def tt(n):
    return np.arange(n) / SR


# --------------------------------------------------------------------------
# Envelope helpers
# --------------------------------------------------------------------------
def smooth_attack(t, att):
    a = np.clip(t / max(att, 1e-4), 0.0, 1.0)
    return a * a * (3.0 - 2.0 * a)


def release(t, dur, rel):
    r = np.clip(1.0 - (t - dur) / max(rel, 1e-4), 0.0, 1.0)
    return r * r * (3.0 - 2.0 * r)


# --------------------------------------------------------------------------
# Instruments.  Each returns a mono (n,) or stereo (2, n) float array.
# --------------------------------------------------------------------------
def epiano(m, dur, vel=0.8):
    """Warm electric piano: 1:1 FM body plus a short high tine."""
    n = int((dur + 0.45) * SR)
    t = tt(n)
    f = hz(m)
    idx = (0.6 + 1.6 * vel) * np.exp(-t / 0.5) + 0.25
    body = np.sin(TAU * f * t + idx * np.sin(TAU * f * t))
    tine = 0.18 * vel * np.exp(-t / 0.07) * np.sin(TAU * f * 7.0 * t + 0.5)
    env = np.exp(-t / 1.4) * release(t, dur, 0.4) * smooth_attack(t, 0.004)
    return (body + tine) * env * vel


def piano_felt(m, dur, rng, vel=0.7):
    """Felt piano: stretched additive partials, soft low-passed hammer."""
    n = int((dur + 0.5) * SR)
    t = tt(n)
    f = hz(m)
    out = np.zeros(n)
    for k in range(1, 8):
        fk = k * f * np.sqrt(1.0 + 0.0002 * k * k)
        if fk > 9000:
            break
        tau = 2.4 / (1.0 + 0.7 * (k - 1)) * (261.6 / f) ** 0.25
        out += (1.0 / k ** 1.25) * np.exp(-t / tau) * np.sin(TAU * fk * t + k)
    thump = np.convolve(rng.standard_normal(1200), np.ones(30) / 30, "same")
    out[:1200] += 0.25 * thump * np.exp(-tt(1200) / 0.012)
    env = release(t, dur, 0.35) * smooth_attack(t, 0.003)
    return out * env * vel * 0.9


def vibes(m, dur=0.0, vel=0.6):
    n = int(2.8 * SR)
    t = tt(n)
    f = hz(m)
    trem = 1.0 + 0.18 * np.sin(TAU * 4.6 * t)
    out = np.zeros(n)
    for ratio, a, tau in ((1, 1.0, 2.4), (4, 0.30, 1.0), (10, 0.06, 0.35)):
        out += a * np.exp(-t / tau) * np.sin(TAU * f * ratio * t)
    return out * trem * vel * smooth_attack(t, 0.004) * release(t, 2.5, 0.3)


def marimba(m, dur=0.0, vel=0.7):
    n = int(0.9 * SR)
    t = tt(n)
    f = hz(m)
    out = np.zeros(n)
    for ratio, a, tau in ((1, 1.0, 0.45), (3.95, 0.35, 0.15), (9.9, 0.07, 0.05)):
        out += a * np.exp(-t / tau) * np.sin(TAU * f * ratio * t)
    return out * vel * smooth_attack(t, 0.002)


def celesta(m, dur=0.0, vel=0.6):
    n = int(2.4 * SR)
    t = tt(n)
    f = hz(m)
    out = np.zeros(n)
    for ratio, a, tau in ((1, 1.0, 1.3), (4, 0.35, 0.5), (5.93, 0.14, 0.2)):
        out += a * np.exp(-t / tau) * np.sin(TAU * f * ratio * t)
    return out * vel * smooth_attack(t, 0.002) * release(t, 2.0, 0.4)


def bell(m, dur=0.0, vel=0.5):
    """Glass / brass bell: inharmonic partials with long tails."""
    n = int(4.0 * SR)
    t = tt(n)
    f = hz(m)
    out = np.zeros(n)
    for ratio, a, tau in ((1, 1.0, 2.6), (2.32, 0.5, 1.8), (4.25, 0.3, 1.1),
                          (6.63, 0.12, 0.6)):
        out += a * np.exp(-t / tau) * np.sin(TAU * f * ratio * t + ratio)
    return out * vel * smooth_attack(t, 0.003) * release(t, 3.6, 0.4)


def karplus(m, length, vel=0.7, rng=None, decay=0.9965):
    """Karplus-Strong pluck (pizzicato / upright hint), block-vectorised."""
    f = hz(m)
    period = max(int(round(SR / f - 0.5)), 8)
    n = int(length * SR)
    seed = np.convolve(rng.standard_normal(period + 4), np.ones(3) / 3, "same")[2:period + 2]
    seed -= seed.mean()
    out = np.zeros(n + period)
    blk = seed.copy()
    pos = 0
    while pos < n:
        out[pos:pos + period] = blk
        blk = decay * 0.5 * (blk + np.roll(blk, 1))
        pos += period
    out = out[:n]
    fade = np.clip(1.0 - (np.arange(n) - (n - 2000)) / 2000.0, 0.0, 1.0)
    return out * fade * vel * 1.4


def bass_soft(m, dur, vel=0.8, slow=False):
    """Light bass: sine plus a little second harmonic, round attack."""
    n = int((dur + 0.3) * SR)
    t = tt(n)
    f = hz(m)
    body = np.sin(TAU * f * t) + 0.28 * np.sin(TAU * 2 * f * t + 0.3) * np.exp(-t / 0.4)
    if slow:
        env = smooth_attack(t, 0.5) * release(t, dur, 0.3)
    else:
        env = smooth_attack(t, 0.012) * np.exp(-t / 1.1) * release(t, dur, 0.25)
    return body * env * vel


def additive_pad(notes, dur, att, rel, amps, detune=6.0, vib=0.0, vel=0.5,
                 ratios=None):
    """Stereo slow pad: two detuned voices per note, harmonic amplitude list."""
    n = int((dur + rel) * SR)
    t = tt(n)
    env = smooth_attack(t, att) * release(t, dur, rel)
    out = np.zeros((2, n))
    for m in notes:
        f = hz(m)
        for ch, cents in ((0, -detune), (1, detune)):
            fv = f * 2.0 ** (cents / 1200.0)
            ph = TAU * fv * t
            if vib:
                ph = ph - (fv * vib / 5.2) * np.cos(TAU * 5.2 * t)
            v = np.zeros(n)
            for k, a in enumerate(amps, start=1):
                r = ratios[k - 1] if ratios is not None else k
                if fv * r > 11000:
                    break
                v += a * np.sin(r * ph)
            out[ch] += v
    return out * env * vel / max(len(notes), 1) ** 0.5


def reed_note(m, dur, vel=0.5):
    n = int((dur + 0.4) * SR)
    t = tt(n)
    f = hz(m)
    ph = TAU * f * t - (f * 0.003 / 5.0) * np.cos(TAU * 5.0 * t) * smooth_attack(t, 1.0)
    out = sum(a * np.sin(k * ph) for k, a in ((1, 1.0), (3, 0.45), (5, 0.22), (7, 0.1)))
    return out * smooth_attack(t, 0.3) * release(t, dur, 0.4) * vel


def brass_muted(m, dur, vel=0.5):
    n = int((dur + 0.3) * SR)
    t = tt(n)
    f = hz(m)
    a = smooth_attack(t, 0.14)
    out = np.zeros(n)
    for k in range(1, 7):
        out += (1.0 / k ** 1.3) * a ** (0.8 * k) * np.sin(TAU * f * k * t + 0.4 * k)
    return out * smooth_attack(t, 0.05) * release(t, dur, 0.3) * vel


def choir(notes, dur, att, rel, vel=0.5):
    """Choir-like synth: harmonic stack shaped by two 'ah' formants."""
    n = int((dur + rel) * SR)
    t = tt(n)
    env = smooth_attack(t, att) * release(t, dur, rel)
    out = np.zeros((2, n))
    for m in notes:
        f = hz(m)
        for ch, cents in ((0, -8.0), (1, 8.0)):
            fv = f * 2.0 ** (cents / 1200.0)
            ph = TAU * fv * t - (fv * 0.004 / 5.3) * np.cos(TAU * 5.3 * t)
            for k in range(1, 16):
                fk = fv * k
                if fk > 5000:
                    break
                g = np.exp(-((fk - 650) / 280.0) ** 2) + 0.6 * np.exp(-((fk - 1100) / 320.0) ** 2) \
                    + 0.05 / k
                out[ch] += g * np.sin(k * ph)
    return out * env * vel * 0.55 / max(len(notes), 1) ** 0.5


def brush(length, rng, vel=0.5, tone=0.5):
    """Brushed snare/swish: high-passed noise with a soft swell."""
    n = int(length * SR)
    t = tt(n)
    x = np.diff(rng.standard_normal(n + 1))
    x = x - 0.5 * np.concatenate(([0.0], x[:-1]))
    env = smooth_attack(t, length * 0.35) * np.exp(-t / (length * 0.45))
    return x * env * vel * 0.35 * tone


def shaker(rng, vel=0.5):
    n = int(0.11 * SR)
    t = tt(n)
    x = np.diff(rng.standard_normal(n + 1))
    return x * smooth_attack(t, 0.012) * np.exp(-t / 0.035) * vel * 0.3


# --------------------------------------------------------------------------
# Mixing, reverb, master
# --------------------------------------------------------------------------
class Mix:
    """Stereo accumulation buffer; circular for loops, truncating otherwise."""

    def __init__(self, seconds, wrap):
        self.n = int(round(seconds * SR))
        self.buf = np.zeros((2, self.n))
        self.wrap = wrap

    def place(self, t, sig, gain=1.0, pan=0.5):
        gl, gr = np.cos(pan * np.pi / 2), np.sin(pan * np.pi / 2)
        sig = np.asarray(sig) * gain
        ln = sig.shape[-1]
        pos = int(round(t * SR))
        pos = pos % self.n if self.wrap else pos
        i = 0
        while i < ln and pos < self.n:
            k = min(ln - i, self.n - pos)
            if sig.ndim == 2:
                self.buf[0, pos:pos + k] += sig[0, i:i + k]
                self.buf[1, pos:pos + k] += sig[1, i:i + k]
            else:
                self.buf[0, pos:pos + k] += sig[i:i + k] * gl
                self.buf[1, pos:pos + k] += sig[i:i + k] * gr
            i += k
            pos = (pos + k) % self.n if self.wrap else self.n


def _comb(x, d, g):
    y = x.copy()
    for s in range(d, len(x), d):
        e = min(s + d, len(x))
        y[s:e] += g * y[s - d:e - d]
    return y


def _allpass(x, d, g):
    y = np.zeros_like(x)
    for s in range(0, len(x), d):
        e = min(s + d, len(x))
        if s == 0:
            y[s:e] = -g * x[s:e]
        else:
            y[s:e] = -g * x[s:e] + x[s - d:e - d] + g * y[s - d:e - d]
    return y


def fft_filter(x, fn):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    return np.fft.irfft(spec * fn(f), len(x))


def reverb(buf, circular, wet=0.25, size=1.0, g=0.80):
    """Small 'atrium' room: 4 parallel combs + 3 series allpasses per channel.

    For loops the input is pre-rolled with its own tail so the reverb wraps
    around the loop point seamlessly.
    """
    pre = int(3.0 * SR)
    comb_d = [1557, 1617, 1491, 1422]
    ap_d = [556, 441, 341]
    out = np.zeros_like(buf)
    for ch in range(2):
        x = buf[ch]
        x = np.concatenate((x[-pre:] if circular else np.zeros(pre), x))
        x = np.roll(x, int(0.014 * SR))                      # predelay
        off = 23 * ch
        acc = np.zeros_like(x)
        for i, d in enumerate(comb_d):
            acc += _comb(x, int((d + off) * size), g - 0.015 * i)
        acc *= 0.25
        for d in ap_d:
            acc = _allpass(acc, d + off, 0.5)
        acc = acc[pre:]
        acc = fft_filter(acc, lambda f: 1.0 / (1.0 + (f / 4500.0) ** 2))   # warm tail
        out[ch] = acc
    return buf + wet * out * 4.0


def master(buf, bed_mode, rms_db=BED_RMS_DB, peak_db=BED_PEAK_DB, fixed_gain=None):
    """Warm roll-off above ~9 kHz, DC/rumble trim, level to target."""
    out = np.zeros_like(buf)
    for ch in range(2):
        out[ch] = fft_filter(
            buf[ch],
            lambda f: (1.0 / (1.0 + (f / 9000.0) ** 4)) * (1.0 - 1.0 / (1.0 + (f / 35.0) ** 4)))
    if fixed_gain is not None:
        return out * fixed_gain, fixed_gain
    rms = np.sqrt(np.mean(out ** 2))
    g_rms = 10 ** (rms_db / 20.0) / max(rms, 1e-9) if bed_mode else np.inf
    g_peak = 10 ** (peak_db / 20.0) / max(np.max(np.abs(out)), 1e-9)
    g = min(g_rms, g_peak)
    return out * g, g


# --------------------------------------------------------------------------
# Composition data (original).  Notes: (beat, midi, length_in_beats).
# Phrases are 4 bars of 4/4.  Chords: (bass_midi, [voicing midi]).
# --------------------------------------------------------------------------
DAY_CALM = dict(
    id="mus_day_calm_loop", bpm=72, seed=101, wet=0.30,
    phrases=dict(
        A=dict(chords=[(48, [60, 64, 67, 71]), (40, [59, 64, 67, 71]),
                       (41, [57, 60, 64, 69]), (43, [59, 62, 67, 69])],
               mel=[(0, 76, 1.5), (1.5, 74, .5), (2, 72, 2), (4, 71, 1), (5, 72, 1),
                    (6, 76, 2), (8, 77, 1.5), (9.5, 76, .5), (10, 72, 1), (11, 69, 1),
                    (12, 67, 2), (14, 71, 1), (15, 74, 1)]),
        B=dict(chords=[(45, [57, 60, 64, 67]), (38, [57, 60, 62, 65]),
                       (41, [57, 60, 64, 69]), (43, [55, 60, 62, 67])],
               mel=[(0, 72, 2), (2, 76, 1), (3, 79, 1), (4, 77, 1.5), (5.5, 76, .5),
                    (6, 74, 2), (8, 72, 1), (9, 76, 1), (10, 77, 2), (12, 79, 1),
                    (13, 74, 1), (14, 67, 2)])),
    plan=[("A", "pad bass comp"), ("A", "pad bass comp melP"),
          ("B", "pad bass comp melV perc"), ("A", "pad bass comp melV perc chime"),
          ("A", "pad bass comp melP perc"), ("B", "pad bass comp melP")],
)

DAY_BUSY = dict(
    id="mus_day_busy_loop", bpm=92, seed=202, wet=0.22,
    phrases=dict(
        A=dict(chords=[(41, [57, 60, 65, 69]), (38, [57, 62, 65, 69]),
                       (46, [58, 62, 65, 69]), (48, [58, 60, 64, 67])],
               mel=[(0, 81, .5), (.5, 79, .5), (1, 77, 1), (2.5, 74, .5), (3, 77, 1),
                    (4, 81, 1), (5, 84, .5), (5.5, 81, .5), (6, 79, 2), (8, 77, .5),
                    (8.5, 79, .5), (9, 82, 1), (10, 81, 1), (11, 77, 1), (12, 79, 1.5),
                    (13.5, 76, .5), (14, 72, 2)]),
        B=dict(chords=[(43, [58, 62, 65, 67]), (36, [58, 60, 64, 67]),
                       (45, [57, 60, 64, 67]), (46, [58, 62, 65, 70])],
               mel=[(0, 79, 1), (1, 82, 1), (2, 79, .5), (2.5, 77, .5), (3, 74, 1),
                    (4, 76, 1), (5, 79, 1), (6, 84, 1), (7, 82, 1), (8, 81, 1.5),
                    (9.5, 79, .5), (10, 76, 2), (12, 77, 1), (13, 81, 1), (14, 77, 2)])),
    plan=[("A", "pad bass pizz shaker"), ("A", "pad bass pizz shaker melM"),
          ("B", "pad bass pizz shaker melM"), ("A", "pad bass pizz shaker melM"),
          ("B", "pad bass pizz shaker melM"), ("A", "pad bass pizz shaker"),
          ("B", "pad bass pizz shaker melM"), ("A", "pad bass pizz shaker melM")],
)

EVENING = dict(
    id="mus_evening_loop", bpm=66, seed=303, wet=0.30,
    phrases=dict(
        A=dict(chords=[(38, [62, 66, 69, 73]), (47, [59, 62, 66, 69]),
                       (43, [59, 62, 66, 67]), (45, [57, 61, 64, 67])],
               mel=[(0, 78, 2), (2, 81, 1), (3, 78, 1), (4, 76, 1.5), (5.5, 78, .5),
                    (6, 74, 2), (8, 79, 2), (10, 78, 1), (11, 74, 1), (12, 73, 1.5),
                    (13.5, 76, .5), (14, 81, 2)]),
        B=dict(chords=[(43, [59, 62, 66, 67]), (42, [57, 61, 64, 66]),
                       (40, [59, 62, 64, 67]), (45, [57, 61, 64, 67])],
               mel=[(0, 83, 1.5), (1.5, 81, .5), (2, 79, 2), (4, 78, 1), (5, 81, 1),
                    (6, 85, 2), (8, 83, 2), (10, 79, 1), (11, 76, 1), (12, 73, 2),
                    (14, 76, 1), (15, 78, 1)])),
    plan=[("A", "pad bass comp reed"), ("A", "pad bass comp reed melE"),
          ("B", "pad bass comp reed melE brass perc"), ("A", "pad bass comp reed melE perc"),
          ("B", "pad bass comp reed brass perc"), ("A", "pad bass comp reed melE")],
)

NIGHT = dict(
    id="mus_night_loop", bpm=54, seed=404, wet=0.38,
    phrases=dict(
        A=dict(chords=[(40, [52, 59, 64]), (36, [48, 55, 59, 64]),
                       (45, [57, 64, 67, 71]), (47, [47, 54, 59, 66])],
               mel=[(0, 83, 3), (5, 79, 2), (7, 81, 1), (8, 83, 2), (10.5, 81, 1),
                    (13, 78, 3)]),
        B=dict(chords=[(40, [52, 59, 64]), (38, [50, 57, 64]),
                       (36, [48, 55, 59, 64]), (47, [47, 54, 59, 66])],
               mel=[(0, 76, 2), (2.5, 79, 1.5), (4, 78, 2), (6, 74, 2), (9, 76, 2),
                    (11, 79, 1), (12, 83, 4)])),
    plan=[("A", "glass bass piano"), ("B", "glass bass piano chime"),
          ("A", "glass bass piano chime"), ("B", "glass bass piano")],
)

PENTA_E = [88, 86, 83, 81, 79, 76, 91, 95]   # airy chime pool (E minor pentatonic-ish)


def build_bed(cfg):
    rng = np.random.default_rng(cfg["seed"])
    beat = 60.0 / cfg["bpm"]
    bar = 4 * beat
    bars = 4 * len(cfg["plan"])
    mix = Mix(bars * bar, wrap=True)
    for pi, (key, layers) in enumerate(cfg["plan"]):
        L = set(layers.split())
        ph = cfg["phrases"][key]
        t0 = pi * 4 * bar
        for b in range(4):
            tb = t0 + b * bar
            broot, voicing = ph["chords"][b]
            _bar_layers(mix, cfg, L, tb, beat, bar, broot, voicing, b, rng)
        if "melP" in L or "piano" in L or "melV" in L or "melM" in L or "melE" in L:
            for (bt, m, ln) in ph["mel"]:
                t = t0 + bt * beat
                d = ln * beat * 0.97
                if "melP" in L:
                    mix.place(t, piano_felt(m, d, rng, 0.62), 0.9, 0.55)
                if "melV" in L:
                    mix.place(t, vibes(m, d, 0.5), 0.8, 0.42)
                if "melM" in L:
                    mix.place(t, marimba(m, d, 0.75), 0.9, 0.5)
                if "melE" in L:
                    mix.place(t, epiano(m, d, 0.75), 0.9, 0.55)
                if "piano" in L:
                    mix.place(t, piano_felt(m, d, rng, 0.6), 0.9, 0.55)
                if "brass" in L and cfg["id"] == "mus_evening_loop" and ln >= 1.5:
                    mix.place(t, brass_muted(m - 12, d, 0.30), 0.8, 0.62)
        elif "brass" in L:
            for (bt, m, ln) in ph["mel"]:
                if ln >= 1.5:
                    mix.place(t0 + bt * beat, brass_muted(m - 12, ln * beat * .97, 0.30), 0.8, 0.62)
    mix.buf = reverb(mix.buf, True, wet=cfg["wet"])
    return mix.buf


def _bar_layers(mix, cfg, L, tb, beat, bar, broot, voicing, b, rng):
    ident = cfg["id"]
    if "pad" in L:
        amp = [1.0, 0.35, 0.12, 0.05] if ident != "mus_day_busy_loop" else [1.0, 0.25, 0.08]
        mix.place(tb, additive_pad(voicing, bar + 0.9, 0.9, 0.9, amp, vel=0.30))
    if "glass" in L:
        notes = voicing
        mix.place(tb, additive_pad(notes, bar + 1.2, 1.4, 1.4, [1.0, 0.7, 0.45, 0.3, 0.2],
                                   detune=9.0, vel=0.26, ratios=[1, 2, 3, 4.002, 5.99]))
    if "reed" in L:
        for m in voicing[1:3]:
            mix.place(tb, reed_note(m, bar + 0.3, 0.17), 1.0, 0.35 + 0.3 * (m % 2))
    if "bass" in L:
        if ident == "mus_day_calm_loop":
            mix.place(tb, bass_soft(broot, beat * 1.8, 0.7), 1, 0.5)
            mix.place(tb + 2 * beat, bass_soft(broot + 7, beat * 1.5, 0.45), 1, 0.5)
            if "chime" in L or b == 3:
                mix.place(tb + 3.5 * beat, karplus(broot + 12, 0.8, 0.30, rng), 1, 0.5)
        elif ident == "mus_day_busy_loop":
            for bt, off, v in ((0, 0, .8), (1.5, 7, .5), (2, 0, .6), (3, 12 if b % 2 else 7, .5)):
                mix.place(tb + bt * beat, bass_soft(broot + off, beat * .75, v), 1, 0.5)
        elif ident == "mus_evening_loop":
            mix.place(tb, bass_soft(broot, beat * 1.9, 0.75), 1, 0.5)
            mix.place(tb + 2 * beat, bass_soft(broot + (7 if b % 2 == 0 else 0), beat * 1.9, 0.5), 1, 0.5)
        else:  # night: low sine, held
            mix.place(tb, bass_soft(broot - 12 if broot > 44 else broot, bar, 0.62, slow=True), 1, 0.5)
    if "comp" in L:
        if ident == "mus_day_calm_loop":
            idx = [0, 2, 1, 3, 2, 1, 3, 2]
            for e in range(8):
                v = 0.34 if e % 2 == 0 else 0.26
                mix.place(tb + e * beat * .5, piano_felt(voicing[idx[e]] - 12 * (e == 0), beat * .9, rng, v),
                          0.8, 0.45 + 0.04 * (e % 3))
        elif ident == "mus_evening_loop":
            for e, i in enumerate([0, 2, 1, 3]):
                mix.place(tb + e * beat, epiano(voicing[i] - 12, beat * 1.4, 0.42), 0.8, 0.4 + 0.07 * e)
    if "pizz" in L:
        pat = [(0.5, 1), (1.5, 2), (2, 0), (2.5, 3), (3.5, 2)]
        for bt, i in pat:
            mix.place(tb + bt * beat, karplus(voicing[i] - 12, 0.9, 0.5, rng), 0.8, 0.35 + 0.1 * (i % 3))
    if "shaker" in L:
        for e in range(8):
            v = 0.55 if e % 2 else 0.32
            mix.place(tb + e * beat * .5, shaker(rng, v), 0.8, 0.58 if e % 2 else 0.5)
    if "perc" in L:
        for bt in (1, 3):
            mix.place(tb + bt * beat, brush(beat * 0.9, rng, 0.45), 0.8, 0.5)
        if ident == "mus_day_calm_loop":
            mix.place(tb, brush(beat * 3.5, rng, 0.2, 0.7), 0.7, 0.5)
    if "chime" in L:
        if ident == "mus_night_loop":
            for bt in (1.5, 3.2):
                if rng.random() < 0.55:
                    m = PENTA_E[int(rng.integers(0, len(PENTA_E)))]
                    mix.place(tb + bt * beat, bell(m, 0, 0.22), 0.7, float(rng.uniform(.25, .75)))
        else:
            if b in (1, 3):
                m = [88, 86, 91, 84][int(rng.integers(0, 4))]
                mix.place(tb + 2.5 * beat, vibes(m, 0, 0.35), 0.7, float(rng.uniform(.3, .7)))
    if "piano" in L and ident == "mus_night_loop":
        for m in (voicing[0], voicing[-1] - 12):       # open fifth soft touch
            mix.place(tb, piano_felt(m, bar * .9, rng, 0.28), 0.8, 0.45)


# --------------------------------------------------------------------------
# Stingers
# --------------------------------------------------------------------------
TIER_BPM = 80
MOTIF = [(0, 71, 1), (1, 74, 1), (2, 79, 2), (4, 78, 1), (5, 76, 1), (6, 74, 1), (7, 79, 2.6)]
MOTIF_CHORDS = [(0, 4, 43, [55, 59, 62, 67]), (4, 7, 38, [57, 62, 66, 72]),
                (7, 9.7, 43, [55, 59, 62, 67])]
LANDMARK_MEL = MOTIF[:-1] + [(7, 79, 1), (8, 83, 1), (9, 86, 1), (10, 91, 5.5)]
LANDMARK_CHORDS = [(0, 4, 43, [55, 59, 62, 67]), (4, 7, 38, [57, 62, 66, 72]),
                   (7, 9, 36, [55, 60, 64, 67]), (9, 10, 38, [57, 62, 66, 72]),
                   (10, 15.5, 31, [55, 59, 62, 67, 74])]


def build_motif(level, mel, chords, seconds, seed, wet=0.30):
    """level 1..5 adds layers: celesta, +piano, +strings, +brass, +choir/bass."""
    rng = np.random.default_rng(seed)
    beat = 60.0 / TIER_BPM
    mix = Mix(seconds, wrap=False)
    for bt, m, ln in mel:
        t, d = bt * beat, ln * beat
        mix.place(t, celesta(m + 12 if m < 80 else m, d, 0.5), 0.85, 0.55)
        mix.place(t, celesta(m, d, 0.25), 0.7, 0.45)
        if level >= 2:
            mix.place(t, piano_felt(m - 12, d, rng, 0.55), 0.9, 0.42)
    for (b0, b1, broot, voc) in chords:
        t, d = b0 * beat, (b1 - b0) * beat
        if level >= 2:
            for i, m in enumerate(voc[:4]):
                mix.place(t + i * 0.06, piano_felt(m - 12, d * 0.9, rng, 0.30), 0.8, 0.3 + 0.1 * i)
        if level >= 3:
            mix.place(t, additive_pad(voc, d + 0.1, 0.35, 0.5, [1, .6, .42, .3, .22, .15, .1, .07],
                                      detune=8, vib=0.004, vel=0.30))
        if level >= 4:
            for m in voc[:3]:
                mix.place(t, brass_muted(m - 12, d * 0.95, 0.20), 0.8, 0.62)
        if level >= 5:
            mix.place(t, choir([v for v in voc[1:4]], d + 0.1, 0.4, 0.6, 0.55))
            mix.place(t, bass_soft(broot, d, 0.7, slow=True), 1, 0.5)
    mix.buf = reverb(mix.buf, False, wet=wet)
    return mix.buf


def build_close(positive, seed):
    rng = np.random.default_rng(seed)
    mix = Mix(3.6, wrap=False)
    if positive:        # rising C major arpeggio, bright resolve
        for t, m in ((0.0, 72), (0.2, 76), (0.4, 79), (0.65, 84)):
            mix.place(t, marimba(m, 0, 0.7), 0.9, 0.5)
            mix.place(t, bell(m + 12, 0, 0.14), 0.7, 0.55)
        for i, m in enumerate((60, 64, 67, 71)):
            mix.place(0.65 + i * 0.03, piano_felt(m, 1.6, rng, 0.45), 0.9, 0.35 + 0.1 * i)
        mix.place(0.0, additive_pad([55, 60, 64, 67, 71], 2.4, 0.5, 0.8, [1, .35, .1], vel=0.3))
    else:               # level, settled: repeated E, soft Cadd9 under it
        for t, m, v in ((0.0, 79, 0.55), (0.32, 76, 0.55), (0.7, 76, 0.65)):
            mix.place(t, vibes(m, 0, v * 0.8), 0.9, 0.5)
            mix.place(t, bell(m + 12, 0, 0.10), 0.6, 0.5)
        for i, m in enumerate((60, 64, 67, 74)):
            mix.place(0.7 + i * 0.03, piano_felt(m, 1.5, rng, 0.40), 0.9, 0.35 + 0.1 * i)
        mix.place(0.0, additive_pad([48, 55, 60, 64, 67], 2.4, 0.5, 0.8, [1, .3, .1], vel=0.28))
    mix.buf = reverb(mix.buf, False, wet=0.30)
    return mix.buf


def build_milestone(seed):
    rng = np.random.default_rng(seed)
    mix = Mix(2.0, wrap=False)
    for m in (62, 67, 74):
        mix.place(0.0, brass_muted(m, 0.35, 0.40), 0.9, 0.5)
    for t, m, v in ((0.14, 79, 0.5), (0.34, 86, 0.4)):
        mix.place(t, bell(m, 0, v), 0.9, 0.5)
        mix.place(t, celesta(m, 0, 0.25), 0.7, 0.5)
    mix.buf = reverb(mix.buf, False, wet=0.25)
    return mix.buf


def fade_out(buf, seconds):
    n = int(seconds * SR)
    buf[:, -n:] *= np.linspace(1.0, 0.0, n) ** 2
    return buf


# --------------------------------------------------------------------------
# Encode / verify
# --------------------------------------------------------------------------
def write_wav(path, buf):
    pcm = np.clip(buf.T, -1.0, 1.0)
    pcm = np.round(pcm * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def encode(buf, out_path, tmpdir):
    wav = os.path.join(tmpdir, os.path.basename(out_path) + ".wav")
    write_wav(wav, buf)
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-map_metadata", "-1",
           "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis",
           "-b:a", BITRATE, out_path]
    subprocess.run(cmd, check=True)


def decode(path):
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "f32le",
                          "-ac", "2", "-ar", str(SR), "-"], check=True,
                         capture_output=True).stdout
    return np.frombuffer(raw, dtype="<f4").reshape(-1, 2).T.astype(np.float64)


def seam_report(x):
    """Jump across the wrap point versus the median adjacent-sample step."""
    jump = np.max(np.abs(x[:, 0] - x[:, -1]))
    med = np.median(np.abs(np.diff(x, axis=1))) + 1e-12
    mx = np.max(np.abs(np.diff(x, axis=1)))
    return jump, med, mx


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="assets/audio/music")
    ap.add_argument("--only", default="")
    args = ap.parse_args()
    only = set(filter(None, args.only.split(",")))
    os.makedirs(args.out, exist_ok=True)
    jobs = []   # (id, buffer, is_loop)

    def want(i):
        return not only or i in only

    for cfg in (DAY_CALM, DAY_BUSY, EVENING, NIGHT):
        if want(cfg["id"]):
            print("render", cfg["id"], flush=True)
            b, g = master(build_bed(cfg), True)
            jobs.append((cfg["id"], b, True))

    tier_ids = ["I", "II", "III", "IV", "V"]
    stems = {}
    for lv, name in enumerate(tier_ids, start=1):
        if want("stg_tier_motif_" + name) or want("stg_landmark_full") or True:
            stems[lv] = build_motif(lv, MOTIF, MOTIF_CHORDS, 8.0, 500 + lv)
    ref = master(stems[5], False, peak_db=STG_PEAK_DB)[1]   # shared gain: layers add up
    for lv, name in enumerate(tier_ids, start=1):
        if want("stg_tier_motif_" + name):
            b, _ = master(stems[lv], False, fixed_gain=ref)
            jobs.append(("stg_tier_motif_" + name, fade_out(b, 0.4), False))
    if want("stg_landmark_full"):
        lm = build_motif(5, LANDMARK_MEL, LANDMARK_CHORDS, 14.0, 600, wet=0.34)
        b, _ = master(lm, False, peak_db=STG_PEAK_DB)
        jobs.append(("stg_landmark_full", fade_out(b, 0.8), False))
    for pid, pos in (("stg_eval_close_pos", True), ("stg_eval_close_neg", False)):
        if want(pid):
            b, _ = master(build_close(pos, 700 + pos), False, peak_db=STG_PEAK_DB)
            jobs.append((pid, fade_out(b, 0.6), False))
    if want("stg_milestone"):
        b, _ = master(build_milestone(800), False, peak_db=STG_PEAK_DB)
        jobs.append(("stg_milestone", fade_out(b, 0.4), False))

    with tempfile.TemporaryDirectory() as tmp:
        for ident, buf, loop in jobs:
            path = os.path.join(args.out, ident + ".ogg")
            encode(buf, path, tmp)
            dec = decode(path)
            pk = 20 * np.log10(np.max(np.abs(dec)) + 1e-12)
            msg = "%-22s %6.2fs %7.1f KB  decoded peak %.2f dBFS" % (
                ident, dec.shape[1] / SR, os.path.getsize(path) / 1024.0, pk)
            if loop:
                j0, med, mx = seam_report(buf)
                j1, _, _ = seam_report(dec)
                msg += "  seam(src) %.5f seam(ogg) %.5f med-step %.5f max-step %.5f" % (j0, j1, med, mx)
            print(msg, flush=True)
            if pk > -1.0:
                print("WARNING: peak above -1 dBFS", ident, file=sys.stderr)


if __name__ == "__main__":
    main()
