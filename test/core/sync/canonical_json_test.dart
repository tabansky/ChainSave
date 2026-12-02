import 'package:favourites/core/sync/canonical_json.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sorts object keys and emits no whitespace', () {
    expect(canonicalJson({'b': 2, 'a': 1}), '{"a":1,"b":2}');
  });

  test('preserves array order and emits UTF-8 characters literally', () {
    expect(canonicalJson(['é', 'a']), '["é","a"]');
    expect(canonicalJson({'text': 'Привет 😀'}), '{"text":"Привет 😀"}');
    expect(
      canonicalJson({'text': 'line\n"quoted"'}),
      '{"text":"line\\n\\"quoted\\""}',
    );
  });

  test('emits null explicitly and keeps booleans', () {
    expect(
      canonicalJson({'a': null, 'b': true, 'c': false}),
      '{"a":null,"b":true,"c":false}',
    );
  });

  test('rejects doubles and non-JSON values', () {
    expect(() => canonicalJson(1.5), throwsA(isA<CanonicalJsonException>()));
    expect(
      () => canonicalJson(double.nan),
      throwsA(isA<CanonicalJsonException>()),
    );
    expect(
      () => canonicalJson(double.infinity),
      throwsA(isA<CanonicalJsonException>()),
    );
    expect(
      () => canonicalJson(DateTime(2026)),
      throwsA(isA<CanonicalJsonException>()),
    );
  });

  test('rejects integers outside the 2^53-1 range', () {
    expect(
      () => canonicalJson(9007199254740992),
      throwsA(isA<CanonicalJsonException>()),
    );
    expect(
      () => canonicalJson(-9007199254740992),
      throwsA(isA<CanonicalJsonException>()),
    );
    expect(
      () => canonicalJson(-9223372036854775807 - 1),
      throwsA(isA<CanonicalJsonException>()),
    );
  });

  test('rejects non-string map keys', () {
    expect(
      () => canonicalJson({1: 'a'}),
      throwsA(isA<CanonicalJsonException>()),
    );
  });
}
