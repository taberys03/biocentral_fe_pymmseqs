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

/// Words shown in upper case in config labels and values (display only, the keys and values stay unchanged)
const Set<String> _configAcronyms = {'fnn', 'cnn', 'gp', 'sgd', 'pca', 'umap', 'l1', 'id'};

String _configWord(String word, {required bool first}) {
  final String lower = word.toLowerCase();
  if (_configAcronyms.contains(lower)) {
    return word.toUpperCase();
  }
  if (first && word.isNotEmpty) {
    return '${word[0].toUpperCase()}${word.substring(1)}';
  }
  return word;
}

/// Readable label of a config key, e.g. 'learning_rate' -> 'Learning rate', 'model_choice' -> 'Model choice'
String configKeyLabel(String key) {
  final List<String> words = key.split('_').where((word) => word.isNotEmpty).toList();
  if (words.isEmpty) {
    return key;
  }
  return [
    for (int i = 0; i < words.length; i++) _configWord(words[i].toLowerCase(), first: i == 0),
  ].join(' ');
}

/// Readable label of a config value. Names with their own capitalization stay as they are ('DeeperFNN', 'LogReg');
/// snake case is spelled out ('cross_entropy_loss' -> 'Cross entropy loss'), acronyms are upper case ('sgd' -> 'SGD')
String configValueLabel(dynamic value) {
  final String text = value.toString();
  if (text.contains('_')) {
    return configKeyLabel(text);
  }
  if (text != text.toLowerCase()) {
    return text;
  }
  return _configWord(text, first: true);
}
