//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:openapi/src/model/media_item_dto.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'duplicate_image_dto.g.dart';

/// DuplicateImageDto
///
/// Properties:
/// * [item] - The image, with its categories.
/// * [width] - The width of the image in pixels.
/// * [height] - The height of the image in pixels.
@BuiltValue()
abstract class DuplicateImageDto implements Built<DuplicateImageDto, DuplicateImageDtoBuilder> {
  /// The image, with its categories.
  @BuiltValueField(wireName: r'item')
  MediaItemDto get item;

  /// The width of the image in pixels.
  @BuiltValueField(wireName: r'width')
  num get width;

  /// The height of the image in pixels.
  @BuiltValueField(wireName: r'height')
  num get height;

  DuplicateImageDto._();

  factory DuplicateImageDto([void updates(DuplicateImageDtoBuilder b)]) = _$DuplicateImageDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(DuplicateImageDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<DuplicateImageDto> get serializer => _$DuplicateImageDtoSerializer();
}

class _$DuplicateImageDtoSerializer implements PrimitiveSerializer<DuplicateImageDto> {
  @override
  final Iterable<Type> types = const [DuplicateImageDto, _$DuplicateImageDto];

  @override
  final String wireName = r'DuplicateImageDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    DuplicateImageDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'item';
    yield serializers.serialize(
      object.item,
      specifiedType: const FullType(MediaItemDto),
    );
    yield r'width';
    yield serializers.serialize(
      object.width,
      specifiedType: const FullType(num),
    );
    yield r'height';
    yield serializers.serialize(
      object.height,
      specifiedType: const FullType(num),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    DuplicateImageDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required DuplicateImageDtoBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'item':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(MediaItemDto),
          ) as MediaItemDto;
          result.item.replace(valueDes);
          break;
        case r'width':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(num),
          ) as num;
          result.width = valueDes;
          break;
        case r'height':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(num),
          ) as num;
          result.height = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  DuplicateImageDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = DuplicateImageDtoBuilder();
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

