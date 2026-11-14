---
title: "Muses — Formal Design Specification"
subtitle: "Edition 2 • Plain-language product detail and independent design review"
author: "Original vision: Kojo Idun • Analysis and proposed additions: GPT"
date: "14 November 2026"
---

# Start here

## What Muses is

- A social and creative space built around fashion.

- People come to discover work, present their own work, meet collaborators, and eventually sell or buy from creators.

- The current identity categories are Brand, Designer, Stylist, Model, Illustrator, and Writer.

- People can also join with No Role.

## What is working in the source today

- The signup and login flow has substantial implementation.

- Sessions, token renewal, verification, and logout have substantial implementation.

- Signup profile-photo upload and owner-profile loading have real code paths.

- Most feed, messaging, groups, shopping, and profile-tab experiences are still incomplete.

- No live testing was performed for this edition. “Implemented” means code was found, not that a production release was certified.

## How this edition is organized

- **Part One — The product:** a detailed explanation of features and user journeys, in short spaced statements.

- **Part Two — Filling the gaps:** specific proposed rules for cases that the current design leaves unclear.

- **Part Three — External design analysis:** alternative decisions, benefits, drawbacks, and when to reconsider them.

- **Part Four — Code scorecard:** organization, meaning/logic, and coordination, with evidence and scoring rules.

- **Part Five — Sources:** source paths and the original document appendices.

## What the labels mean

- **Source observation:** something found in the reviewed code or repository documents.

- **Documented plan:** an intention in the source documents. It may not exist in the app yet.

- **GPT input — proposal:** my suggested way to fill a gap. This is not a decision already made by Kojo.

- **GPT input — analysis:** my independent interpretation, comparison, or score. This is not an external certification.

- **Decision required:** a choice remains open. Conflicting old ideas have not been silently turned into one rule.

## Nothing has been erased

- The previous expanded edition remains available in the repository.

- The original uploaded specification remains unchanged in the PDF appendices.

- The repository’s original formal specification and brainstorm also remain unchanged.

- This edition adds detail and reorganizes presentation. It does not change application code.

## A simple example of the detail level

**User action**

- A member changes their display name and taps Save.

**Successful result**

- The server accepts the new value.

- The profile shows the accepted name.

**If the connection fails**

- The app keeps the person’s draft.

- The app does not claim the new name was saved.

**GPT input — proposed completion**

- If the server saved the change but the response was lost, reload the profile before submitting the same change again.

- This avoids confusing the user about which version is real.

# Part One — The product in detail

**Reading note**

- This part retains the earlier edition’s substantive content.

- Source observations and documented plans are separated where the evidence allows.

- Any proposed completion, suggested acceptance test, sequencing recommendation, or unsourced “should/must” requirement in this part is **GPT input — proposal**, not an approved founder instruction.

- Part Two adds more detailed proposals. Part Three compares choices. Part Four evaluates the code.

# 1. Purpose, scope, and reading guide

- Muses is a fashion-focused community intended to connect brands, designers, stylists, models, illustrators, writers, and people who follow their work.

- It combines social publishing, creator portfolios, discovery, relationships, collaborative fashion groups, and a future marketplace.

- Its central product hypothesis is that a focused creative community, with structured presentation and meaningful discovery, can help fashion work receive attention and commercial opportunity beyond a general-purpose social feed.

- This expanded specification retains the founder’s original vision while describing the additions found in Muses3.

- It is written for an investor who needs to understand the product and its actual development stage, and for a product or engineering team that needs specific behavior and boundaries.

- It is not evidence of market validation, launched functionality, audited compliance, revenue, or guaranteed performance.

## 1.1 What has been preserved

- The PDF preservation edition includes the uploaded 14-page September 2023 specification as an unchanged page appendix, including its visual material.

- It also includes the repository’s longer `Formal_App_Spec.pdf` and `App Brainstorm.pdf` as unchanged historical appendices.

- No original ideas have been deleted.

- Superseded and speculative ideas remain visible with an explicit status in the expanded specification.

- The editable companion contains the new specification; unchanged historical page layouts and images are in the PDF appendices and the previous preservation edition.

- This expansion does not change application code.

- Instructions inside historical source documents are treated as content, not as authorization to perform actions.

- Historical instructions, examples, and AI-generated implementation plans were treated as evidence of intent, not authorization to build, remove, publish, or approve anything.

## 1.2 Evidence baseline and limits

- The connected GitHub app confirmed repository `KojoIdun/Muses3`, default branch `Main/11-13-26`, at application-code commit `1c45abd5690989b63e4c4120e8bb5a831739459c`.

- Edition 2 also checked repository head `686a7b0244fb81b4d0f57d6ce8a6749a1377340e`; the only intervening changes were the first expanded specification files.

- The commit is dated 20 April 2026, despite the branch’s November name.

- A different local working-tree revision existed; review used a separate read-only export of the exact GitHub-confirmed commit.

- No working-tree edits were included or overwritten.

- The review inventoried 81 documentation sources across the root, historical data-source folders, design notes, architecture, auth, profiles, security/compliance, telemetry, tooling, and server documentation.

- It indexed 933 Swift files, including 165 zero-byte files and 232 files that are empty or comment-only.

- Review combined documentation structure/content extraction, targeted full reads, code declaration and placeholder scans, and tracing of active routes, controllers, services, views, and state transitions.

- It was not a line-by-line security certification of every file.

- No build, live deployment, payment transaction, moderation evaluation, or user test was performed for this document.

## 1.3 Status vocabulary

### Implemented in source
**Meaning**
- Concrete code exists in the reviewed revision; execution and release readiness are not implied.

### Partial
**Meaning**
- Some logic exists, but wiring, persistence, screens, policies, or integration remain incomplete.

### Planned
**GPT input — proposed completion / documented plan, as indicated below.**
**Meaning**
- Explicitly described in repository product/design documentation; not a delivered capability.

### Historical
**Meaning**
- Preserved earlier idea that is superseded, conflicts with newer evidence, or has no confirmed current commitment.

### Proposed completion
**Meaning**
- Additional behavior specified here to make an incomplete journey reviewable; requires founder acceptance.

### Decision required
**Meaning**
- Evidence does not establish a single approved rule.
- Alternatives are preserved rather than guessed.

- “Required” in a planned section describes the target specification, not code that already works.

- Numerical limits are identified as current code defaults, historical proposals, or proposed acceptance criteria.

- Current code is the strongest evidence of implementation; current product intent can legitimately differ from code.

# 2. Investor overview and product thesis

## 2.1 The user problem

- Fashion creators need a place to present coherent bodies of work, find collaborators and audiences with relevant tastes, and connect that attention to opportunities or sales.

- General social feeds combine unrelated topics and favor broad engagement; a creator’s portfolio, inspiration, collaborations, and products can become disconnected.

- Muses proposes a single fashion-centered environment where those activities reinforce each other.

## 2.2 The experience Muses is building

- A person joins through a verified email or phone onboarding flow, chooses a creator identity or explores without a role, selects fashion interests, and enters the application.

- Creators can eventually present showcase work, organize collections and moodboards, publish posts, discover people and styles, communicate directly, collaborate within fashion groups, and sell through profile, group, and global-store surfaces.

- A planned rating system connects eligible creative work to scores and discovery opportunities.

- The intended cycle is: discover work → visit a creator → follow or form a relationship → save, respond, collaborate, or buy → publish new work → attract relevant discovery.

- Each step depends on privacy, safety, and reliable state, rather than on engagement alone.

## 2.3 Differentiation hypotheses

- Fashion-specific identity categories and taxonomy can make discovery more relevant.

- Profiles can combine professional presentation with personal inspiration.

- Groups can support actual creative projects and releases rather than only conversation.

- Shops can reduce the distance between discovery and purchase.

- Reputation and curated placement can offer additional discovery paths beyond follower counts.

- A restrained editorial interface is intended to foreground the work.

- These are product hypotheses.

- The repository does not establish competitive advantage, defensibility, adoption, retention, merchant demand, or willingness to pay.

- Those require user research and operating evidence.

## 2.4 Commercial model and unanswered business questions

- Historical documents propose a fee on creator sales, paid cosmetic interactions such as like animations, monetizable group competitions, and possible premium post editing.

- Advertising platform scaffolds exist.

- A wallet, digital-art/NFT concept, and reseller identity appear in brainstorming.

- None establishes an implemented revenue system.

- The specification preserves these options without assuming launch commitments.

- Transaction fee rates, payment provider, platform billing treatment, seller eligibility, payouts, refunds, chargebacks, tax responsibility, shipping support, geographic availability, and unit economics are open.

- Prize pools, custody of funds, NFTs, and paid competitions require a separate product and legal decision before engineering activation.

## 2.5 Current development stage

- The reviewed repository is a pre-release implementation with meaningful authentication, session, media, owner-profile, and observability code.

- It is not a complete social network or operating marketplace.

- A working-looking shell or populated telemetry catalog is not evidence that the corresponding user feature works.

- Production readiness must be demonstrated through integrated behavior, configuration, tests, and operations.

# 3. People, identities, and permissions

## 3.1 User types

- The current client offers No Role plus Brand, Designer, Stylist, Model, Illustrator, and Writer.

- One selected account type is stored as `account_type`; Writer is the current replacement for historical Blogger terminology.

- No Role is a supported exploration path.

- Unknown server account-type strings are handled without crashing by the client’s creator-role parser.

- A creator account type expresses identity and presentation.

- It must not automatically confer staff privileges, approval to sell, identity verification, or moderation authority.

- Those are separate policy states.

- The code currently sanitizes the submitted role string but does not restrict it to the client’s finite list; server-side membership validation remains a delivery requirement.

### General member / No Role
**Intended value**
- Discover, participate, save inspiration, build a profile
**Key boundaries**
- No implied official approval, selling entitlement, or staff authority.

### Brand
**Intended value**
- Present campaigns, collections, products, and collaborators
**Key boundaries**
- Commercial and seller eligibility must be independently verified.

### Designer
**Intended value**
- Present garments, concepts, and collections
**Key boundaries**
- Ownership and attribution must be explicit.

### Stylist
**Intended value**
- Present looks and credit contributing creators
**Key boundaries**
- Reuse of other creators’ assets requires permission rules.

### Model
**Intended value**
- Present portfolio work and find teams
**Key boundaries**
- Personal location/contact exposure needs controls.

### Illustrator
**Intended value**
- Present fashion art and possible commissions
**Key boundaries**
- Digital delivery, licensing, and disputes remain to be specified.

### Writer
**Intended value**
- Present fashion narratives/editorials
**Key boundaries**
- Article format and Showcase replacement are not yet reconciled.

### Staff
**Intended value**
- Operate support, moderation, and platform controls
**Key boundaries**
- Separate authentication, permissions, evidence, and audit access.

## 3.2 Role and account-policy conflicts

- The uploaded specification alternates between one and two creator roles.

- The brainstorm mentions one main role plus two sub-roles and different account limits.

- Current onboarding stores one selected account type, while No Role copy says it may be updated later.

- Older notes say roles are permanent except through support.

- Current signup rejects a duplicate email or phone at account start, which does not establish the historical “two accounts per phone” or “unlimited accounts” behavior.

- Decision required: whether role changes are self-service, reviewed, or support-only; whether official creator status needs portfolio approval; whether multi-account switching is offered; and how many accounts may share an identifier.

- Until resolved, present one current account category and do not advertise unimplemented multi-account policy.

# 4. Information architecture and visual experience

## 4.1 Current application shell

- The implemented shell models Home Feed, Explore, Notifications, and Messages as tab destinations, with a create-post action in the bottom navigation.

- Sidebar destinations are Profile, Bookmarks, Global Shop, Leaderboards, Groups, Near You, Analytics, Settings, Account Center, and Help and Learn.

- These names establish navigation intent, not delivery of the destination.

- Most destinations render placeholders.

- Owner Profile is the substantive feature built through the shell.

- The create-post handler is currently empty.

- Earlier documents place Profile or Groups directly in the bottom bar; those layouts are preserved historically and superseded for the current code map.

- The shell supports sidebar dragging, dimming/interaction blocking, and a logout confirmation overlay.

- Child views have mechanisms to opt out of shell chrome.

- Thus the original demand that the bottom bar “always” remain visible is not an absolute rule in the current architecture.

## 4.2 Target navigation behavior

- **GPT input — proposed completion:** navigation preserves the selected destination and useful scroll state; opening a profile or post preserves a sensible return path; authentication-required deep links wait for successful authentication and then revalidate visibility.

- Logout clears account-specific navigation and cached private data.

- A stale or deleted target opens an unavailable state rather than a broken screen.

- Unsaved edits require an explicit discard/save decision.

- The current coordinator avoids resetting the navigation stack when the user already has the correct root.

- Background auth events should not eject someone from signup or login.

- An account switch must not carry the previous account’s data into the next session.

## 4.3 Visual language

- The intended direction is “high-end fashion magazine meets social media”: content-led composition, strong typography, generous whitespace, restrained separators, and subtle motion.

- The newer borderless guide replaces the older universal dark-glass/card approach.

- The system retains themes, tokens, primitives, components, layout helpers, and semantic action roles.

- Existing code still mixes legacy Glass naming/components with borderless treatments; migration is incomplete.

- Profile header/banner imagery was explicitly removed by newer profile plans.

- Avatar, name, handle, role, bio, and approved metadata carry identity.

- Borderless design does not mean invisible controls: selected tabs, focus, errors, destructive actions, and disabled states must remain understandable.

- **GPT input — proposed completion:** VoiceOver labels, meaningful reading order, Dynamic Type layouts, sufficient contrast, touch targets, reduced-motion support, accessible OTP entry, and keyboard-safe forms are release criteria.

- Do not use color, tiny metrics, or motion alone to communicate essential state.

- Fade-truncated shop titles from historical designs need an accessible full-text alternative.

# 5. Onboarding and authentication

## 5.1 Implemented signup sequence

- Signup is a server-authoritative draft flow rather than immediate creation of a permanent user.

- The client’s twelve screens are Birthday → Method → Identifier → Verify Identifier → Username → Password → Display Name → Location → Role → Interests → Profile Photo → Guidelines.

- The server provides continuation steps.

- Client and server step names are mapped rather than assumed identical.

### Birthday
**User interaction and current behavior**
- Submit date; server policy minimum age is 13
**Boundary / unfinished consideration**
- Regional eligibility and protections for younger members require launch policy.

### Method / identifier
**User interaction and current behavior**
- Choose email or phone and supply the chosen identifier
**Boundary / unfinished consideration**
- Current flow does not require both; older “both required” language is historical.

### Verify identifier
**User interaction and current behavior**
- Enter six-digit code; bounded attempts and resend timing
**Boundary / unfinished consideration**
- Actual delivery depends on configured transport/provider.

### Username
**User interaction and current behavior**
- Normalize, validate, check uniqueness, and reserve within a draft
**Boundary / unfinished consideration**
- Losing a reservation or reaching finalization with a collision must be recoverable.

### Password
**User interaction and current behavior**
- Store a hash after validation
**Boundary / unfinished consideration**
- Plain password is not a profile field or telemetry value.

### Display name
**User interaction and current behavior**
- Non-unique public display label
**Boundary / unfinished consideration**
- Sanitize and validate on both boundaries.

### Location
**User interaction and current behavior**
- Allow permission and coarse data, or skip
**Boundary / unfinished consideration**
- Denial clears optional country/region/city and still advances.

### Role
**User interaction and current behavior**
- Select No Role or one current creator category
**Boundary / unfinished consideration**
- UI selection is not an official approval workflow.

### Interests
**User interaction and current behavior**
- Client requires at least one; server caps at ten
**Boundary / unfinished consideration**
- Server currently accepts an empty list after sanitization; align minimum rules.

### Profile photo
**User interaction and current behavior**
- Upload or skip; attach a draft-bound key
**Boundary / unfinished consideration**
- Current upload/download URL lifetimes default to 15 minutes / one hour; photo maximum is configured as 10 MiB.
- Object verification and abandoned-upload cleanup are incomplete.

### Guidelines
**User interaction and current behavior**
- Explicit acceptance with version/time; promote draft to user and issue session
**Boundary / unfinished consideration**
- Legal copy, version governance, and recovery after partial success need release evidence.

- The current age check does not itself establish a complete child-safety program.

- Similarly, collecting acceptance does not establish legal adequacy of the terms.

## 5.2 Current validation defaults

- From `AuthPolicy` and step services: signup draft lifetime is 24 hours; username reservation lifetime is 10 minutes, with draft expiry extension behavior; usernames are 3–30 characters and begin with a letter; passwords are 8–32 characters with uppercase, lowercase, numeric, and symbol requirements; display names are 1–64 characters; country code is capped at three characters; coarse location fields at 80; interests at ten.

- OTP codes are six digits, resend cooldown is 30 seconds, and maximum failed attempts is five.

- These are code defaults, not an immutable commercial promise.

- Sanitization must not silently convert materially different credentials or identifiers without making the accepted value understandable.

- Password handling should preserve the intended secret; do not treat it like free-form display text.

- Server validation remains authoritative even when client controls disable invalid submission.

## 5.3 Draft lifecycle and finalization

- Drafts retain per-step data, verification state, and activity/expiry information.

- Server back-navigation reverses step-owned data instead of merely moving the UI backwards.

- Completed, cancelled, expired, or out-of-sequence drafts need explicit responses.

- Not every current step consistently checks wall-clock expiry in the same way; lifecycle enforcement needs consolidation and tests.

- Guidelines acceptance creates the committed user and marks the draft complete within a database transaction.

- Auth-session issuance occurs afterward.

- **GPT input — proposed completion:** if account creation succeeds but the response or session issuance fails, the user must recover through an existing-account/login or idempotent completion path.

- A second tap or network retry must not create two accounts.

- Audit/telemetry failure should not misreport a committed signup as uncommitted.

## 5.4 Existing-member login and verification

- The login implementation supports username, email, or phone lookup and a verification continuation where applicable.

- Pending unverified channels take priority.

