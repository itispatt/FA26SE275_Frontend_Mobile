import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:fa26se275_mobile/core/api/profile_service.dart';
import 'package:fa26se275_mobile/core/network/api_error_messages.dart';
import 'package:fa26se275_mobile/features/cart/domain/entities/cart.dart';
import 'package:fa26se275_mobile/features/profile/data/models/update_profile_dto.dart';
import 'package:fa26se275_mobile/features/profile/domain/entities/allergen.dart';
import 'package:fa26se275_mobile/features/profile/domain/entities/customer_profile.dart';

import 'helpers/fake_dio.dart';

void main() {
  test('allergen options keep the backend order, declared inactive ones last', () {
    const milk = Allergen(id: '1', name: 'Dừa');
    const soy = Allergen(id: '2', name: 'Đậu nành');
    const egg = Allergen(id: '3', name: 'Trứng');
    const old = Allergen(id: '4', name: 'Bơ', active: false);

    expect(mergeAllergens([milk, soy, egg], [soy, old]).map((a) => a.name), ['Dừa', 'Đậu nành', 'Trứng', 'Bơ']);
  });

  group('ProfileService.recommendationInputs', () {
    Future<int> bumps(UpdateProfileDTO dto, {bool fail = false}) async {
      final service = ProfileService(
        dio: fakeDio(
          FakeHttpAdapter((o) => fail && o.method == 'PUT' ? apiError('INTERNAL_ERROR', status: 500) : apiOk({})),
        ),
      );
      final before = ProfileService.recommendationInputs.value;
      if (fail) {
        await expectLater(service.update(dto), throwsA(isA<DioException>()));
      } else {
        await service.update(dto);
      }
      return ProfileService.recommendationInputs.value - before;
    }

    test('fires once when allergens and diet are saved, not for other fields', () async {
      expect(await bumps(const UpdateProfileDTO(allergenIds: ['a'])), 1);
      expect(await bumps(const UpdateProfileDTO(allergenIds: [], dietPreference: DietPreference.none)), 1);
      expect(await bumps(const UpdateProfileDTO(skillLevel: SkillLevel.beginner)), 0);
    });

    test('also fires when a write failed, as another may have gone through', () async {
      expect(await bumps(const UpdateProfileDTO(allergenIds: ['a']), fail: true), 1);
    });
  });

  test('rating and bookmark codes have a Vietnamese message', () {
    DioException error(String code) {
      final options = RequestOptions(path: '/');
      return DioException(
        requestOptions: options,
        response: Response(requestOptions: options, statusCode: 409, data: {'code': code, 'message': 'English'}),
      );
    }

    expect(knownApiErrorMessage(error('RATING_ALREADY_EXISTS')), 'Bạn đã đánh giá công thức này rồi.');
    expect(knownApiErrorMessage(error('BOOKMARK_NOT_FOUND')), 'Công thức này không còn trong mục đã lưu.');
  });

  testWidgets('checkout can close itself with a result although Back is guarded', (tester) async {
    CheckoutResult? result;
    final router = GoRouter(
      initialLocation: '/product',
      routes: [
        GoRoute(
          path: '/product',
          builder: (context, _) => TextButton(
            onPressed: () async => result = await context.push<CheckoutResult>('/cart/checkout'),
            child: const Text('buy'),
          ),
        ),
        GoRoute(
          path: '/cart',
          builder: (_, _) => const Text('cart'),
          routes: [
            GoRoute(
              path: 'checkout',
              builder: (context, _) => PopScope(
                canPop: false,
                child: TextButton(
                  onPressed: () => context.pop(CheckoutResult.pricesChanged),
                  child: const Text('submit'),
                ),
              ),
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('buy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('submit'));
    await tester.pumpAndSettle();

    expect(result, CheckoutResult.pricesChanged);
    expect(find.text('buy'), findsOneWidget);
  });
}
