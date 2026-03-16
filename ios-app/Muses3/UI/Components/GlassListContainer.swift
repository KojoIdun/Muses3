import SwiftUI

struct GlassListContainer<Content: View>: View {

    let width: CGFloat?
    let content: Content

    init(width: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.width = width
        self.content = content()
    }

    var body: some View {
        ScrollView {
            content
                .padding(.vertical, 20)
                .padding(.horizontal, 16)
        }
        .frame(width: width)
        .modifier(GlassListContainerBackground())
    }
}

private struct GlassListContainerBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white.opacity(0.18), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.35), radius: 18, y: 10)
    }
}
