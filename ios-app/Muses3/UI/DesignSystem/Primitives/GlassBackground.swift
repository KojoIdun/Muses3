import SwiftUI

struct GlassBackground: View {
    var body: some View {
        LinearGradient(
            colors: [
                GlassColor.backgroundStart,
                GlassColor.backgroundMid,
                GlassColor.backgroundEnd
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

#Preview {
    GlassBackground()
}
