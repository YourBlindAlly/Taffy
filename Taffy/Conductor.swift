import SwiftUI
import AVFoundation
import UIKit

struct Viz {
    var active = false
    var center = CGPoint.zero
    var finger = CGPoint.zero
    var sector = 0
    var tension = 0.0
}

final class Conductor: ObservableObject {
    @Published var mode: HarmonyMode = .locked { didSet { resetHome(); save() } }
    @Published var scale: ScaleMode = .ionian { didSet { resetHome(); save() } }
    @Published var rootPc: Int = 0 { didSet { refreshIdleChord(); save() } }
    @Published var behavior: Behavior = .spring { didSet { save() } }
    @Published var volume: Int = 7 { didSet { applyAudioSettings(); save() } }
    @Published var brightness: Int = 5 { didSet { applyAudioSettings(); save() } }
    @Published var reach: Int = 5 { didSet { save() } }
    @Published var viz = Viz()

    var onShowSettings: (() -> Void)?

    private let synth = Synth()
    private let speaker = AVSpeechSynthesizer()
    private let tick = UIImpactFeedbackGenerator(style: .rigid)

    // Home chord state
    private var lockedBase = Harmony.lockedHome
    private var homeMinor = false

    // Touch state
    private var active = false
    private var center = CGPoint.zero
    private var unit = 50.0
    private var curSector = 0
    private var curStep = 0
    private var curT = 0.0
    private var lastBucket = 0
    private var lastPitches: [Int] = []

    init() {
        let d = UserDefaults.standard
        if d.object(forKey: "mode") != nil {
            mode = HarmonyMode(rawValue: d.integer(forKey: "mode")) ?? .locked
            scale = ScaleMode(rawValue: d.integer(forKey: "scale")) ?? .ionian
            rootPc = min(11, max(0, d.integer(forKey: "root")))
            behavior = Behavior(rawValue: d.integer(forKey: "behavior")) ?? .spring
            volume = min(10, max(1, d.integer(forKey: "volume")))
            brightness = min(10, max(1, d.integer(forKey: "brightness")))
            reach = min(10, max(1, d.integer(forKey: "reach")))
        }
        homeMinor = scale.tonicIsMinor
        applyAudioSettings()
    }

    private func save() {
        let d = UserDefaults.standard
        d.set(mode.rawValue, forKey: "mode")
        d.set(scale.rawValue, forKey: "scale")
        d.set(rootPc, forKey: "root")
        d.set(behavior.rawValue, forKey: "behavior")
        d.set(volume, forKey: "volume")
        d.set(brightness, forKey: "brightness")
        d.set(reach, forKey: "reach")
    }

    private func applyAudioSettings() {
        let v = Double(volume) / 10.0
        synth.setMaster(v * v * 1.2)
        synth.setBrightness(Double(brightness - 1) / 9.0)
    }

    func startAudio() { synth.start() }

    func allNotesOff() {
        active = false
        synth.setGate(false)
        viz = Viz()
    }

    // MARK: Home chord

    func resetHome() {
        lockedBase = Harmony.lockedHome
        homeMinor = scale.tonicIsMinor
        refreshIdleChord()
    }

    private var chromBase: [Int] { homeMinor ? Harmony.minorHome : Harmony.majorHome }
    private var table: [[[Int]]] { homeMinor ? PathTables.minor : PathTables.major }

    private var rootMidi: Double {
        Double(rootPc <= 6 ? 48 + rootPc : 36 + rootPc)
    }

    private func refreshIdleChord() {
        if !active { lastPitches = pitchesFor(offsets: offsets(step: 0, t: 0, sector: 0)) }
    }

    // MARK: Chord math

    private func offsets(step n: Int, t: Double, sector: Int) -> [Double] {
        switch mode {
        case .locked:
            let d = Harmony.apply(base: lockedBase, steps: PathTables.locked[sector], count: n)
            return d.map { Double(Harmony.degreePitch($0, scale)) }
        case .wander:
            return Harmony.apply(base: chromBase, steps: table[sector], count: n).map { Double($0) }
        case .free:
            let tc = min(t, Double(Harmony.maxSteps))
            let lo = min(Int(tc), Harmony.maxSteps - 1)
            let a = Harmony.apply(base: chromBase, steps: table[sector], count: lo)
            let b = Harmony.apply(base: chromBase, steps: table[sector], count: lo + 1)
            return Harmony.blend(a, b, tc - Double(lo))
        }
    }

    private func pitchesFor(offsets: [Double]) -> [Int] {
        return offsets.map { Int((rootMidi + $0).rounded()) }
    }

    private func push(offsets: [Double], jump: Bool) {
        synth.setNotes(offsets.map { rootMidi + $0 }, jump: jump)
        lastPitches = pitchesFor(offsets: offsets)
    }

    // MARK: Touch

