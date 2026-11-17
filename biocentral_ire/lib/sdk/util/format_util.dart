/// User-facing name of a command from its type name, e.g. 'ClusterProteinsCommand' -> 'Cluster proteins'.
/// Acronyms stay upper case ('ALIterationCommand' -> 'AL iteration').
String commandDisplayName(String commandTypeName) {
  final String name = commandTypeName.endsWith('Command')
      ? commandTypeName.substring(0, commandTypeName.length - 'Command'.length)
      : commandTypeName;
  final List<String> words = RegExp(r'[A-Z]+(?![a-z])|[A-Z]?[a-z]+|\d+')
      .allMatches(name)
      .map((match) => match.group(0)!)
      .toList();
  if (words.isEmpty) {
    return commandTypeName;
  }
  return [
    words.first,
    ...words.skip(1).map((word) => word == word.toUpperCase() ? word : word.toLowerCase()),
  ].join(' ');
}

String bytesAsFormatString(int bytes) {
  const suffixes = ['B', 'KB', 'MB', 'GB', 'TB'];
  final int unit = 1000;
  double size = bytes.toDouble();

  for (int i = 0; i < suffixes.length - 1; i++) {
    if (size < unit) {
      return '${size.toStringAsFixed(1)} ${suffixes[i]}';
    }
    size /= unit;
  }

  return '${size.toStringAsFixed(1)} ${suffixes.last}';
}
