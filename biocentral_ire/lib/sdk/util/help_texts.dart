import 'package:intl/intl.dart' show NumberFormat;

/// Explanation behind a "?" icon: a short paragraph and an optional analogy (shown in italics below it)
class HelpText {
  final String text;
  final String? analogy;

  const HelpText(this.text, {this.analogy});
}

/// All "?" tooltip texts in one place, so they can be reviewed together (texts from the glossary draft)
abstract final class HelpTexts {
  // *** SPLIT DATA · STEP 1 (GROUP) ***

  static const HelpText grouping = HelpText(
    'Similar proteins often behave alike, so a model that learned from one already knows the answer for its '
    'relatives. Biocentral puts them into groups and keeps each group together in one set, so the test stays '
    'honest. One protein per group stands in for the rest (its representative). In the next step the groups are '
    'divided into three sets: training (the model learns from it), validation (for tuning) and test (kept back to '
    'judge the model).',
    analogy: 'Like practising with the exact questions that later turn up in the exam: the result shows memory, '
        'not ability.',
  );

  static const HelpText sequenceIdentityThreshold = HelpText(
    'Sequence identity is the share of matching amino acids between two proteins. Proteins at or above the '
    'threshold go into the same group. A lower value groups even distant relatives, so the groups get larger and '
    'training and test are separated more strictly.',
    analogy: '30 % groups distant cousins as well; 90 % only near-twins.',
  );

  static const HelpText clusterMembers = HelpText(
    'Only one protein per group is placed in a set: its representative. The other members are not split; each one '
    'follows its representative into the same set, so relatives never end up on different sides.',
  );

  // *** SPLIT DATA · STEP 2 (SPLIT & CHECK) ***

  static const HelpText target = HelpText(
    'The property the model should learn to predict, e.g. toxin or non-toxin.',
  );

  static const HelpText splitRatio = HelpText(
    'The model learns from the training set, is tuned on the validation set and is judged on the test set, which '
    'it never sees during training.',
    analogy: 'Practice problems, a mock exam, and the real exam. The test set is used only once, at the end.',
  );

  static const HelpText seed = HelpText(
    'A seed fixes which proteins land in which set. The split is repeated with 30 seeds; the card shows the median '
    'one. Click a bar to use another seed.',
  );

  static const HelpText leakageCheck = HelpText(
    'Leakage means test proteins are so similar to training proteins that a model can recognise them instead of '
    'predicting them. The check shows how far a simple similarity lookup already gets on your test set, as a '
    'benchmark your model should beat.',
  );

  // *** SPLIT DATA · SHOW DETAILS ***

  static const HelpText baseline = HelpText(
    'The score you get without learning anything: for a label, always predicting the most common label in the '
    'training set; for a number, always predicting the average of the training values. Any useful model should do '
    'better than this value – a higher accuracy, or a lower error.',
    analogy: 'Like ticking "true" on every true/false question and seeing how far that gets you.',
  );

  static const HelpText splitHbi = HelpText(
    "HBI stands for homology-based inference: predicting a protein's label from its most similar relative. Here, "
    'each test protein gets the label of its most similar training protein. A trained model should do better than '
    'this value.',
    analogy: 'Like answering an exam question by copying from the practice question that looks most like it.',
  );

  static const HelpText clusterHbi = HelpText(
    "HBI stands for homology-based inference: predicting a protein's label from a similar protein. Here, each "
    "cluster member gets the label of its cluster's representative. A high value means proteins in the same "
    'cluster share their label.',
    analogy: 'Like asking whether everyone in the same family gives the same answer.',
  );

  // *** TRAIN MODEL ***

  static const HelpText embedder = HelpText(
    'A list of numbers that describes a protein sequence, computed by a language model trained on millions of '
    'proteins. Models learn from these numbers instead of the raw letters. The embedder is that language model, '
    'e.g. ProtT5.',
    analogy: 'The numbers carry more about the protein than its spelling does.',
  );

  static const HelpText protocol = HelpText(
    'The kind of prediction: one label per protein, one label per amino acid, or a number instead of a label.',
  );
}

/// Short texts shown directly in the UI (hints and warnings), not behind a "?" icon
abstract final class HintTexts {
  // *** IMPORT ***

  static const String mergeImport =
      'Adds the new proteins to your loaded data. Columns that exist only in the loaded data are kept; for columns '
      'in both, the new file wins.';

  static String replaceData(int count) {
    final String proteins = count == 1 ? 'protein' : '${NumberFormat.decimalPattern('en_US').format(count)} proteins';
    return 'This replaces the $proteins you have loaded, including ${count == 1 ? 'its' : 'their'} columns.';
  }

  // *** LOADING DATA ***

  static const String loadRedundancy =
      'Your file is loaded as it is; very similar sequences are not removed. Biocentral keeps them apart later, '
      'when you group and split the data.';

  // *** NEXT STEP ***

  static const String splitNextStep =
      'Next step: group similar proteins and split them into training and test sets.';

  // *** EMPTY SELECTIONS ***

  static const String noOptions = 'No options available.';

  static const String noCampaigns = 'No campaigns yet. Create a campaign first.';
}
