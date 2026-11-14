---
title: "Muses — Formal Design Specification"
subtitle: "Expanded product, experience, safety, and engineering reference"
author: "Original concept: Kojo Idun • Repository-grounded expansion"
date: "14 November 2026"
---

# 1. Purpose, scope, and reading guide

Muses is a fashion-focused community intended to connect brands, designers, stylists, models, illustrators, writers, and people who follow their work. It combines social publishing, creator portfolios, discovery, relationships, collaborative fashion groups, and a future marketplace. Its central product hypothesis is that a focused creative community, with structured presentation and meaningful discovery, can help fashion work receive attention and commercial opportunity beyond a general-purpose social feed.

This expanded specification retains the founder’s original vision while describing the additions found in Muses3. It is written for an investor who needs to understand the product and its actual development stage, and for a product or engineering team that needs specific behavior and boundaries. It is not evidence of market validation, launched functionality, audited compliance, revenue, or guaranteed performance.

## 1.1 What has been preserved

The investor PDF includes the uploaded 14-page September 2023 specification as an unchanged page appendix, including its visual material. It also includes the repository’s longer `Formal_App_Spec.pdf` and `App Brainstorm.pdf` as unchanged historical appendices. No original ideas have been deleted. Superseded and speculative ideas remain visible with an explicit status in the expanded specification. The editable companion contains the new specification and extracted historical text; the PDF is the preservation master for original images and page layouts.

This expansion does not alter the repository or silently adopt instructions embedded in source documents. Historical instructions, examples, and AI-generated implementation plans were treated as evidence of intent, not authorization to build, remove, publish, or approve anything.

## 1.2 Evidence baseline and limits

The connected GitHub app confirmed repository `KojoIdun/Muses3`, default branch `Main/11-13-26`, at commit `1c45abd5690989b63e4c4120e8bb5a831739459c`. The commit is dated 20 April 2026, despite the branch’s November name. A different local working-tree revision existed; review used a separate read-only export of the exact GitHub-confirmed commit. No working-tree edits were included or overwritten.

The review inventoried 81 documentation sources across the root, historical data-source folders, design notes, architecture, auth, profiles, security/compliance, telemetry, tooling, and server documentation. It indexed 933 Swift files, including 165 zero-byte files and 232 files that are empty or comment-only. Review combined documentation structure/content extraction, targeted full reads, code declaration and placeholder scans, and tracing of active routes, controllers, services, views, and state transitions. It was not a line-by-line security certification of every file. No build, live deployment, payment transaction, moderation evaluation, or user test was performed for this document.

## 1.3 Status vocabulary

| Label | Meaning |
|---|---|
| Implemented in source | Concrete code exists in the reviewed revision; execution and release readiness are not implied. |
| Partial | Some logic exists, but wiring, persistence, screens, policies, or integration remain incomplete. |
| Planned | Explicitly described in repository product/design documentation; not a delivered capability. |
| Historical | Preserved earlier idea that is superseded, conflicts with newer evidence, or has no confirmed current commitment. |
| Proposed completion | Additional behavior specified here to make an incomplete journey reviewable; requires founder acceptance. |
| Decision required | Evidence does not establish a single approved rule. Alternatives are preserved rather than guessed. |

“Required” in a planned section describes the target specification, not code that already works. Numerical limits are identified as current code defaults, historical proposals, or proposed acceptance criteria. Current code is the strongest evidence of implementation; current product intent can legitimately differ from code.

# 2. Investor overview and product thesis

## 2.1 The user problem

Fashion creators need a place to present coherent bodies of work, find collaborators and audiences with relevant tastes, and connect that attention to opportunities or sales. General social feeds combine unrelated topics and favor broad engagement; a creator’s portfolio, inspiration, collaborations, and products can become disconnected. Muses proposes a single fashion-centered environment where those activities reinforce each other.

## 2.2 The experience Muses is building

A person joins through a verified email or phone onboarding flow, chooses a creator identity or explores without a role, selects fashion interests, and enters the application. Creators can eventually present showcase work, organize collections and moodboards, publish posts, discover people and styles, communicate directly, collaborate within fashion groups, and sell through profile, group, and global-store surfaces. A planned rating system connects eligible creative work to scores and discovery opportunities.

The intended cycle is: discover work → visit a creator → follow or form a relationship → save, respond, collaborate, or buy → publish new work → attract relevant discovery. Each step depends on privacy, safety, and reliable state, rather than on engagement alone.

## 2.3 Differentiation hypotheses

Fashion-specific identity categories and taxonomy can make discovery more relevant. Profiles can combine professional presentation with personal inspiration. Groups can support actual creative projects and releases rather than only conversation. Shops can reduce the distance between discovery and purchase. Reputation and curated placement can offer additional discovery paths beyond follower counts. A restrained editorial interface is intended to foreground the work.

These are product hypotheses. The repository does not establish competitive advantage, defensibility, adoption, retention, merchant demand, or willingness to pay. Those require user research and operating evidence.

## 2.4 Commercial model and unanswered business questions

Historical documents propose a fee on creator sales, paid cosmetic interactions such as like animations, monetizable group competitions, and possible premium post editing. Advertising platform scaffolds exist. A wallet, digital-art/NFT concept, and reseller identity appear in brainstorming. None establishes an implemented revenue system.

The specification preserves these options without assuming launch commitments. Transaction fee rates, payment provider, platform billing treatment, seller eligibility, payouts, refunds, chargebacks, tax responsibility, shipping support, geographic availability, and unit economics are open. Prize pools, custody of funds, NFTs, and paid competitions require a separate product and legal decision before engineering activation.

## 2.5 Current development stage

The reviewed repository is a pre-release implementation with meaningful authentication, session, media, owner-profile, and observability code. It is not a complete social network or operating marketplace. A working-looking shell or populated telemetry catalog is not evidence that the corresponding user feature works. Production readiness must be demonstrated through integrated behavior, configuration, tests, and operations.

# 3. People, identities, and permissions

## 3.1 User types

The current client offers No Role plus Brand, Designer, Stylist, Model, Illustrator, and Writer. One selected account type is stored as `account_type`; Writer is the current replacement for historical Blogger terminology. No Role is a supported exploration path. Unknown server account-type strings are handled without crashing by the client’s creator-role parser.

A creator account type expresses identity and presentation. It must not automatically confer staff privileges, approval to sell, identity verification, or moderation authority. Those are separate policy states. The code currently sanitizes the submitted role string but does not restrict it to the client’s finite list; server-side membership validation remains a delivery requirement.

| Person | Intended value | Key boundaries |
|---|---|---|
| General member / No Role | Discover, participate, save inspiration, build a profile | No implied official approval, selling entitlement, or staff authority. |
| Brand | Present campaigns, collections, products, and collaborators | Commercial and seller eligibility must be independently verified. |
| Designer | Present garments, concepts, and collections | Ownership and attribution must be explicit. |
| Stylist | Present looks and credit contributing creators | Reuse of other creators’ assets requires permission rules. |
| Model | Present portfolio work and find teams | Personal location/contact exposure needs controls. |
| Illustrator | Present fashion art and possible commissions | Digital delivery, licensing, and disputes remain to be specified. |
| Writer | Present fashion narratives/editorials | Article format and Showcase replacement are not yet reconciled. |
| Staff | Operate support, moderation, and platform controls | Separate authentication, permissions, evidence, and audit access. |

## 3.2 Role and account-policy conflicts

The uploaded specification alternates between one and two creator roles. The brainstorm mentions one main role plus two sub-roles and different account limits. Current onboarding stores one selected account type, while No Role copy says it may be updated later. Older notes say roles are permanent except through support. Current signup rejects a duplicate email or phone at account start, which does not establish the historical “two accounts per phone” or “unlimited accounts” behavior.

Decision required: whether role changes are self-service, reviewed, or support-only; whether official creator status needs portfolio approval; whether multi-account switching is offered; and how many accounts may share an identifier. Until resolved, present one current account category and do not advertise unimplemented multi-account policy.

# 4. Information architecture and visual experience

## 4.1 Current application shell

The implemented shell models Home Feed, Explore, Notifications, and Messages as tab destinations, with a create-post action in the bottom navigation. Sidebar destinations are Profile, Bookmarks, Global Shop, Leaderboards, Groups, Near You, Analytics, Settings, Account Center, and Help and Learn. These names establish navigation intent, not delivery of the destination.

Most destinations render placeholders. Owner Profile is the substantive feature built through the shell. The create-post handler is currently empty. Earlier documents place Profile or Groups directly in the bottom bar; those layouts are preserved historically and superseded for the current code map.

