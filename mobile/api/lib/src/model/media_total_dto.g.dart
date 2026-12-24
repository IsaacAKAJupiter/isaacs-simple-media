// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'media_total_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$MediaTotalDto extends MediaTotalDto {
  @override
  final num count;
  @override
  final num size;

  factory _$MediaTotalDto([void Function(MediaTotalDtoBuilder)? updates]) =>
      (MediaTotalDtoBuilder()..update(updates))._build();

  _$MediaTotalDto._({required this.count, required this.size})
      : super._();
  @override
  MediaTotalDto rebuild(void Function(MediaTotalDtoBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  MediaTotalDtoBuilder toBuilder() => MediaTotalDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is MediaTotalDto &&
        count == other.count &&
        size == other.size;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, count.hashCode);
    _$hash = $jc(_$hash, size.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'MediaTotalDto')
          ..add('count', count)
          ..add('size', size))
        .toString();
  }
}

class MediaTotalDtoBuilder implements Builder<MediaTotalDto, MediaTotalDtoBuilder> {
  _$MediaTotalDto? _$v;

  num? _count;
  num? get count => _$this._count;
  set count(num? count) => _$this._count = count;

  num? _size;
  num? get size => _$this._size;
  set size(num? size) => _$this._size = size;

  MediaTotalDtoBuilder() {
    MediaTotalDto._defaults(this);
  }

  MediaTotalDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _count = $v.count;
      _size = $v.size;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(MediaTotalDto other) {
    _$v = other as _$MediaTotalDto;
  }

  @override
  void update(void Function(MediaTotalDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  MediaTotalDto build() => _build();

  _$MediaTotalDto _build() {
    final _$result = _$v ??
          _$MediaTotalDto._(
            count: BuiltValueNullFieldError.checkNotNull(count, r'MediaTotalDto', 'count'),
            size: BuiltValueNullFieldError.checkNotNull(size, r'MediaTotalDto', 'size'),
          );
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
