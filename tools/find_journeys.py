"""Searches for the extra rings of Chord journeys.

Starting from the state after ring 4 of each existing path it finds the shortest run of single-voice moves
that reaches a target chord (root position, bass on the root), preferring steps that are recognised chords.
Prints the steps in the [voice, delta] form used by PathTables.
Run with: python -I tools/find_journeys.py
"""
import heapq
import re
import ast
from pathlib import Path

SRC = Path(__file__).resolve().parent.parent / "Taffy" / "Harmony.swift"
text = SRC.read_text()
NOTE = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
TEMPLATES = [
    ("", [0, 4, 7]), ("m", [0, 3, 7]), ("dim", [0, 3, 6]), ("aug", [0, 4, 8]), ("sus2", [0, 2, 7]), ("sus4", [0, 5, 7]),
    ("5", [0, 7]), ("7", [0, 4, 7, 10]), ("maj7", [0, 4, 7, 11]), ("m7", [0, 3, 7, 10]), ("m7b5", [0, 3, 6, 10]),
    ("dim7", [0, 3, 6, 9]), ("6", [0, 4, 7, 9]), ("m6", [0, 3, 7, 9]), ("add9", [0, 2, 4, 7]), ("madd9", [0, 2, 3, 7]),
    ("7sus4", [0, 5, 7, 10]), ("7b5", [0, 4, 6, 10]), ("maj7b5", [0, 4, 6, 11]), ("9", [0, 2, 4, 10]),
    ("maj9", [0, 2, 4, 11]), ("m9", [0, 2, 3, 10]),
]


def table(name):
    m = re.search(r"static let %s: \[\[\[Int\]\]\] = \[(.*?)\n    \]" % name, text, re.S)
    body = re.sub(r"//.*", "", m.group(1))
    return ast.literal_eval("[" + body + "]")


def recognised(v):
    pcs = {p % 12 for p in v}
    for suffix, iv in TEMPLATES:
        for r in pcs:
            if {(i + r) % 12 for i in iv} == pcs:
                return True
    return False


def name(v):
    pcs = {p % 12 for p in v}
    bass = min(v) % 12
    best = None
    for idx, (suffix, iv) in enumerate(TEMPLATES):
        for r in pcs:
            if {(i + r) % 12 for i in iv} == pcs:
                score = (1000 if r == bass else 0) + len(TEMPLATES) - idx
                if best is None or score > best[0]:
                    best = (score, r, suffix)
    if not best:
        return "cluster"
    _, r, suffix = best
    return NOTE[r] + suffix + ("/" + NOTE[bass] if r != bass else "")


def goal(root, quality):
    iv = {"": [0, 4, 7], "m": [0, 3, 7]}[quality]
    want = {(root + i) % 12 for i in iv}

    def test(v):
        return {p % 12 for p in v} == want and v[0] % 12 == root % 12
    return test


def search(start, test, max_steps=4):
    """Dijkstra over single-voice moves. Cost: 1 per move, +1.5 for an unrecognised chord, +0.15 per semitone moved."""
    start = tuple(start)
    best = {start: 0.0}
    queue = [(0.0, 0, start, ())]
    while queue:
        cost, depth, state, path = heapq.heappop(queue)
        if test(state) and path:
            return path, cost
        if depth >= max_steps:
            continue
        for voice in range(4):
            for delta in (-4, -3, -2, -1, 1, 2, 3, 4):
                n = list(state)
                n[voice] += delta
                lo, hi = (-12, 8) if voice == 0 else (-8, 26)
                if not lo <= n[voice] <= hi or len(set(n)) < 4:
                    continue
                n = tuple(n)
                step = 1 + (0 if recognised(n) else 1.5) + 0.15 * abs(delta)
                c = cost + step
                if c < best.get(n, 1e9):
                    best[n] = c
                    heapq.heappush(queue, (c, depth + 1, n, path + ((voice, delta),)))
    return None, None


