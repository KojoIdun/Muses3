import SwiftUI

struct GlassTag: View {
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
                GlassTag(title: "Unselected") {}
                GlassTag(title: "Selected", isSelected: true) {}
                GlassTag(title: "Disabled", isEnabled: false) {}
            }
            .padding(GlassSpacing.xl)
        }
}
