#!/usr/bin/env python3
"""
Generates every built-in keyboard sound plus the `packs.json` manifest.

    python3 Tools/generate_sounds.py

Everything is synthesised from scratch (stdlib only), so the assets are
royalty-free and the repo carries no binary blobs it cannot rebuild.

Author: Adeel Ahsan — https://aeronautyy.com
"""

import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from dsp import *  # noqa: F401,F403

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "ShotGunKeyboard", "Resources", "Sounds")


# ============================================================ CLICK PACK

def click_soft():
    body = bandpass(noise(0.03, 11), 1250, q=2.2)
    body = env_perc(body, 0.0005, 0.010, 5.0)
    tick = env_perc(bandpass(noise(0.01, 12), 3600, q=6.0), 0.0, 0.003, 6.0)
    return normalize(mix(body, gain(tick, 0.5)), 0.70)


def click_crisp():
    tick = env_perc(highpass(noise(0.02, 21), 2800), 0.0, 0.0045, 7.0)
    ring = env_perc(bandpass(noise(0.02, 22), 5200, q=9.0), 0.0, 0.008, 6.0)
    return normalize(mix(tick, gain(ring, 0.45)), 0.72)


def click_tick():
    a = env_perc(bandpass(noise(0.008, 31), 6400, q=8.0), 0.0, 0.0022, 8.0)
    b = env_perc(bandpass(noise(0.008, 32), 4200, q=8.0), 0.0, 0.0026, 8.0)
    return normalize(mix(a, delay_at(b, 0.0035, 0.016, 0.6)), 0.68)


# ============================================================ MECHANICAL PACK

def _switch(click_f, click_q, thock_f, thock_amt, dur, seed, brightness=1.0,
            has_second_click=True):
    """Shared mechanical-switch model: a stem click plus a bottom-out thock."""
    clk = env_perc(bandpass(noise(0.012, seed), click_f, q=click_q), 0.0, 0.0035, 7.0)
    clk = gain(highpass(clk, 1200 * brightness), 0.9)

    thock = mix(
        env_perc(osc(0.09, lambda t: thock_f * (1.0 - 0.25 * t)), 0.0, 0.022, 5.0),
        env_perc(lowpass(noise(0.09, seed + 1), thock_f * 4.0), 0.0, 0.016, 6.0),
    )
    thock = gain(thock, thock_amt)

    parts = [pad_to(clk, dur), delay_at(thock, 0.006, dur, 1.0)]
    if has_second_click:
        c2 = env_perc(bandpass(noise(0.01, seed + 2), click_f * 0.8, q=click_q), 0.0, 0.0025, 8.0)
        parts.append(delay_at(c2, 0.013, dur, 0.35))
    return normalize(saturate(mix(*parts), 1.4), 0.82)


def switch_blue():        # loud, clicky, unapologetic
    return _switch(3400, 5.0, 210, 0.55, 0.10, 41, brightness=1.2)


def switch_brown():       # tactile, softer bump
    return _switch(2400, 3.0, 185, 0.75, 0.11, 51, brightness=0.8)


def switch_red():         # linear, mostly bottom-out
    return _switch(1900, 2.0, 160, 0.95, 0.12, 61, brightness=0.6,
                   has_second_click=False)


def switch_thock():       # deep, "creamy" lubed board
    base = _switch(1400, 1.6, 118, 1.25, 0.16, 71, brightness=0.45,
                   has_second_click=False)
    return normalize(lowpass(base, 3200), 0.85)


# ============================================================ TYPEWRITER PACK

def _typewriter(strike_f, clack_f, dur, seed, ring=0.35):
    strike = env_perc(highpass(noise(0.03, seed), 2200), 0.0, 0.006, 6.0)
    metal = env_perc(bandpass(noise(0.12, seed + 1), strike_f, q=14.0), 0.0, 0.030, 4.0)
    clack = mix(
        env_perc(osc(0.10, lambda t: clack_f * (1.0 - 0.3 * t)), 0.0, 0.020, 5.0),
        env_perc(lowpass(noise(0.10, seed + 2), 900), 0.0, 0.014, 6.0),
    )
    body = mix(pad_to(strike, dur),
               delay_at(gain(metal, ring), 0.001, dur),
               delay_at(gain(clack, 0.8), 0.004, dur))
    body = echoes(body, [(0.012, 0.18), (0.026, 0.08)])
    return normalize(saturate(body, 1.6), 0.86)


