import AVFoundation
import Foundation
import os

@inline(__always)
private func polyBlepSaw(_ phase: Double, _ dt: Double) -> Double {
    var s: Double = 2 * phase - 1
    if phase < dt {
        let t: Double = phase / dt
        s -= t + t - t * t - 1
    } else if phase > 1 - dt {
        let t: Double = (phase - 1) / dt
        s -= t * t + t + t + 1
    }
    return s
}

private let chorusSize = 8192

/// Four-voice pad with four sounds, a slow bloom and a stereo chorus.
/// Parameters are written on the main thread and read on the audio thread.
final class Synth {
    private let engine = AVAudioEngine()
    private let reverb = AVAudioUnitReverb()
    private let echo = AVAudioUnitDelay()
    private let shimPitch = AVAudioUnitTimePitch()
    private let shimMixer = AVAudioMixerNode()
    private let preMixer = AVAudioMixerNode()
    private var reverbSize = 1
    private var loadedReverbSize = -1
    private var reverbWet: Float = 32
    private var echoWet: Float = 0
    private var echoTime: Double = 0.5
    private var echoFeedback: Float = 40
    private var shimmerAmt: Double = 0
    private var source: AVAudioSourceNode?
    private let monoMixer = AVAudioMixerNode()
    private var wiredFormat: AVAudioFormat?
    private var monoOutput = false

    // 0 gate, 1 tension, 2 brightness, 3 master, 4 glide seconds, 5 jump request,
    // 6 sound, 7 bloom seconds, 8 chorus amount, 9 stretch brightens, 10 wave position 0-3,
    // 11 pulse width, 12 release time constant, 13 stretch detune, 14 stretch wave morph, 15 stretch vowel,
    // 16 octave manual, 17 octave from bloom, 18 octave from stretch, 19 octave voices (0 top, 1 top two, 2 all), 20 octave level,
    // 21 choir vowel set, 22 mono output, 23 stereo spread, 24 press (finger contact growth 0-1), 25 sweep rate Hz,
    // 26 bass trigger request, 27 bass velocity, 28 pulse interval seconds (0 = off), 29 pulse re-phase request,
    // 30 bass note (MIDI), 31 bass sound (0 pluck, 1 synth, 2 sine sub),
    // 70 fm level, 71 fm ratio, 72 fm depth, 73 stardust rate Hz, 74 kind, 75 lowest note, 76 length, 77 brightness, 78 level, 79 idle, 80 pitch mask,
    // 100 bass level, 101 bass decay, 102 pump (moved from 60...62),
    // 32...67 modulation amounts (normalised -1...1), index 32 + destination * 4 + source.
    // destinations: 0 brightness, 1 wave, 2 pulse width, 3 detune, 4 vowel, 5 octave layer, 6 chorus.
    // sources: 0 bloom, 1 stretch, 2 press, 3 slow sweep.
    private let params = UnsafeMutablePointer<Float>.allocate(capacity: 128)
    private let target = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let cur = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let lp1 = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let lp2 = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let tm = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let vGain = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let vFade = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let tm2 = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let zh = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let nbS = UnsafeMutablePointer<Float>.allocate(capacity: 4)
    private let ph1 = UnsafeMutablePointer<Double>.allocate(capacity: 8)
    private let ph2 = UnsafeMutablePointer<Double>.allocate(capacity: 8)
    private let ph3 = UnsafeMutablePointer<Double>.allocate(capacity: 8)
    private let phx = UnsafeMutablePointer<Double>.allocate(capacity: 32)
    private let panL = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let panR = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let fs = UnsafeMutablePointer<Float>.allocate(capacity: 48)
    private let envState = UnsafeMutablePointer<Float>.allocate(capacity: 4)   // 0 env, 1 bloom, 2 octave level
    private let lfo = UnsafeMutablePointer<Double>.allocate(capacity: 8)       // 0 slow, 1 vibrato, 2 chorus, 3 wow, 4 flutter, 5 pwm
    private let noise = UnsafeMutablePointer<UInt32>.allocate(capacity: 1)
    private let delay = UnsafeMutablePointer<Float>.allocate(capacity: chorusSize)
    private let delayW = UnsafeMutablePointer<Int>.allocate(capacity: 1)
    private let bassF = UnsafeMutablePointer<Float>.allocate(capacity: 16)   // 0 attack, 1 decay env, 2 filter env, 3 lp1, 4 lp2, 5 pitch, 6 pump env
    private let bassD = UnsafeMutablePointer<Double>.allocate(capacity: 4)   // 0 phase, 1 sub phase, 2 samples to next pulse, 3 samples to next stardust grain
    private let phc = UnsafeMutablePointer<Double>.allocate(capacity: 8)
    private let phm = UnsafeMutablePointer<Double>.allocate(capacity: 8)
    private let pCar = UnsafeMutablePointer<Double>.allocate(capacity: 16)
    private let pMod = UnsafeMutablePointer<Double>.allocate(capacity: 16)
    private let pInc = UnsafeMutablePointer<Double>.allocate(capacity: 16)
    private let pIncM = UnsafeMutablePointer<Double>.allocate(capacity: 16)
    private let pAmp = UnsafeMutablePointer<Float>.allocate(capacity: 16)
    private let pDec = UnsafeMutablePointer<Float>.allocate(capacity: 16)
    private let pIdx = UnsafeMutablePointer<Float>.allocate(capacity: 16)
    private let pAtk = UnsafeMutablePointer<Float>.allocate(capacity: 16)
    private let pSlide = UnsafeMutablePointer<Float>.allocate(capacity: 16)
    private let pPanL = UnsafeMutablePointer<Float>.allocate(capacity: 16)
    private let pPanR = UnsafeMutablePointer<Float>.allocate(capacity: 16)
    private let pGain = UnsafeMutablePointer<Float>.allocate(capacity: 16)
    private let pKind = UnsafeMutablePointer<Float>.allocate(capacity: 16)
    private let pAtkInc = UnsafeMutablePointer<Float>.allocate(capacity: 16)
    private let pPh = UnsafeMutablePointer<Double>.allocate(capacity: 80)
    private let pPInc = UnsafeMutablePointer<Double>.allocate(capacity: 80)
    private let pPA = UnsafeMutablePointer<Float>.allocate(capacity: 80)
    private let pPD = UnsafeMutablePointer<Float>.allocate(capacity: 80)
    private let modalTable = UnsafeMutablePointer<Float>.allocate(capacity: 75)
    // texture layer (rain stick and friends): 0 accent, 1 cycle kind, 2 lump, 3...6 hiss filters, 7/8 body resonator, 9 next slot, 10 lump target
    private let txF = UnsafeMutablePointer<Float>.allocate(capacity: 32)
    // 0 time in cycle, 1 cycle length, 2 decay time, 4 samples to next lump change, 5 settings key
    private let txD = UnsafeMutablePointer<Double>.allocate(capacity: 8)
    // eight pebble resonators, eight floats each: c1, c2, y1, y2, panL, panR, excitation, sin(theta)
    private let txSlot = UnsafeMutablePointer<Float>.allocate(capacity: 64)
    // surface bank coefficients, four resonances of four floats: c1, c2, input gain, spare
    private let txSurf = UnsafeMutablePointer<Float>.allocate(capacity: 16)
    // MIDI out queue filled from the audio thread: four Int32 per event (part 1 bass or 2 chime, channel, note, velocity)
    private let midiQ = UnsafeMutablePointer<Int32>.allocate(capacity: 512)
    private let midiN = UnsafeMutablePointer<Int32>.allocate(capacity: 1)
    private let midiLock = UnsafeMutablePointer<os_unfair_lock>.allocate(capacity: 1)

