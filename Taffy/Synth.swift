import AVFoundation
import Foundation

@inline(__always)
private func polyBlepSaw(_ phase: Double, _ dt: Double) -> Double {
    var s = 2 * phase - 1
    if phase < dt {
        let t = phase / dt
        s -= t + t - t * t - 1
    } else if phase > 1 - dt {
        let t = (phase - 1) / dt
        s -= t * t + t + t + 1
    }
    return s
}

/// Four-voice pad. Parameters are written on the main thread and read on the audio thread.
final class Synth {
    private let engine = AVAudioEngine()
    private let reverb = AVAudioUnitReverb()
    private var source: AVAudioSourceNode?

    // 0 gate, 1 tension, 2 brightness, 3 master, 4 glide seconds, 5 jump request
    private let params = UnsafeMutablePointer<Float>.allocate(capacity: 8)
    private let target = UnsafeMutablePointer<Float>.allocate(capacity: 4)
    private let cur = UnsafeMutablePointer<Float>.allocate(capacity: 4)
    private let lp1 = UnsafeMutablePointer<Float>.allocate(capacity: 4)
    private let lp2 = UnsafeMutablePointer<Float>.allocate(capacity: 4)
    private let ph1 = UnsafeMutablePointer<Double>.allocate(capacity: 4)
    private let ph2 = UnsafeMutablePointer<Double>.allocate(capacity: 4)
    private let envState = UnsafeMutablePointer<Float>.allocate(capacity: 1)

    init() {
        params.initialize(repeating: 0, count: 8)
        params[2] = 0.5
        params[3] = 0.7
        params[4] = 0.05
        target.initialize(repeating: 60, count: 4)
        cur.initialize(repeating: 60, count: 4)
        lp1.initialize(repeating: 0, count: 4)
        lp2.initialize(repeating: 0, count: 4)
        ph1.initialize(repeating: 0, count: 4)
        ph2.initialize(repeating: 0.37, count: 4)
        envState.initialize(repeating: 0, count: 1)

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
            engine.connect(node, to: reverb, format: format)
            engine.connect(reverb, to: engine.mainMixerNode, format: format)
            reverb.loadFactoryPreset(.largeHall)
            reverb.wetDryMix = 32
            source = node
        }
        try? engine.start()
    }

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

    /// Absolute MIDI note numbers for the four voices. jump moves straight there if the pad is silent.
    func setNotes(_ notes: [Double], jump: Bool) {
        for i in 0..<4 where i < notes.count { target[i] = Float(notes[i]) }
        if jump { params[5] = 1 }
    }

    private func makeSource(sampleRate sr: Double) -> AVAudioSourceNode {
        let params = self.params, target = self.target, cur = self.cur
        let lp1 = self.lp1, lp2 = self.lp2, ph1 = self.ph1, ph2 = self.ph2, envState = self.envState
        let srF: Float = Float(sr)

        func render(_ n: Int, _ out: UnsafeMutablePointer<Float>) {
            let gate: Float = params[0]
            let tension: Float = params[1]
            let bright: Float = params[2]
            let master: Float = params[3]
            let glide: Float = params[4]
            if params[5] > 0.5 {
                params[5] = 0
                if envState[0] < 0.02 {
                    for v in 0..<4 { cur[v] = target[v] }
                }
            }
            let slew: Float = 1 - expf(-1 / (glide * srF))
            let attack: Float = 1 - expf(-1 / (0.06 * srF))
            let release: Float = 1 - expf(-1 / (0.7 * srF))
            let envCoef: Float = gate > 0.5 ? attack : release
            let envTarget: Float = gate > 0.5 ? 1 : 0
            let rawCut: Float = (350 + 3200 * bright) * (1 + 1.6 * tension)
            let cutoff: Float = min(rawCut, 0.45 * srF)
            let a: Float = 1 - expf(-2 * Float.pi * cutoff / srF)
            let detuneF: Float = (3 + 14 * tension) * 0.000578
            let detune: Double = Double(detuneF)
            let up: Double = 1 + detune
            let down: Double = 1 - detune
            var env: Float = envState[0]

            for i in 0..<n {
                env += (envTarget - env) * envCoef
                var mix: Float = 0
                for v in 0..<4 {
                    cur[v] += (target[v] - cur[v]) * slew
                    let semis: Float = (cur[v] - 69) / 12
                    let freq: Double = Double(440 * exp2f(semis))
                    let inc1: Double = freq * up / sr
                    let inc2: Double = freq * down / sr
                    ph1[v] += inc1
                    if ph1[v] >= 1 { ph1[v] -= 1 }
                    ph2[v] += inc2
                    if ph2[v] >= 1 { ph2[v] -= 1 }
                    let s1: Double = polyBlepSaw(ph1[v], inc1)
                    let s2: Double = polyBlepSaw(ph2[v], inc2)
                    let x: Float = Float(0.5 * (s1 + s2))
                    lp1[v] += a * (x - lp1[v])
                    lp2[v] += a * (lp1[v] - lp2[v])
                    let level: Float = v == 0 ? 1.0 : (v == 3 ? 0.7 : 0.85)
                    mix += lp2[v] * level
                }
                let scaled: Float = mix * 0.3 * env * master
                out[i] = tanhf(scaled)
            }
            envState[0] = env
        }

        return AVAudioSourceNode { (_: UnsafeMutablePointer<ObjCBool>, _: UnsafePointer<AudioTimeStamp>, frameCount: AVAudioFrameCount, audioBufferList: UnsafeMutablePointer<AudioBufferList>) -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let n = Int(frameCount)
            guard let first = abl.first, let raw = first.mData else { return noErr }
            let out = raw.assumingMemoryBound(to: Float.self)
            render(n, out)
            if abl.count > 1 {
                for b in 1..<abl.count {
                    if let other = abl[b].mData {
                        memcpy(other, out, n * MemoryLayout<Float>.size)
                    }
                }
            }
            return noErr
        }
    }
}
