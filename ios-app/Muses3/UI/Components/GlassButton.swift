import SwiftUI

struct GlassButton: View {

    enum Role {
        case primary
        case secondary
    }

    let title: String
    let isLoading: Bool
    let isEnabled: Bool
    let role: Role
    let action: () -> Void

    init(
        title: String,
        isLoading: Bool = false,
        isEnabled: Bool = true,
        role: Role = .primary,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isLoading = isLoading
        self.isEnabled = isEnabled
        self.role = role
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(isLoading ? "Saving..." : title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(foregroundColor)
                .padding(.horizontal, 28)
                .padding(.vertical, 14)
                .background(Capsule().fill(backgroundColor))
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled || isLoading)
        .opacity(isEnabled ? 1 : 0.6)
    }

    private var backgroundColor: Color {
        switch role {
        case .primary: return .white
        case .secondary: return Color.white.opacity(0.12)
        }
    }

    private var foregroundColor: Color {
        switch role {
        case .primary: return .black
        case .secondary: return .white
        }
    }
}