The shell supports sidebar dragging, dimming/interaction blocking, and a logout confirmation overlay. Child views have mechanisms to opt out of shell chrome. Thus the original demand that the bottom bar “always” remain visible is not an absolute rule in the current architecture.

## 4.2 Target navigation behavior

Proposed completion: navigation preserves the selected destination and useful scroll state; opening a profile or post preserves a sensible return path; authentication-required deep links wait for successful authentication and then revalidate visibility. Logout clears account-specific navigation and cached private data. A stale or deleted target opens an unavailable state rather than a broken screen. Unsaved edits require an explicit discard/save decision.

The current coordinator avoids resetting the navigation stack when the user already has the correct root. Background auth events should not eject someone from signup or login. An account switch must not carry the previous account’s data into the next session.

## 4.3 Visual language

The intended direction is “high-end fashion magazine meets social media”: content-led composition, strong typography, generous whitespace, restrained separators, and subtle motion. The newer borderless guide replaces the older universal dark-glass/card approach. The system retains themes, tokens, primitives, components, layout helpers, and semantic action roles. Existing code still mixes legacy Glass naming/components with borderless treatments; migration is incomplete.

Profile header/banner imagery was explicitly removed by newer profile plans. Avatar, name, handle, role, bio, and approved metadata carry identity. Borderless design does not mean invisible controls: selected tabs, focus, errors, destructive actions, and disabled states must remain understandable.

Proposed completion: VoiceOver labels, meaningful reading order, Dynamic Type layouts, sufficient contrast, touch targets, reduced-motion support, accessible OTP entry, and keyboard-safe forms are release criteria. Do not use color, tiny metrics, or motion alone to communicate essential state. Fade-truncated shop titles from historical designs need an accessible full-text alternative.

# 5. Onboarding and authentication

## 5.1 Implemented signup sequence

Signup is a server-authoritative draft flow rather than immediate creation of a permanent user. The client’s twelve screens are Birthday → Method → Identifier → Verify Identifier → Username → Password → Display Name → Location → Role → Interests → Profile Photo → Guidelines. The server provides continuation steps. Client and server step names are mapped rather than assumed identical.

| Step | User interaction and current behavior | Boundary / unfinished consideration |
|---|---|---|
| Birthday | Submit date; server policy minimum age is 13 | Regional eligibility and protections for younger members require launch policy. |
| Method / identifier | Choose email or phone and supply the chosen identifier | Current flow does not require both; older “both required” language is historical. |
| Verify identifier | Enter six-digit code; bounded attempts and resend timing | Actual delivery depends on configured transport/provider. |
| Username | Normalize, validate, check uniqueness, and reserve within a draft | Losing a reservation or reaching finalization with a collision must be recoverable. |
| Password | Store a hash after validation | Plain password is not a profile field or telemetry value. |
| Display name | Non-unique public display label | Sanitize and validate on both boundaries. |
| Location | Allow permission and coarse data, or skip | Denial clears optional country/region/city and still advances. |
| Role | Select No Role or one current creator category | UI selection is not an official approval workflow. |
| Interests | Client requires at least one; server caps at ten | Server currently accepts an empty list after sanitization; align minimum rules. |
| Profile photo | Upload or skip; attach a draft-bound key | Current upload/download URL lifetimes default to 15 minutes / one hour; photo maximum is configured as 10 MiB. Object verification and abandoned-upload cleanup are incomplete. |
| Guidelines | Explicit acceptance with version/time; promote draft to user and issue session | Legal copy, version governance, and recovery after partial success need release evidence. |

The current age check does not itself establish a complete child-safety program. Similarly, collecting acceptance does not establish legal adequacy of the terms.

## 5.2 Current validation defaults

From `AuthPolicy` and step services: signup draft lifetime is 24 hours; username reservation lifetime is 10 minutes, with draft expiry extension behavior; usernames are 3–30 characters and begin with a letter; passwords are 8–32 characters with uppercase, lowercase, numeric, and symbol requirements; display names are 1–64 characters; country code is capped at three characters; coarse location fields at 80; interests at ten. OTP codes are six digits, resend cooldown is 30 seconds, and maximum failed attempts is five. These are code defaults, not an immutable commercial promise.

Sanitization must not silently convert materially different credentials or identifiers without making the accepted value understandable. Password handling should preserve the intended secret; do not treat it like free-form display text. Server validation remains authoritative even when client controls disable invalid submission.

## 5.3 Draft lifecycle and finalization

Drafts retain per-step data, verification state, and activity/expiry information. Server back-navigation reverses step-owned data instead of merely moving the UI backwards. Completed, cancelled, expired, or out-of-sequence drafts need explicit responses. Not every current step consistently checks wall-clock expiry in the same way; lifecycle enforcement needs consolidation and tests.

Guidelines acceptance creates the committed user and marks the draft complete within a database transaction. Auth-session issuance occurs afterward. Proposed completion: if account creation succeeds but the response or session issuance fails, the user must recover through an existing-account/login or idempotent completion path. A second tap or network retry must not create two accounts. Audit/telemetry failure should not misreport a committed signup as uncommitted.

## 5.4 Existing-member login and verification

The login implementation supports username, email, or phone lookup and a verification continuation where applicable. Pending unverified channels take priority. For reachable verified channels, current login logic can require renewed verification when there has been no successful verification in a 24-hour recency window, or when an explicit logout happened after the last successful verification. With one eligible channel it generates a challenge; with several it offers a channel choice before sending. These are login checks, not proof that an uninterrupted session prompts every 24 hours. Do not describe every login as mandatory MFA: email/phone verification and universal second-factor authentication are different features. The user enters credentials, sees bounded progress, and receives either a session, a verification challenge, a recoverable input error, or a network/server error. Email, phone, and username lookup must not turn database failures into misleading “account not found” results.

Current login distinguishes missing accounts (404) from wrong passwords (401), and trims password whitespace; these behaviors should be reviewed for enumeration resistance and consistency with signup. Password reset, account recovery, identifier changes, and lost-device support are not established as complete end-to-end features in the reviewed code. Proposed completion: specify recovery proof, throttling, notification to existing trusted channels, session revocation, and support escalation before broad release.

## 5.5 Token and session lifecycle

Current code issues short-lived JWT access tokens and rotating opaque refresh tokens, with family/reuse tracking. Default access-token lifetime is 15 minutes. Refresh-family defaults are seven-day idle and 30-day absolute lifetimes; database-session defaults are 12-hour idle and 30-day absolute lifetimes. Maximum concurrent sessions defaults to five. Configurable clock-skew allowance defaults to 120 seconds. The most restrictive applicable check can end a session; a 30-day family limit is not a guarantee of 30 days signed in.

The iOS refresh service schedules renewal about two minutes before expiry, adding up to 60 seconds of jitter. Concurrent callers await one refresh task. Up to three attempts are made for transient failures, with two- and four-second delays; permanent client errors stop retrying. Bootstrap can attempt silent refresh when a session snapshot is missing. Request-level authorization recovery can retry with fresh credentials.

Server refresh rotation uses a transaction and row locking, and JWT middleware checks session revocation. Current tokens use symmetric HS256 signing, not asymmetric RS256. A signing or field-encryption key must never be distributed as a general client capability. Token-family revocation scope should not be confused with revoking every device: separate session operations exist for current, selected, other, or all sessions.

## 5.6 Session management and logout

Protected auth routes expose listing, selected-session revocation, revoke-others, revoke-all, logout, and device-token registration. A session listing can show permitted device metadata without exposing tokens or raw sensitive network identity. Proposed completion: settings must wire these actions into a real device/session-management screen.

The shell’s logout confirmation prevents accidental logout. Client state, persisted access/refresh credentials, private caches, pending account work, and push associations need consistent cleanup. Offline logout requires a local security transition and a controlled later server-revocation attempt; it must not restore the previous session on next launch.

# 6. Profiles, relationships, and private information

## 6.1 Profile as a viewer-dependent projection

Identity lives primarily on the user record; profile-specific records reference the user rather than duplicating all identity fields. The server assembles data according to authenticated viewer identity, relationship state, visibility, and staff permissions. The client must not gain owner/admin information by supplying a requested mode.

The active endpoint is `GET /profiles/:userID/owner`. It validates the path ID and JWT subject and rejects another user’s owner request with 403. It returns identity, a resolved avatar URL, account type, bio, joined date, follower/following/friend counts, and score/progress. Only the owner controller is mounted today.

## 6.2 Target profile visibility matrix

