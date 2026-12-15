#!/usr/bin/env python3
"""Render the public-domain piano excerpts and original interface effects.

Source plates and adaptation notes are in docs/audio.md.
Only Python and NumPy are required. No sample libraries, MIDI or network.
"""
from pathlib import Path
import wave
import numpy as np

OUT = Path(__file__).resolve().parents[1] / "audio"
RATE = 24000
TAU = 2 * np.pi


def save(name, signal, peak=0.74):
    # No DC offsets in the import. Music margins leave room for effects.
    signal = signal - signal.mean()
    signal *= peak / max(np.abs(signal))
    data = np.rint(signal * 32767).astype("<i2")
    with wave.open(str(OUT / (name + ".wav")), "wb") as out:
        out.setparams((1, 2, RATE, 0, "NONE", ""))
        out.writeframes(data.tobytes())
    print(f"{name:10} {len(data) / RATE:6.2f}s  peak {peak:.2f}  rms {np.std(signal):.3f}")


def effects():
    rng = np.random.default_rng(9018)

    def clock(seconds):
        return np.arange(round(seconds * RATE)) / RATE

    def plop(t, start, pitch, scale, length):
        # Nonperiodic pressure sweeps. Slowing the pitch fall adds body to the pop.
        u = np.maximum(t - start, 0) / length
        phase = TAU * length * pitch * (u + scale * (1 - np.exp(-u)))
        return np.sin(phase) * np.minimum(1, u * 6) * np.exp(-u)

    def hiss(t, width=3):
        return np.convolve(rng.normal(size=len(t)), np.ones(width) / width**0.5, "same")

    def paper(t, onset, length, width=2):
        u = np.maximum(t - onset, 0) / length
        flutter = np.maximum(0, 0.5 + 0.5 * hiss(t, 155))
        return hiss(t, width) * flutter * u * np.exp(-u)

    def confetti(t, duration, count):
        scatter = np.zeros_like(t)
        for onset in rng.uniform(0, duration, count):
            scatter += paper(t, onset, rng.uniform(.001, .008), rng.integers(1, 5))
        return scatter * np.exp(-t / duration)

    t = clock(.065)
    save("tap", plop(t, .001, 370, 2.2, .006) + .35 * paper(t, .001, .003))
    t = clock(.106)
    save("pop", plop(t, .001, 865, -.69, .015) + .08 * paper(t, .002, .004))
    t = clock(.21)
    save("pickup", plop(t, .009, 1280, -.87, .029) + .48 * paper(t, .0, .016))
    t = clock(.18)
    save("graze", .65 * paper(t, 0, .017, 6) + .25 * paper(t, .025, .009))
    t = clock(.29)
    save("hit", plop(t, .0, 95, 2.7, .039) + paper(t, .0, .013, 7))
    t = clock(.64)
    save("die", 1.25 * plop(t, .0, 67, 5, .078) + .65 * confetti(t, .36, 47))
    t = clock(.52)
    save("clear", plop(t, .003, 379, -.77, .047) + .67 * confetti(t, .25, 38))
    t = clock(.22)
    save("choose", paper(t, .0, .015, 4) + .78 * plop(t, .034, 216, 2.1, .016))
    t = clock(.78)
    save("record", 1.4 * plop(t, .001, 150, 2.2, .026) + confetti(t, .44, 97))


