#!/usr/bin/env python3
"""OpenTower procedural SFX / UI / ambience synthesizer.

Implements design/audio/audio-direction.md section 3.2 (every event except music
and the music-plan stingers) and section 5 (sourcing, formats, budget).

Requirements: python3, numpy, ffmpeg (libvorbis) on PATH. No scipy.
Deterministic: every file uses an RNG seeded from its own file id (crc32), and
ffmpeg is run in bitexact mode, so re-running reproduces identical output.

Usage:
    python3 tools/audio/synth_sfx.py                 # write all files
    python3 tools/audio/synth_sfx.py --only lift     # only ids containing "lift"
    python3 tools/audio/synth_sfx.py --verify        # decode and report peaks/seams

Output: assets/audio/{sfx,ui,ambience}/<file id>.ogg (mono, 44.1 kHz).
Multi-variant events are written as <id>_01.ogg, <id>_02.ogg ...; single-variant
events keep the bare id exactly as listed in the doc.

Released CC0 (see assets/audio/LICENSES.md).
"""
import argparse
import subprocess
import sys
import zlib
from pathlib import Path

import numpy as np

SR = 44100
TAU = 2.0 * np.pi
ROOT = Path(__file__).resolve().parents[2] / "assets" / "audio"


# ----------------------------------------------------------------- primitives
def T(d):
    return np.arange(int(round(d * SR))) / SR


def db(x):
    return 10.0 ** (x / 20.0)


def atk(t, a):
    return np.where(t < a, np.sin(np.pi / 2 * np.clip(t / a, 0, 1)) ** 2, 1.0)


