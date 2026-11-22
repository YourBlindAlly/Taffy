import SwiftUI

@main
struct TaffyApp: App {
    @StateObject private var conductor = Conductor()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(conductor)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var conductor: Conductor
    @State private var playing = false

    var body: some View {
        if playing {
            PlayView(onBack: { playing = false })
        } else {
            StartView(onPlay: {
                conductor.setAudition(false)
                conductor.startAudio()
                playing = true
            })
        }
    }
}

/// One control that VoiceOver users flick up or down to change. Sighted users get plus and minus buttons.
struct AdjustableRow: View {
    let title: String
    let value: String
    let onIncrement: () -> Void
    let onDecrement: () -> Void

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(.secondary)
            Button(action: onDecrement) { Image(systemName: "minus.circle") }
                .buttonStyle(.borderless)
                .accessibilityHidden(true)
            Button(action: onIncrement) { Image(systemName: "plus.circle") }
                .buttonStyle(.borderless)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onIncrement()
            case .decrement: onDecrement()
            @unknown default: break
            }
        }
    }
}

struct SettingsRows: View {
    @EnvironmentObject var conductor: Conductor

    var body: some View {
        Section(header: Text("Saved sounds")) {
            AdjustableRow(title: "Saved sound", value: conductor.presetName,
                          onIncrement: { conductor.stepPreset(1) }, onDecrement: { conductor.stepPreset(-1) })
            Button("Save as a new sound") { conductor.saveNewPreset() }
            Button("Replace this saved sound") { conductor.replacePreset() }
            Button("Delete this saved sound") { conductor.deletePreset() }
            AdjustableRow(title: "Randomness", value: "\(conductor.randomness)",
                          onIncrement: { conductor.changeRandomness(1) }, onDecrement: { conductor.changeRandomness(-1) })
            Button {
                conductor.randomSound()
                conductor.setAudition(true)
            } label: {
                Label("Random sound", systemImage: "infinity")
            }
            Button("Undo random sound") { conductor.undoRandom() }
        }
        Section {
            AdjustableRow(title: "Harmony", value: conductor.mode.name,
                          onIncrement: { conductor.cycleMode(1) }, onDecrement: { conductor.cycleMode(-1) })
            AdjustableRow(title: "Path style", value: conductor.pathStyle.name,
                          onIncrement: { conductor.cyclePathStyle(1) }, onDecrement: { conductor.cyclePathStyle(-1) })
            AdjustableRow(title: "Step size", value: conductor.stepKindName,
                          onIncrement: { conductor.toggleStepKind(1) }, onDecrement: { conductor.toggleStepKind(-1) })
            AdjustableRow(title: "Note changes", value: conductor.noteChangeName,
                          onIncrement: { conductor.toggleNoteChange(1) }, onDecrement: { conductor.toggleNoteChange(-1) })
            AdjustableRow(title: "Scale", value: conductor.scale.name,
                          onIncrement: { conductor.cycleScale(1) }, onDecrement: { conductor.cycleScale(-1) })
            AdjustableRow(title: "Root note", value: PitchNames.spoken[conductor.rootPc],
                          onIncrement: { conductor.shiftRoot(1) }, onDecrement: { conductor.shiftRoot(-1) })
            AdjustableRow(title: "After release", value: conductor.behavior.name,
                          onIncrement: { conductor.cycleBehavior(1) }, onDecrement: { conductor.cycleBehavior(-1) })
            AdjustableRow(title: "Drift time", value: "\(conductor.driftTime)",
                          onIncrement: { conductor.changeDriftTime(1) }, onDecrement: { conductor.changeDriftTime(-1) })
            AdjustableRow(title: "Stretch distance", value: "\(conductor.reach)",
                          onIncrement: { conductor.changeReach(1) }, onDecrement: { conductor.changeReach(-1) })
            AdjustableRow(title: "Inversion", value: conductor.inversionName,
                          onIncrement: { conductor.changeInversion(1) }, onDecrement: { conductor.changeInversion(-1) })
        }
        Section {
            AdjustableRow(title: "Sound", value: conductor.sound.name,
                          onIncrement: { conductor.cycleSound(1) }, onDecrement: { conductor.cycleSound(-1) })
            AdjustableRow(title: "Choir vowels", value: conductor.choirVowelsName,
                          onIncrement: { conductor.changeChoirVowels(1) }, onDecrement: { conductor.changeChoirVowels(-1) })
            AdjustableRow(title: "Wave", value: conductor.waveName,
                          onIncrement: { conductor.changeWave(1) }, onDecrement: { conductor.changeWave(-1) })
            AdjustableRow(title: "Pulse width", value: "\(conductor.pulseWidth * 10) percent",
                          onIncrement: { conductor.changePulseWidth(1) }, onDecrement: { conductor.changePulseWidth(-1) })
            AdjustableRow(title: "Bloom", value: "\(conductor.bloom)",
                          onIncrement: { conductor.changeBloom(1) }, onDecrement: { conductor.changeBloom(-1) })
            AdjustableRow(title: "Release", value: "\(conductor.release)",
                          onIncrement: { conductor.changeRelease(1) }, onDecrement: { conductor.changeRelease(-1) })
            AdjustableRow(title: "FM level", value: "\(conductor.fmLevel)",
                          onIncrement: { conductor.changeFMLevel(1) }, onDecrement: { conductor.changeFMLevel(-1) })
            AdjustableRow(title: "FM ratio", value: conductor.fmRatioName,
                          onIncrement: { conductor.changeFMRatio(1) }, onDecrement: { conductor.changeFMRatio(-1) })
            AdjustableRow(title: "FM depth", value: "\(conductor.fmDepth)",
                          onIncrement: { conductor.changeFMDepth(1) }, onDecrement: { conductor.changeFMDepth(-1) })
        }
        Section {
            AdjustableRow(title: "Output", value: conductor.monoOut ? "Mono" : "Stereo",
                          onIncrement: { conductor.toggleOutput(1) }, onDecrement: { conductor.toggleOutput(-1) })
            AdjustableRow(title: "Stereo spread", value: "\(conductor.spread)",
                          onIncrement: { conductor.changeSpread(1) }, onDecrement: { conductor.changeSpread(-1) })
            AdjustableRow(title: "Chorus", value: "\(conductor.chorus)",
                          onIncrement: { conductor.changeChorus(1) }, onDecrement: { conductor.changeChorus(-1) })
            AdjustableRow(title: "Brightness", value: "\(conductor.brightness)",
                          onIncrement: { conductor.changeBrightness(1) }, onDecrement: { conductor.changeBrightness(-1) })
            AdjustableRow(title: "Volume", value: "\(conductor.volume)",
                          onIncrement: { conductor.changeVolume(1) }, onDecrement: { conductor.changeVolume(-1) })
        }
        Section(header: Text("Modulation")) {
            AdjustableRow(title: "Audition chord", value: conductor.audition ? "On" : "Off",
                          onIncrement: { conductor.setAudition(true) }, onDecrement: { conductor.setAudition(false) })
            AdjustableRow(title: "Audition stretch", value: "\(conductor.auditionStretch)",
                          onIncrement: { conductor.changeAuditionStretch(1) }, onDecrement: { conductor.changeAuditionStretch(-1) })
            AdjustableRow(title: "Audition press", value: "\(conductor.auditionPress)",
                          onIncrement: { conductor.changeAuditionPress(1) }, onDecrement: { conductor.changeAuditionPress(-1) })
            ModulationGrid()
                .frame(height: ModGridView.totalHeight)
            AdjustableRow(title: "Sweep speed", value: "\(conductor.sweepSpeed)",
                          onIncrement: { conductor.changeSweepSpeed(1) }, onDecrement: { conductor.changeSweepSpeed(-1) })
            HStack {
                Text("Active routings")
                Spacer()
                Text(conductor.modSummary).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
            }
            .accessibilityElement(children: .combine)
            Button("Modulation: factory settings") { conductor.factoryMods() }
            Button("Modulation: all off") { conductor.clearMods() }
        }
        Section(header: Text("Bass pulse")) {
            AdjustableRow(title: "Pulse tempo", value: conductor.pulseText,
                          onIncrement: { conductor.nudgePulse(1) }, onDecrement: { conductor.nudgePulse(-1) })
            AdjustableRow(title: "Bass sound", value: conductor.bassSoundName,
                          onIncrement: { conductor.cycleBassSound(1) }, onDecrement: { conductor.cycleBassSound(-1) })
            AdjustableRow(title: "Bass level", value: "\(conductor.bassLevel)",
                          onIncrement: { conductor.changeBassLevel(1) }, onDecrement: { conductor.changeBassLevel(-1) })
            AdjustableRow(title: "Bass octave", value: conductor.bassOctaveName,
                          onIncrement: { conductor.changeBassOctave(1) }, onDecrement: { conductor.changeBassOctave(-1) })
            AdjustableRow(title: "Bass decay", value: "\(conductor.bassDecay)",
                          onIncrement: { conductor.changeBassDecay(1) }, onDecrement: { conductor.changeBassDecay(-1) })
            AdjustableRow(title: "Pump", value: "\(conductor.pump)",
                          onIncrement: { conductor.changePump(1) }, onDecrement: { conductor.changePump(-1) })
            AdjustableRow(title: "Pulse after release", value: conductor.bassStay ? "Keeps going" : "Stops",
                          onIncrement: { conductor.toggleBassStay(1) }, onDecrement: { conductor.toggleBassStay(-1) })
        }
        Section {
            AdjustableRow(title: "Octave notes", value: conductor.octVoicesName,
                          onIncrement: { conductor.cycleOctVoices(1) }, onDecrement: { conductor.cycleOctVoices(-1) })
            AdjustableRow(title: "Octave level", value: "\(conductor.octLevel)",
                          onIncrement: { conductor.changeOctLevel(1) }, onDecrement: { conductor.changeOctLevel(-1) })
        }
        Section(header: Text("Stardust")) {
            AdjustableRow(title: "Stardust density", value: "\(conductor.sdDensity)",
                          onIncrement: { conductor.changeSDDensity(1) }, onDecrement: { conductor.changeSDDensity(-1) })
            AdjustableRow(title: "Stardust kind", value: conductor.sdKindName,
                          onIncrement: { conductor.changeSDKind(1) }, onDecrement: { conductor.changeSDKind(-1) })
            AdjustableRow(title: "Stardust notes", value: conductor.sdNotesName,
                          onIncrement: { conductor.changeSDNotes(1) }, onDecrement: { conductor.changeSDNotes(-1) })
            AdjustableRow(title: "Stardust lowest note", value: conductor.sdLowName,
                          onIncrement: { conductor.changeSDLow(1) }, onDecrement: { conductor.changeSDLow(-1) })
            AdjustableRow(title: "Stardust range", value: conductor.sdRangeName,
                          onIncrement: { conductor.changeSDRange(1) }, onDecrement: { conductor.changeSDRange(-1) })
            AdjustableRow(title: "Stardust level", value: "\(conductor.sdLevel)",
                          onIncrement: { conductor.changeSDLevel(1) }, onDecrement: { conductor.changeSDLevel(-1) })
            AdjustableRow(title: "Stardust when idle", value: conductor.sdIdle ? "Keeps going" : "Only while playing",
                          onIncrement: { conductor.toggleSDIdle(1) }, onDecrement: { conductor.toggleSDIdle(-1) })
        }
        Section(header: Text("Stardust shape")) {
            AdjustableRow(title: "Stardust length", value: "\(conductor.sdLength)",
                          onIncrement: { conductor.changeSDLength(1) }, onDecrement: { conductor.changeSDLength(-1) })
            AdjustableRow(title: "Stardust brightness", value: "\(conductor.sdBright)",
                          onIncrement: { conductor.changeSDBright(1) }, onDecrement: { conductor.changeSDBright(-1) })
            AdjustableRow(title: "Stardust attack", value: "\(conductor.sdAttack)",
                          onIncrement: { conductor.changeSDAttack(1) }, onDecrement: { conductor.changeSDAttack(-1) })
            AdjustableRow(title: "Strike hardness", value: "\(conductor.sdStrike)",
                          onIncrement: { conductor.changeSDStrike(1) }, onDecrement: { conductor.changeSDStrike(-1) })
            AdjustableRow(title: "Attack follows pitch", value: conductor.sdFollow ? "On, same softness at every pitch" : "Off, fixed time",
                          onIncrement: { conductor.toggleSDFollow(1) }, onDecrement: { conductor.toggleSDFollow(-1) })
        }
        Section {
            Button("Reset chord to home") { conductor.resetHome() }
        }
    }
}

