#!/usr/bin/env python3
"""FreeBun procedural audio generator.

Every new sound in the audio pass is synthesized here from sine/noise primitives,
so the repository stays self-contained and license-clean (no third-party samples).

    python3 tools/make_audio.py     # rewrite every WAV (deterministic)

Output is 16-bit PCM mono WAV, written under assets/audio/.
"""
import math
import os
import random
import struct
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO = os.path.join(ROOT, "assets", "audio")
RATE = 22050
LOW_RATE = 11025


def buf(seconds, rate=RATE):
    return [0.0] * int(round(seconds * rate))


def sine(b, rate, freq, amp=1.0, phase=0.0):
    w = 2.0 * math.pi * freq / rate
    for i in range(len(b)):
        b[i] += amp * math.sin(w * i + phase)


def noise(b, rate, amp=1.0, rng=None, lowpass=1.0):
    rng = rng or random
    prev = 0.0
    for i in range(len(b)):
        prev = prev * (1.0 - lowpass) + rng.uniform(-1.0, 1.0) * lowpass
        b[i] += amp * prev


def env_ad(b, rate, attack, decay, curve=2.0):
    a = max(int(attack * rate), 1)
    d = max(len(b) - a, 1)
    for i in range(len(b)):
        g = (i / a) if i < a else max(0.0, 1.0 - (i - a) / d) ** curve
        b[i] *= g


def env_ar(b, rate, attack, release):
    a = max(int(attack * rate), 1)
    r = max(int(release * rate), 1)
    for i in range(len(b)):
        if i < a:
            g = i / a
        elif i > len(b) - r:
            g = (len(b) - i) / r
        else:
            g = 1.0
        b[i] *= g


def lowpass(b, rate, cutoff):
    dt = 1.0 / rate
    rc = 1.0 / (2.0 * math.pi * cutoff)
    a = dt / (rc + dt)
    y = 0.0
    for i in range(len(b)):
        y += a * (b[i] - y)
        b[i] = y


def highpass(b, rate, cutoff):
    dt = 1.0 / rate
    rc = 1.0 / (2.0 * math.pi * cutoff)
    a = rc / (rc + dt)
    pi = po = 0.0
    for i in range(len(b)):
        x = b[i]
        po = a * (po + x - pi)
        b[i] = po
        pi = x


def loopify(b, rate, fade=0.25):
    """Blend the tail into the head so sample 0 continues from the last sample."""
    n = int(fade * rate)
    if n * 2 >= len(b):
        return b
    head = b[:n]
    tail = b[len(b) - n:]
    for i in range(n):
        a = i / n
        head[i] = head[i] * a + tail[i] * (1.0 - a)
    return head + b[n:len(b) - n]


def mix(dst, src, gain=1.0):
    for i in range(min(len(dst), len(src))):
        dst[i] += src[i] * gain


def write_wav(path, samples, rate=RATE, peak=0.85):
    m = max((abs(v) for v in samples), default=0.0)
    if m > 1e-9:
        k = peak / m
        for i in range(len(samples)):
            samples[i] *= k
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = bytearray()
    for v in samples:
        data += struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767))
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(bytes(data))
    rms = math.sqrt(sum(v * v for v in samples) / max(len(samples), 1))
    return {"path": path, "rate": rate, "seconds": len(samples) / rate,
            "bytes": len(data), "rms_db": 20 * math.log10(max(rms, 1e-6))}


# -------------------------------------------------------------------- sounds
def drone():
    dur, rate = 20.0, LOW_RATE
    b = buf(dur, rate)
    for f, a in ((36.7, 0.55), (55.0, 0.30), (73.4, 0.16), (110.0, 0.06)):
        sine(b, rate, round(f * dur) / dur, a)
    air = buf(dur, rate)
    noise(air, rate, 0.5, random.Random(11), lowpass=0.08)
    lowpass(air, rate, 420.0)
    for i in range(len(air)):
        air[i] *= 0.55 + 0.45 * math.sin(2 * math.pi * (i / rate) / dur * 2.0)
    mix(b, air, 0.55)
    for i in range(len(b)):
        b[i] *= 0.75 + 0.25 * math.sin(2 * math.pi * (i / rate) / dur * 3.0 + 0.7)
    return loopify(b, rate, 0.6), rate


