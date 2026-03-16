import SwiftUI

struct GlassCapsule: ViewModifier {
    let isEnabled: Bool

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, GlassSpacing.xxl)
            .padding(.vertical, GlassSpacing.sm)
            .background(
                Capsule()
                    .fill(fillColor)
            )
            .overlay(
                Capsule()
                    .stroke(strokeColor)
            )
    }

    private var fillColor: Color {
        isEnabled ? GlassColor.buttonFill : GlassColor.controlDisabledFill
    }

    private var strokeColor: Color {
        isEnabled ? GlassColor.interactiveStroke : GlassColor.controlDisabledStroke
    }
}

extension View {
    func glassCapsule(isEnabled: Bool = true) -> some View {
        modifier(GlassCapsule(isEnabled: isEnabled))
    }
}

#Preview {
    GlassBackground()
        .overlay {
            VStack(spacing: GlassSpacing.md) {
                Text("Enabled")
                    .font(GlassFont.label)
                    .foregroundStyle(GlassColor.textSelected)
                    .glassCapsule()
                Text("Disabled")
                    .font(GlassFont.label)
                    .foregroundStyle(GlassColor.textDisabled)
                    .glassCapsule(isEnabled: false)
            }
            .padding(GlassSpacing.xl)
        }
}
