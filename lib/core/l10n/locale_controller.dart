import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_strings.dart';

/// Language codes with an entry in [appStrings].
const supportedLanguages = ['en', 'vi'];

const _languageKey = 'language';

/// Holds the active language and resolves `section.key` lookups into
/// [appStrings], mirroring the web app's i18n context. A [ChangeNotifier]
/// so `LocaleScope`/`ListenableBuilder` can rebuild on language change.
/// The choice is persisted with shared_preferences.
class LocaleController extends ChangeNotifier {
  LocaleController([String initial = 'vi']) : _language = initial {
    _loadSavedLanguage();
  }

  String _language;
  String get language => _language;
  Locale get locale => Locale(_language);

  Future<void> _loadSavedLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_languageKey);
      if (saved != null && supportedLanguages.contains(saved) && saved != _language) {
        _language = saved;
        notifyListeners();
      }
    } catch (_) {
      // Storage unavailable — fall back to the initial language.
    }
  }

  void setLanguage(String language) {
    if (_language == language || !supportedLanguages.contains(language)) return;
    _language = language;
    notifyListeners();
    _saveLanguage(language);
  }

  Future<void> _saveLanguage(String language) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_languageKey, language);
    } catch (_) {}
  }

  /// Looks up [key] in the active language, falling back to English and
  /// then to the key itself. `{name}`-style placeholders are filled from
  /// [params].
  String translate(String key, {Map<String, String>? params}) {
    var value = appStrings[_language]?[key] ?? appStrings['en']?[key] ?? key;
    if (params != null) {
      for (final entry in params.entries) {
        value = value.replaceAll('{${entry.key}}', entry.value);
      }
    }
    return value;
  }
}

/// Exposes the app-wide [LocaleController], mirroring `AuthScope`.
class LocaleScope extends InheritedNotifier<LocaleController> {
  const LocaleScope({super.key, required LocaleController controller, required super.child})
    : super(notifier: controller);

  static LocaleController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LocaleScope>();
    assert(scope != null, 'LocaleScope.of() called with no LocaleScope ancestor');
    return scope!.notifier!;
  }
}

extension LocalizationX on BuildContext {
  String tr(String key, {Map<String, String>? params}) => LocaleScope.of(this).translate(key, params: params);
}