- For reachable verified channels, current login logic can require renewed verification when there has been no successful verification in a 24-hour recency window, or when an explicit logout happened after the last successful verification.

- With one eligible channel it generates a challenge; with several it offers a channel choice before sending.

- These are login checks, not proof that an uninterrupted session prompts every 24 hours.

- Do not describe every login as mandatory MFA: email/phone verification and universal second-factor authentication are different features.

- The user enters credentials, sees bounded progress, and receives either a session, a verification challenge, a recoverable input error, or a network/server error.

- Email, phone, and username lookup must not turn database failures into misleading “account not found” results.

- Current login distinguishes missing accounts (404) from wrong passwords (401), and trims password whitespace; these behaviors should be reviewed for enumeration resistance and consistency with signup.

- Password reset, account recovery, identifier changes, and lost-device support are not established as complete end-to-end features in the reviewed code.

- **GPT input — proposed completion:** specify recovery proof, throttling, notification to existing trusted channels, session revocation, and support escalation before broad release.

## 5.5 Token and session lifecycle

- Current code issues short-lived JWT access tokens and rotating opaque refresh tokens, with family/reuse tracking.

- Default access-token lifetime is 15 minutes.

- Refresh-family defaults are seven-day idle and 30-day absolute lifetimes; database-session defaults are 12-hour idle and 30-day absolute lifetimes.

- Maximum concurrent sessions defaults to five.

- Configurable clock-skew allowance defaults to 120 seconds.

- The most restrictive applicable check can end a session; a 30-day family limit is not a guarantee of 30 days signed in.

- The iOS refresh service schedules renewal about two minutes before expiry, adding up to 60 seconds of jitter.

- Concurrent callers await one refresh task.

- Up to three attempts are made for transient failures, with two- and four-second delays; permanent client errors stop retrying.

- Bootstrap can attempt silent refresh when a session snapshot is missing.

- Request-level authorization recovery can retry with fresh credentials.

- Server refresh rotation uses a transaction and row locking, and JWT middleware checks session revocation.

- Current tokens use symmetric HS256 signing, not asymmetric RS256.

- A signing or field-encryption key must never be distributed as a general client capability.

- Token-family revocation scope should not be confused with revoking every device: separate session operations exist for current, selected, other, or all sessions.

## 5.6 Session management and logout

- Protected auth routes expose listing, selected-session revocation, revoke-others, revoke-all, logout, and device-token registration.

- A session listing can show permitted device metadata without exposing tokens or raw sensitive network identity.

- **GPT input — proposed completion:** settings must wire these actions into a real device/session-management screen.

- The shell’s logout confirmation prevents accidental logout.

- Client state, persisted access/refresh credentials, private caches, pending account work, and push associations need consistent cleanup.

- Offline logout requires a local security transition and a controlled later server-revocation attempt; it must not restore the previous session on next launch.

# 6. Profiles, relationships, and private information

## 6.1 Profile as a viewer-dependent projection

- Identity lives primarily on the user record; profile-specific records reference the user rather than duplicating all identity fields.

- The server assembles data according to authenticated viewer identity, relationship state, visibility, and staff permissions.

- The client must not gain owner/admin information by supplying a requested mode.

- The active endpoint is `GET /profiles/:userID/owner`.

- It validates the path ID and JWT subject and rejects another user’s owner request with 403.

- It returns identity, a resolved avatar URL, account type, bio, joined date, follower/following/friend counts, and score/progress.

- Only the owner controller is mounted today.

## 6.2 Target profile visibility matrix

### Owner
**Target presentation**
- Identity and permitted private counts/score
**Actions / limits**
- Edit identity; manage own content/preferences
**Status**
- Owner read implemented; editing partial/placeholder.

### Public visitor
**Target presentation**
- Public identity and policy-approved content
**Actions / limits**
- Follow/message/report only when allowed
**Status**
- Planned.

### Private, unapproved visitor
**Target presentation**
- Minimal identity preview
**Actions / limits**
- Request access if supported; no private content
**Status**
- Planned; exact preview fields need confirmation.

### Blocked
**GPT input — proposed completion / documented plan, as indicated below.**
**Target presentation**
- Restricted/minimal or unavailable presentation
**Actions / limits**
- No prohibited interaction or private reads
**Status**
- Planned; anti-enumeration treatment unresolved.

### Authorized admin
**Target presentation**
- Permission-filtered profile plus moderation context
**Actions / limits**
- Only scoped enforcement; audited access
**Status**
- Planned.

### Unavailable
**GPT input — proposed completion / documented plan, as indicated below.**
**Target presentation**
- Deleted, banned, suspended, or hidden presentation
**Actions / limits**
- No stale content or forbidden actions
**Status**
- Planned; public reason disclosure needs policy.

- Friend count, user score, score progress, completion/trust indicators, and internal moderation data must not leak into general public profiles under the newer profile rules.

- Older root specifications displayed score publicly; this conflict is preserved in the decision register.

- Public follower/following visibility must be explicitly reconciled with newer documents that call the metrics table owner/admin-only.

- Table privacy is not itself a final field-level API policy.

- Date of birth, private contact identifiers, precise location, credentials, raw storage keys, device/session secrets, and staff evidence must never appear accidentally in public projections.

- The owner response currently lacks some planned header fields such as a distinct identity-verification state and location display; these are not promised as implemented.

## 6.3 Owner-profile experience

- The implemented profile supports loading, loaded, refreshing, and failed states.

- Pull-to-refresh keeps existing content visible and can fall back to the previous snapshot on failure.

- Avatar expansion uses an item-bound sheet to keep the URL synchronized with presentation.

- Identity loads through a feature API client and interactor; the presenter controls selection and navigation.

- Profile metrics can fall back to a default object when no metrics row exists.

- A displayed zero therefore does not prove a real social graph or score pipeline has computed zero.

- Current `userScore` is derived from `ProfileMetrics.trustScore`; it is not the implemented accumulator described by the score design.

- The owner service does not yet consume the full planned profile visibility/projection machinery.

## 6.4 Tabs and eligibility

- Default creator tab order is Showcase, Collections, Creator Shop, Moodboard, Posts, Reposts, Likes.

- Current roleless order is Posts, Reposts, Moodboard, Likes.

- The presenter repairs an invalid selected tab on initial load.

- All tab bodies currently display placeholder descriptions.

- Profile-tab preference tables exist, but current client tabs are derived locally rather than fetched from stored preferences.

- Planned customization must retain a canonical default, validate allowed tab keys, constrain order/duplicates, and distinguish unavailable entitlement from a deliberately hidden tab.

- Legacy Groups and Links tabs remain historical; Groups now has its own destination and Links needs a deliberate product decision.

- Writer-specific Article/Blog presentation is also unresolved rather than silently replacing the coded seven-tab layout.

## 6.5 Edit Profile

- Current Edit Profile opens a placeholder.

- Target identity editing covers display name, bio, and avatar.

- The larger plan makes Edit Profile a gateway into identity, moodboard editing, and shop management; those subsystems own their internal work.

- **GPT input — proposed completion:** load current values, maintain an editable draft, validate, show changed fields, save once, render authoritative accepted values, invalidate identity caches, and restore usable state on failure.

- Cancel preserves the existing profile.

- Photo replacement uploads/validates a new asset before committing its reference; failure must not remove a valid old avatar.

- A saved identity form must not wait for commerce or moodboard implementation.

## 6.6 Relationship graph

- Follow, unfollow, friendship request/accept/remove, block, mute, report, and creator post-notification subscription are planned.

- Relationship sheets exist as entry surfaces; they do not establish a persistent relationship graph.

- Graph records need uniqueness, directional indexes, prevention of self-relations, explicit request lifecycles, and consistent counts.

- **GPT input — proposed completion:** duplicate follows converge to one relationship; reciprocal friend acceptance creates one friendship; a block prevents disallowed profile/post/message reads and writes across every surface; mute changes the requesting user’s experience without granting administrative authority.

- Privacy transitions must invalidate affected caches and search/feed projections.

- Notification subscriptions are post-focused under newer plans; old store/live subscription ideas remain deferred.

# 7. Publishing, feeds, and interactions

## 7.1 Content model

- Historical product types include general posts, showcase work, and writer articles/blogs.

- A post has stable identity, author, creation time, text and optional media, and typed fashion metadata.

- Comments are distinct content entities attached to posts.

- Reposts reference original content rather than becoming an uncontrolled copy.

- Collections group work; moodboards express inspiration and composition.

- The client has basic domain model scaffolding, but the feed service, route/controller, and many related backend objects are empty or unmounted.

- Definitions in this section are planned requirements, not claims of working publishing.

## 7.2 Creation and publication

- Target flow: open composer → select permitted type → enter text/media → tag/attribute → preview → validate → upload assets → publish → receive committed ID → display in eligible feed/profile surfaces.

- Creation must not insert a visible item until authoritative success.

- Drafts and retries need stable operation identity to prevent double publication.

- The expanded root specification proposes 280-character feed text and a primary fashion tag with up to three secondary tags.

- Older brainstorms propose up to three showcase photos.

- Those values are historical product proposals, not currently enforced publishing contracts.

- Article length, video support, media limits, edit window, and role eligibility need final approval.

- Showcase tags are important to discovery and scoring eligibility.

- Unknown taxonomy values, missing attribution, prohibited media, or inaccessible referenced objects must fail clearly.

- A selected creator role does not prove ownership of the work.

## 7.3 Feed surfaces

- Global feed is intended to aggregate eligible community work.

- A friends feed is described as chronological.

- Personalized ranking is a future dependency, not a prerequisite to prove the core publish/read experience.

- Proposed first delivery: a stable chronological feed with pagination, refresh, deduplication, privacy filtering, and deletion/takedown handling.

- Feed cards should identify author, relevant type/tag, time, follow state, media/text, and available interaction actions.

- Tapping a truncated metadata chip can reveal the full role/type/tag and secondary tags in a dismissible sheet, as the root specification proposes.

- Expandable content and comments must preserve a return path and accessible controls.

## 7.4 Interaction correctness

- Likes, comments, views, shares, bookmarks, reposts, and rating actions need separate semantics.

- A repeated tap, retry, or replay cannot create duplicate counts or rewards.

- Removing an interaction must reverse the appropriate state.

- Bookmark is private saving unless a later approved rule says otherwise.

- A comment has its own identity, author, lifecycle, and report controls.

- Three-dot menus are planned for report, block, mute, and follow/unfollow, plus owner-only edit/delete where permitted.

- Edited/deleted/private/taken-down originals must propagate to reposts, saved previews, notifications, and score eligibility.

- Counters are projections, not independent truths that clients increment permanently.

# 8. Explore, search, taxonomy, and Near You

## 8.1 Discovery scope

- Explore should help members find creators and relevant fashion work using text search, creator category, and fashion taxonomy.

- Early documentation limited Explore to Showcase; later root notes broaden it to anything except Groups.

- Current Explore interactor validates queries but returns empty arrays, and the shell still opens a placeholder.

- No functioning search backend is established.

- **GPT input — proposed completion:** make searchable entity types explicit, label results by type, apply privacy/takedown/block filters server-side, debounce queries, cancel stale requests, and preserve pagination order.

- A no-results state is distinct from unavailable network, invalid query, or backend failure.

- Search suggestions must not reveal blocked/private accounts or private contact identifiers.

## 8.2 Current fashion taxonomy

- The client contains 18 interest groups: Streetwear & Urban; Techwear & Outdoor-utility; High fashion & Luxury; Avant-garde & Conceptual; Gothic & Dark; Grunge & Alternative; Cultural; Gender Expression; Colorful & Maximalist; Minimal & Polished; Athleisure & Sport; Vintage & Nostalgia; Outspoken; Romantic & Pastoral; Preppy & Classic; Sustainable & Conscious; Formal & Dress codes; Seasonal & Event contexts.

- The exact tags are listed in the source appendix.

- Signup interests are preferences, not proof that future recommendations work.

- Post primary/secondary tags and interest selections need a versioned shared vocabulary.

- The server currently sanitizes interest strings without verifying the full taxonomy membership; client constants alone do not enforce a canonical vocabulary.

- The historical prohibition on politics conflicts with the current “Political Fashion” and “Revolutionary” taxonomy tags.

- Moderation must distinguish fashion expression from prohibited behavior through an explicit approved policy rather than an accidental keyword rule.

## 8.3 Search contexts and location

- Group search is intended to live inside Groups; stores, settings, and future contexts may use shared search mechanics with domain-specific authorization and filters.

- Do not assume that one universal engine or Elasticsearch is necessary before search has real product requirements.

- Near You exists as a destination and empty backend scaffolding.

- Signup currently collects optional coarse country/region/city, not a complete nearby-discovery service.

- Decision required: what nearby means, location granularity, whether location is displayed, who can discover whom, and protections for young/vulnerable users.

- **GPT input — proposed completion:** consent, a useful non-location fallback, no precise real-time tracking, and removal from nearby results when permission or discoverability is withdrawn.

# 9. Moodboards and collections

- Moodboards are a preserved core creative idea: a profile canvas combining images, GIFs, text, emojis, and possibly stickers, with background color and arrangement.

- Historical editor behavior includes scale, rotate, layer, move, delete, and zoom.

- The later profile plan adds drafts, autosave, offline editing, and entry through Edit Profile.

- Current moodboard backend models/services/migrations remain scaffolding.

- **GPT input — proposed completion:** distinguish draft from published revision; store typed asset references and normalized positions; retain attribution/licensing; show upload/progress/error states; limit canvas/asset complexity; support preview on multiple screen sizes; and publish atomically.

- Loss of connectivity must not turn an unsaved draft into a claimed published board.

- Reopening or editing on another device needs version conflict handling rather than silent overwrite.

- Collections are separately organized bodies of work, not interchangeable with a moodboard.

- Ownership, public/private availability, content reuse, removal behavior, maximum sizes, and ranking eligibility need explicit contracts.

- Stylist compositions using other creators’ clothing assets are preserved as a future concept and need permissions and attribution before implementation.

# 10. Messaging, notifications, and presence

## 10.1 Direct messaging

- Target messaging is direct conversation, with potential categories for known contacts, message requests, and commerce conversations.

- Newer profile plans constrain messaging to DMs; group chat is historical/deferred.

- Sending, thread persistence, membership checks, read state, attachments, and real-time delivery are not delivered by the current empty messaging module.

- **GPT input — proposed completion:** derive sender from the authenticated session; authorize thread membership on every read/write; separate pending requests from accepted conversations; enforce block/age/privacy policy; use stable client message IDs for retries; distinguish queued, sending, sent, failed, and read states where supported.

- A transport acknowledgment is not proof that the recipient read a message.

- The brainstorm requests end-to-end encryption and malware/link protection.

- No complete E2EE protocol or key lifecycle is evidenced.

- Server TLS or field encryption is not E2EE.

- Admin app-view access to threads and server-side message inspection conflict with unrestricted E2EE promises.

- Decision required: encryption architecture, user reporting evidence, staff access model, device backup/recovery, and achievable abuse detection before any confidentiality claim.

## 10.2 Commerce handoff

- After a successful purchase, the historical specification proposes a button to contact the creator in a transaction-related DM.

- The conversation should reference the order without exposing payment secrets or granting unrelated profile access.

- A dispute may need a separate support channel when direct messaging is blocked.

- Purchase completion must be verified server-side; a client screen alone is not proof of payment.

## 10.3 Notifications

- Planned notifications include likes, comments/mentions, relationship activity, direct messages, subscribed creators’ posts, group activity/tasks/drops, and order events where those products are enabled.

- Current device-token registration and retry code are foundations; the main notification screen/service and several delivery workers remain placeholders.

- **GPT input — proposed completion:** store an in-app notification independently of push delivery; scope recipients; deduplicate repeated business events; honor preferences; redact lock-screen content; update unread state consistently; handle invalid device tokens; and revalidate target visibility when a notification is opened.

- Push delivery, provider acceptance, device display, and user open are different outcomes.

- Online/away/offline presence and manual overrides are historical ideas.

- No complete presence service exists.

- Privacy defaults and stale-presence behavior must be decided before launch.

# 11. Fashion groups, tasks, and competitions

## 11.1 Purpose and surfaces

- Groups are intended as fashion organizations or creative factions that coordinate work, publish a community board, manage dated tasks, and potentially release shoppable seasonal catalogues.

- A group has identity, ownership, membership/followers, permissions, content, and status.

- The brainstorm explicitly suggests waiting until community density makes groups useful.

- Current group code is mostly empty scaffolding.

- Group discovery is separate from general Explore in the newer root specification.

- Membership and following are different: a follower may view permitted public drops/board content; a member participates in the organization.

- A private group requires approval under historical plans.

- Exact public/private behavior remains to be confirmed.

## 11.2 Group roles

### Follower
**Documented intent**
- View permitted drops/board; receive configured notifications
**Important unresolved boundary**
- Cannot automatically see member list/internal score or management.

### Member / associate
**Documented intent**
- Participate with assigned custom group role
**Important unresolved boundary**
- Posting, task visibility, and member eligibility require a final matrix.

### Admin
**Documented intent**
- Manage membership and accept/reject requests
**Important unresolved boundary**
- Historical caps conflict: two versus three admins.

### Shop admin
**Documented intent**
- Manage group-shop items
**Important unresolved boundary**
- Does not imply general membership or financial authority.

### Co-owner
**Documented intent**
- Higher organization responsibility
**Important unresolved boundary**
- Transfer, removal, and dispute powers require definition.

### Owner
**Documented intent**
- Ultimate organization stewardship
**Important unresolved boundary**
- Ownership transfer, deletion, and abandoned-group recovery need policy.

- The longer root spec proposes 20 members with unlimited followers; the brainstorm proposes 30 associates.

- These are unresolved limits, not implemented guarantees.

- Custom task/creative titles should not become arbitrary permission grants.

## 11.3 Tasks and boards

- Target tasks include title, description, due date/time, assignment, status, and creator/updater identity.

