import SwiftUI
import WidgetKit

// Every layout is the same stack: goal name, dots, "15d left · 95%".
// The app and the widget share these views, so they always match.

struct CalendarView: View {
    var snapshot: ProgressSnapshot
    var style: VisualizationStyle
    var textSize: CGFloat = 11

    var body: some View {
        VStack(spacing: textSize * 0.8) {
            // The ZStack keeps its size while the old and new drawings overlap,
            // so dots dissolve in place and never reflow.
            ZStack {
                drawing
                    .id("\(snapshot.id)-\(style.rawValue)")
                    .transition(.opacity.animation(.easeOut(duration: 0.12)))
            }
            StatusLine(snapshot: snapshot, size: textSize)
        }
        .progressAccessibility(snapshot)
    }

    private var drawing: some View {
        VStack(spacing: textSize * 0.8) {
            if !snapshot.isYear {
                Text(snapshot.title)
                    .font(.system(size: textSize, weight: .medium))
                    .foregroundStyle(SeraTheme.muted)
                    .lineLimit(1)
            }
            visual.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder private var visual: some View {
        switch style {
        case .days: DayDots(snapshot: snapshot)
        case .ring: DotRing(snapshot: snapshot)
        case .linear: SegmentedBar(snapshot: snapshot).frame(maxHeight: 48)
        case .gauge: SemicircleGauge(snapshot: snapshot)
        }
    }
}

/// "15d left · 95%", with what is left in orange.
struct StatusLine: View {
    var snapshot: ProgressSnapshot
    var size: CGFloat = 11

    var body: some View {
        HStack(spacing: size * 0.3) {
            Text(snapshot.remainingText).foregroundStyle(SeraTheme.today).widgetAccentable()
            Text("· \(snapshot.percent)").foregroundStyle(SeraTheme.muted)
        }
        .font(.system(size: size, weight: .medium))
        .monospacedDigit()
        .contentTransition(.numericText())
        .lineLimit(1)
    }
}

// MARK: - Lock Screen

struct CircularProgressView: View {
    var snapshot: ProgressSnapshot

    var body: some View {
        ZStack {
            Canvas { context, size in
                let count = 20
                let filled = snapshot.progress >= 1 ? count : min(count - 1, Int(snapshot.progress * Double(count)))
                let side = min(size.width, size.height)
                let diameter = side * 0.095
                let radius = (side - diameter) / 2
                for index in 0..<count {
                    let angle = -CGFloat.pi / 2 + CGFloat(index) / CGFloat(count) * 2 * .pi
                    let rect = CGRect(
                        x: size.width / 2 + cos(angle) * radius - diameter / 2,
                        y: size.height / 2 + sin(angle) * radius - diameter / 2,
                        width: diameter, height: diameter
                    )
                    context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(index < filled ? 1 : 0.28)))
                }
            }
            Text(snapshot.percent)
                .font(.system(size: 17, weight: .bold))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .padding(.horizontal, 9)
        }
        .progressAccessibility(snapshot)
    }
}

struct RectangularProgressView: View {
    var snapshot: ProgressSnapshot

    var body: some View {
        VStack(spacing: 4) {
            DayDots(snapshot: snapshot, maxPitch: 12, futureColor: .white.opacity(0.28))
            HStack(spacing: 4) {
                if !snapshot.isYear { Text(snapshot.title).lineLimit(1) }
                Text("\(snapshot.remainingText) · \(snapshot.percent)").monospacedDigit().fixedSize()
            }
            .font(.system(size: 12, weight: .medium))
        }
        .progressAccessibility(snapshot)
    }
}

private extension View {
    func progressAccessibility(_ snapshot: ProgressSnapshot) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel(snapshot.title)
            .accessibilityValue("\(snapshot.percent), \(snapshot.spokenRemaining)")
    }
}
