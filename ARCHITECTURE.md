# Architecture

This documents the structure and conventions already in use, so new code follows the same shape instead of
re-deriving it or scaffolding unused layers. Written from a full-codebase audit (2026-11-25) — see the
Decisions section for why some things that look like gaps are intentional.

## Layout

```
lib/
  core/            — framework/app-wide, not tied to a single feature
    api/           — the data layer: one *_service.dart per backend resource (Dio-based)
    network/       — DioClient, interceptors, auth-refresh plumbing, ApiError
    routing/       — go_router config, route paths, AuthSession/AuthScope (global auth state)
    storage/       — token persistence
    theme/         — design tokens: AppColors/AppSpacing/AppRadius/AppTypography/AppTheme
    l10n/          — EN/VI strings + LocaleController/LocaleScope
    constants/     — ApiConstants, AppRole
    utils/         — small framework-agnostic helpers
  features/<name>/ — one folder per user-facing feature (auth, cart, products, orders, ...)
    data/models/        — DTOs / wire-format models for this feature
    domain/entities/    — the feature's plain Dart entities (what screens actually work with)
    presentation/pages/ — screens (StatefulWidget, calls core/api/*_service.dart directly — see Decisions)
    presentation/widgets/ — widgets used only within this feature
  shared/widgets/  — widgets reused across 2+ features (may take a feature entity as a typed param)
  main.dart        — composition root: builds AuthSession/CartController/LocaleController, wires the 3
                     app-wide InheritedWidget scopes (AuthScope/CartScope/LocaleScope), builds the router
```

`lib/features/customer/` is the exception: it's the shell (`CustomerShell` + the 5-tab bottom nav host), not a
backend-resource feature — it has no `data/`/`domain/`, only `presentation/`.

## Decisions (read before "fixing" these)

- **No per-feature repository/datasource layer.** `data/datasources/` folders do not exist under
  `features/*/data/` — the actual data layer is `lib/core/api/*_service.dart`, called directly from
  `presentation/pages`. (An earlier scaffold had created 7 empty `data/datasources/` folders across features;
  removed in this audit — they were never implemented and `cart` is the only feature that ever needed one.)
  Don't add an empty `datasources/`/repository folder "to match the pattern" — there is no pattern to match;
  `core/api` is the one data layer for everything except `cart`.
- **`core/api/*_service.dart` imports feature `domain`/`data` types.** This looks backwards for a strict
  Clean Architecture "core must be feature-agnostic" rule, but is intentional here: splitting each service into
  its owning feature would mean 9 files moving and ~40 imports updating for no behavior change, since there is
  no actual import cycle (nothing in `features/*` imports back into `core/api` at the type level — services are
  called, not subclassed). Treat `core/api` as the app's data layer, not as a framework-agnostic kernel.
- **Most screens have no controller/view-model.** A `StatefulWidget` calling a `core/api/*Service` directly
  and holding results in `setState` is the default and expected shape for a screen whose data doesn't need to
  outlive that screen or be shared across tabs.
- **Controller + `InheritedWidget` scope (`cart_scope.dart`/`CartController`, `auth_scope.dart`/`AuthSession`,
  `LocaleScope`/`LocaleController` in `main.dart`) is reserved for app-wide state** — state that must survive
  navigation and be visible from multiple screens/tabs at once (cart contents, auth session, language). Don't
  reach for this pattern for a single screen's local state; use local `setState` instead.
- **`lib/shared/widgets/` may depend on `features/*/domain/entities`** (e.g. `ProductCard` takes a `Product`,
  `OrderStatusBadge` takes an `OrderStatus`) — acceptable here since these are presentation-only entities with
  no business logic attached, not a layering violation in practice.
- **No formal cross-feature dependency rule is enforced by tooling**, but the current codebase has zero
  feature-to-feature imports (verified 2026-11-25) — keep it that way; a feature screen needing another
  feature's data should go through that feature's own service/entity, not reach into its `presentation/`.

## Known gaps (not fixed in this audit — flagged for later)

- Test coverage is minimal (`test/cart_controller_test.dart`, `test/widget_test.dart` only).
- `customer_recipe_detail_screen.dart` (719 lines) is the largest screen file — a candidate to split into
  sub-widgets if it grows further, not urgent today.
- See `design-system/fa26se275-bakery-mobile/MASTER.md` for design-token conventions (colors/spacing/type) —
  that audit is separate from this structural one.
