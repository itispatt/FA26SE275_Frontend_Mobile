# FA26SE275_Mobile — Project Structure

Flutter mobile application. This document describes the layering strategy used in
`lib/`, why it's organized this way, and how a new feature/screen should be
slotted in.

## Stack

- **Flutter** (Dart SDK `^3.12.2`)
- **go_router `^18.0.1`** for declarative routing, including `StatefulShellRoute` for
  the customer bottom-nav/tab shell with preserved navigation state
- **dio `^5.7.0`** as the HTTP client (see "API layer" below) — auth, profile,
  products, and orders/shipping call the real backend; recipes/notifications/quotes
  are still mock-data-backed, pending their turn to be wired up
- **cupertino_icons** for iOS-style icons
- No state-management package (Provider/Riverpod/Bloc) is installed — routing/auth
  state is driven by a hand-rolled `ChangeNotifier` (`AuthSession`) passed to
  `GoRouter`'s `refreshListenable`, and cart state by a second `ChangeNotifier`
  (`CartController`). Both are exposed to the widget tree via `InheritedNotifier` scopes
  (`AuthScope`, `CartScope`).

## Top-level layering pattern: feature-first UI + a shared API layer

The app is organized **by feature** for `domain`/`presentation` (and per-feature
`data/models`), but every service that actually talks to the backend (the `Dio`
calls) lives together in one shared layer: `core/api/`. This replaced an earlier
per-feature `data/datasources/` split — API-calling code changes together (base
URL, auth headers, error shape) far more often than any one feature's UI does, so
keeping it in one place beats duplicating that plumbing per feature. Cross-cutting
concerns (networking infra, theming, routing, constants) live in `core/`, and
cross-feature reusable widgets live in `shared/`.