struct SettingsRowsMidi: View {
    @EnvironmentObject var conductor: Conductor

    var body: some View {
        Section("MIDI out") {
            AdjustableRow(title: "Chords play on", value: Conductor.midiTargetName(conductor.midiChords),
                          onIncrement: { conductor.changeMidiChords(1) }, onDecrement: { conductor.changeMidiChords(-1) })
            AdjustableRow(title: "Bass plays on", value: Conductor.midiTargetName(conductor.midiBass),
                          onIncrement: { conductor.changeMidiBass(1) }, onDecrement: { conductor.changeMidiBass(-1) })
            AdjustableRow(title: "Chimes play on", value: Conductor.midiTargetName(conductor.midiChimes),
                          onIncrement: { conductor.changeMidiChimes(1) }, onDecrement: { conductor.changeMidiChimes(-1) })
        }
    }
}

struct SettingsRowsTexture: View {
    @EnvironmentObject var conductor: Conductor

    var body: some View {
        Section(header: Text("Texture")) {
            AdjustableRow(title: "Texture density", value: "\(conductor.txDensity)",
                          onIncrement: { conductor.changeTxDensity(1) }, onDecrement: { conductor.changeTxDensity(-1) })
            AdjustableRow(title: "Texture motion", value: conductor.txMotionName,
                          onIncrement: { conductor.changeTxMotion(1) }, onDecrement: { conductor.changeTxMotion(-1) })
            AdjustableRow(title: "Texture speed", value: "\(conductor.txSpeed)",
                          onIncrement: { conductor.changeTxSpeed(1) }, onDecrement: { conductor.changeTxSpeed(-1) })
            AdjustableRow(title: "Texture variation", value: "\(conductor.txVary)",
                          onIncrement: { conductor.changeTxVary(1) }, onDecrement: { conductor.changeTxVary(-1) })
            AdjustableRow(title: "Pebble size", value: "\(conductor.txSize)",
                          onIncrement: { conductor.changeTxSize(1) }, onDecrement: { conductor.changeTxSize(-1) })
            AdjustableRow(title: "Slide noise", value: "\(conductor.txHiss)",
                          onIncrement: { conductor.changeTxHiss(1) }, onDecrement: { conductor.changeTxHiss(-1) })
            AdjustableRow(title: "Pebble pegs", value: "\(conductor.txPegs)",
                          onIncrement: { conductor.changeTxPegs(1) }, onDecrement: { conductor.changeTxPegs(-1) })
            AdjustableRow(title: "Surface amount", value: "\(conductor.txBody)",
                          onIncrement: { conductor.changeTxBody(1) }, onDecrement: { conductor.changeTxBody(-1) })
            AdjustableRow(title: "Surface", value: conductor.txSurfaceName,
                          onIncrement: { conductor.changeTxSurface(1) }, onDecrement: { conductor.changeTxSurface(-1) })
            AdjustableRow(title: "Texture level", value: "\(conductor.txLevel)",
                          onIncrement: { conductor.changeTxLevel(1) }, onDecrement: { conductor.changeTxLevel(-1) })
            AdjustableRow(title: "Texture when idle", value: conductor.txIdle ? "Keeps going" : "Only while playing",
                          onIncrement: { conductor.toggleTxIdle(1) }, onDecrement: { conductor.toggleTxIdle(-1) })
        }
    }
}

