// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'duplicate_group_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$DuplicateGroupDto extends DuplicateGroupDto {
  @override
  final BuiltList<DuplicateImageDto> images;

  factory _$DuplicateGroupDto(
          [void Function(DuplicateGroupDtoBuilder)? updates]) =>
      (DuplicateGroupDtoBuilder()..update(updates))._build();

  _$DuplicateGroupDto._({required this.images}) : super._();
  @override
  DuplicateGroupDto rebuild(void Function(DuplicateGroupDtoBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  DuplicateGroupDtoBuilder toBuilder() =>
      DuplicateGroupDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is DuplicateGroupDto && images == other.images;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, images.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'DuplicateGroupDto')
          ..add('images', images))
        .toString();
  }
}

class DuplicateGroupDtoBuilder
    implements Builder<DuplicateGroupDto, DuplicateGroupDtoBuilder> {
  _$DuplicateGroupDto? _$v;

  ListBuilder<DuplicateImageDto>? _images;
  ListBuilder<DuplicateImageDto> get images =>
      _$this._images ??= ListBuilder<DuplicateImageDto>();
  set images(ListBuilder<DuplicateImageDto>? images) => _$this._images = images;

  DuplicateGroupDtoBuilder() {
    DuplicateGroupDto._defaults(this);
  }

  DuplicateGroupDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _images = $v.images.toBuilder();
      _$v = null;
    }
    return this;
  }

  @override
  void replace(DuplicateGroupDto other) {
    _$v = other as _$DuplicateGroupDto;
  }

  @override
  void update(void Function(DuplicateGroupDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  DuplicateGroupDto build() => _build();

  _$DuplicateGroupDto _build() {
    _$DuplicateGroupDto _$result;
    try {
      _$result = _$v ??
          _$DuplicateGroupDto._(
            images: images.build(),
          );
    } catch (_) {
      late String _$failedField;
      try {
        _$failedField = 'images';
        images.build();
      } catch (e) {
        throw BuiltValueNestedFieldError(
            r'DuplicateGroupDto', _$failedField, e.toString());
      }
      rethrow;
    }
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
