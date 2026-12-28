import 'dart:async';
import 'dart:math';

import 'package:bio_flutter/bio_flutter.dart';
import 'package:biocentral/plugins/custom_models/bloc/models_commands.dart';
import 'package:biocentral/plugins/prepare/domain/seed_selection.dart';
import 'package:biocentral/plugins/prepare/presentation/widgets/cluster_threshold_selection.dart';
import 'package:biocentral/plugins/proteins/bloc/proteins_commands.dart';
import 'package:biocentral/sdk/biocentral_sdk.dart';
import 'package:biocentral/sdk/bloc/biocentral_command_availability.dart';
import 'package:biocentral/sdk/domain/biocentral_database_column.dart';
import 'package:biocentral/sdk/model/split_set.dart';
import 'package:biocentral/sdk/presentation/widgets/biocentral_command_widget.dart';
import 'package:biocentral_api/biocentral_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:biocentral/plugins/proteins/domain/protein_repository.dart';
import 'package:biocentral/plugins/custom_models/model/set_generator.dart';

/// Set size presets of the split step (S-03); the values depend on normal split or subsplit
enum _SetSizePreset { first, second, custom }

class SplitDataCommandDisplay extends StatefulWidget {
  /// Cluster column to split by, e.g. the one "Cluster & split data" just created.
  /// The dialog then opens at step 2
  final String? initialClusterColumn;

  const SplitDataCommandDisplay({this.initialClusterColumn, super.key});

  @override
  State<SplitDataCommandDisplay> createState() => _SplitDataCommandDisplayState();
}

class _SplitDataCommandDisplayState extends State<SplitDataCommandDisplay> {
  final Map<BiocentralDatabaseColumn, Set<SplitSet>> _availableSourceSets = {};

  Type? _selectedDatabaseType = Protein;
  SplitSetGenerationMode? _mode;
  BiocentralDatabaseColumn? _selectedSetColumn;
  SplitSet? _subsplitSource;
  SplitSet? _subsplitTarget;
  SplitSetGenerationMethod? _method;
  SplitRatio? _splitRatio;
  String? _selectedClusterColumn;
  // Only used by the method "Create new clustering", which the dialog no longer offers ("Cluster now" runs the
  // cluster command and splits by its column)
  final double _clusteringThreshold = 0.3;

  // Defaults (S-06) are only applied while the user hasn't picked a value
  bool _modePicked = false;
  bool _methodPicked = false;
  bool _clusterColumnPicked = false;

  // Steps of the dialog (P-01): 1 "Group" (how similar proteins are handled), 2 "Split & check"
  static const int _groupStep = 0;
  static const int _splitStep = 1;
  int _step = _groupStep;

  // "Cluster now" in step 1 runs the cluster command with these presets (C-01)
  ClusterThresholdPreset _clusterPreset = ClusterThresholdPreset.defaultPreset;
  double _clusterCustomThreshold = ClusterThresholdPreset.defaultPreset.threshold!;

  // Set sizes (S-03): presets or custom percentages
  _SetSizePreset _sizePreset = _SetSizePreset.first;
  final List<TextEditingController> _customSizeControllers = List.generate(3, (_) => TextEditingController());
  String? _sizeError;

  // Seed scan: split HBI is evaluated for seeds 0.._numSeeds-1 and the seed closest to the median is selected,
  // unless the user entered a seed (S-04); that seed is then evaluated as well
  static const int _defaultNumSeeds = 30;
  int _numSeeds = _defaultNumSeeds;
  int _seed = 0;
  bool _seedPicked = false;
  final TextEditingController _seedController = TextEditingController(text: '0');
  List<SeedHBIResult>? _seedScanResults;

  // Target column for evaluation & HBI
  String? _selectedTargetColumn;

  // HBI Evaluation & Plot State
  Timer? _debounceTimer;
  bool _isEvaluatingHBI = false;
  String? _hbiErrorMessage;
  // Current step of the running leakage check, e.g. "Comparing splits: seed 3 of 30"
  String? _hbiProgressMessage;
  // Incremented per evaluation, so responses of outdated evaluations are discarded
  int _evaluationRequestId = 0;

  // BootstrappedMetric from Backend
  List<BootstrappedMetric>? get _splitHbiMetrics =>
      _seedScanResults?.where((result) => result.seed == _seed).firstOrNull?.metrics.toList();
  List<BootstrappedMetric>? _clusterHbiMetrics;

  //Cluster distribution data for plotting
  Map<String, List<String>>? _computedClusters;

  final double _eValueThreshold = 1e-3;

  // Below this number of test sequences, evaluation metrics become unreliable
  static const int _minTestSequences = 20;

  /// Clusters used for the preview split: the selected cluster column for existing clusterings,
  /// the clusters returned by the cluster HBI endpoint for new clusterings, null for random splits
  Map<String, List<String>>? _resolveClusters(List<Map<String, dynamic>> entities) {
    if (_method == SplitSetGenerationMethod.newCluster) {
      return _computedClusters;
    }
    if (_method != SplitSetGenerationMethod.existingCluster || _selectedClusterColumn == null) {
      return null;
    }
    final clusters = <String, List<String>>{};
    for (final e in entities) {
      final id = e['id']?.toString() ?? '';
      final clusterId = _getEntityAttribute(e, _selectedClusterColumn!)?.toString() ?? id;
      clusters.putIfAbsent(clusterId, () => []).add(id);
    }
    return clusters;
  }

  /// Computes the split mapping that the command would produce with the current configuration
  /// and the given [seed] (defaults to the selected seed)
  Map<String, SplitSet>? _computePreviewSplit({int? seed}) {
    if (_method == null || _splitRatio == null) return null;
    final isSubsplit = _mode == SplitSetGenerationMode.subsplitExisting;
    if (isSubsplit && (_selectedSetColumn == null || _subsplitSource == null || _subsplitTarget == null)) {
      return null;
    }
    final database = context.read<BiocentralDatabaseRepository>().getFromType(_selectedDatabaseType);
    if (database == null) return null;

    final entities = database.entitiesAsMaps();
    final ids = isSubsplit
        ? _selectedSetColumn!.ids
        : entities.map((e) => e['id']?.toString() ?? '').where((id) => id.isNotEmpty).toList();

    return SetGenerator(splitRatio: _splitRatio!).splitByMethod(
      method: _method!,
      ids: ids,
      clusters: _resolveClusters(entities),
      seed: seed ?? _seed,
      subsplitSource: _subsplitSource,
      subsplitTarget: _subsplitTarget,
    );
  }

  String? getNewestClusterColumn() {
    final database = context.read<BiocentralDatabaseRepository>().getFromType(_selectedDatabaseType);
    if (database is ProteinRepository) {
      return database.getNewestClusterColumn();
    }
    return null;
  }

  /// Defaults: create new splits; split by the newest existing clustering, or by a new clustering if none exists.
  /// Random is never a default. Fields the user picked are left alone
  void _applyDefaults() {
    if (_selectedDatabaseType == null) {
      return;
    }
    bool changed = false;
    if (!_modePicked && _mode == null) {
      _mode = SplitSetGenerationMode.generateNew;
      changed = true;
    }
    final String? newestClusterColumn = getNewestClusterColumn();
    if (!_methodPicked) {
      final defaultMethod =
          newestClusterColumn != null ? SplitSetGenerationMethod.existingCluster : SplitSetGenerationMethod.newCluster;
      if (_method != defaultMethod) {
        _method = defaultMethod;
        changed = true;
      }
    }
    if (_method == SplitSetGenerationMethod.existingCluster && !_clusterColumnPicked) {
      if (_selectedClusterColumn != newestClusterColumn) {
        _selectedClusterColumn = newestClusterColumn;
        changed = true;
      }
    }
    if (changed) {
      applyConfiguratorHierarchy();
    }
  }

  List<String> getDiscoveredClusterColumns() {
    final database = context.read<BiocentralDatabaseRepository>().getFromType(_selectedDatabaseType);
    if (database is ProteinRepository) {
      return database.getAvailableClusterColumns();
    }
    return [];
  }

