import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/src/core/translations.dart';
import 'package:netsight/src/model/translation.dart';

void main() {
  test('every translation key resolves in every supported language', () {
    for (final languageCode in ['en', 'pl']) {
      for (final key in TranslationKey.values) {
        final value = Translations.get(languageCode: languageCode, key: key);
        expect(
          value,
          isNot(key.toString()),
          reason: '$languageCode is missing $key',
        );
        expect(value, isNotEmpty, reason: '$languageCode has empty $key');
      }
    }
  });
}
