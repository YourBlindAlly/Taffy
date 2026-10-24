import AVFoundation
import Foundation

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
    private var source: AVAudioSourceNode?
    private let monoMixer = AVAudioMixerNode()
    private var wiredFormat: AVAudioFormat?
    private var monoOutput = false

    // 0 gate, 1 tension, 2 brightness, 3 master, 4 glide seconds, 5 jump request,
    // 6 sound, 7 bloom seconds, 8 chorus amount, 9 stretch brightens, 10 wave position 0-3,
    // 11 pulse width, 12 release time constant, 13 stretch detune, 14 stretch wave morph, 15 stretch vowel,
    // 16 octave manual, 17 octave from bloom, 18 octave from stretch, 19 octave voices (0 top, 1 top two, 2 all), 20 octave level,
    // 21 choir vowel set, 22 mono output, 23 stereo spread
    private let params = UnsafeMutablePointer<Float>.allocate(capacity: 24)
    private let target = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let cur = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let lp1 = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let lp2 = UnsafeMutablePointer<Float>.allocate(capacity: 8)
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

    init() {
        params.initialize(repeating: 0, count: 24)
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
        target.initialize(repeating: 60, count: 8)
        cur.initialize(repeating: 60, count: 8)
        lp1.initialize(repeating: 0, count: 8)
        lp2.initialize(repeating: 0, count: 8)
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
            engine.connect(node, to: reverb, format: format)
            wiredFormat = format
            wireOutput()
            reverb.loadFactoryPreset(.largeHall)
            reverb.wetDryMix = 32
            source = node
        }
        try? engine.start()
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
    func setTension(_ t: Double) { params[1] = Float(max(0, min(1, t))) }
    func setBrightness(_ b: Double) { params[2] = Float(max(0, min(1, b))) }
    func setMaster(_ m: Double) { params[3] = Float(max(0, min(1.5, m))) }
    func setGlide(_ seconds: Double) { params[4] = Float(max(0.003, seconds)) }
    func setSound(_ s: Int) { params[6] = Float(s) }
    func setBloom(_ seconds: Double) { params[7] = Float(max(0, min(6, seconds))) }
    func setChorus(_ c: Double) { params[8] = Float(max(0, min(1, c))) }
    func setTensionAmount(_ a: Double) { params[9] = Float(max(0, min(1, a))) }
    func setWave(_ w: Double) { params[10] = Float(max(0, min(3, w))) }
    func setPulseWidth(_ w: Double) { params[11] = Float(max(0.05, min(0.95, w))) }
    func setReleaseTime(_ seconds: Double) { params[12] = Float(max(0.02, min(4, seconds))) }
    func setDetuneAmount(_ a: Double) { params[13] = Float(max(0, min(1, a))) }
    func setMorphAmount(_ a: Double) { params[14] = Float(max(0, min(1, a))) }
    func setVowelAmount(_ a: Double) { params[15] = Float(max(0, min(1, a))) }
    func setOctaveManual(_ a: Double) { params[16] = Float(max(0, min(1, a))) }
    func setOctaveBloom(_ a: Double) { params[17] = Float(max(0, min(1, a))) }
    func setOctaveStretch(_ a: Double) { params[18] = Float(max(0, min(1, a))) }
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
        let ph1 = self.ph1, ph2 = self.ph2, ph3 = self.ph3, phx = self.phx
        let panL = self.panL, panR = self.panR
        let envState = self.envState, lfo = self.lfo, noise = self.noise
        let delay = self.delay, delayW = self.delayW
        let srF: Float = Float(sr)
        let twoPi: Float = 2 * Float.pi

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
            let tAmt: Float = params[9]
            let tensionRaw: Float = params[1]
            let tension: Float = tensionRaw * tAmt
            let wavePos: Float = min(3, max(0, params[10] + params[14] * tensionRaw * 1.5))
            let pulseW: Double = Double(params[11])
            let releaseTc: Float = params[12]
            let detAmt: Float = params[13]
            let vowelAmt: Float = params[15]
            let octManual: Float = params[16]
            let octBloomAmt: Float = params[17]
            let octStretchAmt: Float = params[18]
            let octMask: Int = Int(params[19])
            let octLevel: Float = params[20]
            let w0: Float = max(0, 1 - abs(wavePos - 0))
            let w1: Float = max(0, 1 - abs(wavePos - 1))
            let w2: Float = max(0, 1 - abs(wavePos - 2))
            let w3: Float = max(0, 1 - abs(wavePos - 3))
            let bright: Float = params[2]
            let master: Float = params[3]
            let glide: Float = params[4]
            let sound: Int = Int(params[6])
            let bloomSec: Float = params[7]
            let chorusAmt: Float = params[8]
            let choirVowel: Int = Int(params[21])
            let isMono: Bool = params[22] > 0.5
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
            }

            let slew: Float = 1 - expf(-1 / (glide * srF))
            let attackTc: Float = 0.06 + 0.22 * bloomSec
            let attack: Float = 1 - expf(-1 / (attackTc * srF))
            let release: Float = 1 - expf(-1 / (releaseTc * srF))
            let envCoef: Float = gate > 0.5 ? attack : release
            let envTarget: Float = gate > 0.5 ? 1 : 0
            let bloomTc: Float = max(0.05, bloomSec) / 3
            let bloomUp: Float = 1 - expf(-1 / (bloomTc * srF))
            let bloomDown: Float = 1 - expf(-1 / (1.5 * srF))
            let bloomCoef: Float = gate > 0.5 ? bloomUp : bloomDown
            let bloomAmt: Float = min(1, bloomSec)
            let detuneF: Float = (detBase + detRange * tensionRaw * detAmt) * 0.000578
            let detune: Double = Double(detuneF)
            let up: Double = 1 + detune
            let down: Double = 1 - detune
            let slowInc: Double = 0.11 / sr
            let vibInc: Double = 5.2 / sr
            let chorusInc: Double = 0.4 / sr
            let baseCutT: Float = baseCut + rangeCut * bright
            var env: Float = envState[0]
            var bloom: Float = envState[1]
            var octSmooth: Float = envState[2]
            var rng: UInt32 = noise[0]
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

            for i in 0..<n {
                env += (envTarget - env) * envCoef
                bloom += (envTarget - bloom) * bloomCoef

                lfo[0] += slowInc
                if lfo[0] >= 1 { lfo[0] -= 1 }
                lfo[1] += vibInc
                if lfo[1] >= 1 { lfo[1] -= 1 }
                let slow: Float = sinf(twoPi * Float(lfo[0]))
                let vib: Float = sinf(twoPi * Float(lfo[1]))
                lfo[3] += wowInc
                if lfo[3] >= 1 { lfo[3] -= 1 }
                lfo[4] += flutterInc
                if lfo[4] >= 1 { lfo[4] -= 1 }
                lfo[5] += pwmInc
                if lfo[5] >= 1 { lfo[5] -= 1 }

                let closed: Float = 0.7 * bloomAmt * (1 - bloom)
                let wobble: Float = 0.08 * bloomAmt * slow
                let cutMul: Float = (1 - closed) * (1 + wobble)
                let tensionMul: Float = 1 + 1.6 * tension
                let rawCut: Float = baseCutT * tensionMul * cutMul
                let cutoff: Float = min(rawCut, 0.45 * srF)
                let a: Float = 1 - expf(-twoPi * cutoff / srF)
                let octCut: Float = min(cutoff * 2, 0.45 * srF)
                let aOct: Float = 1 - expf(-twoPi * octCut / srF)

                rng = rng &* 1664525 &+ 1013904223
                let nz: Float = Float(Int32(bitPattern: rng)) / 2147483648.0

                // choir vowel: ooh at the start, opening towards ahh as it blooms
                let open: Float = min(1, max(0, bloom * 0.85 + 0.15 * (slow * 0.5 + 0.5) + 0.5 * vowelAmt * tensionRaw))
                let f1: Float = 2 * sinf(Float.pi * (vs1 + (ve1 - vs1) * open) / srF)
                let f2: Float = 2 * sinf(Float.pi * (vs2 + (ve2 - vs2) * open) / srF)
                let f3: Float = 2 * sinf(Float.pi * (vs3 + (ve3 - vs3) * open) / srF)

                var mixL: Float = 0
                var mixR: Float = 0
                let octBloom: Float = octBloomAmt * bloom
                let octStretch: Float = octStretchAmt * tensionRaw
                let octEff: Float = max(octManual, max(octBloom, octStretch)) * octLevel
                octSmooth += (octEff - octSmooth) * 0.0015
                let voiceCount: Int = octSmooth > 0.002 ? 8 : 4
                for v in 0..<8 {
                    cur[v] += (target[v] - cur[v]) * slew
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
                            let upper: Float = 1 + 2 * tension
                            let lowH: Float = sinf(twoPi * p) + 0.8 * sinf(2 * twoPi * p) + 0.5 * sinf(3 * twoPi * p)
                            let highH: Float = 0.35 * sinf(4 * twoPi * p) + 0.2 * sinf(6 * twoPi * p) + 0.12 * sinf(8 * twoPi * p)
                            x = (lowH + upper * highH) * 0.3 * (1 + 0.08 * vib)
                        } else if sound == 8 {
                            ph3[v] += freq * 2 / sr
                            if ph3[v] >= 1 { ph3[v] -= 1 }
                            let s1: Float = osc(ph1[v], inc1, 0.3, 0, 0, 0.4, 0.6)
                            let s2: Float = osc(ph2[v], inc2, 0.3, 0, 0, 0.4, 0.6)
                            let s3: Float = osc(ph3[v], freq * 2 / sr, 0.3, 0, 0, 0.4, 0.6)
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
                        } else {
                            let s1: Float = osc(ph1[v], inc1, pulseW, w0, w1, w2, w3)
                            let s2: Float = osc(ph2[v], inc2, pulseW, w0, w1, w2, w3)
                            x = 0.5 * (s1 + s2)
                        }
                        lp1[v] += aV * (x - lp1[v])
                        lp2[v] += aV * (lp1[v] - lp2[v])
                        vOut = lp2[v] * level
                    }
                    mixL += vOut * panL[v]
                    mixR += vOut * panR[v]
                }

                let dryL: Float = tanhf(mixL * trim * env * master)
                let dryR: Float = tanhf(mixR * trim * env * master)
                let mono: Float = 0.5 * (dryL + dryR)

                delay[w] = mono
                var left: Float = dryL
                var right: Float = dryR
                if chorusAmt > 0.001 {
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
                    let dryMix: Float = 1 - 0.35 * chorusAmt
                    if isMono {
                        let blended: Float = mono * dryMix + wetL * chorusAmt * 0.7
                        left = blended
                        right = blended
                    } else {
                        left = dryL * dryMix + wetL * chorusAmt * 0.7
                        right = dryR * dryMix + wetR * chorusAmt * 0.7
                    }
                } else if isMono {
                    left = mono
                    right = mono
                }
                outL[i] = left
                outR[i] = right
                w = (w + 1) & mask
            }
            envState[0] = env
            envState[1] = bloom
            envState[2] = octSmooth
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
