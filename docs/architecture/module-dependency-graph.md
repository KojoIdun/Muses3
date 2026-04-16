# Module Dependency Graph

## Backend Modules

```
SharedDomain (no dependencies)
    ↑
Auth ←→ Profiles (bidirectional via SharedDomain DTOs)
    ↑
Feed → Profiles
     → SharedDomain

Groups → Auth
       → Profiles
       → Feed
       → SharedDomain

Commerce → Auth
         → Profiles
         → Groups
         → SharedDomain

Notifications → Auth
              → Profiles
              → Groups
              → SharedDomain

Messages → Auth
         → Profiles
         → SharedDomain

Search → Profiles
       → Groups
       → SharedDomain

Telemetry (no module dependencies - reads from all via DB)
Analytics (no module dependencies - reads from all via DB)
```

## iOS Features

```
Domain (Identifiers, Models, Common) - no dependencies

Authentication (Login, Signup, Verification)
    → Domain
    → Infrastructure/Networking
    → PlatformCore

Feed
    → Domain
    → Infrastructure/Networking
    → PlatformCore

Profiles
    → Domain
    → Infrastructure/Networking
    → PlatformCore

Groups → Domain, Feed, Profiles
Commerce → Domain, Profiles, Groups
SearchDiscovery → Domain, Profiles
SocialGraph → Domain, Profiles
```

## Rules
- No circular dependencies between modules
- SharedDomain may be imported by any module
- Feature modules must not import each other directly
- All cross-module communication goes through SharedDomain protocols/DTOs
