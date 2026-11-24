import '../model/biotrainer_model_result.dart';
import '../model/training_result.dart';

extension BiotrainerModelResultExt on BiotrainerModelResult {
  Map<String, dynamic>? configMap() {
    // Unwraps the JsonObjects, so values are plain Dart types (String, num, Map, ...) as for a loaded model
    return this.config?.toMap().map((k, v) => MapEntry(k, v?.value as dynamic));
  }
}

extension TrainingResultExt on TrainingResult {
  int getLastEpoch() {
    return this.trainingLosses?.length ?? 0;
  }
}
