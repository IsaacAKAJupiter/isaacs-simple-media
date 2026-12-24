//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:openapi/src/model/duplicate_group_dto.dart';
import 'package:built_collection/built_collection.dart';
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'duplicate_groups_dto.g.dart';

/// DuplicateGroupsDto
///
/// Properties:
/// * [groups] - The requested groups.
/// * [total] - The number of groups there are in total.
/// * [pending] - The number of images that have not been checked yet.
@BuiltValue()
abstract class DuplicateGroupsDto implements Built<DuplicateGroupsDto, DuplicateGroupsDtoBuilder> {
  /// The requested groups.
  @BuiltValueField(wireName: r'groups')
  BuiltList<DuplicateGroupDto> get groups;

  /// The number of groups there are in total.
  @BuiltValueField(wireName: r'total')
  num get total;

  /// The number of images that have not been checked yet.
  @BuiltValueField(wireName: r'pending')
  num get pending;

  DuplicateGroupsDto._();

  factory DuplicateGroupsDto([void updates(DuplicateGroupsDtoBuilder b)]) = _$DuplicateGroupsDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(DuplicateGroupsDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<DuplicateGroupsDto> get serializer => _$DuplicateGroupsDtoSerializer();
}

class _$DuplicateGroupsDtoSerializer implements PrimitiveSerializer<DuplicateGroupsDto> {
  @override
  final Iterable<Type> types = const [DuplicateGroupsDto, _$DuplicateGroupsDto];

  @override
  final String wireName = r'DuplicateGroupsDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    DuplicateGroupsDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'groups';
    yield serializers.serialize(
      object.groups,
      specifiedType: const FullType(BuiltList, [FullType(DuplicateGroupDto)]),
    );
    yield r'total';
    yield serializers.serialize(
      object.total,
      specifiedType: const FullType(num),
    );
    yield r'pending';
    yield serializers.serialize(
      object.pending,
      specifiedType: const FullType(num),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    DuplicateGroupsDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required DuplicateGroupsDtoBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'groups':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(BuiltList, [FullType(DuplicateGroupDto)]),
          ) as BuiltList<DuplicateGroupDto>;
          result.groups.replace(valueDes);
          break;
        case r'total':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(num),
          ) as num;
          result.total = valueDes;
          break;
        case r'pending':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(num),
          ) as num;
          result.pending = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  DuplicateGroupsDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = DuplicateGroupsDtoBuilder();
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

