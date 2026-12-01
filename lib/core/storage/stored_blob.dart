import 'dart:typed_data';

class StoredBlob {
  const StoredBlob({
    required this.id,
    required this.fileName,
    required this.path,
    required this.sizeBytes,
    required this.sha256,
    required this.key,
  });

  final String id;
  final String fileName;
  final String path;
  final int sizeBytes;
  final String sha256;
  final Uint8List key;
}

class BlobCorruptedException implements Exception {
  BlobCorruptedException(this.blobId);
  final String blobId;
  @override
  String toString() => 'Blob $blobId failed integrity verification';
}

class BlobMissingException implements Exception {
  BlobMissingException(this.blobId);
  final String blobId;
  @override
  String toString() => 'Blob $blobId is missing from local storage';
}
