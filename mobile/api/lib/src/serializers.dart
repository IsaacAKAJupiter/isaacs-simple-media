//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//

// ignore_for_file: unused_import

import 'package:one_of_serializer/any_of_serializer.dart';
import 'package:one_of_serializer/one_of_serializer.dart';
import 'package:built_collection/built_collection.dart';
import 'package:built_value/json_object.dart';
import 'package:built_value/serializer.dart';
import 'package:built_value/standard_json_plugin.dart';
import 'package:built_value/iso_8601_date_time_serializer.dart';
import 'package:openapi/src/date_serializer.dart';
import 'package:openapi/src/model/date.dart';

import 'package:openapi/src/model/add_category_tag_dto.dart';
import 'package:openapi/src/model/add_or_remove_single_category_dto.dart';
import 'package:openapi/src/model/category_dto.dart';
import 'package:openapi/src/model/category_stats_dto.dart';
import 'package:openapi/src/model/category_tag_dto.dart';
import 'package:openapi/src/model/create_category_dto.dart';
import 'package:openapi/src/model/create_category_tag_dto.dart';
import 'package:openapi/src/model/create_dismissal_dto.dart';
import 'package:openapi/src/model/dismissal_dto.dart';
import 'package:openapi/src/model/duplicate_group_dto.dart';
import 'package:openapi/src/model/duplicate_groups_dto.dart';
import 'package:openapi/src/model/duplicate_image_dto.dart';
import 'package:openapi/src/model/library_stats_dto.dart';
import 'package:openapi/src/model/media_item_dto.dart';
import 'package:openapi/src/model/media_page_dto.dart';
import 'package:openapi/src/model/media_total_dto.dart';
import 'package:openapi/src/model/patch_category_dto.dart';
import 'package:openapi/src/model/playback_dto.dart';

part 'serializers.g.dart';

@SerializersFor([
  AddCategoryTagDto,
  AddOrRemoveSingleCategoryDto,
  CategoryDto,
  CategoryStatsDto,
  CategoryTagDto,
  CreateCategoryDto,
  CreateCategoryTagDto,
  CreateDismissalDto,
  DismissalDto,
  DuplicateGroupDto,
  DuplicateGroupsDto,
  DuplicateImageDto,
  LibraryStatsDto,
  MediaItemDto,
  MediaPageDto,
  MediaTotalDto,
  PatchCategoryDto,
  PlaybackDto,
])
Serializers serializers = (_$serializers.toBuilder()
      ..addBuilderFactory(
        const FullType(BuiltList, [FullType(CategoryStatsDto)]),
        () => ListBuilder<CategoryStatsDto>(),
      )
      ..addBuilderFactory(
        const FullType(BuiltList, [FullType(CategoryDto)]),
        () => ListBuilder<CategoryDto>(),
      )
      ..addBuilderFactory(
        const FullType(BuiltList, [FullType(MediaItemDto)]),
        () => ListBuilder<MediaItemDto>(),
      )
      ..addBuilderFactory(
        const FullType(BuiltList, [FullType(CategoryTagDto)]),
        () => ListBuilder<CategoryTagDto>(),
      )
      ..addBuilderFactory(
        const FullType(BuiltList, [FullType(DuplicateGroupDto)]),
        () => ListBuilder<DuplicateGroupDto>(),
      )
      ..addBuilderFactory(
        const FullType(BuiltList, [FullType(DuplicateImageDto)]),
        () => ListBuilder<DuplicateImageDto>(),
      )
      ..addBuilderFactory(
        const FullType(BuiltList, [FullType(String)]),
        () => ListBuilder<String>(),
      )
      ..add(const OneOfSerializer())
      ..add(const AnyOfSerializer())
      ..add(const DateSerializer())
      ..add(Iso8601DateTimeSerializer())
    ).build();

Serializers standardSerializers =
    (serializers.toBuilder()..addPlugin(StandardJsonPlugin())).build();
