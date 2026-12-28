"""Bake short, mono NPC cues locally with eSpeak NG and synthetic shoe impacts."""

import io
import subprocess
import wave
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

OUT = Path(__file__).resolve().parents[1] / 'godot' / 'audio'
RATE = 22050
LINES = {
    "hello": ("Hello!", 150),
    "slow": ("Slow down!", 162),
    "careful": ("Watch out!", 170),
    "theft": ("Hey! That's my ride!", 169),
    "thanks": ("Thanks. Please go slowly.", 168),
}


def save(name, audio):
    sound = np.tanh(audio / np.max(np.abs(audio)) * 1.65)
    sound[-220:] *= np.linspace(1, 0, 220)
    wavfile.write(OUT / (name + '.wav'), RATE, (sound * 29300).astype('<i2'))


def voice(variant, text, speed):
    raw = subprocess.check_output(['espeak-ng', '-D', '--stdout', '-v', 'en-us+' + variant,
                                   '-s', str(speed), '-z', text])
    # Streaming WAV headers use an open-ended frame count.
    with wave.open(io.BytesIO(raw)) as clip:
        assert clip.getframerate() == RATE and clip.getnchannels() == 1 and clip.getsampwidth() == 2
        pcm = np.frombuffer(clip.readframes(len(raw) // 2), dtype='<i2')
    speech = pcm.astype(float)
    return sosfilt(butter(2, (98, 7400), 'bandpass', fs=RATE, output='sos'), speech)


def step(seed):
    rng = np.random.default_rng(seed)
    t = np.arange(int(RATE * .24)) / RATE
    noise = rng.normal(size=len(t))

    def impact(hz, time, decay):
        band = butter(2, (hz * .6, hz * 1.5), 'bandpass', fs=RATE, output='sos')
        age = (t - time).clip(min=0)
        return sosfilt(band, noise) * (1 - np.exp(-age * 700)) * np.exp(-age / decay)

    # Heel, sole and a short scuff of grit as weight transfers.
    return (impact(127, .004, .031) * 3.7 + impact(590, .008, .017)
            + impact(320, .066, .034) + impact(2900, .054, .039) * .14)


if __name__ == '__main__':
    for name, (line, rate) in LINES.items():
        for style in ('m3', 'f3'):
            save(name + '_' + style, voice(style, line, rate))
    for i in range(3):
        save('step' + str(i), step(2071 + i))