def typewriter_1():
    return _typewriter(3150, 165, 0.16, 81)


def typewriter_2():
    return _typewriter(2600, 140, 0.18, 91, ring=0.5)


def typewriter_3():
    return _typewriter(3900, 195, 0.14, 101, ring=0.25)


# ============================================================ SHOTGUN PACK

def _gun_blast(dur, low_f, bright, tail, seed, punch=1.0):
    """Transient crack + low-frequency punch + filtered decay tail."""
    crack = env_perc(highpass(noise(0.05, seed), 1800), 0.0, 0.010 * bright, 5.0)
    body = env_perc(sweep_lowpass(noise(dur, seed + 1), 4200 * bright, 260), 0.002,
                    0.055 * tail, 3.2)
    thump = env_perc(osc(dur, lambda t: low_f * (1.0 - 0.55 * t)), 0.0,
                     0.045 * tail, 3.0)
    boom = env_perc(lowpass(noise(dur, seed + 2), 140), 0.004, 0.09 * tail, 2.4)

    sig = mix(pad_to(crack, dur),
              gain(body, 0.85),
              gain(thump, 0.95 * punch),
              gain(boom, 0.7 * punch))
    sig = echoes(sig, [(0.035, 0.16), (0.071, 0.09), (0.13, 0.045)])
    sig = saturate(sig, 2.2)
    return normalize(sig, 0.95)


def shotgun_blast():
    return _gun_blast(0.34, 92, 1.0, 1.0, 111)


def shotgun_short():
    return _gun_blast(0.20, 105, 1.15, 0.62, 121, punch=0.9)


def shotgun_distant():
    s = _gun_blast(0.40, 74, 0.5, 1.5, 131, punch=0.8)
    return normalize(lowpass(s, 2400), 0.80)


def shotgun_pump():
    """The rack: two metallic clacks."""
    def clack(f, seed, d):
        m = env_perc(bandpass(noise(0.09, seed), f, q=9.0), 0.0, d, 5.0)
        low = env_perc(lowpass(noise(0.09, seed + 1), 420), 0.0, d * 0.8, 6.0)
        return mix(m, gain(low, 0.8))
    total = 0.26
    a = delay_at(clack(2600, 141, 0.016), 0.0, total, 0.9)
    b = delay_at(clack(1900, 151, 0.020), 0.085, total, 1.0)
    c = delay_at(clack(3200, 161, 0.010), 0.150, total, 0.5)
    return normalize(saturate(mix(a, b, c), 1.8), 0.90)


# ============================================================ PISTOL PACK

def pistol_9mm():
    return _gun_blast(0.19, 120, 1.35, 0.55, 171, punch=0.85)


def pistol_revolver():
    return _gun_blast(0.26, 98, 1.15, 0.85, 181, punch=1.0)


def pistol_suppressed():
    s = mix(
        env_perc(sweep_lowpass(noise(0.12, 191), 2600, 300), 0.001, 0.020, 4.0),
        gain(env_perc(osc(0.12, lambda t: 150 * (1 - 0.5 * t)), 0.0, 0.018, 4.0), 0.8),
        gain(env_perc(bandpass(noise(0.06, 192), 3000, q=6.0), 0.0, 0.006, 6.0), 0.35),
    )
    return normalize(saturate(s, 1.5), 0.78)


# ============================================================ LASER PACK

def laser_zap():
    dur = 0.15
    sweep = osc(dur, lambda t: 2800 * math.exp(-3.4 * t) + 260)
    sig = env_perc(sweep, 0.002, 0.032, 3.0)
    fizz = env_perc(bandpass(noise(dur, 201), 2400, q=3.0), 0.0, 0.018, 4.0)
    return normalize(mix(sig, gain(fizz, 0.22)), 0.80)