class PaperChip:
    """Two-hand piano reduction rendered with soft chip leads and plucked bass."""

    def __init__(self, bpm, beats, color):
        self.timebase = RATE * 60 / bpm
        self.color = color
        self.audio = np.zeros(round(beats * self.timebase))

    def note(self, beat, midi, length, instrument, volume=1.0):
        hz = 440 * 2 ** ((midi - 69) / 12)
        start = round(beat * self.timebase)
        n = min(round(length * self.timebase), len(self.audio) - start)
        t = np.arange(n) / RATE
        phase = TAU * hz * t
        # A finite harmonic spectrum keeps the pulse waves clear on phone speakers.
        if instrument == "bass":
            tone = np.sin(phase) + .46 * np.sin(phase * 2) + .2 * np.sin(phase * 3)
            tone += .16 * np.sin(phase * 5) * np.exp(-t * 31)
            tone *= .88 * np.exp(-t * 8.4)
        elif instrument == "chop":
            tone = np.sin(phase) + .14 * np.sin(phase * 2) + .21 * np.sin(phase * 3)
            tone *= .37 * np.exp(-t * 14)
        else:
            # Approximate a rounded pulse with a second, slightly detuned reed.
            tone = np.sin(phase)
            duty = (.35, .28, .42)[self.color]
            bright = (.25, .53, .77)[self.color]
            for h in range(2, 10):
                if h * hz > RATE * .43:
                    break
                amplitude = np.sin(h * np.pi * duty) / h / np.sin(np.pi * duty)
                tone += bright * amplitude * np.sin(phase * h)
            tone += .25 * np.sin(phase * 1.004)
            tone *= .77 * (.76 * np.exp(-t * 6.4) + .24)
        # Every note has a short attack and release, including at the loop seam.
        envelope = np.clip(t / .003, 0, 1) * np.clip((t[-1] - t) / .023, 0, 1)
        self.audio[start:start+n] += volume * tone * envelope

    def export(self, name):
        # Wrap short early reflections so the first frame sounds like any other.
        source = self.audio
        wet = source.copy()
        for delay, gain in [(31, .06), (47, .045), (68, .028), (101, .019)]:
            wet += gain * np.roll(source, round(RATE * delay / 1000))
        save(name, np.tanh(.91 * wet), .61)


def grieg():
    """Grieg, Op. 46 No. 4, Peters 9563, pp. 16–17, mm. 2–25."""
    # One slot per eighth. Zero sustains the preceding note.
    opening = [
        [35, 37, 38, 40, 42, 38, 42, 0],
        [41, 37, 41, 0, 40, 36, 40, 0],
        [35, 37, 38, 40, 42, 38, 42, 47],
        [42, 38, 35, 38, 42, 0, 0, 0],
    ]
    middle = [
        [42, 44, 46, 47, 49, 46, 49, 0],
        [50, 46, 50, 0, 49, 46, 49, 0],
        [42, 44, 46, 47, 49, 46, 49, 0],
        [50, 46, 50, 0, 49, 0, 0, 0],
    ]
    answer = [[p + 12 if p else 0 for p in bar] for bar in opening]
    reply = [[p + 12 if p else 0 for p in bar] for bar in middle]
    ending = [54, 50, 54, 59, 47, 0, 0, 0]
    bars = opening + answer + middle + reply + opening + answer[:3] + [ending]
    bass_a = [[35, 42, 35, 42]] * 3 + [[38, 45, 38, 45]]
    bass_b = [[42, 49, 42, 49], [38, 46, 42, 49]] * 2
    bass = bass_a * 2 + bass_b * 2 + bass_a + bass_a[:2] + [
        [35, 47, 45, 43], [42, 40, 38, 35]
    ]
    chip = PaperChip(154, 4 * len(bars), 2)
    for b, (melody, low) in enumerate(zip(bars, bass, strict=True)):
        for i, value in enumerate(melody):
            if value:
                count = 1
                while i + count < 8 and melody[i + count] == 0:
                    count += 1
                chip.note(b * 4 + i / 2, value + 24, count * .39, "lead",
                          1.04 if i % 4 == 0 else .92)
        for i, value in enumerate(low):
            chip.note(b * 4 + i, value, .58, "bass", .93 if i % 2 == 0 else .71)
    chip.export("boss")


