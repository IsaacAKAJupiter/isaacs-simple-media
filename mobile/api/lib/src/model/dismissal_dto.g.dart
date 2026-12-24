// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dismissal_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$DismissalDto extends DismissalDto {
  @override
  final String id;

  factory _$DismissalDto([void Function(DismissalDtoBuilder)? updates]) =>
      (DismissalDtoBuilder()..update(updates))._build();

  _$DismissalDto._({required this.id}) : super._();
  @override
  DismissalDto rebuild(void Function(DismissalDtoBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  DismissalDtoBuilder toBuilder() => DismissalDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is DismissalDto && id == other.id;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, id.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'DismissalDto')..add('id', id))
        .toString();
  }
}

class DismissalDtoBuilder
    implements Builder<DismissalDto, DismissalDtoBuilder> {
  _$DismissalDto? _$v;

  String? _id;
  String? get id => _$this._id;
  set id(String? id) => _$this._id = id;

  DismissalDtoBuilder() {
    DismissalDto._defaults(this);
  }

  DismissalDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _id = $v.id;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(DismissalDto other) {
    _$v = other as _$DismissalDto;
  }

  @override
  void update(void Function(DismissalDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  DismissalDto build() => _build();

  _$DismissalDto _build() {
    final _$result = _$v ??
        _$DismissalDto._(
          id: BuiltValueNullFieldError.checkNotNull(id, r'DismissalDto', 'id'),
        );
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