def laser_pulse():
    dur = 0.12
    sq = osc(dur, lambda t: 1500 * math.exp(-4.5 * t) + 220, kind="square")
    sig = env_perc(lowpass(sq, 5200), 0.001, 0.022, 3.5)
    sig = echoes(sig, [(0.045, 0.28), (0.085, 0.12)])
    return normalize(sig, 0.72)


def laser_charge():
    dur = 0.17
    up = osc(dur, lambda t: 300 + 2400 * (t ** 1.8))
    sig = env_ad(up, 0.055, 0.05, curve=2.5)
    shimmer = env_ad(fm(dur, 900, 2.01, 4.0, decay=3.0), 0.05, 0.05)
    return normalize(mix(sig, gain(shimmer, 0.35)), 0.74)


# ============================================================ SCI-FI PACK

def scifi_blip():
    sig = fm(0.11, 760, 3.03, 7.0, decay=6.0)
    return normalize(env_perc(sig, 0.001, 0.024, 4.0), 0.76)


def scifi_comm():
    a = env_perc(osc(0.045, 1180), 0.020, 0.006, 6.0)
    b = env_perc(osc(0.055, 1560), 0.028, 0.008, 6.0)
    total = 0.12
    return normalize(mix(delay_at(a, 0.0, total), delay_at(b, 0.048, total)), 0.70)


def scifi_warp():
    dur = 0.16
    base = osc(dur, lambda t: 180 + 1500 * (t ** 2.2), kind="saw")
    filt = sweep_lowpass(base, 500, 6000, q=1.0)
    sig = env_ad(filt, 0.02, 0.06, curve=2.2)
    return normalize(mix(sig, gain(env_perc(fm(dur, 420, 1.5, 6.0, decay=2.0), 0.01, 0.05), 0.4)), 0.74)


# ============================================================ DRUM PACK

def drum_kick():
    dur = 0.22
    body = env_perc(osc(dur, lambda t: 48 + 130 * math.exp(-22 * t)), 0.0, 0.055, 3.2)
    click = env_perc(highpass(noise(0.012, 301), 2200), 0.0, 0.003, 8.0)
    return normalize(saturate(mix(body, gain(click, 0.30)), 1.7), 0.94)


def drum_snare():
    dur = 0.17
    tone = mix(env_perc(osc(dur, 185), 0.0, 0.030, 5.0),
               gain(env_perc(osc(dur, 332), 0.0, 0.024, 5.0), 0.7))
    rattle = env_perc(highpass(noise(dur, 311), 1600), 0.0, 0.038, 4.0)
    return normalize(saturate(mix(gain(tone, 0.6), gain(rattle, 0.9)), 1.4), 0.88)


def drum_hat():
    sig = env_perc(highpass(noise(0.06, 321), 7800), 0.0, 0.011, 6.0)
    sig = mix(sig, gain(env_perc(bandpass(noise(0.06, 322), 11000, q=3.0), 0.0, 0.008, 6.0), 0.6))
    return normalize(sig, 0.66)


def drum_tom():
    dur = 0.22
    body = env_perc(osc(dur, lambda t: 130 + 190 * math.exp(-14 * t)), 0.0, 0.055, 3.5)
    skin = env_perc(bandpass(noise(0.05, 331), 900, q=2.0), 0.0, 0.010, 6.0)
    return normalize(saturate(mix(body, gain(skin, 0.28)), 1.5), 0.90)


# ============================================================ BUBBLE PACK

def _pop(f0, f1, dur, seed, wet=0.25):
    sig = env_perc(osc(dur, lambda t: f0 + (f1 - f0) * (t ** 0.55)), 0.0, dur * 0.22, 4.5)
    lips = env_perc(bandpass(noise(0.012, seed), f1 * 1.6, q=4.0), 0.0, 0.0035, 7.0)
    return normalize(mix(sig, gain(lips, wet)), 0.74)


def bubble_pop():
    return _pop(420, 1150, 0.075, 401)


def bubble_deep():
    return _pop(240, 700, 0.10, 411, wet=0.18)


