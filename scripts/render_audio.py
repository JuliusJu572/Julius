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


def pressure(t, at, width):
    # A single displacement of the paper with no pitched oscillation.
    u = (t - at) / width
    return (1 - u**2) * np.exp(-.5 * u**2)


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

    def tactile(name, t, x, seconds):
        # Release to silence before the next contact. Soft limiting protects
        # the crest of a short tap without raising the paper's quiet tail.
        # Trim after synthesis so later seed-dependent cues remain unchanged.
        n = round(seconds * RATE)
        x = np.tanh(x[:n] / (4.5 * x[:n].std()))
        window = np.clip(np.minimum(t[:n] / .001, (t[n-1] - t[:n]) / .006), 0, 1)
        x -= np.average(x, weights=window)
        save(name, x * window, .70)

    def grain(t, low, high):
        # Short, irregular fibres. Keep the low end clear for impacts.
        f = np.fft.rfftfreq(len(t), 1 / RATE)
        noise = np.fft.rfft(hiss(t, 1))
        noise *= f**2 / (f**2 + low**2) / (1 + (f / high)**6)
        filtered = np.fft.irfft(noise, len(t))
        return filtered / filtered.std() * np.clip(1 + .13 * hiss(t, 110), .6, 1.4)

    t = clock(.065)
    save("tap", plop(t, .001, 370, 2.2, .006) + .35 * paper(t, .001, .003))
    # Small ink drop: a soft contact and a tiny spray, short enough to
    # separate rapid consecutive clears. No sustained oscillator.
    t = clock(.106)
    x = pressure(t, .004, .00062) + .32 * pressure(t, .0125, .00032)
    x += .37 * grain(t, 245, 1580) * np.exp(-t / .015)
    tactile("pop", t, x, .076)

    # A lifted wet edge. A short pressure snap opens into a bright texture.
    t = clock(.21)
    x = .8 * pressure(t, .006, .00045)
    x += .42 * grain(t, 720, 3800) * (1 - np.exp(-t / .003)) * np.exp(-t / .045)
    tactile("pickup", t, x, .172)

    # Near miss: paper rushes past the ear, brightens, then snaps shut.
    t = clock(.18)
    sweep = np.clip(t / .156, 0, 1)
    x = (1 - sweep) * grain(t, 720, 1750) + sweep * grain(t, 2800, 5900)
    x *= np.clip(t / .044, 0, 1) * np.clip((.175 - t) / .017, 0, 1)
    x += 1.5 * pressure(t, .153, .00021)
    tactile("graze", t, x, .18)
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

    def finish(name, t, x):
        # Soft limit needle peaks and taper the ends before PCM conversion.
        x = np.tanh(x / (5 * x.std()))
        window = np.clip(np.minimum(t / .002, (t[-1] - t) / .017), 0, 1)
        x -= np.average(x, weights=window)
        save(name, x * window, peak=.64)

    # A wet pressure release with irregular little spatters.
    t = np.arange(round(.24 * RATE)) / RATE
    x = 1.6 * pressure(t, .009, .0017)
    x += .74 * band(t, 95, 520) * swell(t, .004, .003, .042)
    x += .33 * scatter(t, .012, .115, 13, .005)
    finish("splash", t, x)

    # The roller meets paper, runs over the grain, then lifts off.
    t = np.arange(round(.44 * RATE)) / RATE
    grain = np.clip(1 + .45 * band(t, 17, 54), .2, 1.8)
    x = .5 * pressure(t, .011, .0008)
    x += .19 * band(t, 185, 1200) * grain * swell(t, .002, .026, .26)
    x += .095 * band(t, 880, 3100) * swell(t, .12, .08, .14)
    x += .15 * pressure(t, .36, .001)
    finish("roller", t, x)

    # One fan of foil pieces opens rapidly, then settles.
    t = np.arange(round(.32 * RATE)) / RATE
    x = .95 * pressure(t, .007, .0011) + .22 * scatter(t, .005, .069, 26, .0028)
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
    x += .95 * pressure(t, .128, .0013) + .17 * scatter(t, .13, .195, 11, .005)
    finish("warp", t, x)


# Scott Joplin, Magnetic Rag, 1914 piano edition. Second strain, first
# ending. Eighth-note positions in 4/4. The small grace notes are omitted,
# ties merged, and right-hand octaves reduced to a single note.
GC = (55, 58, 62)
DC = (54, 60, 62)
CC = (55, 60, 63)
# The left hand alternates printed bass octaves (lower key shown) and
# chord attacks. Integers are bass notes, tuples are the chords.
G_STRIDE = (43, GC, 38, GC)
MINOR = (
    (G_STRIDE, ((0, 70), (1, 69), (2, 67), (3, 70), (5, 69), (6, 67))),
    ((42, DC, 38, DC), ((0, 69), (2, 67), (3, 66), (5, 74), (6, 81))),
    ((45, DC, 38, 42), ((0, 72), (1, 70), (2, 69), (3, 72), (5, 70), (6, 69))),
    ((43, GC, 34, 38), ((0, 70), (2, 69), (3, 67), (5, 74), (6, 82))),
    (G_STRIDE, ((0, 70), (1, 69), (2, 67), (3, 69), (4, 70), (5, 72), (7, 74))),
    ((36, CC, 39, CC), ((0, 75), (2, 74), (3, 72), (5, 79), (6, 87))),
    ((36, (55, 57, 63), 39, (55, 57, 60)),
     ((0, 75), (1, 74), (2, 72), (3, 70), (4, 69), (5, 67), (7, 69))),
    ((38, (48, 60), 46, 45), ((0, 66), (2, 69), (3, 74))),
)
ENDING = (
    ((38, GC, 38, DC), ((0, 74), (1, 72), (2, 70), (3, 69), (5, 72), (6, 70), (7, 69))),
    ((43, GC, 38, DC), ((0, 67), (1, 74), (2, 70), (3, 67), (4, 66), (5, 69), (6, 74))),
)
RAG = MINOR + MINOR[:6] + ENDING

