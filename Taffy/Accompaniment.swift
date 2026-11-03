import Foundation

enum PathStyle: Int, CaseIterable {
    case harmonic, accompaniment, voiceStepping

    var name: String {
        switch self {
        case .harmonic: return "Chord journeys"
        case .accompaniment: return "Accompaniment"
        case .voiceStepping: return "Voice stepping"
        }
    }
}

/// Circle-of-fifths grid for playing along with others. The touch point is the tonic chord.
/// Eight 45 degree sectors counter-clockwise from east:
///   0 east V, 1 north-east iii, 2 north vi, 3 north-west ii, 4 west IV, 5 south-west (empty), 6 south V7, 7 south-east (empty)
/// In a minor tonic the top row becomes the relative majors (VII, III, VI above v, i, iv).
/// Rings: 1 the chord, 2 adds the 7th, 3 adds the 9th (no 5th), 4 adds the 6th.
/// The bass is the chord root; the upper three voices move as little as possible from ring to ring.
enum Accompaniment {
    static let sectorCount = 8

    struct Target {
        let degree: Int
        let dominant: Bool
    }

    static func target(sector: Int, minorLike: Bool) -> Target? {
        switch sector {
        case 0: return Target(degree: 4, dominant: false)
        case 1: return Target(degree: minorLike ? 6 : 2, dominant: false)
        case 2: return Target(degree: minorLike ? 2 : 5, dominant: false)
        case 3: return Target(degree: minorLike ? 5 : 1, dominant: false)
        case 4: return Target(degree: 3, dominant: false)
        case 6: return Target(degree: 4, dominant: true)
        default: return nil
        }
    }

    private static func pc(_ n: Int) -> Int { return ((n % 12) + 12) % 12 }

    static func upperHome(_ scale: ScaleMode) -> [Int] {
        return [Harmony.degreePitch(2, scale), Harmony.degreePitch(4, scale), 12]
    }

    /// Root pitch and the three upper chord tones for a ring (octaves not yet chosen).
    private static func tones(_ t: Target, ring: Int, scale: ScaleMode) -> (root: Int, upper: [Int]) {
        if t.dominant {
            let r = Harmony.degreePitch(4, scale)
            switch ring {
            case 1: return (r, [r + 4, r + 7, r + 10])
            case 2: return (r, [r + 4, r + 10, r + 14])
            case 3: return (r, [r + 4, r + 10, r + 21])
            default: return (r, [r + 4, r + 10, r + 13])
            }
        }
        let d = t.degree
        let r = Harmony.degreePitch(d, scale)
        let third = Harmony.degreePitch(d + 2, scale)
        let fifth = Harmony.degreePitch(d + 4, scale)
        let seventh = Harmony.degreePitch(d + 6, scale)
        let ninth = Harmony.degreePitch(d + 8, scale)
        let sixth = Harmony.degreePitch(d + 5, scale)
        switch ring {
        case 1: return (r, [third, fifth, r])
        case 2: return (r, [third, fifth, seventh])
        case 3: return (r, [third, seventh, ninth])
        default: return (r, [third, fifth, sixth])
        }
    }

    private static func choices(_ tone: Int, _ lo: Int, _ hi: Int) -> [Int] {
        var out: [Int] = []
        var p = pc(tone)
        while p < lo { p += 12 }
        while p <= hi {
            out.append(p)
            p += 12
        }
        return out
    }

    /// The octave placement of the three tones that moves the upper voices least, with the movement it costs.
    private static func nearest(_ upper: [Int], _ prev: [Int], _ lo: Int, _ hi: Int) -> (voices: [Int], cost: Int) {
        let c0 = choices(upper[0], lo, hi)
        let c1 = choices(upper[1], lo, hi)
        let c2 = choices(upper[2], lo, hi)
        var best: [Int] = prev
        var bestScore = Int.max
        var bestCost = 1000
        for a in c0 {
            for b in c1 {
                for c in c2 {
                    if a == b || b == c || a == c { continue }
                    let s = [a, b, c].sorted()
                    var cost = 0
                    for i in 0..<3 { cost += abs(s[i] - prev[i]) }
                    let score = cost * 10 + (s[2] - s[0])
                    if score < bestScore {
                        bestScore = score
                        best = s
                        bestCost = cost
                    }
                }
            }
        }
        return (best, bestCost)
    }

    /// Four offsets in semitones above the tonic: bass, then three upper voices ascending.
    /// The chord is voiced as close as possible to the one that is sounding now (anchorBass, anchorUpper),
    /// and the bass octave is chosen together with the upper voices, so the upper notes barely move.
    static func voicing(scale: ScaleMode, sector: Int, ring: Int, anchorBass: Int, anchorUpper: [Int]) -> [Int] {
        var steps: [(Target, Int)] = []
        if ring > 0, let tg = target(sector: sector, minorLike: scale.tonicIsMinor) {
            for r in 1...min(ring, 4) { steps.append((tg, r)) }
        } else {
            steps.append((Target(degree: 0, dominant: false), 1))
        }
        var bassPrev = anchorBass
        var prev = anchorUpper
        for step in steps {
            let t = tones(step.0, ring: step.1, scale: scale)
            let p = pc(t.root)
            var bestTotal = Double.greatestFiniteMagnitude
            var bestBass = bassPrev
            var bestUpper = prev
            for b in [p - 12, p, p + 12] {
                if b < -10 || b > 8 { continue }
                let got = nearest(t.upper, prev, b + 3, b + 22)
                let total = Double(got.cost) + 0.6 * Double(abs(b - bassPrev))
                if total < bestTotal {
                    bestTotal = total
                    bestBass = b
                    bestUpper = got.voices
                }
            }
            bassPrev = bestBass
            prev = bestUpper
        }
        return [bassPrev] + prev
    }
}
