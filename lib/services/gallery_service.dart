import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/media_item.dart';
import 'database_service.dart';

class GalleryLoadResult {
  final bool hasPermission;
  final List<MediaItem> allMedia;
  final List<MediaItem> photosOnly;
  final List<MediaItem> videosOnly;
  final List<MediaItem> screenshots;
  final Map<String, List<MediaItem>> albums;

  const GalleryLoadResult({
    required this.hasPermission,
    this.allMedia = const [],
    this.photosOnly = const [],
    this.videosOnly = const [],
    this.screenshots = const [],
    this.albums = const {},
  });
}

class GalleryService {
  GalleryService._();
  static final GalleryService instance = GalleryService._();

  bool get _isMobilePlatform => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<bool> requestPermission() async {
    if (!_isMobilePlatform) return false;
    final state = await PhotoManager.requestPermissionExtend();
    return state.isAuth || state.hasAccess;
  }

  Future<void> openSettings() async {
    await PhotoManager.openSetting();
  }

  Future<GalleryLoadResult> loadDeviceGallery({required int userId}) async {
    if (!_isMobilePlatform) {
      return const GalleryLoadResult(hasPermission: false);
    }

    final permitted = await requestPermission();
    if (!permitted) {
      return const GalleryLoadResult(hasPermission: false);
    }

    final favoriteIds = await DatabaseService.instance.getFavoriteIds(userId);

    // Fetch all albums (Photos & Videos)
    final filterOption = FilterOptionGroup(
      orders: [
        const OrderOption(type: OrderOptionType.createDate, asc: false),
      ],
    );

    final paths = await PhotoManager.getAssetPathList(
      type: RequestType.common,
      filterOption: filterOption,
    );

    if (paths.isEmpty) {
      return const GalleryLoadResult(hasPermission: true);
    }

    final Map<String, MediaItem> uniqueAssets = {};
    final Map<String, List<MediaItem>> albumMap = {};
    final List<MediaItem> screenshotItems = [];

    for (final path in paths) {
      final total = await path.assetCountAsync;
      if (total == 0) continue;

      final fetchCount = total > 500 ? 500 : total;
      final assets = await path.getAssetListRange(start: 0, end: fetchCount);

      if (path.isAll) {
        for (final asset in assets) {
          final item = _assetToMediaItem(
            asset,
            albumName: path.name,
            isFavorite: favoriteIds.contains(asset.id),
          );
          uniqueAssets[asset.id] = item;
        }
        continue;
      }

      final albumName = path.name;
      final lowerAlbum = albumName.toLowerCase();
      final isScreenshotAlbum = lowerAlbum.contains('screenshot');

      final List<MediaItem> albumItems = [];
      for (final asset in assets) {
        final existing = uniqueAssets[asset.id];
        final isScreenshot = isScreenshotAlbum ||
            (asset.relativePath?.toLowerCase().contains('screenshot') ?? false) ||
            ((asset.title ?? '').toLowerCase().startsWith('screenshot'));

        final item = (existing ??
                _assetToMediaItem(
                  asset,
                  albumName: albumName,
                  isFavorite: favoriteIds.contains(asset.id),
                ))
            .copyWith(
          albumName: existing?.albumName != null && existing!.albumName != 'Recent'
              ? existing.albumName
              : albumName,
          isScreenshot: (existing?.isScreenshot ?? false) || isScreenshot,
        );

        uniqueAssets[asset.id] = item;
        albumItems.add(item);

        if (isScreenshot && !screenshotItems.any((s) => s.id == item.id)) {
          screenshotItems.add(item);
        }
      }

      if (albumItems.isNotEmpty) {
        albumMap[albumName] = albumItems;
      }
    }

    // Also scan all unique assets for screenshot path/filename if OS didn't expose a dedicated album
    for (final entry in uniqueAssets.entries.toList()) {
      final item = entry.value;
      final relPath = item.assetEntity?.relativePath?.toLowerCase() ?? '';
      final title = item.title.toLowerCase();
      if (!item.isScreenshot &&
          (relPath.contains('screenshot') || title.startsWith('screenshot'))) {
        final updated = item.copyWith(isScreenshot: true);
        uniqueAssets[entry.key] = updated;
        if (!screenshotItems.any((s) => s.id == updated.id)) {
          screenshotItems.add(updated);
        }
      }
    }

    final allMedia = uniqueAssets.values.toList()
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

    final photosOnly = allMedia.where((m) => !m.isVideo).toList();
    final videosOnly = allMedia.where((m) => m.isVideo).toList();
    screenshotItems.sort((a, b) => b.dateTime.compareTo(a.dateTime));

    return GalleryLoadResult(
      hasPermission: true,
      allMedia: allMedia,
      photosOnly: photosOnly,
      videosOnly: videosOnly,
      screenshots: screenshotItems,
      albums: albumMap,
    );
  }

  MediaItem _assetToMediaItem(
    AssetEntity asset, {
    String? albumName,
    bool isFavorite = false,
  }) {
    final isVideo = asset.type == AssetType.video;
    final durationStr = isVideo ? _formatDuration(asset.videoDuration) : null;
    final resolutionStr = (asset.width > 0 && asset.height > 0)
        ? '${asset.width} × ${asset.height}'
        : 'Original';

    return MediaItem(
      id: asset.id,
      title: asset.title ?? (isVideo ? 'Video_${asset.id}' : 'Photo_${asset.id}'),
      assetEntity: asset,
      albumName: albumName,
      isScreenshot:
          (asset.relativePath?.toLowerCase().contains('screenshot') ?? false) ||
              ((asset.title ?? '').toLowerCase().startsWith('screenshot')),
      type: isVideo ? MediaType.video : MediaType.photo,
      duration: durationStr,
      dateTime: asset.createDateTime,
      location: asset.relativePath ?? 'Device Gallery',
      size: isVideo ? 'Video' : 'Photo',
      resolution: resolutionStr,
      isFavorite: isFavorite,
      placeholderColor: const Color(0xFF263238),
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Deletes items from the public device gallery (moves to OS trash or deletes).
  Future<List<String>> deleteDeviceAssets(List<String> assetIds) async {
    if (!_isMobilePlatform || assetIds.isEmpty) return [];
    return PhotoManager.editor.deleteWithIds(assetIds);
  }
}
