NOTE = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
SCALES = {
    "ionian": [0, 2, 4, 5, 7, 9, 11], "dorian": [0, 2, 3, 5, 7, 9, 10],
    "phrygian": [0, 1, 3, 5, 7, 8, 10], "lydian": [0, 2, 4, 6, 7, 9, 11],
    "mixolydian": [0, 2, 4, 5, 7, 9, 10], "aeolian": [0, 2, 3, 5, 7, 8, 10],
}
TEMPLATES = [
    ("", [0, 4, 7]), ("m", [0, 3, 7]), ("dim", [0, 3, 6]), ("aug", [0, 4, 8]),
    ("sus2", [0, 2, 7]), ("sus4", [0, 5, 7]), ("5", [0, 7]), ("7", [0, 4, 7, 10]),
    ("maj7", [0, 4, 7, 11]), ("m7", [0, 3, 7, 10]), ("m7b5", [0, 3, 6, 10]),
    ("dim7", [0, 3, 6, 9]), ("6", [0, 4, 7, 9]), ("m6", [0, 3, 7, 9]),
    ("add9", [0, 2, 4, 7]), ("madd9", [0, 2, 3, 7]), ("7sus4", [0, 5, 7, 10]),
    ("7b5", [0, 4, 6, 10]), ("maj7b5", [0, 4, 6, 11]),
]


def name_chord(pitches):
    pcs = {p % 12 for p in pitches}
    bass = min(pitches) % 12
    best = None
    for idx, (suffix, iv) in enumerate(TEMPLATES):
        for r in pcs:
            if {(i + r) % 12 for i in iv} == pcs:
                score = (1000 if r == bass else 0) + len(TEMPLATES) - idx
                if best is None or score > best[0]:
                    best = (score, r, suffix)
    if not best:
        return "cluster " + " ".join(NOTE[p] for p in sorted(pcs))
    _, r, suffix = best
    return NOTE[r] + suffix + ("/" + NOTE[bass] if r != bass else "")


def degree_pitch(d, scale):
    octv, idx = divmod(d, 7)
    return SCALES[scale][idx] + 12 * octv


def target(sector, minor):
    if sector == 0: return (4, False)
    if sector == 1: return (6 if minor else 2, False)
    if sector == 2: return (2 if minor else 5, False)
    if sector == 3: return (5 if minor else 1, False)
    if sector == 4: return (3, False)
    if sector == 6: return (4, True)
    return None


def tones(t, ring, scale):
    d, dom = t
    if dom:
        r = degree_pitch(4, scale)
        return r, {1: [r + 4, r + 7, r + 10], 2: [r + 4, r + 10, r + 14], 3: [r + 4, r + 10, r + 21]}.get(ring, [r + 4, r + 10, r + 13])
    r = degree_pitch(d, scale)
    th, fi, se, ni, si = [degree_pitch(d + k, scale) for k in (2, 4, 6, 8, 5)]
    return r, {1: [th, fi, r], 2: [th, fi, se], 3: [th, se, ni]}.get(ring, [th, fi, si])


def choices(tone, lo, hi):
    out = []
    p = tone % 12
    while p < lo: p += 12
    while p <= hi:
        out.append(p); p += 12
    return out


def nearest(upper, prev, lo, hi):
    best, bc = prev, 10**9
    for a in choices(upper[0], lo, hi):
        for b in choices(upper[1], lo, hi):
            for c in choices(upper[2], lo, hi):
                if len({a, b, c}) < 3: continue
                s = sorted([a, b, c])
                cost = sum(abs(s[i] - prev[i]) for i in range(3)) * 10 + (s[2] - s[0])
                if cost < bc: bc, best = cost, s
    return best


def voicing(scale, sector, ring):
    minor = SCALES[scale][2] == 3
    home = [0, degree_pitch(2, scale), degree_pitch(4, scale), 12]
    tg = target(sector, minor)
    if ring == 0 or tg is None: return home
    prev = home[1:]
    res = home
    for r in range(1, min(ring, 4) + 1):
        root, upper = tones(tg, r, scale)
        p = root % 12
        bass = p - 12 if p > 6 else p
        lo = bass + 2
        prev = nearest(upper, prev, lo, lo + 16)
        res = [bass] + prev
    return res


names = ["E  V     ", "NE iii   ", "N  vi    ", "NW ii    ", "W  IV    ", "SW empty ", "S  V7    ", "SE empty "]
for scale in ("ionian", "aeolian", "mixolydian", "dorian"):
    print("\n==", scale, "on C ==")
    for sec in range(8):
        row = []
        for ring in range(0, 5):
            v = voicing(scale, sec, ring)
            row.append("%-8s %s" % (name_chord([48 + x for x in v]), v))
        print(names[sec], " | ".join(row[:5]))