def walk(home, steps):
    v = list(home)
    out = []
    for voice, delta in steps:
        v[voice] += delta
        out.append(list(v))
    return out


homes = {"major": [0, 4, 7, 12], "minor": [0, 3, 7, 12]}
sectors = ["E bright", "NE relative", "NW open", "W dark", "SW tension", "SE leading"]
# targets after the existing four rings (and any steps replaced): sector -> list of (root pc, quality)
targets = {
    "major": {0: [(2, "")], 1: [(2, "m")], 2: [(7, "")], 3: [(8, "")], 4: [(5, "")], 5: [(7, "")]},
    "minor": {0: [(7, "")], 1: [(7, "m")], 2: [(5, "m")], 3: [(10, "")], 4: [(8, "")], 5: [(5, "m")]},
}
for quality in ("major", "minor"):
    tbl = table(quality)
    print("\n==== %s home ====" % quality)
    for s in range(6):
        steps = [tuple(x) for x in tbl[s]]
        states = walk(homes[quality], steps)
        cur = states[-1]
        allsteps = list(steps)
        for root, q in targets[quality][s]:
            path, cost = search(cur, goal(root, q), max_steps=4 - 0)
            label = NOTE[root] + q
            if path is None:
                print("  %-12s no route to %s within 4 steps" % (sectors[s], label))
                continue
            allsteps.extend(path)
            cur = walk(cur, path)[-1]
            print("  %-12s reaches %-3s in %d more steps: %s" % (sectors[s], label, len(path), [list(p) for p in path]))
        seq = walk(homes[quality], allsteps)
        print("    chords:", " -> ".join(name(x) for x in seq))


# ---------------------------------------------------------------- final tables
def pad_to(home, steps, total=8):
    """Pad with a gentle colour move (add a 7th or 9th above the chord root) or an easy undo."""
    steps = list(steps)
    while len(steps) < total:
        cur = walk(home, steps)[-1]
        best = None
        for voice in range(4):
            for delta in (-2, -1, 1, 2):
                n = list(cur)
                n[voice] += delta
                if len(set(n)) < 4 or (voice == 0 and not -12 <= n[0] <= 8) or n[voice] > 26:
                    continue
                nm = name(n)
                score = 0
                if nm != "cluster" and "/" not in nm:
                    score += 3
                if any(t in nm for t in ("7", "9", "6", "add", "sus")):
                    score += 2
                if best is None or score > best[0]:
                    best = (score, voice, delta)
        steps.append((best[1], best[2]))
    return steps


final = {}
for quality in ("major", "minor"):
    tbl = [[tuple(x) for x in row] for row in table(quality)]
    h = homes[quality]
    out = []
    for s in range(6):
        steps = list(tbl[s])
        if quality == "major" and s == 5:
            steps = steps[:3] + [(1, -2), (2, -2), (3, 1), (2, 2), (3, -1)]
        elif quality == "minor" and s == 1:
            steps = steps[:3]
            path, _ = search(walk(h, steps)[-1], goal(7, "m"), 5)
            steps += list(path)
        else:
            cur = walk(h, steps)[-1]
            root, q = {"major": {0: (2, ""), 1: (2, "m"), 2: (7, ""), 3: (8, ""), 4: (10, "")},
                       "minor": {0: (7, ""), 2: (5, "m"), 3: (10, ""), 4: (8, ""), 5: (5, "m")}}[quality][s]
            path, _ = search(cur, goal(root, q), 4)
            if path:
                steps += list(path)
        out.append(pad_to(h, steps)[:8])
    final[quality] = out

print("\n\n==== FINAL ====")
for quality in ("major", "minor"):
    print("\n%s:" % quality)
    for s in range(6):
        seq = walk(homes[quality], final[quality][s])
        print("  %-12s %s" % (sectors[s], " -> ".join(name(x) for x in seq)))
    print("  Swift:")
    for s in range(6):
        row = ", ".join("[%d, %d]" % (v, d) for v, d in final[quality][s])
        print("        [%s]%s" % (row, "," if s < 5 else ""))
