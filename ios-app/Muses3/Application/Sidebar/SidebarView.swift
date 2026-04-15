//
//  SidebarView.swift
//  Muses3
//

import SwiftUI

struct SidebarView: View {

    @ObservedObject var presenter: SidebarPresenter
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer().frame(height: 80)

            ForEach(SidebarMenuItem.allCases) { item in
                Button {
                    presenter.didTapItem(item)
                } label: {
                    Text(item.title)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(theme.colors.sidebarText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.plain)
            }

            Spacer()

            Button {
                presenter.didTapLogout()
            } label: {
                Text("Logout")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(theme.colors.sidebarLogoutText)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 40)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(theme.colors.sidebarBackground)
    }
}
