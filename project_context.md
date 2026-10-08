# Project Context

## Roles by tech stack

| Platform | Project | Roles |
|---|---|---|
| Web | FA26SE275_Frontend | Guest, Admin, Manager, Staff, BakerStaff |
| Mobile | FA26SE275_Mobile | Guest, Customer |

- BakerStaff is a full web role (manages recipes/content there), not a mobile role.
- Build each role's features only on its own platform.
<<<<<<< Updated upstream
=======
- Mobile auth (mock only): Guest -> Sign up (Customer) -> Verify email (OTP) -> Customer home; Login; Forgot password (email -> OTP -> new password).
- Mock data: password `123456`, OTP `123456` (`000000` = expired). See `lib/core/auth/mock_auth_service.dart`.
- Language (EN/VI): `lib/core/l10n/` (`context.tr('key')`) + `LanguageSwitcher` widget; persisted with shared_preferences. Add new strings to both maps in `app_strings.dart`.
- App name is "BakeAI"; launcher icons are generated from `assets/images/logo.png` (`dart run flutter_launcher_icons`).
>>>>>>> Stashed changes
