# 🧁 AI-Driven Recipe and Ingredient Marketplace for Bakers — Mobile

Flutter mobile companion app for the **AI-Driven Recipe and Ingredient Marketplace for
Bakers** platform: recipe discovery, AI-powered recipe assistance, and an ingredient
marketplace in a single ecosystem.

This app targets the **guest/customer** experience on mobile, while store, staff,
admin and BakerStaff operations remain on the [web frontend](../FA26SE275_Frontend).

---

## 📖 About

Customers can discover recipes, follow step-by-step instructions (with photos and
video), get AI recipe suggestions from the ingredients they have on hand, verify their
bakes with AI, and shop for the ingredients and equipment they need — all from their
phone.

## 👥 Roles (Mobile)

The app is role-scoped with a dedicated bottom-navigation shell per role:

* **Guest** — unauthenticated: home, login, register.
* **Customer** — Home (AI recipe picks), Recipes (browse/search/detail, BakerStaff
  public profiles, AI ingredient & verify tools), Shop (products, cart, checkout,
  order history/detail), Profile (orders, bookmarks, settings, logout).

> Roles are split by platform — see [`project_context.md`](project_context.md).
> Store, Staff, Admin and BakerStaff are web-only.

---

## 💻 Technology

* **Flutter** / **Dart**
* **go_router** — declarative routing with per-role stateful shell navigation
* Material theming via a shared design-token layer (`lib/core/theme/`)
* Hand-rolled `ChangeNotifier` controllers (`AuthSession`, `CartController`) exposed via
  `InheritedNotifier` scopes — no external state-management package

See [`PROJECT_STRUCTURE.md`](PROJECT_STRUCTURE.md) for a full breakdown of the
`lib/` layout and conventions for adding features.

---

## 🚀 Getting Started

### Prerequisites

```text
Flutter SDK (matching pubspec.yaml's environment.sdk constraint)
Android Studio / Xcode (for platform builds)
Git
```

### Clone the Repository

```bash
git clone <repository-url>
cd FA26SE275_Mobile
```

### Install Dependencies

```bash
flutter pub get
```

### Run the App

```bash
flutter run
```

---

## 📜 Available Commands

```bash
flutter run              # Run on a connected device/emulator
flutter build apk        # Build an Android release APK
flutter build ios        # Build an iOS release
flutter analyze          # Static analysis / lint
flutter test             # Run unit/widget tests
```

---

## 🔐 Environment & Secrets

This project currently has no `.env` or platform secret files checked in.
If backend API URLs or third-party keys (e.g. Firebase) are added later:

* Never commit `android/key.properties`, `**/google-services.json`,
  `**/GoogleService-Info.plist`, keystores (`*.jks`, `*.keystore`), or `.env` files —
  these are already excluded via `.gitignore`.
* Add a `.env.example` (or `--dart-define` equivalents) documenting required variables
  without real values.

---

## 📌 Project Status

🚧 **Currently under development.** Recipe, shop, cart, order and AI screens are built
against mock in-memory data (`lib/core/mock/mock_catalog.dart`, `MockAuthService`) ahead
of backend integration.

## 📄 License

This project is developed for educational and academic purposes.
