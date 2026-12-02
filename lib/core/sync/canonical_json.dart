import 'dart:convert';

/// Canonical JSON for sync hashes (spec §7.8): sorted keys, no whitespace,
/// integers only, explicit nulls, UTF-8 characters left unescaped.
class CanonicalJsonException implements Exception {
  CanonicalJsonException(this.message);
  final String message;

  @override
  String toString() => 'CanonicalJsonException: $message';
}

const _maxSafeInteger = 9007199254740991;

// shortcut: duplicate-key rejection belongs to the sync payload decoder;
// canonicalJson takes an already-parsed Map, where duplicates cannot survive.
String canonicalJson(Object? value) {
  final out = StringBuffer();
  _write(value, out);
  return out.toString();
}

void _write(Object? value, StringBuffer out) {
  switch (value) {
    case null:
      out.write('null');
    case bool():
      out.write(value ? 'true' : 'false');
    case int():
      if (value > _maxSafeInteger || value < -_maxSafeInteger) {
        throw CanonicalJsonException('Integer $value exceeds 2^53-1');
      }
      out.write(value.toString());
    case String():
      out.write(jsonEncode(value));
    case List():
      out.write('[');
      for (var i = 0; i < value.length; i++) {
        if (i > 0) out.write(',');
        _write(value[i], out);
      }
      out.write(']');
    case Map():
      final keys = value.keys.toList();
      for (final key in keys) {
        if (key is! String) {
          throw CanonicalJsonException('Object key is not a string: $key');
        }
      }
      keys.sort();
      out.write('{');
      for (var i = 0; i < keys.length; i++) {
        if (i > 0) out.write(',');
        out
          ..write(jsonEncode(keys[i]))
          ..write(':');
        _write(value[keys[i]], out);
      }
      out.write('}');
    default:
      throw CanonicalJsonException(
        'Unsupported value type: ${value.runtimeType}',
      );
  }
}
