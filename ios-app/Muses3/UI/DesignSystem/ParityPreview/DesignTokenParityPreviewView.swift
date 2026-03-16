import SwiftUI

/// Temporary parity preview that renders hard-coded styling versus tokenized styling side-by-side.
struct DesignTokenParityPreviewView: View {
    var body: some View {
        HStack(spacing: SpacingTokens.xxLarge) {
            legacyColumn
            tokenizedColumn
        }
        .padding(SpacingTokens.xxLarge)
        .background(Color.black)
    }

    private var legacyColumn: some View {
        previewColumn(
            title: "Existing (Hardcoded)",
            background: LinearGradient(
                colors: [
                    .black,
                    Color(red: 0.08, green: 0.08, blue: 0.12),
                    .black,
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            surfaceFill: Color.white.opacity(0.08),
            surfaceStroke: Color.white.opacity(0.18),
            interactiveFill: Color.white.opacity(0.08),
            interactiveStroke: Color.white.opacity(0.28),
            interactiveSelectedFill: Color.white.opacity(0.92),
            primaryText: .white,
            selectedText: .black,
            cardRadius: 22,
            pillRadius: 999,
            headingFont: .system(size: 20, weight: .semibold),
            controlFont: .system(size: 17, weight: .semibold),
            labelFont: .system(size: 14, weight: .semibold),
            microFont: .system(size: 12, weight: .semibold)
        )
    }

    private var tokenizedColumn: some View {
        previewColumn(
            title: "Tokenized",
            background: ColorTokens.backgroundGradient,
            surfaceFill: ColorTokens.surfaceFill,
            surfaceStroke: ColorTokens.surfaceStroke,
            interactiveFill: ColorTokens.interactiveFill,
            interactiveStroke: ColorTokens.interactiveStroke,
            interactiveSelectedFill: ColorTokens.interactiveSelectedFill,
            primaryText: ColorTokens.textPrimary,
            selectedText: ColorTokens.textSelected,
            cardRadius: RadiiTokens.cardMedium,
            pillRadius: RadiiTokens.pill,
            headingFont: TypographyTokens.heading,
            controlFont: TypographyTokens.uiControl,
            labelFont: TypographyTokens.smallLabel,
            microFont: TypographyTokens.microLabel
        )
    }

    private func previewColumn(
        title: String,
        background: LinearGradient,
        surfaceFill: Color,
        surfaceStroke: Color,
        interactiveFill: Color,
        interactiveStroke: Color,
        interactiveSelectedFill: Color,
        primaryText: Color,
        selectedText: Color,
        cardRadius: CGFloat,
        pillRadius: CGFloat,
        headingFont: Font,
        controlFont: Font,
        labelFont: Font,
        microFont: Font
    ) -> some View {
        VStack(alignment: .leading, spacing: SpacingTokens.medium) {
            Text(title)
                .font(labelFont)
                .foregroundStyle(primaryText)

            VStack(alignment: .leading, spacing: SpacingTokens.small) {
                Text("Heading 20")
                    .font(headingFont)
                    .foregroundStyle(primaryText)
                Text("UI control 17")
                    .font(controlFont)
                    .foregroundStyle(primaryText)
                Text("Small label 14")
                    .font(labelFont)
                    .foregroundStyle(primaryText)
                Text("Micro label 12")
                    .font(microFont)
                    .foregroundStyle(primaryText.opacity(0.9))

                HStack(spacing: SpacingTokens.small) {
                    Text("Unselected")
                        .font(labelFont)
                        .foregroundStyle(primaryText)
                        .padding(.horizontal, SpacingTokens.large)
                        .padding(.vertical, SpacingTokens.small)
                        .background(
                            RoundedRectangle(cornerRadius: pillRadius)
                                .fill(interactiveFill)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: pillRadius)
                                .stroke(interactiveStroke, lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.35), radius: 6, y: 2)

                    Text("Selected")
                        .font(labelFont)
                        .foregroundStyle(selectedText)
                        .padding(.horizontal, SpacingTokens.large)
                        .padding(.vertical, SpacingTokens.small)
                        .background(
                            RoundedRectangle(cornerRadius: pillRadius)
                                .fill(interactiveSelectedFill)
                        )
                        .shadow(color: ElevationTokens.interactiveSelectedShadowColor, radius: ElevationTokens.interactiveSelectedShadowRadius)
                }
            }
            .padding(SpacingTokens.large)
            .frame(maxWidth: 320, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: cardRadius)
                    .fill(surfaceFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cardRadius)
                    .stroke(surfaceStroke, lineWidth: 1)
            )
            .shadow(
                color: ElevationTokens.surfaceShadowColor,
                radius: ElevationTokens.surfaceShadowRadius,
                y: ElevationTokens.surfaceShadowYOffset
            )
            .background(background.clipShape(RoundedRectangle(cornerRadius: cardRadius)))
        }
    }
}
