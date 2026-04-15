//
//  SidebarRouter.swift
//  Muses3
//
//  Stub for full-screen navigation originating from the sidebar.
//  Currently all sidebar navigation is intra-shell via MainTabShellPresenter.
//  When a sidebar destination needs a full-screen AppRoute (without shell chrome),
//  wire it through AppRouter here and call navigateFullScreen from SidebarPresenter.
//

import Foundation

protocol SidebarRouting: AnyObject {
    func navigateFullScreen(to item: SidebarMenuItem)
}

final class SidebarRouter: SidebarRouting {

    weak var appRouter: AppRouter?

    func navigateFullScreen(to item: SidebarMenuItem) {
        // Future: map SidebarMenuItem → AppRoute and call appRouter?.push(...)
    }
}
