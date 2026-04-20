//
//  ProfileTabsView.swift
//  Muses3
//
//  Horizontal scrollable tab bar for the profile view.
//  Each tab renders its title in textPrimary when selected (+ 1 pt
//  underline) and textSecondary when inactive — no pills, no capsules,
//  purely typography-driven per the borderless design system.
//

import SwiftUI

struct ProfileTabsView: View {

    let tabs: [ProfileTab]
    let selectedTab: ProfileTab
    let onTabSelected: (ProfileTab) -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: theme.spacing.lg) {
                ForEach(tabs) { tab in
                    tabButton(tab)
                }
            }
            .padding(.horizontal, theme.spacing.rail)
            .padding(.bottom, 1) // gives the underline 1 pt breathing room
        }
    }

    // MARK: - Tab button

    private func tabButton(_ tab: ProfileTab) -> some View {
        Button {
            onTabSelected(tab)
        } label: {
            VStack(spacing: 4) {
                Text(tab.title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(
                        selectedTab == tab
                            ? theme.colors.textPrimary
                            : theme.colors.textSecondary
                    )
                    .animation(.easeInOut(duration: 0.15), value: selectedTab)

                // 1 pt active underline — transparent when inactive
                Rectangle()
                    .fill(selectedTab == tab ? theme.colors.accent : Color.clear)
                    .frame(height: 1)
                    .animation(.easeInOut(duration: 0.15), value: selectedTab)
            }
        }
        .buttonStyle(.plain)
    }
}