| Viewer mode | Target presentation | Actions / limits | Status |
|---|---|---|---|
| Owner | Identity and permitted private counts/score | Edit identity; manage own content/preferences | Owner read implemented; editing partial/placeholder. |
| Public visitor | Public identity and policy-approved content | Follow/message/report only when allowed | Planned. |
| Private, unapproved visitor | Minimal identity preview | Request access if supported; no private content | Planned; exact preview fields need confirmation. |
| Blocked | Restricted/minimal or unavailable presentation | No prohibited interaction or private reads | Planned; anti-enumeration treatment unresolved. |
| Authorized admin | Permission-filtered profile plus moderation context | Only scoped enforcement; audited access | Planned. |
| Unavailable | Deleted, banned, suspended, or hidden presentation | No stale content or forbidden actions | Planned; public reason disclosure needs policy. |

Friend count, user score, score progress, completion/trust indicators, and internal moderation data must not leak into general public profiles under the newer profile rules. Older root specifications displayed score publicly; this conflict is preserved in the decision register. Public follower/following visibility must be explicitly reconciled with newer documents that call the metrics table owner/admin-only. Table privacy is not itself a final field-level API policy.

Date of birth, private contact identifiers, precise location, credentials, raw storage keys, device/session secrets, and staff evidence must never appear accidentally in public projections. The owner response currently lacks some planned header fields such as a distinct identity-verification state and location display; these are not promised as implemented.

## 6.3 Owner-profile experience

The implemented profile supports loading, loaded, refreshing, and failed states. Pull-to-refresh keeps existing content visible and can fall back to the previous snapshot on failure. Avatar expansion uses an item-bound sheet to keep the URL synchronized with presentation. Identity loads through a feature API client and interactor; the presenter controls selection and navigation.

Profile metrics can fall back to a default object when no metrics row exists. A displayed zero therefore does not prove a real social graph or score pipeline has computed zero. Current `userScore` is derived from `ProfileMetrics.trustScore`; it is not the implemented accumulator described by the score design. The owner service does not yet consume the full planned profile visibility/projection machinery.

## 6.4 Tabs and eligibility

Default creator tab order is Showcase, Collections, Creator Shop, Moodboard, Posts, Reposts, Likes. Current roleless order is Posts, Reposts, Moodboard, Likes. The presenter repairs an invalid selected tab on initial load. All tab bodies currently display placeholder descriptions.

Profile-tab preference tables exist, but current client tabs are derived locally rather than fetched from stored preferences. Planned customization must retain a canonical default, validate allowed tab keys, constrain order/duplicates, and distinguish unavailable entitlement from a deliberately hidden tab. Legacy Groups and Links tabs remain historical; Groups now has its own destination and Links needs a deliberate product decision. Writer-specific Article/Blog presentation is also unresolved rather than silently replacing the coded seven-tab layout.

## 6.5 Edit Profile

Current Edit Profile opens a placeholder. Target identity editing covers display name, bio, and avatar. The larger plan makes Edit Profile a gateway into identity, moodboard editing, and shop management; those subsystems own their internal work.

Proposed completion: load current values, maintain an editable draft, validate, show changed fields, save once, render authoritative accepted values, invalidate identity caches, and restore usable state on failure. Cancel preserves the existing profile. Photo replacement uploads/validates a new asset before committing its reference; failure must not remove a valid old avatar. A saved identity form must not wait for commerce or moodboard implementation.

## 6.6 Relationship graph

Follow, unfollow, friendship request/accept/remove, block, mute, report, and creator post-notification subscription are planned. Relationship sheets exist as entry surfaces; they do not establish a persistent relationship graph. Graph records need uniqueness, directional indexes, prevention of self-relations, explicit request lifecycles, and consistent counts.

Proposed completion: duplicate follows converge to one relationship; reciprocal friend acceptance creates one friendship; a block prevents disallowed profile/post/message reads and writes across every surface; mute changes the requesting user’s experience without granting administrative authority. Privacy transitions must invalidate affected caches and search/feed projections. Notification subscriptions are post-focused under newer plans; old store/live subscription ideas remain deferred.

# 7. Publishing, feeds, and interactions

## 7.1 Content model

Historical product types include general posts, showcase work, and writer articles/blogs. A post has stable identity, author, creation time, text and optional media, and typed fashion metadata. Comments are distinct content entities attached to posts. Reposts reference original content rather than becoming an uncontrolled copy. Collections group work; moodboards express inspiration and composition.

The client has basic domain model scaffolding, but the feed service, route/controller, and many related backend objects are empty or unmounted. Definitions in this section are planned requirements, not claims of working publishing.

## 7.2 Creation and publication

Target flow: open composer → select permitted type → enter text/media → tag/attribute → preview → validate → upload assets → publish → receive committed ID → display in eligible feed/profile surfaces. Creation must not insert a visible item until authoritative success. Drafts and retries need stable operation identity to prevent double publication.

The expanded root specification proposes 280-character feed text and a primary fashion tag with up to three secondary tags. Older brainstorms propose up to three showcase photos. Those values are historical product proposals, not currently enforced publishing contracts. Article length, video support, media limits, edit window, and role eligibility need final approval.

Showcase tags are important to discovery and scoring eligibility. Unknown taxonomy values, missing attribution, prohibited media, or inaccessible referenced objects must fail clearly. A selected creator role does not prove ownership of the work.

## 7.3 Feed surfaces

Global feed is intended to aggregate eligible community work. A friends feed is described as chronological. Personalized ranking is a future dependency, not a prerequisite to prove the core publish/read experience. Proposed first delivery: a stable chronological feed with pagination, refresh, deduplication, privacy filtering, and deletion/takedown handling.

Feed cards should identify author, relevant type/tag, time, follow state, media/text, and available interaction actions. Tapping a truncated metadata chip can reveal the full role/type/tag and secondary tags in a dismissible sheet, as the root specification proposes. Expandable content and comments must preserve a return path and accessible controls.

## 7.4 Interaction correctness

Likes, comments, views, shares, bookmarks, reposts, and rating actions need separate semantics. A repeated tap, retry, or replay cannot create duplicate counts or rewards. Removing an interaction must reverse the appropriate state. Bookmark is private saving unless a later approved rule says otherwise. A comment has its own identity, author, lifecycle, and report controls.

Three-dot menus are planned for report, block, mute, and follow/unfollow, plus owner-only edit/delete where permitted. Edited/deleted/private/taken-down originals must propagate to reposts, saved previews, notifications, and score eligibility. Counters are projections, not independent truths that clients increment permanently.

# 8. Explore, search, taxonomy, and Near You

## 8.1 Discovery scope

Explore should help members find creators and relevant fashion work using text search, creator category, and fashion taxonomy. Early documentation limited Explore to Showcase; later root notes broaden it to anything except Groups. Current Explore interactor validates queries but returns empty arrays, and the shell still opens a placeholder. No functioning search backend is established.

Proposed completion: make searchable entity types explicit, label results by type, apply privacy/takedown/block filters server-side, debounce queries, cancel stale requests, and preserve pagination order. A no-results state is distinct from unavailable network, invalid query, or backend failure. Search suggestions must not reveal blocked/private accounts or private contact identifiers.

## 8.2 Current fashion taxonomy

The client contains 18 interest groups: Streetwear & Urban; Techwear & Outdoor-utility; High fashion & Luxury; Avant-garde & Conceptual; Gothic & Dark; Grunge & Alternative; Cultural; Gender Expression; Colorful & Maximalist; Minimal & Polished; Athleisure & Sport; Vintage & Nostalgia; Outspoken; Romantic & Pastoral; Preppy & Classic; Sustainable & Conscious; Formal & Dress codes; Seasonal & Event contexts. The exact tags are listed in the source appendix.

Signup interests are preferences, not proof that future recommendations work. Post primary/secondary tags and interest selections need a versioned shared vocabulary. The server currently sanitizes interest strings without verifying the full taxonomy membership; client constants alone do not enforce a canonical vocabulary.

The historical prohibition on politics conflicts with the current “Political Fashion” and “Revolutionary” taxonomy tags. Moderation must distinguish fashion expression from prohibited behavior through an explicit approved policy rather than an accidental keyword rule.

## 8.3 Search contexts and location

Group search is intended to live inside Groups; stores, settings, and future contexts may use shared search mechanics with domain-specific authorization and filters. Do not assume that one universal engine or Elasticsearch is necessary before search has real product requirements.

