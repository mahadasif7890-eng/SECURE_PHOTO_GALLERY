import 'package:flutter/material.dart';

import '../models/media_item.dart';
import '../widgets/media_grid_item.dart';
import '../widgets/photo_details_screen.dart';

class SearchScreen extends StatefulWidget {
  final List<MediaItem> allMedia;
  final Future<void> Function(MediaItem) onLockItem;
  final Future<void> Function(MediaItem) onDeleteItem;
  final Future<void> Function(MediaItem) onToggleFavorite;

  const SearchScreen({
    super.key,
    required this.allMedia,
    required this.onLockItem,
    required this.onDeleteItem,
    required this.onToggleFavorite,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _query = '';
  final TextEditingController _searchController = TextEditingController();

  List<MediaItem> get _filteredMedia {
    if (_query.trim().isEmpty) {
      return widget.allMedia;
    }
    final q = _query.trim().toLowerCase();
    return widget.allMedia.where((m) {
      if (q == 'photos' || q == 'photo') return !m.isVideo;
      if (q == 'videos' || q == 'video') return m.isVideo;
      if (q == 'screenshots' || q == 'screenshot') return m.isScreenshot;
      if (q == 'favorites' || q == 'favorite') return m.isFavorite;

      return m.title.toLowerCase().contains(q) ||
          m.location.toLowerCase().contains(q) ||
          (m.albumName?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = _filteredMedia;

    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: TextField(
                controller: _searchController,
                onChanged: (val) {
                  setState(() {
                    _query = val;
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Search photos, videos, albums, screenshots...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _query = '';
                            });
                          },
                        )
                      : null,
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(28),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                ),
              ),
            ),
          ),

          if (_query.isEmpty) ...[
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(18, 8, 18, 8),
                child: Text(
                  'Quick Filters',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _buildCategoryChip('Photos', Icons.photo_outlined),
                    _buildCategoryChip('Videos', Icons.videocam_outlined),
                    _buildCategoryChip('Screenshots', Icons.screenshot_outlined),
                    _buildCategoryChip('Favorites', Icons.star_outline_rounded),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
          ],

          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 2,
                mainAxisSpacing: 2,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final item = results[index];
                  return MediaGridItem(
                    item: item,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => PhotoDetailsScreen(
                            mediaList: results,
                            initialIndex: index,
                            onLockItem: widget.onLockItem,
                            onDeleteItem: widget.onDeleteItem,
                            onToggleFavorite: widget.onToggleFavorite,
                          ),
                        ),
                      );
                    },
                    onLongPress: () {},
                  );
                },
                childCount: results.length,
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

  Widget _buildCategoryChip(String label, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        avatar: Icon(icon, size: 16),
        label: Text(label),
        onPressed: () {
          _searchController.text = label.toLowerCase();
          setState(() {
            _query = label.toLowerCase();
          });
        },
      ),
    );
  }
}
