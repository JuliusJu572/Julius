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

    # A single exhaled "xiu": noisy consonant, continuously moving jet,
    # soft loss of pressure. No discrete pitches, scale or note sequence.
    t = clock(.18)
    air = grain(t, 820, 3100)
    edge = grain(t, 2350, 5750)
    speed = np.clip(t / .152, 0, 1)
    # Add small, aperiodic deviations to the air jet's instantaneous speed.
    flutter = np.convolve(air, np.hanning(105), "same")
    flutter /= flutter.std()
    hz = 1420 + 800 * speed**.65 + 355 * speed**4 + 14 * flutter
    hz -= 142 * np.clip((t - .152) / .028, 0, 1)**1.6
    phase = TAU * np.cumsum(hz) / RATE
    jet = np.sin(phase) + .038 * np.sin(2 * phase + .35)
    body = np.sin(np.clip((t - .007) / .045, 0, 1) * np.pi/2)**2
    body *= np.cos(np.clip((t - .11) / .064, 0, 1) * np.pi/2)**2
    x = jet * body * (.94 + .044 * flutter - .17 * speed)
    breath = edge * (.25 * np.exp(-t / .022) + .037 * body)
    breath += air * (.068 + .042 * speed)
    window = np.clip(t / .009, 0, 1) * np.clip((.18 - t) / .043, 0, 1)**1.45
    x += breath * window
    x -= x.mean()
    assert x[-240:].std() < .12*x.std()
    # Check that the jet travels above the score and remains clear against
    # the breath. Each short FFT measures a single instant of this sweep.
    centers = []
    for start in (24, 78, 135):
        frame = x[start*24:(start+20)*24]
        spectrum = np.abs(np.fft.rfft(frame * np.hanning(frame.size)))
        assert spectrum.max() > .52 * np.linalg.norm(spectrum)
        centers.append(np.argmax(spectrum) * RATE / frame.size)
    assert 1350 < centers[0] < centers[1] < centers[2] < 2800
    assert centers[2] - centers[0] > 550
    save("graze", x, .405)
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
    """Short physical gestures, synthesized from filtered noise and pressure."""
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

    def shape(name, ms, pulses=(), air=(), flecks=()):
        # Times and widths in milliseconds. Each gesture combines contact
        # pressure, moving paper and individual fibres. No pitched oscillator.
        t = np.arange(round(ms * RATE / 1000)) / RATE
        x = np.zeros_like(t)
        for at, width, amount in pulses:
            x += amount * pressure(t, .001*at, .001*width)
        for at, attack, decay, lo, hi, amount in air:
            x += amount * band(t, lo, hi) * swell(t, .001*at, .001*attack, .001*decay)
        for start, end, count, width, amount in flecks:
            x += amount * scatter(t, .001*start, .001*end, count, .001*width)
        assert x.std() > .001
        finish(name, t, x)

    # Electrical arcs and orbital rush.
    shape("arc", 216, [(5, .24, 1), (58, .51, .8), (106, .23, .5)],
          [(1, 1, 24, 850, 3700, .48)], [(8, 47, 14, 2, .34), (55, 140, 19, 1, .25)])
    shape("orbit", 350, [(15, .71, .52)],
          [(0, 25, 60, 640, 2800, .4), (107, 26, 87, 230, 1160, .38)])
    shape("spark", 273, [(13, .92, .87)], [(0, 5, 26, 180, 750, .6)],
          [(14, 57, 20, 3, .35), (55, 201, 27, 1, .17)])
    shape("ember", 398, [(7, .35, .49)], [(0, 9, 95, 580, 2150, .29)],
          [(0, 75, 13, 4, .22), (81, 329, 26, 2, .19)])
    shape("lamp", 228, [(5, .32, 1), (18, .91, -.6)],
          [(7, 5, 39, 270, 1250, .4)], [(0, 32, 5, 2, .35)])
    shape("shadow", 365, [(8, .56, 1), (102, .78, .74), (223, .95, .45)],
          [(0, 2, 27, 540, 2350, .33), (96, 6, 41, 380, 1660, .29),
           (211, 11, 31, 300, 1110, .19)])
    shape("frost", 335, [(10, .27, .7), (28, .16, -.65)],
          [(0, 38, 67, 2100, 6200, .18)], [(1, 80, 18, 2, .23), (85, 254, 15, 3, .12)])
    shape("thread", 189, [(93, .28, 1)], [(0, 25, 63, 970, 3400, .38)],
          [(75, 106, 8, 1, .19)])
    shape("seal", 304, [(174, .85, 1)], [(0, 14, 64, 320, 1190, .28),
          (55, 30, 71, 1060, 2900, .25), (168, 2, 22, 175, 690, .56)])
    # Folds, snaps, fabric, a pair of soft jaws.
    shape("guard", 213, [(6, 1.35, 1), (33, .58, .74)],
          [(3, 1, 38, 170, 820, .44)], [(8, 43, 9, 2, .21)])
    shape("web", 262, [(5, .32, .62), (44, .44, -.7), (74, .25, .44)],
          [(2, 22, 43, 780, 2800, .26)], [(45, 172, 16, 4, .19)])
    shape("spin", 298, [(7, .34, .77)],
          [(0, 5, 27, 1350, 4500, .43), (72, 11, 42, 820, 2950, .36),
           (163, 14, 23, 630, 2010, .33)])
    shape("lure", 176, [(7, .78, 1), (42, .43, -.68)], [(16, 6, 20, 370, 1760, .3)])
    shape("gust", 396, [(11, 1.65, .61)], [(1, 20, 103, 150, 830, .4),
          (45, 34, 81, 730, 1980, .21)], [(92, 165, 10, 7, .11)])
    shape("unroll", 287, [(8, .93, .55), (150, .66, -.69)],
          [(0, 2, 71, 1120, 3320, .24), (73, 37, 61, 210, 1080, .33)],
          [(32, 114, 21, 2, .15)])
    shape("sink", 365, [(217, 1.47, 1.3)], [(0, 33, 56, 690, 2900, .22),
          (72, 44, 95, 210, 1080, .46), (180, 8, 26, 85, 500, .48)])
    shape("chomp", 225, [(27, 1.14, .58), (87, .41, .91), (98, .78, -.82)],
          [(0, 4, 22, 240, 1220, .48)], [(69, 116, 23, 3, .3)])
    shape("rewind", 311, [(202, .63, .8)], [(0, 70, 72, 315, 1620, .34),
          (68, 74, 52, 1820, 3900, .46)], [(100, 207, 16, 2, .18)])
    shape("copy", 233, [(5, .77, 1), (102, .77, .96)],
          [(6, 3, 25, 340, 1680, .39), (105, 3, 25, 340, 1680, .39)])
    shape("magnet", 253, [(91, .71, .91), (102, .23, -.65)],
          [(0, 34, 56, 220, 1480, .41), (100, 3, 28, 1360, 4500, .22)])
    shape("shell", 258, [(8, .39, .75), (29, .71, -.7), (55, .21, .43)],
          [(10, 6, 31, 520, 2000, .31)], [(12, 139, 21, 3, .21)])
    # Reflections, ricochets and wave fronts.
    shape("mirror", 294, [(7, .28, .82), (136, .28, -.75)],
          [(0, 4, 35, 1040, 4190, .41), (80, 33, 50, 1040, 4190, .38)])
    shape("prism", 253, [(5, .26, .69)], [(0, 2, 32, 1050, 2600, .27),
          (28, 8, 34, 1660, 3640, .24), (58, 16, 43, 2590, 5870, .19)])
    shape("focus", 274, [(140, .58, 1)], [(0, 27, 76, 150, 765, .3),
          (56, 31, 50, 740, 2990, .34)], [(126, 157, 13, 2, .27)])
    shape("bounce", 342, [(8, .47, 1), (141, .54, .86), (228, .61, .65), (281, .72, .4)],
          [(3, 2, 23, 420, 1740, .47), (136, 3, 17, 320, 1380, .32)])
    shape("tide", 389, [(142, 1.3, 1)], [(0, 40, 98, 166, 700, .4),
          (127, 9, 63, 440, 1900, .38)], [(158, 240, 21, 3, .2)])
    shape("surge", 354, [(13, 1.1, .86), (64, .98, .8), (116, .82, .73)],
          [(0, 5, 41, 210, 1360, .42), (48, 8, 51, 420, 2200, .36),
           (96, 12, 61, 850, 2900, .3)])
    shape("coins", 298, [(5, .29, .81), (22, .2, -.94), (54, .3, .63)],
          [(2, 3, 48, 1300, 3680, .27)], [(5, 211, 41, 2, .34)])
    shape("sensor", 224, [(5, .27, .73), (72, 1.17, 1)],
          [(0, 5, 21, 1160, 3800, .36), (64, 4, 26, 115, 810, .58)])
    shape("fork", 211, [(6, .46, .91), (56, .22, -.73), (72, .29, .78)],
          [(0, 1, 38, 270, 1770, .47)], [(53, 124, 17, 2, .22)])
    shape("fan", 317, [(14, .34, .84), (103, .55, .76)],
          [(0, 12, 50, 970, 3200, .31), (91, 16, 56, 650, 2340, .37)],
          [(4, 38, 10, 3, .26), (109, 136, 12, 3, .23)])
    # New ink gestures each have their own physical motion. A damped
    # cavity is a brief pressure transient for droplets, never a held tone.
    def cavity(t, start, speed, lifetime, bend):
        u = np.maximum(t - start, 0) / lifetime
        skew = u + bend * (u + np.exp(-u) - 1)
        pulse = np.sin(TAU * lifetime * speed * skew)
        return pulse * np.clip(u * 5, 0, 1) * np.exp(-u)

    def clock(ms):
        return np.arange(round(RATE * ms / 1000)) / RATE

    # Boomerang: a rough flutter with two separated, asymmetric flybys.
    t = clock(424)
    blade = np.clip(.75 + .36 * band(t, 24, 67), .18, 1.35)
    out = np.exp(-((t - .04) / .038)**2)
    back = np.exp(-((t - .281) / .053)**2)
    x = band(t, 270, 1620) * (.49*out + .33*back)
    x += band(t, 1460, 3700) * (.18*out + .38*back)
    x *= blade
    x += .94 * pressure(t, .337, .001) + .23*scatter(t, .329, .361, 9, .002)
    finish("return", t, x)

    # Pipette: air draws inward, then the liquid seals the opening.
    t = clock(226)
    x = band(t, 550, 2420) * np.exp(-np.abs(t-.082)/.033) * .17
    x += 1.1 * cavity(t, .056, 410, .023, 2.64)
    x += .84 * cavity(t, .091, 615, .019, -.82)
    x += .1 * scatter(t, .069, .098, 7, .001)
    finish("pipette", t, x)

    # Teeth catch faster towards the stop and close with a blunt knock.
    t = clock(297)
    x = band(t, 610, 2820) * swell(t, .003, .044, .113) * .19
    for k in range(26):
        at = .009 + .2 * (k/25)**.65 + rng.uniform(-.0007, .0007)
        x += .81 * pressure(t, at, .00034 - .00017*k/25)
        x += .23 * band(t, 980, 3960) * swell(t, at, .00045, .0023)
    x += pressure(t, .215, .00081) - .37 * pressure(t, .221, .00025)
    finish("zip", t, x)

    # Eraser: two rubber scrubs with irregular stick-slip along the paper.
    t = clock(370)
    grit = np.clip(.7 + band(t, 44, 115) * .53, 0, 1.6)
    x = band(t, 190, 870) * grit + .13 * band(t, 2160, 3810)
    x *= np.exp(-((t - .071)/.041)**2) + .8 * np.exp(-((t - .238)/.053)**2)
    x += .5 * pressure(t, .019, .0012) + .32 * pressure(t, .286, .001)
    finish("eraser", t, x)

    # Five small consecutive buds open with a papery release.
    t = clock(381)
    x = .13 * band(t, 1650, 5280) * swell(t, 0, .11, .107)
    for at in [.009, .046, .097, .167, .26]:
        x += .85 * pressure(t, at, .00051)
        x += .19 * scatter(t, at, at + .02, 11, .003)
        x += .23 * band(t, 370, 1100) * swell(t, at, .003, .017)
    finish("bloom", t, x)

    # Ripping paper above a short low rumble, with one softer aftershock.
    t = clock(415)
    rumble = band(t, 71, 370) * np.clip(.8 + .29 * band(t, 11, 35), .3, 1.3)
    x = rumble * (swell(t, .012, .008, .119) + .39*swell(t, .164, .003, .082))
    x += .51 * band(t, 440, 2300) * swell(t, .004, .002, .028)
    x += .4 * scatter(t, 0, .027, 16, .002) + .29 * scatter(t, .089, .12, 11, .002)
    finish("storm", t, x)

    # Three membranes rupture in succession at different internal pressures.
    t = clock(326)
    x = np.zeros_like(t)
    for at, size, amount in [(.005, .87, .9), (.078, 1.38, .98), (.204, .73, .79)]:
        x += amount * cavity(t, at, 488 / size, .012 * size, .96)
        x += .14 * band(t, 1260, 3680) * swell(t, at, .0006, .006)
        x += .39 * pressure(t, at + .0013, .00047 * size)
    finish("bubbles", t, x)

    # Camera's two curtains. Dry latch, a very short drag, spring return.
    shape("shutter", 212, [(5, .24, 1.1), (11, .68, -.99), (33, .25, .84),
          (115, .31, 1.25), (124, .82, -.97), (142, .19, .48)],
          [(0, 1, 16, 670, 2790, .41), (112, 1, 12, 400, 1590, .42)],
          [(17, 36, 15, 2, .27), (113, 126, 8, 1, .24)])

    # Interleaving ribbons: low and high noise trade places continuously.
    t = clock(366)
    turn = np.cos(TAU * (4.2*t + 11*t**2)) * .5 + .5
    x = band(t, 260, 830) * turn + band(t, 1720, 4270) * (1 - turn) * .65
    x *= swell(t, 0, .011, .16) * np.clip((.36-t) / .102, 0, 1)
    finish("helix", t, x)

    # Thumbtack bites through the sheet, then the cap lands flat.
    t = clock(158)
    x = .88 * pressure(t, .006, .00014) - .57 * pressure(t, .009, .00022)
    x += .34 * scatter(t, .007, .016, 10, .0011)
    x += 1.1 * pressure(t, .028, .0013) + .36 * band(t, 160, 890)*swell(t, .027, .001, .014)
    finish("pin", t, x)

    # Dry wooden hinges with a narrow ratchet sound between clicks.
    t = clock(266)
    x = .094 * band(t, 810, 2750) * swell(t, .01, .02, .098)
    for at in [.006, .112, .181]:
        x += pressure(t, at, .00046) - .64 * pressure(t, at+.007, .00066)
        x += .79 * cavity(t, at, 725, .006, -.51)
        x += .31 * band(t, 340, 1270) * swell(t, at, .001, .012)
    finish("hinge", t, x)

    # Three separate descents. Scatter fragments only on the final impact.
    t = clock(440)
    x = np.zeros_like(t)
    for at, depth in [(.048, .74), (.174, .84), (.304, 1.)]:
        x += band(t, 850, 3500) * np.exp(-((t-at+.021)/.015)**2) * .17
        x += depth * (1.08 * pressure(t, at, .00128)
                      + .85 * cavity(t, at, 263, .032, -.86)
                      + .4 * band(t, 115, 685) * swell(t, at, .0015, .026))
    x += .15 * scatter(t, .307, .378, 16, .003)
    finish("comet", t, x)

    # Short stutter of folded paper under the moving sweep. One cue can
    # represent many dots. Keep the release shorter than its gate.
    t = clock(109)
    x = np.zeros_like(t)
    for at, level in [(.004, 1), (.033, .72), (.061, .59)]:
        x += level * (.91 * pressure(t, at, .00062) - .44 * pressure(t, at+.003, .00023))
        x += .31 * level * band(t, 360, 1430) * swell(t, at, .0008, .009)
        x += .15 * level * scatter(t, at, at + .009, 7, .0013)
    finish("volley", t, x)

    # Green shell: a broad fracture, the hollow skin contracts and small
    # fragments peel away. Separate from the instant the shield is picked up.
    t = clock(316)
    x = .87 * pressure(t, .005, .00117) + .59 * pressure(t, .017, .00022)
    x += .82 * cavity(t, .008, 381, .036, -.88)
    x += .42 * band(t, 150, 680) * swell(t, .007, .004, .048)
    x += .36 * scatter(t, .004, .023, 16, .002)
    x += .24 * scatter(t, .036, .174, 32, .003) * np.exp(-t/.199)
    x += .19 * scatter(t, .186, .266, 6, .0022)
    finish("shell_pop", t, x)

    # A small train: air valve, then wheel pairs crossing a rail joint.
    t = clock(439)
    x = .28 * band(t, 790, 3200) * swell(t, 0, .014, .062)
    for at in (.047, .202, .317):
        for d, amount in ((.0, .93), (.022, .58)):
            x += amount * pressure(t, at+d, .00069)
            x += .31*amount*band(t, 240, 1250)*swell(t, at+d, .0008, .016)
        x += .18 * band(t, 350, 1810) * swell(t, at, .006, .033)
    finish("train", t, x)

    # A growing ball of snow picks up more weight as the powder gathers.
    t = clock(448)
    weight = np.clip(t/.372, 0, 1)
    grit = np.clip(.82 + .45*band(t, 20, 57), .12, 1.7)
    x = (.14*band(t, 1080, 4090)*(1-weight) + .27*band(t, 122, 580)*weight)*grit
    x *= np.clip(t/.09, 0, 1) * np.clip((.385-t)/.053, 0, 1)
    x += .12*scatter(t, .015, .343, 37, .002)
    x += .91*pressure(t, .366, .00133) + .31*scatter(t, .364, .39, 12, .003)
    finish("snowball", t, x)

    # Two soft surfaces close and displace the air in one flat slap.
    t = clock(257)
    x = .15*band(t, 520, 1640)*np.exp(-((t-.057)/.037)**2)
    x += 1.15 * pressure(t, .081, .00167) - .83*pressure(t, .095, .00083)
    x += .46 * band(t, 162, 650)*swell(t, .078, .002, .036)
    x += .19 * scatter(t, .087, .108, 12, .004)
    finish("sandwich", t, x)

    # Two light wing beats, each with a short return stroke.
    t = clock(372)
    x = np.zeros_like(t)
    for at in (.018, .18):
        x += .37 * band(t, 720, 2580) * swell(t, at, .01, .024)
        x += .17 * band(t, 1580, 5280) * swell(t, at+.056, .006, .021)
        x += .10 * scatter(t, at+.007, at+.036, 8, .0017)
    finish("butterfly", t, x)

    # A double-contact relay clicks shut and locks.
    shape("relay", 218, [(5, .23, .97), (12, .54, -.83), (22, .31, .59),
          (136, .79, 1.12), (148, .35, -.79)],
          [(0, .7, 11, 1190, 4700, .36), (134, 1, 15, 170, 1010, .49)])

    # Pressed foil around the rim of a paper crown opens into coin flecks.
    t = clock(412)
    x = .74 * pressure(t, .009, .00104)
    x += .29 * band(t, 245, 1470) * swell(t, .005, .004, .068)
    x += .25 * scatter(t, .031, .091, 19, .0037)
    for at in (.088, .121, .179, .26, .292):
        x += .63 * pressure(t, at, .00018)
        x += .19 * scatter(t, at, at+.013, 7, .0015)
    finish("crown", t, x)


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


