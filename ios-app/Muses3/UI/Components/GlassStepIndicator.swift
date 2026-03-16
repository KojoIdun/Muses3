import SwiftUI

struct GlassStepIndicator: View {

    @Environment(\.theme) private var theme

    let currentStep: Int
    let totalSteps: Int

    private var clampedCurrentStep: Int {
        min(max(currentStep, 1), max(totalSteps, 1))
    }

    private var progress: Double {
        guard totalSteps > 0 else { return 0 }
        return Double(clampedCurrentStep) / Double(totalSteps)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Step \(clampedCurrentStep) of \(totalSteps)")
                .font(theme.typography.caption)
                .foregroundColor(theme.colors.textPrimary)

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(theme.colors.tagUnselectedFill)

                    Capsule()
                        .fill(theme.colors.primaryActionFill)
                        .frame(width: geometry.size.width * progress)
                }
                .overlay(
                    Capsule()
                        .stroke(theme.colors.iconButtonStroke, lineWidth: 1)
                )
            }
            .frame(height: 8)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(theme.colors.iconButtonFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(theme.colors.iconButtonStroke, lineWidth: 1)
        )
        .shadow(
            color: theme.elevation.unselectedTagShadowColor,
            radius: theme.elevation.unselectedTagShadowRadius
        )
    }
}