def pulse():
    dur, rate = 8.0, LOW_RATE
    b = buf(dur, rate)
    for k in range(4):
        thump = buf(1.2, rate)
        sine(thump, rate, 46.0, 0.9)
        sine(thump, rate, 69.0, 0.25)
        env_ad(thump, rate, 0.02, 1.1, 2.5)
        off = int(k * 2.0 * rate)
        for i in range(len(thump)):
            if off + i < len(b):
                b[off + i] += thump[i]
    return loopify(b, rate, 0.3), rate


def pad_hum():
    dur, rate = 4.0, LOW_RATE
    b = buf(dur, rate)
    for f, a in ((98.0, 0.6), (196.0, 0.28), (294.0, 0.12), (392.0, 0.06)):
        sine(b, rate, round(f * dur) / dur, a)
    for i in range(len(b)):
        b[i] *= 0.7 + 0.3 * math.sin(2 * math.pi * (i / rate) * 0.75)
    return loopify(b, rate, 0.2), rate


def step(seed, heavy=False, buddy=False):
    rate = RATE
    dur = 0.30 if heavy else (0.13 if buddy else 0.19)
    b = buf(dur, rate)
    rng = random.Random(seed)
    grit = buf(dur, rate)
    noise(grit, rate, 1.0, rng, lowpass=0.6)
    if buddy:
        highpass(grit, rate, 1200.0)
        lowpass(grit, rate, 5200.0)
    elif heavy:
        lowpass(grit, rate, 1400.0)
    else:
        lowpass(grit, rate, 2600.0)
    env_ad(grit, rate, 0.004, dur * 0.9, 3.0)
    mix(b, grit, 0.5)
    thud = buf(dur, rate)
    f0 = 58.0 if heavy else (150.0 if buddy else 95.0)
    sine(thud, rate, f0, 0.9)
    if heavy:
        sine(thud, rate, f0 * 1.7, 0.3)
    env_ad(thud, rate, 0.003, dur * 0.7, 2.2)
    mix(b, thud, 0.9 if heavy else 0.6)
    if heavy:
        for t0 in (0.03, 0.11):
            clack = buf(0.06, rate)
            noise(clack, rate, 0.8, rng, lowpass=0.9)
            highpass(clack, rate, 900.0)
            env_ad(clack, rate, 0.001, 0.05, 3.0)
            off = int(t0 * rate)
            for i in range(len(clack)):
                if off + i < len(b):
                    b[off + i] += clack[i] * 0.45
    if buddy:
        ping = buf(0.05, rate)
        sine(ping, rate, 1400.0, 0.5)
        env_ad(ping, rate, 0.001, 0.045, 4.0)
        mix(b, ping, 0.25)
    return b, rate


def grab(heavy=False):
    rate = RATE
    b = buf(0.34 if heavy else 0.22, rate)
    rng = random.Random(7 if heavy else 3)
    scrape = buf(len(b) / rate, rate)
    noise(scrape, rate, 0.6, rng, lowpass=0.5)
    lowpass(scrape, rate, 1200.0 if heavy else 3000.0)
    env_ar(scrape, rate, 0.01, 0.08)
    mix(b, scrape, 0.6)
    thud = buf(0.18, rate)
    sine(thud, rate, 70.0 if heavy else 130.0, 0.7)
    env_ad(thud, rate, 0.002, 0.16, 2.5)
    mix(b, thud, 0.8)
    return b, rate


def drop(heavy=False):
    rate = RATE
    b = buf(0.45 if heavy else 0.3, rate)
    rng = random.Random(19 if heavy else 17)
    thud = buf(len(b) / rate, rate)
    sine(thud, rate, 62.0 if heavy else 110.0, 0.9)
    sine(thud, rate, 41.0, 0.4)
    env_ad(thud, rate, 0.002, len(b) / rate * 0.9, 2.0)
    mix(b, thud, 0.9)
    debris = buf(len(b) / rate, rate)
    noise(debris, rate, 0.5, rng, lowpass=0.4)
    lowpass(debris, rate, 2200.0)
    env_ad(debris, rate, 0.003, len(b) / rate, 3.0)
    mix(b, debris, 0.45)
    return b, rate