SR = 32000


class Steel:
    """Plucked strings, tube saturation and a stereo spring return."""

    def __init__(self, bpm, beats, seed):
        self.beat = 60 / bpm
        self.rng = np.random.default_rng(seed)
        self.dry = np.zeros(round(beats * self.beat * SR))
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
        self._place(self.bass if low else self.dry, beat, level * x)

    def _place(self, target, beat, x):
        start = round(beat * SR * self.beat)
        stop = min(x.size, target.size - start)
        target[start:start + stop] += x[:stop]
        target[:x.size - stop] += x[stop:]

    def tine(self, beat, note, duration, level):
        # Warm electric piano. The short inharmonic attack melts back
        # into a round fundamental. No separate percussion track.
        hz = 440 * 2 ** ((note - 3 - 69) / 12)
        sustain = duration * self.beat
        t = np.arange(round(SR * (sustain + .09))) / SR
        angle = TAU * hz * t
        strike = .33 * np.exp(-t * 17) * np.sin(3.991 * angle)
        body = np.sin(angle + strike) + .26 * np.sin(2.003 * angle) * np.exp(-t * 6)
        x = body * np.exp(-t * 2.5) + .075 * np.sin(5.18 * angle) * np.exp(-t * 27)
        x *= np.minimum(1, t / .004) * np.clip(1 - (t - sustain) / .09, 0, 1)**2
        self._place(self.dry, beat, level * x)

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
    # Albéniz, Chants d’Espagne op. 232, no. 1, Prélude. Casa Dotesio plate 22.
    # First two solo calls and chord responses on page 4. Collapse the
    # octave doubling and leave out the mordent and the last chord fill.
    s = Steel(76, 24, 775)
    for start, root, chord in [(0, 38, (57, 62, 66)), (12, 34, (53, 58, 62))]:
        for beat, pitch, length in [(0, 62, 2), (2, 60, .5), (2.5, 62, .5),
                                    (3, 65, 2), (5, 62, .5), (5.5, 60, .5), (6, 62, 2)]:
            s.pick(start + beat, pitch, length, 1 if length == 2 else .72)
        s.pick(start + 8, root, 4, .66, low=True)
        s.chord(start + 8, chord, 4, .47)
    s.save_loop("menu", 2.1, .78, .26, .155)


def chase(boss=False):
    # Eight notes subdivide four beats. The upbeats arrive a little late.
    bpm, swing = (150, .585) if boss else (118, .615)
    s = Steel(bpm, 4 * len(RAG), 731 if boss else 535)

    def pulse(eighth):
        return eighth // 2 + (swing if eighth % 2 else 0)

    for bar, (left, melody) in enumerate(RAG):
        offset = 4 * bar
        # Orchestrate the printed left hand as plucked bass and short
        # piano chords, with the guitar damping the chord's initial edge.
        for beat, notes in enumerate(left):
            if isinstance(notes, int):
                # Select the upper note of very low printed bass octaves.
                bass = notes + 12 if notes < 36 else notes
                s.pick(offset + beat, bass, .86, 1.03, low=True)
                s.pick(offset + beat, notes + 12, .56, .20)
            else:
                for j, note in enumerate(notes):
                    at = offset + beat + .011 * j
                    s.tine(at, note, .39 if boss else .56, .17)
                    s.pick(at, note, .23, .19 if boss else .13, mute=True)

        # Trade lead timbres at the eight-bar phrase boundary. In the
        # two-voice measures the upper answer takes over the melody.
        for i, (pos, note) in enumerate(melody):
            end = melody[i+1][0] if i+1 < len(melody) else 8
            start = offset + pulse(pos)
            length = pulse(end) - pulse(pos)
            # Lay the melody just behind the bass, sustain the syncopations.
            lag = .017 if not boss else .009
            duration = length * (.89 if end - pos > 1 else .76)
            level = (1.09 if pos in (3, 7) else .92) * s.rng.uniform(.96, 1.04)
            guitar = (bar >= 8) != boss
            s.tine(start + lag, note - 12, duration, level * (.17 if guitar else .52))
            # Bring the printed melody back up on the high replies in the
            # faster pass, while keeping the electric piano down an octave.
            register = 0 if boss and pos >= 5 and bar % 8 in (1, 3, 5) else -12
            s.pick(start + lag, note + register, duration, level * (.81 if guitar else .19))
    if boss:
        s.save_loop("boss", 1.62, .34, .045, .195)
    else:
        s.save_loop("run", 1.30, .37, .065, .182)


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