class Synth:
    """Three synth voices and a circular stereo effects return.

    The score controls every onset. The bass envelopes also open a small
    space in the other voices, without triggering an extra percussion part.
    """

    def __init__(self, bpm, beats, seed, semitones=-3):
        self.semitones = semitones
        self.beat = 60 / bpm
        self.rng = np.random.default_rng(seed)
        self.n = round(beats * self.beat * SR)
        self.lead = np.zeros(self.n)
        self.keys = np.zeros(self.n)
        self.bass = np.zeros(self.n)
        self.key = np.zeros(self.n)
        self.slow = bpm < 95
        self.bright = bpm > 125

    def _place(self, target, beat, x):
        start = round(beat * SR * self.beat)
        stop = min(x.size, target.size - start)
        target[start:start + stop] += x[:stop]
        target[:x.size - stop] += x[stop:]

    def _voice(self, note, duration, attack, release):
        hz = 440 * 2 ** ((note + self.semitones - 69) / 12)
        gate = duration * self.beat
        t = np.arange(round(SR * (gate + release))) / SR
        env = np.sin(.5*np.pi * np.clip(t / attack, 0, 1))**2
        env *= np.cos(.5*np.pi * np.clip((t-gate)/release, 0, 1))**2
        return hz, t, TAU * hz * t, env

    def pulse(self, beat, note, duration, level, mute=False, low=False):
        # Band-limited harmonic synthesis. A resonant cutoff opens with
        # each printed note, sliding back down over its natural release.
        if low:
            hz, t, angle, env = self._voice(note, duration, .003, .048)
            cutoff = 2.5*hz + 115 + 1330*np.exp(-t*20)
            width = .32 + .08*np.exp(-t*11)
            resonance = 1.72
            env *= .53 * np.exp(-t*.34) + .47 * np.exp(-t*9)
            self._place(self.key, beat, level * np.minimum(1, t/.003)*np.exp(-t/.112)*env)
        else:
            release = .036 if mute else (.32 if self.slow else .095)
            hz, t, angle, env = self._voice(note, duration, .0025 if mute else .008, release)
            scan = TAU*(beat*self.beat+t)/self.beat
            width = .25 + .115*np.cos(scan/7.6) + .06*np.sin(scan/3.2)
            cutoff = 1.65*hz + 240 + 390*(1+np.sin(scan/11.0))
            cutoff += (3240 if mute else 2020) * np.exp(-t*(31 if mute else 9))
            resonance = 1.93 if self.slow else 2.46
            if mute:
                env *= np.exp(-t*31)
            else:
                env *= .39*np.exp(-t*.46) + .61*np.exp(-t*(7.8 if self.bright else 5.5))
        # Shift the duty cycle of the pulse wave. The fundamental and all
        # its partials share the exact score frequency and attack time.
        # A different phase at the oscillator reset gives the low register
        # a short, rounded front and leaves the lead attacks less percussive.
        angle += 1.35 if low else .89
        x = np.sin(angle)
        for k in range(2, min(15, int(7700/hz))+1):
            ratio = k*hz/cutoff
            band = (1 + resonance*np.exp(-((ratio-.94)/.25)**2)) / (1 + ratio**4)
            harmonic = np.sin(k*np.pi*width) / k**1.08
            x += (1.05 if low else 1.24)*harmonic*band*np.sin(k*angle)
        if low:
            x = np.tanh(1.65*x*env)
        else:
            x *= env * (.70 if mute else .60)
        self._place(self.bass if low else self.lead, beat, level*x)

    def glass(self, beat, note, duration, level):
        # Harmonic phase modulation for a rounded polysynth. The brighter
        # modulator dies away first so sustained chords can melt together.
        hz, t, angle, env = self._voice(note, duration, .013, .34 if self.slow else .145)
        depth = .16 + .52*np.exp(-t*4.8) + .62*np.exp(-t*33)
        carrier = np.cos(angle + depth*np.sin(2*angle))
        sparkle = np.sin(angle + .72*np.exp(-t*8.1)*np.cos(3*angle))
        x = .86*carrier + .31*sparkle
        x *= env * (.58*np.exp(-t*1.7) + .42*np.exp(-t*6.7))
        self._place(self.keys, beat, level*x)

    def chord(self, start, notes, duration, level):
        for i, note in enumerate(notes):
            self.pulse(start + .012*i, note, duration, level)

    @staticmethod
    def _chorus(signal, delay):
        # Linear fractional delay, wrapping before sample zero. Every
        # modulation cycle in the stereo bus spans an integer loop count.
        offset = delay*SR
        whole = np.floor(offset).astype(int)
        frac = offset - whole
        i = (np.arange(signal.size) - whole) % signal.size
        return (1-frac)*signal[i] + frac*signal[i-1]

    def save_loop(self, name, drive, space, motion, bass_weight, rms):
        n = self.n
        f = np.fft.rfftfreq(n, 1 / SR)
        phase = TAU*np.arange(n)/n
        turn = np.sin(phase*motion + .72*np.sin(phase*2))
        # Two filter colours cross under the moving phase notches. Preserve
        # the upper part of the spectrum, with a dip under the graze whistle.
        cut = f**2 / (f**2 + 122**2) / (1+(f/5650)**6)
        cut *= 1 + .86*np.exp(-((f-3350)/1440)**2)
        cut *= 1 - .49*np.exp(-((f-2130)/650)**2)
        tone = np.fft.rfft(np.tanh(drive*(self.lead + self.keys))) * cut
        direct = np.fft.irfft(tone, n)
        closed = np.fft.irfft(tone / (1+(f/765)**4), n)
        opening = .78 + .32*turn + .15*np.sin(phase*5)
        centre = closed + opening*(direct-closed)
        # Sweep a pair of allpass responses across the midrange. Low
        # frequencies remain centred and the direct signal stays audible.
        for pole, sweep in ((345, turn), (1010, -turn)):
            allpass = ((pole - 1j*f)/(pole + 1j*f))**4
            wet = np.fft.irfft(tone * allpass, n)
            centre += (.16 + .13*sweep)*wet
        left = self._chorus(direct, .014 + .0024*np.cos(phase*(motion+2)))
        right = self._chorus(direct, .018 + .0031*np.sin(phase*(motion+1)))
        centre += .16*(left+right)
        side = .32*(left-right) + .17*direct*np.sin(phase*3 + turn)
        # Short diffuse stereo reflections, circularly convolved. The
        # returns run into the next pass without cutting off a tail.
        count = int(SR*1.8)
        t = np.arange(count)/SR
        wet_filter = f**2 / (f**2+285**2) / (1+(f/3420)**4)
        for sign in (1, -1):
            impulse = self.rng.normal(size=count) * np.exp(-t*(3.2 if self.slow else 5.2))
            impulse *= np.clip((t-.018)/.03, 0, 1)
            diffuse = np.fft.rfft(impulse/np.linalg.norm(impulse), n)
            echo = np.fft.irfft(tone * wet_filter * diffuse, n)
            centre += .36*space*echo
            side += sign*.55*space*echo
        # The side signal contains no bass. Above the mono foundation
        # keep space for game sounds on both headphones and phone speakers.
        side = np.fft.irfft(np.fft.rfft(side) * f**2/(f**2 + 255**2), n)
        duck = 1 - (.29 if self.slow else .53)*np.clip(self.key, 0, 1)
        stereo = np.column_stack((centre+side, centre-side)) * duck[:,None]
        bass_cut = f**2 / (f**2+29**2) / (1+(f/1110)**4)
        low = np.fft.irfft(np.fft.rfft(self.bass)*bass_cut, n)
        stereo += (bass_weight * stereo.std()/low.std()) * low[:,None]
        stereo -= stereo.mean(axis=0)
        mix = .76 * np.tanh(stereo * rms / (.76 * stereo.std()))
        data = np.rint(mix * 32767).astype("<i2")
        seam = np.abs(mix[0] - mix[-1]).max()
        assert seam < .035 and .12 < mix.std() < .205 and np.abs(mix).max() < .76
        with wave.open(str(OUT / (name + ".wav")), "wb") as out:
            out.setparams((2, 2, SR, 0, "NONE", ""))
            out.writeframes(data.tobytes())
        print(f"{name:14} {n/SR:.2f}s peak {np.abs(mix).max():.3f}"
              f" rms {mix.std():.3f} seam {seam:.5f}")