def filt(x, lo=None, hi=None, order=2, pink=False):
    """Zero-phase Butterworth-magnitude band shaping in the frequency domain.
    On a looping buffer this is circular, so loops stay seamless."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    g = np.ones_like(f)
    if lo:
        g = g / np.sqrt(1 + (lo / np.maximum(f, 1e-9)) ** (2 * order))
    if hi:
        g = g / np.sqrt(1 + (f / hi) ** (2 * order))
    if pink:
        g = g / np.sqrt(np.maximum(f, 30.0) / 100.0)
    X = X * g
    X[0] = 0
    return np.fft.irfft(X, n=len(x))


def wn(n, rng):
    return rng.standard_normal(n)


def nburst(dur, rng, lo, hi, tau, order=2):
    t = T(dur)
    return filt(wn(len(t), rng), lo, hi, order) * np.exp(-t / tau) * atk(t, 0.0008)


def mix(buf, sig, t0, g=1.0, wrap=False):
    i = int(round(t0 * SR))
    if wrap:
        idx = (i + np.arange(len(sig))) % len(buf)
        buf[idx] += sig * g
    else:
        j = min(len(buf), i + len(sig))
        if j > i:
            buf[i:j] += sig[: j - i] * g


def fade(x, a=0.002, b=0.012):
    x = x.copy()
    na, nb = int(a * SR), int(b * SR)
    if na:
        x[:na] *= np.linspace(0, 1, na)
    if nb:
        x[-nb:] *= np.linspace(1, 0, nb) ** 2
    return x


def room(x, rng, rt=0.5, wet=0.2, lo=300, hi=6000):
    """Tiny synthetic room tail (deterministic via rng)."""
    n = int(rt * 1.6 * SR)
    t = np.arange(n) / SR
    ir = filt(wn(n, rng), lo, hi) * np.exp(-t / (rt / 4.0))
    ir[: int(0.004 * SR)] *= np.linspace(0, 1, int(0.004 * SR))
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    size = len(x) + n
    y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)
    out = np.zeros(size)
    out[: len(x)] += x
    out += y * wet * 1.0
    return out


# ------------------------------------------------------------- instruments
def bell(f, dur, tau, ratio=1.0, idx=1.5, idx_tau=0.1, a=0.002):
    t = T(dur)
    mod = idx * np.exp(-t / idx_tau) * np.sin(TAU * f * ratio * t)
    return np.sin(TAU * f * t + mod) * np.exp(-t / tau) * atk(t, a)


def felt(f, dur, tau):
    t = T(dur)
    y = 0
    for k, a in enumerate([1, 0.35, 0.12, 0.05], 1):
        y = y + a * np.sin(TAU * f * k * t) * np.exp(-t / (tau / (0.6 + 0.4 * k)))
    return y * atk(t, 0.008)


def piano(f, dur, tau):
    t = T(dur)
    y = 0
    for k in range(1, 8):
        fk = f * k * np.sqrt(1 + 0.0004 * k * k)
        y = y + (1.0 / k ** 1.3) * np.sin(TAU * fk * t) * np.exp(-t / (tau / (1 + 0.5 * (k - 1))))
    return y * atk(t, 0.003)


def modal(freqs, amps, taus, dur):
    t = T(dur)
    y = 0
    for f, a, tau in zip(freqs, amps, taus):
        y = y + a * np.sin(TAU * f * t) * np.exp(-t / tau)
    return y * atk(t, 0.0015)


def glass(f, dur, tau):
    r = np.array([1, 2.32, 4.25, 6.63])
    return modal(f * r, [1, 0.5, 0.25, 0.1], tau * np.array([1, 0.6, 0.35, 0.2]), dur)


def metal(f, dur, tau):
    r = np.array([1, 2.76, 5.4, 8.93])
    return modal(f * r, [1, 0.6, 0.3, 0.12], tau * np.array([1, 0.55, 0.28, 0.14]), dur)


def thump(f0, f1, dur, tau, sweep=0.03):
    t = T(dur)
    f = f1 + (f0 - f1) * np.exp(-t / sweep)
    ph = TAU * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t / tau) * atk(t, 0.002)


def saw_pad(f, dur, nh=10):
    t = T(dur)
    y = 0
    for det in (-0.004, 0.0, 0.004):
        for k in range(1, nh + 1):
            y = y + np.sin(TAU * f * (1 + det) * k * t + k) / k
    return y


def wood(f, dur=0.3, tau=0.08):
    return modal(f * np.array([1, 2.1, 3.4, 5.2]), [1, 0.4, 0.25, 0.12],
                 tau * np.array([1, 0.8, 0.55, 0.35]), dur)


def sweep_tone(f0, f1, dur, expo=True):
    t = T(dur)
    f = f0 * (f1 / f0) ** (t / dur) if expo else f0 + (f1 - f0) * t / dur
    return np.sin(TAU * np.cumsum(f) / SR)


def hump(n, a=0.3, b=0.7):
    """Smooth 0..1..0 bump over n samples with peak at fraction a/(a+b)."""
    x = np.linspace(0, 1, n)
    pk = a / (a + b)
    y = np.where(x < pk, np.sin(np.pi / 2 * x / pk) ** 2, np.cos(np.pi / 2 * (x - pk) / (1 - pk)) ** 2)
    return y


# ============================================================ one-shot events
def lift_ding_std(rng, v):
    f = [1174.7, 1318.5, 1480.0][v]
    t = T(1.7)
    body = bell(f, 1.7, 0.30, 1.0, 2.0, 0.10)
    strike = np.sin(TAU * f * 2.76 * t) * np.exp(-t / 0.10) * 0.22
    fe = felt(f / 2, 1.7, 0.5) * 0.55
    tick = nburst(1.7, rng, 3000, 7000, 0.004) * 0.15
    return filt(body + strike + fe + tick, None, 8000)


def lift_ding_service(rng, v):
    f = [523.3, 587.3][v]
    t = T(1.4)
    body = bell(f, 1.4, 0.40, 1.0, 0.9, 0.08)
    fe = felt(f / 2, 1.4, 0.55) * 0.8
    pt = np.sin(TAU * f * 2.0 * t) * np.exp(-t / 0.15) * 0.15
    return filt(body + fe + pt, None, 3000)


def lift_ding_express(rng, v):
    f1 = [1046.5, 1174.7][v]
    out = np.zeros(int(2.0 * SR))
    for i, (f, t0, g) in enumerate([(f1, 0.0, 0.9), (f1 * 1.5, 0.17, 1.0)]):
        n = bell(f, 1.7, 0.26, 1.0, 1.8, 0.09) + felt(f / 2, 1.7, 0.4) * 0.45
        mix(out, n, t0, g)
    return filt(out, None, 8000)


def _door(rng, v, opening):
    s = [0.9, 1.0, 1.12][v]
    dur = 0.85
    n = int(dur * SR)
    low = filt(wn(n, rng), 250 * s, 650 * s)
    high = filt(wn(n, rng), 1000 * s, 2400 * s)
    x = np.linspace(0, 1, n)
    env = hump(n, 0.35, 0.65) * np.clip(x * 12, 0, 1)
    rail = 1 + 0.25 * np.sin(TAU * 17 * np.arange(n) / SR)
    a, b = (1 - x, x) if opening else (x, 1 - x)
    y = (low * a * 1.0 + high * b * 0.5) * env * rail * 1.0
    y = filt(y, None, 4500)
    if opening:
        mix(y, wood(230 * s, 0.2, 0.04), 0.0, 0.5)
        mix(y, nburst(0.1, rng, 600, 2500, 0.02), 0.66, 0.25)
    else:
        mix(y, thump(150 * s, 95 * s, 0.25, 0.07), 0.62, 0.9)
        mix(y, wood(190 * s, 0.2, 0.05), 0.62, 0.35)
    return y


def lift_door_open(rng, v):
    return _door(rng, v, True)


def lift_door_close(rng, v):
    return _door(rng, v, False)


def lift_motor_loop(rng, v):
    n = 3 * SR
    t = np.arange(n) / SR
    f = [55.0, 63.0][v]
    y = 0
    for h in range(1, 7):
        y = y + np.sin(TAU * f * h * t + h * 1.3) / h ** 1.3
    wob = 1 + 0.08 * np.sin(TAU * 4 * t) + 0.04 * np.sin(TAU * 7 * t + 1)
    y = y * wob
    y = y + 0.5 * filt(wn(n, rng), 120, 700)
    y = y + 0.06 * np.sin(TAU * 330 * t) * (1 + 0.3 * np.sin(TAU * 2 * t))
    return filt(y, 40, 2500)


def people_steps_wood_loop(rng, v):
    n = 4 * SR
    out = np.zeros(n)
    steps = 7
    sp = 4.0 / steps
    for k in range(steps):
        t0 = k * sp + rng.uniform(-0.04, 0.04) + v * 0.1
        f = 150 if k % 2 == 0 else 128
        f *= rng.uniform(0.92, 1.08)
        s = thump(f, f * 0.6, 0.25, 0.045) * 0.8
        s = s + nburst(0.25, rng, 700, 2500, 0.012) * 0.28
        s = s + wood(f * 1.8, 0.25, 0.03) * 0.18
        mix(out, s, t0, rng.uniform(0.75, 1.0), wrap=True)
    return filt(out, 60, 5000)


def _motif(rng, v, up):
    sets = [[587.3, 740.0, 880.0], [659.3, 880.0, 987.8]]
    sp = [0.18, 0.22][v]
    notes = sets[v] if up else sets[v][::-1]
    out = np.zeros(int(2.2 * SR))
    for i, f in enumerate(notes):
        last = i == len(notes) - 1
        tau = 0.5 if last else 0.22
        n = bell(f, 1.6, tau, 1.0, 0.7, 0.08) * 0.8 + felt(f, 1.6, tau * 1.1) * 0.5
        mix(out, n, i * sp, 1.0 if last else 0.8)
    return filt(room(out, rng, 0.4, 0.15), None, 8000)


def sfx_motif_welcome(rng, v):
    return _motif(rng, v, True)


def sfx_motif_depart(rng, v):
    return _motif(rng, v, False)


# --- UI
def ui_click(rng, v):
    f = [1800, 2100, 1500][v]
    t = T(0.07)
    y = nburst(0.07, rng, 2000, 5000, 0.004) * 0.5
    y = y + np.sin(TAU * f * t) * np.exp(-t / 0.008) * 0.8
    y = y + np.sin(TAU * 420 * t) * np.exp(-t / 0.012) * 0.4
    return filt(y, None, 7000)


def ui_hover(rng, v):
    f = [1700, 1950][v]
    t = T(0.06)
    return filt(np.sin(TAU * f * t) * np.exp(-t / 0.011) * atk(t, 0.002), None, 5000)


def ui_confirm(rng, v):
    fs = [(880.0, 1318.5), (987.8, 1480.0)][v]
    out = np.zeros(int(0.7 * SR))
    mix(out, glass(fs[0], 0.6, 0.16) * 0.8 + felt(fs[0] / 2, 0.6, 0.2) * 0.3, 0.0)
    mix(out, glass(fs[1], 0.6, 0.20), 0.09)
    return filt(out, None, 7500)


def ui_deny(rng, v):
    fs = [(330.0, 262.0), (294.0, 233.0)][v]
    out = np.zeros(int(0.5 * SR))
    for i, f in enumerate(fs):
        t = T(0.4)
        n = (np.sin(TAU * f * t) + 0.3 * np.sin(TAU * 2 * f * t)) * np.exp(-t / 0.09) * atk(t, 0.006)
        mix(out, n, i * 0.1)
    mix(out, thump(120, 80, 0.15, 0.04), 0.0, 0.4)
    return filt(out, 60, 1400)


def _panel(rng, v, opening):
    s = [1.0, 1.15][v]
    n = int(0.22 * SR)
    ns = filt(wn(n, rng), 400 * s, 3000 * s)
    env = hump(n, 0.8, 0.2) if opening else hump(n, 0.2, 0.8)
    out = np.zeros(int(0.4 * SR))
    mix(out, ns * env * 0.5, 0.0)
    tf = 1800 * s if opening else 1400 * s
    mix(out, glass(tf, 0.3, 0.05) * 0.5, 0.15 if opening else 0.1)
    return filt(out, 100, 6500)


def ui_panel_open(rng, v):
    return _panel(rng, v, True)


def ui_panel_close(rng, v):
    return _panel(rng, v, False)


def ui_toast_soft(rng, v):
    f = [1568.0, 1760.0][v]
    return filt(glass(f, 1.1, 0.32) + felt(f / 2, 1.1, 0.3) * 0.3, None, 7500)


def ui_tick_note(rng, v):
    f = [1046.5, 1175.0][v]
    t = T(0.18)
    y = np.sin(TAU * f * t) * np.exp(-t / 0.03) + nburst(0.18, rng, 1500, 4500, 0.004) * 0.3
    return filt(y, None, 6000)


# --- build
def build_place(rng, v):
    f = [110, 123, 98, 131][v]
    y = thump(f * 1.6, f, 0.5, 0.09) * 1.0
    y = y + wood(f * 2, 0.5, 0.07) * 0.5
    y = y + nburst(0.5, rng, 400, 2000, 0.01) * 0.35
    y = y + bell(1500 * (1 + 0.05 * v), 0.5, 0.05, 1.0, 1.5, 0.03) * 0.22
    return filt(y, 40, 7000)


def build_place_structure(rng, v):
    f = [70, 82][v]
    out = np.zeros(int(0.9 * SR))
    mix(out, thump(f * 1.7, f, 0.6, 0.12) + wood(f * 2.2, 0.6, 0.09) * 0.4, 0.0)
    mix(out, thump(f * 1.9, f * 1.1, 0.5, 0.10) * 0.8 + wood(f * 2.6, 0.5, 0.07) * 0.3, 0.11)
    n = int(0.3 * SR)
    mix(out, filt(wn(n, rng), 150, 800) * hump(n, 0.3, 0.7) * 0.35, 0.02)
    mix(out, bell(1100, 0.4, 0.06, 1.0, 1.5, 0.04) * 0.2, 0.12)
    return filt(out, 35, 6500)


def build_bulldoze(rng, v):
    out = np.zeros(int(0.9 * SR))
    for _ in range(55):
        t0 = min(rng.exponential(0.16), 0.55)
        a = np.exp(-t0 / 0.25) * rng.uniform(0.3, 1.0)
        lo = rng.uniform(400, 1500)
        mix(out, nburst(0.05, rng, lo, lo * rng.uniform(2, 4), rng.uniform(0.004, 0.012)), t0, a * 0.5)
    n = int(0.6 * SR)
    mix(out, filt(wn(n, rng), 250, 1500) * hump(n, 0.08, 0.92) ** 2 * 0.5, 0.0)
    mix(out, thump(110, 55, 0.3, 0.08), 0.0, 0.7)
    return filt(out, 40, 5500)


def build_error(rng, v):
    f = [190, 170, 210][v]
    out = np.zeros(int(0.45 * SR))
    for t0 in (0.0, 0.12):
        mix(out, thump(f, f * 0.72, 0.2, 0.05) + nburst(0.2, rng, 200, 900, 0.01) * 0.4, t0)
    return filt(out, 60, 1500)


def build_drag_tick(rng, v):
    t = T(0.07)
    y = np.sin(TAU * 900 * t) * np.exp(-t / 0.012) + nburst(0.07, rng, 700, 3000, 0.005) * 0.4
    return filt(y, None, 4500)


def build_lift_shaft(rng, v):
    f = [330.0, 370.0][v]
    out = np.zeros(int(0.6 * SR))
    mix(out, bell(f, 0.5, 0.15, 1.5, 2.0, 0.05) * 0.5, 0.0)
    for i in range(3):
        mix(out, nburst(0.03, rng, 1500, 5000, 0.003), i * 0.06, 0.5)
    mix(out, thump(150, 90, 0.3, 0.07), 0.15, 0.6)
    return filt(out, 50, 6500)


# --- money / eval
def money_in(rng, v):
    f1 = [2093.0, 2349.0, 1976.0][v]
    out = np.zeros(int(0.9 * SR))
    mix(out, glass(f1, 0.8, 0.22), 0.0, 0.8)
    mix(out, glass(f1 * 1.5, 0.8, 0.28), 0.07, 0.9)
    return filt(out, 300, 8500)


def money_out(rng, v):
    fs = [(523.3, 392.0), (493.9, 370.0)][v]
    out = np.zeros(int(0.8 * SR))
    mix(out, felt(fs[0], 0.5, 0.15) + bell(fs[0], 0.5, 0.1, 1, 1, 0.05) * 0.4, 0.0)
    mix(out, felt(fs[1], 0.6, 0.2) + bell(fs[1], 0.6, 0.14, 1, 1, 0.05) * 0.4, 0.12)
    return filt(out, 60, 5000)


def eval_badge_flip(rng, v):
    gap = [0.045, 0.04, 0.05][v]
    out = np.zeros(int(0.2 * SR))
    mix(out, nburst(0.1, rng, 1500, 6000, 0.012), 0.0, 0.8)
    mix(out, nburst(0.1, rng, 1200, 5000, 0.010), gap, 0.5)
    mix(out, glass(2200 + 150 * v, 0.1, 0.012), gap, 0.2)
    return filt(out, None, 7500)


def _ledger(rng, notes, chord, tail, g_chord, dur=3.6):
    out = np.zeros(int(dur * SR))
    times = [0.0, 0.35, 0.70, 1.15]
    for f, t0 in zip(notes, times):
        mix(out, piano(f, 1.6, 0.55) * 0.8 + bell(f * 2, 1.6, 0.18, 1, 0.6, 0.06) * 0.12, t0)
    for f in chord:
        mix(out, piano(f, 2.4, tail) * 0.55 + felt(f, 2.4, tail) * 0.25, 1.15, g_chord)
    out = room(out, rng, 1.0, 0.22)
    return filt(out, 80, 8000)


def stg_eval_close_pos(rng, v):
    return _ledger(rng, [523.25, 659.25, 783.99, 1046.5],
                   [523.25, 659.25, 783.99, 1046.5], 1.4, 0.8)


def stg_eval_close_neg(rng, v):
    return _ledger(rng, [659.25, 783.99, 659.25, 783.99],
                   [392.0, 523.25, 659.25], 1.2, 0.7, 3.4)


def eval_critic_arrive(rng, v):
    out = np.zeros(int(2.2 * SR))
    for t0 in (0.0, 0.2):
        mix(out, thump(210, 150, 0.2, 0.04) + wood(260, 0.2, 0.04) * 0.4, t0, 0.7)
    mix(out, bell(784.0, 1.4, 0.35, 1, 1.4, 0.1) + felt(392, 1.4, 0.4) * 0.4, 0.55)
    mix(out, bell(1174.7, 1.4, 0.45, 1, 1.2, 0.1) + felt(587, 1.4, 0.4) * 0.3, 0.78)
    return filt(room(out, rng, 0.6, 0.18), 80, 8000)


def eval_good_review(rng, v):
    fs = [784.0, 987.8, 1174.7, 1568.0]
    out = np.zeros(int(2.0 * SR))
    for i, f in enumerate(fs):
        last = i == len(fs) - 1
        mix(out, glass(f, 1.6, 0.6 if last else 0.25) * 0.7 + felt(f, 1.6, 0.5 if last else 0.25) * 0.5,
            i * 0.12)
    return filt(room(out, rng, 0.6, 0.2), 80, 8500)


# --- facilities
def hotel_checkin_bell(rng, v):
    f = [2300.0, 2500.0][v]
    out = np.zeros(int(1.7 * SR))
    mix(out, metal(f, 1.5, 0.8) + nburst(1.5, rng, 3000, 8000, 0.004) * 0.15, 0.0)
    if v == 1:
        mix(out, metal(f, 1.3, 0.7), 0.22, 0.85)
    return filt(out, 400, 10000)


def hotel_checkout(rng, v):
    s = [1.0, 1.1][v]
    out = np.zeros(int(1.5 * SR))
    mix(out, _door(rng, 0, False)[: int(0.7 * SR)] * 0.6, 0.0)
    n = int(0.9 * SR)
    rum = filt(wn(n, rng), 150 * s, 800 * s)
    t = np.arange(n) / SR
    rum = rum * (0.55 + 0.45 * np.sign(np.sin(TAU * 26 * s * t)) * 0.5) * hump(n, 0.4, 0.6)
    mix(out, rum * 0.7, 0.45)
    for k in range(10):
        mix(out, thump(180, 110, 0.05, 0.015) * 0.2, 0.5 + k * 0.075 * (1 / s))
    return filt(out, 60, 4500)


def hotel_cleaning(rng, v):
    out = np.zeros(int(1.3 * SR))
    for k in range(3):
        n = int(rng.uniform(0.26, 0.34) * SR)
        mix(out, filt(wn(n, rng), 900, 5000) * hump(n, 0.5, 0.5) ** 1.5, 0.05 + k * 0.33, 0.4)
    if v == 1:
        mix(out, nburst(0.14, rng, 3000, 8000, 0.04) * 0.3, 0.0)
    return filt(out, 200, 6500)


def phone_ring_soft(rng, v):
    fa, fb = [(440.0, 554.0), (494.0, 622.0), (523.0, 659.0)][v]
    out = np.zeros(int(1.3 * SR))
    for t0 in (0.0, 0.55):
        t = T(0.42)
        s = (np.sin(TAU * fa * t) + np.sin(TAU * fb * t)) * (0.6 + 0.4 * np.sin(TAU * 16 * t))
        env = atk(t, 0.02) * np.clip((0.42 - t) / 0.06, 0, 1)
        mix(out, s * env, t0)
    return filt(out, 200, 2800)


def office_typing_loop(rng, v):
    n = 4 * SR
    out = np.zeros(n)
    t = 0.05
    while t < 3.9:
        burst = rng.integers(4, 9)
        for _ in range(burst):
            if t >= 3.95:
                break
            f = rng.uniform(550, 850)
            key = nburst(0.04, rng, 1500, 5500, 0.004) * 0.5
            tt = T(0.04)
            key = key + np.sin(TAU * f * tt) * np.exp(-tt / 0.01) * 0.25
            key = key + thump(180, 120, 0.04, 0.012) * 0.2
            mix(out, key, t, rng.uniform(0.5, 1.0), wrap=True)
            t += rng.uniform(0.07, 0.13)
        t += rng.uniform(0.15, 0.45)
    return filt(out, 150, 7000)


def snackbar_clink(rng, v):
    f = [2600.0, 3100.0, 2300.0][v]
    out = np.zeros(int(1.0 * SR))
    r = np.array([1, 2.4, 4.1])
    mix(out, modal(f * r, [1, 0.5, 0.2], [0.25, 0.12, 0.06], 0.8), 0.0, 0.6)
    mix(out, nburst(0.03, rng, 2500, 8000, 0.003), 0.0, 0.3)
    mix(out, modal(f * 0.78 * r, [1, 0.5, 0.2], [0.22, 0.1, 0.05], 0.7), [0.13, 0.17, 0.11][v], 0.45)
    return filt(out, 500, 9000)


def apartment_door(rng, v):
    s = [1.0, 0.9, 1.1][v]
    out = np.zeros(int(0.8 * SR))
    mix(out, modal([1200 * s, 2400 * s], [1, 0.5], [0.012, 0.008], 0.1), 0.0, 0.4)
    n = int(0.25 * SR)
    mix(out, filt(wn(n, rng), 200, 800) * hump(n, 0.4, 0.6) * 0.4, 0.04)
    mix(out, thump(120 * s, 70 * s, 0.4, 0.09) + wood(150 * s, 0.4, 0.07) * 0.5, 0.3, 0.9)
    mix(out, modal([1500 * s, 3000 * s], [1, 0.4], [0.01, 0.006], 0.1), 0.34, 0.35)
    return filt(out, 50, 6000)


def cinema_swell(rng, v):
    dur = 4.2
    t = T(dur)
    chord = [146.83, 220.0, 293.66, 369.99, 440.0]
    pad = sum(saw_pad(f, dur) for f in chord)
    dark = filt(pad, None, 700)
    bright = filt(pad, None, 3200)
    env = hump(len(t), 0.62, 0.38) ** 1.5
    x = (dark * (1 - env * 0.8) + bright * env * 0.8) * env
    return filt(room(x, rng, 1.0, 0.3), 60, 8000)


def security_beep(rng, v):
    out = np.zeros(int(0.8 * SR))
    for t0 in (0.0, 0.2):
        t = T(0.3)
        s = (np.sin(TAU * 988 * t) + 0.3 * np.sin(TAU * 1976 * t)) * np.exp(-t / 0.09) * atk(t, 0.005)
        mix(out, s * 0.8 + glass(988, 0.3, 0.05) * 0.2, t0)
    return filt(out, 200, 5000)


def event_urgent(rng, v):
    out = np.zeros(int(1.8 * SR))
    if v == 0:  # fire: rising pair, twice
        seq = [(440.0, 0.0), (587.3, 0.2), (440.0, 0.6), (587.3, 0.8)]
    elif v == 1:  # security: close repeated low tones with a knock
        seq = [(523.3, 0.0), (523.3, 0.22), (392.0, 0.5)]
        mix(out, thump(200, 130, 0.2, 0.05) * 0.5, 0.0)
    else:  # power: three falling notes
        seq = [(587.3, 0.0), (440.0, 0.26), (330.0, 0.52)]
    for f, t0 in seq:
        mix(out, bell(f, 1.0, 0.28, 1, 2.2, 0.08) * 0.8 + felt(f / 2, 1.0, 0.3) * 0.5, t0)
    return filt(room(out, rng, 0.5, 0.15), 80, 6500)


def power_cut_down(rng, v):
    dur = 1.9
    t = T(dur)
    s = sweep_tone(330, 42, 1.4)
    s = np.concatenate([s, np.zeros(len(t) - len(s))])
    env = np.exp(-t / 0.7) * atk(t, 0.005)
    n = filt(wn(len(t), rng), 100, 1800) * np.exp(-t / 0.35) * 0.25
    out = s * env + n
    mix(out, thump(80, 40, 0.5, 0.15), 1.0, 0.5)
    return filt(out, 30, 4000)


def power_cut_up(rng, v):
    dur = 2.0
    t = T(dur)
    s = sweep_tone(42, 330, 1.2)
    out = np.zeros(len(t))
    env = hump(len(s), 0.9, 0.1) ** 1.3
    out[: len(s)] += s * env * 0.8
    n = filt(wn(len(s), rng), 100, 2000) * hump(len(s), 0.85, 0.15) * 0.18
    out[: len(s)] += n
    mix(out, bell(1046.5, 1.0, 0.4, 1, 1.0, 0.08) * 0.7 + felt(523.3, 1.0, 0.4) * 0.4, 1.15)
    return filt(room(out, rng, 0.5, 0.15), 30, 7000)


def event_capsule(rng, v):
    fs = [659.3, 784.0, 987.8, 1174.7, 1318.5, 1568.0]
    out = np.zeros(int(3.0 * SR))
    for i, f in enumerate(fs):
        mix(out, glass(f, 1.8, 0.5) * 0.6 + felt(f, 1.8, 0.4) * 0.3, 0.1 + i * 0.14)
    t = T(3.0)
    sub = np.sin(TAU * 110 * t) * hump(len(t), 0.4, 0.6) * 0.3
    shim = np.sin(TAU * 2637 * t) * (0.5 + 0.5 * np.sin(TAU * 6 * t)) * hump(len(t), 0.5, 0.5) * 0.05
    out = out + sub + shim
    return filt(room(out, rng, 0.9, 0.25), 60, 8500)


# ============================================================== ambience
AMB_T = 16
AMB_N = AMB_T * SR


def lfo(cycles, ph=0.0, n=AMB_N):
    return np.sin(TAU * cycles * np.arange(n) / n + ph)


def rcirc(rng, lo, hi, pink=True, order=2):
    return filt(wn(AMB_N, rng), lo, hi, order, pink)


def norm_rms(x, rms=1.0):
    return x / (np.sqrt(np.mean(x ** 2)) + 1e-12) * rms


def babble(rng, nv, f0lo, f0hi, rate=1.0, bright=3500.0):
    """Formant-ish babble: gliding harmonic voices with vowel formants and
    syllabic envelopes, wrapped around the loop for seamlessness."""
    out = np.zeros(AMB_N)
    vowels = [(730, 1090), (570, 840), (440, 1020), (300, 870), (660, 1720),
              (530, 1840), (390, 1990), (270, 2290)]
    for _ in range(nv):
        f0 = rng.uniform(f0lo, f0hi)
        cur = rng.uniform(0, 2.0)
        while cur < AMB_T:
            gain = rng.uniform(0.4, 1.0)
            for _s in range(rng.integers(3, 9)):
                d = rng.uniform(0.09, 0.22) / rate
                L = int(d * SR)
                t = np.arange(L) / SR
                f = f0 * (1 + 0.08 * rng.standard_normal()) * (1 + 0.08 * np.sin(TAU * rng.uniform(1, 3) * t))
                ph = TAU * np.cumsum(f) / SR
                F1, F2 = vowels[rng.integers(len(vowels))]
                F1 *= rng.uniform(0.9, 1.1)
                F2 *= rng.uniform(0.9, 1.1)
                kmax = int(bright / f0)
                k = np.arange(1, kmax + 1)
                fk = k * f0
                g = (np.exp(-0.5 * ((fk - F1) / 110) ** 2) + 0.55 * np.exp(-0.5 * ((fk - F2) / 200) ** 2)
                     + 0.18 * np.exp(-0.5 * ((fk - 2700) / 300) ** 2) + 0.05 / k)
                s = (g[:, None] * np.sin(k[:, None] * ph[None, :])).sum(0)
                s = s * np.sin(np.pi * t / d) ** 1.5
                mix(out, s, cur, gain * 0.1, wrap=True)
                cur += d * rng.uniform(1.0, 1.25)
            cur += (rng.exponential(1.0) + 0.3) / rate
    return out


def chirp_bird(rng, dur=None):
    d = dur or rng.uniform(0.07, 0.16)
    t = T(d)
    f0 = rng.uniform(2800, 5000)
    f = f0 * (1 + rng.uniform(0.15, 0.4) * np.sin(np.pi * t / d * rng.choice([1, 2, 3])))
    return np.sin(TAU * np.cumsum(f) / SR) * np.sin(np.pi * t / d) ** 2


def bird_phrases(rng, n_phr):
    out = np.zeros(AMB_N)
    for _ in range(n_phr):
        t0 = rng.uniform(0, AMB_T)
        g = rng.uniform(0.5, 1.0)
        for _c in range(rng.integers(2, 6)):
            c = chirp_bird(rng)
            mix(out, c, t0, g, wrap=True)
            t0 += len(c) / SR + rng.uniform(0.04, 0.12)
    return out


def cricket(rng, fc, rate_per_loop, pulses=3):
    out = np.zeros(AMB_N)
    pt = T(0.014)
    pulse = np.sin(TAU * fc * pt) * np.sin(np.pi * pt / 0.014) ** 2
    for k in range(rate_per_loop):
        t0 = (k + rng.uniform(-0.15, 0.15)) * AMB_T / rate_per_loop
        for p in range(pulses):
            mix(out, pulse, t0 + p * 0.028, 1.0, wrap=True)
    return out


def traffic_passes(rng, n_pass, width=1.6):
    out = np.zeros(AMB_N)
    t = np.arange(AMB_N) / SR
    base = rcirc(rng, 120, 900)
    for _ in range(n_pass):
        c = rng.uniform(0, AMB_T)
        d = np.minimum(np.abs(t - c), AMB_T - np.abs(t - c))
        out += np.exp(-0.5 * (d / (width * rng.uniform(0.7, 1.3))) ** 2) * rng.uniform(0.5, 1.0)
    return base * out


def cup_clinks(rng, n, f=3000.0):
    out = np.zeros(AMB_N)
    for _ in range(n):
        ff = f * rng.uniform(0.8, 1.3)
        c = modal(ff * np.array([1, 2.4]), [1, 0.4], [0.07, 0.03], 0.25)
        mix(out, c, rng.uniform(0, AMB_T), rng.uniform(0.3, 1.0), wrap=True)
    return out


def rolling_bag(rng, n):
    out = np.zeros(AMB_N)
    for _ in range(n):
        d = int(rng.uniform(1.2, 2.2) * SR)
        r = filt(wn(d, rng), 200, 1100)
        t = np.arange(d) / SR
        r = r * (0.6 + 0.4 * np.sign(np.sin(TAU * rng.uniform(22, 34) * t))) * hump(d, 0.4, 0.6)
        mix(out, r, rng.uniform(0, AMB_T), 0.8, wrap=True)
    return out


def finish_amb(x, lo, hi):
    return filt(x, lo, hi)


def amb_tower_hum(rng):
    t = np.arange(AMB_N) / SR
    hum = sum(a * np.sin(TAU * f * t + p) for f, a, p in
              [(55.0, 1.0, 0.3), (110.0, 0.5, 1.1), (165.0, 0.25, 2.0), (220.0, 0.12, 0.7)])
    hum = hum * (1 + 0.1 * lfo(2) + 0.05 * lfo(5, 1))
    duct = rcirc(rng, 150, 900) * (1 + 0.25 * lfo(3, 0.5))
    air = rcirc(rng, 600, 3500) * (1 + 0.3 * lfo(1, 2.0))
    thud = np.zeros(AMB_N)
    for k in range(4):
        mix(thud, thump(70, 45, 0.5, 0.12), k * 4.0 + 1.3, 1.0, wrap=True)
    x = norm_rms(hum, 1.0) * 0.55 + norm_rms(duct) * 0.7 + norm_rms(air) * 0.18 + thud * 0.08
    return finish_amb(x, 35, 5000)


def amb_city_day(rng):
    street = norm_rms(rcirc(rng, 80, 1400)) * (1 + 0.2 * lfo(2) + 0.1 * lfo(3, 1))
    traf = norm_rms(traffic_passes(rng, 3)) * 0.6
    birds = bird_phrases(rng, 6) * 0.05
    return finish_amb(street * 0.55 + traf + birds, 60, 8500)


def amb_city_evening(rng):
    street = norm_rms(rcirc(rng, 80, 1100)) * (1 + 0.2 * lfo(2, 1))
    traf = norm_rms(traffic_passes(rng, 2, 2.0)) * 0.4
    cr = cricket(rng, 4300, 40) * 0.06 + cricket(rng, 4650, 36) * 0.045
    birds = bird_phrases(rng, 1) * 0.03
    return finish_amb(street * 0.4 + traf + cr + birds, 60, 8000)


def amb_city_night(rng):
    hush = norm_rms(rcirc(rng, 60, 600)) * (0.5 + 0.3 * lfo(1, 0.4) + 0.2 * lfo(3))
    air = norm_rms(rcirc(rng, 400, 2500)) * 0.07 * (0.6 + 0.4 * lfo(2, 2))
    cr = cricket(rng, 4400, 14) * 0.02
    return finish_amb(hush * 0.3 + air + cr, 50, 6000)


def crowd_bed(rng, voices, f0lo, f0hi, murmur, lp, babble_gain, extra=None, rate=1.0):
    m = norm_rms(rcirc(rng, 130, 1800)) * (1 + 0.2 * lfo(2, rng.uniform(0, 6)) + 0.1 * lfo(5, 1))
    b = babble(rng, voices, f0lo, f0hi, rate) if voices else np.zeros(AMB_N)
    x = m * murmur + norm_rms(b) * babble_gain if voices else m * murmur
    if extra is not None:
        x = x + extra
    return filt(x, 80, lp)


def amb_crowd_morning(rng):
    ex = norm_rms(rolling_bag(rng, 2)) * 0.12 + cup_clinks(rng, 5) * 0.025
    swell = 0.8 + 0.2 * lfo(1, -1.2)
    return crowd_bed(rng, 7, 110, 230, 0.4, 5500, 0.55, ex) * swell


def amb_crowd_midday(rng):
    ex = cup_clinks(rng, 12, 3400) * 0.03 + norm_rms(rolling_bag(rng, 1)) * 0.05
    return crowd_bed(rng, 14, 105, 240, 0.5, 5500, 0.6, ex)


def amb_crowd_evening(rng):
    t = np.arange(AMB_N) / SR
    pad = sum(np.sin(TAU * round(f * AMB_T) / AMB_T * t + p) for f, p in
              [(146.8, 0.3), (220.0, 1.0), (293.7, 2.0), (369.99, 0.5)]) * (0.5 + 0.5 * lfo(1, 0.5))
    ex = pad * 0.015 + cup_clinks(rng, 4, 3000) * 0.015
    return crowd_bed(rng, 8, 90, 190, 0.4, 3800, 0.55, ex)


def amb_crowd_night(rng):
    return crowd_bed(rng, 2, 100, 200, 0.25, 2200, 0.45) * (0.6 + 0.4 * lfo(2, 2.2) ** 2)


def amb_crowd_busy_10x(rng):
    swell = 0.55 + 0.45 * lfo(1, -np.pi / 2)
    t = np.arange(AMB_N) / SR
    x = crowd_bed(rng, 28, 110, 260, 0.75, 3500, 0.6, None, rate=1.8)
    flutter = rcirc(rng, 600, 2800) * (0.5 + 0.5 * lfo(16, 0.0)) * 0.2
    return filt(x * swell + norm_rms(flutter) * 0.1 * swell, 100, 4200)


# =============================================================== registry
# (directory, file id, generator, variants, peak dBFS target, kind, vorbis q)
# kind: "os" one-shot, "loop" circular loop
def _gen_reg():
    R = []

    def add(d, name, fn, var, peak, kind="os", q=3):
        R.append((d, name, fn, var, peak, kind, q))

    A, S, U = "ambience", "sfx", "ui"
    # ambience (peak targets sit ~-28 LUFS territory; mono, q2)
    add(A, "amb_tower_hum_loop", amb_tower_hum, 1, -13, "amb", 2)
    add(A, "amb_city_day_loop", amb_city_day, 1, -13, "amb", 2)
    add(A, "amb_city_evening_loop", amb_city_evening, 1, -14, "amb", 2)
    add(A, "amb_city_night_loop", amb_city_night, 1, -18, "amb", 2)
    add(A, "amb_crowd_morning_loop", amb_crowd_morning, 1, -13, "amb", 2)
    add(A, "amb_crowd_midday_loop", amb_crowd_midday, 1, -12, "amb", 2)
    add(A, "amb_crowd_evening_loop", amb_crowd_evening, 1, -14, "amb", 2)
    add(A, "amb_crowd_night_loop", amb_crowd_night, 1, -18, "amb", 2)
    add(A, "amb_crowd_busy_10x_loop", amb_crowd_busy_10x, 1, -12, "amb", 2)
    # lifts
    add(S, "sfx_lift_ding_std", lift_ding_std, 3, -6)
    add(S, "sfx_lift_ding_service", lift_ding_service, 2, -8)
    add(S, "sfx_lift_ding_express", lift_ding_express, 2, -6)
    add(S, "sfx_lift_door_open", lift_door_open, 3, -8)
    add(S, "sfx_lift_door_close", lift_door_close, 3, -8)
    add(S, "sfx_lift_motor_loop", lift_motor_loop, 2, -12, "loop")
    # people
    add(S, "sfx_people_steps_wood_loop", people_steps_wood_loop, 2, -14, "loop")
    add(S, "sfx_motif_welcome", sfx_motif_welcome, 2, -8)
    add(S, "sfx_motif_depart", sfx_motif_depart, 2, -8)
    # ui
    add(U, "sfx_ui_button_click", ui_click, 3, -12)
    add(U, "sfx_ui_button_hover", ui_hover, 2, -22)
    add(U, "sfx_ui_confirm", ui_confirm, 2, -10)
    add(U, "sfx_ui_deny", ui_deny, 2, -11)
    add(U, "sfx_ui_panel_open", ui_panel_open, 2, -13)
    add(U, "sfx_ui_panel_close", ui_panel_close, 2, -13)
    add(U, "sfx_ui_toast_soft", ui_toast_soft, 2, -10)
    add(U, "sfx_ui_tick_note", ui_tick_note, 2, -16)
    # build
    add(S, "sfx_build_place", build_place, 4, -6)
    add(S, "sfx_build_place_structure", build_place_structure, 2, -5)
    add(S, "sfx_build_bulldoze", build_bulldoze, 3, -7)
    add(S, "sfx_build_error", build_error, 3, -9)
    add(S, "sfx_build_drag_tick", build_drag_tick, 1, -14)
    add(S, "sfx_build_lift_shaft", build_lift_shaft, 2, -8)
    # money / evaluation
    add(S, "sfx_money_in", money_in, 3, -14)
    add(S, "sfx_money_out", money_out, 2, -12)
    add(S, "sfx_eval_badge_flip", eval_badge_flip, 3, -12)
    # stg_eval_close_pos/neg are owned by tools/audio/synth_music.py (assets/audio/music/).
    add(S, "sfx_eval_critic_arrive", eval_critic_arrive, 1, -7)
    add(S, "sfx_eval_good_review", eval_good_review, 1, -7)
    # facilities
    add(S, "sfx_hotel_checkin_bell", hotel_checkin_bell, 2, -8)
    add(S, "sfx_hotel_checkout", hotel_checkout, 2, -10)
    add(S, "sfx_hotel_cleaning", hotel_cleaning, 2, -14)
    add(S, "sfx_phone_ring_soft", phone_ring_soft, 3, -12)
    add(S, "sfx_office_typing_loop", office_typing_loop, 1, -14, "loop")
    add(S, "sfx_snackbar_clink", snackbar_clink, 3, -11)
    add(S, "sfx_apartment_door", apartment_door, 3, -9)
    add(S, "sfx_cinema_swell", cinema_swell, 1, -8)
    add(S, "sfx_security_beep", security_beep, 1, -9)
    add(S, "sfx_event_urgent", event_urgent, 3, -5)
    add(S, "sfx_power_cut_down", power_cut_down, 1, -6)
    add(S, "sfx_power_cut_up", power_cut_up, 1, -6)
    add(S, "sfx_event_capsule", event_capsule, 1, -8)
    return R


REGISTRY = _gen_reg()


def file_names(name, var):
    if var == 1:
        return [name]
    return [f"{name}_{i + 1:02d}" for i in range(var)]


# ===================================================================== io
def render(fn, fid, v, kind, peak_db):
    rng = np.random.default_rng(zlib.crc32(fid.encode()))
    if kind == "amb":
        x = fn(rng)
    elif kind == "loop":
        x = fn(rng, v)
    else:
        x = fn(rng, v)
    x = np.asarray(x, dtype=np.float64)
    x = np.nan_to_num(x)
    if kind == "os":
        x = fade(x, 0.002, 0.015)
    x = x - (np.mean(x) if kind != "os" else 0.0)
    x = x / (np.max(np.abs(x)) + 1e-12) * db(peak_db)
    return x


def encode(x, path, q):
    pcm = (np.clip(x, -1, 1) * 32767.0).round().astype("<i2").tobytes()
    path.parent.mkdir(parents=True, exist_ok=True)
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1",
           "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
           "-c:a", "libvorbis", "-q:a", str(q), str(path)]
    subprocess.run(cmd, input=pcm, check=True)


def decode(path):
    r = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(path), "-f", "f32le", "-ac", "1",
                        "-ar", str(SR), "-"], capture_output=True, check=True)
    return np.frombuffer(r.stdout, dtype="<f4").astype(np.float64)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--verify", action="store_true")
    ap.add_argument("--out", default=str(ROOT))
    a = ap.parse_args()
    out_root = Path(a.out)
    total = 0
    count = 0
    seams = []
    for d, name, fn, var, peak, kind, q in REGISTRY:
        if a.only and a.only not in name:
            continue
        for v, fid in enumerate(file_names(name, var)):
            path = out_root / d / f"{fid}.ogg"
            if not a.verify:
                x = render(fn, fid, v, kind, peak)
                encode(x, path, q)
                if kind in ("amb", "loop"):
                    dx = np.sqrt(np.mean(np.diff(x) ** 2))
                    seams.append((fid, abs(x[0] - x[-1]) / (dx + 1e-12)))
            y = decode(path)
            pk = 20 * np.log10(np.max(np.abs(y)) + 1e-12)
            sz = path.stat().st_size
            total += sz
            count += 1
            flag = "" if pk < -1.0 else "  CLIP"
            print(f"{d}/{fid}.ogg  {len(y) / SR:6.2f}s  peak {pk:6.1f} dBFS  {sz / 1024:6.1f} KB{flag}")
    print(f"\n{count} files, {total / 1024:.0f} KB total ({total / 1048576:.2f} MB)")
    if seams:
        print("loop seam jump (|x[-1]-x[0]| / rms sample-to-sample step; <~2 is inaudible):")
        for fid, s in seams:
            print(f"  {fid}: {s:.2f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
