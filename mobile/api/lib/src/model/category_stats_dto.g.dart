// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'category_stats_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$CategoryStatsDto extends CategoryStatsDto {
  @override
  final num count;
  @override
  final num size;
  @override
  final String id;
  @override
  final String name;

  factory _$CategoryStatsDto([void Function(CategoryStatsDtoBuilder)? updates]) =>
      (CategoryStatsDtoBuilder()..update(updates))._build();

  _$CategoryStatsDto._({required this.count, required this.size, required this.id, required this.name})
      : super._();
  @override
  CategoryStatsDto rebuild(void Function(CategoryStatsDtoBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  CategoryStatsDtoBuilder toBuilder() => CategoryStatsDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is CategoryStatsDto &&
        count == other.count &&
        size == other.size &&
        id == other.id &&
        name == other.name;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, count.hashCode);
    _$hash = $jc(_$hash, size.hashCode);
    _$hash = $jc(_$hash, id.hashCode);
    _$hash = $jc(_$hash, name.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'CategoryStatsDto')
          ..add('count', count)
          ..add('size', size)
          ..add('id', id)
          ..add('name', name))
        .toString();
  }
}

class CategoryStatsDtoBuilder implements Builder<CategoryStatsDto, CategoryStatsDtoBuilder> {
  _$CategoryStatsDto? _$v;

  num? _count;
  num? get count => _$this._count;
  set count(num? count) => _$this._count = count;

  num? _size;
  num? get size => _$this._size;
  set size(num? size) => _$this._size = size;

  String? _id;
  String? get id => _$this._id;
  set id(String? id) => _$this._id = id;

  String? _name;
  String? get name => _$this._name;
  set name(String? name) => _$this._name = name;

  CategoryStatsDtoBuilder() {
    CategoryStatsDto._defaults(this);
  }

  CategoryStatsDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _count = $v.count;
      _size = $v.size;
      _id = $v.id;
      _name = $v.name;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(CategoryStatsDto other) {
    _$v = other as _$CategoryStatsDto;
  }

  @override
  void update(void Function(CategoryStatsDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  CategoryStatsDto build() => _build();

  _$CategoryStatsDto _build() {
    final _$result = _$v ??
          _$CategoryStatsDto._(
            count: BuiltValueNullFieldError.checkNotNull(count, r'CategoryStatsDto', 'count'),
            size: BuiltValueNullFieldError.checkNotNull(size, r'CategoryStatsDto', 'size'),
            id: BuiltValueNullFieldError.checkNotNull(id, r'CategoryStatsDto', 'id'),
            name: BuiltValueNullFieldError.checkNotNull(name, r'CategoryStatsDto', 'name'),
          );
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