Near You exists as a destination and empty backend scaffolding. Signup currently collects optional coarse country/region/city, not a complete nearby-discovery service. Decision required: what nearby means, location granularity, whether location is displayed, who can discover whom, and protections for young/vulnerable users. Proposed completion: consent, a useful non-location fallback, no precise real-time tracking, and removal from nearby results when permission or discoverability is withdrawn.

# 9. Moodboards and collections

Moodboards are a preserved core creative idea: a profile canvas combining images, GIFs, text, emojis, and possibly stickers, with background color and arrangement. Historical editor behavior includes scale, rotate, layer, move, delete, and zoom. The later profile plan adds drafts, autosave, offline editing, and entry through Edit Profile. Current moodboard backend models/services/migrations remain scaffolding.

Proposed completion: distinguish draft from published revision; store typed asset references and normalized positions; retain attribution/licensing; show upload/progress/error states; limit canvas/asset complexity; support preview on multiple screen sizes; and publish atomically. Loss of connectivity must not turn an unsaved draft into a claimed published board. Reopening or editing on another device needs version conflict handling rather than silent overwrite.

Collections are separately organized bodies of work, not interchangeable with a moodboard. Ownership, public/private availability, content reuse, removal behavior, maximum sizes, and ranking eligibility need explicit contracts. Stylist compositions using other creators’ clothing assets are preserved as a future concept and need permissions and attribution before implementation.

# 10. Messaging, notifications, and presence

## 10.1 Direct messaging

Target messaging is direct conversation, with potential categories for known contacts, message requests, and commerce conversations. Newer profile plans constrain messaging to DMs; group chat is historical/deferred. Sending, thread persistence, membership checks, read state, attachments, and real-time delivery are not delivered by the current empty messaging module.

Proposed completion: derive sender from the authenticated session; authorize thread membership on every read/write; separate pending requests from accepted conversations; enforce block/age/privacy policy; use stable client message IDs for retries; distinguish queued, sending, sent, failed, and read states where supported. A transport acknowledgment is not proof that the recipient read a message.

The brainstorm requests end-to-end encryption and malware/link protection. No complete E2EE protocol or key lifecycle is evidenced. Server TLS or field encryption is not E2EE. Admin app-view access to threads and server-side message inspection conflict with unrestricted E2EE promises. Decision required: encryption architecture, user reporting evidence, staff access model, device backup/recovery, and achievable abuse detection before any confidentiality claim.

## 10.2 Commerce handoff

After a successful purchase, the historical specification proposes a button to contact the creator in a transaction-related DM. The conversation should reference the order without exposing payment secrets or granting unrelated profile access. A dispute may need a separate support channel when direct messaging is blocked. Purchase completion must be verified server-side; a client screen alone is not proof of payment.

## 10.3 Notifications

Planned notifications include likes, comments/mentions, relationship activity, direct messages, subscribed creators’ posts, group activity/tasks/drops, and order events where those products are enabled. Current device-token registration and retry code are foundations; the main notification screen/service and several delivery workers remain placeholders.

Proposed completion: store an in-app notification independently of push delivery; scope recipients; deduplicate repeated business events; honor preferences; redact lock-screen content; update unread state consistently; handle invalid device tokens; and revalidate target visibility when a notification is opened. Push delivery, provider acceptance, device display, and user open are different outcomes.

Online/away/offline presence and manual overrides are historical ideas. No complete presence service exists. Privacy defaults and stale-presence behavior must be decided before launch.

# 11. Fashion groups, tasks, and competitions

## 11.1 Purpose and surfaces

Groups are intended as fashion organizations or creative factions that coordinate work, publish a community board, manage dated tasks, and potentially release shoppable seasonal catalogues. A group has identity, ownership, membership/followers, permissions, content, and status. The brainstorm explicitly suggests waiting until community density makes groups useful. Current group code is mostly empty scaffolding.

Group discovery is separate from general Explore in the newer root specification. Membership and following are different: a follower may view permitted public drops/board content; a member participates in the organization. A private group requires approval under historical plans. Exact public/private behavior remains to be confirmed.

## 11.2 Group roles

| Role | Documented intent | Important unresolved boundary |
|---|---|---|
| Follower | View permitted drops/board; receive configured notifications | Cannot automatically see member list/internal score or management. |
| Member / associate | Participate with assigned custom group role | Posting, task visibility, and member eligibility require a final matrix. |
| Admin | Manage membership and accept/reject requests | Historical caps conflict: two versus three admins. |
| Shop admin | Manage group-shop items | Does not imply general membership or financial authority. |
| Co-owner | Higher organization responsibility | Transfer, removal, and dispute powers require definition. |
| Owner | Ultimate organization stewardship | Ownership transfer, deletion, and abandoned-group recovery need policy. |

The longer root spec proposes 20 members with unlimited followers; the brainstorm proposes 30 associates. These are unresolved limits, not implemented guarantees. Custom task/creative titles should not become arbitrary permission grants.

## 11.3 Tasks and boards

Target tasks include title, description, due date/time, assignment, status, and creator/updater identity. Group tasks can represent clothing drops, shoots, writing deadlines, or other releases. Proposed completion: permission-checked assignment, due-date timezone clarity, completion/reopen history, notification controls, and safe handling of removed assignees. Board content has the same publication, media, takedown, and privacy controls as general content.

## 11.4 Competitions

Historical competitions compare groups’ submitted fashion work across rating categories. Some notes propose a contributed prize pool and winner-takes-all outcome. No competition engine, payout mechanism, fairness system, or dispute process is implemented.

Proposed completion before activation: contest definition, eligibility, entry and voting windows, category weights, anti-collusion measures, ties, withdrawal, moderation, recounts, appeals, and score finalization. Financial competitions additionally require approved jurisdiction/age rules, provider acceptance, custody/payout design, cancellation/refund policy, and clear liability. Preserve the idea; do not market it as available or make a prize-pool service a dependency of the core community.

# 12. Scores, credits, reputation, and leaderboards

## 12.1 Keep distinct concepts distinct

Historical documents mix User Score, Group Score, trust, social credits, leaderboard rank, and store placement. These must be separate concepts. A score measures an approved set of content ratings; trust is a safety signal; rank is position within a defined population/window; credits are a potential rewards balance; store placement is a commercial/discovery decision. The current owner UI reads a trust-score field into its user-score display, which requires product/schema reconciliation.

## 12.2 Documented score-system proposal

`server/OnUserScoreSystem.md` proposes six rating categories, one active rating per post/rater, editable revisions, per-post aggregates, and per-user projections. The source of truth is individual active ratings on eligible official posts. Derived values can be rebuilt; dirty-post and dirty-creator markers trigger recomputation, with reconciliation repairing drift.

Example: rater A gives 42 and rater B gives 30, yielding 72. If A changes 42 to 31, the result becomes 61, not 103. Replayed submissions must not inflate the score. Proposed correctness requirements include unique post/rater keys, authenticated raters, revision conflict checks, atomic rating/dirty-marker writes, and protection from losing updates while workers clear markers. The document’s SQL/pseudocode is illustrative and includes MySQL syntax; it is not a production PostgreSQL migration or implemented scoring service.

Deletion, moderation, role changes, self-rating, collusion, fraudulent accounts, rating withdrawal, and re-eligibility must have explicit recomputation rules. Category names/ranges and weights are not finalized. Older brainstorms mention ten rating categories and 0.001 contributions from likes/comments; preserve those as alternatives, not simultaneously active formulas.

## 12.3 Credits and incentives

The brainstorm proposes one credit per five qualifying interactions and a 500-credit starter reward threshold. It explicitly recognizes that repeated interaction clicks must not earn repeated credit. This is not an implemented wallet or redeemable promise. Rewards need a defined ledger, eligibility, abuse resistance, reversals, expiration, redemption economics, and separation from cash balances. The product should reward useful participation without incentivizing spam or manipulating creative ratings.

## 12.4 Leaderboards and store selection

The root spec proposes separate user/group leaderboards with Top 10, 100, 1,000, and 10,000 views. The brainstorm adds tiers SSS, SS, S, A, B, C to make discovery achievable beyond one global top list. Exact populations, time windows, score thresholds, ties, exposure rotation, and newcomer treatment remain open.

The older global-shop rule features top N creators with at least ten distinct items; the later tier idea modifies the ranking concept. These are planned selection policies, not coded entitlements. Newer profile privacy rules hide score from public profiles, creating a decision about what public leaderboards may reveal. Ranking must not silently disclose private trust or moderation values.

# 13. Commerce and commercial trust

## 13.1 Commerce surfaces