struct SettingsRowsMore: View {
    @EnvironmentObject var conductor: Conductor

    var body: some View {
        Section(header: Text("Space")) {
            AdjustableRow(title: "Reverb size", value: conductor.reverbSizeName,
                          onIncrement: { conductor.cycleReverbSize(1) }, onDecrement: { conductor.cycleReverbSize(-1) })
            AdjustableRow(title: "Reverb amount", value: "\(conductor.reverbAmt)",
                          onIncrement: { conductor.changeReverbAmt(1) }, onDecrement: { conductor.changeReverbAmt(-1) })
            AdjustableRow(title: "Echo amount", value: "\(conductor.echoAmt)",
                          onIncrement: { conductor.changeEchoAmt(1) }, onDecrement: { conductor.changeEchoAmt(-1) })
            AdjustableRow(title: "Echo time", value: "\(conductor.echoTime)",
                          onIncrement: { conductor.changeEchoTime(1) }, onDecrement: { conductor.changeEchoTime(-1) })
            AdjustableRow(title: "Echo feedback", value: "\(conductor.echoFb)",
                          onIncrement: { conductor.changeEchoFb(1) }, onDecrement: { conductor.changeEchoFb(-1) })
            AdjustableRow(title: "Shimmer", value: "\(conductor.shimmer)",
                          onIncrement: { conductor.changeShimmer(1) }, onDecrement: { conductor.changeShimmer(-1) })
        }
        Section {
            Text("Build: " + BuildInfo.stamp)
        }
        Section(header: Text("Tone")) {
            AdjustableRow(title: "Saw softness", value: "\(conductor.softness)",
                          onIncrement: { conductor.changeSoftness(1) }, onDecrement: { conductor.changeSoftness(-1) })
            AdjustableRow(title: "Zephyr edge", value: "\(conductor.zBuzz)",
                          onIncrement: { conductor.changeZBuzz(1) }, onDecrement: { conductor.changeZBuzz(-1) })
            AdjustableRow(title: "Zephyr air", value: "\(conductor.zHiss)",
                          onIncrement: { conductor.changeZHiss(1) }, onDecrement: { conductor.changeZHiss(-1) })
            AdjustableRow(title: "Zephyr shimmer", value: "\(conductor.zMetal)",
                          onIncrement: { conductor.changeZMetal(1) }, onDecrement: { conductor.changeZMetal(-1) })
            AdjustableRow(title: "Tuning", value: conductor.tuningName,
                          onIncrement: { conductor.toggleTuning(1) }, onDecrement: { conductor.toggleTuning(-1) })
        }
    }
}

