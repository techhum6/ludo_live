# Synthesises all game sounds (original, no samples) as 16-bit mono WAV.
#   python make_sounds.py <out_dir>            -> sound effects
#   python make_sounds.py <out_dir> --music    -> also regenerate the music loop
import math, random, struct, sys, wave, os
OUT = sys.argv[1]
SR = 44100
random.seed(7)
TAU = 2 * math.pi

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

def fade_tail(buf, n=400):
    n = min(n, len(buf))
    for i in range(n): buf[-1 - i] *= i / n
    return buf

# ---------- building blocks ----------

def tone(freq, dur, decay=6.0, harm=(1, .3, .12), attack=.004, vib=0.0, freq_end=None):
    n = int(dur * SR); out = []; ph = 0.0
    for i in range(n):
        t = i / SR
        f = freq if freq_end is None else freq + (freq_end - freq) * (i / n)
        if vib: f *= 1 + 0.012 * math.sin(TAU * vib * t)
        ph += TAU * f / SR
        env = min(1, t / attack) * math.exp(-decay * t)
        out.append(env * sum(a * math.sin(ph * (k + 1)) for k, a in enumerate(harm)))
    return fade_tail(out, 200)

def tri(freq, dur, decay=3.0):
    n = int(dur * SR); out = []
    for i in range(n):
        t = i / SR; x = (t * freq) % 1.0
        out.append((4 * abs(x - .5) - 1) * min(1, t / .01) * math.exp(-decay * t))
    return fade_tail(out, 300)

def bell(freq, dur, decay=3.0, ratio=3.5, index=3.0, attack=.002):
    """FM bell / chime."""
    n = int(dur * SR); out = []
    for i in range(n):
        t = i / SR
        env = min(1, t / attack) * math.exp(-decay * t)
        idx = index * math.exp(-decay * 1.6 * t)
        out.append(env * math.sin(TAU * freq * t + idx * math.sin(TAU * freq * ratio * t)))
    return fade_tail(out, 300)

def marimba(freq, dur=.35, decay=11.0):
    n = int(dur * SR); out = []
    for i in range(n):
        t = i / SR
        a = min(1, t / .0015)
        out.append(a * (math.exp(-decay * t) * math.sin(TAU * freq * t)
                        + .35 * math.exp(-decay * 3.2 * t) * math.sin(TAU * freq * 3.93 * t)
                        + .12 * math.exp(-decay * 6 * t) * math.sin(TAU * freq * 9.2 * t)))
    return fade_tail(out, 200)

def brass(freq, dur, vol_attack=.03, release=.12, bright=.62, vib=5.0):
    """Additive brass-like tone: brightness opens with the attack."""
    n = int(dur * SR); out = []; ph = 0.0
    rel_n = int(release * SR)
    for i in range(n):
        t = i / SR
        f = freq * (1 + 0.006 * math.sin(TAU * vib * t) * min(1, t / .25))
        ph += TAU * f / SR
        a = min(1, t / vol_attack)
        if i > n - rel_n: a *= (n - i) / rel_n
        b = bright * (0.55 + 0.45 * a)
        s = 0.0; amp = 1.0
        for k in range(1, 11):
            s += amp / k * math.sin(ph * k); amp *= b
        out.append(a * s)
    return out

def noise(dur, decay=60.0, lp=0.5):
    n = int(dur * SR); out = []; y = 0.0
    for i in range(n):
        y += lp * (random.uniform(-1, 1) - y)
        out.append(y * math.exp(-decay * i / SR))
    return out

def resonate(x, freq, q=0.995):
    """Two-pole resonator (band-pass ring) on signal x."""
    w = TAU * freq / SR; c = 2 * q * math.cos(w); q2 = q * q
    y1 = y2 = 0.0; out = []
    for v in x:
        y = v * (1 - q) + c * y1 - q2 * y2
        out.append(y); y2, y1 = y1, y
    return out

def impulse_noise(ms):
    n = int(ms / 1000 * SR)
    return [random.uniform(-1, 1) * (1 - i / n) for i in range(n)]

def pad(x, sec):
    return x + [0.0] * int(sec * SR)

def clack(freq, body, vol=1.0):
    """Hard little impact: resonant click + woody body."""
    hit = resonate(pad(impulse_noise(3), .08), freq, .993)
    m = max(1e-9, max(abs(v) for v in hit))
    b = tone(body, .07, decay=60, harm=(1, .2))
    out = [h / m * .8 for h in hit]
    for i, v in enumerate(b): out[i] += v * .5
    return [v * vol for v in out]

def sweep_noise(dur, f0, f1, q=0.97):
    n = int(dur * SR); out = []; y1 = y2 = 0.0
    for i in range(n):
        f = f0 * (f1 / f0) ** (i / n)
        w = TAU * f / SR; c = 2 * q * math.cos(w)
        y = random.uniform(-1, 1) * (1 - q) + c * y1 - q * q * y2
        y2, y1 = y1, y
        out.append(y)
    return out

