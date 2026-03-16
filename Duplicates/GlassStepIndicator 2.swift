import SwiftUI

/// Design-system reference implementation kept for parity previews.
/// App call sites should use `UI/Components/GlassStepIndicator`.
struct DSGlassStepIndicator: View {
    let title: String
    let isSelected: Bool
    let isEnabled: Bool
    let action: () -> Void

    init(
        title: String,
        isSelected: Bool = false,
        isEnabled: Bool = true,
        action: @escaping () -> Void = {}
    ) {
        self.title = title
        self.isSelected = isSelected
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(GlassFont.label)
                .foregroundStyle(foregroundColor)
                .glassPill(isSelected: isSelected, isEnabled: isEnabled)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }

    private var foregroundColor: Color {
        guard isEnabled else { return GlassColor.textDisabled }
        return isSelected ? GlassColor.textSelected : GlassColor.textPrimary
    }
}

#Preview {
    GlassBackground()
        .overlay {
            VStack(spacing: GlassSpacing.md) {
                DSGlassStepIndicator(title: "Step 1 / 4")
                DSGlassStepIndicator(title: "Step 2 / 4", isSelected: true)
                DSGlassStepIndicator(title: "Step 3 / 4", isEnabled: false)
            }
            .padding(GlassSpacing.xl)
        }
}
