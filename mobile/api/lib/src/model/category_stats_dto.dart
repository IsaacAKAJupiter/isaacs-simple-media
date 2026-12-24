//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'category_stats_dto.g.dart';

/// CategoryStatsDto
///
/// Properties:
/// * [count] - The number of media items.
/// * [size] - The size of their files in bytes.
/// * [id] - The ID of the category.
/// * [name] - The name of the category.
@BuiltValue()
abstract class CategoryStatsDto implements Built<CategoryStatsDto, CategoryStatsDtoBuilder> {
  /// The number of media items.
  @BuiltValueField(wireName: r'count')
  num get count;

  /// The size of their files in bytes.
  @BuiltValueField(wireName: r'size')
  num get size;

  /// The ID of the category.
  @BuiltValueField(wireName: r'id')
  String get id;

  /// The name of the category.
  @BuiltValueField(wireName: r'name')
  String get name;

  CategoryStatsDto._();

  factory CategoryStatsDto([void updates(CategoryStatsDtoBuilder b)]) = _$CategoryStatsDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(CategoryStatsDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<CategoryStatsDto> get serializer => _$CategoryStatsDtoSerializer();
}

class _$CategoryStatsDtoSerializer implements PrimitiveSerializer<CategoryStatsDto> {
  @override
  final Iterable<Type> types = const [CategoryStatsDto, _$CategoryStatsDto];

  @override
  final String wireName = r'CategoryStatsDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    CategoryStatsDto object, {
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
    yield r'id';
    yield serializers.serialize(
      object.id,
      specifiedType: const FullType(String),
    );
    yield r'name';
    yield serializers.serialize(
      object.name,
      specifiedType: const FullType(String),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    CategoryStatsDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required CategoryStatsDtoBuilder result,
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
        case r'id':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.id = valueDes;
          break;
        case r'name':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(String),
          ) as String;
          result.name = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  CategoryStatsDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = CategoryStatsDtoBuilder();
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

