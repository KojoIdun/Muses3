import SwiftUI

struct GlassStepIndicator: View {

    let currentStep: Int
    let totalSteps: Int

    var body: some View {
        Text("Step \(currentStep) / \(totalSteps)")
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(Color.white.opacity(0.12)))
            .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 1))
    }
}
