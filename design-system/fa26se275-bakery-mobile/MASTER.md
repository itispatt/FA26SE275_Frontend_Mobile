# BakeAI Mobile — Design System (MASTER)

Source of truth for visual decisions in the Flutter app. This is the **Flutter translation** of the web app's
design system (`FA26SE275_Frontend/design-system/fa26se275-bakery/MASTER.md`, theme "Kinfolk Lab & Atelier") —
not an independent palette. Every screen references the tokens in `lib/core/theme/` instead of re-deriving
colors, spacing, or type choices. Page-specific deviations go in `pages/<screen>.md` and override this file for
that screen only.

## Product

BakeAI mobile = the **Guest/Customer** slice of the bakery platform (see `project_context.md` — mobile has no
Admin/Manager/Staff/BakerStaff role; those are web-only). Flow: Guest landing → Register/Login/Forgot password
(OTP) → Customer shell (5 tabs: Home, Recipes, AI Scan (hero center tab), Shop, Profile) → Recipe detail /
bookmarks / baker-staff profile, AI ingredient-scan flow, Shop → Product detail → Cart → Checkout → Order
history/detail, Notifications, Loyalty history, Request quote.

## Theme — mirrored from web `globals.css`

Implemented in `lib/core/theme/app_colors.dart`. Web tokens are OKLCH; Flutter uses the sRGB hex equivalents
already converted there. **Never hardcode a `Color(0x...)` or a raw `Colors.red`/`Colors.green`/etc. in a
screen or widget** — add/extend a token in `app_colors.dart` instead.

| Token (Dart) | Hex (light) | Role |
|---|---|---|
| `background` / `foreground` | `#FFFFFF` / `#1F1B1A` | page base (Espresso Roast) |
| `primary` | `#9C4A2F` | primary actions, active nav/tab (Toasted Terracotta) |
| `secondary` | `#FEA047` | secondary emphasis (Amber Honey) |
| `accent` | `#4C6954` | tertiary emphasis, trust/verification (Precision Sage) |
| `muted` / `mutedForeground` | `#F5ECEA` / `#55433D` | subdued surfaces, disabled fills |
| `destructive` | `#BA1A1A` | destructive actions, error states, "danger" status |
| `success` | `#3E6B42` | success status, positive trend/credit — **added in this audit**, verified against `FA26SE275_Frontend/src/lib/statusStyles.ts` `CHART_HEX.success` (do not re-derive from the raw OKLCH values in `globals.css` — see Known gaps) |
| `border` / `input` / `ring` | `#E8E2D9` / `#F4EFEB` / `primary` | dividers, field chrome, focus |
| `sidebar*` | surface-container-low family | bottom nav — plays the structural role of the web sidebar |

Dark-mode hex values exist as `*Dark` constants in `app_colors.dart` but are **not wired into an `AppTheme.dark`
yet** — light mode only is in scope today. Don't build a dark-mode screen path until that lands.

**Status/semantic color:**
- Order status → `AppBadgeVariant` via `OrderStatusBadge` (`lib/shared/widgets/order_status_badge.dart`) — this
  is the Flutter equivalent of web's `STATUS_TONE_CLASS`. Add new order states there, not inline.
- Any other success/positive-vs-neutral indicator (credit/debit, trend) → `AppColors.success` /
  `AppColors.mutedForeground`, never `Colors.green`/`Colors.red` directly.

## Typography

- `AppTypography.sans(...)` — Inter (`google_fonts`), the app default, mirrored 1:1 from web's `--font-sans`.
  Used automatically via `AppTypography.textTheme()` → every `Theme.of(context).textTheme.*` style. Use for
  **all** UI text, forms, lists, prices, quantities, product copy — Inter's tabular figures keep prices legible
  at small sizes, which is why it stays the body/number font regardless of the heading choice below.
- `AppTypography.display(...)` — **Poppins SemiBold**, an **intentional mobile divergence** from web's
  `--font-display` (Calistoga). Product decision (2026-11-25): mobile wants its own heading identity rather
  than mirroring web's editorial serif — common ecom pattern of pairing a neutral body font (Inter) with a
  friendlier, rounder display font (Poppins) for banners/headings. **Marketing/onboarding headings only** (guest
  landing hero copy, welcome/empty-state illustrations with a headline) — never inside list/detail/form screens
  (cart, orders, profile, prices, quantities). Default weight `semibold` (Poppins reads thin at `normal` for a
  hero heading).
- Do not reintroduce Calistoga on mobile, and do not change web's Calistoga to match this — they are allowed to
  diverge on the heading font only; every other token (color, spacing, radius, body font) still mirrors web 1:1.
- Scale: `AppTypography.xs/sm/base/lg/xl/xl2/xl3/xl4` mirror Tailwind's `text-*` sizes 1:1 — don't introduce a
  one-off literal `fontSize:` value; extend the scale if a new size is genuinely needed.
- Weights: `AppTypography.normal/medium/semibold/bold` (w400/w500/w600/w700) — reuse these constants instead of
  a bare `FontWeight.w*` literal when the weight is semantic (e.g. "emphasis" = `semibold`).

## Spacing & Radius

- `AppSpacing.*` (`xs`4 / `sm`8 / `md`12 / `base`16 / `lg`24 / `xl`32 / `xxl`40 / `xxxl`48 / `huge`64) mirrors
  Tailwind's default scale. `AppSpacing.screenPadding` (=`base`) is the standard page horizontal padding.
