import 'dart:typed_data';

import 'package:favourites/core/preview/link_preview_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_database.dart';

void main() {
  test('upserts, reads and deletes a thumbnail', () async {
    final db = await createTestDatabase();
    await seedWidgetData(db);
    final itemId = (await db.select(db.items).get()).first.id;
    final repo = LinkPreviewRepository(db);
    await repo.upsert(
      itemId,
      image: Uint8List.fromList([1, 2]),
      mimeType: 'image/png',
      fetchedAt: 7,
    );
    final row = await repo.get(itemId);
    expect(row!.mimeType, 'image/png');
    expect(row.image, [1, 2]);
    expect(row.fetchedAt, 7);
    await repo.delete(itemId);
    expect(await repo.get(itemId), isNull);
    await db.close();
  });
}