- Group tasks can represent clothing drops, shoots, writing deadlines, or other releases.

- **GPT input — proposed completion:** permission-checked assignment, due-date timezone clarity, completion/reopen history, notification controls, and safe handling of removed assignees.

- Board content has the same publication, media, takedown, and privacy controls as general content.

## 11.4 Competitions

- Historical competitions compare groups’ submitted fashion work across rating categories.

- Some notes propose a contributed prize pool and winner-takes-all outcome.

- No competition engine, payout mechanism, fairness system, or dispute process is implemented.

- Proposed completion before activation: contest definition, eligibility, entry and voting windows, category weights, anti-collusion measures, ties, withdrawal, moderation, recounts, appeals, and score finalization.

- Financial competitions additionally require approved jurisdiction/age rules, provider acceptance, custody/payout design, cancellation/refund policy, and clear liability.

- Preserve the idea; do not market it as available or make a prize-pool service a dependency of the core community.

# 12. Scores, credits, reputation, and leaderboards

## 12.1 Keep distinct concepts distinct

- Historical documents mix User Score, Group Score, trust, social credits, leaderboard rank, and store placement.

- These must be separate concepts.

- A score measures an approved set of content ratings; trust is a safety signal; rank is position within a defined population/window; credits are a potential rewards balance; store placement is a commercial/discovery decision.

- The current owner UI reads a trust-score field into its user-score display, which requires product/schema reconciliation.

## 12.2 Documented score-system proposal

- `server/OnUserScoreSystem.md` proposes six rating categories, one active rating per post/rater, editable revisions, per-post aggregates, and per-user projections.

- The source of truth is individual active ratings on eligible official posts.

- Derived values can be rebuilt; dirty-post and dirty-creator markers trigger recomputation, with reconciliation repairing drift.

- Example: rater A gives 42 and rater B gives 30, yielding 72.

- If A changes 42 to 31, the result becomes 61, not 103.

- Replayed submissions must not inflate the score.

- Proposed correctness requirements include unique post/rater keys, authenticated raters, revision conflict checks, atomic rating/dirty-marker writes, and protection from losing updates while workers clear markers.

- The document’s SQL/pseudocode is illustrative and includes MySQL syntax; it is not a production PostgreSQL migration or implemented scoring service.

- Deletion, moderation, role changes, self-rating, collusion, fraudulent accounts, rating withdrawal, and re-eligibility must have explicit recomputation rules.

- Category names/ranges and weights are not finalized.

- Older brainstorms mention ten rating categories and 0.001 contributions from likes/comments; preserve those as alternatives, not simultaneously active formulas.

## 12.3 Credits and incentives

- The brainstorm proposes one credit per five qualifying interactions and a 500-credit starter reward threshold.

- It explicitly recognizes that repeated interaction clicks must not earn repeated credit.

- This is not an implemented wallet or redeemable promise.

- Rewards need a defined ledger, eligibility, abuse resistance, reversals, expiration, redemption economics, and separation from cash balances.

- The product should reward useful participation without incentivizing spam or manipulating creative ratings.

## 12.4 Leaderboards and store selection

- The root spec proposes separate user/group leaderboards with Top 10, 100, 1,000, and 10,000 views.

- The brainstorm adds tiers SSS, SS, S, A, B, C to make discovery achievable beyond one global top list.

- Exact populations, time windows, score thresholds, ties, exposure rotation, and newcomer treatment remain open.

- The older global-shop rule features top N creators with at least ten distinct items; the later tier idea modifies the ranking concept.

- These are planned selection policies, not coded entitlements.

- Newer profile privacy rules hide score from public profiles, creating a decision about what public leaderboards may reveal.

- Ranking must not silently disclose private trust or moderation values.

# 13. Commerce and commercial trust

## 13.1 Commerce surfaces

- Repository READMEs describe one commerce domain with Profile Store, Group Store, Global Store, and Shopping Bag, sharing pricing, checkout, policies, and domain models.

- Older CreatorShop/GlobalCreatorStore/Purchases paths coexist with newer scaffolds.

- These folders express architectural intent; no integrated checkout/store backend is established.

- Profile Store is an owner-managed presentation of eligible products.

- Group Store supports approved organization drops/catalogues.

- Global Store curates/discovers eligible merchants or products.

- Shopping Bag consolidates intended purchases; the current sidebar does not yet include a wired bag destination.

- Avoid separate payment implementations for each surface.

## 13.2 Catalog and seller policy

- Historical product fields include image, title, price, category/type, and creator.

- Physical categories include Tops, Bottoms, Shoes, and Accessories such as hats, scarves, jewelry, and shades.

- Future catalog requirements include currency, availability, inventory, variants, media order/cover, fulfillment type, seller identity, publication state, and change history.

- These additions are proposed completion, not existing contracts.

- Earlier documents restrict shops to approved official brands; later plans contemplate broader creator categories and commissions.

- Role selection alone cannot decide merchant approval.

- Seller checks, authenticity/counterfeit rules, IP complaints, forbidden goods, fulfillment obligations, and suspension/appeal need a written policy.

## 13.3 Purchase lifecycle

- **GPT input — proposed completion:** product → bag → authoritative price/inventory check → shipping/tax quote where applicable → payment authorization/capture via selected provider → committed order → confirmation → optional DM handoff → fulfillment → completion/refund/dispute.

- Never calculate trusted totals solely on the device.

- Record a purchase-time snapshot so later listing edits do not rewrite what was bought.

- Repeated payment callbacks must be idempotent.

- Out-of-stock after browsing must show a recoverable state.

- Failed or pending payment must not produce a paid order.

- A cancelled order must release appropriate inventory.

- Partial fulfillment, shipping updates, refund policy, seller cancellation, chargebacks, and multi-seller checkout all require approved contracts.

## 13.4 Digital goods and the platform’s own store

- Illustration/design commissions are preserved future goods.

- Delivery evidence, usage license, revisions, acceptance, and refund rules differ from physical clothing.

- NFTs were brainstormed, not adopted.

- The platform’s own cosmetic store is distinct from merchant clothing sales and may have different billing requirements.

- Historic 99-cent animation pricing is a concept, not approved pricing.

## 13.5 Wallet and disputes

- A wallet is mentioned in brainstorming, but there is no demonstrated financial ledger or custody design.

- Do not display a spendable balance until a provider-backed accounting model is chosen.

- Disputes cover non-delivery, counterfeit/copying allegations, and other conflicts that cannot be solved by blocking.

- A case needs order/content references, evidence, status, restricted access, a response process, resolution, and appeal.

- A support/admin roadmap is not proof that disputes can currently be handled.

# 14. Settings, Account Center, Help, and advertising

- Settings should eventually expose notification preferences, privacy/discoverability, sensitive-content choices consistent with policy, accessibility/theme preferences where supported, analytics choices, devices/sessions, blocked/muted accounts, and support/recovery.

- Account Center is intended for account lifecycle and potentially account switching.

- Help and Learn can explain roles, guidelines, platform mechanics, and support routes.

- Search within settings is an older documented idea.

- Current Settings interactor returns a default state; notification, analytics opt-out, and privacy updates are no-ops.

- The shell opens a settings placeholder.

- A toggle that changes only UI state must never be described as a persisted privacy choice.

- Analytics opt-out must be implemented with clear distinctions between optional product analytics and necessary security/operational records.

- AdvertisingPlatform contains empty structure for campaign management, sponsored inventory, targeting, ranking, billing, delivery, review, and safety/fraud.

- It is a future option.

- Before activation, define ad labeling, advertiser approval, targeting consent, age/location constraints, frequency caps, budgets, fraud measurement, and moderation.

- Do not build an auction/billing platform before the community and creator value are demonstrated.

# 15. Trust, safety, privacy, and account lifecycle

## 15.1 Community standards

- Original notes prohibit pornography, profanity, trolling, and broad categories of disruptive material, and express an ambition for a clean fashion community.

- They propose AI screening and immediate enforcement.

- These are historical ambitions rather than a deployed moderation capability.

- Fashion context creates hard cases: editorial imagery, cultural expression, swimwear, body diversity, artistic work, text quoting, and political fashion need explicit policy distinctions and an appeal route.

- **GPT input — proposed completion:** publish clear prohibitions and context rules; prevent threats, harassment, hate, sexual exploitation, scams, malicious links, spam, and prohibited commercial content; provide report/block/mute controls; keep evidence and reasons; support proportionate reversible restrictions; and offer review/appeal.

- Automated classifiers should assist triage with quality evaluation rather than become an unsupported promise of perfect instantaneous bans.

## 15.2 Moderation state and cross-surface enforcement

- The moderation module has an audit-recording helper; report/restriction DTOs, controller, and routes are empty.

- A complete system needs report submission, case queues, reason/evidence records, content and account restrictions, expiry, notifications, review, and appeal.

- Newer profile plans propose account status, banned/hidden flags, moderation status, reason, and restriction expiry; these must converge to a single interpretable lifecycle rather than contradictory flags.

- A restricted user must be prevented from the relevant server writes even if the old UI still shows controls.

- Removed media/content must leave feeds, search, profile tabs, notifications, reposts, shop placements, and caches consistently.

- Bans should enforce session policy; ending the UI session alone is insufficient.

## 15.3 Privacy and sensitive data

- Current users may retain raw email/phone/coarse-location fields alongside encrypted columns.

- This is not proof that all PII is encrypted end-to-end or that plaintext copies have been retired.

- Public APIs should return only needed fields; privileged display of contact information needs a lawful/product purpose.

- Do not follow historical suggestions to distribute a server decryption key to the client.

- Date of birth, contact identifiers, location, private relationships, messages, device metadata, audit trails, and uploads need data classification and explicit access/retention rules.

- Hashing IP/user-agent values reduces direct readability but does not automatically make them anonymous or exempt from privacy obligations.

- **GPT input — proposed completion:** data minimization; consent/notice; access/export/deletion handling; processor inventory; secure backups; retention schedules and legal holds; account deletion effects on shared content/orders/messages; and deletion propagation to caches/media/derived analytics where required.

- Shipping addresses belong to an approved commerce flow, not default public profile identity.

## 15.4 Security foundations and release gaps

- Implemented foundations include password hashing, JWT/session logic, refresh-family tracking, owner checks, RBAC primitives, security headers, request correlation, field-encryption utilities, and rate-limit implementations.

- Auth limiting is disabled by default unless configured.

- Redis limiting now uses concrete native transport/script code, superseding older notes that it was only an in-memory fallback.

- Release-critical gaps include enforcing an intentional production limiting policy, trusted-proxy configuration, safe secret/key rotation, database transport/credentials, upload authorization and content validation, and blocking development storage behavior in production.

- Missing AWS credentials currently select LocalStorageService independent of environment, while dev routes check provider type only.

- Explicit production gates must replace “dev only” comments as the safety boundary.

- Runtime photo uploads are tracked in the reviewed repository and need an approved data-hygiene response.

- SOC 2, ISO 27001, and GDPR appear as goals/audit topics.

- No certification or legal compliance conclusion is established.

- Engineering tests and internal checklists are evidence inputs, not certifications.

# 16. Internal administration and operations

- The proposed admin platform serves Viewer, Moderator, Support Admin, Ops Admin, and Super Admin roles.

- It includes overview, real-time analytics, population/subpopulation analysis, moderation queues, users, campaigns, feed control, app-view overlays, audit trail, and incidents.

- Existing telemetry/operations/compliance services are useful foundations; the proposed `/admin/*` platform is not fully mounted or delivered.

- Permission examples include analytics read, app-view read, content removal, ban/suspend, soft/hard delete, campaign create/send, force-push, audit read, and permission administration.

- The server must enforce these independently of hidden UI controls.

- The design calls for staff SSO/MFA, step-up for risky actions, reason codes, idempotency, immutable evidence, and dual approval for irreversible/high-impact operations.

- These are target controls, not confirmed deployed staff identity systems.

- Admin app-view should show a normal entity plus permission-filtered moderation context.

- It must not become unrestricted browsing of private messages or PII.

- Sensitive access needs purpose and audit.

- Analytics examples in the admin document use illustrative numbers; they are not Muses traction.

- Campaign flow is draft → preview → audience selection → schedule/send → delivery observation or cancellation, respecting preferences, exclusion rules, caps, and timezone.

- Feed force-push is explicitly a one-time move to the top, not a sticky pin; ordinary ranking resumes.

- Deleted/private-ineligible/taken-down content must remain ineligible.

- The proposal includes per-post cooldown and elevated approval thresholds, not permission to bypass safety.

- The admin proposal’s freshness and latency SLOs are targets requiring measurement.

- Incident/deployment records, alerting destinations, retention, and health endpoints exist in source, but operational staffing, recovery exercises, and production service levels were not verified.

# 17. Technical architecture and data ownership

## 17.1 Client and server responsibilities

- The SwiftUI client composes feature views using presenters/interactors/routers, feature assemblies, a dependency container, shared session/navigation, networking extensions and typed DTOs, Keychain-backed credentials, theme/layout components, and PlatformCore services.

- Feature code may exist without the shell using it.

- Shared BasePresenter is adopted widely; some interactors do not follow all plan conventions.

- A reusable class is not a feature completion criterion.

- The Vapor server configures PostgreSQL through Fluent, migrations, middleware, service bindings, storage, and mounted route collections.

- Current public registration includes auth, media, telemetry, system, and health, plus starter index/hello routes.

- Auth has its own protected session subset.

- Top-level authenticated registration mounts operations, compliance, and profiles.

- The database is PostgreSQL in code, despite MySQL references in historical notes.

- A protected request flows through configured middleware to authentication/authorization and the controller, then a service and database/storage operation, response mapping, and client state update.

- Individual controllers may impose additional scope/ownership checks.

- “Public registration” alone does not prove every endpoint inside a collection is anonymously readable; endpoint-level guards must be examined.

## 17.2 Data ownership map

### Identity
**Current evidence**
- User, signup drafts/challenges, reservations
**Target ownership**
- Auth owns credentials/verified identifiers; profile projects public identity.

### Sessions
**Current evidence**
- Sessions, refresh families, session audits, device tokens
**Target ownership**
- Auth/session services own issuance, rotation, and revocation.

### Profiles
**Current evidence**
- Profile, metrics, tab preference migrations/models
**Target ownership**
- Profile owns visibility/preferences; metrics derive from authoritative domains.

### Relationships
**Current evidence**
- Mostly planned/placeholder
**Target ownership**
- Directional follows/blocks/mutes, reciprocal friendships, pending requests.

### Content
**Current evidence**
- Client basic models; backend feed/social scaffolding
**Target ownership**
- Posts/comments/ratings own truth; feeds/profile tabs are filtered reads.

### Media
**Current evidence**
- StorageService, S3/local implementations, draft photo keys
**Target ownership**
- Media owns asset validation/lifecycle; callers own attachment permissions.

### Commerce
**Current evidence**
- Surface/domain scaffolds
**Target ownership**
- Catalog/order/payment snapshots and ledgers under one commercial domain.

### Telemetry/operations
**Current evidence**
- Streams, attempts, traces, errors, audits, incidents/deployments
**Target ownership**
- Operational evidence; not the source of truth for orders, messages, or social rights.

### Staff access
**Current evidence**
- RBAC primitives, proposed admin platform
**Target ownership**
- Distinct privileged identity and purpose-limited actions.

## 17.3 Cache and offline semantics

- ProfileOwnerService accepts an optional cache, but OwnerProfileController does not pass it.

- Current owner loading therefore does not establish an active server profile cache.

- Plans propose roughly 15-minute identity caching and background refresh for counts.

- Signed avatar URLs have expiry; cache lifetime must be shorter, and expired URLs need renewal.

- Viewer-specific private projections must never share a public cache key.

- An in-memory OfflineQueue exists, but it does not survive process termination and is not a universal durable offline workflow.

- Persistent telemetry/error outboxes are separate.

- **GPT input — proposed completion:** define offline policy per operation.

- Read cached permitted content with a stale indicator; preserve drafts; retry idempotent eligible work with bounded backoff; do not blindly queue payments, destructive admin actions, or permanent auth failures.

- Logout/account switching clears or quarantines account-bound work.

## 17.4 Observability and reliability

- Features emit cataloged telemetry through InfrastructureTelemetry/AnalyticsEngine, privacy filtering/sampling, and a persistent outbox.

- Batch delivery reaches server telemetry ingress, validation/enrichment/persistence stages, and operational reporting.

- Error classification, breadcrumbs, crash/error stores, request correlation, audit writers, and alert destinations support diagnosis.

- Telemetry should answer concrete questions: where signup fails, whether refresh recovers, why uploads fail, how long profile loading takes, whether posts/messages/orders reach completion, and whether safety enforcement succeeds.

- Security audits and business truth must not disappear through ordinary analytics sampling.

- Catalog completeness and report-generation checks do not establish user-feature correctness.

## 17.5 Client compatibility and update behavior

- The server exposes `/system/version-gate`; the client compares its version with a minimum required version and can present an update alert.

- Network failures, non-200 responses, and malformed manifests fail open so launch is not blocked by a bad manifest.

- The current App Store URL contains a placeholder app ID, and presenting an alert does not prove that unsupported-client API access is prevented.

- **GPT input — proposed completion:** configure a real store destination, test version parsing, define critical compatibility behavior on the server, and distinguish forced updates from recommendations.

## 17.6 Build and release evidence

- Existing CI includes server build/tests and substantial Python governance/telemetry checks.

- It lacks a visible iOS build/test job in the reviewed workflows.

- Push filters name `main` and `work`, not the current default branch; no Actions runs were returned for the reviewed head in the earlier check.

- Before release, demonstrate clean iOS/server builds, a fresh-database migration, DTO/route parity, configured delivery/storage, backup recovery, and the user journeys actually offered.

# 18. Detailed case-by-case behavior register

- The following is the completion contract.

- “Current” rows describe source behavior; “Target” rows are proposed acceptance criteria for planned/incomplete paths and require product acceptance.

- Every failure response should be understandable without exposing internal secrets.

