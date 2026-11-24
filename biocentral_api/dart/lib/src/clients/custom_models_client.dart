import 'package:biocentral_api/src/api.dart' as gen;
import 'package:biocentral_api/src/model/cluster_hbi_request.dart';
import 'package:biocentral_api/src/model/cluster_hbi_response.dart';
import 'package:biocentral_api/src/model/config_options_response.dart';
import 'package:biocentral_api/src/model/config_verification_request.dart';
import 'package:biocentral_api/src/model/config_verification_response.dart';
import 'package:biocentral_api/src/model/hbi_leakage_check_request.dart';
import 'package:biocentral_api/src/model/hbi_leakage_result.dart';
import 'package:biocentral_api/src/model/prediction.dart';
import 'package:biocentral_api/src/model/biotrainer_model_result.dart';
import 'package:biocentral_api/src/model/seed_split.dart';
import 'package:biocentral_api/src/model/sequence_data.dart';
import 'package:biocentral_api/src/model/split_hbi_request.dart';
import 'package:biocentral_api/src/model/split_hbi_response.dart';
import 'package:biocentral_api/src/model/split_hbi_seed_scan_request.dart';
import 'package:biocentral_api/src/model/split_hbi_seed_scan_response.dart';
import 'package:biocentral_api/src/model/start_inference_request.dart';
import 'package:biocentral_api/src/model/start_training_request.dart';
import 'package:biocentral_api/src/model/task_dto.dart';
import 'package:biocentral_api/src/model/task_status.dart';
import 'package:built_collection/built_collection.dart';
import 'package:built_value/json_object.dart';

import 'tasks/biocentral_server_task.dart';
import 'tasks/dto_handler.dart';
import 'tasks/submit_task.dart';

class _TrainingDtoHandler extends DtoHandler<BiotrainerModelResult> {
  @override
  BiotrainerModelResult? handle(List<TaskDTO> dtos) {
    for (final dto in dtos) {
      if (dto.status == TaskStatus.FINISHED) {
        return dto.biotrainerResult;
      }
    }
    return null;
  }
}

class _InferenceDtoHandler extends DtoHandler<Map<String, List<Prediction>>> {
  @override
  Map<String, List<Prediction>>? handle(List<TaskDTO> dtos) {
    for (final dto in dtos) {
      if (dto.status == TaskStatus.FINISHED) {
        return dto.predictions?.toMap().map((k, v) => MapEntry(k, v.toList()));
      }
    }
    return null;
  }
}

class _HBILeakageCheckDtoHandler extends DtoHandler<HBILeakageResult> {
  @override
  HBILeakageResult? handle(List<TaskDTO> dtos) {
    for (final dto in dtos) {
      if (dto.status == TaskStatus.FINISHED) {
        return dto.hbiResult;
      }
    }
    return null;
  }
}

class CustomModelsClient {
  Future<List<dynamic>?> getConfigOptionsForProtocol({required gen.BiocentralApi api, required String protocol}) async {
    final cmApi = api.getCustomModelsApi();
    final resp = await cmApi.configOptionsApiV1CustomModelsServiceConfigOptionsProtocolGet(protocol: protocol);
    final ConfigOptionsResponse optionsResponse = resp.data!;
    return optionsResponse.options.toList();
  }

  Future<String?> verifyTrainingConfig({
    required gen.BiocentralApi api,
    required Map<String, dynamic> config,
  }) async {
    final cmApi = api.getCustomModelsApi();

    final verifyReq =
        ConfigVerificationRequest((b) => b..configDict.replace(config.map((k, v) => MapEntry(k, JsonObject(v)))));
    final verifyResp = await cmApi.verifyConfigApiV1CustomModelsServiceVerifyConfigPost(
      configVerificationRequest: verifyReq,
    );
    final ConfigVerificationResponse verification = verifyResp.data!;
    String? err = verification.error;
    err = (err?.isEmpty ?? true) ? null : err;
    return err;
  }

