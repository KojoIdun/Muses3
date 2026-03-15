import SwiftUI

struct GlassButton: View {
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
                GlassButton(title: "Selected") {}
                GlassButton(title: "Disabled", isEnabled: false) {}
            }
            .padding(GlassSpacing.xl)
        }
}