- Common transition states are idle, validating, submitting, success, retryable failure, permanent rejection, cancelled, stale, and unavailable; only relevant states should appear in each UI.

## 18.1 Entry, signup, and sessions

### A01
**Trigger / condition**
- First launch, no credentials
**Expected response**
- Show landing/login/signup; do not invent a session
**Basis**
- Current architecture.

### A02
**Trigger / condition**
- Valid restorable session
**Expected response**
- Hydrate session and enter shell without duplicate root reset
**Basis**
- Current.

### A03
**Trigger / condition**
- Snapshot missing but refresh token exists
**Expected response**
- Attempt silent refresh before discarding credentials
**Basis**
- Current source.

### A04
**Trigger / condition**
- Under minimum age
**Expected response**
- Reject signup before account creation with an appropriate explanation
**Basis**
- Current minimum 13; policy expansion pending.

### A05
**Trigger / condition**
- Email method with phone payload, or inverse
**Expected response**
- Reject contradictory identifier payload
**Basis**
- Current SignupDraftService.

### A06
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Identifier already belongs to an account
**Expected response**
- Offer login/recovery path; avoid duplicate account
**Basis**
- Current conflict response; recovery UI target.

### A07
**Trigger / condition**
- Wrong OTP
**Expected response**
- Count failed attempt; preserve channel/draft context
**Basis**
- Current policy foundation.

### A08
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Expired or exhausted OTP
**Expected response**
- Require a fresh challenge; do not accept old code
**Basis**
- Target verified through integration tests.

### A09
**Trigger / condition**
- Resend before cooldown
**Expected response**
- Preserve server-authoritative countdown; no extra send
**Basis**
- Current cooldown foundation.

### A10
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Resend succeeds
**Expected response**
- Refresh challenge/timing; reject obsolete code under defined policy
**Basis**
- Target.

### A11
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Network drops after submit
**Expected response**
- Preserve input, report uncertain result, reconcile before retry
**Basis**
- Target.

### A12
**Trigger / condition**
- Username held by another draft
**Expected response**
- Show unavailability; allow another name or later retry
**Basis**
- Current reservation checks.

### A13
**Trigger / condition**
- Back to earlier signup step
**Expected response**
- Use server rollback and restore valid subsequent state
**Basis**
- Current back endpoint; regression coverage required.

### A14
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Expired/cancelled/completed draft
**Expected response**
- Stop mutation and offer appropriate restart/recovery
**Basis**
- Target consistent across all step services.

### A15
**Trigger / condition**
- Location denied or skipped
**Expected response**
- Clear optional location and continue
**Basis**
- Current.

### A16
**Trigger / condition**
- No role selected
**Expected response**
- Require explicit choice; No Role is a legitimate choice
**Basis**
- Current UI semantics.

### A17
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Arbitrary role string from modified client
**Expected response**
- Reject outside canonical enum
**Basis**
- Target; current sanitizer is insufficient.

### A18
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Zero interests
**Expected response**
- Disable client continue and reject consistently server-side
**Basis**
- Client current; server target.

### A19
**Trigger / condition**
- More than ten sanitized interests
**Expected response**
- Reject with limit explanation
**Basis**
- Current server cap.

### A20
**Trigger / condition**
- Photo skipped
**Expected response**
- Advance without fabricated asset
**Basis**
- Current.

### A21
**Trigger / condition**
- Photo key belongs to another draft
**Expected response**
- Reject attachment regardless of visible UI state
**Basis**
- Current prefix/draft validation.

### A22
**Trigger / condition**
- Terms/guidelines not accepted
**Expected response**
- Do not finalize signup
**Basis**
- Current explicit acceptance foundation.

### A23
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Duplicate finalization or lost success response
**Expected response**
- Resolve to one account and recoverable session
**Basis**
- Target idempotency/reconciliation.

### A24
**Trigger / condition**
- Background auth event during signup
**Expected response**
- Preserve unauthenticated stack when root already landing
**Basis**
- Current coordinator fix.

### A25
**Trigger / condition**
- Several requests need refresh simultaneously
**Expected response**
- Await one shared refresh result
**Basis**
- Current client gate.

### A26
**Trigger / condition**
- Refresh network/5xx failure
**Expected response**
- Bounded transient retry; no endless loop
**Basis**
- Current three attempts.

### A27
**Trigger / condition**
- Refresh permanently rejected/revoked
**Expected response**
- Stop retries and move to valid signed-out state
**Basis**
- Current intent; caller behavior requires integration proof.

### A28
**Trigger / condition**
- Previously rotated token replayed
**Expected response**
- Enforce family policy, audit reason, require recovery
**Basis**
- Current server foundation; exact device scope must be explicit.

### A29
**Trigger / condition**
- Access JWT valid but session revoked
**Expected response**
- Reject protected request
**Basis**
- Current middleware change.

### A30
**Trigger / condition**
- Logout cancelled
**Expected response**
- Keep session and current navigation
**Basis**
- Current shell behavior.

### A31
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Logout confirmed offline
**Expected response**
- Clear local access and reconcile revocation later safely
**Basis**
- Target.

### A32
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Revoke other device / all devices
**Expected response**
- Enforce exact selected scope and update UI from server truth
**Basis**
- Current API; settings UI target.

## 18.2 Profiles, privacy, and discovery

### P01
**Trigger / condition**
- Own profile loads
**Expected response**
- Render accepted identity/count/score snapshot
**Basis**
- Current owner path.

### P02
**Trigger / condition**
- Another user’s owner endpoint requested
**Expected response**
- 403; no owner DTO leak
**Basis**
- Current JWT-subject check.

### P03
**Trigger / condition**
- Invalid path identifier
**Expected response**
- 400; no raw database error
**Basis**
- Current.

### P04
**Trigger / condition**
- Initial load fails
**Expected response**
- Error state with appropriate retry option
**Basis**
- Current client.

### P05
**Trigger / condition**
- Refresh fails with existing snapshot
**Expected response**
- Keep existing content rather than blank screen
**Basis**
- Current.

### P06
**Trigger / condition**
- Avatar signing fails
**Expected response**
- Use default avatar; profile still loads
**Basis**
- Current service.

### P07
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Signed avatar URL expires
**Expected response**
- Renew permitted URL; do not persist permanent broken image
**Basis**
- Target.

### P08
**Trigger / condition**
- Roleless profile entered
**Expected response**
- Show Posts, Reposts, Moodboard, Likes
**Basis**
- Current order.

### P09
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Selected creator tab no longer allowed
**Expected response**
- Select a valid fallback, including after refresh/role change
**Basis**
- Initial load current; other transitions target.

### P10
**Trigger / condition**
- Open Edit Profile today
**Expected response**
- Placeholder only; do not imply save exists
**Basis**
- Current.

### P11
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Edit identity then cancel
**Expected response**
- Discard/confirm unsaved work; leave committed identity unchanged
**Basis**
- Target.

### P12
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Save identity succeeds
**Expected response**
- Update visible data and invalidate relevant caches
**Basis**
- Target.

### P13
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Save conflict from another device
**Expected response**
- Show fresh version and retain editable changes
**Basis**
- Target.

### P14
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Private profile, unapproved visitor
**Expected response**
- Return only approved minimal projection
**Basis**
- Planned.

### P15
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Blocked visitor or blocked target
**Expected response**
- Enforce policy across profile, content, search, and messaging
**Basis**
- Planned.

### P16
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Target becomes unavailable while open
**Expected response**
- Replace cached actionable view safely
**Basis**
- Target.

### P17
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Duplicate follow/friend acceptance
**Expected response**
- One canonical relation and correct projected counts
**Basis**
- Target.

### P18
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Search returns empty
**Expected response**
- Clearly show no results, distinct from error/offline
**Basis**
- Target; current interactor returns empty stub.

### P19
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Query changes before response
**Expected response**
- Cancel/discard stale response; avoid wrong results
**Basis**
- Target.

### P20
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Permission withdrawn for Near You
**Expected response**
- Remove location discovery eligibility without breaking app
**Basis**
- Target; feature planned.

### P21
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Account changes on device
**Expected response**
- No private data, cache, or queued operation from prior account
**Basis**
- Target.

### P22
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Public profile requests metrics
**Expected response**
- Never return private friend/score/trust/completion fields
**Basis**
- Newer planned privacy rule.

## 18.3 Content, media, and social actions

### C01
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Double tap Publish / retry
**Expected response**
- Create one committed post
**Basis**
- Target.

### C02
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Upload succeeds, publish fails
**Expected response**
- Retain retryable draft and later clean orphan media
**Basis**
- Target.

### C03
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Fake MIME type or oversized image
**Expected response**
- Verify bytes/size before final attachment
**Basis**
- Target; current declaration whitelist is not enough.

### C04
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Draft exists but caller lacks proof of ownership
**Expected response**
- Deny upload/attachment; UUID knowledge alone is not sufficient
**Basis**
- Target hardening of public draft media flow.

### C05
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Missing production storage credentials
**Expected response**
- Fail startup; dev routes remain unavailable
**Basis**
- Target; current fallback is unsafe.

### C06
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Page contains previously loaded post
**Expected response**
- Deduplicate by stable ID; preserve scroll continuity
**Basis**
- Target.

### C07
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Post deleted/private after feed fetch
**Expected response**
- Remove/restrict upon reconciliation, including repost previews
**Basis**
- Target.

### C08
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Repeated like/bookmark/repost request
**Expected response**
- Converge to intended state; no inflated count/reward
**Basis**
- Target.

### C09
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- User edits rating 42 → 31 with other rating 30
**Expected response**
- Aggregate becomes 61
**Basis**
- Documented score proposal.

### C10
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Stale rating revision
**Expected response**
- Reject stale write and return reconciliation path
**Basis**
- Documented score proposal.

### C11
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Rating worker retries
**Expected response**
- Deterministic rebuild; no double accumulation
**Basis**
- Planned.

### C12
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Post loses eligibility
**Expected response**
- Recompute post/creator totals and derived placement
**Basis**
- Target.

### C13
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Moodboard edited offline
**Expected response**
- Save local draft; do not label it published
**Basis**
- Target.

### C14
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Conflicting moodboard revisions
**Expected response**
- Preserve work and request conflict resolution
**Basis**
- Target.

### C15
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Unauthorized asset reused
**Expected response**
- Block reuse or require approved permission/attribution
**Basis**
- Target.

### C16
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Report submitted twice
**Expected response**
- Deduplicate appropriately; retain evidence and status
**Basis**
- Target.

### C17
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Content is taken down
**Expected response**
- Remove from all affected reads and reject new prohibited writes
**Basis**
- Target.

## 18.4 Messaging, groups, commerce, and staff

### X01
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Non-member requests DM thread
**Expected response**
- Deny without message body disclosure
**Basis**
- Target.

### X02
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Message send retried
**Expected response**
- One message for stable operation ID
**Basis**
- Target.

### X03
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Stranger contacts user
**Expected response**
- Apply request/privacy/age policy before inbox placement
**Basis**
- Planned.

### X04
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Recipient blocks sender
**Expected response**
- Enforce send/read policy and preserve permitted evidence
**Basis**
- Target.

### X05
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Push arrives for removed/private target
**Expected response**
- Show safe unavailable state after authorization check
**Basis**
- Target.

### X06
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Device token invalid
**Expected response**
- Retire/update token without endless sends
**Basis**
- Target.

### X07
**Trigger / condition**
- Group follower requests internal member list
**Expected response**
- Enforce group-role policy
**Basis**
- Historical root intent.

### X08
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Admin membership request retried
**Expected response**
- One membership decision with audited actor
**Basis**
- Target.

### X09
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Group assignee leaves
**Expected response**
- Retain task history; mark/reassign owner under policy
**Basis**
- Target.

### X10
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Seller changes price while bag open
**Expected response**
- Requote and request confirmation before payment
**Basis**
- Target.

### X11
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Stock disappears before checkout
**Expected response**
- No oversell; explain and permit bag adjustment
**Basis**
- Target.

### X12
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Payment provider callback repeats
**Expected response**
- One financial/order transition
**Basis**
- Target.

### X13
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Payment pending/fails
**Expected response**
- Never show paid order prematurely
**Basis**
- Target.

### X14
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Paid order followed by blocked DM
**Expected response**
- Order/support access follows independent authorization
**Basis**
- Target.

### X15
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Refund/dispute opened
**Expected response**
- Track case and financial state; do not erase order evidence
**Basis**
- Target.

### X16
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Unprivileged account invokes admin write
**Expected response**
- Reject server-side regardless of client route
**Basis**
- Proposed admin control.

### X17
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- High-impact staff action
**Expected response**
- Require scoped permission, step-up/approval where specified, and audit
**Basis**
- Proposed admin control.

### X18
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Force-push targets taken-down/private-ineligible post
**Expected response**
- Deny; ranking override cannot bypass visibility
**Basis**
- Proposed admin rule.

### X19
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Campaign cancelled while sending
**Expected response**
- Defined stop boundary and accurate sent/unsent status
**Basis**
- Target.

### X20
**GPT input — proposed completion / documented plan, as indicated below.**
**Trigger / condition**
- Account deletion requested
**Expected response**
- Apply verified lifecycle, retention/hold rules, and cross-system cleanup
**Basis**
- Target.

# 19. Reconciliation and decision register

- These items are not missing text that can honestly be filled with a guess.

- They are choices that materially change the product.

- The historical alternatives remain preserved in the appendices.

### D01 Roles
**Conflicting / incomplete evidence**
- One/two/main+sub roles; permanent/support-only versus later-editable copy
**Working interpretation and required resolution**
- Current one category plus No Role; founder to approve change workflow and official-review policy.

### D02 Account limits
**Conflicting / incomplete evidence**
- Two per phone versus unlimited accounts; current duplicate identifier rejection
**Working interpretation and required resolution**
- Do not promise multi-account sharing until schema and policy agree.

### D03 Public score
**Conflicting / incomplete evidence**
- Older profile public score versus newer owner/admin-only metrics
**Working interpretation and required resolution**
- Follow private projection boundary now; approve distinct public leaderboard metric if desired.

### D04 Trust versus user score
**Conflicting / incomplete evidence**
- Current display derives from trustScore; rating proposal is different
**Working interpretation and required resolution**
- Separate safety trust and creative reputation before score release.

### D05 Header and tabs
**Conflicting / incomplete evidence**
- Older banner/Groups/Links/Blogs versus newer no-banner seven tabs
**Working interpretation and required resolution**
- Current no banner and role-dependent tabs; resolve Writer/articles and external links.

### D06 Navigation
**Conflicting / incomplete evidence**
- Older Profile/Groups tabs versus current Messages and sidebar
**Working interpretation and required resolution**
- Document actual shell; founder to approve final information architecture.

### D07 Signup contacts
**Conflicting / incomplete evidence**
- Both required versus email-or-phone implementation
**Working interpretation and required resolution**
- Current chosen identifier; decide whether/when a second channel is required.

### D08 Interest rules
**Conflicting / incomplete evidence**
- Client minimum one, server only maximum ten
**Working interpretation and required resolution**
- Align minimum and taxonomy membership server-side.

### D09 Content limits
**Conflicting / incomplete evidence**
- 280 characters, three images, up to three subtags are historical proposals
**Working interpretation and required resolution**
- Approve per-type limits, article format, video, and edit window before publishing API.

### D10 Rating model
**Conflicting / incomplete evidence**
- Six versus ten categories; likes/comments weights; credits mixed with scores
**Working interpretation and required resolution**
- Finalize independently versioned rating, rank, trust, and reward definitions.

### D11 Groups
**Conflicting / incomplete evidence**
- 20 members versus 30 associates; two/three admins
**Working interpretation and required resolution**
- Approve permission matrix, caps, follower visibility, ownership lifecycle.

### D12 E2EE
**GPT input — proposed completion / documented plan, as indicated below.**
**Conflicting / incomplete evidence**
- Brainstorm confidentiality versus proposed admin thread app-view
**Working interpretation and required resolution**
- Choose verifiable encryption/reporting/staff-access model; no E2EE claim today.

### D13 Political content
**Conflicting / incomplete evidence**
- Old broad exclusion versus Political Fashion interest tag
**Working interpretation and required resolution**
- Publish context-aware standards consistent with product taxonomy.

### D14 Shops
**Conflicting / incomplete evidence**
- Approved brands only versus broader creator commerce
**Working interpretation and required resolution**
- Define seller/verification eligibility, provider, fees, fulfillment, and disputes.

### D15 Rewards/money
**Conflicting / incomplete evidence**
- Credits, wallet, NFTs, prize pools, cosmetic purchases
**Working interpretation and required resolution**
- Separate speculative options; approve legal/financial model before activation.

### D16 Location
**Conflicting / incomplete evidence**
- Signup permission exists; nearby product undefined
**Working interpretation and required resolution**
- Define precision, discoverability, minors, revocation, and retention.

### D17 Profile counts
**Conflicting / incomplete evidence**
- Public follower/following versus private metrics-table wording
**Working interpretation and required resolution**
- Approve field-level DTO policy; never ship raw metrics object.

### D18 Architecture privacy
**Conflicting / incomplete evidence**
- Plan suggests encrypted fields sent to clients with keys
**Working interpretation and required resolution**
- Do not distribute server keys; define authorized server projection instead.

### D19 Compliance/performance
**Conflicting / incomplete evidence**
- Audit names/SLOs/scaling claims in docs without operational proof
**Working interpretation and required resolution**
- Treat as goals until evidence establishes them.

### D20 Launch scope
**Conflicting / incomplete evidence**
- Expansive platform vision versus partial core journey
**Working interpretation and required resolution**
- Approve a minimum complete, safe user loop and defer unrelated systems.

# 20. Delivery sequence and completion gates

- This is a proposed sequencing update, not an approved schedule, budget, or repository modification.

- It responds to the concern that general systems work can crowd out the main app.

## 20.1 Gate A — Safe, reliable entry and owner profile

