# Signup draft recovery and cleanup

Signup drafts have their own lifecycle. The 15-minute signed-in foreground threshold remains independent. A verification code lasts 10 minutes and a signup draft starts with a 24-hour deadline.

## Confirmed baseline

- [x] Signup stores accepted progress in the database, including the transition to Guidelines.
- [x] Signup start returns separate draft and verification deadlines.
- [x] Source review identified the resend handler copying the code deadline into the draft deadline.

## Implementation

- [x] Keep the existing resend JSON field for compatibility and name it `verificationExpiresAt` in Swift. Update only the challenge deadline on resend.
- [x] Enforce the draft deadline independently of the username reservation.
- [x] Use one server lifecycle and authorization contract for resume, continuation, finalization, and media.
- [x] Restore the last server-confirmed step on foreground or launch using a dedicated Keychain credential.
- [x] Return drafts the resume endpoint reports as expired, cancelled, or missing to Landing. Keep progress during a temporary failure.
- [x] Send completed drafts to sign-in after a lost completion response.
- [x] Schedule bounded database cleanup. Preserve completed account data and retry cleanup of abandoned media.

Pre-draft inputs remain in memory. Once a draft exists, the server owns saved progress. Password input, verification codes, and unsubmitted consent stay out of persisted client recovery state.

## Runtime policy

- Drafts created by the updated client use a fixed 24-hour deadline and a dedicated credential. The server stores its digest. Deploy the server migration for `signup_draft_uploads` with the code.
- The cleanup task runs hourly outside the test environment, with up to 100 draft records and 100 upload records per pass. Completed drafts have a 24-hour sign-in recovery window starting at completion. Retryable failures stay active until the original draft deadline.
- The upload registry tracks new presigns and known attached keys from older drafts. It retains eligible keys after draft deletion for retry and checks for a committed user reference before deleting bytes. Older untracked uploads without an attached key require a separate storage inventory.
- Draft requests require credentials by default. If rollout needs a temporary bridge for older builds, `SIGNUP_ALLOW_LEGACY_DRAFT_REQUESTS=true` allows credential-less requests only for legacy drafts. Updated clients mark new drafts as credential-capable. Resume always requires the credential. Remove the bridge after the rollout.

## Release checks

- [x] Verify the updated Swift DTO still decodes the existing resend payload.
- [ ] Verify on an iOS simulator or device that a resent code can expire while Guidelines remains open.
- [ ] Exercise foreground and relaunch with an active draft, expired draft, offline response, and unavailable Keychain.
- [ ] Confirm a lost completion response leads to sign-in with exactly one account.
- [ ] Exercise cleanup against active, expired, cancelled, and completed drafts, including concurrent finalization.
- [ ] Verify the deployed scheduler runs and preserves account-owned uploads.
