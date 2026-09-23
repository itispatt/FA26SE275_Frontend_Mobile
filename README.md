# 🧁 AI-Driven Recipe and Ingredient Marketplace for Bakers — Mobile

Flutter mobile companion app for the **AI-Driven Recipe and Ingredient Marketplace for
Bakers** platform: baking education, AI-powered recipe assistance, video tutorials, and
an ingredient marketplace in a single ecosystem.

This app targets the **learner / baker / store** experience on mobile, while
admin/staff operations remain on the [web frontend](../FA26SE275_Frontend).

---

## 📖 About

Users can discover recipes, watch step-by-step video tutorials, receive AI-powered
recipe recommendations, and purchase the ingredients required for their recipes,
directly from their phone.

## 👥 Roles (Mobile)

The app is role-scoped with a dedicated bottom-navigation shell per role:

* **Guest** — unauthenticated: home, login, register.
* **Learner** — browse/explore recipes, save favorites, get AI suggestions, profile.
* **Baker** — dashboard, manage own recipes, create recipes, AI video tools, profile.
* **Store** — dashboard, campaigns, trends, AI demand forecasting, reports.

> Note: mobile's role set (`guest`/`learner`/`baker`/`store`) does not fully match the
> web app's (`admin`/`staff`/`store`/`baker`) yet — see
> [`lib/core/constants/app_role.dart`](lib/core/constants/app_role.dart) and
> [`PROJECT_STRUCTURE.md`](PROJECT_STRUCTURE.md) for details.

---

## 💻 Technology

* **Flutter** / **Dart**
* **go_router** — declarative routing with per-role stateful shell navigation
* Material theming via a shared design-token layer (`lib/core/theme/`)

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

🚧 **Currently under development.** Screens under `lib/features/*/screens` are being
scaffolded ahead of backend integration; several are placeholders
(`lib/shared/widgets/placeholder_screen.dart`).

## 📄 License

This project is developed for educational and academic purposes.
