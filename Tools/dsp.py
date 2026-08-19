"""
Minimal pure-stdlib DSP toolkit used to synthesise the built-in keyboard sounds.

No third-party dependencies on purpose: `python3 Tools/generate_sounds.py` must
work on a stock macOS Python install.

Author: Adeel Ahsan — https://aeronautyy.com
"""

import math
import random
import struct
import wave

SR = 48000          # sample rate of every generated asset
BIT_DEPTH = 16


# ---------------------------------------------------------------- primitives

def silence(dur):
    return [0.0] * max(1, int(dur * SR))


def noise(dur, seed=None):
    rng = random.Random(seed)
    return [rng.uniform(-1.0, 1.0) for _ in range(max(1, int(dur * SR)))]


def osc(dur, freq, kind="sine", phase=0.0, detune=0.0):
    """Oscillator. `freq` may be a float or a callable f(t_normalised)->Hz."""
    n = max(1, int(dur * SR))
    out = [0.0] * n
    ph = phase
    for i in range(n):
        t = i / n
        f = freq(t) if callable(freq) else freq
        f += detune
        ph += 2.0 * math.pi * f / SR
        if kind == "sine":
            v = math.sin(ph)
        elif kind == "square":
            v = 1.0 if math.sin(ph) >= 0.0 else -1.0
        elif kind == "saw":
            v = 2.0 * ((ph / (2.0 * math.pi)) % 1.0) - 1.0
        elif kind == "tri":
            x = (ph / (2.0 * math.pi)) % 1.0
            v = 4.0 * abs(x - 0.5) - 1.0
        else:
            raise ValueError(kind)
        out[i] = v
    return out


def fm(dur, carrier, ratio, index, decay=None):
    """Simple 2-operator FM voice — great for bells, blips and sci-fi tones."""
    n = max(1, int(dur * SR))
    out = [0.0] * n
    cph = mph = 0.0
    for i in range(n):
        t = i / n
        idx = index * (math.exp(-decay * t) if decay else 1.0)
        mph += 2.0 * math.pi * (carrier * ratio) / SR
        cph += 2.0 * math.pi * carrier / SR
        out[i] = math.sin(cph + idx * math.sin(mph))
    return out


# ---------------------------------------------------------------- envelopes

def env_exp(sig, decay, start=1.0):
    """Exponential decay. `decay` = time-constants across the whole buffer."""
    n = len(sig)
    return [s * start * math.exp(-decay * (i / n)) for i, s in enumerate(sig)]


def env_ad(sig, attack, release, curve=2.0):
    """Attack/decay envelope, times in seconds."""
    n = len(sig)
    a = max(1, int(attack * SR))
    out = [0.0] * n
    for i, s in enumerate(sig):
        if i < a:
            g = i / a
        else:
            x = (i - a) / max(1, int(release * SR))
            g = math.exp(-curve * 3.0 * x) if x < 1.0 else 0.0
        out[i] = s * g
    return out


def env_perc(sig, hold=0.0, decay=0.08, curve=4.0):
    n = len(sig)
    h = int(hold * SR)
    out = [0.0] * n
    for i, s in enumerate(sig):
        if i < h:
            g = 1.0
        else:
            x = (i - h) / (decay * SR)
            g = math.exp(-curve * x)
        out[i] = s * g
    return out


def fade_in(sig, dur=0.0008):
    n = min(len(sig), int(dur * SR))
    for i in range(n):
        sig[i] *= i / n
    return sig


def fade_out(sig, dur=0.004):
    n = min(len(sig), int(dur * SR))
    ln = len(sig)
    for i in range(n):
        sig[ln - n + i] *= 1.0 - (i / n)
    return sig


# ---------------------------------------------------------------- filters

def _biquad(sig, b0, b1, b2, a0, a1, a2):
    b0, b1, b2, a1, a2 = b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0
    x1 = x2 = y1 = y2 = 0.0
    out = [0.0] * len(sig)
    for i, x0 in enumerate(sig):
        y0 = b0 * x0 + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        out[i] = y0
        x2, x1 = x1, x0
        y2, y1 = y1, y0
    return out


def lowpass(sig, freq, q=0.707):
    w = 2.0 * math.pi * min(freq, SR * 0.49) / SR
    alpha = math.sin(w) / (2.0 * q)
    cw = math.cos(w)
    return _biquad(sig, (1 - cw) / 2, 1 - cw, (1 - cw) / 2, 1 + alpha, -2 * cw, 1 - alpha)


