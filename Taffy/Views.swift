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
        Section {
            AdjustableRow(title: "Harmony", value: conductor.mode.name,
                          onIncrement: { conductor.cycleMode(1) }, onDecrement: { conductor.cycleMode(-1) })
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
        Section {
            AdjustableRow(title: "Stretch brightens", value: "\(conductor.tensionBright)",
                          onIncrement: { conductor.changeTensionBright(1) }, onDecrement: { conductor.changeTensionBright(-1) })
            AdjustableRow(title: "Stretch widens detune", value: "\(conductor.stretchDetune)",
                          onIncrement: { conductor.changeStretchDetune(1) }, onDecrement: { conductor.changeStretchDetune(-1) })
            AdjustableRow(title: "Stretch morphs wave", value: "\(conductor.stretchWave)",
                          onIncrement: { conductor.changeStretchWave(1) }, onDecrement: { conductor.changeStretchWave(-1) })
            AdjustableRow(title: "Stretch opens vowel", value: "\(conductor.stretchVowel)",
                          onIncrement: { conductor.changeStretchVowel(1) }, onDecrement: { conductor.changeStretchVowel(-1) })
        }
        Section {
            AdjustableRow(title: "Octave notes", value: conductor.octVoicesName,
                          onIncrement: { conductor.cycleOctVoices(1) }, onDecrement: { conductor.cycleOctVoices(-1) })
            AdjustableRow(title: "Octave level", value: "\(conductor.octLevel)",
                          onIncrement: { conductor.changeOctLevel(1) }, onDecrement: { conductor.changeOctLevel(-1) })
            AdjustableRow(title: "Octave fades in with bloom", value: "\(conductor.octBloom)",
                          onIncrement: { conductor.changeOctBloom(1) }, onDecrement: { conductor.changeOctBloom(-1) })
            AdjustableRow(title: "Octave fades in with stretch", value: "\(conductor.octStretch)",
                          onIncrement: { conductor.changeOctStretch(1) }, onDecrement: { conductor.changeOctStretch(-1) })
        }
        Section {
            Button("Reset chord to home") { conductor.resetHome() }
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
            }
            .navigationTitle("Taffy")
        }
        .navigationViewStyle(.stack)
    }
}

struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            Form {
                SettingsRows()
            }
            .navigationTitle("Settings")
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
                    Button(action: {
                        conductor.allNotesOff()
                        onBack()
                    }) {
                        Text("Back").frame(maxWidth: .infinity, minHeight: 52)
                    }
                }
                .buttonStyle(.bordered)
                .tint(.white)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet().environmentObject(conductor)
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
