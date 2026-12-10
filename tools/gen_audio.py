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


NOTE_NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(name):
    """'A4' -> 440.0 (naturals only: the tune stays in C major / A minor)."""
    return 440.0 * 2 ** ((NOTE_NAMES[name[0]] + 12 * (int(name[1:]) + 1) - 69) / 12.0)


def third_below(name):
    """The diatonic third under a note (for the harmony line)."""
    order = "CDEFGAB"
    i = order.index(name[0]) - 2
    octave = int(name[1:])
    if i < 0:
        i += 7
        octave -= 1
    return order[i] + str(octave)


def whistle(f, dur, breathy=0.03):
    m = int(dur * SR)
    out, phase = [], 0.0
    for i in range(m):
        t = i / SR
        vib = 1.0 + 0.006 * math.sin(2 * math.pi * 5.5 * t) * min(1.0, t * 6)
        phase += 2 * math.pi * f * vib / SR
        a = min(1.0, t / 0.04) * min(1.0, (dur - t) / 0.06)
        out.append((math.sin(phase) + 0.12 * math.sin(2 * phase) + random.uniform(-1, 1) * breathy) * a)
    return out


def mallet(f, dur):
    """A soft marimba-like note: a quick knock, a round body, a short ring."""
    m = int(dur * SR)
    out, phase = [], 0.0
    for i in range(m):
        t = i / SR
        phase += 2 * math.pi * f / SR
        a = min(1.0, t / 0.003) * math.exp(-t * 7.0) * min(1.0, (dur - t) / 0.03)
        out.append((math.sin(phase) + 0.22 * math.sin(4 * phase) * math.exp(-t * 30.0)) * a)
    return out


def fiddle(f, dur):
    """A bowed voice: a few harmonics, a slow bow, a late vibrato."""
    m = int(dur * SR)
    out, phase = [], 0.0
    for i in range(m):
        t = i / SR
        vib = 1.0 + 0.008 * math.sin(2 * math.pi * 5.0 * t) * min(1.0, max(0.0, t - 0.15) * 3)
        phase += 2 * math.pi * f * vib / SR
        a = min(1.0, t / 0.09) * min(1.0, (dur - t) / 0.08)
        v = math.sin(phase) + 0.45 * math.sin(2 * phase) + 0.25 * math.sin(3 * phase) + 0.12 * math.sin(4 * phase)
        out.append(v * a)
    return out


