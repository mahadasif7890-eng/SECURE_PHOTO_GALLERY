import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:video_player/video_player.dart';

import '../models/media_item.dart';
import 'media_thumbnail.dart';

class PhotoDetailsScreen extends StatefulWidget {
  final List<MediaItem> mediaList;
  final int initialIndex;
  final bool isVaultMode;
  final Future<void> Function(MediaItem)? onLockItem;
  final Future<void> Function(MediaItem)? onUnlockItem;
  final Future<void> Function(MediaItem)? onDeleteItem;
  final Future<void> Function(MediaItem)? onToggleFavorite;

  const PhotoDetailsScreen({
    super.key,
    required this.mediaList,
    required this.initialIndex,
    this.isVaultMode = false,
    this.onLockItem,
    this.onUnlockItem,
    this.onDeleteItem,
    this.onToggleFavorite,
  });

  @override
  State<PhotoDetailsScreen> createState() => _PhotoDetailsScreenState();
}

class _PhotoDetailsScreenState extends State<PhotoDetailsScreen> {
  late PageController _pageController;
  late int _currentIndex;
  bool _showUi = true;
  late List<MediaItem> _items;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, (widget.mediaList.length - 1).clamp(0, 999999));
    _items = List.from(widget.mediaList);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _toggleUi() {
    setState(() {
      _showUi = !_showUi;
    });
  }

  Future<void> _toggleFavorite() async {
    final current = _items[_currentIndex];
    final updated = current.copyWith(isFavorite: !current.isFavorite);
    setState(() {
      _items[_currentIndex] = updated;
    });
    await widget.onToggleFavorite?.call(updated);
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Text('No media available', style: TextStyle(color: Colors.white)),
        ),
      );
    }

    final item = _items[_currentIndex];

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: _items.length,
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
            itemBuilder: (context, index) {
              final media = _items[index];
              if (media.isVideo) {
                return GestureDetector(
                  onTap: _toggleUi,
                  child: _VideoMediaPage(
                    item: media,
                    isActive: index == _currentIndex,
                  ),
                );
              }

              return GestureDetector(
                onTap: _toggleUi,
                child: Center(
                  child: Hero(
                    tag: 'media_${media.id}',
                    child: InteractiveViewer(
                      minScale: 0.8,
                      maxScale: 4.0,
                      child: MediaThumbnail(
                        item: media,
                        fit: BoxFit.contain,
                        fullResolution: true,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),

          // Top App Bar
          if (_showUi)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 4,
                  bottom: 8,
                ),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.black87, Colors.transparent],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            DateFormat('d MMMM yyyy').format(item.dateTime),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            DateFormat('h:mm a').format(item.dateTime),
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        item.isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                        color: item.isFavorite ? Colors.amber : Colors.white,
                      ),
                      onPressed: _toggleFavorite,
                    ),
                    IconButton(
                      icon: const Icon(Icons.info_outline_rounded, color: Colors.white),
                      onPressed: () => _showInfoBottomSheet(context, item),
                    ),
                  ],
                ),
              ),
            ),

          // Bottom Action Bar
          if (_showUi)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).padding.bottom + 12,
                  top: 12,
                ),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.transparent, Colors.black87],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    if (!widget.isVaultMode)
                      _buildActionButton(Icons.lock_outline_rounded, 'Move to Lock', () {
                        _moveToLockedFolder(context, item);
                      })
                    else
                      _buildActionButton(Icons.lock_open_rounded, 'Restore', () {
                        _restoreToGallery(context, item);
                      }),
                    _buildActionButton(Icons.info_outline_rounded, 'Details', () {
                      _showInfoBottomSheet(context, item);
                    }),
                    _buildActionButton(Icons.delete_outline_rounded, 'Delete', () {
                      _deleteItem(context, item);
                    }),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildActionButton(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 24),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showInfoBottomSheet(BuildContext context, MediaItem item) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined, color: Colors.blue),
                title: Text(DateFormat('EEEE, MMMM d, yyyy').format(item.dateTime)),
                subtitle: Text(DateFormat('h:mm:ss a').format(item.dateTime)),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.image_outlined, color: Colors.green),
                title: Text(item.resolution),
                subtitle: Text('${item.size} • ${item.isVideo ? "Video" : "Image"}'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.folder_outlined, color: Colors.redAccent),
                title: Text(widget.isVaultMode ? 'Locked Folder (Private)' : item.location),
                subtitle: Text(
                  widget.isVaultMode
                      ? 'Stored privately in app vault'
                      : 'Device gallery storage',
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _moveToLockedFolder(BuildContext context, MediaItem item) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.lock_rounded, color: Colors.amber),
            SizedBox(width: 10),
            Expanded(child: Text('Move to Locked Folder?')),
          ],
        ),
        content: const Text(
          'This item will be moved out of your device gallery into the Locked Folder. Only you can view it after unlocking.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber.shade800,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(dialogContext);
              await widget.onLockItem?.call(item);
              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            child: const Text('Move to Locked'),
          ),
        ],
      ),
    );
  }

  void _restoreToGallery(BuildContext context, MediaItem item) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Restore to Gallery?'),
        content: const Text(
          'This item will be moved back to your public device gallery and removed from the Locked Folder.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await widget.onUnlockItem?.call(item);
              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            child: const Text('Restore'),
          ),
        ],
      ),
    );
  }

  void _deleteItem(BuildContext context, MediaItem item) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(widget.isVaultMode ? 'Delete permanently?' : 'Delete item?'),
        content: Text(
          widget.isVaultMode
              ? 'This item will be permanently deleted from your Locked Folder.'
              : 'This item will be deleted from your device gallery.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await widget.onDeleteItem?.call(item);
              if (context.mounted) {
                Navigator.pop(context);
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

class _VideoMediaPage extends StatefulWidget {
  final MediaItem item;
  final bool isActive;

  const _VideoMediaPage({
    required this.item,
    required this.isActive,
  });

  @override
  State<_VideoMediaPage> createState() => _VideoMediaPageState();
}

class _VideoMediaPageState extends State<_VideoMediaPage> {
  VideoPlayerController? _controller;
  bool _initializing = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  @override
  void didUpdateWidget(covariant _VideoMediaPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isActive && (_controller?.value.isPlaying ?? false)) {
      _controller?.pause();
    }
  }

  Future<void> _initVideo() async {
    try {
      File? file;
      if (widget.item.localFilePath != null && widget.item.localFilePath!.isNotEmpty) {
        file = File(widget.item.localFilePath!);
      } else if (widget.item.assetEntity != null) {
        file = await widget.item.assetEntity!.file;
      }

      if (file == null || !await file.exists()) {
        if (mounted) {
          setState(() {
            _initializing = false;
            _hasError = true;
          });
        }
        return;
      }

      final controller = VideoPlayerController.file(file);
      await controller.initialize();
      controller.addListener(() {
        if (mounted) setState(() {});
      });

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _initializing = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _initializing = false;
          _hasError = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_initializing) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    if (_hasError || _controller == null || !_controller!.value.isInitialized) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.videocam_off_rounded, color: Colors.white54, size: 56),
            const SizedBox(height: 12),
            Text(
              widget.item.title,
              style: const TextStyle(color: Colors.white70),
            ),
          ],
        ),
      );
    }

    final isPlaying = _controller!.value.isPlaying;

    return Stack(
      alignment: Alignment.center,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: _controller!.value.aspectRatio,
            child: VideoPlayer(_controller!),
          ),
        ),
        GestureDetector(
          onTap: () {
            if (isPlaying) {
              _controller!.pause();
            } else {
              _controller!.play();
            }
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.black45,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Icon(
              isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
              size: 44,
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 96,
          child: VideoProgressIndicator(
            _controller!,
            allowScrubbing: true,
            colors: const VideoProgressColors(
              playedColor: Color(0xFF1A73E8),
              bufferedColor: Colors.white38,
              backgroundColor: Colors.white12,
            ),
          ),
        ),
      ],
    );
  }
}
