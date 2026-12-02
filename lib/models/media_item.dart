import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

enum MediaType { photo, video }

enum CollectionType {
  locked,
  favorites,
  photos,
  videos,
  screenshots,
  camera,
  album,
  trash,
}

class MediaItem {
  final String id;
  final String title;
  final String url;
  final String? localFilePath;
  final AssetEntity? assetEntity;
  final String? albumName;
  final bool isScreenshot;
  final bool isVaultItem;
  final MediaType type;
  final String? duration;
  final DateTime dateTime;
  final String location;
  final String size;
  final String resolution;
  final bool isFavorite;
  final bool isLocked;
  final Color? placeholderColor;

  const MediaItem({
    required this.id,
    required this.title,
    this.url = '',
    this.localFilePath,
    this.assetEntity,
    this.albumName,
    this.isScreenshot = false,
    this.isVaultItem = false,
    this.type = MediaType.photo,
    this.duration,
    required this.dateTime,
    this.location = 'On Device',
    this.size = '—',
    this.resolution = '—',
    this.isFavorite = false,
    this.isLocked = false,
    this.placeholderColor,
  });

  bool get isVideo => type == MediaType.video;
  bool get isDeviceAsset => assetEntity != null;

  MediaItem copyWith({
    String? id,
    String? title,
    String? url,
    String? localFilePath,
    AssetEntity? assetEntity,
    String? albumName,
    bool? isScreenshot,
    bool? isVaultItem,
    MediaType? type,
    String? duration,
    DateTime? dateTime,
    String? location,
    String? size,
    String? resolution,
    bool? isFavorite,
    bool? isLocked,
    Color? placeholderColor,
  }) {
    return MediaItem(
      id: id ?? this.id,
      title: title ?? this.title,
      url: url ?? this.url,
      localFilePath: localFilePath ?? this.localFilePath,
      assetEntity: assetEntity ?? this.assetEntity,
      albumName: albumName ?? this.albumName,
      isScreenshot: isScreenshot ?? this.isScreenshot,
      isVaultItem: isVaultItem ?? this.isVaultItem,
      type: type ?? this.type,
      duration: duration ?? this.duration,
      dateTime: dateTime ?? this.dateTime,
      location: location ?? this.location,
      size: size ?? this.size,
      resolution: resolution ?? this.resolution,
      isFavorite: isFavorite ?? this.isFavorite,
      isLocked: isLocked ?? this.isLocked,
      placeholderColor: placeholderColor ?? this.placeholderColor,
    );
  }
}

class MemoryStory {
  final String id;
  final String title;
  final String subtitle;
  final String coverUrl;
  final MediaItem? coverItem;
  final List<MediaItem> items;
  final Color accentColor;

  const MemoryStory({
    required this.id,
    required this.title,
    required this.subtitle,
    this.coverUrl = '',
    this.coverItem,
    required this.items,
    this.accentColor = const Color(0xFF1E88E5),
  });
}

class CollectionAlbum {
  final String id;
  final String title;
  final String? subtitle;
  final String coverUrl;
  final MediaItem? coverItem;
  final int count;
  final IconData? icon;
  final bool isSpecial;
  final CollectionType collectionType;
  final List<MediaItem> items;

  const CollectionAlbum({
    required this.id,
    required this.title,
    this.subtitle,
    this.coverUrl = '',
    this.coverItem,
    required this.count,
    this.icon,
    this.isSpecial = false,
    this.collectionType = CollectionType.album,
    this.items = const [],
  });
}
