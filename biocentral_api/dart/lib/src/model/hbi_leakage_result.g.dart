// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'hbi_leakage_result.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$HBILeakageResult extends HBILeakageResult {
  @override
  final BuiltList<BootstrappedMetric> clusterMetrics;
  @override
  final BuiltMap<String, BuiltList<String>>? clusters;
  @override
  final BuiltList<SeedHBIResult> seedResults;

  factory _$HBILeakageResult(
          [void Function(HBILeakageResultBuilder)? updates]) =>
      (HBILeakageResultBuilder()..update(updates))._build();

  _$HBILeakageResult._(
      {required this.clusterMetrics, this.clusters, required this.seedResults})
      : super._();
  @override
  HBILeakageResult rebuild(void Function(HBILeakageResultBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  HBILeakageResultBuilder toBuilder() =>
      HBILeakageResultBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is HBILeakageResult &&
        clusterMetrics == other.clusterMetrics &&
        clusters == other.clusters &&
        seedResults == other.seedResults;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, clusterMetrics.hashCode);
    _$hash = $jc(_$hash, clusters.hashCode);
    _$hash = $jc(_$hash, seedResults.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'HBILeakageResult')
          ..add('clusterMetrics', clusterMetrics)
          ..add('clusters', clusters)
          ..add('seedResults', seedResults))
        .toString();
  }
}

class HBILeakageResultBuilder
    implements Builder<HBILeakageResult, HBILeakageResultBuilder> {
  _$HBILeakageResult? _$v;

  ListBuilder<BootstrappedMetric>? _clusterMetrics;
  ListBuilder<BootstrappedMetric> get clusterMetrics =>
      _$this._clusterMetrics ??= ListBuilder<BootstrappedMetric>();
  set clusterMetrics(ListBuilder<BootstrappedMetric>? clusterMetrics) =>
      _$this._clusterMetrics = clusterMetrics;

  MapBuilder<String, BuiltList<String>>? _clusters;
  MapBuilder<String, BuiltList<String>> get clusters =>
      _$this._clusters ??= MapBuilder<String, BuiltList<String>>();
  set clusters(MapBuilder<String, BuiltList<String>>? clusters) =>
      _$this._clusters = clusters;

  ListBuilder<SeedHBIResult>? _seedResults;
  ListBuilder<SeedHBIResult> get seedResults =>
      _$this._seedResults ??= ListBuilder<SeedHBIResult>();
  set seedResults(ListBuilder<SeedHBIResult>? seedResults) =>
      _$this._seedResults = seedResults;

  HBILeakageResultBuilder() {
    HBILeakageResult._defaults(this);
  }

  HBILeakageResultBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _clusterMetrics = $v.clusterMetrics.toBuilder();
      _clusters = $v.clusters?.toBuilder();
      _seedResults = $v.seedResults.toBuilder();
      _$v = null;
    }
    return this;
  }

  @override
  void replace(HBILeakageResult other) {
    _$v = other as _$HBILeakageResult;
  }

  @override
  void update(void Function(HBILeakageResultBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  HBILeakageResult build() => _build();

  _$HBILeakageResult _build() {
    _$HBILeakageResult _$result;
    try {
      _$result = _$v ??
          _$HBILeakageResult._(
            clusterMetrics: clusterMetrics.build(),
            clusters: _clusters?.build(),
            seedResults: seedResults.build(),
          );
    } catch (_) {
      late String _$failedField;
      try {
        _$failedField = 'clusterMetrics';
        clusterMetrics.build();
        _$failedField = 'clusters';
        _clusters?.build();
        _$failedField = 'seedResults';
        seedResults.build();
      } catch (e) {
        throw BuiltValueNestedFieldError(
            r'HBILeakageResult', _$failedField, e.toString());
      }
      rethrow;
    }
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
