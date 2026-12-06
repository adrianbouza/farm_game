#!/usr/bin/env python3
"""Generates every sound in res://audio procedurally (original, CC0).

    python3 tools/gen_audio.py

Replace any .wav with your own file of the same name to swap a sound.
"""
import math
import os
import random
import struct
import wave

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio")
MUSIC_SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "music_src")
random.seed(7)


def save(name, samples, peak=0.9, out=None):
    out = out or OUT
    m = max(1e-9, max(abs(s) for s in samples))
    k = peak / m
    data = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * k)) * 32767)) for s in samples)
    os.makedirs(out, exist_ok=True)
    with wave.open(os.path.join(out, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


def env(t, dur, attack=0.004, power=3.0):
    if t < attack:
        return t / attack
    return max(0.0, 1.0 - (t - attack) / (dur - attack)) ** power


def sweep(f0, f1, dur, power=3.0, harmonics=(1.0,)):
    out, phase = [], 0.0
    n = int(dur * SR)
    for i in range(n):
        t = i / SR
        f = f0 + (f1 - f0) * (t / dur)
        phase += 2 * math.pi * f / SR
        v = sum(a * math.sin(phase * (h + 1)) for h, a in enumerate(harmonics))
        out.append(v * env(t, dur, power=power))
    return out


def noise(dur, lowpass=0.2, power=3.0):
    out, y = [], 0.0
    n = int(dur * SR)
    for i in range(n):
        y += lowpass * (random.uniform(-1, 1) - y)
        out.append(y * env(i / SR, dur, power=power))
    return out


def mix(*tracks):
    n = max(len(t) for t in tracks)
    out = [0.0] * n
    for t in tracks:
        for i, v in enumerate(t):
            out[i] += v
    return out


def delay(track, seconds):
    return [0.0] * int(seconds * SR) + track


def gain(track, g):
    return [v * g for v in track]


def tone(freq, dur, harmonics=(1.0, 0.3, 0.1), power=2.5):
    return sweep(freq, freq, dur, power, harmonics)


def pluck(freq, dur, damp=0.996, bright=0.5):
    """Karplus-Strong plucked string (ukulele-ish)."""
    n = max(2, int(SR / freq))
    buf = [random.uniform(-1, 1) for _ in range(n)]
    # soften the initial burst a little
    for i in range(1, n):
        buf[i] = bright * buf[i] + (1 - bright) * buf[i - 1]
    out = []
    total = int(dur * SR)
    idx = 0
    for i in range(total):
        v = buf[idx]
        nxt = buf[(idx + 1) % n]
        buf[idx] = damp * 0.5 * (v + nxt)
        out.append(v)
        idx = (idx + 1) % n
    return out


def sfx():
    save("pop", mix(sweep(520, 940, 0.07, 2.0), gain(noise(0.02, 0.6), 0.2)), 0.8)
    save("thud", mix(sweep(150, 60, 0.11, 2.5), gain(noise(0.05, 0.12), 0.8)), 0.8)
    save("cash", mix(noise(0.07, 0.55, 2.0), gain(delay(tone(2400, 0.05, (1.0,), 3.0), 0.01), 0.35)), 0.7)
    save("kaching", mix(gain(noise(0.03, 0.8), 0.5), delay(tone(1320, 0.35, (1.0, 0.5, 0.25), 3.0), 0.03),
                        delay(tone(1980, 0.45, (1.0, 0.4, 0.2), 3.0), 0.11)), 0.85)
    notes = [523.25, 659.25, 783.99, 1046.5]
    fan = []
    for i, f in enumerate(notes):
        fan.append(delay(tone(f, 0.5 if i == 3 else 0.16, (1.0, 0.45, 0.2, 0.1), 2.0), i * 0.09))
    fan.append(delay(tone(1318.5, 0.5, (1.0, 0.3), 2.0), 0.27))
    save("fanfare", mix(*fan), 0.85)
    save("step", mix(noise(0.05, 0.1, 2.0), gain(sweep(110, 70, 0.05, 2.0), 0.6)), 0.6)
    save("happy", mix(tone(659.25, 0.12, (1.0, 0.3), 2.0), delay(tone(880.0, 0.2, (1.0, 0.3), 2.5), 0.09)), 0.7)
    save("unhappy", mix(tone(311.1, 0.16, (1.0, 0.6, 0.4, 0.3), 1.5), delay(tone(233.1, 0.28, (1.0, 0.6, 0.4, 0.3), 2.0), 0.13)), 0.7)
    save("click", mix(tone(1000, 0.035, (1.0, 0.3), 2.0), gain(noise(0.01, 0.7), 0.3)), 0.6)
    # ---- v2
    save("squelch", mix(sweep(260, 90, 0.12, 2.0), gain(noise(0.09, 0.25, 2.0), 0.5)), 0.7)
    save("chop", mix(gain(noise(0.04, 0.9), 0.7), sweep(220, 110, 0.09, 3.0)), 0.75)
    save("mine", mix(gain(noise(0.025, 0.9), 0.5), tone(1500, 0.07, (1.0, 0.5, 0.3), 4.0), delay(tone(2100, 0.05, (1.0, 0.3), 4.0), 0.02)), 0.7)
    save("cluck", mix(sweep(700, 1100, 0.05, 2.0), delay(sweep(900, 600, 0.07, 2.0), 0.07)), 0.6)
    save("moo", mix(sweep(150, 120, 0.55, 1.2), gain(sweep(300, 240, 0.55, 1.2), 0.4)), 0.7)
    save("oink", mix(sweep(380, 260, 0.1, 1.5), delay(sweep(340, 230, 0.12, 1.5), 0.12), gain(noise(0.2, 0.08, 1.0), 0.25)), 0.6)
    save("baa", mix(*[delay(sweep(520 + 25 * (i % 2), 470, 0.07, 1.0), i * 0.06) for i in range(6)]), 0.6)
    save("horn", mix(tone(349.2, 0.42, (1.0, 0.6, 0.35, 0.2), 1.0), tone(440.0, 0.42, (1.0, 0.6, 0.35, 0.2), 1.0)), 0.65)
    # Millstone grind: seamless 2 s loop of rumbling low noise.
    n = SR * 2
    out, y, y2 = [], 0.0, 0.0
    raw = [random.uniform(-1, 1) for _ in range(n)]
    for rep in range(2):   # second pass starts with the filter already settled
        out = []
        for i in range(n):
            y += 0.06 * (raw[i] - y)
            y2 += 0.3 * (raw[i] - y2)
            t = i / SR
            wobble = 0.65 + 0.35 * math.sin(2 * math.pi * 3.0 * t) * math.sin(2 * math.pi * 0.5 * t)
            out.append((y * 2.2 + (y2 - y) * 0.15) * wobble)
    save("grind", out, 0.6)


def music():
    bpm = 108.0
    beat = 60.0 / bpm
    bars = 8
    n = int(bars * 4 * beat * SR)
    buf = [0.0] * n

    def add(track, start, g=1.0):
        s = int(start * SR)
        for i, v in enumerate(track):
            buf[(s + i) % n] += v * g   # wrap the tails so the loop is seamless

    G4, C4, D4, E4, F4, A4, B4, C5 = 392.0, 261.63, 293.66, 329.63, 349.23, 440.0, 493.88, 523.25
    chords = {
        "C": [G4, C4, E4, C5],
        "G": [G4, D4, G4, B4],
        "Am": [A4, C4, E4, A4],
        "F": [A4, C4, F4, A4],
    }
    progression = ["C", "G", "Am", "F", "C", "G", "F", "G"]
    strums = [(0.0, 1.0, False), (1.0, 0.8, False), (1.5, 0.55, True), (2.5, 0.6, True), (3.0, 0.8, False), (3.5, 0.55, True)]
    cache = {}
    for b, name in enumerate(progression):
        notes = chords[name]
        for (pos, vol, up) in strums:
            order = list(reversed(notes)) if up else notes
            for k, f in enumerate(order):
                if f not in cache:
                    cache[f] = pluck(f, 0.9, 0.9955)
                add(cache[f], (b * 4 + pos) * beat + k * 0.014, vol * 0.5)
        # soft bass note on beats 1 and 3
        root = {"C": 130.81, "G": 98.0, "Am": 110.0, "F": 87.31}[name]
        for pos in (0.0, 2.0):
            add(tone(root, beat * 1.6, (1.0, 0.4, 0.15), 1.5), (b * 4 + pos) * beat, 0.5)
        # shaker on the off-beats
        for pos in (0.5, 1.5, 2.5, 3.5):
            add(noise(0.05, 0.9, 2.0), (b * 4 + pos) * beat, 0.07)

    # Whistle melody: (beat position within the 8 bars, note, length in beats)
    E5, G5, A5, D5, C6, F5 = 659.25, 783.99, 880.0, 587.33, 1046.5, 698.46
    melody = [
        (0, E5, 1), (1, G5, 1), (2, C6, 1.5), (3.5, A5, 0.5),
        (4, G5, 1.5), (5.5, D5, 0.5), (6, G5, 2),
        (8, A5, 1), (9, C6, 1), (10, A5, 1), (11, E5, 1),
        (12, F5, 1.5), (13.5, A5, 0.5), (14, C6, 2),
        (16, E5, 0.5), (16.5, G5, 0.5), (17, C6, 1), (18, G5, 1), (19, E5, 1),
        (20, D5, 1), (21, G5, 1), (22, D5, 2),
        (24, F5, 1), (25, A5, 1), (26, C6, 1), (27, A5, 1),
        (28, G5, 1), (29, D5, 1), (30, G5, 1.5),
    ]
    for (pos, f, length) in melody:
        dur = length * beat
        m = int(dur * SR)
        track, phase = [], 0.0
        for i in range(m):
            t = i / SR
            vib = 1.0 + 0.006 * math.sin(2 * math.pi * 5.5 * t) * min(1.0, t * 6)
            phase += 2 * math.pi * f * vib / SR
            a = min(1.0, t / 0.04) * min(1.0, (dur - t) / 0.06)
            breath = random.uniform(-1, 1) * 0.03
            track.append((math.sin(phase) + 0.12 * math.sin(2 * phase) + breath) * a)
        add(track, pos * beat, 0.22)
    # v4: the game plays audio/music.ogg. The WAV is only the encoder's input
    # (see devtools/encode_music.py), kept out of the exported project.
    save("music", buf, 0.7, MUSIC_SRC)


if __name__ == "__main__":
    sfx()
    music()
    print("audio written to", OUT)
