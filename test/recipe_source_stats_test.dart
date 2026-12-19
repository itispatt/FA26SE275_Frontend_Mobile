import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fa26se275_mobile/features/recipes/data/recipe_source_stats.dart';
import 'package:fa26se275_mobile/features/recipes/presentation/widgets/recipe_source_card.dart';

Map<String, dynamic> _node(String key, num? stated, {num estimated = 0, List<Object> children = const []}) => {
  'key': key, 'budget': 10, 'slots': stated == null ? 0 : 4, 'stated': stated,
  'estimated': stated == null ? null : estimated, 'derived': stated == null ? null : 0,
  'missing': stated == null ? null : 100 - stated - estimated, 'children': children,
};

final _stats = _node('recipe', 72.5, estimated: 27.5, children: [
  _node('recipeInfo', 85),
  _node('ingredients', 60, estimated: 40, children: [_node('quantity', 60, estimated: 40)]),
  _node('tools', null),
]);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('drops parts with nothing to count, and a tree that is missing', () {
    expect(RecipeSourceStats.fromJson(_stats)!.sections.map((s) => s.key), ['recipeInfo', 'ingredients']);
    expect(RecipeSourceStats.fromJson(null), isNull);
    expect(RecipeSourceStats.fromJson(_node('recipe', null)), isNull);
  });

  test('is kept per recipe until removed', () async {
    final store = RecipeSourceStatsStore();
    await store.save('r1', _stats);
    await store.save('r2', null);

    expect((await RecipeSourceStatsStore().read('r1'))!.stated, 72.5);
    expect(await store.read('r2'), isNull);

    await store.remove('r1');
    expect(await store.read('r1'), isNull);
  });

  test('a value that cannot be read counts as none', () async {
    SharedPreferences.setMockInitialValues({'recipeSourceStats:r1': '{broken'});
    expect(await RecipeSourceStatsStore().read('r1'), isNull);
  });

  testWidgets('shows only sources that occur, sections on demand', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: RecipeSourceCard(stats: RecipeSourceStats.fromJson(_stats)!)),
        ),
      ),
    );
    expect(find.text('72,5%'), findsOneWidget);
    expect(find.text('AI ước lượng'), findsOneWidget);
    expect(find.text('Không có thông tin'), findsNothing);
    expect(find.text('Nguyên liệu'), findsNothing);

    await tester.tap(find.text('Xem theo từng phần'));
    await tester.pumpAndSettle();
    expect(find.text('Nguyên liệu'), findsOneWidget);
    expect(find.text('60%'), findsOneWidget);
    expect(find.text('Dụng cụ'), findsNothing);
  });
}
