import SwiftUI

struct GlassCard<Content: View>: View {

    let title: String?
    let subtitle: String?
    let content: Content

    init(
        title: String? = nil,
        subtitle: String? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 10) {
                if let title {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(.black)
                }

                if let subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundColor(.black.opacity(0.78))
                }

                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
