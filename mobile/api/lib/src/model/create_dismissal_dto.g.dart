// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'create_dismissal_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$CreateDismissalDto extends CreateDismissalDto {
  @override
  final BuiltList<String> mediaItemIDs;

  factory _$CreateDismissalDto(
          [void Function(CreateDismissalDtoBuilder)? updates]) =>
      (CreateDismissalDtoBuilder()..update(updates))._build();

  _$CreateDismissalDto._({required this.mediaItemIDs}) : super._();
  @override
  CreateDismissalDto rebuild(
          void Function(CreateDismissalDtoBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  CreateDismissalDtoBuilder toBuilder() =>
      CreateDismissalDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is CreateDismissalDto && mediaItemIDs == other.mediaItemIDs;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, mediaItemIDs.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'CreateDismissalDto')
          ..add('mediaItemIDs', mediaItemIDs))
        .toString();
  }
}

class CreateDismissalDtoBuilder
    implements Builder<CreateDismissalDto, CreateDismissalDtoBuilder> {
  _$CreateDismissalDto? _$v;

  ListBuilder<String>? _mediaItemIDs;
  ListBuilder<String> get mediaItemIDs =>
      _$this._mediaItemIDs ??= ListBuilder<String>();
  set mediaItemIDs(ListBuilder<String>? mediaItemIDs) =>
      _$this._mediaItemIDs = mediaItemIDs;

  CreateDismissalDtoBuilder() {
    CreateDismissalDto._defaults(this);
  }

  CreateDismissalDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _mediaItemIDs = $v.mediaItemIDs.toBuilder();
      _$v = null;
    }
    return this;
  }

  @override
  void replace(CreateDismissalDto other) {
    _$v = other as _$CreateDismissalDto;
  }

  @override
  void update(void Function(CreateDismissalDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  CreateDismissalDto build() => _build();

  _$CreateDismissalDto _build() {
    _$CreateDismissalDto _$result;
    try {
      _$result = _$v ??
          _$CreateDismissalDto._(
            mediaItemIDs: mediaItemIDs.build(),
          );
    } catch (_) {
      late String _$failedField;
      try {
        _$failedField = 'mediaItemIDs';
        mediaItemIDs.build();
      } catch (e) {
        throw BuiltValueNestedFieldError(
            r'CreateDismissalDto', _$failedField, e.toString());
      }
      rethrow;
    }
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
