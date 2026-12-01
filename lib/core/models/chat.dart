class Chat {
  const Chat({required this.id, required this.name, this.isSaved = false});

  final String id;
  final String name;

  /// The system inbox chat. It is always first and cannot be renamed or deleted.
  final bool isSaved;
}