def deposit(tier):
    rate = RATE
    dur = (0.7, 0.95, 1.25, 1.7)[tier]
    b = buf(dur, rate)
    rng = random.Random(31 + tier)
    thunk = buf(0.35, rate)
    sine(thunk, rate, (120.0, 100.0, 84.0, 66.0)[tier], 0.8)
    env_ad(thunk, rate, 0.002, 0.33, 2.2)
    mix(b, thunk, 0.9)
    partials = (1, 2, 3, 4)[tier]
    base = (660.0, 587.0, 523.0, 440.0)[tier]
    for k in range(partials):
        bell = buf(dur, rate)
        sine(bell, rate, base * (k + 1) * (1.0 + 0.001 * k), 0.5 / (k + 1))
        env_ad(bell, rate, 0.004, dur * (0.75 - 0.1 * k), 2.6)
        mix(b, bell, 0.5)
    sparkle = buf(dur, rate)
    noise(sparkle, rate, 0.25, rng, lowpass=0.9)
    highpass(sparkle, rate, 2600.0)
    env_ad(sparkle, rate, 0.01, dur * 0.6, 3.0)
    mix(b, sparkle, 0.18)
    return b, rate


def heart(first=True):
    rate = RATE
    b = buf(0.28 if first else 0.22, rate)
    f = 58.0 if first else 74.0
    sine(b, rate, f, 0.9)
    sine(b, rate, f * 2.0, 0.25)
    env_ad(b, rate, 0.006, len(b) / rate * 0.8, 2.0)
    lowpass(b, rate, 420.0)
    return b, rate


def breath(seed, dur=5.0):
    rate = LOW_RATE
    b = buf(dur, rate)
    rng = random.Random(seed)
    air = buf(dur, rate)
    noise(air, rate, 1.0, rng, lowpass=0.5)
    lowpass(air, rate, 700.0 + 120.0 * seed)
    highpass(air, rate, 90.0)
    for i in range(len(air)):
        phase = ((i / rate) / dur) % 1.0
        if phase < 0.42:
            g = math.sin(math.pi * phase / 0.42) ** 1.6
        else:
            g = 0.65 * math.sin(math.pi * (phase - 0.42) / 0.58) ** 2.2
        air[i] *= g
    mix(b, air, 1.0)
    growl_l = buf(dur, rate)
    sine(growl_l, rate, 42.0 + seed * 5.0, 0.25)
    sine(growl_l, rate, 63.0 + seed * 7.0, 0.12)
    for i in range(len(growl_l)):
        growl_l[i] *= 0.5 + 0.5 * math.sin(2 * math.pi * (i / rate) / dur * 4.0)
    mix(b, growl_l, 0.5)
    return loopify(b, rate, 0.35), rate


def growl(seed):
    rate = RATE
    dur = 2.2
    b = buf(dur, rate)
    rng = random.Random(seed)
    base = 55.0 + seed * 9.0
    for k in range(1, 7):
        sine(b, rate, base * k, 0.5 / k)
    for i in range(len(b)):
        b[i] *= 0.55 + 0.45 * math.sin(2 * math.pi * (11.0 + seed) * (i / rate))
    grit = buf(dur, rate)
    noise(grit, rate, 0.5, rng, lowpass=0.35)
    lowpass(grit, rate, 900.0)
    mix(b, grit, 0.35)
    env_ar(b, rate, 0.15, 0.6)
    return b, rate


def listener_click(seed=1, dur=3.2):
    """Dry tongue clicks and a wet inhale: the ear that hunts by sound."""
    rate = LOW_RATE
    b = buf(dur, rate)
    rng = random.Random(seed)
    for k in range(6):
        at = 0.18 + k * (dur - 0.5) / 6.0
        click = buf(0.05, rate)
        noise(click, rate, 1.0, rng, lowpass=0.85)
        highpass(click, rate, 1600.0 + 400.0 * (k % 2))
        env_ad(click, rate, 0.001, 0.045, 3.0)
        mix(b, click, 0.55)
        off = int(at * rate)
        for i in range(min(len(click), len(b) - off)):
            b[off + i] += click[i] * 0.7
    wet = buf(dur, rate)
    noise(wet, rate, 0.30, rng, lowpass=0.30)
    lowpass(wet, rate, 620.0)
    for i in range(len(wet)):
        phase = ((i / rate) / 1.1) % 1.0
        wet[i] *= math.sin(math.pi * phase) ** 2.4
    mix(b, wet, 0.35)
    return loopify(b, rate, 0.4), rate


