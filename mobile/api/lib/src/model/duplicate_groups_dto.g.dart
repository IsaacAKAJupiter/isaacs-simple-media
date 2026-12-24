// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'duplicate_groups_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$DuplicateGroupsDto extends DuplicateGroupsDto {
  @override
  final BuiltList<DuplicateGroupDto> groups;
  @override
  final num total;
  @override
  final num pending;

  factory _$DuplicateGroupsDto(
          [void Function(DuplicateGroupsDtoBuilder)? updates]) =>
      (DuplicateGroupsDtoBuilder()..update(updates))._build();

  _$DuplicateGroupsDto._(
      {required this.groups, required this.total, required this.pending})
      : super._();
  @override
  DuplicateGroupsDto rebuild(
          void Function(DuplicateGroupsDtoBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  DuplicateGroupsDtoBuilder toBuilder() =>
      DuplicateGroupsDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is DuplicateGroupsDto &&
        groups == other.groups &&
        total == other.total &&
        pending == other.pending;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, groups.hashCode);
    _$hash = $jc(_$hash, total.hashCode);
    _$hash = $jc(_$hash, pending.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'DuplicateGroupsDto')
          ..add('groups', groups)
          ..add('total', total)
          ..add('pending', pending))
        .toString();
  }
}

class DuplicateGroupsDtoBuilder
    implements Builder<DuplicateGroupsDto, DuplicateGroupsDtoBuilder> {
  _$DuplicateGroupsDto? _$v;

  ListBuilder<DuplicateGroupDto>? _groups;
  ListBuilder<DuplicateGroupDto> get groups =>
      _$this._groups ??= ListBuilder<DuplicateGroupDto>();
  set groups(ListBuilder<DuplicateGroupDto>? groups) => _$this._groups = groups;

  num? _total;
  num? get total => _$this._total;
  set total(num? total) => _$this._total = total;

  num? _pending;
  num? get pending => _$this._pending;
  set pending(num? pending) => _$this._pending = pending;

  DuplicateGroupsDtoBuilder() {
    DuplicateGroupsDto._defaults(this);
  }

  DuplicateGroupsDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _groups = $v.groups.toBuilder();
      _total = $v.total;
      _pending = $v.pending;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(DuplicateGroupsDto other) {
    _$v = other as _$DuplicateGroupsDto;
  }

  @override
  void update(void Function(DuplicateGroupsDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  DuplicateGroupsDto build() => _build();

  _$DuplicateGroupsDto _build() {
    _$DuplicateGroupsDto _$result;
    try {
      _$result = _$v ??
          _$DuplicateGroupsDto._(
            groups: groups.build(),
            total: BuiltValueNullFieldError.checkNotNull(
                total, r'DuplicateGroupsDto', 'total'),
            pending: BuiltValueNullFieldError.checkNotNull(
                pending, r'DuplicateGroupsDto', 'pending'),
          );
    } catch (_) {
      late String _$failedField;
      try {
        _$failedField = 'groups';
        groups.build();
      } catch (e) {
        throw BuiltValueNestedFieldError(
            r'DuplicateGroupsDto', _$failedField, e.toString());
      }
      rethrow;
    }
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
