import SwiftUI

/// Design-system reference implementation kept for parity previews.
/// App call sites should use `UI/Components/GlassButton`.
struct DSGlassButton: View {
    let title: String
    let isEnabled: Bool
    let action: () -> Void

    init(
        title: String,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(GlassFont.body)
                .foregroundStyle(isEnabled ? GlassColor.textSelected : GlassColor.textDisabled)
                .glassCapsule(isEnabled: isEnabled)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}

#Preview {
    GlassBackground()
        .overlay {
            VStack(spacing: GlassSpacing.md) {
                DSGlassButton(title: "Selected") {}
                DSGlassButton(title: "Disabled", isEnabled: false) {}
            }
            .padding(GlassSpacing.xl)
        }
}
