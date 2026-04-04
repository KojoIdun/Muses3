import SwiftUI
import Combine

struct ThemeTypography {
    let title: Font
    let body: Font
    let button: Font
    let caption: Font
    let category: Font
    let selectedCategory: Font

    let display: Font
    let subtitle: Font
    let label: Font
    let micro: Font
    let metric: Font
    let action: Font

    init(
        title: Font,
        body: Font,
        button: Font,
        caption: Font,
        category: Font,
        selectedCategory: Font,
        display: Font = .system(size: 34, weight: .bold),
        subtitle: Font = .system(size: 19, weight: .medium),
        label: Font = .system(size: 14, weight: .medium),
        micro: Font = .system(size: 12, weight: .regular),
        metric: Font = .system(size: 15, weight: .semibold),
        action: Font = .system(size: 16, weight: .medium)
    ) {
        self.title = title
        self.body = body
        self.button = button
        self.caption = caption
        self.category = category
        self.selectedCategory = selectedCategory

        self.display = display
        self.subtitle = subtitle
        self.label = label
        self.micro = micro
        self.metric = metric
        self.action = action
    }
}
