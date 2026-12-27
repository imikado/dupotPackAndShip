#!/usr/bin/env python3
"""Compose les musiques du quai et de la ville de Pack & Ship.

Deux boucles chiptune originales (22050 Hz, mono) : dock.ogg (105 bpm, posee et
syncopee) et city.ogg (140 bpm, rapide). Bibliotheque standard et ffmpeg, graine
fixe. L'entrepot garde level.ogg, le volume moyen est regle sur le sien.
Apres coup : godot --headless --import
"""
import math
import random
import struct
import subprocess
import tempfile
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio" / "music"
MEAN_DB = -17.4  # volume moyen de level.ogg
PEAK_DB = -3.0
STEPS = 16  # doubles croches par mesure

NOTES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6,
         "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


def freq(name):
    midi = 12 * (int(name[-1]) + 1) + NOTES[name[:-1]]
    return 440.0 * 2 ** ((midi - 69) / 12)


def parse(bar):
    """"A4:3 -:1" : note (ou silence) et duree en doubles croches."""
    notes, step = [], 0
    for token in bar.split():
        name, length = token.split(":")
        if name != "-":
            notes.append((step, int(length), freq(name)))
        step += int(length)
    assert step == STEPS, bar
    return notes


# --- instruments --------------------------------------------------------------

def square(phase):
    return 1.0 if phase % 1.0 < 0.25 else -0.333


def triangle(phase):
    return 4.0 * abs(phase % 1.0 - 0.5) - 1.0


def note(pitch, duration, shape, volume, decay):
    count = int(duration * RATE)
    attack, release = 0.004 * RATE, 0.015 * RATE
    return [shape(pitch * i / RATE) * volume * math.exp(-decay * i / RATE)
            * min(1.0, i / attack, (count - 1 - i) / release) for i in range(count)]


def kick(rng):
    out, phase = [], 0.0
    for i in range(int(0.12 * RATE)):
        phase += (50 + 110 * math.exp(-i / RATE * 35)) / RATE
        out.append(math.sin(math.tau * phase) * 0.55 * math.exp(-i / RATE * 25))
    return out


def snare(rng):
    return [rng.uniform(-1, 1) * 0.26 * math.exp(-i / RATE * 28)
            for i in range(int(0.14 * RATE))]


def hat(rng):
    # bruit derive : seules les hautes frequences restent
    out, last = [], 0.0
    for i in range(int(0.04 * RATE)):
        value = rng.uniform(-1, 1)
        out.append((value - last) * 0.07 * math.exp(-i / RATE * 90))
        last = value
    return out


DRUMS = {"k": kick, "s": snare, "h": hat}


# --- morceaux -----------------------------------------------------------------

# Quai : re mineur, basse syncopee, melodie a contretemps
DOCK_BASS = {
    "Dm": "D2:3 D2:3 -:2 A2:2 -:1 D3:3 C3:2",
    "G": "G2:3 G2:3 -:2 D2:2 -:1 G2:3 B2:2",
    "C": "C2:3 C2:3 -:2 G2:2 -:1 C3:3 B2:2",
    "Am": "A1:3 A1:3 -:2 E2:2 -:1 A2:3 C3:2",
    "A#": "A#1:3 A#1:3 -:2 F2:2 -:1 A#2:3 A2:2",
    "A": "A1:3 A1:3 -:2 E2:2 -:1 A2:3 C#3:2",
}
DOCK_SONG = [
    ("Dm", "-:2 F4:3 A4:3 -:2 G4:2 F4:4"),
    ("G", "-:2 D4:3 G4:3 -:2 B4:2 A4:4"),
    ("C", "-:2 E4:3 G4:3 -:2 C5:2 B4:4"),
    ("Am", "A4:6 -:2 E4:3 G4:3 -:2"),
    ("Dm", "-:2 F4:3 A4:3 -:2 C5:2 D5:4"),
    ("G", "B4:3 A4:3 G4:2 -:2 D4:2 F4:4"),
    ("C", "E4:3 G4:3 -:2 E4:2 D4:2 C4:4"),
    ("A", "-:2 C#4:2 E4:2 G4:2 A4:6 -:2"),
    ("A#", "D5:3 -:1 D5:2 C5:2 -:2 A#4:3 F4:3"),
    ("C", "E5:3 -:1 E5:2 D5:2 -:2 C5:3 G4:3"),
    ("Dm", "F5:3 E5:3 D5:2 -:2 A4:6"),
    ("Dm", "-:4 D5:2 -:1 C5:3 A4:2 -:4"),
    ("A#", "A#4:3 D5:3 F5:4 -:2 D5:4"),
    ("C", "C5:3 E5:3 G5:4 -:2 E5:4"),
    ("Dm", "D5:6 -:2 A4:3 F4:3 D4:2"),
    ("A", "E4:3 A4:3 C#5:4 -:2 E5:2 -:2"),
]

