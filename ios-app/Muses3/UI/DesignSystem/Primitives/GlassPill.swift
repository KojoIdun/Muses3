import SwiftUI

struct GlassPill: ViewModifier {
    let isSelected: Bool
    let isEnabled: Bool

    func body(content: Content) -> some View {
        content
            .padding(.vertical, GlassSpacing.md)
            .padding(.horizontal, GlassSpacing.lg)
            .background(
                Capsule()
                    .fill(fillColor)
            )
            .overlay(
                Capsule()
                    .stroke(strokeColor)
            )
            .shadow(
                color: shadowColor,
                radius: shadowRadius
            )
    }

    private var fillColor: Color {
        guard isEnabled else { return GlassColor.controlDisabledFill }
        return isSelected ? GlassColor.interactiveSelectedFill : GlassColor.interactiveFill
    }

    private var strokeColor: Color {
        isEnabled ? GlassColor.interactiveStroke : GlassColor.controlDisabledStroke
    }

    private var shadowColor: Color {
        guard isEnabled else { return GlassElevation.unselectedGlowColor }
        return isSelected ? GlassElevation.selectedGlowColor : GlassElevation.unselectedGlowColor
    }

    private var shadowRadius: CGFloat {
        guard isEnabled else { return GlassElevation.unselectedGlowRadius }
        return isSelected ? GlassElevation.selectedGlowRadius : GlassElevation.unselectedGlowRadius
    }
}

extension View {
    func glassPill(isSelected: Bool, isEnabled: Bool = true) -> some View {
        modifier(GlassPill(isSelected: isSelected, isEnabled: isEnabled))
    }
}

#Preview {
    GlassBackground()
        .overlay {
            VStack(spacing: GlassSpacing.md) {
                Text("Unselected")
                    .font(GlassFont.micro)
                    .foregroundStyle(GlassColor.textPrimary)
                    .glassPill(isSelected: false)
                Text("Selected")
                    .font(GlassFont.micro)
                    .foregroundStyle(GlassColor.textSelected)
                    .glassPill(isSelected: true)
                Text("Disabled")
                    .font(GlassFont.micro)
                    .foregroundStyle(GlassColor.textDisabled)
                    .glassPill(isSelected: false, isEnabled: false)
            }
            .padding(GlassSpacing.xl)
        }
}