Repository READMEs describe one commerce domain with Profile Store, Group Store, Global Store, and Shopping Bag, sharing pricing, checkout, policies, and domain models. Older CreatorShop/GlobalCreatorStore/Purchases paths coexist with newer scaffolds. These folders express architectural intent; no integrated checkout/store backend is established.

Profile Store is an owner-managed presentation of eligible products. Group Store supports approved organization drops/catalogues. Global Store curates/discovers eligible merchants or products. Shopping Bag consolidates intended purchases; the current sidebar does not yet include a wired bag destination. Avoid separate payment implementations for each surface.

## 13.2 Catalog and seller policy

Historical product fields include image, title, price, category/type, and creator. Physical categories include Tops, Bottoms, Shoes, and Accessories such as hats, scarves, jewelry, and shades. Future catalog requirements include currency, availability, inventory, variants, media order/cover, fulfillment type, seller identity, publication state, and change history. These additions are proposed completion, not existing contracts.

Earlier documents restrict shops to approved official brands; later plans contemplate broader creator categories and commissions. Role selection alone cannot decide merchant approval. Seller checks, authenticity/counterfeit rules, IP complaints, forbidden goods, fulfillment obligations, and suspension/appeal need a written policy.

## 13.3 Purchase lifecycle

Proposed completion: product → bag → authoritative price/inventory check → shipping/tax quote where applicable → payment authorization/capture via selected provider → committed order → confirmation → optional DM handoff → fulfillment → completion/refund/dispute. Never calculate trusted totals solely on the device. Record a purchase-time snapshot so later listing edits do not rewrite what was bought.

Repeated payment callbacks must be idempotent. Out-of-stock after browsing must show a recoverable state. Failed or pending payment must not produce a paid order. A cancelled order must release appropriate inventory. Partial fulfillment, shipping updates, refund policy, seller cancellation, chargebacks, and multi-seller checkout all require approved contracts.

## 13.4 Digital goods and the platform’s own store

Illustration/design commissions are preserved future goods. Delivery evidence, usage license, revisions, acceptance, and refund rules differ from physical clothing. NFTs were brainstormed, not adopted. The platform’s own cosmetic store is distinct from merchant clothing sales and may have different billing requirements. Historic 99-cent animation pricing is a concept, not approved pricing.

## 13.5 Wallet and disputes

A wallet is mentioned in brainstorming, but there is no demonstrated financial ledger or custody design. Do not display a spendable balance until a provider-backed accounting model is chosen. Disputes cover non-delivery, counterfeit/copying allegations, and other conflicts that cannot be solved by blocking. A case needs order/content references, evidence, status, restricted access, a response process, resolution, and appeal. A support/admin roadmap is not proof that disputes can currently be handled.

# 14. Settings, Account Center, Help, and advertising

Settings should eventually expose notification preferences, privacy/discoverability, sensitive-content choices consistent with policy, accessibility/theme preferences where supported, analytics choices, devices/sessions, blocked/muted accounts, and support/recovery. Account Center is intended for account lifecycle and potentially account switching. Help and Learn can explain roles, guidelines, platform mechanics, and support routes. Search within settings is an older documented idea.

Current Settings interactor returns a default state; notification, analytics opt-out, and privacy updates are no-ops. The shell opens a settings placeholder. A toggle that changes only UI state must never be described as a persisted privacy choice. Analytics opt-out must be implemented with clear distinctions between optional product analytics and necessary security/operational records.

AdvertisingPlatform contains empty structure for campaign management, sponsored inventory, targeting, ranking, billing, delivery, review, and safety/fraud. It is a future option. Before activation, define ad labeling, advertiser approval, targeting consent, age/location constraints, frequency caps, budgets, fraud measurement, and moderation. Do not build an auction/billing platform before the community and creator value are demonstrated.

# 15. Trust, safety, privacy, and account lifecycle

## 15.1 Community standards

Original notes prohibit pornography, profanity, trolling, and broad categories of disruptive material, and express an ambition for a clean fashion community. They propose AI screening and immediate enforcement. These are historical ambitions rather than a deployed moderation capability. Fashion context creates hard cases: editorial imagery, cultural expression, swimwear, body diversity, artistic work, text quoting, and political fashion need explicit policy distinctions and an appeal route.

Proposed completion: publish clear prohibitions and context rules; prevent threats, harassment, hate, sexual exploitation, scams, malicious links, spam, and prohibited commercial content; provide report/block/mute controls; keep evidence and reasons; support proportionate reversible restrictions; and offer review/appeal. Automated classifiers should assist triage with quality evaluation rather than become an unsupported promise of perfect instantaneous bans.

## 15.2 Moderation state and cross-surface enforcement

The moderation module has an audit-recording helper; report/restriction DTOs, controller, and routes are empty. A complete system needs report submission, case queues, reason/evidence records, content and account restrictions, expiry, notifications, review, and appeal. Newer profile plans propose account status, banned/hidden flags, moderation status, reason, and restriction expiry; these must converge to a single interpretable lifecycle rather than contradictory flags.

A restricted user must be prevented from the relevant server writes even if the old UI still shows controls. Removed media/content must leave feeds, search, profile tabs, notifications, reposts, shop placements, and caches consistently. Bans should enforce session policy; ending the UI session alone is insufficient.

## 15.3 Privacy and sensitive data

Current users may retain raw email/phone/coarse-location fields alongside encrypted columns. This is not proof that all PII is encrypted end-to-end or that plaintext copies have been retired. Public APIs should return only needed fields; privileged display of contact information needs a lawful/product purpose. Do not follow historical suggestions to distribute a server decryption key to the client.

Date of birth, contact identifiers, location, private relationships, messages, device metadata, audit trails, and uploads need data classification and explicit access/retention rules. Hashing IP/user-agent values reduces direct readability but does not automatically make them anonymous or exempt from privacy obligations.

Proposed completion: data minimization; consent/notice; access/export/deletion handling; processor inventory; secure backups; retention schedules and legal holds; account deletion effects on shared content/orders/messages; and deletion propagation to caches/media/derived analytics where required. Shipping addresses belong to an approved commerce flow, not default public profile identity.

## 15.4 Security foundations and release gaps

Implemented foundations include password hashing, JWT/session logic, refresh-family tracking, owner checks, RBAC primitives, security headers, request correlation, field-encryption utilities, and rate-limit implementations. Auth limiting is disabled by default unless configured. Redis limiting now uses concrete native transport/script code, superseding older notes that it was only an in-memory fallback.

Release-critical gaps include enforcing an intentional production limiting policy, trusted-proxy configuration, safe secret/key rotation, database transport/credentials, upload authorization and content validation, and blocking development storage behavior in production. Missing AWS credentials currently select LocalStorageService independent of environment, while dev routes check provider type only. Explicit production gates must replace “dev only” comments as the safety boundary. Runtime photo uploads are tracked in the reviewed repository and need an approved data-hygiene response.

SOC 2, ISO 27001, and GDPR appear as goals/audit topics. No certification or legal compliance conclusion is established. Engineering tests and internal checklists are evidence inputs, not certifications.

# 16. Internal administration and operations

The proposed admin platform serves Viewer, Moderator, Support Admin, Ops Admin, and Super Admin roles. It includes overview, real-time analytics, population/subpopulation analysis, moderation queues, users, campaigns, feed control, app-view overlays, audit trail, and incidents. Existing telemetry/operations/compliance services are useful foundations; the proposed `/admin/*` platform is not fully mounted or delivered.

Permission examples include analytics read, app-view read, content removal, ban/suspend, soft/hard delete, campaign create/send, force-push, audit read, and permission administration. The server must enforce these independently of hidden UI controls. The design calls for staff SSO/MFA, step-up for risky actions, reason codes, idempotency, immutable evidence, and dual approval for irreversible/high-impact operations. These are target controls, not confirmed deployed staff identity systems.

Admin app-view should show a normal entity plus permission-filtered moderation context. It must not become unrestricted browsing of private messages or PII. Sensitive access needs purpose and audit. Analytics examples in the admin document use illustrative numbers; they are not Muses traction.

Campaign flow is draft → preview → audience selection → schedule/send → delivery observation or cancellation, respecting preferences, exclusion rules, caps, and timezone. Feed force-push is explicitly a one-time move to the top, not a sticky pin; ordinary ranking resumes. Deleted/private-ineligible/taken-down content must remain ineligible. The proposal includes per-post cooldown and elevated approval thresholds, not permission to bypass safety.

