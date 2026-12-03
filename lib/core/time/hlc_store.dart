import '../db/app_database.dart';

/// The newest HLC stored anywhere, so a fresh clock starts after every
/// change this device has already applied.
Future<String?> readMaxHlcText(AppDatabase db) async {
  final row = await db
      .customSelect(
        'SELECT max(hlc) AS m FROM ('
        'SELECT hlc FROM chats UNION ALL '
        'SELECT hlc FROM items UNION ALL '
        'SELECT hlc FROM attachments UNION ALL '
        'SELECT hlc FROM item_tags)',
      )
      .getSingleOrNull();
  return row?.read<String?>('m');
}