def envelope(x, attack, decay):
    return [v * min(1, (i / SR) / attack) * math.exp(-decay * i / SR) for i, v in enumerate(x)]

def norm(x, peak=1.0):
    m = max(1e-9, max(abs(v) for v in x))
    return [v / m * peak for v in x]

# ---------- effects ----------

def ui_pop(dur=.085):
    """Clean UI 'pop': a rounded tone that glides up fast, plus a tiny crisp tick."""
    n = int(dur * SR); out = []; ph = 0.0
    for i in range(n):
        t = i / SR
        f = 560 + 440 * (1 - math.exp(-t / .006))          # 560 -> ~1000 Hz in a few ms
        ph += TAU * f / SR
        env = min(1, t / .0012) * math.exp(-58 * t)
        out.append(env * (math.sin(ph) + .12 * math.sin(2 * ph)))
    # gentle low-pass to keep it soft
    y = 0.0
    for i in range(n):
        y += .55 * (out[i] - y); out[i] = y
    return fade_tail(out, 300)

# The old click used 66 random numbers here; keep drawing them so every sound
# generated after this point (e.g. the dice) stays exactly the same.
for _ in range(int(.0015 * SR)): random.uniform(-1, 1)

# ---------- physically modelled impacts (dice & pawns on a wooden board) ----------

def impact(modes, energy=1.0, click=0.5, dur=0.25, jitter=0.03, softness=0.0004):
    """One hit: a burst of broadband 'click' plus a sum of damped resonant modes.
    modes = [(freq, decay_per_sec, amp), ...]"""
    n = int(dur * SR)
    out = [0.0] * n
    for f, d, a in modes:
        f *= 1 + random.uniform(-jitter, jitter)
        ph = random.uniform(0, TAU)
        w = TAU * f / SR
        for i in range(n):
            t = i / SR
            env = math.exp(-d * t) * (1 - math.exp(-t / softness))
            if env < 1e-4 and t > .01: break
            out[i] += a * energy * env * math.sin(w * i + ph)
    # contact click: very short bright noise
    cn = int(.0012 * SR); prev = 0.0
    for i in range(cn):
        v = random.uniform(-1, 1); hp = v - prev; prev = v
        out[i] += hp * click * energy * (1 - i / cn) ** 2
    return out

def room(x, wet=0.16):
    """Small-room reverb: early reflections + a short Schroeder tail."""
    y = list(x) + [0.0] * int(.35 * SR)
    for ms, g in [(6.1, .32), (9.7, .26), (14.3, .2), (19.9, .15), (27.1, .1)]:
        k = int(ms / 1000 * SR)
        for i in range(len(x)): y[i + k] += x[i] * g * wet * 2.2
    tail = [0.0] * len(y)
    for dl, g in [(1116, .74), (1188, .72), (1277, .7), (1356, .68)]:
        buf = [0.0] * dl; idx = 0; lp = 0.0
        for i in range(len(y)):
            o = buf[idx]; lp = o * .6 + lp * .4
            buf[idx] = (x[i] if i < len(x) else 0.0) + lp * g
            idx = (idx + 1) % dl
            tail[i] += o * .25
    for i in range(len(y)): y[i] += tail[i] * wet
    return y

# plastic dice + wooden board resonances
DICE = [(2350, 75, 1.0), (3820, 95, .7), (5480, 130, .5), (7700, 170, .32), (10200, 220, .18)]
BOARD = [(165, 28, .55), (330, 36, .45), (590, 48, .35), (1020, 70, .25), (1550, 90, .15)]

def dice_hit(e, hard=1.0):
    return impact(DICE + [(f, d, a * .9) for f, d, a in BOARD], energy=e, click=.9 * hard, dur=.22)

# Dice roll: thrown onto the board, bounces, tumbles over its edges, settles
b = blank(.75)
seq = [(.000, 1.0), (.095, .72), (.165, .55), (.215, .46)]
t, e = .245, .40
while t < .52:                      # tumbling: quick edge-over clicks
    seq.append((t, e)); t += random.uniform(.026, .04); e *= .86
seq += [(.555, .22), (.585, .12), (.6, .06)]   # final wobble and settle
for t0, en in seq:
    add(b, t0 + random.uniform(-.003, .003), dice_hit(en, hard=1.0 if en > .3 else .7))
# faint rolling scrape between hits
sc = norm(envelope(noise(.36, decay=0, lp=.35), .05, 4), .05)
add(b, .22, sc)
save('dice.wav', room(b, .14), peak=.85)

# Pawn step "chap": a plastic piece hopping onto the next square
# Short, bright and hard: mostly the plastic ringing, very little board boom.
PAWN = [(2250, 120, 1.0), (3700, 150, .75), (5300, 190, .55), (7600, 240, .35), (9800, 300, .2)]
KNOCK = [(480, 70, .35), (950, 95, .3)]
b = impact(PAWN + KNOCK, energy=1.0, click=1.7, dur=.1, jitter=0, softness=.00015)
add(b, .007, impact(PAWN, energy=.18, click=.5, dur=.05, jitter=.02, softness=.00015))   # tiny second contact
save('step.wav', room(b, .05)[:int(.16 * SR)], peak=.8)