  /// Verify config then start training.
  Future<BiocentralServerTask<BiotrainerModelResult?>> train({
    required gen.BiocentralApi api,
    required Map<String, dynamic> config,
    required List<SequenceData> trainingData,
  }) async {
    final cmApi = api.getCustomModelsApi();

    // Verify config
    final configVerificationError = await verifyTrainingConfig(api: api, config: config);

    if (configVerificationError != null) {
      throw Exception(configVerificationError);
    }

    final handler = _TrainingDtoHandler();
    final startReq = StartTrainingRequest((b) => b
      ..configDict.replace(config.map((k, v) => MapEntry(k, JsonObject(v))))
      ..trainingData.replace(BuiltList<SequenceData>(trainingData)));

    final taskId = await submitTask(
        () => cmApi.startTrainingApiV1CustomModelsServiceStartTrainingPost(startTrainingRequest: startReq));
    return BiocentralServerTask<BiotrainerModelResult>(taskId: taskId, api: api, dtoHandler: handler);
  }

  /// Start inference for a trained model.
  Future<BiocentralServerTask<Map<String, List<Prediction>>>> inference({
    required gen.BiocentralApi api,
    required String modelHash,
    required Map<String, String> sequenceData,
  }) async {
    final cmApi = api.getCustomModelsApi();
    final startReq = StartInferenceRequest((b) => b
      ..modelHash = modelHash
      ..sequenceData.replace(BuiltMap<String, String>(sequenceData)));

    final taskId = await submitTask(
        () => cmApi.startInferenceApiV1CustomModelsServiceStartInferencePost(startInferenceRequest: startReq));
    return BiocentralServerTask<Map<String, List<Prediction>>>(
      taskId: taskId,
      api: api,
      dtoHandler: _InferenceDtoHandler(),
    );
  }

  /// HBI baseline within sequence clusters (synchronous).
  Future<ClusterHBIResponse?> clusterHbi({
    required gen.BiocentralApi api,
    required String datasetHash,
    required Map<String, dynamic> targetData,
    Map<String, String>? sequenceData,
    num sequenceIdentityThreshold = 0.3,
    bool isNumeric = false,
    int iterations = 100,
  }) async {
    final cmApi = api.getCustomModelsApi();
    final request = ClusterHBIRequestBuilder()
      ..datasetHash = datasetHash
      ..targetData = MapBuilder<String, JsonObject?>(_toJsonObjects(targetData))
      ..sequenceIdentityThreshold = sequenceIdentityThreshold
      ..isNumeric = isNumeric
      ..iterations = iterations;
    if (sequenceData != null) {
      request.sequenceData = MapBuilder<String, String>(sequenceData);
    }

    final resp = await cmApi.clusterHbiApiV1CustomModelsServiceClusterHbiPost(clusterHBIRequest: request.build());
    return resp.data;
  }

  /// HBI baseline from train to query split (synchronous).
  Future<SplitHBIResponse?> splitHbi({
    required gen.BiocentralApi api,
    required Map<String, String> trainSeqs,
    required Map<String, String> querySeqs,
    required Map<String, dynamic> trainLabels,
    required Map<String, dynamic> queryLabels,
    num evalueCutoff = 0.001,
    num minSeqId = 0.0,
    bool isNumeric = false,
    int iterations = 100,
  }) async {
    final cmApi = api.getCustomModelsApi();
    final request = SplitHBIRequestBuilder()
      ..trainSeqs = MapBuilder<String, String>(trainSeqs)
      ..querySeqs = MapBuilder<String, String>(querySeqs)
      ..trainLabels = MapBuilder<String, JsonObject?>(_toJsonObjects(trainLabels))
      ..queryLabels = MapBuilder<String, JsonObject?>(_toJsonObjects(queryLabels))
      ..evalueCutoff = evalueCutoff
      ..minSeqId = minSeqId
      ..isNumeric = isNumeric
      ..iterations = iterations;

    final resp = await cmApi.splitHbiApiV1CustomModelsServiceSplitHbiPost(splitHBIRequest: request.build());
    return resp.data;
  }

