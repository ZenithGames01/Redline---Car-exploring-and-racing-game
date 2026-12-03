"""Build REDLINE's original mono audio loops with Python's standard library."""

from array import array
from math import exp, pi, sin, tanh
from pathlib import Path
from random import Random
import sys
import wave

RATE = 22050
ROOT = Path(__file__).resolve().parents[1] / "game/assets/audio"


def wave_file(name, seconds, sample):
    signal = array("h", (int(30000 * max(-1, min(1, sample(i / RATE))))
                         for i in range(round(seconds * RATE))))
    if sys.byteorder != "little":
        signal.byteswap()
    with wave.open(str(ROOT / f"{name}.wav"), "wb") as out:
        out.setparams((1, 2, RATE, len(signal), "NONE", "not compressed"))
        out.writeframes(signal.tobytes())


def tone(hz, time, phase=0.0):
    return sin(2 * pi * hz * time + phase)


def engine(name, pulses, rasp, load):
    def sample(time):
        base = sum(tone(pulses * i, time, i * 0.61) / i ** (1.5 - load * 0.53)
                   for i in range(1, 9))
        flutter = 0.85 + 0.15 * tone(pulses // 2, time)
        return 0.52 * tanh(base * flutter + rasp * tone(pulses * 0.75, time))
    wave_file(name, 1, sample)


def noise_loop(name, seed, duration, drag, amount, colour):
    rng = Random(seed)
    memory = 0.0

    def sample(time):
        nonlocal memory
        noise = rng.uniform(-1, 1)
        memory += drag * (noise - memory)
        edge = min(time * 34, (duration - time) * 34, 1)
        return edge * amount * (memory * (1 - colour) + noise * colour)
    wave_file(name, duration, sample)


def music(name, race):
    sequence = [55, 55, 65.406, 65.406, 49, 49, 58.27, 58.27]

    def sample(time):
        beat = int(time * 2)
        pitch = sequence[(beat // 4) % len(sequence)]
        position = time % 0.5
        env = exp(-position * 5.5) * min(1.0, position * 140.0)
        if race:
            phase = time % 0.25
            drum = tone(63, phase, 4 * (1 - exp(-phase * 55))) * exp(-phase * 20)
            bass = tone(pitch, position) + 0.32 * tone(pitch * 2, position)
            return 0.25 * drum * min(phase * 120, 1) + 0.16 * bass * env
        note = pitch * (2, 3, 4, 5)[beat % 4]
        return 0.16 * env * (tone(note, position) + 0.27 * tone(note * 2, position))
    wave_file(name, 16, sample)


if __name__ == "__main__":
    ROOT.mkdir(parents=True, exist_ok=True)
    for car, hz, rasp in [
        ("ignition", 44, 0.36), ("finch", 52, 0.12), ("rook", 36, 0.48), ("vesper", 56, 0.29),
        ("lark", 48, 0.24), ("strata", 32, 0.55), ("kite", 60, 0.20),
    ]:
        engine(f"{car}_coast", hz, rasp, 0.0)
        engine(f"{car}_load", hz, rasp, 1.0)
    noise_loop("tire", 227, 1, 0.18, 0.21, 0.30)
    noise_loop("wind", 547, 1, 0.035, 0.52, 0.01)
    noise_loop("rain", 338, 1, 0.11, 0.25, 0.52)
    noise_loop("impact", 29, 0.25, 0.087, 0.72, 0.18)
    wave_file("shift", 0.17, lambda t: tone(100, t) * exp(-t * 27) * 0.44)
    wave_file("boost", 1, lambda t: 0.13 * tone(840, t, 0.44 * tone(19, t)))
    wave_file("radio", 0.32, lambda t: 0.28 * tone(570 if t < 0.16 else 740, t)
              * sin(pi * ((t % 0.16) / 0.16)))
    music("coast_music", False)
    music("race_music", True)
