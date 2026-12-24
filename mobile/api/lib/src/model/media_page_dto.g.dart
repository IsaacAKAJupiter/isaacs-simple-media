// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'media_page_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$MediaPageDto extends MediaPageDto {
  @override
  final BuiltList<MediaItemDto> items;
  @override
  final num total;
  @override
  final String? nextCursor;

  factory _$MediaPageDto([void Function(MediaPageDtoBuilder)? updates]) =>
      (MediaPageDtoBuilder()..update(updates))._build();

  _$MediaPageDto._({required this.items, required this.total, this.nextCursor})
      : super._();
  @override
  MediaPageDto rebuild(void Function(MediaPageDtoBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  MediaPageDtoBuilder toBuilder() => MediaPageDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is MediaPageDto &&
        items == other.items &&
        total == other.total &&
        nextCursor == other.nextCursor;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, items.hashCode);
    _$hash = $jc(_$hash, total.hashCode);
    _$hash = $jc(_$hash, nextCursor.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'MediaPageDto')
          ..add('items', items)
          ..add('total', total)
          ..add('nextCursor', nextCursor))
        .toString();
  }
}

class MediaPageDtoBuilder
    implements Builder<MediaPageDto, MediaPageDtoBuilder> {
  _$MediaPageDto? _$v;

  ListBuilder<MediaItemDto>? _items;
  ListBuilder<MediaItemDto> get items =>
      _$this._items ??= ListBuilder<MediaItemDto>();
  set items(ListBuilder<MediaItemDto>? items) => _$this._items = items;

  num? _total;
  num? get total => _$this._total;
  set total(num? total) => _$this._total = total;

  String? _nextCursor;
  String? get nextCursor => _$this._nextCursor;
  set nextCursor(String? nextCursor) => _$this._nextCursor = nextCursor;

  MediaPageDtoBuilder() {
    MediaPageDto._defaults(this);
  }

  MediaPageDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _items = $v.items.toBuilder();
      _total = $v.total;
      _nextCursor = $v.nextCursor;
      _$v = null;
    }
    return this;
  }

  @override
  void replace(MediaPageDto other) {
    _$v = other as _$MediaPageDto;
  }

  @override
  void update(void Function(MediaPageDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  MediaPageDto build() => _build();

  _$MediaPageDto _build() {
    _$MediaPageDto _$result;
    try {
      _$result = _$v ??
          _$MediaPageDto._(
            items: items.build(),
            total: BuiltValueNullFieldError.checkNotNull(
                total, r'MediaPageDto', 'total'),
            nextCursor: nextCursor,
          );
    } catch (_) {
      late String _$failedField;
      try {
        _$failedField = 'items';
        items.build();
      } catch (e) {
        throw BuiltValueNestedFieldError(
            r'MediaPageDto', _$failedField, e.toString());
      }
      rethrow;
    }
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
