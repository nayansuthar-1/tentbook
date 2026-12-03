import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const supportedLanguageCodes = {'en', 'hi'};
const languagePreferenceKey = 'tentbook.language';

abstract class LocaleStore {
  Future<String?> readCode();
  Future<void> writeCode(String code);
}

class PreferencesLocaleStore implements LocaleStore {
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  @override
  Future<String?> readCode() => _preferences.getString(languagePreferenceKey);

  @override
  Future<void> writeCode(String code) =>
      _preferences.setString(languagePreferenceKey, code);
}

String normalizeLanguage(String? code) =>
    supportedLanguageCodes.contains(code) ? code! : 'en';

Future<String> loadInitialLanguage(LocaleStore store) async {
  try {
    return normalizeLanguage(await store.readCode());
  } catch (_) {
    return 'en';
  }
}

final localeStoreProvider = Provider<LocaleStore>(
  (ref) => PreferencesLocaleStore(),
);

final initialLanguageProvider = Provider<String>((ref) => 'en');

final localeControllerProvider = NotifierProvider<LocaleController, Locale>(
  LocaleController.new,
);

class LocaleController extends Notifier<Locale> {
  @override
  Locale build() =>
      Locale(normalizeLanguage(ref.watch(initialLanguageProvider)));

  Future<void> setLanguage(String code) async {
    final normalized = normalizeLanguage(code);
    if (state.languageCode == normalized) return;
    await ref.read(localeStoreProvider).writeCode(normalized);
    state = Locale(normalized);
  }
}
