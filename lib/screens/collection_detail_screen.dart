import 'package:flutter/material.dart';

import '../models/media_item.dart';
import '../widgets/media_grid_item.dart';
import '../widgets/photo_details_screen.dart';

class CollectionDetailScreen extends StatefulWidget {
  final String title;
  final List<MediaItem> items;
  final Future<void> Function(MediaItem) onLockItem;
  final Future<void> Function(MediaItem) onDeleteItem;
  final Future<void> Function(List<MediaItem>) onBatchLock;
  final Future<void> Function(List<MediaItem>) onBatchDelete;
  final Future<void> Function(MediaItem) onToggleFavorite;

  const CollectionDetailScreen({
    super.key,
    required this.title,
    required this.items,
    required this.onLockItem,
    required this.onDeleteItem,
    required this.onBatchLock,
    required this.onBatchDelete,
    required this.onToggleFavorite,
  });

  @override
  State<CollectionDetailScreen> createState() => _CollectionDetailScreenState();
}

class _CollectionDetailScreenState extends State<CollectionDetailScreen> {
  final Set<String> _selectedIds = {};
  late List<MediaItem> _items;

  bool get _isSelectionMode => _selectedIds.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _items = List.from(widget.items);
  }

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
    setState(() => _selectedIds.clear());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _isSelectionMode
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: _clearSelection,
              ),
              title: Text('${_selectedIds.length} selected'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.select_all_rounded),
                  tooltip: 'Select all',
                  onPressed: () {
                    setState(() {
                      _selectedIds.addAll(_items.map((e) => e.id));
                    });
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.lock_outline_rounded),
                  tooltip: 'Move to Locked Folder',
                  onPressed: () async {
                    final selected = _items.where((m) => _selectedIds.contains(m.id)).toList();
                    _clearSelection();
                    await widget.onBatchLock(selected);
                    if (mounted) {
                      setState(() {
                        final ids = selected.map((e) => e.id).toSet();
                        _items.removeWhere((m) => ids.contains(m.id));
                      });
                    }
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  tooltip: 'Delete',
                  onPressed: () async {
                    final selected = _items.where((m) => _selectedIds.contains(m.id)).toList();
                    _clearSelection();
                    await widget.onBatchDelete(selected);
                    if (mounted) {
                      setState(() {
                        final ids = selected.map((e) => e.id).toSet();
                        _items.removeWhere((m) => ids.contains(m.id));
                      });
                    }
                  },
                ),
              ],
            )
          : AppBar(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.title),
                  Text(
                    '${_items.length} items',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
      body: _items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.photo_library_outlined, size: 64, color: Colors.grey.shade400),
                    const SizedBox(height: 14),
                    Text(
                      'No items in ${widget.title}',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(2),
              physics: const BouncingScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 2,
                mainAxisSpacing: 2,
              ),
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final item = _items[index];
                final isSelected = _selectedIds.contains(item.id);
                return MediaGridItem(
                  item: item,
                  isSelected: isSelected,
                  isSelectionMode: _isSelectionMode,
                  onLongPress: () => _toggleSelection(item.id),
                  onTap: () {
                    if (_isSelectionMode) {
                      _toggleSelection(item.id);
                      return;
                    }
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => PhotoDetailsScreen(
                          mediaList: _items,
                          initialIndex: index,
                          onLockItem: (m) async {
                            await widget.onLockItem(m);
                            if (mounted) {
                              setState(() {
                                _items.removeWhere((x) => x.id == m.id);
                              });
                            }
                          },
                          onDeleteItem: (m) async {
                            await widget.onDeleteItem(m);
                            if (mounted) {
                              setState(() {
                                _items.removeWhere((x) => x.id == m.id);
                              });
                            }
                          },
                          onToggleFavorite: (updated) async {
                            await widget.onToggleFavorite(updated);
                            if (mounted) {
                              setState(() {
                                final idx = _items.indexWhere((x) => x.id == updated.id);
                                if (idx != -1) _items[idx] = updated;
                              });
                            }
                          },
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
