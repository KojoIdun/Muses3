import SwiftUI

struct GlassStepIndicator: View {

    @Environment(\.theme) private var theme

    let currentStep: Int
    let totalSteps: Int

    var body: some View {
        Text("Step \(currentStep) / \(totalSteps)")
            .font(theme.typography.caption)
            .foregroundColor(theme.colors.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(theme.colors.iconButtonFill))
            .overlay(Capsule().stroke(theme.colors.iconButtonStroke, lineWidth: 1))
    }
}
