//
//  BottomNavBarView.swift
//  Muses3
//

import SwiftUI

struct BottomNavBarView: View {

    let activeTab: TabRoute?
    let onSelectTab: (TabRoute) -> Void
    let onCreatePost: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        HStack {
            navButton(icon: "house",           tab: .homeFeed)
            Spacer()
            navButton(icon: "magnifyingglass", tab: .explore)
            Spacer()
            navButton(icon: "bell",            tab: .notifications)
            Spacer()
            navButton(icon: "envelope",        tab: .messages)
            Spacer()
            createButton
        }
        .padding(.horizontal, 22)
        .frame(maxHeight: .infinity)
    }

    private func navButton(icon: String, tab: TabRoute) -> some View {
        Button {
            onSelectTab(tab)
        } label: {
            Image(systemName: icon)
                .font(.system(size: 22))
                .foregroundColor(theme.colors.navBarIcon)
        }
    }

    private var createButton: some View {
        Button {
            onCreatePost()
        } label: {
            RoundedRectangle(cornerRadius: 10)
                .fill(theme.colors.navBarCreateFill)
                .frame(width: 42, height: 42)
                .overlay(
                    Image(systemName: "plus")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(theme.colors.navBarCreateIcon)
                )
        }
    }
}