def brute_stomp(seed=7, dur=4.0):
    """Slow, heavy footfalls with grit: a body too big to hurry."""
    rate = LOW_RATE
    b = buf(dur, rate)
    rng = random.Random(seed)
    for k in range(3):
        at = 0.25 + k * 1.25
        thud = buf(0.45, rate)
        sine(thud, rate, 44.0, 1.0)
        sine(thud, rate, 66.0, 0.35)
        env_ad(thud, rate, 0.006, 0.42, 2.6)
        grit = buf(0.3, rate)
        noise(grit, rate, 0.6, rng, lowpass=0.6)
        lowpass(grit, rate, 340.0)
        env_ad(grit, rate, 0.004, 0.28, 2.2)
        mix(thud, grit, 0.5)
        off = int(at * rate)
        for i in range(min(len(thud), len(b) - off)):
            b[off + i] += thud[i] * 0.85
    drag = buf(dur, rate)
    noise(drag, rate, 0.22, rng, lowpass=0.12)
    lowpass(drag, rate, 180.0)
    mix(b, drag, 0.5)
    return loopify(b, rate, 0.3), rate


def brute_snort(seed=3):
    """The wind-up: it stops, paws the floor and pulls in air through a nose."""
    rate = RATE
    dur = 1.4
    b = buf(dur, rate)
    rng = random.Random(seed)
    air = buf(0.85, rate)
    noise(air, rate, 1.0, rng, lowpass=0.55)
    lowpass(air, rate, 900.0)
    highpass(air, rate, 120.0)
    for i in range(len(air)):
        t = i / rate
        air[i] *= math.sin(math.pi * t / 0.85) ** 1.3 * (0.5 + 0.5 * (t / 0.85))
    mix(b, air, 0.75)
    low = buf(dur, rate)
    sine(low, rate, 58.0, 0.35)
    sine(low, rate, 87.0, 0.14)
    env_ar(low, rate, 0.1, 0.5)
    mix(b, low, 0.6)
    return b, rate


def brute_charge(seed=4):
    """The lunge itself: a rising roar with the floor coming apart under it."""
    rate = RATE
    dur = 1.7
    b = buf(dur, rate)
    rng = random.Random(seed)
    phase = 0.0
    for i in range(len(b)):
        t = i / rate
        freq = 48.0 + 90.0 * (t / dur) ** 1.6
        phase += 2 * math.pi * freq / rate
        b[i] += 0.75 * math.sin(phase) * min(1.0, t / 0.25)
    roar = buf(dur, rate)
    noise(roar, rate, 0.9, rng, lowpass=0.7)
    lowpass(roar, rate, 1500.0)
    env_ar(roar, rate, 0.08, 0.5)
    mix(b, roar, 0.45)
    env_ad(b, rate, 0.05, 1.5, 1.4)
    return b, rate


def swarm_skitter(seed=11, dur=2.2):
    """Many small feet on tile, always just off the edge of the light."""
    rate = LOW_RATE
    b = buf(dur, rate)
    rng = random.Random(seed)
    for k in range(46):
        at = rng.uniform(0.0, dur - 0.05)
        tick = buf(0.035, rate)
        noise(tick, rate, 1.0, rng, lowpass=0.9)
        highpass(tick, rate, 2200.0)
        env_ad(tick, rate, 0.0008, 0.03, 3.0)
        off = int(at * rate)
        gain = rng.uniform(0.25, 0.7)
        for i in range(min(len(tick), len(b) - off)):
            b[off + i] += tick[i] * gain
    return loopify(b, rate, 0.25), rate


def swarm_chitter(seed=12):
    """One of them finds you and the rest answer."""
    rate = RATE
    dur = 0.9
    b = buf(dur, rate)
    for k in range(7):
        at = 0.02 + k * 0.11
        chirp = buf(0.07, rate)
        sine(chirp, rate, 1500.0 + 180.0 * (k % 3), 0.7)
        sine(chirp, rate, 2900.0, 0.2)
        env_ad(chirp, rate, 0.002, 0.06, 2.4)
        off = int(at * rate)
        for i in range(min(len(chirp), len(b) - off)):
            b[off + i] += chirp[i]
    return b, rate


def mimic_hum(seed=21, dur=4.0):
    """A servo whine that is almost the crew's, detuned just enough to notice."""
    rate = LOW_RATE
    b = buf(dur, rate)
    for detune in (0.0, 6.5, -9.0):
        sine(b, rate, 172.0 + detune, 0.30)
        sine(b, rate, 344.0 + detune * 2.0, 0.12)
    for i in range(len(b)):
        t = i / rate
        b[i] *= 0.72 + 0.28 * math.sin(2 * math.pi * 0.37 * t)
    return loopify(b, rate, 0.4), rate


