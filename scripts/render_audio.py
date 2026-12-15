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


def powers():
    """Five short physical gestures, synthesized from filtered noise and pressure."""
    rng = np.random.default_rng(8401)

    def band(t, low, high):
        f = np.fft.rfftfreq(t.size, 1 / RATE)
        noise = np.fft.rfft(rng.normal(size=t.size))
        noise *= f**2 / (f**2 + low**2) / (1 + (f / high)**4)
        x = np.fft.irfft(noise, t.size)
        return x / x.std()

    def swell(t, start, attack, decay):
        u = np.maximum(t - start, 0)
        return (1 - np.exp(-u / attack)) * np.exp(-u / decay)

    def scatter(t, start, stop, count, width):
        # Individual fibres catch at random times, then fall silent.
        envelope = np.zeros_like(t)
        for at in rng.uniform(start, stop, count):
            dt = rng.uniform(.35, 1.5) * width
            envelope += rng.uniform(.3, 1) * swell(t, at, .00038, dt)
        return envelope * band(t, 980, 4800)

    def press(t, at, width):
        # A single displacement of the paper with no pitched oscillation.
        u = (t - at) / width
        return (1 - u**2) * np.exp(-.5 * u**2)

    def finish(name, t, x):
        # Soft limit needle peaks and taper the ends before PCM conversion.
        x = np.tanh(x / (5 * x.std()))
        window = np.clip(np.minimum(t / .002, (t[-1] - t) / .017), 0, 1)
        x -= np.average(x, weights=window)
        save(name, x * window, peak=.64)

    # A wet pressure release with irregular little spatters.
    t = np.arange(round(.24 * RATE)) / RATE
    x = 1.6 * press(t, .009, .0017)
    x += .74 * band(t, 95, 520) * swell(t, .004, .003, .042)
    x += .33 * scatter(t, .012, .115, 13, .005)
    finish("splash", t, x)

    # The roller meets paper, runs over the grain, then lifts off.
    t = np.arange(round(.44 * RATE)) / RATE
    grain = np.clip(1 + .45 * band(t, 17, 54), .2, 1.8)
    x = .5 * press(t, .011, .0008)
    x += .19 * band(t, 185, 1200) * grain * swell(t, .002, .026, .26)
    x += .095 * band(t, 880, 3100) * swell(t, .12, .08, .14)
    x += .15 * press(t, .36, .001)
    finish("roller", t, x)

    # One fan of foil pieces opens rapidly, then settles.
    t = np.arange(round(.32 * RATE)) / RATE
    x = .95 * press(t, .007, .0011) + .22 * scatter(t, .005, .069, 26, .0028)
    x += .42 * scatter(t, .06, .245, 30, .002) * np.exp(-t / .16)
    finish("foil", t, x)

    # A short, bright air jet softens to a breath.
    t = np.arange(round(.31 * RATE)) / RATE
    x = .55 * band(t, 2100, 5200) * swell(t, 0, .003, .028)
    x += .45 * band(t, 920, 2150) * swell(t, .008, .01, .047)
    x += .35 * band(t, 285, 1000) * swell(t, .038, .02, .065)
    finish("ray", t, x)

    # Crinkles converge inward, fold, then quickly unfold.
    t = np.arange(round(.34 * RATE)) / RATE
    x = .24 * scatter(t, .006, .125, 25, .003) * np.clip(t / .12, 0, 1)
    x += .24 * band(t, 320, 1420) * np.exp(-np.abs(t - .125) / .047)
    x += .95 * press(t, .128, .0013) + .17 * scatter(t, .13, .195, 11, .005)
    finish("warp", t, x)


# Isaac Albéniz, Chants d’Espagne op. 232, no. 1, Prélude.
# Piano score, Casa Dotesio plate 22. See docs/audio.md for the precise scan.
# Pitches before transposition (C4 = 60). Each tuple contains the six melody
# attacks interleaved with the right hand's repeated D, in a 3/4 measure.
A = (55, 62, 63, 60, 62, 58)
B = (60, 57, 58, 60, 57, 58)
C = (60, 57, 58, 55, 53, 51)
D = (50, 62, 63, 60, 62, 57)
E = (50, 57, 60, 62, 63, 65)
F = (62, 63, 60, 62, 58, 57)
G = (50, 60, 62, 63, 65, 62)
H = (63, 60, 62, 58, 60, 57)
OPENING = (A, A, A, B, A, A, A, C)
BARS = OPENING + (D, D, E, F, D, D, G, H) + OPENING + (
    D, D, E, F, D, D, E, F, A, A, A, B)
# Reduce the sforzando octaves in the piano's treble to guitar range.
SF = {bar: (62, 66, 69, 74) for bar in (25, 26, 27, 29, 30, 31)}
SF.update({bar: (67, 70, 74, 79) for bar in (33, 34, 35)})

SR = 32000


