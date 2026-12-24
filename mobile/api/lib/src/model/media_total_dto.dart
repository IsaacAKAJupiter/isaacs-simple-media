//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'media_total_dto.g.dart';

/// MediaTotalDto
///
/// Properties:
/// * [count] - The number of media items.
/// * [size] - The size of their files in bytes.
@BuiltValue()
abstract class MediaTotalDto implements Built<MediaTotalDto, MediaTotalDtoBuilder> {
  /// The number of media items.
  @BuiltValueField(wireName: r'count')
  num get count;

  /// The size of their files in bytes.
  @BuiltValueField(wireName: r'size')
  num get size;

  MediaTotalDto._();

  factory MediaTotalDto([void updates(MediaTotalDtoBuilder b)]) = _$MediaTotalDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(MediaTotalDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<MediaTotalDto> get serializer => _$MediaTotalDtoSerializer();
}

class _$MediaTotalDtoSerializer implements PrimitiveSerializer<MediaTotalDto> {
  @override
  final Iterable<Type> types = const [MediaTotalDto, _$MediaTotalDto];

  @override
  final String wireName = r'MediaTotalDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    MediaTotalDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'count';
    yield serializers.serialize(
      object.count,
      specifiedType: const FullType(num),
    );
    yield r'size';
    yield serializers.serialize(
      object.size,
      specifiedType: const FullType(num),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    MediaTotalDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required MediaTotalDtoBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'count':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(num),
          ) as num;
          result.count = valueDes;
          break;
        case r'size':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(num),
          ) as num;
          result.size = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  MediaTotalDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = MediaTotalDtoBuilder();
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