The admin proposal’s freshness and latency SLOs are targets requiring measurement. Incident/deployment records, alerting destinations, retention, and health endpoints exist in source, but operational staffing, recovery exercises, and production service levels were not verified.

# 17. Technical architecture and data ownership

## 17.1 Client and server responsibilities

The SwiftUI client composes feature views using presenters/interactors/routers, feature assemblies, a dependency container, shared session/navigation, networking extensions and typed DTOs, Keychain-backed credentials, theme/layout components, and PlatformCore services. Feature code may exist without the shell using it. Shared BasePresenter is adopted widely; some interactors do not follow all plan conventions. A reusable class is not a feature completion criterion.

The Vapor server configures PostgreSQL through Fluent, migrations, middleware, service bindings, storage, and mounted route collections. Current public registration includes auth, media, telemetry, system, and health, plus starter index/hello routes. Auth has its own protected session subset. Top-level authenticated registration mounts operations, compliance, and profiles. The database is PostgreSQL in code, despite MySQL references in historical notes.

A protected request flows through configured middleware to authentication/authorization and the controller, then a service and database/storage operation, response mapping, and client state update. Individual controllers may impose additional scope/ownership checks. “Public registration” alone does not prove every endpoint inside a collection is anonymously readable; endpoint-level guards must be examined.

## 17.2 Data ownership map

| Domain | Current evidence | Target ownership |
|---|---|---|
| Identity | User, signup drafts/challenges, reservations | Auth owns credentials/verified identifiers; profile projects public identity. |
| Sessions | Sessions, refresh families, session audits, device tokens | Auth/session services own issuance, rotation, and revocation. |
| Profiles | Profile, metrics, tab preference migrations/models | Profile owns visibility/preferences; metrics derive from authoritative domains. |
| Relationships | Mostly planned/placeholder | Directional follows/blocks/mutes, reciprocal friendships, pending requests. |
| Content | Client basic models; backend feed/social scaffolding | Posts/comments/ratings own truth; feeds/profile tabs are filtered reads. |
| Media | StorageService, S3/local implementations, draft photo keys | Media owns asset validation/lifecycle; callers own attachment permissions. |
| Commerce | Surface/domain scaffolds | Catalog/order/payment snapshots and ledgers under one commercial domain. |
| Telemetry/operations | Streams, attempts, traces, errors, audits, incidents/deployments | Operational evidence; not the source of truth for orders, messages, or social rights. |
| Staff access | RBAC primitives, proposed admin platform | Distinct privileged identity and purpose-limited actions. |

## 17.3 Cache and offline semantics

ProfileOwnerService accepts an optional cache, but OwnerProfileController does not pass it. Current owner loading therefore does not establish an active server profile cache. Plans propose roughly 15-minute identity caching and background refresh for counts. Signed avatar URLs have expiry; cache lifetime must be shorter, and expired URLs need renewal. Viewer-specific private projections must never share a public cache key.

An in-memory OfflineQueue exists, but it does not survive process termination and is not a universal durable offline workflow. Persistent telemetry/error outboxes are separate. Proposed completion: define offline policy per operation. Read cached permitted content with a stale indicator; preserve drafts; retry idempotent eligible work with bounded backoff; do not blindly queue payments, destructive admin actions, or permanent auth failures. Logout/account switching clears or quarantines account-bound work.

## 17.4 Observability and reliability

Features emit cataloged telemetry through InfrastructureTelemetry/AnalyticsEngine, privacy filtering/sampling, and a persistent outbox. Batch delivery reaches server telemetry ingress, validation/enrichment/persistence stages, and operational reporting. Error classification, breadcrumbs, crash/error stores, request correlation, audit writers, and alert destinations support diagnosis.

Telemetry should answer concrete questions: where signup fails, whether refresh recovers, why uploads fail, how long profile loading takes, whether posts/messages/orders reach completion, and whether safety enforcement succeeds. Security audits and business truth must not disappear through ordinary analytics sampling. Catalog completeness and report-generation checks do not establish user-feature correctness.

## 17.5 Client compatibility and update behavior

The server exposes `/system/version-gate`; the client compares its version with a minimum required version and can present an update alert. Network failures, non-200 responses, and malformed manifests fail open so launch is not blocked by a bad manifest. The current App Store URL contains a placeholder app ID, and presenting an alert does not prove that unsupported-client API access is prevented. Proposed completion: configure a real store destination, test version parsing, define critical compatibility behavior on the server, and distinguish forced updates from recommendations.

## 17.6 Build and release evidence

Existing CI includes server build/tests and substantial Python governance/telemetry checks. It lacks a visible iOS build/test job in the reviewed workflows. Push filters name `main` and `work`, not the current default branch; no Actions runs were returned for the reviewed head in the earlier check. Before release, demonstrate clean iOS/server builds, a fresh-database migration, DTO/route parity, configured delivery/storage, backup recovery, and the user journeys actually offered.

# 18. Detailed case-by-case behavior register

The following is the completion contract. “Current” rows describe source behavior; “Target” rows are proposed acceptance criteria for planned/incomplete paths and require product acceptance. Every failure response should be understandable without exposing internal secrets. Common transition states are idle, validating, submitting, success, retryable failure, permanent rejection, cancelled, stale, and unavailable; only relevant states should appear in each UI.

## 18.1 Entry, signup, and sessions

| ID | Trigger / condition | Expected response | Basis |
|---|---|---|---|
| A01 | First launch, no credentials | Show landing/login/signup; do not invent a session | Current architecture. |
| A02 | Valid restorable session | Hydrate session and enter shell without duplicate root reset | Current. |
| A03 | Snapshot missing but refresh token exists | Attempt silent refresh before discarding credentials | Current source. |
| A04 | Under minimum age | Reject signup before account creation with an appropriate explanation | Current minimum 13; policy expansion pending. |
| A05 | Email method with phone payload, or inverse | Reject contradictory identifier payload | Current SignupDraftService. |
| A06 | Identifier already belongs to an account | Offer login/recovery path; avoid duplicate account | Current conflict response; recovery UI target. |
| A07 | Wrong OTP | Count failed attempt; preserve channel/draft context | Current policy foundation. |
| A08 | Expired or exhausted OTP | Require a fresh challenge; do not accept old code | Target verified through integration tests. |
| A09 | Resend before cooldown | Preserve server-authoritative countdown; no extra send | Current cooldown foundation. |
| A10 | Resend succeeds | Refresh challenge/timing; reject obsolete code under defined policy | Target. |
| A11 | Network drops after submit | Preserve input, report uncertain result, reconcile before retry | Target. |
| A12 | Username held by another draft | Show unavailability; allow another name or later retry | Current reservation checks. |
| A13 | Back to earlier signup step | Use server rollback and restore valid subsequent state | Current back endpoint; regression coverage required. |
| A14 | Expired/cancelled/completed draft | Stop mutation and offer appropriate restart/recovery | Target consistent across all step services. |
| A15 | Location denied or skipped | Clear optional location and continue | Current. |
| A16 | No role selected | Require explicit choice; No Role is a legitimate choice | Current UI semantics. |
| A17 | Arbitrary role string from modified client | Reject outside canonical enum | Target; current sanitizer is insufficient. |
| A18 | Zero interests | Disable client continue and reject consistently server-side | Client current; server target. |
| A19 | More than ten sanitized interests | Reject with limit explanation | Current server cap. |
| A20 | Photo skipped | Advance without fabricated asset | Current. |
| A21 | Photo key belongs to another draft | Reject attachment regardless of visible UI state | Current prefix/draft validation. |
| A22 | Terms/guidelines not accepted | Do not finalize signup | Current explicit acceptance foundation. |
| A23 | Duplicate finalization or lost success response | Resolve to one account and recoverable session | Target idempotency/reconciliation. |
| A24 | Background auth event during signup | Preserve unauthenticated stack when root already landing | Current coordinator fix. |
| A25 | Several requests need refresh simultaneously | Await one shared refresh result | Current client gate. |
| A26 | Refresh network/5xx failure | Bounded transient retry; no endless loop | Current three attempts. |
| A27 | Refresh permanently rejected/revoked | Stop retries and move to valid signed-out state | Current intent; caller behavior requires integration proof. |
| A28 | Previously rotated token replayed | Enforce family policy, audit reason, require recovery | Current server foundation; exact device scope must be explicit. |
| A29 | Access JWT valid but session revoked | Reject protected request | Current middleware change. |
| A30 | Logout cancelled | Keep session and current navigation | Current shell behavior. |
| A31 | Logout confirmed offline | Clear local access and reconcile revocation later safely | Target. |
| A32 | Revoke other device / all devices | Enforce exact selected scope and update UI from server truth | Current API; settings UI target. |

