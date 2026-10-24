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
        let srF = Float(sr)

        return AVAudioSourceNode { _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let n = Int(frameCount)
            guard let first = abl.first, let out = first.mData?.assumingMemoryBound(to: Float.self) else { return noErr }

            let gate = params[0], tension = params[1], bright = params[2], master = params[3], glide = params[4]
            if params[5] > 0.5 {
                params[5] = 0
                if envState[0] < 0.02 {
                    for v in 0..<4 { cur[v] = target[v] }
                }
            }
            let slew = 1 - expf(-1 / (glide * srF))
            let attack = 1 - expf(-1 / (0.06 * srF))
            let release = 1 - expf(-1 / (0.7 * srF))
            let envCoef = gate > 0.5 ? attack : release
            let envTarget: Float = gate > 0.5 ? 1 : 0
            let cutoff = min((350 + 3200 * bright) * (1 + 1.6 * tension), 0.45 * srF)
            let a = 1 - expf(-2 * Float.pi * cutoff / srF)
            let detune = Double((3 + 14 * tension) * 0.000578)
            var env = envState[0]

            for i in 0..<n {
                env += (envTarget - env) * envCoef
                var mix: Float = 0
                for v in 0..<4 {
                    cur[v] += (target[v] - cur[v]) * slew
                    let freq = Double(440 * exp2f((cur[v] - 69) / 12))
                    let inc1 = freq * (1 + detune) / sr
                    let inc2 = freq * (1 - detune) / sr
                    ph1[v] += inc1
                    if ph1[v] >= 1 { ph1[v] -= 1 }
                    ph2[v] += inc2
                    if ph2[v] >= 1 { ph2[v] -= 1 }
                    let x = Float(0.5 * (polyBlepSaw(ph1[v], inc1) + polyBlepSaw(ph2[v], inc2)))
                    lp1[v] += a * (x - lp1[v])
                    lp2[v] += a * (lp1[v] - lp2[v])
                    let level: Float = v == 0 ? 1.0 : (v == 3 ? 0.7 : 0.85)
                    mix += lp2[v] * level
                }
                out[i] = tanhf(mix * 0.3 * env * master)
            }
            envState[0] = env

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
