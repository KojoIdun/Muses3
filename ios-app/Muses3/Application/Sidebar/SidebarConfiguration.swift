//
//  SidebarConfiguration.swift
//  Muses3
//
//  Controls the gesture physics and layout dimensions of the sidebar.
//  Inject a custom value via `.environment(\.sidebarConfiguration, config)`
//  to tweak swipe feel without touching the theme or any view code.
//

import SwiftUI

struct SidebarConfiguration {
    /// Width of the open sidebar in points.
    var width: CGFloat = 270
    /// Maximum x-position of a gesture's start location that is recognised
    /// as an "open" swipe. Keep narrow so normal horizontal scrolling is unaffected.
    var edgeSwipeZone: CGFloat = 40
    /// Fraction of `width` the user must drag (or predict) to snap open.
    var openThreshold: CGFloat = 0.4
    /// Fraction of `width` the user must drag (or predict) to snap closed.
    var closeThreshold: CGFloat = 0.4
    /// Duration in seconds of the easeOut animation when the sidebar snaps open or closed.
    var openDuration: Double = 0.25
    /// Duration in seconds of the easeOut animation while the user is actively dragging.
    var dragDuration: Double = 0.05
    /// Minimum translation distance before the drag gesture activates.
    var minimumSwipeDistance: CGFloat = 15

    static let `default` = SidebarConfiguration()
}

// MARK: - Environment Key

private struct SidebarConfigurationKey: EnvironmentKey {
    static let defaultValue = SidebarConfiguration.default
}

extension EnvironmentValues {
    var sidebarConfiguration: SidebarConfiguration {
        get { self[SidebarConfigurationKey.self] }
        set { self[SidebarConfigurationKey.self] = newValue }
    }
}
