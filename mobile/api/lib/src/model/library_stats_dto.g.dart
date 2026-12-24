// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_stats_dto.dart';

// **************************************************************************
// BuiltValueGenerator
// **************************************************************************

class _$LibraryStatsDto extends LibraryStatsDto {
  @override
  final MediaTotalDto images;
  @override
  final MediaTotalDto videos;
  @override
  final MediaTotalDto trash;
  @override
  final num generatedSize;
  @override
  final num totalSize;
  @override
  final num? diskFree;
  @override
  final BuiltList<CategoryStatsDto> categories;
  @override
  final MediaTotalDto uncategorised;

  factory _$LibraryStatsDto([void Function(LibraryStatsDtoBuilder)? updates]) =>
      (LibraryStatsDtoBuilder()..update(updates))._build();

  _$LibraryStatsDto._({required this.images, required this.videos, required this.trash, required this.generatedSize, required this.totalSize, this.diskFree, required this.categories, required this.uncategorised})
      : super._();
  @override
  LibraryStatsDto rebuild(void Function(LibraryStatsDtoBuilder) updates) =>
      (toBuilder()..update(updates)).build();

  @override
  LibraryStatsDtoBuilder toBuilder() => LibraryStatsDtoBuilder()..replace(this);

  @override
  bool operator ==(Object other) {
    if (identical(other, this)) return true;
    return other is LibraryStatsDto &&
        images == other.images &&
        videos == other.videos &&
        trash == other.trash &&
        generatedSize == other.generatedSize &&
        totalSize == other.totalSize &&
        diskFree == other.diskFree &&
        categories == other.categories &&
        uncategorised == other.uncategorised;
  }

  @override
  int get hashCode {
    var _$hash = 0;
    _$hash = $jc(_$hash, images.hashCode);
    _$hash = $jc(_$hash, videos.hashCode);
    _$hash = $jc(_$hash, trash.hashCode);
    _$hash = $jc(_$hash, generatedSize.hashCode);
    _$hash = $jc(_$hash, totalSize.hashCode);
    _$hash = $jc(_$hash, diskFree.hashCode);
    _$hash = $jc(_$hash, categories.hashCode);
    _$hash = $jc(_$hash, uncategorised.hashCode);
    _$hash = $jf(_$hash);
    return _$hash;
  }

  @override
  String toString() {
    return (newBuiltValueToStringHelper(r'LibraryStatsDto')
          ..add('images', images)
          ..add('videos', videos)
          ..add('trash', trash)
          ..add('generatedSize', generatedSize)
          ..add('totalSize', totalSize)
          ..add('diskFree', diskFree)
          ..add('categories', categories)
          ..add('uncategorised', uncategorised))
        .toString();
  }
}

class LibraryStatsDtoBuilder implements Builder<LibraryStatsDto, LibraryStatsDtoBuilder> {
  _$LibraryStatsDto? _$v;

  MediaTotalDtoBuilder? _images;
  MediaTotalDtoBuilder get images =>
      _$this._images ??= MediaTotalDtoBuilder();
  set images(MediaTotalDtoBuilder? images) => _$this._images = images;

  MediaTotalDtoBuilder? _videos;
  MediaTotalDtoBuilder get videos =>
      _$this._videos ??= MediaTotalDtoBuilder();
  set videos(MediaTotalDtoBuilder? videos) => _$this._videos = videos;

  MediaTotalDtoBuilder? _trash;
  MediaTotalDtoBuilder get trash =>
      _$this._trash ??= MediaTotalDtoBuilder();
  set trash(MediaTotalDtoBuilder? trash) => _$this._trash = trash;

  num? _generatedSize;
  num? get generatedSize => _$this._generatedSize;
  set generatedSize(num? generatedSize) => _$this._generatedSize = generatedSize;

  num? _totalSize;
  num? get totalSize => _$this._totalSize;
  set totalSize(num? totalSize) => _$this._totalSize = totalSize;

  num? _diskFree;
  num? get diskFree => _$this._diskFree;
  set diskFree(num? diskFree) => _$this._diskFree = diskFree;

  ListBuilder<CategoryStatsDto>? _categories;
  ListBuilder<CategoryStatsDto> get categories =>
      _$this._categories ??= ListBuilder<CategoryStatsDto>();
  set categories(ListBuilder<CategoryStatsDto>? categories) => _$this._categories = categories;

  MediaTotalDtoBuilder? _uncategorised;
  MediaTotalDtoBuilder get uncategorised =>
      _$this._uncategorised ??= MediaTotalDtoBuilder();
  set uncategorised(MediaTotalDtoBuilder? uncategorised) => _$this._uncategorised = uncategorised;

  LibraryStatsDtoBuilder() {
    LibraryStatsDto._defaults(this);
  }

  LibraryStatsDtoBuilder get _$this {
    final $v = _$v;
    if ($v != null) {
      _images = $v.images.toBuilder();
      _videos = $v.videos.toBuilder();
      _trash = $v.trash.toBuilder();
      _generatedSize = $v.generatedSize;
      _totalSize = $v.totalSize;
      _diskFree = $v.diskFree;
      _categories = $v.categories.toBuilder();
      _uncategorised = $v.uncategorised.toBuilder();
      _$v = null;
    }
    return this;
  }

  @override
  void replace(LibraryStatsDto other) {
    _$v = other as _$LibraryStatsDto;
  }

  @override
  void update(void Function(LibraryStatsDtoBuilder)? updates) {
    if (updates != null) updates(this);
  }

  @override
  LibraryStatsDto build() => _build();

  _$LibraryStatsDto _build() {
    _$LibraryStatsDto _$result;
    try {
      _$result = _$v ??
          _$LibraryStatsDto._(
            images: images.build(),
            videos: videos.build(),
            trash: trash.build(),
            generatedSize: BuiltValueNullFieldError.checkNotNull(generatedSize, r'LibraryStatsDto', 'generatedSize'),
            totalSize: BuiltValueNullFieldError.checkNotNull(totalSize, r'LibraryStatsDto', 'totalSize'),
            diskFree: diskFree,
            categories: categories.build(),
            uncategorised: uncategorised.build(),
          );
    } catch (_) {
      late String _$failedField;
      try {
        _$failedField = 'images';
        images.build();
        _$failedField = 'videos';
        videos.build();
        _$failedField = 'trash';
        trash.build();
        _$failedField = 'categories';
        categories.build();
        _$failedField = 'uncategorised';
        uncategorised.build();
      } catch (e) {
        throw BuiltValueNestedFieldError(
            r'LibraryStatsDto', _$failedField, e.toString());
      }
      rethrow;
    }
    replace(_$result);
    return _$result;
  }
}

// ignore_for_file: deprecated_member_use_from_same_package,type=lint
