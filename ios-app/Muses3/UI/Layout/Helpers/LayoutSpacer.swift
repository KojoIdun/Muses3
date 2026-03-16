import SwiftUI
import Combine

/// Named spacer that makes layout intent explicit in composed screens.
struct LayoutSpacer: View {
    private let minLength: CGFloat?

    init(minLength: CGFloat? = nil) {
        self.minLength = minLength
    }

    var body: some View {
        Spacer(minLength: minLength)
    }
}
