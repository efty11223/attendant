Set<String> findDuplicateStudentIds(Iterable<String> studentIds) {
  final seen = <String>{};
  final duplicates = <String>{};

  for (final rawId in studentIds) {
    final id = rawId.trim();
    if (id.isNotEmpty && !seen.add(id)) {
      duplicates.add(id);
    }
  }

  return duplicates;
}
