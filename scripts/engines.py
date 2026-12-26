"""Synthesize seamless mono engine loops in traffic.gd model order."""

from pathlib import Path

import numpy as np
from scipy.io import wavfile

FOLDER = Path(__file__).resolve().parents[1] / "godot" / "audio"
RATE = 24000
SECONDS = 3


def tyres():
    """Loopable broadband tread noise with a slower, uneven road texture."""
    rng = np.random.default_rng(421)
    size = RATE * SECONDS
    hz = np.fft.rfftfreq(size, 1 / RATE)
    noise = np.fft.rfft(rng.standard_normal(size))
    band = np.exp(-0.5 * ((hz - 940) / 610) ** 2) + .28 * np.exp(-0.5 * ((hz - 2900) / 1300) ** 2)
    roll = np.fft.irfft(noise * band * np.minimum(hz / 300, 1))
    envelope = np.fft.irfft(noise * np.exp(-0.5 * (hz / 8) ** 2))
    roll *= 1 + .14 * envelope / envelope.std()
    return np.rint(roll * 26000 / np.max(np.abs(roll))).astype("<i2")


def engine(rng, rpm, cylinders, exhaust, rattle):
    size = RATE * SECONDS
    freq = np.fft.rfftfreq(size, 1 / RATE)

    def resonance(hz, width):
        return np.exp(-0.5 * ((freq - hz) / width) ** 2)

    def filter_sound(source, response):
        # Circular convolution carries the tail of the last ignition through the loop boundary.
        sound = np.fft.irfft(np.fft.rfft(source) * response)
        return sound / sound.std()

    # One firing per cylinder per two crank revolutions, with slight timing and pressure variations.
    cycles = round(rpm * SECONDS / 120)
    step = size / (cycles * cylinders)
    events = np.arange(cycles * cylinders)
    fire = np.rint((events + rng.normal(0, 0.012, len(events))) * step).astype(int) % size
    pulse = np.zeros(size)
    pulse[fire] = np.tile(rng.uniform(0.83, 1.17, cylinders), cycles) * rng.uniform(0.80, 1.2, len(events))
    pulse = np.roll(pulse, int(step * 0.5))
    pulse -= pulse.mean()
    rumble = filter_sound(pulse, resonance(exhaust, 42) + 0.52 * resonance(exhaust * 2.2, 81))
    valves = filter_sound(pulse, resonance(420, 190) + 0.5 * resonance(1180, 320))
    air = filter_sound(rng.normal(size=size), resonance(540, 360) + 0.28 * resonance(1670, 550))
    mix = rumble + rattle * valves + (0.19 + rattle * np.abs(valves)) * air
    sound = np.tanh(0.45 * mix)
    sound -= sound.mean()
    pcm = np.rint(sound * 23000 / np.max(np.abs(sound))).astype("<i2")
    assert pcm.std() > 3000 and abs(int(pcm[0]) - int(pcm[-1])) < 3000
    return pcm


def electric():
    """Quiet electric drive whine and fan, with whole cycles across the loop."""
    t = np.arange(RATE * SECONDS) / RATE
    noise = np.random.default_rng(2072).standard_normal(len(t))
    fan = np.convolve(noise, np.hanning(36) / 36, mode="same")
    wave = np.sin(2 * np.pi * 194 * t + .12 * np.sin(2 * np.pi * 6 * t))
    wave += .3 * np.sin(2 * np.pi * 388 * t) + .15 * np.sin(2 * np.pi * 777 * t)
    return np.rint(3700 * (wave + fan * 3)).astype("<i2")


if __name__ == "__main__":
    FOLDER.mkdir(exist_ok=True)
    wavfile.write(FOLDER / "tyres.wav", RATE, tyres())
    rng = np.random.default_rng(2071)
    for name, rpm, cylinders, exhaust, rattle in [
        ("hatchback", 1560, 4, 112, 0.09),
        ("taxi", 1920, 3, 141, 0.13),
        ("microbus", 1200, 4, 84, 0.24),
        ("motorbike", 2840, 1, 135, 0.18),
        ("city_bus", 1080, 6, 70, 0.21),
    ]:
        wavfile.write(FOLDER / f"{name}.wav", RATE, engine(rng, rpm, cylinders, exhaust, rattle))
    wavfile.write(FOLDER / "safa_tempo.wav", RATE, electric())
