import 'package:fa26se275_mobile/features/onboarding/data/onboarding_store.dart';
import 'package:fa26se275_mobile/features/profile/domain/entities/customer_profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const complete = CustomerProfile(phone: '0901234567', address: '', skillLevel: SkillLevel.beginner);

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('normalizePhone / phonePattern', () {
    test('strips spaces, dashes and dots', () {
      expect(normalizePhone('090 123-45.67'), '0901234567');
    });

    test('accepts 0… and +84… numbers, rejects others', () {
      expect(phonePattern.hasMatch('0901234567'), isTrue);
      expect(phonePattern.hasMatch('+84901234567'), isTrue);
      expect(phonePattern.hasMatch('12345'), isFalse);
      expect(phonePattern.hasMatch(''), isFalse);
    });
  });

  group('isMissingRequired', () {
    test('false when phone is valid and skill level is set', () {
      expect(OnboardingStore.isMissingRequired(complete), isFalse);
    });

    test('true when phone is empty or invalid', () {
      expect(
        OnboardingStore.isMissingRequired(const CustomerProfile(phone: '', address: '', skillLevel: SkillLevel.advanced)),
        isTrue,
      );
      expect(
        OnboardingStore.isMissingRequired(const CustomerProfile(phone: '123', address: '', skillLevel: SkillLevel.advanced)),
        isTrue,
      );
    });

    test('true when skill level was never chosen', () {
      expect(OnboardingStore.isMissingRequired(const CustomerProfile(phone: '0901234567', address: '')), isTrue);
    });
  });

  group('needsCompletion', () {
    test('shown once for a complete profile, then not again for that user', () async {
      final store = OnboardingStore();
      expect(await store.needsCompletion('u1', complete), isTrue);
      await store.markSeen('u1');
      expect(await store.needsCompletion('u1', complete), isFalse);
      // Seen flag is per account.
      expect(await store.needsCompletion('u2', complete), isTrue);
    });

    test('always shown while a required field is missing, even after seen', () async {
      final store = OnboardingStore();
      await store.markSeen('u1');
      expect(await store.needsCompletion('u1', const CustomerProfile(phone: '', address: '')), isTrue);
    });
  });
}
