import SwiftUI
import WidgetKit

/// Pure white on iOS's dark greys, with the Mac app's orange for today.
enum SeraTheme {
    /// `#f54e00`, used only for today and what is left.
    static let today = Color(red: 245 / 255, green: 78 / 255, blue: 0)
    static let past = Color.white
    /// Translucent, so it stays dim on tinted and Lock Screen widgets, where
    /// iOS ignores colour.
    static let future = past.opacity(0.2)

    static let background = Color.black
    /// `#1c1c1e`
    static let card = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
    static let widgetBackground = card
    static let border = Color(red: 44 / 255, green: 44 / 255, blue: 46 / 255)
    static let muted = Color(red: 163 / 255, green: 163 / 255, blue: 168 / 255)
}

/// Draws today apart from the rest, so a tinted Home Screen colours only today.
private struct MarkCanvas: View {
    /// Draws every mark; `color(index)` is nil for marks on the other layer.
    var draw: (inout GraphicsContext, CGSize, _ color: (Int) -> Color?) -> Void
    /// Index of today's mark; earlier marks are past, later ones are future.
    var today: Int
    var futureColor: Color = SeraTheme.future

    var body: some View {
        ZStack {
            Canvas { context, size in
                draw(&context, size) { $0 == today ? nil : ($0 < today ? SeraTheme.past : futureColor) }
            }
            Canvas { context, size in
                draw(&context, size) { $0 == today ? SeraTheme.today : nil }
            }
            .widgetAccentable()
        }
        .accessibilityHidden(true)
    }
}

/// Which of `count` marks stands for now: -1 before the start, `count` once over.
private func markIndex(_ snapshot: ProgressSnapshot, of count: Int) -> Int {
    if snapshot.daysUntilStart > 0 { return -1 }
    if snapshot.isOver { return count }
    return min(count - 1, Int(snapshot.progress * Double(count)))
}

private func circle(_ center: CGPoint, _ diameter: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: center.x - diameter / 2, y: center.y - diameter / 2, width: diameter, height: diameter))
}

/// One dot per day, in whichever number of columns gives the largest dots.
/// Timelines over 1,000 days use one dot per week so the dots stay visible.
struct DayDots: View {
    var snapshot: ProgressSnapshot
    var maxPitch: CGFloat = 22
    var futureColor: Color = SeraTheme.future

    /// Dot diameter as a share of the distance between dots.
    private static let fill: CGFloat = 0.58

    private var daysPerDot: Int { snapshot.totalDays > 1000 ? 7 : 1 }
    private var count: Int { (snapshot.totalDays + daysPerDot - 1) / daysPerDot }
    private var today: Int {
        if snapshot.daysUntilStart > 0 { return -1 }
        return snapshot.isOver ? count : snapshot.daysElapsed / daysPerDot
    }

    var body: some View {
        MarkCanvas(draw: { context, size, color in
            let (columns, pitch) = layout(in: size)
            let rows = (count + columns - 1) / columns
            let dot = pitch * Self.fill
            let originX = (size.width - (CGFloat(columns - 1) * pitch + dot)) / 2 + dot / 2
            let originY = (size.height - (CGFloat(rows - 1) * pitch + dot)) / 2 + dot / 2
            for index in 0..<count {
                guard let color = color(index) else { continue }
                let center = CGPoint(
                    x: originX + CGFloat(index % columns) * pitch,
                    y: originY + CGFloat(index / columns) * pitch
                )
                context.fill(circle(center, dot), with: .color(color))
            }
        }, today: today, futureColor: futureColor)
    }

    private func layout(in size: CGSize) -> (columns: Int, pitch: CGFloat) {
        var best = (columns: 1, pitch: CGFloat(0))
        for columns in 1...max(1, count) {
            let rows = (count + columns - 1) / columns
            let pitch = min(
                size.width / (CGFloat(columns - 1) + Self.fill),
                size.height / (CGFloat(rows - 1) + Self.fill),
                maxPitch
            )
            // On a tie, prefer more columns: short goals read as a row.
            if pitch >= best.pitch { best = (columns, pitch) }
        }
        return best
    }
}

/// Concentric dots that fill from the inside out, clockwise.
struct DotRing: View {
    var snapshot: ProgressSnapshot
    var ringCount = 7

    private var counts: [Int] {
        (1...ringCount).map { ring in
            let count = max(8, Int((2 * .pi * Double(ring) / 0.92).rounded()))
            return count + count % 2
        }
    }

    var body: some View {
        MarkCanvas(draw: { context, size, color in
            let pitch = min(size.width, size.height) / 2 / (CGFloat(ringCount) + 0.3)
            var index = 0
            for (ring, count) in counts.enumerated() {
                let radius = pitch * CGFloat(ring + 1)
                for step in 0..<count {
                    defer { index += 1 }
                    guard let color = color(index) else { continue }
                    let angle = -CGFloat.pi / 2 + CGFloat(step) / CGFloat(count) * 2 * .pi
                    let center = CGPoint(x: size.width / 2 + cos(angle) * radius, y: size.height / 2 + sin(angle) * radius)
                    context.fill(circle(center, pitch * 0.56), with: .color(color))
                }
            }
        }, today: markIndex(snapshot, of: counts.reduce(0, +)))
    }
}

struct SegmentedBar: View {
    var snapshot: ProgressSnapshot
    var segments = 28

    var body: some View {
        MarkCanvas(draw: { context, size, color in
            let slot = size.width / (CGFloat(segments) - 0.36)
            let width = slot * 0.64
            for index in 0..<segments {
                guard let color = color(index) else { continue }
                let rect = CGRect(x: CGFloat(index) * slot, y: 0, width: width, height: size.height)
                context.fill(Path(roundedRect: rect, cornerRadius: width * 0.3), with: .color(color))
            }
        }, today: markIndex(snapshot, of: segments))
    }
}

/// Radial blocks along a semicircle.
struct SemicircleGauge: View {
    var snapshot: ProgressSnapshot
    var segments = 21

    var body: some View {
        MarkCanvas(draw: { context, size, color in
            let length = size.width * 0.1
            let radius = size.width / 2 - length / 2 - 1
            let center = CGPoint(x: size.width / 2, y: length / 2 + radius + 1)
            let width = .pi / CGFloat(segments) * radius * 0.6
            for index in 0..<segments {
                guard let color = color(index) else { continue }
                let angle = CGFloat.pi * (1 - (CGFloat(index) + 0.5) / CGFloat(segments))
                var block = context
                block.translateBy(x: center.x + cos(angle) * radius, y: center.y - sin(angle) * radius)
                block.rotate(by: .radians(.pi / 2 - angle))
                let rect = CGRect(x: -width / 2, y: -length / 2, width: width, height: length)
                block.fill(Path(roundedRect: rect, cornerRadius: width * 0.3), with: .color(color))
            }
        }, today: markIndex(snapshot, of: segments))
        .aspectRatio(1 / 0.54, contentMode: .fit)
    }
}
