# openapi.api.DuplicatesApi

## Load the API package
```dart
import 'package:openapi/api.dart';
```

All URIs are relative to *http://localhost*

Method | HTTP request | Description
------------- | ------------- | -------------
[**dismissDuplicates**](DuplicatesApi.md#dismissduplicates) | **POST** /duplicates/dismissals | Mark images as not duplicates of each other.
[**findDuplicates**](DuplicatesApi.md#findduplicates) | **GET** /duplicates | Get groups of images that look the same.
[**undoDismissDuplicates**](DuplicatesApi.md#undodismissduplicates) | **DELETE** /duplicates/dismissals/{id} | Undo marking images as not duplicates.


# **dismissDuplicates**
> DismissalDto dismissDuplicates(createDismissalDto)

Mark images as not duplicates of each other.

# **findDuplicates**
> DuplicateGroupsDto findDuplicates(offset, limit)

Get groups of images that look the same.

Leaves out trashed images and dismissed groups.

# **undoDismissDuplicates**
> undoDismissDuplicates(id)

Undo marking images as not duplicates.
