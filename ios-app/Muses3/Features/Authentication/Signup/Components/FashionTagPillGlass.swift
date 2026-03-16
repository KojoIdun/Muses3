import SwiftUI

struct FashionTagPillGlass: View {

    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        GlassTag(title: title, isSelected: isSelected, action: action)
    }
}
