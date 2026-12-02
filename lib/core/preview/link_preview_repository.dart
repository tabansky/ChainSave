import 'package:drift/drift.dart';

import '../db/app_database.dart';

class LinkPreviewRepository {
  LinkPreviewRepository(this.db);

  final AppDatabase db;

  Future<LinkPreviewRow?> get(String itemId) => (db.select(
    db.linkPreviews,
  )..where((t) => t.itemId.equals(itemId))).getSingleOrNull();

  Future<void> upsert(
    String itemId, {
    Uint8List? image,
    String? mimeType,
    required int fetchedAt,
  }) => db
      .into(db.linkPreviews)
      .insertOnConflictUpdate(
        LinkPreviewsCompanion.insert(
          itemId: itemId,
          image: Value(image),
          mimeType: Value(mimeType),
          fetchedAt: fetchedAt,
        ),
      );

  Future<void> delete(String itemId) =>
      (db.delete(db.linkPreviews)..where((t) => t.itemId.equals(itemId))).go();
}
