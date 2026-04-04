import SwiftUI

struct BorderlessMetric: View {
    let progress: Double
    let value: Int
    let label: String

    var body: some View {
        VStack(spacing: 8) {
            MetricRing(progress: progress, value: value)
            Text(label)
                .font(TypographyTokens.micro)
                .foregroundStyle(ColorTokens.borderlessTextSecondary)
        }
    }
}
