# Layout Primitives

This folder contains reusable, thin SwiftUI wrappers for common layout patterns:

- `Containers`: `ScreenContainer`, `ModalScreenContainer`, `PanelContainer`
- `Stacks`: `VerticalSection`, `HorizontalGroup`, `CenteredStack`
- `Scroll`: `ContentScroll`, `KeyboardAwareScroll`
- `Helpers`: `LayoutSpacer`, `SafeAreaInsetContainer`

## Adoption plan

1. Use these primitives only in new or actively refactored screens first (no mass rewrite).
2. Convert signup flow screens before adopting in other feature areas.
3. In reviews, enforce this convention check: avoid ad-hoc repeated `VStack`/`HStack` patterns when a matching layout primitive already exists.