def mimic_call(seed=22):
    """It says the word a buddy says. The pitch is wrong by a hair."""
    rate = RATE
    dur = 1.25
    b = buf(dur, rate)
    formants = ((700.0, 0.9), (1220.0, 0.5), (2600.0, 0.22))
    base = 118.0
    for i in range(len(b)):
        t = i / rate
        vib = 1.0 + 0.02 * math.sin(2 * math.pi * 5.5 * t)
        src = 0.0
        for k in range(1, 12):
            src += math.sin(2 * math.pi * base * k * vib * t) / k
        shaped = 0.0
        for freq, gain in formants:
            shaped += math.sin(2 * math.pi * freq * t) * gain * 0.10
        b[i] += (src * 0.35 + shaped) * (0.5 + 0.5 * math.sin(math.pi * t / dur))
    env_ar(b, rate, 0.12, 0.45)
    return b, rate


def sting_start():
    rate = RATE
    b = buf(2.6, rate)
    sweep = buf(2.0, rate)
    phase = 0.0
    for i in range(len(sweep)):
        t = i / rate
        phase += 2 * math.pi * (60.0 * (2.0 ** (t / 2.0))) / rate
        sweep[i] = 0.5 * math.sin(phase) * (t / 2.0)
    env_ad(sweep, rate, 0.3, 1.7, 1.2)
    mix(b, sweep, 0.7)
    hit = buf(1.6, rate)
    sine(hit, rate, 46.0, 0.9)
    sine(hit, rate, 92.0, 0.3)
    env_ad(hit, rate, 0.004, 1.5, 2.0)
    off = int(0.5 * rate)
    for i in range(len(hit)):
        if off + i < len(b):
            b[off + i] += hit[i]
    return b, rate


def sting_success():
    rate = RATE
    b = buf(2.8, rate)
    for k, f in enumerate((261.6, 329.6, 392.0, 523.3, 659.3)):
        tone = buf(1.6, rate)
        sine(tone, rate, f, 0.5)
        sine(tone, rate, f * 2.0, 0.18)
        sine(tone, rate, f * 3.0, 0.07)
        env_ad(tone, rate, 0.01, 1.55, 2.2)
        off = int(k * 0.11 * rate)
        for i in range(len(tone)):
            if off + i < len(b):
                b[off + i] += tone[i] * (0.9 - 0.1 * k)
    return b, rate


def sting_fail():
    rate = RATE
    b = buf(3.4, rate)
    for f, a in ((73.4, 0.5), (77.8, 0.4), (110.0, 0.2)):
        tone = buf(3.2, rate)
        sine(tone, rate, f, a)
        env_ad(tone, rate, 0.02, 3.1, 1.6)
        mix(b, tone, 1.0)
    thud = buf(1.0, rate)
    sine(thud, rate, 38.0, 0.9)
    env_ad(thud, rate, 0.004, 0.95, 2.0)
    mix(b, thud, 0.8)
    return b, rate


def sting_final_minute():
    rate = RATE
    b = buf(2.2, rate)
    toll = buf(2.0, rate)
    for k, a in ((1.0, 0.6), (2.0, 0.25), (3.01, 0.12)):
        sine(toll, rate, 58.0 * k, a)
    env_ad(toll, rate, 0.01, 1.95, 2.4)
    mix(b, toll, 1.0)
    sweep = buf(2.0, rate)
    phase = 0.0
    for i in range(len(sweep)):
        t = i / rate
        phase += 2 * math.pi * (40.0 + 30.0 * (t / 2.0)) / rate
        sweep[i] = 0.3 * math.sin(phase) * (1.0 - t / 2.0)
    mix(b, sweep, 0.7)
    return b, rate


def ui_hover():
    rate = RATE
    b = buf(0.06, rate)
    sine(b, rate, 1180.0, 0.5)
    env_ad(b, rate, 0.002, 0.055, 3.0)
    return b, rate


def ui_click():
    rate = RATE
    b = buf(0.10, rate)
    sine(b, rate, 880.0, 0.5)
    sine(b, rate, 1320.0, 0.25)
    env_ad(b, rate, 0.001, 0.095, 3.0)
    return b, rate