- `AppRadius.*` (`sm`/`md`/`lg`/`xl`/`xxl`/`xxxl`/`xxxxl`/`full`) mirrors the web's `--radius` scale
  (`lg` = 12.0 = the web's `--radius` base = default card/control radius). Use `AppRadius.full` for pills/badges.
- No Flutter equivalent of the web's `gap-6` page-wrapper convention exists as a constant yet — screens build
  their own `Column`/`Padding` nesting. Follow whichever sibling screen in the same feature folder already does
  (e.g. `customer_profile_screen.dart` for a simple list page, `customer_shop_screen.dart` for a grid+filter
  page) rather than inventing new spacing per screen.

## Components

- Shared widgets live in `lib/shared/widgets/` (`AppButton`, `AppBadge`, `AppLogo`, `AppBottomNav`,
  `OrderStatusBadge`, `ProductCard`, ...) — extend via constructor params/variants, don't fork one for a single
  screen's look.
- Bottom nav: `StatefulShellRoute.indexedStack` with 5 branches (Home/Recipes/AI Scan/Shop/Profile); AI Scan is
  the hero center tab (see `AppBottomNav` + `app_router.dart` comments) — keep it a shell branch, not a pushed
  route, so the nav bar stays mounted.
- Dates: `formatDate` (`dd/MM/yyyy`) / `formatDateTime` (`dd/MM/yyyy HH:mm`) from `lib/core/utils/date_utils.dart` —
  never build a date string by hand. Money: `formatVnd`; points/counts: `formatThousands`.
- Icons: Material (`Icons.*`), consistent style — this is the Flutter equivalent of the web's "Lucide only, no
  emoji as a structural icon" rule.

## Style / Pattern

- List/detail/form screens (cart, checkout, orders, profile, addresses, loyalty, notifications): data-dense,
  minimal decoration, Inter throughout — equivalent to the web's dashboard/back-office style.
- Guest landing / onboarding-style screens: warmer, editorial feel via `AppTypography.display` (Calistoga) +
  `primary`/`secondary`/`accent` at low opacity for soft accents — equivalent to the web's marketing-page style.
  (`guest_home_screen.dart` is currently a placeholder stub, not yet built out to this standard — see Known
  gaps.)

## Anti-patterns (avoid)

- `Colors.red`/`Colors.green`/`Colors.amber`/etc. (or any Material `Colors.*` swatch) instead of an `AppColors`
  token.
- Arbitrary `Color(0x...)` literal in a screen/widget file — add a token to `app_colors.dart` instead.
- `AppTypography.display` (Poppins) inside list/detail/form UI, or on price/quantity text anywhere — reserve it
  for marketing/onboarding headings.
- A bare `fontSize:`/`FontWeight.w*` literal where an `AppTypography` scale constant already covers the value.
- A second near-duplicate screen per flow instead of extending a shared widget in `lib/shared/widgets/`.

## Known gaps (flag before building on top of these)

- **Dark mode**: hex constants exist (`*Dark` in `app_colors.dart`) but no `AppTheme.dark` is wired up. Confirm
  scope before adding a dark-mode screen.
- **`warning` token**: the web has `--warning` (amber-family, AA-adjusted) for pending/expiring status, but no
  verified hex equivalent exists yet in either codebase (`statusStyles.ts`'s `CHART_HEX` only documents
  `success`/`danger`). Don't invent one by converting the raw OKLCH — ask for a verified hex (ideally sourced
  the same way `CHART_HEX.success` was) before adding `AppColors.warning`.
- **Page wrapper spacing constant**: no Flutter equivalent of the web's `gap-6` wrapper convention exists as a
  reusable constant — see Spacing & Radius above.
- **`guest_home_screen.dart`**: currently a minimal placeholder, not a built-out mirror of `Home.tsx`'s
  marketing landing. Treat it as not-yet-implemented rather than a style reference.

## Changelog

- 2026-11-25 — Initial MASTER.md authored from existing `lib/core/theme/*.dart` (tokens pre-existed, mirrored
  1:1 from web `globals.css`; no palette change). Added `google_fonts` dependency and wired Inter
  (`AppTypography.sans`) to match the web's `--font-sans` — previously the app used Flutter's platform-default
  font, which did not match either the web app's stated tokens or its actual rendered font. Added
  `AppColors.success` (verified against `statusStyles.ts`'s `CHART_HEX.success`) and fixed one hardcoded
  `Colors.green.shade700` in `customer_loyalty_history_screen.dart` (credit/debit indicator) to use it.
- 2026-11-25 — `AppTypography.display` set to **Poppins SemiBold**, not web's Calistoga (product decision: mobile
  heading identity is allowed to diverge from web; every other token still mirrors web 1:1).
- 2026-11-25 — Full-codebase audit: snapped ~15 one-off `fontSize:` literals (`10`/`11`/`13`, not on the
  Tailwind-mirrored scale) to the nearest existing `AppTypography` constant (`xs`=12 or `sm`=14) across
  `product_card.dart`, `recipe_card.dart`, `app_bottom_nav.dart`, `customer_cart_screen.dart`,
  `customer_addresses_screen.dart` — including two fixed `SizedBox` heights in `product_card.dart` that were
  computed from the old literals (`10 * 1.2`, `13 * 1.2 * 2`), updated in lockstep so text doesn't clip. Audited
  `Colors.*`/hex literals and `AppTypography.display` usage app-wide — no other violations found; micro-paddings
  (2–12px) below `AppSpacing.xs` were left as-is (forcing them onto the scale would visibly change compact
  badge/chip layouts).