def joplin(menu):
    """Joplin, The Entertainer, John Stark & Son 10-4, pp. 2–3.

    One slot per sixteenth for the treble, one per eighth for bass.
    Preserve ties across measure boundaries. Rests in the bass use None.
    """
    ec = [64, 72, 0, 64, 72, 0, 64, 72]
    up = [0, 0, 0, 0, 72, 72, 74, 75]
    peak = [76, 72, 74, 76, 0, 71, 74, 0]
    turn = [72, 0, 0, 0, 0, 0, 62, 63]
    walk = [76, 72, 74, 76, 0, 72, 74, 72]
    transition = [72, 0, 0, 0, 0, 76, 77, 78]
    upper = [
        ec, up, peak, turn,
        ec, [0, 0, 0, 0, 72, 0, 69, 67],
        [66, 69, 72, 76, 0, 74, 72, 69], [71, 0, 0, 0, 0, 0, 62, 63],
        ec, up, peak, [72, 0, 0, 0, 0, 0, 72, 74],
        walk, walk, peak, turn if menu else transition,
    ]
    first = [48, (52, 55, 60), 43, (55, 58, 60)]
    second = [41, (57, 60), 40, (55, 60)]
    third = [43, (52, 55, 60), 43, (53, 55, 59)]
    lower = [
        first, second, third, [48, (52, 55, 60), (52, 55, 60), (55, 59)],
        first, [41, (57, 60), 40, 39],
        [38, (50, 54, 57, 60), 50, (54, 57, 60)], [(55, 59), 43, 45, 47],
        first, second, third, [48, (52, 55, 60), (55, 60, 64), None],
        [48, (55, 60, 64), 46, (55, 60, 64)],
        [45, (57, 60, 65), 44, (57, 60, 65)],
        [43, (55, 60, 64), 43, (55, 59)],
        [(48, 55, 60), 43, 45, 47] if menu else [(48, 55, 60), 43, 36, None],
    ]
    if not menu:
        call = [79, 0, 81, 79, 0, 76, 77, 78]
        answer = [79, 0, 81, 79, 0, 76, 72, 67]
        run = [69, 71, 72, 74, 76, 74, 72, 74]
        upper.extend([
            call, answer, run, [67, 76, 77, 79, 81, 79, 76, 77],
            call, [79, 0, 81, 79, 0, 79, 81, 82],
            [83, 0, 83, 83, 0, 81, 77, 74], [79, 0, 0, 0, 0, 76, 77, 78],
            call, answer, run, [72, 0, 0, 0, 0, 67, 66, 67],
            [72, 0, 69, 72, 0, 69, 72, 69], [67, 72, 76, 79, 0, 76, 72, 67],
            [69, 0, 72, 0, 76, 74, 0, 72], [0, 0, 0, 0, 0, 0, 62, 63],
        ])
        major = (55, 60, 64)
        stride = [48, major, 43, major]
        stride_f = [41, (57, 60, 65), 53, (56, 60, 65)]
        lower.extend([
            stride, stride, stride_f, [52, major, 43, major],
            stride, [48, major, 52, 51],
            [50, (55, 59, 62), 50, (57, 60, 62)], [(55, 59, 62), 41, 40, 38],
            stride, stride, stride_f, [52, major, 48, (58, 60, 64)],
            [(53, 57, 60, 65), (53, 57, 60, 65), (54, 57, 60, 62), (54, 57, 60, 62)],
            [major, major, major, major],
            [(50, 60), (50, 57), (55, 59), (55, 59)], [(48, 60), 43, 36, None],
        ])
    chip = PaperChip(87 if menu else 107, len(upper) * 2, 0 if menu else 1)
    melody = [n for bar in upper for n in bar]
    assert len(melody) == len(lower) * 8
    for i, value in enumerate(melody):
        if not value:
            continue
        count = 1
        while i + count < len(melody) and melody[i + count] == 0:
            count += 1
        chip.note(i / 4, value, count * .228, "lead", 1.0 if count > 1 else .93)
    for b, bar in enumerate(lower):
        for i, value in enumerate(bar):
            beat = 2 * b + i / 2
            if isinstance(value, int):
                chip.note(beat, value, .39, "bass", .83)
            elif value:
                for pitch in value:
                    chip.note(beat, pitch, .26, "chop", .76)
    chip.export("menu" if menu else "run")


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    effects()
    grieg()
    joplin(menu=True)
    joplin(menu=False)
