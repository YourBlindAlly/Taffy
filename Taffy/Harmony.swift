import Foundation

enum HarmonyMode: Int, CaseIterable {
    case locked, wander, free

    var name: String {
        switch self {
        case .locked: return "Locked"
        case .wander: return "Wander"
        case .free: return "Free"
        }
    }
}

enum Behavior: Int, CaseIterable {
    case spring, latch, drift

    var name: String {
        switch self {
        case .spring: return "Spring back"
        case .latch: return "Latch"
        case .drift: return "Drift"
        }
    }
}

enum SoundType: Int, CaseIterable {
    case classic, warm, choir, glass, strings, tape, air, organ, harmonium, analog, drone, zephyr

    var name: String {
        switch self {
        case .classic: return "Classic"
        case .warm: return "Warm pad"
        case .choir: return "Choir"
        case .glass: return "Glass"
        case .strings: return "Strings"
        case .tape: return "Tape"
        case .air: return "Air"
        case .organ: return "Organ"
        case .harmonium: return "Harmonium"
        case .analog: return "Analog pad"
        case .drone: return "Sine drone"
        case .zephyr: return "Zephyr"
        }
    }
}

enum ScaleMode: Int, CaseIterable {
    case ionian, dorian, phrygian, lydian, mixolydian, aeolian

    var name: String {
        switch self {
        case .ionian: return "Ionian, major"
        case .dorian: return "Dorian"
        case .phrygian: return "Phrygian"
        case .lydian: return "Lydian"
        case .mixolydian: return "Mixolydian"
        case .aeolian: return "Aeolian, natural minor"
        }
    }

    var intervals: [Int] {
        switch self {
        case .ionian: return [0, 2, 4, 5, 7, 9, 11]
        case .dorian: return [0, 2, 3, 5, 7, 9, 10]
        case .phrygian: return [0, 1, 3, 5, 7, 8, 10]
        case .lydian: return [0, 2, 4, 6, 7, 9, 11]
        case .mixolydian: return [0, 2, 4, 5, 7, 9, 10]
        case .aeolian: return [0, 2, 3, 5, 7, 8, 10]
        }
    }

    var tonicIsMinor: Bool { intervals[2] == 3 }
}

enum PitchNames {
    static let spoken = ["C", "C sharp", "D", "D sharp", "E", "F", "F sharp", "G", "G sharp", "A", "A sharp", "B"]
}

/// Every path is eight steps in Chord journeys (locked, major and minor); the other path styles use the first four rings. A step is [voice, delta]: that one voice moves by delta.
/// Voices are 0 bass, 1 third, 2 fifth, 3 top (starts an octave above the bass).
/// Chromatic tables (major, minor) move in semitones; the locked table moves in scale degrees.
/// Sector order: 0 east (bright), 1 north-east (relative), 2 north-west (open),
/// 3 west (dark), 4 south-west (tension), 5 south-east (leading).
/// tools/check_paths.py reads these tables, so keep each step in the plain [v, d] form.
enum PathTables {
    static let major: [[[Int]]] = [
        [[3, 2], [3, -3], [2, -1], [3, -2], [0, 2], [1, -3], [1, -4], [1, 2]],
        [[2, 2], [0, -3], [1, 1], [0, -4], [3, 2], [0, -3], [1, -1], [3, 2]],
        [[1, 1], [1, -3], [3, -2], [2, -2], [0, -3], [3, 1], [0, -2], [2, 2]],
        [[1, -1], [2, -1], [3, -3], [3, -1], [3, 4], [2, 2], [0, -4], [2, -2]],
        [[3, -2], [2, -1], [3, 3], [1, -1], [2, -1], [3, -3], [0, -2], [1, -1]],
        [[0, -1], [3, -1], [0, -4], [1, -2], [2, -2], [3, 1], [2, 2], [3, -1]]
    ]

    static let minor: [[[Int]]] = [
        [[1, 1], [3, 2], [3, -3], [2, -1], [0, -1], [2, 1], [1, -2], [0, -4]],
        [[0, -2], [3, -2], [0, 5], [0, -1], [0, -4], [1, -1], [0, -3], [2, -2]],
        [[1, 2], [1, -3], [3, -2], [2, -2], [0, -3], [0, -4], [1, -2], [3, -2]],
        [[2, -1], [3, -3], [1, -1], [3, -1], [2, -1], [0, -2], [3, 2], [1, -2]],
        [[3, -2], [2, -1], [1, -1], [3, 3], [0, -4], [1, 1], [2, 2], [3, -1]],
        [[2, 1], [0, -4], [3, -2], [1, 1], [3, 2], [1, 1], [0, -3], [1, -2]]
    ]

    static let locked: [[[Int]]] = [
        [[3, 1], [3, -2], [3, -1], [2, -1], [1, -1], [2, 1], [3, 1], [3, -1]],
        [[3, -1], [2, 1], [1, 1], [3, 2], [1, -2], [3, 2], [2, -1], [2, -1]],
        [[1, 1], [1, -2], [2, -1], [3, -2], [3, 2], [2, 2], [1, 2], [1, -1]],
        [[2, 1], [1, 1], [3, 2], [1, 1], [2, 1], [2, -1], [3, -1], [1, -1]],
        [[2, -1], [1, -1], [2, -1], [3, -2], [2, 1], [3, 1], [3, -1], [2, -1]],
        [[1, 2], [3, 2], [1, -1], [3, -1], [1, -1], [3, -1], [2, 1], [1, -1]]
    ]
}

