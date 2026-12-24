//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:openapi/src/model/media_item_dto.dart';
import 'package:built_collection/built_collection.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'media_page_dto.g.dart';

/// MediaPageDto
///
/// Properties:
/// * [items] - The media items on this page.
/// * [total] - The number of media items on all pages together.
/// * [nextCursor] - Pass this to get the next page. Null on the last page.
@BuiltValue()
abstract class MediaPageDto implements Built<MediaPageDto, MediaPageDtoBuilder> {
  /// The media items on this page.
  @BuiltValueField(wireName: r'items')
  BuiltList<MediaItemDto> get items;

  /// The number of media items on all pages together.
  @BuiltValueField(wireName: r'total')
  num get total;

  /// Pass this to get the next page. Null on the last page.
  @BuiltValueField(wireName: r'nextCursor')
  String? get nextCursor;

  MediaPageDto._();

  factory MediaPageDto([void updates(MediaPageDtoBuilder b)]) = _$MediaPageDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(MediaPageDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<MediaPageDto> get serializer => _$MediaPageDtoSerializer();
}

class _$MediaPageDtoSerializer implements PrimitiveSerializer<MediaPageDto> {
  @override
  final Iterable<Type> types = const [MediaPageDto, _$MediaPageDto];

  @override
  final String wireName = r'MediaPageDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    MediaPageDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'items';
    yield serializers.serialize(
      object.items,
      specifiedType: const FullType(BuiltList, [FullType(MediaItemDto)]),
    );
    yield r'total';
    yield serializers.serialize(
      object.total,
      specifiedType: const FullType(num),
    );
    yield r'nextCursor';
    yield object.nextCursor == null ? null : serializers.serialize(
      object.nextCursor,
      specifiedType: const FullType.nullable(String),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    MediaPageDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required MediaPageDtoBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'items':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(BuiltList, [FullType(MediaItemDto)]),
          ) as BuiltList<MediaItemDto>;
          result.items.replace(valueDes);
          break;
        case r'total':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(num),
          ) as num;
          result.total = valueDes;
          break;
        case r'nextCursor':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType.nullable(String),
          ) as String?;
          if (valueDes == null) continue;
          result.nextCursor = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  MediaPageDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = MediaPageDtoBuilder();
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

