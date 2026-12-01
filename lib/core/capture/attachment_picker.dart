import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/item.dart';

class PickedAttachment {
  const PickedAttachment({
    required this.fileName,
    required this.path,
    required this.sizeBytes,
    required this.kind,
    this.mimeType,
  });

  final String fileName;
  final String path;
  final int sizeBytes;
  final AttachmentKind kind;
  final String? mimeType;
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
      final path = file.path;
      if (path == null) continue;
      picked.add(
        PickedAttachment(
          fileName: file.name,
          path: path,
          sizeBytes: await file.length() ?? 0,
          kind: attachmentKindForName(file.name),
        ),
      );
    }
    return picked;
  }
}

final attachmentPickerProvider = Provider<AttachmentPicker>(
  (ref) => FilePickerAttachmentPicker(),
);
