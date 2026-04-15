//
//  ShellChromeModifiers.swift
//  Muses3
//
//  View modifiers that let any view inside MainTabShellView opt out of
//  shell chrome elements. Safe anywhere — a no-op outside the shell
//  because shellPresenter will be nil.
//

import SwiftUI

// MARK: - Environment key (optional reference avoids crashes outside the shell)

private struct ShellPresenterKey: EnvironmentKey {
    static let defaultValue: MainTabShellPresenter? = nil
}

extension EnvironmentValues {
    var shellPresenter: MainTabShellPresenter? {
        get { self[ShellPresenterKey.self] }
        set { self[ShellPresenterKey.self] = newValue }
    }
}

// MARK: - Public modifiers

extension View {

    /// Hides the shell bottom navigation bar while this view is on screen.
    /// Automatically restores when the view disappears.
    func hidesShellNavBar() -> some View {
        modifier(HideNavBarModifier())
    }

    /// Disables the sidebar swipe-to-open gesture while this view is on screen.
    /// Automatically restores when the view disappears.
    func disablesShellSidebar() -> some View {
        modifier(DisableSidebarModifier())
    }

    /// Removes the dimming scrim behind the sidebar while this view is on screen.
    /// Automatically restores when the view disappears.
    func disablesShellSidebarDimming() -> some View {
        modifier(DisableSidebarDimmingModifier())
    }
}

// MARK: - Implementations

private struct HideNavBarModifier: ViewModifier {
    @Environment(\.shellPresenter) private var shell

    func body(content: Content) -> some View {
        content
            .onAppear   { shell?.navBarVisible = false }
            .onDisappear { shell?.navBarVisible = true }
    }
}

private struct DisableSidebarModifier: ViewModifier {
    @Environment(\.shellPresenter) private var shell

    func body(content: Content) -> some View {
        content
            .onAppear   { shell?.sidebarGestureEnabled = false }
            .onDisappear { shell?.sidebarGestureEnabled = true }
    }
}

private struct DisableSidebarDimmingModifier: ViewModifier {
    @Environment(\.shellPresenter) private var shell

    func body(content: Content) -> some View {
        content
            .onAppear   { shell?.sidebarDimmingEnabled = false }
            .onDisappear { shell?.sidebarDimmingEnabled = true }
    }
}
