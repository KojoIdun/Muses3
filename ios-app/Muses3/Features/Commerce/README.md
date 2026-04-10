# Commerce feature structure

Commerce stays under one top-level feature with surface-focused folders and shared workflow components.

## Surface features
- `ProfileStore/`
- `GroupStore/`
- `GlobalStore/`
- `ShoppingBag/`

## Shared features
- `Domain/`
- `Pricing/`
- `Checkout/`
- `Policies/`

## Instrumentation guidance
Use module `commerce` for telemetry and include `surface=profile|group|global|bag` metadata so analytics can segment flows without splitting ownership.
