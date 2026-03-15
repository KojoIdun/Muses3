import SwiftUI

struct GlassButton: View {

    let title: String
    let role: ViewRole
    let isEnabled: Bool
    let action: () -> Void

    private var state: RoleState {
        isEnabled ? .enabled : .disabled
    }

    private var style: ResolvedRoleStyle {
        RoleStyleResolver.resolve(role: role, state: state)
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(style.foregroundColor)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(style.backgroundColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(style.borderColor, lineWidth: style.borderWidth)
                )
                .shadow(color: style.shadowColor, radius: style.shadowRadius)
        }
        .buttonStyle(.plain)
        .disabled(isEnabled == false)
    }
}
