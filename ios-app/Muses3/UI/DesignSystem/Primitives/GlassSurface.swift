import SwiftUI

struct GlassSurface: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: GlassSpacing.xl)
                    .fill(GlassColor.surfaceFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: GlassSpacing.xl)
                    .stroke(GlassColor.surfaceStroke)
            )
            .shadow(
                color: GlassElevation.containerShadowColor,
                radius: GlassElevation.containerShadowRadius,
                y: GlassElevation.containerShadowYOffset
            )
    }
}

extension View {
    func glassSurface() -> some View {
        modifier(GlassSurface())
    }
}

#Preview {
    GlassBackground()
        .overlay {
            VStack {
                Text("Glass Surface")
                    .font(GlassFont.label)
                    .foregroundStyle(GlassColor.textPrimary)
            }
            .padding(GlassSpacing.xl)
            .glassSurface()
        }
}
