String normalizeTag(String input) =>
    input.trim().replaceFirst(RegExp(r'^#+'), '').trim().toLowerCase();

List<String> parseTags(String input) {
  final seen = <String>{};
  final tags = <String>[];
  for (final token in input.split(RegExp(r'[\s,]+'))) {
    final tag = normalizeTag(token);
    if (tag.isEmpty || !seen.add(tag)) continue;
    tags.add(tag);
  }
  return tags;
}