struct StartView: View {
    let onPlay: () -> Void

    var body: some View {
        NavigationView {
            Form {
                Section {
                    Button(action: onPlay) {
                        Text("Play").font(.title2.bold()).frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                SettingsRows()
                SettingsRowsTexture()
                SettingsRowsMidi()
                SettingsRowsMore()
            }
            .navigationTitle("Taffy")
        }
        .navigationViewStyle(.stack)
    }
}

struct SettingsSheet: View {
    let onLeave: () -> Void
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var conductor: Conductor

    var body: some View {
        NavigationView {
            Form {
                SettingsRows()
                SettingsRowsTexture()
                SettingsRowsMidi()
                SettingsRowsMore()
                Section {
                    Button("Back to the start screen") { onLeave() }
                }
            }
            .navigationTitle("Settings")
            .onDisappear { conductor.setAudition(false) }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

struct PlayView: View {
    @EnvironmentObject var conductor: Conductor
    let onBack: () -> Void
    @State private var showSettings = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ElasticView(conductor: conductor)
            TouchSurface(conductor: conductor)
                .ignoresSafeArea()
            VStack {
                Spacer()
                HStack(spacing: 12) {
                    Button(action: openSettings) {
                        Text("Settings").frame(maxWidth: .infinity, minHeight: 52)
                    }
                    Button(action: { conductor.randomSound() }) {
                        Label("Random", systemImage: "infinity").frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .accessibilityLabel("Random sound")
                }
                .buttonStyle(.bordered)
                .tint(.white)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet(onLeave: {
                conductor.allNotesOff()
                showSettings = false
                onBack()
            }).environmentObject(conductor)
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            conductor.onShowSettings = { openSettings() }
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            conductor.onShowSettings = nil
        }
    }

    private func openSettings() {
        conductor.allNotesOff()
        showSettings = true
    }
}
