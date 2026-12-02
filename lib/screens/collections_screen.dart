import 'package:flutter/material.dart';

import '../models/media_item.dart';
import '../widgets/media_thumbnail.dart';
import 'collection_detail_screen.dart';

class CollectionsScreen extends StatelessWidget {
  final List<MediaItem> allMedia;
  final List<MediaItem> photosOnly;
  final List<MediaItem> videosOnly;
  final List<MediaItem> screenshots;
  final Map<String, List<MediaItem>> albums;
  final List<MediaItem> lockedItems;
  final VoidCallback onOpenLockedFolder;
  final Future<void> Function(MediaItem) onLockItem;
  final Future<void> Function(MediaItem) onDeleteItem;
  final Future<void> Function(List<MediaItem>) onBatchLock;
  final Future<void> Function(List<MediaItem>) onBatchDelete;
  final Future<void> Function(MediaItem) onToggleFavorite;

  const CollectionsScreen({
    super.key,
    required this.allMedia,
    required this.photosOnly,
    required this.videosOnly,
    required this.screenshots,
    required this.albums,
    required this.lockedItems,
    required this.onOpenLockedFolder,
    required this.onLockItem,
    required this.onDeleteItem,
    required this.onBatchLock,
    required this.onBatchDelete,
    required this.onToggleFavorite,
  });

  List<MediaItem> get _favorites => allMedia.where((m) => m.isFavorite).toList();

