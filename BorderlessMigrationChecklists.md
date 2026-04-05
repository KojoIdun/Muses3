# Borderless Migration Checklists

This checklist is derived from `BorderlessDesignSystemMigrationPlan.md` and intended to be used as the execution tracker while coding.

---

## 1) File Edit Checklist ("we are done when all relevant files are handled")

> Mark each item as:
> - `[x]` changed/created as planned
> - `[~]` reviewed and intentionally **no change needed**
> - `[ ]` not done yet

### Phase 0 — Rename docs folder
- [x] Rename `NewUISystem/` → `BorderlessUISystem/`
- [x] `BorderlessUISystem/DesignSystem.txt` (rewritten in Phase 4)
- [x] `BorderlessUISystem/ThemeEngine.txt` (rewritten in Phase 4)
- [x] `BorderlessUISystem/ViewRoleSystem.txt` (rewritten in Phase 4)
- [x] `BorderlessUISystem/ComponentLibrary.txt` (rewritten in Phase 4)
- [x] `BorderlessUISystem/LayoutLayer.txt` (rewritten in Phase 4)
- [x] `BorderlessUISystem/ScreenContainer.txt` (rewritten in Phase 4)
- [x] `BorderlessUISystem/StylingGuide.txt` (rewritten in Phase 4)
- [x] Update cross-references from `NewUISystem/` paths in repo docs (remaining references are intentionally historical in migration planning docs)

### Phase 1A — Tokens
- [x] `ios-app/Muses3/UI/DesignSystem/Tokens/ColorTokens.swift`
- [x] `ios-app/Muses3/UI/DesignSystem/Tokens/TypographyTokens.swift`
- [x] `ios-app/Muses3/UI/DesignSystem/Tokens/SpacingTokens.swift`
- [x] `ios-app/Muses3/UI/DesignSystem/Tokens/RadiiTokens.swift`
- [x] `ios-app/Muses3/UI/DesignSystem/Tokens/ElevationTokens.swift`
- [x] `ios-app/Muses3/UI/DesignSystem/Tokens/MotionTokens.swift` (new)
- [x] `ios-app/Muses3/UI/DesignSystem/Tokens/DensityTokens.swift` (new)

### Phase 1B — Primitives
- [x] `ios-app/Muses3/UI/DesignSystem/Primitives/BorderlessCanvas.swift` (new)
- [x] `ios-app/Muses3/UI/DesignSystem/Primitives/ContentRail.swift` (new)
- [x] `ios-app/Muses3/UI/DesignSystem/Primitives/ActiveLine.swift` (new)
- [x] `ios-app/Muses3/UI/DesignSystem/Primitives/MetricRing.swift` (new)
- [x] `ios-app/Muses3/UI/DesignSystem/Primitives/QuietDivider.swift` (new)

### Phase 1C — Theme engine
- [x] `ios-app/Muses3/UI/ThemeEngine/ThemeProtocol.swift`
- [x] `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeColors.swift`
- [x] `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeTypography.swift`
- [x] `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeSpacing.swift`
- [x] `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeElevation.swift`
- [x] `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeMotion.swift` (new)
- [x] `ios-app/Muses3/UI/ThemeEngine/Tokens/ThemeDensity.swift` (new)
- [x] `ios-app/Muses3/UI/ThemeEngine/Themes/BorderlessLightTheme.swift` (new)
- [x] `ios-app/Muses3/UI/ThemeEngine/Themes/BorderlessDarkTheme.swift` (new)
- [x] `ios-app/Muses3/UI/ThemeEngine/ThemeManager.swift`
- [x] `ios-app/Muses3/UI/ThemeEngine/Environment+Theme.swift`

### Phase 1D — Roles
- [~] `ios-app/Muses3/UI/Roles/ViewRole.swift` (reviewed; no enum changes required in plan)
- [x] `ios-app/Muses3/UI/Roles/RoleStyleResolver.swift`
- [~] `ios-app/Muses3/UI/Roles/RoleState.swift` (plan says no changes)

### Phase 2 — Borderless components + layout
- [x] `ios-app/Muses3/UI/Components/Borderless/ContentSection.swift` (new)
- [x] `ios-app/Muses3/UI/Components/Borderless/SelectionText.swift` (new)
- [x] `ios-app/Muses3/UI/Components/Borderless/PrimaryTextAction.swift` (new)
- [x] `ios-app/Muses3/UI/Components/Borderless/SecondaryTextAction.swift` (new)
- [x] `ios-app/Muses3/UI/Components/Borderless/BorderlessStepIndicator.swift` (new)
- [x] `ios-app/Muses3/UI/Components/Borderless/BorderlessInputField.swift` (new)
- [x] `ios-app/Muses3/UI/Components/Borderless/BorderlessMetric.swift` (new)
- [x] `ios-app/Muses3/UI/Components/Borderless/BorderlessListRow.swift` (new)
- [x] `ios-app/Muses3/UI/Components/Borderless/BorderlessProfileHeader.swift` (new)
- [x] `ios-app/Muses3/UI/Components/Borderless/BorderlessCard.swift` (new)
- [x] `ios-app/Muses3/UI/Layout/Containers/ScreenContainer.swift`
- [x] `ios-app/Muses3/UI/Layout/Containers/SafeAreaActionBar.swift` (new)

