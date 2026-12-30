# Taffy

Shared standards: before any interface or build work, read the guides in the App Standards folder (inside the claude code folder): App Style Guide.md, VoiceOver App Design Guide.md and Bucket Build Pipeline Guide.md. Those are the master copies. Where this file disagrees with them, ask Rusty before choosing.

Elastic-circle chord instrument for iPhone (SwiftUI, iOS 17). Rusty is blind: the sound and haptics carry the information; the circle is for sighted listeners.

## Status (2026-10-24)
Written on Windows with no Swift toolchain. The unsigned GitHub Actions build compiles (one type-check fix was needed in Synth.swift) but the app has not been run on a device. Repo: github.com/YourBlindAlly/Taffy (private). Next: set the repo secrets with ios-signing-toolsdd-app-secrets.bat, run "Build and publish ad hoc", install, test.

## How it plays
Touch = center of the circle. Distance from the center in units (about 12% of the screen's short side, scaled by "Stretch distance") = number of steps 0-4. Direction (six 60-degree sectors) picks the path. Each step moves exactly one voice. Voices: 0 bass, 1 third, 2 fifth, 3 top (starts an octave above the bass).

Sectors: east bright, north-east relative (Tonnetz R then L), north-west open/suspended, west dark, south-west tension, south-east leading-tone. Screen "north" is up.

Harmony modes: Locked (root pinned, paths in scale degrees of the chosen mode, so every chord is diatonic over the drone), Wander (chromatic paths, quantized, root can move when "Latch" is on), Free (same paths, continuous glide, no quantizing). Snapping is a 50 ms slew; Free is 20 ms continuous.
Latch commits the held chord as the new home on release (Wander/Free re-voice it as a triad and may change the root). Reset: key r or the settings button.

Path tables live in `Taffy/Harmony.swift` (`PathTables`). `python -I tools/check_paths.py` reads them from that file and prints the chord at every step; keep each step in the plain `[voice, delta]` form so it still parses. The tables are a first draft to tune by ear.

## Controls without the screen
Hardware keyboard / Hable (handled in `SurfaceView.pressesBegan`): s or Escape settings, m harmony mode, l spring/latch, [ ] root down/up, , . scale prev/next, r reset home, c speak chord, - = volume. VoiceOver two-finger scrub also opens settings. Settings are adjustable rows (swipe up/down).

## Unverified on device (check first)
- `.allowsDirectInteraction` lets the first touch through with VoiceOver on; does the Z scrub still fire?
- Do Hable keys arrive via `pressesBegan` (needs the surface to be first responder).
- `.mixWithOthers` playback alongside a drone app; background audio.
- Audio glitches/CPU on iPhone 11 and SE 2; the pad's loudness and tone.

## Later
Second hand's circle, finger count picks starting chord, tap rhythm / arpeggio, MIDI in for root, MIDI out (MPE), more scales, drift mode.

Bundle ID com.yourblindally.taffy. Ad Hoc via the shared bucket pipeline (see ios-signing-tools/README.md): repo secrets + APPLE_TEAM_ID variable needed.

## Added 2026-10-24 (second session)
Sounds (Classic, Warm pad, Choir, Glass), Wave morph (sine, triangle, saw, pulse) with Pulse width, Bloom, stereo Chorus, Release, Drift after release, four Stretch routings (brightness, detune, wave morph, vowel).
Second finger flick up/down = inversion (-2..2, sticky, reset with r; Locked keeps the bass on the drone root). Keys i / k also invert.
Left edge strip (40 pt): touch there and slide up/down = octave-up layer amount (absolute, top = full, selection haptic every 10%). Octave voices are eight-voice synth copies (+12) for the top note, top two, or all; the amount can also fade in with bloom or stretch (settings). Second-finger tap is reserved for rhythm (not built).

## Ideas backlog (Rusty wants these explored later, none started)
One-finger voice stepping path style (pull right = top note up a scale step per ring, left = bass down, others step third/fifth); three-finger mode where each finger is a voice moving by scale degree; chord-degree sliding on an edge; independent bass (slash chords); melody finger; strum/arpeggio; extension stacking; pinch spread; resolution on release; second-finger tap = rhythm. Also: bipolar bloom and stretch (start bright, get darker).

## Added later 2026-10-24
Sounds 4-10: Strings (4 detuned saws), Tape (wow/flutter + saturation), Air (sine + pitched breath noise), Organ (additive drawbars), Harmonium (pulse reeds + octave rank), Analog pad (saw + PWM pulse + sub), Sine drone (3 beating sines). Choir vowel sets (oo-ah, ee-ah, oh-ee, ah-oo). Per-voice stereo spread; Output Mono rewires reverb through a one-channel mixer and turns off chorus + spread so L = R exactly. Trims set by offline RMS check (/tmp sim, target RMS about 0.126 like Classic). FM layer, shimmer, slow filter drift still to do.

## Rhythm layer idea (Rusty, 2026-10-24)
The music that inspired Taffy had a rhythmic pulse made of a BASS NOTE WITH ATTACK, like a bass guitar or bass synth. For the rhythm layer: a dedicated plucked/attacked bass voice (separate from the pad), pitched on the chord's bass note (or root) an octave or two down, fired by second-finger taps / a pattern, with fast attack, short decay and a filter envelope. Chorus works in mono (single moving delay mixed with dry).

## Accompaniment path style idea (discussing)
Grid: top row ii, vi, iii (up-left, up, up-right); middle row IV, I (center), V (left, center, right); down = V7. Ring 1 triad, then 7th, 9th, sus. Bass follows root with smooth voice-leading. Minor keys: relative majors above. Likely 8 sectors of 45 degrees. Build before the bass-pulse rhythm layer.
Accompaniment decisions: 8 directions OK. Extras on down-left/down-right undecided. Suspend: second finger tap = rhythm, hold = suspend (sus2/sus4 both reachable; idea: hold then slide up = sus4, down = sus2); the quick flick stays inversion.

## Modulation matrix (2026-10-24)
Synth params 32..59 hold 28 amounts (-10..10 scaled to -1..1), index destination*4+source. Destinations: brightness, wave shape, pulse width, detune, choir vowel, octave layer, chorus. Sources: bloom, stretch, press (finger contact radius growth vs the first samples of the touch, `UITouch.majorRadius`), slow sweep (sine LFO, speed setting). The old fixed Stretch settings migrate into the matrix on first launch. Negative octave cells mean "starts present, fades out as the source rises". The grid is a UIKit view (`ModulationGrid.swift`) implementing `UIAccessibilityContainerDataTable` so VoiceOver treats it as a table; flick up/down adjusts, double tap zeroes. Audition chord/stretch/press hold the tonic chord in Settings. Future sources (phone shake, tilt) = new columns; the matrix is index-based, so widen the stride (4) and the grid together.

## Bass pulse (2026-10-24)
Second finger quick tap (under 0.22 s, moved under 16 pt) = tap tempo; taps 1-2 play a bass note, from the third the pulse runs on its own (interval averaged over up to 5 taps, 0.25-1.2 s per beat, re-phased on every tap). Sample-accurate beat counter in the synth render (`params[26..31, 60..62]`, `bassF/bassD` state); bass note = lowest chord note minus 0/1/2 octaves. Plucked (sine + decaying saw) or synth (saw + sub) voice, 3 ms attack, filter envelope 70 ms. Pump ducks the pads on each beat (sidechain feel). Pulse stops when the chord finger lifts (or when a drift ends) unless "Pulse after release" is on; settings row "Pulse tempo" and key b start/stop it without tapping. Hold (>0.25 s still) of the second finger is still reserved for suspend.

## Saved sounds, random sound, accompaniment, sus (2026-10-25)
Presets (`Presets.swift`): UserDefaults JSON `soundPresets`; a preset holds pad + bass settings and the modulation grid, not harmony/key/volume. `SoundRandomizer.make(wildness:)` builds a random sound (factory modulation + 1 + wildness/2 random cells). Random also on the play screen (infinity button) and keys x (random), z (undo), p/o (next/previous saved sound).
Accompaniment (`Accompaniment.swift`, `tools/check_accomp.py` prints every chord): 8 sectors of 45 degrees from east: V, iii, vi, ii, IV, empty, V7, empty; minor tonic swaps the top row to relative majors. Bass = chord root, upper voices move least. Latch is ignored in this style; Free glides between ring voicings.
Sus: second finger held still 0.25 s = sus4 (haptic), slide down 22+ pt = sus2, release = back. Third of a recognised chord is replaced. The quick flick (inversion) and quick tap (bass tap tempo) are unchanged.

## FM layer and Stardust (2026-10-25)
Matrix is now 9 destinations x 4 sources (36 values; saved 28-value matrices and presets are padded). Rows 7 and 8: FM depth, Stardust density. Synth params moved: bass level/decay/pump are now 100..102; FM 70..72; stardust 73..80 (pitch-class bitmask in 80, set by `Conductor.updateStardustMask()` from the sounding chord / scale / pentatonic).
FM layer: per pad voice, sine carrier + modulator at a ratio, index follows bloom, mixed after the pad filter. Stardust: pool of 16 FM grains (kinds: stars = ratio 3.5 long ring, sprinkles short, raindrops with upward pitch bend, dew soft long, dust high and tiny), exponential arrival times (sample-accurate scheduler), random pan within the stereo spread; goes through the reverb. Density 0 = off; modulation can still start it.

## Voice stepping (2026-10-25)
Path style 3. 8 sectors of 45 degrees from east (centers at 22.5, 67.5 ...): top up, fifth up, third up, bass up, bass down, third down, fifth down, top down (`Conductor.stepMoves`). Horizontal position picks the voice, vertical sign is the direction of travel. Each ring = one more step for that one voice; steps are scale degrees (default) or semitones ("Step size"). Free glides between steps; Latch moves the stored home voices so the walk continues across touches; reset with r / Reset chord to home. The bass voice does move in Locked mode here (that is the point of the style).

## Modal Stardust kinds and factory sounds (2026-10-25)
Stardust kinds 5-9 are modal (sums of decaying sine modes, five per grain, the fifth a slightly sharp twin of the first for slow beating): tube chimes (free-free bar ratios 1, 2.756, 5.404, 8.933; 6 s ring), wood (marimba-like 1, 3.92, 9.2; 0.6 s), bamboo (hollow 1, 2.02, 3.1), singing bowls (1, 2.71, 5.15, 8.4 with 0.35 percent beating twin; 12 s), bottle bells (1, 2.32, 4.25, 6.63). Tubes and bowls sit two octaves below the chosen height, the others one. Table in `Synth.modalTable`.
`FactoryPresets.all` (Presets.swift) = nine built-in sounds listed before the user's saved ones in the Saved sound row; they cannot be replaced or deleted.

## Stardust attack (2026-10-25)
Every grain used a fixed 3 ms fade-in, which is a fraction of one cycle at low pitches (soft) and many cycles at high pitches (crisp). Now per-grain `pAtkInc`: "Stardust attack" 0-10 sets either a fixed time (0.3 ms to 33 ms) or, with "Attack follows pitch", a fixed number of cycles (0.15 to 4), clamped 0.8-50 ms. Defaults match the old behaviour (fixed, ~3 ms).

## Stardust register (2026-10-25)
`sdLow` (0-20, MIDI 36 + 3 * value, shown as a note name) is the lowest grain note and `sdRange` (1-4 octaves) its width; the old `sdHeight` and the per-kind octave shifts are gone, so a kind's pitch is exactly what the setting says. Existing saved sounds keep their other settings; their stardust register falls back to the default (lowest note C 6, two octaves).

## Stardust loudness (2026-10-25)
Overall Stardust gain x0.7, default level 3 (was 6; stored level reset once via `sdLevelV2`), random picks 2-4, factory sounds 3, and grains above 800 Hz are scaled by (800/f)^0.45 to offset the ear's sensitivity to high frequencies.

## Stage 1 of the calm-and-ethereal round (2026-10-26)
Saw softness (0-10, default 5): per-voice one-pole low-pass on the saw-based sounds at 24 * 0.78^n times the note's own frequency, so every pitch is tamed alike; applies to sounds 0, 1, 4, 5, 8, 9. Min attack time constant 0.1 s. Zephyr (sound 11): narrow pulse high-passed at 4 x f, shared 4-9 kHz noise band chopped by the note's own phase (voiced fricative), partials at 2.756 and 5.404 x f (bar modes), onset burst of noise. Bloom now 1.2 s * 1.38^(n-3) (up to ~11 s), release time constant 0.03 * 1.6^n.

## Stage 2 of the calm-and-ethereal round (2026-10-26)
Audio graph now: source -> (echo -> preMixer) and (timePitch +1200 cents -> shimMixer -> preMixer); preMixer -> reverb -> [monoMixer] -> main. Reverb sizes = mediumRoom / largeHall / largeHall2 / cathedral (preset reloaded only when the size changes), wet = amount * 8 %. Echo: AVAudioUnitDelay, 3.5 kHz low-pass on repeats. Shimmer: AVAudioUnitTimePitch bypassed when 0. Pure tuning: `Conductor.pureCents` (5-limit just intonation) applied relative to the recognised chord root in `tunedNotes`; Stardust and the pulse ignore it except the bass note follows the tuned lowest note. Six new factory sounds. Ideas still to do: tanpura-style drone strings that pluck the current chord's notes, overtone voice, rubbed bowl, wind-gust chimes, wind/ocean beds, breathing pace, sleep timer, zen visual.

## Zephyr v2 and softer saws (2026-10-26)
Rusty rejected v1: inharmonic partials per voice made chords dissonant, the fundamental was high-passed away, the onset noise burst was unwanted, and the saws still had too much top. v2: harmonic partials 1-3 body + 4/5/6/8 edge whose levels shimmer on the slow sweep LFO (zs1..zs4, depth = shimmer), pitched hiss from the shared 4-9 kHz noise band chopped at each note's own phase, no burst. Saw softness is now two poles (12 dB/oct) at 24 * 0.78^n times the note frequency, default 8 (stored value reset once via softnessV2).

## Exact Stardust register (2026-11-01)
Rusty measured his aluminum tube wind chimes: highest note a C at about 528 Hz, one octave range down to the C below, and could reach the A or G. Stardust lowest note is now 1 semitone steps (sdLow 0-60, MIDI 36 + n, stored as key sdLowS) and range is in semitones (sdRange 7-48, key sdSpanS; the top note is exclusive of span, so span 18 from G3 reaches C5). The Wind chimes and Wind and chimes factory sounds use G3 to C5 on pentatonic notes. Old 3-semitone and octave settings were replaced (their stored keys are ignored).

## Strike hardness (2026-11-02)
Rusty's tubes: thick-walled aluminum struck by a wood disk with a thin rubber-paint edge, so a soft strike; the earlier model was thin-walled and hard-struck (too many harmonics). Tube table now ratios 1, 2.7, 5.2, 8.5, amps 1, 0.3, 0.1, 0.03, ring times 6, 3, 1.4, 0.7 s. New Stardust "Strike hardness" (sdStrike 0-10, default 5 = old behaviour, factory Wind chimes = 2): modal partial j is scaled by exp(-0.9 * (5 - h) / 10 * (ratio - 1)), capped at 1.5, so soft strikes strip upper modes. Applies to all modal kinds (tube chimes, wood, bamboo, bowls, bottles).

## Clean note changes and real voice leading (2026-11-03)
Pitch slew (about 50 ms) was audible as portamento. New "Note changes" (noteChange, default Clean): in the synth each voice fades out over 4 ms, jumps to the target pitch, fades in over 8 ms (`vGain`/`vFade`), except in Free harmony mode, which keeps its continuous glide (and Slide, the old behaviour). Accompaniment now voices every chord from what is sounding (`accSound*`, `accAnchor*` in Conductor, anchor reset at touch down and whenever the sector changes or ring 0 is reached) and picks the bass octave together with the upper voices (`Accompaniment.voicing(... anchorBass:anchorUpper:)`, upper voices at least 3 semitones above the bass). `tools/check_voice_leading.py` compares old and new: total movement over a progression fell from 152 to 68 semitones (major) and 102 to 48 (minor); upper voices move 0-2 semitones.

## Longer Chord journeys (2026-11-03)
Wander and Free now use eight-step major and minor tables (`PathTables.major/minor`, 8 rings, `Harmony.journeyRings`); Locked and the other path styles stay at four (`Conductor.ringLimit`). Rings 5-8 come from `tools/find_journeys.py`, a Dijkstra search over single-voice moves that reaches a target chord (prefers recognised chords, small leaps). Major key: Am ring 2, F ring 4, G (SE) ring 4, Dm ring 6, D (E) ring 5-7, Ab (W) ring 7, Bb (SW) ring 8, G (NW) ring 8. Minor key: Eb ring 3 and Gm ring 7 (NE), Ab ring 2 and Fm ring 7 (SE), G (E) ring 8, Fm (NW) ring 8, Bb (W) ring 7, Ab (SW) ring 8. Rings beyond 4 are 0.45 of a unit apart (`ringCoordinate`); stretch tension and the modulation sources still saturate at ring 4. Landmark haptic (heavy impact) whenever a step lands on a root-position triad of the key (`isKeyChord`).

## Eight rings in Locked too, build stamp (2026-11-03)
Rusty felt only 5 haptics: he was in Locked (the default), which was held at four rings. `PathTables.locked` now has eight steps (rings 5-8 from `tools/find_locked.py`, degree-space Dijkstra with the bass pinned, targets V, ii, IV, iii, vii, vi triads above the pedal); `ringLimit` is 8 for the whole harmonic style. Landmark haptic in Locked tests the three upper voices against the key's triads. `BuildInfo.swift` holds a build stamp shown at the bottom of Settings: update it (UTC time and a short label) before every publish.