- Demonstrate signup with both supported method branches, verification/resend/expiry, back-navigation, explicit legal acceptance, session restore/refresh/revocation, and owner-profile loading.

- Close production credential/storage defaults, canonical role/interest validation, upload ownership/content validation, and tracked runtime-data hygiene.

- Add meaningful iOS/server integration evidence.

- Complete identity editing independently of the shop/moodboard subsystems.

- Success means a new member can join, remain signed in through ordinary lifecycle changes, view and edit their own identity, and sign out safely, with understood errors and no owner-data exposure.

## 20.2 Gate B — Minimum social value

- Deliver create post → persist → paginated feed → profile post list, with delete-own-content, privacy filtering, basic report/block enforcement, and media lifecycle.

- Use chronological retrieval until measurement justifies ranking complexity.

- Then add follow/public-profile discovery and message requests only with their required authorization/safety behavior.

- Success means users can exchange actual permitted fashion content and the team can remove abuse.

- A feed placeholder, empty successful search, or no-op privacy toggle does not pass.

## 20.3 Gate C — Creative identity and useful discovery

- Build showcase/collections/moodboard slices when each has a complete creation/read/edit lifecycle.

- Add taxonomy search and measure discovery quality.

- Resolve scoring/public visibility and prove rating correctness before connecting scores to distribution.

- Do not treat a zero-filled metric ring as a functioning reputation product.

## 20.4 Gate D — Collaboration and commercial value

- Activate groups when community demand supports them, then tasks/releases.

- Build commerce only after seller eligibility, provider/fulfillment/refund/dispute decisions are approved.

- Profile/group/global stores share the same underlying checkout.

- Financial competitions, wallets, ads, and NFTs stay separate later decisions.

## 20.5 Infrastructure proportionality rule

- A new shared subsystem must support the next named user journey, a demonstrated safety/security obligation, or a measured operational constraint.

- Keep existing useful foundations; pause additional telemetry closure bureaucracy, custom transport expansion, generalized ranking/search/offline engines, and broad advertising frameworks until needed.

- Prefer small contracts and integration evidence over horizontal file creation.

## 20.6 Evidence required to call a feature complete

- A feature is complete only when its entry point is wired, loading/empty/error/success states work, server authorization and validation are exercised, mutations persist and retry correctly, privacy/safety effects propagate, user-visible state reconciles after restart/refresh, telemetry supports diagnosis, and relevant tests/builds pass.

- Production capabilities additionally need configured providers, secrets/transport, recovery/rollback, and a staffed operational process.

- Suggested product validation measures are onboarding completion by step, time to first useful profile/post, creator publishing retention, discovery-to-follow conversion, meaningful reciprocal interaction, report resolution quality, and later merchant conversion/refund rates.

- They are proposed measures, not existing operating results.

- No user counts, revenue, conversion rates, performance results, or funding assumptions have been invented.

# 21. Glossary

- **Account type:** creator identity category, distinct from permission role. **Projection:** a response assembled for an authorized viewer, containing only permitted fields. **IDOR:** access to another person’s object by manipulating its identifier. **JWT:** signed short-lived access credential. **Refresh family:** linked rotating refresh credentials subject to replay/lifetime controls. **Canonical truth:** authoritative stored state from which read models are derived. **Idempotency:** retrying the same operation does not create duplicate effects. **Eventual consistency:** derived reads converge after the underlying write. **Reconciliation:** comparing/rebuilding derived values to repair drift. **SLO:** measured service objective, not a guarantee established by its presence in a document. **E2EE:** encryption that keeps message content unavailable to intermediaries; ordinary transport encryption is different. **RBAC:** server-enforced role/permission access control. **Takedown:** restriction/removal of content through a defined safety/legal process. **No Role:** supported general-member category. **Showcase:** planned portfolio-oriented creative post surface. **Moodboard:** planned editable inspiration composition. **Global Store:** planned marketplace/discovery surface rather than a separate payment system.


# Part Two — Fill the gaps one situation at a time

## GPT input — proposed completion rules

- Everything in Part Two is a proposed addition from GPT unless a source observation is explicitly identified.

- These proposals make user journeys specific enough to review and test.

- They do not silently settle the unresolved business choices in Part One.

- The proposed rules should be accepted, changed, or rejected before they become implementation requirements.

## 24. Decide who owns each fact

### Identity

**GPT input — proposal**

- Auth owns the account identifier, credentials, and verification history.

- Profile reads approved identity fields. It does not create a second copy of the person’s identity.

- A display name is not unique. A username is unique within the chosen identifier policy.

- Account type, approved creator status, identity verification, seller approval, and staff permission are separate facts.

- Changing one must not secretly change the others.

### Relationships

**GPT input — proposal**

- A relationship service owns follows, friendship requests, blocks, and mutes.

- Feed, profile, discovery, and messaging ask that service for the permission facts they need.

- They must not each maintain a different definition of “blocked.”

- Counts shown on a profile are derived from relationships. They are not another editable relationship database.

### Creative work

**GPT input — proposal**

- A post service owns the author, content, visibility, and publication state.

- Profile tabs and feeds display that work. They do not each own separate copies.

- A collection owns references and arrangement, not automatic ownership of the included artwork.

- A repost points to the original and keeps the original’s visibility restrictions.

### Media

**GPT input — proposal**

- The media subsystem owns whether an asset exists, passed validation, and is ready to attach.

- A post, profile, shop, or moodboard owns whether that caller may attach the asset.

- A valid storage key does not prove that the person using it owns the asset.

- Removing a reference and deleting an object are separate actions when several permitted references exist.

### Commerce

**GPT input — proposal**

- Catalog owns the current listing.

- An order owns the purchase-time description, amount, seller, and fulfillment terms.

- The payment integration owns provider events and their verified meaning.

- Messaging can discuss an order. It cannot mark an order as paid.

### Scores and analytics

**GPT input — proposal**

- Ratings own the submitted creative judgments.

- Score projections calculate from eligible ratings.

- Leaderboards arrange an approved public measure.

- Analytics records what happened. It does not decide who owns a post, who paid, or whether a block exists.

- Safety trust is not the same thing as creative reputation.

## 25. Entry and onboarding — expanded situations

### G01 — A person taps Continue twice

**Situation**

- A slow connection makes the first submission look unfinished.

**User action**

- The person taps Continue again.

**GPT input — proposed response**

- Disable duplicate taps while the first request is pending.

- Also make the server operation safe to retry. Disabling a button cannot protect against two devices or a modified client.

- Use the same operation identity for a retry of the same submission.

**How to verify**

- Send the same request twice. There should be one accepted transition and one clear final result.

### G02 — The user leaves signup overnight

**Situation**

- The user returns with an old draft ID and a screen that still looks valid.

**GPT input — proposed response**

- Check real expiry time on the server before accepting a mutation.

- Explain that the old signup expired and offer a restart.

- Do not imply that an unverified identifier or expired username reservation remains owned.

- Preserve only safe local convenience data under a stated retention rule. Do not preserve plaintext passwords for restart convenience.

**How to verify**

- Advance the test clock beyond expiry and submit each signup step. Every endpoint should enforce the same lifecycle meaning.

### G03 — The chosen identifier changes after verification

**Situation**

- The user verifies one email and then goes back to enter another.

**GPT input — proposed response**

- Verification belongs to the exact normalized identifier and channel.

- Changing that identifier invalidates the old proof for the new value.

- Explain which later steps need to be repeated.

- Do not create an account that marks the replacement identifier as verified merely because an earlier one was verified.

**How to verify**

- Verify A, replace it with B, and attempt completion without verifying B.

### G04 — A username changes hands during signup

**Situation**

- The user checked a name earlier. Another account now owns it.

**GPT input — proposed response**

- Recheck uniqueness when the account is committed.

- Explain that the name is no longer available and return to a usable selection state.

- Do not throw away verified identifier proof unnecessarily.

- A uniqueness constraint must protect the final write, even if an earlier availability check succeeded.

**How to verify**

- Finalize two competing drafts concurrently. Exactly one may own the username.

### G05 — Account creation succeeds but login does not

**Source observation**

- Current account/draft completion is transactional, then session issuance happens afterward.

**GPT input — proposed response**

- Treat “account created” and “session issued” as distinct outcomes.

- A lost session response must not send the user into endless “draft already completed” failures.

- Offer a verified recovery or login path that recognizes the completed account.

- Never claim the account was not created if the database commit succeeded.

**How to verify**

- Fail session issuance after committing the user. Retry from the client and recover without duplicate users.

### G06 — OTP delivery is delayed

**Situation**

- The person receives an old message after requesting another code.

**GPT input — proposed response**

- Tell the user to use the most recent code under the approved replacement policy.

- Use server-issued resend and expiry times, not a countdown that resets freely when the screen reopens.

- State clearly whether earlier codes are invalidated.

- Do not reveal the code in logs, error messages, or analytics.

**How to verify**

- Deliver challenge messages out of order. Confirm the selected validity rule and bounded attempt count.

### G07 — Permission is allowed but location lookup fails

**Situation**

- iOS grants access, but coarse country/city lookup times out.

**GPT input — proposed response**

- Distinguish device permission from successfully acquired location data.

- Allow onboarding to continue without a fabricated city.

- Explain that nearby discovery may be unavailable until a later retry.

- Store only the granularity the product actually uses.

**How to verify**

- Grant permission while reverse geocoding fails. Signup should remain usable.

### G08 — The user chooses No Role

**GPT input — proposed response**

- Explain that this is a normal membership option, not a failed creator application.

- Do not show an approval badge, merchant entitlement, or staff capability.

- Offer only the current allowed tabs and actions.

- Avoid promising self-service role changes until a real role-change path exists.

**How to verify**

- Complete No Role signup, reopen the profile, and compare tabs/actions with server permissions.

## 26. Sessions and errors — expanded situations

### G09 — A permission denial is mistaken for expiry

**Source observation**

- Current shared transport sends both 401 and 403 into auth recovery.

- The profile extension has its own 401 retry path and a different 403 path.

**GPT input — proposed response**

- Treat missing/expired identity differently from “signed in, but not allowed.”

- A valid member denied another user’s owner profile should see a permission error, not an unnecessary logout.

- Use a stable error code where status alone cannot distinguish revoked authentication from a domain permission decision.

**How to verify**

- Keep a valid token and request another person’s owner endpoint. The valid session should remain intact under the approved contract.

### G10 — Refresh succeeds while logout is happening

**GPT input — proposed response**

- A logout or account change should invalidate the generation of in-flight auth work.

- A late refresh response must not restore the account the person just left.

- Store returned credentials only when the operation still belongs to the current account/session generation.

- Cancel proactive scheduling and quarantine old account-bound work.

**How to verify**

- Pause a refresh response, log out, then release it. The user must remain logged out.

### G11 — Access expires while refresh remains usable

**Source observation**

- The code has both recovery/refresh services and a SessionManager method that clears expired runtime sessions and both persisted tokens.

**GPT input — analysis**

- These are two legitimate mechanisms whose order matters. A premature teardown could destroy a refresh path.

- This is a coordination risk to test, not a proven new production bug.

**GPT input — proposed response**

- Decide which component gets the opportunity to recover before permanent teardown.

- Document that order for foregrounding, launch, request failures, and routing.

**How to verify**

- Test foregrounding with an expired access token and a valid refresh token, including poor connectivity.

### G12 — The user is rate limited

**GPT input — proposed response**

- Show the action that is temporarily blocked and a useful wait/retry state.

- Preserve the input and stop rapid automatic retries.

- Honor a validated server retry time where available.

- Do not reduce 429 to a generic “invalid input” state that encourages repeatedly changing a correct password or code.

**How to verify**

- Exhaust a real test policy and observe one consistent cooldown across screen reopening.

## 27. Profiles and creative content — expanded situations

### G13 — A role changes while the profile is open

**GPT input — proposed response**

- Recalculate allowed tabs and actions from the accepted current identity/policy.

- If the selected tab is no longer eligible, select a documented fallback.

- Keep a creator’s old content according to an explicit migration/visibility policy. Do not silently delete it.

- Apply the same repair on refresh as on initial load.

**How to verify**

- Change the role through a test API, then refresh an already open profile.

### G14 — A public profile becomes private

**GPT input — proposed response**

- Re-evaluate follow approval, feed visibility, search eligibility, deep links, saved previews, and cache entries.

- An old public URL or cached tab must not become a permanent privacy bypass.

- Decide whether already approved followers keep access and explain that policy.

- The server checks access on each protected fetch or media grant.

**How to verify**

- Read the profile publicly, change visibility, and fetch it again through all entry points.

### G15 — A profile has no computed metrics yet

**Source observation**

- The owner service can create a default metrics object for its response when a row is missing.

**GPT input — proposed response**

- Distinguish a genuine computed zero from “not computed yet” where that distinction affects trust or ranking.

- Hide or explain incomplete reputation rather than presenting it as a verified measurement.

- Do not infer a leaderboard position from a decorative progress ring.

**How to verify**

- Load a new account without a metrics row and confirm the copy does not make unsupported claims.

### G16 — Two devices edit the same bio

**GPT input — proposed response**

- Attach a version to editable identity data.

- If a stale version is submitted, show the current accepted value and preserve the user’s unsaved text.

- Offer a deliberate replace/merge/reload choice appropriate to the small form.

- Do not make every keystroke a server write.

**How to verify**

- Both devices read version 1; device A saves version 2; device B must not silently overwrite it with stale input.

### G17 — A post is published but the success response is lost

**GPT input — proposed response**

- Retry with the same publication operation ID.

- Return the already committed post rather than creating another.

- Show the canonical post ID and accepted content after reconciliation.

- Associate media and moderation state with the same committed work.

**How to verify**

- Drop the response after commit, then retry the composer submission.

### G18 — A post is edited after it has been rated

**Decision required**

- What size of edit can keep existing ratings?

**GPT input — proposal**

- Separate correction of a typo from replacement of the creative work people judged.

- Consider a new content revision for significant image/subject changes.

- Record which revision ratings apply to.

- Recompute eligibility under the approved rule instead of letting old ratings endorse unrelated replacement work.

**How to verify**

- Replace the rated artwork and confirm that historical judgments are not silently reassigned.

### G19 — A post is deleted while someone is commenting

**GPT input — proposed response**

- Check post availability inside the comment write boundary.

- Reject a new comment when the target is no longer eligible.

- Preserve the user’s text long enough to explain the failure or let them copy it.

- Remove the deleted target from profile, feed, saved previews, and notification opens according to policy.

**How to verify**

- Hold a comment request, delete the post, and then release the request.

### G20 — A long article is shared into a short feed

**Decision required**

- Writer articles and the historical 280-character feed rule need separate contracts.

**GPT input — proposal**

- Use a short preview plus an accessible full article view.

- Preserve the title, author, reading context, and return position.

- Do not truncate the actual saved article to fit a feed-card rule.

- Approve separate moderation, editing, and media limits for articles.

**How to verify**

- Publish long-form test content and confirm that preview and full content stay consistent.

### G21 — A feed page changes while scrolling

**GPT input — proposed response**

- Use stable ordering and a cursor based on the chosen ordering keys.

- Break timestamp ties with a stable ID or equivalent rule.

- Deduplicate already seen IDs without jumping the user’s scroll position.

- Treat a visible refresh as a different operation from loading the next page.

**How to verify**

- Insert and delete items between successive page loads. Check for repeated items, missing windows, and scroll jumps.

### G22 — A public media URL survives a block

**GPT input — analysis**

- Removing an API response does not necessarily revoke a URL that was already issued.

**GPT input — proposal**

- Define the acceptable revocation delay for signed media and caches.

- Use private object access and short-lived grants where privacy requires them.

- Do not promise instantaneous revocation unless the delivery architecture actually supports it.

**How to verify**

- Issue a media URL, change visibility or block state, and measure the remaining access window.

## 28. Social graph, messaging, and notifications — expanded situations

### G23 — Both people send a friend request

**GPT input — proposed response**

- Define whether reciprocal pending requests become one accepted friendship or remain pending until explicit acceptance.

- Store one canonical relationship pair after acceptance.

- Send at most the intended notifications.

- Reject self-requests and duplicate pair creation.

**How to verify**

- Submit both directions concurrently and inspect relationships and counts.

### G24 — A blocked person appears through another surface

**GPT input — proposed response**

- Use one block policy across profile, feed, discovery, notifications, mentions, and direct messaging.

- Decide treatment of shared group spaces and existing orders explicitly.

- Do not rely on each screen remembering to hide the target.

- Preserve legally/operationally necessary evidence under a separate authorized access path.

**How to verify**

- Test the blocked pair through every surface rather than only the profile screen.

### G25 — A seller and buyer block each other

**GPT input — proposed response**

- A social block should not destroy a paid order, refund right, or support case.

- Stop prohibited social messaging while retaining authorized order/support access.

- Minimize exposed contact information.

- Provide an official dispute path that does not require either person to remove the block.

**How to verify**

- Create an order, block the counterpart, and open order tracking and dispute flows.

### G26 — A notification is delivered twice

**GPT input — proposed response**

- Derive notification identity from the underlying event and recipient where appropriate.

- Retry provider delivery without duplicating the in-app record or unread count.

- Keep send, provider acceptance, device display, and opened states distinct.

- Re-check target access when the user opens the item.

**How to verify**

- Replay a business event and retry its delivery.

### G27 — A DM attachment is unsafe

**GPT input — proposed response**

- Keep the asset unavailable to the recipient until the approved safety checks pass.

- Report a clear attachment failure rather than a successful blank message.

- Keep link/attachment checks consistent with the chosen encryption model.

- Do not promise server-side content inspection and strict E2EE at the same time without an explicit technical design.

**How to verify**

- Submit a disallowed attachment through both the official client and a direct API request.

## 29. Groups and commerce — expanded situations

### G28 — A group owner leaves

**Decision required**

- Who receives ownership, and who may delete or recover the organization?

**GPT input — proposal**

- Require a deliberate ownership-transfer flow with acceptance.

- Keep owner, co-owner, shop authority, and payout authority distinct.

