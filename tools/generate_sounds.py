#!/usr/bin/env python3
"""Generates every sound in assets/generated/sound from nothing but noise and sines.

    python3 tools/generate_sounds.py [name ...]

22.05 kHz, 16 bit, mono: the game places them in the room and adds distance.
Recordings can replace any file under the same name.
"""
import sys
import wave
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy import signal

RATE = 22050
OUT = Path(__file__).resolve().parents[1] / "assets/generated/sound"


def rng(seed):
    return np.random.default_rng(seed)


def t_of(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def band(x, lo, hi, order=2):
    nyquist = RATE / 2
    if lo <= 0:
        sos = signal.butter(order, min(hi / nyquist, 0.99), "low", output="sos")
    elif hi >= nyquist:
        sos = signal.butter(order, lo / nyquist, "high", output="sos")
    else:
        sos = signal.butter(order, [lo / nyquist, hi / nyquist], "band", output="sos")
    return signal.sosfilt(sos, x)


def noise(seconds, seed):
    return rng(seed).standard_normal(int(seconds * RATE))


def ring(seconds, parts):
    """Sum of decaying sines: (frequency, loudness, seconds to fall to a third)."""
    t = t_of(seconds)
    return sum(a * np.sin(2 * np.pi * f * t + i * 1.7) * np.exp(-t / d) for i, (f, a, d) in enumerate(parts))


def put(track, piece, at, gain=1.0):
    i = int(at * RATE)
    n = min(len(piece), len(track) - i)
    if n > 0:
        track[i:i + n] += piece[:n] * gain


def loopable(x, blend=0.5):
    """Fades the end into the beginning, so the seam can't be heard."""
    n = int(blend * RATE)
    fade = np.sin(np.linspace(0, np.pi / 2, n))
    out = x[:-n].copy()
    out[:n] = out[:n] * fade + x[-n:] * fade[::-1]
    return out


def room(x, seconds=0.35, wet=0.25, dark=3200, seed=9):
    """A small hard room around a dry sound."""
    tail = band(noise(seconds, seed), 120, dark) * np.exp(-t_of(seconds) / (seconds * 0.22))
    tail /= np.sqrt((tail ** 2).sum())
    return np.pad(x, (0, len(tail) - 1)) * (1 - wet) + signal.fftconvolve(x, tail) * wet


def save(name, x, peak=0.8, loop=False):
    OUT.mkdir(parents=True, exist_ok=True)
    if not loop:
        n = min(int(0.004 * RATE), len(x) // 4)
        x[-n * 4:] *= np.linspace(1, 0, n * 4)
    x = x - x.mean()
    x = x / np.abs(x).max() * peak
    data = (x * 32767).astype("<i2")
    path = OUT / f"{name}.wav"
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())
    print(f"{name}: {len(x) / RATE:.2f} s, {path.stat().st_size // 1024} KB")


# ------------------------------------------------------------------ weather

def drops(seconds, per_second, lo, hi, seed):
    r = rng(seed)
    x = np.zeros(int(seconds * RATE))
    for _ in range(int(seconds * per_second)):
        f = r.uniform(lo, hi)
        d = r.uniform(0.0012, 0.006)
        n = int(d * 6 * RATE)
        tt = np.arange(n) / RATE
        put(x, np.sin(2 * np.pi * f * tt * (1 + tt * r.uniform(0, 14))) * np.exp(-tt / d), r.uniform(0, seconds - 0.05), r.lognormal(-1.2, 0.8))
    return x


def rain_glass():
    s = 9.5
    hiss = band(noise(s, 1), 1400, 9000) * 0.05 * (1 + 0.25 * band(noise(s, 2), 0, 0.6) * 12)
    save("rain_glass", loopable(hiss + drops(s, 75, 1500, 5200, 3) * 0.5 + drops(s, 7, 500, 1300, 4) * 0.6), 0.55, True)


def rain_roof():
    s = 9.5
    x = band(noise(s, 5), 90, 1100) * 0.6 + band(noise(s, 6), 300, 2600) * 0.22 + drops(s, 26, 180, 620, 7) * 0.5
    save("rain_roof", loopable(x), 0.55, True)


# ------------------------------------------------------------------ building

def ballast():
    s = 6.5
    t = t_of(s)
    x = sum(a * np.sin(2 * np.pi * 120 * k * t + k) for k, a in ((1, 1.0), (2, 0.55), (3, 0.22), (4, 0.30), (6, 0.12), (9, 0.07)))
    x *= 1 + 0.06 * np.sin(2 * np.pi * 0.7 * t)
    save("ballast", loopable(x + band(noise(s, 11), 900, 4200) * 0.10), 0.5, True)


def ice_machine():
    s = 15.5
    t = t_of(s)
    x = sum(a * np.sin(2 * np.pi * f * t) for f, a in ((58.6, 1.0), (117.2, 0.7), (175.8, 0.25), (234.4, 0.2)))
    x *= 1 + 0.12 * np.sin(2 * np.pi * 1.9 * t)
    x = x * 0.5 + band(noise(s, 13), 150, 900) * 0.35
    r = rng(14)
    # one tray of ice falls into the bin
    for _ in range(26):
        cube = ring(0.09, [(r.uniform(900, 2600), 1, 0.012), (r.uniform(2600, 5200), 0.6, 0.007)])
        put(x, cube, 9.0 + abs(r.normal(0, 0.28)), r.uniform(0.2, 0.9))
    save("ice_machine", loopable(x), 0.55, True)


def television():
    """Speech and laughter through a wall: only rhythm and vowels survive."""
    s = 14.5
    t = t_of(s)
    r = rng(21)
    x = np.zeros_like(t)
    at = 0.1
    while at < s - 1.2:
        voice = r.choice([105, 132, 190])
        for _ in range(r.integers(4, 11)):
            d = r.uniform(0.09, 0.22)
            tt = t_of(d)
            pitch = voice * r.uniform(0.9, 1.15)
            vowel = sum(np.sin(2 * np.pi * pitch * k * tt) * np.exp(-((pitch * k - r.choice([360, 520, 640])) / 190) ** 2) for k in range(1, 9))
            put(x, vowel * np.sin(np.pi * tt / d) ** 0.7, at, r.uniform(0.5, 1))
            at += d * r.uniform(0.85, 1.2)
        at += r.uniform(0.2, 0.7)
    laugh = band(noise(s, 22), 280, 900) * (np.exp(-((t - 6.2) / 0.8) ** 2) + 0.8 * np.exp(-((t - 11.6) / 0.6) ** 2)) * (1 + 0.5 * np.sin(2 * np.pi * 5.1 * t))
    save("television", loopable(band(x + laugh * 1.4, 90, 620, 3)), 0.6, True)


# ------------------------------------------------------------------ desk

def phone():
    """Two brass gongs struck twenty times a second for two seconds."""
    x = np.zeros(int(3.0 * RATE))
    for i in range(40):
        gong = [(1180, 1, 0.30), (2410, 0.6, 0.20), (3720, 0.45, 0.11), (5230, 0.25, 0.06)] if i % 2 else [(1395, 1, 0.30), (2830, 0.6, 0.20), (4390, 0.4, 0.10), (6100, 0.2, 0.05)]
        put(x, ring(0.9, gong), i * 0.05, 1.0)
        put(x, band(noise(0.006, 30 + i), 1500, 8000), i * 0.05, 0.5)
    save("phone", room(x, 0.3, 0.2), 0.75)


def handset():
    x = np.zeros(int(0.45 * RATE))
    for at, g in ((0.0, 1.0), (0.07, 0.5), (0.24, 0.3)):
        put(x, ring(0.12, [(310, 1, 0.018), (820, 0.8, 0.010), (1900, 0.6, 0.005)]) + np.pad(band(noise(0.012, int(at * 1000)), 700, 6000), (0, int(0.12 * RATE) - int(0.012 * RATE))) * 0.7, at, g)
    save("handset", room(x, 0.2, 0.15), 0.5)


def dial_tone():
    """What the earpiece gives away: a room phone ringing at the far end, twice."""
    x = np.zeros(int(3.2 * RATE))
    t = t_of(1.1)
    tone = (np.sin(2 * np.pi * 440 * t) + np.sin(2 * np.pi * 480 * t)) * np.minimum(1, np.minimum(t, 1.1 - t) / 0.02)
    put(x, tone, 0.1)
    put(x, tone, 1.9)
    save("dial_tone", band(x, 300, 3200), 0.16)


def bell():
    x = ring(1.9, [(2093, 1, 0.55), (4310, 0.5, 0.32), (6890, 0.3, 0.16), (2101, 0.7, 0.60), (9100, 0.12, 0.06)])
    put(x, band(noise(0.004, 41), 2500, 10000), 0, 0.8)
    save("bell", room(x, 0.35, 0.18), 0.7)


def key():
    r = rng(43)
    x = np.zeros(int(0.5 * RATE))
    for _ in range(9):
        put(x, ring(0.12, [(r.uniform(3200, 4200), 1, 0.02), (r.uniform(5600, 7800), 0.8, 0.012)]), abs(r.normal(0.05, 0.09)), r.uniform(0.2, 1))
    save("key", x, 0.4)


def paper():
    x = band(noise(0.42, 45), 1400, 8500) * np.interp(t_of(0.42), [0, 0.03, 0.12, 0.2, 0.3, 0.42], [0, 1, 0.3, 0.8, 0.25, 0])
    save("paper", x, 0.28)


def cash():
    """The drawer: a latch, rollers, coins settling, the stop."""
    r = rng(47)
    x = np.zeros(int(1.0 * RATE))
    put(x, ring(0.2, [(190, 1, 0.03), (900, 0.5, 0.012), (2300, 0.4, 0.006)]), 0)
    put(x, band(noise(0.3, 48), 200, 1500) * np.hanning(int(0.3 * RATE)), 0.05, 0.35)
    for _ in range(22):
        put(x, ring(0.1, [(r.uniform(3500, 7500), 1, 0.012)]), 0.34 + abs(r.normal(0, 0.08)), r.uniform(0.05, 0.4))
    put(x, ring(0.25, [(120, 1, 0.05), (430, 0.6, 0.02)]), 0.36, 1.1)
    save("cash", room(x, 0.25, 0.15), 0.6)


# ------------------------------------------------------------------ doors, hands, feet

def thud(low, seconds, click, seed, hard=0.5):
    x = ring(seconds, [(low, 1, 0.055), (low * 1.9, 0.6, 0.03), (low * 3.3, 0.35, 0.016)])
    put(x, band(noise(0.02, seed), 400, click) * np.exp(-t_of(0.02) / 0.004), 0, hard)
    return x


def door_open():
    x = np.zeros(int(1.5 * RATE))
    put(x, ring(0.1, [(950, 1, 0.008), (2100, 0.7, 0.005)]), 0.02, 0.9)
    put(x, ring(0.1, [(700, 1, 0.010), (1600, 0.6, 0.006)]), 0.13, 0.7)
    t = t_of(1.0)
    f = 340 + 130 * np.sin(2 * np.pi * 0.55 * t) + 40 * band(noise(1.0, 51), 0, 7) * 8
    stick = signal.sawtooth(2 * np.pi * np.cumsum(f) / RATE) * np.interp(t, [0, 0.15, 0.5, 0.9, 1], [0, 0.6, 0.25, 0.5, 0])
    put(x, band(stick, 500, 2600), 0.3, 0.30)
    put(x, band(noise(0.9, 52), 80, 500) * np.hanning(int(0.9 * RATE)), 0.2, 0.25)
    save("door_open", room(x), 0.45)


def door_shut():
    x = np.zeros(int(0.8 * RATE))
    put(x, thud(82, 0.4, 2600, 53, 0.9), 0.0)
    put(x, ring(0.1, [(1050, 1, 0.009), (2500, 0.7, 0.005)]), 0.035, 0.6)
    put(x, band(noise(0.18, 54), 60, 420) * np.exp(-t_of(0.18) / 0.05), 0.0, 0.5)
    save("door_shut", room(x, 0.5, 0.35), 0.75)


def street_door():
    """Aluminium and glass, with a tired closer and the rain let in for a moment."""
    x = np.zeros(int(2.4 * RATE))
    put(x, ring(0.35, [(240, 1, 0.05), (1310, 0.5, 0.06), (2750, 0.3, 0.05)]), 0)
    put(x, band(noise(2.0, 56), 500, 6500) * np.interp(t_of(2.0), [0, 0.5, 1.5, 2.0], [0, 1, 0.8, 0]), 0.1, 0.16)
    put(x, band(noise(1.4, 57), 2500, 5200) * np.hanning(int(1.4 * RATE)), 0.7, 0.12)
    save("street_door", room(x, 0.35, 0.2), 0.5)


def knocks(times, low, seed, dark=None):
    x = np.zeros(int((times[-1] + 0.6) * RATE))
    r = rng(seed)
    for i, at in enumerate(times):
        put(x, thud(low * r.uniform(0.96, 1.05), 0.25, 2400, seed + i, 0.8), at, r.uniform(0.8, 1.0))
    x = room(x, 0.6, 0.35)
    return band(x, 40, dark) if dark else x


def knock():
    save("knock", knocks([0.0, 0.21, 0.40], 176, 61), 0.7)


def knock_inside():
    save("knock_inside", knocks([0.0, 0.46, 0.93], 128, 65, 900), 0.8)


def breaker():
    x = np.zeros(int(1.6 * RATE))
    put(x, thud(64, 0.5, 5200, 71, 1.4), 0.0, 1.2)
    put(x, ring(0.3, [(410, 1, 0.03), (1730, 0.7, 0.02), (3100, 0.4, 0.01)]), 0.004, 0.8)
    t = t_of(1.0)
    put(x, np.sin(2 * np.pi * np.cumsum(120 - 75 * np.minimum(t / 0.8, 1)) / RATE) * np.exp(-t / 0.35), 0.03, 0.5)
    save("breaker", room(x, 0.9, 0.35), 0.85)


def step(seed, low, scuff_lo, scuff_hi, scuff, wet=0.2):
    x = np.zeros(int(0.42 * RATE))
    put(x, thud(low, 0.2, 1800, seed, 0.35), 0.0, 0.8)
    n = 0.10
    put(x, band(noise(n, seed + 1), scuff_lo, scuff_hi) * np.hanning(int(n * RATE)), 0.03, scuff)
    put(x, thud(low * 1.3, 0.15, 2600, seed + 2, 0.3), 0.115, 0.4)
    return room(x, 0.35, wet)


def step_lino():
    save("step_lino", step(81, 96, 900, 5200, 0.30, 0.3), 0.42)


def step_carpet():
    save("step_carpet", band(step(84, 78, 300, 1800, 0.35), 40, 1500), 0.34)


def step_other():
    """Heavier than yours, and slower to leave the floor."""
    save("step_other", band(step(87, 61, 200, 1300, 0.55, 0.45), 30, 1100), 0.6)


def pipes():
    x = np.zeros(int(2.6 * RATE))
    r = rng(91)
    for at in (0.0, 0.32, 0.47, 1.3):
        put(x, ring(0.9, [(r.uniform(280, 360), 1, 0.20), (r.uniform(700, 900), 0.6, 0.12), (r.uniform(1500, 1900), 0.4, 0.05)]), at, r.uniform(0.4, 1))
    save("pipes", band(room(x, 0.8, 0.5), 60, 1600), 0.4)


def car_pass():
    s = 7.0
    t = t_of(s)
    x = band(noise(s, 95), 250, 3800) * np.exp(-((t - 3.2) / 1.1) ** 2) + band(noise(s, 96), 40, 160) * np.exp(-((t - 3.4) / 1.3) ** 2) * 1.4
    save("car_pass", band(x, 40, 2600), 0.35)


def breath():
    """In and out, close to a microphone. For the guests at the glass."""
    x = np.zeros(int(2.8 * RATE))
    put(x, band(noise(1.0, 97), 900, 3600) * np.hanning(int(1.0 * RATE)), 0.05, 0.6)
    put(x, band(noise(1.3, 98), 350, 2300) * np.hanning(int(1.3 * RATE)) ** 0.8, 1.25, 0.9)
    save("breath", x, 0.2)


ALL = [rain_glass, rain_roof, ballast, ice_machine, television, phone, handset, dial_tone, bell, key, paper, cash, door_open, door_shut,
       street_door, knock, knock_inside, breaker, step_lino, step_carpet, step_other, pipes, car_pass, breath]


def run(name):
    globals()[name]()


if __name__ == "__main__":
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(run, sys.argv[1:] or [f.__name__ for f in ALL]))
