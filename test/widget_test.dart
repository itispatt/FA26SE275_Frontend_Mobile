import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fa26se275_mobile/features/auth/presentation/pages/guest_home_screen.dart';
import 'package:fa26se275_mobile/main.dart';

void main() {
  // The login screen's "remember me" flow calls SharedPreferences.getInstance(),
  // which hangs forever on the real platform channel when no mock is
  // registered — this gives it an in-memory implementation instead.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // `ApiConstants.baseUrl` reads from `dotenv.env`, which is empty until
  // loaded — avoid touching the `.env` asset in tests and just seed it directly.
  setUpAll(() => dotenv.testLoad(mergeWith: {'API_BASE_URL': 'https://api.bakeai.example.com'}));

  testWidgets('App boots to the guest home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const AppRoot());
    await tester.pumpAndSettle();

    expect(find.byType(GuestHomeScreen), findsOneWidget);
  });

  // The sign-in -> bottom-nav -> sign-out widget test that lived here was
  // removed: it drove the login screen's mock-accounts dev picker, which no
  // longer exists now that `AuthService`/`ProfileService` call the real
  // backend (`/api/v1/auth/*`, `/api/v1/users/me`, `/api/v1/customers/me`).
  // Exercising that flow again needs either a reachable backend or a mocked
  // Dio adapter (e.g. `DioAdapter`/`http_mock_adapter`) swapped into
  // `DioClient` for tests — neither exists yet.
}
