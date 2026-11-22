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
    @Published var noteChange: Int = 0 { didSet { applyAudioSettings(); save() } }
    @Published var mode: HarmonyMode = .locked { didSet { resetHome(); applyAudioSettings(); save() } }
    @Published var scale: ScaleMode = .ionian { didSet { resetHome(); save() } }
    @Published var rootPc: Int = 0 { didSet { refreshIdleChord(); save() } }
    @Published var behavior: Behavior = .spring { didSet { save() } }
    @Published var sound: SoundType = .classic { didSet { applyAudioSettings(); save() } }
    @Published var volume: Int = 7 { didSet { applyAudioSettings(); save() } }
    @Published var brightness: Int = 5 { didSet { applyAudioSettings(); save() } }
    @Published var bloom: Int = 3 { didSet { applyAudioSettings(); save() } }
    @Published var chorus: Int = 4 { didSet { applyAudioSettings(); save() } }
    @Published var wave: Int = 8 { didSet { applyAudioSettings(); save() } }
    @Published var pulseWidth: Int = 5 { didSet { applyAudioSettings(); save() } }
    @Published var release: Int = 7 { didSet { applyAudioSettings(); save() } }
    @Published var driftTime: Int = 5 { didSet { save() } }
    @Published var reach: Int = 5 { didSet { save() } }
    @Published var octVoices: Int = 1 { didSet { applyAudioSettings(); save() } }
    @Published var octLevel: Int = 8 { didSet { applyAudioSettings(); save() } }
    @Published var choirVowels: Int = 0 { didSet { applyAudioSettings(); save() } }
    @Published var spread: Int = 5 { didSet { applyAudioSettings(); save() } }
    @Published var monoOut: Bool = false { didSet { applyAudioSettings(); save() } }
    @Published var mod: [Int] = Conductor.factoryMod { didSet { applyAudioSettings(); save() } }
    @Published var sweepSpeed: Int = 4 { didSet { applyAudioSettings(); save() } }
    @Published var audition = false
    @Published var auditionStretch = 0
    @Published var auditionPress = 0
    @Published var bassSound: Int = 0 { didSet { applyAudioSettings(); save() } }
    @Published var bassLevel: Int = 4 { didSet { applyAudioSettings(); save() } }
    @Published var midiChords: Int = 0 { didSet { applyMidi(); save() } }
    @Published var midiBass: Int = 0 { didSet { applyMidi(); save() } }
    @Published var midiChimes: Int = 0 { didSet { applyMidi(); save() } }
    @Published var bassOctave: Int = 1 { didSet { save() } }
    @Published var bassDecay: Int = 5 { didSet { applyAudioSettings(); save() } }
    @Published var pump: Int = 0 { didSet { applyAudioSettings(); save() } }
    @Published var bassStay: Bool = false { didSet { save() } }
    @Published var pulseBPM: Int = 0
    @Published var fmLevel: Int = 0 { didSet { applyAudioSettings(); save() } }
    @Published var fmRatio: Int = 0 { didSet { applyAudioSettings(); save() } }
    @Published var fmDepth: Int = 3 { didSet { applyAudioSettings(); save() } }
    @Published var sdDensity: Int = 0 { didSet { applyAudioSettings(); save() } }
    @Published var sdKind: Int = 0 { didSet { applyAudioSettings(); save() } }
    @Published var sdNotes: Int = 0 { didSet { applyAudioSettings(); save() } }
    @Published var sdLow: Int = 48 { didSet { applyAudioSettings(); save() } }
    @Published var sdRange: Int = 24 { didSet { applyAudioSettings(); save() } }
    @Published var sdLength: Int = 5 { didSet { applyAudioSettings(); save() } }
    @Published var sdBright: Int = 5 { didSet { applyAudioSettings(); save() } }
    @Published var reverbSize: Int = 1 { didSet { applyAudioSettings(); save() } }
    @Published var reverbAmt: Int = 4 { didSet { applyAudioSettings(); save() } }
    @Published var echoAmt: Int = 0 { didSet { applyAudioSettings(); save() } }
    @Published var echoTime: Int = 6 { didSet { applyAudioSettings(); save() } }
    @Published var echoFb: Int = 4 { didSet { applyAudioSettings(); save() } }
    @Published var shimmer: Int = 0 { didSet { applyAudioSettings(); save() } }
    @Published var tuning: Int = 0 { didSet { save() } }
    @Published var softness: Int = 8 { didSet { applyAudioSettings(); save() } }
    @Published var zBuzz: Int = 6 { didSet { applyAudioSettings(); save() } }
    @Published var zHiss: Int = 5 { didSet { applyAudioSettings(); save() } }
    @Published var zMetal: Int = 4 { didSet { applyAudioSettings(); save() } }
    @Published var sdLevel: Int = 3 { didSet { applyAudioSettings(); save() } }
    @Published var sdStrike: Int = 5 { didSet { applyAudioSettings(); save() } }
    @Published var sdAttack: Int = 5 { didSet { applyAudioSettings(); save() } }
    @Published var sdFollow: Bool = false { didSet { applyAudioSettings(); save() } }
    @Published var sdIdle: Bool = false { didSet { applyAudioSettings(); save() } }
    @Published var txDensity: Int = 0 { didSet { applyAudioSettings(); save() } }
    @Published var txMotion: Int = 1 { didSet { applyAudioSettings(); save() } }
    @Published var txSpeed: Int = 5 { didSet { applyAudioSettings(); save() } }
    @Published var txVary: Int = 4 { didSet { applyAudioSettings(); save() } }
    @Published var txSize: Int = 5 { didSet { applyAudioSettings(); save() } }
    @Published var txHiss: Int = 4 { didSet { applyAudioSettings(); save() } }
    @Published var txPegs: Int = 5 { didSet { applyAudioSettings(); save() } }
    @Published var txBody: Int = 6 { didSet { applyAudioSettings(); save() } }
    @Published var txSurface: Int = 0 { didSet { applyAudioSettings(); save() } }
    @Published var txLevel: Int = 3 { didSet { applyAudioSettings(); save() } }
    @Published var txIdle: Bool = false { didSet { applyAudioSettings(); save() } }
    @Published var stepKind: Int = 0 { didSet { save() } }
    @Published var pathStyle: PathStyle = .harmonic { didSet { resetHome(); save() } }
    @Published var presets: [SoundPreset] = []
    @Published var presetIndex = -1
    @Published var randomness = 5 { didSet { save() } }
    @Published var sus = 0
    @Published var octaveManual = 0.0
    @Published var inversion = 0
    @Published var viz = Viz()

    static let edgeWidth: CGFloat = 56

    static let destNames = ["brightness", "wave shape", "pulse width", "detune", "choir vowel", "octave layer", "chorus", "FM depth", "stardust density"]
    static let srcNames = ["bloom", "stretch", "press", "slow sweep"]
    /// Index destination * 4 + source. Bloom and stretch brightening and stretch detune match the older fixed behaviour.
    static var factoryMod: [Int] {
        var m = [Int](repeating: 0, count: 36)
        m[0 * 4 + 0] = 10
        m[0 * 4 + 1] = 10
        m[0 * 4 + 3] = 2
        m[3 * 4 + 1] = 10
        m[4 * 4 + 0] = 10
        return m
    }
    static let edgeTop: CGFloat = 80
    static let edgeBottom: CGFloat = 110

    var onShowSettings: (() -> Void)?

    private let synth = Synth()
    private lazy var midi = MidiOut(synth: synth)
    private var gateOn = false
    private let speaker = AVSpeechSynthesizer()
    private let tick = UIImpactFeedbackGenerator(style: .rigid)

    // Home chord state
    private var lockedBase = Harmony.lockedHome
    private var stepDegBase = Harmony.lockedHome
    private var stepSemiBase = [0, 4, 7, 12]
    private var homeMinor = false

    // Touch state
    private var active = false
    private var center = CGPoint.zero
    private var unit = 50.0
    private var curSector = 0
    private var curStep = 0
    private var curT = 0.0
    private var curFinger = CGPoint.zero
    private var lastBucket = 0
    private let landmarkTick = UIImpactFeedbackGenerator(style: .heavy)
    private var lastBPM = 110
    private var undoSnapshot: SoundPreset?
    private let susTick = UIImpactFeedbackGenerator(style: .rigid)
    private var tapTimes: [TimeInterval] = []
    private var pulseFromTap = false
    private var radiusBase = 10.0
    private var radiusEMA = 10.0
    private var radiusSamples = 0
    private var lastPitches: [Int] = []
    private var lastRaw: [Double] = [0, 4, 7, 12]
    private let flickTick = UIImpactFeedbackGenerator(style: .medium)
    private let rootTick = UIImpactFeedbackGenerator(style: .heavy)
    private let edgeTick = UISelectionFeedbackGenerator()
    private let edgeLand = UIImpactFeedbackGenerator(style: .light)
    private var edgeStep = 0

    // Drift state
    private var driftTimer: Timer?
    private var driftStart = Date()
    private var driftT0 = 0.0
    private var driftSector = 0
    private var driftFinger = CGPoint.zero

    init() {
        let d = UserDefaults.standard
        func number(_ key: String, _ def: Int, _ lo: Int, _ hi: Int) -> Int {
            if d.object(forKey: key) == nil { return def }
            return min(hi, max(lo, d.integer(forKey: key)))
        }
        mode = HarmonyMode(rawValue: number("mode", 0, 0, 2)) ?? .locked
        scale = ScaleMode(rawValue: number("scale", 0, 0, 5)) ?? .ionian
        rootPc = number("root", 0, 0, 11)
        behavior = Behavior(rawValue: number("behavior", 0, 0, 2)) ?? .spring
        sound = SoundType(rawValue: number("sound", 0, 0, SoundType.allCases.count - 1)) ?? .classic
        volume = number("volume", 7, 1, 10)
        brightness = number("brightness", 5, 1, 10)
        bloom = number("bloom", 3, 0, 10)
        chorus = number("chorus", 4, 0, 10)
        wave = number("wave", 8, 0, 12)
        pulseWidth = number("pulseWidth", 5, 1, 9)
        release = number("release", 7, 0, 10)
        octVoices = number("octVoices", 1, 0, 2)
        choirVowels = number("choirVowels", 0, 0, 3)
        spread = number("spread", 5, 0, 10)
        monoOut = number("monoOut", 0, 0, 1) == 1
        octLevel = number("octLevel", 8, 1, 10)
        if d.object(forKey: "octDefaultsV2") == nil {
            octVoices = 1
            octLevel = 8
            d.set(true, forKey: "octDefaultsV2")
        }
        driftTime = number("driftTime", 5, 1, 10)
        reach = number("reach", 5, 1, 10)
        sweepSpeed = number("sweepSpeed", 4, 1, 10)
        bassSound = number("bassSound", 0, 0, 2)
        bassLevel = number("bassLevel", 4, 0, 10)
        bassOctave = number("bassOctave", 1, 0, 2)
        midiChords = number("midiChords", 0, 0, 16)
        midiBass = number("midiBass", 0, 0, 16)
        midiChimes = number("midiChimes", 0, 0, 16)
        bassDecay = number("bassDecay", 5, 1, 10)
        pump = number("pump", 0, 0, 10)
        bassStay = number("bassStay", 0, 0, 1) == 1
        stepKind = number("stepKind", 0, 0, 1)
        noteChange = number("noteChange", 0, 0, 1)
        pathStyle = PathStyle(rawValue: number("pathStyle", 0, 0, 2)) ?? .harmonic
        fmLevel = number("fmLevel", 0, 0, 10)
        fmRatio = number("fmRatio", 0, 0, 6)
        fmDepth = number("fmDepth", 3, 0, 10)
        sdDensity = number("sdDensity", 0, 0, 10)
        sdKind = number("sdKind", 0, 0, 9)
        sdNotes = number("sdNotes", 0, 0, 2)
        sdLow = number("sdLowS", 48, 0, 60)
        sdRange = number("sdSpanS", 24, 7, 48)
        sdLength = number("sdLength", 5, 1, 10)
        sdBright = number("sdBright", 5, 0, 10)
        sdLevel = number("sdLevel", 3, 0, 10)
        if d.object(forKey: "sdLevelV2") == nil {
            sdLevel = 3
            d.set(true, forKey: "sdLevelV2")
        }
        sdIdle = number("sdIdle", 0, 0, 1) == 1
        sdAttack = number("sdAttack", 5, 0, 10)
        txDensity = number("txDensity", 0, 0, 10)
        txMotion = number("txMotion", 1, 0, 4)
        txSpeed = number("txSpeed", 5, 1, 10)
        txVary = number("txVary", 4, 0, 10)
        txSize = number("txSize", 5, 0, 10)
        txHiss = number("txHiss", 4, 0, 10)
        txPegs = number("txPegs", 5, 0, 10)
        txBody = number("txBody", 6, 0, 10)
        txSurface = number("txSurface", 0, 0, 5)
        txLevel = number("txLevel", 3, 0, 10)
        txIdle = number("txIdle", 0, 0, 1) == 1
        sdStrike = number("sdStrike", 5, 0, 10)
        softness = number("softness", 8, 0, 10)
        if d.object(forKey: "softnessV2") == nil {
            softness = 8
            d.set(true, forKey: "softnessV2")
        }
        reverbSize = number("reverbSize", 1, 0, 3)
        reverbAmt = number("reverbAmt", 4, 0, 10)
        echoAmt = number("echoAmt", 0, 0, 10)
        echoTime = number("echoTime", 6, 1, 10)
        echoFb = number("echoFb", 4, 0, 10)
        shimmer = number("shimmer", 0, 0, 10)
        tuning = number("tuning", 0, 0, 1)
        zBuzz = number("zBuzz", 6, 0, 10)
        zHiss = number("zHiss", 5, 0, 10)
        zMetal = number("zMetal", 4, 0, 10)
        sdFollow = number("sdFollow", 0, 0, 1) == 1
        randomness = number("randomness", 5, 1, 10)
        if let data = d.data(forKey: "soundPresets"),
           let list = try? JSONDecoder().decode([SoundPreset].self, from: data) {
            presets = list
        }
        lastBPM = number("lastBPM", 110, 40, 220)
        if let saved = d.array(forKey: "modMatrix") as? [Int], saved.count == 28 || saved.count == 36 {
            mod = saved + [Int](repeating: 0, count: 36 - saved.count)
        } else {
            var m = Conductor.factoryMod
            m[0 * 4 + 1] = number("tensionBright", 10, 0, 10)
            m[3 * 4 + 1] = number("stretchDetune", 10, 0, 10)
            m[1 * 4 + 1] = number("stretchWave", 0, 0, 10)
            m[4 * 4 + 1] = number("stretchVowel", 0, 0, 10)
            m[5 * 4 + 0] = number("octBloom", 0, 0, 10)
            m[5 * 4 + 1] = number("octStretch", 0, 0, 10)
            mod = m
        }
        homeMinor = scale.tonicIsMinor
        applyAudioSettings()
    }

    private var batching = false

    private func save() {
        if batching { return }
        let d = UserDefaults.standard
        d.set(mode.rawValue, forKey: "mode")
        d.set(scale.rawValue, forKey: "scale")
        d.set(rootPc, forKey: "root")
        d.set(behavior.rawValue, forKey: "behavior")
        d.set(sound.rawValue, forKey: "sound")
        d.set(volume, forKey: "volume")
        d.set(brightness, forKey: "brightness")
        d.set(bloom, forKey: "bloom")
        d.set(chorus, forKey: "chorus")
        d.set(wave, forKey: "wave")
        d.set(pulseWidth, forKey: "pulseWidth")
        d.set(release, forKey: "release")
        d.set(octVoices, forKey: "octVoices")
        d.set(mod, forKey: "modMatrix")
        d.set(sweepSpeed, forKey: "sweepSpeed")
        d.set(bassSound, forKey: "bassSound")
        d.set(bassLevel, forKey: "bassLevel")
        d.set(bassOctave, forKey: "bassOctave")
        d.set(midiChords, forKey: "midiChords")
        d.set(midiBass, forKey: "midiBass")
        d.set(midiChimes, forKey: "midiChimes")
        d.set(bassDecay, forKey: "bassDecay")
        d.set(pump, forKey: "pump")
        d.set(bassStay ? 1 : 0, forKey: "bassStay")
        d.set(pathStyle.rawValue, forKey: "pathStyle")
        d.set(stepKind, forKey: "stepKind")
        d.set(noteChange, forKey: "noteChange")
        d.set(fmLevel, forKey: "fmLevel")
        d.set(fmRatio, forKey: "fmRatio")
        d.set(fmDepth, forKey: "fmDepth")
        d.set(sdDensity, forKey: "sdDensity")
        d.set(sdKind, forKey: "sdKind")
        d.set(sdNotes, forKey: "sdNotes")
        d.set(sdLow, forKey: "sdLowS")
        d.set(sdRange, forKey: "sdSpanS")
        d.set(sdLength, forKey: "sdLength")
        d.set(sdBright, forKey: "sdBright")
        d.set(sdLevel, forKey: "sdLevel")
        d.set(sdIdle ? 1 : 0, forKey: "sdIdle")
        d.set(sdAttack, forKey: "sdAttack")
        d.set(txDensity, forKey: "txDensity")
        d.set(txMotion, forKey: "txMotion")
        d.set(txSpeed, forKey: "txSpeed")
        d.set(txVary, forKey: "txVary")
        d.set(txSize, forKey: "txSize")
        d.set(txHiss, forKey: "txHiss")
        d.set(txPegs, forKey: "txPegs")
        d.set(txBody, forKey: "txBody")
        d.set(txSurface, forKey: "txSurface")
        d.set(txLevel, forKey: "txLevel")
        d.set(txIdle ? 1 : 0, forKey: "txIdle")
        d.set(sdStrike, forKey: "sdStrike")
        d.set(softness, forKey: "softness")
        d.set(reverbSize, forKey: "reverbSize")
        d.set(reverbAmt, forKey: "reverbAmt")
        d.set(echoAmt, forKey: "echoAmt")
        d.set(echoTime, forKey: "echoTime")
        d.set(echoFb, forKey: "echoFb")
        d.set(shimmer, forKey: "shimmer")
        d.set(tuning, forKey: "tuning")
        d.set(zBuzz, forKey: "zBuzz")
        d.set(zHiss, forKey: "zHiss")
        d.set(zMetal, forKey: "zMetal")
        d.set(sdFollow ? 1 : 0, forKey: "sdFollow")
        d.set(randomness, forKey: "randomness")
        d.set(lastBPM, forKey: "lastBPM")
        d.set(choirVowels, forKey: "choirVowels")
        d.set(spread, forKey: "spread")
        d.set(monoOut ? 1 : 0, forKey: "monoOut")
        d.set(octLevel, forKey: "octLevel")
        d.set(driftTime, forKey: "driftTime")
        d.set(reach, forKey: "reach")
    }

    private func applyAudioSettings() {
        if batching { return }
        let v = Double(volume) / 10.0
        synth.setMaster(v * v * 1.2)
        synth.setBrightness(Double(brightness - 1) / 9.0)
        synth.setSound(sound.rawValue)
        synth.setBloom(bloom == 0 ? 0 : 1.2 * pow(1.38, Double(bloom - 3)))
        synth.setSoftness(Double(softness))
        synth.setSnap(noteChange == 0 && mode != .free)
        synth.setReverb(size: reverbSize, wet: Double(reverbAmt) * 8.0)
        synth.setEcho(wet: Double(echoAmt) * 6.0, time: 0.12 * pow(1.28, Double(echoTime)), feedback: Double(echoFb) * 10.0)
        synth.setShimmer(Double(shimmer) / 10.0)
        synth.setZephyr(buzz: Double(zBuzz) / 10.0, hiss: Double(zHiss) / 10.0, metal: Double(zMetal) / 10.0)
        synth.setChorus(Double(chorus) / 10.0)
        synth.setWave(Double(wave) / 4.0)
        synth.setPulseWidth(Double(pulseWidth) / 10.0)
        synth.setReleaseTime(0.03 * pow(1.6, Double(release)))
        synth.setOctaveVoices(octVoices)
        synth.setOctaveLevel(Double(octLevel) / 10.0)
        synth.setOctaveManual(octaveManual)
        synth.setModulation(mod)
        synth.setSweepHz(0.04 * pow(1.42, Double(sweepSpeed)))
        synth.setBassKind(bassSound)
        synth.setBassLevel(Double(bassLevel) / 10.0)
        synth.setBassDecay(0.08 * pow(1.3, Double(bassDecay)))
        synth.setPump(Double(pump) / 12.0)
        synth.setFM(level: Double(fmLevel) / 10.0, ratio: Conductor.fmRatios[fmRatio], depth: Double(fmDepth) * 0.6)
        let rate: Double = sdDensity == 0 ? 0 : 0.15 * pow(1.55, Double(sdDensity))
        synth.setStardust(rate: rate, kind: sdKind, lowNote: 36 + sdLow,
                          length: 0.4 * pow(1.26, Double(sdLength)), bright: 0.3 + 0.14 * Double(sdBright),
                          level: Double(sdLevel) / 10.0, idle: sdIdle)
        synth.setStardustAttack(Double(sdAttack), follow: sdFollow)
        let txRate: Double = txDensity == 0 ? 0 : 6 * pow(1.5, Double(txDensity))
        synth.setTexture(rate: txRate, mode: txMotion, period: 24 * pow(0.78, Double(txSpeed - 1)),
                         vary: Double(txVary) / 10.0, size: 1200 * pow(5.5, Double(10 - txSize) / 10.0),
                         hiss: Double(txHiss) / 10.0 * 5, body: Double(txBody) / 10.0,
                         surface: txSurface, level: Double(txLevel) / 10.0, idle: txIdle, pegs: Double(txPegs))
        synth.setMidiTargets(chords: midiChords, bass: midiBass, chimes: midiChimes)
        midi.setRunning(midiChords > 0 || midiBass > 0 || midiChimes > 0)
        synth.setStardustStrike(Double(sdStrike))
        synth.setStardustSpan(sdRange)
        updateStardustMask()
        synth.setChoirVowels(choirVowels)
        synth.setSpread(Double(spread) / 10.0)
        synth.setMono(monoOut)
    }

    var waveName: String {
        let names = ["Sine", "Triangle", "Saw", "Pulse"]
        let k = wave / 4
        let r = wave % 4
        if r == 0 { return names[k] }
        return "\(names[k]) toward \(names[k + 1]), \(r) of 4"
    }

    func startAudio() { synth.start() }

    func allNotesOff() {
        if pulseFromTap { setPulseBPM(0) }
        stopDrift()
        active = false
        gate(false)
        viz = Viz()
    }

    // MARK: Home chord

    func resetHome() {
        resetAccompanimentLeading()
        inversion = 0
        lockedBase = Harmony.lockedHome
        stepDegBase = Harmony.lockedHome
        stepSemiBase = [0, Harmony.degreePitch(2, scale), Harmony.degreePitch(4, scale), 12]
        homeMinor = scale.tonicIsMinor
        refreshIdleChord()
    }

    private var chromBase: [Int] { homeMinor ? Harmony.minorHome : Harmony.majorHome }
    private var table: [[[Int]]] { homeMinor ? PathTables.minor : PathTables.major }

    private var rootMidi: Double {
        Double(rootPc <= 6 ? 48 + rootPc : 36 + rootPc)
    }

    private func gate(_ on: Bool) {
        synth.setGate(on)
        gateOn = on
        updateMidiChord()
    }

    private func updateMidiChord() {
        let sounding: Bool = gateOn && midiChords > 0
        midi.setChord(channel: midiChords, notes: sounding ? Set(lastPitches) : [])
    }

    private func applyMidi() {
        synth.setMidiTargets(chords: midiChords, bass: midiBass, chimes: midiChimes)
        midi.setRunning(midiChords > 0 || midiBass > 0 || midiChimes > 0)
        updateMidiChord()
    }

    static func midiTargetName(_ n: Int) -> String { return n == 0 ? "Internal sound" : "MIDI channel \(n)" }
    func changeMidiChords(_ d: Int) { midiChords = ((midiChords + d) % 17 + 17) % 17 }
    func changeMidiBass(_ d: Int) { midiBass = ((midiBass + d) % 17 + 17) % 17 }
    func changeMidiChimes(_ d: Int) { midiChimes = ((midiChimes + d) % 17 + 17) % 17 }

    private func refreshIdleChord() {
        if !active && driftTimer == nil {
            lastPitches = pitchesFor(offsets: offsets(step: 0, t: 0, sector: 0))
            updateStardustMask()
        }
    }

    // MARK: Chord math

    /// Voice stepping. Pull left or right to pick the voice (bass on the far left, top on the far right) and
    /// up or down to say which way it moves. Each ring moves that one voice one more step.
    /// Sectors of 45 degrees from east, counter-clockwise: top up, fifth up, third up, bass up,
    /// bass down, third down, fifth down, top down.
    static let stepMoves: [(voice: Int, dir: Int)] = [(3, 1), (2, 1), (1, 1), (0, 1), (0, -1), (1, -1), (2, -1), (3, -1)]

    private func stepVector(_ n: Int, _ sector: Int) -> [Int] {
        let move = Conductor.stepMoves[sector % 8]
        if stepKind == 0 {
            var degs = stepDegBase
            degs[move.voice] += move.dir * n
            return degs.map { Harmony.degreePitch($0, scale) }
        }
        var semis = stepSemiBase
        semis[move.voice] += move.dir * n
        return semis
    }

    // Accompaniment keeps track of what is sounding so each new chord is voiced close to the last one.
    private var accSoundBass = 0
    private var accSoundUpper: [Int] = [4, 7, 12]
    private var accAnchorBass = 0
    private var accAnchorUpper: [Int] = [4, 7, 12]
    private var accAnchorSector = -1

    private func resetAccompanimentLeading() {
        accSoundBass = 0
        accSoundUpper = Accompaniment.upperHome(scale)
        accAnchorBass = 0
        accAnchorUpper = accSoundUpper
        accAnchorSector = -1
    }

    private func accompanimentOffsets(step n: Int, t: Double, sector: Int) -> [Double] {
        let ref: Int = mode == .free ? Int(min(t, Double(Harmony.maxSteps))) : n
        if ref == 0 || sector != accAnchorSector {
            accAnchorBass = accSoundBass
            accAnchorUpper = accSoundUpper
            accAnchorSector = ref == 0 ? -1 : sector
        }
        var result: [Int] = []
        var blended: [Double] = []
        if mode == .free {
            let tc = min(t, Double(Harmony.maxSteps))
            let lo = min(Int(tc), Harmony.maxSteps - 1)
            let a = Accompaniment.voicing(scale: scale, sector: sector, ring: lo, anchorBass: accAnchorBass, anchorUpper: accAnchorUpper)
            let b = Accompaniment.voicing(scale: scale, sector: sector, ring: lo + 1, anchorBass: accAnchorBass, anchorUpper: accAnchorUpper)
            blended = Harmony.blend(a, b, tc - Double(lo))
            result = (tc - Double(lo)) < 0.5 ? a : b
        } else {
            result = Accompaniment.voicing(scale: scale, sector: sector, ring: n, anchorBass: accAnchorBass, anchorUpper: accAnchorUpper)
            blended = result.map { Double($0) }
        }
        accSoundBass = result[0]
        accSoundUpper = Array(result[1...3])
        return blended
    }

    /// Chord journeys reaches eight rings in every harmony mode; the other path styles stop at four.
    private var ringLimit: Int { return pathStyle == .harmonic ? Harmony.journeyRings : Harmony.maxSteps }

    /// Rings 1 to 4 are one unit apart as before; the outer rings of a long journey are packed closer so eight fit on a phone.
    private func ringCoordinate(_ u: Double) -> Double {
        if ringLimit == Harmony.maxSteps || u <= Double(Harmony.maxSteps) { return u }
        return Double(Harmony.maxSteps) + (u - Double(Harmony.maxSteps)) / 0.45
    }

    /// True when the sounding chord is a root-position triad of the key (I, ii, iii, IV, V, vi or vii).
    private func isKeyChord() -> Bool {
        guard let low = lastPitches.min() else { return false }
        if mode == .locked {
            // over the drone the bass stays put, so it is the three upper voices that make the chord
            var upper = Set<Int>()
            for p in lastPitches.dropFirst() { upper.insert(((p % 12) + 12) % 12) }
            for d in 0..<7 {
                let a = (rootPc + Harmony.degreePitch(d, scale)) % 12
                let b = (rootPc + Harmony.degreePitch(d + 2, scale)) % 12
                let c = (rootPc + Harmony.degreePitch(d + 4, scale)) % 12
                if upper == Set([a, b, c]) { return true }
            }
            return false
        }
        var pcs = Set<Int>()
        for p in lastPitches { pcs.insert(((p % 12) + 12) % 12) }
        let bass = ((low % 12) + 12) % 12
        for d in 0..<7 {
            let a = (rootPc + Harmony.degreePitch(d, scale)) % 12
            let b = (rootPc + Harmony.degreePitch(d + 2, scale)) % 12
            let c = (rootPc + Harmony.degreePitch(d + 4, scale)) % 12
            if pcs == Set([a, b, c]) && bass == a { return true }
        }
        return false
    }

    private func offsets(step n: Int, t: Double, sector: Int) -> [Double] {
        if pathStyle == .voiceStepping {
            if mode == .free {
                let tc = min(t, Double(Harmony.maxSteps))
                let lo = min(Int(tc), Harmony.maxSteps - 1)
                return Harmony.blend(stepVector(lo, sector), stepVector(lo + 1, sector), tc - Double(lo))
            }
            return stepVector(n, sector).map { Double($0) }
        }
        if pathStyle == .accompaniment {
            return accompanimentOffsets(step: n, t: t, sector: sector)
        }
        switch mode {
        case .locked:
            let d = Harmony.apply(base: lockedBase, steps: PathTables.locked[sector], count: n)
            return d.map { Double(Harmony.degreePitch($0, scale)) }
        case .wander:
            return Harmony.apply(base: chromBase, steps: table[sector], count: n).map { Double($0) }
        case .free:
            let tc = min(t, Double(ringLimit))
            let lo = min(Int(tc), ringLimit - 1)
            let a = Harmony.apply(base: chromBase, steps: table[sector], count: lo)
            let b = Harmony.apply(base: chromBase, steps: table[sector], count: lo + 1)
            return Harmony.blend(a, b, tc - Double(lo))
        }
    }

    /// Inversion: raise the lowest notes an octave (positive) or lower the highest (negative).
    /// In Locked mode the bass stays on the drone root and only the upper voices turn over.
    private func voiced(_ raw: [Double]) -> [Double] {
        var out = raw
        if inversion != 0 {
            let keepBass: Bool = mode == .locked && pathStyle == .harmonic
            var idx: [Int] = keepBass ? [1, 2, 3] : [0, 1, 2, 3]
            idx.sort { raw[$0] < raw[$1] }
            if inversion > 0 {
                for j in 0..<min(inversion, idx.count) { out[idx[j]] += 12 }
            } else {
                for j in 0..<min(-inversion, idx.count) { out[idx[idx.count - 1 - j]] -= 12 }
            }
        }
        if sus != 0 { out = suspended(out) }
        return out
    }

    /// Replaces the third of a recognised chord with the 4th (sus4) or the 2nd (sus2).
    private func suspended(_ offs: [Double]) -> [Double] {
        let pitches: [Int] = offs.map { Int((rootMidi + $0).rounded()) }
        let info = Harmony.describe(pitches: pitches)
        if !info.recognized { return offs }
        var res = offs
        for i in 0..<res.count {
            let rel = ((pitches[i] - info.rootPc) % 12 + 12) % 12
            if rel == 3 || rel == 4 {
                let goal = sus == 2 ? 2 : 5
                res[i] += Double(goal - rel)
            }
        }
        return res
    }

    private func pitchesFor(offsets: [Double]) -> [Int] {
        return voiced(offsets).map { Int((rootMidi + $0).rounded()) }
    }

    /// Cents each pitch class sits from equal temperament when tuned to pure ratios above the chord root (5-limit).
    private static let pureCents: [Double] = [0, 11.73, 3.91, 15.64, -13.69, -1.96, -9.78, 1.96, 13.69, -15.64, -3.91, -11.73]

    private func tunedNotes(_ v: [Double]) -> [Double] {
        if tuning == 0 { return v.map { rootMidi + $0 } }
        let pitches: [Int] = v.map { Int((rootMidi + $0).rounded()) }
        let info = Harmony.describe(pitches: pitches)
        let root: Int = info.recognized ? info.rootPc : rootPc
        var out: [Double] = []
        for i in 0..<v.count {
            let rel = ((pitches[i] - root) % 12 + 12) % 12
            out.append(rootMidi + v[i] + Conductor.pureCents[rel] / 100.0)
        }
        return out
    }

    private func push(offsets: [Double], jump: Bool) {
        lastRaw = offsets
        let v = voiced(offsets)
        let tuned: [Double] = tunedNotes(v)
        synth.setNotes(tuned, jump: jump)
        lastPitches = v.map { Int((rootMidi + $0).rounded()) }
        updateStardustMask()
        updateMidiChord()
        let lowest: Double = tuned.min() ?? rootMidi
        synth.setBassNote(lowest - Double(bassOctave) * 12)
    }

    // MARK: Touch

    private func updatePress(_ r: Double) {
        radiusEMA += (r - radiusEMA) * 0.25
        if radiusSamples < 6 {
            radiusBase = (radiusBase * Double(radiusSamples) + r) / Double(radiusSamples + 1)
            radiusSamples += 1
        }
        let rel = (radiusEMA - radiusBase) / max(1.0, radiusBase * 0.5)
        synth.setPress(min(1.0, max(0.0, rel)))
    }

    func touchBegan(at p: CGPoint, size: CGSize, radius: Double) {
        stopDrift()
        radiusBase = max(1.0, radius)
        radiusEMA = radiusBase
        radiusSamples = 1
        synth.setPress(0)
        active = true
        center = p
        curFinger = p
        let factor = 0.6 + 0.1 * Double(reach)
        unit = max(40.0, Double(min(size.width, size.height)) * 0.12) * factor
        curSector = 0
        curStep = 0
        curT = 0
        lastBucket = 0
        tick.prepare()
        resetAccompanimentLeading()
        synth.setGlide(mode == .free ? 0.02 : 0.05)
        synth.setTension(0)
        push(offsets: offsets(step: 0, t: 0, sector: 0), jump: true)
        gate(true)
        viz = Viz(active: true, center: p, finger: p, sector: 0, tension: 0)
    }

    func touchMoved(to p: CGPoint, radius: Double) {
        guard active else { return }
        updatePress(radius)
        curFinger = p
        let dx = Double(p.x - center.x)
        let dy = Double(p.y - center.y)
        let t = ringCoordinate(hypot(dx, dy) / unit)
        curT = t

        if t > 0.35 {
            var ang = atan2(-dy, dx) * 180.0 / Double.pi
            if ang < 0 { ang += 360 }
            let width: Double = pathStyle == .harmonic ? 60.0 : 45.0
            let count: Int = pathStyle == .harmonic ? 6 : 8
            let shift: Double = pathStyle == .voiceStepping ? 0.5 : 0.0
            let nearest = ((Int((ang / width - shift).rounded()) % count) + count) % count
            if nearest != curSector {
                var diff = abs(ang - (Double(curSector) + shift) * width)
                if diff > 180 { diff = 360 - diff }
                if diff > width / 2 + 8 { curSector = nearest }
            }
        }

        let oldStep = curStep
        while curStep < ringLimit && t > Double(curStep) + 0.65 { curStep += 1 }
        while curStep > 0 && t < Double(curStep) - 0.65 { curStep -= 1 }

        let bucket = min(Int(t), ringLimit)
        let changed = mode == .free ? bucket != lastBucket : curStep != oldStep
        lastBucket = bucket

        let tension = min(t, Double(Harmony.maxSteps)) / Double(Harmony.maxSteps)
        synth.setTension(tension)
        push(offsets: offsets(step: curStep, t: t, sector: curSector), jump: false)
        if changed {
            if pathStyle == .harmonic && mode != .free && isKeyChord() {
                landmarkTick.impactOccurred()
            } else {
                tick.impactOccurred(intensity: CGFloat(min(1.0, 0.45 + 0.15 * Double(min(bucket, 4)))))
            }
        }
        viz = Viz(active: true, center: center, finger: p, sector: curSector, tension: tension)
    }

    func touchEnded() {
        guard active else { return }
        active = false
        synth.setPress(0)
        if pulseFromTap && !bassStay && !(behavior == .drift && curT > 0.5) { setPulseBPM(0) }
        if behavior == .drift && curT > 0.5 {
            startDrift()
            return
        }
        gate(false)
        if behavior == .latch { commit() }
        viz = Viz()
        refreshIdleChord()
    }

    private func commit() {
        if pathStyle == .accompaniment { return }
        if pathStyle == .voiceStepping {
            let steps = mode == .free ? Int(min(curT, Double(Harmony.maxSteps)).rounded()) : curStep
            if steps == 0 { return }
            let move = Conductor.stepMoves[curSector % 8]
            if stepKind == 0 {
                stepDegBase[move.voice] += move.dir * steps
            } else {
                stepSemiBase[move.voice] += move.dir * steps
            }
            return
        }
        let n = mode == .free ? Int(min(curT, Double(ringLimit)).rounded()) : curStep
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

    // MARK: Second finger and left edge

    func flick(up: Bool) {
        let next = min(2, max(-2, inversion + (up ? 1 : -1)))
        if next == inversion { return }
        inversion = next
        if inversion == 0 { rootTick.impactOccurred() } else { flickTick.impactOccurred() }
        if active || driftTimer != nil {
            push(offsets: lastRaw, jump: false)
        } else {
            refreshIdleChord()
        }
    }

    func edgeBegan(y: CGFloat, height: CGFloat) {
        edgeTick.prepare()
        edgeLand.impactOccurred()
        edgeMoved(y: y, height: height)
    }

    func edgeMoved(y: CGFloat, height: CGFloat) {
        let lo = Conductor.edgeTop
        let hi = max(lo + 50, height - Conductor.edgeBottom)
        let amount = min(1.0, max(0.0, Double((hi - y) / (hi - lo))))
        octaveManual = amount
        synth.setOctaveManual(amount)
        let step = Int((amount * 10).rounded())
        if step != edgeStep {
            edgeStep = step
            edgeTick.selectionChanged()
        }
    }

    var inversionName: String {
        switch inversion {
        case 1: return "First inversion"
        case 2: return "Second inversion"
        case -1: return "Top note down an octave"
        case -2: return "Top two notes down an octave"
        default: return "Root position"
        }
    }

    func changeInversion(_ d: Int) {
        flick(up: d > 0)
    }

    // MARK: Drift

    private func startDrift() {
        driftStart = Date()
        driftT0 = min(curT, Double(ringLimit))
        driftSector = curSector
        driftFinger = curFinger
        let timer = Timer(timeInterval: 1.0 / 40.0, repeats: true) { [weak self] _ in
            self?.driftTick()
        }
        RunLoop.main.add(timer, forMode: .common)
        driftTimer = timer
    }

    private func driftTick() {
        let seconds = max(0.5, Double(driftTime) * 0.8)
        let p = min(1.0, Date().timeIntervalSince(driftStart) / seconds)
        let s = p * p * (3 - 2 * p)
        let tv = driftT0 * (1 - s)
        let step = min(ringLimit, Int((tv + 0.5).rounded(.down)))
        let tension = min(tv, Double(Harmony.maxSteps)) / Double(Harmony.maxSteps)
        synth.setTension(tension)
        push(offsets: offsets(step: step, t: tv, sector: driftSector), jump: false)
        let k = CGFloat(1 - s)
        let finger = CGPoint(x: center.x + (driftFinger.x - center.x) * k,
                             y: center.y + (driftFinger.y - center.y) * k)
        viz = Viz(active: true, center: center, finger: finger, sector: driftSector, tension: tension)
        if p >= 1 {
            stopDrift()
            gate(false)
            if pulseFromTap && !bassStay { setPulseBPM(0) }
            viz = Viz()
            refreshIdleChord()
        }
    }

    private func stopDrift() {
        driftTimer?.invalidate()
        driftTimer = nil
    }

    // MARK: Settings changes

    private func wrap(_ v: Int, _ count: Int) -> Int { ((v % count) + count) % count }

    func cycleMode(_ d: Int) { mode = HarmonyMode(rawValue: wrap(mode.rawValue + d, HarmonyMode.allCases.count)) ?? mode }
    func cycleScale(_ d: Int) { scale = ScaleMode(rawValue: wrap(scale.rawValue + d, ScaleMode.allCases.count)) ?? scale }
    func cycleSound(_ d: Int) { sound = SoundType(rawValue: wrap(sound.rawValue + d, SoundType.allCases.count)) ?? sound }
    func cycleBehavior(_ d: Int) { behavior = Behavior(rawValue: wrap(behavior.rawValue + d, Behavior.allCases.count)) ?? behavior }
    func shiftRoot(_ d: Int) { rootPc = wrap(rootPc + d, 12) }
    func changeVolume(_ d: Int) { volume = min(10, max(1, volume + d)) }
    func changeBrightness(_ d: Int) { brightness = min(10, max(1, brightness + d)) }
    func changeBloom(_ d: Int) { bloom = min(10, max(0, bloom + d)) }
    func changeChorus(_ d: Int) { chorus = min(10, max(0, chorus + d)) }
    func changeWave(_ d: Int) { wave = min(12, max(0, wave + d)) }
    func changePulseWidth(_ d: Int) { pulseWidth = min(9, max(1, pulseWidth + d)) }
    func changeRelease(_ d: Int) { release = min(10, max(0, release + d)) }
    func cycleOctVoices(_ d: Int) { octVoices = ((octVoices + d) % 3 + 3) % 3 }
    func changeOctLevel(_ d: Int) { octLevel = min(10, max(1, octLevel + d)) }
    var octVoicesName: String {
        switch octVoices {
        case 1: return "Top two notes"
        case 2: return "All notes"
        default: return "Top note"
        }
    }

    func changeChoirVowels(_ d: Int) { choirVowels = ((choirVowels + d) % 4 + 4) % 4 }
    func changeSpread(_ d: Int) { spread = min(10, max(0, spread + d)) }
    func toggleOutput(_ d: Int) { monoOut.toggle() }
    var choirVowelsName: String {
        switch choirVowels {
        case 1: return "Ee to Ah"
        case 2: return "Oh to Ee"
        case 3: return "Ah to Oo"
        default: return "Oo to Ah"
        }
    }

    func changeSweepSpeed(_ d: Int) { sweepSpeed = min(10, max(1, sweepSpeed + d)) }
    func changeAuditionStretch(_ d: Int) {
        auditionStretch = min(10, max(0, auditionStretch + d))
        if audition { synth.setTension(Double(auditionStretch) / 10.0) }
    }
    func changeAuditionPress(_ d: Int) {
        auditionPress = min(10, max(0, auditionPress + d))
        if audition { synth.setPress(Double(auditionPress) / 10.0) }
    }

    func setMod(_ dest: Int, _ src: Int, _ value: Int) {
        var m = mod
        m[dest * 4 + src] = min(10, max(-10, value))
        mod = m
    }
    func factoryMods() { mod = Conductor.factoryMod }
    func clearMods() { mod = [Int](repeating: 0, count: 36) }

    var modSummary: String {
        var parts: [String] = []
        for d in 0..<9 {
            for s in 0..<4 {
                let v = mod[d * 4 + s]
                if v != 0 {
                    let word: String = v > 0 ? "plus" : "minus"
                    parts.append(Conductor.srcNames[s] + " to " + Conductor.destNames[d] + " " + word + " " + String(abs(v)))
                }
            }
        }
        return parts.isEmpty ? "none" : parts.joined(separator: ", ")
    }

    /// Holds the tonic chord while you adjust settings so each change can be heard.
    func setAudition(_ on: Bool) {
        if on == audition { return }
        audition = on
        if on {
            stopDrift()
            active = false
            synth.start()
            synth.setGlide(0.05)
            synth.setTension(Double(auditionStretch) / 10.0)
            synth.setPress(Double(auditionPress) / 10.0)
            push(offsets: offsets(step: 0, t: 0, sector: 0), jump: true)
            gate(true)
        } else {
            gate(false)
            synth.setTension(0)
            synth.setPress(0)
        }
    }

    func secondTap(time: TimeInterval) {
        if let last = tapTimes.last, time - last > 1.6 { tapTimes.removeAll() }
        tapTimes.append(time)
        if tapTimes.count > 5 { tapTimes.removeFirst() }
        var bpm = 0
        if tapTimes.count >= 3 {
            var total = 0.0
            for i in 1..<tapTimes.count { total += tapTimes[i] - tapTimes[i - 1] }
            let avg = total / Double(tapTimes.count - 1)
            if avg >= 0.25 && avg <= 1.2 { bpm = Int((60.0 / avg).rounded()) }
        }
        if bpm > 0 {
            pulseFromTap = true
            setPulseBPM(bpm, rephase: true)
        }
        synth.triggerBass(velocity: 0.9)
    }

    func setPulseBPM(_ bpm: Int, rephase: Bool = true) {
        if bpm <= 0 {
            pulseBPM = 0
            pulseFromTap = false
            synth.setPulse(interval: 0, rephase: false)
        } else {
            let b = min(220, max(40, bpm))
            pulseBPM = b
            lastBPM = b
            synth.setPulse(interval: 60.0 / Double(b), rephase: rephase)
            save()
        }
    }

    func nudgePulse(_ d: Int) {
        if pulseBPM == 0 {
            if d > 0 { setPulseBPM(lastBPM) }
        } else {
            let n = pulseBPM + 2 * d
            if n < 40 { setPulseBPM(0) } else { setPulseBPM(n, rephase: false) }
        }
    }

    func togglePulse() {
        pulseFromTap = false
        setPulseBPM(pulseBPM == 0 ? lastBPM : 0)
    }

    var pulseText: String {
        return pulseBPM == 0 ? "Off" : "\(pulseBPM) beats per minute"
    }

    var bassOctaveName: String {
        switch bassOctave {
        case 0: return "Same octave"
        case 2: return "Two octaves below"
        default: return "One octave below"
        }
    }
    func cycleBassSound(_ d: Int) { bassSound = ((bassSound + d) % 3 + 3) % 3 }
    var bassSoundName: String {
        switch bassSound {
        case 1: return "Soft synth"
        case 2: return "Sine sub"
        default: return "Plucked"
        }
    }
    func changeBassLevel(_ d: Int) { bassLevel = min(10, max(0, bassLevel + d)) }
    func changeBassOctave(_ d: Int) { bassOctave = min(2, max(0, bassOctave + d)) }
    func changeBassDecay(_ d: Int) { bassDecay = min(10, max(1, bassDecay + d)) }
    func changePump(_ d: Int) { pump = min(10, max(0, pump + d)) }
    func toggleBassStay(_ d: Int) { bassStay.toggle() }

    // MARK: Suspend (second finger held still, then slid)

    func susBegan() {
        sus = 4
        susTick.impactOccurred()
        reapplyNow()
    }

    func susMoved(dy: CGFloat) {
        let want = dy > 22 ? 2 : 4
        if want != sus {
            sus = want
            susTick.impactOccurred(intensity: 0.6)
            reapplyNow()
        }
    }

    func susEnded() {
        if sus != 0 {
            sus = 0
            reapplyNow()
        }
    }

    private func reapplyNow() {
        if active || driftTimer != nil {
            push(offsets: lastRaw, jump: false)
        } else {
            refreshIdleChord()
        }
    }

    func cyclePathStyle(_ d: Int) {
        let all = PathStyle.allCases.count
        pathStyle = PathStyle(rawValue: ((pathStyle.rawValue + d) % all + all) % all) ?? .harmonic
    }

    func toggleNoteChange(_ d: Int) { noteChange = noteChange == 0 ? 1 : 0 }
    var noteChangeName: String { return noteChange == 0 ? "Clean, no sliding" : "Slide" }
    func toggleStepKind(_ d: Int) { stepKind = stepKind == 0 ? 1 : 0 }
    var stepKindName: String { return stepKind == 0 ? "Scale steps" : "Semitones" }

    // MARK: Saved sounds and the random sound

    func announce(_ text: String) {
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .announcement, argument: text)
        } else {
            speak(text)
        }
    }

    func currentSoundPreset(name: String) -> SoundPreset {
        let ints: [String: Int] = [
            "sound": sound.rawValue, "choirVowels": choirVowels, "wave": wave, "pulseWidth": pulseWidth,
            "bloom": bloom, "release": release, "chorus": chorus, "spread": spread,
            "brightness": brightness, "sweepSpeed": sweepSpeed, "octVoices": octVoices, "octLevel": octLevel,
            "bassSound": bassSound, "bassLevel": bassLevel, "bassDecay": bassDecay, "pump": pump,
            "fmLevel": fmLevel, "fmRatio": fmRatio, "fmDepth": fmDepth, "sdDensity": sdDensity,
            "sdKind": sdKind, "sdNotes": sdNotes, "sdLowS": sdLow, "sdSpanS": sdRange, "sdLength": sdLength,
            "sdBright": sdBright, "sdLevel": sdLevel, "sdAttack": sdAttack, "sdStrike": sdStrike, "sdFollow": sdFollow ? 1 : 0,
            "txDensity": txDensity, "txMotion": txMotion, "txSpeed": txSpeed, "txVary": txVary, "txSize": txSize,
            "txHiss": txHiss, "txPegs": txPegs, "txBody": txBody, "txSurface": txSurface, "txLevel": txLevel,
            "softness": softness, "zBuzz": zBuzz, "zHiss": zHiss, "zMetal": zMetal,
            "reverbSize": reverbSize, "reverbAmt": reverbAmt, "echoAmt": echoAmt, "echoTime": echoTime,
            "echoFb": echoFb, "shimmer": shimmer, "tuning": tuning
        ]
        return SoundPreset(name: name, ints: ints, mod: mod)
    }

    func applySound(ints: [String: Int], mod newMod: [Int]) {
        batching = true
        func pick(_ key: String, _ lo: Int, _ hi: Int) -> Int? {
            guard let x = ints[key] else { return nil }
            return min(hi, max(lo, x))
        }
        if let x = pick("sound", 0, SoundType.allCases.count - 1), let st = SoundType(rawValue: x) { sound = st }
        if let x = pick("choirVowels", 0, 3) { choirVowels = x }
        if let x = pick("wave", 0, 12) { wave = x }
        if let x = pick("pulseWidth", 1, 9) { pulseWidth = x }
        if let x = pick("bloom", 0, 10) { bloom = x }
        if let x = pick("release", 0, 10) { release = x }
        if let x = pick("chorus", 0, 10) { chorus = x }
        if let x = pick("spread", 0, 10) { spread = x }
        if let x = pick("brightness", 1, 10) { brightness = x }
        if let x = pick("sweepSpeed", 1, 10) { sweepSpeed = x }
        if let x = pick("octVoices", 0, 2) { octVoices = x }
        if let x = pick("octLevel", 1, 10) { octLevel = x }
        if let x = pick("bassSound", 0, 2) { bassSound = x }
        if let x = pick("bassLevel", 0, 10) { bassLevel = x }
        if let x = pick("bassDecay", 1, 10) { bassDecay = x }
        if let x = pick("pump", 0, 10) { pump = x }
        if newMod.count == 28 || newMod.count == 36 {
            mod = newMod + [Int](repeating: 0, count: 36 - newMod.count)
        }
        if let x = pick("fmLevel", 0, 10) { fmLevel = x }
        if let x = pick("fmRatio", 0, 6) { fmRatio = x }
        if let x = pick("fmDepth", 0, 10) { fmDepth = x }
        if let x = pick("sdDensity", 0, 10) { sdDensity = x }
        if let x = pick("sdKind", 0, 9) { sdKind = x }
        if let x = pick("sdNotes", 0, 2) { sdNotes = x }
        if let x = pick("sdLowS", 0, 60) { sdLow = x }
        if let x = pick("sdSpanS", 7, 48) { sdRange = x }
        if let x = pick("sdLength", 1, 10) { sdLength = x }
        if let x = pick("sdBright", 0, 10) { sdBright = x }
        if let x = pick("sdLevel", 0, 10) { sdLevel = x }
        if let x = pick("sdAttack", 0, 10) { sdAttack = x }
        if let x = pick("sdStrike", 0, 10) { sdStrike = x }
        if let x = pick("txDensity", 0, 10) { txDensity = x }
        if let x = pick("txMotion", 0, 4) { txMotion = x }
        if let x = pick("txSpeed", 1, 10) { txSpeed = x }
        if let x = pick("txVary", 0, 10) { txVary = x }
        if let x = pick("txSize", 0, 10) { txSize = x }
        if let x = pick("txHiss", 0, 10) { txHiss = x }
        if let x = pick("txPegs", 0, 10) { txPegs = x }
        if let x = pick("txBody", 0, 10) { txBody = x }
        if let x = pick("txSurface", 0, 5) { txSurface = x }
        if let x = pick("txLevel", 0, 10) { txLevel = x }
        if let x = pick("softness", 0, 10) { softness = x }
        if let x = pick("reverbSize", 0, 3) { reverbSize = x }
        if let x = pick("reverbAmt", 0, 10) { reverbAmt = x }
        if let x = pick("echoAmt", 0, 10) { echoAmt = x }
        if let x = pick("echoTime", 1, 10) { echoTime = x }
        if let x = pick("echoFb", 0, 10) { echoFb = x }
        if let x = pick("shimmer", 0, 10) { shimmer = x }
        if let x = pick("tuning", 0, 1) { tuning = x }
        if let x = pick("zBuzz", 0, 10) { zBuzz = x }
        if let x = pick("zHiss", 0, 10) { zHiss = x }
        if let x = pick("zMetal", 0, 10) { zMetal = x }
        if let x = pick("sdFollow", 0, 1) { sdFollow = x == 1 }
        batching = false
        applyAudioSettings()
        save()
    }

    private func savePresets() {
        if let data = try? JSONEncoder().encode(presets) {
            UserDefaults.standard.set(data, forKey: "soundPresets")
        }
    }

    /// Built-in sounds first, then the ones you saved.
    var library: [SoundPreset] { return FactoryPresets.all + presets }

    var presetName: String {
        let lib = library
        if presetIndex >= 0 && presetIndex < lib.count { return lib[presetIndex].name }
        return "None selected"
    }

    func saveNewPreset() {
        var same = 0
        for p in presets where p.name.hasPrefix(sound.name) { same += 1 }
        let p = currentSoundPreset(name: sound.name + " " + String(same + 1))
        presets.append(p)
        presetIndex = FactoryPresets.all.count + presets.count - 1
        savePresets()
        announce("Saved as " + p.name)
    }

    func replacePreset() {
        let u = presetIndex - FactoryPresets.all.count
        if u < 0 || u >= presets.count {
            announce("Built-in sounds cannot be replaced. Use save as a new sound.")
            return
        }
        let name = presets[u].name
        presets[u] = currentSoundPreset(name: name)
        savePresets()
        announce("Updated " + name)
    }

    func deletePreset() {
        let u = presetIndex - FactoryPresets.all.count
        if u < 0 || u >= presets.count {
            announce("Built-in sounds cannot be deleted.")
            return
        }
        let name = presets[u].name
        presets.remove(at: u)
        presetIndex = -1
        savePresets()
        announce("Deleted " + name)
    }

    func stepPreset(_ d: Int) {
        let lib = library
        if lib.isEmpty { return }
        if presetIndex < 0 {
            presetIndex = d > 0 ? 0 : lib.count - 1
        } else {
            presetIndex = (presetIndex + d + lib.count) % lib.count
        }
        let p = lib[presetIndex]
        applySound(ints: p.ints, mod: p.mod)
    }

    func randomSound() {
        undoSnapshot = currentSoundPreset(name: "previous")
        let r = SoundRandomizer.make(wildness: randomness)
        applySound(ints: r.ints, mod: r.mod)
        presetIndex = -1
        announce("Random sound: " + sound.name)
    }

    func undoRandom() {
        guard let u = undoSnapshot else { return }
        applySound(ints: u.ints, mod: u.mod)
        undoSnapshot = nil
        announce("Back to the previous sound")
    }

    func changeRandomness(_ d: Int) { randomness = min(10, max(1, randomness + d)) }

    // MARK: FM layer and stardust

    static let fmRatios: [Double] = [1.0, 2.0, 3.0, 4.0, 1.5, 3.5, 1.414]
    static let fmRatioNames = ["Same pitch", "Octave", "Octave and a fifth", "Two octaves", "Fifth", "Bell", "Soft bell"]
    static let sdKindNames = ["Stars", "Sprinkles", "Raindrops", "Dew drops", "Dust", "Tube chimes", "Wood", "Bamboo", "Singing bowls", "Bottle bells"]
    static let sdNotesNames = ["Chord tones", "Scale", "Pentatonic"]

    var fmRatioName: String { return Conductor.fmRatioNames[min(6, max(0, fmRatio))] }
    var sdKindName: String { return Conductor.sdKindNames[min(9, max(0, sdKind))] }
    var sdNotesName: String { return Conductor.sdNotesNames[min(2, max(0, sdNotes))] }

    func changeFMLevel(_ d: Int) { fmLevel = min(10, max(0, fmLevel + d)) }
    func changeFMRatio(_ d: Int) { fmRatio = ((fmRatio + d) % 7 + 7) % 7 }
    func changeFMDepth(_ d: Int) { fmDepth = min(10, max(0, fmDepth + d)) }
    func changeSDDensity(_ d: Int) { sdDensity = min(10, max(0, sdDensity + d)) }
    func changeSDKind(_ d: Int) { sdKind = ((sdKind + d) % 10 + 10) % 10 }
    func changeSDNotes(_ d: Int) { sdNotes = ((sdNotes + d) % 3 + 3) % 3 }
    func changeSDLow(_ d: Int) { sdLow = min(60, max(0, sdLow + d)) }
    func changeSDRange(_ d: Int) { sdRange = min(48, max(7, sdRange + d)) }
    var sdLowName: String {
        let midi = 36 + sdLow
        return PitchNames.spoken[midi % 12] + " " + String(midi / 12 - 1)
    }
    var sdRangeName: String {
        let top = 36 + sdLow + sdRange
        return String(sdRange) + " semitones, up to " + PitchNames.spoken[top % 12] + " " + String(top / 12 - 1)
    }
    func changeSDLength(_ d: Int) { sdLength = min(10, max(1, sdLength + d)) }
    func changeSDBright(_ d: Int) { sdBright = min(10, max(0, sdBright + d)) }
    func changeSDLevel(_ d: Int) { sdLevel = min(10, max(0, sdLevel + d)) }
    func toggleSDIdle(_ d: Int) { sdIdle.toggle() }

    // MARK: Texture layer (rain stick and friends)

    static let txMotionNames = ["Steady", "Cascade, tips itself", "Swing, like a hand", "Shaken", "Random"]
    static let txSurfaceNames = ["Bare", "Umbrella", "Thin wood", "Box", "Drum skin", "Tin roof"]
    var txMotionName: String { return Conductor.txMotionNames[min(4, max(0, txMotion))] }
    var txSurfaceName: String { return Conductor.txSurfaceNames[min(5, max(0, txSurface))] }
    func changeTxDensity(_ d: Int) { txDensity = min(10, max(0, txDensity + d)) }
    func changeTxMotion(_ d: Int) { txMotion = ((txMotion + d) % 5 + 5) % 5 }
    func changeTxSpeed(_ d: Int) { txSpeed = min(10, max(1, txSpeed + d)) }
    func changeTxVary(_ d: Int) { txVary = min(10, max(0, txVary + d)) }
    func changeTxSize(_ d: Int) { txSize = min(10, max(0, txSize + d)) }
    func changeTxHiss(_ d: Int) { txHiss = min(10, max(0, txHiss + d)) }
    func changeTxPegs(_ d: Int) { txPegs = min(10, max(0, txPegs + d)) }
    func changeTxBody(_ d: Int) { txBody = min(10, max(0, txBody + d)) }
    func changeTxSurface(_ d: Int) { txSurface = ((txSurface + d) % 6 + 6) % 6 }
    func changeTxLevel(_ d: Int) { txLevel = min(10, max(0, txLevel + d)) }
    func toggleTxIdle(_ d: Int) { txIdle.toggle() }
    func changeSDStrike(_ d: Int) { sdStrike = min(10, max(0, sdStrike + d)) }
    func changeSDAttack(_ d: Int) { sdAttack = min(10, max(0, sdAttack + d)) }
    func toggleSDFollow(_ d: Int) { sdFollow.toggle() }
    func cycleReverbSize(_ d: Int) { reverbSize = ((reverbSize + d) % 4 + 4) % 4 }
    func changeReverbAmt(_ d: Int) { reverbAmt = min(10, max(0, reverbAmt + d)) }
    func changeEchoAmt(_ d: Int) { echoAmt = min(10, max(0, echoAmt + d)) }
    func changeEchoTime(_ d: Int) { echoTime = min(10, max(1, echoTime + d)) }
    func changeEchoFb(_ d: Int) { echoFb = min(10, max(0, echoFb + d)) }
    func changeShimmer(_ d: Int) { shimmer = min(10, max(0, shimmer + d)) }
    func toggleTuning(_ d: Int) { tuning = tuning == 0 ? 1 : 0 }
    var reverbSizeName: String { return ["Room", "Hall", "Big hall", "Cathedral"][min(3, max(0, reverbSize))] }
    var tuningName: String { return tuning == 0 ? "Equal" : "Pure, each chord tuned to its own root" }
    func changeSoftness(_ d: Int) { softness = min(10, max(0, softness + d)) }
    func changeZBuzz(_ d: Int) { zBuzz = min(10, max(0, zBuzz + d)) }
    func changeZHiss(_ d: Int) { zHiss = min(10, max(0, zHiss + d)) }
    func changeZMetal(_ d: Int) { zMetal = min(10, max(0, zMetal + d)) }

    /// Which pitch classes the grains may use: the sounding chord, the whole scale, or its pentatonic subset.
    func updateStardustMask() {
        var mask = 0
        if sdNotes == 0 {
            for p in lastPitches { mask |= 1 << (((p % 12) + 12) % 12) }
        } else if sdNotes == 1 {
            for iv in scale.intervals { mask |= 1 << ((rootPc + iv) % 12) }
        } else {
            let pick: [Int] = scale.tonicIsMinor ? [0, 2, 3, 4, 6] : [0, 1, 2, 4, 5]
            for k in pick { mask |= 1 << ((rootPc + scale.intervals[k]) % 12) }
        }
        if mask == 0 { mask = 0xFFF }
        synth.setStardustMask(mask)
    }

    func changeDriftTime(_ d: Int) { driftTime = min(10, max(1, driftTime + d)) }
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
        case "n":
            cycleSound(1)
            speak(sound.name)
        case "l":
            cycleBehavior(1)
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
        case "p":
            stepPreset(1)
            announce(presetName)
        case "o":
            stepPreset(-1)
            announce(presetName)
        case "x":
            randomSound()
        case "z":
            undoRandom()
        case "b":
            togglePulse()
            speak(pulseBPM == 0 ? "Pulse off" : "Pulse on")
        case "i":
            flick(up: true)
            speak(inversionName)
        case "k":
            flick(up: false)
            speak(inversionName)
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
