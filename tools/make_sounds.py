# Synthesises all game sounds (original, no samples) as 16-bit mono WAV.
import math, random, struct, sys, wave, os
OUT = sys.argv[1]
SR = 22050
random.seed(7)

def midi(n): return 440.0 * 2 ** ((n - 69) / 12)

def save(name, buf, peak=0.85):
    m = max(1e-9, max(abs(x) for x in buf))
    g = peak / m
    with wave.open(os.path.join(OUT, name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1, min(1, x * g)) * 32767)) for x in buf))

def blank(sec): return [0.0] * int(sec * SR)

def add(buf, start, samples, vol=1.0):
    i0 = int(start * SR)
    need = i0 + len(samples)
    if need > len(buf): buf.extend([0.0] * (need - len(buf)))
    for i, s in enumerate(samples): buf[i0 + i] += s * vol

def tone(freq, dur, decay=6.0, harm=(1, .3, .12), attack=.004, vib=0.0, freq_end=None):
    n = int(dur * SR); out = []; ph = 0.0
    for i in range(n):
        t = i / SR
        f = freq if freq_end is None else freq + (freq_end - freq) * (i / n)
        if vib: f *= 1 + 0.012 * math.sin(2 * math.pi * vib * t)
        ph += 2 * math.pi * f / SR
        env = min(1, t / attack) * math.exp(-decay * t)
        if i > n - 200: env *= (n - i) / 200
        out.append(env * sum(a * math.sin(ph * (k + 1)) for k, a in enumerate(harm)))
    return out

def tri(freq, dur, decay=3.0):
    n = int(dur * SR); out = []
    for i in range(n):
        t = i / SR; x = (t * freq) % 1.0
        v = 4 * abs(x - .5) - 1
        env = min(1, t / .01) * math.exp(-decay * t)
        if i > n - 300: env *= (n - i) / 300
        out.append(v * env)
    return out

def noise(dur, decay=60.0, lp=0.5):
    n = int(dur * SR); out = []; y = 0.0
    for i in range(n):
        y += lp * (random.uniform(-1, 1) - y)
        out.append(y * math.exp(-decay * i / SR))
    return out

# ---- effects ----
save('click.wav', tone(1100, .07, decay=45, freq_end=800, harm=(1, .2)))
b = blank(.6)
for k in range(8):
    t = .02 + k * .065 + random.uniform(-.015, .015)
    add(b, t, noise(.03, decay=140, lp=.7), .7)
    add(b, t, tone(random.uniform(1400, 3200), .04, decay=110, harm=(1,)), .35)
save('dice.wav', b)
b = tone(820, .09, decay=55, harm=(1, .25, .05)); add(b, 0, noise(.02, decay=250, lp=.6), .25)
save('step.wav', b, peak=.7)
b = tone(900, .45, decay=5, harm=(1, .5, .3, .2), freq_end=110); add(b, 0, noise(.25, decay=12, lp=.25), .5)
save('capture.wav', b)
b = blank(.6)
for i, n in enumerate([72, 76, 79, 84]): add(b, i * .09, tone(midi(n), .3, decay=9), .8)
save('home.wav', b)
b = blank(1.9)
for i, n in enumerate([67, 72, 76, 79]): add(b, i * .13, tone(midi(n), .25, decay=8, harm=(1, .45, .25, .1)), .8)
for n in [72, 76, 79, 84]: add(b, .55, tone(midi(n), 1.3, decay=2.2, harm=(1, .4, .2, .1), vib=5), .45)
add(b, .55, tri(midi(48), 1.2, decay=2.5), .5)
save('win.wav', b)
b = blank(.6); add(b, 0, tone(midi(79), .45, decay=7, harm=(1, .1, .3)), .8); add(b, .12, tone(midi(84), .45, decay=6, harm=(1, .1, .3)), .8)
save('turn.wav', b, peak=.6)
b = blank(.4)
for i, n in enumerate([84, 88, 91, 96]): add(b, i * .055, tone(midi(n), .18, decay=14, harm=(1, .2)), .7)
save('six.wav', b, peak=.6)
b = blank(.9)
for i, n in enumerate([60, 62, 64, 65, 67, 69, 71, 72, 74, 76]): add(b, i * .06, tone(midi(n), .2, decay=12, harm=(1, .3, .1)), .7)
save('ladder.wav', b)
b = tone(760, .85, decay=2.5, harm=(1, .35, .2), freq_end=140, vib=9); add(b, 0, noise(.6, decay=4, lp=.15), .35)
save('snake.wav', b)

# ---- background music loop (I-V-vi-IV, 8 bars) ----
bpm = 112; beat = 60 / bpm; bar = beat * 4; e = beat / 2
chords = [[60, 64, 67], [59, 62, 67], [57, 60, 64], [57, 60, 65]] * 2
roots = [48, 43, 45, 41] * 2
mel = [
    [72, None, 76, 79, 76, None, 74, 72], [74, None, 71, 74, 79, None, 74, None],
    [76, None, 72, 76, 81, 79, 76, None], [77, 76, 74, 72, 74, None, None, None],
    [72, 72, 76, 79, 84, None, 79, None], [83, None, 79, 74, 79, None, 74, 71],
    [72, None, 76, 81, 79, 76, 74, 72], [74, None, 72, None, 72, None, None, None],
]
length = bar * 8
m = [0.0] * int(length * SR)
for bi in range(8):
    t0 = bi * bar
    for k in (0, 2):
        add(m, t0 + k * beat, tri(midi(roots[bi]), beat * 1.6, decay=2.5), .32)
    for k in range(8):
        n = chords[bi][[0, 1, 2, 1][k % 4]]
        add(m, t0 + k * e, tone(midi(n), e * 1.5, decay=7, harm=(1, .15)), .10)
        add(m, t0 + k * e + e / 2, noise(.03, decay=160, lp=.9), .03)
        note = mel[bi][k]
        if note: add(m, t0 + k * e, tone(midi(note), e * 2.2, decay=4.5, harm=(1, .35, .12, .05)), .30)
m = m[:int(length * SR)]  # trim tails so the loop is seamless
for i in range(400): m[-1 - i] *= i / 400
save('music.wav', m, peak=.7)
print('ok', sorted(os.listdir(OUT)))