def ui_select():
    rate = RATE
    b = buf(0.36, rate)
    for k, f in enumerate((523.3, 784.0)):
        tone = buf(0.28, rate)
        sine(tone, rate, f, 0.5)
        env_ad(tone, rate, 0.003, 0.27, 2.6)
        off = int(k * 0.07 * rate)
        for i in range(len(tone)):
            if off + i < len(b):
                b[off + i] += tone[i]
    return b, rate


def ui_open():
    rate = RATE
    b = buf(0.55, rate)
    phase = 0.0
    for i in range(len(b)):
        t = i / rate
        phase += 2 * math.pi * (300.0 + 900.0 * (t / 0.55) ** 2) / rate
        b[i] = 0.35 * math.sin(phase)
    env_ar(b, rate, 0.02, 0.2)
    return b, rate



# --------------------------------------------------- the room, not the score
# The ambient layer sits under everything: a building's own voice, quiet enough
# that a bark or a growl always wins. Nothing here is melodic; nothing here has
# a beat you could tap. It is the sound of a place that is still standing.

def tone_hum(seed=41, dur=8.0):
    """Mains hum and the slow wobble of a structure under its own weight."""
    rate = LOW_RATE
    b = buf(dur, rate)
    for f, a in ((seed, 0.6), (seed * 2.0, 0.22), (seed * 3.01, 0.08), (seed * 0.5, 0.18)):
        sine(b, rate, round(f * dur) / dur, a)
    grit = buf(dur, rate)
    noise(grit, rate, 0.35, random.Random(seed), lowpass=0.05)
    lowpass(grit, rate, 220.0)
    mix(b, grit, 0.5)
    for i in range(len(b)):
        b[i] *= 0.82 + 0.18 * math.sin(2 * math.pi * (i / rate) / dur * 2.0 + 0.4)
    return loopify(b, rate, 0.7), rate


def tone_air(seed=12, dur=9.0):
    """Air handling: moving air through a duct, no fan whine you could name."""
    rate = LOW_RATE
    b = buf(dur, rate)
    noise(b, rate, 1.0, random.Random(seed), lowpass=0.35)
    lowpass(b, rate, 700.0)
    highpass(b, rate, 90.0)
    for i in range(len(b)):
        b[i] *= 0.65 + 0.35 * math.sin(2 * math.pi * (i / rate) / dur * 2.0)
    return loopify(b, rate, 0.9), rate


def tone_water(seed=17, dur=9.0):
    """Standing water moving against a wall, under a low room resonance."""
    rate = LOW_RATE
    b = buf(dur, rate)
    wash = buf(dur, rate)
    noise(wash, rate, 0.8, random.Random(seed), lowpass=0.25)
    lowpass(wash, rate, 900.0)
    for i in range(len(wash)):
        wash[i] *= 0.55 + 0.45 * math.sin(2 * math.pi * (i / rate) / dur * 3.0 + 1.1)
    mix(b, wash, 0.8)
    sine(b, rate, round(58.0 * dur) / dur, 0.18)
    return loopify(b, rate, 0.9), rate


def presence(seed=5, dur=7.0):
    """Something large, somewhere in the same building: a slow irregular swell
    below the pitch of a voice. Every monster carries one, so the room tells you
    it is not alone before anything walks into the light."""
    rate = LOW_RATE
    b = buf(dur, rate)
    for k in range(3):
        sw = buf(2.2, rate)
        sine(sw, rate, 34.0 + k * 1.7, 0.8)
        sine(sw, rate, 51.0 + k * 2.3, 0.2)
        env_ad(sw, rate, 0.7, 1.5, 1.6)
        off = int(k * (dur / 3.0) * rate)
        for i in range(len(sw)):
            if off + i < len(b):
                b[off + i] += sw[i]
    rumble = buf(dur, rate)
    noise(rumble, rate, 0.5, random.Random(seed), lowpass=0.03)
    lowpass(rumble, rate, 120.0)
    mix(b, rumble, 0.6)
    return loopify(b, rate, 1.2), rate