def menu():
    # Albéniz, Chants d’Espagne op. 232, no. 1, Prélude. Casa Dotesio plate 22.
    # First two solo calls and chord responses on page 4. Collapse the
    # octave doubling and leave out the mordent and the last chord fill.
    s = Synth(76, 24, 775)
    for start, root, chord in [(0, 38, (57, 62, 66)), (12, 34, (53, 58, 62))]:
        for beat, pitch, length in [(0, 62, 2), (2, 60, .5), (2.5, 62, .5),
                                    (3, 65, 2), (5, 62, .5), (5.5, 60, .5), (6, 62, 2)]:
            s.pulse(start + beat, pitch, length, 1 if length == 2 else .72)
        s.pulse(start + 8, root, 4, .66, low=True)
        s.chord(start + 8, chord, 4, .47)
    s.save_loop("menu", 1.31, .92, 3, .57, .165)


def chase(boss=False, major=False):
    # Eight notes subdivide four beats. The upbeats arrive a little late.
    bpm, swing = (150, .585) if boss else (118, .615)
    score = MAJOR if major else RAG
    if major:
        bpm, swing = 123, .595
    s = Synth(bpm, 4 * len(score), 731 if boss else 535)

    def pulse(eighth):
        return eighth // 2 + (swing if eighth % 2 else 0)

    for bar, (left, melody) in enumerate(score):
        offset = 4 * bar
        # Orchestrate the printed left hand as synth bass and short
        # glass chords with a pulse transient on the same attacks.
        for beat, notes in enumerate(left):
            if isinstance(notes, int):
                # Select the upper note of very low printed bass octaves.
                bass = notes + 12 if notes < 36 else notes
                s.pulse(offset + beat, bass, .86, 1.03, low=True)
                s.pulse(offset + beat, notes + 12, .56, .20)
            else:
                for j, note in enumerate(notes):
                    at = offset + beat + .011 * j
                    s.glass(at, note, .39 if boss else .56, .17)
                    s.pulse(at, note, .23, .19 if boss else .13, mute=True)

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
            front = (bar >= 8) != boss
            s.glass(start + lag, note - 12, duration, level * (.17 if front else .52))
            # Bring the printed melody back up on the high replies in the
            # faster pass, while keeping the glass voice down an octave.
            register = 0 if boss and pos >= 5 and bar % 8 in (1, 3, 5) else -12
            s.pulse(start + lag, note + register, duration, level * (.81 if front else .19))
    if major:
        s.save_loop("run_stride", 1.15, .37, 5, .93, .184)
    elif boss:
        s.save_loop("boss", 1.44, .41, 7, .94, .198)
    else:
        s.save_loop("run", 1.21, .55, 4, 1.04, .185)


