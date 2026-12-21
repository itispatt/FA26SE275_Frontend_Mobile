import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:fa26se275_mobile/core/theme/app_colors.dart';
import 'package:fa26se275_mobile/core/theme/app_theme.dart';
import 'package:fa26se275_mobile/shared/widgets/app_input.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('fields are white when usable and grey when disabled', (tester) async {
    // Only the input part, without its font: that one is fetched at run time.
    final inputs = AppTheme.light.inputDecorationTheme;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(inputDecorationTheme: inputs.copyWith(hintStyle: const TextStyle())),
        home: const Scaffold(
          body: Column(
            children: [
              AppInput(label: 'Tên', isOptional: true, maxLength: 150, showCounter: false),
              AppInput(label: 'Khóa', enabled: false),
            ],
          ),
        ),
      ),
    );
    Color fillOf(int index) {
      final element = tester.element(find.byType(TextField).at(index));
      final states = {if (index == 1) WidgetState.disabled};
      return WidgetStateProperty.resolveAs(Theme.of(element).inputDecorationTheme.fillColor!, states);
    }

    expect(fillOf(0), AppColors.card);
    expect(fillOf(1), AppColors.input);
    expect(find.text('Tên (không bắt buộc)', findRichText: true), findsOneWidget);
    expect(find.text('0/150'), findsNothing);
  });
}