## 18.2 Profiles, privacy, and discovery

| ID | Trigger / condition | Expected response | Basis |
|---|---|---|---|
| P01 | Own profile loads | Render accepted identity/count/score snapshot | Current owner path. |
| P02 | Another user’s owner endpoint requested | 403; no owner DTO leak | Current JWT-subject check. |
| P03 | Invalid path identifier | 400; no raw database error | Current. |
| P04 | Initial load fails | Error state with appropriate retry option | Current client. |
| P05 | Refresh fails with existing snapshot | Keep existing content rather than blank screen | Current. |
| P06 | Avatar signing fails | Use default avatar; profile still loads | Current service. |
| P07 | Signed avatar URL expires | Renew permitted URL; do not persist permanent broken image | Target. |
| P08 | Roleless profile entered | Show Posts, Reposts, Moodboard, Likes | Current order. |
| P09 | Selected creator tab no longer allowed | Select a valid fallback, including after refresh/role change | Initial load current; other transitions target. |
| P10 | Open Edit Profile today | Placeholder only; do not imply save exists | Current. |
| P11 | Edit identity then cancel | Discard/confirm unsaved work; leave committed identity unchanged | Target. |
| P12 | Save identity succeeds | Update visible data and invalidate relevant caches | Target. |
| P13 | Save conflict from another device | Show fresh version and retain editable changes | Target. |
| P14 | Private profile, unapproved visitor | Return only approved minimal projection | Planned. |
| P15 | Blocked visitor or blocked target | Enforce policy across profile, content, search, and messaging | Planned. |
| P16 | Target becomes unavailable while open | Replace cached actionable view safely | Target. |
| P17 | Duplicate follow/friend acceptance | One canonical relation and correct projected counts | Target. |
| P18 | Search returns empty | Clearly show no results, distinct from error/offline | Target; current interactor returns empty stub. |
| P19 | Query changes before response | Cancel/discard stale response; avoid wrong results | Target. |
| P20 | Permission withdrawn for Near You | Remove location discovery eligibility without breaking app | Target; feature planned. |
| P21 | Account changes on device | No private data, cache, or queued operation from prior account | Target. |
| P22 | Public profile requests metrics | Never return private friend/score/trust/completion fields | Newer planned privacy rule. |

## 18.3 Content, media, and social actions

| ID | Trigger / condition | Expected response | Basis |
|---|---|---|---|
| C01 | Double tap Publish / retry | Create one committed post | Target. |
| C02 | Upload succeeds, publish fails | Retain retryable draft and later clean orphan media | Target. |
| C03 | Fake MIME type or oversized image | Verify bytes/size before final attachment | Target; current declaration whitelist is not enough. |
| C04 | Draft exists but caller lacks proof of ownership | Deny upload/attachment; UUID knowledge alone is not sufficient | Target hardening of public draft media flow. |
| C05 | Missing production storage credentials | Fail startup; dev routes remain unavailable | Target; current fallback is unsafe. |
| C06 | Page contains previously loaded post | Deduplicate by stable ID; preserve scroll continuity | Target. |
| C07 | Post deleted/private after feed fetch | Remove/restrict upon reconciliation, including repost previews | Target. |
| C08 | Repeated like/bookmark/repost request | Converge to intended state; no inflated count/reward | Target. |
| C09 | User edits rating 42 → 31 with other rating 30 | Aggregate becomes 61 | Documented score proposal. |
| C10 | Stale rating revision | Reject stale write and return reconciliation path | Documented score proposal. |
| C11 | Rating worker retries | Deterministic rebuild; no double accumulation | Planned. |
| C12 | Post loses eligibility | Recompute post/creator totals and derived placement | Target. |
| C13 | Moodboard edited offline | Save local draft; do not label it published | Target. |
| C14 | Conflicting moodboard revisions | Preserve work and request conflict resolution | Target. |
| C15 | Unauthorized asset reused | Block reuse or require approved permission/attribution | Target. |
| C16 | Report submitted twice | Deduplicate appropriately; retain evidence and status | Target. |
| C17 | Content is taken down | Remove from all affected reads and reject new prohibited writes | Target. |

## 18.4 Messaging, groups, commerce, and staff

| ID | Trigger / condition | Expected response | Basis |
|---|---|---|---|
| X01 | Non-member requests DM thread | Deny without message body disclosure | Target. |
| X02 | Message send retried | One message for stable operation ID | Target. |
| X03 | Stranger contacts user | Apply request/privacy/age policy before inbox placement | Planned. |
| X04 | Recipient blocks sender | Enforce send/read policy and preserve permitted evidence | Target. |
| X05 | Push arrives for removed/private target | Show safe unavailable state after authorization check | Target. |
| X06 | Device token invalid | Retire/update token without endless sends | Target. |
| X07 | Group follower requests internal member list | Enforce group-role policy | Historical root intent. |
| X08 | Admin membership request retried | One membership decision with audited actor | Target. |
| X09 | Group assignee leaves | Retain task history; mark/reassign owner under policy | Target. |
| X10 | Seller changes price while bag open | Requote and request confirmation before payment | Target. |
| X11 | Stock disappears before checkout | No oversell; explain and permit bag adjustment | Target. |
| X12 | Payment provider callback repeats | One financial/order transition | Target. |
| X13 | Payment pending/fails | Never show paid order prematurely | Target. |
| X14 | Paid order followed by blocked DM | Order/support access follows independent authorization | Target. |
| X15 | Refund/dispute opened | Track case and financial state; do not erase order evidence | Target. |
| X16 | Unprivileged account invokes admin write | Reject server-side regardless of client route | Proposed admin control. |
| X17 | High-impact staff action | Require scoped permission, step-up/approval where specified, and audit | Proposed admin control. |
| X18 | Force-push targets taken-down/private-ineligible post | Deny; ranking override cannot bypass visibility | Proposed admin rule. |
| X19 | Campaign cancelled while sending | Defined stop boundary and accurate sent/unsent status | Target. |
| X20 | Account deletion requested | Apply verified lifecycle, retention/hold rules, and cross-system cleanup | Target. |

# 19. Reconciliation and decision register

These items are not missing text that can honestly be filled with a guess. They are choices that materially change the product. The historical alternatives remain preserved in the appendices.

| Decision | Conflicting / incomplete evidence | Working interpretation and required resolution |
|---|---|---|
| D01 Roles | One/two/main+sub roles; permanent/support-only versus later-editable copy | Current one category plus No Role; founder to approve change workflow and official-review policy. |
| D02 Account limits | Two per phone versus unlimited accounts; current duplicate identifier rejection | Do not promise multi-account sharing until schema and policy agree. |
| D03 Public score | Older profile public score versus newer owner/admin-only metrics | Follow private projection boundary now; approve distinct public leaderboard metric if desired. |
| D04 Trust versus user score | Current display derives from trustScore; rating proposal is different | Separate safety trust and creative reputation before score release. |
| D05 Header and tabs | Older banner/Groups/Links/Blogs versus newer no-banner seven tabs | Current no banner and role-dependent tabs; resolve Writer/articles and external links. |
| D06 Navigation | Older Profile/Groups tabs versus current Messages and sidebar | Document actual shell; founder to approve final information architecture. |
| D07 Signup contacts | Both required versus email-or-phone implementation | Current chosen identifier; decide whether/when a second channel is required. |
| D08 Interest rules | Client minimum one, server only maximum ten | Align minimum and taxonomy membership server-side. |
| D09 Content limits | 280 characters, three images, up to three subtags are historical proposals | Approve per-type limits, article format, video, and edit window before publishing API. |
| D10 Rating model | Six versus ten categories; likes/comments weights; credits mixed with scores | Finalize independently versioned rating, rank, trust, and reward definitions. |
| D11 Groups | 20 members versus 30 associates; two/three admins | Approve permission matrix, caps, follower visibility, ownership lifecycle. |
| D12 E2EE | Brainstorm confidentiality versus proposed admin thread app-view | Choose verifiable encryption/reporting/staff-access model; no E2EE claim today. |
| D13 Political content | Old broad exclusion versus Political Fashion interest tag | Publish context-aware standards consistent with product taxonomy. |
| D14 Shops | Approved brands only versus broader creator commerce | Define seller/verification eligibility, provider, fees, fulfillment, and disputes. |
| D15 Rewards/money | Credits, wallet, NFTs, prize pools, cosmetic purchases | Separate speculative options; approve legal/financial model before activation. |
| D16 Location | Signup permission exists; nearby product undefined | Define precision, discoverability, minors, revocation, and retention. |
| D17 Profile counts | Public follower/following versus private metrics-table wording | Approve field-level DTO policy; never ship raw metrics object. |
| D18 Architecture privacy | Plan suggests encrypted fields sent to clients with keys | Do not distribute server keys; define authorized server projection instead. |
| D19 Compliance/performance | Audit names/SLOs/scaling claims in docs without operational proof | Treat as goals until evidence establishes them. |
| D20 Launch scope | Expansive platform vision versus partial core journey | Approve a minimum complete, safe user loop and defer unrelated systems. |

