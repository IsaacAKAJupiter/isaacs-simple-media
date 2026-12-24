//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:openapi/src/model/duplicate_image_dto.dart';
import 'package:built_collection/built_collection.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'duplicate_group_dto.g.dart';

/// DuplicateGroupDto
///
/// Properties:
/// * [images] - The similar images, with the best quality one first.
@BuiltValue()
abstract class DuplicateGroupDto implements Built<DuplicateGroupDto, DuplicateGroupDtoBuilder> {
  /// The similar images, with the best quality one first.
  @BuiltValueField(wireName: r'images')
  BuiltList<DuplicateImageDto> get images;

  DuplicateGroupDto._();

  factory DuplicateGroupDto([void updates(DuplicateGroupDtoBuilder b)]) = _$DuplicateGroupDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(DuplicateGroupDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<DuplicateGroupDto> get serializer => _$DuplicateGroupDtoSerializer();
}

class _$DuplicateGroupDtoSerializer implements PrimitiveSerializer<DuplicateGroupDto> {
  @override
  final Iterable<Type> types = const [DuplicateGroupDto, _$DuplicateGroupDto];

  @override
  final String wireName = r'DuplicateGroupDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    DuplicateGroupDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'images';
    yield serializers.serialize(
      object.images,
      specifiedType: const FullType(BuiltList, [FullType(DuplicateImageDto)]),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    DuplicateGroupDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required DuplicateGroupDtoBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'images':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(BuiltList, [FullType(DuplicateImageDto)]),
          ) as BuiltList<DuplicateImageDto>;
          result.images.replace(valueDes);
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  DuplicateGroupDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = DuplicateGroupDtoBuilder();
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