def music():
    """Play-test 10: about two minutes (the 18-second loop grew repetitive fast).

    52 bars at 108 bpm, looping back to the start:
      intro (4)  guitar and a mallet arpeggio
      A (8)      the whistled tune (the old loop)
      A2 (8)     the tune again, with a harmony a third below and a fuller beat
      B (8)      a second tune on the mallets, in A minor
      break (4)  bass, shaker and picked notes
      C (8)      a bridge on the fiddle
      A3 (8)     the tune on the mallets, the whistle in harmony
      outro (4)  back to the intro's chords, ending on G to lead into it
    """
    bpm = 108.0
    beat = 60.0 / bpm
    C4, D4, E4, F4, G4, A4, B4, C5, D5 = (hz(x) for x in ("C4", "D4", "E4", "F4", "G4", "A4", "B4", "C5", "D5"))
    chords = {
        "C": [G4, C4, E4, C5],
        "G": [G4, D4, G4, B4],
        "Am": [A4, C4, E4, A4],
        "F": [A4, C4, F4, A4],
        "Dm": [A4, D4, F4, D5],
    }
    roots = {"C": 130.81, "G": 98.0, "Am": 110.0, "F": 87.31, "Dm": 146.83}
    sections = [
        ("intro", ["C", "C", "F", "G"]),
        ("A", ["C", "G", "Am", "F", "C", "G", "F", "G"]),
        ("A2", ["C", "G", "Am", "F", "C", "G", "F", "G"]),
        ("B", ["Am", "F", "C", "G", "Am", "F", "G", "G"]),
        ("break", ["Am", "F", "C", "G"]),
        ("C", ["F", "C", "G", "Am", "F", "C", "Dm", "G"]),
        ("A3", ["C", "G", "Am", "F", "C", "G", "F", "G"]),
        ("outro", ["C", "F", "C", "G"]),
    ]
    bars = sum(len(prog) for _, prog in sections)
    n = int(round(bars * 4 * beat * SR))
    buf = [0.0] * n

    def add(track, start, g=1.0):
        s = int(start * SR)
        for i, v in enumerate(track):
            buf[(s + i) % n] += v * g   # wrap the tails so the loop is seamless

    tune_a = [
        (0, "E5", 1), (1, "G5", 1), (2, "C6", 1.5), (3.5, "A5", 0.5),
        (4, "G5", 1.5), (5.5, "D5", 0.5), (6, "G5", 2),
        (8, "A5", 1), (9, "C6", 1), (10, "A5", 1), (11, "E5", 1),
        (12, "F5", 1.5), (13.5, "A5", 0.5), (14, "C6", 2),
        (16, "E5", 0.5), (16.5, "G5", 0.5), (17, "C6", 1), (18, "G5", 1), (19, "E5", 1),
        (20, "D5", 1), (21, "G5", 1), (22, "D5", 2),
        (24, "F5", 1), (25, "A5", 1), (26, "C6", 1), (27, "A5", 1),
        (28, "G5", 1), (29, "D5", 1), (30, "G5", 1.5),
    ]
    tune_b = [
        (0, "E5", 1), (1, "A5", 1), (2, "C6", 1.5), (3.5, "B5", 0.5),
        (4, "A5", 1.5), (5.5, "G5", 0.5), (6, "F5", 2),
        (8, "E5", 1), (9, "G5", 1), (10, "C6", 1), (11, "G5", 1),
        (12, "D6", 1.5), (13.5, "B5", 0.5), (14, "G5", 2),
        (16, "C6", 1), (17, "B5", 0.5), (17.5, "A5", 0.5), (18, "E5", 2),
        (20, "F5", 1), (21, "A5", 1), (22, "C6", 2),
        (24, "B5", 1), (25, "D6", 1), (26, "B5", 1), (27, "G5", 1),
        (28, "A5", 1), (29, "B5", 1), (30, "D6", 2),
    ]
    tune_c = [
        (0, "A4", 2), (2, "C5", 1), (3, "F5", 1),
        (4, "E5", 2), (6, "G4", 2),
        (8, "D5", 1.5), (9.5, "B4", 0.5), (10, "G4", 2),
        (12, "C5", 1), (13, "E5", 1), (14, "A5", 2),
        (16, "A5", 1.5), (17.5, "G5", 0.5), (18, "F5", 1), (19, "C5", 1),
        (20, "E5", 1), (21, "G5", 1), (22, "C5", 2),
        (24, "D5", 1), (25, "F5", 1), (26, "A5", 1), (27, "F5", 1),
        (28, "G5", 2), (30, "D5", 1), (31, "B4", 1),
    ]
    strums_full = [(0.0, 1.0, False), (1.0, 0.8, False), (1.5, 0.55, True), (2.5, 0.6, True), (3.0, 0.8, False), (3.5, 0.55, True)]
    strums_light = [(0.0, 0.8, False), (2.0, 0.6, False), (3.0, 0.45, True)]
    cache = {}

    def strum(name, at, pattern, g):
        notes = chords[name]
        for (pos, vol, up) in pattern:
            order = list(reversed(notes)) if up else notes
            for k, f in enumerate(order):
                if f not in cache:
                    cache[f] = pluck(f, 0.9, 0.9955)
                add(cache[f], at + pos * beat + k * 0.014, vol * 0.5 * g)

    def bass(name, at, walk):
        root = roots[name]
        for pos in ((0.0, 2.0) if not walk else (0.0, 1.0, 2.0, 3.0)):
            f = root * (1.5 if walk and pos in (1.0, 3.0) else 1.0)
            add(tone(f, beat * (1.6 if not walk else 0.9), (1.0, 0.4, 0.15), 1.5), at + pos * beat, 0.5)

    def shaker(at, g=0.07, sixteenths=False):
        steps = [k * 0.25 for k in range(16)] if sixteenths else [0.5, 1.5, 2.5, 3.5]
        for pos in steps:
            accent = 1.0 if (pos * 2) % 2 == 1 else 0.55
            add(noise(0.05, 0.9, 2.0), at + pos * beat, g * accent)

    def arpeggio(name, at, g):
        notes = sorted(chords[name])
        for k, pos in enumerate((0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5)):
            f = notes[[0, 1, 2, 3, 2, 1, 2, 3][k]] * 2.0
            add(mallet(f, beat * 0.9), at + pos * beat, g)

    def melody(tune, at, voice, g, shift=None, octave=0):
        for (pos, note, length) in tune:
            name = shift(note) if shift else note
            f = hz(name) * (2.0 ** octave)
            dur = length * beat
            if voice == "whistle":
                add(whistle(f, dur), at + pos * beat, g)
            elif voice == "mallet":
                add(mallet(f, max(dur, beat * 0.9)), at + pos * beat, g)
            else:
                add(fiddle(f, dur), at + pos * beat, g)

    bar0 = 0
    for label, prog in sections:
        at = bar0 * 4 * beat
        for b, name in enumerate(prog):
            t = at + b * 4 * beat
            if label in ("intro", "outro"):
                strum(name, t, strums_light, 0.9)
                bass(name, t, False)
                arpeggio(name, t, 0.1)
                if b >= 2:
                    shaker(t, 0.05)
            elif label == "break":
                bass(name, t, True)
                shaker(t, 0.06, True)
                for k, pos in enumerate((0.0, 1.5, 3.0)):
                    f = sorted(chords[name])[k + 1] * 2.0
                    if f not in cache:
                        cache[f] = pluck(f, 0.9, 0.9955)
                    add(cache[f], t + pos * beat, 0.3)
            else:
                strum(name, t, strums_full, 1.0 if label != "B" else 0.8)
                bass(name, t, label in ("A2", "C"))
                shaker(t, 0.07, label == "A2")
        if label == "A":
            melody(tune_a, at, "whistle", 0.22)
        elif label == "A2":
            melody(tune_a, at, "whistle", 0.22)
            melody(tune_a, at, "whistle", 0.12, shift=third_below)
        elif label == "B":
            melody(tune_b, at, "mallet", 0.3)
        elif label == "C":
            melody(tune_c, at, "fiddle", 0.13)
        elif label == "A3":
            melody(tune_a, at, "mallet", 0.28)
            melody(tune_a, at, "whistle", 0.1, shift=third_below)
        bar0 += len(prog)
    # v4: the game plays audio/music.ogg. The WAV is only the encoder's input
    # (see devtools/encode_music.py), kept out of the exported project.
    save("music", buf, 0.7, MUSIC_SRC)


if __name__ == "__main__":
    sfx()
    music()
    print("audio written to", OUT)