def bubble_tiny():
    return _pop(900, 2300, 0.045, 421, wet=0.32)


# ============================================================ ARCADE PACK

def _note(freq, dur, kind="square", decay=0.05):
    return env_perc(lowpass(osc(dur, freq, kind=kind), 7000), 0.0, decay, 2.2)


def arcade_coin():
    total = 0.20
    a = _note(988, 0.055, decay=0.05)
    b = _note(1319, 0.16, decay=0.06)
    return normalize(gain(mix(delay_at(a, 0.0, total), delay_at(b, 0.052, total)), 0.85), 0.72)


def arcade_jump():
    dur = 0.13
    sig = _note(lambda t: 320 + 620 * t, dur, decay=0.05)
    return normalize(sig, 0.70)


def arcade_blip():
    total = 0.075
    a = _note(760, 0.03, decay=0.02)
    b = _note(1010, 0.045, decay=0.025)
    return normalize(mix(delay_at(a, 0.0, total), delay_at(b, 0.028, total)), 0.68)


def arcade_powerup():
    total = 0.24
    freqs = [523, 659, 784, 1046]
    parts = [delay_at(_note(f, 0.07, decay=0.028), i * 0.045, total)
             for i, f in enumerate(freqs)]
    return normalize(gain(mix(*parts), 0.9), 0.72)


# ============================================================ MANIFEST

PACKS = [
    {
        "id": "shotgun", "name": "Shotgun", "symbol": "scope",
        "blurb": "Every keystroke is a 12-gauge.",
        "sounds": [
            ("shotgun_blast", "Shotgun 1 · Blast", shotgun_blast),
            ("shotgun_short", "Shotgun 2 · Short", shotgun_short),
            ("shotgun_distant", "Shotgun 3 · Distant", shotgun_distant),
            ("shotgun_pump", "Shotgun 4 · Pump", shotgun_pump),
        ],
    },
    {
        "id": "mechanical", "name": "Mechanical Keyboard", "symbol": "keyboard",
        "blurb": "Clicky switches, no desk space required.",
        "sounds": [
            ("switch_blue", "Switch 1 · Clicky Blue", switch_blue),
            ("switch_brown", "Switch 2 · Tactile Brown", switch_brown),
            ("switch_red", "Switch 3 · Linear Red", switch_red),
            ("switch_thock", "Switch 4 · Deep Thock", switch_thock),
        ],
    },
    {
        "id": "typewriter", "name": "Typewriter", "symbol": "text.alignleft",
        "blurb": "Mid-century newsroom energy.",
        "sounds": [
            ("typewriter_1", "Typewriter 1", typewriter_1),
            ("typewriter_2", "Typewriter 2 · Heavy", typewriter_2),
            ("typewriter_3", "Typewriter 3 · Bright", typewriter_3),
        ],
    },
    {
        "id": "pistol", "name": "Pistol", "symbol": "target",
        "blurb": "Sharper and faster than the shotgun.",
        "sounds": [
            ("pistol_9mm", "Pistol 1 · 9mm", pistol_9mm),
            ("pistol_revolver", "Pistol 2 · Revolver", pistol_revolver),
            ("pistol_suppressed", "Pistol 3 · Suppressed", pistol_suppressed),
        ],
    },
    {
        "id": "laser", "name": "Laser", "symbol": "bolt.horizontal",
        "blurb": "Pew pew, all day long.",
        "sounds": [
            ("laser_zap", "Laser 1 · Zap", laser_zap),
            ("laser_pulse", "Laser 2 · Pulse", laser_pulse),
            ("laser_charge", "Laser 3 · Charge", laser_charge),
        ],
    },
    {
        "id": "scifi", "name": "Sci-Fi", "symbol": "sparkles",
        "blurb": "Console blips from a friendlier future.",
        "sounds": [
            ("scifi_blip", "Sci-Fi 1 · Blip", scifi_blip),
            ("scifi_comm", "Sci-Fi 2 · Comm", scifi_comm),
            ("scifi_warp", "Sci-Fi 3 · Warp", scifi_warp),
        ],
    },
    {
        "id": "drum", "name": "Drum Kit", "symbol": "metronome",
        "blurb": "Type a beat. Random mode strongly advised.",
        "sounds": [
            ("drum_kick", "Kick", drum_kick),
            ("drum_snare", "Snare", drum_snare),
            ("drum_hat", "Hi-Hat", drum_hat),
            ("drum_tom", "Tom", drum_tom),
        ],
    },
    {
        "id": "bubble", "name": "Bubble Pop", "symbol": "bubble.left",
        "blurb": "Soft, round and weirdly satisfying.",
        "sounds": [
            ("bubble_pop", "Pop 1", bubble_pop),
            ("bubble_deep", "Pop 2 · Deep", bubble_deep),
            ("bubble_tiny", "Pop 3 · Tiny", bubble_tiny),
        ],
    },
    {
        "id": "click", "name": "Click", "symbol": "cursorarrow.click",
        "blurb": "Understated. The one you can use in a meeting.",
        "sounds": [
            ("click_soft", "Click 1 · Soft", click_soft),
            ("click_crisp", "Click 2 · Crisp", click_crisp),
            ("click_tick", "Click 3 · Tick", click_tick),
        ],
    },
    {
        "id": "arcade", "name": "Arcade", "symbol": "gamecontroller",
        "blurb": "8-bit chiptune for your inbox.",
        "sounds": [
            ("arcade_coin", "Coin", arcade_coin),
            ("arcade_jump", "Jump", arcade_jump),
            ("arcade_blip", "Blip", arcade_blip),
            ("arcade_powerup", "Power-Up", arcade_powerup),
        ],
    },
]


