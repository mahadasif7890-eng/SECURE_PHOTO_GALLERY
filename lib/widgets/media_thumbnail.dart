import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/media_item.dart';

/// Displays a thumbnail or full-size image for a [MediaItem] regardless of
/// whether it originates from the device gallery ([AssetEntity]), a local file
/// in the Locked Folder ([MediaItem.localFilePath]), or a fallback URL.
class MediaThumbnail extends StatefulWidget {
  final MediaItem item;
  final BoxFit fit;
  final bool fullResolution;

  const MediaThumbnail({
    super.key,
    required this.item,
    this.fit = BoxFit.cover,
    this.fullResolution = false,
  });

  @override
  State<MediaThumbnail> createState() => _MediaThumbnailState();
}

class _MediaThumbnailState extends State<MediaThumbnail> {
  static final Map<String, Uint8List> _thumbCache = {};
  Future<Uint8List?>? _bytesFuture;

  @override
  void initState() {
    super.initState();
    _prepareFuture();
  }

  @override
  void didUpdateWidget(covariant MediaThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id ||
        oldWidget.fullResolution != widget.fullResolution ||
        oldWidget.item.localFilePath != widget.item.localFilePath) {
      _prepareFuture();
    }
  }

  void _prepareFuture() {
    final entity = widget.item.assetEntity;
    if (entity == null) {
      _bytesFuture = null;
      return;
    }

    if (!widget.fullResolution) {
      final cached = _thumbCache[entity.id];
      if (cached != null) {
        _bytesFuture = Future.value(cached);
        return;
      }
      _bytesFuture = entity
          .thumbnailDataWithSize(const ThumbnailSize.square(320), quality: 85)
          .then((bytes) {
        if (bytes != null) {
          if (_thumbCache.length > 350) {
            _thumbCache.remove(_thumbCache.keys.first);
          }
          _thumbCache[entity.id] = bytes;
        }
        return bytes;
      });
    } else {
      _bytesFuture = entity.originBytes.then((bytes) {
        if (bytes != null) return bytes;
        return entity.thumbnailDataWithSize(const ThumbnailSize(1280, 1280));
      });
    }
  }

  Widget _buildFallback() {
    return Container(
      color: widget.item.placeholderColor ?? Colors.grey.shade800,
      child: Center(
        child: Icon(
          widget.item.isVideo ? Icons.videocam_rounded : Icons.image_outlined,
          color: Colors.white60,
          size: widget.fullResolution ? 54 : 28,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 1. Local file (Locked Vault item)
    final localPath = widget.item.localFilePath;
    if (localPath != null && localPath.isNotEmpty) {
      final file = File(localPath);
      if (widget.item.isVideo && !widget.fullResolution) {
        return Container(
          color: const Color(0xFF1F2429),
          child: const Center(
            child: Icon(Icons.play_circle_fill_rounded, color: Colors.white70, size: 38),
          ),
        );
      }
      return Image.file(
        file,
        fit: widget.fit,
        errorBuilder: (_, _, _) => _buildFallback(),
      );
    }

    // 2. Device gallery AssetEntity
    if (widget.item.assetEntity != null && _bytesFuture != null) {
      return FutureBuilder<Uint8List?>(
        future: _bytesFuture,
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (data != null) {
            return Image.memory(
              data,
              fit: widget.fit,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => _buildFallback(),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Container(
              color: widget.item.placeholderColor?.withValues(alpha: 0.25) ??
                  Colors.grey.shade800,
            );
          }
          return _buildFallback();
        },
      );
    }

    // 3. Fallback network image
    if (widget.item.url.isNotEmpty) {
      return Image.network(
        widget.item.url,
        fit: widget.fit,
        errorBuilder: (_, _, _) => _buildFallback(),
      );
    }

    return _buildFallback();
  }
}