  List<String> getAvailableTargetColumns() {
    final database = context.read<BiocentralDatabaseRepository>().getFromType(_selectedDatabaseType);
    if (database == null) return [];

    final Set<String> discoveredColumns = {};

    // Collect all unique keys present across all entities
    final entities = database.entitiesAsMaps();
    for (final entity in entities) {
      final attributes = entity['attributes'] as Map<String, dynamic>?;
      if (attributes != null) {
        discoveredColumns.addAll(attributes.keys);
      }
      discoveredColumns.addAll(
        entity.keys.where((k) => k != 'id' && k != 'sequence' && k != 'attributes'),
      );
    }

    // Exclude IDs, sequence strings, and partition columns
    return discoveredColumns.where((col) {
      final lower = col.toLowerCase().trim();
      if (lower.startsWith('set_') || lower.startsWith('mmseqs2-cluster-')) return false;
      if (lower == 'sequence' || lower == 'id' || lower == 'proteinid' || lower == 'repid') return false;
      return true;
    }).toList();
  }

  void triggerAutoEvaluation() {
    _debounceTimer?.cancel();

    // The leakage check belongs to step 2; it starts when the user gets there
    if (_step != _splitStep) {
      return;
    }

    // Verify all mandatory preconditions are satisfied
    if (_selectedDatabaseType == null ||
        _selectedTargetColumn == null ||
        _mode == null ||
        _method == null ||
        _splitRatio == null) {
      return;
    }
    if (_method == SplitSetGenerationMethod.existingCluster && _selectedClusterColumn == null) {
      return;
    }
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      _runDualHbiEvaluation();
    });
  }

  Future<void> _runDualHbiEvaluation() async {
    if (!mounted) return;

    final requestId = ++_evaluationRequestId;
    bool isOutdated() => !mounted || requestId != _evaluationRequestId;

    setState(() {
      _isEvaluatingHBI = true;
      _hbiErrorMessage = null;
      _hbiProgressMessage = null;
    });

    try {
      final database = context.read<BiocentralDatabaseRepository>().getFromType(_selectedDatabaseType);
      final api = context.read<BiocentralAPIRepository>().getBiocentralAPI();
      if (database == null) {
        setState(() => _isEvaluatingHBI = false);
        return;
      }

      final entities = database.entitiesAsMaps();
      final isNumeric = _isColumnNumeric(_selectedTargetColumn!);
      final allSeqs = <String, String>{};
      final allTargets = <String, dynamic>{};
      for (final e in entities) {
        final id = e['id']?.toString() ?? '';
        final rawVal = _getEntityAttribute(e, _selectedTargetColumn!);
        final val = isNumeric ? double.tryParse(rawVal?.toString() ?? '') : rawVal?.toString();
        if (id.isEmpty || val == null) continue;
        allSeqs[id] = e['sequence']?.toString() ?? '';
        allTargets[id] = val;
      }

      // 1. The cluster HBI measures the clustering that is used: the selected cluster column, otherwise a new
      // clustering at the threshold. For new clusterings, the clusters are needed for the preview split first
      // A random split uses no clustering: the empty cluster map makes the server skip the clustering
      // and the cluster HBI
      final bool isRandom = _method == SplitSetGenerationMethod.random;
      Map<String, List<String>>? clusters = switch (_method) {
        SplitSetGenerationMethod.existingCluster => _resolveClusters(entities),
        SplitSetGenerationMethod.random => const {},
        _ => null,
      };
      if (_method == SplitSetGenerationMethod.newCluster) {
        final clusterResult = await _runHbiCheck(
          api.splitHbiCheck(
            sequences: allSeqs,
            labels: allTargets,
            sequenceIdentityThreshold: _clusteringThreshold,
            isNumeric: isNumeric,
          ),
          isOutdated,
        );
        if (clusterResult == null || isOutdated()) return;
        clusters = _toClusterMap(clusterResult);
        _computedClusters = clusters;
      }

      // 2. Compute the partition mapping for every seed
      final splits = <int, (List<String>, List<String>)>{};
      final List<int> seeds = [
        for (int seed = 0; seed < _numSeeds; seed++) seed,
        if (_seedPicked && _seed >= _numSeeds) _seed,
      ];
      for (final seed in seeds) {
        final splitMapping = _computePreviewSplit(seed: seed);
        if (splitMapping == null) {
          setState(() => _isEvaluatingHBI = false);
          return;
        }
        splits[seed] = _trainAndQueryIds(splitMapping, allSeqs.keys);
      }

      // 3. Cluster HBI and split HBI (train → test) for all seeds as one background task on the server
      final result = await _runHbiCheck(
        api.splitHbiCheck(
          sequences: allSeqs,
          labels: allTargets,
          clusters: clusters,
          sequenceIdentityThreshold: _clusteringThreshold,
          splits: splits,
          isNumeric: isNumeric,
          evalueCutoff: _eValueThreshold,
        ),
        isOutdated,
      );
      if (result == null || isOutdated()) return;

      final scanResults = result.seedResults.toList();
      setState(() {
        _seedScanResults = scanResults;
        if (!_seedPicked) {
          _setSeed(_medianSeed(scanResults, isNumeric)?.seed ?? _seed);
        }
        _clusterHbiMetrics = isRandom ? null : result.clusterMetrics.toList();
        _computedClusters = isRandom ? null : (_toClusterMap(result) ?? clusters);
        _isEvaluatingHBI = false;
        _hbiProgressMessage = null;
      });
    } catch (e) {
      logger.e('Leakage check failed: $e');
      if (isOutdated()) return;
      setState(() {
        _isEvaluatingHBI = false;
        _hbiProgressMessage = null;
        _hbiErrorMessage = 'The leakage check failed. Your split can still be created.';
      });
    }
  }

  /// Follows a leakage check task on the server and shows its progress.
  /// Returns null if a newer evaluation replaced this one, throws if the task failed
  Future<HBILeakageResult?> _runHbiCheck(
    Future<BiocentralServerTask<HBILeakageResult>> start,
    bool Function() isOutdated,
  ) async {
    final task = await start;
    await for (final (dto, result) in task.run()) {
      // Leaving the loop cancels the stream, which stops polling
      if (isOutdated()) return null;
      if (result != null) return result;
      if (dto?.status == TaskStatus.FAILED) {
        throw Exception(dto?.error ?? 'unknown error');
      }
      final progress = dto?.hbiProgress;
      if (progress != null) {
        setState(() => _hbiProgressMessage = progress.message);
      }
    }
    if (isOutdated()) return null;
    throw Exception('No result from the server');
  }

  /// Train ids and evaluated (query) ids of a split, restricted to [labelledIds]
  (List<String>, List<String>) _trainAndQueryIds(Map<String, SplitSet> splitMapping, Iterable<String> labelledIds) {
    final trainIds = <String>[];
    final queryIds = <String>[];
    for (final id in labelledIds) {
      final split = splitMapping[id];
      if (split == SplitSet.train || split == _subsplitSource) {
        trainIds.add(id);
      } else if (split == SplitSet.test || split == _subsplitTarget) {
        queryIds.add(id);
      }
    }
    return (trainIds, queryIds);
  }

  /// The metric shown for HBI values: accuracy for classification, RMSE for regression
  BootstrappedMetric? _primaryMetric(Iterable<BootstrappedMetric>? metrics, bool isNumeric) {
    final name = isNumeric ? 'rmse' : 'accuracy';
    return metrics?.where((metric) => metric.name == name).firstOrNull;
  }

  /// Seed -> mean split HBI of all scanned seeds
  Map<int, double> _seedHbiValues(List<SeedHBIResult>? results, bool isNumeric) {
    return {
      for (final result in results ?? <SeedHBIResult>[])
        if (_primaryMetric(result.metrics, isNumeric) case final metric?) result.seed: metric.mean.toDouble(),
    };
  }

  /// Seed whose split HBI is the median over all scanned seeds, see [selectMedianSeed] (B1)
  MedianSeedSelection? _medianSeed(List<SeedHBIResult>? results, bool isNumeric) {
    return selectMedianSeed(_seedHbiValues(results, isNumeric));
  }

  Map<String, List<String>>? _toClusterMap(HBILeakageResult? result) {
    return result?.clusters?.toMap().map((k, v) => MapEntry(k, v.toList()));
  }

  @override
  void initState() {
    super.initState();
    final availableSourceSets = getAvailableSourceSets();
    _availableSourceSets.clear();
    _availableSourceSets.addAll(availableSourceSets);
    if (widget.initialClusterColumn != null) {
      _method = SplitSetGenerationMethod.existingCluster;
      _selectedClusterColumn = widget.initialClusterColumn;
      _methodPicked = true;
      _clusterColumnPicked = true;
      _step = _splitStep;
    }
    _applyDefaults();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _seedController.dispose();
    for (final controller in _customSizeControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Required inputs of step 1, before Next
  List<String> groupStepMissingInputs() {
    return [
      if (_selectedDatabaseType == null) 'Choose a dataset first.',
      if (_method == SplitSetGenerationMethod.existingCluster && _selectedClusterColumn == null)
        'Choose a cluster column first.',
    ];
  }

  /// Required inputs that are still missing, in form order
  List<String> missingInputs() {
    final List<String> missing = [];
    if (_selectedDatabaseType == null) {
      missing.add('Choose a dataset first.');
    }
    if (_mode == null) {
      missing.add('Choose a mode first.');
    }
    if (_mode == SplitSetGenerationMode.subsplitExisting) {
      if (_selectedSetColumn == null) {
        missing.add('Choose the existing set column first.');
      } else if (_subsplitSource == null) {
        missing.add('Choose the source set first.');
      } else if (_subsplitTarget == null) {
        missing.add('Choose the new set name first.');
      }
    }
    if (_method == null) {
      missing.add('Choose a method first.');
    } else if (_method == SplitSetGenerationMethod.existingCluster && _selectedClusterColumn == null) {
      missing.add('Choose a cluster column first.');
    }
    if (_sizeError != null) {
      missing.add(_sizeError!);
    }
    return missing;
  }

  SplitDataCommand? collectCommand() {
    if (missingInputs().isNotEmpty) {
      return null;
    }
    final database = context.read<BiocentralDatabaseRepository>().getFromType(_selectedDatabaseType);
    final apiRepository = context.read<BiocentralAPIRepository>();
    if (_mode == null || database == null) {
      return null;
    }
    if (_method == SplitSetGenerationMethod.existingCluster && _selectedClusterColumn == null) {
      return null;
    }
    if (_mode == SplitSetGenerationMode.generateNew) {
      if (_method != null && _splitRatio != null) {
        return SplitDataCommand(
          database: database,
          apiRepository: apiRepository,
          mode: _mode!,
          method: _method!,
          splitRatio: _splitRatio!,
          seed: _seed,
          selectedClusterColumn: _selectedClusterColumn,
          clusteringThreshold: _clusteringThreshold,
        );
      }
    } else {
      if (_selectedSetColumn != null && _subsplitSource != null && _subsplitTarget != null) {
        return SplitDataCommand(
          database: database,
          apiRepository: apiRepository,
          mode: _mode!,
          method: _method!,
          splitRatio: _splitRatio!,
          seed: _seed,
          selectedSetColumn: _selectedSetColumn,
          subsplitSource: _subsplitSource,
          subsplitTarget: _subsplitTarget,
          selectedClusterColumn: _selectedClusterColumn,
          clusteringThreshold: _clusteringThreshold,
        );
      }
    }
    return null;
  }

  void applyConfiguratorHierarchy() {
    // TODO Consider previous mode here
    if (_mode == null) {
      _selectedSetColumn = null;
    }

    if (_mode != SplitSetGenerationMode.subsplitExisting) {
      _subsplitSource = null;
      _subsplitTarget = null;
      _selectedSetColumn = null;
    }
    if (_selectedSetColumn == null) {
      _subsplitSource = null;
      _subsplitTarget = null;
    }
    if (_subsplitSource == null) {
      _subsplitTarget = null;
    }
    if (_method == null) {
      _splitRatio = null;
    }
    if (_mode != null && _method != null) {
      _splitRatio ??= SplitRatio.defaultForMode(_mode!);
    }
    if (_method != SplitSetGenerationMethod.existingCluster) {
      _selectedClusterColumn = null;
    }
    triggerAutoEvaluation();
  }

  Map<BiocentralDatabaseColumn, Set<SplitSet>> getAvailableSourceSets() {
    Set<BiocentralDatabaseColumn>? existingSetColumns;
    final database = context.read<BiocentralDatabaseRepository>().getFromType(_selectedDatabaseType);
    if (database != null) {
      existingSetColumns = database.getSetColumns();
    }

    existingSetColumns ??= {};

    // Get available sets from the selected column for subsplitting
    final availableSourceSets = Map.fromEntries(
      existingSetColumns
          .map((column) => MapEntry(column, column.detectSplitSets()))
          .where((entry) => entry.value.isNotEmpty && entry.value.length <= 2),
    );
    return availableSourceSets;
  }

  @override
  Widget build(BuildContext context) {
    // "Cluster now" runs the clustering inside the dialog instead of Next, then continues at step 2
    final bool clusterNow = _step == _groupStep && _method == SplitSetGenerationMethod.newCluster;
    return BiocentralCommandWidget(
      icon: const Icon(Icons.splitscreen_outlined),
      name: 'Split your data',
      description: 'Split your data into robust sets (e.g. train/val/test) for model training',
      executeButtonLabel: 'Create split',
      runningButtonLabel: 'Splitting…',
      parameterSelection: buildParameterSelection,
      collectCommand: collectCommand,
      missingInputs: missingInputs,
      visualizeResult: BiocentralCommandWidget.visualizeDatabaseResult,
      commandAvailability: BiocentralCommandAvailability.always(),
      dialogSize: BiocentralDialogSize.large,
      steps: BiocentralCommandSteps(
        labels: const ['Group', 'Split & check'],
        current: _step,
        onBack: () => setState(() => _step = _groupStep),
        onNext: _goToSplitStep,
        missingInputs: groupStepMissingInputs,
      ),
      inDialogStart: clusterNow
          ? BiocentralCommandInDialogStart(
              label: 'Cluster & continue',
              runningLabel: 'Clustering…',
              collectCommand: _collectClusterCommand,
              closesDialog: false,
              onSaved: _continueWithNewClustering,
            )
          : null,
    );
  }

  double get _clusterThreshold => _clusterPreset.threshold ?? _clusterCustomThreshold;

  ClusterProteinsCommand _collectClusterCommand() {
    return ClusterProteinsCommand(
      biocentralProjectRepository: context.read(),
      proteinRepository: context.read(),
      apiRepository: context.read(),
      sequenceIdentityThreshold: _clusterThreshold,
      importMode: DatabaseImportMode.defaultMode,
    );
  }

  /// The clustering of "Cluster now" was saved: split by its column in step 2
  void _continueWithNewClustering(BuildContext _, BiocentralCommand command) {
    setState(() {
      _method = SplitSetGenerationMethod.existingCluster;
      _selectedClusterColumn = (command as ClusterProteinsCommand).columnName;
      _methodPicked = true;
      _clusterColumnPicked = true;
      _computedClusters = null;
      _clusterHbiMetrics = null;
      _step = _splitStep;
      applyConfiguratorHierarchy();
    });
  }

  void _goToSplitStep() {
    setState(() => _step = _splitStep);
    triggerAutoEvaluation();
  }

  void _setSeed(int seed) {
    _seed = seed;
    if (_seedController.text != '$seed') {
      _seedController.text = '$seed';
    }
  }

  static const double _previewWidth = 280;

  // Below this width of the form area, the data preview moves under the form
  static const double _sidePreviewMinWidth = 840;
  static const int _previewRows = 8;

  Widget buildParameterSelection() {
    _applyDefaults(); // Picks up cluster columns created after the form was opened
    final Map<String, SplitSet>? splitMapping = _step == _splitStep ? _computePreviewSplit() : null;
    final Widget form = _step == _groupStep ? buildGroupStep() : buildSplitStep(splitMapping);
    // W6: only shown in step 2. In step 1 the new column has no values yet ("after clustering", "–"),
    // which was read as "the clustering produced nothing"
    if (_step != _splitStep) {
      return Padding(padding: const EdgeInsets.all(BiocentralSpacing.l), child: form);
    }
    return Padding(
      padding: const EdgeInsets.all(BiocentralSpacing.l),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= _sidePreviewMinWidth) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: form),
                const SizedBox(width: BiocentralSpacing.xl),
                SizedBox(width: _previewWidth, child: buildDataPreview(splitMapping)),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              form,
              const SizedBox(height: BiocentralSpacing.l),
              ExpansionTile(
                title: const Text('Data preview'),
                tilePadding: EdgeInsets.zero,
                shape: const Border(),
                collapsedShape: const Border(),
                children: [buildDataPreview(splitMapping, showTitle: false)],
              ),
            ],
          );
        },
      ),
    );
  }

  // *** STEP 1 · GROUP ***

  Widget buildGroupStep() {
    final List<String> clusterColumns = getDiscoveredClusterColumns();
    // S-01: the type is only a question while there is more than one
    final bool showTypeSelection = context.read<BiocentralDatabaseRepository>().getAvailableTypes().length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showTypeSelection) ...[
          buildDatasetSelection(),
          const SizedBox(height: BiocentralSpacing.l),
        ],
        Row(
          children: [
            Flexible(
              child: Text('How should similar proteins be handled?', style: Theme.of(context).textTheme.titleMedium),
            ),
            const BiocentralHelpIcon(HelpTexts.grouping),
          ],
        ),
        const SizedBox(height: BiocentralSpacing.xs),
        Text(
          'Similar proteins in training and test data make a model look better than it is.',
          style: BiocentralTypography.helper(context),
        ),
        const SizedBox(height: BiocentralSpacing.m),
        BiocentralOptionCards<SplitSetGenerationMethod>(
          selected: _method,
          onSelected: _selectMethod,
          options: [
            BiocentralOptionCard(
              value: SplitSetGenerationMethod.newCluster,
              title: 'Cluster now',
              description: 'Group similar proteins with MMseqs2, then keep each group in one set.',
              whenToUse: 'Use this when your data has not been clustered yet.',
              buildSettings: buildClusterNowSettings,
            ),
            BiocentralOptionCard(
              value: SplitSetGenerationMethod.existingCluster,
              title: 'Use an existing clustering',
              description: 'Keep the groups of a cluster column that is already in your data together.',
              whenToUse: 'Use this when you clustered before, or your file already brings a cluster column.',
              disabledReason: clusterColumns.isEmpty ? 'No cluster column yet. Run a clustering first.' : null,
              buildSettings: () => buildClusterColumnSelection(clusterColumns),
            ),
            const BiocentralOptionCard(
              value: SplitSetGenerationMethod.random,
              title: "Don't group (random split)",
              description:
                  'Close relatives can end up in both training and test, so the model may look better than it is.',
              whenToUse: 'Use this only when your proteins are known to be unrelated, or to see how much grouping '
                  'changes the result.',
            ),
          ],
        ),
      ],
    );
  }

  Widget buildDatasetSelection() {
    return BiocentralEntityTypeSelection(
      initialValue: _selectedDatabaseType,
      onChangedCallback: (Type? selected) {
        setState(() {
          _selectedDatabaseType = selected;
          _computedClusters = null;
          _availableSourceSets
            ..clear()
            ..addAll(getAvailableSourceSets());
          applyConfiguratorHierarchy();
        });
      },
    );
  }

  void _selectMethod(SplitSetGenerationMethod method) {
    setState(() {
      _method = method;
      _methodPicked = true;
      if (_method == SplitSetGenerationMethod.random) {
        // Results of an earlier clustering must not show up for a random split
        _clusterHbiMetrics = null;
        _computedClusters = null;
      }
      if (_method == SplitSetGenerationMethod.existingCluster && !_clusterColumnPicked) {
        _selectedClusterColumn = getNewestClusterColumn() ?? getDiscoveredClusterColumns().firstOrNull;
      } else if (_method != SplitSetGenerationMethod.existingCluster) {
        _selectedClusterColumn = null;
      }
      applyConfiguratorHierarchy();
    });
  }

  Widget buildClusterNowSettings() {
    final Set<String> existingColumns = context.read<ProteinRepository>().getAllCustomAttributeKeys();
    final String columnName = ClusterProteinsCommand.clusterColumnName(
      threshold: _clusterThreshold,
      importMode: DatabaseImportMode.defaultMode,
      existingColumns: existingColumns,
    );
    final bool replacesColumn = existingColumns.contains(columnName);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClusterThresholdSelection(
          showHelp: true,
          preset: _clusterPreset,
          customThreshold: _clusterCustomThreshold,
          onPresetChanged: (preset) => setState(() => _clusterPreset = preset),
          onCustomThresholdChanged: (value) => setState(() => _clusterCustomThreshold = value),
        ),
        const SizedBox(height: BiocentralSpacing.m),
        Text(
          '${replacesColumn ? 'Replaces' : 'Adds'} the column $columnName. Nothing else changes.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }

  Widget buildClusterColumnSelection(List<String> clusterColumns) {
    return BiocentralDropdownMenu<String>(
      label: const Text('Cluster column'),
      initialSelection: _selectedClusterColumn,
      dropdownMenuEntries: clusterColumns.map((col) => DropdownMenuEntry<String>(value: col, label: col)).toList(),
      onSelected: (String? value) => setState(() {
        _selectedClusterColumn = value;
        _clusterColumnPicked = true;
        _computedClusters = null;
        _clusterHbiMetrics = null;
      }),
    );
  }

  // *** STEP 2 · SPLIT & CHECK ***

  Widget buildSplitStep(Map<String, SplitSet>? splitMapping) {
    final String grouping = switch (_method) {
      SplitSetGenerationMethod.existingCluster => 'Similar proteins stay together: grouped by $_selectedClusterColumn.',
      SplitSetGenerationMethod.random => 'Random split: similar proteins are not kept together.',
      _ => '',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(grouping, style: BiocentralTypography.helper(context)),
        const SizedBox(height: BiocentralSpacing.l),
        buildTargetSelection(),
        const SizedBox(height: BiocentralSpacing.xl),
        buildSetSizes(splitMapping),
        const SizedBox(height: BiocentralSpacing.xl),
        buildLeakageCard(splitMapping),
        const SizedBox(height: BiocentralSpacing.l),
        buildAdvancedSettings(),
      ],
    );
  }

  Widget buildTargetSelection() {
    final List<String> targets = getAvailableTargetColumns();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: BiocentralDropdownMenu<String>(
                label: const Text('What will your model predict?'),
                initialSelection: _selectedTargetColumn,
                dropdownMenuEntries:
                    targets.map((col) => DropdownMenuEntry<String>(value: col, label: col)).toList(),
                onSelected: (String? value) => setState(() {
                  _selectedTargetColumn = value;
                  triggerAutoEvaluation();
                }),
              ),
            ),
            const BiocentralHelpIcon(HelpTexts.target),
          ],
        ),
        const SizedBox(height: BiocentralSpacing.xs),
        Text(
          _selectedTargetColumn != null
              ? _describeTarget(_selectedTargetColumn!)
              : 'Used to check how similar the training and test data are.',
          style: BiocentralTypography.helper(context),
        ),
      ],
    );
  }

  /// Task type of a target (L-04): "Classification · 2 classes" or "Regression · values 0.1–4.2"
  String _describeTarget(String columnName) {
    final database = context.read<BiocentralDatabaseRepository>().getFromType(_selectedDatabaseType);
    final values = (database?.entitiesAsMaps() ?? [])
        .map((entity) => _getEntityAttribute(entity, columnName)?.toString().trim())
        .nonNulls
        .where((value) => value.isNotEmpty && value.toLowerCase() != 'null' && value.toLowerCase() != 'nan');
    if (_isColumnNumeric(columnName)) {
      final numbers = values.map(double.tryParse).nonNulls.toList();
      if (numbers.isEmpty) {
        return 'Regression';
      }
      return 'Regression · values ${_formatNumber(numbers.reduce(min))}–${_formatNumber(numbers.reduce(max))}';
    }
    final int classes = values.toSet().length;
    return 'Classification · $classes ${classes == 1 ? 'class' : 'classes'}';
  }

  String _formatNumber(double value) {
    if (value.abs() >= 1000) {
      return NumberFormat.decimalPattern('en_US').format(value.round());
    }
    return value.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');
  }

  // Presets per mode: normal split 80/10/10 (Recommended) · 70/15/15, subsplit 50/50 · 80/20
  bool get _isSubsplit => _mode == SplitSetGenerationMode.subsplitExisting;

  List<double> get _presetFirstShares => _isSubsplit ? const [0.5] : const [0.8, 0.1];

  List<double> get _presetSecondShares => _isSubsplit ? const [0.8] : const [0.7, 0.15];

  String _sizePresetLabel(_SetSizePreset preset) {
    return switch (preset) {
      _SetSizePreset.first => _isSubsplit ? '50/50' : '80/10/10 (Recommended)',
      _SetSizePreset.second => _isSubsplit ? '80/20' : '70/15/15',
      _SetSizePreset.custom => 'Custom',
    };
  }

  SplitRatio _ratioFromShares(List<double> shares) {
    return _isSubsplit ? SplitRatio.fromRecord((shares[0], null, null)) : SplitRatio.fromRecord((shares[0], shares[1], null));
  }

  /// Shares of the displayed sets: training/validation/test, or source/new set for a subsplit
  List<double> _currentShares() {
    final SplitRatio ratio = _splitRatio ?? SplitRatio.defaultForMode(_mode ?? SplitSetGenerationMode.generateNew);
    if (_isSubsplit) {
      final (first, second) = ratio.subsplit;
      return [first, second];
    }
    final (train, val, test) = ratio.full;
    return [train, val, test];
  }

  void _selectSizePreset(_SetSizePreset preset) {
    _sizePreset = preset;
    _sizeError = null;
    if (preset == _SetSizePreset.custom) {
      _fillCustomSizes(_currentShares());
      return;
    }
    _splitRatio = _ratioFromShares(preset == _SetSizePreset.first ? _presetFirstShares : _presetSecondShares);
    applyConfiguratorHierarchy();
  }

  void _fillCustomSizes(List<double> shares) {
    for (int i = 0; i < _customSizeControllers.length; i++) {
      _customSizeControllers[i].text = i < shares.length ? '${(shares[i] * 100).round()}' : '';
    }
  }

  /// "Recommended … Apply": the matching preset, otherwise Custom with the recommended values
  void _applyRatio(SplitRatio ratio) {
    _splitRatio = ratio;
    _sizeError = null;
    final List<int> percents = _currentShares().map((share) => (share * 100).round()).toList();
    bool matches(List<double> preset) => [for (final share in preset) (share * 100).round()]
        .asMap()
        .entries
        .every((entry) => percents[entry.key] == entry.value);
    if (matches(_presetFirstShares)) {
      _sizePreset = _SetSizePreset.first;
    } else if (matches(_presetSecondShares)) {
      _sizePreset = _SetSizePreset.second;
    } else {
      _sizePreset = _SetSizePreset.custom;
      _fillCustomSizes(_currentShares());
    }
    applyConfiguratorHierarchy();
  }

  void _applyCustomSizes() {
    final int setCount = _isSubsplit ? 2 : 3;
    final List<int?> percents = [for (int i = 0; i < setCount; i++) int.tryParse(_customSizeControllers[i].text)];
    setState(() {
      if (percents.any((percent) => percent == null)) {
        _sizeError = 'Enter a whole number for each set.';
        return;
      }
      final int sum = percents.fold(0, (total, percent) => total + percent!);
      if (sum != 100) {
        _sizeError = 'The set sizes must add up to 100 % (now $sum %).';
        return;
      }
      if (percents.first == 0 || percents.last == 0) {
        _sizeError = _isSubsplit ? 'Both sets need at least 1 %.' : 'Training and test need at least 1 %.';
        return;
      }
      _sizeError = null;
      _splitRatio = _ratioFromShares(percents.map((percent) => percent! / 100).toList());
      applyConfiguratorHierarchy();
    });
  }

  Color _setColor(SplitSet set) {
    return switch (set) {
      SplitSet.train => context.bioColors.trainingSet,
      SplitSet.val => context.bioColors.validationSet,
      SplitSet.test => context.bioColors.testSet,
      SplitSet.member => Theme.of(context).colorScheme.onSurfaceVariant,
    };
  }

  Widget buildSetSizes(Map<String, SplitSet>? splitMapping) {
    final List<SplitSet>? displayedSets = _isSubsplit
        ? (_subsplitSource != null && _subsplitTarget != null ? [_subsplitSource!, _subsplitTarget!] : null)
        : const [SplitSet.train, SplitSet.val, SplitSet.test];
    if (displayedSets == null) {
      return Text(
        'Set sizes: choose the set to split and the new set under Advanced settings first.',
        style: BiocentralTypography.helper(context),
      );
    }
    final Map<SplitSet, int>? counts = splitMapping != null ? SetGenerator.countSets(splitMapping) : null;
    final String title;
    if (_isSubsplit) {
      final int sourceCount =
          _selectedSetColumn?.values.values.where((value) => value.toString() == _subsplitSource!.name).length ?? 0;
      title = 'Split ${_subsplitSource!.name} (≈ ${NumberFormat.decimalPattern('en_US').format(sourceCount)} '
          'proteins) into';
    } else {
      title = 'Set sizes';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: BiocentralDiscreteSelection<_SetSizePreset>(
                title: title,
                selectableValues: _SetSizePreset.values,
                displayConversion: _sizePresetLabel,
                initialValue: _sizePreset,
                onChangedCallback: (preset) => setState(() => _selectSizePreset(preset ?? _SetSizePreset.first)),
              ),
            ),
            const BiocentralHelpIcon(HelpTexts.splitRatio),
          ],
        ),
        if (_sizePreset == _SetSizePreset.custom) ...[
          const SizedBox(height: BiocentralSpacing.m),
          Wrap(
            spacing: BiocentralSpacing.m,
            runSpacing: BiocentralSpacing.s,
            children: [
              for (int i = 0; i < displayedSets.length; i++)
                SizedBox(
                  width: 140,
                  child: TextField(
                    controller: _customSizeControllers[i],
                    decoration: InputDecoration(labelText: displayedSets[i].name, suffixText: '%'),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                    onChanged: (_) => _applyCustomSizes(),
                  ),
                ),
            ],
          ),
        ],
        if (_sizeError != null) ...[
          const SizedBox(height: BiocentralSpacing.xs),
          Text(
            _sizeError!,
            style: BiocentralTypography.helper(context).copyWith(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: BiocentralSpacing.m),
        _buildSetSizeBar(displayedSets, _currentShares(), counts),
        if (counts != null) ..._buildSplitSizeHints(counts, testSet: displayedSets.last, isSubsplit: _isSubsplit),
      ],
    );
  }

  /// One stacked bar with the share of each set, and the number of proteins per set below it
  Widget _buildSetSizeBar(List<SplitSet> sets, List<double> shares, Map<SplitSet, int>? counts) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final NumberFormat numberFormat = NumberFormat.decimalPattern('en_US');
    int flexOf(int i) => max(1, (shares[i] * 1000).round());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(BiocentralRadius.m),
          child: SizedBox(
            height: BiocentralSizes.controlHeight * 0.7,
            child: Row(
              children: [
                for (int i = 0; i < sets.length; i++)
                  Expanded(
                    flex: flexOf(i),
                    child: Container(
                      color: _setColor(sets[i]),
                      alignment: Alignment.center,
                      child: Text(
                        '${(shares[i] * 100).round()} %',
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: textTheme.labelMedium?.copyWith(
                          // Readable on each set colour, taken from the theme
                          color: ThemeData.estimateBrightnessForColor(_setColor(sets[i])) == Brightness.dark
                              ? colors.surface
                              : colors.onSurface,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: BiocentralSpacing.xs),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int i = 0; i < sets.length; i++)
              Expanded(
                flex: flexOf(i),
                child: Text(
                  counts != null ? '${sets[i].name}\n${numberFormat.format(counts[sets[i]])}' : sets[i].name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Baseline of the split, from the training set only: the majority class scored on the test set as a share, or the
  /// training mean scored on the test set as RMSE. Null if it can't be computed
  double? _baselineValue(Map<String, SplitSet>? splitMapping) {
    if (_selectedTargetColumn == null || splitMapping == null) {
      return null;
    }
    final database = context.read<BiocentralDatabaseRepository>().getFromType(_selectedDatabaseType);
    if (database == null) return null;

    final entities = database.entitiesAsMaps();
    final isNumeric = _isColumnNumeric(_selectedTargetColumn!);
    final trainEntities = <Map<String, dynamic>>[];
    final testEntities = <Map<String, dynamic>>[];

    for (final e in entities) {
      final id = e['id']?.toString() ?? '';
      final assignedSet = splitMapping[id];
      if (assignedSet == SplitSet.train || assignedSet == _subsplitSource) {
        trainEntities.add(e);
      } else if (assignedSet == SplitSet.test || assignedSet == _subsplitTarget) {
        testEntities.add(e);
      }
      // SplitSet.member is omitted from baseline prior calculation
    }

    if (trainEntities.isEmpty || testEntities.isEmpty) return null;

    if (isNumeric) {
      final trainVals = trainEntities
          .map((e) => double.tryParse(_getEntityAttribute(e, _selectedTargetColumn!)?.toString() ?? ''))
          .whereType<double>()
          .toList();
      final testVals = testEntities
          .map((e) => double.tryParse(_getEntityAttribute(e, _selectedTargetColumn!)?.toString() ?? ''))
          .whereType<double>()
          .toList();

      if (trainVals.isEmpty || testVals.isEmpty) return null;
      final trainMean = trainVals.reduce((a, b) => a + b) / trainVals.length;
      final testMse = testVals.map((v) => pow(v - trainMean, 2)).reduce((a, b) => a + b) / testVals.length;
      return sqrt(testMse);
    }
    final trainCounts = <String, int>{};
    for (final e in trainEntities) {
      final raw = _getEntityAttribute(e, _selectedTargetColumn!);
      if (raw == null) continue;
      final val = raw.toString().trim();
      if (val.isNotEmpty && val.toLowerCase() != 'null') {
        trainCounts[val] = (trainCounts[val] ?? 0) + 1;
      }
    }
    if (trainCounts.isEmpty) return null;

    final majorityClass = trainCounts.entries.reduce((a, b) => a.value > b.value ? a : b).key;

    int testCorrect = 0;
    int testTotal = 0;
    for (final e in testEntities) {
      final raw = _getEntityAttribute(e, _selectedTargetColumn!);
      if (raw == null) continue;
      final val = raw.toString().trim();
      if (val.isNotEmpty && val.toLowerCase() != 'null') {
        testTotal++;
        if (val == majorityClass) testCorrect++;
      }
    }
    if (testTotal == 0) return null;
    return testCorrect / testTotal;
  }

  String _formatBaseline(double? baseline, bool isNumeric) {
    if (baseline == null) return 'N/A';
    return isNumeric ? 'RMSE: ${baseline.toStringAsFixed(3)}' : 'Acc: ${(baseline * 100).toStringAsFixed(1)}%';
  }

  Widget buildLeakageCard(Map<String, SplitSet>? splitMapping) {
    final ThemeData theme = Theme.of(context);
    final bool isSelected = _selectedTargetColumn != null;
    final bool isNumeric = isSelected && _isColumnNumeric(_selectedTargetColumn!);
    final BootstrappedMetric? splitMetric = _primaryMetric(_splitHbiMetrics, isNumeric);
    final double? baseline = isSelected ? _baselineValue(splitMapping) : null;

    // L-01: no verdict, the split HBI is shown as a benchmark the model should beat
    Widget? info;
    if (!isSelected) {
      info = Text(
        'Choose what your model will predict to check the split for leakage.',
        style: BiocentralTypography.helper(context),
      );
    } else if (!_isEvaluatingHBI && _hbiErrorMessage == null && _seedScanResults != null) {
      info = Text(
        splitMetric == null
            ? 'Seed $_seed was not compared, so there is no leakage check for it.'
            : _benchmarkText(splitMetric, isNumeric),
        style: splitMetric == null ? BiocentralTypography.helper(context) : theme.textTheme.bodyMedium,
      );
    }

    return Container(
      padding: const EdgeInsets.all(BiocentralSpacing.m),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(BiocentralRadius.l),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.analytics_outlined, size: BiocentralSizes.iconSizeSmall, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: BiocentralSpacing.s),
              Flexible(child: Text('Leakage check', style: theme.textTheme.titleSmall)),
              const BiocentralHelpIcon(HelpTexts.leakageCheck),
              const Spacer(),
              if (_isEvaluatingHBI)
                const SizedBox.square(
                  dimension: BiocentralSizes.iconSizeSmall,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          if (info != null) ...[
            const SizedBox(height: BiocentralSpacing.m),
            info,
          ],
          if (_isEvaluatingHBI) ...[
            const SizedBox(height: BiocentralSpacing.s),
            Text(
              'Checking leakage… can take a few minutes for large datasets',
              style: BiocentralTypography.helper(context),
            ),
            if (_hbiProgressMessage != null) Text(_hbiProgressMessage!, style: BiocentralTypography.helper(context)),
          ],
          if (_hbiErrorMessage != null) ...[
            const SizedBox(height: BiocentralSpacing.s),
            Text(
              _hbiErrorMessage!,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: triggerAutoEvaluation, child: const Text('Try again')),
            ),
          ],
          if (isSelected && !_isEvaluatingHBI)
            ExpansionTile(
              title: Text('Show details', style: theme.textTheme.labelLarge),
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: BiocentralSpacing.s),
              shape: const Border(),
              collapsedShape: const Border(),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              children: _buildLeakageDetails(isNumeric, baseline, splitMetric),
            ),
        ],
      ),
    );
  }

  /// The split HBI as a benchmark: how well the most similar training protein predicts the test proteins.
  /// For regression, lower RMSE is better (L-04)
  String _benchmarkText(BootstrappedMetric splitMetric, bool isNumeric) {
    if (isNumeric) {
      return 'A simple similarity lookup already predicts the test proteins with an average error (RMSE) of '
          '${_formatValue(splitMetric.mean, true)}. Your model should reach a lower RMSE than this value.';
    }
    return 'A simple similarity lookup already predicts ${_formatValue(splitMetric.mean, false)} of test proteins '
        'correctly. Your model should beat this value.';
  }

  /// Exact values for experts: baseline, split HBI with the seed comparison, cluster HBI and cluster sizes
  List<Widget> _buildLeakageDetails(bool isNumeric, double? baseline, BootstrappedMetric? splitMetric) {
    final BootstrappedMetric? clusterMetric = _primaryMetric(_clusterHbiMetrics, isNumeric);
    final Map<int, double> seedHbiValues = _seedHbiValues(_seedScanResults, isNumeric);
    return [
      // Nothing random is computed here: for labels it is the majority class of the training set, for numbers the
      // training mean. The title says which of the two, so it cannot be read as a random guess (T9)
      _buildMetricRow(
        title: isNumeric ? 'Mean-value baseline' : 'Majority-class baseline',
        value: _formatBaseline(baseline, isNumeric),
        subtitle: isNumeric
            ? 'Always predicting the average of the training values'
            : 'Always predicting the most common training label',
        help: HelpTexts.baseline,
      ),
      const Divider(height: 14),
      _buildMetricRow(
        title: 'Split HBI (Train → Test)',
        value: _formatMetric(splitMetric, isNumeric),
        // No seed here: the caption under the seed chart below names it and carries the explanation, so the word
        // appears once, where it is explained (T1). No "easy_search" either: a raw MMseqs2 command name says nothing
        // to the reader, and the subtitle answers how the value is produced instead (T1, P-02)
        subtitle: "Each test protein's most similar training protein",
        help: HelpTexts.splitHbi,
      ),
      if (seedHbiValues.length > 1) ...[
        const SizedBox(height: BiocentralSpacing.s),
        _buildSeedDistribution(seedHbiValues, isNumeric),
      ],
      // A random split uses no clustering, so there is no cluster HBI or cluster size distribution
      if (_method == SplitSetGenerationMethod.random) ...[
        const Divider(height: 14),
        Text(
          'Random split: no clustering is used, so there is no cluster HBI.',
          style: BiocentralTypography.helper(context),
        ),
      ] else ...[
        const Divider(height: 14),
        _buildMetricRow(
          title: 'Cluster HBI (Intra-Cluster)',
          value: _formatMetric(clusterMetric, isNumeric),
          // Reads as a pair with the Split HBI subtitle above, without the "rep" shorthand and the arrow (T1, T2)
          subtitle: "Each cluster member's representative",
          help: HelpTexts.clusterHbi,
        ),
        if (_computedClusters != null && _computedClusters!.isNotEmpty) ...[
          const Divider(height: 20),
          // Its own heading instead of a grey line, so the chart is not read as part of the cluster HBI row (T4)
          Text('Cluster sizes', style: Theme.of(context).textTheme.titleSmall),
          Text(
            'How many clusters contain how many proteins.',
            style: BiocentralTypography.helper(context),
          ),
          const SizedBox(height: BiocentralSpacing.s),
          _buildClusterHistogram(_computedClusters!),
        ],
      ],
    ];
  }

  // *** ADVANCED SETTINGS (step 2) ***

  Widget buildAdvancedSettings() {
    final bool anySplitExists = context
            .read<BiocentralDatabaseRepository>()
            .getFromType(_selectedDatabaseType)
            ?.getSetColumns()
            .any((column) => column.detectSplitSets().isNotEmpty) ??
        false;
    final bool canSubsplit = getAvailableSourceSets().isNotEmpty;
    final String subsplitReason = anySplitExists
        ? 'Subsplitting needs a split with one or two sets; existing splits already have three.'
        : 'No split yet. Create a split first.';
    return BiocentralAdvancedSettings(
      changedValues: [
        if (_numSeeds != _defaultNumSeeds) '$_numSeeds seeds compared',
        if (_seedPicked) 'Seed $_seed',
        if (_isSubsplit) 'Subsplit${_subsplitSource != null ? ' ${_subsplitSource!.name}' : ''}',
      ],
      onReset: _resetAdvancedSettings,
      children: [
        // First mention of the seed in the settings, so the explanation belongs here and not only at the chart (T1)
        Row(
          children: [
            Flexible(child: Text('Seeds to compare: $_numSeeds', style: Theme.of(context).textTheme.bodyMedium)),
            const BiocentralHelpIcon(HelpTexts.seed),
          ],
        ),
        Slider(
          value: _numSeeds.toDouble(),
          min: 5,
          max: 30,
          divisions: 25,
          label: '$_numSeeds',
          onChanged: (double value) => setState(() {
            _numSeeds = value.round();
            triggerAutoEvaluation();
          }),
        ),
        Text(
          'The leakage check is run for each seed, and the seed closest to the median is used for the split.',
          style: BiocentralTypography.helper(context),
        ),
        const SizedBox(height: BiocentralSpacing.l),
        Row(
          children: [
            SizedBox(
              width: 160,
              child: TextField(
                controller: _seedController,
                decoration: const InputDecoration(labelText: 'Seed'),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                onChanged: (text) {
                  final int? seed = int.tryParse(text);
                  if (seed != null) {
                    _pickSeed(seed);
                  }
                },
              ),
            ),
            const SizedBox(width: BiocentralSpacing.s),
            BiocentralTooltip(
              // Only seeds that were compared: a rolled seed outside that range is not in the chart and costs its own
              // run of the leakage check. Typing a seed by hand stays unrestricted, to reproduce someone else's
              // split (B2)
              message: 'Random seed from the compared ones',
              child: IconButton(
                onPressed: () => _pickSeed(Random().nextInt(_numSeeds)),
                icon: const Icon(Icons.casino_outlined),
              ),
            ),
          ],
        ),
        const SizedBox(height: BiocentralSpacing.xs),
        Text(
          'Same seed = same split, for reproducibility. Without a seed of your own, the median seed is used.',
          style: BiocentralTypography.helper(context),
        ),
        const SizedBox(height: BiocentralSpacing.l),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Split an existing set further'),
          subtitle: Text(
            canSubsplit ? 'Divide one set of an existing split into two sets.' : subsplitReason,
            style: BiocentralTypography.helper(context),
          ),
          value: _isSubsplit,
          onChanged: canSubsplit || _isSubsplit ? _setSubsplit : null,
        ),
        if (_isSubsplit) ...buildSubsplitSelection(),
      ],
    );
  }

  void _pickSeed(int seed) {
    setState(() {
      _seedPicked = true;
      _setSeed(seed);
    });
    // A seed outside the compared ones is checked on its own
    if (!_seedHbiValues(_seedScanResults, false).containsKey(seed) &&
        !_seedHbiValues(_seedScanResults, true).containsKey(seed)) {
      triggerAutoEvaluation();
    }
  }

  void _setSubsplit(bool subsplit) {
    setState(() {
      _mode = subsplit ? SplitSetGenerationMode.subsplitExisting : SplitSetGenerationMode.generateNew;
      _modePicked = true;
      _availableSourceSets
        ..clear()
        ..addAll(getAvailableSourceSets());
      _splitRatio = SplitRatio.defaultForMode(_mode!);
      _sizePreset = _SetSizePreset.first;
      _sizeError = null;
      applyConfiguratorHierarchy();
    });
  }

  void _resetAdvancedSettings() {
    setState(() {
      _numSeeds = _defaultNumSeeds;
      _seedPicked = false;
      final bool isNumeric = _selectedTargetColumn != null && _isColumnNumeric(_selectedTargetColumn!);
      _setSeed(_medianSeed(_seedScanResults, isNumeric)?.seed ?? 0);
      if (_isSubsplit) {
        _mode = SplitSetGenerationMode.generateNew;
        _splitRatio = SplitRatio.defaultForMode(_mode!);
        _sizePreset = _SetSizePreset.first;
        _sizeError = null;
      }
      applyConfiguratorHierarchy();
    });
  }

  List<Widget> buildSubsplitSelection() {
    final List<SplitSet> sourceSets =
        (_availableSourceSets[_selectedSetColumn] ?? {}).where((SplitSet set) => set.isPartition).toList();
    final List<SplitSet> newSetNames =
        SplitSet.values.where((set) => set != _subsplitSource && set.isPartition).toList();
    return [
      const SizedBox(height: BiocentralSpacing.s),
      BiocentralDropdownMenu<BiocentralDatabaseColumn>(
        label: const Text('Split column'),
        initialSelection: _selectedSetColumn,
        dropdownMenuEntries: _availableSourceSets.keys
            .map((column) => DropdownMenuEntry<BiocentralDatabaseColumn>(value: column, label: column.name))
            .toList(),
        onSelected: (BiocentralDatabaseColumn? value) => setState(() {
          _selectedSetColumn = value;
          applyConfiguratorHierarchy();
        }),
      ),
      if (_selectedSetColumn != null) ...[
        const SizedBox(height: BiocentralSpacing.m),
        BiocentralDropdownMenu<SplitSet>(
          label: const Text('Set to split'),
          initialSelection: _subsplitSource,
          dropdownMenuEntries:
              sourceSets.map((SplitSet set) => DropdownMenuEntry<SplitSet>(value: set, label: set.name)).toList(),
          onSelected: (SplitSet? value) => setState(() {
            _subsplitSource = value;
            applyConfiguratorHierarchy();
          }),
        ),
      ],
      if (_subsplitSource != null) ...[
        const SizedBox(height: BiocentralSpacing.m),
        BiocentralDropdownMenu<SplitSet>(
          label: const Text('Name of the new set'),
          initialSelection: _subsplitTarget,
          dropdownMenuEntries:
              newSetNames.map((SplitSet set) => DropdownMenuEntry<SplitSet>(value: set, label: set.name)).toList(),
          onSelected: (SplitSet? value) => setState(() {
            _subsplitTarget = value;
            applyConfiguratorHierarchy();
          }),
        ),
      ],
    ];
  }

  // *** DATA PREVIEW ***

  /// A few proteins with ID, target and the set they will land in (only step 2, see W6)
  Widget buildDataPreview(Map<String, SplitSet>? splitMapping, {bool showTitle = true}) {
    final ThemeData theme = Theme.of(context);
    final List<Map<String, dynamic>> entities =
        context.read<BiocentralDatabaseRepository>().getFromType(_selectedDatabaseType)?.entitiesAsMaps() ?? [];
    final List<Map<String, dynamic>> rows = entities.take(_previewRows).toList();
    final bool splitStep = _step == _splitStep;
    final String? target = _selectedTargetColumn;
    final TextStyle? cellStyle = theme.textTheme.bodySmall;
    final TextStyle? headerStyle = theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    /// Members are not part of the split, so their row recedes against the rows that are (T2)
    bool isMember(Map<String, dynamic> entity) =>
        splitStep && splitMapping?[entity['id']?.toString() ?? ''] == SplitSet.member;

    TextStyle? styleFor(Map<String, dynamic> entity) =>
        isMember(entity) ? cellStyle?.copyWith(color: theme.colorScheme.onSurfaceVariant) : cellStyle;

    Widget newColumnCell(Map<String, dynamic> entity) {
      final String id = entity['id']?.toString() ?? '';
      if (splitStep) {
        final SplitSet? set = splitMapping?[id];
        if (set == null) {
          return Text('–', style: cellStyle);
        }
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: BiocentralSpacing.s,
              height: BiocentralSpacing.s,
              decoration: BoxDecoration(color: _setColor(set), shape: BoxShape.circle),
            ),
            const SizedBox(width: BiocentralSpacing.xs),
            Flexible(child: Text(set.name, style: styleFor(entity), overflow: TextOverflow.ellipsis)),
          ],
        );
      }
      final String value = switch (_method) {
        SplitSetGenerationMethod.existingCluster when _selectedClusterColumn != null =>
          _getEntityAttribute(entity, _selectedClusterColumn!)?.toString() ?? '–',
        SplitSetGenerationMethod.newCluster => 'after clustering',
        _ => '–',
      };
      return Text(value, style: cellStyle, overflow: TextOverflow.ellipsis);
    }

    Widget cell(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(vertical: BiocentralSpacing.xs, horizontal: BiocentralSpacing.xxs),
          child: child,
        );

    return Container(
      padding: const EdgeInsets.all(BiocentralSpacing.m),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(BiocentralRadius.l),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showTitle) Text('Data preview', style: theme.textTheme.titleSmall),
          Text(
            'First ${min(_previewRows, entities.length)} of '
            '${NumberFormat.decimalPattern('en_US').format(entities.length)} proteins',
            style: BiocentralTypography.helper(context),
          ),
          const SizedBox(height: BiocentralSpacing.s),
          Table(
            columnWidths: {
              0: const FlexColumnWidth(3),
              if (target != null) 1: const FlexColumnWidth(2),
              (target != null ? 2 : 1): const FlexColumnWidth(3),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: theme.colorScheme.outlineVariant))),
                children: [
                  cell(Text('ID', style: headerStyle)),
                  if (target != null) cell(Text(target, style: headerStyle, overflow: TextOverflow.ellipsis)),
                  cell(Text(splitStep ? 'Set' : 'Cluster', style: headerStyle)),
                ],
              ),
              for (final entity in rows)
                TableRow(
                  children: [
                    cell(Text(entity['id']?.toString() ?? '', style: styleFor(entity), overflow: TextOverflow.ellipsis)),
                    if (target != null)
                      cell(
                        Text(
                          _getEntityAttribute(entity, target)?.toString() ?? '',
                          style: styleFor(entity),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    cell(newColumnCell(entity)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  dynamic _getEntityAttribute(Map<String, dynamic> entity, String columnName) {
    if (entity.containsKey(columnName)) return entity[columnName];
    final attributes = entity['attributes'] as Map<String, dynamic>?;
    return attributes?[columnName];
  }

  bool _isColumnNumeric(String columnName) {
    final database = context.read<BiocentralDatabaseRepository>().getFromType(_selectedDatabaseType);
    if (database == null) return false;

    final sample = database.entitiesAsMaps();
    int nonNullCount = 0;

    for (final entity in sample) {
      final rawVal = _getEntityAttribute(entity, columnName);
      if (rawVal == null) continue;
      final str = rawVal.toString().trim();
      if (str.isEmpty || str.toLowerCase() == 'null' || str.toLowerCase() == 'nan') continue;

      nonNullCount++;
      if (double.tryParse(str) == null) {
        return false; // Found a text label -> Classification
      }
    }
    // Only numeric if we actually parsed numbers
    return nonNullCount > 0;
  }

  String _formatValue(num value, bool isNumeric) {
    return isNumeric ? value.toStringAsFixed(3) : '${(value * 100).toStringAsFixed(1)}%';
  }

  String _formatMetric(BootstrappedMetric? metric, bool isNumeric) {
    if (metric == null) return 'N/A';
    return '${_formatValue(metric.mean, isNumeric)} '
        '[${_formatValue(metric.lower, isNumeric)}, ${_formatValue(metric.upper, isNumeric)}]';
  }

  Widget _buildClusterHistogram(Map<String, List<String>> clusters) {
    // Generate cluster size frequency bins: 1, 2-5, 6-10, 11-20, >20
    final sizes = clusters.values.map((m) => m.length).toList();
    final bins = <String, int>{
      '1': sizes.where((s) => s == 1).length,
      '2–5': sizes.where((s) => s >= 2 && s <= 5).length,
      '6–10': sizes.where((s) => s >= 6 && s <= 10).length,
      '11–20': sizes.where((s) => s >= 11 && s <= 20).length,
      '>20': sizes.where((s) => s > 20).length,
    };
    final maxCount = bins.values.fold<int>(1, (prev, curr) => curr > prev ? curr : prev);
    final TextStyle axisStyle = BiocentralTypography.helper(context);

    final Widget bars = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: bins.entries.map((entry) {
        final double barHeight = (entry.value / maxCount) * 50.0;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${entry.value}', style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: 2),
                Container(
                  height: barHeight.clamp(4.0, 50.0),
                  decoration: BoxDecoration(
                    color: context.bioColors.plotSeries.first,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 4),
                Text(entry.key, style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w400, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        );
      }).toList(),
    );

    // Without its axes the chart was read as "number of proteins" rather than "number of clusters" (T4)
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Number of clusters', style: axisStyle),
        const SizedBox(height: BiocentralSpacing.xs),
        bars,
        const SizedBox(height: BiocentralSpacing.xs),
        Text('Proteins per cluster', style: axisStyle, textAlign: TextAlign.center),
      ],
    );
  }

  Widget _buildMetricRow({
    required String title,
    required String value,
    required String subtitle,
    bool isPending = false,
    HelpText? help,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (help != null) BiocentralHelpIcon(help),
                ],
              ),
            ),
            Text(
              value,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: isPending ? context.bioColors.warning : null,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 1),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w400, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  /// Split HBI of every scanned seed as bars sorted by value. Tapping a bar selects that seed
  Widget _buildSeedDistribution(Map<int, double> seedHbiValues, bool isNumeric) {
    final sorted = seedHbiValues.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    final minValue = sorted.first.value;
    final range = sorted.last.value - minValue;
    final MedianSeedSelection? median = _medianSeed(_seedScanResults, isNumeric);
    final bool isMedianSeed = median?.seed == _seed;
    // Several seeds can reach the median value, and the chart then shows a row of equally high bars. Saying so is
    // what keeps the highlight from looking misplaced (B1)
    final String sharedNote = isMedianSeed && (median?.sharedBy ?? 1) > 1
        ? '${median!.sharedBy - 1} other seeds reached the same value. '
        : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 50,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: sorted.map((entry) {
              final double barHeight = range == 0 ? 25.0 : 6.0 + (entry.value - minValue) / range * 44.0;
              return Expanded(
                child: Tooltip(
                  message: 'Seed ${entry.key}: ${_formatValue(entry.value, isNumeric)}',
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _seedPicked = true;
                      _setSeed(entry.key);
                    }),
                    child: Container(
                      height: barHeight,
                      margin: const EdgeInsets.symmetric(horizontal: 1.0),
                      decoration: BoxDecoration(
                        color: entry.key == _seed
                            ? context.bioColors.plotSeries[1]
                            : context.bioColors.plotSeries.first.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 4),
        // The "?" follows the text directly, so it reads as part of this caption
        Text.rich(
          TextSpan(
            text: 'Seed $_seed ${isMedianSeed ? '(median)' : '(manually selected)'} of ${sorted.length} seeds, '
                'range ${_formatValue(minValue, isNumeric)} – ${_formatValue(sorted.last.value, isNumeric)}. '
                '${sharedNote}Tap a bar to use another seed.',
            children: const [
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: BiocentralHelpIcon(HelpTexts.seed),
              ),
            ],
          ),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w400, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  List<Widget> _buildSplitSizeHints(Map<SplitSet, int> counts, {required SplitSet testSet, required bool isSubsplit}) {
    final hintStyle = BiocentralTypography.helper(context);
    final isClusterSplit = _method != SplitSetGenerationMethod.random;
    final unitName = isClusterSplit ? 'cluster representatives' : 'sequences';
    final nUnits = counts.entries.where((entry) => entry.key.isPartition).fold(0, (sum, entry) => sum + entry.value);
    final nTest = counts[testSet]!;
    final recommended = SplitRatio.recommendFor(nUnits, minTest: _minTestSequences);

    return [
      if (isClusterSplit && counts[SplitSet.member]! > 0)
        Padding(
          padding: const EdgeInsets.only(top: 8.0),
          // What happens to the members, not only that they are left out of the split (T5), with the help icon on
          // the first mention of members (T2)
          child: Row(
            children: [
              Flexible(
                child: Text(
                  '+ ${NumberFormat.decimalPattern('en_US').format(counts[SplitSet.member])} cluster members '
                      '(only representatives are split; members follow them)',
                  style: hintStyle,
                ),
              ),
              const BiocentralHelpIcon(HelpTexts.clusterMembers),
            ],
          ),
        ),
      if (nTest < _minTestSequences)
        Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Text(
            '${testSet.name} set: $nTest $unitName (${(nTest / max(nUnits, 1) * 100).round()}%), '
            'at least $_minTestSequences recommended for reliable evaluation.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.bioColors.warning),
          ),
        ),
      if (!isSubsplit)
        Row(
          children: [
            Expanded(
              child: Text(
                'Recommended for $nUnits $unitName: ${_formatRatio(recommended)}',
                style: hintStyle,
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _applyRatio(recommended)),
              child: const Text('Apply'),
            ),
          ],
        ),
    ];
  }

  String _formatRatio(SplitRatio ratio) {
    final (train, val, test) = ratio.full;
    String percent(double r) => (r * 100).toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
    return '${percent(train)}/${percent(val)}/${percent(test)}';
  }
}
