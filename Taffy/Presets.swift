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
        ints["fmLevel"] = Int.random(in: 0..<10) < 3 ? Int.random(in: 2...5) : 0
        ints["fmRatio"] = Int.random(in: 0...6)
        ints["fmDepth"] = Int.random(in: 1...5)
        ints["sdDensity"] = Int.random(in: 0..<10) < 5 ? Int.random(in: 1...5) : 0
        ints["sdKind"] = Int.random(in: 0...4)
        ints["sdNotes"] = Int.random(in: 0...2)
        ints["sdHeight"] = Int.random(in: 3...8)
        ints["sdLength"] = Int.random(in: 3...8)
        ints["sdBright"] = Int.random(in: 3...8)
        ints["sdLevel"] = Int.random(in: 4...7)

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
