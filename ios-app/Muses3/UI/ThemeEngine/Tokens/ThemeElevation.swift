import SwiftUI
import Combine

struct ThemeElevation {
    let sidePanelShadowColor: Color
    let sidePanelShadowRadius: CGFloat
    let sidePanelShadowYOffset: CGFloat

    let selectedTagShadowColor: Color
    let selectedTagShadowRadius: CGFloat

    let unselectedTagShadowColor: Color
    let unselectedTagShadowRadius: CGFloat

    let borderlessNone: Color
    let borderlessSubtle: Color

    init(
        sidePanelShadowColor: Color,
        sidePanelShadowRadius: CGFloat,
        sidePanelShadowYOffset: CGFloat,
        selectedTagShadowColor: Color,
        selectedTagShadowRadius: CGFloat,
        unselectedTagShadowColor: Color,
        unselectedTagShadowRadius: CGFloat,
        borderlessNone: Color = .clear,
        borderlessSubtle: Color = Color.black.opacity(0.04)
    ) {
        self.sidePanelShadowColor = sidePanelShadowColor
        self.sidePanelShadowRadius = sidePanelShadowRadius
        self.sidePanelShadowYOffset = sidePanelShadowYOffset
        self.selectedTagShadowColor = selectedTagShadowColor
        self.selectedTagShadowRadius = selectedTagShadowRadius
        self.unselectedTagShadowColor = unselectedTagShadowColor
        self.unselectedTagShadowRadius = unselectedTagShadowRadius
        self.borderlessNone = borderlessNone
        self.borderlessSubtle = borderlessSubtle
    }
}