  /// HBI baseline from train to query split for several seeds of the same dataset (synchronous).
  ///
  /// [splits] maps each seed to the (train ids, query ids) of the split it generated.
  Future<SplitHBISeedScanResponse?> splitHbiSeedScan({
    required gen.BiocentralApi api,
    required Map<String, String> sequences,
    required Map<String, dynamic> labels,
    required Map<int, (List<String>, List<String>)> splits,
    num evalueCutoff = 0.001,
    num minSeqId = 0.0,
    bool isNumeric = false,
    int iterations = 30,
  }) async {
    final cmApi = api.getCustomModelsApi();
    final request = SplitHBISeedScanRequestBuilder()
      ..sequences = MapBuilder<String, String>(sequences)
      ..labels = MapBuilder<String, JsonObject?>(_toJsonObjects(labels))
      ..splits = ListBuilder<SeedSplit>(
        splits.entries.map(
          (entry) => SeedSplit((b) => b
            ..seed = entry.key
            ..trainIds = ListBuilder<String>(entry.value.$1)
            ..queryIds = ListBuilder<String>(entry.value.$2)),
        ),
      )
      ..evalueCutoff = evalueCutoff
      ..minSeqId = minSeqId
      ..isNumeric = isNumeric
      ..iterations = iterations;

    final resp = await cmApi.splitHbiSeedScanApiV1CustomModelsServiceSplitHbiSeedScanPost(
      splitHBISeedScanRequest: request.build(),
    );
    return resp.data;
  }

  /// Leakage check as a background task: cluster HBI ([clusters], or a new clustering at
  /// [sequenceIdentityThreshold]) and split HBI per seed. Progress arrives as `TaskDTO.hbiProgress`.
  /// The server keeps only the newest check per client; older ones end as FAILED
  Future<BiocentralServerTask<HBILeakageResult>> splitHbiCheck({
    required gen.BiocentralApi api,
    required Map<String, String> sequences,
    required Map<String, dynamic> labels,
    Map<String, List<String>>? clusters,
    num sequenceIdentityThreshold = 0.3,
    Map<int, (List<String>, List<String>)> splits = const {},
    num evalueCutoff = 0.001,
    num minSeqId = 0.0,
    bool isNumeric = false,
    int iterations = 30,
  }) async {
    final cmApi = api.getCustomModelsApi();
    final request = HBILeakageCheckRequestBuilder()
      ..sequences = MapBuilder<String, String>(sequences)
      ..labels = MapBuilder<String, JsonObject?>(_toJsonObjects(labels))
      ..sequenceIdentityThreshold = sequenceIdentityThreshold
      ..splits = ListBuilder<SeedSplit>(
        splits.entries.map(
          (entry) => SeedSplit((b) => b
            ..seed = entry.key
            ..trainIds = ListBuilder<String>(entry.value.$1)
            ..queryIds = ListBuilder<String>(entry.value.$2)),
        ),
      )
      ..evalueCutoff = evalueCutoff
      ..minSeqId = minSeqId
      ..isNumeric = isNumeric
      ..iterations = iterations;
    if (clusters != null) {
      request.clusters = MapBuilder<String, BuiltList<String>>(
        clusters.map((rep, members) => MapEntry(rep, BuiltList<String>(members))),
      );
    }

    final taskId = await submitTask(
      () => cmApi.splitHbiCheckApiV1CustomModelsServiceSplitHbiCheckPost(hBILeakageCheckRequest: request.build()),
    );
    return BiocentralServerTask<HBILeakageResult>(
      taskId: taskId,
      api: api,
      dtoHandler: _HBILeakageCheckDtoHandler(),
    );
  }

  Map<String, JsonObject?> _toJsonObjects(Map<String, dynamic> values) {
    return values.map((k, v) => MapEntry(k, v != null ? JsonObject(v) : null));
  }
}
