//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_collection/built_collection.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'create_dismissal_dto.g.dart';

/// CreateDismissalDto
///
/// Properties:
/// * [mediaItemIDs] - The IDs of the images that are not duplicates.
@BuiltValue()
abstract class CreateDismissalDto implements Built<CreateDismissalDto, CreateDismissalDtoBuilder> {
  /// The IDs of the images that are not duplicates.
  @BuiltValueField(wireName: r'mediaItemIDs')
  BuiltList<String> get mediaItemIDs;

  CreateDismissalDto._();

  factory CreateDismissalDto([void updates(CreateDismissalDtoBuilder b)]) = _$CreateDismissalDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(CreateDismissalDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<CreateDismissalDto> get serializer => _$CreateDismissalDtoSerializer();
}

class _$CreateDismissalDtoSerializer implements PrimitiveSerializer<CreateDismissalDto> {
  @override
  final Iterable<Type> types = const [CreateDismissalDto, _$CreateDismissalDto];

  @override
  final String wireName = r'CreateDismissalDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    CreateDismissalDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'mediaItemIDs';
    yield serializers.serialize(
      object.mediaItemIDs,
      specifiedType: const FullType(BuiltList, [FullType(String)]),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    CreateDismissalDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required CreateDismissalDtoBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'mediaItemIDs':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(BuiltList, [FullType(String)]),
          ) as BuiltList<String>;
          result.mediaItemIDs.replace(valueDes);
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  CreateDismissalDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = CreateDismissalDtoBuilder();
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

