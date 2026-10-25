import SwiftUI
import UIKit

/// One cell of the modulation table. VoiceOver flicks up and down change it; a double tap turns it off.
final class ModCell: UIAccessibilityElement, UIAccessibilityContainerDataTableCell {
    var row = 0
    var col = 0
    var onStep: ((Int) -> Void)?
    var onZero: (() -> Void)?

    func accessibilityRowRange() -> NSRange { return NSRange(location: row, length: 1) }
    func accessibilityColumnRange() -> NSRange { return NSRange(location: col, length: 1) }

    override func accessibilityIncrement() { onStep?(1) }
    override func accessibilityDecrement() { onStep?(-1) }
    override func accessibilityActivate() -> Bool {
        onZero?()
        return true
    }
}

/// Rows are destinations, columns are sources. Values run -10...10, index destination * 4 + source.
final class ModGridView: UIView, UIAccessibilityContainerDataTable {
    static let destinations = ["Brightness", "Wave shape", "Pulse width", "Detune", "Choir vowel", "Octave layer", "Chorus", "FM depth", "Stardust density"]
    static let sources = ["Bloom", "Stretch", "Press", "Slow sweep"]
    static let rowHeight: CGFloat = 48
    static let rowCount = 9
    static let headerHeight: CGFloat = 44
    static var totalHeight: CGFloat { return headerHeight + rowHeight * CGFloat(rowCount) }
    private let labelWidth: CGFloat = 112

    var onSet: ((Int, Int, Int) -> Void)?
    var values: [Int] = [Int](repeating: 0, count: 36) {
        didSet {
            refreshAccessibility()
            setNeedsDisplay()
        }
    }
    private var cells: [ModCell] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isAccessibilityElement = false
        accessibilityContainerType = .dataTable
        accessibilityLabel = "Modulation grid"
        buildCells()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var intrinsicContentSize: CGSize {
        return CGSize(width: UIView.noIntrinsicMetric, height: ModGridView.totalHeight)
    }

    private func buildCells() {
        for d in 0..<ModGridView.rowCount {
            for s in 0..<4 {
                let cell = ModCell(accessibilityContainer: self)
                cell.row = d
                cell.col = s
                cell.accessibilityTraits = [.adjustable]
                cell.accessibilityLabel = ModGridView.sources[s] + " to " + ModGridView.destinations[d].lowercased()
                cell.onStep = { [weak self] delta in self?.step(d, s, delta) }
                cell.onZero = { [weak self] in
                    self?.setValue(d, s, 0)
                    UIAccessibility.post(notification: .announcement, argument: "off")
                }
                cells.append(cell)
            }
        }
        accessibilityElements = cells
        refreshAccessibility()
    }

    static func valueText(_ v: Int) -> String {
        if v == 0 { return "off" }
        if v > 0 { return "plus \(v)" }
        return "minus \(-v)"
    }

    private func refreshAccessibility() {
        for cell in cells {
            cell.accessibilityValue = ModGridView.valueText(values[cell.row * 4 + cell.col])
        }
    }

    private func step(_ d: Int, _ s: Int, _ delta: Int) {
        setValue(d, s, values[d * 4 + s] + delta)
    }

    private func setValue(_ d: Int, _ s: Int, _ raw: Int) {
        let v = min(10, max(-10, raw))
        var copy = values
        copy[d * 4 + s] = v
        values = copy
        onSet?(d, s, v)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let colW = (bounds.width - labelWidth) / 4
        for cell in cells {
            let x = labelWidth + CGFloat(cell.col) * colW
            let y = ModGridView.headerHeight + CGFloat(cell.row) * ModGridView.rowHeight
            cell.accessibilityFrameInContainerSpace = CGRect(x: x, y: y, width: colW, height: ModGridView.rowHeight)
        }
    }

    // MARK: Data table

    func accessibilityRowCount() -> Int { return ModGridView.rowCount }
    func accessibilityColumnCount() -> Int { return 4 }
    func accessibilityDataTableCellElement(forRow row: Int, column: Int) -> UIAccessibilityContainerDataTableCell? {
        if row < 0 || row >= ModGridView.rowCount || column < 0 || column >= 4 { return nil }
        return cells[row * 4 + column]
    }

    // MARK: Drawing and sighted taps

    override func draw(_ rect: CGRect) {
        let colW = (bounds.width - labelWidth) / 4
        let headAttr: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: UIColor.white
        ]
        let rowAttr: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 13),
            .foregroundColor: UIColor.white
        ]
        let valAttr: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .medium),
            .foregroundColor: UIColor.white
        ]
        for s in 0..<4 {
            let r = CGRect(x: labelWidth + CGFloat(s) * colW + 2, y: 14, width: colW - 4, height: 20)
            (ModGridView.sources[s] as NSString).draw(in: r, withAttributes: headAttr)
        }
        for d in 0..<ModGridView.rowCount {
            let y = ModGridView.headerHeight + CGFloat(d) * ModGridView.rowHeight
            let labelRect = CGRect(x: 4, y: y + 15, width: labelWidth - 8, height: 20)
            (ModGridView.destinations[d] as NSString).draw(in: labelRect, withAttributes: rowAttr)
            for s in 0..<4 {
                let v = values[d * 4 + s]
                let x = labelWidth + CGFloat(s) * colW
                let cell = CGRect(x: x, y: y, width: colW, height: ModGridView.rowHeight).insetBy(dx: 2, dy: 2)
                let strength = CGFloat(abs(v)) / 10.0
                let base: UIColor = v >= 0 ? UIColor.systemTeal : UIColor.systemOrange
                let fill: UIColor = v == 0 ? UIColor(white: 1, alpha: 0.08) : base.withAlphaComponent(0.2 + 0.6 * strength)
                fill.setFill()
                UIBezierPath(roundedRect: cell, cornerRadius: 6).fill()
                let text: String = v == 0 ? "off" : (v > 0 ? "+\(v)" : "\(v)")
                let textRect = CGRect(x: cell.minX + 4, y: cell.minY + 12, width: cell.width - 8, height: 20)
                let paragraph = NSMutableParagraphStyle()
                paragraph.alignment = .center
                var attr = valAttr
                attr[.paragraphStyle] = paragraph
                (text as NSString).draw(in: textRect, withAttributes: attr)
            }
        }
    }

    /// Sighted use: tap the upper half of a cell to raise it, the lower half to lower it.
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        let p = t.location(in: self)
        let colW = (bounds.width - labelWidth) / 4
        if p.x < labelWidth || p.y < ModGridView.headerHeight { return }
        let s = min(3, Int((p.x - labelWidth) / colW))
        let rowPos = (p.y - ModGridView.headerHeight) / ModGridView.rowHeight
        let d = min(ModGridView.rowCount - 1, Int(rowPos))
        let upper = rowPos - CGFloat(d) < 0.5
        step(d, s, upper ? 1 : -1)
    }
}

struct ModulationGrid: UIViewRepresentable {
    @EnvironmentObject var conductor: Conductor

    func makeUIView(context: Context) -> ModGridView {
        let v = ModGridView(frame: .zero)
        v.values = conductor.mod
        let c = conductor
        v.onSet = { d, s, value in c.setMod(d, s, value) }
        return v
    }

    func updateUIView(_ uiView: ModGridView, context: Context) {
        if uiView.values != conductor.mod {
            uiView.values = conductor.mod
        }
    }
}
