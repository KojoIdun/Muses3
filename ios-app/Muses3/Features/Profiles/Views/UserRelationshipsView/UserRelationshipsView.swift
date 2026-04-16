//
//  UserRelationshipsView.swift
//  Muses3
//
//  Placeholder for the followers / following / friends list view.
//
//  Final design (per spec):
//  - Presented as a sheet that slides in from the right.
//  - Header: back button | display name (centered) | (empty right)
//  - Three underlined tabs: Followers | Following | Friends
//  - Each tab shows a paginated list of user rows (avatar + name + follow btn)
//
//  This placeholder respects the initial tab selection passed by the
//  router so the correct tab is active on open.
//

import SwiftUI

struct UserRelationshipsView: View {

    let initialTab: RelationshipsTab

    @State private var selectedTab: RelationshipsTab
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme

    init(initialTab: RelationshipsTab) {
        self.initialTab = initialTab
        _selectedTab = State(initialValue: initialTab)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Tab selector
                tabSelector
                    .padding(.top, theme.spacing.md)

                Divider()
                    .background(theme.colors.dividerSubtle)

                // Placeholder content
                Spacer()
                Text("\(selectedTab.title) list coming soon.")
                    .font(theme.typography.body)
                    .foregroundStyle(theme.colors.textSecondary)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.colors.background.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") { dismiss() }
                        .font(theme.typography.action)
                        .foregroundStyle(theme.colors.textPrimary)
                }
            }
        }
    }

    // MARK: - Tab selector

    private var tabSelector: some View {
        HStack(spacing: 0) {
            ForEach(RelationshipsTab.allCases) { tab in
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 6) {
                        Text(tab.title)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(
                                selectedTab == tab
                                    ? theme.colors.textPrimary
                                    : theme.colors.textSecondary
                            )
                        Rectangle()
                            .fill(selectedTab == tab ? theme.colors.accent : Color.clear)
                            .frame(height: 1.5)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, theme.spacing.sm)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, theme.spacing.rail)
    }
}