- Preserve unfinished tasks, orders, and disputes during transfer.

- Do not select a random admin as financial owner.

**How to verify**

- Transfer ownership while tasks, pending member requests, and orders exist.

### G29 — A shop admin is removed

**GPT input — proposed response**

- Stop new privileged writes immediately on the server.

- Revalidate pending edits at commit time.

- Preserve the audit trail and avoid deleting their historical catalog actions.

- Reassign work and financial responsibilities under an approved policy.

**How to verify**

- Remove the permission between opening an edit form and submitting it.

### G30 — A contest has tied votes or fraud

**Decision required**

- The current vision does not settle ties, appeal windows, or invalidated ballots.

**GPT input — proposal**

- Publish a versioned contest rule set before accepting entries.

- Freeze a result only after the review window closes.

- Define whether removing fraudulent votes can change the winner and how rewards are reversed.

- Never add a money pot before cancellation/refund and dispute rules are approved.

**How to verify**

- Run a simulated tie and a late fraud disqualification using the published rules.

### G31 — Two buyers want the final item

**GPT input — proposed response**

- Reserve/check inventory through an authoritative atomic operation.

- A bag item is not a guaranteed reservation unless the UI states an expiry and the server enforces it.

- Payment and inventory recovery must handle one succeeding while the other fails.

- Tell the unsuccessful buyer that availability changed before claiming success.

**How to verify**

- Submit two checkout attempts for one available unit.

### G32 — Payment is confirmed after the client gives up

**GPT input — proposed response**

- Verify the provider event and reconcile the same order.

- Let the user retrieve its actual state instead of creating a second order.

- Distinguish paid, payment pending, failed, cancelled, and refunded.

- Never accept a client-supplied “paid” flag as proof.

**How to verify**

- Time out the client, then deliver a valid delayed provider confirmation.

### G33 — A multi-seller bag needs a partial refund

**Decision required**

- Whether multi-seller checkout is supported at launch remains open.

**GPT input — proposal**

- Start with one seller per checkout if that substantially reduces fulfillment, payout, and refund complexity.

- If combined checkout is offered, track seller-specific order lines, fees, shipments, and refund allocations.

- Show the user which items are refunded and which remain active.

**How to verify**

- Refund one seller’s item while another seller’s item ships.

### G34 — A digital commission changes scope

**GPT input — proposed response**

- Record the agreed deliverable, license, revision allowance, milestones, and acceptance conditions.

- Treat scope changes as an agreed update, not a silent listing edit.

- Keep evidence of delivery and dispute eligibility.

- Avoid importing physical-shipping assumptions into digital goods.

**How to verify**

- Edit a commission’s public listing after purchase. The purchased agreement must remain recoverable.

## 30. Safety, data, and recovery — expanded situations

### G35 — A report is wrong

**GPT input — proposed response**

- A report starts review; it is not proof of guilt.

- Record evidence, reviewer, rule version, action, and appeal outcome.

- Use reversible restrictions when appropriate.

- Protect reporters from unnecessary disclosure and retaliatory access.

**How to verify**

- Reverse an incorrect restriction and restore only the rights/content the decision authorizes.

### G36 — A fashion image is mistaken for prohibited content

**GPT input — proposed response**

- Define fashion-specific context rules before evaluating automation.

- Offer a review route when an automated decision blocks legitimate editorial work.

- Measure false positives and false negatives separately across representative content.

- An AI confidence score is not a policy decision by itself.

**How to verify**

- Evaluate approved editorial examples and prohibited examples; record both kinds of error.

### G37 — A person deletes their account with open orders

**Decision required**

- Retention, legal holds, and transaction obligations need an approved policy.

**GPT input — proposal**

- Separate public deactivation from private records that must lawfully remain.

- Explain what disappears immediately and what is retained for an identified purpose.

- Revoke sessions and remove discovery exposure.

- Prevent retained records from reappearing as a live public profile.

**How to verify**

- Delete an account with active messages, orders, uploads, and a dispute; inspect each resulting read path.

### G38 — An old backup is restored

**GPT input — proposed response**

- Reconcile session revocations, deletion records, and derived projections before accepting traffic.

- Do not resurrect prohibited public content because it existed in a backup.

- Rebuild scores/search/feed reads from authoritative surviving state.

- Document restore steps and verify them on a test restore, not only on paper.

**How to verify**

- Restore a backup that predates a takedown and check the post-restore suppression/reconciliation process.

### G39 — Telemetry fails during a successful user action

**GPT input — proposed response**

- Product analytics failure should not routinely convert a committed post/profile action into a false failure.

- Mandatory financial/security audit evidence may require a different transaction policy.

- Name those exceptions explicitly.

- Do not let every feature independently guess whether logging is fatal.

**How to verify**

- Disable the analytics writer and separately disable required audit persistence. Confirm each action follows its approved rule.

### G40 — A stale worker finishes after a new restriction

**GPT input — proposed response**

- Workers must revalidate current policy before publishing sensitive derived results or delivering content.

- A delayed notification, index write, thumbnail job, or ranking update must not restore taken-down work.

- Make stale job detection and duplicate completion safe.

**How to verify**

- Pause a job, restrict its target, then resume it.

## 31. A definition of done that prevents partial promises

**GPT input — proposed completion gate**

- The feature has a visible, working entry point.

- The server enforces its permission rules.

- Valid changes persist and reload correctly.

- Duplicate submissions do not duplicate effects.

- The person understands loading, empty, offline, rejected, failed, and successful states.

- Related caches and projections eventually agree within a stated bound.

- Logout, account changes, blocks, and deletions are covered.

- Tests exercise observable behavior rather than only checking code text.

- Providers and production configuration exist for the promised capability.

- A folder, protocol, event name, or empty successful response does not pass this gate.


# Part Three — External analysis of design decisions

## GPT input — independent design review

- This part is GPT’s external perspective on the design.

- It is not a commissioned third-party audit or a claim that external market research was performed.

- Benefits and drawbacks are reasoned possibilities. They need validation with users, operating measurements, and the chosen implementation.

- A recommendation is not a founder-approved product rule.

## 32. Community focus

### Fashion-only community versus broader creative network

**Possible benefit of focus**

- Shared language, relevant discovery, and a clearer reason for creators to join.

**Possible drawback**

- A narrow initial population may make feeds and collaboration opportunities feel empty.

**GPT input — recommendation**

- Start with a coherent fashion audience and validate a small number of creator-to-creator journeys.

- Expand identity categories when actual members are trying to do work the current categories cannot represent.

**Revisit when**

- Research shows useful adjacent creators repeatedly excluded, or an existing category lacks enough content to support a meaningful experience.

### Self-selected role versus reviewed official status

**Possible benefit of self-selection**

- Faster onboarding and less administrative friction.

**Possible drawback**

- A role badge can be mistaken for an endorsement of professional identity or authenticity.

**GPT input — recommendation**

- Separate “I am a designer” from “Muses verified this creator” and “approved seller.”

- Use an application/review process only where its trust value justifies the review work.

**Revisit when**

- Impersonation, counterfeit goods, or user research shows that the label is misleading.

## 33. Navigation and visual design

### Broad navigation versus a smaller launch surface

**Possible benefit of broad navigation**

- The long-term vision is visible and features have predictable homes.

**Possible drawback**

- Many empty destinations make the app feel unfinished and increase testing obligations.

**GPT input — recommendation**

- Keep the planned information architecture in the specification.

- Expose launch navigation only when a destination has a useful complete journey, or label a deliberate preview honestly.

**Revisit when**

- More destinations have active users and repeated cross-feature navigation justifies permanent placement.

### Borderless editorial design versus visible containers

**Possible benefit of borderless design**

- Fashion imagery and typography receive attention without excessive chrome.

**Possible drawback**

- Fields, selection, grouping, and touch affordances can become hard to recognize.

**GPT input — recommendation**

- Use whitespace and typography as the default, but permit restrained boundaries where they improve comprehension.

- Judge accessibility and task completion, not whether every screen obeys a stylistic prohibition.

**Revisit when**

- People miss primary actions, cannot identify selected state, or struggle with forms at larger text sizes.

### Profile as the main creative hub versus separate tools

**Possible benefit of a hub**

- Identity, portfolio, inspiration, and selling are easy to understand together.

**Possible drawback**

- Profile can become the owner of every subsystem, leading to a huge presenter and tangled editing flow.

**GPT input — recommendation**

- Let profile offer entry points. Let posts, moodboards, and commerce own their content and editing.

- Complete identity editing without waiting for the shop and moodboard roadmap.

**Revisit when**

- Profile assembly requires knowledge of checkout, inventory, ranking, or message-delivery internals.

## 34. Discovery and reputation

### Chronological feed versus recommendation ranking

**Possible benefit of chronological order**

- Predictable, explainable, and easier to debug during the first social release.

**Possible drawback**

- Older high-quality work becomes harder to find and a larger feed can overwhelm the user.

**GPT input — recommendation**

- Prove publication, privacy, pagination, and basic social relevance first.

- Add ranking experiments with explicit goals and comparison against a simple baseline.

**Revisit when**

- Measured discovery quality or return engagement is poor despite adequate relevant content.

### Public user score versus private creative feedback

**Possible benefit of a public score**

- A visible progression and discovery signal may motivate participation.

**Possible drawback**

- Popularity loops, harassment, rating exchanges, and discouragement of newcomers can undermine creative value.

**GPT input — recommendation**

- Keep safety trust private.

- Decide whether creative score is public only after its meaning, contestability, and abuse controls are clear.

- Consider separate curated exposure rather than making every opportunity depend on a single total.

**Revisit when**

- Research or experiments show whether score visibility improves useful creation rather than only rating activity.

### Lifetime totals versus time-window or tier rankings

**Possible benefit of lifetime totals**

- Simple cumulative recognition and a stable historical record.

**Possible drawback**

- Early popular accounts can dominate indefinitely.

**Possible benefit of windows/tiers**

- Newer work and emerging creators can earn exposure.

**Possible drawback**

- More rules, boundary effects, gaming, and explanation burden.

**GPT input — recommendation**

- Define exactly what a leaderboard rewards before choosing the formula.

- Consider a simple recent-period view alongside lifetime history; test before adding many tiers.

**Revisit when**

- Exposure concentrates heavily or users cannot understand why rank changed.

### Recomputing scores versus maintaining deltas

**Possible benefit of recomputation**

- A clear source of truth and easier repair after edits or moderation.

**Possible drawback**

- Large aggregates can require more work and become stale between jobs.

**Possible benefit of deltas**

- Lower update cost in some workloads.

**Possible drawback**

- Replays, lost updates, and reversals can accumulate drift.

**GPT input — recommendation**

- Start with authoritative rating records, correct bounded recomputation, and versioned worker completion.

- Optimize measured bottlenecks while keeping a rebuild path.

- Do not copy the illustrative score SQL directly into the PostgreSQL app without adapting and testing it.

**Revisit when**

- Measured aggregation cost or freshness misses an approved target.

### Credits for interactions versus quality-focused incentives

**Possible benefit of interaction credits**

- Gives new members a clear reason to participate.

**Possible drawback**

- Can reward spam, repeated low-quality activity, and coordinated rating manipulation.

**GPT input — recommendation**

- Do not release redeemable rewards before fraud/reversal rules and reward economics exist.

- Test whether the incentive creates useful feedback rather than raw click volume.

**Revisit when**

- A controlled experiment can measure both healthy contribution and abuse cost.

## 35. Collaboration and commerce

### Groups at launch versus groups after community density

**Possible benefit of early groups**

- A creator team can bring its own network and recurring projects.

**Possible drawback**

- Empty groups, complex roles, tasks, moderation, and shops can consume effort before the basic community works.

**GPT input — recommendation**

- Validate groups with a small real cohort and one meaningful workflow, such as a release task board.

- Do not implement every group commerce/competition capability at once.

**Revisit when**

- Active teams repeatedly need shared publishing or coordination that DMs cannot reasonably provide.

### Integrated marketplace versus linking to existing stores

**Possible benefit of in-app checkout**

- A smoother discovery-to-purchase experience and potential platform transaction revenue.

**Possible drawback**

- Payments, tax, fulfillment, refunds, fraud, seller approval, and support become ongoing obligations.

**Possible benefit of external links/integration**

- Faster validation with less payment responsibility.

**Possible drawback**

- Less control over experience, attribution, and conversion measurement.

**GPT input — recommendation**

- Decide the smallest commerce experiment that tests demand before building a general marketplace.

- If sales happen inside Muses, fund the trust/support workflow as part of the product.

**Revisit when**

- Demonstrated buyer/seller demand justifies the operational cost of integrated checkout.

### Prize competitions, wallet, and NFTs

**Possible benefit**

- May enable distinctive reward and commerce experiences.

**Possible drawback**

- Adds legal, financial, fraud, custody, dispute, and product complexity far beyond a social feed.

**GPT input — recommendation**

- Preserve these as separate future bets with their own approval and feasibility process.

- Do not let them become prerequisites for profiles, collaboration, or useful recognition.

**Revisit when**

- There is validated demand and an approved provider, jurisdiction, accounting, and support model.

## 36. Privacy and safety

### E2EE messaging versus server-readable messaging

**Possible benefit of E2EE**

- Stronger protection of message content from intermediaries when the protocol and key handling are correct.

**Possible drawback**

- More difficult multi-device recovery, server content inspection, and staff case review.

**Possible benefit of server-readable messaging**

- Simpler search, recovery, and some moderation workflows.

**Possible drawback**

- Greater platform responsibility for access controls, sensitive-content retention, and privileged misuse.

**GPT input — recommendation**

- Choose the trust model before advertising encryption guarantees.

- Use user-initiated reporting and evidence design that is compatible with the chosen model.

**Revisit when**

- The team can evaluate a maintained protocol, device/key lifecycle, and threat model rather than only an encryption library.

### Automatic bans versus review and reversible restrictions

**Possible benefit of automation**

- Faster triage and response to high-volume abuse.

**Possible drawback**

- Context errors can punish legitimate fashion work and amplify bias.

**GPT input — recommendation**

- Separate detection, policy decision, enforcement, and appeal.

- Use reversible controls and human review where the stakes and uncertainty require it.

**Revisit when**

- Evaluation demonstrates acceptable error rates for a specific policy/action, not merely good overall classifier accuracy.

### Precise nearby discovery versus coarse opt-in discovery

**Possible benefit of precision**

- Can make local collaboration more relevant.

**Possible drawback**

- Can expose routines or identity/location information the user did not intend to share.

**GPT input — recommendation**

- Begin with explicit opt-in and the least precision needed.

- Define age-related restrictions, discoverability, revocation, and stale-location behavior.

**Revisit when**

- A specific local use case cannot be served with coarse location and its safety implications are reviewed.

## 37. Engineering choices

### Modular monolith versus microservices

**Possible benefit of the current single-server approach**

- Easier local reasoning, transactions, deployment, and debugging for a small team.

**Possible drawback**

- Folder boundaries alone do not prevent direct database coupling between modules.

**Possible benefit of separate services later**

- Independent scaling or ownership where the workload/team truly requires it.

**Possible drawback**

- Distributed failure, consistency, observability, and deployment burden.

**GPT input — recommendation**

- Strengthen ownership boundaries in the existing Vapor application.

- Extract a service only for a measured operational or team boundary.

**Revisit when**

- One domain has independent scale/release requirements that cannot be handled simply within the current deployment.

### VIPER-style layers versus simpler local feature code

**Possible benefit of layers**

- Clear separation of rendering, decisions, operations, and navigation.

**Possible drawback**

- Many mostly empty files and inherited conventions can obscure a small feature’s actual behavior.

**GPT input — recommendation**

- Keep meaningful seams and feature API protocols.

- Do not require a layer or base class that adds no behavior merely to satisfy a checklist.

- A simple interactor not inheriting the current empty BaseInteractor is not, by itself, a correctness defect.

**Revisit when**

- Navigation, validation, or state logic is duplicated across views, or layer overhead exceeds its demonstrated value.

### Shared transport versus separate endpoint pipelines

**Possible benefit of shared mechanics**

- One policy for authentication recovery, request correlation, response parsing, and retry limits.

**Possible drawback**

- A universal abstraction can become too generic or hide endpoint semantics.

**GPT input — recommendation**

- Share execution/error/recovery mechanics while keeping endpoint-specific DTOs and permissions explicit.

- Support bodyless GET naturally so features do not need a parallel transport implementation.

**Revisit when**

- Two endpoints handle the same status or recovery event differently without an intentional reason.

### Custom Redis transport versus maintained client

**Possible benefit of custom code**

- Direct control and precise diagnostics for the chosen requirements.

**Possible drawback**

- The app team owns protocol correctness, timeouts, pooling, TLS, failure recovery, and compatibility.

**GPT input — recommendation**

- Compare maintenance cost against a maintained Redis client before expanding the native transport further.

- Keep externally useful limiting behavior and its tests regardless of transport choice.

**Revisit when**

- Transport fixes repeatedly delay the main app or a required provider feature is difficult to support safely.

### Generic caches versus viewer-aware read caches

**Possible benefit of generic keys**

- Easy to introduce and reuse.

**Possible drawback**

- User identity, visibility, locale, filters, and policy version may be omitted, causing wrong or private results to be reused.

**GPT input — recommendation**

- Define the cached response’s viewer and purpose before defining the key.

- Cache only when a measured need justifies invalidation and security complexity.

**Revisit when**

- The same logical object gains owner/public/private variants or visibility changes while cached.

### Rich telemetry versus a smaller evidence loop

**Possible benefit of the existing tooling**

- Consistent events, useful diagnostics, and repeatable contracts.

**Possible drawback**

- Closure reports and source-text checks can become a second product that moves faster than the app.

**GPT input — recommendation**

- Keep telemetry that explains real user and safety outcomes.

- Prefer behavior tests for feature promises.

- Add governance checks only where their maintenance cost is justified by a real failure they prevent.

**Revisit when**

- Tools repeatedly break on harmless refactors, or teams spend more time satisfying report structure than fixing user behavior.