class Steel:
    """Plucked strings, tube saturation and a stereo spring return."""

    def __init__(self, bpm, bars, seed):
        self.beat = 60 / bpm
        self.rng = np.random.default_rng(seed)
        self.dry = np.zeros(round(3 * bars * self.beat * SR))
        self.bass = np.zeros_like(self.dry)

    def pick(self, beat, note, duration, level, mute=False, low=False):
        # G minor -> E minor. Pick near the bridge; model both the picking
        # position and the magnetic pickup as nodes in the partial spectrum.
        hz = 440 * 2 ** ((note - 3 - 69) / 12)
        sustain = duration * self.beat
        t = np.arange(round(SR * (sustain + .034))) / SR
        point = self.rng.uniform(.107, .153) if not low else .23
        # Initial string tension settles rapidly. Slow vibrato on held notes.
        phase = TAU * hz * (t + .00048 * (1 - np.exp(-t * 38))
                           + .000095 * np.sin(TAU * 4.7 * t) * np.minimum(t * 4, 1))
        x = np.zeros_like(t)
        for k in range(1, min(44, int(9000 / hz)) + 1):
            amp = np.sin(np.pi * point * k) * np.cos(.19 * k) / k**1.18
            decay = (0.78 if sustain > .9 else 2.5) + k * (.88 if low else .52)
            decay += 26 if mute else 0
            x += amp * np.exp(-t * decay) * np.sin(phase * k * (1 + .000007*k*k))
        # Pick scrape shares the string's onset.
        x += self.rng.normal(0, .105 if mute else .055, t.size) * np.exp(-t * 170)
        x *= np.minimum(1, t / .0015) * np.clip(1 - (t - sustain) / .034, 0, 1)
        start = round(beat * SR * self.beat)
        target = self.bass if low else self.dry
        stop = min(x.size, target.size - start)
        target[start:start + stop] += level * x[:stop]
        target[:x.size - stop] += level * x[stop:]

    def chord(self, start, notes, duration, level):
        for i, note in enumerate(notes):
            self.pick(start + .012 * i, note, duration, level)

    def save_loop(self, name, drive, room, tremolo, rms):
        n = self.dry.size
        t = np.arange(n) / SR
        f = np.fft.rfftfreq(n, 1 / SR)
        # Periodic tremolo and circular convolution keep the wet tail intact
        # across the loop boundary, even for the long menu fermata.
        flutter = np.cos(TAU * round(4.1 * n / SR) * t * SR / n)
        amp = np.tanh(drive * self.dry * (1 + tremolo * flutter))
        cabinet = 1 + 1.04 * np.exp(-((f - 1950) / 880)**2)
        cabinet *= 1 / (1 + (f / 4050)**6) * f**2 / (f**2 + 95**2)
        guitar = np.fft.rfft(amp) * cabinet
        bass = np.fft.rfft(.85 * np.tanh(self.bass * 2.4)) / (1 + (f/1050)**4)
        channels = []
        for delay in (.083, .119):
            # Dispersive spring reflections: higher partials lag the lows.
            impulse = self.rng.normal(size=SR * 2)
            impulse *= np.exp(-t[:impulse.size] * 3.7)
            spring = np.fft.rfft(impulse / np.linalg.norm(impulse), n)
            spring *= np.exp(-1j * TAU * f * (.018 + .000012 * f))
            wet = (spring + .7 * np.exp(-1j * TAU * f * delay))
            wet *= f / (f + 380) / (1 + (f / 3200)**3)
            channels.append(np.fft.irfft(bass + guitar * (1 + room * wet), n))
        mix = np.column_stack(channels)
        mix -= mix.mean(axis=0)
        mix = .86 * np.tanh(mix * rms / (.86 * mix.std()))
        data = np.rint(mix * 32767).astype("<i2")
        seam = np.abs(mix[0] - mix[-1]).max()
        assert seam < .055 and mix.std() > .11
        with wave.open(str(OUT / (name + ".wav")), "wb") as out:
            out.setparams((2, 2, SR, 0, "NONE", ""))
            out.writeframes(data.tobytes())
        print(f"{name:10} {n/SR:.2f}s peak {np.abs(mix).max():.3f}"
              f" rms {mix.std():.3f} seam {seam:.5f}")


def menu():
    # First two solo calls and chord responses on page 4. Collapse the
    # octave doubling and leave out the mordent and the last chord fill.
    s = Steel(76, 8, 775)
    for start, root, chord in [(0, 38, (57, 62, 66)), (12, 34, (53, 58, 62))]:
        for beat, pitch, length in [(0, 62, 2), (2, 60, .5), (2.5, 62, .5),
                                    (3, 65, 2), (5, 62, .5), (5.5, 60, .5), (6, 62, 2)]:
            s.pick(start + beat, pitch, length, 1 if length == 2 else .72)
        s.pick(start + 8, root, 4, .66, low=True)
        s.chord(start + 8, chord, 4, .47)
    s.save_loop("menu", 2.1, .78, .26, .155)


def chase(boss=False):
    first, end = (17, 36) if boss else (1, 24)
    s = Steel(146 if boss else 112, end - first + 1, 731 if boss else 535)
    for bar in range(first, end + 1):
        for j, pitch in enumerate(BARS[bar - 1]):
            beat = 3 * (bar - first) + j / 2
            accent = j == 0 and bar in SF
            if accent:
                s.chord(beat, SF[bar], .31, .6)
            # Shape repeated figures toward the printed crescendos.
            swell = .88 + .04 * ((bar - 1) % 4) + .04 * j / 5
            s.pick(beat, pitch, .37, swell * (1.05 if j == 0 else .8))
            # Octave reinforcement of the left-hand line.
            s.pick(beat, pitch - 12, .4, swell * (.85 if j == 0 else .43), low=True)
            s.pick(beat + .25, 62, .19, .52, mute=True)
            if bar >= 17:
                s.pick(beat + .25, 74, .22, .31, mute=True)
    if boss:
        s.save_loop("boss", 3.6, .47, .055, .205)
    else:
        s.save_loop("run", 2.35, .51, .085, .19)


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--music-only", action="store_true")
    group.add_argument("--powers-only", action="store_true")
    args = parser.parse_args()
    OUT.mkdir(exist_ok=True)
    if not args.music_only:
        powers()
        if not args.powers_only:
            effects()
    if not args.powers_only:
        menu()
        chase()
        chase(boss=True)
