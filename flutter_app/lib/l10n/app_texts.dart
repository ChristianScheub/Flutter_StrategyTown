import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:i18next/i18next.dart';

/// The texts of the app, in every language, all in the one file [asset]: its top keys are the language codes ("en", "de"),
/// below them the sections ("start", "setup", …), which are the namespaces of i18next: `context.t('start:continue')`.
///
/// The language follows the device; what a language does not have is shown in English. A new language is a new block in
/// the file (docs/i18n.md).
abstract final class AppTexts {
  static const asset = 'assets/i18n/translations.json';
  static const _english = Locale('en');

  /// The values put into a text are shown as they are: nothing here is HTML.
  static const _options = I18NextOptions(fallbackLocales: [_english], escapeValue: false);

  static ResourceStore _store = ResourceStore();
  static List<Locale> _locales = const [_english];
  static Locale _current = _english;

  /// The texts in the language the app shows now, for code without a BuildContext (see [tr]). English until the app has
  /// found its language, and in tests that have no [delegates].
  static I18Next get current => _currentTexts ??= forLocale(_current);
  static I18Next? _currentTexts;

  /// The languages of the file, English first: Flutter takes the first for a device whose language is not there.
  static List<Locale> get locales => _locales;

  /// Reads the file. Called before the app starts.
  static Future<void> load([AssetBundle? bundle]) async => use(await (bundle ?? rootBundle).loadString(asset));

  /// Takes [json], the content of [asset], as the texts of the app.
  static void use(String json) {
    final languages = jsonDecode(json) as Map<String, dynamic>;
    final store = ResourceStore();
    for (final MapEntry(key: code, value: sections) in languages.entries) {
      store.addLocale(Locale(code), sections as Map<String, dynamic>);
    }
    _store = store;
    _currentTexts = null;
    _locales = [_english, for (final code in languages.keys) if (code != _english.languageCode) Locale(code)];
  }

  static I18Next forLocale(Locale locale) => I18Next(Locale(locale.languageCode), _store, options: _options);

  /// For `MaterialApp.localizationsDelegates`: these texts, and those of Flutter's own widgets.
  // The app still builds on Flutter releases before material_ui.
  // ignore: deprecated_member_use
  static List<LocalizationsDelegate<dynamic>> get delegates => [const _Delegate(), ...GlobalMaterialLocalizations.delegates];
}

class _Delegate extends LocalizationsDelegate<I18Next> {
  const _Delegate();

  @override
  bool isSupported(Locale locale) => AppTexts.locales.any((l) => l.languageCode == locale.languageCode);

  @override
  Future<I18Next> load(Locale locale) {
    AppTexts._current = locale;
    AppTexts._currentTexts = null;
    return SynchronousFuture(AppTexts.forLocale(locale));
  }

  @override
  bool shouldReload(_Delegate old) => false;
}

/// The text of [key] in the language of the app, for services and helpers that have no BuildContext. A widget uses
/// `context.t` instead: it is built again when the language changes, a text made with this is not.
String tr(String key, {int? count, String? context, Map<String, Object> args = const {}, String? fallback}) =>
    AppTexts.current.t(key,
        count: count, context: context, variables: {...args}, orElse: fallback == null ? null : (_) => fallback);

extension AppTextsOfContext on BuildContext {
  /// The text of [key] ("section:name") in the language of the app, in English where there is no [AppTexts.delegates]
  /// (a widget test).
  ///
  /// [args] fill the {{placeholders}}. [count] fills {{count}} and picks the plural ("name_plural"); [context] picks a
  /// variant ("name_country") where a language has one. [fallback] is shown when the key is in no language (else the key).
  String t(String key, {int? count, String? context, Map<String, Object> args = const {}, String? fallback}) =>
      (I18Next.of(this) ?? AppTexts.forLocale(const Locale('en'))).t(key,
          count: count,
          context: context,
          variables: {...args},
          orElse: fallback == null ? null : (_) => fallback);
}
