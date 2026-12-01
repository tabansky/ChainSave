String buildSearchText({
  String? text,
  String? url,
  String? title,
  String? description,
  String? domain,
  List<String> tags = const [],
  List<String> fileNames = const [],
}) =>
    [
      text,
      url,
      title,
      description,
      domain,
      ...tags,
      ...fileNames,
    ].whereType<String>().join(' ').toLowerCase();
