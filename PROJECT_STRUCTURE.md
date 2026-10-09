# FA26SE275_Mobile — Project Structure

Flutter mobile application. This document describes the layering strategy used in
`lib/`, why it's organized this way, and how a new feature/role/screen should be
slotted in.

## Stack

- **Flutter** (Dart SDK `^3.12.2`)
- **go_router `^18.0.1`** for declarative routing, including `StatefulShellRoute` for
  the customer bottom-nav/tab shell with preserved navigation state
- **cupertino_icons** for iOS-style icons
- No state-management package (Provider/Riverpod/Bloc) is installed yet — routing/auth
  state is driven by a hand-rolled `ChangeNotifier` (`AuthSession`) passed to
  `GoRouter`'s `refreshListenable`, and cart state by a second `ChangeNotifier`
  (`CartController`). Both are exposed to the widget tree via `InheritedNotifier` scopes
  (`AuthScope`, `CartScope`).

## Top-level layering pattern: package by *feature/role*, with a small shared core

Unlike the web frontend (layer-first), the mobile app is organized primarily as
**package by feature** — each role gets its own top-level folder under `features/`
containing everything specific to it (shell/navigation scaffold + screens). Cross-cutting
concerns (theming, routing, constants, models, cart) live in `core/`, and cross-role
reusable widgets live in `shared/`.

```
lib/
├── main.dart                        # App entry point; builds AuthSession + CartController + GoRouter
│
├── core/                             ── LAYER: cross-cutting infrastructure
│   ├── constants/
│   │   └── app_role.dart               # AppRole enum: guest, customer
│   ├── auth/
│   │   └── mock_auth_service.dart       # Mock auth API surface (login/register/OTP)
│   ├── cart/
│   │   ├── cart_controller.dart          # ChangeNotifier: add/update/remove/clear
│   │   └── cart_scope.dart                # InheritedNotifier exposing CartController
│   ├── mock/
│   │   └── mock_catalog.dart             # Static demo Recipe/Product/Order/BakerStaff data
│   ├── models/
│   │   ├── recipe.dart                   # Recipe, RecipeIngredient, RecipeStep
│   │   ├── product.dart                  # Product, ProductCategory
│   │   ├── cart.dart                     # Cart, CartItem
│   │   ├── order.dart                    # Order, OrderItem, OrderStatus
│   │   ├── user.dart                     # UserProfile, BakerStaffProfile
│   │   └── comment.dart                  # Comment, Rating
│   │   (each with fromJson/toJson, ready for a real API)
│   ├── routing/
│   │   ├── app_router.dart              # GoRouter config: routes, redirect guard, shell branches
│   │   ├── auth_scope.dart               # InheritedNotifier exposing AuthSession
│   │   ├── auth_session.dart              # ChangeNotifier holding auth state + role
│   │   └── route_paths.dart                # Centralized RoutePaths string constants
│   └── theme/
│       ├── app_theme.dart                  # ThemeData assembly
│       ├── app_colors.dart, app_radius.dart, app_spacing.dart, app_typography.dart
│
├── features/                         ── LAYER: package BY ROLE/FEATURE
│   ├── guest/                          # Unauthenticated flows
│   │   └── screens/
│   │       ├── guest_home_screen.dart
│   │       ├── login_screen.dart
│   │       ├── register_screen.dart
│   │       ├── verify_email_screen.dart
│   │       └── forgot_password_screen.dart
│   │
│   └── customer/                       # role = customer
│       ├── customer_shell.dart           # StatefulShellRoute scaffold (bottom nav, 5 tabs)
│       └── screens/
│           ├── customer_home_screen.dart            # AI-recommended recipe feed
│           ├── customer_recipes_screen.dart          # search + filter list
│           ├── customer_recipe_detail_screen.dart     # ingredients, steps, rating, comments
│           ├── customer_bakerstaff_profile_screen.dart # public BakerStaff profile + recipes
│           ├── customer_shop_screen.dart              # product search/filter grid
│           ├── customer_product_detail_screen.dart     # product info + add to cart
│           ├── customer_cart_screen.dart               # cart items, totals, place order
│           ├── customer_checkout_screen.dart           # address, payment, confirm
│           ├── customer_order_history_screen.dart      # tabbed by OrderStatus
│           ├── customer_order_detail_screen.dart        # timeline, cancel/confirm received
│           ├── customer_profile_screen.dart            # orders, bookmarks, settings, logout
│           ├── customer_ai_ingredient_screen.dart       # tag input -> matching recipes
│           ├── customer_ai_camera_screen.dart           # mock camera/gallery ingredient scan
│           └── customer_ai_verify_screen.dart           # mock finished-dish verification
│
└── shared/                           ── LAYER: reusable, role-agnostic widgets
    └── widgets/
        ├── app_badge.dart, app_button.dart, app_card.dart, app_input.dart
        ├── recipe_card.dart, product_card.dart           # catalog list/grid cards
        ├── rating_bar.dart, order_status_badge.dart        # small display/input widgets
        ├── tag_input.dart, step_card.dart                   # AI ingredient chips, recipe steps
        └── placeholder_screen.dart      # Stand-in for not-yet-built screens
```