```
lib/
├── main.dart                        # App entry point; builds AuthSession + CartController + GoRouter
│
├── core/                             ── LAYER: cross-cutting infrastructure
│   ├── api/                              # ── ALL backend-calling services, regardless of feature
│   │   ├── auth_service.dart               # AuthService — real backend (/api/v1/auth/*, /users/me)
│   │   ├── auth_exception.dart             # AuthException(key) — i18n-keyed, thrown by AuthService
│   │   ├── profile_service.dart            # ProfileService — real backend (/users/me, /customers/me, /hobbies)
│   │   ├── product_service.dart            # ProductService — real backend (/api/products, /api/product-categories)
│   │   ├── order_service.dart              # OrderService — real backend (/api/v1/orders, customer-only)
│   │   ├── shipping_service.dart           # ShippingService — real backend (/api/v1/shipping/* address+rates, checkout-only)
│   │   ├── recipe_service.dart             # RecipeService — mock-backed (TODO markers for the real _dio call)
│   │   ├── notification_service.dart       # NotificationService — mock-backed
│   │   └── quote_service.dart              # QuoteService — mock-backed
│   ├── network/
│   │   ├── dio_client.dart             # DioClient singleton: Dio + BaseOptions + CookieManager + AuthInterceptor
│   │   ├── interceptors.dart            # AuthInterceptor: attaches JWT, refresh-on-401, clears it on failure
│   │   ├── api_error.dart               # backendErrorMessage() — pulls `message` out of a failed DioException
│   │   └── auth_events.dart             # AuthEvents — forced-logout broadcast (401 with dead refresh)
│   ├── storage/
│   │   └── token_storage.dart           # SharedPreferences-backed JWT get/set/clear
│   ├── constants/
│   │   ├── api_constants.dart           # baseUrl (from .env) + endpoint paths, consumed by core/api/ services
│   │   └── app_role.dart                # AppRole enum: guest, customer (cross-cutting; used by routing guard)
│   ├── l10n/                            # EN/VI strings + LocaleController/LocaleScope
│   ├── routing/
│   │   ├── app_router.dart              # GoRouter config: routes, redirect guard, shell branches
│   │   ├── auth_scope.dart               # InheritedNotifier exposing AuthSession
│   │   ├── auth_session.dart              # ChangeNotifier holding auth state + role (wraps AuthService)
│   │   └── route_paths.dart                # Centralized RoutePaths string constants
│   └── theme/
│       ├── app_theme.dart                  # ThemeData assembly
│       ├── app_colors.dart, app_radius.dart, app_spacing.dart, app_typography.dart
│
├── features/                         ── LAYER: package BY FEATURE (UI + data shapes only — no services)
│   ├── auth/                           # Guest/unauthenticated flows: login, register, OTP, forgot password
│   │   ├── data/models/                   # UserAccountModel, OtpPendingModel, Login/Register/VerifyOtp/ResetPassword DTOs
│   │   ├── domain/entities/user_account.dart
│   │   └── presentation/
│   │       ├── pages/                     # guest_home, login, register, verify_email, forgot_password
│   │       └── widgets/                   # auth_scaffold.dart, otp_verification.dart (auth-only, not in shared/)
│   │
│   ├── customer/                       # Thin: bottom-nav shell + home dashboard (aggregates recipes+products)
│   │   ├── customer_shell.dart            # StatefulShellRoute scaffold (bottom nav, 5 tabs)
│   │   └── presentation/pages/customer_home_screen.dart
│   │
│   ├── recipes/                        # Recipe catalog, bakerstaff profiles, bookmarks, AI recipe-finder
│   │   ├── data/models/                   # RecipeModel/RecipesResponse/BakerStaffProfileModel
│   │   ├── domain/entities/               # Recipe, BakerStaffProfile, Comment/Rating (shared nested types)
│   │   └── presentation/pages/            # recipes list/detail, bakerstaff profile, bookmarks, 3 AI screens
│   │
│   ├── products/                       # Product catalog
│   │   ├── data/models/                   # ProductModel/ProductsResponse
│   │   ├── domain/entities/product.dart
│   │   └── presentation/pages/            # shop, product detail
│   │
│   ├── cart/                           # Local-only cart state (no backend concept until checkout creates an Order)
│   │   ├── data/datasources/cart_controller.dart  # ChangeNotifier: add/update/remove/clear — NOT an API service, stays here
│   │   ├── domain/entities/cart.dart
│   │   └── presentation/
│   │       ├── cart_scope.dart             # InheritedNotifier exposing CartController
│   │       └── pages/                      # cart, checkout (checkout creates the Order via OrderService)
│   │
│   ├── orders/                         # Order history/detail, checkout -> create, cancel/confirm-received
│   │   ├── data/models/                   # OrderModel/OrderSummaryModel/CreateOrderDTO
│   │   ├── domain/entities/               # Order/OrderItem/OrderStatus, ShippingOption (AddressOption/ShippingRate for checkout)
│   │   └── presentation/pages/            # order history (list of OrderSummaryModel), order detail (fetches by id)
│   │
│   ├── notifications/                  # In-app notifications, mark-as-read
│   │   ├── data/models/                   # NotificationModel/NotificationsResponse/UpdateNotificationDTO
│   │   ├── domain/entities/notification.dart
│   │   └── presentation/pages/customer_notifications_screen.dart
│   │
│   ├── quotes/                         # Bulk quote requests for suppliers/bakery
│   │   ├── data/models/                   # QuoteRequestModel/QuotesResponse/CreateQuoteRequestDTO
│   │   ├── domain/entities/quote_request.dart
│   │   └── presentation/pages/customer_request_quote_screen.dart
│   │
│   └── profile/                        # Customer's own account details (phone/address/skill level/hobbies)
│       ├── data/models/                   # CustomerProfileModel/UpdateProfileDTO
│       ├── domain/entities/customer_profile.dart
│       └── presentation/pages/customer_profile_screen.dart
│
└── shared/                           ── LAYER: reusable, cross-feature widgets
    └── widgets/
        ├── app_badge.dart, app_button.dart, app_card.dart, app_input.dart
        ├── recipe_card.dart, product_card.dart           # catalog list/grid cards
        ├── rating_bar.dart, order_status_badge.dart        # small display/input widgets
        ├── tag_input.dart, step_card.dart                   # AI ingredient chips, recipe steps
        └── placeholder_screen.dart      # Stand-in for not-yet-built screens
```

