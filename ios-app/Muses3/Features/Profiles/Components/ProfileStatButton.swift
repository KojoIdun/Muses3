//
//  ProfileStatButton.swift
//  Muses3
//
//  Tappable social-stat counter for the profile header.
//  Renders count (bold) above label (muted) — no borders, no surfaces.
//  Tapping opens the UserRelationshipsView on the relevant tab.
//

import SwiftUI

struct ProfileStatButton: View {

    let count: Int
    let label: String
    let action: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            VStack(alignment: .center, spacing: 2) {
                Text(count.statAbbreviated())
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.colors.textPrimary)

                Text(label)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(theme.colors.textMuted)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(count) \(label)")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Count abbreviation

private extension Int {
    /// Abbreviates stat counts for the social stats row.
    /// 1200 → "1.2K", 89 → "89"
    func statAbbreviated() -> String {
        switch self {
        case 1_000_000...:
            let v = Double(self) / 1_000_000
            return v.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(v))M" : String(format: "%.1fM", v)
        case 1_000...:
            let v = Double(self) / 1_000
            return v.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(v))K" : String(format: "%.1fK", v)
        default:
            return "\(self)"
        }
    }
}
