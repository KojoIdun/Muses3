//
//  SidebarPresenter.swift
//  Muses3
//

import Foundation
import Combine


@MainActor
final class SidebarPresenter: ObservableObject {

    // Weak to avoid a retain cycle: shell owns sidebar presenter, sidebar references shell.
    weak var shellPresenter: MainTabShellPresenter?

    func didTapItem(_ item: SidebarMenuItem) {
        shellPresenter?.navigate(to: item)
    }

    /// Logout intentionally does nothing in this phase.
    func didTapLogout() {}
}
