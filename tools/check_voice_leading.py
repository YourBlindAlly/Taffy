import sys
sys.argv=['x']
exec(open(__import__("os").path.join(__import__("os").path.dirname(__file__), "check_accomp.py")).read().split("names = [")[0])

def bass_near(root, frm):
    p = root % 12
    cands = [c for c in (p-12, p, p+12) if -8 <= c <= 8]
    return min(cands, key=lambda c: (abs(c-frm), abs(c)))

def voicing_new(scale, sector, ring, abass, aup):
    minor = SCALES[scale][2] == 3
    tg = target(sector, minor)
    if ring == 0 or tg is None:
        root, upper = tones((0, False), 1, scale)
        b = bass_near(root, abass)
        return [b] + nearest(upper, aup, b + 2, b + 18)
    prev = aup; b = abass; res = [abass] + aup
    for r in range(1, min(ring, 4) + 1):
        root, upper = tones(tg, r, scale)
        b = bass_near(root, b)
        prev = nearest(upper, prev, b + 2, b + 16)
        res = [b] + prev
    return res

def run(seq, scale="ionian"):
    # seq: list of (sector, ring). Old = always from the tonic; new = from what is sounding.
    home = [0] + [degree_pitch(2, scale), degree_pitch(4, scale), 12]
    cur_old = home; cur_new = home
    tot_old = tot_new = 0; big_old = big_new = 0
    for sec, ring in seq:
        o = voicing(scale, sec, ring)
        n = voicing_new(scale, sec, ring, cur_new[0], cur_new[1:])
        mo = [abs(a - b) for a, b in zip(cur_old, o)]; mn = [abs(a - b) for a, b in zip(cur_new, n)]
        tot_old += sum(mo); tot_new += sum(mn); big_old = max(big_old, max(mo)); big_new = max(big_new, max(mn))
        cur_old, cur_new = o, n
        print("sector %d ring %d  old %-22s new %-22s  moves old %s new %s" % (sec, ring, name_chord([48+x for x in o]), name_chord([48+x for x in n]), mo, mn))
    print("TOTAL semitones moved: old", tot_old, "new", tot_new, "| largest single leap: old", big_old, "new", big_new)

# I -> IV -> V -> vi -> IV -> I (sectors: IV=4, V=0, vi=2), then a slower walk with 7ths, in C major
run([(4,1),(0,1),(2,1),(4,1),(0,0),(0,1),(4,1),(0,0)])
print()
run([(4,1),(4,2),(0,1),(0,2),(2,1),(3,1),(0,1),(0,0)], "aeolian")

print("\n=== joint bass + upper choice ===")
def nearest_cost(upper, prev, lo, hi):
    best, bc = None, 10**9
    for a in choices(upper[0], lo, hi):
        for b in choices(upper[1], lo, hi):
            for c in choices(upper[2], lo, hi):
                if len({a, b, c}) < 3: continue
                s = sorted([a, b, c])
                cost = sum(abs(s[i] - prev[i]) for i in range(3))
                if cost * 10 + (s[2]-s[0]) < bc: bc, best = cost * 10 + (s[2]-s[0]), (s, cost)
    return best

def voicing_joint(scale, sector, ring, abass, aup):
    minor = SCALES[scale][2] == 3
    tg = target(sector, minor)
    if ring == 0 or tg is None:
        steps = [((0, False), 1)]
    else:
        steps = [(tg, r) for r in range(1, min(ring, 4) + 1)]
    bprev, prev = abass, aup
    res = [abass] + aup
    for tgt, r in steps:
        root, upper = tones(tgt, r, scale)
        p = root % 12
        best = None
        for b in (p - 12, p, p + 12):
            if not -10 <= b <= 8: continue
            got = nearest_cost(upper, prev, b + 3, b + 22)
            if got is None: continue
            s, cost = got
            tot = cost + 0.6 * abs(b - bprev)
            if best is None or tot < best[0]: best = (tot, b, s)
        _, bprev, prev = best
        res = [bprev] + prev
    return res

def run2(seq, scale="ionian"):
    home = [0] + [degree_pitch(2, scale), degree_pitch(4, scale), 12]
    cur = home; tot = 0; big = 0
    for sec, ring in seq:
        n = voicing_joint(scale, sec, ring, cur[0], cur[1:])
        mv = [abs(a - b) for a, b in zip(cur, n)]
        tot += sum(mv); big = max(big, max(mv))
        print("sector %d ring %d  %-8s %s  moves %s" % (sec, ring, name_chord([48+x for x in n]), n, mv))
        cur = n
    print("TOTAL semitones moved:", tot, "| largest single leap:", big)
run2([(4,1),(0,1),(2,1),(4,1),(0,0),(0,1),(4,1),(0,0)])
print()
run2([(4,1),(4,2),(0,1),(0,2),(2,1),(3,1),(0,1),(0,0)], "aeolian")
