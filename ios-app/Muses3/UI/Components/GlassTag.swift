import SwiftUI

struct GlassTag: View {

    let title: String
    let role: ViewRole
    let isSelected: Bool
    let action: () -> Void

    private var style: ResolvedRoleStyle {
        RoleStyleResolver.resolve(role: role, state: isSelected ? .selected : .enabled)
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(style.foregroundColor)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 16)
                .padding(.horizontal, 18)
                .background(
                    RoundedRectangle(cornerRadius: 999, style: .continuous)
                        .fill(style.backgroundColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 999, style: .continuous)
                        .stroke(style.borderColor, lineWidth: style.borderWidth)
                )
                .shadow(color: style.shadowColor, radius: style.shadowRadius)
        }
        .buttonStyle(.plain)
    }
}
