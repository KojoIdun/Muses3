# Commerce module structure

Commerce remains a single bounded context, split by product surface and shared workflow services.

## Surface subdomains
- `ProfileStore/` — commerce shown inside an official user profile.
- `GroupStore/` — commerce shown inside a group page.
- `GlobalStore/` — global marketplace browsing and discovery.
- `ShoppingBag/` — cart/bag workflows from the main app sidebar.

## Shared subdomains
- `Domain/` — shared commerce entities/value objects/contracts.
- `Pricing/` — price calculation, taxes, discounts, currency logic.
- `Checkout/` — payment/checkout orchestration used by all surfaces.
- `Policies/` — authorization, eligibility, and compliance rules.

## Observability guidance
Continue to emit telemetry with the single module name `commerce` and attach `surface=profile|group|global|bag` metadata for segmentation.