    init() {
        params.initialize(repeating: 0, count: 128)
        params[2] = 0.5
        params[3] = 0.7
        params[4] = 0.05
        params[7] = 1.2
        params[8] = 0.4
        params[9] = 1.0
        params[10] = 2
        params[11] = 0.5
        params[12] = 0.65
        params[13] = 1.0
        params[14] = 0
        params[15] = 0
        params[20] = 0.6
        params[23] = 0.5
        params[25] = 0.16
        params[27] = 0.9
        params[30] = 36
        params[100] = 0.4
        params[101] = 0.3
        params[71] = 1
        params[76] = 1
        params[77] = 1
        params[78] = 0.6
        target.initialize(repeating: 60, count: 8)
        cur.initialize(repeating: 60, count: 8)
        lp1.initialize(repeating: 0, count: 8)
        lp2.initialize(repeating: 0, count: 8)
        tm.initialize(repeating: 0, count: 8)
        vGain.initialize(repeating: 1, count: 8)
        vFade.initialize(repeating: 0, count: 8)
        params[89] = 1
        tm2.initialize(repeating: 0, count: 8)
        zh.initialize(repeating: 0, count: 8)
        nbS.initialize(repeating: 0, count: 4)
        params[84] = 5
        params[85] = 0.6
        params[86] = 0.5
        params[87] = 0.4
        ph1.initialize(repeating: 0, count: 8)
        ph2.initialize(repeating: 0.37, count: 8)
        ph3.initialize(repeating: 0.11, count: 8)
        fs.initialize(repeating: 0, count: 48)
        envState.initialize(repeating: 0, count: 4)
        lfo.initialize(repeating: 0, count: 8)
        phx.initialize(repeating: 0.2, count: 32)
        panL.initialize(repeating: 1, count: 8)
        panR.initialize(repeating: 1, count: 8)
        noise.initialize(to: 12345)
        delay.initialize(repeating: 0, count: chorusSize)
        delayW.initialize(to: 0)
        bassF.initialize(repeating: 0, count: 16)
        bassF[7] = 1
        bassD.initialize(repeating: 0, count: 4)
        phc.initialize(repeating: 0, count: 8)
        phm.initialize(repeating: 0, count: 8)
        pCar.initialize(repeating: 0, count: 16)
        pMod.initialize(repeating: 0, count: 16)
        pInc.initialize(repeating: 0, count: 16)
        pIncM.initialize(repeating: 0, count: 16)
        pAmp.initialize(repeating: 0, count: 16)
        pDec.initialize(repeating: 0.999, count: 16)
        pIdx.initialize(repeating: 0, count: 16)
        pAtk.initialize(repeating: 1, count: 16)
        pSlide.initialize(repeating: 0, count: 16)
        pPanL.initialize(repeating: 1, count: 16)
        pPanR.initialize(repeating: 1, count: 16)
        pGain.initialize(repeating: 0, count: 16)
        pKind.initialize(repeating: 0, count: 16)
        pAtkInc.initialize(repeating: 0.01, count: 16)
        params[81] = 5
        params[83] = 24
        params[88] = 5
        pPh.initialize(repeating: 0, count: 80)
        pPInc.initialize(repeating: 0, count: 80)
        pPA.initialize(repeating: 0, count: 80)
        pPD.initialize(repeating: 0.999, count: 80)
        modalTable.initialize(repeating: 0, count: 75)
        txF.initialize(repeating: 0, count: 32)
        txF[2] = 1
        txF[10] = 1
        txD.initialize(repeating: 0, count: 8)
        txSlot.initialize(repeating: 0, count: 64)
        txSurf.initialize(repeating: 0, count: 16)
        midiQ.initialize(repeating: 0, count: 512)
        midiN.initialize(repeating: 0, count: 1)
        midiLock.initialize(to: os_unfair_lock())
        params[108] = 2800
        params[106] = 9
        // each row: five partial ratios, five partial amplitudes, five ring times in seconds.
        // The fifth partial is a twin of the first, a hair sharp, which makes the slow beating of real chimes and bowls.
        let tube: [Float] = [1, 2.7, 5.2, 8.5, 1.003, 1, 0.3, 0.1, 0.03, 0.55, 6, 3.0, 1.4, 0.7, 6]
        let wood: [Float] = [1, 3.92, 9.2, 0, 0, 1, 0.4, 0.15, 0, 0, 0.6, 0.18, 0.06, 0.1, 0.1]
        let bamboo: [Float] = [1, 2.02, 3.1, 0, 0, 1, 0.5, 0.25, 0, 0, 0.45, 0.25, 0.12, 0.1, 0.1]
        let bowl: [Float] = [1, 2.71, 5.15, 8.4, 1.0035, 1, 0.6, 0.3, 0.12, 0.8, 12, 7, 4, 2, 12]
        let bottle: [Float] = [1, 2.32, 4.25, 6.63, 1.002, 1, 0.6, 0.35, 0.2, 0.4, 2.2, 1.1, 0.7, 0.4, 2.2]
        let rows: [[Float]] = [tube, wood, bamboo, bowl, bottle]
        for r in 0..<5 {
            for j in 0..<15 {
                modalTable[r * 15 + j] = rows[r][j]
            }
        }

        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let kind = AVAudioSession.InterruptionType(rawValue: raw), kind == .ended else { return }
            self?.restart()
        }
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { [weak self] _ in
            self?.restart()
        }
    }

    func start() {
        if engine.isRunning { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setPreferredIOBufferDuration(0.005)
        try? session.setActive(true)

        if source == nil {
            let rate = engine.outputNode.outputFormat(forBus: 0).sampleRate
            let sr = rate > 0 ? rate : 44100
            let format = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 2)!
            let node = makeSource(sampleRate: sr)
            engine.attach(node)
            engine.attach(reverb)
            engine.attach(monoMixer)
            engine.attach(echo)
            engine.attach(shimPitch)
            engine.attach(shimMixer)
            engine.attach(preMixer)
            // the source feeds an echo and, in parallel, an octave-up shimmer; both meet before the reverb
            engine.connect(node, to: [AVAudioConnectionPoint(node: echo, bus: 0), AVAudioConnectionPoint(node: shimPitch, bus: 0)], fromBus: 0, format: format)
            engine.connect(echo, to: preMixer, format: format)
            engine.connect(shimPitch, to: shimMixer, format: format)
            engine.connect(shimMixer, to: preMixer, format: format)
            engine.connect(preMixer, to: reverb, format: format)
            wiredFormat = format
            wireOutput()
            applyEffects()
            source = node
        }
        try? engine.start()
    }

    /// size 0 room, 1 hall, 2 big hall, 3 cathedral. wet 0...100.
    func setReverb(size: Int, wet: Double) {
        reverbSize = min(3, max(0, size))
        reverbWet = Float(max(0, min(100, wet)))
        applyEffects()
    }

    func setEcho(wet: Double, time: Double, feedback: Double) {
        echoWet = Float(max(0, min(100, wet)))
        echoTime = max(0.05, min(2, time))
        echoFeedback = Float(max(0, min(90, feedback)))
        applyEffects()
    }

    func setShimmer(_ amount: Double) {
        shimmerAmt = max(0, min(1, amount))
        applyEffects()
    }

    private func applyEffects() {
        if loadedReverbSize != reverbSize {
            let presets: [AVAudioUnitReverbPreset] = [.mediumRoom, .largeHall, .largeHall2, .cathedral]
            reverb.loadFactoryPreset(presets[reverbSize])
            loadedReverbSize = reverbSize
        }
        reverb.wetDryMix = reverbWet
        echo.delayTime = echoTime
        echo.feedback = echoFeedback
        echo.lowPassCutoff = 3500
        echo.wetDryMix = echoWet
        shimPitch.pitch = 1200
        shimPitch.bypass = shimmerAmt < 0.01
        shimMixer.outputVolume = Float(shimmerAmt * 0.6)
    }

    /// Stereo goes straight on; mono sums the reverb output through a one-channel mixer so left and right match exactly.
    private func wireOutput() {
        guard let format = wiredFormat else { return }
        engine.disconnectNodeOutput(reverb)
        engine.disconnectNodeOutput(monoMixer)
        if monoOutput, let mono = AVAudioFormat(standardFormatWithSampleRate: format.sampleRate, channels: 1) {
            engine.connect(reverb, to: monoMixer, format: format)
            engine.connect(monoMixer, to: engine.mainMixerNode, format: mono)
        } else {
            engine.connect(reverb, to: engine.mainMixerNode, format: format)
        }
    }

    func setMono(_ on: Bool) {
        if on == monoOutput { return }
        monoOutput = on
        params[22] = on ? 1 : 0
        if source != nil {
            let wasRunning = engine.isRunning
            engine.stop()
            wireOutput()
            if wasRunning { try? engine.start() }
        }
    }

    func setChoirVowels(_ set: Int) { params[21] = Float(set) }
    func setSpread(_ a: Double) { params[23] = Float(max(0, min(1, a))) }

    private func restart() {
        if source == nil { return }
        if !engine.isRunning {
            try? AVAudioSession.sharedInstance().setActive(true)
            try? engine.start()
        }
    }

    func setGate(_ on: Bool) { params[0] = on ? 1 : 0 }

    /// Where each part plays: 0 is the built-in sound, 1 to 16 sends MIDI on that channel and mutes the built-in part.
    func setMidiTargets(chords: Int, bass: Int, chimes: Int) {
        params[115] = Float(chords)
        params[116] = Float(bass)
        params[117] = Float(chimes)
    }

    /// Hands queued bass and chime notes to the MIDI sender.
    func drainMidi(_ handler: (Int, Int, Int, Int) -> Void) {
        os_unfair_lock_lock(midiLock)
        let n = Int(midiN[0])
        var copy: [Int32] = []
        if n > 0 {
            copy = Array(UnsafeBufferPointer(start: midiQ, count: n * 4))
            midiN[0] = 0
        }
        os_unfair_lock_unlock(midiLock)
        var i = 0
        while i + 3 < copy.count {
            handler(Int(copy[i]), Int(copy[i + 1]), Int(copy[i + 2]), Int(copy[i + 3]))
            i += 4
        }
    }
    func setTension(_ t: Double) { params[1] = Float(max(0, min(1, t))) }
    func setBrightness(_ b: Double) { params[2] = Float(max(0, min(1, b))) }
    func setMaster(_ m: Double) { params[3] = Float(max(0, min(1.5, m))) }
    func setGlide(_ seconds: Double) { params[4] = Float(max(0.003, seconds)) }
    func setSound(_ s: Int) { params[6] = Float(s) }
    func setBloom(_ seconds: Double) { params[7] = Float(max(0, min(14, seconds))) }
    func setChorus(_ c: Double) { params[8] = Float(max(0, min(1, c))) }
    func setWave(_ w: Double) { params[10] = Float(max(0, min(3, w))) }
    func setPulseWidth(_ w: Double) { params[11] = Float(max(0.05, min(0.95, w))) }
    func setReleaseTime(_ seconds: Double) { params[12] = Float(max(0.02, min(6, seconds))) }
    func setOctaveManual(_ a: Double) { params[16] = Float(max(0, min(1, a))) }
    func setFM(level: Double, ratio: Double, depth: Double) {
        params[70] = Float(max(0, min(1, level)))
        params[71] = Float(max(0.1, ratio))
        params[72] = Float(max(0, min(8, depth)))
    }

    func setStardust(rate: Double, kind: Int, lowNote: Int, length: Double, bright: Double, level: Double, idle: Bool) {
        params[73] = Float(max(0, rate))
        params[74] = Float(kind)
        params[75] = Float(lowNote)
        params[76] = Float(max(0.1, length))
        params[77] = Float(max(0, bright))
        params[78] = Float(max(0, min(1, level)))
        params[79] = idle ? 1 : 0
    }

    /// Bit n set = pitch class n (C = 0) may be used by stardust grains.
    /// attack 0...10. follow = true makes the fade-in last a fixed number of wave cycles, so every pitch strikes alike.
    func setStardustAttack(_ attack: Double, follow: Bool) {
        params[81] = Float(max(0, min(10, attack)))
        params[82] = follow ? 1 : 0
    }

    /// How many semitones above the lowest note the grains may reach.
    func setStardustSpan(_ semitones: Int) { params[83] = Float(max(12, min(48, semitones))) }

    /// softness 0...10 tames saw-based sounds; buzz, hiss, metal 0...1 shape the Zephyr sound.
    func setSoftness(_ softness: Double) { params[84] = Float(max(0, min(10, softness))) }
    func setZephyr(buzz: Double, hiss: Double, metal: Double) {
        params[85] = Float(max(0, min(1, buzz)))
        params[86] = Float(max(0, min(1, hiss)))
        params[87] = Float(max(0, min(1, metal)))
    }

    /// 0 very soft striker (felt, rubber over wood) ... 5 as before ... 10 hard metal. Soft strikes leave the upper modes weak.
    func setStardustStrike(_ hardness: Double) { params[88] = Float(max(0, min(10, hardness))) }

    /// true: a note change fades the voice out, jumps and fades back in (about 12 ms) instead of gliding.
    func setSnap(_ on: Bool) { params[89] = on ? 1 : 0 }

    /// Rain stick and other granular textures. rate = pebble hits per second at full flow (0 = off),
    /// mode 0 steady, 1 cascade that tips itself, 2 swing, 3 shaken, 4 random. period in seconds is the length of one cascade.
    func setTexture(rate: Double, mode: Int, period: Double, vary: Double, size: Double, hiss: Double,
                    body: Double, surface: Int, level: Double, idle: Bool, pegs: Double) {
        params[104] = Float(max(0, rate))
        params[105] = Float(mode)
        params[106] = Float(max(0.3, period))
        params[107] = Float(max(0, min(1, vary)))
        params[108] = Float(max(300, size))
        params[109] = Float(max(0, hiss))
        params[110] = Float(max(0, body))
        params[111] = Float(surface)
        params[112] = Float(max(0, min(1, level)))
        params[113] = idle ? 1 : 0
        params[114] = Float(max(0, min(10, pegs)))
    }

    func setStardustMask(_ mask: Int) { params[80] = Float(mask) }

    func setBassNote(_ n: Double) { params[30] = Float(n) }
    func setBassKind(_ k: Int) { params[31] = Float(k) }
    func setBassLevel(_ a: Double) { params[100] = Float(max(0, min(1, a))) }
    func setBassDecay(_ seconds: Double) { params[101] = Float(max(0.03, min(3, seconds))) }
    func setPump(_ a: Double) { params[102] = Float(max(0, min(1, a))) }
    func setPulse(interval: Double, rephase: Bool) {
        params[28] = Float(max(0, interval))
        if rephase { params[29] = 1 }
    }
    func triggerBass(velocity: Double) {
        params[27] = Float(max(0.1, min(1, velocity)))
        params[26] = 1
    }
    func setPress(_ a: Double) { params[24] = Float(max(0, min(1, a))) }
    func setSweepHz(_ hz: Double) { params[25] = Float(max(0.01, min(8, hz))) }

    /// 36 amounts in -10...10, index destination * 4 + source.
    func setModulation(_ values: [Int]) {
        for i in 0..<36 where i < values.count {
            params[32 + i] = Float(values[i]) * 0.1
        }
    }
    func setOctaveVoices(_ m: Int) { params[19] = Float(m) }
    func setOctaveLevel(_ a: Double) { params[20] = Float(max(0, min(1, a))) }

    /// Absolute MIDI note numbers for the four voices. jump moves straight there if the pad is silent.
    func setNotes(_ notes: [Double], jump: Bool) {
        for i in 0..<4 where i < notes.count {
            target[i] = Float(notes[i])
            target[i + 4] = Float(notes[i]) + 12
        }
        if jump { params[5] = 1 }
    }

    private func makeSource(sampleRate sr: Double) -> AVAudioSourceNode {
        let params = self.params, target = self.target, cur = self.cur
        let lp1 = self.lp1, lp2 = self.lp2, fs = self.fs
        let tm = self.tm, tm2 = self.tm2, zh = self.zh, nbS = self.nbS
        let vGain = self.vGain, vFade = self.vFade
        let ph1 = self.ph1, ph2 = self.ph2, ph3 = self.ph3, phx = self.phx
        let panL = self.panL, panR = self.panR
        let envState = self.envState, lfo = self.lfo, noise = self.noise
        let delay = self.delay, delayW = self.delayW
        let bassF = self.bassF, bassD = self.bassD
        let phc = self.phc, phm = self.phm
        let pCar = self.pCar, pMod = self.pMod, pInc = self.pInc, pIncM = self.pIncM
        let pAmp = self.pAmp, pDec = self.pDec, pIdx = self.pIdx, pAtk = self.pAtk
        let pSlide = self.pSlide, pPanL = self.pPanL, pPanR = self.pPanR, pGain = self.pGain
        let pAtkInc = self.pAtkInc
        let pKind = self.pKind, pPh = self.pPh, pPInc = self.pPInc, pPA = self.pPA, pPD = self.pPD
        let modalTable = self.modalTable
        let txF = self.txF, txD = self.txD, txSlot = self.txSlot, txSurf = self.txSurf
        let midiQ = self.midiQ, midiN = self.midiN, midiLock = self.midiLock
        let srF: Float = Float(sr)
        let twoPi: Float = 2 * Float.pi

        func mc(_ d: Int, _ src: Int) -> Float {
            return params[32 + d * 4 + src]
        }

        func octTerm(_ cell: Float, _ src: Float) -> Float {
            return cell >= 0 ? cell * src : -cell * (1 - src)
        }

        func osc(_ ph: Double, _ dt: Double, _ pw: Double, _ w0: Float, _ w1: Float, _ w2: Float, _ w3: Float) -> Float {
            var out: Float = 0
            if w0 > 0.001 {
                out += w0 * 0.8 * sinf(twoPi * Float(ph))
            }
            if w1 > 0.001 {
                var q: Double = ph + 0.75
                if q >= 1 { q -= 1 }
                out += w1 * (4 * abs(Float(q) - 0.5) - 1)
            }
            if w2 > 0.001 {
                out += w2 * Float(polyBlepSaw(ph, dt))
            }
            if w3 > 0.001 {
                var p2: Double = ph + pw
                if p2 >= 1 { p2 -= 1 }
                let sq: Double = polyBlepSaw(ph, dt) - polyBlepSaw(p2, dt)
                out += w3 * 0.6 * Float(sq)
            }
            return out
        }

        func render(_ n: Int, _ outL: UnsafeMutablePointer<Float>, _ outR: UnsafeMutablePointer<Float>) {
            let gate: Float = params[0]
            let tensionRaw: Float = params[1]
            let baseWave: Float = params[10]
            let basePulse: Float = params[11]
            let releaseTc: Float = params[12]
            let press: Float = params[24]
            let octManual: Float = params[16]
            let octMask: Int = Int(params[19])
            let octLevel: Float = params[20]
            let bright: Float = params[2]
            let master: Float = params[3]
            let glide: Float = params[4]
            let sound: Int = Int(params[6])
            let bloomSec: Float = params[7]
            let chorusBase: Float = params[8]
            let choirVowel: Int = Int(params[21])
            let isMono: Bool = params[22] > 0.5
            let pulseSec: Float = params[28]
            let bassKind: Int = Int(params[31])
            let bassLevel: Float = params[100]
            let bassDecayTc: Float = max(0.03, params[101])
            let pumpAmt: Float = params[102]
            let intervalSamples: Double = Double(pulseSec) * sr
            var pendingFire: Bool = false
            if params[26] > 0.5 {
                params[26] = 0
                pendingFire = true
                if params[29] > 0.5 {
                    params[29] = 0
                    bassD[2] = intervalSamples
                }
            }
            let bDecayCoef: Float = expf(-1 / (bassDecayTc * srF))
            let bFilterCoef: Float = expf(-1 / (0.07 * srF))
            let pumpCoef: Float = expf(-1 / (0.12 * srF))
            let ampCoef: Float = 1 - expf(-1 / (0.006 * srF))
            var atkPos: Float = bassF[0]
            var dEnv: Float = bassF[1]
            var fEnvB: Float = bassF[2]
            var bl1: Float = bassF[3]
            var bl2: Float = bassF[4]
            var pitchB: Float = bassF[5]
            var pumpEnv: Float = bassF[6]
            var duckS: Float = bassF[7]
            let duckCoef: Float = 1 - expf(-1 / (0.004 * srF))
            var bPh: Double = bassD[0]
            var bSub: Double = bassD[1]
            var bCount: Double = bassD[2]
            let fmLevel: Float = params[70]
            let fmRatio: Double = Double(params[71])
            let fmBase: Float = params[72]
            let sdBase: Float = params[73]
            let sdKind: Int = Int(params[74])
            let sdLow: Int = Int(params[75])
            let sdLength: Float = max(0.1, params[76])
            let sdBright: Float = params[77]
            let sdLevel: Float = params[78]
            let sdIdle: Bool = params[79] > 0.5
            let midiChordCh: Int = Int(params[115])
            let midiBassCh: Int = Int(params[116])
            let midiChimeCh: Int = Int(params[117])
            let chordInt: Float = midiChordCh == 0 ? 1 : 0
            let bassInt: Float = midiBassCh == 0 ? 1 : 0
            let chimeInt: Float = midiChimeCh == 0 ? 1 : 0
            let sdMask: Int = Int(params[80])
            let sdAttack: Float = params[81]
            let sdFollow: Bool = params[82] > 0.5
            let sdSpan: Float = max(12, params[83])
            let sdStrike: Float = params[88]
            let snapMode: Bool = params[89] > 0.5
            let fadeOutStep: Float = 1 / (0.004 * srF)
            let fadeInStep: Float = 1 / (0.008 * srF)
            let spreadNow: Float = isMono ? 0 : min(1, params[23] * 1.6)
            let slideCoef: Float = expf(-1 / (0.008 * srF))
            let sdAtkInc: Float = 1 / (0.003 * srF)
            var sdCount: Double = bassD[3]
            if params[5] > 0.5 {
                params[5] = 0
                if envState[0] < 0.02 {
                    for v in 0..<8 { cur[v] = target[v] }
                }
            }

            var baseCut: Float = 350
            var rangeCut: Float = 3200
            var detBase: Float = 3
            var detRange: Float = 14
            var trim: Float = 0.3
            if sound == 1 {
                baseCut = 180; rangeCut = 1500; detBase = 6; detRange = 8; trim = 0.26
            } else if sound == 2 {
                baseCut = 1200; rangeCut = 3000; detBase = 7; detRange = 5; trim = 0.15
            } else if sound == 3 {
                baseCut = 1500; rangeCut = 5000; detBase = 4; detRange = 6; trim = 0.22
            } else if sound == 4 {
                baseCut = 500; rangeCut = 3500; detBase = 6; detRange = 8; trim = 0.41
            } else if sound == 5 {
                baseCut = 300; rangeCut = 1400; detBase = 3; detRange = 3; trim = 0.35
            } else if sound == 6 {
                baseCut = 900; rangeCut = 3000; detBase = 2; detRange = 3; trim = 0.3
            } else if sound == 7 {
                baseCut = 1200; rangeCut = 4000; detBase = 0; detRange = 0; trim = 0.38
            } else if sound == 8 {
                baseCut = 700; rangeCut = 2500; detBase = 4; detRange = 4; trim = 0.35
            } else if sound == 9 {
                baseCut = 400; rangeCut = 3000; detBase = 8; detRange = 6; trim = 0.34
            } else if sound == 10 {
                baseCut = 2000; rangeCut = 6000; detBase = 1.5; detRange = 10; trim = 0.27
            } else if sound == 11 {
                baseCut = 2500; rangeCut = 6000; detBase = 3; detRange = 5; trim = 0.25
            }

            let slew: Float = 1 - expf(-1 / (glide * srF))
            let attackTc: Float = max(0.1, 0.06 + 0.22 * bloomSec)
            let attack: Float = 1 - expf(-1 / (attackTc * srF))
            let release: Float = 1 - expf(-1 / (releaseTc * srF))
            let envCoef: Float = gate > 0.5 ? attack : release
            let envTarget: Float = gate > 0.5 ? 1 : 0
            let bloomTc: Float = max(0.05, bloomSec) / 3
            let bloomUp: Float = 1 - expf(-1 / (bloomTc * srF))
            let bloomDown: Float = 1 - expf(-1 / (1.5 * srF))
            let bloomCoef: Float = gate > 0.5 ? bloomUp : bloomDown
            let bloomAmt: Float = min(1, bloomSec)
            let softness: Float = params[84]
            let softApply: Bool = softness > 0.05 && (sound == 0 || sound == 1 || sound == 4 || sound == 5 || sound == 8 || sound == 9)
            let softK: Float = 24 * powf(0.78, softness)
            let zBuzz: Float = params[85]
            let zHiss: Float = params[86]
            let zMetal: Float = params[87]
            let zVoiced: Float = 0.8
            let aN1: Float = 1 - expf(-twoPi * 4000 / srF)
            let aN2: Float = 1 - expf(-twoPi * 9000 / srF)
            let burstCoef: Float = expf(-1 / (0.05 * srF))
            var nl1: Float = nbS[0]
            var nl2: Float = nbS[1]
            var burstEnv: Float = nbS[2]
            let prevGate: Float = nbS[3]
            if gate > 0.5 && prevGate < 0.5 { burstEnv = 1 }
            let sweepInc: Double = Double(params[25]) / sr
            let vibInc: Double = 5.2 / sr
            let chorusInc: Double = 0.4 / sr
            let baseCutT: Float = baseCut + rangeCut * bright
            var env: Float = envState[0]
            var bloom: Float = envState[1]
            var octSmooth: Float = envState[2]
            var rng: UInt32 = noise[0]
            func rand01() -> Float {
                rng = rng &* 1664525 &+ 1013904223
                return Float(rng >> 8) / 16777216.0
            }
            var w: Int = delayW[0]
            let mask: Int = chorusSize - 1
            let wowInc: Double = 0.55 / sr
            let flutterInc: Double = 6.3 / sr
            let pwmInc: Double = 0.23 / sr

            var vs1: Float = 300
            var vs2: Float = 870
            var vs3: Float = 2240
            var ve1: Float = 800
            var ve2: Float = 1150
            var ve3: Float = 2900
            if choirVowel == 1 {
                vs1 = 270; vs2 = 2300; vs3 = 3000
            } else if choirVowel == 2 {
                vs1 = 450; vs2 = 800; vs3 = 2830; ve1 = 270; ve2 = 2300; ve3 = 3000
            } else if choirVowel == 3 {
                vs1 = 800; vs2 = 1150; vs3 = 2900; ve1 = 300; ve2 = 870; ve3 = 2240
            }

            let spread: Float = isMono ? 0 : params[23]
            for pv in 0..<8 {
                let pm: Int = pv % 4
                var pos: Float = 0
                if pv < 4 {
                    if pm == 0 { pos = -0.55 } else if pm == 1 { pos = -0.2 } else if pm == 2 { pos = 0.2 } else { pos = 0.55 }
                } else {
                    if pm == 0 { pos = 0.4 } else if pm == 1 { pos = 0.1 } else if pm == 2 { pos = -0.1 } else { pos = -0.4 }
                }
                let theta: Float = (pos * spread + 1) * Float.pi / 4
                panL[pv] = cosf(theta) * 1.4142
                panR[pv] = sinf(theta) * 1.4142
            }

            // texture layer settings
            let txRate: Float = params[104]
            let txMode: Int = Int(params[105])
            let txPeriod: Float = max(0.3, params[106])
            let txVary: Float = params[107]
            let txSize: Float = max(300, params[108])
            let txHiss: Float = params[109]
            let txBody: Float = params[110]
            let txSurface: Int = Int(params[111])
            let txLevel: Float = params[112]
            let txIdle: Bool = params[113] > 0.5
            let txDt: Double = 1 / sr
            let txLumpCoef: Float = 1 - expf(-1 / (0.05 * srF))
            let hissK1: Float = 1 - expf(-twoPi * 3600 / srF)
            let hissK2: Float = 1 - expf(-twoPi * 1400 / srF)
            let dustDecay: Float = expf(-1 / (0.0008 * srF))
            let excDecay: Float = expf(-1 / (0.0007 * srF))
            // the surface: a few broad, quickly damped resonances, blended in by the surface amount
            let surfOn: Bool = txSurface > 0 && txBody > 0.001
            if surfOn {
                let sb: Int = (min(5, txSurface) - 1) * 13
                let sg: Float = txSurfTable[sb]
                for k in 0..<4 {
                    let sf: Float = txSurfTable[sb + 1 + k * 3]
                    let st: Float = txSurfTable[sb + 2 + k * 3]
                    let sw: Float = txSurfTable[sb + 3 + k * 3]
                    let sr0: Float = expf(-1 / (st * srF))
                    let sth: Float = twoPi * sf / srF
                    txSurf[k * 4] = 2 * sr0 * cosf(sth)
                    txSurf[k * 4 + 1] = sr0 * sr0
                    txSurf[k * 4 + 2] = 2 * (1 - sr0) * sinf(sth) * sw * sg
                }
            }
            let surfDry: Float = surfOn ? 1 - 0.35 * txBody : 1
            let pegGain: Float = 0.12 * params[114]
            let txOn: Bool = txRate > 0.01 || txHiss > 0.001
            let txKey: Double = Double(txMode) + Double(txPeriod) * 16 + Double(txVary) * 1024
            if txKey != txD[5] {
                txD[5] = txKey
                txD[1] = 0
            }

            // a new cycle: a cascade that dies away, one swing of the hand, or one shake
            func txNewCycle() {
                var m: Int = txMode
                var scale: Float = 1
                var v: Float = txVary
                if txMode == 4 {
                    m = 1 + Int(rand01() * 2.999)
                    scale = 0.6 + 1.2 * rand01()
                    v = max(v, 0.7)
                }
                let modeScale: Float = m == 1 ? 1 : (m == 2 ? 0.3 : 0.12)
                let jitter: Float = 1 + (rand01() - 0.5) * v * 1.2
                let p: Float = max(0.15, txPeriod * modeScale * scale * jitter)
                txF[1] = Float(m)
                txD[2] = 1
                txF[0] = 1
                if m == 0 {
                    txD[1] = 4
                } else if m == 1 {
                    txD[2] = Double(p * 0.28)
                    txD[1] = Double(p * (1.25 + v * 0.6 * rand01()))
                    txF[0] = 1 - v * 0.4 * rand01()
                } else if m == 2 {
                    txD[1] = Double(p)
                    txF[0] = 1 - v * 0.6 * rand01()
                } else {
                    txD[2] = Double(p * 0.3)
                    txD[1] = Double(p * (1 + v * (rand01() - 0.5)))
                    txF[0] = 1 - v * 0.5 * rand01()
                }
            }

            for i in 0..<n {
                env += (envTarget - env) * envCoef
                bloom += (envTarget - bloom) * bloomCoef

                lfo[6] += sweepInc
                if lfo[6] >= 1 { lfo[6] -= 1 }
                lfo[1] += vibInc
                if lfo[1] >= 1 { lfo[1] -= 1 }
                let sweep: Float = sinf(twoPi * Float(lfo[6]))
                let vib: Float = sinf(twoPi * Float(lfo[1]))
                lfo[3] += wowInc
                if lfo[3] >= 1 { lfo[3] -= 1 }
                lfo[4] += flutterInc
                if lfo[4] >= 1 { lfo[4] -= 1 }
                lfo[5] += pwmInc
                if lfo[5] >= 1 { lfo[5] -= 1 }

                // modulation matrix: sources are bloom, stretch, press and the slow sweep
                let srcS: Float = tensionRaw
                let srcP: Float = press
                let bloomBright: Float = 1 - 0.7 * mc(0, 0) * bloomAmt * (1 - bloom)
                let driveA: Float = 1.6 * mc(0, 1) * srcS + 1.2 * mc(0, 2) * srcP
                let driveBright: Float = 1 + driveA + 0.5 * mc(0, 3) * sweep
                let cutMul: Float = max(0.15, bloomBright) * max(0.15, driveBright)
                let rawCut: Float = baseCutT * cutMul

                let waveA: Float = mc(1, 0) * bloom + mc(1, 1) * srcS + mc(1, 2) * srcP
                let waveMod: Float = 1.5 * waveA + mc(1, 3) * sweep
                let wavePos: Float = min(3, max(0, baseWave + waveMod))
                let w0: Float = max(0, 1 - abs(wavePos - 0))
                let w1: Float = max(0, 1 - abs(wavePos - 1))
                let w2: Float = max(0, 1 - abs(wavePos - 2))
                let w3: Float = max(0, 1 - abs(wavePos - 3))

                let pulseA: Float = mc(2, 0) * bloom + mc(2, 1) * srcS
                let pulseB: Float = mc(2, 2) * srcP + mc(2, 3) * sweep
                let pulseMod: Float = 0.4 * (pulseA + pulseB)
                let pulseW: Double = Double(min(0.95, max(0.05, basePulse + pulseMod)))
                let harmW: Double = Double(min(0.95, max(0.05, 0.3 + pulseMod)))

                let detA: Float = mc(3, 0) * bloom + mc(3, 1) * srcS
                let detSum: Float = detA + mc(3, 2) * srcP + mc(3, 3) * sweep
                let detuneF: Float = (detBase + detRange * max(0, detSum)) * 0.000578
                let detune: Double = Double(detuneF)
                let up: Double = 1 + detune
                let down: Double = 1 - detune
                let tensionO: Float = max(0, mc(0, 1)) * srcS

                let openA: Float = 0.85 * mc(4, 0) * bloom + 0.5 * mc(4, 1) * srcS
                let openB: Float = 0.5 * mc(4, 2) * srcP + 0.4 * mc(4, 3) * sweep
                let openRaw: Float = 0.075 + openA + openB

                let octA: Float = max(octTerm(mc(5, 0), bloom), octTerm(mc(5, 1), srcS))
                let octB: Float = max(octTerm(mc(5, 2), srcP), octTerm(mc(5, 3), 0.5 + 0.5 * sweep))
                let octAuto: Float = max(octA, octB)

                let chorusA: Float = mc(6, 0) * bloom + mc(6, 1) * srcS
                let chorusMod: Float = 0.5 * (chorusA + mc(6, 2) * srcP + mc(6, 3) * sweep)
                let chorusEff: Float = min(1, max(0, chorusBase + chorusMod))

                let fmA: Float = mc(7, 0) * bloom + mc(7, 1) * srcS
                let fmSum: Float = fmA + mc(7, 2) * srcP + mc(7, 3) * sweep
                let fmIdx: Float = min(8, max(0, fmBase + 4 * fmSum)) * (0.5 + 0.5 * bloom)

                let sdA: Float = mc(8, 0) * bloom + mc(8, 1) * srcS
                let sdSum: Float = sdA + mc(8, 2) * srcP + mc(8, 3) * sweep
                let sdRateNow: Float = max(0, sdBase + 10 * sdSum)
                let cutoff: Float = min(rawCut, 0.45 * srF)
                let a: Float = 1 - expf(-twoPi * cutoff / srF)
                let octCut: Float = min(cutoff * 2, 0.45 * srF)
                let aOct: Float = 1 - expf(-twoPi * octCut / srF)

                rng = rng &* 1664525 &+ 1013904223
                let nz: Float = Float(Int32(bitPattern: rng)) / 2147483648.0
                nl1 += aN1 * (nz - nl1)
                let nh: Float = nz - nl1
                nl2 += aN2 * (nh - nl2)
                let nb: Float = nl2
                burstEnv *= burstCoef
                let zph: Float = Float(lfo[6])
                let zs1: Float = 1 - 0.7 * zMetal * (0.5 + 0.5 * sinf(twoPi * zph))
                let zs2: Float = 1 - 0.7 * zMetal * (0.5 + 0.5 * sinf(twoPi * (zph + 0.2)))
                let zs3: Float = 1 - 0.7 * zMetal * (0.5 + 0.5 * sinf(twoPi * (zph + 0.4)))
                let zs4: Float = 1 - 0.7 * zMetal * (0.5 + 0.5 * sinf(twoPi * (zph + 0.6)))

                // choir vowel: ooh at the start, opening towards ahh as it blooms
                let open: Float = min(1, max(0, openRaw))
                let f1: Float = 2 * sinf(Float.pi * (vs1 + (ve1 - vs1) * open) / srF)
                let f2: Float = 2 * sinf(Float.pi * (vs2 + (ve2 - vs2) * open) / srF)
                let f3: Float = 2 * sinf(Float.pi * (vs3 + (ve3 - vs3) * open) / srF)

                var mixL: Float = 0
                var mixR: Float = 0
                let octEff: Float = max(octManual, octAuto) * octLevel
                octSmooth += (octEff - octSmooth) * 0.0015
                let voiceCount: Int = octSmooth > 0.002 ? 8 : 4
                for v in 0..<8 {
                    if snapMode {
                        if vFade[v] < 0.5 && abs(target[v] - cur[v]) > 0.02 { vFade[v] = 1 }
                        if vFade[v] > 0.5 && vFade[v] < 1.5 {
                            vGain[v] -= fadeOutStep
                            if vGain[v] <= 0 {
                                vGain[v] = 0
                                cur[v] = target[v]
                                vFade[v] = 2
                            }
                        } else if vFade[v] >= 1.5 {
                            vGain[v] += fadeInStep
                            if vGain[v] >= 1 {
                                vGain[v] = 1
                                vFade[v] = 0
                            }
                        }
                    } else {
                        cur[v] += (target[v] - cur[v]) * slew
                        vGain[v] = 1
                        vFade[v] = 0
                    }
                    if v >= voiceCount { continue }
                    var inclusion: Float = 1
                    if v >= 4 {
                        let vi: Int = v - 4
                        let included: Bool = octMask == 2 || (octMask == 1 && vi >= 2) || (octMask == 0 && vi == 3)
                        if !included { continue }
                        inclusion = octSmooth
                    }
                    let semis: Float = (cur[v] - 69) / 12
                    var freq: Double = Double(440 * exp2f(semis))
                    if sound == 2 || sound == 8 {
                        freq = freq * Double(1 + 0.0029 * bloom * vib)
                    }
                    if sound == 5 {
                        let vph: Float = 0.17 * Float(v)
                        let wowV: Float = sinf(twoPi * (Float(lfo[3]) + vph))
                        let flutV: Float = sinf(twoPi * (Float(lfo[4]) + 2 * vph))
                        freq = freq * Double(1 + 0.0035 * wowV + 0.0007 * flutV)
                    }
                    let inc1: Double = freq * up / sr
                    let inc2: Double = freq * down / sr
                    ph1[v] += inc1
                    if ph1[v] >= 1 { ph1[v] -= 1 }
                    ph2[v] += inc2
                    if ph2[v] >= 1 { ph2[v] -= 1 }
                    let vm: Int = v % 4
                    let baseLevel: Float = vm == 0 ? 1.0 : (vm == 3 ? 0.7 : 0.85)
                    let level: Float = baseLevel * inclusion
                    let aV: Float = v >= 4 ? aOct : a

                    var vOut: Float = 0
                    if sound == 2 {
                        let s1: Float = osc(ph1[v], inc1, pulseW, w0, w1, w2, w3)
                        let s2: Float = osc(ph2[v], inc2, pulseW, w0, w1, w2, w3)
                        let x: Float = 0.5 * (s1 + s2) + 0.05 * nz
                        lp1[v] += aV * (x - lp1[v])
                        let xf: Float = lp1[v]
                        let i0: Int = v * 6
                        let low1: Float = fs[i0] + f1 * fs[i0 + 1]
                        let high1: Float = xf - low1 - 0.25 * fs[i0 + 1]
                        let band1: Float = f1 * high1 + fs[i0 + 1]
                        fs[i0] = low1
                        fs[i0 + 1] = band1
                        let low2: Float = fs[i0 + 2] + f2 * fs[i0 + 3]
                        let high2: Float = xf - low2 - 0.25 * fs[i0 + 3]
                        let band2: Float = f2 * high2 + fs[i0 + 3]
                        fs[i0 + 2] = low2
                        fs[i0 + 3] = band2
                        let low3: Float = fs[i0 + 4] + f3 * fs[i0 + 5]
                        let high3: Float = xf - low3 - 0.25 * fs[i0 + 5]
                        let band3: Float = f3 * high3 + fs[i0 + 5]
                        fs[i0 + 4] = low3
                        fs[i0 + 5] = band3
                        let voiced: Float = band1 + 0.8 * band2 + 0.4 * band3
                        vOut = voiced * level * 1.6
                    } else {
                        var x: Float = 0
                        if sound == 1 {
                            ph3[v] += freq * 0.5 / sr
                            if ph3[v] >= 1 { ph3[v] -= 1 }
                            let s1: Float = osc(ph1[v], inc1, pulseW, w0, w1, w2, w3)
                            let s2: Float = osc(ph2[v], inc2, pulseW, w0, w1, w2, w3)
                            let tri: Float = 4 * abs(Float(ph1[v]) - 0.5) - 1
                            let sub: Float = sinf(twoPi * Float(ph3[v]))
                            let sawPart: Float = 0.35 * (s1 + s2)
                            x = sawPart + 0.3 * tri + 0.25 * sub
                        } else if sound == 3 {
                            let p1: Float = Float(ph1[v])
                            let p2: Float = Float(ph2[v])
                            let w3: Float = 0.15 + 0.35 * bloom
                            let w5: Float = 0.05 + 0.2 * bloom
                            let a1: Float = sinf(twoPi * p1) + 0.5 * sinf(2 * twoPi * p1)
                            let a2: Float = w3 * sinf(3 * twoPi * p1) + w5 * sinf(5 * twoPi * p1)
                            let a3: Float = 0.6 * sinf(twoPi * p2) + 0.3 * sinf(2 * twoPi * p2)
                            x = (a1 + a2 + a3) * 0.4
                        } else if sound == 4 {
                            let k: Int = v * 4
                            let incA: Double = freq * (1 + 2.2 * detune) / sr
                            let incB: Double = freq * (1 - 2.2 * detune) / sr
                            phx[k] += incA
                            if phx[k] >= 1 { phx[k] -= 1 }
                            phx[k + 1] += incB
                            if phx[k + 1] >= 1 { phx[k + 1] -= 1 }
                            let s1: Float = osc(ph1[v], inc1, pulseW, w0, w1, w2, w3)
                            let s2: Float = osc(ph2[v], inc2, pulseW, w0, w1, w2, w3)
                            let s3: Float = osc(phx[k], incA, pulseW, w0, w1, w2, w3)
                            let s4: Float = osc(phx[k + 1], incB, pulseW, w0, w1, w2, w3)
                            x = 0.25 * (s1 + s2 + s3 + s4)
                        } else if sound == 5 {
                            let s1: Float = osc(ph1[v], inc1, pulseW, w0, w1, w2, w3)
                            let s2: Float = osc(ph2[v], inc2, pulseW, w0, w1, w2, w3)
                            let body: Float = 0.5 * (s1 + s2) + 0.03 * nz
                            x = tanhf(1.4 * body) * 0.8
                        } else if sound == 6 {
                            let p1: Float = Float(ph1[v])
                            let tone: Float = 0.55 * sinf(twoPi * p1) + 0.12 * sinf(2 * twoPi * p1)
                            let fb: Float = 2 * sinf(Float.pi * Float(min(freq * 2, 6000.0)) / srF)
                            let j0: Int = v * 6
                            let lowB: Float = fs[j0] + fb * fs[j0 + 1]
                            let highB: Float = nz - lowB - 0.12 * fs[j0 + 1]
                            let bandB: Float = fb * highB + fs[j0 + 1]
                            fs[j0] = lowB
                            fs[j0 + 1] = bandB
                            let breathGain: Float = 0.5 - 0.25 * bloom
                            x = tone + breathGain * bandB
                        } else if sound == 7 {
                            let p: Float = Float(ph1[v])
                            let upper: Float = 1 + 2 * tensionO
                            let lowH: Float = sinf(twoPi * p) + 0.8 * sinf(2 * twoPi * p) + 0.5 * sinf(3 * twoPi * p)
                            let highH: Float = 0.35 * sinf(4 * twoPi * p) + 0.2 * sinf(6 * twoPi * p) + 0.12 * sinf(8 * twoPi * p)
                            x = (lowH + upper * highH) * 0.3 * (1 + 0.08 * vib)
                        } else if sound == 8 {
                            ph3[v] += freq * 2 / sr
                            if ph3[v] >= 1 { ph3[v] -= 1 }
                            let s1: Float = osc(ph1[v], inc1, harmW, 0, 0, 0.4, 0.6)
                            let s2: Float = osc(ph2[v], inc2, harmW, 0, 0, 0.4, 0.6)
                            let s3: Float = osc(ph3[v], freq * 2 / sr, harmW, 0, 0, 0.4, 0.6)
                            x = 0.4 * (s1 + s2) + 0.25 * s3 + 0.03 * nz
                        } else if sound == 9 {
                            ph3[v] += freq * 0.5 / sr
                            if ph3[v] >= 1 { ph3[v] -= 1 }
                            let swing: Float = sinf(twoPi * (Float(lfo[5]) + 0.19 * Float(v)))
                            let pwm: Double = 0.5 + 0.36 * Double(swing)
                            var pp: Double = ph2[v] + pwm
                            if pp >= 1 { pp -= 1 }
                            let saw: Double = polyBlepSaw(ph1[v], inc1)
                            let pul: Double = polyBlepSaw(ph2[v], inc2) - polyBlepSaw(pp, inc2)
                            let sub: Float = sinf(twoPi * Float(ph3[v]))
                            x = 0.4 * Float(saw) + 0.28 * Float(pul) + 0.25 * sub
                        } else if sound == 10 {
                            ph3[v] += freq / sr
                            if ph3[v] >= 1 { ph3[v] -= 1 }
                            let t1: Float = sinf(twoPi * Float(ph1[v]))
                            let t2: Float = sinf(twoPi * Float(ph2[v]))
                            let t3: Float = sinf(twoPi * Float(ph3[v]))
                            let t4: Float = sinf(2 * twoPi * Float(ph3[v]))
                            let warmth: Float = 0.08 + 0.2 * bloom
                            x = 0.4 * (t1 + t2 + t3) + warmth * t4
                        } else if sound == 11 {
                            // Zephyr: a clear pitched body, thin upper harmonics that shimmer in and out, and a pitched hiss
                            let zp: Float = Float(ph1[v])
                            let z1: Float = sinf(twoPi * zp)
                            let z2: Float = sinf(2 * twoPi * zp)
                            let z3: Float = sinf(3 * twoPi * zp)
                            let z4: Float = sinf(4 * twoPi * zp)
                            let z5: Float = sinf(5 * twoPi * zp)
                            let z6: Float = sinf(6 * twoPi * zp)
                            let z8: Float = sinf(8 * twoPi * zp)
                            let bodyZ: Float = 0.5 * z1 + 0.3 * z2 + 0.22 * z3
                            let edgeA: Float = 0.28 * z4 * zs1 + 0.24 * z5 * zs2
                            let edgeB: Float = 0.2 * z6 * zs3 + 0.14 * z8 * zs4
                            let chop: Float = 1 - zVoiced + zVoiced * (0.5 + 0.5 * sinf(twoPi * Float(ph2[v])))
                            let hissZ: Float = nb * chop * 1.2
                            x = bodyZ + zBuzz * (edgeA + edgeB) + zHiss * 0.5 * hissZ
                        } else {
                            let s1: Float = osc(ph1[v], inc1, pulseW, w0, w1, w2, w3)
                            let s2: Float = osc(ph2[v], inc2, pulseW, w0, w1, w2, w3)
                            x = 0.5 * (s1 + s2)
                        }
                        if softApply {
                            // tame the saw: roll its upper harmonics off at a fixed multiple of the note's own pitch
                            let aT: Float = 1 - expf(-twoPi * min(softK * Float(freq), 0.45 * srF) / srF)
                            tm[v] += aT * (x - tm[v])
                            tm2[v] += aT * (tm[v] - tm2[v])
                            x = tm2[v]
                        }
                        lp1[v] += aV * (x - lp1[v])
                        lp2[v] += aV * (lp1[v] - lp2[v])
                        vOut = lp2[v] * level
                    }
                    if fmLevel > 0.001 {
                        phc[v] += freq / sr
                        if phc[v] >= 1 { phc[v] -= 1 }
                        phm[v] += freq * fmRatio / sr
                        if phm[v] >= 1 { phm[v] -= 1 }
                        let modS: Float = sinf(twoPi * Float(phm[v]))
                        let fmv: Float = sinf(twoPi * Float(phc[v]) + fmIdx * modS)
                        vOut += fmv * fmLevel * level * 0.5
                    }
                    vOut *= vGain[v]
                    mixL += vOut * panL[v]
                    mixR += vOut * panR[v]
                }

                let duckTarget: Float = 1 - pumpAmt * pumpEnv
                duckS += (duckTarget - duckS) * duckCoef
                let duck: Float = duckS
                let dryL: Float = tanhf(mixL * trim * env * master * duck)
                let dryR: Float = tanhf(mixR * trim * env * master * duck)
                let mono: Float = 0.5 * (dryL + dryR)

                delay[w] = mono
                var left: Float = dryL
                var right: Float = dryR
                if chorusEff > 0.001 {
                    lfo[2] += chorusInc
                    if lfo[2] >= 1 { lfo[2] -= 1 }
                    let c1: Float = sinf(twoPi * Float(lfo[2]))
                    let c2: Float = sinf(twoPi * (Float(lfo[2]) + 0.33))
                    let dL: Float = (0.012 + 0.0035 * c1) * srF
                    let dR: Float = (0.017 + 0.0035 * c2) * srF
                    let posL: Float = Float(w) - dL
                    let posR: Float = Float(w) - dR
                    let iL: Int = Int(floorf(posL))
                    let iR: Int = Int(floorf(posR))
                    let fL: Float = posL - Float(iL)
                    let fR: Float = posR - Float(iR)
                    let l0: Float = delay[iL & mask]
                    let l1: Float = delay[(iL + 1) & mask]
                    let r0: Float = delay[iR & mask]
                    let r1: Float = delay[(iR + 1) & mask]
                    let wetL: Float = l0 + (l1 - l0) * fL
                    let wetR: Float = r0 + (r1 - r0) * fR
                    let dryMix: Float = 1 - 0.35 * chorusEff
                    if isMono {
                        let blended: Float = mono * dryMix + wetL * chorusEff * 0.7
                        left = blended
                        right = blended
                    } else {
                        left = dryL * dryMix + wetL * chorusEff * 0.7
                        right = dryR * dryMix + wetR * chorusEff * 0.7
                    }
                } else if isMono {
                    left = mono
                    right = mono
                }

                // bass pulse: sample-accurate beat, then a soft plucked or synth bass note
                var fire: Bool = pendingFire
                pendingFire = false
                if pulseSec > 0.01 {
                    bCount -= 1
                    if bCount <= 0 {
                        fire = true
                        bCount += intervalSamples
                    }
                }
                if fire {
                    pitchB = params[30]
                    dEnv = params[27]
                    if midiBassCh > 0 && os_unfair_lock_trylock(midiLock) {
                        let n = Int(midiN[0])
                        if n < 128 {
                            midiQ[n * 4] = 1
                            midiQ[n * 4 + 1] = Int32(midiBassCh)
                            midiQ[n * 4 + 2] = Int32(max(0, min(127, Int(pitchB.rounded()))))
                            midiQ[n * 4 + 3] = Int32(40 + Int(dEnv * 80))
                            midiN[0] = Int32(n + 1)
                        }
                        os_unfair_lock_unlock(midiLock)
                    }
                    fEnvB = 1
                    pumpEnv = 1
                }
                // the output level follows the envelope with a 4 ms lag and the oscillator phase is never reset,
                // so a new note starts without cutting the old one off (that cut was the tick)
                atkPos += (dEnv - atkPos) * ampCoef
                dEnv *= bDecayCoef
                fEnvB *= bFilterCoef
                pumpEnv *= pumpCoef
                var bassS: Float = 0
                if atkPos > 0.0003 {
                    let fq: Double = Double(440 * exp2f((pitchB - 69) / 12))
                    let bInc: Double = fq / sr
                    bPh += bInc
                    if bPh >= 1 { bPh -= 1 }
                    bSub += bInc * 0.5
                    if bSub >= 1 { bSub -= 1 }
                    let sawB: Float = Float(polyBlepSaw(bPh, bInc))
                    var bx: Float = 0
                    var bCut: Float = 0
                    if bassKind == 1 {
                        var tq: Double = bPh + 0.75
                        if tq >= 1 { tq -= 1 }
                        let tri: Float = 4 * abs(Float(tq) - 0.5) - 1
                        bx = 0.55 * tri + 0.5 * sinf(twoPi * Float(bSub))
                        bCut = 300 + 1400 * fEnvB
                    } else if bassKind == 2 {
                        let sn: Float = sinf(twoPi * Float(bPh))
                        let sn2: Float = sinf(2 * twoPi * Float(bPh))
                        bx = sn + 0.15 * sn2
                        bCut = 250 + 800 * fEnvB
                    } else {
                        let sn: Float = sinf(twoPi * Float(bPh))
                        let sn2: Float = sinf(2 * twoPi * Float(bPh))
                        bx = 0.8 * sn + 0.3 * sawB * fEnvB + 0.1 * sn2
                        bCut = 180 + 1600 * fEnvB
                    }
                    let ba: Float = 1 - expf(-twoPi * min(bCut, 0.45 * srF) / srF)
                    bl1 += ba * (bx - bl1)
                    bl2 += ba * (bl1 - bl2)
                    bassS = bl2 * atkPos * bassLevel * 0.7 * bassInt
                }


                // stardust: random bell-like grains drawn from the current harmony
                let sdOn: Bool = sdIdle || env > 0.05
                if sdOn && sdRateNow > 0.01 {
                    sdCount -= 1
                    if sdCount <= 0 {
                        let u: Float = rand01() * 0.999 + 0.0005
                        sdCount = Double(-logf(u)) * sr / Double(sdRateNow)
                        var slot: Int = 0
                        var quiet: Float = 10
                        for k in 0..<16 {
                            if pAmp[k] < quiet {
                                quiet = pAmp[k]
                                slot = k
                            }
                        }
                        var note: Int = sdLow + 7
                        for _ in 0..<24 {
                            let cand: Int = sdLow + Int(rand01() * sdSpan)
                            if ((sdMask >> (cand % 12)) & 1) == 1 {
                                note = cand
                                break
                            }
                        }
                        if midiChimeCh > 0 && os_unfair_lock_trylock(midiLock) {
                            let n = Int(midiN[0])
                            if n < 128 {
                                midiQ[n * 4] = 2
                                midiQ[n * 4 + 1] = Int32(midiChimeCh)
                                midiQ[n * 4 + 2] = Int32(max(0, min(127, note)))
                                midiQ[n * 4 + 3] = Int32(45 + Int(rand01() * 55))
                                midiN[0] = Int32(n + 1)
                            }
                            os_unfair_lock_unlock(midiLock)
                        }
                        let nf: Double = Double(440 * exp2f(Float(note - 69) / 12))
                        var ratio: Float = 3.5
                        var gidx: Float = 1.5
                        var dec: Float = 2.2
                        var gainK: Float = 0.3
                        var slide: Float = 0
                        if sdKind == 1 {
                            ratio = 2; gidx = 1.4; dec = 0.3; gainK = 0.45
                        } else if sdKind == 2 {
                            ratio = 1; gidx = 0.1; dec = 0.1; gainK = 0.5; slide = 1
                        } else if sdKind == 3 {
                            ratio = 1; gidx = 0.25; dec = 1.6; gainK = 0.5
                        } else if sdKind == 4 {
                            ratio = 5.01; gidx = 3; dec = 0.12; gainK = 0.35
                        }
                        pInc[slot] = nf / sr
                        pIncM[slot] = nf * Double(ratio) / sr
                        pIdx[slot] = gidx * sdBright
                        pDec[slot] = expf(-4 / (dec * sdLength * srF))
                        pAmp[slot] = 1
                        pAtk[slot] = 0
                        pSlide[slot] = slide
                        pGain[slot] = gainK * (0.7 + 0.6 * rand01())
                        pKind[slot] = 0
                        if sdKind >= 5 {
                            // struck metal, wood, glass or bowl: a handful of sine modes with their own ring times
                            let mk: Int = (sdKind - 5) * 15
                            let mf: Double = nf
                            var longest: Float = 0.1
                            for j in 0..<5 {
                                let idx: Int = slot * 5 + j
                                let ratioJ: Float = modalTable[mk + j]
                                let ampJ: Float = modalTable[mk + 5 + j]
                                let secs: Float = max(0.02, modalTable[mk + 10 + j] * sdLength)
                                var scaled: Float = ampJ
                                if j > 0 && j < 4 {
                                    scaled = ampJ * sdBright
                                    let ex: Float = 0.9 * (5 - sdStrike) / 10 * (ratioJ - 1)
                                    scaled = scaled * min(1.5, expf(-ex))
                                }
                                pPInc[idx] = mf * Double(ratioJ) / sr
                                pPh[idx] = 0
                                pPA[idx] = scaled
                                pPD[idx] = expf(-4 / (secs * srF))
                                if ampJ > 0 && secs > longest { longest = secs }
                            }
                            pKind[slot] = 1
                            pDec[slot] = expf(-4 / (longest * srF))
                            pAmp[slot] = 1
                            pAtk[slot] = 0
                            var gk: Float = 0.22
                            if sdKind == 6 || sdKind == 7 {
                                gk = 0.32
                            } else if sdKind == 8 {
                                gk = 0.2
                            } else if sdKind == 9 {
                                gk = 0.25
                            }
                            pGain[slot] = gk * (0.7 + 0.6 * rand01())
                        }
                        let fq: Double = nf
                        // high notes sound louder to the ear, so ease them down toward the loudness of the low ones
                        if fq > 800 {
                            pGain[slot] = pGain[slot] * powf(800 / Float(fq), 0.45)
                        }
                        var atkSec: Float = 0.0003 * powf(1.6, sdAttack)
                        if sdFollow {
                            atkSec = 0.15 * powf(1.4, sdAttack) / Float(fq)
                        }
                        atkSec = min(0.05, max(0.0008, atkSec))
                        pAtkInc[slot] = 1 / (atkSec * srF)
                        let pos: Float = (rand01() * 2 - 1) * spreadNow
                        let th: Float = (pos + 1) * Float.pi / 4
                        pPanL[slot] = cosf(th) * 1.4142
                        pPanR[slot] = sinf(th) * 1.4142
                    }
                }
                var spL: Float = 0
                var spR: Float = 0
                for k in 0..<16 {
                    let amp: Float = pAmp[k]
                    if amp > 0.0005 {
                        var g: Float = 0
                        if pKind[k] > 0.5 {
                            pAtk[k] = min(1, pAtk[k] + pAtkInc[k])
                            var acc: Float = 0
                            for j in 0..<5 {
                                let idx: Int = k * 5 + j
                                let pa: Float = pPA[idx]
                                if pa > 0.0003 {
                                    pPh[idx] += pPInc[idx]
                                    if pPh[idx] >= 1 { pPh[idx] -= 1 }
                                    acc += sinf(twoPi * Float(pPh[idx])) * pa
                                    pPA[idx] = pa * pPD[idx]
                                }
                            }
                            g = acc * pAtk[k] * pGain[k]
                        } else {
                            let bend: Double = Double(1 - 0.1 * pSlide[k])
                            pCar[k] += pInc[k] * bend
                            if pCar[k] >= 1 { pCar[k] -= 1 }
                            pMod[k] += pIncM[k] * bend
                            if pMod[k] >= 1 { pMod[k] -= 1 }
                            pSlide[k] *= slideCoef
                            pAtk[k] = min(1, pAtk[k] + pAtkInc[k])
                            let ms: Float = sinf(twoPi * Float(pMod[k]))
                            let cs: Float = sinf(twoPi * Float(pCar[k]) + pIdx[k] * amp * ms)
                            g = cs * amp * pAtk[k] * pGain[k]
                        }
                        spL += g * pPanL[k]
                        spR += g * pPanR[k]
                        pAmp[k] = amp * pDec[k]
                    }
                }
                let sdGate: Float = sdIdle ? 1 : min(1, env * 3)
                let sdScale: Float = sdLevel * master * sdGate * 0.7 * chimeInt

                var texL: Float = 0
                var texR: Float = 0
                let txActive: Bool = txOn && (txIdle || env > 0.05)
                if txActive {
                    txD[0] += txDt
                    if txD[0] >= txD[1] {
                        txD[0] -= txD[1]
                        if txD[0] > 5 { txD[0] = 0 }
                        txNewCycle()
                    }
                    let tc: Float = Float(txD[0])
                    let cm: Int = Int(txF[1])
                    var shape: Float = 1
                    if cm == 1 || cm == 3 {
                        let att: Float = cm == 3 ? 0.03 : 0.25
                        let rise: Float = 1 - expf(-tc / att)
                        let fall: Float = expf(-tc / Float(txD[2]))
                        shape = rise * fall * 1.4 * txF[0]
                    } else if cm == 2 {
                        let bell: Float = 0.5 - 0.5 * cosf(twoPi * tc / Float(txD[1]))
                        shape = powf(bell, 1.4) * txF[0]
                    }
                    // the flow is a little lumpy, like seeds catching on the spines
                    txD[4] -= 1
                    if txD[4] <= 0 {
                        txD[4] = sr * (0.03 + 0.08 * Double(rand01()))
                        txF[10] = 0.4 + 1.2 * rand01()
                    }
                    txF[2] += (txF[10] - txF[2]) * txLumpCoef
                    let lump: Float = 1 + (txF[2] - 1) * (0.3 + 0.7 * txVary)
                    let flow: Float = shape * lump
                    if rand01() < txRate * flow * Float(txDt) {
                        let r: Float = rand01()
                        let a: Float = (0.15 + 0.85 * r * r * r) * (0.08 + 0.92 * min(1, shape))
                        let f: Float = min(0.45 * srF, txSize * exp2f((rand01() - 0.5) * 1.8))
                        let th: Float = twoPi * f / srF
                        var tau: Float = 0.003 + 0.004 * rand01()
                        tau = tau * min(2.5, max(0.5, sqrtf(3000 / f)))
                        let rr: Float = expf(-1 / (tau * srF))
                        let slot: Int = Int(txF[9]) % 8
                        txF[9] = Float((slot + 1) % 8)
                        let b: Int = slot * 8
                        txSlot[b] = 2 * rr * cosf(th)
                        txSlot[b + 1] = rr * rr
                        let pos: Float = (rand01() * 2 - 1) * spreadNow
                        let pth: Float = (pos + 1) * Float.pi / 4
                        txSlot[b + 4] = cosf(pth) * 1.4142
                        txSlot[b + 5] = sinf(pth) * 1.4142
                        txSlot[b + 6] = a
                        txSlot[b + 7] = sinf(th)
                        // each pebble also scrapes a little at the spot where it lands
                        txF[11] = max(txF[11], a * 0.6 * txSlot[b + 4])
                        txF[12] = max(txF[12], a * 0.6 * txSlot[b + 5])
                    }
                    let nz: Float = rand01() * 2 - 1
                    var pl: Float = 0
                    var pr: Float = 0
                    for k in 0..<8 {
                        let b: Int = k * 8
                        let y1: Float = txSlot[b + 2]
                        let ex: Float = txSlot[b + 6]
                        if ex > 0.0005 || abs(y1) > 0.0003 {
                            let y: Float = txSlot[b] * y1 - txSlot[b + 1] * txSlot[b + 3] + nz * ex * txSlot[b + 7]
                            txSlot[b + 3] = y1
                            txSlot[b + 2] = y
                            txSlot[b + 6] = ex * excDecay
                            pl += pegGain * y * txSlot[b + 4]
                            pr += pegGain * y * txSlot[b + 5]
                        }
                    }
                    // the slide is made of tiny specks that fall as often as the pebbles do, so it follows the flow grain by grain
                    let dustP: Float = 4000 * flow * Float(txDt)
                    if rand01() < dustP * 2 {
                        let q: Float = rand01()
                        let dp: Float = ((rand01() * 2 - 1) * spreadNow + 1) * Float.pi / 4
                        txF[11] = max(txF[11], q * q * cosf(dp) * 1.4142)
                        txF[12] = max(txF[12], q * q * sinf(dp) * 1.4142)
                    }
                    txF[11] *= dustDecay
                    txF[12] *= dustDecay
                    let nS: Float = rand01() * 2 - 1
                    let nL: Float = nS * 0.7 + (rand01() * 2 - 1) * 0.3
                    let nR: Float = nS * 0.7 + (rand01() * 2 - 1) * 0.3
                    txF[3] += hissK1 * (nL - txF[3])
                    txF[4] += hissK2 * (txF[3] - txF[4])
                    txF[5] += hissK1 * (nR - txF[5])
                    txF[6] += hissK2 * (txF[5] - txF[6])
                    let hissAmp: Float = txHiss * flow
                    let hl: Float = (txF[3] - txF[4]) * txF[11] * hissAmp
                    let hr: Float = (txF[5] - txF[6]) * txF[12] * hissAmp
                    if surfOn {
                        let xl: Float = (pl + hl) * 0.5 + nL * txF[11] * hissAmp * 0.5
                        let xr: Float = (pr + hr) * 0.5 + nR * txF[12] * hissAmp * 0.5
                        var wl: Float = 0
                        var wr: Float = 0
                        for k in 0..<4 {
                            let c1: Float = txSurf[k * 4]
                            let c2: Float = txSurf[k * 4 + 1]
                            let gi: Float = txSurf[k * 4 + 2]
                            let il: Int = 16 + k * 2
                            let ir: Int = 24 + k * 2
                            let yl: Float = c1 * txF[il] - c2 * txF[il + 1] + xl * gi
                            txF[il + 1] = txF[il]
                            txF[il] = yl
                            let yr: Float = c1 * txF[ir] - c2 * txF[ir + 1] + xr * gi
                            txF[ir + 1] = txF[ir]
                            txF[ir] = yr
                            wl += yl
                            wr += yr
                        }
                        texL = (pl + hl) * surfDry + wl * txBody
                        texR = (pr + hr) * surfDry + wr * txBody
                    } else {
                        texL = pl + hl
                        texR = pr + hr
                    }
                }
                // loud pebbles can pile up, so ease the peaks down without touching the quiet detail
                texL = texL / (1 + abs(texL))
                texR = texR / (1 + abs(texR))
                let txGate: Float = txIdle ? 1 : min(1, env * 3)
                let texScale: Float = txLevel * master * txGate * 0.8

                let burstS: Float = 0
                outL[i] = left * chordInt + bassS + spL * sdScale + texL * texScale + burstS
                outR[i] = right * chordInt + bassS + spR * sdScale + texR * texScale + burstS
                w = (w + 1) & mask
            }
            bassF[0] = atkPos
            bassF[1] = dEnv
            bassF[2] = fEnvB
            bassF[3] = bl1
            bassF[4] = bl2
            bassF[5] = pitchB
            bassF[6] = pumpEnv
            bassF[7] = duckS
            bassD[0] = bPh
            bassD[1] = bSub
            bassD[2] = bCount
            bassD[3] = sdCount
            envState[0] = env
            envState[1] = bloom
            envState[2] = octSmooth
            nbS[0] = nl1
            nbS[1] = nl2
            nbS[2] = burstEnv
            nbS[3] = gate
            noise[0] = rng
            delayW[0] = w
        }

        return AVAudioSourceNode { (_: UnsafeMutablePointer<ObjCBool>, _: UnsafePointer<AudioTimeStamp>, frameCount: AVAudioFrameCount, audioBufferList: UnsafeMutablePointer<AudioBufferList>) -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let n = Int(frameCount)
            guard let first = abl.first, let rawL = first.mData else { return noErr }
            let outL = rawL.assumingMemoryBound(to: Float.self)
            if abl.count > 1, let rawR = abl[1].mData {
                render(n, outL, rawR.assumingMemoryBound(to: Float.self))
            } else {
                render(n, outL, outL)
            }
            return noErr
        }
    }
}

/// Surface bank: per surface a loudness gain, then four resonances of (Hz, decay seconds, weight).
/// Umbrella, thin wood, box, drum skin, tin roof. All are kept short so they colour the pebbles without ringing.
private let txSurfTable: [Float] = [
    2.1, 700, 0.0025, 1, 1500, 0.0022, 1, 2600, 0.002, 0.8, 4200, 0.0015, 0.5,
    3.8, 330, 0.006, 1, 760, 0.0045, 0.9, 1350, 0.0035, 0.6, 2200, 0.0028, 0.4,
    5.1, 180, 0.010, 1, 360, 0.008, 0.9, 640, 0.0055, 0.7, 1000, 0.004, 0.4,
    7.2, 110, 0.016, 1, 170, 0.013, 0.8, 240, 0.010, 0.6, 360, 0.007, 0.4,
    2.0, 900, 0.0035, 1, 1800, 0.003, 1, 3000, 0.0022, 0.9, 4800, 0.0016, 0.7
]