    func touchBegan(at p: CGPoint, size: CGSize) {
        active = true
        center = p
        let factor = 0.6 + 0.1 * Double(reach)
        unit = max(40.0, Double(min(size.width, size.height)) * 0.12) * factor
        curSector = 0
        curStep = 0
        curT = 0
        lastBucket = 0
        tick.prepare()
        synth.setGlide(mode == .free ? 0.02 : 0.05)
        synth.setTension(0)
        push(offsets: offsets(step: 0, t: 0, sector: 0), jump: true)
        synth.setGate(true)
        viz = Viz(active: true, center: p, finger: p, sector: 0, tension: 0)
    }

    func touchMoved(to p: CGPoint) {
        guard active else { return }
        let dx = Double(p.x - center.x)
        let dy = Double(p.y - center.y)
        let t = hypot(dx, dy) / unit
        curT = t

        if t > 0.35 {
            var ang = atan2(-dy, dx) * 180.0 / Double.pi
            if ang < 0 { ang += 360 }
            let nearest = Int((ang / 60.0).rounded()) % 6
            if nearest != curSector {
                var diff = abs(ang - Double(curSector) * 60.0)
                if diff > 180 { diff = 360 - diff }
                if diff > 38 { curSector = nearest }
            }
        }

        let oldStep = curStep
        while curStep < Harmony.maxSteps && t > Double(curStep) + 0.65 { curStep += 1 }
        while curStep > 0 && t < Double(curStep) - 0.65 { curStep -= 1 }

        let bucket = min(Int(t), Harmony.maxSteps)
        let changed = mode == .free ? bucket != lastBucket : curStep != oldStep
        lastBucket = bucket
        if changed {
            tick.impactOccurred(intensity: CGFloat(min(1.0, 0.45 + 0.15 * Double(bucket))))
        }

        let tension = min(t, Double(Harmony.maxSteps)) / Double(Harmony.maxSteps)
        synth.setTension(tension)
        push(offsets: offsets(step: curStep, t: t, sector: curSector), jump: false)
        viz = Viz(active: true, center: center, finger: p, sector: curSector, tension: tension)
    }

    func touchEnded() {
        guard active else { return }
        synth.setGate(false)
        if behavior == .latch { commit() }
        active = false
        viz = Viz()
        refreshIdleChord()
    }

    private func commit() {
        let n = mode == .free ? Int(min(curT, Double(Harmony.maxSteps)).rounded()) : curStep
        if n == 0 { return }
        switch mode {
        case .locked:
            lockedBase = Harmony.apply(base: lockedBase, steps: PathTables.locked[curSector], count: n)
        case .wander, .free:
            let offs = Harmony.apply(base: chromBase, steps: table[curSector], count: n)
            let info = Harmony.describe(pitches: offs.map { Int(rootMidi) + $0 })
            if info.recognized && info.rootPc != rootPc {
                rootPc = info.rootPc
            }
            if info.recognized { homeMinor = info.minorFamily }
        }
    }

    // MARK: Settings changes

    private func wrap(_ v: Int, _ count: Int) -> Int { ((v % count) + count) % count }

    func cycleMode(_ d: Int) { mode = HarmonyMode(rawValue: wrap(mode.rawValue + d, HarmonyMode.allCases.count)) ?? mode }
    func cycleScale(_ d: Int) { scale = ScaleMode(rawValue: wrap(scale.rawValue + d, ScaleMode.allCases.count)) ?? scale }
    func shiftRoot(_ d: Int) { rootPc = wrap(rootPc + d, 12) }
    func toggleBehavior() { behavior = behavior == .spring ? .latch : .spring }
    func changeVolume(_ d: Int) { volume = min(10, max(1, volume + d)) }
    func changeBrightness(_ d: Int) { brightness = min(10, max(1, brightness + d)) }
    func changeReach(_ d: Int) { reach = min(10, max(1, reach + d)) }

    // MARK: Speech and keys

    func speak(_ text: String) {
        speaker.stopSpeaking(at: .immediate)
        speaker.speak(AVSpeechUtterance(string: text))
    }

    func chordDescription() -> String {
        return Harmony.describe(pitches: lastPitches).description
    }

    /// Keys from the Hable or any hardware keyboard. Returns true when the key was used.
    func handleKey(_ key: String, isEscape: Bool) -> Bool {
        if isEscape {
            onShowSettings?()
            return true
        }
        switch key {
        case "s":
            onShowSettings?()
        case "m":
            cycleMode(1)
            speak(mode.name)
        case "l":
            toggleBehavior()
            speak(behavior.name)
        case "]":
            shiftRoot(1)
            speak(PitchNames.spoken[rootPc])
        case "[":
            shiftRoot(-1)
            speak(PitchNames.spoken[rootPc])
        case ".":
            cycleScale(1)
            speak(scale.name)
        case ",":
            cycleScale(-1)
            speak(scale.name)
        case "r":
            resetHome()
            speak("Home")
        case "c":
            speak(chordDescription())
        case "=":
            changeVolume(1)
            speak("Volume \(volume)")
        case "-":
            changeVolume(-1)
            speak("Volume \(volume)")
        default:
            return false
        }
        return true
    }
}