### Phase 3 — View refactors
- [x] `ios-app/Muses3/Features/Authentication/Signup/Components/SignupHeader.swift`
- [x] `ios-app/Muses3/Features/Authentication/Login/LoginView.swift`
- [~] `ios-app/Muses3/Features/Authentication/Signup/SignupFlowView.swift` (router; verify no visual changes needed)
- [x] `ios-app/Muses3/Features/Authentication/Signup/Views/SignupMethod/SignupMethodView.swift`
- [x] `ios-app/Muses3/Features/Authentication/Signup/Views/Identifier/SignupIdentifierView.swift`
- [x] `ios-app/Muses3/Features/Authentication/Signup/Views/Username/SignupUsernameView.swift`
- [x] `ios-app/Muses3/Features/Authentication/Signup/Views/Password/SignupPasswordView.swift`
- [x] `ios-app/Muses3/Features/Authentication/Signup/Views/DisplayName/SignupDisplayNameView.swift`
- [x] `ios-app/Muses3/Features/Authentication/Signup/Views/Birthday/SignupBirthdayView.swift`
- [x] `ios-app/Muses3/Features/Authentication/Signup/Views/Location/SignupLocationView.swift`
- [x] `ios-app/Muses3/Features/Authentication/Signup/Views/Interests/SignupInterestsView.swift`
- [x] `ios-app/Muses3/Features/Authentication/Signup/Views/Role/SignupRoleView.swift`
- [x] `ios-app/Muses3/Features/Authentication/Signup/Views/ProfilePhoto/SignupProfilePhotoView.swift`
- [x] `ios-app/Muses3/Features/Authentication/Signup/Views/Guidelines/SignupGuidelinesView.swift`
- [x] `ios-app/Muses3/Features/Authentication/Signup/Views/VerifyIdentifier/SignupVerifyIdentifierView.swift`
- [x] `ios-app/Muses3/Features/Authentication/EmailVerification/EmailVerificationView.swift`
- [x] `ios-app/Muses3/Features/Authentication/PhoneVerification/PhoneVerificationView.swift`
- [x] `ios-app/Muses3/Features/Authentication/VerificationMethodSelection/VerificationMethodSelectionView.swift`
- [~] `ios-app/Muses3/Features/Authentication/Signup/Views/Legal/PrivacyPolicyPlaceholderView.swift`
- [~] `ios-app/Muses3/Features/Authentication/Signup/Views/Legal/TermsAndConditionsPlaceholderView.swift`
- [x] `ios-app/Muses3/Application/AppRoot/FeatureSurfacePlaceholderViews.swift`
- [~] `ios-app/Muses3/Features/Authentication/Signup/Components/FashionTagPillGlass.swift` (reviewed; thin wrapper delegates to GlassTag which owns its own styling)

### Phase 4 — BorderlessUISystem docs rewrite
- [ ] `BorderlessUISystem/DesignSystem.txt`
- [ ] `BorderlessUISystem/ThemeEngine.txt`
- [ ] `BorderlessUISystem/ViewRoleSystem.txt`
- [ ] `BorderlessUISystem/ComponentLibrary.txt`
- [ ] `BorderlessUISystem/LayoutLayer.txt`
- [ ] `BorderlessUISystem/ScreenContainer.txt`
- [ ] `BorderlessUISystem/StylingGuide.txt`

### Phase 5 — Project wiring
- [ ] `ios-app/Muses3.xcodeproj/project.pbxproj` updated with all new files
- [ ] Build target membership verified for all 22 new Swift files

### Global verification files/checkpoints
- [ ] `BorderlessDesignSystemMigrationPlan.md` execution status updated (optional but recommended)
- [ ] Search check complete: no newly introduced `Glass*` usage in migrated views
- [ ] Light mode visual pass complete
- [ ] Dark mode visual pass complete

---

## 2) Phase Completion Checklist ("phase done / not done")

### Phase 0 complete when all are true
- [x] `NewUISystem/` folder no longer exists and has been replaced by `BorderlessUISystem/`
- [x] All 7 docs are present under `BorderlessUISystem/`
- [x] All repo references to `NewUISystem/` are updated or intentionally documented

### Phase 1 complete when all are true
- [ ] Borderless token additions exist and compile
- [ ] Borderless primitives exist and compile
- [ ] Theme protocol/tokens expanded for borderless + motion + density
- [ ] `BorderlessLightTheme` and `BorderlessDarkTheme` are implemented
- [ ] Theme manager/environment defaults behave correctly
- [ ] Role mapping supports borderless behavior

### Phase 2 complete when all are true
- [ ] All 10 borderless components are implemented
- [ ] `ScreenContainer` updated to `BorderlessCanvas` model
- [ ] `SafeAreaActionBar` implemented and integrated where needed
- [ ] Components are reusable and not view-specific one-offs

### Phase 3 complete when all are true
- [ ] All listed views/components have been refactored in planned order
- [ ] Visual style is borderless while preserving layout and behavior
- [ ] No business logic / routing / flow regressions introduced
- [ ] Inline glass-era styling has been removed/replaced where required
- [ ] Critical shared pieces (`SignupHeader`, tags, inputs, actions) are consistent

### Phase 4 complete when all are true
- [ ] Each of the 7 docs in `BorderlessUISystem/` is fully rewritten for the new system
- [ ] Docs reference borderless primitives/components/tokens (not glass counterparts)
- [ ] Docs include dark mode + motion + density guidance

### Phase 5 complete when all are true
- [ ] `.pbxproj` includes all 22 new Swift files
- [ ] Project opens and builds with no missing file references
- [ ] CI/local build checks pass for iOS target(s)

### Migration complete when all are true
- [ ] Phases 0–5 are all checked complete
- [ ] Verification checklist (build/visual/functional/theme/layout) passes
- [ ] Remaining `Glass*` usage is either removed or explicitly intentional/legacy-documented
- [ ] Team signoff recorded