# Magnetic Rag p.1, first strain through the first ending. For the voices
# that cross, follow the upper line, with the lower voice in its rests.
BB = (53, 58)
BF = (53, 57)
BS = (41, (53, 57, 63), 46, 41)
ES = (43, 39, 38, (53, 58, 62))
HEAD = ((46, BB, 48, BF), ((0, 62), (1, 70), (2, 67), (3, 65), (4, 63), (6, 72), (7, 73)))
CALL = ((0, 81), (1, 70), (2, 77), (3, 67), (4, 70), (5, 74), (7, 65))
REPLY = ((0, 72), (1, 67), (2, 72), (3, 70), (5, 65), (6, 74))
MAJOR = (
    HEAD,
    ((46, BB, 46, BB), ((0, 74), (1, 65), (2, 70), (3, 62), (4, 67), (5, 65))),
    ((45, BF, 41, BF), ((0, 65), (1, 65), (3, 65), (5, 67), (6, 65))),
    ((46, BB, 41, BB), ((0, 65), (1, 65), (3, 65), (5, 67), (6, 65))),
    HEAD,
    ((46, BB, 46, 43), ((0, 74), (1, 65), (2, 70), (3, 74), (4, 79), (5, 82))),
    ((42, (54, 60, 62), 38, (54, 60, 62)),
     ((0, 79), (1, 82), (2, 84), (3, 86), (5, 84), (6, 79))),
    ((43, (55, 58, 62), 38, (55, 58, 62)), ((0, 86), (1, 84), (2, 82), (3, 84), (7, 82))),
    (ES, ((0, 82),) + CALL[1:]),
    ((41, BS[1], 46, 44), REPLY),
    (ES, ((0, 82),) + CALL[1:]),
    (BS, REPLY[:4] + ((7, 79),)),
    (ES, ((0, 79),) + CALL[1:]),
    ((41, BS[1], 46, 44), REPLY),
    (ES, CALL),
    ((41, BS[1], 46, BF), REPLY[:4] + ((5, 67), (6, 65), (7, 63))),
)