Each `features/<feature>/` folder holds only UI and data shapes: `data/models/`
(models with `fromJson`/`toJson`, request DTOs, response wrappers), `domain/entities/`
(plain classes with no JSON — what the presentation layer actually imports), and
`presentation/` (`pages/` + any feature-only `widgets/`). The one exception is
`cart/data/datasources/cart_controller.dart`, which is in-memory `ChangeNotifier`
state, not a backend call, so it never moved to `core/api/`.

## API layer (`core/api/`) and network infra (`core/network/`, `core/storage/`, `core/constants/api_constants.dart`)

Every service that calls the backend lives in `core/api/` as a single class-based
service per feature (`AuthService`, `ProfileService`, `ProductService`,
`OrderService`, `ShippingService`, `RecipeService`, `NotificationService`,
`QuoteService`), each constructed with `final _dio = DioClient.instance.dio;`.
`AuthService`, `ProfileService`, `ProductService`, `OrderService`, and
`ShippingService` call the real backend already; `RecipeService`,
`NotificationService`, and `QuoteService` are still **mock-data-backed** (seed
data + `Future.delayed`, with a `// TODO: replace with ... _dio ...` comment per
method) until their turn to be wired up — swapping one from mock to real is
meant to be a same-shape, low-diff change, not a rewrite. Cross-feature
composition between services (e.g. `OrderService`'s cancel/confirm paths) is a
plain same-directory import now, not a
`../../../other_feature/data/datasources/...` reach-across.

`ProductService` (products + categories, `/api/products` + `/api/product-categories` —
both missing the usual `/v1` segment, see `API_REFERENCE.md` anomaly 1) was wired to the
real backend on 2026-10-17; `Product`'s `category` field changed from a fixed client-side
enum to a backend-driven `categoryId`/`categoryName` pair resolved against
`GET /api/product-categories`.

`OrderService` (`/api/v1/orders`, customer-only — see `API_REFERENCE.md` section 25) and
`ShippingService` (`/api/v1/shipping/*`, section 35) were wired to the real backend the
same day. This forced three UI-level changes beyond the service layer, since the real
`CreateOrderRequest` needs far more than the old mock DTO did:
- `Cart`/`CartItem` now carry a selected `ProductUnit` per line (`CartController.addProduct`
  defaults to the product's base unit when none is passed) — the backend's order items are
  keyed by `productUnitId`, not `productId`.
- `customer_checkout_screen.dart` gained a full province/district/ward picker
  (`ShippingService.getCities/getDistricts/getWards`) and a shipping-rate picker
  (`ShippingService.getRates`, re-queried whenever the ward or payment method changes) —
  `shippingRateId` and the address codes are required fields on `CreateOrderRequest`.
- `GET /orders/me` returns only an `OrderSummaryResponse` (id/code/status/total/createdAt),
  not the full order — so `customer_order_history_screen.dart` renders `OrderSummaryModel`
  rows and navigates by passing just the order `id`; `customer_order_detail_screen.dart`
  takes an `orderId` and fetches the full `Order` itself via `OrderService.getById`, rather
  than receiving one pre-built from the list (mirrors the real list/detail split, unlike the
  old mock where the list screen already held full `Order` objects).

`DioClient` is a singleton (`DioClient.instance.dio`) with `BaseOptions` pointed at
`ApiConstants.baseUrl` (from `.env`) and two interceptors: `CookieManager` (carries
the backend's HttpOnly `refresh_token` cookie) and `AuthInterceptor` (attaches the
JWT from `TokenStorage`, refreshes once on a 401 and retries, force-logs-out if the
retry also fails). `POST /auth/refresh` and `/auth/logout` additionally send the
`X-Auth-Request: 1` header the backend requires for CSRF mitigation on cookie-based
refresh.

## Role model

`AppRole` enum (`core/constants/app_role.dart`): **`guest | customer`**.
`guest` represents the unauthenticated state (`isAuthenticated` extension getter returns
`false` only for `guest`). This stays in `core/constants/` rather than inside
`features/auth/` since the routing guard (a cross-cutting concern) depends on it too.

> Roles are split by platform (see `project_context.md`): Admin, Manager, Staff and
> BakerStaff are web-only; the mobile app serves Guest/Customer only.

## Routing architecture (`core/routing/app_router.dart`)

Single `GoRouter` built by `buildAppRouter(AuthSession session)`:

- **Flat routes**: `guestHome`, `login`, `register`, `verifyEmail`, `forgotPassword` —
  always accessible. The three AI screens (`customerAiIngredients`, `customerAiCamera`,
  `customerAiVerify`) are also flat routes, reachable from Home/Recipes.
- **One `StatefulShellRoute.indexedStack`** for the customer shell, with 5
  `StatefulShellBranch`es (Home, Recipes, Shop, Cart, Profile), giving the customer a
  persistent bottom-nav shell (`CustomerShell`) with independent navigation stacks per
  tab. Recipes/Shop/Cart each nest further `GoRoute`s (detail, checkout, order
  history/detail) under their branch.
- **`redirect` guard**: any path under `/customer` requires `session.isAuthenticated`;
  unauthenticated users are redirected to `/login`. There is only one authenticated role
  on mobile, so no per-role prefix table is needed (unlike a multi-role setup).
- **`refreshListenable: session`**: `AuthSession` is a `ChangeNotifier`; whenever
  login/logout changes, `GoRouter` re-evaluates `redirect` automatically.

All path strings live in `core/routing/route_paths.dart` (`RoutePaths`) — screens/shells
should reference `RoutePaths.xxx`, never hardcode path strings (mirrors the web app's
`ROUTES` convention in `src/config/routes.ts`).

## Cart state (`features/cart/`)

`CartController` is a `ChangeNotifier` holding the in-memory list of `CartItem`s
(add/update quantity/remove/clear), built once in `main.dart` and exposed via
`CartScope.of(context)` — the same pattern as `AuthScope`/`AuthSession`. Screens read it
with a `ListenableBuilder` where they need to react to totals changing (e.g.
`customer_cart_screen.dart`). Checking out calls `OrderService.create(...)` (in
`features/orders/`) to actually persist the order, then clears the cart.

## Conventions to follow when adding a feature

- **New feature**: add `features/<feature>/` with `data/models/`,
  `domain/entities/`, `presentation/{pages,widgets}`, plus a new
  `<feature>_service.dart` in `core/api/` — follow an existing feature (e.g.
  `features/recipes/` + `core/api/recipe_service.dart`) as the concrete template.
- **New screen for an existing feature**: add it under
  `features/<feature>/presentation/pages/`, register it as a new
  `StatefulShellBranch` (if it needs its own bottom-nav tab) or a nested `GoRoute`
  inside the existing shell route in `app_router.dart`, and add the path to
  `RoutePaths`.
- **New data shape**: add a `<name>_model.dart` (with `fromJson`/`toJson`/`toEntity()`)
  under `features/<feature>/data/models/`, and a plain entity under
  `features/<feature>/domain/entities/` — presentation code should only ever see
  the entity/DTOs, never the model or a raw `Map`.
- **New API call**: add a method to the feature's existing service class in
  `core/api/<feature>_service.dart`, wrapped in try/catch; if the feature isn't
  wired to the real backend yet, add a `// TODO` comment showing the real `_dio`
  call to swap in.
- **New reusable widget** (used by 2+ features): put it in `shared/widgets/`; a
  widget used by only one feature belongs in that feature's
  `presentation/widgets/` instead (e.g. `features/auth/presentation/widgets/`).
- **Theming/spacing/colors**: pull from `core/theme/`, don't hardcode `Color(...)` or
  raw padding values in screens.
- **Placeholder screens**: use `shared/widgets/placeholder_screen.dart` for
  routes that are scaffolded but not yet implemented, rather than leaving a route
  unregistered.
