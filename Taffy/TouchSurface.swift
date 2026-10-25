import SwiftUI
import UIKit

final class SurfaceView: UIView {
    var conductor: Conductor?
    private var chordTouch: UITouch?
    private var edgeTouch: UITouch?
    private var flickTouch: UITouch?
    private var flickStart = CGPoint.zero
    private var flickTime: TimeInterval = 0
    private var flickFired = false
    private var flickMoved: CGFloat = 0
    private var holdWork: DispatchWorkItem?
    private var susActive = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
        isAccessibilityElement = true
        accessibilityLabel = "Playing surface"
        accessibilityTraits = [.allowsDirectInteraction]
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var canBecomeFirstResponder: Bool { true }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            becomeFirstResponder()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                guard let self = self else { return }
                UIAccessibility.post(notification: .screenChanged, argument: self)
            }
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let p = t.location(in: self)
            if p.x < Conductor.edgeWidth && edgeTouch == nil {
                edgeTouch = t
                conductor?.edgeBegan(y: p.y, height: bounds.height)
            } else if chordTouch == nil {
                chordTouch = t
                conductor?.touchBegan(at: p, size: bounds.size, radius: Double(t.majorRadius))
            } else if flickTouch == nil {
                flickTouch = t
                flickStart = p
                flickTime = t.timestamp
                flickFired = false
                flickMoved = 0
                susActive = false
                holdWork?.cancel()
                let work = DispatchWorkItem { [weak self] in
                    guard let self = self, self.flickTouch === t, !self.flickFired, self.flickMoved < 16 else { return }
                    self.susActive = true
                    self.conductor?.susBegan()
                }
                holdWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let p = t.location(in: self)
            if t === chordTouch {
                conductor?.touchMoved(to: p, radius: Double(t.majorRadius))
            } else if t === edgeTouch {
                conductor?.edgeMoved(y: p.y, height: bounds.height)
            } else if t === flickTouch {
                let dx = p.x - flickStart.x
                let dy = p.y - flickStart.y
                flickMoved = max(flickMoved, hypot(dx, dy))
                if susActive {
                    conductor?.susMoved(dy: dy)
                } else if !flickFired && abs(dy) > 36 && abs(dy) > abs(dx) * 1.2 {
                    flickFired = true
                    conductor?.flick(up: dy < 0)
                }
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        finish(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        finish(touches)
    }

    private func finish(_ touches: Set<UITouch>) {
        for t in touches {
            if t === chordTouch {
                chordTouch = nil
                conductor?.touchEnded()
            } else if t === edgeTouch {
                edgeTouch = nil
            } else if t === flickTouch {
                holdWork?.cancel()
                if susActive {
                    susActive = false
                    conductor?.susEnded()
                } else {
                    let quick = t.timestamp - flickTime < 0.22
                    if quick && !flickFired && flickMoved < 16 {
                        conductor?.secondTap(time: t.timestamp)
                    }
                }
                flickTouch = nil
            }
        }
    }

    /// VoiceOver two-finger scrub: open the settings.
    override func accessibilityPerformEscape() -> Bool {
        conductor?.onShowSettings?()
        return true
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var handled = false
        for press in presses {
            guard let key = press.key else { continue }
            let isEscape = key.keyCode == .keyboardEscape
            if conductor?.handleKey(key.charactersIgnoringModifiers.lowercased(), isEscape: isEscape) == true {
                handled = true
            }
        }
        if !handled { super.pressesBegan(presses, with: event) }
    }
}

struct TouchSurface: UIViewRepresentable {
    let conductor: Conductor

    func makeUIView(context: Context) -> SurfaceView {
        let v = SurfaceView()
        v.conductor = conductor
        return v
    }

    func updateUIView(_ uiView: SurfaceView, context: Context) {
        uiView.conductor = conductor
        DispatchQueue.main.async {
            if uiView.window != nil && !uiView.isFirstResponder {
                uiView.becomeFirstResponder()
            }
        }
    }
}