  void _openCollection(BuildContext context, String title, List<MediaItem> items) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => CollectionDetailScreen(
          title: title,
          items: items,
          onLockItem: onLockItem,
          onDeleteItem: onDeleteItem,
          onBatchLock: onBatchLock,
          onBatchDelete: onBatchDelete,
          onToggleFavorite: onToggleFavorite,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final albumEntries = albums.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));

    final List<CollectionAlbum> smartCollections = [
      CollectionAlbum(
        id: 'c_vault',
        title: 'Locked Folder',
        subtitle: 'Passcode, Pattern & Biometrics',
        coverItem: lockedItems.isNotEmpty ? lockedItems.first : null,
        count: lockedItems.length,
        icon: Icons.lock_outline_rounded,
        isSpecial: true,
        collectionType: CollectionType.locked,
        items: lockedItems,
      ),
      CollectionAlbum(
        id: 'c_photos',
        title: 'Photos',
        subtitle: 'All photos only',
        coverItem: photosOnly.isNotEmpty ? photosOnly.first : null,
        count: photosOnly.length,
        icon: Icons.photo_outlined,
        collectionType: CollectionType.photos,
        items: photosOnly,
      ),
      CollectionAlbum(
        id: 'c_videos',
        title: 'Videos',
        subtitle: 'All videos only',
        coverItem: videosOnly.isNotEmpty ? videosOnly.first : null,
        count: videosOnly.length,
        icon: Icons.play_circle_outline_rounded,
        collectionType: CollectionType.videos,
        items: videosOnly,
      ),
      CollectionAlbum(
        id: 'c_screenshots',
        title: 'Screenshots',
        subtitle: 'Screen captures',
        coverItem: screenshots.isNotEmpty ? screenshots.first : null,
        count: screenshots.length,
        icon: Icons.screenshot_outlined,
        collectionType: CollectionType.screenshots,
        items: screenshots,
      ),
      CollectionAlbum(
        id: 'c_favorites',
        title: 'Favorites',
        subtitle: 'Starred items',
        coverItem: _favorites.isNotEmpty ? _favorites.first : null,
        count: _favorites.length,
        icon: Icons.star_border_rounded,
        collectionType: CollectionType.favorites,
        items: _favorites,
      ),
      ...albumEntries.map(
        (entry) => CollectionAlbum(
          id: 'album_${entry.key}',
          title: entry.key,
          subtitle: 'Device album',
          coverItem: entry.value.isNotEmpty ? entry.value.first : null,
          count: entry.value.length,
          icon: Icons.folder_outlined,
          collectionType: CollectionType.album,
          items: entry.value,
        ),
      ),
    ];

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // Top Quick Category Pills
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildTopPill(
                          context,
                          icon: Icons.photo_outlined,
                          label: 'Photos (${photosOnly.length})',
                          onTap: () => _openCollection(context, 'Photos', photosOnly),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildTopPill(
                          context,
                          icon: Icons.videocam_outlined,
                          label: 'Videos (${videosOnly.length})',
                          onTap: () => _openCollection(context, 'Videos', videosOnly),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _buildTopPill(
                          context,
                          icon: Icons.screenshot_outlined,
                          label: 'Screenshots (${screenshots.length})',
                          onTap: () => _openCollection(context, 'Screenshots', screenshots),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildTopPill(
                          context,
                          icon: Icons.star_border_rounded,
                          label: 'Favorites (${_favorites.length})',
                          onTap: () => _openCollection(context, 'Favorites', _favorites),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Smart 2x2 Category Cards (Photos, Videos, Screenshots, Locked Folder)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 18,
                childAspectRatio: 0.88,
              ),
              delegate: SliverChildListDelegate([
                _buildQuadCollageCard(
                  context,
                  title: 'Photos',
                  subtitle: '${photosOnly.length} photos',
                  items: photosOnly.take(4).toList(),
                  fallbackIcon: Icons.photo_outlined,
                  onTap: () => _openCollection(context, 'Photos', photosOnly),
                ),
                _buildQuadCollageCard(
                  context,
                  title: 'Videos',
                  subtitle: '${videosOnly.length} videos',
                  items: videosOnly.take(4).toList(),
                  fallbackIcon: Icons.videocam_outlined,
                  onTap: () => _openCollection(context, 'Videos', videosOnly),
                ),
                _buildQuadCollageCard(
                  context,
                  title: 'Screenshots',
                  subtitle: '${screenshots.length} screenshots',
                  items: screenshots.take(4).toList(),
                  fallbackIcon: Icons.screenshot_outlined,
                  onTap: () => _openCollection(context, 'Screenshots', screenshots),
                ),
                _buildLockedCard(context),
              ]),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
              child: Text(
                'Albums & Folders',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : const Color(0xFF1F1F1F),
                ),
              ),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 16,
                childAspectRatio: 0.82,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final album = smartCollections[index];
                  return _buildAlbumItem(context, album);
                },
                childCount: smartCollections.length,
              ),
            ),
          ),

          const SliverToBoxAdapter(
            child: SizedBox(height: 100),
          ),
        ],
      ),
    );
  }

  Widget _buildTopPill(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pillBg = isDark ? const Color(0xFF282A2C) : const Color(0xFFE8EAED);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: pillBg,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: isDark ? Colors.white : const Color(0xFF1F1F1F)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                  color: isDark ? Colors.white : const Color(0xFF1F1F1F),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuadCollageCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<MediaItem> items,
    required IconData fallbackIcon,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF282A2C) : const Color(0xFFF1F3F4),
                borderRadius: BorderRadius.circular(24),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: items.isEmpty
                    ? Center(
                        child: Icon(
                          fallbackIcon,
                          size: 40,
                          color: Colors.grey,
                        ),
                      )
                    : GridView.count(
                        crossAxisCount: 2,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 4,
                        mainAxisSpacing: 4,
                        children: items
                            .map((item) => MediaThumbnail(item: item, fit: BoxFit.cover))
                            .toList(),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
          ),
          Text(
            subtitle,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildLockedCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onOpenLockedFolder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF282A2C) : const Color(0xFFF1F3F4),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Center(
                child: Icon(Icons.lock_rounded, size: 46, color: Colors.amber),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Locked Folder',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
          ),
          Text(
            '${lockedItems.length} secured items',
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildAlbumItem(BuildContext context, CollectionAlbum album) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () {
        if (album.isSpecial) {
          onOpenLockedFolder();
        } else {
          _openCollection(context, album.title, album.items);
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF282A2C) : const Color(0xFFF1F3F4),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (album.isSpecial)
                      Container(
                        color: isDark ? const Color(0xFF1F2227) : const Color(0xFFE8EAED),
                        child: const Center(
                          child: Icon(Icons.lock_rounded, size: 44, color: Colors.amber),
                        ),
                      )
                    else if (album.coverItem != null)
                      MediaThumbnail(item: album.coverItem!, fit: BoxFit.cover)
                    else
                      Center(
                        child: Icon(
                          album.icon ?? Icons.photo_album_outlined,
                          color: Colors.grey,
                          size: 36,
                        ),
                      ),
                    if (album.icon != null)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(album.icon, color: Colors.white, size: 16),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            album.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          Text(
            '${album.count} items',
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
