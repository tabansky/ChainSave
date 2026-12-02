import 'dart:typed_data';

import 'package:favourites/core/sync/hashing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final key = Uint8List.fromList(List.generate(32, (i) => i));

  test('matches the spec entity:item test vector', () {
    expect(
      entityVersionHash(
        spaceHashKey: key,
        type: 'item',
        payload: const {'deleted': false, 'id': '1', 'text': 'Flutter'},
      ),
      'ea133e785e46714b5bacaef7baa489cb6e4d70012b63add7654309ef98eb31f2',
    );
  });

  test('matches the spec empty manifest test vector', () {
    expect(
      manifestStateHash(
        spaceHashKey: key,
        state: const {'blobs': [], 'entities': [], 'schemaVersion': 1},
      ),
      '8195d665ab321168a157e2a956b54afd93012a3888c432a97996f54daefbfc57',
    );
  });

  test('rejects a SpaceHashKey that is not 32 bytes', () {
    expect(
      () => entityVersionHash(
        spaceHashKey: const [1, 2],
        type: 'item',
        payload: const {},
      ),
      throwsArgumentError,
    );
  });

  test('entity hashes differ by type, key and payload', () {
    const payload = {'deleted': false, 'id': '1', 'text': 'Flutter'};
    final item = entityVersionHash(
      spaceHashKey: key,
      type: 'item',
      payload: payload,
    );
    final chat = entityVersionHash(
      spaceHashKey: key,
      type: 'chat',
      payload: payload,
    );
    final otherKey = entityVersionHash(
      spaceHashKey: Uint8List.fromList(List.filled(32, 1)),
      type: 'item',
      payload: payload,
    );
    final changed = entityVersionHash(
      spaceHashKey: key,
      type: 'item',
      payload: const {'deleted': false, 'id': '1', 'text': 'Sqlite'},
    );

    expect(chat, isNot(item));
    expect(otherKey, isNot(item));
    expect(changed, isNot(item));
  });
}