# Part Four — Code organization, logic, and coordination scorecard

## 38. GPT input — independent static assessment

**Overall architecture score: 5.6 / 10**

- **Code organization: 6.2 / 10.** There is a usable structure, but it is more orderly on the map than in all active execution paths.

- **Logic and semantic cleanliness: 5.8 / 10.** Important behavior is explicit, but several names, defaults, errors, and partial implementations do not mean the same thing across the app.

- **Systems coordination: 4.8 / 10.** Useful foundations exist, but shared policies and lifecycle responsibilities are not yet consistently integrated.

- This is not a claim that the application is 56% finished.

- It is not a security rating, production-readiness score, performance benchmark, or probability of avoiding future bugs.

- These are GPT judgments from static evidence. Confidence is moderate for inspected paths and lower for unimplemented future domains. Read differences smaller than about one point cautiously; the decimals show the rubric arithmetic, not measurement precision.

## 38.1 The main finding

**GPT input — analysis**

- The code is not an uncontrolled collection of unrelated functions.

- It already has feature boundaries, assemblies, typed contracts, focused services, and centralized session/routing concepts.

- The more immediate risk is **several reasonable systems growing adjacent policies without a fully enforced common contract**.

- For example: two transport paths, several auth recovery/expiry entry points, planned versus effective cache behavior, and profile score versus safety trust.

- This can become spaghetti later even while the folder tree continues to look clean.

- The most useful next work is to make a few real cross-system journeys consistent and tested.

## 38.2 What was assessed

**Source baseline**

- Application code: `1c45abd5690989b63e4c4120e8bb5a831739459c`.

- Latest checked repository head before this revision: `686a7b0244fb81b4d0f57d6ce8a6749a1377340e`.

- The difference is documentation-only, so the application-code scores use the same source baseline.

- Inputs include documentation inventory, Swift declarations/placeholders, mounted routes, composition roots, selected service/state/networking implementations, and existing test/workflow definitions.

**Limits**

- No compile or test suite was run for this scorecard.

- No exhaustive import/call-graph proof was produced.

- No runtime race, load capacity, or production exploit was demonstrated.

- An identified risk is distinguished from a confirmed behavior or defect.

## 38.3 Scoring rules

**GPT input — rubric**

- 0–2: responsibilities and truth are difficult to identify; widespread accidental coupling.

- 3–4: useful local pieces, but major disagreement or unprotected cross-system assumptions.

- 5–6: understandable structure with meaningful gaps and inconsistent enforcement.

- 7–8: consistent responsibilities and contracts, with good integration evidence.

- 9–10: strong evidence across the important boundaries, including failure/recovery behavior; not a promise of perfection.

- Each category has five equally weighted criteria scored out of ten.

- Category score = sum of its five scores divided by five.

- Overall score = equal average of the three categories.

- Missing features do not automatically lower code quality. Misleading stubs, unconnected shared mechanisms, and undefined cross-feature promises do affect organization and coordination.

## 39. Code organization — 6.2 / 10

### Feature boundaries — 7 / 10

**Source observation**

- Client Application, Domain, Features, Infrastructure, PlatformCore, and UI responsibilities are visible.

- The server groups modules into controllers, DTOs, services, models, routes, and migrations.

**GPT input — analysis**

- This is a useful starting structure for a growing codebase.

- Folders are not independently enforced modules. A single target can still bypass intended boundaries.

### Naming and location — 6 / 10

**Source observation**

- Feature-specific networking extensions and owner-profile components are reasonably discoverable.

- Historical documentation uses Profile versus Profiles, Messages versus Messaging, and multiple commerce structures.

**GPT input — analysis**

- Inconsistent vocabulary raises the risk of adding a second system because the first one was not found.

- Identify one canonical location/name per concept; preserve historical docs as history rather than coequal instructions.

### Implementation consistency — 6 / 10

**Source observation**

- A shared presenter exists and several feature components follow it.

- Profile uses a separate GET implementation because the existing helper assumes an encoded body.

- Some planning rules demand BaseInteractor inheritance even though the current base class adds no concrete lifecycle behavior.

**GPT input — analysis**

- Shared behavior matters more than uniform inheritance.

- Fix duplicated transport policy before spending time making every class inherit an empty base.

### Dependency surfaces — 7 / 10

**Source observation**

- Feature API protocols and storage/cache ports provide identifiable seams.

- Controllers often delegate to focused services.

**GPT input — analysis**

- These seams help testing and replacement.

- Their presence does not establish consistent use: the owner-profile service queries Fluent directly despite available/planned repository layers.

- Either approach can work, but the project should avoid two mandatory routes to the same data without a reason.

### Navigability and active-code clarity — 5 / 10

**Source observation**

- 933 Swift files were inventoried.

- 165 are zero-byte; 232 are empty or comment-only in total.

- Explore and Settings have nonempty code that still returns defaults or does nothing.

**GPT input — analysis**

- File counts overstate what a developer can actually use.

- Mark active, partial, planned, and retired surfaces so new work lands in the right place.

- A large file is a review signal, not a defect by itself. RedisRuntimeClient is 1,054 lines and several core policies are substantial; assess responsibility density before splitting by arbitrary size.

**Arithmetic**

- (7 + 6 + 6 + 7 + 5) / 5 = **6.2**.

## 40. Logic and semantic cleanliness — 5.8 / 10

### Boundary validation — 5 / 10

**Source observation**

- Role service sanitizes arbitrary strings but does not enforce the client’s canonical role list.

- Interest service caps the sanitized count, but the client’s minimum-one rule is absent there.

- Some signup services check status rather than consistently checking wall-clock expiry.

**GPT input — analysis**

- “Looks clean” is not the same as “is a permitted domain value.”

- Validate allowed values and lifecycle invariants where the server commits the change.

### Error meaning — 5 / 10

**Source observation**

- Shared transport treats 403 through auth recovery and maps it to an unauthorized error.

- Profile has a separate retry/error branch.

- Rate limiting is mapped into invalid input in inspected paths.

**GPT input — analysis**

- Permission denied, credentials invalid, temporarily throttled, and user input invalid need distinguishable meanings.

- Without that distinction, screens may clear sessions or prompt data changes for the wrong reason.

### State meaning — 6 / 10

**Source observation**

- Profile has explicit loading/loaded/refreshing/failed phases.

- Current profile score is derived from `trustScore`, while creative-score documentation describes a different source.

- Missing metrics can return defaults.

**GPT input — analysis**

- Good local state structure coexists with ambiguous domain meaning.

- Separate not-yet-computed, zero, private, unavailable, and computed states when product behavior depends on them.

### Atomicity and concurrency — 7 / 10

**Source observation**

- Refresh rotation uses transaction/row-lock work.

- Client refresh and authorization recovery have shared in-flight tasks.

- Signup finalizes account/draft in a transaction but issues a session afterward.

**GPT input — analysis**

- This shows real attention to concurrent behavior.

- Still test lost responses, logout during refresh, competing username finalizations, and post-commit session failure.

- A transaction does not automatically make a multi-system user journey idempotent.

### Local clarity and semantic honesty — 6 / 10

**Source observation**

- Thin controller patterns and typed DTOs improve readability.

- Some comments claim development-only storage protection while runtime gating only checks provider type.

- Settings methods can return successfully without persisting a change.

**GPT input — analysis**

- Comments, method names, and returned success should describe actual guarantees.

- Mark unsupported writes explicitly instead of returning a misleading success.

**Arithmetic**

- (5 + 5 + 6 + 7 + 6) / 5 = **5.8**.

## 41. Systems coordination — 4.8 / 10

### Authoritative ownership — 7 / 10

**Source observation**

- SessionManager, app coordinator/router, server auth services, and focused profile endpoints provide identifiable owners.

- Owner-profile access checks derive identity from a validated token.

**GPT input — analysis**

- This is a stronger base than allowing individual screens to guess who is signed in.

- Future cross-feature owners still need explicit contracts for relationships, content, privacy, and orders.

### Shared policy consistency — 4 / 10

**Source observation**

- Auth JSON transport, profile GET, and refresh requests have separate execution paths.

- Multiple components can initiate refresh/recovery or clear credentials.

**GPT input — analysis**

- Separate endpoint code is normal; different global recovery meanings are the concern.

- Centralize mechanics and clarify terminal versus recoverable session transitions.

### Activation and real integration — 4 / 10

**Source observation**

- The shell, endpoint declarations, service code, and documentation do not always describe the same active surface.

- BackendSchemaSpec lists only auth/telemetry route groups while bootstrap mounts more.

- Some feature interactors are not the shell destination in use.

**GPT input — analysis**

- Developers need an activation map that says which view, protocol, route, service, and persistence path actually form one journey.

- A runtime route/DTO contract check is more useful than a stale text extraction assumption.

### Cache, event, and derived-state coherence — 4 / 10

**Source observation**

- OwnerProfileService has an optional cache hook not passed by the active controller.

- Cache keys include profile-by-user, search-by-normalized-query, and membership-by-group.

- Profile TTL is one hour despite a later plan recommending 15 minutes.

**GPT input — analysis**

- Those keys are not automatically vulnerable in the current inactive path.

- They are insufficient as generic future private-result keys without viewer/scope/filter treatment.

- Define invalidation for identity changes, blocks, private-account transitions, deleted content, and signed-URL expiry before activating broader caching.

### Regression evidence and boundary enforcement — 5 / 10

**Source observation**

- Server auth/security/telemetry test files and workflow checks are substantial.

- Reviewed CI lacks an iOS build/test job and push filters omit the current default branch.

- The dependency document contains bidirectional Auth/Profiles notation and direct feature arrows while separately prohibiting cycles/direct feature imports.

**GPT input — analysis**

- This is a documentation contradiction, not proof of an actual import cycle.

- Convert the intended rules into clear allowed dependencies and meaningful behavior checks.

- Test real feature failure paths before broadening source-text governance.

**Arithmetic**

- (7 + 4 + 4 + 4 + 5) / 5 = **4.8**.

## 42. What “spaghetti risk” means here

### Risk 1 — One policy, several implementations

**Example**

- Two network paths translate the same permission error differently.

**GPT input — likely future cost**

- Every new feature can copy a different pattern, so bugs recur in multiple forms.

**GPT input — control**

- One shared error/recovery contract plus endpoint-specific DTOs and feature logic.

### Risk 2 — One fact, several owners

**Example**

- Profile counts, creative score, trust score, ranking position, and reward credits drift into one metric model.

**GPT input — likely future cost**

- A change intended for ranking can affect moderation or reveal private information.

**GPT input — control**

- Distinct domain meanings, write owners, read projections, and permission rules.

### Risk 3 — A component exists but is not in the journey

**Example**

- Cache logic exists but is not supplied to the active controller.

**GPT input — likely future cost**

- Developers optimize or debug an inactive path and overestimate feature completion.

**GPT input — control**

- A small active-path map and an end-to-end test for the offered behavior.

### Risk 4 — Horizontal systems outrun product use

**Example**

- Extensive telemetry closure/Redis machinery while publishing and most social features remain placeholders.

**GPT input — likely future cost**

- More configuration and abstraction to understand without enough real user feedback to validate the design.

**GPT input — control**

- Require a named user journey, demonstrated security need, or measured operational problem for new shared infrastructure.

### Risk 5 — Database reads bypass conceptual boundaries

**Example**

- A reporting or future feature directly reads another domain’s tables and starts depending on undocumented column meaning.

**GPT input — likely future cost**

- Schema changes force distant features to change together.

**GPT input — control**

- Use narrow read contracts/views where coupling actually appears; do not build a universal repository framework preemptively.

## 43. Highest-value engineering improvements

### First — Agree on auth/error outcomes

**GPT input — recommendation**

- Define unauthorized, forbidden, throttled, invalid input, unavailable target, and transient failure distinctly.

- Cover bodyless GET and authorized JSON writes through consistent transport mechanics.

- Test late refresh after logout, concurrent failures, and revoked sessions.

**What would justify a higher score**

- One consistent behavior contract exercised by auth and profile integration tests.

### Second — Close server validation gaps

**GPT input — recommendation**

- Canonical role membership.

- Interest minimum/maximum and taxonomy membership.

- Consistent draft expiry/lifecycle checks.

- Upload ownership/content checks and explicit production storage configuration.

**What would justify a higher score**

- Direct modified-client API requests cannot bypass those rules.

### Third — Make active versus planned obvious

**GPT input — recommendation**

- Keep a short route/view/service activation map.

- Mark no-op settings and empty search as unsupported.

- Reconcile contract declarations and the dependency diagram.

**What would justify a higher score**

- A developer can trace a real user action to its authoritative write without guessing among parallel scaffolds.

### Fourth — Define cross-feature safety and invalidation

**GPT input — recommendation**

- One block/privacy/content-availability contract.

- Explicit viewer-aware caches and signed-media lifetime behavior.

- Separate scores, trust, ranks, and rewards.

**What would justify a higher score**

- Changing a privacy or restriction state gives correct results across profile, feed, search, messages, and notifications.

### Fifth — Prove the main loop

**GPT input — recommendation**

- Signup → session → edit identity → publish → feed/profile read → delete/report/block → logout.

- Add iOS build evidence and DB-backed server tests for that loop.

- Pause unrelated system expansion until this path is dependable.

**What would justify a higher score**

- Demonstrated integrated behavior and recovery, not simply more files or passing documentation checks.

## 44. Evidence references

The links below support source observations. GPT analysis and numerical judgments remain interpretation.

