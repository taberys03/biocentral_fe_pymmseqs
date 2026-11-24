//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_collection/built_collection.dart';
import 'package:biocentral_api/src/model/bootstrapped_metric.dart';
import 'package:biocentral_api/src/model/seed_hbi_result.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'hbi_leakage_result.g.dart';

/// HBILeakageResult
///
/// Properties:
/// * [clusterMetrics] - Cluster HBI (cluster representative -> member)
/// * [clusters] - Clusters computed for the request (rep_id -> members), if it asked for a new clustering
/// * [seedResults] - Split HBI per seed, empty if no splits were sent
@BuiltValue()
abstract class HBILeakageResult implements Built<HBILeakageResult, HBILeakageResultBuilder> {
  /// Cluster HBI (cluster representative -> member)
  @BuiltValueField(wireName: r'cluster_metrics')
  BuiltList<BootstrappedMetric> get clusterMetrics;

  /// Clusters computed for the request (rep_id -> members), if it asked for a new clustering
  @BuiltValueField(wireName: r'clusters')
  BuiltMap<String, BuiltList<String>>? get clusters;

  /// Split HBI per seed, empty if no splits were sent
  @BuiltValueField(wireName: r'seed_results')
  BuiltList<SeedHBIResult> get seedResults;

  HBILeakageResult._();

  factory HBILeakageResult([void updates(HBILeakageResultBuilder b)]) = _$HBILeakageResult;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(HBILeakageResultBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<HBILeakageResult> get serializer => _$HBILeakageResultSerializer();
}

class _$HBILeakageResultSerializer implements PrimitiveSerializer<HBILeakageResult> {
  @override
  final Iterable<Type> types = const [HBILeakageResult, _$HBILeakageResult];

  @override
  final String wireName = r'HBILeakageResult';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    HBILeakageResult object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'cluster_metrics';
    yield serializers.serialize(
      object.clusterMetrics,
      specifiedType: const FullType(BuiltList, [FullType(BootstrappedMetric)]),
    );
    if (object.clusters != null) {
      yield r'clusters';
      yield serializers.serialize(
        object.clusters,
        specifiedType: const FullType.nullable(BuiltMap, [FullType(String), FullType(BuiltList, [FullType(String)])]),
      );
    }
    yield r'seed_results';
    yield serializers.serialize(
      object.seedResults,
      specifiedType: const FullType(BuiltList, [FullType(SeedHBIResult)]),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    HBILeakageResult object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required HBILeakageResultBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'cluster_metrics':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(BuiltList, [FullType(BootstrappedMetric)]),
          ) as BuiltList<BootstrappedMetric>;
          result.clusterMetrics.replace(valueDes);
          break;
        case r'clusters':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType.nullable(BuiltMap, [FullType(String), FullType(BuiltList, [FullType(String)])]),
          ) as BuiltMap<String, BuiltList<String>>?;
          if (valueDes == null) continue;
          result.clusters.replace(valueDes);
          break;
        case r'seed_results':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(BuiltList, [FullType(SeedHBIResult)]),
          ) as BuiltList<SeedHBIResult>;
          result.seedResults.replace(valueDes);
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  HBILeakageResult deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = HBILeakageResultBuilder();
    final serializedList = (serialized as Iterable<Object?>).toList();
    final unhandled = <Object?>[];
    _deserializeProperties(
      serializers,
      serialized,
      specifiedType: specifiedType,
      serializedList: serializedList,
      unhandled: unhandled,
      result: result,
    );
    return result.build();
  }
}