struct ChordInfo {
    let rootPc: Int
    let bassPc: Int
    let spokenSuffix: String
    let minorFamily: Bool
    let recognized: Bool
    let description: String
}

enum Harmony {
    static let maxSteps = 4
    /// Chord journeys in Wander and Free reaches this many rings; every other style stops at maxSteps.
    static let journeyRings = 8

    static let majorHome = [0, 4, 7, 12]
    static let minorHome = [0, 3, 7, 12]
    static let lockedHome = [0, 2, 4, 7]

    static func degreePitch(_ d: Int, _ scale: ScaleMode) -> Int {
        let oct = Int(floor(Double(d) / 7.0))
        let idx = d - oct * 7
        return scale.intervals[idx] + 12 * oct
    }

    static func apply(base: [Int], steps: [[Int]], count: Int) -> [Int] {
        var v = base
        var i = 0
        while i < count && i < steps.count {
            v[steps[i][0]] += steps[i][1]
            i += 1
        }
        return v
    }

    static func blend(_ a: [Int], _ b: [Int], _ f: Double) -> [Double] {
        let s = f * f * (3 - 2 * f)
        var out = [Double]()
        for i in 0..<a.count {
            out.append(Double(a[i]) + Double(b[i] - a[i]) * s)
        }
        return out
    }

    private struct Template {
        let suffix: String
        let spoken: String
        let intervals: [Int]
        let minor: Bool
    }

    private static let templates: [Template] = [
        Template(suffix: "", spoken: " major", intervals: [0, 4, 7], minor: false),
        Template(suffix: "m", spoken: " minor", intervals: [0, 3, 7], minor: true),
        Template(suffix: "dim", spoken: " diminished", intervals: [0, 3, 6], minor: true),
        Template(suffix: "aug", spoken: " augmented", intervals: [0, 4, 8], minor: false),
        Template(suffix: "sus2", spoken: " suspended 2", intervals: [0, 2, 7], minor: false),
        Template(suffix: "sus4", spoken: " suspended 4", intervals: [0, 5, 7], minor: false),
        Template(suffix: "5", spoken: " power chord", intervals: [0, 7], minor: false),
        Template(suffix: "7", spoken: " dominant 7", intervals: [0, 4, 7, 10], minor: false),
        Template(suffix: "maj7", spoken: " major 7", intervals: [0, 4, 7, 11], minor: false),
        Template(suffix: "m7", spoken: " minor 7", intervals: [0, 3, 7, 10], minor: true),
        Template(suffix: "m7b5", spoken: " half diminished", intervals: [0, 3, 6, 10], minor: true),
        Template(suffix: "dim7", spoken: " diminished 7", intervals: [0, 3, 6, 9], minor: true),
        Template(suffix: "6", spoken: " 6", intervals: [0, 4, 7, 9], minor: false),
        Template(suffix: "m6", spoken: " minor 6", intervals: [0, 3, 7, 9], minor: true),
        Template(suffix: "add9", spoken: " add 9", intervals: [0, 2, 4, 7], minor: false),
        Template(suffix: "madd9", spoken: " minor add 9", intervals: [0, 2, 3, 7], minor: true),
        Template(suffix: "7sus4", spoken: " 7 suspended 4", intervals: [0, 5, 7, 10], minor: false),
        Template(suffix: "7b5", spoken: " 7 flat 5", intervals: [0, 4, 6, 10], minor: false),
        Template(suffix: "maj7b5", spoken: " major 7 flat 5", intervals: [0, 4, 6, 11], minor: false),
        Template(suffix: "9", spoken: " 9", intervals: [0, 2, 4, 10], minor: false),
        Template(suffix: "maj9", spoken: " major 9", intervals: [0, 2, 4, 11], minor: false),
        Template(suffix: "m9", spoken: " minor 9", intervals: [0, 2, 3, 10], minor: true),
        Template(suffix: "7b9", spoken: " 7 flat 9", intervals: [0, 1, 4, 10], minor: false),
        Template(suffix: "13", spoken: " 13", intervals: [0, 4, 9, 10], minor: false)
    ]

    private static func pc(_ n: Int) -> Int { ((n % 12) + 12) % 12 }

    /// pitches are absolute semitone numbers (any octave). The lowest one is the bass.
    static func describe(pitches: [Int]) -> ChordInfo {
        guard let lowest = pitches.min() else {
            return ChordInfo(rootPc: 0, bassPc: 0, spokenSuffix: "", minorFamily: false, recognized: false, description: "no chord")
        }
        let pcs = Set(pitches.map { pc($0) })
        let bass = pc(lowest)
        var best: (root: Int, index: Int, score: Int)? = nil
        for (index, t) in templates.enumerated() {
            for r in pcs {
                var set = Set<Int>()
                for iv in t.intervals { set.insert((iv + r) % 12) }
                if set == pcs {
                    let score = (r == bass ? 1000 : 0) + (templates.count - index)
                    if best == nil || score > best!.score {
                        best = (r, index, score)
                    }
                }
            }
        }
        if let b = best {
            let t = templates[b.index]
            var text = PitchNames.spoken[b.root] + t.spoken
            if b.root != bass { text += " over " + PitchNames.spoken[bass] }
            return ChordInfo(rootPc: b.root, bassPc: bass, spokenSuffix: t.spoken, minorFamily: t.minor, recognized: true, description: text)
        }
        let names = pcs.sorted().map { PitchNames.spoken[$0] }.joined(separator: ", ")
        return ChordInfo(rootPc: bass, bassPc: bass, spokenSuffix: "", minorFamily: false, recognized: false, description: "cluster: " + names)
    }
}
