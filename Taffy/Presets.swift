import Foundation

/// A saved sound: the pad and bass settings plus the modulation grid. Harmony, key and volume are not part of it.
struct SoundPreset: Codable {
    var name: String
    var ints: [String: Int]
    var mod: [Int]
}

/// Builds a random sound within ranges that stay musical and audible. Higher wildness adds more modulation routings.
enum SoundRandomizer {
    static func make(wildness: Int) -> (ints: [String: Int], mod: [Int]) {
        let w = max(1, min(10, wildness))
        var ints: [String: Int] = [:]
        ints["sound"] = Int.random(in: 0..<SoundType.allCases.count)
        ints["choirVowels"] = Int.random(in: 0...3)
        if w < 4 {
            let calm: [Int] = [4, 8, 8, 10]
            ints["wave"] = calm[Int.random(in: 0..<calm.count)]
        } else {
            ints["wave"] = Int.random(in: 0...12)
        }
        ints["pulseWidth"] = Int.random(in: 2...8)
        ints["bloom"] = Int.random(in: 1...8)
        ints["release"] = Int.random(in: 4...9)
        ints["chorus"] = Int.random(in: 0...8)
        ints["spread"] = Int.random(in: 1...8)
        ints["brightness"] = Int.random(in: 3...8)
        ints["sweepSpeed"] = Int.random(in: 1...8)
        ints["octVoices"] = Int.random(in: 0...2)
        ints["octLevel"] = Int.random(in: 5...9)
        ints["zBuzz"] = Int.random(in: 3...8)
        ints["zHiss"] = Int.random(in: 3...8)
        ints["zMetal"] = Int.random(in: 1...7)
        ints["reverbSize"] = Int.random(in: 1...3)
        ints["reverbAmt"] = Int.random(in: 3...7)
        ints["echoAmt"] = Int.random(in: 0..<10) < 4 ? Int.random(in: 1...3) : 0
        ints["shimmer"] = Int.random(in: 0..<10) < 4 ? Int.random(in: 1...4) : 0
        ints["tuning"] = Int.random(in: 0...1)
        ints["fmLevel"] = Int.random(in: 0..<10) < 3 ? Int.random(in: 2...5) : 0
        ints["fmRatio"] = Int.random(in: 0...6)
        ints["fmDepth"] = Int.random(in: 1...5)
        ints["sdDensity"] = Int.random(in: 0..<10) < 5 ? Int.random(in: 1...5) : 0
        ints["sdKind"] = Int.random(in: 0...9)
        ints["sdNotes"] = Int.random(in: 0...2)
        ints["sdLowS"] = Int.random(in: 18...54)
        ints["sdSpanS"] = Int.random(in: 12...30)
        ints["sdLength"] = Int.random(in: 3...8)
        ints["sdBright"] = Int.random(in: 3...8)
        ints["sdLevel"] = Int.random(in: 2...4)
        ints["txDensity"] = Int.random(in: 0..<10) < 2 ? Int.random(in: 2...5) : 0
        ints["txMotion"] = Int.random(in: 0...4)
        ints["txSpeed"] = Int.random(in: 3...8)
        ints["txVary"] = Int.random(in: 2...7)
        ints["txSize"] = Int.random(in: 2...8)
        ints["txSurface"] = Int.random(in: 0...5)
        ints["txPegs"] = Int.random(in: 3...6)
        ints["txBody"] = Int.random(in: 4...8)
        ints["txLevel"] = Int.random(in: 2...3)

        var mod = Conductor.factoryMod
        let extra = 1 + w / 2
        for _ in 0..<extra {
            let dest = Int.random(in: 0..<9)
            let src = Int.random(in: 0..<4)
            var amount = Int.random(in: 2...(4 + w / 2))
            let chance = w < 5 ? 2 : 4
            if dest != 5 && Int.random(in: 0..<10) < chance {
                amount = -amount
            }
            mod[dest * 4 + src] = amount
        }
        return (ints, mod)
    }
}

/// Ready-made sounds. Every one sets every sound setting, so loading one never inherits leftovers from the last.
enum FactoryPresets {
    private static let base: [String: Int] = [
        "sound": 0, "choirVowels": 0, "wave": 8, "pulseWidth": 5, "bloom": 3, "release": 7, "chorus": 4,
        "spread": 5, "brightness": 5, "sweepSpeed": 4, "octVoices": 1, "octLevel": 8,
        "bassSound": 0, "bassLevel": 4, "bassDecay": 5, "pump": 0,
        "fmLevel": 0, "fmRatio": 0, "fmDepth": 3,
        "sdDensity": 0, "sdKind": 0, "sdNotes": 0, "sdLowS": 48, "sdSpanS": 24, "sdLength": 5, "sdBright": 5, "sdLevel": 3, "sdAttack": 5, "sdStrike": 5, "sdFollow": 0,
        "txDensity": 0, "txMotion": 1, "txSpeed": 5, "txVary": 4, "txSize": 5, "txHiss": 4, "txPegs": 5, "txBody": 6, "txSurface": 0, "txLevel": 3,
        "softness": 8, "zBuzz": 6, "zHiss": 5, "zMetal": 4,
        "reverbSize": 1, "reverbAmt": 4, "echoAmt": 0, "echoTime": 6, "echoFb": 4, "shimmer": 0, "tuning": 0
    ]