def highpass(sig, freq, q=0.707):
    w = 2.0 * math.pi * min(freq, SR * 0.49) / SR
    alpha = math.sin(w) / (2.0 * q)
    cw = math.cos(w)
    return _biquad(sig, (1 + cw) / 2, -(1 + cw), (1 + cw) / 2, 1 + alpha, -2 * cw, 1 - alpha)


def bandpass(sig, freq, q=4.0):
    w = 2.0 * math.pi * min(freq, SR * 0.49) / SR
    alpha = math.sin(w) / (2.0 * q)
    cw = math.cos(w)
    return _biquad(sig, alpha, 0.0, -alpha, 1 + alpha, -2 * cw, 1 - alpha)


def peaking(sig, freq, gain_db, q=1.0):
    a = 10 ** (gain_db / 40.0)
    w = 2.0 * math.pi * min(freq, SR * 0.49) / SR
    alpha = math.sin(w) / (2.0 * q)
    cw = math.cos(w)
    return _biquad(sig, 1 + alpha * a, -2 * cw, 1 - alpha * a,
                   1 + alpha / a, -2 * cw, 1 - alpha / a)


def sweep_lowpass(sig, f_start, f_end, q=0.9):
    """One-pole LP with a moving cutoff — cheap but effective filter sweep."""
    out = [0.0] * len(sig)
    y = 0.0
    n = len(sig)
    for i, x in enumerate(sig):
        f = f_start + (f_end - f_start) * (i / n)
        a = 1.0 - math.exp(-2.0 * math.pi * max(20.0, f) / SR)
        y += a * (x - y)
        out[i] = y
    return out


# ---------------------------------------------------------------- utilities

def mix(*signals):
    n = max(len(s) for s in signals)
    out = [0.0] * n
    for s in signals:
        for i, v in enumerate(s):
            out[i] += v
    return out


def gain(sig, g):
    return [s * g for s in sig]


def pad_to(sig, dur):
    n = int(dur * SR)
    return sig + [0.0] * max(0, n - len(sig)) if len(sig) < n else sig[:n]


def delay_at(sig, offset, total_dur, level=1.0):
    """Place `sig` at `offset` seconds inside a buffer of `total_dur`."""
    out = [0.0] * int(total_dur * SR)
    start = int(offset * SR)
    for i, v in enumerate(sig):
        j = start + i
        if j < len(out):
            out[j] += v * level
    return out


def echoes(sig, taps):
    """taps = [(delay_seconds, level), ...] — poor man's early reflections."""
    extra = max(d for d, _ in taps)
    out = sig + [0.0] * int(extra * SR + 1)
    for d, lvl in taps:
        off = int(d * SR)
        for i, v in enumerate(sig):
            out[off + i] += v * lvl
    return out


def saturate(sig, drive=2.0):
    return [math.tanh(s * drive) / math.tanh(drive) for s in sig]


def normalize(sig, peak=0.92):
    m = max((abs(s) for s in sig), default=0.0)
    if m < 1e-9:
        return sig
    k = peak / m
    return [s * k for s in sig]


def trim_silence(sig, threshold=0.0008):
    """Drop trailing near-silence so playback latency isn't padded by dead air."""
    end = len(sig)
    while end > 1 and abs(sig[end - 1]) < threshold:
        end -= 1
    return sig[:end]


def analyze(sig, window=0.06):
    """Peak plus RMS over the first `window` seconds.

    Short transients are judged more by their onset energy than by their
    full-length RMS, so the onset window is what the loudness matching in
    `generate_sounds.py` keys off.
    """
    n = len(sig)
    k = max(1, min(n, int(window * SR)))
    peak = max((abs(s) for s in sig), default=0.0)
    rms = math.sqrt(sum(s * s for s in sig[:k]) / k)
    return {"peak": peak, "rms": rms, "duration": n / SR}


def write_wav(path, sig):
    sig = trim_silence(sig)
    sig = fade_out(fade_in(list(sig)))
    info = analyze(sig)
    full = 2 ** (BIT_DEPTH - 1) - 1
    frames = bytearray()
    for s in sig:
        v = int(max(-1.0, min(1.0, s)) * full)
        frames += struct.pack("<h", v)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(BIT_DEPTH // 8)
        w.setframerate(SR)
        w.writeframes(bytes(frames))
    return info
