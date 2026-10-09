import 'package:flutter/material.dart';
import '../../core/l10n/locale_controller.dart';

/// Dropdown to switch the active app language, reading/writing the
/// app-wide [LocaleController] via [LocaleScope].
class LanguageSwitcher extends StatelessWidget {
  const LanguageSwitcher({super.key});

  static const _labels = {'en': 'English', 'vi': 'Tiếng Việt'};

  @override
  Widget build(BuildContext context) {
    final controller = LocaleScope.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => DropdownButton<String>(
        value: controller.language,
        underline: const SizedBox.shrink(),
        items: [
          for (final code in supportedLanguages)
            DropdownMenuItem(value: code, child: Text(_labels[code] ?? code)),
        ],
        onChanged: (code) {
          if (code != null) controller.setLanguage(code);
        },
      ),
    );
  }
}