def gnossienne(third=False):
    # Satie, Rouart & Lerolle plates R.L. 9884 and 9886. The original
    # is unbarred. Each whole-note bass starts one four-beat group.
    if third:
        # No.3, first eight bass groups. A minor in the printed register.
        left = [(45, (60, 64, 69))] * 2 + [(38, (55, 59, 64))] * 2
        phrase = [(0, 81, .5), (.5, 81, .5), (1, 73, .5), (1.5, 73, .5),
                  (2, 75, .5), (2.5, 75, 1.5), (5, 76, .5), (5.5, 76, .5),
                  (6, 73, .5), (6.5, 73, .5), (7, 72, .5), (7.5, 72, .5),
                  (8, 71, .5), (8.5, 71, .5), (9, 71, 1)]
        melody = phrase + [(b + 16, n, d) for b, n, d in phrase]
        left *= 2
        s = Synth(83, 32, 9886, 0)
    else:
        # No.1, through the long F, with small grace notes omitted.
        left = [(41, (53, 60, 65))] * 6 + [(48, (53, 55, 60))] + [(41, (53, 60, 65))] * 2
        motif = [(1, 72, .5), (1.5, 73, .5), (2, 71, 1), (3, 72, 1)]
        melody = [(b + repeat, n, d) for repeat in (0, 8, 16) for b, n, d in motif]
        melody += [(4, 69, 2), (6, 69, 2), (12, 76, 2), (14, 76, 2),
                   (20, 69, 2), (22, 67, 2), (24, 67, 1), (25, 67, 2.5),
                   (28, 67, 1), (29, 65, 7)]
        s = Synth(81, 36, 9884, -1)
    for i, (bass, chord) in enumerate(left):
        s.pulse(4*i, bass, 3.94, .85, low=True)
        for onset, duration in [(1, 1.8), (3, .85)]:
            for j, n in enumerate(chord):
                s.glass(4*i + onset + .016*j, n, duration, .125 if onset == 1 else .092)
    for b, n, d in melody:
        s.glass(b + .021, n - 12, d * .94, .42 if third else .24)
        s.pulse(b + .023, n - 12, d * .97, .29 if third else .74)
    s.save_loop("menu_satie3" if third else "menu_satie1", 1.05, .82, 4 if third else 3, .86, .165)