# Files are peak-normalised (best use of 16-bit headroom), then a playback
# gain is written into the manifest so a soft "tick" and a shotgun blast sit at
# comparable perceived levels. Only a fraction of the difference is corrected —
# a shotgun *should* still hit harder than a click.
TARGET_RMS = 0.155        # onset-window RMS the matching aims at
MATCH_STRENGTH = 0.6      # 0 = no matching, 1 = fully flat
GAIN_RANGE_DB = (-6.0, 9.0)


def playback_gain(info):
    rms = max(info["rms"], 1e-6)
    delta_db = 20.0 * math.log10(TARGET_RMS / rms) * MATCH_STRENGTH
    delta_db = max(GAIN_RANGE_DB[0], min(GAIN_RANGE_DB[1], delta_db))
    g = 10.0 ** (delta_db / 20.0)
    # never let the matching push a peak-normalised file into clipping
    g = min(g, 0.99 / max(info["peak"], 1e-6))
    return g, 20.0 * math.log10(g)


def main():
    os.makedirs(OUT, exist_ok=True)
    manifest = {"version": 1, "packs": []}
    total = 0

    for pack in PACKS:
        pack_dir = os.path.join(OUT, pack["id"])
        os.makedirs(pack_dir, exist_ok=True)
        entry = {
            "id": pack["id"],
            "name": pack["name"],
            "symbol": pack["symbol"],
            "blurb": pack["blurb"],
            "sounds": [],
        }
        for sid, name, fn in pack["sounds"]:
            path = os.path.join(pack_dir, sid + ".wav")
            info = write_wav(path, fn())
            g, g_db = playback_gain(info)
            entry["sounds"].append({
                "id": "%s.%s" % (pack["id"], sid),
                "name": name,
                "file": "%s/%s.wav" % (pack["id"], sid),
                "duration": round(info["duration"], 4),
                "gain": round(g, 4),
            })
            total += 1
            print("  %-32s %6.0f ms  %6.1f KB  gain %+5.1f dB" % (
                entry["sounds"][-1]["id"], info["duration"] * 1000,
                os.path.getsize(path) / 1024.0, g_db))
        manifest["packs"].append(entry)

    with open(os.path.join(OUT, "packs.json"), "w") as f:
        json.dump(manifest, f, indent=2)
        f.write("\n")

    print("\n%d sounds in %d packs -> %s" % (total, len(PACKS), OUT))


if __name__ == "__main__":
    main()
