import 'package:daily_spark/l10n/habit_translation.dart';
import 'package:daily_spark/l10n/strings.dart';
import 'package:daily_spark/state/locale_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;

void main() {
  tearDown(() { Strings.locale = const Locale('en'); HabitTranslation.request = http.get; HabitTranslation.clearCache(); });
  test('six new catalogs and both Chinese scripts resolve distinct translations', () {
    for (final code in ['fr', 'es', 'de', 'ru', 'zhHans', 'zhHant']) {
      expect(Strings.translationsFor(code).length, Strings.translationsFor('ar').length);
      expect(Strings.languageNames[code], isNotEmpty);
    }
    Strings.locale = const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans');
    expect(tr('Habits'), '习惯');
    Strings.locale = const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant');
    expect(tr('Habits'), '習慣');
    expect(Strings.codeFor(Strings.locale), 'zhHant');
  });
  test('selected language persists across controller recreation', () async {
    SharedPreferences.setMockInitialValues({});
    final first = ProviderContainer();
    first.read(localeProvider);
    await Future<void>.delayed(Duration.zero);
    await first.read(localeProvider.notifier).setLanguage('zhHant');
    expect(first.read(localeProvider).scriptCode, 'Hant');
    first.dispose();
    final second = ProviderContainer();
    second.read(localeProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(second.read(localeProvider).scriptCode, 'Hant');
    second.dispose();
  });
  test('Chinese and German habit titles use corresponding translation targets', () async {
    final targets = <String>[];
    HabitTranslation.request = (uri) async {
      targets.add(uri.queryParameters['tl']!);
      return http.Response('["translated"]', 200);
    };
    for (final lang in ['de', 'zh-CN', 'zh-TW']) {
      await HabitTranslation.translate('Read', lang);
    }
    expect(targets, ['de', 'zh-CN', 'zh-TW']);
  });
}
