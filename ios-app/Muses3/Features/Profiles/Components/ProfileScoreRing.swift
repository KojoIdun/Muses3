//
//  ProfileScoreRing.swift
//  Muses3
//
//  Score ring for the profile header.
//  Matches the ScoreGauge in ProfileView3.swift mockup:
//  - "Score" label above the ring
//  - Progress arc fills clockwise from the top
//  - Abbreviated score in the center (1200 → "1.2K")
//  - Animated fill on appear and on value change
//
//  Score progress within a tier is supplied by the server
//  (score_progress field on ProfileOwnerResponseDTO). The ring
//  just renders whatever fraction it receives.
//

import SwiftUI

struct ProfileScoreRing: View {

    let score: Int
    let progress: Double  // 0.0 – 1.0 from the server

    var ringSize: CGFloat = 64
    var lineWidth: CGFloat = 6

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 5) {
            Text("Score")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(theme.colors.textMuted)

            ZStack {
                // Background track
                Circle()
                    .stroke(theme.colors.track, lineWidth: lineWidth)

                // Progress arc
                Circle()
                    .trim(from: 0, to: clampedProgress)
                    .stroke(
                        theme.colors.accent,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.6), value: clampedProgress)

                // Abbreviated score label
                Text(score.profileAbbreviated())
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.colors.textPrimary)
            }
            .frame(width: ringSize, height: ringSize)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("User score")
        .accessibilityValue("\(score) points, \(Int(clampedProgress * 100)) percent of tier")
    }

    private var clampedProgress: Double {
        min(max(progress, 0.0), 1.0)
    }
}

// MARK: - Score abbreviation

private extension Int {
    /// Abbreviates large integers for display inside the score ring.
    /// 1200 → "1.2K", 3_500_000 → "3.5M", 42 → "42"
    func profileAbbreviated() -> String {
        switch self {
        case 1_000_000...:
            let value = Double(self) / 1_000_000
            return value.truncatingRemainder(dividingBy: 1) == 0
                ? "\(Int(value))M"
                : String(format: "%.1fM", value)
        case 1_000...:
            let value = Double(self) / 1_000
            return value.truncatingRemainder(dividingBy: 1) == 0
                ? "\(Int(value))K"
                : String(format: "%.1fK", value)
        default:
            return "\(self)"
        }
    }
}