# Ville : mi mineur, basse en octaves, melodie serree
CITY_ROOTS = {"Em": "E", "C": "C", "G": "G", "D": "D", "Am": "A", "B": "B"}
CITY_A = [
    ("Em", "E5:2 B4:2 E5:2 G5:2 F#5:2 E5:2 D5:2 B4:2"),
    ("C", "C5:2 G4:2 C5:2 E5:2 D5:4 C5:2 G4:2"),
    ("G", "D5:2 B4:2 D5:2 G5:2 A5:2 G5:2 D5:4"),
    ("D", "F#5:3 E5:3 D5:2 A4:2 D5:2 F#5:4"),
    ("Em", "G5:2 F#5:2 E5:2 B4:2 E5:2 F#5:2 G5:4"),
    ("C", "E5:2 G5:2 C6:4 B5:2 G5:2 E5:4"),
    ("Am", "A5:3 G5:3 E5:2 C5:2 E5:2 A5:4"),
    ("B", "B5:4 F#5:2 D#5:2 B4:2 D#5:2 F#5:4"),
]
CITY_B = [
    ("C", "E5:6 G5:2 E5:4 -:4"),
    ("D", "F#5:6 A5:2 F#5:4 -:4"),
    ("Em", "G5:3 G5:3 F#5:2 E5:3 E5:3 D5:2"),
    ("Em", "E5:8 -:2 B4:2 D5:2 E5:2"),
    ("C", "G5:6 E5:2 C5:4 E5:4"),
    ("D", "A5:6 F#5:2 D5:4 F#5:4"),
    ("Am", "C6:2 B5:2 A5:2 G5:2 A5:2 G5:2 E5:2 C5:2"),
    ("B", "B4:2 D#5:2 F#5:2 B5:2 -:2 B5:2 -:4"),
]


def city_bass(chord):
    root = CITY_ROOTS[chord]
    octave = 1 if root in ("A", "B") else 2
    low, high = "%s%d:2" % (root, octave), "%s%d:2" % (root, octave + 1)
    return " ".join([low, low, high, low, low, low, high, low])


def render(bpm, bars, drums, lead_decay):
    """bars : (basse, melodie) par mesure ; les fins de notes rebouclent."""
    rng = random.Random(bpm)
    step = 60.0 / bpm / 4
    total = round(len(bars) * STEPS * step * RATE)
    out = [0.0] * total

    def add(position, samples):
        start = round(position * step * RATE)
        for i, value in enumerate(samples):
            out[(start + i) % total] += value

    for index, (bass, lead) in enumerate(bars):
        first = index * STEPS
        for start, length, pitch in parse(bass):
            add(first + start, note(pitch, length * step * 0.9, triangle, 0.4, 1.5))
        for start, length, pitch in parse(lead):
            add(first + start, note(pitch, length * step * 0.92, square, 0.2, lead_decay))
        for name, pattern in drums.items():
            for i, mark in enumerate(pattern):
                if mark == "x":
                    add(first + i, DRUMS[name](rng))
    return out


def dock():
    bars = [(DOCK_BASS[chord], lead) for chord, lead in DOCK_SONG]
    drums = {"k": "x.....x...x.....", "s": "....x.......x..x", "h": "x.x.x.xxx.x.x.x."}
    return render(105, bars, drums, 2.5)


def city():
    bars = [(city_bass(chord), lead) for chord, lead in CITY_A + CITY_B + CITY_A]
    drums = {"k": "x...x...x...x.x.", "s": "....x.......x...", "h": "x.xxx.xxx.xxx.xx"}
    return render(140, bars, drums, 1.8)


def level(samples):
    """Volume moyen regle sur MEAN_DB, cretes ecretees a PEAK_DB."""
    peak = 10 ** (PEAK_DB / 20)
    target = 10 ** (MEAN_DB / 20)
    gain = 1.0
    for _ in range(4):  # l'ecretage retire un peu de volume : on corrige
        clipped = [max(-peak, min(peak, v * gain)) for v in samples]
        gain *= target / math.sqrt(sum(v * v for v in clipped) / len(clipped))
    return clipped


def write(name, samples):
    with tempfile.TemporaryDirectory() as folder:
        source = str(Path(folder) / (name + ".wav"))
        with wave.open(source, "wb") as file:
            file.setnchannels(1)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes(b"".join(struct.pack("<h", int(v * 32767)) for v in samples))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", source,
                        "-c:a", "libvorbis", "-b:a", "40k", "-fflags", "+bitexact",
                        "-flags:a", "+bitexact", str(OUT / (name + ".ogg"))], check=True)


if __name__ == "__main__":
    for name, make in {"dock": dock, "city": city}.items():
        samples = level(make())
        write(name, samples)
        print("%s : %.1f s" % (name, len(samples) / RATE))