Each `features/<role>/` folder is self-contained: a `<role>_shell.dart` (the
`StatefulShellRoute` scaffold providing the bottom navigation bar for that role) plus a
`screens/` subfolder with one file per tab/screen. This is the Flutter analogue of a
"feature module" — everything needed to render that role's experience lives together,
rather than being split across `screens/`, `widgets/`, `viewmodels/` layer folders.

## Role model

`AppRole` enum (`core/constants/app_role.dart`): **`guest | customer`**.
`guest` represents the unauthenticated state (`isAuthenticated` extension getter returns
`false` only for `guest`).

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

## Cart state (`core/cart/`)

`CartController` is a `ChangeNotifier` holding the in-memory list of `CartItem`s
(add/update quantity/remove/clear), built once in `main.dart` and exposed via
`CartScope.of(context)` — the same pattern as `AuthScope`/`AuthSession`. Screens read it
with a `ListenableBuilder` where they need to react to totals changing (e.g.
`customer_cart_screen.dart`).

## Mock data (`core/mock/mock_catalog.dart`)

Static `Recipe`/`Product`/`Order`/`BakerStaffProfile` lists stand in for a real catalog
API so the UI has real content to render. `mockBookmarkedRecipeIds` is a mutable
in-memory `Set<String>` tracking bookmark toggles (there is no persistence yet). Replace
this file's contents with real API calls once the backend is ready — the model shapes
(`fromJson`/`toJson` in `core/models/`) are already there for it.

## Conventions to follow when adding a feature

- **New screen for the customer role**: add a file under
  `features/customer/screens/customer_<name>_screen.dart`, register it as a new
  `StatefulShellBranch` (if it needs its own bottom-nav tab) or a nested `GoRoute`
  inside the existing shell route in `app_router.dart`, and add the path to
  `RoutePaths`.
- **New role**: add a value to `AppRole`, a `features/<role>/` folder following the
  `<role>_shell.dart` + `screens/` pattern, a new `StatefulShellRoute.indexedStack`
  block in `app_router.dart`, and extend the `redirect` guard to cover its root path.
- **New reusable widget** (used by 2+ screens): put it in `shared/widgets/`, not inside a
  `features/<role>/` folder.
- **New data shape**: add a model to `core/models/` with `fromJson`/`toJson`, not an
  ad-hoc `Map`/class inside a screen file.
- **Theming/spacing/colors**: pull from `core/theme/`, don't hardcode `Color(...)` or
  raw padding values in screens.
- **Placeholder screens**: use `shared/widgets/placeholder_screen.dart` for
  routes that are scaffolded but not yet implemented, rather than leaving a route
  unregistered.
