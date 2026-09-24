# FA26SE275_Mobile — Project Structure

Flutter mobile application. This document describes the layering strategy used in
`lib/`, why it's organized this way, and how a new feature/role/screen should be
slotted in.

## Stack

- **Flutter** (Dart SDK `^3.12.2`)
- **go_router `^18.0.1`** for declarative routing, including `StatefulShellRoute` for
  per-role bottom-nav/tab shells with preserved navigation state
- **cupertino_icons** for iOS-style icons
- No state-management package (Provider/Riverpod/Bloc) is installed yet — routing state
  is driven by a hand-rolled `ChangeNotifier` (`AuthSession`) passed to `GoRouter`'s
  `refreshListenable`

## Top-level layering pattern: package by *feature/role*, with a small shared core

Unlike the web frontend (layer-first), the mobile app is organized primarily as
**package by feature** — each role gets its own top-level folder under `features/`
containing everything specific to it (shell/navigation scaffold + screens). Cross-cutting
concerns (theming, routing, constants) live in `core/`, and cross-role reusable widgets
live in `shared/`.

```
lib/
├── main.dart                        # App entry point; builds AuthSession + GoRouter
│
├── core/                             ── LAYER: cross-cutting infrastructure
│   ├── constants/
│   │   └── app_role.dart               # AppRole enum: guest, learner, baker
│   ├── routing/
│   │   ├── app_router.dart              # GoRouter config: routes, redirects, shell branches
│   │   ├── auth_scope.dart               # (auth-related routing scope helper)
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
│   │       └── register_screen.dart
│   │
│   ├── learner/                        # role = learner
│   │   ├── learner_shell.dart            # StatefulShellRoute scaffold (bottom nav)
│   │   └── screens/
│   │       ├── learner_home_screen.dart
│   │       ├── learner_explore_screen.dart
│   │       ├── learner_saved_screen.dart
│   │       ├── learner_ai_suggestions_screen.dart
│   │       └── learner_profile_screen.dart
│   │
│   ├── baker/                          # role = baker
│   │   ├── baker_shell.dart
│   │   └── screens/
│   │       ├── baker_dashboard_screen.dart
│   │       ├── baker_recipes_screen.dart
│   │       ├── baker_create_screen.dart
│   │       ├── baker_ai_video_screen.dart
│   │       └── baker_profile_screen.dart
│
└── shared/                           ── LAYER: reusable, role-agnostic widgets
    └── widgets/
        ├── app_badge.dart, app_button.dart, app_card.dart, app_input.dart
        └── placeholder_screen.dart      # Stand-in for not-yet-built screens
```

Each `features/<role>/` folder is self-contained: a `<role>_shell.dart` (the
`StatefulShellRoute` scaffold providing the bottom navigation bar for that role) plus a
`screens/` subfolder with one file per tab/screen. This is the Flutter analogue of a
"feature module" — everything needed to render that role's experience lives together,
rather than being split across `screens/`, `widgets/`, `viewmodels/` layer folders.

## Role model

`AppRole` enum (`core/constants/app_role.dart`): **`guest | learner | baker`**.
`guest` represents the unauthenticated state (`isAuthenticated` extension getter returns
`false` only for `guest`).

> Roles are split by platform (see `project_context.md`): Store, Staff and Admin are
> web-only; the mobile app serves Guest/Learner and Baker.

## Routing architecture (`core/routing/app_router.dart`)

Single `GoRouter` built by `buildAppRouter(AuthSession session)`:

- **Flat routes**: `guestHome`, `login`, `register` — always accessible.
- **Per-role `StatefulShellRoute.indexedStack`**: one shell route per role
  (`learner`, `baker`), each with 5 `StatefulShellBranch`es (one per tab),
  giving each role a persistent bottom-nav shell (`LearnerShell`, `BakerShell`) with independent navigation stacks per tab.
- **`redirect` guard**: on every navigation, matches the target path's prefix against
  `_roleRootPrefixes` (`/learner`, `/baker`) to determine the `requiredRole`.
  If the path isn't role-scoped, access is open (guest-level). If it is role-scoped,
  the user must be authenticated **and** `session.role == requiredRole`, else redirected
  to `/login`. This is the mobile equivalent of the web app's `ProtectedRoute` +
  `RoleGuard` combination, implemented as a single redirect function instead of nested
  route-guard widgets.
- **`refreshListenable: session`**: `AuthSession` is a `ChangeNotifier`; whenever
  login/logout/role changes, `GoRouter` re-evaluates `redirect` automatically.

All path strings live in `core/routing/route_paths.dart` (`RoutePaths`) — screens/shells
should reference `RoutePaths.xxx`, never hardcode path strings (mirrors the web app's
`ROUTES` convention in `src/config/routes.ts`).

## Conventions to follow when adding a feature

- **New screen for an existing role**: add a file under
  `features/<role>/screens/<role>_<name>_screen.dart`, register it as a new
  `StatefulShellBranch` (if it needs its own bottom-nav tab) or a nested `GoRoute`
  inside the existing shell route in `app_router.dart`, and add the path to
  `RoutePaths`.
- **New role**: add a value to `AppRole`, a `features/<role>/` folder following the
  `<role>_shell.dart` + `screens/` pattern, a new `StatefulShellRoute.indexedStack`
  block in `app_router.dart`, and an entry in `_roleRootPrefixes`.
- **New reusable widget** (used by 2+ roles): put it in `shared/widgets/`, not inside a
  `features/<role>/` folder.
- **Theming/spacing/colors**: pull from `core/theme/`, don't hardcode `Color(...)` or
  raw padding values in screens.
- **Placeholder screens**: use `shared/widgets/placeholder_screen.dart` for
  routes that are scaffolded but not yet implemented, rather than leaving a route
  unregistered.