# Capture: whoosh, punch, cartoon fall
b = blank(1.0)
add(b, 0, norm(envelope(sweep_noise(.32, 500, 4000), .2, 3)), .5)
add(b, .26, tone(190, .5, decay=7, harm=(1, .4, .15), freq_end=55), 1.0)
add(b, .26, noise(.18, decay=25, lp=.3), .7)
for i, n in enumerate([79, 75, 72, 67]):
    add(b, .34 + i * .09, bell(midi(n), .35, decay=6, ratio=2.0, index=1.2), .35)
save('capture.wav', b, peak=.85)

# Pawn reaches home: magical chime run with sparkles
b = blank(1.6)
for i, n in enumerate([72, 76, 79, 84, 88, 91]):
    add(b, i * .055, bell(midi(n), 1.0, decay=3.5, ratio=3.5, index=2.2), .55)
for n in [72, 76, 79]:
    add(b, .3, tone(midi(n), 1.2, decay=2.2, harm=(1, .25, .1), attack=.08), .22)
for k in range(22):
    tt = .15 + k * .045 + random.uniform(0, .03)
    add(b, tt, tone(random.uniform(3200, 7000), .09, decay=40, harm=(1,)), .2 * (1 - k / 26))
save('home.wav', b, peak=.85)

# Win: brass fanfare + timpani + cymbal + bells
b = blank(3.4)
def timp(t0, f=98, v=1.0):
    add(b, t0, tone(f, .9, decay=4.5, harm=(1, .5, .25), freq_end=f * .85), .9 * v)
    add(b, t0, noise(.12, decay=30, lp=.2), .5 * v)
seq = [(67, 0, .13), (72, .15, .13), (76, .30, .13), (79, .45, .32), (76, .80, .12), (79, .95, 1.9)]
for n, t0, d in seq:
    add(b, t0, brass(midi(n), d + .05), .55)
for n in [48, 55, 60, 64]:
    add(b, .95, brass(midi(n), 1.9, vol_attack=.06, bright=.5), .22)
timp(0, 98, .7); timp(.45, 98, .8); timp(.95, 73, 1.0)
cym = [v for v in envelope([random.uniform(-1, 1) for _ in range(int(1.8 * SR))], .005, 2.2)]
hp = []; prev = 0.0
for v in cym:
    hp.append(v - prev); prev = v
add(b, .95, hp, .35)
for i, n in enumerate([84, 88, 91, 96, 91, 96, 100]):
    add(b, 1.0 + i * .1, bell(midi(n), .8, decay=4, ratio=3.5, index=2), .2)
save('win.wav', b, peak=.9)

# Firework: boom then crackling sparks
b = blank(2.2)
add(b, 0, norm(envelope(noise(1.0, decay=0, lp=.08), .004, 5.5)), .9)
add(b, 0, tone(58, .9, decay=5, harm=(1, .3), freq_end=40), .8)
add(b, 0, norm(envelope(noise(.3, decay=0, lp=.6), .002, 18)), .35)
tt = .12
while tt < 1.9:
    k = (tt - .12) / 1.8
    add(b, tt, norm(resonate(pad(impulse_noise(random.uniform(1, 3)), .01), random.uniform(2500, 7000), .9)),
        random.uniform(.25, .55) * (1 - k) ** 1.5)
    tt += random.uniform(.008, .03) + k * .05
save('firework.wav', b, peak=.85)

# Your turn: two gentle chimes
b = blank(.9)
add(b, 0, bell(midi(79), .7, decay=5, ratio=2.0, index=1.5), .8)
add(b, .13, bell(midi(84), .75, decay=4.5, ratio=2.0, index=1.5), .8)
save('turn.wav', b, peak=.6)

# Rolled a six: bright sparkle run
b = blank(.7)
for i, n in enumerate([84, 88, 91, 96]):
    add(b, i * .05, bell(midi(n), .45, decay=7, ratio=3.5, index=2), .7)
save('six.wav', b, peak=.65)

# Snakes & Ladders
b = blank(1.0)
for i, n in enumerate([60, 62, 64, 65, 67, 69, 71, 72, 74, 76]):
    add(b, i * .06, marimba(midi(n), .3, decay=12), .7)
save('ladder.wav', b)
b = tone(760, .85, decay=2.5, harm=(1, .35, .2), freq_end=140, vib=9); add(b, 0, noise(.6, decay=4, lp=.15), .35)
save('snake.wav', b)

# UI button: clean pop + tiny tick
b = ui_pop()
add(b, 0, impact([(3300, 260, .5), (5200, 340, .3)], energy=.22, click=.25, dur=.03, jitter=0, softness=.00012))
save('click.wav', b, peak=.6)

# ---- background music loop (I-V-vi-IV, 8 bars) ----
if '--music' in sys.argv:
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
    m = m[:int(length * SR)]
    for i in range(400): m[-1 - i] *= i / 400
    save('music.wav', m, peak=.7)
print('ok', sorted(os.listdir(OUT)))
