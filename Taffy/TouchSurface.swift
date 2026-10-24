import SwiftUI
import UIKit

final class SurfaceView: UIView {
    var conductor: Conductor?
    private var tracked: UITouch?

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
        guard tracked == nil, let t = touches.first else { return }
        tracked = t
        conductor?.touchBegan(at: t.location(in: self), size: bounds.size)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = tracked, touches.contains(t) else { return }
        conductor?.touchMoved(to: t.location(in: self))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = tracked, touches.contains(t) else { return }
        tracked = nil
        conductor?.touchEnded()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = tracked, touches.contains(t) else { return }
        tracked = nil
        conductor?.touchEnded()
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
