# Signup draft recovery and cleanup

Signup drafts have their own lifecycle. The 15-minute signed-in foreground threshold remains independent. A verification code lasts 10 minutes and a signup draft starts with a 24-hour deadline.

## Confirmed baseline

- [x] Signup stores accepted progress in the database, including the transition to Guidelines.
- [x] Signup start returns separate draft and verification deadlines.
- [x] Source review identified the resend handler copying the code deadline into the draft deadline.

## Implementation

- [x] Keep the existing resend JSON field for compatibility and name it `verificationExpiresAt` in Swift. Update only the challenge deadline on resend.
- [ ] Enforce the draft deadline independently of the username reservation.
- [ ] Use one server lifecycle and authorization contract for resume, continuation, finalization, and media.
- [ ] Restore the last server-confirmed step on foreground or launch using a dedicated Keychain credential.
- [ ] Return expired, cancelled, and missing drafts to Landing. Keep progress during a temporary failure.
- [ ] Send completed drafts to sign-in after a lost completion response.
- [ ] Schedule bounded database cleanup. Preserve completed account data and retry cleanup of abandoned media.

Pre-draft inputs remain in memory. Once a draft exists, the server owns saved progress. Password input, verification codes, and unsubmitted consent stay out of persisted client recovery state.

## Release checks

- [ ] Verify on an iOS simulator or device that a resent code can expire while Guidelines remains open.
- [ ] Exercise foreground and relaunch with an active draft, expired draft, offline response, and unavailable Keychain.
- [ ] Confirm a lost completion response leads to sign-in with exactly one account.
- [ ] Exercise cleanup against active, expired, cancelled, and completed drafts, including concurrent finalization.
- [ ] Verify the deployed scheduler runs and preserves account-owned uploads.
