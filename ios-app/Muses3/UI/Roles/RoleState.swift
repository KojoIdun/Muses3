import SwiftUI
import Combine

struct RoleState {
    let isEnabled: Bool
    let isSelected: Bool

    init(
        isEnabled: Bool = true,
        isSelected: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.isSelected = isSelected
    }
}
