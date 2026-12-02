import 'package:drift/drift.dart';

@DataClassName('ChatRow')
class Chats extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get nameNormalized => text()();
  BoolColumn get isSaved => boolean().withDefault(const Constant(false))();
  TextColumn get hlc => text()();
  TextColumn get fieldHlc => text().withDefault(const Constant('{}'))();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ItemRow')
class Items extends Table {
  TextColumn get id => text()();
  TextColumn get chatId => text().references(Chats, #id)();
  // The SQL column is `text`; the Dart getter avoids shadowing text().
  TextColumn get itemText => text().named('text').nullable()();
  TextColumn get url => text().nullable()();
  TextColumn get title => text().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get domain => text().nullable()();
  TextColumn get metadataJson => text().nullable()();
  TextColumn get searchText => text().withDefault(const Constant(''))();
  TextColumn get hlc => text()();
  TextColumn get fieldHlc => text().withDefault(const Constant('{}'))();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('AttachmentRow')
class Attachments extends Table {
  TextColumn get id => text()();
  TextColumn get itemId => text().references(Items, #id)();
  TextColumn get kind => text()();
  TextColumn get fileName => text()();
  TextColumn get mimeType => text().nullable()();
  IntColumn get sizeBytes => integer()();
  TextColumn get blobId => text()();
  IntColumn get width => integer().nullable()();
  IntColumn get height => integer().nullable()();
  IntColumn get durationMs => integer().nullable()();
  TextColumn get hlc => text()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();
  @override
  Set<Column> get primaryKey => {id};
}

/// Canonical blob metadata that travels with an attachment entity. Unlike
/// `blobs`, this survives local cache eviction and keeps manifests identical
/// across devices that have not downloaded the bytes yet.
@DataClassName('BlobMetaRow')
class BlobMeta extends Table {
  TextColumn get id => text()();
  TextColumn get sha256 => text()();
  IntColumn get sizeBytes => integer()();
  BlobColumn get key => blob()();
  TextColumn get originDeviceId => text().nullable()();
  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('BlobRow')
class Blobs extends Table {
  TextColumn get id => text()();
  TextColumn get path => text()();
  IntColumn get sizeBytes => integer()();
  TextColumn get sha256 => text()();
  BlobColumn get key => blob()();
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();
  TextColumn get originDeviceId => text().nullable()();
  IntColumn get lastAccess => integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer()();
  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ItemTagRow')
class ItemTags extends Table {
  TextColumn get itemId => text().references(Items, #id)();
  TextColumn get tagNormalized => text()();
  TextColumn get tagName => text()();
  BoolColumn get present => boolean().withDefault(const Constant(true))();
  TextColumn get hlc => text()();
  @override
  Set<Column> get primaryKey => {itemId, tagNormalized};
}

@DataClassName('SpaceConfigRow')
class SpaceConfigs extends Table {
  IntColumn get id => integer().customConstraint('NOT NULL CHECK (id = 1)')();
  TextColumn get spaceId => text()();
  TextColumn get primaryRelayUrl => text().nullable()();
  IntColumn get descriptorEpoch => integer().withDefault(const Constant(0))();
  TextColumn get descriptorJson => text().nullable()();
  TextColumn get ownerSignPub => text().nullable()();
  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RecoveryBundleRow')
class RecoveryBundles extends Table {
  TextColumn get spaceId => text()();
  BlobColumn get ciphertext => blob()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  IntColumn get updatedAt => integer()();
  @override
  Set<Column> get primaryKey => {spaceId};
}

@DataClassName('KeyEnvelopeRow')
class KeyEnvelopes extends Table {
  TextColumn get spaceId => text()();
  IntColumn get epoch => integer()();
  TextColumn get deviceId => text()();
  BlobColumn get envelope => blob()();
  @override
  Set<Column> get primaryKey => {spaceId, epoch, deviceId};
}

@DataClassName('RelayCursorRow')
class RelayCursors extends Table {
  TextColumn get relayUrl => text()();
  IntColumn get lastPulledSeq => integer().withDefault(const Constant(0))();
  IntColumn get lastAckSeq => integer().withDefault(const Constant(0))();
  TextColumn get stateHash => text().nullable()();
  IntColumn get epoch => integer().withDefault(const Constant(0))();
  IntColumn get lastSeen => integer().nullable()();
  @override
  Set<Column> get primaryKey => {relayUrl};
}

@DataClassName('DeviceCacheRow')
class DevicesCache extends Table {
  TextColumn get deviceId => text()();
  TextColumn get name => text().nullable()();
  TextColumn get platform => text().nullable()();
  TextColumn get signPub => text().nullable()();
  TextColumn get wrapPub => text().nullable()();
  TextColumn get cert => text().nullable()();
  IntColumn get lastSeen => integer().nullable()();
  BoolColumn get revoked => boolean().withDefault(const Constant(false))();
  @override
  Set<Column> get primaryKey => {deviceId};
}

@DataClassName('AppSettingRow')
class AppSettingRows extends Table {
  @override
  String get tableName => 'app_settings';
  TextColumn get key => text()();
  TextColumn get value => text()();
  @override
  Set<Column> get primaryKey => {key};
}

@DataClassName('LinkPreviewRow')
class LinkPreviews extends Table {
  TextColumn get itemId => text().references(Items, #id)();
  BlobColumn get image => blob().nullable()();
  TextColumn get mimeType => text().nullable()();
  IntColumn get fetchedAt => integer()();
  @override
  Set<Column> get primaryKey => {itemId};
}

class SyncDirty extends Table {
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  @override
  Set<Column> get primaryKey => {entityType, entityId};
}
