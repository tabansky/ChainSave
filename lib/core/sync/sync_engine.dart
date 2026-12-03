import 'package:drift/drift.dart';

import '../db/app_database.dart';
import '../time/hlc.dart';
import 'change_set.dart';
import 'identity.dart';
import 'relay_client.dart';
import 'sync_crypto.dart';

/// The relay's sequence went backwards (reset or restored), so the local
/// cursor no longer refers to the relay's history and a repair is required.
class SyncRepairRequired implements Exception {
  SyncRepairRequired(this.message);

  final String message;

  @override
  String toString() => 'SyncRepairRequired: $message';
}

/// One push → pull → ACK pass over a relay (spec §10), persisting a cursor per
/// relay URL.
class SyncEngine {
  SyncEngine({required this.db, required this.crypto, required this.clock});

  final AppDatabase db;
  final SyncCrypto crypto;
  final HlcClock clock;

  Future<void> runOnce({
    required IdentityState identity,
    required Uri relayUrl,
    required RelayClient client,
    DateTime? now,
  }) async {
    await syncToHead(
      identity: identity,
      relayUrl: relayUrl,
      client: client,
      now: now,
    );
  }

  /// One push → pull → ACK pass, returning the relay head this run synced to.
  Future<({int seq, String stateHash})> syncToHead({
    required IdentityState identity,
    required Uri relayUrl,
    required RelayClient client,
    DateTime? now,
  }) async {
    final at = now ?? DateTime.now();
    final url = relayUrl.toString();
    final existing = await (db.select(
      db.relayCursors,
    )..where((t) => t.relayUrl.equals(url))).getSingleOrNull();
    var lastPulledSeq = existing?.lastPulledSeq ?? 0;
    var lastAckSeq = existing?.lastAckSeq ?? 0;
    var stateHash = existing?.stateHash;
    var lastSeen = existing?.lastSeen;
    final epoch = existing?.epoch ?? 0;

    Future<void> persist() => db
        .into(db.relayCursors)
        .insertOnConflictUpdate(
          RelayCursorsCompanion.insert(
            relayUrl: url,
            lastPulledSeq: Value(lastPulledSeq),
            lastAckSeq: Value(lastAckSeq),
            stateHash: Value(stateHash),
            epoch: Value(epoch),
            lastSeen: Value(lastSeen),
          ),
        );

    final head = await client.heads();
    if (head.seq < lastPulledSeq) {
      throw SyncRepairRequired(
        'Relay $url is at seq ${head.seq}, below $lastPulledSeq',
      );
    }

    if (lastAckSeq < lastPulledSeq) {
      // The previous run applied these changes but its ACK failed.
      await client.ack(lastPulledSeq);
      lastAckSeq = lastPulledSeq;
      await persist();
    }

    final dirty = await db.select(db.syncDirty).get();
    if (dirty.isNotEmpty) {
      final changeSet = await buildChangeSet(
        db,
        identity: identity,
        crypto: crypto,
        baseStateHash: stateHash ?? '',
        now: at,
      );
      await client.push(changeSet);
      await markChangeSetSynced(db, changeSet);
      stateHash = changeSet.newStateHash;
      await persist();
    }

    while (true) {
      final changes = await client.pull(since: lastPulledSeq, limit: 100);
      if (changes.isEmpty) break;
      for (final change in changes) {
        if (change.seq <= lastPulledSeq) {
          throw RelayProtocolError(
            'Relay returned seq ${change.seq} at or below $lastPulledSeq',
          );
        }
        final result = await applyChangeSet(
          db,
          change.changeSet,
          identity: identity,
          crypto: crypto,
          now: at,
          clock: clock,
        );
        lastPulledSeq = change.seq;
        stateHash = result.mergedStateHash;
        await persist();
      }
      await client.ack(lastPulledSeq);
      lastAckSeq = lastPulledSeq;
      await persist();
    }

    lastSeen = at.millisecondsSinceEpoch;
    await persist();
    return (seq: lastPulledSeq, stateHash: stateHash ?? '');
  }
}
