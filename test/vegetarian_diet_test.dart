import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fa26se275_mobile/core/api/profile_service.dart';
import 'package:fa26se275_mobile/features/profile/data/models/update_profile_dto.dart';
import 'package:fa26se275_mobile/features/profile/domain/entities/customer_profile.dart';
import 'package:fa26se275_mobile/features/recipes/data/models/recipe_search_model.dart';
import 'package:fa26se275_mobile/features/recipes/domain/entities/recipe.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_dio.dart';

const _mePath = '/api/v1/customers/me';
const _dietPath = '/api/v1/customers/me/diet';

void main() {
  group('ProfileService diet', () {
    test('reads the saved diet, treating a missing one as no restriction', () async {
      Future<DietPreference> read(Map<String, dynamic> data) =>
          ProfileService(dio: fakeDio(FakeHttpAdapter((_) => apiOk(data)))).getDietPreference();

      expect(await read({'dietPreference': 'LACTO_OVO_VEGETARIAN'}), DietPreference.lactoOvoVegetarian);
      expect(await read({'dietPreference': 'NONE'}), DietPreference.none);
      expect(await read({}), DietPreference.none);
    });

    test('saves skill level and diet one after the other, never together', () async {
      final skillSaved = Completer<void>();
      final adapter = FakeHttpAdapter.async((o) async {
        if (o.method == 'PUT' && o.path == _mePath) await skillSaved.future;
        return apiOk({'dietPreference': 'LACTO_OVO_VEGETARIAN'});
      });
      final service = ProfileService(dio: fakeDio(adapter));

      final saving = service.update(
        const UpdateProfileDTO(skillLevel: SkillLevel.beginner, dietPreference: DietPreference.lactoOvoVegetarian),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(adapter.to(_mePath).where((r) => r.method == 'PUT'), hasLength(1));
      expect(adapter.to(_dietPath), isEmpty);

      skillSaved.complete();
      final profile = await saving;

      expect(adapter.to(_dietPath).single.data, {'dietPreference': 'LACTO_OVO_VEGETARIAN'});
      expect(profile.dietPreference, DietPreference.lactoOvoVegetarian);
    });

    test('a failed write is reported but does not block the next one', () async {
      var fail = true;
      final adapter = FakeHttpAdapter(
        (o) => o.method == 'PUT' && fail ? apiError('INTERNAL_ERROR', status: 500) : apiOk({'dietPreference': 'NONE'}),
      );
      final service = ProfileService(dio: fakeDio(adapter));
      const dto = UpdateProfileDTO(dietPreference: DietPreference.none);

      await expectLater(service.update(dto), throwsA(isA<DioException>()));
      fail = false;
      await service.update(dto);

      expect(adapter.to(_dietPath), hasLength(2));
    });
  });

  test('a recipe keeps its vegetarian status through copyWith, and null when the BE did not send one', () {
    Recipe recipe(String? status) =>
        RecipeSearchModel.fromJson({'id': 'r', 'title': 'Bánh', 'vegetarianStatus': status}).toEntity();

    expect(recipe('VEGETARIAN').copyWith(isBookmarked: true).vegetarianStatus, VegetarianStatus.vegetarian);
    expect(recipe('NON_VEGETARIAN').vegetarianStatus, VegetarianStatus.nonVegetarian);
    expect(recipe('UNKNOWN').vegetarianStatus, VegetarianStatus.unknown);
    expect(recipe(null).vegetarianStatus, isNull);
  });
}