# 20. Delivery sequence and completion gates

This is a proposed sequencing update, not an approved schedule, budget, or repository modification. It responds to the concern that general systems work can crowd out the main app.

## 20.1 Gate A — Safe, reliable entry and owner profile

Demonstrate signup with both supported method branches, verification/resend/expiry, back-navigation, explicit legal acceptance, session restore/refresh/revocation, and owner-profile loading. Close production credential/storage defaults, canonical role/interest validation, upload ownership/content validation, and tracked runtime-data hygiene. Add meaningful iOS/server integration evidence. Complete identity editing independently of the shop/moodboard subsystems.

Success means a new member can join, remain signed in through ordinary lifecycle changes, view and edit their own identity, and sign out safely, with understood errors and no owner-data exposure.

## 20.2 Gate B — Minimum social value

Deliver create post → persist → paginated feed → profile post list, with delete-own-content, privacy filtering, basic report/block enforcement, and media lifecycle. Use chronological retrieval until measurement justifies ranking complexity. Then add follow/public-profile discovery and message requests only with their required authorization/safety behavior.

Success means users can exchange actual permitted fashion content and the team can remove abuse. A feed placeholder, empty successful search, or no-op privacy toggle does not pass.

## 20.3 Gate C — Creative identity and useful discovery

Build showcase/collections/moodboard slices when each has a complete creation/read/edit lifecycle. Add taxonomy search and measure discovery quality. Resolve scoring/public visibility and prove rating correctness before connecting scores to distribution. Do not treat a zero-filled metric ring as a functioning reputation product.

## 20.4 Gate D — Collaboration and commercial value

Activate groups when community demand supports them, then tasks/releases. Build commerce only after seller eligibility, provider/fulfillment/refund/dispute decisions are approved. Profile/group/global stores share the same underlying checkout. Financial competitions, wallets, ads, and NFTs stay separate later decisions.

## 20.5 Infrastructure proportionality rule

A new shared subsystem must support the next named user journey, a demonstrated safety/security obligation, or a measured operational constraint. Keep existing useful foundations; pause additional telemetry closure bureaucracy, custom transport expansion, generalized ranking/search/offline engines, and broad advertising frameworks until needed. Prefer small contracts and integration evidence over horizontal file creation.

## 20.6 Evidence required to call a feature complete

A feature is complete only when its entry point is wired, loading/empty/error/success states work, server authorization and validation are exercised, mutations persist and retry correctly, privacy/safety effects propagate, user-visible state reconciles after restart/refresh, telemetry supports diagnosis, and relevant tests/builds pass. Production capabilities additionally need configured providers, secrets/transport, recovery/rollback, and a staffed operational process.

Suggested product validation measures are onboarding completion by step, time to first useful profile/post, creator publishing retention, discovery-to-follow conversion, meaningful reciprocal interaction, report resolution quality, and later merchant conversion/refund rates. They are proposed measures, not existing operating results. No user counts, revenue, conversion rates, performance results, or funding assumptions have been invented.

# 21. Glossary

**Account type:** creator identity category, distinct from permission role. **Projection:** a response assembled for an authorized viewer, containing only permitted fields. **IDOR:** access to another person’s object by manipulating its identifier. **JWT:** signed short-lived access credential. **Refresh family:** linked rotating refresh credentials subject to replay/lifetime controls. **Canonical truth:** authoritative stored state from which read models are derived. **Idempotency:** retrying the same operation does not create duplicate effects. **Eventual consistency:** derived reads converge after the underlying write. **Reconciliation:** comparing/rebuilding derived values to repair drift. **SLO:** measured service objective, not a guarantee established by its presence in a document. **E2EE:** encryption that keeps message content unavailable to intermediaries; ordinary transport encryption is different. **RBAC:** server-enforced role/permission access control. **Takedown:** restriction/removal of content through a defined safety/legal process. **No Role:** supported general-member category. **Showcase:** planned portfolio-oriented creative post surface. **Moodboard:** planned editable inspiration composition. **Global Store:** planned marketplace/discovery surface rather than a separate payment system.


# 22. Source and implementation reference map

All repository references below are pinned to the reviewed commit. Source documents can contain outdated implementation claims; the expanded specification reconciles them rather than treating every historical statement as current. Full original PDF pages follow this section in the preservation master.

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

This inventory records every documentation source identified by extension (.md, .txt, .rtf, .pdf), including coding rules, logs, generated reports, historical notes, and small module READMEs. File presence is not an endorsement of its accuracy or instructions. Images, HTML/Swift UI mockups, JSON catalogs, Python tools, workflows, and source declarations were separately inventoried for implementation context. Duplicate ideas are preserved without being counted as separate delivered features.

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

This is the client taxonomy, not proof that server vocabulary membership is enforced or recommendations are delivered.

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

| Original feature/idea | Treatment in this expansion |
|---|---|
| Global feed, Explore, Profile, Settings | Sections 4, 6–8, 14; current shell distinguished from historic navigation. |
| Signup/login, guidelines and roles | Sections 3 and 5; current email-or-phone draft sequence and contradictory account rules made explicit. |
| Groups, tasks, competitions | Section 11; roles/caps conflicts and financial competition decisions retained. |
| DMs, notifications, commerce DM handoff | Section 10; encryption and request/privacy choices retained. |
| Profile/global shops and app store | Section 13; seller eligibility, fees, categories, cosmetics, digital goods preserved. |
| Showcase, Blogs, Posts, Reposts, Likes | Sections 6–8; Writer/articles and historical tab conflicts retained. |
| Moodboard images, GIFs, emoji, stickers and examples | Section 9 plus unchanged original PDF pages. |
| Scores, leaderboards, credits and tiers | Section 12; separate concepts, formulas, visibility, and pending decisions. |
| Header image, Links, Groups tab | Preserved as historical; newer no-header and tab rules explicitly documented. |
| NFTs, wallet, premium edit, resellers, AI integrations | Sections 2, 9, 12–15; future options with no unearned implementation claims. |
| “Always visible” navigation bar and multi-account assumptions | Sections 3–4; current behavior and unresolved limits shown. |
| Empty Actions, settings and lifecycle sections | Completed through the behavior register and product contracts, marked as proposed where necessary. |

## Additional retained concepts

AI appears in brainstorming for fashion classification, discovery, useful creative assistance, and moderation. These are future product hypotheses: no AI provider, inference service, evaluated quality, consent model, or cost profile is established. Any adoption needs a named user benefit, human review/error paths where appropriate, rights over processed media, privacy constraints, evaluation against representative fashion content, and a bounded cost/latency budget. Do not make generic AI infrastructure a prerequisite for core publishing.

Historical official-role application ideas request social/portfolio proof (examples include five garments/looks or ten modeling pictures), continuing release cadence, and possible expansion to photographers/creative directors/resellers. Those numeric examples and roles are not current signup requirements or verified approval systems. Existing external-shop integration and scheduled product release dates are also retained future options. Decide these in a seller/creator policy rather than enforcing fragments of old brainstorming.

# 23. Preservation appendices and handoff

The preservation-master PDF appends, in order: A — the exact uploaded 2023 specification (14 pages); B — the repository’s longer Formal_App_Spec.pdf; C — the repository’s App Brainstorm.pdf. Their historic statements, images, examples, and unfinished placeholders remain unchanged. Read the expanded sections and decision register for present interpretation. Historical illustrative analytics, thresholds, architecture snippets, and scaling claims are not current operating evidence.

The accompanying source manifest records SHA-256 hashes for the original PDFs and all 81 repository documentation sources, plus implementation inventory totals and the reviewed commit. This enables future reviewers to distinguish this baseline from later changes. The editable companion contains extracted text from the historical PDFs; layout and visual fidelity belong to the preservation master.

Founder review should resolve the decision register, confirm proposed completion behaviors, approve launch scope, and commission execution tests for the offered journeys. No deployment, repository change, feature removal, or external publication is implied by this document.
