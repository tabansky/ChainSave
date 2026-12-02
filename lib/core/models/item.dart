import 'dart:typed_data';

enum AttachmentKind { image, video, audio, file }

class Attachment {
  const Attachment({
    required this.id,
    required this.blobId,
    required this.fileName,
    required this.kind,
    required this.sizeBytes,
    this.mimeType,
  });

  final String id;
  final String blobId;
  final String fileName;
  final AttachmentKind kind;
  final int sizeBytes;
  final String? mimeType;
}

AttachmentKind attachmentKindForName(String fileName) {
  final dot = fileName.lastIndexOf('.');
  final extension = dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase();
  return switch (extension) {
    'png' ||
    'jpg' ||
    'jpeg' ||
    'gif' ||
    'webp' ||
    'bmp' ||
    'heic' => AttachmentKind.image,
    'mp4' || 'mov' || 'mkv' || 'webm' || 'avi' => AttachmentKind.video,
    'mp3' || 'wav' || 'ogg' || 'flac' || 'm4a' => AttachmentKind.audio,
    _ => AttachmentKind.file,
  };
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
    this.imageBytes,
    this.imageMimeType,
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

  /// Cached Open Graph thumbnail, decoded from `link_previews`.
  final Uint8List? imageBytes;
  final String? imageMimeType;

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
