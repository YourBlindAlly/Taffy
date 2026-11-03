"""Finds rings 5-8 for the Locked paths (bass pinned on the drone root, voices move by scale degree).

Starting from each direction's state after ring 4 it searches for the shortest run of single-voice degree moves
that makes the three upper voices form a target diatonic triad. Prints the result in the [voice, delta] form.
Run with: python -I tools/find_locked.py
"""
import ast
import heapq
import re
from pathlib import Path

SRC = Path(__file__).resolve().parent.parent / "Taffy" / "Harmony.swift"
text = SRC.read_text()
IONIAN = [0, 2, 4, 5, 7, 9, 11]
NOTE = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]


def table(name):
    m = re.search(r"static let %s: \[\[\[Int\]\]\] = \[(.*?)\n    \]" % name, text, re.S)
    body = re.sub(r"//.*", "", m.group(1))
    return ast.literal_eval("[" + body + "]")


def pitch(d):
    octv, idx = divmod(d, 7)
    return IONIAN[idx] + 12 * octv


def pcs(state):
    return {pitch(d) % 12 for d in state}


def clashes(state):
    p = sorted(pitch(d) for d in state)
    return sum(1 for i in range(len(p)) for j in range(i + 1, len(p)) if (p[j] - p[i]) % 12 in (1, 11))


def triad(root_degree):
    return {pitch(root_degree) % 12, pitch(root_degree + 2) % 12, pitch(root_degree + 4) % 12}


def search(start, want, max_steps=4):
    start = tuple(start)
    best = {start: 0.0}
    queue = [(0.0, 0, start, ())]
    while queue:
        cost, depth, state, path = heapq.heappop(queue)
        if path and {pitch(d) % 12 for d in state[1:]} == want:
            return path, cost
        if depth >= max_steps:
            continue
        for voice in (1, 2, 3):
            for delta in (-2, -1, 1, 2):
                n = list(state)
                n[voice] += delta
                if not 0 <= n[voice] <= 14 or len(set(n)) < 4:
                    continue
                n = tuple(n)
                c = cost + 1 + 1.5 * clashes(n) + 0.2 * abs(delta)
                if c < best.get(n, 1e9):
                    best[n] = c
                    heapq.heappush(queue, (c, depth + 1, n, path + ((voice, delta),)))
    return None, None


def walk(home, steps):
    v = list(home)
    out = []
    for voice, delta in steps:
        v[voice] += delta
        out.append(tuple(v))
    return out


def pad(home, steps, total=8):
    steps = list(steps)
    while len(steps) < total:
        cur = walk(home, steps)[-1]
        best = None
        for voice in (1, 2, 3):
            for delta in (-1, 1):
                n = list(cur)
                n[voice] += delta
                if not 0 <= n[voice] <= 14 or len(set(n)) < 4:
                    continue
                score = -clashes(n)
                if best is None or score > best[0]:
                    best = (score, voice, delta)
        steps.append((best[1], best[2]))
    return steps


HOME = [0, 2, 4, 7]
tbl = [[tuple(x) for x in row] for row in table("locked")]
# sector -> triad degree (0-based) the journey should reach: E V, NE ii, NW IV, W iii, SW vii, SE vi
goals = {0: 4, 1: 1, 2: 3, 3: 2, 4: 6, 5: 5}
names = ["E bright", "NE rise", "NW suspend", "W dark", "SW lower", "SE open"]
final = []
for s in range(6):
    steps = tbl[s][:4]
    path, _ = search(walk(HOME, steps)[-1], triad(goals[s]), 4)
    if path:
        steps += list(path)
    steps = pad(HOME, steps)[:8]
    final.append(steps)
    chords = []
    for st in walk(HOME, steps):
        ps = sorted(pitch(d) for d in st)
        chords.append("%s" % "".join(NOTE[p % 12] for p in ps))
    print("%-11s reached target: %s | steps: %s" % (names[s], bool(path), steps))
print("\nSwift rows:")
for i, row in enumerate(final):
    print("        [%s]%s" % (", ".join("[%d, %d]" % (v, d) for v, d in row), "," if i < 5 else ""))
