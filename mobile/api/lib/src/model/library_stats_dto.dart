//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:openapi/src/model/category_stats_dto.dart';
import 'package:openapi/src/model/media_total_dto.dart';
import 'package:built_collection/built_collection.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'library_stats_dto.g.dart';

/// LibraryStatsDto
///
/// Properties:
/// * [images] - The images that are not in the trash.
/// * [videos] - The videos that are not in the trash.
/// * [trash] - The media in the trash. The size includes everything that was made from it, so it is what emptying the trash frees.
/// * [generatedSize] - The size of the thumbnails and streaming copies of media that is not in the trash, in bytes.
/// * [totalSize] - Everything above together, in bytes.
/// * [diskFree] - The space left where media is stored, in bytes. Null if unknown.
/// * [categories] - All categories, largest first. Media in several categories counts for each of them.
/// * [uncategorised] - The media that is in no category.
@BuiltValue()
abstract class LibraryStatsDto implements Built<LibraryStatsDto, LibraryStatsDtoBuilder> {
  /// The images that are not in the trash.
  @BuiltValueField(wireName: r'images')
  MediaTotalDto get images;

  /// The videos that are not in the trash.
  @BuiltValueField(wireName: r'videos')
  MediaTotalDto get videos;

  /// The media in the trash. The size includes everything that was made from it, so it is what emptying the trash frees.
  @BuiltValueField(wireName: r'trash')
  MediaTotalDto get trash;

  /// The size of the thumbnails and streaming copies of media that is not in the trash, in bytes.
  @BuiltValueField(wireName: r'generatedSize')
  num get generatedSize;

  /// Everything above together, in bytes.
  @BuiltValueField(wireName: r'totalSize')
  num get totalSize;

  /// The space left where media is stored, in bytes. Null if unknown.
  @BuiltValueField(wireName: r'diskFree')
  num? get diskFree;

  /// All categories, largest first. Media in several categories counts for each of them.
  @BuiltValueField(wireName: r'categories')
  BuiltList<CategoryStatsDto> get categories;

  /// The media that is in no category.
  @BuiltValueField(wireName: r'uncategorised')
  MediaTotalDto get uncategorised;

  LibraryStatsDto._();

  factory LibraryStatsDto([void updates(LibraryStatsDtoBuilder b)]) = _$LibraryStatsDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(LibraryStatsDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<LibraryStatsDto> get serializer => _$LibraryStatsDtoSerializer();
}

class _$LibraryStatsDtoSerializer implements PrimitiveSerializer<LibraryStatsDto> {
  @override
  final Iterable<Type> types = const [LibraryStatsDto, _$LibraryStatsDto];

  @override
  final String wireName = r'LibraryStatsDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    LibraryStatsDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'images';
    yield serializers.serialize(
      object.images,
      specifiedType: const FullType(MediaTotalDto),
    );
    yield r'videos';
    yield serializers.serialize(
      object.videos,
      specifiedType: const FullType(MediaTotalDto),
    );
    yield r'trash';
    yield serializers.serialize(
      object.trash,
      specifiedType: const FullType(MediaTotalDto),
    );
    yield r'generatedSize';
    yield serializers.serialize(
      object.generatedSize,
      specifiedType: const FullType(num),
    );
    yield r'totalSize';
    yield serializers.serialize(
      object.totalSize,
      specifiedType: const FullType(num),
    );
    yield r'diskFree';
    yield object.diskFree == null ? null : serializers.serialize(
      object.diskFree,
      specifiedType: const FullType.nullable(num),
    );
    yield r'categories';
    yield serializers.serialize(
      object.categories,
      specifiedType: const FullType(BuiltList, [FullType(CategoryStatsDto)]),
    );
    yield r'uncategorised';
    yield serializers.serialize(
      object.uncategorised,
      specifiedType: const FullType(MediaTotalDto),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    LibraryStatsDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required LibraryStatsDtoBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'images':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(MediaTotalDto),
          ) as MediaTotalDto;
          result.images.replace(valueDes);
          break;
        case r'videos':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(MediaTotalDto),
          ) as MediaTotalDto;
          result.videos.replace(valueDes);
          break;
        case r'trash':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(MediaTotalDto),
          ) as MediaTotalDto;
          result.trash.replace(valueDes);
          break;
        case r'generatedSize':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(num),
          ) as num;
          result.generatedSize = valueDes;
          break;
        case r'totalSize':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(num),
          ) as num;
          result.totalSize = valueDes;
          break;
        case r'diskFree':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType.nullable(num),
          ) as num?;
          if (valueDes == null) continue;
          result.diskFree = valueDes;
          break;
        case r'categories':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(BuiltList, [FullType(CategoryStatsDto)]),
          ) as BuiltList<CategoryStatsDto>;
          result.categories.replace(valueDes);
          break;
        case r'uncategorised':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(MediaTotalDto),
          ) as MediaTotalDto;
          result.uncategorised.replace(valueDes);
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  LibraryStatsDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = LibraryStatsDtoBuilder();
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

