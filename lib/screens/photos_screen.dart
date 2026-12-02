import 'package:flutter/material.dart';

import '../models/media_item.dart';
import '../widgets/media_grid_item.dart';
import '../widgets/photo_details_screen.dart';
import '../widgets/stories_carousel.dart';

class PhotosScreen extends StatefulWidget {
  final List<MediaItem> mediaItems;
  final List<MemoryStory> stories;
  final bool isLoading;
  final bool hasPermission;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onRequestPermission;
  final Future<void> Function(MediaItem) onLockItem;
  final Future<void> Function(MediaItem) onDeleteItem;
  final Future<void> Function(List<MediaItem>) onBatchLock;
  final Future<void> Function(List<MediaItem>) onBatchDelete;
  final Future<void> Function(MediaItem) onToggleFavorite;

  const PhotosScreen({
    super.key,
    required this.mediaItems,
    required this.stories,
    required this.isLoading,
    required this.hasPermission,
    required this.onRefresh,
    required this.onRequestPermission,
    required this.onLockItem,
    required this.onDeleteItem,
    required this.onBatchLock,
    required this.onBatchDelete,
    required this.onToggleFavorite,
  });

  @override
  State<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState extends State<PhotosScreen> {
  final Set<String> _selectedIds = {};
  final int _columnCount = 3;

  bool get _isSelectionMode => _selectedIds.isNotEmpty;

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedIds.clear();
    });
  }

  void _selectAll() {
    setState(() {
      _selectedIds.addAll(widget.mediaItems.map((m) => m.id));
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isLoading && widget.mediaItems.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!widget.hasPermission && widget.mediaItems.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.photo_library_outlined, size: 72, color: Colors.grey),
              const SizedBox(height: 16),
              const Text(
                'Gallery Access Needed',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Allow Secure Photo Gallery to access your device photos and videos.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: widget.onRequestPermission,
                icon: const Icon(Icons.lock_open_rounded),
                label: const Text('Grant Gallery Access'),
              ),
            ],
          ),
        ),
      );
    }

    if (widget.mediaItems.isEmpty) {
      return RefreshIndicator(
        onRefresh: widget.onRefresh,
        child: ListView(
          children: const [
            SizedBox(height: 160),
            Center(
              child: Column(
                children: [
                  Icon(Icons.image_outlined, size: 64, color: Colors.grey),
                  SizedBox(height: 12),
                  Text(
                    'No photos or videos found on this device',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: _isSelectionMode ? _buildSelectionAppBar() : null,
      body: RefreshIndicator(
        onRefresh: widget.onRefresh,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            if (!_isSelectionMode && widget.stories.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: StoriesCarousel(stories: widget.stories),
                ),
              ),

            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: _columnCount,
                  crossAxisSpacing: 2,
                  mainAxisSpacing: 2,
                  childAspectRatio: 1.0,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final item = widget.mediaItems[index];
                    final isSelected = _selectedIds.contains(item.id);

                    return MediaGridItem(
                      item: item,
                      isSelected: isSelected,
                      isSelectionMode: _isSelectionMode,
                      onTap: () {
                        if (_isSelectionMode) {
                          _toggleSelection(item.id);
                        } else {
                          Navigator.of(context).push(
                            PageRouteBuilder(
                              pageBuilder: (context, animation, secondaryAnimation) =>
                                  PhotoDetailsScreen(
                                mediaList: widget.mediaItems,
                                initialIndex: index,
                                onLockItem: widget.onLockItem,
                                onDeleteItem: widget.onDeleteItem,
                                onToggleFavorite: widget.onToggleFavorite,
                              ),
                              transitionsBuilder:
                                  (context, animation, secondaryAnimation, child) {
                                return FadeTransition(opacity: animation, child: child);
                              },
                            ),
                          );
                        }
                      },
                      onLongPress: () {
                        _toggleSelection(item.id);
                      },
                    );
                  },
                  childCount: widget.mediaItems.length,
                ),
              ),
            ),

            const SliverToBoxAdapter(
              child: SizedBox(height: 100),
            ),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildSelectionAppBar() {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.close),
        onPressed: _clearSelection,
      ),
      title: Text('${_selectedIds.length} selected'),
      actions: [
        IconButton(
          icon: const Icon(Icons.select_all_rounded),
          tooltip: 'Select all',
          onPressed: _selectAll,
        ),
        IconButton(
          icon: const Icon(Icons.lock_outline_rounded),
          tooltip: 'Move to Locked Folder',
          onPressed: () async {
            final selectedItems = widget.mediaItems
                .where((m) => _selectedIds.contains(m.id))
                .toList();
            _clearSelection();
            await widget.onBatchLock(selectedItems);
          },
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline_rounded),
          tooltip: 'Delete',
          onPressed: () async {
            final selectedItems = widget.mediaItems
                .where((m) => _selectedIds.contains(m.id))
                .toList();
            _clearSelection();
            await widget.onBatchDelete(selectedItems);
          },
        ),
      ],
    );
  }
}
