"""Reads the path tables straight out of Taffy/Harmony.swift and checks them.

Checks: four steps per sector, six sectors, exactly one voice moves per step, voice index 0-3.
Prints the pitches and a chord name at each step so the tables can be reviewed without a device.
Run with: python -I tools/check_paths.py
"""
import ast
import re
import sys
from pathlib import Path

SRC = Path(__file__).resolve().parent.parent / "Taffy" / "Harmony.swift"
text = SRC.read_text()

NOTE = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
SECTORS = ["E bright", "NE relative", "NW open", "W dark", "SW tension", "SE leading"]
TEMPLATES = [
    ("", [0, 4, 7]), ("m", [0, 3, 7]), ("dim", [0, 3, 6]), ("aug", [0, 4, 8]),
    ("sus2", [0, 2, 7]), ("sus4", [0, 5, 7]), ("5", [0, 7]), ("7", [0, 4, 7, 10]),
    ("maj7", [0, 4, 7, 11]), ("m7", [0, 3, 7, 10]), ("m7b5", [0, 3, 6, 10]),
    ("dim7", [0, 3, 6, 9]), ("6", [0, 4, 7, 9]), ("m6", [0, 3, 7, 9]),
    ("add9", [0, 2, 4, 7]), ("madd9", [0, 2, 3, 7]), ("7sus4", [0, 5, 7, 10]),
    ("7b5", [0, 4, 6, 10]), ("maj7b5", [0, 4, 6, 11]),
]
SCALES = {
    "ionian": [0, 2, 4, 5, 7, 9, 11], "dorian": [0, 2, 3, 5, 7, 9, 10],
    "phrygian": [0, 1, 3, 5, 7, 8, 10], "lydian": [0, 2, 4, 6, 7, 9, 11],
    "mixolydian": [0, 2, 4, 5, 7, 9, 10], "aeolian": [0, 2, 3, 5, 7, 8, 10],
}


def table(name):
    m = re.search(r"static let %s: \[\[\[Int\]\]\] = \[(.*?)\n    \]" % name, text, re.S)
    if not m:
        sys.exit("table %s not found" % name)
    body = re.sub(r"//.*", "", m.group(1))
    return ast.literal_eval("[" + body + "]")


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


problems = 0


def walk(label, tbl, home, to_pitch, root, rings=4):
    global problems
    print("\n== %s ==" % label)
    if len(tbl) != 6:
        print("  expected 6 sectors, found", len(tbl))
        problems += 1
    for s, steps in enumerate(tbl):
        if len(steps) != rings:
            print("  sector", s, "has", len(steps), "steps, expected", rings)
            problems += 1
        v = list(home)
        line = []
        for voice, delta in steps:
            if not 0 <= voice <= 3 or delta == 0:
                print("  bad step", voice, delta)
                problems += 1
            v[voice] += delta
            line.append(name_chord([root + to_pitch(x) for x in v]))
        print("  %-12s %s" % (SECTORS[s], "  ->  ".join(line)))


def chrom(x):
    return x


def degrees(scale):
    def f(d):
        octv, idx = divmod(d, 7)
        return SCALES[scale][idx] + 12 * octv
    return f


walk("major home (C)", table("major"), [0, 4, 7, 12], chrom, 48, 8)
walk("minor home (C)", table("minor"), [0, 3, 7, 12], chrom, 48, 8)
for sc in SCALES:
    walk("locked, %s on C" % sc, table("locked"), [0, 2, 4, 7], degrees(sc), 48, 8)

print("\n%s" % ("OK" if problems == 0 else "%d problem(s)" % problems))
sys.exit(1 if problems else 0)