def prelude(boss=False):
    # Albéniz, Prélude Op.232 No.1, Dotesio plate 22. Left hand on
    # even sixteenths interleaved with the right-hand D ostinato.
    a, b = (55, 62, 63, 60, 62, 58), (60, 57, 58, 60, 57, 58)
    c, d = (60, 57, 58, 55, 53, 51), (50, 62, 63, 60, 62, 57)
    e, f = (50, 57, 60, 62, 63, 65), (62, 63, 60, 62, 58, 57)
    g, h = (50, 60, 62, 63, 65, 62), (63, 60, 62, 58, 60, 57)
    # mm. 1–16 and 17–36 respectively
    bars = [a, a, a, b, a, a, a, c, d, d, e, f, d, d]
    bars += [e, f, a, a, a, b] if boss else [g, h]
    s = Synth(145 if boss else 107, len(bars) * 3, 1725 if boss else 1622)
    for bar, pitches in enumerate(bars):
        accent = boss and bar in (8, 9, 10, 12, 13, 14, 16, 17, 18)
        swell = .82 + .05 * (bar % 4)
        for slot, note in enumerate(pitches):
            beat = bar * 3 + slot * .5
            level = (1 if slot else 1.16) * swell
            if slot == 0:
                bass = (31 if bar >= 16 else 38) if accent else note
                s.pulse(beat, bass, .45, level * .91, low=True)
                if accent:
                    chord = (67, 70, 74, 79) if bar >= 16 else (62, 66, 69, 74)
                    s.chord(beat, chord, .22, .37)
            s.glass(beat, note, .35, level * (.13 if boss else .37))
            s.pulse(beat, note, .34, level * (.9 if boss else .47))
            s.pulse(beat + .25, 62, .19, .29 if boss else .21, mute=True)
            if boss:
                s.pulse(beat + .25, 74, .16, .24, mute=True)
    if boss:
        s.save_loop("boss_prelude", 1.42, .32, 7, .69, .196)
    else:
        s.save_loop("run_prelude", 1.17, .53, 5, .61, .18)


