import SwiftUI

/// Design-system reference implementation kept for parity previews.
/// App call sites should use `UI/Components/GlassTag`.
struct DSGlassTag: View {
    let title: String
    let isSelected: Bool
    let isEnabled: Bool
    let action: () -> Void

    init(
        title: String,
        isSelected: Bool = false,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isSelected = isSelected
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(GlassFont.micro)
                .foregroundStyle(foregroundColor)
                .frame(maxWidth: .infinity)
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
                DSGlassTag(title: "Unselected") {}
                DSGlassTag(title: "Selected", isSelected: true) {}
                DSGlassTag(title: "Disabled", isEnabled: false) {}
            }
            .padding(GlassSpacing.xl)
        }
}
