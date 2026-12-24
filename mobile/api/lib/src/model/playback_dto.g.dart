// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'playback_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$PlaybackDto extends PlaybackDto {
  @override
  final num position;
  @override
  final num duration;

  factory _$PlaybackDto([void Function(PlaybackDtoBuilder)? updates]) =>
      (PlaybackDtoBuilder()..update(updates))._build();

  _$PlaybackDto._({required this.position, required this.duration})
      : super._();
  @override
  PlaybackDto rebuild(void Function(PlaybackDtoBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  PlaybackDtoBuilder toBuilder() => PlaybackDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is PlaybackDto &&
        position == other.position &&
        duration == other.duration;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, position.hashCode);
    _$hash = $jc(_$hash, duration.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'PlaybackDto')
          ..add('position', position)
          ..add('duration', duration))
        .toString();
  }
}

class PlaybackDtoBuilder implements Builder<PlaybackDto, PlaybackDtoBuilder> {
  _$PlaybackDto? _$v;

  num? _position;
  num? get position => _$this._position;
  set position(num? position) => _$this._position = position;

  num? _duration;
  num? get duration => _$this._duration;
  set duration(num? duration) => _$this._duration = duration;

  PlaybackDtoBuilder() {
    PlaybackDto._defaults(this);
  }

  PlaybackDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _position = $v.position;
      _duration = $v.duration;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(PlaybackDto other) {
    _$v = other as _$PlaybackDto;
  }

  @override
  void update(void Function(PlaybackDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  PlaybackDto build() => _build();

  _$PlaybackDto _build() {
    final _$result = _$v ??
          _$PlaybackDto._(
            position: BuiltValueNullFieldError.checkNotNull(position, r'PlaybackDto', 'position'),
            duration: BuiltValueNullFieldError.checkNotNull(duration, r'PlaybackDto', 'duration'),
          );
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