def creak(seed=31):
    """A joist or a pipe taking the building's weight. Short, wooden, unmusical."""
    rate = RATE
    dur = 1.2
    b = buf(dur, rate)
    noise(b, rate, 0.6, random.Random(seed), lowpass=0.12)
    band = buf(dur, rate)
    f = 140.0 + (seed % 5) * 22.0
    for i in range(len(band)):
        t = i / rate
        band[i] += 0.35 * math.sin(2 * math.pi * f * t)
        band[i] *= 0.4 + 0.6 * max(0.0, math.sin(2 * math.pi * (1.1 + 0.3 * (seed % 3)) * t))
    mix(b, band, 0.7)
    env_ar(b, rate, 0.25, 0.5)
    return b, rate


def metal_settle(seed=41):
    """Distant metal cooling and shifting: inharmonic partials, long decay."""
    rate = RATE
    dur = 1.8
    b = buf(dur, rate)
    rng = random.Random(seed)
    for f, a, d in ((233.0, 0.5, 1.5), (411.0, 0.3, 1.1), (598.0, 0.18, 0.8), (947.0, 0.1, 0.5)):
        part = buf(dur, rate)
        sine(part, rate, f * (1.0 + 0.01 * (seed % 4)), a)
        env_ad(part, rate, 0.004, d, 2.6)
        mix(b, part, 1.0)
    thud = buf(0.25, rate)
    sine(thud, rate, 61.0, 0.6)
    env_ad(thud, rate, 0.002, 0.22, 2.0)
    mix(b, thud, 0.8)
    hiss = buf(0.4, rate)
    noise(hiss, rate, 0.25, rng, lowpass=0.7)
    env_ad(hiss, rate, 0.01, 0.35, 3.0)
    mix(b, hiss, 0.3)
    return b, rate


def drip(seed=51):
    """One drop, somewhere with a hard floor and a lot of ceiling."""
    rate = RATE
    dur = 0.5
    b = buf(dur, rate)
    drop = buf(0.12, rate)
    f = 900.0 + (seed % 4) * 180.0
    for i in range(len(drop)):
        t = i / rate
        drop[i] += 0.6 * math.sin(2 * math.pi * f * t * (1.0 - 2.2 * t))
    env_ad(drop, rate, 0.001, 0.09, 3.0)
    mix(b, drop, 0.9)
    splash = buf(0.2, rate)
    noise(splash, rate, 0.35, random.Random(seed), lowpass=0.5)
    highpass(splash, rate, 1600.0)
    env_ad(splash, rate, 0.002, 0.16, 2.5)
    mix(b, splash, 0.5)
    return b, rate


def floor_step(seed, kind):
    """A boot on a floor that is not the same floor as the last room.

    `kind` is one of metal, water, wood, stone. Each one starts from the game's
    own step and adds the part of the surface you hear: the ring of a plate, the
    splash, the hollow knock, the grit of stone.
    """
    b, rate = step(seed)
    dur = len(b) / rate
    rng = random.Random(seed + 900)
    if kind == "metal":
        ring = buf(dur, rate)
        sine(ring, rate, 1120.0 + (seed % 3) * 90.0, 0.3)
        sine(ring, rate, 1730.0 + (seed % 4) * 120.0, 0.16)
        env_ad(ring, rate, 0.001, dur * 0.85, 3.2)
        mix(b, ring, 0.85)
        plate = buf(0.09, rate)
        noise(plate, rate, 0.5, rng, lowpass=0.9)
        highpass(plate, rate, 1400.0)
        env_ad(plate, rate, 0.001, 0.08, 3.0)
        mix(b, plate, 0.35)
    elif kind == "water":
        splash = buf(dur, rate)
        noise(splash, rate, 0.9, rng, lowpass=0.55)
        highpass(splash, rate, 700.0)
        env_ad(splash, rate, 0.004, dur * 0.8, 1.8)
        mix(b, splash, 0.9)
    elif kind == "wood":
        lowpass(b, rate, 1800.0)
        knock = buf(dur, rate)
        sine(knock, rate, 168.0, 0.55)
        sine(knock, rate, 252.0, 0.2)
        env_ad(knock, rate, 0.002, dur * 0.6, 2.4)
        mix(b, knock, 0.7)
    elif kind == "stone":
        grit = buf(dur, rate)
        noise(grit, rate, 0.7, rng, lowpass=0.8)
        lowpass(grit, rate, 3400.0)
        highpass(grit, rate, 900.0)
        env_ad(grit, rate, 0.002, dur * 0.5, 3.4)
        mix(b, grit, 0.6)
    return b, rate


