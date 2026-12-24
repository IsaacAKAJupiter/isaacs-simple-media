//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_element
import 'package:built_value/built_value.dart';
import 'package:built_value/serializer.dart';

part 'playback_dto.g.dart';

/// PlaybackDto
///
/// Properties:
/// * [position] - How far the video was watched, in seconds.
/// * [duration] - How long the video is, in seconds.
@BuiltValue()
abstract class PlaybackDto implements Built<PlaybackDto, PlaybackDtoBuilder> {
  /// How far the video was watched, in seconds.
  @BuiltValueField(wireName: r'position')
  num get position;

  /// How long the video is, in seconds.
  @BuiltValueField(wireName: r'duration')
  num get duration;

  PlaybackDto._();

  factory PlaybackDto([void updates(PlaybackDtoBuilder b)]) = _$PlaybackDto;

  @BuiltValueHook(initializeBuilder: true)
  static void _defaults(PlaybackDtoBuilder b) => b;

  @BuiltValueSerializer(custom: true)
  static Serializer<PlaybackDto> get serializer => _$PlaybackDtoSerializer();
}

class _$PlaybackDtoSerializer implements PrimitiveSerializer<PlaybackDto> {
  @override
  final Iterable<Type> types = const [PlaybackDto, _$PlaybackDto];

  @override
  final String wireName = r'PlaybackDto';

  Iterable<Object?> _serializeProperties(
    Serializers serializers,
    PlaybackDto object, {
    FullType specifiedType = FullType.unspecified,
  }) sync* {
    yield r'position';
    yield serializers.serialize(
      object.position,
      specifiedType: const FullType(num),
    );
    yield r'duration';
    yield serializers.serialize(
      object.duration,
      specifiedType: const FullType(num),
    );
  }

  @override
  Object serialize(
    Serializers serializers,
    PlaybackDto object, {
    FullType specifiedType = FullType.unspecified,
  }) {
    return _serializeProperties(serializers, object, specifiedType: specifiedType).toList();
  }

  void _deserializeProperties(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
    required List<Object?> serializedList,
    required PlaybackDtoBuilder result,
    required List<Object?> unhandled,
  }) {
    for (var i = 0; i < serializedList.length; i += 2) {
      final key = serializedList[i] as String;
      final value = serializedList[i + 1];
      switch (key) {
        case r'position':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(num),
          ) as num;
          result.position = valueDes;
          break;
        case r'duration':
          final valueDes = serializers.deserialize(
            value,
            specifiedType: const FullType(num),
          ) as num;
          result.duration = valueDes;
          break;
        default:
          unhandled.add(key);
          unhandled.add(value);
          break;
      }
    }
  }

  @override
  PlaybackDto deserialize(
    Serializers serializers,
    Object serialized, {
    FullType specifiedType = FullType.unspecified,
  }) {
    final result = PlaybackDtoBuilder();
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

