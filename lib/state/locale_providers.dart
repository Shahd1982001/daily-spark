import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/strings.dart';

/// LOGIC layer — the app language, persisted locally.
class LocaleController extends Notifier<Locale> {
  static const _kLocale = 'ds_locale';

  @override
  Locale build() {
    Future.microtask(_load);
    return const Locale('en');
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_kLocale);
    if (code != null && Strings.languageNames.containsKey(code)) state = _localeFor(code);
  }

  static Locale _localeFor(String code) => switch (code) {
    'zhHans' => const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    'zhHant' => const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    _ => Locale(code),
  };

  Future<void> setLanguage(String code) async {
    if (!Strings.languageNames.containsKey(code)) throw ArgumentError.value(code, 'code');
    state = _localeFor(code);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLocale, code);
  }
}

final localeProvider =
    NotifierProvider<LocaleController, Locale>(LocaleController.new);