def bach():
    # Bach BWV 847, B.W. XIV p.6, mm.1–16. In every bar the second
    # eight sixteenths repeat the first. Tuple = opening, pivot, neighbour,
    # 5th note. In each hand the order is A B C B D B C B.
    score = [
        ((72, 63, 62, 60), (48, 55, 53, 51)),
        ((68, 65, 64, 60), (48, 56, 55, 53)),
        ((71, 65, 63, 62), (48, 56, 55, 53)),
        ((72, 67, 65, 63), (48, 51, 50, 55)),
        ((75, 68, 67, 63), (48, 60, 58, 56)),
        ((74, 66, 64, 62), (48, 57, 55, 54)),
        ((74, 67, 66, 62), (46, 58, 57, 55)),
        ((72, 64, 62, 60), (46, 55, 53, 52)),
        ((72, 65, 64, 60), (44, 56, 55, 53)),
        ((70, 65, 63, 62), (44, 50, 48, 55)),
        ((70, 67, 65, 63), (43, 51, 50, 55)),
        ((68, 67, 65, 63), (48, 51, 50, 56)),
        ((68, 62, 60, 58), (53, 53, 51, 56)),
        ((67, 58, 56, 55), (51, 55, 53, 58)),
        ((65, 60, 58, 57), (51, 57, 55, 53)),
        ((65, 62, 60, 59), (50, 53, 51, 56)),
    ]
    s = Synth(127, 64, 847, 0)
    for bar, (right, left) in enumerate(score):
        for i, slot in enumerate((0, 1, 2, 1, 3, 1, 2, 1) * 2):
            beat = bar * 4 + .25*i
            s.pulse(beat, left[slot] - 12, .23, 1.04 if slot == 0 else .54, low=True)
            level = (1.1 if slot in (0, 3) else .77) * (1 if i < 8 else .92)
            s.glass(beat, right[slot], .23, level * .35)
            s.pulse(beat, right[slot], .21, level * .71, mute=slot == 1)
    s.save_loop("boss_bach", 1.39, .38, 6, .91, .193)


