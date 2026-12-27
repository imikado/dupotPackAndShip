#!/usr/bin/env python3
"""Genere les bruitages de Pack & Ship (22050 Hz, mono, 16 bits).

Bibliotheque standard seulement, graine fixe : deux passages donnent les memes
fichiers. roar.wav est copie de Save the Sheep, pas genere ici.
Apres coup : godot --headless --import
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio" / "sfx"
rng = random.Random(1234)


def square(phase):
    return 1.0 if phase % 1.0 < 0.5 else -1.0


def sine(phase):
    return math.sin(math.tau * phase)


def noise(_phase=0.0):
    return rng.uniform(-1.0, 1.0)


def tone(duration, freq, shape=sine, volume=0.5, attack=0.005, release=0.03):
    """freq : nombre ou fonction du temps relatif (0 a 1)."""
    count = int(duration * RATE)
    phase = 0.0
    out = []
    for i in range(count):
        t = i / count
        phase += (freq(t) if callable(freq) else freq) / RATE
        env = min(1.0, i / (attack * RATE), (count - 1 - i) / (release * RATE))
        out.append(shape(phase) * volume * env)
    return out


def mix(*tracks):
    out = [0.0] * max(len(track) for track in tracks)
    for track in tracks:
        for i, value in enumerate(track):
            out[i] += value
    return out


def silence(duration):
    return [0.0] * int(duration * RATE)


def horn():
    blast = lambda d: mix(tone(d, 392, square, 0.22), tone(d, 494, square, 0.22))
    return blast(0.12) + silence(0.05) + blast(0.25)


def horn_duck():
    quack = lambda d: tone(d, lambda t: 330 - 110 * t, square, 0.3, release=0.04)
    return quack(0.13) + silence(0.04) + quack(0.2)


def horn_train():
    chord = lambda d: mix(tone(d, 277, square, 0.16, 0.03), tone(d, 330, square, 0.16, 0.03),
                          tone(d, 415, square, 0.14, 0.03))
    return chord(0.18) + silence(0.06) + chord(0.45)


def box_close():
    flap = mix(tone(0.07, lambda t: 180 - 90 * t, sine, 0.6, release=0.05),
               tone(0.05, 1.0, noise, 0.25, release=0.04))
    return flap + silence(0.03) + tone(0.09, 1.0, noise, 0.2, release=0.08)


def throw_ok():
    return tone(0.06, 660, square, 0.2) + tone(0.12, 990, square, 0.2, release=0.08)


def bleat():
    # voix chevrotante : hauteur et volume modules vite
    voice = tone(0.5, lambda t: 420 - 60 * t + 22 * sine(t * 9), square, 0.25, 0.03, 0.12)
    return [v * (0.7 + 0.3 * sine(i / RATE * 18)) for i, v in enumerate(voice)]


def break_():
    crash = tone(0.25, 1.0, noise, 0.5, 0.001, 0.22)
    shards = silence(0.02)
    for freq in (2400, 1900, 3100, 1500):
        shards += tone(0.04, freq, sine, 0.3, 0.001, 0.035)
    return mix(crash, shards)


def coin():
    return tone(0.05, 988, square, 0.18) + tone(0.14, 1319, square, 0.18, release=0.11)


def express():
    out = []
    for freq in (523, 659, 784, 1047):
        out += tone(0.055, freq, square, 0.2, release=0.015)
    return out + tone(0.15, 1319, square, 0.2, release=0.12)


def engine():
    # 0,5 s : chaque composante fait un nombre entier de periodes (multiple de
    # 2 Hz), le raccord de la boucle est donc sans clic
    parts = [(56, 0.30), (112, 0.18), (168, 0.10), (224, 0.06), (14, 0.08)]
    parts += [(2 * rng.randint(120, 400), 0.012) for _ in range(12)]
    phases = [rng.random() for _ in parts]
    return [sum(vol * sine(freq * i / RATE + phase)
                for (freq, vol), phase in zip(parts, phases))
            for i in range(RATE // 2)]


SOUNDS = {
    "horn": horn, "box_close": box_close, "throw_ok": throw_ok, "bleat": bleat,
    "break": break_, "coin": coin, "express": express, "engine": engine,
    "horn_duck": horn_duck, "horn_train": horn_train,
}


def write(name, samples):
    with wave.open(str(OUT / (name + ".wav")), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767)) for v in samples))


if __name__ == "__main__":
    for name, make in SOUNDS.items():
        write(name, make())
        print(name)
