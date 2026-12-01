import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/item.dart';

class PickedAttachment {
  const PickedAttachment({
    required this.fileName,
    required this.sizeBytes,
    required this.kind,
  });

  final String fileName;
  final int sizeBytes;
  final AttachmentKind kind;
}

abstract class AttachmentPicker {
  Future<List<PickedAttachment>> pickFiles();
}

class FilePickerAttachmentPicker implements AttachmentPicker {
  @override
  Future<List<PickedAttachment>> pickFiles() async {
    final files = await FilePicker.pickFiles();
    final picked = <PickedAttachment>[];
    for (final file in files) {
      picked.add(
        PickedAttachment(
          fileName: file.name,
          sizeBytes: await file.length() ?? 0,
          kind: attachmentKindForName(file.name),
        ),
      );
    }
    return picked;
  }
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

final attachmentPickerProvider = Provider<AttachmentPicker>(
  (ref) => FilePickerAttachmentPicker(),
);
