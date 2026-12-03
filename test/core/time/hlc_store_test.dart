import 'package:favourites/core/repositories/chat_repository.dart';
import 'package:favourites/core/repositories/item_repository.dart';
import 'package:favourites/core/time/hlc.dart';
import 'package:favourites/core/time/hlc_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_database.dart';

void main() {
  test('readMaxHlcText returns the newest HLC across tables', () async {
    final db = await createTestDatabase();
    final clock = HlcClock(deviceId: 'device-a');
    final chats = ChatRepository(db, clock);
    final items = ItemRepository(db, clock);
    final chat = await chats.create('Dev');
    await items.add(chatId: chat.id, text: 'newest');
    final rows = [
      for (final row in await db.select(db.chats).get()) row.hlc,
      for (final row in await db.select(db.items).get()) row.hlc,
    ];
    final newest = rows.reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
    final actual = Hlc.parse((await readMaxHlcText(db))!);
    expect(actual.text.compareTo(newest), greaterThanOrEqualTo(0));
  });
}