- **E01 — Shared JSON request/recovery:** [ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient+PrivatePipeline.swift:88](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Infrastructure/Networking/Auth/VaporAPIClient%2BPrivatePipeline.swift#L88)

- **E02 — Parallel profile GET/retry handling:** [ios-app/Muses3/Infrastructure/Networking/VaporAPIClient+Profile.swift:23](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Infrastructure/Networking/VaporAPIClient%2BProfile.swift#L23)

- **E03 — Refresh task coalescing:** [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift:48](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift#L48)

- **E04 — Expiry-driven teardown:** [ios-app/Muses3/Application/Session/Services/SessionManager.swift:234](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Application/Session/Services/SessionManager.swift#L234)

- **E05 — Dependency rules and contradictory graph:** [docs/architecture/module-dependency-graph.md:1](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/architecture/module-dependency-graph.md#L1)

- **E06 — Role sanitization:** [server/Sources/MusesServer/Modules/Auth/Services/SignupRoleService.swift:31](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Auth/Services/SignupRoleService.swift#L31)

- **E07 — Server interest count:** [server/Sources/MusesServer/Modules/Auth/Services/SignupInterestsService.swift:33](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Auth/Services/SignupInterestsService.swift#L33)

- **E08 — Owner read and omitted cache argument:** [server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift:49](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift#L49)

- **E09 — Optional profile cache and score source:** [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift:45](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift#L45)

- **E10 — Cache keys and TTL:** [server/Sources/MusesServer/Infrastructure/Cache/CachePort.swift:10](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Infrastructure/Cache/CachePort.swift#L10)

- **E11 — Settings defaults/no-op writes:** [ios-app/Muses3/Features/Settings/SettingsInteractor.swift:28](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Features/Settings/SettingsInteractor.swift#L28)

- **E12 — Explore empty results:** [ios-app/Muses3/Features/Explore/ExploreInteractor.swift:32](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Features/Explore/ExploreInteractor.swift#L32)

- **E13 — Signup commit/session boundary:** [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift:15](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift#L15)

- **E14 — Route activation:** [server/Sources/MusesServer/Bootstrap/routes.swift:4](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Bootstrap/routes.swift#L4)

- **E15 — Client route expectations:** [ios-app/Muses3/Domain/Contracts/BackendSchemaSpec.swift:40](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Domain/Contracts/BackendSchemaSpec.swift#L40)

- **E16 — Storage provider selection:** [server/Sources/MusesServer/Bootstrap/configure.swift:153](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Bootstrap/configure.swift#L153)

- **E17 — Development routes provider gate:** [server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift:72](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift#L72)

- **E18 — Base interactor actual behavior:** [ios-app/Muses3/Domain/Base/BaseInteractor.swift:8](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Domain/Base/BaseInteractor.swift#L8)

- **E19 — CI scope and checks:** [.github/workflows/ci.yml:1](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/.github/workflows/ci.yml#L1)


## 45. Final GPT assessment

- The project has a salvageable and useful architectural foundation.

- It does not need a wholesale rewrite based on the evidence reviewed.

- It does need stronger agreement between the systems already present.

- The highest risk is future policy duplication and unclear ownership, not the mere use of VIPER or the number of directories.

- Completing and testing a small set of real user journeys will reveal which abstractions deserve to stay and which should remain deferred.


# Part Five — Sources and preserved originals



# 46. Source and implementation reference map

- All repository references below are pinned to the reviewed commit.

- Source documents can contain outdated implementation claims; the expanded specification reconciles them rather than treating every historical statement as current.

- Full original PDF pages follow this section in the preservation master.

## Core shell and navigation

- [ios-app/Muses3/Application/MainTabs/MainTabShellView.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Application/MainTabs/MainTabShellView.swift)

- [ios-app/Muses3/Application/MainTabs/MainTab.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Application/MainTabs/MainTab.swift)

- [ios-app/Muses3/Application/Sidebar/SidebarMenuItem.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Application/Sidebar/SidebarMenuItem.swift)

- [ios-app/Muses3/Application/Navigation/Services/AppCoordinator.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Application/Navigation/Services/AppCoordinator.swift)

## Onboarding and policy

- [ios-app/Muses3/Features/Authentication/Signup/Core/SignupStep.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Features/Authentication/Signup/Core/SignupStep.swift)

- [ios-app/Muses3/Features/Authentication/Signup/Core/SignupRoleOption.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Features/Authentication/Signup/Core/SignupRoleOption.swift)

- [server/Sources/MusesServer/Modules/Auth/Domain/AuthPolicy.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Auth/Domain/AuthPolicy.swift)

- [server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Auth/Controllers/AuthController.swift)

- [server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Auth/Services/SignupDraftService.swift)

- [server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Auth/Services/SignupGuidelinesService.swift)

- [server/Sources/MusesServer/Modules/Auth/Services/LoginService.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Auth/Services/LoginService.swift)

## Validation mismatches

- [server/Sources/MusesServer/Modules/Auth/Services/SignupRoleService.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Auth/Services/SignupRoleService.swift)

- [server/Sources/MusesServer/Modules/Auth/Services/SignupInterestsService.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Auth/Services/SignupInterestsService.swift)

- [ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupInterestsPresenterLogic.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Features/Authentication/Signup/SignupPresenter/SignupInterestsPresenterLogic.swift)

## Session lifetime and recovery

- [ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Application/Lifecycle/TokenRefreshService.swift)

- [ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Application/Session/Services/SessionBootstrapService.swift)

- [server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Auth/Services/SessionSecurityService.swift)

- [server/Sources/MusesServer/Core/Config/AppConfig+Auth.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Core/Config/AppConfig%2BAuth.swift)

## Owner profile and incomplete editing

- [ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Features/Profiles/Views/ProfileOwnerView/ProfileOwnerView.swift)

- [ios-app/Muses3/Features/Profiles/Views/EditProfileView/EditProfileView.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Features/Profiles/Views/EditProfileView/EditProfileView.swift)

- [ios-app/Muses3/Features/Profiles/Core/ProfileTab.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Features/Profiles/Core/ProfileTab.swift)

- [server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Profiles/Controllers/OwnerProfileController.swift)

- [server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Profiles/Services/ProfileOwnerService.swift)

- [server/Sources/MusesServer/Modules/Profiles/Routes/profileRoutes.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Profiles/Routes/profileRoutes.swift)

## Media and production boundary

- [server/Sources/MusesServer/Bootstrap/configure.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Bootstrap/configure.swift)

- [server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Media/Controllers/MediaController.swift)

- [server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/SharedDomain/Services/MediaService.swift)

- [server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Infrastructure/Storage/LocalStorageService.swift)

- [server/Sources/MusesServer/Core/Config/AppConfig+Storage.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Core/Config/AppConfig%2BStorage.swift)

## Incomplete core product paths

- [server/Sources/MusesServer/Modules/Feed/Services/FeedService.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Feed/Services/FeedService.swift)

- [ios-app/Muses3/Features/Explore/ExploreInteractor.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Features/Explore/ExploreInteractor.swift)

- [ios-app/Muses3/Features/Settings/SettingsInteractor.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Features/Settings/SettingsInteractor.swift)

- [server/Sources/MusesServer/Modules/Moderation/Services/ModerationService.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Moderation/Services/ModerationService.swift)

- [ios-app/Muses3/PlatformCore/Security/MessageSafety.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/PlatformCore/Security/MessageSafety.swift)

## Operational wiring and limitations

- [server/Sources/MusesServer/Bootstrap/routes.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Bootstrap/routes.swift)

- [server/Sources/MusesServer/Bootstrap/registerServices.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Bootstrap/registerServices.swift)

- [server/Sources/MusesServer/Middleware/AuthRateLimitBackend.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Middleware/AuthRateLimitBackend.swift)

- [server/Sources/MusesServer/Core/Security/RedisRateLimitScriptEngine.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Core/Security/RedisRateLimitScriptEngine.swift)

- [ios-app/Muses3/PlatformCore/Storage/OfflineQueue.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/PlatformCore/Storage/OfflineQueue.swift)

- [ios-app/Muses3/Application/Lifecycle/AppVersionGateService.swift](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Application/Lifecycle/AppVersionGateService.swift)

- [.github/workflows/ci.yml](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/.github/workflows/ci.yml)

- [.github/workflows/phase-a-guardrails.yml](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/.github/workflows/phase-a-guardrails.yml)

## Full documentation inventory

- This inventory records every documentation source identified by extension (.md, .txt, .rtf, .pdf), including coding rules, logs, generated reports, historical notes, and small module READMEs.

- File presence is not an endorsement of its accuracy or instructions.

- Images, HTML/Swift UI mockups, JSON catalogs, Python tools, workflows, and source declarations were separately inventoried for implementation context.

- Duplicate ideas are preserved without being counted as separate delivered features.

- [App Brainstorm.pdf](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/App%20Brainstorm.pdf)

- [BorderlessUISystem/ComponentLibrary.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/BorderlessUISystem/ComponentLibrary.txt)

- [BorderlessUISystem/DesignSystem.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/BorderlessUISystem/DesignSystem.txt)

- [BorderlessUISystem/LayoutLayer.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/BorderlessUISystem/LayoutLayer.txt)

- [BorderlessUISystem/ScreenContainer.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/BorderlessUISystem/ScreenContainer.txt)

- [BorderlessUISystem/StylingGuide.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/BorderlessUISystem/StylingGuide.txt)

- [BorderlessUISystem/ThemeEngine.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/BorderlessUISystem/ThemeEngine.txt)

- [BorderlessUISystem/ViewRoleSystem.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/BorderlessUISystem/ViewRoleSystem.txt)

- [ChatGPTDataSources/README.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/README.md)

- [ChatGPTDataSources/architecture/AppScaffold.rtf](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/architecture/AppScaffold.rtf)

- [ChatGPTDataSources/architecture/Assembly-Decision.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/architecture/Assembly-Decision.txt)

- [ChatGPTDataSources/architecture/Current-App-Architecture.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/architecture/Current-App-Architecture.txt)

- [ChatGPTDataSources/pipelines/All-Feature-Pipelines.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/pipelines/All-Feature-Pipelines.txt)

- [ChatGPTDataSources/pipelines/Auth-Pipeline.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/pipelines/Auth-Pipeline.txt)

- [ChatGPTDataSources/pipelines/Vertical-Completion-Rule.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/pipelines/Vertical-Completion-Rule.txt)

- [ChatGPTDataSources/principles/Performance-Considerations.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/principles/Performance-Considerations.txt)

- [ChatGPTDataSources/principles/System-Principles-0.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/principles/System-Principles-0.txt)

- [ChatGPTDataSources/principles/System-Principles-1.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/principles/System-Principles-1.txt)

- [ChatGPTDataSources/references/UserID-Example-Code.pdf](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/references/UserID-Example-Code.pdf)

- [ChatGPTDataSources/references/implementationplan.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/references/implementationplan.txt)

- [ChatGPTDataSources/rules/Comments-Rule.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/rules/Comments-Rule.txt)

- [ChatGPTDataSources/rules/File-Output-Rule.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/rules/File-Output-Rule.txt)

- [ChatGPTDataSources/rules/Input-Sanitization-Reminder.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/rules/Input-Sanitization-Reminder.txt)

- [ChatGPTDataSources/rules/Redoing-Code-Rule.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/rules/Redoing-Code-Rule.txt)

- [ChatGPTDataSources/status/NextSteps.rtf](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/status/NextSteps.rtf)

- [ChatGPTDataSources/status/WhereWeAre.rtf](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources/status/WhereWeAre.rtf)

- [ChatGPTDataSources2/README.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources2/README.md)

- [ChatGPTDataSources2/architecture/restructuring.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources2/architecture/restructuring.txt)

- [ChatGPTDataSources2/logs/auth_progress.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources2/logs/auth_progress.txt)

- [ChatGPTDataSources2/pipelines/location-signup-pipeline-plan.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ChatGPTDataSources2/pipelines/location-signup-pipeline-plan.md)

- [Formal_App_Spec.pdf](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/Formal_App_Spec.pdf)

- [docs/ai/ai-architecture-playbook.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/ai/ai-architecture-playbook.md)

- [docs/ai/ai-architecture-precheck-playbook.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/ai/ai-architecture-precheck-playbook.md)

- [docs/ai/ai-feature-delivery-framework.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/ai/ai-feature-delivery-framework.md)

- [docs/ai/verification-ui-styling-fix-plan.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/ai/verification-ui-styling-fix-plan.md)

- [docs/architecture/architecture-audit.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/architecture/architecture-audit.md)

- [docs/architecture/feature-surface-refactor-playbook.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/architecture/feature-surface-refactor-playbook.md)

- [docs/architecture/implementation-framework.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/architecture/implementation-framework.md)

- [docs/architecture/module-activation-framework.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/architecture/module-activation-framework.md)

- [docs/architecture/module-dependency-graph.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/architecture/module-dependency-graph.md)

- [docs/architecture/structural-architecture-roadmap.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/architecture/structural-architecture-roadmap.md)

- [docs/audits/constants-audit.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/audits/constants-audit.md)

- [docs/audits/error-framework-audit.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/audits/error-framework-audit.md)

- [docs/auth/AUTH_IMPLEMENTATION_CHECKLIST.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/auth/AUTH_IMPLEMENTATION_CHECKLIST.md)

- [docs/auth/AUTH_IMPLEMENTATION_RULES.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/auth/AUTH_IMPLEMENTATION_RULES.md)

- [docs/auth/AUTH_PRODUCTION_READINESS_AUDIT.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/auth/AUTH_PRODUCTION_READINESS_AUDIT.md)

- [docs/auth/auth-system-behavior.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/auth/auth-system-behavior.md)

- [docs/design/Borerless Design Guide.pdf](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/design/Borerless%20Design%20Guide.pdf)

- [docs/inquiries/elasticsearch-for-distributed-log-analysis.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/inquiries/elasticsearch-for-distributed-log-analysis.md)

- [docs/logs/largeerror3.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/logs/largeerror3.txt)

- [docs/migration/BorderlessDesignSystemMigrationPlan.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/migration/BorderlessDesignSystemMigrationPlan.md)

- [docs/migration/BorderlessMigrationChecklists.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/migration/BorderlessMigrationChecklists.md)

- [docs/observability/observability-catalog.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/observability/observability-catalog.md)

- [docs/observability/observability-error-framework.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/observability/observability-error-framework.md)

- [docs/plans/profile_system_build_plan.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/plans/profile_system_build_plan.txt)

- [docs/plans/profile_system_build_plan_detailed.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/plans/profile_system_build_plan_detailed.txt)

- [docs/plans/profile_system_build_plan_detailed_v2.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/plans/profile_system_build_plan_detailed_v2.txt)

- [docs/reports/auth-continuation-readiness-2026-04-13.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/reports/auth-continuation-readiness-2026-04-13.md)

- [docs/reports/caching-architecture-audit-2026-04-08.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/reports/caching-architecture-audit-2026-04-08.md)

- [docs/reports/codebase-scan-report-2026-04-04.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/reports/codebase-scan-report-2026-04-04.md)

- [docs/reports/codebase-scan-report-2026-04-17.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/reports/codebase-scan-report-2026-04-17.md)

- [docs/soc2/auth-soc2-alignment-notes.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/soc2/auth-soc2-alignment-notes.md)

- [docs/soc2/soc2-compliance-audit-2026-04-03.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/soc2/soc2-compliance-audit-2026-04-03.md)

- [docs/soc2/soc2-phase1-evidence-checklist.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/soc2/soc2-phase1-evidence-checklist.md)

- [docs/soc2/soc2-phase1-implementation-plan.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/soc2/soc2-phase1-implementation-plan.md)

- [docs/soc2/soc2-phase1-runbook.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/soc2/soc2-phase1-runbook.md)

- [docs/specs/admin-platform-spec.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/specs/admin-platform-spec.md)

- [docs/telemetry/telemetry-completion-gap-assessment-2026-04-02.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/telemetry/telemetry-completion-gap-assessment-2026-04-02.md)

- [docs/telemetry/telemetry-dependency-graph.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/telemetry/telemetry-dependency-graph.md)

- [docs/telemetry/telemetry-framework-map.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/telemetry/telemetry-framework-map.md)

- [docs/telemetry/telemetry-phase-closure-report.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/telemetry/telemetry-phase-closure-report.md)

- [docs/telemetry/telemetry-scalability-extendability-audit.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/docs/telemetry/telemetry-scalability-extendability-audit.md)

- [ios-app/Muses3/Features/Commerce/README.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/Features/Commerce/README.md)

- [ios-app/Muses3/UI/Layout/README.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/ios-app/Muses3/UI/Layout/README.md)

- [observability/catalog/telemetry-manifest-deferred.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/observability/catalog/telemetry-manifest-deferred.txt)

- [profile_system_build_plan.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/profile_system_build_plan.md)

- [server/OnUserScoreSystem.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/OnUserScoreSystem.md)

- [server/README.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/README.md)

- [server/Sources/MusesServer/Modules/Commerce/README.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/server/Sources/MusesServer/Modules/Commerce/README.md)

- [tools/phase_a/README.md](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/tools/phase_a/README.md)

- [tools/phase_a/migration_policy_allowlist.txt](https://github.com/KojoIdun/Muses3/blob/1c45abd5690989b63e4c4120e8bb5a831739459c/tools/phase_a/migration_policy_allowlist.txt)

## Exact current interest taxonomy

- This is the client taxonomy, not proof that server vocabulary membership is enforced or recommendations are delivered.

- **Streetwear & Urban:** Streetwear, Sneakerhead, Skatewear, Workwear, Varsity, Luxury Streetwear, Hypebeast, Logomania.

- **Techwear & Outdoor-utility:** Gorpcore, Techwear, Utilitarian.

- **High fashion & Luxury:** High Fashion, Runway, Haute Couture, Editorial, Archival Fashion, Quiet Luxury, Old Money Aesthetic.

- **Avant-garde & Conceptual:** Avant-garde, Deconstructed, Conceptual Fashion, Sculptural Silhouette, Wearable Art.

- **Gothic & Dark:** Gothic, Gothcore, Romantic Goth, Vamp Romantic, Whimsigoth, Nu-goth, Pastel Goth, Dark Academia.

- **Grunge & Alternative:** Grunge, Indie Sleaze, Punk, Emo, Office Siren.

- **Cultural:** Ethnic, Traditional Attire, Eastern Fashion.

- **Gender Expression:** Genderless, Androgynous.

- **Colorful & Maximalist:** Colorful, Dopamine Dressing, Maximalist, Colorblocking, Barbiecore, Kidcore, Mob Wife.

- **Minimal & Polished:** Minimal, Normcore, Clean Girl, Capsule Wardrobe, Tailored Minimalism, Elevated Basics.

- **Athleisure & Sport:** Athleisure, Pink Pilates Princess, Tenniscore, Sporty chic.

- **Vintage & Nostalgia:** Vintage, Thrifted, Y2K, Grandpacore.

- **Outspoken:** Statement Piece, Political Fashion, Revolutionary.

- **Romantic & Pastoral:** Cottagecore, Coquette, Balletcore, Fairycore.

- **Preppy & Classic:** Preppy, Ivy Style, Business Casual.

- **Sustainable & Conscious:** Sustainable Fashion, Circular Fashion, Upcycled.

- **Formal & Dress codes:** Black Tie, Cocktail Attire.

- **Seasonal & Event contexts:** Festival Style, Winter Layering.

## Historical material retained and supersession coverage

### Global feed, Explore, Profile, Settings
**Treatment in this expansion**
- Sections 4, 6–8, 14; current shell distinguished from historic navigation.

### Signup/login, guidelines and roles
**Treatment in this expansion**
- Sections 3 and 5; current email-or-phone draft sequence and contradictory account rules made explicit.

### Groups, tasks, competitions
**Treatment in this expansion**
- Section 11; roles/caps conflicts and financial competition decisions retained.

### DMs, notifications, commerce DM handoff
**Treatment in this expansion**
- Section 10; encryption and request/privacy choices retained.

### Profile/global shops and app store
**Treatment in this expansion**
- Section 13; seller eligibility, fees, categories, cosmetics, digital goods preserved.

### Showcase, Blogs, Posts, Reposts, Likes
**Treatment in this expansion**
- Sections 6–8; Writer/articles and historical tab conflicts retained.

### Moodboard images, GIFs, emoji, stickers and examples
**Treatment in this expansion**
- Section 9 plus unchanged original PDF pages.

### Scores, leaderboards, credits and tiers
**Treatment in this expansion**
- Section 12; separate concepts, formulas, visibility, and pending decisions.

### Header image, Links, Groups tab
**Treatment in this expansion**
- Preserved as historical; newer no-header and tab rules explicitly documented.

### NFTs, wallet, premium edit, resellers, AI integrations
**Treatment in this expansion**
- Sections 2, 9, 12–15; future options with no unearned implementation claims.

### “Always visible” navigation bar and multi-account assumptions
**Treatment in this expansion**
- Sections 3–4; current behavior and unresolved limits shown.

### Empty Actions, settings and lifecycle sections
**Treatment in this expansion**
- Completed through the behavior register and product contracts, marked as proposed where necessary.

## Additional retained concepts

- AI appears in brainstorming for fashion classification, discovery, useful creative assistance, and moderation.

- These are future product hypotheses: no AI provider, inference service, evaluated quality, consent model, or cost profile is established.

- Any adoption needs a named user benefit, human review/error paths where appropriate, rights over processed media, privacy constraints, evaluation against representative fashion content, and a bounded cost/latency budget.

- Do not make generic AI infrastructure a prerequisite for core publishing.

- Historical official-role application ideas request social/portfolio proof (examples include five garments/looks or ten modeling pictures), continuing release cadence, and possible expansion to photographers/creative directors/resellers.

- Those numeric examples and roles are not current signup requirements or verified approval systems.

- Existing external-shop integration and scheduled product release dates are also retained future options.

- Decide these in a seller/creator policy rather than enforcing fragments of old brainstorming.


# 47. Original pages and previous edition

- This PDF appends the uploaded 14-page specification unchanged.

- The repository’s 34-page formal specification and 23-page brainstorm follow unchanged.

- The earlier expanded edition remains in the root as `Muses-Formal-Design-Specification.pdf`, `.md`, and `.docx`.

- This edition is saved separately with `V2` in its filenames.

- All GPT analysis and proposed completions are advisory until accepted by Kojo. Existing source behavior is not changed by publishing this document.
