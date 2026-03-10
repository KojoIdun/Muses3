//
//  SignupUsernameView.swift
//  Muses3
//
//  Created by Kojo  on 3/9/26.
//
//  Username step view for the shared signup flow.
//
//  Responsibilities:
//  - render the username input field
//  - render trailing availability indicator state
//  - render inline validation / availability message
//  - trigger async username availability checks
//  - trigger transition to password after username is accepted
//
//  Important:
//  - this view owns no business logic
//  - this view does not talk to networking directly
//  - this view only reflects presenter state and sends user actions upward
//

import SwiftUI // Needed for all SwiftUI view types, modifiers, and rendering behavior used by this screen.

struct SignupUsernameView: View { // Concrete SwiftUI screen for the username step in signup.

    @EnvironmentObject private var presenter: SignupPresenter // Observes presenter so the UI updates automatically as username state changes.
    @FocusState private var isUsernameFieldFocused: Bool // Tracks text-field focus so the keyboard and submit flow feel natural.

    var body: some View { // Root rendered view for this screen.
        VStack(alignment: .leading, spacing: 20) { // Vertical stack organizes header, field, message, and button into one readable flow.

            headerSection // Header explains what the user should do on this step.

            usernameFieldSection // Field section renders the text field, right-side indicator, and inline status message.

            Spacer(minLength: 0) // Flexible spacer pushes the continue button downward for a cleaner signup layout.

            continueButtonSection // Continue button submits the accepted username and advances the flow.
        }
        .padding(.horizontal, 24) // Horizontal padding keeps content away from screen edges and improves readability.
        .padding(.top, 24) // Top padding gives the content room below any surrounding navigation or container chrome.
        .padding(.bottom, 24) // Bottom padding prevents controls from feeling cramped at the bottom of the screen.
        .onAppear { // Runs when the screen first appears so the text field can be focused automatically.
            isUsernameFieldFocused = true // Focus the username field immediately so the user can start typing without an extra tap.
        }
    }

    // MARK: - Header

    private var headerSection: some View { // Header section groups the title and supporting instruction text.
        VStack(alignment: .leading, spacing: 8) { // Vertical stack keeps title and subtitle visually related.
            Text("Choose a username") // Primary instruction for this step.
                .font(.title2.weight(.semibold)) // Slightly prominent font emphasizes the current signup task.

            Text("This will be part of how people find you.") // Secondary guidance explains why the username matters.
                .font(.subheadline) // Smaller supporting text keeps visual hierarchy clear.
                .foregroundStyle(.secondary) // Secondary styling prevents subtitle from competing with the title.
        }
    }

    // MARK: - Username Field Section

    private var usernameFieldSection: some View { // Field section combines the text input, indicator, and inline feedback.
        VStack(alignment: .leading, spacing: 8) { // Vertical grouping keeps the field and its message tightly connected.

            HStack(spacing: 12) { // Horizontal row allows the text field and indicator area to live in one shared visual container.

                TextField("Username", text: usernameBinding) // Username entry point binds through presenter sanitization logic on every edit.
                    .textInputAutocapitalization(.never) // Usernames should remain lowercase and predictable rather than auto-capitalized by the keyboard.
                    .autocorrectionDisabled(true) // Autocorrect should never alter usernames because it can create invalid or surprising values.
                    .keyboardType(.asciiCapable) // ASCII-capable keyboard reduces the chance of unsupported characters entering the field.
                    .submitLabel(.done) // The keyboard action should communicate that this step can be completed from the field.
                    .focused($isUsernameFieldFocused) // Focus binding keeps keyboard behavior coordinated with this screen lifecycle.
                    .onSubmit { // Triggered when the user presses the keyboard submit action.
                        Task { // Async task is required because the presenter submit action performs async work.
                            await presenter.submitUsername() // Ask the presenter to validate/check/finalize the username step safely.
                        }
                    }

                trailingIndicatorView // Right-side indicator reflects idle / checking / available / invalid / unavailable state.
            }
            .padding(.horizontal, 14) // Inner horizontal padding gives the field row comfortable touch and visual spacing.
            .padding(.vertical, 14) // Inner vertical padding creates a larger tap target and cleaner field appearance.
            .background(fieldBackground) // Shared background keeps the row visually grouped as one field container.
            .overlay(fieldBorder) // Border changes subtly with validation state and separates the field from the page background.
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous)) // Rounded shape gives the signup field a softer modern appearance.

