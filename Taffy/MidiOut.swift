import Foundation
import CoreMIDI

/// Sends Taffy's notes out as MIDI through a virtual source called "Taffy", which other apps on the phone can listen to.
/// Chords come from the conductor; bass and chime notes are queued by the sound engine and drained every few milliseconds.
final class MidiOut {
    private let q = DispatchQueue(label: "taffy.midi", qos: .userInteractive)
    private var client = MIDIClientRef()
    private var source = MIDIEndpointRef()
    private var timer: DispatchSourceTimer?
    private var pending: [(due: Double, ch: UInt8, note: UInt8)] = []
    private var chordCh = 0
    private var chordNotes = Set<Int>()
    private let synth: Synth

    init(synth: Synth) {
        self.synth = synth
        MIDIClientCreateWithBlock("Taffy" as CFString, &client) { _ in }
        MIDISourceCreate(client, "Taffy" as CFString, &source)
    }

    /// Runs the drain timer only while something is routed to MIDI.
    func setRunning(_ on: Bool) {
        q.async {
            if on && self.timer == nil {
                let t = DispatchSource.makeTimerSource(queue: self.q)
                t.schedule(deadline: .now(), repeating: .milliseconds(4))
                t.setEventHandler { [weak self] in self?.tick() }
                t.resume()
                self.timer = t
            } else if !on, let t = self.timer {
                t.cancel()
                self.timer = nil
                self.releaseAll()
            }
        }
    }

    /// The chord that should be sounding on a channel (1 to 16), or none when the set is empty or the channel is 0.
    func setChord(channel: Int, notes: Set<Int>) {
        q.async {
            let want: Set<Int> = channel > 0 ? notes.filter { $0 >= 0 && $0 <= 127 } : []
            if channel != self.chordCh {
                for n in self.chordNotes { self.send(0x80, self.chordCh, n, 0) }
                self.chordNotes = []
                self.chordCh = channel
            }
            for n in self.chordNotes.subtracting(want) { self.send(0x80, channel, n, 0) }
            for n in want.subtracting(self.chordNotes) { self.send(0x90, channel, n, 88) }
            self.chordNotes = want
        }
    }

    func allNotesOff() {
        q.async { self.releaseAll() }
    }

    private func releaseAll() {
        for n in chordNotes { send(0x80, chordCh, n, 0) }
        chordNotes = []
        for p in pending { send(0x80, Int(p.ch), Int(p.note), 0) }
        pending = []
    }

    private func tick() {
        let now = CFAbsoluteTimeGetCurrent()
        synth.drainMidi { kind, ch, note, vel in
            self.send(0x90, ch, note, vel)
            let length: Double = kind == 1 ? 0.3 : 1.4
            self.pending.append((now + length, UInt8(max(1, min(16, ch))), UInt8(max(0, min(127, note)))))
        }
        if pending.isEmpty { return }
        var keep: [(due: Double, ch: UInt8, note: UInt8)] = []
        for p in pending {
            if p.due <= now {
                send(0x80, Int(p.ch), Int(p.note), 0)
            } else {
                keep.append(p)
            }
        }
        pending = keep
    }

    private func send(_ status: UInt8, _ channel: Int, _ note: Int, _ vel: Int) {
        let st: UInt8 = status | UInt8((max(1, min(16, channel)) - 1) & 0x0F)
        let data: [UInt8] = [st, UInt8(max(0, min(127, note))), UInt8(max(0, min(127, vel)))]
        var buf = [UInt8](repeating: 0, count: 256)
        buf.withUnsafeMutableBytes { raw in
            let list = raw.baseAddress!.assumingMemoryBound(to: MIDIPacketList.self)
            let p = MIDIPacketListInit(list)
            _ = MIDIPacketListAdd(list, 256, p, 0, 3, data)
            MIDIReceived(source, list)
        }
    }
}
