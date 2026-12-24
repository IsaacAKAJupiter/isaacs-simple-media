// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'duplicate_image_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$DuplicateImageDto extends DuplicateImageDto {
  @override
  final MediaItemDto item;
  @override
  final num width;
  @override
  final num height;

  factory _$DuplicateImageDto(
          [void Function(DuplicateImageDtoBuilder)? updates]) =>
      (DuplicateImageDtoBuilder()..update(updates))._build();

  _$DuplicateImageDto._(
      {required this.item, required this.width, required this.height})
      : super._();
  @override
  DuplicateImageDto rebuild(void Function(DuplicateImageDtoBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  DuplicateImageDtoBuilder toBuilder() =>
      DuplicateImageDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is DuplicateImageDto &&
        item == other.item &&
        width == other.width &&
        height == other.height;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, item.hashCode);
    _$hash = $jc(_$hash, width.hashCode);
    _$hash = $jc(_$hash, height.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'DuplicateImageDto')
          ..add('item', item)
          ..add('width', width)
          ..add('height', height))
        .toString();
  }
}

class DuplicateImageDtoBuilder
    implements Builder<DuplicateImageDto, DuplicateImageDtoBuilder> {
  _$DuplicateImageDto? _$v;

  MediaItemDtoBuilder? _item;
  MediaItemDtoBuilder get item => _$this._item ??= MediaItemDtoBuilder();
  set item(MediaItemDtoBuilder? item) => _$this._item = item;

  num? _width;
  num? get width => _$this._width;
  set width(num? width) => _$this._width = width;

  num? _height;
  num? get height => _$this._height;
  set height(num? height) => _$this._height = height;

  DuplicateImageDtoBuilder() {
    DuplicateImageDto._defaults(this);
  }

  DuplicateImageDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _item = $v.item.toBuilder();
      _width = $v.width;
      _height = $v.height;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(DuplicateImageDto other) {
    _$v = other as _$DuplicateImageDto;
  }

  @override
  void update(void Function(DuplicateImageDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  DuplicateImageDto build() => _build();

  _$DuplicateImageDto _build() {
    _$DuplicateImageDto _$result;
    try {
      _$result = _$v ??
          _$DuplicateImageDto._(
            item: item.build(),
            width: BuiltValueNullFieldError.checkNotNull(
                width, r'DuplicateImageDto', 'width'),
            height: BuiltValueNullFieldError.checkNotNull(
                height, r'DuplicateImageDto', 'height'),
          );
    } catch (_) {
      late String _$failedField;
      try {
        _$failedField = 'item';
        item.build();
      } catch (e) {
        throw BuiltValueNestedFieldError(
            r'DuplicateImageDto', _$failedField, e.toString());
      }
      rethrow;
    }
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
