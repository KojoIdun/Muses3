import SwiftUI
import Foundation

struct MetricRing: View {
    let progress: Double
    let value: Int

    var lineWidth: CGFloat = 6
    var size: CGFloat = 56

    var body: some View {
        ZStack {
            Circle()
                .stroke(ColorTokens.borderlessTrack, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: clampedProgress)
                .stroke(
                    ColorTokens.borderlessAccent,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: MotionTokens.settling), value: clampedProgress)

            Text(value.abbreviated())
                .font(TypographyTokens.metric)
                .foregroundStyle(ColorTokens.borderlessTextPrimary)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Metric")
        .accessibilityValue("\(Int(clampedProgress * 100)) percent, \(value)")
    }

    private var clampedProgress: Double {
        min(max(progress, 0), 1)
    }
}

private extension Int {
    func abbreviated() -> String {
        switch self {
        case 1_000_000...:
            return String(format: "%.1fM", Double(self) / 1_000_000).replacingOccurrences(of: ".0", with: "")
        case 1_000...:
            return String(format: "%.1fK", Double(self) / 1_000).replacingOccurrences(of: ".0", with: "")
        default:
            return "\(self)"
        }
    }
}

#Preview {
    MetricRing(progress: 0.72, value: 12500)
}
