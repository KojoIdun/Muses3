import SwiftUI

struct ContentSection<Content: View>: View {
    @Environment(\.theme) private var theme

    let title: String?
    let subtitle: String?
    private let content: Content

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
        VStack(alignment: .leading, spacing: theme.spacing.cluster) {
            if let title {
                Text(title)
                    .font(theme.typography.title)
                    .foregroundStyle(theme.colors.textPrimary)
            }

            if let subtitle {
                Text(subtitle)
                    .font(theme.typography.micro)
                    .foregroundStyle(theme.colors.textSecondary)
            }

            content
        }
    }
}

#Preview {
    ContentSection(title: "Section", subtitle: "Optional subtitle") {
        Text("Body")
    }
    .padding()
}