def build():
    out = []
    amb = os.path.join(AUDIO, "ambient")
    sfx = os.path.join(AUDIO, "sfx")
    for name, fn in (("drone", drone), ("pulse", pulse), ("pad_hum", pad_hum)):
        s, r = fn()
        out.append(write_wav(os.path.join(amb, name + ".wav"), s, r, 0.8))
    for i in range(1, 7):
        s, r = step(100 + i)
        out.append(write_wav(os.path.join(sfx, "step_%d.wav" % i), s, r, 0.8))
    for i in range(1, 5):
        s, r = step(200 + i, heavy=True)
        out.append(write_wav(os.path.join(sfx, "step_carry_%d.wav" % i), s, r, 0.85))
    for i in range(1, 4):
        s, r = step(300 + i, buddy=True)
        out.append(write_wav(os.path.join(sfx, "step_buddy_%d.wav" % i), s, r, 0.7))
    for name, fn in (("grab_light", lambda: grab(False)), ("grab_heavy", lambda: grab(True)),
                     ("drop_light", lambda: drop(False)), ("drop_heavy", lambda: drop(True))):
        s, r = fn()
        out.append(write_wav(os.path.join(sfx, name + ".wav"), s, r, 0.85))
    for tier, name in enumerate(("deposit_low", "deposit_mid", "deposit_high", "deposit_huge")):
        s, r = deposit(tier)
        out.append(write_wav(os.path.join(sfx, name + ".wav"), s, r, 0.85))
    for name, first in (("heart_1", True), ("heart_2", False)):
        s, r = heart(first)
        out.append(write_wav(os.path.join(sfx, name + ".wav"), s, r, 0.9))
    for i in (1, 2, 3):
        s, r = breath(i)
        out.append(write_wav(os.path.join(sfx, "breath_%d.wav" % i), s, r, 0.75))
    for i in (1, 2):
        s, r = growl(i)
        out.append(write_wav(os.path.join(sfx, "growl_%d.wav" % i), s, r, 0.85))
    for name, fn in (("listener_click", listener_click), ("brute_stomp", brute_stomp),
                     ("brute_snort", brute_snort), ("brute_charge", brute_charge),
                     ("swarm_skitter", swarm_skitter), ("swarm_chitter", swarm_chitter),
                     ("mimic_hum", mimic_hum), ("mimic_call", mimic_call)):
        s, r = fn()
        out.append(write_wav(os.path.join(sfx, name + ".wav"), s, r, 0.8))
    for name, fn in (("tone_hum", tone_hum), ("tone_air", tone_air), ("tone_water", tone_water),
                     ("presence", presence)):
        s, r = fn()
        out.append(write_wav(os.path.join(amb, name + ".wav"), s, r, 0.7))
    for i in (1, 2, 3):
        s, r = creak(30 + i)
        out.append(write_wav(os.path.join(sfx, "creak_%d.wav" % i), s, r, 0.6))
    for i in (1, 2):
        s, r = metal_settle(40 + i)
        out.append(write_wav(os.path.join(sfx, "metal_settle_%d.wav" % i), s, r, 0.55))
        s, r = drip(50 + i)
        out.append(write_wav(os.path.join(sfx, "drip_%d.wav" % i), s, r, 0.6))
    for kind in ("metal", "water", "wood", "stone"):
        for i in (1, 2, 3):
            s, r = floor_step(400 + i, kind)
            out.append(write_wav(os.path.join(sfx, "step_%s_%d.wav" % (kind, i)), s, r, 0.8))
    for name, fn in (("sting_start", sting_start), ("sting_success", sting_success),
                     ("sting_fail", sting_fail), ("sting_final_minute", sting_final_minute),
                     ("ui_hover", ui_hover),
                     ("ui_click", ui_click), ("ui_select", ui_select), ("ui_open", ui_open)):
        s, r = fn()
        out.append(write_wav(os.path.join(sfx, name + ".wav"), s, r, 0.85))
    return out


def main():
    rows = build()
    total = sum(r["bytes"] for r in rows)
    print("%-38s %7s %8s %8s" % ("file", "sec", "KB", "rms dB"))
    for r in rows:
        print("%-38s %7.2f %8.1f %8.1f" % (os.path.relpath(r["path"], ROOT), r["seconds"],
                                           r["bytes"] / 1024.0, r["rms_db"]))
    print("total: %d files, %.2f MB" % (len(rows), total / 1048576.0))


if __name__ == "__main__":
    main()
