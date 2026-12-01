import 'package:uuid/uuid.dart';

class Ids {
  Ids([Uuid? uuid]) : _uuid = uuid ?? const Uuid();
  final Uuid _uuid;

  String newId() => _uuid.v7();
  String savedChatId(String spaceId) => _uuid.v5(spaceId, 'saved');
}
