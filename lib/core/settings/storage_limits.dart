class StorageLimits {
  const StorageLimits({
    this.maxFileBytes = 500 * 1024 * 1024,
    this.maxStorageBytes = 10 * 1024 * 1024 * 1024,
  });

  final int maxFileBytes;
  final int maxStorageBytes;
}

class BlobTooLargeException implements Exception {
  BlobTooLargeException(this.sizeBytes, this.maxBytes);
  final int sizeBytes;
  final int maxBytes;
  @override
  String toString() => 'File is $sizeBytes bytes; limit is $maxBytes';
}

class StorageLimitException implements Exception {
  StorageLimitException(this.usedBytes, this.incomingBytes, this.maxBytes);
  final int usedBytes;
  final int incomingBytes;
  final int maxBytes;
  @override
  String toString() =>
      'Storage would be ${usedBytes + incomingBytes} bytes; limit is $maxBytes';
}
