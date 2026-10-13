# FA26SE275_Mobile — Project Structure

Flutter mobile application. This document describes the layering strategy used in
`lib/`, why it's organized this way, and how a new feature/screen should be
slotted in.

## Stack

- **Flutter** (Dart SDK `^3.12.2`)
- **go_router `^18.0.1`** for declarative routing, including `StatefulShellRoute` for
  the customer bottom-nav/tab shell with preserved navigation state
- **dio `^5.7.0`** as the HTTP client, ready for a real backend (see "Network layer"
  below) — no service makes a real call yet; every service is mock-data-backed
- **cupertino_icons** for iOS-style icons
- No state-management package (Provider/Riverpod/Bloc) is installed — routing/auth
  state is driven by a hand-rolled `ChangeNotifier` (`AuthSession`) passed to
  `GoRouter`'s `refreshListenable`, and cart state by a second `ChangeNotifier`
  (`CartController`). Both are exposed to the widget tree via `InheritedNotifier` scopes
  (`AuthScope`, `CartScope`).

## Top-level layering pattern: feature-first Clean Architecture

The app is organized **by feature**, and each feature is internally layered as
**data / domain / presentation** (Clean Architecture), rather than the earlier
"package by role" layout. Cross-cutting concerns (networking, theming, routing,
constants) live in `core/`, and cross-feature reusable widgets live in `shared/`.

```
lib/
├── main.dart                        # App entry point; builds AuthSession + CartController + GoRouter
│
├── core/                             ── LAYER: cross-cutting infrastructure
│   ├── network/
│   │   ├── dio_client.dart             # DioClient singleton: Dio + BaseOptions + AuthInterceptor
│   │   └── interceptors.dart            # AuthInterceptor: attaches JWT, clears it on 401
│   ├── storage/
│   │   └── token_storage.dart           # SharedPreferences-backed JWT get/set/clear
│   ├── constants/
│   │   ├── api_constants.dart           # baseUrl + endpoint paths (referenced by each service's TODO)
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
├── features/                         ── LAYER: package BY FEATURE
│   ├── auth/                           # Guest/unauthenticated flows: login, register, OTP, forgot password
│   │   ├── data/
│   │   │   ├── models/                   # UserAccountModel, OtpPendingModel, Login/Register/VerifyOtp/ResetPassword DTOs
│   │   │   └── datasources/
│   │   │       ├── auth_service.dart        # AuthService — mock OTP state machine, DioClient.instance wired in
│   │   │       └── auth_exception.dart      # AuthException(key) — i18n-keyed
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
│   │   ├── data/{models,datasources}/     # RecipeModel/RecipesResponse/BakerStaffProfileModel, RecipeService
│   │   ├── domain/entities/               # Recipe, BakerStaffProfile, Comment/Rating (shared nested types)
│   │   └── presentation/pages/            # recipes list/detail, bakerstaff profile, bookmarks, 3 AI screens
│   │
│   ├── products/                       # Product catalog
│   │   ├── data/{models,datasources}/     # ProductModel/ProductsResponse, ProductService
│   │   ├── domain/entities/product.dart
│   │   └── presentation/pages/            # shop, product detail
│   │
│   ├── cart/                           # Local-only cart state (no backend concept until checkout creates an Order)
│   │   ├── data/datasources/cart_controller.dart  # ChangeNotifier: add/update/remove/clear
│   │   ├── domain/entities/cart.dart
│   │   └── presentation/
│   │       ├── cart_scope.dart             # InheritedNotifier exposing CartController
│   │       └── pages/                      # cart, checkout (checkout creates the Order via OrderService)
│   │
│   ├── orders/                         # Order history/detail, checkout -> create, cancel/confirm-received
│   │   ├── data/{models,datasources}/     # OrderModel/OrdersResponse/CreateOrderDTO, OrderService
│   │   ├── domain/entities/order.dart
│   │   └── presentation/pages/            # order history, order detail
│   │
│   ├── notifications/                  # In-app notifications, mark-as-read
│   │   ├── data/{models,datasources}/     # NotificationModel/NotificationsResponse/UpdateNotificationDTO, NotificationService
│   │   ├── domain/entities/notification.dart
│   │   └── presentation/pages/customer_notifications_screen.dart
│   │
│   ├── quotes/                         # Bulk quote requests for suppliers/bakery
│   │   ├── data/{models,datasources}/     # QuoteRequestModel/QuotesResponse/CreateQuoteRequestDTO, QuoteService
│   │   ├── domain/entities/quote_request.dart
│   │   └── presentation/pages/customer_request_quote_screen.dart
│   │
│   └── profile/                        # Customer's own account details (phone/address/skill level/hobbies)
│       ├── data/{models,datasources}/     # CustomerProfileModel/UpdateProfileDTO, ProfileService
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

Each `features/<feature>/` folder is self-contained: `data/` (models with
`fromJson`/`toJson`, request DTOs, response wrappers, and a single class-based
service per feature), `domain/entities/` (plain classes with no JSON — what the
presentation layer actually imports), and `presentation/` (`pages/` + any
feature-only `widgets/`).

## Network layer (`core/network/`, `core/storage/`, `core/constants/api_constants.dart`)

There is no real backend yet, so every feature service is **mock-data-backed**:
each service holds its own seed data (moved out of the old single
`core/mock/mock_catalog.dart`) and simulates latency with `Future.delayed`. Each
service is still constructed with `final _dio = DioClient.instance.dio;` and every
method has a `// TODO: replace with ... _dio ...` comment showing the real call to
make — swapping a service from mock to a real API later is meant to be a
same-shape, low-diff change, not a rewrite.

`DioClient` is a singleton (`DioClient.instance.dio`) with `BaseOptions` pointed at
`ApiConstants.baseUrl` and an `AuthInterceptor` registered (attaches the JWT from
`TokenStorage`, clears it on a 401).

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

- **New feature**: add `features/<feature>/` with `data/{models,datasources}`,
  `domain/entities/`, `presentation/{pages,widgets}` — follow an existing feature
  (e.g. `features/recipes/`) as the concrete template.
- **New screen for an existing feature**: add it under
  `features/<feature>/presentation/pages/`, register it as a new
  `StatefulShellBranch` (if it needs its own bottom-nav tab) or a nested `GoRoute`
  inside the existing shell route in `app_router.dart`, and add the path to
  `RoutePaths`.
- **New data shape**: add a `<name>_model.dart` (with `fromJson`/`toJson`/`toEntity()`)
  under `data/models/`, and a plain entity under `domain/entities/` — presentation
  code should only ever see the entity/DTOs, never the model or a raw `Map`.
- **New API call**: add a method to the feature's existing service class
  (`data/datasources/<feature>_service.dart`), wrapped in try/catch, with a
  `// TODO` comment showing the real `_dio` call for when a backend exists.
- **New reusable widget** (used by 2+ features): put it in `shared/widgets/`; a
  widget used by only one feature belongs in that feature's
  `presentation/widgets/` instead (e.g. `features/auth/presentation/widgets/`).
- **Theming/spacing/colors**: pull from `core/theme/`, don't hardcode `Color(...)` or
  raw padding values in screens.
- **Placeholder screens**: use `shared/widgets/placeholder_screen.dart` for
  routes that are scaffolded but not yet implemented, rather than leaving a route
  unregistered.