            if let usernameMessage = presenter.usernameMessage { // Only show inline text when the presenter has actionable feedback for the user.
                Text(usernameMessage) // Inline validation or availability message comes directly from presenter state.
                    .font(.footnote) // Smaller text keeps the message subordinate to the field itself.
                    .foregroundStyle(messageColor) // Message color reflects whether the current field state is warning/error versus neutral.
                    .transition(.opacity) // Smooth fade prevents the inline message from appearing too abruptly.
            }
        }
        .animation(.easeInOut(duration: 0.18), value: presenter.usernameMessage) // Smooths message appearance/disappearance as field state changes.
        .animation(.easeInOut(duration: 0.18), value: usernameStatusKey) // Smooths indicator/border transitions when availability state changes.
    }

    // MARK: - Continue Button

    private var continueButtonSection: some View { // Continue button section isolates submit behavior and button styling.
        Button { // Primary action button advances signup only after username is accepted.
            Task { // Async task is required because username submit/check logic is async.
                await presenter.submitUsername() // Ask the presenter to finalize the username step and move to password if valid.
            }
        } label: { // Button label describes the action clearly.
            HStack { // Horizontal stack lets the label center cleanly and leaves room for a loading spinner if needed later.
                Spacer() // Leading spacer centers the text within the button width.
                Text("Continue") // Primary call-to-action for this step.
                    .font(.headline) // Slightly stronger text weight gives the primary action visual priority.
                Spacer() // Trailing spacer completes centered layout.
            }
            .padding(.vertical, 16) // Vertical padding creates a comfortable touch target and more prominent button shape.
        }
        .buttonStyle(.plain) // Plain style lets custom background and disabled-state visuals render exactly as designed.
        .foregroundStyle(.white) // White text contrasts clearly against the filled button background.
        .background(buttonBackground) // Background reflects whether the button is active or disabled.
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous)) // Rounded corners match the rest of the signup UI language.
        .disabled(presenter.canContinueFromUsername == false) // Button must stay disabled until the presenter confirms the username is available.
        .opacity(presenter.canContinueFromUsername ? 1.0 : 0.6) // Visual dimming helps communicate disabled state clearly.
    }

    // MARK: - Binding

    private var usernameBinding: Binding<String> { // Custom binding ensures every keystroke flows through presenter sanitization and state clearing logic.
        Binding( // Explicit binding lets the view coordinate live updates with async username checks.
            get: { // Read current presenter-owned field value for display.
                presenter.usernameInput // Presenter remains the single source of truth for username text.
            },
            set: { newValue in // Every typed or pasted character flows through this setter.
                presenter.updateUsernameInput(newValue) // Presenter sanitizes input, clears stale messages, and updates local validation state immediately.

                Task { // Async task is required because availability checking is an async presenter action.
                    await presenter.checkUsernameAvailability() // Re-check availability whenever the locally valid username changes.
                }
            }
        )
    }

    // MARK: - Styling Helpers

    private var trailingIndicatorView: some View { // Right-side indicator area reflects the current username availability status.
        Group { // Group allows switching over state while still returning a single view type.
            switch presenter.usernameStatus { // Presenter status is the single source of truth for indicator rendering.
            case .idle: // Neutral state should not distract the user with unnecessary feedback.
                Color.clear // Invisible placeholder preserves consistent row layout without showing any icon.
                    .frame(width: 20, height: 20) // Fixed size keeps field text from shifting as state changes.

            case .checking: // Loading state should show visible server-check progress.
                ProgressView() // Spinner communicates that the server is currently checking username availability.
                    .controlSize(.small) // Small control fits neatly in the field indicator area without overpowering the input.
                    .frame(width: 20, height: 20) // Fixed size prevents layout jumping when switching between states.

            case .available: // Success state should show a positive availability indicator.
                Circle() // Simple dot keeps the success indicator compact and easy to read.
                    .fill(Color.green) // Green communicates success and availability in a familiar visual language.
                    .frame(width: 12, height: 12) // Slightly smaller success indicator feels cleaner than a large decorative icon.
                    .frame(width: 20, height: 20) // Outer frame keeps indicator alignment consistent with other state views.

            case .invalid: // Invalid local state should show the error indicator.
                Image(systemName: "xmark.circle.fill") // Familiar filled x icon communicates an issue clearly and compactly.
                    .font(.system(size: 16, weight: .semibold)) // Moderate icon size fits the field without overwhelming it.
                    .foregroundStyle(.red) // Red communicates validation failure clearly.
                    .frame(width: 20, height: 20) // Fixed size keeps layout stable across state changes.

            case .unavailable: // Server-declared taken username should also show the error indicator.
                Image(systemName: "xmark.circle.fill") // Same error icon keeps invalid and unavailable states visually consistent.
                    .font(.system(size: 16, weight: .semibold)) // Moderate icon size fits the field neatly.
                    .foregroundStyle(.red) // Red communicates failure / taken-state clearly.
                    .frame(width: 20, height: 20) // Fixed size prevents layout shifting.
            }
        }
    }

    private var fieldBackground: some View { // Background styling is centralized so the field stays visually consistent.
        RoundedRectangle(cornerRadius: 14, style: .continuous) // Rounded rectangle provides the field container shape.
            .fill(Color(.secondarySystemBackground)) // Secondary system background adapts cleanly across light and dark appearance modes.
    }

    private var fieldBorder: some View { // Border styling reflects the current username status for subtle extra feedback.
        RoundedRectangle(cornerRadius: 14, style: .continuous) // Border must match the exact field shape to avoid visual mismatch.
            .stroke(borderColor, lineWidth: 1) // Dynamic border color reinforces the current field state without dominating the layout.
    }

    private var borderColor: Color { // Dynamic border color lets the field reflect success/loading/error states more clearly.
        switch presenter.usernameStatus { // Status-driven styling keeps the field aligned with the presenter single source of truth.
        case .idle: return Color(.separator) // Neutral separator color suits the untouched / locally valid pre-check state.
        case .checking: return Color(.separator) // Neutral border during loading avoids over-signaling before results return.
        case .available: return .green // Green border reinforces successful availability.
        case .invalid: return .red // Red border reinforces local validation failure.
        case .unavailable: return .red // Red border reinforces server-declared taken-state.
        }
    }

    private var messageColor: Color { // Inline message color stays aligned with the current field feedback state.
        switch presenter.usernameStatus { // State-driven message color keeps rendering predictable.
        case .invalid: return .red // Local validation messages should appear as clear corrective feedback.
        case .unavailable: return .red // Taken username messages should appear as clear corrective feedback.
        case .idle, .checking, .available: return .secondary // Fallback should remain subdued when no real error message is expected.
        }
    }

    private var buttonBackground: some View { // Dynamic button background makes enabled vs disabled state obvious.
        RoundedRectangle(cornerRadius: 14, style: .continuous) // Button background shape should match the clip shape exactly.
            .fill(presenter.canContinueFromUsername ? Color.black : Color.gray) // Dark fill for active button, muted gray for disabled button.
    }

    private var usernameStatusKey: String { // Lightweight derived key helps animate state changes cleanly without exposing whole enum internals to the view.
        switch presenter.usernameStatus { // Convert enum state into a stable comparable animation key.
        case .idle: return "idle" // Neutral state key.
        case .checking: return "checking" // Loading state key.
        case .available: return "available" // Success state key.
        case .invalid: return "invalid" // Local invalid state key.
        case .unavailable: return "unavailable" // Server unavailable state key.
        }
    }
}