    private static func make(_ name: String, _ over: [String: Int], _ cells: [[Int]] = []) -> SoundPreset {
        var ints = base
        for (k, v) in over { ints[k] = v }
        var m = Conductor.factoryMod
        for c in cells { m[c[0] * 4 + c[1]] = c[2] }
        return SoundPreset(name: name, ints: ints, mod: m)
    }

    static let all: [SoundPreset] = [
        make("Rain stick", ["sound": 10, "bloom": 6, "release": 8, "chorus": 3, "reverbSize": 2, "reverbAmt": 5,
                            "txDensity": 6, "txMotion": 1, "txSpeed": 5, "txVary": 5, "txSize": 5, "txHiss": 4, "txPegs": 5, "txBody": 6,
                            "txSurface": 2, "txLevel": 4]),
        make("Swinging pebbles", ["sound": 6, "bloom": 5, "release": 8, "chorus": 3, "reverbSize": 2, "reverbAmt": 5,
                                  "txDensity": 5, "txMotion": 2, "txSpeed": 6, "txVary": 6, "txSize": 3, "txHiss": 3, "txPegs": 4, "txBody": 7,
                                  "txSurface": 1, "txLevel": 4]),
        make("Glass bells", ["sound": 3, "fmLevel": 5, "fmRatio": 5, "fmDepth": 4, "bloom": 4, "chorus": 5]),
        make("Soft keys", ["sound": 1, "wave": 4, "fmLevel": 6, "fmRatio": 0, "fmDepth": 2, "bloom": 1, "release": 5, "chorus": 3]),
        make("Night sky", ["sound": 10, "bloom": 6, "release": 8, "chorus": 3, "sdDensity": 3, "sdKind": 0, "sdNotes": 1,
                           "sdLowS": 51, "sdLength": 6, "sdLevel": 3], [[8, 1, 6]]),
        make("Rain window", ["sound": 1, "bloom": 5, "chorus": 5, "sdDensity": 5, "sdKind": 2, "sdNotes": 2,
                             "sdLowS": 62, "sdLength": 4, "sdLevel": 3]),
        make("Choir of bells", ["sound": 2, "fmLevel": 4, "fmRatio": 6, "fmDepth": 3, "bloom": 5, "chorus": 6, "release": 8]),
        make("Wind chimes", ["sound": 6, "bloom": 3, "chorus": 3, "sdDensity": 3, "sdKind": 5, "sdNotes": 2,
                             "sdLowS": 19, "sdSpanS": 18, "sdLength": 6, "sdLevel": 3, "sdStrike": 2]),
        make("Wooden chimes", ["sound": 4, "bloom": 4, "sdDensity": 3, "sdKind": 6, "sdNotes": 2,
                               "sdLowS": 33, "sdLength": 5, "sdLevel": 3]),
        make("Singing bowls", ["sound": 10, "bloom": 7, "release": 8, "chorus": 2, "sdDensity": 2, "sdKind": 8, "sdNotes": 0,
                               "sdLowS": 15, "sdSpanS": 12, "sdLength": 8, "sdLevel": 3]),
        make("Bottle bells", ["sound": 3, "bloom": 3, "chorus": 4, "sdDensity": 3, "sdKind": 9, "sdNotes": 2,
                              "sdLowS": 33, "sdLength": 5, "sdLevel": 3]),
        make("Zephyr air", ["sound": 11, "bloom": 7, "release": 8, "chorus": 5, "reverbSize": 3, "reverbAmt": 6,
                            "shimmer": 3, "echoAmt": 2, "tuning": 1]),
        make("Still water", ["sound": 10, "bloom": 8, "release": 9, "chorus": 3, "sdDensity": 2, "sdKind": 3, "sdLevel": 3,
                             "reverbSize": 3, "reverbAmt": 7, "shimmer": 2, "tuning": 1]),
        make("Bowl garden", ["sound": 10, "bloom": 7, "release": 9, "chorus": 2, "sdDensity": 2, "sdKind": 8, "sdLowS": 15,
                             "sdSpanS": 12, "sdLength": 8, "sdLevel": 3, "reverbSize": 3, "reverbAmt": 6, "tuning": 1]),
        make("Sunrise pad", ["sound": 4, "softness": 8, "bloom": 9, "release": 9, "chorus": 6, "reverbSize": 2,
                             "reverbAmt": 6, "shimmer": 4, "tuning": 1]),
        make("Ghost choir", ["sound": 2, "bloom": 8, "release": 9, "chorus": 5, "reverbSize": 3, "reverbAmt": 7,
                             "shimmer": 5, "echoAmt": 3, "tuning": 1]),
        make("Wind and chimes", ["sound": 6, "bloom": 7, "release": 8, "sdDensity": 3, "sdKind": 5, "sdNotes": 2,
                                 "sdLowS": 19, "sdSpanS": 18, "sdLevel": 3, "sdStrike": 2, "reverbSize": 3, "reverbAmt": 6, "shimmer": 2,
                                 "tuning": 1])
    ]
}