def effects_preview():
    """Use in-game relative gains, then lift the whole reel for listening."""
    import subprocess
    out = OUT.parent / "builds" / "Effects.mp3"
    out.parent.mkdir(exist_ok=True)
    events = [(.18, "graze", -12), (1.12, "graze", -12), (2.2, "shell_pop", -10.5)]
    events += [(3.05 + i*.5, "volley", -15.5) for i in range(3)]
    powers = ["return", "pipette", "zip", "eraser", "bloom", "storm",
              "bubbles", "shutter", "helix", "pin", "hinge", "comet",
              "train", "snowball", "sandwich", "butterfly", "relay", "crown"]
    gains = {"return": -14, "pipette": -14, "eraser": -13, "pin": -12, "comet": -14}
    events += [(4.85 + i*.85, cue, gains.get(cue, -13)) for i, cue in enumerate(powers)]
    mix = np.zeros(round((events[-1][0] + .85) * RATE))
    for stamp, name, db in events:
        with wave.open(str(OUT / (name + ".wav")), "rb") as clip:
            assert clip.getnchannels() == 1 and clip.getframerate() == RATE
            signal = np.frombuffer(clip.readframes(clip.getnframes()), dtype="<i2")
        start = round(stamp * RATE)
        mix[start:start+signal.size] += signal * 10**(db/20)
        print(f"{stamp:5.2f}s {name}")
    mix = mix * .83 / np.abs(mix).max()
    cmd = ["ffmpeg", "-nostdin", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE),
           "-ac", "1", "-i", "pipe:0", "-c:a", "libmp3lame", "-b:a", "128k",
           "-metadata", "title=Julius · Graze / Shield / Volley / Tools 36–53", str(out)]
    subprocess.run(cmd, input=mix.astype("<f4").tobytes(), check=True)


def preview():
    """Optional local listening reel. Use only the rendered score excerpts."""
    import subprocess
    target = OUT.parent / "builds" / "Music.mp3"
    target.parent.mkdir(exist_ok=True)
    clips = [("menu", 8, 76), ("menu_satie1", 8, 81), ("menu_satie3", 8, 83),
             ("run", 16, 118), ("run_prelude", 12, 107), ("run_stride", 16, 123),
             ("boss", 16, 150), ("boss_bach", 16, 127), ("boss_prelude", 15, 145)]
    command = ["ffmpeg", "-v", "error", "-y", "-nostdin"]
    filters = []
    elapsed = 0.
    for i, (name, beats, tempo) in enumerate(clips):
        print(f"{elapsed:5.1f}s {name}")
        command += ["-i", str(OUT / (name + ".wav"))]
        duration = beats * 60 / tempo
        filters.append(f"[{i}:a]atrim=duration={duration}[a{i}]")
        if i:
            filters.append(f"[a0][a{i}]acrossfade=d=0.3[a0]")
        elapsed += duration - .3
    filters.append(f"[a0]afade=t=out:st={elapsed-.15}:d=0.45[out]")
    command += ["-filter_complex", ";".join(filters), "-map", "[out]", "-c:a", "libmp3lame",
                "-b:a", "192k", "-metadata", "title=Julius · Synth · Menu / Flight / Boss",
                "-metadata", "artist=Isaac Albéniz · Erik Satie · Scott Joplin · J. S. Bach",
                "-metadata", "comment=Public domain piano excerpts adapted by Julius",
                str(target)]
    subprocess.run(command, check=True)


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--music-only", action="store_true")
    group.add_argument("--powers-only", action="store_true")
    group.add_argument("--preview-only", action="store_true", help="Build Music.mp3 using FFmpeg")
    group.add_argument("--effects-only", action="store_true", help="Render all effects without music")
    group.add_argument("--effects-preview", action="store_true", help="Build Effects.mp3 using FFmpeg")
    args = parser.parse_args()
    if args.effects_preview:
        effects_preview()
        raise SystemExit
    if args.preview_only:
        preview()
        raise SystemExit
    OUT.mkdir(exist_ok=True)
    if not args.music_only:
        powers()
        if not args.powers_only:
            effects()
    if not args.powers_only and not args.effects_only:
        menu()
        chase()
        chase(boss=True)
        gnossienne()
        gnossienne(third=True)
        chase(major=True)
        prelude()
        prelude(boss=True)
        bach()
