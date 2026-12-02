// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ChatsTable extends Chats with TableInfo<$ChatsTable, ChatRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChatsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameNormalizedMeta = const VerificationMeta(
    'nameNormalized',
  );
  @override
  late final GeneratedColumn<String> nameNormalized = GeneratedColumn<String>(
    'name_normalized',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isSavedMeta = const VerificationMeta(
    'isSaved',
  );
  @override
  late final GeneratedColumn<bool> isSaved = GeneratedColumn<bool>(
    'is_saved',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_saved" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _hlcMeta = const VerificationMeta('hlc');
  @override
  late final GeneratedColumn<String> hlc = GeneratedColumn<String>(
    'hlc',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fieldHlcMeta = const VerificationMeta(
    'fieldHlc',
  );
  @override
  late final GeneratedColumn<String> fieldHlc = GeneratedColumn<String>(
    'field_hlc',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    nameNormalized,
    isSaved,
    hlc,
    fieldHlc,
    deleted,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chats';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChatRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('name_normalized')) {
      context.handle(
        _nameNormalizedMeta,
        nameNormalized.isAcceptableOrUnknown(
          data['name_normalized']!,
          _nameNormalizedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_nameNormalizedMeta);
    }
    if (data.containsKey('is_saved')) {
      context.handle(
        _isSavedMeta,
        isSaved.isAcceptableOrUnknown(data['is_saved']!, _isSavedMeta),
      );
    }
    if (data.containsKey('hlc')) {
      context.handle(
        _hlcMeta,
        hlc.isAcceptableOrUnknown(data['hlc']!, _hlcMeta),
      );
    } else if (isInserting) {
      context.missing(_hlcMeta);
    }
    if (data.containsKey('field_hlc')) {
      context.handle(
        _fieldHlcMeta,
        fieldHlc.isAcceptableOrUnknown(data['field_hlc']!, _fieldHlcMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ChatRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChatRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      nameNormalized: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_normalized'],
      )!,
      isSaved: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_saved'],
      )!,
      hlc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc'],
      )!,
      fieldHlc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field_hlc'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ChatsTable createAlias(String alias) {
    return $ChatsTable(attachedDatabase, alias);
  }
}

class ChatRow extends DataClass implements Insertable<ChatRow> {
  final String id;
  final String name;
  final String nameNormalized;
  final bool isSaved;
  final String hlc;
  final String fieldHlc;
  final bool deleted;
  final int createdAt;
  final int updatedAt;
  const ChatRow({
    required this.id,
    required this.name,
    required this.nameNormalized,
    required this.isSaved,
    required this.hlc,
    required this.fieldHlc,
    required this.deleted,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['name_normalized'] = Variable<String>(nameNormalized);
    map['is_saved'] = Variable<bool>(isSaved);
    map['hlc'] = Variable<String>(hlc);
    map['field_hlc'] = Variable<String>(fieldHlc);
    map['deleted'] = Variable<bool>(deleted);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ChatsCompanion toCompanion(bool nullToAbsent) {
    return ChatsCompanion(
      id: Value(id),
      name: Value(name),
      nameNormalized: Value(nameNormalized),
      isSaved: Value(isSaved),
      hlc: Value(hlc),
      fieldHlc: Value(fieldHlc),
      deleted: Value(deleted),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory ChatRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChatRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      nameNormalized: serializer.fromJson<String>(json['nameNormalized']),
      isSaved: serializer.fromJson<bool>(json['isSaved']),
      hlc: serializer.fromJson<String>(json['hlc']),
      fieldHlc: serializer.fromJson<String>(json['fieldHlc']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'nameNormalized': serializer.toJson<String>(nameNormalized),
      'isSaved': serializer.toJson<bool>(isSaved),
      'hlc': serializer.toJson<String>(hlc),
      'fieldHlc': serializer.toJson<String>(fieldHlc),
      'deleted': serializer.toJson<bool>(deleted),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ChatRow copyWith({
    String? id,
    String? name,
    String? nameNormalized,
    bool? isSaved,
    String? hlc,
    String? fieldHlc,
    bool? deleted,
    int? createdAt,
    int? updatedAt,
  }) => ChatRow(
    id: id ?? this.id,
    name: name ?? this.name,
    nameNormalized: nameNormalized ?? this.nameNormalized,
    isSaved: isSaved ?? this.isSaved,
    hlc: hlc ?? this.hlc,
    fieldHlc: fieldHlc ?? this.fieldHlc,
    deleted: deleted ?? this.deleted,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ChatRow copyWithCompanion(ChatsCompanion data) {
    return ChatRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      nameNormalized: data.nameNormalized.present
          ? data.nameNormalized.value
          : this.nameNormalized,
      isSaved: data.isSaved.present ? data.isSaved.value : this.isSaved,
      hlc: data.hlc.present ? data.hlc.value : this.hlc,
      fieldHlc: data.fieldHlc.present ? data.fieldHlc.value : this.fieldHlc,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChatRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('nameNormalized: $nameNormalized, ')
          ..write('isSaved: $isSaved, ')
          ..write('hlc: $hlc, ')
          ..write('fieldHlc: $fieldHlc, ')
          ..write('deleted: $deleted, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    nameNormalized,
    isSaved,
    hlc,
    fieldHlc,
    deleted,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChatRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.nameNormalized == this.nameNormalized &&
          other.isSaved == this.isSaved &&
          other.hlc == this.hlc &&
          other.fieldHlc == this.fieldHlc &&
          other.deleted == this.deleted &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ChatsCompanion extends UpdateCompanion<ChatRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> nameNormalized;
  final Value<bool> isSaved;
  final Value<String> hlc;
  final Value<String> fieldHlc;
  final Value<bool> deleted;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ChatsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.nameNormalized = const Value.absent(),
    this.isSaved = const Value.absent(),
    this.hlc = const Value.absent(),
    this.fieldHlc = const Value.absent(),
    this.deleted = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChatsCompanion.insert({
    required String id,
    required String name,
    required String nameNormalized,
    this.isSaved = const Value.absent(),
    required String hlc,
    this.fieldHlc = const Value.absent(),
    this.deleted = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       nameNormalized = Value(nameNormalized),
       hlc = Value(hlc),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<ChatRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? nameNormalized,
    Expression<bool>? isSaved,
    Expression<String>? hlc,
    Expression<String>? fieldHlc,
    Expression<bool>? deleted,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (nameNormalized != null) 'name_normalized': nameNormalized,
      if (isSaved != null) 'is_saved': isSaved,
      if (hlc != null) 'hlc': hlc,
      if (fieldHlc != null) 'field_hlc': fieldHlc,
      if (deleted != null) 'deleted': deleted,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChatsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? nameNormalized,
    Value<bool>? isSaved,
    Value<String>? hlc,
    Value<String>? fieldHlc,
    Value<bool>? deleted,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ChatsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      nameNormalized: nameNormalized ?? this.nameNormalized,
      isSaved: isSaved ?? this.isSaved,
      hlc: hlc ?? this.hlc,
      fieldHlc: fieldHlc ?? this.fieldHlc,
      deleted: deleted ?? this.deleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (nameNormalized.present) {
      map['name_normalized'] = Variable<String>(nameNormalized.value);
    }
    if (isSaved.present) {
      map['is_saved'] = Variable<bool>(isSaved.value);
    }
    if (hlc.present) {
      map['hlc'] = Variable<String>(hlc.value);
    }
    if (fieldHlc.present) {
      map['field_hlc'] = Variable<String>(fieldHlc.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChatsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('nameNormalized: $nameNormalized, ')
          ..write('isSaved: $isSaved, ')
          ..write('hlc: $hlc, ')
          ..write('fieldHlc: $fieldHlc, ')
          ..write('deleted: $deleted, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ItemsTable extends Items with TableInfo<$ItemsTable, ItemRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chatIdMeta = const VerificationMeta('chatId');
  @override
  late final GeneratedColumn<String> chatId = GeneratedColumn<String>(
    'chat_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES chats (id)',
    ),
  );
  static const VerificationMeta _itemTextMeta = const VerificationMeta(
    'itemText',
  );
  @override
  late final GeneratedColumn<String> itemText = GeneratedColumn<String>(
    'text',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _domainMeta = const VerificationMeta('domain');
  @override
  late final GeneratedColumn<String> domain = GeneratedColumn<String>(
    'domain',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _metadataJsonMeta = const VerificationMeta(
    'metadataJson',
  );
  @override
  late final GeneratedColumn<String> metadataJson = GeneratedColumn<String>(
    'metadata_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _searchTextMeta = const VerificationMeta(
    'searchText',
  );
  @override
  late final GeneratedColumn<String> searchText = GeneratedColumn<String>(
    'search_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _hlcMeta = const VerificationMeta('hlc');
  @override
  late final GeneratedColumn<String> hlc = GeneratedColumn<String>(
    'hlc',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fieldHlcMeta = const VerificationMeta(
    'fieldHlc',
  );
  @override
  late final GeneratedColumn<String> fieldHlc = GeneratedColumn<String>(
    'field_hlc',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    chatId,
    itemText,
    url,
    title,
    description,
    domain,
    metadataJson,
    searchText,
    hlc,
    fieldHlc,
    deleted,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'items';
  @override
  VerificationContext validateIntegrity(
    Insertable<ItemRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('chat_id')) {
      context.handle(
        _chatIdMeta,
        chatId.isAcceptableOrUnknown(data['chat_id']!, _chatIdMeta),
      );
    } else if (isInserting) {
      context.missing(_chatIdMeta);
    }
    if (data.containsKey('text')) {
      context.handle(
        _itemTextMeta,
        itemText.isAcceptableOrUnknown(data['text']!, _itemTextMeta),
      );
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('domain')) {
      context.handle(
        _domainMeta,
        domain.isAcceptableOrUnknown(data['domain']!, _domainMeta),
      );
    }
    if (data.containsKey('metadata_json')) {
      context.handle(
        _metadataJsonMeta,
        metadataJson.isAcceptableOrUnknown(
          data['metadata_json']!,
          _metadataJsonMeta,
        ),
      );
    }
    if (data.containsKey('search_text')) {
      context.handle(
        _searchTextMeta,
        searchText.isAcceptableOrUnknown(data['search_text']!, _searchTextMeta),
      );
    }
    if (data.containsKey('hlc')) {
      context.handle(
        _hlcMeta,
        hlc.isAcceptableOrUnknown(data['hlc']!, _hlcMeta),
      );
    } else if (isInserting) {
      context.missing(_hlcMeta);
    }
    if (data.containsKey('field_hlc')) {
      context.handle(
        _fieldHlcMeta,
        fieldHlc.isAcceptableOrUnknown(data['field_hlc']!, _fieldHlcMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ItemRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ItemRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      chatId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chat_id'],
      )!,
      itemText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text'],
      ),
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      domain: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}domain'],
      ),
      metadataJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metadata_json'],
      ),
      searchText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}search_text'],
      )!,
      hlc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc'],
      )!,
      fieldHlc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}field_hlc'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ItemsTable createAlias(String alias) {
    return $ItemsTable(attachedDatabase, alias);
  }
}

class ItemRow extends DataClass implements Insertable<ItemRow> {
  final String id;
  final String chatId;
  final String? itemText;
  final String? url;
  final String? title;
  final String? description;
  final String? domain;
  final String? metadataJson;
  final String searchText;
  final String hlc;
  final String fieldHlc;
  final bool deleted;
  final int createdAt;
  final int updatedAt;
  const ItemRow({
    required this.id,
    required this.chatId,
    this.itemText,
    this.url,
    this.title,
    this.description,
    this.domain,
    this.metadataJson,
    required this.searchText,
    required this.hlc,
    required this.fieldHlc,
    required this.deleted,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['chat_id'] = Variable<String>(chatId);
    if (!nullToAbsent || itemText != null) {
      map['text'] = Variable<String>(itemText);
    }
    if (!nullToAbsent || url != null) {
      map['url'] = Variable<String>(url);
    }
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || domain != null) {
      map['domain'] = Variable<String>(domain);
    }
    if (!nullToAbsent || metadataJson != null) {
      map['metadata_json'] = Variable<String>(metadataJson);
    }
    map['search_text'] = Variable<String>(searchText);
    map['hlc'] = Variable<String>(hlc);
    map['field_hlc'] = Variable<String>(fieldHlc);
    map['deleted'] = Variable<bool>(deleted);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ItemsCompanion toCompanion(bool nullToAbsent) {
    return ItemsCompanion(
      id: Value(id),
      chatId: Value(chatId),
      itemText: itemText == null && nullToAbsent
          ? const Value.absent()
          : Value(itemText),
      url: url == null && nullToAbsent ? const Value.absent() : Value(url),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      domain: domain == null && nullToAbsent
          ? const Value.absent()
          : Value(domain),
      metadataJson: metadataJson == null && nullToAbsent
          ? const Value.absent()
          : Value(metadataJson),
      searchText: Value(searchText),
      hlc: Value(hlc),
      fieldHlc: Value(fieldHlc),
      deleted: Value(deleted),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory ItemRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ItemRow(
      id: serializer.fromJson<String>(json['id']),
      chatId: serializer.fromJson<String>(json['chatId']),
      itemText: serializer.fromJson<String?>(json['itemText']),
      url: serializer.fromJson<String?>(json['url']),
      title: serializer.fromJson<String?>(json['title']),
      description: serializer.fromJson<String?>(json['description']),
      domain: serializer.fromJson<String?>(json['domain']),
      metadataJson: serializer.fromJson<String?>(json['metadataJson']),
      searchText: serializer.fromJson<String>(json['searchText']),
      hlc: serializer.fromJson<String>(json['hlc']),
      fieldHlc: serializer.fromJson<String>(json['fieldHlc']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'chatId': serializer.toJson<String>(chatId),
      'itemText': serializer.toJson<String?>(itemText),
      'url': serializer.toJson<String?>(url),
      'title': serializer.toJson<String?>(title),
      'description': serializer.toJson<String?>(description),
      'domain': serializer.toJson<String?>(domain),
      'metadataJson': serializer.toJson<String?>(metadataJson),
      'searchText': serializer.toJson<String>(searchText),
      'hlc': serializer.toJson<String>(hlc),
      'fieldHlc': serializer.toJson<String>(fieldHlc),
      'deleted': serializer.toJson<bool>(deleted),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ItemRow copyWith({
    String? id,
    String? chatId,
    Value<String?> itemText = const Value.absent(),
    Value<String?> url = const Value.absent(),
    Value<String?> title = const Value.absent(),
    Value<String?> description = const Value.absent(),
    Value<String?> domain = const Value.absent(),
    Value<String?> metadataJson = const Value.absent(),
    String? searchText,
    String? hlc,
    String? fieldHlc,
    bool? deleted,
    int? createdAt,
    int? updatedAt,
  }) => ItemRow(
    id: id ?? this.id,
    chatId: chatId ?? this.chatId,
    itemText: itemText.present ? itemText.value : this.itemText,
    url: url.present ? url.value : this.url,
    title: title.present ? title.value : this.title,
    description: description.present ? description.value : this.description,
    domain: domain.present ? domain.value : this.domain,
    metadataJson: metadataJson.present ? metadataJson.value : this.metadataJson,
    searchText: searchText ?? this.searchText,
    hlc: hlc ?? this.hlc,
    fieldHlc: fieldHlc ?? this.fieldHlc,
    deleted: deleted ?? this.deleted,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ItemRow copyWithCompanion(ItemsCompanion data) {
    return ItemRow(
      id: data.id.present ? data.id.value : this.id,
      chatId: data.chatId.present ? data.chatId.value : this.chatId,
      itemText: data.itemText.present ? data.itemText.value : this.itemText,
      url: data.url.present ? data.url.value : this.url,
      title: data.title.present ? data.title.value : this.title,
      description: data.description.present
          ? data.description.value
          : this.description,
      domain: data.domain.present ? data.domain.value : this.domain,
      metadataJson: data.metadataJson.present
          ? data.metadataJson.value
          : this.metadataJson,
      searchText: data.searchText.present
          ? data.searchText.value
          : this.searchText,
      hlc: data.hlc.present ? data.hlc.value : this.hlc,
      fieldHlc: data.fieldHlc.present ? data.fieldHlc.value : this.fieldHlc,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ItemRow(')
          ..write('id: $id, ')
          ..write('chatId: $chatId, ')
          ..write('itemText: $itemText, ')
          ..write('url: $url, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('domain: $domain, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('searchText: $searchText, ')
          ..write('hlc: $hlc, ')
          ..write('fieldHlc: $fieldHlc, ')
          ..write('deleted: $deleted, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    chatId,
    itemText,
    url,
    title,
    description,
    domain,
    metadataJson,
    searchText,
    hlc,
    fieldHlc,
    deleted,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ItemRow &&
          other.id == this.id &&
          other.chatId == this.chatId &&
          other.itemText == this.itemText &&
          other.url == this.url &&
          other.title == this.title &&
          other.description == this.description &&
          other.domain == this.domain &&
          other.metadataJson == this.metadataJson &&
          other.searchText == this.searchText &&
          other.hlc == this.hlc &&
          other.fieldHlc == this.fieldHlc &&
          other.deleted == this.deleted &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class ItemsCompanion extends UpdateCompanion<ItemRow> {
  final Value<String> id;
  final Value<String> chatId;
  final Value<String?> itemText;
  final Value<String?> url;
  final Value<String?> title;
  final Value<String?> description;
  final Value<String?> domain;
  final Value<String?> metadataJson;
  final Value<String> searchText;
  final Value<String> hlc;
  final Value<String> fieldHlc;
  final Value<bool> deleted;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ItemsCompanion({
    this.id = const Value.absent(),
    this.chatId = const Value.absent(),
    this.itemText = const Value.absent(),
    this.url = const Value.absent(),
    this.title = const Value.absent(),
    this.description = const Value.absent(),
    this.domain = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.searchText = const Value.absent(),
    this.hlc = const Value.absent(),
    this.fieldHlc = const Value.absent(),
    this.deleted = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ItemsCompanion.insert({
    required String id,
    required String chatId,
    this.itemText = const Value.absent(),
    this.url = const Value.absent(),
    this.title = const Value.absent(),
    this.description = const Value.absent(),
    this.domain = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.searchText = const Value.absent(),
    required String hlc,
    this.fieldHlc = const Value.absent(),
    this.deleted = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       chatId = Value(chatId),
       hlc = Value(hlc),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<ItemRow> custom({
    Expression<String>? id,
    Expression<String>? chatId,
    Expression<String>? itemText,
    Expression<String>? url,
    Expression<String>? title,
    Expression<String>? description,
    Expression<String>? domain,
    Expression<String>? metadataJson,
    Expression<String>? searchText,
    Expression<String>? hlc,
    Expression<String>? fieldHlc,
    Expression<bool>? deleted,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (chatId != null) 'chat_id': chatId,
      if (itemText != null) 'text': itemText,
      if (url != null) 'url': url,
      if (title != null) 'title': title,
      if (description != null) 'description': description,
      if (domain != null) 'domain': domain,
      if (metadataJson != null) 'metadata_json': metadataJson,
      if (searchText != null) 'search_text': searchText,
      if (hlc != null) 'hlc': hlc,
      if (fieldHlc != null) 'field_hlc': fieldHlc,
      if (deleted != null) 'deleted': deleted,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? chatId,
    Value<String?>? itemText,
    Value<String?>? url,
    Value<String?>? title,
    Value<String?>? description,
    Value<String?>? domain,
    Value<String?>? metadataJson,
    Value<String>? searchText,
    Value<String>? hlc,
    Value<String>? fieldHlc,
    Value<bool>? deleted,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ItemsCompanion(
      id: id ?? this.id,
      chatId: chatId ?? this.chatId,
      itemText: itemText ?? this.itemText,
      url: url ?? this.url,
      title: title ?? this.title,
      description: description ?? this.description,
      domain: domain ?? this.domain,
      metadataJson: metadataJson ?? this.metadataJson,
      searchText: searchText ?? this.searchText,
      hlc: hlc ?? this.hlc,
      fieldHlc: fieldHlc ?? this.fieldHlc,
      deleted: deleted ?? this.deleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (chatId.present) {
      map['chat_id'] = Variable<String>(chatId.value);
    }
    if (itemText.present) {
      map['text'] = Variable<String>(itemText.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (domain.present) {
      map['domain'] = Variable<String>(domain.value);
    }
    if (metadataJson.present) {
      map['metadata_json'] = Variable<String>(metadataJson.value);
    }
    if (searchText.present) {
      map['search_text'] = Variable<String>(searchText.value);
    }
    if (hlc.present) {
      map['hlc'] = Variable<String>(hlc.value);
    }
    if (fieldHlc.present) {
      map['field_hlc'] = Variable<String>(fieldHlc.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ItemsCompanion(')
          ..write('id: $id, ')
          ..write('chatId: $chatId, ')
          ..write('itemText: $itemText, ')
          ..write('url: $url, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('domain: $domain, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('searchText: $searchText, ')
          ..write('hlc: $hlc, ')
          ..write('fieldHlc: $fieldHlc, ')
          ..write('deleted: $deleted, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AttachmentsTable extends Attachments
    with TableInfo<$AttachmentsTable, AttachmentRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AttachmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES items (id)',
    ),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mimeTypeMeta = const VerificationMeta(
    'mimeType',
  );
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
    'mime_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sizeBytesMeta = const VerificationMeta(
    'sizeBytes',
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _blobIdMeta = const VerificationMeta('blobId');
  @override
  late final GeneratedColumn<String> blobId = GeneratedColumn<String>(
    'blob_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<int> width = GeneratedColumn<int>(
    'width',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<int> height = GeneratedColumn<int>(
    'height',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _hlcMeta = const VerificationMeta('hlc');
  @override
  late final GeneratedColumn<String> hlc = GeneratedColumn<String>(
    'hlc',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    itemId,
    kind,
    fileName,
    mimeType,
    sizeBytes,
    blobId,
    width,
    height,
    durationMs,
    hlc,
    deleted,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'attachments';
  @override
  VerificationContext validateIntegrity(
    Insertable<AttachmentRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('mime_type')) {
      context.handle(
        _mimeTypeMeta,
        mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta),
      );
    }
    if (data.containsKey('size_bytes')) {
      context.handle(
        _sizeBytesMeta,
        sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta),
      );
    } else if (isInserting) {
      context.missing(_sizeBytesMeta);
    }
    if (data.containsKey('blob_id')) {
      context.handle(
        _blobIdMeta,
        blobId.isAcceptableOrUnknown(data['blob_id']!, _blobIdMeta),
      );
    } else if (isInserting) {
      context.missing(_blobIdMeta);
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('hlc')) {
      context.handle(
        _hlcMeta,
        hlc.isAcceptableOrUnknown(data['hlc']!, _hlcMeta),
      );
    } else if (isInserting) {
      context.missing(_hlcMeta);
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AttachmentRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AttachmentRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      mimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime_type'],
      ),
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      )!,
      blobId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}blob_id'],
      )!,
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}width'],
      ),
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}height'],
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      ),
      hlc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $AttachmentsTable createAlias(String alias) {
    return $AttachmentsTable(attachedDatabase, alias);
  }
}

class AttachmentRow extends DataClass implements Insertable<AttachmentRow> {
  final String id;
  final String itemId;
  final String kind;
  final String fileName;
  final String? mimeType;
  final int sizeBytes;
  final String blobId;
  final int? width;
  final int? height;
  final int? durationMs;
  final String hlc;
  final bool deleted;
  final int createdAt;
  const AttachmentRow({
    required this.id,
    required this.itemId,
    required this.kind,
    required this.fileName,
    this.mimeType,
    required this.sizeBytes,
    required this.blobId,
    this.width,
    this.height,
    this.durationMs,
    required this.hlc,
    required this.deleted,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['item_id'] = Variable<String>(itemId);
    map['kind'] = Variable<String>(kind);
    map['file_name'] = Variable<String>(fileName);
    if (!nullToAbsent || mimeType != null) {
      map['mime_type'] = Variable<String>(mimeType);
    }
    map['size_bytes'] = Variable<int>(sizeBytes);
    map['blob_id'] = Variable<String>(blobId);
    if (!nullToAbsent || width != null) {
      map['width'] = Variable<int>(width);
    }
    if (!nullToAbsent || height != null) {
      map['height'] = Variable<int>(height);
    }
    if (!nullToAbsent || durationMs != null) {
      map['duration_ms'] = Variable<int>(durationMs);
    }
    map['hlc'] = Variable<String>(hlc);
    map['deleted'] = Variable<bool>(deleted);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  AttachmentsCompanion toCompanion(bool nullToAbsent) {
    return AttachmentsCompanion(
      id: Value(id),
      itemId: Value(itemId),
      kind: Value(kind),
      fileName: Value(fileName),
      mimeType: mimeType == null && nullToAbsent
          ? const Value.absent()
          : Value(mimeType),
      sizeBytes: Value(sizeBytes),
      blobId: Value(blobId),
      width: width == null && nullToAbsent
          ? const Value.absent()
          : Value(width),
      height: height == null && nullToAbsent
          ? const Value.absent()
          : Value(height),
      durationMs: durationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMs),
      hlc: Value(hlc),
      deleted: Value(deleted),
      createdAt: Value(createdAt),
    );
  }

  factory AttachmentRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AttachmentRow(
      id: serializer.fromJson<String>(json['id']),
      itemId: serializer.fromJson<String>(json['itemId']),
      kind: serializer.fromJson<String>(json['kind']),
      fileName: serializer.fromJson<String>(json['fileName']),
      mimeType: serializer.fromJson<String?>(json['mimeType']),
      sizeBytes: serializer.fromJson<int>(json['sizeBytes']),
      blobId: serializer.fromJson<String>(json['blobId']),
      width: serializer.fromJson<int?>(json['width']),
      height: serializer.fromJson<int?>(json['height']),
      durationMs: serializer.fromJson<int?>(json['durationMs']),
      hlc: serializer.fromJson<String>(json['hlc']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'itemId': serializer.toJson<String>(itemId),
      'kind': serializer.toJson<String>(kind),
      'fileName': serializer.toJson<String>(fileName),
      'mimeType': serializer.toJson<String?>(mimeType),
      'sizeBytes': serializer.toJson<int>(sizeBytes),
      'blobId': serializer.toJson<String>(blobId),
      'width': serializer.toJson<int?>(width),
      'height': serializer.toJson<int?>(height),
      'durationMs': serializer.toJson<int?>(durationMs),
      'hlc': serializer.toJson<String>(hlc),
      'deleted': serializer.toJson<bool>(deleted),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  AttachmentRow copyWith({
    String? id,
    String? itemId,
    String? kind,
    String? fileName,
    Value<String?> mimeType = const Value.absent(),
    int? sizeBytes,
    String? blobId,
    Value<int?> width = const Value.absent(),
    Value<int?> height = const Value.absent(),
    Value<int?> durationMs = const Value.absent(),
    String? hlc,
    bool? deleted,
    int? createdAt,
  }) => AttachmentRow(
    id: id ?? this.id,
    itemId: itemId ?? this.itemId,
    kind: kind ?? this.kind,
    fileName: fileName ?? this.fileName,
    mimeType: mimeType.present ? mimeType.value : this.mimeType,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    blobId: blobId ?? this.blobId,
    width: width.present ? width.value : this.width,
    height: height.present ? height.value : this.height,
    durationMs: durationMs.present ? durationMs.value : this.durationMs,
    hlc: hlc ?? this.hlc,
    deleted: deleted ?? this.deleted,
    createdAt: createdAt ?? this.createdAt,
  );
  AttachmentRow copyWithCompanion(AttachmentsCompanion data) {
    return AttachmentRow(
      id: data.id.present ? data.id.value : this.id,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      kind: data.kind.present ? data.kind.value : this.kind,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      blobId: data.blobId.present ? data.blobId.value : this.blobId,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      hlc: data.hlc.present ? data.hlc.value : this.hlc,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AttachmentRow(')
          ..write('id: $id, ')
          ..write('itemId: $itemId, ')
          ..write('kind: $kind, ')
          ..write('fileName: $fileName, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('blobId: $blobId, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('durationMs: $durationMs, ')
          ..write('hlc: $hlc, ')
          ..write('deleted: $deleted, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    itemId,
    kind,
    fileName,
    mimeType,
    sizeBytes,
    blobId,
    width,
    height,
    durationMs,
    hlc,
    deleted,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AttachmentRow &&
          other.id == this.id &&
          other.itemId == this.itemId &&
          other.kind == this.kind &&
          other.fileName == this.fileName &&
          other.mimeType == this.mimeType &&
          other.sizeBytes == this.sizeBytes &&
          other.blobId == this.blobId &&
          other.width == this.width &&
          other.height == this.height &&
          other.durationMs == this.durationMs &&
          other.hlc == this.hlc &&
          other.deleted == this.deleted &&
          other.createdAt == this.createdAt);
}

class AttachmentsCompanion extends UpdateCompanion<AttachmentRow> {
  final Value<String> id;
  final Value<String> itemId;
  final Value<String> kind;
  final Value<String> fileName;
  final Value<String?> mimeType;
  final Value<int> sizeBytes;
  final Value<String> blobId;
  final Value<int?> width;
  final Value<int?> height;
  final Value<int?> durationMs;
  final Value<String> hlc;
  final Value<bool> deleted;
  final Value<int> createdAt;
  final Value<int> rowid;
  const AttachmentsCompanion({
    this.id = const Value.absent(),
    this.itemId = const Value.absent(),
    this.kind = const Value.absent(),
    this.fileName = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.blobId = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.hlc = const Value.absent(),
    this.deleted = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AttachmentsCompanion.insert({
    required String id,
    required String itemId,
    required String kind,
    required String fileName,
    this.mimeType = const Value.absent(),
    required int sizeBytes,
    required String blobId,
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.durationMs = const Value.absent(),
    required String hlc,
    this.deleted = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       itemId = Value(itemId),
       kind = Value(kind),
       fileName = Value(fileName),
       sizeBytes = Value(sizeBytes),
       blobId = Value(blobId),
       hlc = Value(hlc),
       createdAt = Value(createdAt);
  static Insertable<AttachmentRow> custom({
    Expression<String>? id,
    Expression<String>? itemId,
    Expression<String>? kind,
    Expression<String>? fileName,
    Expression<String>? mimeType,
    Expression<int>? sizeBytes,
    Expression<String>? blobId,
    Expression<int>? width,
    Expression<int>? height,
    Expression<int>? durationMs,
    Expression<String>? hlc,
    Expression<bool>? deleted,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (itemId != null) 'item_id': itemId,
      if (kind != null) 'kind': kind,
      if (fileName != null) 'file_name': fileName,
      if (mimeType != null) 'mime_type': mimeType,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (blobId != null) 'blob_id': blobId,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (durationMs != null) 'duration_ms': durationMs,
      if (hlc != null) 'hlc': hlc,
      if (deleted != null) 'deleted': deleted,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AttachmentsCompanion copyWith({
    Value<String>? id,
    Value<String>? itemId,
    Value<String>? kind,
    Value<String>? fileName,
    Value<String?>? mimeType,
    Value<int>? sizeBytes,
    Value<String>? blobId,
    Value<int?>? width,
    Value<int?>? height,
    Value<int?>? durationMs,
    Value<String>? hlc,
    Value<bool>? deleted,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return AttachmentsCompanion(
      id: id ?? this.id,
      itemId: itemId ?? this.itemId,
      kind: kind ?? this.kind,
      fileName: fileName ?? this.fileName,
      mimeType: mimeType ?? this.mimeType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      blobId: blobId ?? this.blobId,
      width: width ?? this.width,
      height: height ?? this.height,
      durationMs: durationMs ?? this.durationMs,
      hlc: hlc ?? this.hlc,
      deleted: deleted ?? this.deleted,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (blobId.present) {
      map['blob_id'] = Variable<String>(blobId.value);
    }
    if (width.present) {
      map['width'] = Variable<int>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<int>(height.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (hlc.present) {
      map['hlc'] = Variable<String>(hlc.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AttachmentsCompanion(')
          ..write('id: $id, ')
          ..write('itemId: $itemId, ')
          ..write('kind: $kind, ')
          ..write('fileName: $fileName, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('blobId: $blobId, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('durationMs: $durationMs, ')
          ..write('hlc: $hlc, ')
          ..write('deleted: $deleted, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BlobsTable extends Blobs with TableInfo<$BlobsTable, BlobRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BlobsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
    'path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sizeBytesMeta = const VerificationMeta(
    'sizeBytes',
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<Uint8List> key = GeneratedColumn<Uint8List>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pinnedMeta = const VerificationMeta('pinned');
  @override
  late final GeneratedColumn<bool> pinned = GeneratedColumn<bool>(
    'pinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pinned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _originDeviceIdMeta = const VerificationMeta(
    'originDeviceId',
  );
  @override
  late final GeneratedColumn<String> originDeviceId = GeneratedColumn<String>(
    'origin_device_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastAccessMeta = const VerificationMeta(
    'lastAccess',
  );
  @override
  late final GeneratedColumn<int> lastAccess = GeneratedColumn<int>(
    'last_access',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    path,
    sizeBytes,
    sha256,
    key,
    pinned,
    originDeviceId,
    lastAccess,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'blobs';
  @override
  VerificationContext validateIntegrity(
    Insertable<BlobRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('path')) {
      context.handle(
        _pathMeta,
        path.isAcceptableOrUnknown(data['path']!, _pathMeta),
      );
    } else if (isInserting) {
      context.missing(_pathMeta);
    }
    if (data.containsKey('size_bytes')) {
      context.handle(
        _sizeBytesMeta,
        sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta),
      );
    } else if (isInserting) {
      context.missing(_sizeBytesMeta);
    }
    if (data.containsKey('sha256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta),
      );
    } else if (isInserting) {
      context.missing(_sha256Meta);
    }
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('pinned')) {
      context.handle(
        _pinnedMeta,
        pinned.isAcceptableOrUnknown(data['pinned']!, _pinnedMeta),
      );
    }
    if (data.containsKey('origin_device_id')) {
      context.handle(
        _originDeviceIdMeta,
        originDeviceId.isAcceptableOrUnknown(
          data['origin_device_id']!,
          _originDeviceIdMeta,
        ),
      );
    }
    if (data.containsKey('last_access')) {
      context.handle(
        _lastAccessMeta,
        lastAccess.isAcceptableOrUnknown(data['last_access']!, _lastAccessMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BlobRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BlobRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      path: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path'],
      )!,
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      )!,
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      )!,
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}key'],
      )!,
      pinned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pinned'],
      )!,
      originDeviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin_device_id'],
      ),
      lastAccess: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_access'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $BlobsTable createAlias(String alias) {
    return $BlobsTable(attachedDatabase, alias);
  }
}

class BlobRow extends DataClass implements Insertable<BlobRow> {
  final String id;
  final String path;
  final int sizeBytes;
  final String sha256;
  final Uint8List key;
  final bool pinned;
  final String? originDeviceId;
  final int lastAccess;
  final int createdAt;
  const BlobRow({
    required this.id,
    required this.path,
    required this.sizeBytes,
    required this.sha256,
    required this.key,
    required this.pinned,
    this.originDeviceId,
    required this.lastAccess,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['path'] = Variable<String>(path);
    map['size_bytes'] = Variable<int>(sizeBytes);
    map['sha256'] = Variable<String>(sha256);
    map['key'] = Variable<Uint8List>(key);
    map['pinned'] = Variable<bool>(pinned);
    if (!nullToAbsent || originDeviceId != null) {
      map['origin_device_id'] = Variable<String>(originDeviceId);
    }
    map['last_access'] = Variable<int>(lastAccess);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  BlobsCompanion toCompanion(bool nullToAbsent) {
    return BlobsCompanion(
      id: Value(id),
      path: Value(path),
      sizeBytes: Value(sizeBytes),
      sha256: Value(sha256),
      key: Value(key),
      pinned: Value(pinned),
      originDeviceId: originDeviceId == null && nullToAbsent
          ? const Value.absent()
          : Value(originDeviceId),
      lastAccess: Value(lastAccess),
      createdAt: Value(createdAt),
    );
  }

  factory BlobRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BlobRow(
      id: serializer.fromJson<String>(json['id']),
      path: serializer.fromJson<String>(json['path']),
      sizeBytes: serializer.fromJson<int>(json['sizeBytes']),
      sha256: serializer.fromJson<String>(json['sha256']),
      key: serializer.fromJson<Uint8List>(json['key']),
      pinned: serializer.fromJson<bool>(json['pinned']),
      originDeviceId: serializer.fromJson<String?>(json['originDeviceId']),
      lastAccess: serializer.fromJson<int>(json['lastAccess']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'path': serializer.toJson<String>(path),
      'sizeBytes': serializer.toJson<int>(sizeBytes),
      'sha256': serializer.toJson<String>(sha256),
      'key': serializer.toJson<Uint8List>(key),
      'pinned': serializer.toJson<bool>(pinned),
      'originDeviceId': serializer.toJson<String?>(originDeviceId),
      'lastAccess': serializer.toJson<int>(lastAccess),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  BlobRow copyWith({
    String? id,
    String? path,
    int? sizeBytes,
    String? sha256,
    Uint8List? key,
    bool? pinned,
    Value<String?> originDeviceId = const Value.absent(),
    int? lastAccess,
    int? createdAt,
  }) => BlobRow(
    id: id ?? this.id,
    path: path ?? this.path,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    sha256: sha256 ?? this.sha256,
    key: key ?? this.key,
    pinned: pinned ?? this.pinned,
    originDeviceId: originDeviceId.present
        ? originDeviceId.value
        : this.originDeviceId,
    lastAccess: lastAccess ?? this.lastAccess,
    createdAt: createdAt ?? this.createdAt,
  );
  BlobRow copyWithCompanion(BlobsCompanion data) {
    return BlobRow(
      id: data.id.present ? data.id.value : this.id,
      path: data.path.present ? data.path.value : this.path,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      key: data.key.present ? data.key.value : this.key,
      pinned: data.pinned.present ? data.pinned.value : this.pinned,
      originDeviceId: data.originDeviceId.present
          ? data.originDeviceId.value
          : this.originDeviceId,
      lastAccess: data.lastAccess.present
          ? data.lastAccess.value
          : this.lastAccess,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BlobRow(')
          ..write('id: $id, ')
          ..write('path: $path, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('sha256: $sha256, ')
          ..write('key: $key, ')
          ..write('pinned: $pinned, ')
          ..write('originDeviceId: $originDeviceId, ')
          ..write('lastAccess: $lastAccess, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    path,
    sizeBytes,
    sha256,
    $driftBlobEquality.hash(key),
    pinned,
    originDeviceId,
    lastAccess,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BlobRow &&
          other.id == this.id &&
          other.path == this.path &&
          other.sizeBytes == this.sizeBytes &&
          other.sha256 == this.sha256 &&
          $driftBlobEquality.equals(other.key, this.key) &&
          other.pinned == this.pinned &&
          other.originDeviceId == this.originDeviceId &&
          other.lastAccess == this.lastAccess &&
          other.createdAt == this.createdAt);
}

class BlobsCompanion extends UpdateCompanion<BlobRow> {
  final Value<String> id;
  final Value<String> path;
  final Value<int> sizeBytes;
  final Value<String> sha256;
  final Value<Uint8List> key;
  final Value<bool> pinned;
  final Value<String?> originDeviceId;
  final Value<int> lastAccess;
  final Value<int> createdAt;
  final Value<int> rowid;
  const BlobsCompanion({
    this.id = const Value.absent(),
    this.path = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.key = const Value.absent(),
    this.pinned = const Value.absent(),
    this.originDeviceId = const Value.absent(),
    this.lastAccess = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BlobsCompanion.insert({
    required String id,
    required String path,
    required int sizeBytes,
    required String sha256,
    required Uint8List key,
    this.pinned = const Value.absent(),
    this.originDeviceId = const Value.absent(),
    this.lastAccess = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       path = Value(path),
       sizeBytes = Value(sizeBytes),
       sha256 = Value(sha256),
       key = Value(key),
       createdAt = Value(createdAt);
  static Insertable<BlobRow> custom({
    Expression<String>? id,
    Expression<String>? path,
    Expression<int>? sizeBytes,
    Expression<String>? sha256,
    Expression<Uint8List>? key,
    Expression<bool>? pinned,
    Expression<String>? originDeviceId,
    Expression<int>? lastAccess,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (path != null) 'path': path,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (sha256 != null) 'sha256': sha256,
      if (key != null) 'key': key,
      if (pinned != null) 'pinned': pinned,
      if (originDeviceId != null) 'origin_device_id': originDeviceId,
      if (lastAccess != null) 'last_access': lastAccess,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BlobsCompanion copyWith({
    Value<String>? id,
    Value<String>? path,
    Value<int>? sizeBytes,
    Value<String>? sha256,
    Value<Uint8List>? key,
    Value<bool>? pinned,
    Value<String?>? originDeviceId,
    Value<int>? lastAccess,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return BlobsCompanion(
      id: id ?? this.id,
      path: path ?? this.path,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      sha256: sha256 ?? this.sha256,
      key: key ?? this.key,
      pinned: pinned ?? this.pinned,
      originDeviceId: originDeviceId ?? this.originDeviceId,
      lastAccess: lastAccess ?? this.lastAccess,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (key.present) {
      map['key'] = Variable<Uint8List>(key.value);
    }
    if (pinned.present) {
      map['pinned'] = Variable<bool>(pinned.value);
    }
    if (originDeviceId.present) {
      map['origin_device_id'] = Variable<String>(originDeviceId.value);
    }
    if (lastAccess.present) {
      map['last_access'] = Variable<int>(lastAccess.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BlobsCompanion(')
          ..write('id: $id, ')
          ..write('path: $path, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('sha256: $sha256, ')
          ..write('key: $key, ')
          ..write('pinned: $pinned, ')
          ..write('originDeviceId: $originDeviceId, ')
          ..write('lastAccess: $lastAccess, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BlobMetaTable extends BlobMeta
    with TableInfo<$BlobMetaTable, BlobMetaRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BlobMetaTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sizeBytesMeta = const VerificationMeta(
    'sizeBytes',
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<Uint8List> key = GeneratedColumn<Uint8List>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originDeviceIdMeta = const VerificationMeta(
    'originDeviceId',
  );
  @override
  late final GeneratedColumn<String> originDeviceId = GeneratedColumn<String>(
    'origin_device_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sha256,
    sizeBytes,
    key,
    originDeviceId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'blob_meta';
  @override
  VerificationContext validateIntegrity(
    Insertable<BlobMetaRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('sha256')) {
      context.handle(
        _sha256Meta,
        sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta),
      );
    } else if (isInserting) {
      context.missing(_sha256Meta);
    }
    if (data.containsKey('size_bytes')) {
      context.handle(
        _sizeBytesMeta,
        sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta),
      );
    } else if (isInserting) {
      context.missing(_sizeBytesMeta);
    }
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('origin_device_id')) {
      context.handle(
        _originDeviceIdMeta,
        originDeviceId.isAcceptableOrUnknown(
          data['origin_device_id']!,
          _originDeviceIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BlobMetaRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BlobMetaRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      )!,
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      )!,
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}key'],
      )!,
      originDeviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin_device_id'],
      ),
    );
  }

  @override
  $BlobMetaTable createAlias(String alias) {
    return $BlobMetaTable(attachedDatabase, alias);
  }
}

class BlobMetaRow extends DataClass implements Insertable<BlobMetaRow> {
  final String id;
  final String sha256;
  final int sizeBytes;
  final Uint8List key;
  final String? originDeviceId;
  const BlobMetaRow({
    required this.id,
    required this.sha256,
    required this.sizeBytes,
    required this.key,
    this.originDeviceId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['sha256'] = Variable<String>(sha256);
    map['size_bytes'] = Variable<int>(sizeBytes);
    map['key'] = Variable<Uint8List>(key);
    if (!nullToAbsent || originDeviceId != null) {
      map['origin_device_id'] = Variable<String>(originDeviceId);
    }
    return map;
  }

  BlobMetaCompanion toCompanion(bool nullToAbsent) {
    return BlobMetaCompanion(
      id: Value(id),
      sha256: Value(sha256),
      sizeBytes: Value(sizeBytes),
      key: Value(key),
      originDeviceId: originDeviceId == null && nullToAbsent
          ? const Value.absent()
          : Value(originDeviceId),
    );
  }

  factory BlobMetaRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BlobMetaRow(
      id: serializer.fromJson<String>(json['id']),
      sha256: serializer.fromJson<String>(json['sha256']),
      sizeBytes: serializer.fromJson<int>(json['sizeBytes']),
      key: serializer.fromJson<Uint8List>(json['key']),
      originDeviceId: serializer.fromJson<String?>(json['originDeviceId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sha256': serializer.toJson<String>(sha256),
      'sizeBytes': serializer.toJson<int>(sizeBytes),
      'key': serializer.toJson<Uint8List>(key),
      'originDeviceId': serializer.toJson<String?>(originDeviceId),
    };
  }

  BlobMetaRow copyWith({
    String? id,
    String? sha256,
    int? sizeBytes,
    Uint8List? key,
    Value<String?> originDeviceId = const Value.absent(),
  }) => BlobMetaRow(
    id: id ?? this.id,
    sha256: sha256 ?? this.sha256,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    key: key ?? this.key,
    originDeviceId: originDeviceId.present
        ? originDeviceId.value
        : this.originDeviceId,
  );
  BlobMetaRow copyWithCompanion(BlobMetaCompanion data) {
    return BlobMetaRow(
      id: data.id.present ? data.id.value : this.id,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      key: data.key.present ? data.key.value : this.key,
      originDeviceId: data.originDeviceId.present
          ? data.originDeviceId.value
          : this.originDeviceId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BlobMetaRow(')
          ..write('id: $id, ')
          ..write('sha256: $sha256, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('key: $key, ')
          ..write('originDeviceId: $originDeviceId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sha256,
    sizeBytes,
    $driftBlobEquality.hash(key),
    originDeviceId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BlobMetaRow &&
          other.id == this.id &&
          other.sha256 == this.sha256 &&
          other.sizeBytes == this.sizeBytes &&
          $driftBlobEquality.equals(other.key, this.key) &&
          other.originDeviceId == this.originDeviceId);
}

class BlobMetaCompanion extends UpdateCompanion<BlobMetaRow> {
  final Value<String> id;
  final Value<String> sha256;
  final Value<int> sizeBytes;
  final Value<Uint8List> key;
  final Value<String?> originDeviceId;
  final Value<int> rowid;
  const BlobMetaCompanion({
    this.id = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.key = const Value.absent(),
    this.originDeviceId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BlobMetaCompanion.insert({
    required String id,
    required String sha256,
    required int sizeBytes,
    required Uint8List key,
    this.originDeviceId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sha256 = Value(sha256),
       sizeBytes = Value(sizeBytes),
       key = Value(key);
  static Insertable<BlobMetaRow> custom({
    Expression<String>? id,
    Expression<String>? sha256,
    Expression<int>? sizeBytes,
    Expression<Uint8List>? key,
    Expression<String>? originDeviceId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sha256 != null) 'sha256': sha256,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (key != null) 'key': key,
      if (originDeviceId != null) 'origin_device_id': originDeviceId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BlobMetaCompanion copyWith({
    Value<String>? id,
    Value<String>? sha256,
    Value<int>? sizeBytes,
    Value<Uint8List>? key,
    Value<String?>? originDeviceId,
    Value<int>? rowid,
  }) {
    return BlobMetaCompanion(
      id: id ?? this.id,
      sha256: sha256 ?? this.sha256,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      key: key ?? this.key,
      originDeviceId: originDeviceId ?? this.originDeviceId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (key.present) {
      map['key'] = Variable<Uint8List>(key.value);
    }
    if (originDeviceId.present) {
      map['origin_device_id'] = Variable<String>(originDeviceId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BlobMetaCompanion(')
          ..write('id: $id, ')
          ..write('sha256: $sha256, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('key: $key, ')
          ..write('originDeviceId: $originDeviceId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ItemTagsTable extends ItemTags
    with TableInfo<$ItemTagsTable, ItemTagRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ItemTagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES items (id)',
    ),
  );
  static const VerificationMeta _tagNormalizedMeta = const VerificationMeta(
    'tagNormalized',
  );
  @override
  late final GeneratedColumn<String> tagNormalized = GeneratedColumn<String>(
    'tag_normalized',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tagNameMeta = const VerificationMeta(
    'tagName',
  );
  @override
  late final GeneratedColumn<String> tagName = GeneratedColumn<String>(
    'tag_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _presentMeta = const VerificationMeta(
    'present',
  );
  @override
  late final GeneratedColumn<bool> present = GeneratedColumn<bool>(
    'present',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("present" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _hlcMeta = const VerificationMeta('hlc');
  @override
  late final GeneratedColumn<String> hlc = GeneratedColumn<String>(
    'hlc',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    itemId,
    tagNormalized,
    tagName,
    present,
    hlc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'item_tags';
  @override
  VerificationContext validateIntegrity(
    Insertable<ItemTagRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('tag_normalized')) {
      context.handle(
        _tagNormalizedMeta,
        tagNormalized.isAcceptableOrUnknown(
          data['tag_normalized']!,
          _tagNormalizedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_tagNormalizedMeta);
    }
    if (data.containsKey('tag_name')) {
      context.handle(
        _tagNameMeta,
        tagName.isAcceptableOrUnknown(data['tag_name']!, _tagNameMeta),
      );
    } else if (isInserting) {
      context.missing(_tagNameMeta);
    }
    if (data.containsKey('present')) {
      context.handle(
        _presentMeta,
        present.isAcceptableOrUnknown(data['present']!, _presentMeta),
      );
    }
    if (data.containsKey('hlc')) {
      context.handle(
        _hlcMeta,
        hlc.isAcceptableOrUnknown(data['hlc']!, _hlcMeta),
      );
    } else if (isInserting) {
      context.missing(_hlcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {itemId, tagNormalized};
  @override
  ItemTagRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ItemTagRow(
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      tagNormalized: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tag_normalized'],
      )!,
      tagName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tag_name'],
      )!,
      present: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}present'],
      )!,
      hlc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc'],
      )!,
    );
  }

  @override
  $ItemTagsTable createAlias(String alias) {
    return $ItemTagsTable(attachedDatabase, alias);
  }
}

class ItemTagRow extends DataClass implements Insertable<ItemTagRow> {
  final String itemId;
  final String tagNormalized;
  final String tagName;
  final bool present;
  final String hlc;
  const ItemTagRow({
    required this.itemId,
    required this.tagNormalized,
    required this.tagName,
    required this.present,
    required this.hlc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['item_id'] = Variable<String>(itemId);
    map['tag_normalized'] = Variable<String>(tagNormalized);
    map['tag_name'] = Variable<String>(tagName);
    map['present'] = Variable<bool>(present);
    map['hlc'] = Variable<String>(hlc);
    return map;
  }

  ItemTagsCompanion toCompanion(bool nullToAbsent) {
    return ItemTagsCompanion(
      itemId: Value(itemId),
      tagNormalized: Value(tagNormalized),
      tagName: Value(tagName),
      present: Value(present),
      hlc: Value(hlc),
    );
  }

  factory ItemTagRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ItemTagRow(
      itemId: serializer.fromJson<String>(json['itemId']),
      tagNormalized: serializer.fromJson<String>(json['tagNormalized']),
      tagName: serializer.fromJson<String>(json['tagName']),
      present: serializer.fromJson<bool>(json['present']),
      hlc: serializer.fromJson<String>(json['hlc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'itemId': serializer.toJson<String>(itemId),
      'tagNormalized': serializer.toJson<String>(tagNormalized),
      'tagName': serializer.toJson<String>(tagName),
      'present': serializer.toJson<bool>(present),
      'hlc': serializer.toJson<String>(hlc),
    };
  }

  ItemTagRow copyWith({
    String? itemId,
    String? tagNormalized,
    String? tagName,
    bool? present,
    String? hlc,
  }) => ItemTagRow(
    itemId: itemId ?? this.itemId,
    tagNormalized: tagNormalized ?? this.tagNormalized,
    tagName: tagName ?? this.tagName,
    present: present ?? this.present,
    hlc: hlc ?? this.hlc,
  );
  ItemTagRow copyWithCompanion(ItemTagsCompanion data) {
    return ItemTagRow(
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      tagNormalized: data.tagNormalized.present
          ? data.tagNormalized.value
          : this.tagNormalized,
      tagName: data.tagName.present ? data.tagName.value : this.tagName,
      present: data.present.present ? data.present.value : this.present,
      hlc: data.hlc.present ? data.hlc.value : this.hlc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ItemTagRow(')
          ..write('itemId: $itemId, ')
          ..write('tagNormalized: $tagNormalized, ')
          ..write('tagName: $tagName, ')
          ..write('present: $present, ')
          ..write('hlc: $hlc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(itemId, tagNormalized, tagName, present, hlc);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ItemTagRow &&
          other.itemId == this.itemId &&
          other.tagNormalized == this.tagNormalized &&
          other.tagName == this.tagName &&
          other.present == this.present &&
          other.hlc == this.hlc);
}

class ItemTagsCompanion extends UpdateCompanion<ItemTagRow> {
  final Value<String> itemId;
  final Value<String> tagNormalized;
  final Value<String> tagName;
  final Value<bool> present;
  final Value<String> hlc;
  final Value<int> rowid;
  const ItemTagsCompanion({
    this.itemId = const Value.absent(),
    this.tagNormalized = const Value.absent(),
    this.tagName = const Value.absent(),
    this.present = const Value.absent(),
    this.hlc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ItemTagsCompanion.insert({
    required String itemId,
    required String tagNormalized,
    required String tagName,
    this.present = const Value.absent(),
    required String hlc,
    this.rowid = const Value.absent(),
  }) : itemId = Value(itemId),
       tagNormalized = Value(tagNormalized),
       tagName = Value(tagName),
       hlc = Value(hlc);
  static Insertable<ItemTagRow> custom({
    Expression<String>? itemId,
    Expression<String>? tagNormalized,
    Expression<String>? tagName,
    Expression<bool>? present,
    Expression<String>? hlc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (itemId != null) 'item_id': itemId,
      if (tagNormalized != null) 'tag_normalized': tagNormalized,
      if (tagName != null) 'tag_name': tagName,
      if (present != null) 'present': present,
      if (hlc != null) 'hlc': hlc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ItemTagsCompanion copyWith({
    Value<String>? itemId,
    Value<String>? tagNormalized,
    Value<String>? tagName,
    Value<bool>? present,
    Value<String>? hlc,
    Value<int>? rowid,
  }) {
    return ItemTagsCompanion(
      itemId: itemId ?? this.itemId,
      tagNormalized: tagNormalized ?? this.tagNormalized,
      tagName: tagName ?? this.tagName,
      present: present ?? this.present,
      hlc: hlc ?? this.hlc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (tagNormalized.present) {
      map['tag_normalized'] = Variable<String>(tagNormalized.value);
    }
    if (tagName.present) {
      map['tag_name'] = Variable<String>(tagName.value);
    }
    if (present.present) {
      map['present'] = Variable<bool>(present.value);
    }
    if (hlc.present) {
      map['hlc'] = Variable<String>(hlc.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ItemTagsCompanion(')
          ..write('itemId: $itemId, ')
          ..write('tagNormalized: $tagNormalized, ')
          ..write('tagName: $tagName, ')
          ..write('present: $present, ')
          ..write('hlc: $hlc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SpaceConfigsTable extends SpaceConfigs
    with TableInfo<$SpaceConfigsTable, SpaceConfigRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SpaceConfigsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL CHECK (id = 1)',
  );
  static const VerificationMeta _spaceIdMeta = const VerificationMeta(
    'spaceId',
  );
  @override
  late final GeneratedColumn<String> spaceId = GeneratedColumn<String>(
    'space_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _primaryRelayUrlMeta = const VerificationMeta(
    'primaryRelayUrl',
  );
  @override
  late final GeneratedColumn<String> primaryRelayUrl = GeneratedColumn<String>(
    'primary_relay_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptorEpochMeta = const VerificationMeta(
    'descriptorEpoch',
  );
  @override
  late final GeneratedColumn<int> descriptorEpoch = GeneratedColumn<int>(
    'descriptor_epoch',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _descriptorJsonMeta = const VerificationMeta(
    'descriptorJson',
  );
  @override
  late final GeneratedColumn<String> descriptorJson = GeneratedColumn<String>(
    'descriptor_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerSignPubMeta = const VerificationMeta(
    'ownerSignPub',
  );
  @override
  late final GeneratedColumn<String> ownerSignPub = GeneratedColumn<String>(
    'owner_sign_pub',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    spaceId,
    primaryRelayUrl,
    descriptorEpoch,
    descriptorJson,
    ownerSignPub,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'space_configs';
  @override
  VerificationContext validateIntegrity(
    Insertable<SpaceConfigRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('space_id')) {
      context.handle(
        _spaceIdMeta,
        spaceId.isAcceptableOrUnknown(data['space_id']!, _spaceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_spaceIdMeta);
    }
    if (data.containsKey('primary_relay_url')) {
      context.handle(
        _primaryRelayUrlMeta,
        primaryRelayUrl.isAcceptableOrUnknown(
          data['primary_relay_url']!,
          _primaryRelayUrlMeta,
        ),
      );
    }
    if (data.containsKey('descriptor_epoch')) {
      context.handle(
        _descriptorEpochMeta,
        descriptorEpoch.isAcceptableOrUnknown(
          data['descriptor_epoch']!,
          _descriptorEpochMeta,
        ),
      );
    }
    if (data.containsKey('descriptor_json')) {
      context.handle(
        _descriptorJsonMeta,
        descriptorJson.isAcceptableOrUnknown(
          data['descriptor_json']!,
          _descriptorJsonMeta,
        ),
      );
    }
    if (data.containsKey('owner_sign_pub')) {
      context.handle(
        _ownerSignPubMeta,
        ownerSignPub.isAcceptableOrUnknown(
          data['owner_sign_pub']!,
          _ownerSignPubMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SpaceConfigRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SpaceConfigRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      spaceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}space_id'],
      )!,
      primaryRelayUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}primary_relay_url'],
      ),
      descriptorEpoch: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}descriptor_epoch'],
      )!,
      descriptorJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}descriptor_json'],
      ),
      ownerSignPub: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_sign_pub'],
      ),
    );
  }

  @override
  $SpaceConfigsTable createAlias(String alias) {
    return $SpaceConfigsTable(attachedDatabase, alias);
  }
}

class SpaceConfigRow extends DataClass implements Insertable<SpaceConfigRow> {
  final int id;
  final String spaceId;
  final String? primaryRelayUrl;
  final int descriptorEpoch;
  final String? descriptorJson;
  final String? ownerSignPub;
  const SpaceConfigRow({
    required this.id,
    required this.spaceId,
    this.primaryRelayUrl,
    required this.descriptorEpoch,
    this.descriptorJson,
    this.ownerSignPub,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['space_id'] = Variable<String>(spaceId);
    if (!nullToAbsent || primaryRelayUrl != null) {
      map['primary_relay_url'] = Variable<String>(primaryRelayUrl);
    }
    map['descriptor_epoch'] = Variable<int>(descriptorEpoch);
    if (!nullToAbsent || descriptorJson != null) {
      map['descriptor_json'] = Variable<String>(descriptorJson);
    }
    if (!nullToAbsent || ownerSignPub != null) {
      map['owner_sign_pub'] = Variable<String>(ownerSignPub);
    }
    return map;
  }

  SpaceConfigsCompanion toCompanion(bool nullToAbsent) {
    return SpaceConfigsCompanion(
      id: Value(id),
      spaceId: Value(spaceId),
      primaryRelayUrl: primaryRelayUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(primaryRelayUrl),
      descriptorEpoch: Value(descriptorEpoch),
      descriptorJson: descriptorJson == null && nullToAbsent
          ? const Value.absent()
          : Value(descriptorJson),
      ownerSignPub: ownerSignPub == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerSignPub),
    );
  }

  factory SpaceConfigRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SpaceConfigRow(
      id: serializer.fromJson<int>(json['id']),
      spaceId: serializer.fromJson<String>(json['spaceId']),
      primaryRelayUrl: serializer.fromJson<String?>(json['primaryRelayUrl']),
      descriptorEpoch: serializer.fromJson<int>(json['descriptorEpoch']),
      descriptorJson: serializer.fromJson<String?>(json['descriptorJson']),
      ownerSignPub: serializer.fromJson<String?>(json['ownerSignPub']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'spaceId': serializer.toJson<String>(spaceId),
      'primaryRelayUrl': serializer.toJson<String?>(primaryRelayUrl),
      'descriptorEpoch': serializer.toJson<int>(descriptorEpoch),
      'descriptorJson': serializer.toJson<String?>(descriptorJson),
      'ownerSignPub': serializer.toJson<String?>(ownerSignPub),
    };
  }

  SpaceConfigRow copyWith({
    int? id,
    String? spaceId,
    Value<String?> primaryRelayUrl = const Value.absent(),
    int? descriptorEpoch,
    Value<String?> descriptorJson = const Value.absent(),
    Value<String?> ownerSignPub = const Value.absent(),
  }) => SpaceConfigRow(
    id: id ?? this.id,
    spaceId: spaceId ?? this.spaceId,
    primaryRelayUrl: primaryRelayUrl.present
        ? primaryRelayUrl.value
        : this.primaryRelayUrl,
    descriptorEpoch: descriptorEpoch ?? this.descriptorEpoch,
    descriptorJson: descriptorJson.present
        ? descriptorJson.value
        : this.descriptorJson,
    ownerSignPub: ownerSignPub.present ? ownerSignPub.value : this.ownerSignPub,
  );
  SpaceConfigRow copyWithCompanion(SpaceConfigsCompanion data) {
    return SpaceConfigRow(
      id: data.id.present ? data.id.value : this.id,
      spaceId: data.spaceId.present ? data.spaceId.value : this.spaceId,
      primaryRelayUrl: data.primaryRelayUrl.present
          ? data.primaryRelayUrl.value
          : this.primaryRelayUrl,
      descriptorEpoch: data.descriptorEpoch.present
          ? data.descriptorEpoch.value
          : this.descriptorEpoch,
      descriptorJson: data.descriptorJson.present
          ? data.descriptorJson.value
          : this.descriptorJson,
      ownerSignPub: data.ownerSignPub.present
          ? data.ownerSignPub.value
          : this.ownerSignPub,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SpaceConfigRow(')
          ..write('id: $id, ')
          ..write('spaceId: $spaceId, ')
          ..write('primaryRelayUrl: $primaryRelayUrl, ')
          ..write('descriptorEpoch: $descriptorEpoch, ')
          ..write('descriptorJson: $descriptorJson, ')
          ..write('ownerSignPub: $ownerSignPub')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    spaceId,
    primaryRelayUrl,
    descriptorEpoch,
    descriptorJson,
    ownerSignPub,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SpaceConfigRow &&
          other.id == this.id &&
          other.spaceId == this.spaceId &&
          other.primaryRelayUrl == this.primaryRelayUrl &&
          other.descriptorEpoch == this.descriptorEpoch &&
          other.descriptorJson == this.descriptorJson &&
          other.ownerSignPub == this.ownerSignPub);
}

class SpaceConfigsCompanion extends UpdateCompanion<SpaceConfigRow> {
  final Value<int> id;
  final Value<String> spaceId;
  final Value<String?> primaryRelayUrl;
  final Value<int> descriptorEpoch;
  final Value<String?> descriptorJson;
  final Value<String?> ownerSignPub;
  const SpaceConfigsCompanion({
    this.id = const Value.absent(),
    this.spaceId = const Value.absent(),
    this.primaryRelayUrl = const Value.absent(),
    this.descriptorEpoch = const Value.absent(),
    this.descriptorJson = const Value.absent(),
    this.ownerSignPub = const Value.absent(),
  });
  SpaceConfigsCompanion.insert({
    this.id = const Value.absent(),
    required String spaceId,
    this.primaryRelayUrl = const Value.absent(),
    this.descriptorEpoch = const Value.absent(),
    this.descriptorJson = const Value.absent(),
    this.ownerSignPub = const Value.absent(),
  }) : spaceId = Value(spaceId);
  static Insertable<SpaceConfigRow> custom({
    Expression<int>? id,
    Expression<String>? spaceId,
    Expression<String>? primaryRelayUrl,
    Expression<int>? descriptorEpoch,
    Expression<String>? descriptorJson,
    Expression<String>? ownerSignPub,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (spaceId != null) 'space_id': spaceId,
      if (primaryRelayUrl != null) 'primary_relay_url': primaryRelayUrl,
      if (descriptorEpoch != null) 'descriptor_epoch': descriptorEpoch,
      if (descriptorJson != null) 'descriptor_json': descriptorJson,
      if (ownerSignPub != null) 'owner_sign_pub': ownerSignPub,
    });
  }

  SpaceConfigsCompanion copyWith({
    Value<int>? id,
    Value<String>? spaceId,
    Value<String?>? primaryRelayUrl,
    Value<int>? descriptorEpoch,
    Value<String?>? descriptorJson,
    Value<String?>? ownerSignPub,
  }) {
    return SpaceConfigsCompanion(
      id: id ?? this.id,
      spaceId: spaceId ?? this.spaceId,
      primaryRelayUrl: primaryRelayUrl ?? this.primaryRelayUrl,
      descriptorEpoch: descriptorEpoch ?? this.descriptorEpoch,
      descriptorJson: descriptorJson ?? this.descriptorJson,
      ownerSignPub: ownerSignPub ?? this.ownerSignPub,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (spaceId.present) {
      map['space_id'] = Variable<String>(spaceId.value);
    }
    if (primaryRelayUrl.present) {
      map['primary_relay_url'] = Variable<String>(primaryRelayUrl.value);
    }
    if (descriptorEpoch.present) {
      map['descriptor_epoch'] = Variable<int>(descriptorEpoch.value);
    }
    if (descriptorJson.present) {
      map['descriptor_json'] = Variable<String>(descriptorJson.value);
    }
    if (ownerSignPub.present) {
      map['owner_sign_pub'] = Variable<String>(ownerSignPub.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SpaceConfigsCompanion(')
          ..write('id: $id, ')
          ..write('spaceId: $spaceId, ')
          ..write('primaryRelayUrl: $primaryRelayUrl, ')
          ..write('descriptorEpoch: $descriptorEpoch, ')
          ..write('descriptorJson: $descriptorJson, ')
          ..write('ownerSignPub: $ownerSignPub')
          ..write(')'))
        .toString();
  }
}

class $RecoveryBundlesTable extends RecoveryBundles
    with TableInfo<$RecoveryBundlesTable, RecoveryBundleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecoveryBundlesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _spaceIdMeta = const VerificationMeta(
    'spaceId',
  );
  @override
  late final GeneratedColumn<String> spaceId = GeneratedColumn<String>(
    'space_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ciphertextMeta = const VerificationMeta(
    'ciphertext',
  );
  @override
  late final GeneratedColumn<Uint8List> ciphertext = GeneratedColumn<Uint8List>(
    'ciphertext',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    spaceId,
    ciphertext,
    version,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recovery_bundles';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecoveryBundleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('space_id')) {
      context.handle(
        _spaceIdMeta,
        spaceId.isAcceptableOrUnknown(data['space_id']!, _spaceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_spaceIdMeta);
    }
    if (data.containsKey('ciphertext')) {
      context.handle(
        _ciphertextMeta,
        ciphertext.isAcceptableOrUnknown(data['ciphertext']!, _ciphertextMeta),
      );
    } else if (isInserting) {
      context.missing(_ciphertextMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {spaceId};
  @override
  RecoveryBundleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecoveryBundleRow(
      spaceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}space_id'],
      )!,
      ciphertext: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}ciphertext'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $RecoveryBundlesTable createAlias(String alias) {
    return $RecoveryBundlesTable(attachedDatabase, alias);
  }
}

class RecoveryBundleRow extends DataClass
    implements Insertable<RecoveryBundleRow> {
  final String spaceId;
  final Uint8List ciphertext;
  final int version;
  final int updatedAt;
  const RecoveryBundleRow({
    required this.spaceId,
    required this.ciphertext,
    required this.version,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['space_id'] = Variable<String>(spaceId);
    map['ciphertext'] = Variable<Uint8List>(ciphertext);
    map['version'] = Variable<int>(version);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  RecoveryBundlesCompanion toCompanion(bool nullToAbsent) {
    return RecoveryBundlesCompanion(
      spaceId: Value(spaceId),
      ciphertext: Value(ciphertext),
      version: Value(version),
      updatedAt: Value(updatedAt),
    );
  }

  factory RecoveryBundleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecoveryBundleRow(
      spaceId: serializer.fromJson<String>(json['spaceId']),
      ciphertext: serializer.fromJson<Uint8List>(json['ciphertext']),
      version: serializer.fromJson<int>(json['version']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'spaceId': serializer.toJson<String>(spaceId),
      'ciphertext': serializer.toJson<Uint8List>(ciphertext),
      'version': serializer.toJson<int>(version),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  RecoveryBundleRow copyWith({
    String? spaceId,
    Uint8List? ciphertext,
    int? version,
    int? updatedAt,
  }) => RecoveryBundleRow(
    spaceId: spaceId ?? this.spaceId,
    ciphertext: ciphertext ?? this.ciphertext,
    version: version ?? this.version,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  RecoveryBundleRow copyWithCompanion(RecoveryBundlesCompanion data) {
    return RecoveryBundleRow(
      spaceId: data.spaceId.present ? data.spaceId.value : this.spaceId,
      ciphertext: data.ciphertext.present
          ? data.ciphertext.value
          : this.ciphertext,
      version: data.version.present ? data.version.value : this.version,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecoveryBundleRow(')
          ..write('spaceId: $spaceId, ')
          ..write('ciphertext: $ciphertext, ')
          ..write('version: $version, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    spaceId,
    $driftBlobEquality.hash(ciphertext),
    version,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecoveryBundleRow &&
          other.spaceId == this.spaceId &&
          $driftBlobEquality.equals(other.ciphertext, this.ciphertext) &&
          other.version == this.version &&
          other.updatedAt == this.updatedAt);
}

class RecoveryBundlesCompanion extends UpdateCompanion<RecoveryBundleRow> {
  final Value<String> spaceId;
  final Value<Uint8List> ciphertext;
  final Value<int> version;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const RecoveryBundlesCompanion({
    this.spaceId = const Value.absent(),
    this.ciphertext = const Value.absent(),
    this.version = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecoveryBundlesCompanion.insert({
    required String spaceId,
    required Uint8List ciphertext,
    this.version = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : spaceId = Value(spaceId),
       ciphertext = Value(ciphertext),
       updatedAt = Value(updatedAt);
  static Insertable<RecoveryBundleRow> custom({
    Expression<String>? spaceId,
    Expression<Uint8List>? ciphertext,
    Expression<int>? version,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (spaceId != null) 'space_id': spaceId,
      if (ciphertext != null) 'ciphertext': ciphertext,
      if (version != null) 'version': version,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecoveryBundlesCompanion copyWith({
    Value<String>? spaceId,
    Value<Uint8List>? ciphertext,
    Value<int>? version,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return RecoveryBundlesCompanion(
      spaceId: spaceId ?? this.spaceId,
      ciphertext: ciphertext ?? this.ciphertext,
      version: version ?? this.version,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (spaceId.present) {
      map['space_id'] = Variable<String>(spaceId.value);
    }
    if (ciphertext.present) {
      map['ciphertext'] = Variable<Uint8List>(ciphertext.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecoveryBundlesCompanion(')
          ..write('spaceId: $spaceId, ')
          ..write('ciphertext: $ciphertext, ')
          ..write('version: $version, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $KeyEnvelopesTable extends KeyEnvelopes
    with TableInfo<$KeyEnvelopesTable, KeyEnvelopeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KeyEnvelopesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _spaceIdMeta = const VerificationMeta(
    'spaceId',
  );
  @override
  late final GeneratedColumn<String> spaceId = GeneratedColumn<String>(
    'space_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _epochMeta = const VerificationMeta('epoch');
  @override
  late final GeneratedColumn<int> epoch = GeneratedColumn<int>(
    'epoch',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _envelopeMeta = const VerificationMeta(
    'envelope',
  );
  @override
  late final GeneratedColumn<Uint8List> envelope = GeneratedColumn<Uint8List>(
    'envelope',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [spaceId, epoch, deviceId, envelope];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'key_envelopes';
  @override
  VerificationContext validateIntegrity(
    Insertable<KeyEnvelopeRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('space_id')) {
      context.handle(
        _spaceIdMeta,
        spaceId.isAcceptableOrUnknown(data['space_id']!, _spaceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_spaceIdMeta);
    }
    if (data.containsKey('epoch')) {
      context.handle(
        _epochMeta,
        epoch.isAcceptableOrUnknown(data['epoch']!, _epochMeta),
      );
    } else if (isInserting) {
      context.missing(_epochMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('envelope')) {
      context.handle(
        _envelopeMeta,
        envelope.isAcceptableOrUnknown(data['envelope']!, _envelopeMeta),
      );
    } else if (isInserting) {
      context.missing(_envelopeMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {spaceId, epoch, deviceId};
  @override
  KeyEnvelopeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KeyEnvelopeRow(
      spaceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}space_id'],
      )!,
      epoch: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}epoch'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      envelope: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}envelope'],
      )!,
    );
  }

  @override
  $KeyEnvelopesTable createAlias(String alias) {
    return $KeyEnvelopesTable(attachedDatabase, alias);
  }
}

class KeyEnvelopeRow extends DataClass implements Insertable<KeyEnvelopeRow> {
  final String spaceId;
  final int epoch;
  final String deviceId;
  final Uint8List envelope;
  const KeyEnvelopeRow({
    required this.spaceId,
    required this.epoch,
    required this.deviceId,
    required this.envelope,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['space_id'] = Variable<String>(spaceId);
    map['epoch'] = Variable<int>(epoch);
    map['device_id'] = Variable<String>(deviceId);
    map['envelope'] = Variable<Uint8List>(envelope);
    return map;
  }

  KeyEnvelopesCompanion toCompanion(bool nullToAbsent) {
    return KeyEnvelopesCompanion(
      spaceId: Value(spaceId),
      epoch: Value(epoch),
      deviceId: Value(deviceId),
      envelope: Value(envelope),
    );
  }

  factory KeyEnvelopeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KeyEnvelopeRow(
      spaceId: serializer.fromJson<String>(json['spaceId']),
      epoch: serializer.fromJson<int>(json['epoch']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      envelope: serializer.fromJson<Uint8List>(json['envelope']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'spaceId': serializer.toJson<String>(spaceId),
      'epoch': serializer.toJson<int>(epoch),
      'deviceId': serializer.toJson<String>(deviceId),
      'envelope': serializer.toJson<Uint8List>(envelope),
    };
  }

  KeyEnvelopeRow copyWith({
    String? spaceId,
    int? epoch,
    String? deviceId,
    Uint8List? envelope,
  }) => KeyEnvelopeRow(
    spaceId: spaceId ?? this.spaceId,
    epoch: epoch ?? this.epoch,
    deviceId: deviceId ?? this.deviceId,
    envelope: envelope ?? this.envelope,
  );
  KeyEnvelopeRow copyWithCompanion(KeyEnvelopesCompanion data) {
    return KeyEnvelopeRow(
      spaceId: data.spaceId.present ? data.spaceId.value : this.spaceId,
      epoch: data.epoch.present ? data.epoch.value : this.epoch,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      envelope: data.envelope.present ? data.envelope.value : this.envelope,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KeyEnvelopeRow(')
          ..write('spaceId: $spaceId, ')
          ..write('epoch: $epoch, ')
          ..write('deviceId: $deviceId, ')
          ..write('envelope: $envelope')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(spaceId, epoch, deviceId, $driftBlobEquality.hash(envelope));
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KeyEnvelopeRow &&
          other.spaceId == this.spaceId &&
          other.epoch == this.epoch &&
          other.deviceId == this.deviceId &&
          $driftBlobEquality.equals(other.envelope, this.envelope));
}

class KeyEnvelopesCompanion extends UpdateCompanion<KeyEnvelopeRow> {
  final Value<String> spaceId;
  final Value<int> epoch;
  final Value<String> deviceId;
  final Value<Uint8List> envelope;
  final Value<int> rowid;
  const KeyEnvelopesCompanion({
    this.spaceId = const Value.absent(),
    this.epoch = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.envelope = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KeyEnvelopesCompanion.insert({
    required String spaceId,
    required int epoch,
    required String deviceId,
    required Uint8List envelope,
    this.rowid = const Value.absent(),
  }) : spaceId = Value(spaceId),
       epoch = Value(epoch),
       deviceId = Value(deviceId),
       envelope = Value(envelope);
  static Insertable<KeyEnvelopeRow> custom({
    Expression<String>? spaceId,
    Expression<int>? epoch,
    Expression<String>? deviceId,
    Expression<Uint8List>? envelope,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (spaceId != null) 'space_id': spaceId,
      if (epoch != null) 'epoch': epoch,
      if (deviceId != null) 'device_id': deviceId,
      if (envelope != null) 'envelope': envelope,
      if (rowid != null) 'rowid': rowid,
    });
  }

  KeyEnvelopesCompanion copyWith({
    Value<String>? spaceId,
    Value<int>? epoch,
    Value<String>? deviceId,
    Value<Uint8List>? envelope,
    Value<int>? rowid,
  }) {
    return KeyEnvelopesCompanion(
      spaceId: spaceId ?? this.spaceId,
      epoch: epoch ?? this.epoch,
      deviceId: deviceId ?? this.deviceId,
      envelope: envelope ?? this.envelope,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (spaceId.present) {
      map['space_id'] = Variable<String>(spaceId.value);
    }
    if (epoch.present) {
      map['epoch'] = Variable<int>(epoch.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (envelope.present) {
      map['envelope'] = Variable<Uint8List>(envelope.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KeyEnvelopesCompanion(')
          ..write('spaceId: $spaceId, ')
          ..write('epoch: $epoch, ')
          ..write('deviceId: $deviceId, ')
          ..write('envelope: $envelope, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RelayCursorsTable extends RelayCursors
    with TableInfo<$RelayCursorsTable, RelayCursorRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RelayCursorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _relayUrlMeta = const VerificationMeta(
    'relayUrl',
  );
  @override
  late final GeneratedColumn<String> relayUrl = GeneratedColumn<String>(
    'relay_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastPulledSeqMeta = const VerificationMeta(
    'lastPulledSeq',
  );
  @override
  late final GeneratedColumn<int> lastPulledSeq = GeneratedColumn<int>(
    'last_pulled_seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastAckSeqMeta = const VerificationMeta(
    'lastAckSeq',
  );
  @override
  late final GeneratedColumn<int> lastAckSeq = GeneratedColumn<int>(
    'last_ack_seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _stateHashMeta = const VerificationMeta(
    'stateHash',
  );
  @override
  late final GeneratedColumn<String> stateHash = GeneratedColumn<String>(
    'state_hash',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _epochMeta = const VerificationMeta('epoch');
  @override
  late final GeneratedColumn<int> epoch = GeneratedColumn<int>(
    'epoch',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastSeenMeta = const VerificationMeta(
    'lastSeen',
  );
  @override
  late final GeneratedColumn<int> lastSeen = GeneratedColumn<int>(
    'last_seen',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    relayUrl,
    lastPulledSeq,
    lastAckSeq,
    stateHash,
    epoch,
    lastSeen,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'relay_cursors';
  @override
  VerificationContext validateIntegrity(
    Insertable<RelayCursorRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('relay_url')) {
      context.handle(
        _relayUrlMeta,
        relayUrl.isAcceptableOrUnknown(data['relay_url']!, _relayUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_relayUrlMeta);
    }
    if (data.containsKey('last_pulled_seq')) {
      context.handle(
        _lastPulledSeqMeta,
        lastPulledSeq.isAcceptableOrUnknown(
          data['last_pulled_seq']!,
          _lastPulledSeqMeta,
        ),
      );
    }
    if (data.containsKey('last_ack_seq')) {
      context.handle(
        _lastAckSeqMeta,
        lastAckSeq.isAcceptableOrUnknown(
          data['last_ack_seq']!,
          _lastAckSeqMeta,
        ),
      );
    }
    if (data.containsKey('state_hash')) {
      context.handle(
        _stateHashMeta,
        stateHash.isAcceptableOrUnknown(data['state_hash']!, _stateHashMeta),
      );
    }
    if (data.containsKey('epoch')) {
      context.handle(
        _epochMeta,
        epoch.isAcceptableOrUnknown(data['epoch']!, _epochMeta),
      );
    }
    if (data.containsKey('last_seen')) {
      context.handle(
        _lastSeenMeta,
        lastSeen.isAcceptableOrUnknown(data['last_seen']!, _lastSeenMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {relayUrl};
  @override
  RelayCursorRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RelayCursorRow(
      relayUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}relay_url'],
      )!,
      lastPulledSeq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_pulled_seq'],
      )!,
      lastAckSeq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_ack_seq'],
      )!,
      stateHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state_hash'],
      ),
      epoch: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}epoch'],
      )!,
      lastSeen: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_seen'],
      ),
    );
  }

  @override
  $RelayCursorsTable createAlias(String alias) {
    return $RelayCursorsTable(attachedDatabase, alias);
  }
}

class RelayCursorRow extends DataClass implements Insertable<RelayCursorRow> {
  final String relayUrl;
  final int lastPulledSeq;
  final int lastAckSeq;
  final String? stateHash;
  final int epoch;
  final int? lastSeen;
  const RelayCursorRow({
    required this.relayUrl,
    required this.lastPulledSeq,
    required this.lastAckSeq,
    this.stateHash,
    required this.epoch,
    this.lastSeen,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['relay_url'] = Variable<String>(relayUrl);
    map['last_pulled_seq'] = Variable<int>(lastPulledSeq);
    map['last_ack_seq'] = Variable<int>(lastAckSeq);
    if (!nullToAbsent || stateHash != null) {
      map['state_hash'] = Variable<String>(stateHash);
    }
    map['epoch'] = Variable<int>(epoch);
    if (!nullToAbsent || lastSeen != null) {
      map['last_seen'] = Variable<int>(lastSeen);
    }
    return map;
  }

  RelayCursorsCompanion toCompanion(bool nullToAbsent) {
    return RelayCursorsCompanion(
      relayUrl: Value(relayUrl),
      lastPulledSeq: Value(lastPulledSeq),
      lastAckSeq: Value(lastAckSeq),
      stateHash: stateHash == null && nullToAbsent
          ? const Value.absent()
          : Value(stateHash),
      epoch: Value(epoch),
      lastSeen: lastSeen == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSeen),
    );
  }

  factory RelayCursorRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RelayCursorRow(
      relayUrl: serializer.fromJson<String>(json['relayUrl']),
      lastPulledSeq: serializer.fromJson<int>(json['lastPulledSeq']),
      lastAckSeq: serializer.fromJson<int>(json['lastAckSeq']),
      stateHash: serializer.fromJson<String?>(json['stateHash']),
      epoch: serializer.fromJson<int>(json['epoch']),
      lastSeen: serializer.fromJson<int?>(json['lastSeen']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'relayUrl': serializer.toJson<String>(relayUrl),
      'lastPulledSeq': serializer.toJson<int>(lastPulledSeq),
      'lastAckSeq': serializer.toJson<int>(lastAckSeq),
      'stateHash': serializer.toJson<String?>(stateHash),
      'epoch': serializer.toJson<int>(epoch),
      'lastSeen': serializer.toJson<int?>(lastSeen),
    };
  }

  RelayCursorRow copyWith({
    String? relayUrl,
    int? lastPulledSeq,
    int? lastAckSeq,
    Value<String?> stateHash = const Value.absent(),
    int? epoch,
    Value<int?> lastSeen = const Value.absent(),
  }) => RelayCursorRow(
    relayUrl: relayUrl ?? this.relayUrl,
    lastPulledSeq: lastPulledSeq ?? this.lastPulledSeq,
    lastAckSeq: lastAckSeq ?? this.lastAckSeq,
    stateHash: stateHash.present ? stateHash.value : this.stateHash,
    epoch: epoch ?? this.epoch,
    lastSeen: lastSeen.present ? lastSeen.value : this.lastSeen,
  );
  RelayCursorRow copyWithCompanion(RelayCursorsCompanion data) {
    return RelayCursorRow(
      relayUrl: data.relayUrl.present ? data.relayUrl.value : this.relayUrl,
      lastPulledSeq: data.lastPulledSeq.present
          ? data.lastPulledSeq.value
          : this.lastPulledSeq,
      lastAckSeq: data.lastAckSeq.present
          ? data.lastAckSeq.value
          : this.lastAckSeq,
      stateHash: data.stateHash.present ? data.stateHash.value : this.stateHash,
      epoch: data.epoch.present ? data.epoch.value : this.epoch,
      lastSeen: data.lastSeen.present ? data.lastSeen.value : this.lastSeen,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RelayCursorRow(')
          ..write('relayUrl: $relayUrl, ')
          ..write('lastPulledSeq: $lastPulledSeq, ')
          ..write('lastAckSeq: $lastAckSeq, ')
          ..write('stateHash: $stateHash, ')
          ..write('epoch: $epoch, ')
          ..write('lastSeen: $lastSeen')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    relayUrl,
    lastPulledSeq,
    lastAckSeq,
    stateHash,
    epoch,
    lastSeen,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RelayCursorRow &&
          other.relayUrl == this.relayUrl &&
          other.lastPulledSeq == this.lastPulledSeq &&
          other.lastAckSeq == this.lastAckSeq &&
          other.stateHash == this.stateHash &&
          other.epoch == this.epoch &&
          other.lastSeen == this.lastSeen);
}

class RelayCursorsCompanion extends UpdateCompanion<RelayCursorRow> {
  final Value<String> relayUrl;
  final Value<int> lastPulledSeq;
  final Value<int> lastAckSeq;
  final Value<String?> stateHash;
  final Value<int> epoch;
  final Value<int?> lastSeen;
  final Value<int> rowid;
  const RelayCursorsCompanion({
    this.relayUrl = const Value.absent(),
    this.lastPulledSeq = const Value.absent(),
    this.lastAckSeq = const Value.absent(),
    this.stateHash = const Value.absent(),
    this.epoch = const Value.absent(),
    this.lastSeen = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RelayCursorsCompanion.insert({
    required String relayUrl,
    this.lastPulledSeq = const Value.absent(),
    this.lastAckSeq = const Value.absent(),
    this.stateHash = const Value.absent(),
    this.epoch = const Value.absent(),
    this.lastSeen = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : relayUrl = Value(relayUrl);
  static Insertable<RelayCursorRow> custom({
    Expression<String>? relayUrl,
    Expression<int>? lastPulledSeq,
    Expression<int>? lastAckSeq,
    Expression<String>? stateHash,
    Expression<int>? epoch,
    Expression<int>? lastSeen,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (relayUrl != null) 'relay_url': relayUrl,
      if (lastPulledSeq != null) 'last_pulled_seq': lastPulledSeq,
      if (lastAckSeq != null) 'last_ack_seq': lastAckSeq,
      if (stateHash != null) 'state_hash': stateHash,
      if (epoch != null) 'epoch': epoch,
      if (lastSeen != null) 'last_seen': lastSeen,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RelayCursorsCompanion copyWith({
    Value<String>? relayUrl,
    Value<int>? lastPulledSeq,
    Value<int>? lastAckSeq,
    Value<String?>? stateHash,
    Value<int>? epoch,
    Value<int?>? lastSeen,
    Value<int>? rowid,
  }) {
    return RelayCursorsCompanion(
      relayUrl: relayUrl ?? this.relayUrl,
      lastPulledSeq: lastPulledSeq ?? this.lastPulledSeq,
      lastAckSeq: lastAckSeq ?? this.lastAckSeq,
      stateHash: stateHash ?? this.stateHash,
      epoch: epoch ?? this.epoch,
      lastSeen: lastSeen ?? this.lastSeen,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (relayUrl.present) {
      map['relay_url'] = Variable<String>(relayUrl.value);
    }
    if (lastPulledSeq.present) {
      map['last_pulled_seq'] = Variable<int>(lastPulledSeq.value);
    }
    if (lastAckSeq.present) {
      map['last_ack_seq'] = Variable<int>(lastAckSeq.value);
    }
    if (stateHash.present) {
      map['state_hash'] = Variable<String>(stateHash.value);
    }
    if (epoch.present) {
      map['epoch'] = Variable<int>(epoch.value);
    }
    if (lastSeen.present) {
      map['last_seen'] = Variable<int>(lastSeen.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RelayCursorsCompanion(')
          ..write('relayUrl: $relayUrl, ')
          ..write('lastPulledSeq: $lastPulledSeq, ')
          ..write('lastAckSeq: $lastAckSeq, ')
          ..write('stateHash: $stateHash, ')
          ..write('epoch: $epoch, ')
          ..write('lastSeen: $lastSeen, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DevicesCacheTable extends DevicesCache
    with TableInfo<$DevicesCacheTable, DeviceCacheRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DevicesCacheTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _platformMeta = const VerificationMeta(
    'platform',
  );
  @override
  late final GeneratedColumn<String> platform = GeneratedColumn<String>(
    'platform',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _signPubMeta = const VerificationMeta(
    'signPub',
  );
  @override
  late final GeneratedColumn<String> signPub = GeneratedColumn<String>(
    'sign_pub',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _wrapPubMeta = const VerificationMeta(
    'wrapPub',
  );
  @override
  late final GeneratedColumn<String> wrapPub = GeneratedColumn<String>(
    'wrap_pub',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _certMeta = const VerificationMeta('cert');
  @override
  late final GeneratedColumn<String> cert = GeneratedColumn<String>(
    'cert',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastSeenMeta = const VerificationMeta(
    'lastSeen',
  );
  @override
  late final GeneratedColumn<int> lastSeen = GeneratedColumn<int>(
    'last_seen',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revokedMeta = const VerificationMeta(
    'revoked',
  );
  @override
  late final GeneratedColumn<bool> revoked = GeneratedColumn<bool>(
    'revoked',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("revoked" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    deviceId,
    name,
    platform,
    signPub,
    wrapPub,
    cert,
    lastSeen,
    revoked,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'devices_cache';
  @override
  VerificationContext validateIntegrity(
    Insertable<DeviceCacheRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('platform')) {
      context.handle(
        _platformMeta,
        platform.isAcceptableOrUnknown(data['platform']!, _platformMeta),
      );
    }
    if (data.containsKey('sign_pub')) {
      context.handle(
        _signPubMeta,
        signPub.isAcceptableOrUnknown(data['sign_pub']!, _signPubMeta),
      );
    }
    if (data.containsKey('wrap_pub')) {
      context.handle(
        _wrapPubMeta,
        wrapPub.isAcceptableOrUnknown(data['wrap_pub']!, _wrapPubMeta),
      );
    }
    if (data.containsKey('cert')) {
      context.handle(
        _certMeta,
        cert.isAcceptableOrUnknown(data['cert']!, _certMeta),
      );
    }
    if (data.containsKey('last_seen')) {
      context.handle(
        _lastSeenMeta,
        lastSeen.isAcceptableOrUnknown(data['last_seen']!, _lastSeenMeta),
      );
    }
    if (data.containsKey('revoked')) {
      context.handle(
        _revokedMeta,
        revoked.isAcceptableOrUnknown(data['revoked']!, _revokedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {deviceId};
  @override
  DeviceCacheRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DeviceCacheRow(
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      ),
      platform: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}platform'],
      ),
      signPub: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sign_pub'],
      ),
      wrapPub: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}wrap_pub'],
      ),
      cert: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cert'],
      ),
      lastSeen: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_seen'],
      ),
      revoked: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}revoked'],
      )!,
    );
  }

  @override
  $DevicesCacheTable createAlias(String alias) {
    return $DevicesCacheTable(attachedDatabase, alias);
  }
}

class DeviceCacheRow extends DataClass implements Insertable<DeviceCacheRow> {
  final String deviceId;
  final String? name;
  final String? platform;
  final String? signPub;
  final String? wrapPub;
  final String? cert;
  final int? lastSeen;
  final bool revoked;
  const DeviceCacheRow({
    required this.deviceId,
    this.name,
    this.platform,
    this.signPub,
    this.wrapPub,
    this.cert,
    this.lastSeen,
    required this.revoked,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['device_id'] = Variable<String>(deviceId);
    if (!nullToAbsent || name != null) {
      map['name'] = Variable<String>(name);
    }
    if (!nullToAbsent || platform != null) {
      map['platform'] = Variable<String>(platform);
    }
    if (!nullToAbsent || signPub != null) {
      map['sign_pub'] = Variable<String>(signPub);
    }
    if (!nullToAbsent || wrapPub != null) {
      map['wrap_pub'] = Variable<String>(wrapPub);
    }
    if (!nullToAbsent || cert != null) {
      map['cert'] = Variable<String>(cert);
    }
    if (!nullToAbsent || lastSeen != null) {
      map['last_seen'] = Variable<int>(lastSeen);
    }
    map['revoked'] = Variable<bool>(revoked);
    return map;
  }

  DevicesCacheCompanion toCompanion(bool nullToAbsent) {
    return DevicesCacheCompanion(
      deviceId: Value(deviceId),
      name: name == null && nullToAbsent ? const Value.absent() : Value(name),
      platform: platform == null && nullToAbsent
          ? const Value.absent()
          : Value(platform),
      signPub: signPub == null && nullToAbsent
          ? const Value.absent()
          : Value(signPub),
      wrapPub: wrapPub == null && nullToAbsent
          ? const Value.absent()
          : Value(wrapPub),
      cert: cert == null && nullToAbsent ? const Value.absent() : Value(cert),
      lastSeen: lastSeen == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSeen),
      revoked: Value(revoked),
    );
  }

  factory DeviceCacheRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DeviceCacheRow(
      deviceId: serializer.fromJson<String>(json['deviceId']),
      name: serializer.fromJson<String?>(json['name']),
      platform: serializer.fromJson<String?>(json['platform']),
      signPub: serializer.fromJson<String?>(json['signPub']),
      wrapPub: serializer.fromJson<String?>(json['wrapPub']),
      cert: serializer.fromJson<String?>(json['cert']),
      lastSeen: serializer.fromJson<int?>(json['lastSeen']),
      revoked: serializer.fromJson<bool>(json['revoked']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'deviceId': serializer.toJson<String>(deviceId),
      'name': serializer.toJson<String?>(name),
      'platform': serializer.toJson<String?>(platform),
      'signPub': serializer.toJson<String?>(signPub),
      'wrapPub': serializer.toJson<String?>(wrapPub),
      'cert': serializer.toJson<String?>(cert),
      'lastSeen': serializer.toJson<int?>(lastSeen),
      'revoked': serializer.toJson<bool>(revoked),
    };
  }

  DeviceCacheRow copyWith({
    String? deviceId,
    Value<String?> name = const Value.absent(),
    Value<String?> platform = const Value.absent(),
    Value<String?> signPub = const Value.absent(),
    Value<String?> wrapPub = const Value.absent(),
    Value<String?> cert = const Value.absent(),
    Value<int?> lastSeen = const Value.absent(),
    bool? revoked,
  }) => DeviceCacheRow(
    deviceId: deviceId ?? this.deviceId,
    name: name.present ? name.value : this.name,
    platform: platform.present ? platform.value : this.platform,
    signPub: signPub.present ? signPub.value : this.signPub,
    wrapPub: wrapPub.present ? wrapPub.value : this.wrapPub,
    cert: cert.present ? cert.value : this.cert,
    lastSeen: lastSeen.present ? lastSeen.value : this.lastSeen,
    revoked: revoked ?? this.revoked,
  );
  DeviceCacheRow copyWithCompanion(DevicesCacheCompanion data) {
    return DeviceCacheRow(
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      name: data.name.present ? data.name.value : this.name,
      platform: data.platform.present ? data.platform.value : this.platform,
      signPub: data.signPub.present ? data.signPub.value : this.signPub,
      wrapPub: data.wrapPub.present ? data.wrapPub.value : this.wrapPub,
      cert: data.cert.present ? data.cert.value : this.cert,
      lastSeen: data.lastSeen.present ? data.lastSeen.value : this.lastSeen,
      revoked: data.revoked.present ? data.revoked.value : this.revoked,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DeviceCacheRow(')
          ..write('deviceId: $deviceId, ')
          ..write('name: $name, ')
          ..write('platform: $platform, ')
          ..write('signPub: $signPub, ')
          ..write('wrapPub: $wrapPub, ')
          ..write('cert: $cert, ')
          ..write('lastSeen: $lastSeen, ')
          ..write('revoked: $revoked')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    deviceId,
    name,
    platform,
    signPub,
    wrapPub,
    cert,
    lastSeen,
    revoked,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DeviceCacheRow &&
          other.deviceId == this.deviceId &&
          other.name == this.name &&
          other.platform == this.platform &&
          other.signPub == this.signPub &&
          other.wrapPub == this.wrapPub &&
          other.cert == this.cert &&
          other.lastSeen == this.lastSeen &&
          other.revoked == this.revoked);
}

class DevicesCacheCompanion extends UpdateCompanion<DeviceCacheRow> {
  final Value<String> deviceId;
  final Value<String?> name;
  final Value<String?> platform;
  final Value<String?> signPub;
  final Value<String?> wrapPub;
  final Value<String?> cert;
  final Value<int?> lastSeen;
  final Value<bool> revoked;
  final Value<int> rowid;
  const DevicesCacheCompanion({
    this.deviceId = const Value.absent(),
    this.name = const Value.absent(),
    this.platform = const Value.absent(),
    this.signPub = const Value.absent(),
    this.wrapPub = const Value.absent(),
    this.cert = const Value.absent(),
    this.lastSeen = const Value.absent(),
    this.revoked = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DevicesCacheCompanion.insert({
    required String deviceId,
    this.name = const Value.absent(),
    this.platform = const Value.absent(),
    this.signPub = const Value.absent(),
    this.wrapPub = const Value.absent(),
    this.cert = const Value.absent(),
    this.lastSeen = const Value.absent(),
    this.revoked = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : deviceId = Value(deviceId);
  static Insertable<DeviceCacheRow> custom({
    Expression<String>? deviceId,
    Expression<String>? name,
    Expression<String>? platform,
    Expression<String>? signPub,
    Expression<String>? wrapPub,
    Expression<String>? cert,
    Expression<int>? lastSeen,
    Expression<bool>? revoked,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (deviceId != null) 'device_id': deviceId,
      if (name != null) 'name': name,
      if (platform != null) 'platform': platform,
      if (signPub != null) 'sign_pub': signPub,
      if (wrapPub != null) 'wrap_pub': wrapPub,
      if (cert != null) 'cert': cert,
      if (lastSeen != null) 'last_seen': lastSeen,
      if (revoked != null) 'revoked': revoked,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DevicesCacheCompanion copyWith({
    Value<String>? deviceId,
    Value<String?>? name,
    Value<String?>? platform,
    Value<String?>? signPub,
    Value<String?>? wrapPub,
    Value<String?>? cert,
    Value<int?>? lastSeen,
    Value<bool>? revoked,
    Value<int>? rowid,
  }) {
    return DevicesCacheCompanion(
      deviceId: deviceId ?? this.deviceId,
      name: name ?? this.name,
      platform: platform ?? this.platform,
      signPub: signPub ?? this.signPub,
      wrapPub: wrapPub ?? this.wrapPub,
      cert: cert ?? this.cert,
      lastSeen: lastSeen ?? this.lastSeen,
      revoked: revoked ?? this.revoked,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (platform.present) {
      map['platform'] = Variable<String>(platform.value);
    }
    if (signPub.present) {
      map['sign_pub'] = Variable<String>(signPub.value);
    }
    if (wrapPub.present) {
      map['wrap_pub'] = Variable<String>(wrapPub.value);
    }
    if (cert.present) {
      map['cert'] = Variable<String>(cert.value);
    }
    if (lastSeen.present) {
      map['last_seen'] = Variable<int>(lastSeen.value);
    }
    if (revoked.present) {
      map['revoked'] = Variable<bool>(revoked.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DevicesCacheCompanion(')
          ..write('deviceId: $deviceId, ')
          ..write('name: $name, ')
          ..write('platform: $platform, ')
          ..write('signPub: $signPub, ')
          ..write('wrapPub: $wrapPub, ')
          ..write('cert: $cert, ')
          ..write('lastSeen: $lastSeen, ')
          ..write('revoked: $revoked, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncDirtyTable extends SyncDirty
    with TableInfo<$SyncDirtyTable, SyncDirtyData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncDirtyTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _entityTypeMeta = const VerificationMeta(
    'entityType',
  );
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
    'entity_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [entityType, entityId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_dirty';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncDirtyData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('entity_type')) {
      context.handle(
        _entityTypeMeta,
        entityType.isAcceptableOrUnknown(data['entity_type']!, _entityTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {entityType, entityId};
  @override
  SyncDirtyData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncDirtyData(
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
    );
  }

  @override
  $SyncDirtyTable createAlias(String alias) {
    return $SyncDirtyTable(attachedDatabase, alias);
  }
}

class SyncDirtyData extends DataClass implements Insertable<SyncDirtyData> {
  final String entityType;
  final String entityId;
  const SyncDirtyData({required this.entityType, required this.entityId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    return map;
  }

  SyncDirtyCompanion toCompanion(bool nullToAbsent) {
    return SyncDirtyCompanion(
      entityType: Value(entityType),
      entityId: Value(entityId),
    );
  }

  factory SyncDirtyData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncDirtyData(
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
    };
  }

  SyncDirtyData copyWith({String? entityType, String? entityId}) =>
      SyncDirtyData(
        entityType: entityType ?? this.entityType,
        entityId: entityId ?? this.entityId,
      );
  SyncDirtyData copyWithCompanion(SyncDirtyCompanion data) {
    return SyncDirtyData(
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncDirtyData(')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(entityType, entityId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncDirtyData &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId);
}

class SyncDirtyCompanion extends UpdateCompanion<SyncDirtyData> {
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<int> rowid;
  const SyncDirtyCompanion({
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncDirtyCompanion.insert({
    required String entityType,
    required String entityId,
    this.rowid = const Value.absent(),
  }) : entityType = Value(entityType),
       entityId = Value(entityId);
  static Insertable<SyncDirtyData> custom({
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncDirtyCompanion copyWith({
    Value<String>? entityType,
    Value<String>? entityId,
    Value<int>? rowid,
  }) {
    return SyncDirtyCompanion(
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncDirtyCompanion(')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingRowsTable extends AppSettingRows
    with TableInfo<$AppSettingRowsTable, AppSettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSettingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppSettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSettingRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppSettingRowsTable createAlias(String alias) {
    return $AppSettingRowsTable(attachedDatabase, alias);
  }
}

class AppSettingRow extends DataClass implements Insertable<AppSettingRow> {
  final String key;
  final String value;
  const AppSettingRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppSettingRowsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingRowsCompanion(key: Value(key), value: Value(value));
  }

  factory AppSettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSettingRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  AppSettingRow copyWith({String? key, String? value}) =>
      AppSettingRow(key: key ?? this.key, value: value ?? this.value);
  AppSettingRow copyWithCompanion(AppSettingRowsCompanion data) {
    return AppSettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSettingRow &&
          other.key == this.key &&
          other.value == this.value);
}

class AppSettingRowsCompanion extends UpdateCompanion<AppSettingRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppSettingRowsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingRowsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppSettingRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingRowsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppSettingRowsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingRowsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LinkPreviewsTable extends LinkPreviews
    with TableInfo<$LinkPreviewsTable, LinkPreviewRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LinkPreviewsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES items (id)',
    ),
  );
  static const VerificationMeta _imageMeta = const VerificationMeta('image');
  @override
  late final GeneratedColumn<Uint8List> image = GeneratedColumn<Uint8List>(
    'image',
    aliasedName,
    true,
    type: DriftSqlType.blob,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _mimeTypeMeta = const VerificationMeta(
    'mimeType',
  );
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
    'mime_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fetchedAtMeta = const VerificationMeta(
    'fetchedAt',
  );
  @override
  late final GeneratedColumn<int> fetchedAt = GeneratedColumn<int>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [itemId, image, mimeType, fetchedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'link_previews';
  @override
  VerificationContext validateIntegrity(
    Insertable<LinkPreviewRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('image')) {
      context.handle(
        _imageMeta,
        image.isAcceptableOrUnknown(data['image']!, _imageMeta),
      );
    }
    if (data.containsKey('mime_type')) {
      context.handle(
        _mimeTypeMeta,
        mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta),
      );
    }
    if (data.containsKey('fetched_at')) {
      context.handle(
        _fetchedAtMeta,
        fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {itemId};
  @override
  LinkPreviewRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LinkPreviewRow(
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      image: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}image'],
      ),
      mimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime_type'],
      ),
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fetched_at'],
      )!,
    );
  }

  @override
  $LinkPreviewsTable createAlias(String alias) {
    return $LinkPreviewsTable(attachedDatabase, alias);
  }
}

class LinkPreviewRow extends DataClass implements Insertable<LinkPreviewRow> {
  final String itemId;
  final Uint8List? image;
  final String? mimeType;
  final int fetchedAt;
  const LinkPreviewRow({
    required this.itemId,
    this.image,
    this.mimeType,
    required this.fetchedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['item_id'] = Variable<String>(itemId);
    if (!nullToAbsent || image != null) {
      map['image'] = Variable<Uint8List>(image);
    }
    if (!nullToAbsent || mimeType != null) {
      map['mime_type'] = Variable<String>(mimeType);
    }
    map['fetched_at'] = Variable<int>(fetchedAt);
    return map;
  }

  LinkPreviewsCompanion toCompanion(bool nullToAbsent) {
    return LinkPreviewsCompanion(
      itemId: Value(itemId),
      image: image == null && nullToAbsent
          ? const Value.absent()
          : Value(image),
      mimeType: mimeType == null && nullToAbsent
          ? const Value.absent()
          : Value(mimeType),
      fetchedAt: Value(fetchedAt),
    );
  }

  factory LinkPreviewRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LinkPreviewRow(
      itemId: serializer.fromJson<String>(json['itemId']),
      image: serializer.fromJson<Uint8List?>(json['image']),
      mimeType: serializer.fromJson<String?>(json['mimeType']),
      fetchedAt: serializer.fromJson<int>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'itemId': serializer.toJson<String>(itemId),
      'image': serializer.toJson<Uint8List?>(image),
      'mimeType': serializer.toJson<String?>(mimeType),
      'fetchedAt': serializer.toJson<int>(fetchedAt),
    };
  }

  LinkPreviewRow copyWith({
    String? itemId,
    Value<Uint8List?> image = const Value.absent(),
    Value<String?> mimeType = const Value.absent(),
    int? fetchedAt,
  }) => LinkPreviewRow(
    itemId: itemId ?? this.itemId,
    image: image.present ? image.value : this.image,
    mimeType: mimeType.present ? mimeType.value : this.mimeType,
    fetchedAt: fetchedAt ?? this.fetchedAt,
  );
  LinkPreviewRow copyWithCompanion(LinkPreviewsCompanion data) {
    return LinkPreviewRow(
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      image: data.image.present ? data.image.value : this.image,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LinkPreviewRow(')
          ..write('itemId: $itemId, ')
          ..write('image: $image, ')
          ..write('mimeType: $mimeType, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(itemId, $driftBlobEquality.hash(image), mimeType, fetchedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LinkPreviewRow &&
          other.itemId == this.itemId &&
          $driftBlobEquality.equals(other.image, this.image) &&
          other.mimeType == this.mimeType &&
          other.fetchedAt == this.fetchedAt);
}

class LinkPreviewsCompanion extends UpdateCompanion<LinkPreviewRow> {
  final Value<String> itemId;
  final Value<Uint8List?> image;
  final Value<String?> mimeType;
  final Value<int> fetchedAt;
  final Value<int> rowid;
  const LinkPreviewsCompanion({
    this.itemId = const Value.absent(),
    this.image = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LinkPreviewsCompanion.insert({
    required String itemId,
    this.image = const Value.absent(),
    this.mimeType = const Value.absent(),
    required int fetchedAt,
    this.rowid = const Value.absent(),
  }) : itemId = Value(itemId),
       fetchedAt = Value(fetchedAt);
  static Insertable<LinkPreviewRow> custom({
    Expression<String>? itemId,
    Expression<Uint8List>? image,
    Expression<String>? mimeType,
    Expression<int>? fetchedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (itemId != null) 'item_id': itemId,
      if (image != null) 'image': image,
      if (mimeType != null) 'mime_type': mimeType,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LinkPreviewsCompanion copyWith({
    Value<String>? itemId,
    Value<Uint8List?>? image,
    Value<String?>? mimeType,
    Value<int>? fetchedAt,
    Value<int>? rowid,
  }) {
    return LinkPreviewsCompanion(
      itemId: itemId ?? this.itemId,
      image: image ?? this.image,
      mimeType: mimeType ?? this.mimeType,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (image.present) {
      map['image'] = Variable<Uint8List>(image.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<int>(fetchedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LinkPreviewsCompanion(')
          ..write('itemId: $itemId, ')
          ..write('image: $image, ')
          ..write('mimeType: $mimeType, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ChatsTable chats = $ChatsTable(this);
  late final $ItemsTable items = $ItemsTable(this);
  late final $AttachmentsTable attachments = $AttachmentsTable(this);
  late final $BlobsTable blobs = $BlobsTable(this);
  late final $BlobMetaTable blobMeta = $BlobMetaTable(this);
  late final $ItemTagsTable itemTags = $ItemTagsTable(this);
  late final $SpaceConfigsTable spaceConfigs = $SpaceConfigsTable(this);
  late final $RecoveryBundlesTable recoveryBundles = $RecoveryBundlesTable(
    this,
  );
  late final $KeyEnvelopesTable keyEnvelopes = $KeyEnvelopesTable(this);
  late final $RelayCursorsTable relayCursors = $RelayCursorsTable(this);
  late final $DevicesCacheTable devicesCache = $DevicesCacheTable(this);
  late final $SyncDirtyTable syncDirty = $SyncDirtyTable(this);
  late final $AppSettingRowsTable appSettingRows = $AppSettingRowsTable(this);
  late final $LinkPreviewsTable linkPreviews = $LinkPreviewsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    chats,
    items,
    attachments,
    blobs,
    blobMeta,
    itemTags,
    spaceConfigs,
    recoveryBundles,
    keyEnvelopes,
    relayCursors,
    devicesCache,
    syncDirty,
    appSettingRows,
    linkPreviews,
  ];
}

typedef $$ChatsTableCreateCompanionBuilder = ChatsCompanion Function({
  required String id,
  required String name,
  required String nameNormalized,
  Value<bool> isSaved,
  required String hlc,
  Value<String> fieldHlc,
  Value<bool> deleted,
  required int createdAt,
  required int updatedAt,
  Value<int> rowid,
});
typedef $$ChatsTableUpdateCompanionBuilder = ChatsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> nameNormalized,
  Value<bool> isSaved,
  Value<String> hlc,
  Value<String> fieldHlc,
  Value<bool> deleted,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<int> rowid,
});

final class $$ChatsTableReferences
    extends BaseReferences<_$AppDatabase, $ChatsTable, ChatRow> {
  $$ChatsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ItemsTable, List<ItemRow>> _itemsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.items,
    aliasName: 'chats__id__items__chat_id',
  );

  $$ItemsTableProcessedTableManager get itemsRefs {
    final manager = $$ItemsTableTableManager(
      $_db,
      $_db.items,
    ).filter((f) => f.chatId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_itemsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ChatsTableFilterComposer extends Composer<_$AppDatabase, $ChatsTable> {
  $$ChatsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameNormalized => $composableBuilder(
    column: $table.nameNormalized,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isSaved => $composableBuilder(
    column: $table.isSaved,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fieldHlc => $composableBuilder(
    column: $table.fieldHlc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> itemsRefs(
    Expression<bool> Function($$ItemsTableFilterComposer f) f,
  ) {
    final $$ItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.items,
      getReferencedColumn: (t) => t.chatId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemsTableFilterComposer(
            $db: $db,
            $table: $db.items,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ChatsTableOrderingComposer
    extends Composer<_$AppDatabase, $ChatsTable> {
  $$ChatsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameNormalized => $composableBuilder(
    column: $table.nameNormalized,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isSaved => $composableBuilder(
    column: $table.isSaved,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fieldHlc => $composableBuilder(
    column: $table.fieldHlc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ChatsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChatsTable> {
  $$ChatsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get nameNormalized => $composableBuilder(
    column: $table.nameNormalized,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isSaved =>
      $composableBuilder(column: $table.isSaved, builder: (column) => column);

  GeneratedColumn<String> get hlc =>
      $composableBuilder(column: $table.hlc, builder: (column) => column);

  GeneratedColumn<String> get fieldHlc =>
      $composableBuilder(column: $table.fieldHlc, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> itemsRefs<T extends Object>(
    Expression<T> Function($$ItemsTableAnnotationComposer a) f,
  ) {
    final $$ItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.items,
      getReferencedColumn: (t) => t.chatId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.items,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ChatsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ChatsTable,
          ChatRow,
          $$ChatsTableFilterComposer,
          $$ChatsTableOrderingComposer,
          $$ChatsTableAnnotationComposer,
          $$ChatsTableCreateCompanionBuilder,
          $$ChatsTableUpdateCompanionBuilder,
          (ChatRow, $$ChatsTableReferences),
          ChatRow,
          PrefetchHooks Function({bool itemsRefs})
        > {
  $$ChatsTableTableManager(_$AppDatabase db, $ChatsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChatsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChatsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChatsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> nameNormalized = const Value.absent(),
                Value<bool> isSaved = const Value.absent(),
                Value<String> hlc = const Value.absent(),
                Value<String> fieldHlc = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChatsCompanion(
                id: id,
                name: name,
                nameNormalized: nameNormalized,
                isSaved: isSaved,
                hlc: hlc,
                fieldHlc: fieldHlc,
                deleted: deleted,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String nameNormalized,
                Value<bool> isSaved = const Value.absent(),
                required String hlc,
                Value<String> fieldHlc = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ChatsCompanion.insert(
                id: id,
                name: name,
                nameNormalized: nameNormalized,
                isSaved: isSaved,
                hlc: hlc,
                fieldHlc: fieldHlc,
                deleted: deleted,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChatsTable, ChatRow>(table),
                  $$ChatsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({itemsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (itemsRefs) db.items],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (itemsRefs)
                    await $_getPrefetchedDataByColumns<
                      ChatRow,
                      $ChatsTable,
                      ItemRow,
                      $ItemsTable
                    >(
                      currentTable: table,
                      referencedTable: $$ChatsTableReferences._itemsRefsTable(
                        db,
                      ),
                      managerFromTypedResult: (p0) =>
                          $$ChatsTableReferences(db, table, p0).itemsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'chat_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ChatsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ChatsTable,
      ChatRow,
      $$ChatsTableFilterComposer,
      $$ChatsTableOrderingComposer,
      $$ChatsTableAnnotationComposer,
      $$ChatsTableCreateCompanionBuilder,
      $$ChatsTableUpdateCompanionBuilder,
      (ChatRow, $$ChatsTableReferences),
      ChatRow,
      PrefetchHooks Function({bool itemsRefs})
    >;
typedef $$ItemsTableCreateCompanionBuilder = ItemsCompanion Function({
  required String id,
  required String chatId,
  Value<String?> itemText,
  Value<String?> url,
  Value<String?> title,
  Value<String?> description,
  Value<String?> domain,
  Value<String?> metadataJson,
  Value<String> searchText,
  required String hlc,
  Value<String> fieldHlc,
  Value<bool> deleted,
  required int createdAt,
  required int updatedAt,
  Value<int> rowid,
});
typedef $$ItemsTableUpdateCompanionBuilder = ItemsCompanion Function({
  Value<String> id,
  Value<String> chatId,
  Value<String?> itemText,
  Value<String?> url,
  Value<String?> title,
  Value<String?> description,
  Value<String?> domain,
  Value<String?> metadataJson,
  Value<String> searchText,
  Value<String> hlc,
  Value<String> fieldHlc,
  Value<bool> deleted,
  Value<int> createdAt,
  Value<int> updatedAt,
  Value<int> rowid,
});

final class $$ItemsTableReferences
    extends BaseReferences<_$AppDatabase, $ItemsTable, ItemRow> {
  $$ItemsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ChatsTable _chatIdTable(_$AppDatabase db) =>
      db.chats.createAlias('items__chat_id__chats__id');

  $$ChatsTableProcessedTableManager get chatId {
    final $_column = $_itemColumn<String>('chat_id')!;

    final manager = $$ChatsTableTableManager(
      $_db,
      $_db.chats,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_chatIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$AttachmentsTable, List<AttachmentRow>>
  _attachmentsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.attachments,
    aliasName: 'items__id__attachments__item_id',
  );

  $$AttachmentsTableProcessedTableManager get attachmentsRefs {
    final manager = $$AttachmentsTableTableManager(
      $_db,
      $_db.attachments,
    ).filter((f) => f.itemId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_attachmentsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ItemTagsTable, List<ItemTagRow>>
  _itemTagsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.itemTags,
    aliasName: 'items__id__item_tags__item_id',
  );

  $$ItemTagsTableProcessedTableManager get itemTagsRefs {
    final manager = $$ItemTagsTableTableManager(
      $_db,
      $_db.itemTags,
    ).filter((f) => f.itemId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_itemTagsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$LinkPreviewsTable, List<LinkPreviewRow>>
  _linkPreviewsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.linkPreviews,
    aliasName: 'items__id__link_previews__item_id',
  );

  $$LinkPreviewsTableProcessedTableManager get linkPreviewsRefs {
    final manager = $$LinkPreviewsTableTableManager(
      $_db,
      $_db.linkPreviews,
    ).filter((f) => f.itemId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_linkPreviewsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ItemsTableFilterComposer extends Composer<_$AppDatabase, $ItemsTable> {
  $$ItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemText => $composableBuilder(
    column: $table.itemText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get domain => $composableBuilder(
    column: $table.domain,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get searchText => $composableBuilder(
    column: $table.searchText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fieldHlc => $composableBuilder(
    column: $table.fieldHlc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ChatsTableFilterComposer get chatId {
    final $$ChatsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.chatId,
      referencedTable: $db.chats,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChatsTableFilterComposer(
            $db: $db,
            $table: $db.chats,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> attachmentsRefs(
    Expression<bool> Function($$AttachmentsTableFilterComposer f) f,
  ) {
    final $$AttachmentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.attachments,
      getReferencedColumn: (t) => t.itemId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AttachmentsTableFilterComposer(
            $db: $db,
            $table: $db.attachments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> itemTagsRefs(
    Expression<bool> Function($$ItemTagsTableFilterComposer f) f,
  ) {
    final $$ItemTagsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.itemTags,
      getReferencedColumn: (t) => t.itemId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemTagsTableFilterComposer(
            $db: $db,
            $table: $db.itemTags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> linkPreviewsRefs(
    Expression<bool> Function($$LinkPreviewsTableFilterComposer f) f,
  ) {
    final $$LinkPreviewsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.linkPreviews,
      getReferencedColumn: (t) => t.itemId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LinkPreviewsTableFilterComposer(
            $db: $db,
            $table: $db.linkPreviews,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $ItemsTable> {
  $$ItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemText => $composableBuilder(
    column: $table.itemText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get domain => $composableBuilder(
    column: $table.domain,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get searchText => $composableBuilder(
    column: $table.searchText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fieldHlc => $composableBuilder(
    column: $table.fieldHlc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ChatsTableOrderingComposer get chatId {
    final $$ChatsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.chatId,
      referencedTable: $db.chats,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChatsTableOrderingComposer(
            $db: $db,
            $table: $db.chats,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ItemsTable> {
  $$ItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get itemText =>
      $composableBuilder(column: $table.itemText, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get domain =>
      $composableBuilder(column: $table.domain, builder: (column) => column);

  GeneratedColumn<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get searchText => $composableBuilder(
    column: $table.searchText,
    builder: (column) => column,
  );

  GeneratedColumn<String> get hlc =>
      $composableBuilder(column: $table.hlc, builder: (column) => column);

  GeneratedColumn<String> get fieldHlc =>
      $composableBuilder(column: $table.fieldHlc, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$ChatsTableAnnotationComposer get chatId {
    final $$ChatsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.chatId,
      referencedTable: $db.chats,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChatsTableAnnotationComposer(
            $db: $db,
            $table: $db.chats,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> attachmentsRefs<T extends Object>(
    Expression<T> Function($$AttachmentsTableAnnotationComposer a) f,
  ) {
    final $$AttachmentsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.attachments,
      getReferencedColumn: (t) => t.itemId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AttachmentsTableAnnotationComposer(
            $db: $db,
            $table: $db.attachments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> itemTagsRefs<T extends Object>(
    Expression<T> Function($$ItemTagsTableAnnotationComposer a) f,
  ) {
    final $$ItemTagsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.itemTags,
      getReferencedColumn: (t) => t.itemId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemTagsTableAnnotationComposer(
            $db: $db,
            $table: $db.itemTags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> linkPreviewsRefs<T extends Object>(
    Expression<T> Function($$LinkPreviewsTableAnnotationComposer a) f,
  ) {
    final $$LinkPreviewsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.linkPreviews,
      getReferencedColumn: (t) => t.itemId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LinkPreviewsTableAnnotationComposer(
            $db: $db,
            $table: $db.linkPreviews,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ItemsTable,
          ItemRow,
          $$ItemsTableFilterComposer,
          $$ItemsTableOrderingComposer,
          $$ItemsTableAnnotationComposer,
          $$ItemsTableCreateCompanionBuilder,
          $$ItemsTableUpdateCompanionBuilder,
          (ItemRow, $$ItemsTableReferences),
          ItemRow,
          PrefetchHooks Function({
            bool chatId,
            bool attachmentsRefs,
            bool itemTagsRefs,
            bool linkPreviewsRefs,
          })
        > {
  $$ItemsTableTableManager(_$AppDatabase db, $ItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> chatId = const Value.absent(),
                Value<String?> itemText = const Value.absent(),
                Value<String?> url = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> domain = const Value.absent(),
                Value<String?> metadataJson = const Value.absent(),
                Value<String> searchText = const Value.absent(),
                Value<String> hlc = const Value.absent(),
                Value<String> fieldHlc = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ItemsCompanion(
                id: id,
                chatId: chatId,
                itemText: itemText,
                url: url,
                title: title,
                description: description,
                domain: domain,
                metadataJson: metadataJson,
                searchText: searchText,
                hlc: hlc,
                fieldHlc: fieldHlc,
                deleted: deleted,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String chatId,
                Value<String?> itemText = const Value.absent(),
                Value<String?> url = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> domain = const Value.absent(),
                Value<String?> metadataJson = const Value.absent(),
                Value<String> searchText = const Value.absent(),
                required String hlc,
                Value<String> fieldHlc = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ItemsCompanion.insert(
                id: id,
                chatId: chatId,
                itemText: itemText,
                url: url,
                title: title,
                description: description,
                domain: domain,
                metadataJson: metadataJson,
                searchText: searchText,
                hlc: hlc,
                fieldHlc: fieldHlc,
                deleted: deleted,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ItemsTable, ItemRow>(table),
                  $$ItemsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                chatId = false,
                attachmentsRefs = false,
                itemTagsRefs = false,
                linkPreviewsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (attachmentsRefs) db.attachments,
                    if (itemTagsRefs) db.itemTags,
                    if (linkPreviewsRefs) db.linkPreviews,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (chatId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.chatId,
                            referencedTable: $$ItemsTableReferences
                                ._chatIdTable(db),
                            referencedColumn: $$ItemsTableReferences
                                ._chatIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (attachmentsRefs)
                        await $_getPrefetchedDataByColumns<
                          ItemRow,
                          $ItemsTable,
                          AttachmentRow,
                          $AttachmentsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ItemsTableReferences
                              ._attachmentsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ItemsTableReferences(
                                db,
                                table,
                                p0,
                              ).attachmentsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'item_id',
                          typedResults: items,
                        ),
                      if (itemTagsRefs)
                        await $_getPrefetchedDataByColumns<
                          ItemRow,
                          $ItemsTable,
                          ItemTagRow,
                          $ItemTagsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ItemsTableReferences
                              ._itemTagsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ItemsTableReferences(
                                db,
                                table,
                                p0,
                              ).itemTagsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'item_id',
                          typedResults: items,
                        ),
                      if (linkPreviewsRefs)
                        await $_getPrefetchedDataByColumns<
                          ItemRow,
                          $ItemsTable,
                          LinkPreviewRow,
                          $LinkPreviewsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ItemsTableReferences
                              ._linkPreviewsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ItemsTableReferences(
                                db,
                                table,
                                p0,
                              ).linkPreviewsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'item_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ItemsTable,
      ItemRow,
      $$ItemsTableFilterComposer,
      $$ItemsTableOrderingComposer,
      $$ItemsTableAnnotationComposer,
      $$ItemsTableCreateCompanionBuilder,
      $$ItemsTableUpdateCompanionBuilder,
      (ItemRow, $$ItemsTableReferences),
      ItemRow,
      PrefetchHooks Function({
        bool chatId,
        bool attachmentsRefs,
        bool itemTagsRefs,
        bool linkPreviewsRefs,
      })
    >;
typedef $$AttachmentsTableCreateCompanionBuilder =
    AttachmentsCompanion Function({
      required String id,
      required String itemId,
      required String kind,
      required String fileName,
      Value<String?> mimeType,
      required int sizeBytes,
      required String blobId,
      Value<int?> width,
      Value<int?> height,
      Value<int?> durationMs,
      required String hlc,
      Value<bool> deleted,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$AttachmentsTableUpdateCompanionBuilder =
    AttachmentsCompanion Function({
      Value<String> id,
      Value<String> itemId,
      Value<String> kind,
      Value<String> fileName,
      Value<String?> mimeType,
      Value<int> sizeBytes,
      Value<String> blobId,
      Value<int?> width,
      Value<int?> height,
      Value<int?> durationMs,
      Value<String> hlc,
      Value<bool> deleted,
      Value<int> createdAt,
      Value<int> rowid,
    });

final class $$AttachmentsTableReferences
    extends BaseReferences<_$AppDatabase, $AttachmentsTable, AttachmentRow> {
  $$AttachmentsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ItemsTable _itemIdTable(_$AppDatabase db) =>
      db.items.createAlias('attachments__item_id__items__id');

  $$ItemsTableProcessedTableManager get itemId {
    final $_column = $_itemColumn<String>('item_id')!;

    final manager = $$ItemsTableTableManager(
      $_db,
      $_db.items,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_itemIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$AttachmentsTableFilterComposer
    extends Composer<_$AppDatabase, $AttachmentsTable> {
  $$AttachmentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get blobId => $composableBuilder(
    column: $table.blobId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ItemsTableFilterComposer get itemId {
    final $$ItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.items,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemsTableFilterComposer(
            $db: $db,
            $table: $db.items,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AttachmentsTableOrderingComposer
    extends Composer<_$AppDatabase, $AttachmentsTable> {
  $$AttachmentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get blobId => $composableBuilder(
    column: $table.blobId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ItemsTableOrderingComposer get itemId {
    final $$ItemsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.items,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemsTableOrderingComposer(
            $db: $db,
            $table: $db.items,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AttachmentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AttachmentsTable> {
  $$AttachmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<String> get blobId =>
      $composableBuilder(column: $table.blobId, builder: (column) => column);

  GeneratedColumn<int> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<int> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get hlc =>
      $composableBuilder(column: $table.hlc, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$ItemsTableAnnotationComposer get itemId {
    final $$ItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.items,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.items,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AttachmentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AttachmentsTable,
          AttachmentRow,
          $$AttachmentsTableFilterComposer,
          $$AttachmentsTableOrderingComposer,
          $$AttachmentsTableAnnotationComposer,
          $$AttachmentsTableCreateCompanionBuilder,
          $$AttachmentsTableUpdateCompanionBuilder,
          (AttachmentRow, $$AttachmentsTableReferences),
          AttachmentRow,
          PrefetchHooks Function({bool itemId})
        > {
  $$AttachmentsTableTableManager(_$AppDatabase db, $AttachmentsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AttachmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AttachmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AttachmentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<String?> mimeType = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<String> blobId = const Value.absent(),
                Value<int?> width = const Value.absent(),
                Value<int?> height = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<String> hlc = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AttachmentsCompanion(
                id: id,
                itemId: itemId,
                kind: kind,
                fileName: fileName,
                mimeType: mimeType,
                sizeBytes: sizeBytes,
                blobId: blobId,
                width: width,
                height: height,
                durationMs: durationMs,
                hlc: hlc,
                deleted: deleted,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String itemId,
                required String kind,
                required String fileName,
                Value<String?> mimeType = const Value.absent(),
                required int sizeBytes,
                required String blobId,
                Value<int?> width = const Value.absent(),
                Value<int?> height = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                required String hlc,
                Value<bool> deleted = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => AttachmentsCompanion.insert(
                id: id,
                itemId: itemId,
                kind: kind,
                fileName: fileName,
                mimeType: mimeType,
                sizeBytes: sizeBytes,
                blobId: blobId,
                width: width,
                height: height,
                durationMs: durationMs,
                hlc: hlc,
                deleted: deleted,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AttachmentsTable, AttachmentRow>(table),
                  $$AttachmentsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({itemId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (itemId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.itemId,
                        referencedTable: $$AttachmentsTableReferences
                            ._itemIdTable(db),
                        referencedColumn: $$AttachmentsTableReferences
                            ._itemIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$AttachmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AttachmentsTable,
      AttachmentRow,
      $$AttachmentsTableFilterComposer,
      $$AttachmentsTableOrderingComposer,
      $$AttachmentsTableAnnotationComposer,
      $$AttachmentsTableCreateCompanionBuilder,
      $$AttachmentsTableUpdateCompanionBuilder,
      (AttachmentRow, $$AttachmentsTableReferences),
      AttachmentRow,
      PrefetchHooks Function({bool itemId})
    >;
typedef $$BlobsTableCreateCompanionBuilder = BlobsCompanion Function({
  required String id,
  required String path,
  required int sizeBytes,
  required String sha256,
  required Uint8List key,
  Value<bool> pinned,
  Value<String?> originDeviceId,
  Value<int> lastAccess,
  required int createdAt,
  Value<int> rowid,
});
typedef $$BlobsTableUpdateCompanionBuilder = BlobsCompanion Function({
  Value<String> id,
  Value<String> path,
  Value<int> sizeBytes,
  Value<String> sha256,
  Value<Uint8List> key,
  Value<bool> pinned,
  Value<String?> originDeviceId,
  Value<int> lastAccess,
  Value<int> createdAt,
  Value<int> rowid,
});

class $$BlobsTableFilterComposer extends Composer<_$AppDatabase, $BlobsTable> {
  $$BlobsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originDeviceId => $composableBuilder(
    column: $table.originDeviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastAccess => $composableBuilder(
    column: $table.lastAccess,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BlobsTableOrderingComposer
    extends Composer<_$AppDatabase, $BlobsTable> {
  $$BlobsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originDeviceId => $composableBuilder(
    column: $table.originDeviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastAccess => $composableBuilder(
    column: $table.lastAccess,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BlobsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BlobsTable> {
  $$BlobsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<Uint8List> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<bool> get pinned =>
      $composableBuilder(column: $table.pinned, builder: (column) => column);

  GeneratedColumn<String> get originDeviceId => $composableBuilder(
    column: $table.originDeviceId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastAccess => $composableBuilder(
    column: $table.lastAccess,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$BlobsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BlobsTable,
          BlobRow,
          $$BlobsTableFilterComposer,
          $$BlobsTableOrderingComposer,
          $$BlobsTableAnnotationComposer,
          $$BlobsTableCreateCompanionBuilder,
          $$BlobsTableUpdateCompanionBuilder,
          (BlobRow, BaseReferences<_$AppDatabase, $BlobsTable, BlobRow>),
          BlobRow,
          PrefetchHooks Function()
        > {
  $$BlobsTableTableManager(_$AppDatabase db, $BlobsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BlobsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BlobsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BlobsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> path = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<String> sha256 = const Value.absent(),
                Value<Uint8List> key = const Value.absent(),
                Value<bool> pinned = const Value.absent(),
                Value<String?> originDeviceId = const Value.absent(),
                Value<int> lastAccess = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BlobsCompanion(
                id: id,
                path: path,
                sizeBytes: sizeBytes,
                sha256: sha256,
                key: key,
                pinned: pinned,
                originDeviceId: originDeviceId,
                lastAccess: lastAccess,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String path,
                required int sizeBytes,
                required String sha256,
                required Uint8List key,
                Value<bool> pinned = const Value.absent(),
                Value<String?> originDeviceId = const Value.absent(),
                Value<int> lastAccess = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => BlobsCompanion.insert(
                id: id,
                path: path,
                sizeBytes: sizeBytes,
                sha256: sha256,
                key: key,
                pinned: pinned,
                originDeviceId: originDeviceId,
                lastAccess: lastAccess,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BlobsTable, BlobRow>(table),
                  BaseReferences<_$AppDatabase, $BlobsTable, BlobRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BlobsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BlobsTable,
      BlobRow,
      $$BlobsTableFilterComposer,
      $$BlobsTableOrderingComposer,
      $$BlobsTableAnnotationComposer,
      $$BlobsTableCreateCompanionBuilder,
      $$BlobsTableUpdateCompanionBuilder,
      (BlobRow, BaseReferences<_$AppDatabase, $BlobsTable, BlobRow>),
      BlobRow,
      PrefetchHooks Function()
    >;
typedef $$BlobMetaTableCreateCompanionBuilder = BlobMetaCompanion Function({
  required String id,
  required String sha256,
  required int sizeBytes,
  required Uint8List key,
  Value<String?> originDeviceId,
  Value<int> rowid,
});
typedef $$BlobMetaTableUpdateCompanionBuilder = BlobMetaCompanion Function({
  Value<String> id,
  Value<String> sha256,
  Value<int> sizeBytes,
  Value<Uint8List> key,
  Value<String?> originDeviceId,
  Value<int> rowid,
});

class $$BlobMetaTableFilterComposer
    extends Composer<_$AppDatabase, $BlobMetaTable> {
  $$BlobMetaTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originDeviceId => $composableBuilder(
    column: $table.originDeviceId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BlobMetaTableOrderingComposer
    extends Composer<_$AppDatabase, $BlobMetaTable> {
  $$BlobMetaTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originDeviceId => $composableBuilder(
    column: $table.originDeviceId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BlobMetaTableAnnotationComposer
    extends Composer<_$AppDatabase, $BlobMetaTable> {
  $$BlobMetaTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<Uint8List> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get originDeviceId => $composableBuilder(
    column: $table.originDeviceId,
    builder: (column) => column,
  );
}

class $$BlobMetaTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BlobMetaTable,
          BlobMetaRow,
          $$BlobMetaTableFilterComposer,
          $$BlobMetaTableOrderingComposer,
          $$BlobMetaTableAnnotationComposer,
          $$BlobMetaTableCreateCompanionBuilder,
          $$BlobMetaTableUpdateCompanionBuilder,
          (
            BlobMetaRow,
            BaseReferences<_$AppDatabase, $BlobMetaTable, BlobMetaRow>,
          ),
          BlobMetaRow,
          PrefetchHooks Function()
        > {
  $$BlobMetaTableTableManager(_$AppDatabase db, $BlobMetaTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BlobMetaTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BlobMetaTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BlobMetaTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sha256 = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<Uint8List> key = const Value.absent(),
                Value<String?> originDeviceId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BlobMetaCompanion(
                id: id,
                sha256: sha256,
                sizeBytes: sizeBytes,
                key: key,
                originDeviceId: originDeviceId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String sha256,
                required int sizeBytes,
                required Uint8List key,
                Value<String?> originDeviceId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BlobMetaCompanion.insert(
                id: id,
                sha256: sha256,
                sizeBytes: sizeBytes,
                key: key,
                originDeviceId: originDeviceId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BlobMetaTable, BlobMetaRow>(table),
                  BaseReferences<_$AppDatabase, $BlobMetaTable, BlobMetaRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BlobMetaTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BlobMetaTable,
      BlobMetaRow,
      $$BlobMetaTableFilterComposer,
      $$BlobMetaTableOrderingComposer,
      $$BlobMetaTableAnnotationComposer,
      $$BlobMetaTableCreateCompanionBuilder,
      $$BlobMetaTableUpdateCompanionBuilder,
      (BlobMetaRow, BaseReferences<_$AppDatabase, $BlobMetaTable, BlobMetaRow>),
      BlobMetaRow,
      PrefetchHooks Function()
    >;
typedef $$ItemTagsTableCreateCompanionBuilder = ItemTagsCompanion Function({
  required String itemId,
  required String tagNormalized,
  required String tagName,
  Value<bool> present,
  required String hlc,
  Value<int> rowid,
});
typedef $$ItemTagsTableUpdateCompanionBuilder = ItemTagsCompanion Function({
  Value<String> itemId,
  Value<String> tagNormalized,
  Value<String> tagName,
  Value<bool> present,
  Value<String> hlc,
  Value<int> rowid,
});

final class $$ItemTagsTableReferences
    extends BaseReferences<_$AppDatabase, $ItemTagsTable, ItemTagRow> {
  $$ItemTagsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ItemsTable _itemIdTable(_$AppDatabase db) =>
      db.items.createAlias('item_tags__item_id__items__id');

  $$ItemsTableProcessedTableManager get itemId {
    final $_column = $_itemColumn<String>('item_id')!;

    final manager = $$ItemsTableTableManager(
      $_db,
      $_db.items,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_itemIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ItemTagsTableFilterComposer
    extends Composer<_$AppDatabase, $ItemTagsTable> {
  $$ItemTagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get tagNormalized => $composableBuilder(
    column: $table.tagNormalized,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tagName => $composableBuilder(
    column: $table.tagName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get present => $composableBuilder(
    column: $table.present,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnFilters(column),
  );

  $$ItemsTableFilterComposer get itemId {
    final $$ItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.items,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemsTableFilterComposer(
            $db: $db,
            $table: $db.items,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ItemTagsTableOrderingComposer
    extends Composer<_$AppDatabase, $ItemTagsTable> {
  $$ItemTagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get tagNormalized => $composableBuilder(
    column: $table.tagNormalized,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tagName => $composableBuilder(
    column: $table.tagName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get present => $composableBuilder(
    column: $table.present,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnOrderings(column),
  );

  $$ItemsTableOrderingComposer get itemId {
    final $$ItemsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.items,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemsTableOrderingComposer(
            $db: $db,
            $table: $db.items,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ItemTagsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ItemTagsTable> {
  $$ItemTagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get tagNormalized => $composableBuilder(
    column: $table.tagNormalized,
    builder: (column) => column,
  );

  GeneratedColumn<String> get tagName =>
      $composableBuilder(column: $table.tagName, builder: (column) => column);

  GeneratedColumn<bool> get present =>
      $composableBuilder(column: $table.present, builder: (column) => column);

  GeneratedColumn<String> get hlc =>
      $composableBuilder(column: $table.hlc, builder: (column) => column);

  $$ItemsTableAnnotationComposer get itemId {
    final $$ItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.items,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.items,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ItemTagsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ItemTagsTable,
          ItemTagRow,
          $$ItemTagsTableFilterComposer,
          $$ItemTagsTableOrderingComposer,
          $$ItemTagsTableAnnotationComposer,
          $$ItemTagsTableCreateCompanionBuilder,
          $$ItemTagsTableUpdateCompanionBuilder,
          (ItemTagRow, $$ItemTagsTableReferences),
          ItemTagRow,
          PrefetchHooks Function({bool itemId})
        > {
  $$ItemTagsTableTableManager(_$AppDatabase db, $ItemTagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ItemTagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ItemTagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ItemTagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> itemId = const Value.absent(),
                Value<String> tagNormalized = const Value.absent(),
                Value<String> tagName = const Value.absent(),
                Value<bool> present = const Value.absent(),
                Value<String> hlc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ItemTagsCompanion(
                itemId: itemId,
                tagNormalized: tagNormalized,
                tagName: tagName,
                present: present,
                hlc: hlc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String itemId,
                required String tagNormalized,
                required String tagName,
                Value<bool> present = const Value.absent(),
                required String hlc,
                Value<int> rowid = const Value.absent(),
              }) => ItemTagsCompanion.insert(
                itemId: itemId,
                tagNormalized: tagNormalized,
                tagName: tagName,
                present: present,
                hlc: hlc,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ItemTagsTable, ItemTagRow>(table),
                  $$ItemTagsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({itemId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (itemId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.itemId,
                        referencedTable: $$ItemTagsTableReferences._itemIdTable(
                          db,
                        ),
                        referencedColumn: $$ItemTagsTableReferences
                            ._itemIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ItemTagsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ItemTagsTable,
      ItemTagRow,
      $$ItemTagsTableFilterComposer,
      $$ItemTagsTableOrderingComposer,
      $$ItemTagsTableAnnotationComposer,
      $$ItemTagsTableCreateCompanionBuilder,
      $$ItemTagsTableUpdateCompanionBuilder,
      (ItemTagRow, $$ItemTagsTableReferences),
      ItemTagRow,
      PrefetchHooks Function({bool itemId})
    >;
typedef $$SpaceConfigsTableCreateCompanionBuilder =
    SpaceConfigsCompanion Function({
      Value<int> id,
      required String spaceId,
      Value<String?> primaryRelayUrl,
      Value<int> descriptorEpoch,
      Value<String?> descriptorJson,
      Value<String?> ownerSignPub,
    });
typedef $$SpaceConfigsTableUpdateCompanionBuilder =
    SpaceConfigsCompanion Function({
      Value<int> id,
      Value<String> spaceId,
      Value<String?> primaryRelayUrl,
      Value<int> descriptorEpoch,
      Value<String?> descriptorJson,
      Value<String?> ownerSignPub,
    });

class $$SpaceConfigsTableFilterComposer
    extends Composer<_$AppDatabase, $SpaceConfigsTable> {
  $$SpaceConfigsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get spaceId => $composableBuilder(
    column: $table.spaceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get primaryRelayUrl => $composableBuilder(
    column: $table.primaryRelayUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get descriptorEpoch => $composableBuilder(
    column: $table.descriptorEpoch,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get descriptorJson => $composableBuilder(
    column: $table.descriptorJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerSignPub => $composableBuilder(
    column: $table.ownerSignPub,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SpaceConfigsTableOrderingComposer
    extends Composer<_$AppDatabase, $SpaceConfigsTable> {
  $$SpaceConfigsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get spaceId => $composableBuilder(
    column: $table.spaceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get primaryRelayUrl => $composableBuilder(
    column: $table.primaryRelayUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get descriptorEpoch => $composableBuilder(
    column: $table.descriptorEpoch,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get descriptorJson => $composableBuilder(
    column: $table.descriptorJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerSignPub => $composableBuilder(
    column: $table.ownerSignPub,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SpaceConfigsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SpaceConfigsTable> {
  $$SpaceConfigsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get spaceId =>
      $composableBuilder(column: $table.spaceId, builder: (column) => column);

  GeneratedColumn<String> get primaryRelayUrl => $composableBuilder(
    column: $table.primaryRelayUrl,
    builder: (column) => column,
  );

  GeneratedColumn<int> get descriptorEpoch => $composableBuilder(
    column: $table.descriptorEpoch,
    builder: (column) => column,
  );

  GeneratedColumn<String> get descriptorJson => $composableBuilder(
    column: $table.descriptorJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ownerSignPub => $composableBuilder(
    column: $table.ownerSignPub,
    builder: (column) => column,
  );
}

class $$SpaceConfigsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SpaceConfigsTable,
          SpaceConfigRow,
          $$SpaceConfigsTableFilterComposer,
          $$SpaceConfigsTableOrderingComposer,
          $$SpaceConfigsTableAnnotationComposer,
          $$SpaceConfigsTableCreateCompanionBuilder,
          $$SpaceConfigsTableUpdateCompanionBuilder,
          (
            SpaceConfigRow,
            BaseReferences<_$AppDatabase, $SpaceConfigsTable, SpaceConfigRow>,
          ),
          SpaceConfigRow,
          PrefetchHooks Function()
        > {
  $$SpaceConfigsTableTableManager(_$AppDatabase db, $SpaceConfigsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SpaceConfigsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SpaceConfigsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SpaceConfigsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> spaceId = const Value.absent(),
                Value<String?> primaryRelayUrl = const Value.absent(),
                Value<int> descriptorEpoch = const Value.absent(),
                Value<String?> descriptorJson = const Value.absent(),
                Value<String?> ownerSignPub = const Value.absent(),
              }) => SpaceConfigsCompanion(
                id: id,
                spaceId: spaceId,
                primaryRelayUrl: primaryRelayUrl,
                descriptorEpoch: descriptorEpoch,
                descriptorJson: descriptorJson,
                ownerSignPub: ownerSignPub,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String spaceId,
                Value<String?> primaryRelayUrl = const Value.absent(),
                Value<int> descriptorEpoch = const Value.absent(),
                Value<String?> descriptorJson = const Value.absent(),
                Value<String?> ownerSignPub = const Value.absent(),
              }) => SpaceConfigsCompanion.insert(
                id: id,
                spaceId: spaceId,
                primaryRelayUrl: primaryRelayUrl,
                descriptorEpoch: descriptorEpoch,
                descriptorJson: descriptorJson,
                ownerSignPub: ownerSignPub,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SpaceConfigsTable, SpaceConfigRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SpaceConfigsTable,
                    SpaceConfigRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SpaceConfigsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SpaceConfigsTable,
      SpaceConfigRow,
      $$SpaceConfigsTableFilterComposer,
      $$SpaceConfigsTableOrderingComposer,
      $$SpaceConfigsTableAnnotationComposer,
      $$SpaceConfigsTableCreateCompanionBuilder,
      $$SpaceConfigsTableUpdateCompanionBuilder,
      (
        SpaceConfigRow,
        BaseReferences<_$AppDatabase, $SpaceConfigsTable, SpaceConfigRow>,
      ),
      SpaceConfigRow,
      PrefetchHooks Function()
    >;
typedef $$RecoveryBundlesTableCreateCompanionBuilder =
    RecoveryBundlesCompanion Function({
      required String spaceId,
      required Uint8List ciphertext,
      Value<int> version,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$RecoveryBundlesTableUpdateCompanionBuilder =
    RecoveryBundlesCompanion Function({
      Value<String> spaceId,
      Value<Uint8List> ciphertext,
      Value<int> version,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$RecoveryBundlesTableFilterComposer
    extends Composer<_$AppDatabase, $RecoveryBundlesTable> {
  $$RecoveryBundlesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get spaceId => $composableBuilder(
    column: $table.spaceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get ciphertext => $composableBuilder(
    column: $table.ciphertext,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecoveryBundlesTableOrderingComposer
    extends Composer<_$AppDatabase, $RecoveryBundlesTable> {
  $$RecoveryBundlesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get spaceId => $composableBuilder(
    column: $table.spaceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get ciphertext => $composableBuilder(
    column: $table.ciphertext,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecoveryBundlesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecoveryBundlesTable> {
  $$RecoveryBundlesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get spaceId =>
      $composableBuilder(column: $table.spaceId, builder: (column) => column);

  GeneratedColumn<Uint8List> get ciphertext => $composableBuilder(
    column: $table.ciphertext,
    builder: (column) => column,
  );

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$RecoveryBundlesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecoveryBundlesTable,
          RecoveryBundleRow,
          $$RecoveryBundlesTableFilterComposer,
          $$RecoveryBundlesTableOrderingComposer,
          $$RecoveryBundlesTableAnnotationComposer,
          $$RecoveryBundlesTableCreateCompanionBuilder,
          $$RecoveryBundlesTableUpdateCompanionBuilder,
          (
            RecoveryBundleRow,
            BaseReferences<
              _$AppDatabase,
              $RecoveryBundlesTable,
              RecoveryBundleRow
            >,
          ),
          RecoveryBundleRow,
          PrefetchHooks Function()
        > {
  $$RecoveryBundlesTableTableManager(
    _$AppDatabase db,
    $RecoveryBundlesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecoveryBundlesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecoveryBundlesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecoveryBundlesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> spaceId = const Value.absent(),
                Value<Uint8List> ciphertext = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecoveryBundlesCompanion(
                spaceId: spaceId,
                ciphertext: ciphertext,
                version: version,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String spaceId,
                required Uint8List ciphertext,
                Value<int> version = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => RecoveryBundlesCompanion.insert(
                spaceId: spaceId,
                ciphertext: ciphertext,
                version: version,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecoveryBundlesTable, RecoveryBundleRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RecoveryBundlesTable,
                    RecoveryBundleRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecoveryBundlesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecoveryBundlesTable,
      RecoveryBundleRow,
      $$RecoveryBundlesTableFilterComposer,
      $$RecoveryBundlesTableOrderingComposer,
      $$RecoveryBundlesTableAnnotationComposer,
      $$RecoveryBundlesTableCreateCompanionBuilder,
      $$RecoveryBundlesTableUpdateCompanionBuilder,
      (
        RecoveryBundleRow,
        BaseReferences<_$AppDatabase, $RecoveryBundlesTable, RecoveryBundleRow>,
      ),
      RecoveryBundleRow,
      PrefetchHooks Function()
    >;
typedef $$KeyEnvelopesTableCreateCompanionBuilder =
    KeyEnvelopesCompanion Function({
      required String spaceId,
      required int epoch,
      required String deviceId,
      required Uint8List envelope,
      Value<int> rowid,
    });
typedef $$KeyEnvelopesTableUpdateCompanionBuilder =
    KeyEnvelopesCompanion Function({
      Value<String> spaceId,
      Value<int> epoch,
      Value<String> deviceId,
      Value<Uint8List> envelope,
      Value<int> rowid,
    });

class $$KeyEnvelopesTableFilterComposer
    extends Composer<_$AppDatabase, $KeyEnvelopesTable> {
  $$KeyEnvelopesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get spaceId => $composableBuilder(
    column: $table.spaceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get epoch => $composableBuilder(
    column: $table.epoch,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get envelope => $composableBuilder(
    column: $table.envelope,
    builder: (column) => ColumnFilters(column),
  );
}

class $$KeyEnvelopesTableOrderingComposer
    extends Composer<_$AppDatabase, $KeyEnvelopesTable> {
  $$KeyEnvelopesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get spaceId => $composableBuilder(
    column: $table.spaceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get epoch => $composableBuilder(
    column: $table.epoch,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get envelope => $composableBuilder(
    column: $table.envelope,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$KeyEnvelopesTableAnnotationComposer
    extends Composer<_$AppDatabase, $KeyEnvelopesTable> {
  $$KeyEnvelopesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get spaceId =>
      $composableBuilder(column: $table.spaceId, builder: (column) => column);

  GeneratedColumn<int> get epoch =>
      $composableBuilder(column: $table.epoch, builder: (column) => column);

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<Uint8List> get envelope =>
      $composableBuilder(column: $table.envelope, builder: (column) => column);
}

class $$KeyEnvelopesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $KeyEnvelopesTable,
          KeyEnvelopeRow,
          $$KeyEnvelopesTableFilterComposer,
          $$KeyEnvelopesTableOrderingComposer,
          $$KeyEnvelopesTableAnnotationComposer,
          $$KeyEnvelopesTableCreateCompanionBuilder,
          $$KeyEnvelopesTableUpdateCompanionBuilder,
          (
            KeyEnvelopeRow,
            BaseReferences<_$AppDatabase, $KeyEnvelopesTable, KeyEnvelopeRow>,
          ),
          KeyEnvelopeRow,
          PrefetchHooks Function()
        > {
  $$KeyEnvelopesTableTableManager(_$AppDatabase db, $KeyEnvelopesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KeyEnvelopesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KeyEnvelopesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KeyEnvelopesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> spaceId = const Value.absent(),
                Value<int> epoch = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<Uint8List> envelope = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => KeyEnvelopesCompanion(
                spaceId: spaceId,
                epoch: epoch,
                deviceId: deviceId,
                envelope: envelope,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String spaceId,
                required int epoch,
                required String deviceId,
                required Uint8List envelope,
                Value<int> rowid = const Value.absent(),
              }) => KeyEnvelopesCompanion.insert(
                spaceId: spaceId,
                epoch: epoch,
                deviceId: deviceId,
                envelope: envelope,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$KeyEnvelopesTable, KeyEnvelopeRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $KeyEnvelopesTable,
                    KeyEnvelopeRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$KeyEnvelopesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $KeyEnvelopesTable,
      KeyEnvelopeRow,
      $$KeyEnvelopesTableFilterComposer,
      $$KeyEnvelopesTableOrderingComposer,
      $$KeyEnvelopesTableAnnotationComposer,
      $$KeyEnvelopesTableCreateCompanionBuilder,
      $$KeyEnvelopesTableUpdateCompanionBuilder,
      (
        KeyEnvelopeRow,
        BaseReferences<_$AppDatabase, $KeyEnvelopesTable, KeyEnvelopeRow>,
      ),
      KeyEnvelopeRow,
      PrefetchHooks Function()
    >;
typedef $$RelayCursorsTableCreateCompanionBuilder =
    RelayCursorsCompanion Function({
      required String relayUrl,
      Value<int> lastPulledSeq,
      Value<int> lastAckSeq,
      Value<String?> stateHash,
      Value<int> epoch,
      Value<int?> lastSeen,
      Value<int> rowid,
    });
typedef $$RelayCursorsTableUpdateCompanionBuilder =
    RelayCursorsCompanion Function({
      Value<String> relayUrl,
      Value<int> lastPulledSeq,
      Value<int> lastAckSeq,
      Value<String?> stateHash,
      Value<int> epoch,
      Value<int?> lastSeen,
      Value<int> rowid,
    });

class $$RelayCursorsTableFilterComposer
    extends Composer<_$AppDatabase, $RelayCursorsTable> {
  $$RelayCursorsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get relayUrl => $composableBuilder(
    column: $table.relayUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastPulledSeq => $composableBuilder(
    column: $table.lastPulledSeq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastAckSeq => $composableBuilder(
    column: $table.lastAckSeq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stateHash => $composableBuilder(
    column: $table.stateHash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get epoch => $composableBuilder(
    column: $table.epoch,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastSeen => $composableBuilder(
    column: $table.lastSeen,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RelayCursorsTableOrderingComposer
    extends Composer<_$AppDatabase, $RelayCursorsTable> {
  $$RelayCursorsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get relayUrl => $composableBuilder(
    column: $table.relayUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastPulledSeq => $composableBuilder(
    column: $table.lastPulledSeq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastAckSeq => $composableBuilder(
    column: $table.lastAckSeq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stateHash => $composableBuilder(
    column: $table.stateHash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get epoch => $composableBuilder(
    column: $table.epoch,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSeen => $composableBuilder(
    column: $table.lastSeen,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RelayCursorsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RelayCursorsTable> {
  $$RelayCursorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get relayUrl =>
      $composableBuilder(column: $table.relayUrl, builder: (column) => column);

  GeneratedColumn<int> get lastPulledSeq => $composableBuilder(
    column: $table.lastPulledSeq,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastAckSeq => $composableBuilder(
    column: $table.lastAckSeq,
    builder: (column) => column,
  );

  GeneratedColumn<String> get stateHash =>
      $composableBuilder(column: $table.stateHash, builder: (column) => column);

  GeneratedColumn<int> get epoch =>
      $composableBuilder(column: $table.epoch, builder: (column) => column);

  GeneratedColumn<int> get lastSeen =>
      $composableBuilder(column: $table.lastSeen, builder: (column) => column);
}

class $$RelayCursorsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RelayCursorsTable,
          RelayCursorRow,
          $$RelayCursorsTableFilterComposer,
          $$RelayCursorsTableOrderingComposer,
          $$RelayCursorsTableAnnotationComposer,
          $$RelayCursorsTableCreateCompanionBuilder,
          $$RelayCursorsTableUpdateCompanionBuilder,
          (
            RelayCursorRow,
            BaseReferences<_$AppDatabase, $RelayCursorsTable, RelayCursorRow>,
          ),
          RelayCursorRow,
          PrefetchHooks Function()
        > {
  $$RelayCursorsTableTableManager(_$AppDatabase db, $RelayCursorsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RelayCursorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RelayCursorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RelayCursorsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> relayUrl = const Value.absent(),
                Value<int> lastPulledSeq = const Value.absent(),
                Value<int> lastAckSeq = const Value.absent(),
                Value<String?> stateHash = const Value.absent(),
                Value<int> epoch = const Value.absent(),
                Value<int?> lastSeen = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RelayCursorsCompanion(
                relayUrl: relayUrl,
                lastPulledSeq: lastPulledSeq,
                lastAckSeq: lastAckSeq,
                stateHash: stateHash,
                epoch: epoch,
                lastSeen: lastSeen,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String relayUrl,
                Value<int> lastPulledSeq = const Value.absent(),
                Value<int> lastAckSeq = const Value.absent(),
                Value<String?> stateHash = const Value.absent(),
                Value<int> epoch = const Value.absent(),
                Value<int?> lastSeen = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RelayCursorsCompanion.insert(
                relayUrl: relayUrl,
                lastPulledSeq: lastPulledSeq,
                lastAckSeq: lastAckSeq,
                stateHash: stateHash,
                epoch: epoch,
                lastSeen: lastSeen,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RelayCursorsTable, RelayCursorRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RelayCursorsTable,
                    RelayCursorRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RelayCursorsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RelayCursorsTable,
      RelayCursorRow,
      $$RelayCursorsTableFilterComposer,
      $$RelayCursorsTableOrderingComposer,
      $$RelayCursorsTableAnnotationComposer,
      $$RelayCursorsTableCreateCompanionBuilder,
      $$RelayCursorsTableUpdateCompanionBuilder,
      (
        RelayCursorRow,
        BaseReferences<_$AppDatabase, $RelayCursorsTable, RelayCursorRow>,
      ),
      RelayCursorRow,
      PrefetchHooks Function()
    >;
typedef $$DevicesCacheTableCreateCompanionBuilder =
    DevicesCacheCompanion Function({
      required String deviceId,
      Value<String?> name,
      Value<String?> platform,
      Value<String?> signPub,
      Value<String?> wrapPub,
      Value<String?> cert,
      Value<int?> lastSeen,
      Value<bool> revoked,
      Value<int> rowid,
    });
typedef $$DevicesCacheTableUpdateCompanionBuilder =
    DevicesCacheCompanion Function({
      Value<String> deviceId,
      Value<String?> name,
      Value<String?> platform,
      Value<String?> signPub,
      Value<String?> wrapPub,
      Value<String?> cert,
      Value<int?> lastSeen,
      Value<bool> revoked,
      Value<int> rowid,
    });

class $$DevicesCacheTableFilterComposer
    extends Composer<_$AppDatabase, $DevicesCacheTable> {
  $$DevicesCacheTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get platform => $composableBuilder(
    column: $table.platform,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get signPub => $composableBuilder(
    column: $table.signPub,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get wrapPub => $composableBuilder(
    column: $table.wrapPub,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cert => $composableBuilder(
    column: $table.cert,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastSeen => $composableBuilder(
    column: $table.lastSeen,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get revoked => $composableBuilder(
    column: $table.revoked,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DevicesCacheTableOrderingComposer
    extends Composer<_$AppDatabase, $DevicesCacheTable> {
  $$DevicesCacheTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get platform => $composableBuilder(
    column: $table.platform,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get signPub => $composableBuilder(
    column: $table.signPub,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get wrapPub => $composableBuilder(
    column: $table.wrapPub,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cert => $composableBuilder(
    column: $table.cert,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSeen => $composableBuilder(
    column: $table.lastSeen,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get revoked => $composableBuilder(
    column: $table.revoked,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DevicesCacheTableAnnotationComposer
    extends Composer<_$AppDatabase, $DevicesCacheTable> {
  $$DevicesCacheTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get platform =>
      $composableBuilder(column: $table.platform, builder: (column) => column);

  GeneratedColumn<String> get signPub =>
      $composableBuilder(column: $table.signPub, builder: (column) => column);

  GeneratedColumn<String> get wrapPub =>
      $composableBuilder(column: $table.wrapPub, builder: (column) => column);

  GeneratedColumn<String> get cert =>
      $composableBuilder(column: $table.cert, builder: (column) => column);

  GeneratedColumn<int> get lastSeen =>
      $composableBuilder(column: $table.lastSeen, builder: (column) => column);

  GeneratedColumn<bool> get revoked =>
      $composableBuilder(column: $table.revoked, builder: (column) => column);
}

class $$DevicesCacheTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DevicesCacheTable,
          DeviceCacheRow,
          $$DevicesCacheTableFilterComposer,
          $$DevicesCacheTableOrderingComposer,
          $$DevicesCacheTableAnnotationComposer,
          $$DevicesCacheTableCreateCompanionBuilder,
          $$DevicesCacheTableUpdateCompanionBuilder,
          (
            DeviceCacheRow,
            BaseReferences<_$AppDatabase, $DevicesCacheTable, DeviceCacheRow>,
          ),
          DeviceCacheRow,
          PrefetchHooks Function()
        > {
  $$DevicesCacheTableTableManager(_$AppDatabase db, $DevicesCacheTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DevicesCacheTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DevicesCacheTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DevicesCacheTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> deviceId = const Value.absent(),
                Value<String?> name = const Value.absent(),
                Value<String?> platform = const Value.absent(),
                Value<String?> signPub = const Value.absent(),
                Value<String?> wrapPub = const Value.absent(),
                Value<String?> cert = const Value.absent(),
                Value<int?> lastSeen = const Value.absent(),
                Value<bool> revoked = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DevicesCacheCompanion(
                deviceId: deviceId,
                name: name,
                platform: platform,
                signPub: signPub,
                wrapPub: wrapPub,
                cert: cert,
                lastSeen: lastSeen,
                revoked: revoked,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String deviceId,
                Value<String?> name = const Value.absent(),
                Value<String?> platform = const Value.absent(),
                Value<String?> signPub = const Value.absent(),
                Value<String?> wrapPub = const Value.absent(),
                Value<String?> cert = const Value.absent(),
                Value<int?> lastSeen = const Value.absent(),
                Value<bool> revoked = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DevicesCacheCompanion.insert(
                deviceId: deviceId,
                name: name,
                platform: platform,
                signPub: signPub,
                wrapPub: wrapPub,
                cert: cert,
                lastSeen: lastSeen,
                revoked: revoked,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DevicesCacheTable, DeviceCacheRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DevicesCacheTable,
                    DeviceCacheRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DevicesCacheTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DevicesCacheTable,
      DeviceCacheRow,
      $$DevicesCacheTableFilterComposer,
      $$DevicesCacheTableOrderingComposer,
      $$DevicesCacheTableAnnotationComposer,
      $$DevicesCacheTableCreateCompanionBuilder,
      $$DevicesCacheTableUpdateCompanionBuilder,
      (
        DeviceCacheRow,
        BaseReferences<_$AppDatabase, $DevicesCacheTable, DeviceCacheRow>,
      ),
      DeviceCacheRow,
      PrefetchHooks Function()
    >;
typedef $$SyncDirtyTableCreateCompanionBuilder = SyncDirtyCompanion Function({
  required String entityType,
  required String entityId,
  Value<int> rowid,
});
typedef $$SyncDirtyTableUpdateCompanionBuilder = SyncDirtyCompanion Function({
  Value<String> entityType,
  Value<String> entityId,
  Value<int> rowid,
});

class $$SyncDirtyTableFilterComposer
    extends Composer<_$AppDatabase, $SyncDirtyTable> {
  $$SyncDirtyTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncDirtyTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncDirtyTable> {
  $$SyncDirtyTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncDirtyTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncDirtyTable> {
  $$SyncDirtyTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);
}

class $$SyncDirtyTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncDirtyTable,
          SyncDirtyData,
          $$SyncDirtyTableFilterComposer,
          $$SyncDirtyTableOrderingComposer,
          $$SyncDirtyTableAnnotationComposer,
          $$SyncDirtyTableCreateCompanionBuilder,
          $$SyncDirtyTableUpdateCompanionBuilder,
          (
            SyncDirtyData,
            BaseReferences<_$AppDatabase, $SyncDirtyTable, SyncDirtyData>,
          ),
          SyncDirtyData,
          PrefetchHooks Function()
        > {
  $$SyncDirtyTableTableManager(_$AppDatabase db, $SyncDirtyTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncDirtyTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncDirtyTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncDirtyTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> entityType = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncDirtyCompanion(
                entityType: entityType,
                entityId: entityId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String entityType,
                required String entityId,
                Value<int> rowid = const Value.absent(),
              }) => SyncDirtyCompanion.insert(
                entityType: entityType,
                entityId: entityId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncDirtyTable, SyncDirtyData>(table),
                  BaseReferences<_$AppDatabase, $SyncDirtyTable, SyncDirtyData>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncDirtyTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncDirtyTable,
      SyncDirtyData,
      $$SyncDirtyTableFilterComposer,
      $$SyncDirtyTableOrderingComposer,
      $$SyncDirtyTableAnnotationComposer,
      $$SyncDirtyTableCreateCompanionBuilder,
      $$SyncDirtyTableUpdateCompanionBuilder,
      (
        SyncDirtyData,
        BaseReferences<_$AppDatabase, $SyncDirtyTable, SyncDirtyData>,
      ),
      SyncDirtyData,
      PrefetchHooks Function()
    >;
typedef $$AppSettingRowsTableCreateCompanionBuilder =
    AppSettingRowsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppSettingRowsTableUpdateCompanionBuilder =
    AppSettingRowsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppSettingRowsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingRowsTable> {
  $$AppSettingRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingRowsTable> {
  $$AppSettingRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingRowsTable> {
  $$AppSettingRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppSettingRowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingRowsTable,
          AppSettingRow,
          $$AppSettingRowsTableFilterComposer,
          $$AppSettingRowsTableOrderingComposer,
          $$AppSettingRowsTableAnnotationComposer,
          $$AppSettingRowsTableCreateCompanionBuilder,
          $$AppSettingRowsTableUpdateCompanionBuilder,
          (
            AppSettingRow,
            BaseReferences<_$AppDatabase, $AppSettingRowsTable, AppSettingRow>,
          ),
          AppSettingRow,
          PrefetchHooks Function()
        > {
  $$AppSettingRowsTableTableManager(
    _$AppDatabase db,
    $AppSettingRowsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => AppSettingRowsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingRowsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingRowsTable, AppSettingRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AppSettingRowsTable,
                    AppSettingRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingRowsTable,
      AppSettingRow,
      $$AppSettingRowsTableFilterComposer,
      $$AppSettingRowsTableOrderingComposer,
      $$AppSettingRowsTableAnnotationComposer,
      $$AppSettingRowsTableCreateCompanionBuilder,
      $$AppSettingRowsTableUpdateCompanionBuilder,
      (
        AppSettingRow,
        BaseReferences<_$AppDatabase, $AppSettingRowsTable, AppSettingRow>,
      ),
      AppSettingRow,
      PrefetchHooks Function()
    >;
typedef $$LinkPreviewsTableCreateCompanionBuilder =
    LinkPreviewsCompanion Function({
      required String itemId,
      Value<Uint8List?> image,
      Value<String?> mimeType,
      required int fetchedAt,
      Value<int> rowid,
    });
typedef $$LinkPreviewsTableUpdateCompanionBuilder =
    LinkPreviewsCompanion Function({
      Value<String> itemId,
      Value<Uint8List?> image,
      Value<String?> mimeType,
      Value<int> fetchedAt,
      Value<int> rowid,
    });

final class $$LinkPreviewsTableReferences
    extends BaseReferences<_$AppDatabase, $LinkPreviewsTable, LinkPreviewRow> {
  $$LinkPreviewsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ItemsTable _itemIdTable(_$AppDatabase db) =>
      db.items.createAlias('link_previews__item_id__items__id');

  $$ItemsTableProcessedTableManager get itemId {
    final $_column = $_itemColumn<String>('item_id')!;

    final manager = $$ItemsTableTableManager(
      $_db,
      $_db.items,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_itemIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$LinkPreviewsTableFilterComposer
    extends Composer<_$AppDatabase, $LinkPreviewsTable> {
  $$LinkPreviewsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<Uint8List> get image => $composableBuilder(
    column: $table.image,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ItemsTableFilterComposer get itemId {
    final $$ItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.items,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemsTableFilterComposer(
            $db: $db,
            $table: $db.items,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LinkPreviewsTableOrderingComposer
    extends Composer<_$AppDatabase, $LinkPreviewsTable> {
  $$LinkPreviewsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<Uint8List> get image => $composableBuilder(
    column: $table.image,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ItemsTableOrderingComposer get itemId {
    final $$ItemsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.items,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemsTableOrderingComposer(
            $db: $db,
            $table: $db.items,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LinkPreviewsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LinkPreviewsTable> {
  $$LinkPreviewsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<Uint8List> get image =>
      $composableBuilder(column: $table.image, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);

  $$ItemsTableAnnotationComposer get itemId {
    final $$ItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.items,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.items,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LinkPreviewsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LinkPreviewsTable,
          LinkPreviewRow,
          $$LinkPreviewsTableFilterComposer,
          $$LinkPreviewsTableOrderingComposer,
          $$LinkPreviewsTableAnnotationComposer,
          $$LinkPreviewsTableCreateCompanionBuilder,
          $$LinkPreviewsTableUpdateCompanionBuilder,
          (LinkPreviewRow, $$LinkPreviewsTableReferences),
          LinkPreviewRow,
          PrefetchHooks Function({bool itemId})
        > {
  $$LinkPreviewsTableTableManager(_$AppDatabase db, $LinkPreviewsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LinkPreviewsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LinkPreviewsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LinkPreviewsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> itemId = const Value.absent(),
                Value<Uint8List?> image = const Value.absent(),
                Value<String?> mimeType = const Value.absent(),
                Value<int> fetchedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LinkPreviewsCompanion(
                itemId: itemId,
                image: image,
                mimeType: mimeType,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String itemId,
                Value<Uint8List?> image = const Value.absent(),
                Value<String?> mimeType = const Value.absent(),
                required int fetchedAt,
                Value<int> rowid = const Value.absent(),
              }) => LinkPreviewsCompanion.insert(
                itemId: itemId,
                image: image,
                mimeType: mimeType,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LinkPreviewsTable, LinkPreviewRow>(table),
                  $$LinkPreviewsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({itemId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (itemId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.itemId,
                        referencedTable: $$LinkPreviewsTableReferences
                            ._itemIdTable(db),
                        referencedColumn: $$LinkPreviewsTableReferences
                            ._itemIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$LinkPreviewsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LinkPreviewsTable,
      LinkPreviewRow,
      $$LinkPreviewsTableFilterComposer,
      $$LinkPreviewsTableOrderingComposer,
      $$LinkPreviewsTableAnnotationComposer,
      $$LinkPreviewsTableCreateCompanionBuilder,
      $$LinkPreviewsTableUpdateCompanionBuilder,
      (LinkPreviewRow, $$LinkPreviewsTableReferences),
      LinkPreviewRow,
      PrefetchHooks Function({bool itemId})
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ChatsTableTableManager get chats =>
      $$ChatsTableTableManager(_db, _db.chats);
  $$ItemsTableTableManager get items =>
      $$ItemsTableTableManager(_db, _db.items);
  $$AttachmentsTableTableManager get attachments =>
      $$AttachmentsTableTableManager(_db, _db.attachments);
  $$BlobsTableTableManager get blobs =>
      $$BlobsTableTableManager(_db, _db.blobs);
  $$BlobMetaTableTableManager get blobMeta =>
      $$BlobMetaTableTableManager(_db, _db.blobMeta);
  $$ItemTagsTableTableManager get itemTags =>
      $$ItemTagsTableTableManager(_db, _db.itemTags);
  $$SpaceConfigsTableTableManager get spaceConfigs =>
      $$SpaceConfigsTableTableManager(_db, _db.spaceConfigs);
  $$RecoveryBundlesTableTableManager get recoveryBundles =>
      $$RecoveryBundlesTableTableManager(_db, _db.recoveryBundles);
  $$KeyEnvelopesTableTableManager get keyEnvelopes =>
      $$KeyEnvelopesTableTableManager(_db, _db.keyEnvelopes);
  $$RelayCursorsTableTableManager get relayCursors =>
      $$RelayCursorsTableTableManager(_db, _db.relayCursors);
  $$DevicesCacheTableTableManager get devicesCache =>
      $$DevicesCacheTableTableManager(_db, _db.devicesCache);
  $$SyncDirtyTableTableManager get syncDirty =>
      $$SyncDirtyTableTableManager(_db, _db.syncDirty);
  $$AppSettingRowsTableTableManager get appSettingRows =>
      $$AppSettingRowsTableTableManager(_db, _db.appSettingRows);
  $$LinkPreviewsTableTableManager get linkPreviews =>
      $$LinkPreviewsTableTableManager(_db, _db.linkPreviews);
}
