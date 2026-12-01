enum AttachmentKind { image, video, audio, file }

class Attachment {
  const Attachment({
    required this.id,
    required this.fileName,
    required this.kind,
    required this.sizeBytes,
  });

  final String id;
  final String fileName;
  final AttachmentKind kind;
  final int sizeBytes;
}

/// A saved record. An item may hold text, a URL, attachments, or any mix of them.
class Item {
  const Item({
    required this.id,
    required this.chatId,
    required this.createdAt,
    this.text,
    this.url,
    this.title,
    this.description,
    this.domain,
    this.tags = const [],
    this.attachments = const [],
  });

  final String id;
  final String chatId;
  final DateTime createdAt;
  final String? text;
  final String? url;
  final String? title;
  final String? description;
  final String? domain;
  final List<String> tags;
  final List<Attachment> attachments;

  /// Denormalized text used for in-chat search, mirroring `items.search_text`.
  String get searchText => [
    text,
    url,
    title,
    description,
    domain,
    ...tags,
    ...attachments.map((a) => a.fileName),
  ].whereType<String>().join(' ').toLowerCase();
}
