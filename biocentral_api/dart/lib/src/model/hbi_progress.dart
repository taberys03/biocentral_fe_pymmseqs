//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'hbi_progress.g.dart';

/// HBIProgress
///
/// Properties:
/// * [phase] - Current step: clustering, search or seeds
/// * [message] - Readable description of the current step
/// * [current] - Finished units of the current step
/// * [total] - Total units of the current step
@BuiltValue()
abstract class HBIProgress implements Built<HBIProgress, HBIProgressBuilder> {
  /// Current step: clustering, search or seeds
  @BuiltValueField(wireName: r'phase')
  String get phase;

  /// Readable description of the current step
  @BuiltValueField(wireName: r'message')
  String get message;

  /// Finished units of the current step
  @BuiltValueField(wireName: r'current')
  int get current;

  /// Total units of the current step
  @BuiltValueField(wireName: r'total')
  int get total;

  HBIProgress._();

  factory HBIProgress([void updates(HBIProgressBuilder b)]) = _$HBIProgress;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(HBIProgressBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<HBIProgress> get serializer => _$HBIProgressSerializer();
}

class _$HBIProgressSerializer implements PrimitiveSerializer<HBIProgress> {
  @override
  final Iterable<Type> types = const [HBIProgress, _$HBIProgress];

  @override
  final String wireName = r'HBIProgress';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    HBIProgress object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'phase';
    yield serializers.serialize(
      object.phase,
      specifiedType: const FullType(String),
    );
    yield r'message';
    yield serializers.serialize(
      object.message,
      specifiedType: const FullType(String),
    );
    yield r'current';
    yield serializers.serialize(
      object.current,
      specifiedType: const FullType(int),
    );
    yield r'total';
    yield serializers.serialize(
      object.total,
      specifiedType: const FullType(int),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    HBIProgress object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required HBIProgressBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'phase':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.phase = valueDes;
          break;
        case r'message':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.message = valueDes;
          break;
        case r'current':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(int),
          ) as int;
          result.current = valueDes;
          break;
        case r'total':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(int),
          ) as int;
          result.total = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  HBIProgress deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = HBIProgressBuilder();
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


